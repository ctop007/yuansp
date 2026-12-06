import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../core/database/app_database.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/settings/app_settings.dart';

/// 商店条目与所属订阅仓库地址的组合模型。
class _StoreSourceItem {
  const _StoreSourceItem({
    required this.entry,
    required this.repoName,
    required this.repoUrl,
    required this.mirrors,
  });

  final RepositorySourceEntry entry;
  final String repoName;
  final String repoUrl;
  final List<String> mirrors;
}

/// 源管理中心、GitHub 源商店与仓库订阅三合一页面。
class SourcesPage extends ConsumerStatefulWidget {
  const SourcesPage({super.key});

  @override
  ConsumerState<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends ConsumerState<SourcesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // 已安装源过滤词
  String _installedQuery = '';

  // 商店加载与过滤状态
  bool _loadingStore = false;
  String? _storeError;
  bool _isBuiltinFallback = false;
  List<_StoreSourceItem> _storeItems = const [];
  SourceEngineType? _storeEngineFilter;
  String _storeQuery = '';
  final Set<String> _installingIds = {};

  // 仓库同步状态
  bool _syncingRepos = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshStore();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<String> _collectMirrors() {
    final settings = ref.read(appSettingsProvider).value ?? const AppSettings();
    final mirrors = <String>[];
    if (settings.githubMirrorPrefix.trim().isNotEmpty) {
      mirrors.add(settings.githubMirrorPrefix.trim());
    }
    for (final m in settings.customMirrors) {
      if (m.trim().isNotEmpty && !mirrors.contains(m.trim())) {
        mirrors.add(m.trim());
      }
    }
    return mirrors;
  }

  /// 刷新 GitHub 源商店索引列表（若无启用订阅或远程全为空，自动回退读取内置兜底清单）。
  Future<void> _refreshStore() async {
    setState(() {
      _loadingStore = true;
      _storeError = null;
      _isBuiltinFallback = false;
    });

    try {
      final db = ref.read(appDatabaseProvider);
      final repos = await db.watchSubscribedRepos().first;
      final enabledRepos = repos.where((r) => r.enabled).toList();
      final repoService = ref.read(githubRepoServiceProvider);
      final defaultMirrors = _collectMirrors();

      final aggregated = <_StoreSourceItem>[];
      final seenSourceIds = <String>{};

      for (final repo in enabledRepos) {
        try {
          final repoMirrors = <String>[...defaultMirrors];
          try {
            final parsed = jsonDecode(repo.mirrorsJson);
            if (parsed is List) {
              for (final m in parsed) {
                final str = m.toString().trim();
                if (str.isNotEmpty && !repoMirrors.contains(str)) {
                  repoMirrors.add(str);
                }
              }
            }
          } catch (_) {}

          final manifest = await repoService.fetchRepository(
            repo.url,
            mirrors: repoMirrors,
          );
          for (final entry in manifest.sources) {
            if (seenSourceIds.add(entry.id)) {
              aggregated.add(
                _StoreSourceItem(
                  entry: entry,
                  repoName: manifest.name,
                  repoUrl: repo.url,
                  mirrors: [...manifest.mirrors, ...repoMirrors],
                ),
              );
            }
          }
        } catch (_) {
          // 单个订阅仓库暂时超时不阻断其他订阅加载
        }
      }

      if (aggregated.isEmpty) {
        final rawBuiltin =
            await rootBundle.loadString('assets/builtin/default_registry.json');
        final decoded = jsonDecode(rawBuiltin);
        if (decoded is Map<String, dynamic>) {
          final builtinRepo = RepositoryManifest.fromJson(decoded);
          for (final entry in builtinRepo.sources) {
            aggregated.add(
              _StoreSourceItem(
                entry: entry,
                repoName: builtinRepo.name,
                repoUrl: 'builtin://default_registry.json',
                mirrors: builtinRepo.mirrors,
              ),
            );
          }
        }
        _isBuiltinFallback = true;
      }

      if (!mounted) return;
      setState(() {
        _storeItems = aggregated;
        _loadingStore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStore = false;
        _storeError = '加载源商店列表失败：$e';
      });
    }
  }

  Future<void> _installOrUpgradeFromStore(_StoreSourceItem item) async {
    setState(() => _installingIds.add(item.entry.id));
    try {
      final SourceManifest manifest;
      if (item.repoUrl.startsWith('builtin://') &&
          !item.entry.url.startsWith('http://') &&
          !item.entry.url.startsWith('https://')) {
        // 读取内置离线演示包中的相对路径源文件并核验 SHA-256
        final assetPath = item.entry.url.startsWith('assets/')
            ? item.entry.url
            : 'assets/builtin/${item.entry.url}';
        final rawText = await rootBundle.loadString(assetPath);
        if (item.entry.sha256 != null &&
            !ManifestValidator.verifySha256Text(
              content: rawText,
              expectedSha256: item.entry.sha256!,
            )) {
          throw YspException(
            YspErrorCode.checksumMismatch,
            '内置源完整性校验失败: ${item.entry.id}',
            sourceId: item.entry.id,
          );
        }
        final decoded = jsonDecode(rawText);
        if (decoded is! Map<String, dynamic>) {
          throw YspException(
            YspErrorCode.schemaInvalid,
            '源清单格式无效: ${item.entry.id}',
            sourceId: item.entry.id,
          );
        }
        manifest = SourceManifest.fromJson(decoded);
      } else {
        final repoService = ref.read(githubRepoServiceProvider);
        manifest = await repoService.fetchSourceContent(
          item.entry,
          baseRepoUrl: item.repoUrl.startsWith('builtin://')
              ? null
              : item.repoUrl,
          mirrors: item.mirrors,
          verifySha256: item.entry.sha256 != null,
        );
      }

      final encoded = jsonEncode(manifest.toJson());
      final sha =
          manifest.sha256 ?? ManifestValidator.computeSha256Text(encoded);
      final now = DateTime.now();

      await ref.read(appDatabaseProvider).upsertInstalledSource(
            InstalledSourcesCompanion(
              id: drift.Value(manifest.id),
              name: drift.Value(manifest.name),
              version: drift.Value(manifest.version),
              engineType: drift.Value(manifest.engineType.name),
              manifestJson: drift.Value(encoded),
              repoUrl: drift.Value(
                item.repoUrl.startsWith('builtin://') ? null : item.repoUrl,
              ),
              sha256: drift.Value(sha),
              enabled: const drift.Value(true),
              isHidden: drift.Value(manifest.nsfw),
              installedAt: drift.Value(now),
              updatedAt: drift.Value(now),
            ),
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已安装/更新源：${manifest.name} v${manifest.version}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is YspException ? e.userMessage : '安装源失败：$e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _installingIds.remove(item.entry.id));
      }
    }
  }

  Future<void> _checkSingleSourceUpdate(InstalledSourceEntry entry) async {
    final updateUrl = entry.manifest.updateUrl?.trim() ?? '';
    if (updateUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('该源未配置 updateUrl 更新地址')),
      );
      return;
    }

    try {
      final repoService = ref.read(githubRepoServiceProvider);
      final stubEntry = RepositorySourceEntry(
        id: entry.manifest.id,
        name: entry.manifest.name,
        version: entry.manifest.version,
        engineType: entry.manifest.engineType,
        url: updateUrl,
      );
      SourceManifest latest;
      try {
        latest = await repoService.fetchSourceContent(
          stubEntry,
          mirrors: _collectMirrors(),
          verifySha256: false,
        );
      } catch (_) {
        // 兜底直接用 Dio 请求 JSON 文本
        final resp = await Dio().get<String>(updateUrl);
        latest = SourceManifest.fromJson(
          jsonDecode(resp.data ?? '{}') as Map<String, dynamic>,
        );
      }

      if (!mounted) return;
      final hasNew = SemVer.hasUpdate(
        current: entry.manifest.version,
        candidate: latest.version,
      );
      if (!hasNew) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${entry.manifest.name} 已是最新版本（v${entry.manifest.version}）',
            ),
          ),
        );
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('发现新版本 v${latest.version}'),
          content: Text(
            '${entry.manifest.name} 当前版本 v${entry.manifest.version}，可升级至 v${latest.version}，是否立即更新？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('暂不'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('立即升级'),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        final encoded = jsonEncode(latest.toJson());
        await ref.read(appDatabaseProvider).upsertInstalledSource(
              InstalledSourcesCompanion(
                id: drift.Value(latest.id),
                name: drift.Value(latest.name),
                version: drift.Value(latest.version),
                engineType: drift.Value(latest.engineType.name),
                manifestJson: drift.Value(encoded),
                repoUrl: drift.Value(entry.record.repoUrl),
                sha256: drift.Value(
                  latest.sha256 ?? ManifestValidator.computeSha256Text(encoded),
                ),
                enabled: drift.Value(entry.record.enabled),
                isHidden: drift.Value(entry.record.isHidden),
                sortOrder: drift.Value(entry.record.sortOrder),
                installedAt: drift.Value(entry.record.installedAt),
                updatedAt: drift.Value(DateTime.now()),
              ),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已成功升级到 v${latest.version}')),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('检查更新失败：$e')),
      );
    }
  }

  Future<void> _showAddRepoDialog() async {
    final urlCtrl = TextEditingController();
    var submitting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('订阅 GitHub 源仓库'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '输入符合 YSP-v2 规范的仓库 index.json 地址（支持 GitHub Raw 或镜像前缀自动容灾）：',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '仓库索引 URL',
                  hintText:
                      'https://raw.githubusercontent.com/.../index.json',
                  border: const OutlineInputBorder(),
                  errorText: errorMsg,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton.icon(
              onPressed: submitting
                  ? null
                  : () async {
                      final rawUrl = urlCtrl.text.trim();
                      if (rawUrl.isEmpty ||
                          (!rawUrl.startsWith('http://') &&
                              !rawUrl.startsWith('https://'))) {
                        setDialogState(() {
                          errorMsg = '请输入完整的 http(s) 仓库索引地址';
                        });
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        final repoService = ref.read(githubRepoServiceProvider);
                        final manifest = await repoService.fetchRepository(
                          rawUrl,
                          mirrors: _collectMirrors(),
                        );
                        await ref.read(appDatabaseProvider).upsertSubscribedRepo(
                              SubscribedReposCompanion(
                                url: drift.Value(rawUrl),
                                repoId: drift.Value(manifest.id),
                                name: drift.Value(manifest.name),
                                description: drift.Value(manifest.description),
                                mirrorsJson:
                                    drift.Value(jsonEncode(manifest.mirrors)),
                                sourceCount:
                                    drift.Value(manifest.sources.length),
                                enabled: const drift.Value(true),
                                lastSyncedAt: drift.Value(DateTime.now()),
                              ),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _refreshStore();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '已订阅仓库「${manifest.name}」（收录 ${manifest.sources.length} 个源）',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg =
                              e is YspException ? e.userMessage : '解析失败：$e';
                        });
                      }
                    },
              icon: submitting
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_link_rounded, size: 18),
              label: const Text('验证并添加'),
            ),
          ],
        ),
      ),
    );
    urlCtrl.dispose();
  }

  Future<void> _syncAllRepos(List<SubscribedRepo> repos) async {
    if (repos.isEmpty) {
      await _refreshStore();
      return;
    }
    setState(() => _syncingRepos = true);
    var successCount = 0;
    final repoService = ref.read(githubRepoServiceProvider);
    final db = ref.read(appDatabaseProvider);
    final mirrors = _collectMirrors();

    for (final repo in repos) {
      try {
        final manifest =
            await repoService.fetchRepository(repo.url, mirrors: mirrors);
        await db.upsertSubscribedRepo(
          SubscribedReposCompanion(
            url: drift.Value(repo.url),
            repoId: drift.Value(manifest.id),
            name: drift.Value(manifest.name),
            description: drift.Value(manifest.description),
            mirrorsJson: drift.Value(jsonEncode(manifest.mirrors)),
            sourceCount: drift.Value(manifest.sources.length),
            enabled: drift.Value(repo.enabled),
            lastSyncedAt: drift.Value(DateTime.now()),
          ),
        );
        successCount++;
      } catch (_) {}
    }

    await _refreshStore();
    if (!mounted) return;
    setState(() => _syncingRepos = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('仓库同步完成：$successCount / ${repos.length} 个成功')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showHidden =
        ref.watch(appSettingsProvider).value?.showHiddenSources ?? false;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () {
            ref.read(appSettingsProvider.notifier).toggleHiddenSourcesVisible();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(showHidden ? '已重新隐藏私密源' : '已临时解锁隐藏源显示'),
              ),
            );
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('源管理中心'),
              if (showHidden)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '含隐藏',
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: '源运行日志台',
            onPressed: () => context.push(AppRoutePaths.sourceLogs),
            icon: const Icon(Icons.terminal_rounded),
          ),
          FilledButton.tonalIcon(
            onPressed: () => context.push(AppRoutePaths.sourceEditor),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('导入/新建'),
          ),
          const SizedBox(width: 10),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.extension_rounded, size: 18), text: '已安装源'),
            Tab(icon: Icon(Icons.storefront_rounded, size: 18), text: 'GitHub 源商店'),
            Tab(icon: Icon(Icons.rss_feed_rounded, size: 18), text: '仓库订阅'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInstalledTab(showHidden),
          _buildStoreTab(),
          _buildReposTab(),
        ],
      ),
    );
  }

  // ==================== Tab 1: 已安装源 ====================

  Widget _buildInstalledTab(bool showHidden) {
    final theme = Theme.of(context);
    final allAsync = ref.watch(allInstalledSourcesProvider);
    final activeId = ref.watch(activeSourceProvider)?.manifest.id;

    return allAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('读取已安装源失败：$err')),
      data: (all) {
        final filtered = all.where((entry) {
          if (!showHidden && entry.record.isHidden) return false;
          if (_installedQuery.trim().isEmpty) return true;
          final q = _installedQuery.trim().toLowerCase();
          return entry.manifest.name.toLowerCase().contains(q) ||
              entry.manifest.id.toLowerCase().contains(q) ||
              entry.manifest.author.toLowerCase().contains(q);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: '搜索已安装源名称或 ID...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: (v) => setState(() => _installedQuery = v),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? _buildEmptyInstalledHint(theme)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final entry = filtered[idx];
                        final m = entry.manifest;
                        final isCurrentActive = m.id == activeId;

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isCurrentActive
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.45),
                              width: isCurrentActive ? 1.5 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              ref
                                  .read(activeSourceIdProvider.notifier)
                                  .select(m.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('已切换激活源：${m.name}')),
                              );
                            },
                            onLongPress: () =>
                                _showInstalledSourceMenu(entry),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _EngineAvatar(engineType: m.engineType),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    m.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme.titleMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                _EngineChip(
                                                  engineType: m.engineType,
                                                ),
                                                if (entry.record.isHidden)
                                                  const Padding(
                                                    padding: EdgeInsets.only(
                                                      left: 6,
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .visibility_off_rounded,
                                                      size: 16,
                                                      color: Colors.orange,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'v${m.version} · ${m.id}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch(
                                        value: entry.record.enabled,
                                        onChanged: (enabled) {
                                          ref
                                              .read(appDatabaseProvider)
                                              .setSourceEnabled(m.id, enabled);
                                        },
                                      ),
                                      IconButton(
                                        tooltip: '更多操作',
                                        onPressed: () =>
                                            _showInstalledSourceMenu(entry),
                                        icon: const Icon(
                                          Icons.more_vert_rounded,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (m.description.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      m.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                  if (m.capabilities.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: m.capabilities
                                          .map(
                                            (cap) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: theme.colorScheme
                                                    .surfaceContainerHighest,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                _capabilityLabel(cap),
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyInstalledHint(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.extension_off_outlined,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              '尚未安装任何视频源',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '可前往「GitHub 源商店」一键安装，或点击右上角「导入/新建」粘贴本地源配置。',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => _tabController.animateTo(1),
                  icon: const Icon(Icons.storefront_rounded, size: 18),
                  label: const Text('前往源商店'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutePaths.sourceEditor),
                  icon: const Icon(Icons.code_rounded, size: 18),
                  label: const Text('编写/导入源'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showInstalledSourceMenu(InstalledSourceEntry entry) {
    final m = entry.manifest;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle_outline_rounded),
              title: const Text('设为当前激活源'),
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(activeSourceIdProvider.notifier).select(m.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.system_update_alt_rounded),
              title: const Text('检查单个源更新'),
              onTap: () {
                Navigator.of(ctx).pop();
                _checkSingleSourceUpdate(entry);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note_rounded),
              title: const Text('编辑源码 / 沙盒调试'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.push(
                  AppRoutePaths.sourceEditor,
                  extra: SourceEditorRouteArgs(initialManifest: m),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: const Text('清除此源隔离缓存'),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ref
                    .read(sourceExecutionServiceProvider)
                    .clearSourceCache(m.id);
                await ref.read(appDatabaseProvider).clearSourceKv(m.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('已清理「${m.name}」的缓存与本地 KV')),
                  );
                }
              },
            ),
            ListTile(
              leading: Icon(
                entry.record.isHidden
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
              ),
              title: Text(entry.record.isHidden ? '取消隐私隐藏' : '隐藏为私密源'),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ref
                    .read(appDatabaseProvider)
                    .setSourceHidden(m.id, !entry.record.isHidden);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              title: const Text('卸载并删除', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.of(ctx).pop();
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('确认卸载视频源'),
                    content: Text('将移除「${m.name}」及其专属隔离存储数据，是否继续？'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dCtx).pop(false),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(dCtx).pop(true),
                        child: const Text('卸载'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await ref
                      .read(appDatabaseProvider)
                      .deleteInstalledSource(m.id);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // ==================== Tab 2: GitHub 源商店 ====================

  Widget _buildStoreTab() {
    final theme = Theme.of(context);
    final installedList =
        ref.watch(allInstalledSourcesProvider).value ?? const [];
    final installedMap = {for (final e in installedList) e.manifest.id: e};

    final filtered = _storeItems.where((item) {
      if (_storeEngineFilter != null &&
          item.entry.engineType != _storeEngineFilter) {
        return false;
      }
      if (_storeQuery.trim().isNotEmpty) {
        final q = _storeQuery.trim().toLowerCase();
        return item.entry.name.toLowerCase().contains(q) ||
            item.entry.description.toLowerCase().contains(q) ||
            item.entry.tags.any((t) => t.toLowerCase().contains(q));
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: '搜索商店里的源、标签或说明...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (v) => setState(() => _storeQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: '刷新商店',
                onPressed: _loadingStore ? null : _refreshStore,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: const Text('全部引擎'),
                  selected: _storeEngineFilter == null,
                  onSelected: (_) => setState(() => _storeEngineFilter = null),
                ),
              ),
              ...SourceEngineType.values.map((engine) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(_engineLabel(engine)),
                    selected: _storeEngineFilter == engine,
                    onSelected: (_) => setState(
                      () => _storeEngineFilter =
                          _storeEngineFilter == engine ? null : engine,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        if (_isBuiltinFallback)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '当前展示内置兜底仓库视图；如需在线源合集请前往「仓库订阅」添加 GitHub index.json。',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _tabController.animateTo(2),
                    child: const Text('去订阅'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: _loadingStore
              ? const Center(child: CircularProgressIndicator())
              : (_storeError != null
                    ? Center(child: Text(_storeError!))
                    : (filtered.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.store_mall_directory_outlined,
                                      size: 48,
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('商店当前暂无可展示源条目'),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: _showAddRepoDialog,
                                      icon: const Icon(Icons.add_link_rounded),
                                      label: const Text('订阅远程仓库'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _refreshStore,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (ctx, idx) {
                                  final item = filtered[idx];
                                  final e = item.entry;
                                  final local = installedMap[e.id];
                                  final isInstalling =
                                      _installingIds.contains(e.id);
                                  final hasUpgrade = local != null &&
                                      SemVer.hasUpdate(
                                        current: local.manifest.version,
                                        candidate: e.version,
                                      );

                                  return Card(
                                    elevation: 0,
                                    color: theme
                                        .colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.35),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _EngineAvatar(engineType: e.engineType),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        e.name,
                                                        style: theme.textTheme
                                                            .titleSmall
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    _EngineChip(
                                                      engineType: e.engineType,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'v${e.version} · 来源：${item.repoName}',
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: theme.colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                                if (e.description.isNotEmpty) ...[
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    e.description,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme.bodySmall,
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          if (isInstalling)
                                            const SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                              ),
                                            )
                                          else if (hasUpgrade)
                                            FilledButton(
                                              onPressed: () =>
                                                  _installOrUpgradeFromStore(
                                                item,
                                              ),
                                              child: Text('升级 ${e.version}'),
                                            )
                                          else if (local != null)
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _installOrUpgradeFromStore(
                                                item,
                                              ),
                                              child: const Text('已安装'),
                                            )
                                          else
                                            FilledButton.tonal(
                                              onPressed: () =>
                                                  _installOrUpgradeFromStore(
                                                item,
                                              ),
                                              child: const Text('安装'),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ))),
        ),
      ],
    );
  }

  // ==================== Tab 3: 仓库订阅 ====================

  Widget _buildReposTab() {
    final theme = Theme.of(context);
    final reposAsync = ref.watch(subscribedReposProvider);

    return reposAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('加载订阅仓库失败：$err')),
      data: (repos) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _showAddRepoDialog,
                      icon: const Icon(Icons.add_link_rounded, size: 18),
                      label: const Text('添加 GitHub 仓库订阅'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonalIcon(
                    onPressed:
                        _syncingRepos ? null : () => _syncAllRepos(repos),
                    icon: _syncingRepos
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('全部刷新'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: repos.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          '暂未添加远程源仓库订阅。\n点击上方「添加 GitHub 仓库订阅」即可引入社区或个人维护的 index.json 清单。',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                      itemCount: repos.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final repo = repos[idx];
                        final syncStr =
                            '${repo.lastSyncedAt.year}-${repo.lastSyncedAt.month.toString().padLeft(2, '0')}-${repo.lastSyncedAt.day.toString().padLeft(2, '0')} '
                            '${repo.lastSyncedAt.hour.toString().padLeft(2, '0')}:${repo.lastSyncedAt.minute.toString().padLeft(2, '0')}';

                        return Card(
                          elevation: 0,
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.35),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.folder_special_rounded),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        repo.name,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: repo.enabled,
                                      onChanged: (enabled) async {
                                        await ref
                                            .read(appDatabaseProvider)
                                            .upsertSubscribedRepo(
                                              SubscribedReposCompanion(
                                                url: drift.Value(repo.url),
                                                repoId:
                                                    drift.Value(repo.repoId),
                                                name: drift.Value(repo.name),
                                                description: drift.Value(
                                                  repo.description,
                                                ),
                                                mirrorsJson: drift.Value(
                                                  repo.mirrorsJson,
                                                ),
                                                sourceCount: drift.Value(
                                                  repo.sourceCount,
                                                ),
                                                enabled: drift.Value(enabled),
                                                lastSyncedAt: drift.Value(
                                                  repo.lastSyncedAt,
                                                ),
                                              ),
                                            );
                                        _refreshStore();
                                      },
                                    ),
                                  ],
                                ),
                                if (repo.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    repo.description,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  repo.url,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      '收录 ${repo.sourceCount} 个源 · 同步于 $syncStr',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: '复制订阅链接',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(text: repo.url),
                                        );
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text('已复制仓库订阅地址'),
                                            ),
                                          );
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: '分享仓库链接',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        SharePlus.instance.share(
                                          ShareParams(
                                            text:
                                                '推荐猿视频 YSP-v2 源仓库「${repo.name}」：${repo.url}',
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.share_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: '移除仓库',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () async {
                                        await ref
                                            .read(appDatabaseProvider)
                                            .deleteSubscribedRepo(repo.url);
                                        _refreshStore();
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Colors.redAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  String _engineLabel(SourceEngineType type) {
    return switch (type) {
      SourceEngineType.catalog => 'Catalog',
      SourceEngineType.cms => 'MacCMS',
      SourceEngineType.rule => 'Rule',
      SourceEngineType.js => 'JS v2',
      SourceEngineType.legacyJsV1 => 'Legacy v1',
    };
  }

  String _capabilityLabel(SourceCapability cap) {
    return switch (cap) {
      SourceCapability.home => '首页',
      SourceCapability.search => '搜索',
      SourceCapability.filter => '筛选',
      SourceCapability.detail => '详情',
      SourceCapability.play => '播放',
      SourceCapability.shortFeed => '短视频流',
      SourceCapability.danmaku => '弹幕',
      SourceCapability.creator => '创作者',
      SourceCapability.download => '下载',
      SourceCapability.sniff => '嗅探',
    };
  }
}

class _EngineAvatar extends StatelessWidget {
  const _EngineAvatar({required this.engineType});

  final SourceEngineType engineType;

  @override
  Widget build(BuildContext context) {
    final (color, letter) = switch (engineType) {
      SourceEngineType.catalog => (Colors.teal, 'C'),
      SourceEngineType.cms => (Colors.indigo, 'M'),
      SourceEngineType.rule => (Colors.deepOrange, 'R'),
      SourceEngineType.js => (Colors.amber.shade800, 'J'),
      SourceEngineType.legacyJsV1 => (Colors.blueGrey, 'V1'),
    };
    return CircleAvatar(
      radius: 20,
      backgroundColor: color.withValues(alpha: 0.16),
      child: Text(
        letter,
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _EngineChip extends StatelessWidget {
  const _EngineChip({required this.engineType});

  final SourceEngineType engineType;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (engineType) {
      SourceEngineType.catalog => (Colors.teal, 'Catalog'),
      SourceEngineType.cms => (Colors.indigo, 'CMS'),
      SourceEngineType.rule => (Colors.deepOrange, 'Rule'),
      SourceEngineType.js => (Colors.amber.shade800, 'JS'),
      SourceEngineType.legacyJsV1 => (Colors.blueGrey, 'V1'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
