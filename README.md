# 猿视频（YuanSP 261206）— 全平台开源模块化视频聚合播放器

> **声明**：本项目为纯粹的本地与社区驱动开源视频聚合播放器框架，不包含任何官方媒体内容、商业广告、数据埋点或私有后台服务。所有数据源、插件、索引仓库与版本更新均通过开放的 GitHub 生态分发。

## 特性亮点

- **全平台响应式支持**：基于 Flutter 打造，一套代码适配 **Android / iOS / Android 平板 / iPad / macOS / Windows**。
- **源与软件主体完全分离（YSP-v2 协议）**：支持 `catalog`（开放片单/M3U）、`cms`（MacCMS v10）、`rule`（声明式 HTML/JSON/Regex 解析）、`js`（QuickJS/JSC 沙盒脚本）以及兼容旧版安卓协议的 `legacyJsV1` 引擎。
- **零私服 GitHub 分发**：源商店订阅、单源更新、SHA-256 完整性校验、镜像加速容灾与软件版本检查全部基于 GitHub Raw / Releases API 实现。
- **双形态全能播放器**：基于 `media_kit`（libmpv）同时提供“长视频多线路详情选集影院”与“抖音式沉浸上下滑短视频流”，支持手势控制、跳过片头片尾、弹幕叠加、本地 HTTP Range 代理、M3U8 离线缓存与纯 Dart DLNA 投屏。

## 仓库结构

- `packages/ysp_protocol/`：YSP-v2 协议数据模型、SemVer、错误码体系与 Schema 校验器
- `packages/ysp_proxy/`：纯 Dart 本地媒体代理网关（支持 Range 206、动态反代、HLS Key 托管与实时解密）
- `packages/ysp_engine/`：五轨源执行引擎（`catalog` / `cms` / `rule` / `js` / `legacyJsV1`）、GitHub 仓库与镜像调度、M3U8/MP4 离线下载器及 DLNA 投屏
- `app/`：Flutter 跨端主应用（基于 Drift 持久化、Riverpod 状态管理、GoRouter 响应式导航与 `media_kit` 播放内核）
- `sources/`：标准 JSON Schema、6+1 个开箱即用的开源合规示例/模板源与仓库索引构建脚本
- `web/`：零后端静态网页前端（官网、源商店浏览器、YSP-v2 可视化编辑器与布局工坊）
- `server/`：可选 Cloudflare Worker 边缘代理加速模板
- `docs/`：架构、协议、源编写、GitHub 分发与多端构建文档

## 快速开始

### 1. 运行核心 Dart 包测试与索引校验

```bash
# 运行核心协议、代理与引擎包静态分析与单元测试
for pkg in ysp_protocol ysp_proxy ysp_engine; do
  (cd packages/$pkg && dart pub get && dart analyze && dart test)
done

# 校验源仓库 SHA-256 完整性与索引一致性
cd sources && node tools/build_registry.mjs --check
```

### 2. 运行与测试 Flutter 主应用

```bash
cd app
flutter pub get
dart analyze
flutter test

# 启动应用（按需选择设备：Android / iOS / macOS / Windows）
flutter run

# 构建 Android Debug APK
flutter build apk --debug
```

### 3. 本地启动源商店与官网前端（`web/`）

```bash
cd web
npm install
npm run dev
# 生产构建（自动同步 sources/ 至静态产物）
npm run build
```

## 文档导航

- [系统总体架构（ARCHITECTURE）](docs/ARCHITECTURE.md)
- [YSP-v2 源协议规范（PROTOCOL_V2）](docs/PROTOCOL_V2.md)
- [数据源编写与加密适配指南（SOURCE_AUTHORING）](docs/SOURCE_AUTHORING.md)
- [GitHub 仓库分发与多镜像容灾（GITHUB_DISTRIBUTION）](docs/GITHUB_DISTRIBUTION.md)
- [五端编译、调试与自动发版（MULTIPLATFORM_BUILD）](docs/MULTIPLATFORM_BUILD.md)

## 开源协议与免责声明

- 本项目基于 [MIT License](LICENSE) 开源发布。
- 本仓库内置演示源仅采用公开合法的开源测试媒体（Blender Open Movies / W3C / Mux / Apple / Shaka 示例流）。开发者不得将本框架用于任何违法违规或侵犯第三方版权的用途，社区第三方源的合规性由各自源维护者独立负责。
