import 'json_helpers.dart';
import 'source_manifest.dart';

/// GitHub 源仓库索引清单（对应仓库根目录或 registry/index.json）。
class RepositoryManifest {
  const RepositoryManifest({
    required this.id,
    required this.name,
    this.description = '',
    this.author = '',
    this.homepage,
    this.updatedAt,
    this.mirrors = const [],
    this.sources = const [],
  });

  /// 仓库唯一标识。
  final String id;

  /// 仓库展示名称。
  final String name;

  /// 仓库描述。
  final String description;

  /// 维护者信息。
  final String author;

  /// 仓库主页地址。
  final String? homepage;

  /// 最近更新 ISO8601 时间戳。
  final String? updatedAt;

  /// 推荐镜像前缀列表（用于 GitHub Raw 访问受限时自动容灾加速）。
  final List<String> mirrors;

  /// 仓库中收录的视频源条目列表。
  final List<RepositorySourceEntry> sources;

  factory RepositoryManifest.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'];
    final parsedSources = <RepositorySourceEntry>[];
    if (rawSources is List) {
      for (final item in rawSources) {
        if (item is Map) {
          parsedSources.add(
            RepositorySourceEntry.fromJson(JsonHelpers.asMap(item)),
          );
        }
      }
    }
    return RepositoryManifest(
      id: JsonHelpers.asString(json['id'], fallback: 'default-repo'),
      name: JsonHelpers.asString(json['name'], fallback: '未命名源仓库'),
      description: JsonHelpers.asString(json['description']),
      author: JsonHelpers.asString(json['author']),
      homepage: JsonHelpers.asNullableString(json['homepage']),
      updatedAt: JsonHelpers.asNullableString(json['updatedAt']),
      mirrors: JsonHelpers.asStringList(json['mirrors']),
      sources: parsedSources,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'author': author,
      if (homepage != null) 'homepage': homepage,
      if (updatedAt != null) 'updatedAt': updatedAt,
      'mirrors': mirrors,
      'sources': sources.map((e) => e.toJson()).toList(),
    };
  }
}

/// 源仓库索引中的单个源摘要条目。
class RepositorySourceEntry {
  const RepositorySourceEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.engineType,
    required this.url,
    this.sha256,
    this.icon,
    this.description = '',
    this.tags = const [],
    this.nsfw = false,
    this.capabilities = const [],
    this.minAppVersion,
  });

  /// 源 ID。
  final String id;

  /// 源名称。
  final String name;

  /// SemVer 版本号。
  final String version;

  /// 引擎类型。
  final SourceEngineType engineType;

  /// 完整源清单文件 URL（可为相对路径或 GitHub Raw 绝对 URL）。
  final String url;

  /// 完整源文件的 SHA-256 校验值。
  final String? sha256;

  /// 源图标地址。
  final String? icon;

  /// 简要说明。
  final String description;

  /// 分类标签。
  final List<String> tags;

  /// 是否限制级。
  final bool nsfw;

  /// 能力列表。
  final List<SourceCapability> capabilities;

  /// 最低客户端版本要求。
  final String? minAppVersion;

  factory RepositorySourceEntry.fromJson(Map<String, dynamic> json) {
    final stub = SourceManifest.fromJson(json);
    return RepositorySourceEntry(
      id: stub.id,
      name: stub.name,
      version: stub.version,
      engineType: stub.engineType,
      url: JsonHelpers.asString(json['url']),
      sha256: stub.sha256,
      icon: stub.icon,
      description: stub.description,
      tags: stub.tags,
      nsfw: stub.nsfw,
      capabilities: stub.capabilities,
      minAppVersion: stub.minAppVersion,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'version': version,
      'engineType': engineType.name,
      'url': url,
      if (sha256 != null) 'sha256': sha256,
      if (icon != null) 'icon': icon,
      'description': description,
      'tags': tags,
      'nsfw': nsfw,
      'capabilities': capabilities.map((e) => e.name).toList(),
      if (minAppVersion != null) 'minAppVersion': minAppVersion,
    };
  }
}
