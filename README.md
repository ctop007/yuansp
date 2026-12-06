# 猿视频（YuanSP）— 极简全平台本地短视频播放器与可拓展解析源框架

> **声明**：本项目为纯粹的本地开源视频播放器框架，客户端启动零内置任何线上源、商业广告、数据埋点或私有后端。所有扩展解析源均由用户自行下载到设备系统 `Download/` 目录后离线扫描导入。

## 核心定位与特性

- **极简本地播放器为主**：冷启动默认直达「本地视频」主屏，自动扫描设备媒体库与手动文件，点击即以现代短视频上下滑手势沉浸连刷。
- **纯本地下载目录扫码导入源**：App 内不提供线上源商店、URL 远程拉取或远端仓库订阅；点击「源 → 扫描导入」仅检索设备 `Download/` 目录中的 `.ysp.json` / `.json` / `.js` 解析源，支持源码查看、免保存沙盒试运行与导入。
- **Studio 亮暗双主题与极简 3-Tab 结构**：顶层精简为「本地 / 源 / 我的」，提供 Pure Studio Light 浅色与 Obsidian Cinema Dark 深色模式；全端一套 Flutter 代码自适应手机、平板与桌面端。
- **强大扩展源引擎与透明解密网关**：内置 `catalog` / `cms` / `rule` / `js`（QuickJS-NG）/ `legacyJsV1` 五轨引擎与纯 Dart 本地媒体代理，原生支持防盗链请求头透传、AES-CBC（PKCS7 / NoPadding）/ ECB / XOR 封面图与分片透明解密、M3U8 离线缓存与 DLNA 投屏。
- **附带 AI 写源 Skill（`yuansp-source-authoring`）**：内置端到端逆向解析指南与 Node 沙盒验证脚本，指导 AI 将任意视频或短剧站点快速转换为可导入的 `.ysp.json` 解析源。

## 仓库结构

- `app/`：Flutter 跨端主应用（极简 3-Tab UI、本地存储原生扫描通道、Drift 持久化、QuickJS-NG 沙盒与 `media_kit` 播放内核）
- `packages/ysp_protocol/`：YSP-v2 协议数据模型、SemVer、错误码体系与校验器
- `packages/ysp_proxy/`：纯 Dart 本地媒体代理网关（支持 Range 206、M3U8 改写、AES/XOR PKCS7 与 NoPadding 实时解密）
- `packages/ysp_engine/`：五轨源执行引擎、M3U8/MP4 离线下载器及 DLNA 投屏服务
- `skills/yuansp-source-authoring/`：网站解析为猿视频扩展源的 AI Skill 规范与自动化校验脚本（`scripts/validate_source.mjs`）
- `sources/`：协议 JSON Schema、合规示例模板与校验构建脚本
- `web/` 与 `server/`：可选静态页面与 Cloudflare Worker 边缘加速模板
- `docs/`：架构、协议、源编写、GitHub 分发与多端构建文档

## 快速开始

### 1. 运行核心包与主应用测试

```bash
# 核心 Dart 包分析与单元测试
for pkg in ysp_protocol ysp_proxy ysp_engine; do
  (cd packages/$pkg && dart analyze && dart test)
done

# 主应用分析与 Widget/备份测试
cd app && dart analyze && flutter test

# 构建 Android Debug APK
flutter build apk --debug
```

### 2. 验证自定义解析源（AI Skill 校验脚本）

```bash
NODE_USE_ENV_PROXY=1 node skills/yuansp-source-authoring/scripts/validate_source.mjs ~/Downloads/<source>.ysp.json
```

验证通过后，将 `.ysp.json` 文件放入手机 `Download/` 下载目录，在 App 内进入 **「源 → 扫描导入」** 即可识别导入。

## 开源协议与免责声明

- 本项目基于 [MIT License](LICENSE) 开源发布。
- 本项目仅作为本地媒体播放器与技术研究框架，不包含或分发任何受版权保护的第三方音视频资源；用户自行下载导入的扩展源合法性与合规性由使用者及对应源作者自行承担。
