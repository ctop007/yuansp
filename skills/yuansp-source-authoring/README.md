# 猿视频（YuanSP）AI 自动写源 Skill 使用说明

`yuansp-source-authoring` 是专为 **猿视频（YuanSP）** 打造的 AI Agent 技能包（Skill）。加载本 Skill 后，常见 AI 编程助手或个人 Agent 可以自动完成目标网站侦察、提取防盗链请求头、配置 AES/XOR 加密封面解码参数、生成符合 YSP-v2 QuickJS-NG 沙盒规范的单文件 `.ysp.json` 扩展源，并自动调用内置沙盒工具完成 5 项全链路实测校验。

---

## 一、Skill 目录结构

```text
yuansp-source-authoring/
├── SKILL.md                      # AI 核心指令规范（5 步侦察法、QuickJS-NG 契约、加密解码格式）
├── README.md                     # 本使用说明文档
└── scripts/
    └── validate_source.mjs       # 零依赖 Node.js 离线沙盒全链路验证脚本（Node 18+）
```

---

## 二、安装方式（3 选 1）

### 方式一：从 GitHub Releases 下载独立压缩包（推荐）

前往 [GitHub Releases](https://github.com/ctop007/yuansp/releases/latest) 下载 `yuansp-source-authoring-skill.zip`，解压得到完整的 `yuansp-source-authoring/` 文件夹，再按下方兼容表放入您使用的 AI 工具目录即可。

### 方式二：克隆本仓库直接复制

```bash
git clone https://github.com/ctop007/yuansp.git
cp -r yuansp/skills/yuansp-source-authoring ~/.claude/skills/
```

### 方式三：各主流 AI 客户端放置路径一览

| AI 客户端 / 平台 | 推荐全局或项目安装路径 | 加载 / 触发方式 |
| --- | --- | --- |
| **Claude Code** | `~/.claude/skills/yuansp-source-authoring/`（或项目下 `.claude/skills/`） | 重启或新开会话后自动识别，提及网址即可触发 |
| **Codex CLI / OpenClaw / 通用 Agent Skills** | `~/.agents/skills/yuansp-source-authoring/` | 新会话自动发现 Skill 描述并按需加载 |
| **Antigravity / Magpie** | 复制到用户 `skills/yuansp-source-authoring/` 目录 | 对话中提及“做成猿视频源”自动加载 `SKILL.md` |
| **Cursor / Windsurf / Trae / GitHub Copilot** | 放在项目内 `skills/yuansp-source-authoring/` | 在对话中通过 `@SKILL.md` 引用后下达指令 |

---

## 三、使用方法与对话提示词示例

安装或引用本 Skill 后，只需要把您拥有合法授权或自建的视频/短剧站点 URL 发给 AI。

### 示例 1：为自建/开源站点生成全新解析源

> 请使用 `yuansp-source-authoring` Skill，帮我把这个网站解析成猿视频可用的 `.ysp.json` 源并保存到桌面或当前目录，并用 `validate_source.mjs` 跑通全部 5 项测试：`https://example.com/`

AI 将自动按以下流程执行：
1. 分析首页、分类、分页、详情、多集接口、播放流 API 及所需 `Referer` / `Origin` / Token 请求头；
2. 排查封面图片是否加密（若存在 AES-CBC / AES-ECB / XOR 加密则自动生成 `MediaDecryptSpec`）；
3. 输出单文件自包含 `.ysp.json`（内部严格遵守 QuickJS-NG 无浏览器全局变量限制）；
4. 调用 `scripts/validate_source.mjs` 完成实网全链路校验。

### 示例 2：修复已失效或封面无法显示的源

> 这个 `.ysp.json` 源最近播放报错 / 封面解密失败，请参考 `yuansp-source-authoring` Skill 的规范抓包排查原因，修复脚本后重新用 `validate_source.mjs` 验证通过。

---

## 四、手动运行本地沙盒自检

生成 `.ysp.json` 后，您也可以随时在本机手动运行校验脚本（需要 **Node.js 18+**，零第三方 npm 依赖）：

```bash
node skills/yuansp-source-authoring/scripts/validate_source.mjs ./my_source.ysp.json 搜索关键词
```

若您的网络环境需要通过本地 HTTP 代理访问目标站点，可附带代理环境变量：

```bash
NODE_USE_ENV_PROXY=1 HTTPS_PROXY=http://127.0.0.1:端口 \
  node skills/yuansp-source-authoring/scripts/validate_source.mjs ./my_source.ysp.json
```

脚本会依次输出并校验以下 **5 项硬性指标**：
1. `[1/5]` `getHomeTabs()` 返回非空分类列表；
2. `[2/5]` `getSectionPage()` 首屏与第 2 页分页正常；
3. `[3/5]` 拉取首条封面并按 `decrypt` 规则解密后验证合法图片魔数（JPEG / PNG / WEBP / GIF）；
4. `[4/5]` `search()` 与 `getVideoDetail()` 返回有效剧集列表；
5. `[5/5]` `resolvePlayStream()` 返回真实地址且携带指定请求头请求返回 `HTTP 200`（M3U8 需含 `#EXTM3U`）。

---

## 五、导入到猿视频（YuanSP）App

> 为确保纯粹的本地播放器体验，猿视频 App **不提供任何线上源商店或网址拉取导入功能**，所有自定义解析配置文件均需用户自行放在设备本地目录后扫描添加。

1. **放入下载目录**：将校验通过的 `<source>.ysp.json`（或 `.js`）通过系统浏览器、电脑传文件、AirDrop 或 `adb push` 存放在手机系统 **`Download/`（下载）目录**。
2. **打开视频源中心**：启动猿视频 App，点击首页右上角 **`···`** 菜单，选择 **`视频源`**。
3. **进入高级扩展扫描**：滑到底部高级扩展，选择 **`JS 脚本`** 或 **`JSON 解析`**，点击 **`扫描视频源`**（也可点击左下角「其他目录」手动浏览文件）。
4. **预览试运行与确认添加**：勾选识别出的文件直接添加，或点进条目使用「配置预览 / 免保存试运行」确认封面与播放正常后再点击添加。
5. **开始使用**：返回首页，在顶部来源胶囊栏点击新增的来源名称即可切换使用。

---

## 六、合规与免责声明

- 本 Skill 仅作为开源播放器格式转换与个人私有媒体/合法授权站点适配工具，不包含、不内置、亦不分发任何具体网站解析源。
- 使用者应严格遵守所在地区法律法规及目标站点服务条款，仅将本 Skill 用于自建服务、个人 NAS/CMS 媒体库或已获明确授权的开放资源。
