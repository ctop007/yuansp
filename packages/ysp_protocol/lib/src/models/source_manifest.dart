import 'json_helpers.dart';

/// 视频源执行引擎类型，支持四轨原生配置加旧版兼容垫片。
enum SourceEngineType {
  /// 纯静态/远程 JSON 或 M3U 片单目录源（零代码、开箱即用）。
  catalog,

  /// 标准苹果 CMS（MacCMS v10 JSON/XML）影视采集源。
  cms,

  /// 通用声明式爬取规则源（支持 JSONPath / CSS Selector / Regex）。
  rule,

  /// YSP-v2 JavaScript 沙盒脚本源。
  js,

  /// 旧版安卓（lib-model v1）JS 模块兼容模式。
  legacyJsV1,
}

/// 视频源声明的功能能力标签。
enum SourceCapability {
  /// 首页分类与推荐流。
  home,

  /// 站内关键词搜索。
  search,

  /// 多维分类筛选（类型/地区/年份/排序）。
  filter,

  /// 长视频多线路详情页。
  detail,

  /// 支持视频播放地址解析。
  play,

  /// 支持抖音式竖屏短视频流。
  shortFeed,

  /// 支持弹幕加载。
  danmaku,

  /// 支持创作者个人主页。
  creator,

  /// 允许离线缓存下载。
  download,

  /// 支持内置 WebView / 网页规则嗅探。
  sniff,
}

/// YSP-v2 视频源清单模型（与软件主体完全解耦的独立源描述文件）。
class SourceManifest {
  const SourceManifest({
    required this.id,
    required this.name,
    required this.version,
    this.protocolVersion = '2.0',
    this.author = '',
    this.description = '',
    this.icon,
    this.homepage,
    this.tags = const [],
    this.nsfw = false,
    required this.engineType,
    this.capabilities = const [],
    this.config = const {},
    this.scriptCode,
    this.scriptUrl,
    this.updateUrl,
    this.sha256,
    this.minAppVersion,
    this.headers = const {},
  });

  /// 全局唯一源标识符（建议使用反向域名或小写字母+横线，如 demo.blender）。
  final String id;

  /// 展示给用户的源名称。
  final String name;

  /// SemVer 格式版本号（如 2.0.0）。
  final String version;

  /// 协议版本号，当前固定为 2.0（旧版兼容源自动标记为 1.0）。
  final String protocolVersion;

  /// 源作者名称或 GitHub 用户名。
  final String author;

  /// 源简介说明。
  final String description;

  /// 源图标 URL。
  final String? icon;

  /// 源所属主页或源码仓库地址。
  final String? homepage;

  /// 分类标签（如 开源电影 / 影视 / 动画 / 直播）。
  final List<String> tags;

  /// 是否包含限制级内容标记（用于安全过滤或隐藏隔离）。
  final bool nsfw;

  /// 驱动此源的执行引擎类型。
  final SourceEngineType engineType;

  /// 源支持的功能能力集合。
  final List<SourceCapability> capabilities;

  /// 针对不同引擎类型的声明式配置对象（catalog / cms / rule 等在此定义）。
  final Map<String, dynamic> config;

  /// 内联脚本代码（适用于 js 或 legacyJsV1 类型）。
  final String? scriptCode;

  /// 远程脚本下载地址（通常指向 GitHub Raw 文件）。
  final String? scriptUrl;

  /// 源清单自身的更新地址（通常指向 GitHub Raw 中的 .ysp.json）。
  final String? updateUrl;

  /// 源文件内容或脚本文件的 SHA-256 摘要，用于防篡改校验。
  final String? sha256;

  /// 要求的最低客户端版本号。
  final String? minAppVersion;

  /// 该源所有网络请求默认附加的 HTTP 请求头。
  final Map<String, String> headers;

  /// 快速判断该源是否具备某项能力。
  bool hasCapability(SourceCapability cap) => capabilities.contains(cap);

  /// 从 JSON Map 反序列化生成清单。
  factory SourceManifest.fromJson(Map<String, dynamic> json) {
    final rawEngine = JsonHelpers.asString(
      json['engineType'] ?? json['engine'],
      fallback: 'catalog',
    );
    final rawCaps = JsonHelpers.asStringList(json['capabilities']);
    return SourceManifest(
      id: JsonHelpers.asString(json['id'] ?? json['mid']),
      name: JsonHelpers.asString(json['name'] ?? json['moduleName']),
      version: JsonHelpers.asString(json['version'], fallback: '1.0.0'),
      protocolVersion: JsonHelpers.asString(
        json['protocolVersion'],
        fallback: '2.0',
      ),
      author: JsonHelpers.asString(json['author']),
      description: JsonHelpers.asString(
        json['description'] ?? json['shortInfo'] ?? json['info'],
      ),
      icon: JsonHelpers.asNullableString(json['icon']),
      homepage: JsonHelpers.asNullableString(json['homepage']),
      tags: JsonHelpers.asStringList(json['tags']),
      nsfw: JsonHelpers.asBool(json['nsfw']),
      engineType: _parseEngineType(rawEngine),
      capabilities: rawCaps.map(_parseCapability).whereType<SourceCapability>().toList(),
      config: JsonHelpers.asMap(json['config']),
      scriptCode: JsonHelpers.asNullableString(json['scriptCode']),
      scriptUrl: JsonHelpers.asNullableString(json['scriptUrl']),
      updateUrl: JsonHelpers.asNullableString(json['updateUrl']),
      sha256: JsonHelpers.asNullableString(json['sha256']),
      minAppVersion: JsonHelpers.asNullableString(json['minAppVersion']),
      headers: JsonHelpers.asStringMap(json['headers']),
    );
  }

  /// 序列化为标准 JSON Map。
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'version': version,
      'protocolVersion': protocolVersion,
      'author': author,
      'description': description,
      if (icon != null) 'icon': icon,
      if (homepage != null) 'homepage': homepage,
      'tags': tags,
      'nsfw': nsfw,
      'engineType': engineType.name,
      'capabilities': capabilities.map((e) => e.name).toList(),
      'config': config,
      if (scriptCode != null) 'scriptCode': scriptCode,
      if (scriptUrl != null) 'scriptUrl': scriptUrl,
      if (updateUrl != null) 'updateUrl': updateUrl,
      if (sha256 != null) 'sha256': sha256,
      if (minAppVersion != null) 'minAppVersion': minAppVersion,
      if (headers.isNotEmpty) 'headers': headers,
    };
  }

  /// 复制并修改部分字段。
  SourceManifest copyWith({
    String? id,
    String? name,
    String? version,
    String? protocolVersion,
    String? author,
    String? description,
    String? icon,
    String? homepage,
    List<String>? tags,
    bool? nsfw,
    SourceEngineType? engineType,
    List<SourceCapability>? capabilities,
    Map<String, dynamic>? config,
    String? scriptCode,
    String? scriptUrl,
    String? updateUrl,
    String? sha256,
    String? minAppVersion,
    Map<String, String>? headers,
  }) {
    return SourceManifest(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      protocolVersion: protocolVersion ?? this.protocolVersion,
      author: author ?? this.author,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      homepage: homepage ?? this.homepage,
      tags: tags ?? this.tags,
      nsfw: nsfw ?? this.nsfw,
      engineType: engineType ?? this.engineType,
      capabilities: capabilities ?? this.capabilities,
      config: config ?? this.config,
      scriptCode: scriptCode ?? this.scriptCode,
      scriptUrl: scriptUrl ?? this.scriptUrl,
      updateUrl: updateUrl ?? this.updateUrl,
      sha256: sha256 ?? this.sha256,
      minAppVersion: minAppVersion ?? this.minAppVersion,
      headers: headers ?? this.headers,
    );
  }

  static SourceEngineType _parseEngineType(String raw) {
    final normalized = raw.trim().toLowerCase();
    return switch (normalized) {
      'catalog' => SourceEngineType.catalog,
      'cms' || 'maccms' => SourceEngineType.cms,
      'rule' => SourceEngineType.rule,
      'js' || 'script' => SourceEngineType.js,
      'legacyjsv1' || 'legacy_js_v1' || 'v1' => SourceEngineType.legacyJsV1,
      _ => SourceEngineType.catalog,
    };
  }

  static SourceCapability? _parseCapability(String raw) {
    final normalized = raw.trim().toLowerCase();
    return switch (normalized) {
      'home' => SourceCapability.home,
      'search' => SourceCapability.search,
      'filter' => SourceCapability.filter,
      'detail' => SourceCapability.detail,
      'play' => SourceCapability.play,
      'shortfeed' || 'short_feed' => SourceCapability.shortFeed,
      'danmaku' => SourceCapability.danmaku,
      'creator' => SourceCapability.creator,
      'download' => SourceCapability.download,
      'sniff' => SourceCapability.sniff,
      _ => null,
    };
  }
}
