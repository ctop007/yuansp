# YSP-v2 视频源编写实战与调试排错教程

本指南从零开始，带您手把手编写 **Catalog 片单源**、**MacCMS v10 采集源**、**Rule 声明式抓取源** 以及 **YSP-v2 异步 JS 沙盒脚本源**，并介绍如何在 Web 源工坊与猿视频客户端中调试排错。

> **合规提醒**：编写与分享任何源时请务必遵守所在国家/地区法律法规，仅引用合法公开授权流或自建媒体库。以下实战示例均采用国际开源电影测试流或无害占位域名 `https://example-cms.org`、`https://example-site.org`。

---

## 0. 如何选择正确的引擎类型？

1. **手里只有几个直链电影、公开直播频道或 M3U 文件**：选 `catalog`（零代码，直接写 JSON 或指向 `.m3u` URL）。
2. **目标站点提供了标准苹果 CMS v10 采集 JSON 接口**：选 `cms`（只需填 `apiBase`）。
3. **需要从网页 HTML 或非标准 JSON 接口抓取内容，但不想维护 JS 代码**：选 `rule`（CSS / JSONPath / Regex 纯配置化提取）。
4. **网站存在复杂签名算法、多路竞速或加密接口**：选 `js`（QuickJS / JSC 异步沙盒脚本）。

---

## 1. 实战一：编写 Catalog 零代码片单源

新建文件 `my-cinema.ysp.json`，放入公开开源电影条目（支持点击直接播放与多线路详情）：

```json
{
  "id": "demo.my.cinema",
  "name": "我的开源家庭影院",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "author": "your-name",
  "description": "演示纯 JSON 零代码编写多分类、多线路开源片单源。",
  "tags": ["开源", "测试流"],
  "nsfw": false,
  "engineType": "catalog",
  "capabilities": ["home", "search", "detail", "play", "download"],
  "config": {
    "sections": [
      {
        "id": "open_movies",
        "title": "精选开源电影",
        "layoutHint": "posterGrid",
        "items": [
          {
            "id": "bbb",
            "sourceId": "demo.my.cinema",
            "title": "大雄兔 Big Buck Bunny",
            "subtitle": "HLS + MP4 双线路",
            "cover": {
              "url": "https://peach.blender.org/wp-content/uploads/title_anouncement.jpg"
            },
            "badge": "1080P",
            "score": "9.6",
            "detailTarget": {
              "type": "detail",
              "id": "bbb",
              "title": "大雄兔 Big Buck Bunny"
            }
          }
        ]
      }
    ],
    "details": {
      "bbb": {
        "id": "bbb",
        "sourceId": "demo.my.cinema",
        "title": "大雄兔 Big Buck Bunny",
        "cover": {
          "url": "https://peach.blender.org/wp-content/uploads/title_anouncement.jpg"
        },
        "summary": "Blender Foundation CC-BY 开源动画短片。",
        "routes": [
          {
            "id": "hls_line",
            "name": "Mux HLS 自适应",
            "episodes": [
              {
                "id": "bbb_hls",
                "title": "正片（HLS）",
                "index": 0,
                "stream": {
                  "url": "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
                  "format": "hls",
                  "quality": "1080P"
                }
              }
            ]
          },
          {
            "id": "mp4_line",
            "name": "W3C MP4 直连",
            "episodes": [
              {
                "id": "bbb_mp4",
                "title": "正片（MP4）",
                "index": 0,
                "stream": {
                  "url": "https://media.w3.org/2010/05/bunny/movie.mp4",
                  "format": "mp4",
                  "quality": "720P"
                }
              }
            ]
          }
        ]
      }
    }
  }
}
```

> 若已有现成远程 `.m3u` 或 `.json` 清单，只需简化为：
> `"config": { "m3uUrl": "https://example-site.org/playlist.m3u" }`

---

## 2. 实战二：编写 MacCMS v10 采集源

只需明确接口基础路径 `apiBase`，并按需过滤不需要的线路名称：

```json
{
  "id": "example.maccms.vod",
  "name": "示例站点（MacCMS v10）",
  "version": "1.0.0",
  "protocolVersion": "2.0",
  "author": "your-name",
  "description": "对接自有合规苹果 CMS v10 API 接口。",
  "nsfw": false,
  "engineType": "cms",
  "capabilities": ["home", "search", "filter", "detail", "play"],
  "config": {
    "apiBase": "https://example-cms.org/api.php/provide/vod/",
    "defaultParams": { "ac": "detail" },
    "searchSupport": true,
    "timeoutMs": 15000,
    "userAgent": "YuanSP/2.0",
    "routeFilter": {
      "preferHls": true,
      "exclude": ["无效外链"]
    }
  }
}
```

---

## 3. 实战三：编写声明式 Rule 抓取源

声明式规则支持三类提取器任意混搭：
- `jsonpath`：适用于 JSON 接口（如 `$.data.list[*]`）
- `css`：适用于 HTML 文档（通过 `selector` 定位节点、`attr` 取属性，可选再叠加 `regex` 裁剪）
- `regex`：适用于提取内嵌 JSON 变量或脚本文本

常见模板片段（完整可参考 `sources/demos/declarative-rule-template.ysp.json`）：

```json
"home": {
  "request": { "url": "https://example-site.org/api/home", "method": "GET" },
  "layoutHint": "posterGrid",
  "list": { "mode": "jsonpath", "selector": "$.items[*]" },
  "fields": {
    "id": { "mode": "jsonpath", "selector": "$.id" },
    "title": { "mode": "jsonpath", "selector": "$.title" },
    "cover": { "mode": "jsonpath", "selector": "$.poster" }
  },
  "decrypt": {
    "algorithm": "xor",
    "key": "your-xor-key",
    "byteLength": 64,
    "headerMagicCheck": true
  }
}
```

> **提示**：开启 `headerMagicCheck: true` 后，即使某些旧图已换成明文 PNG/JPG，本地代理也会自动跳过解密直接透传，防止图片花屏。

---

## 4. 实战四：编写 YSP-v2 异步 JS 沙盒脚本源

YSP-v2 沙盒注入了全局 `ysp` 异步宿主对象，彻底替代旧版阻塞同步调用：
- `await ysp.httpGet(url, options)`：发起 HTTP GET 请求，返回响应文本。
- `await ysp.httpPost(url, body, options)`：发起 HTTP POST 请求。
- `await ysp.httpRace(urls, options)`：同时竞速请求多个镜像/CDN URL，谁先成功返回谁。
- `await ysp.crypto.md5 / sha256 / aesDecrypt`：在原生层高速计算摘要或对称解密。
- `await ysp.kvGet(key)` / `await ysp.kvSet(key, value)`：按当前 `sourceId` 隔离存储 Cookie、Token 等状态。

标准导出函数签名（所有函数均为 `async`）：
1. `loadHomeTabs()` -> 返回 `CategoryTab[]`
2. `loadSectionPage(target, page, pageSize, filters)` -> 返回 `ContentPage`
3. `search(keyword, page, filters)` -> 返回 `ContentPage`
4. `loadVideoDetail(target)` -> 返回 `VideoDetail`
5. `resolvePlayStream(episodeId, existing)` -> 返回 `PlayableStream`
6. `loadCreatorProfile(creatorId)` -> 返回 `CreatorProfile`（可选）
7. `loadDanmaku(url)` -> 返回 `DanmakuItem[]`（可选）

完整实战模板请直接查阅 [script-js-v2-template.ysp.json](file:///Volumes/项目备份/体唯科技存档/projects/yuansp_261206/sources/demos/script-js-v2-template.ysp.json)。

---

## 5. IDE 智能提示与四步排错指南

### 5.1 在 VS Code 中启用 Schema 自动补全与错误红线

在您的 `.ysp.json` 文件首层添加 `$schema` 指向 `sources/schema/source.schema.json`，或直接将该文件放在含 `sources/schema/` 的工作区内，即可在编辑时获得字段说明与枚举提示。

### 5.2 调试排错工作流

1. **Web 在线源工坊实时核验**：打开 `web/` 静态站点的 **YSP-v2 源工坊**，将 JSON 粘贴到右侧编辑器，立即检出 `id` 正则、SemVer、`engineType` 必填配置等错误。
2. **CLI 索引自检**：将源放入仓库 `demos/` 后运行 `cd sources && node tools/build_registry.mjs`，工具会校验嵌套 URL 与合规红线。
3. **客户端免保存沙盒试运行**：在猿视频 App 内打开「源编辑器 -> 免保存试运行」，无需污染本地源列表即可直接预览首页卡片与详情播放效果。
4. **查看 `SourceLogs` 实时日志与错误码**：
   - `networkTimeout`：检查站点连通性、适当增大 `timeoutMs` 或测试 `ysp.httpRace`。
   - `checksumMismatch`：远程仓库修改了 `.ysp.json` 但未重新运行 `build_registry.mjs` 更新 `index.json` 的 `sha256`。
   - `parseError`：核对 CSS Selector 或 JSONPath 表达式，检查站点是否需要补充 `headers.Referer` / `User-Agent`。
   - `scriptTimeout`：排查 JS 脚本中是否存在死循环或未 `await` 的递归调用。
