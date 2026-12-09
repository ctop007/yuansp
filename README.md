# 猿视频（YuanSP）

> 极简全平台本地短视频播放器与可扩展个人媒体解析框架 · 基于 Flutter 跨端构建

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ctop007/yuansp?label=Release)](https://github.com/ctop007/yuansp/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-Cross--Platform-02569B.svg)](https://flutter.dev/)

> **重要合规声明**：本项目是一款纯粹的**本地视频播放器与个人私有媒体扩展框架**。客户端零内置任何第三方影视源、零线上源商店、零商业广告、零数据埋点及私有后端服务。所有媒体协议配置或本地扩展解析脚本均由用户自行管理或离线扫描添加，不提供任何受版权保护的音视频内容。

---

## 核心特性（v3.1）

- **极简无底栏主屏与沉浸短视频体验**
  - 冷启动直达「本地视频」首页，自动扫描本机视频并支持目录胶囊筛选，提供 **Pure Studio Light 浅色** 与 **Obsidian Cinema Dark 深色** 双主题。
  - 点击视频直接进入现代短视频手势播放模式：支持上下滑切换剧集、流布局全量剧集选择器、时长与进度实时展示，中心单播控按钮及右下角轻量收纳菜单，画面清爽无冗杂悬浮按钮。
- **全协议个人媒体与 NAS 视频源中心**
  - 通过首页顶部来源胶囊或右上角 **`···` → 视频源**，原生支持连接多种个人合法私有媒体源：
    - **WebDAV** / **SMB / NAS** / **FTP / FTPS**
    - **Emby** / **Jellyfin** / **Plex**
    - **M3U / IPTV** 个人播放列表
- **可扩展本地 JS / JSON 解析与透明解密网关**
  - 在视频源中心底部「高级扩展」中，支持本地 **JS 脚本**（QuickJS-NG 跨端沙盒）与 **JSON 解析**（MacCMS v10 / 声明式规则 / 目录清单）扩展配置。
  - 纯本地扫描添加机制：不提供任何线上拉取与网址导入，将本地配置文件放入设备 `Download/` 目录后即可通过 **`扫描视频源`** 识别、查看源码、免保存试运行与管理。
  - 内置纯 Dart 本地 HTTP Range 206 媒体代理，原生支持防盗链请求头透传、AES-CBC（PKCS7 / NoPadding）/ AES-ECB / XOR 封面图与分片透明解密。
- **整剧批量离线缓存与前台服务保活**
  - 支持首页长按剧集封面一键整剧批量缓存，内置 Android 前台保活服务保障长视频与多集连续下载不中断。
  - 已缓存剧集播放时**本地缓存优先秒播**；封面卡片自动呈现「已缓存」角标，**下载管理页**采用精致宫格卡片直观展示缓存进度与集数统计。
- **随仓附带 AI 自动写源 Skill（`yuansp-source-authoring`）**
  - 开箱即用的 AI Agent 技能包，帮助开发者通过一句话让 AI 自动分析自建站或合法授权媒体接口，生成 `.ysp.json` 单文件并运行内置沙盒校验脚本完成 5 步实测验证。

---

## 下载与安装

前往 **[GitHub Releases 最新版本](https://github.com/ctop007/yuansp/releases/latest)** 下载正式签名安装包：

- **Android 安装包**：`yuansp-v3.1-release.apk`（`applicationId: com.tiwei.yuansp`，`versionName: 3.1`，支持直接覆盖升级安装旧版）
- **AI 写源 Skill 压缩包**：`yuansp-source-authoring-skill.zip`（内含规范文档、中文使用说明与自动化验证工具）
- 下载后建议对照同页面发布的 `SHA256SUMS.txt` 校验文件完整性。

---

## AI 自动编写扩展源 Skill（`yuansp-source-authoring`）

本仓库内置了完整的 AI 写源技能包，位于 [`skills/yuansp-source-authoring/`](skills/yuansp-source-authoring/)。详细安装、提示词模板与调试指引请直接阅读：

- **[Skill 完整中文使用说明（README.md）](skills/yuansp-source-authoring/README.md)**
- **[AI 写源规范原文件（SKILL.md）](skills/yuansp-source-authoring/SKILL.md)**

### 快速上手

1. **安装 Skill**：从 [Releases](https://github.com/ctop007/yuansp/releases/latest) 下载 `yuansp-source-authoring-skill.zip` 解压，或直接复制本仓库 [`skills/yuansp-source-authoring`](skills/yuansp-source-authoring/) 目录到你的 AI 客户端技能目录（如 Claude Code 的 `~/.claude/skills/` 或通用 Agent 的 `~/.agents/skills/`）。
2. **向 AI 发送指令**：直接对你的 AI 助手说：
   > 请使用 `yuansp-source-authoring` Skill，为我的自建/开源站点 `https://example.com/` 编写猿视频可用的 `.ysp.json` 解析源，并用 `validate_source.mjs` 验证全部 5 项测试。
3. **本机沙盒一键验收**（需 Node.js 18+，零额外依赖）：
   ```bash
   node skills/yuansp-source-authoring/scripts/validate_source.mjs ./my_source.ysp.json
   ```
4. **添加到手机 App**：将验证通过的 `.ysp.json` 放入手机系统 **`Download/`** 目录，打开猿视频 App → 首页右上角 **`···`** → **`视频源`** → 底部 **`JS 脚本` / `JSON 解析`** → **`扫描视频源`** 即可识别导入。

---

## 仓库目录结构

```text
yuansp/
├── app/                              # Flutter 五端主应用（Android / iOS / macOS / Windows / Linux）
├── packages/
│   ├── ysp_protocol/                 # YSP-v2 协议数据模型、SemVer 与校验器
│   ├── ysp_proxy/                    # 纯 Dart 本地 HTTP Range 代理与 AES/XOR 解密网关
│   └── ysp_engine/                   # 多协议媒体执行引擎、离线批量下载器与 DLNA 投屏服务
├── skills/
│   └── yuansp-source-authoring/      # AI 自动写源 Skill 规范、中文说明与 Node 校验脚本
├── sources/                          # 协议 JSON Schema、合规开源演示模板与索引工具
├── web/                              # 可选静态源工坊与布局预览前端
├── server/                           # 可选 Cloudflare Worker 边缘加速模板
└── docs/                             # 架构设计、协议规范与多端构建文档
```

更多工程技术文档见 [`docs/`](docs/)：
- [系统架构设计（ARCHITECTURE.md）](docs/ARCHITECTURE.md)
- [YSP-v2 协议规范（PROTOCOL_V2.md）](docs/PROTOCOL_V2.md)
- [扩展源开发指南（SOURCE_AUTHORING.md）](docs/SOURCE_AUTHORING.md)
- [多端编译与签名指南（MULTIPLATFORM_BUILD.md）](docs/MULTIPLATFORM_BUILD.md)

---

## 从源码构建

### 1. 环境准备

- **Flutter**：`3.24+`（推荐稳定版通道，含对应 Dart SDK）
- **Android**：Android SDK（API 24+，编译 SDK 36）与 JDK 17+
- **Node.js**（可选，用于运行 `validate_source.mjs` 或 `sources` 索引校验）：`18+`

### 2. 运行全部单元测试与静态检查

```bash
# 1. 核心 Dart 包检查与测试
for pkg in ysp_protocol ysp_proxy ysp_engine; do
  (cd packages/$pkg && dart pub get && dart analyze && dart test)
done

# 2. 示例清单一致性检查
(cd sources && node tools/build_registry.mjs --check)

# 3. Flutter 主应用分析与测试
cd app && flutter pub get && dart analyze && flutter test
```

### 3. 构建 Android 发行版 APK

未配置自定义签名时，默认使用调试签名即可直接构建体验包；若需配置正式签名，请在 `app/android/` 下创建受 `.gitignore` 忽略的 `key.properties` 文件：

```properties
storeFile=/path/to/your/release.jks
storePassword=你的密钥库密码
keyAlias=你的Key别名
keyPassword=你的Key密码
```

随后执行：

```bash
cd app
flutter build apk --release
```

生成的安装包位于 `app/build/app/outputs/flutter-apk/app-release.apk`。iOS / macOS / Windows 多端构建命令详见 [多端构建指南](docs/MULTIPLATFORM_BUILD.md)。

---

## 开源协议与免责声明

- 本项目基于 [MIT License](LICENSE) 开源发布。
- 本项目仅作为本地媒体播放工具与个人网络存储/开源协议研究框架。开发者不提供、不托管亦不认可任何未经授权的受版权保护媒体源；使用者导入或编写的任何第三方解析配置及所访问内容，其合法性与合规责任均由使用者及配置作者自行承担。
