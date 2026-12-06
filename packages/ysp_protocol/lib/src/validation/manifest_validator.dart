import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/repository_manifest.dart';
import '../models/source_manifest.dart';
import '../utils/semver.dart';

/// 清单校验结果对象。
class ValidationResult {
  const ValidationResult({
    this.errors = const [],
    this.warnings = const [],
  });

  /// 阻断性错误列表。
  final List<String> errors;

  /// 非阻断性提示警告列表。
  final List<String> warnings;

  /// 是否通过校验（无任何阻断性错误）。
  bool get isValid => errors.isEmpty;
}

/// 视频源与源仓库清单校验器（含 SHA-256 哈希核验）。
abstract final class ManifestValidator {
  static final RegExp _idPattern = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$');
  static final RegExp _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

  /// 校验单个 [SourceManifest] 是否满足 YSP-v2 协议要求。
  static ValidationResult validateSource(SourceManifest manifest) {
    final errors = <String>[];
    final warnings = <String>[];

    if (manifest.id.trim().isEmpty) {
      errors.add('缺少必填字段 id');
    } else if (!_idPattern.hasMatch(manifest.id.trim())) {
      errors.add('字段 id 格式无效，仅允许字母、数字、点、下划线和横线（2-64位）');
    }

    if (manifest.name.trim().isEmpty) {
      errors.add('缺少必填字段 name（源名称）');
    }

    if (SemVer.tryParse(manifest.version) == null) {
      errors.add('版本号 version (${manifest.version}) 不符合 SemVer 规范');
    }

    if (manifest.sha256 != null && !_sha256Pattern.hasMatch(manifest.sha256!)) {
      errors.add('字段 sha256 必须是 64 位十六进制字符串');
    }

    switch (manifest.engineType) {
      case SourceEngineType.catalog:
        final protocol =
            manifest.config['protocol']?.toString().trim().toLowerCase() ?? '';
        const networkProtocols = {
          'webdav',
          'smb',
          'ftp',
          'emby',
          'jellyfin',
          'plex',
          'm3u',
        };
        final hasNetworkEndpoint =
            networkProtocols.contains(protocol) &&
            ((manifest.config['serverUrl']?.toString().trim().isNotEmpty ??
                    false) ||
                (manifest.config['host']?.toString().trim().isNotEmpty ??
                    false) ||
                (manifest.config['m3uUrl']?.toString().trim().isNotEmpty ??
                    false) ||
                (manifest.config['m3uContent']?.toString().trim().isNotEmpty ??
                    false));
        final hasInlineCatalog =
            manifest.config['tabs'] is List ||
            manifest.config['items'] is List ||
            manifest.config['sections'] is List;
        final hasRemoteCatalog =
            (manifest.config['catalogUrl']?.toString().trim().isNotEmpty ??
                false) ||
            (manifest.config['m3uUrl']?.toString().trim().isNotEmpty ??
                false) ||
            (manifest.config['m3uContent']?.toString().trim().isNotEmpty ??
                false);
        if (!hasInlineCatalog && !hasRemoteCatalog && !hasNetworkEndpoint) {
          errors.add(
            'catalog 引擎必须在 config 中提供网络媒体服务地址、片单配置或 M3U 内容',
          );
        }
      case SourceEngineType.cms:
        final apiBase = manifest.config['apiBase']?.toString().trim() ?? '';
        if (apiBase.isEmpty) {
          errors.add('cms 引擎必须在 config.apiBase 中填写采集接口地址');
        }
      case SourceEngineType.rule:
        final hasRuleHome =
            manifest.config['home'] is Map || manifest.config['search'] is Map;
        if (!hasRuleHome) {
          errors.add('rule 引擎必须在 config 中至少定义 home 或 search 抓取规则');
        }
      case SourceEngineType.js:
      case SourceEngineType.legacyJsV1:
        final hasCode = (manifest.scriptCode?.trim().isNotEmpty ?? false);
        final hasUrl = (manifest.scriptUrl?.trim().isNotEmpty ?? false);
        if (!hasCode && !hasUrl) {
          errors.add('${manifest.engineType.name} 引擎必须提供 scriptCode 或 scriptUrl');
        }
    }

    if (manifest.capabilities.isEmpty) {
      warnings.add('未声明 capabilities 能力标签，客户端将按默认能力展示');
    }
    if (manifest.updateUrl == null && manifest.homepage == null) {
      warnings.add('建议补充 updateUrl 或 homepage 以便于开源仓库更新检查');
    }

    return ValidationResult(errors: errors, warnings: warnings);
  }

  /// 校验 [RepositoryManifest] 是否满足 GitHub 源仓库索引格式要求。
  static ValidationResult validateRepository(RepositoryManifest repo) {
    final errors = <String>[];
    final warnings = <String>[];

    if (repo.id.trim().isEmpty) {
      errors.add('仓库缺少必填字段 id');
    }
    if (repo.name.trim().isEmpty) {
      errors.add('仓库缺少必填字段 name');
    }

    final seenIds = <String>{};
    for (var i = 0; i < repo.sources.length; i++) {
      final entry = repo.sources[i];
      if (entry.id.trim().isEmpty) {
        errors.add('sources[$i] 缺少 id');
      } else if (!seenIds.add(entry.id)) {
        errors.add('sources[$i] 存在重复的源 id: ${entry.id}');
      }
      if (entry.name.trim().isEmpty) {
        errors.add('sources[$i] (${entry.id}) 缺少 name');
      }
      if (entry.url.trim().isEmpty) {
        errors.add('sources[$i] (${entry.id}) 缺少 url');
      }
      if (SemVer.tryParse(entry.version) == null) {
        errors.add('sources[$i] (${entry.id}) 版本号无效: ${entry.version}');
      }
      if (entry.sha256 != null && !_sha256Pattern.hasMatch(entry.sha256!)) {
        errors.add('sources[$i] (${entry.id}) sha256 格式无效');
      }
    }

    if (repo.sources.isEmpty) {
      warnings.add('该源仓库当前尚未收录任何源条目');
    }

    return ValidationResult(errors: errors, warnings: warnings);
  }

  /// 计算原始字节流的十六进制小写 SHA-256 摘要。
  static String computeSha256Bytes(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  /// 计算 UTF-8 文本的十六进制小写 SHA-256 摘要。
  static String computeSha256Text(String content) {
    return sha256.convert(utf8.encode(content)).toString();
  }

  /// 核验文本内容与期望的 SHA-256 是否一致（忽略大小写）。
  static bool verifySha256Text({
    required String content,
    required String expectedSha256,
  }) {
    final actual = computeSha256Text(content).toLowerCase();
    return actual == expectedSha256.trim().toLowerCase();
  }
}
