// 猿视频 YSP-v2 开放协议前端 TypeScript 类型定义（与 packages/ysp_protocol 严格对齐）

// 执行引擎类型枚举
export type SourceEngineType = 'catalog' | 'cms' | 'rule' | 'js' | 'legacyJsV1';

// 视频源能力标签枚举
export type SourceCapability =
  | 'home'
  | 'search'
  | 'filter'
  | 'detail'
  | 'play'
  | 'shortFeed'
  | 'danmaku'
  | 'creator'
  | 'download'
  | 'sniff';

// 语义化排版提示枚举
export type LayoutHint =
  | 'posterGrid'
  | 'landscapeGrid'
  | 'waterfall'
  | 'bannerCarousel'
  | 'horizontalRail'
  | 'shortFeed'
  | 'compactList';

// 源清单模型
export interface SourceManifest {
  id: string;
  name: string;
  version: string;
  protocolVersion?: string;
  author?: string;
  description?: string;
  icon?: string;
  homepage?: string;
  tags?: string[];
  nsfw?: boolean;
  engineType: SourceEngineType;
  capabilities?: SourceCapability[];
  config?: Record<string, unknown>;
  scriptCode?: string;
  scriptUrl?: string;
  updateUrl?: string;
  sha256?: string;
  minAppVersion?: string;
  headers?: Record<string, string>;
}

// 源仓库索引中的单条摘要信息
export interface RepositorySourceEntry {
  id: string;
  name: string;
  version: string;
  engineType: SourceEngineType;
  url: string;
  sha256?: string;
  icon?: string;
  description?: string;
  tags?: string[];
  nsfw?: boolean;
  capabilities?: SourceCapability[];
  minAppVersion?: string;
}

// 源仓库索引文件模型
export interface RepositoryManifest {
  id: string;
  name: string;
  description?: string;
  author?: string;
  homepage?: string;
  updatedAt?: string;
  mirrors?: string[];
  sources: RepositorySourceEntry[];
}

// 清单校验结果
export interface ValidationResult {
  valid: boolean;
  errors: string[];
  warnings: string[];
}

// 所有引擎元数据常量（供 UI 筛选、展示与说明共用）
export const ENGINE_META: Record<
  SourceEngineType,
  { label: string; badge: string; summary: string; difficulty: string }
> = {
  catalog: {
    label: 'Catalog 片单目录',
    badge: '零代码',
    summary: '直接声明 JSON 片单、Tabs、多线路剧集或 M3U 播放列表，开箱即用。',
    difficulty: '极低（纯 JSON）',
  },
  cms: {
    label: 'MacCMS v10 采集',
    badge: '标准化',
    summary: '仅需填写 apiBase 即可自动适配通用苹果 CMS v10 JSON/XML 接口。',
    difficulty: '极低（配置 URL）',
  },
  rule: {
    label: 'Rule 声明式抓站',
    badge: '免编码',
    summary: '通过 CSS Selector、JSONPath、Regex 与原生 Isolate 解密管线无代码抓站。',
    difficulty: '中等（规则配置）',
  },
  js: {
    label: 'YSP-v2 JS 沙盒',
    badge: '高自由度',
    summary: '异步非阻塞 QuickJS/JSC 脚本引擎，提供 httpRace、crypto 与隔离 KV。',
    difficulty: '进阶（异步 JS）',
  },
  legacyJsV1: {
    label: 'Legacy v1 兼容垫片',
    badge: '平滑迁移',
    summary: '兼容旧版安卓 lib-model 的 19 个同步接口，无缝过渡存量脚本资产。',
    difficulty: '存量迁移',
  },
};

// 所有能力标签中文说明
export const CAPABILITY_META: Record<SourceCapability, string> = {
  home: '首页推荐流',
  search: '关键词搜索',
  filter: '多维筛选',
  detail: '多线路详情',
  play: '播放解析',
  shortFeed: '沉浸短视频',
  danmaku: '弹幕支持',
  creator: '创作者主页',
  download: '离线缓存',
  sniff: '网页嗅探',
};

// 7 种语义化排版提示中文元信息
export const LAYOUT_HINT_META: Record<
  LayoutHint,
  { name: string; ratio: string; desc: string }
> = {
  posterGrid: {
    name: '竖版海报网格',
    ratio: '2:3 竖向封面',
    desc: '适合电影、剧集、动漫等标准影视库，自动随视口调整 2/4/6 列。',
  },
  landscapeGrid: {
    name: '横屏缩略图网格',
    ratio: '16:9 宽屏封面',
    desc: '适合纪录片、公开课、科普实验与横屏短视频，适配 1/2/4 列。',
  },
  waterfall: {
    name: '自适应瀑布流',
    ratio: '动态 aspectRatio',
    desc: '依据每个条目的 aspectRatio 自动错落排布，适合混合比例摄影与创意短片。',
  },
  bannerCarousel: {
    name: '焦点轮播横幅',
    ratio: '16:9 沉浸大图',
    desc: '展示本周重磅推荐与评分徽章，大屏端自动拓展为双卡焦点视野。',
  },
  horizontalRail: {
    name: '横向滑动推荐栏',
    ratio: '单行横向滚动',
    desc: '节约纵向空间，适合预告花絮、关联专题或精选合集横滑浏览。',
  },
  shortFeed: {
    name: '沉浸短视频流',
    ratio: '9:16 竖屏卡片',
    desc: '突出作者头像、点赞数与话题标签，点击直接进入全屏上下滑沉浸播放。',
  },
  compactList: {
    name: '紧凑图文列表',
    ratio: '左图右文高密度',
    desc: '适合直播测试频道、搜索结果或文字信息量大的条目列表。',
  },
};
