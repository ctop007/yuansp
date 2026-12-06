import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';

/// YSP-v2 源编辑器与免保存沙盒试运行 IDE 页面。
class SourceEditorPage extends ConsumerStatefulWidget {
  const SourceEditorPage({super.key, this.args});

  /// 可选初始源参数。
  final SourceEditorRouteArgs? args;

  @override
  ConsumerState<SourceEditorPage> createState() => _SourceEditorPageState();
}

class _SourceEditorPageState extends ConsumerState<SourceEditorPage> {
  late final TextEditingController _codeController;
  Timer? _validateDebounce;

  bool _validating = false;
  SourceManifest? _validatedManifest;
  List<String> _errors = const [];
  List<String> _warnings = const [];

  @override
  void initState() {
    super.initState();
    String initialText;
    if (widget.args?.initialRawContent != null &&
        widget.args!.initialRawContent!.trim().isNotEmpty) {
      initialText = widget.args!.initialRawContent!;
    } else if (widget.args?.initialManifest != null) {
      initialText = const JsonEncoder.withIndent('  ')
          .convert(widget.args!.initialManifest!.toJson());
    } else {
      initialText = _catalogTemplate;
    }
    _codeController = TextEditingController(text: initialText);
    _codeController.addListener(_scheduleValidation);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runValidation();
    });
  }

  @override
  void dispose() {
    _validateDebounce?.cancel();
    _codeController.removeListener(_scheduleValidation);
    _codeController.dispose();
    super.dispose();
  }

  void _scheduleValidation() {
    _validateDebounce?.cancel();
    _validateDebounce = Timer(const Duration(milliseconds: 350), _runValidation);
  }

  Future<void> _runValidation() async {
    final raw = _codeController.text.trim();
    if (raw.isEmpty) {
      if (!mounted) return;
      setState(() {
        _validatedManifest = null;
        _errors = const ['源内容不能为空'];
        _warnings = const [];
      });
      return;
    }

    setState(() => _validating = true);
    try {
      final execService = ref.read(sourceExecutionServiceProvider);
      SourceManifest manifest;
      try {
        manifest = await execService.validateAndInspectSource(raw);
      } on YspException catch (e) {
        if (e.code != YspErrorCode.unsupportedEngine) rethrow;
        // 引擎校验器占位阶段自动退化为本地协议解析与校验
        manifest = _localInspectFallback(raw);
      }

      final result = ManifestValidator.validateSource(manifest);
      if (!mounted) return;
      setState(() {
        _validating = false;
        _validatedManifest = result.isValid ? manifest : null;
        _errors = result.errors;
        _warnings = result.warnings;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validating = false;
        _validatedManifest = null;
        _errors = [
          e is YspException ? e.userMessage : '解析错误：$e',
        ];
        _warnings = const [];
      });
    }
  }

  SourceManifest _localInspectFallback(String raw) {
    if (raw.startsWith('#EXTM3U')) {
      return SourceManifest(
        id: 'local.m3u.${DateTime.now().millisecondsSinceEpoch}',
        name: 'M3U 直播/片单源',
        version: '1.0.0',
        engineType: SourceEngineType.catalog,
        capabilities: const [SourceCapability.home, SourceCapability.play],
        config: {'m3uInline': raw, 'items': const []},
      );
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const YspException(
        YspErrorCode.schemaInvalid,
        '根节点必须是 JSON 对象',
      );
    }
    return SourceManifest.fromJson(decoded);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('剪贴板暂无可用文本')),
        );
      }
      return;
    }
    _codeController.text = text;
  }

  Future<void> _importFromFile() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '选择源配置或脚本文件',
        type: FileType.custom,
        allowedExtensions: const ['json', 'js', 'm3u', 'm3u8', 'txt'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      _codeController.text = content;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('读取本地文件失败：$e')),
        );
      }
    }
  }

  Future<void> _importFromUrl() async {
    final ctrl = TextEditingController();
    var fetching = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('从网络 URL 拉取源源码'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '源文件地址',
              hintText: 'https://raw.githubusercontent.com/.../source.ysp.json',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: fetching ? null : () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton.icon(
              onPressed: fetching
                  ? null
                  : () async {
                      var url = ctrl.text.trim();
                      if (!url.startsWith('http://') &&
                          !url.startsWith('https://')) {
                        return;
                      }
                      setDialogState(() => fetching = true);
                      try {
                        final settings =
                            ref.read(appSettingsProvider).value ??
                            const AppSettings();
                        if (url.contains('github.com') &&
                            settings.githubMirrorPrefix.isNotEmpty) {
                          url = '${settings.githubMirrorPrefix}$url';
                        }
                        final resp = await Dio().get<String>(url);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (resp.data != null) {
                          _codeController.text = resp.data!;
                        }
                      } catch (e) {
                        setDialogState(() => fetching = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('下载源码失败：$e')),
                          );
                        }
                      }
                    },
              icon: fetching
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_download_rounded, size: 18),
              label: const Text('拉取并填充'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  void _formatCode() {
    try {
      final decoded = jsonDecode(_codeController.text.trim());
      _codeController.text =
          const JsonEncoder.withIndent('  ').convert(decoded);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已完成 JSON 缩进美化')),
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前文本非标准 JSON，已跳过格式化')),
      );
    }
  }

  void _runSandboxPreview() {
    final manifest = _validatedManifest;
    if (manifest == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先修复校验错误再执行沙盒试运行')),
      );
      return;
    }
    context.push(
      AppRoutePaths.tag,
      extra: TagListRouteArgs(
        source: manifest,
        target: PageTarget(
          type: 'home',
          id: 'def',
          title: '${manifest.name}（试运行）',
        ),
        isSandboxPreview: true,
      ),
    );
  }

  Future<void> _saveAndInstall() async {
    final manifest = _validatedManifest;
    if (manifest == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('源校验未通过，无法保存安装')),
      );
      return;
    }

    final encoded = jsonEncode(manifest.toJson());
    final sha = manifest.sha256 ?? ManifestValidator.computeSha256Text(encoded);
    final now = DateTime.now();

    await ref.read(appDatabaseProvider).upsertInstalledSource(
          InstalledSourcesCompanion(
            id: drift.Value(manifest.id),
            name: drift.Value(manifest.name),
            version: drift.Value(manifest.version),
            engineType: drift.Value(manifest.engineType.name),
            manifestJson: drift.Value(encoded),
            sha256: drift.Value(sha),
            enabled: const drift.Value(true),
            isHidden: drift.Value(manifest.nsfw),
            installedAt: drift.Value(now),
            updatedAt: drift.Value(now),
          ),
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已保存并安装源「${manifest.name}」')),
    );
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manifest = _validatedManifest;

    return Scaffold(
      appBar: AppBar(
        title: const Text('YSP 源编辑器'),
        actions: [
          PopupMenuButton<String>(
            tooltip: '插入引擎模板',
            icon: const Icon(Icons.note_add_outlined),
            onSelected: (key) {
              _codeController.text = switch (key) {
                'cms' => _cmsTemplate,
                'rule' => _ruleTemplate,
                'js' => _jsTemplate,
                _ => _catalogTemplate,
              };
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(value: 'catalog', child: Text('Catalog 目录源模板')),
              PopupMenuItem(value: 'cms', child: Text('MacCMS 采集源模板')),
              PopupMenuItem(value: 'rule', child: Text('Rule 抓取规则模板')),
              PopupMenuItem(value: 'js', child: Text('YSP-v2 JS 脚本源模板')),
            ],
          ),
          IconButton(
            tooltip: '格式化 JSON',
            onPressed: _formatCode,
            icon: const Icon(Icons.auto_fix_high_rounded),
          ),
          TextButton.icon(
            onPressed: manifest != null ? _runSandboxPreview : null,
            icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
            label: const Text('试运行'),
          ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: manifest != null ? _saveAndInstall : null,
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text('保存安装'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Column(
        children: [
          // 导入工具栏
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.content_paste_rounded, size: 16),
                    label: const Text('粘贴文本'),
                    onPressed: _pasteFromClipboard,
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.cloud_download_outlined, size: 16),
                    label: const Text('从 URL 拉取'),
                    onPressed: _importFromUrl,
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    avatar: const Icon(Icons.folder_open_rounded, size: 16),
                    label: const Text('选择本地文件'),
                    onPressed: _importFromFile,
                  ),
                ],
              ),
            ),
          ),

          // 实时校验状态横幅
          _buildValidationBanner(theme, manifest),

          // 等宽多行代码编辑区
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFF14161A)
                      : const Color(0xFFF6F8FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _errors.isNotEmpty
                        ? theme.colorScheme.error.withValues(alpha: 0.6)
                        : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _codeController,
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: '在此粘贴或编写 .ysp.json / .js / .m3u 源配置...',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValidationBanner(ThemeData theme, SourceManifest? manifest) {
    if (_validating) {
      return const LinearProgressIndicator(minHeight: 2);
    }

    if (_errors.isNotEmpty) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _errors.join('\n'),
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (manifest != null) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 17,
                  color: Colors.green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '校验通过：${manifest.name} (${manifest.id}) · v${manifest.version} · ${manifest.engineType.name}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (_warnings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '提示：${_warnings.join('；')}',
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

const String _catalogTemplate = '''{
  "id": "demo.custom.catalog",
  "name": "自定义开源目录源",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "author": "user",
  "description": "纯声明式片单目录源示例",
  "engineType": "catalog",
  "capabilities": ["home", "detail", "play"],
  "config": {
    "tabs": [
      { "id": "def", "title": "精选片单" }
    ],
    "items": [
      {
        "id": "bbb",
        "title": "Big Buck Bunny",
        "subtitle": "开源动画长片",
        "score": "9.1",
        "playStream": {
          "url": "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
          "format": "hls"
        }
      }
    ]
  }
}''';

const String _cmsTemplate = '''{
  "id": "demo.custom.cms",
  "name": "标准 MacCMS 采集源",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "engineType": "cms",
  "capabilities": ["home", "search", "filter", "detail", "play"],
  "config": {
    "apiBase": "https://example.com/api.php/provide/vod/",
    "format": "json"
  }
}''';

const String _ruleTemplate = '''{
  "id": "demo.custom.rule",
  "name": "声明式网页规则源",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "engineType": "rule",
  "capabilities": ["home", "search", "detail", "play"],
  "config": {
    "home": {
      "url": "https://example.com/list?page={page}",
      "listSelector": ".video-card",
      "titleSelector": ".title",
      "coverSelector": "img@src",
      "idSelector": "a@href"
    }
  }
}''';

const String _jsTemplate = '''{
  "id": "demo.custom.js",
  "name": "YSP-v2 JS 脚本源",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "engineType": "js",
  "capabilities": ["home", "search", "detail", "play"],
  "scriptCode": "async function loadHomeTabs() { return [{ id: 'def', title: '推荐' }]; }"
}''';
