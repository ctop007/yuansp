# 猿视频（YuanSP）可选 GitHub 边缘加速代理模板

> **重要声明**：本 Cloudflare Worker **完全属于可选项**。  
> **即使您不部署本组件，猿视频客户端依然可以 100% 正常工作**——App 默认支持直连 GitHub，并内置多条社区公共镜像容灾。如果您希望拥有专属、低延迟且免受公共镜像限流的 GitHub Raw / Releases 加速通道，可按本指南 1 分钟免费部署。

## 安全与边界设计

为防止代理服务被滥用为开放跳板（SSRF），`src/worker.js` 内建了严格的零信任边界：

1. **严格白名单域名**：仅允许代理以下 4 个官方域名，其余任何域名或内网 IP 均直接返回 `403`：
   - `raw.githubusercontent.com`（源清单与脚本文件）
   - `github.com`（仓库页与 Release 跳转）
   - `api.github.com`（GitHub Releases 版本检查）
   - `objects.githubusercontent.com`（安装包下载直链）
2. **重定向前置复核**：采用 `redirect: 'manual'` 并对每一跳 `Location` 重复执行白名单检查，杜绝通过 302 跳转绕过限制。
3. **只读方法与请求头清洗**：仅放行 `GET` / `HEAD` / `OPTIONS`，自动剥离 `Cookie` 与敏感头，附加 `CORS` 与边缘缓存策略（API 60s、源清单 300s、Release 资产 86400s）。

## 一键部署步骤

### 前置条件

- 拥有一个免费的 [Cloudflare](https://dash.cloudflare.com/) 账号（Workers 免费版每天提供 100,000 次请求额度，个人日常完全够用）。
- 本机已安装 Node.js（18+）。

### 执行部署

```bash
cd server/cf-github-proxy

# 首次使用需登录 Cloudflare 账号（按终端提示在浏览器授权即可）
npx wrangler login

# 一键发布到 Cloudflare 全球边缘节点
npx wrangler deploy
```

部署成功后，终端会输出类似地址：

```text
https://yuansp-github-proxy.<你的子域>.workers.dev
```

> 提示：若 `*.workers.dev` 在部分网络环境访问不稳定，建议在 Cloudflare 控制台为该 Worker 绑定一个自己的自定义域名（例如 `https://gh.your-domain.com/`）。

## 在猿视频客户端中启用

1. 打开 **猿视频 App** -> **设置** -> **GitHub 镜像与加速设置**；
2. 点击「添加自定义镜像前缀」，填入您刚刚部署的域名（末尾建议保留斜杠 `/`，例如 `https://gh.your-domain.com/`）；
3. 点击「测速」按钮确认往返延迟正常后将其设为首选镜像；
4. 之后无论是刷新 GitHub 源商店、校验源 SHA-256 还是下载 GitHub Releases 安装包，都将自动经由您的专属边缘节点加速。

## 本地联调测试

```bash
cd server/cf-github-proxy
npx wrangler dev

# 新开终端测试健康检查与 Raw 代理（请替换为真实存在的仓库路径）
curl http://127.0.0.1:8787/
curl "http://127.0.0.1:8787/?url=https://raw.githubusercontent.com/octocat/Hello-World/master/README"
```
