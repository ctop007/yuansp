#!/usr/bin/env node
/**
 * 猿视频（YuanSP）YSP-v2 JS 扩展源离线沙盒全链路验证工具。
 *
 * 功能：
 * 1. 校验源文件基础 Schema 字段与 scriptCode 完整性；
 * 2. 在隔离 vm 上下文中挂载与 Flutter App 一致的 ysp.* 宿主能力；
 * 3. 依次实测 getHomeTabs、getSectionPage（含翻页）、search、getVideoDetail 与 resolvePlayStream；
 * 4. 实测下载首张封面并按 MediaDecryptSpec 解密核验图片魔数（JPEG/PNG/WEBP/GIF）；
 * 5. 实测使用返回的 headers 请求真实播放地址（确认返回 HTTP 200 与 #EXTM3U / 媒体内容）。
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

/** 从命令行读取目标文件路径与可选搜索关键词 */
const fileArg = process.argv[2];
const keywordArg = process.argv[3] || '短剧';

if (!fileArg) {
  console.error('用法：node validate_source.mjs <源文件路径.ysp.json> [测试搜索词]');
  process.exit(1);
}

const absPath = path.resolve(fileArg);
if (!fs.existsSync(absPath)) {
  console.error(`错误：找不到源文件 ${absPath}`);
  process.exit(1);
}

const rawText = fs.readFileSync(absPath, 'utf-8');
let manifest;
try {
  manifest = JSON.parse(rawText);
} catch (err) {
  console.error(`错误：JSON 解析失败：${err.message}`);
  process.exit(1);
}

const defaultHeaders = {
  'User-Agent':
    (manifest.headers && manifest.headers['User-Agent']) ||
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1',
  ...(manifest.headers || {}),
};

/** 模拟本地源隔离 KV 存储 */
const kvMemory = new Map();

/** 对响应头键做规范化合并 */
function mergeHeaders(extra) {
  return {
    ...defaultHeaders,
    ...(extra && typeof extra === 'object' ? extra : {}),
  };
}

/** 模拟 ysp.* HTTP 请求 */
async function performHttp(method, url, body, extraHeaders) {
  try {
    const headers = mergeHeaders(extraHeaders);
    const options = { method, headers };
    if (method !== 'GET' && method !== 'HEAD' && body !== undefined && body !== null) {
      options.body = typeof body === 'string' ? body : JSON.stringify(body);
    }
    const resp = await fetch(String(url), options);
    const respText = await resp.text();
    const respHeaders = {};
    resp.headers.forEach((v, k) => {
      respHeaders[k] = v;
    });
    return {
      statusCode: resp.status,
      headers: respHeaders,
      body: respText,
    };
  } catch (err) {
    return {
      statusCode: -1,
      headers: {},
      body: '',
      error: String(err && err.message ? err.message : err),
    };
  }
}

/** 检查常见图片文件头魔数 */
function detectImageMime(buf) {
  if (!buf || buf.length < 12) return null;
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'image/jpeg';
  if (buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) return 'image/png';
  if (buf[0] === 0x47 && buf[1] === 0x49 && buf[2] === 0x46 && buf[3] === 0x38) return 'image/gif';
  if (
    buf[0] === 0x52 &&
    buf[1] === 0x49 &&
    buf[2] === 0x46 &&
    buf[3] === 0x46 &&
    buf[8] === 0x57 &&
    buf[9] === 0x45 &&
    buf[10] === 0x42 &&
    buf[11] === 0x50
  ) {
    return 'image/webp';
  }
  return null;
}

/** 按与 ysp_proxy 完全一致的逻辑解密媒体字节 */
function decryptMediaBytes(sourceBytes, spec) {
  if (!spec || !spec.algorithm || spec.algorithm === 'none') {
    return sourceBytes;
  }
  if (spec.headerMagicCheck !== false && detectImageMime(sourceBytes)) {
    return sourceBytes;
  }
  const algo = String(spec.algorithm).toLowerCase();
  if (algo === 'xor') {
    const keyBuf = Buffer.from(String(spec.key || ''), 'utf-8');
    const out = Buffer.allocUnsafe(sourceBytes.length);
    for (let i = 0; i < sourceBytes.length; i++) {
      out[i] = sourceBytes[i] ^ keyBuf[i % keyBuf.length];
    }
    return out;
  }
  const keyBuf = Buffer.from(String(spec.key || ''), 'utf-8');
  const ivBuf = algo.includes('ecb')
    ? Buffer.alloc(0)
    : Buffer.from(String(spec.iv || ''), 'utf-8');
  const algName =
    keyBuf.length === 32
      ? algo.includes('ecb')
        ? 'aes-256-ecb'
        : 'aes-256-cbc'
      : algo.includes('ecb')
      ? 'aes-128-ecb'
      : 'aes-128-cbc';

  // 先尝试标准 PKCS7 解密，失败则回退到 NoPadding（补零对齐并截断回原长度）
  try {
    const decipher = crypto.createDecipheriv(algName, keyBuf, ivBuf);
    return Buffer.concat([decipher.update(sourceBytes), decipher.final()]);
  } catch (_) {
    const alignedLen = (sourceBytes.length + 15) & ~15;
    const padded =
      alignedLen === sourceBytes.length
        ? sourceBytes
        : Buffer.concat([sourceBytes, Buffer.alloc(alignedLen - sourceBytes.length)]);
    const decipher = crypto.createDecipheriv(algName, keyBuf, ivBuf);
    decipher.setAutoPadding(false);
    const out = Buffer.concat([decipher.update(padded), decipher.final()]);
    return out.subarray(0, sourceBytes.length);
  }
}

/** 主验证流程 */
async function main() {
  console.log(`开始校验源文件：${manifest.name || '(未命名)'} [${manifest.id}] v${manifest.version}`);

  if (!manifest.id || !manifest.name || manifest.engineType !== 'js' || !manifest.scriptCode) {
    throw new Error('清单缺少必要字段（id / name / engineType="js" / scriptCode）');
  }

  // 构建与 QuickJS 沙盒等价的最小全局环境
  const sandbox = {
    console,
    JSON,
    Math,
    Date,
    RegExp,
    Array,
    Object,
    String,
    Number,
    Boolean,
    Promise,
    parseInt,
    parseFloat,
    isNaN,
    encodeURIComponent,
    decodeURIComponent,
    ysp: {
      httpGet: (url, headers) => performHttp('GET', url, null, headers),
      httpPostJson: (url, body, headers) =>
        performHttp('POST', url, body === undefined ? '{}' : body, {
          'Content-Type': 'application/json',
          ...(headers || {}),
        }),
      httpPostForm: (url, form, headers) =>
        performHttp(
          'POST',
          url,
          new URLSearchParams(form || {}).toString(),
          {
            'Content-Type': 'application/x-www-form-urlencoded',
            ...(headers || {}),
          }
        ),
      httpRace: async (urls) => (Array.isArray(urls) && urls[0]) || '',
      kvGet: async (k) => kvMemory.get(String(k)) || '',
      kvSet: async (k, v) => {
        kvMemory.set(String(k), String(v ?? ''));
        return 'ok';
      },
      crypto: {
        md5: async (t) => crypto.createHash('md5').update(String(t)).digest('hex'),
        base64Encode: async (t) => Buffer.from(String(t), 'utf-8').toString('base64'),
        base64Decode: async (t) => Buffer.from(String(t), 'base64').toString('utf-8'),
      },
      log: (lvl, msg) => console.log(`  [源日志:${lvl}] ${msg}`),
    },
  };
  sandbox.globalThis = sandbox;

  const ctx = vm.createContext(sandbox);
  vm.runInContext(manifest.scriptCode, ctx, { filename: path.basename(absPath) });

  // 1. 验证首页分类标签
  console.log('\n[1/5] 测试 getHomeTabs() ...');
  const tabs = await ctx.getHomeTabs();
  if (!Array.isArray(tabs) || tabs.length === 0) {
    throw new Error('getHomeTabs() 必须返回非空分类数组');
  }
  console.log(
    `  通过：共返回 ${tabs.length} 个分类 -> ${tabs.map((t) => t.title).join(' | ')}`
  );

  // 2. 验证首页及第二页分页
  console.log('\n[2/5] 测试 getSectionPage() 及分页 ...');
  const target1 = tabs.length > 1 ? tabs[1].target : tabs[0].target;
  const page1 = await ctx.getSectionPage(JSON.stringify(target1), 1, 30, '{}');
  const items1 = (page1.sections || []).flatMap((s) => s.items || []);
  if (items1.length === 0) {
    throw new Error('首屏列表 items 为空');
  }
  console.log(
    `  第 1 页返回 ${items1.length} 条（hasMore=${page1.hasMore}），首条：「${items1[0].title}」`
  );
  if (page1.hasMore) {
    const page2 = await ctx.getSectionPage(JSON.stringify(target1), 2, 30, '{}');
    const items2 = (page2.sections || []).flatMap((s) => s.items || []);
    console.log(`  第 2 页返回 ${items2.length} 条，首条：「${items2[0]?.title || '无'}」`);
  }

  // 3. 验证封面加密参数与实际可解码图片魔数
  console.log('\n[3/5] 校验首条加密封面拉取与解密还原 ...');
  const firstCover = items1[0].cover;
  if (!firstCover || !firstCover.url) {
    throw new Error('首条条目缺少封面地址 cover.url');
  }
  const imgResp = await fetch(firstCover.url, {
    headers: mergeHeaders(firstCover.headers),
  });
  if (!imgResp.ok) {
    throw new Error(`封面请求失败：HTTP ${imgResp.status}`);
  }
  const rawImgBuf = Buffer.from(await imgResp.arrayBuffer());
  const plainImgBuf = decryptMediaBytes(rawImgBuf, firstCover.decrypt);
  const detectedMime = detectImageMime(plainImgBuf);
  if (!detectedMime) {
    throw new Error(
      `封面解密后仍非合法图片格式（前8字节 hex=${plainImgBuf.subarray(0, 8).toString('hex')}）`
    );
  }
  console.log(
    `  通过：封面 ${rawImgBuf.length} bytes -> 解密为 ${detectedMime}（${plainImgBuf.length} bytes）`
  );

  // 4. 验证搜索与详情选集（强制要求 getVideoDetail 以匹配 ScriptJsExecutor）
  console.log(`\n[4/5] 测试 search("${keywordArg}") 与 getVideoDetail() ...`);
  const searchRes = await ctx.search(keywordArg, 1, '{}');
  const searchItems = (searchRes.sections || []).flatMap((s) => s.items || []);
  console.log(`  搜索返回 ${searchItems.length} 条结果`);

  if (typeof ctx.getVideoDetail !== 'function') {
    throw new Error('缺少必需的导出函数 getVideoDetail(targetJson)');
  }
  const probeItem = items1[0];
  const detail = await ctx.getVideoDetail(JSON.stringify(probeItem.detailTarget || { id: probeItem.id }));
  const episodes = (detail.routes && detail.routes[0] && detail.routes[0].episodes) || [];
  if (episodes.length === 0) {
    throw new Error(`详情页 getVideoDetail() 未解析出任何选集（id=${probeItem.id}）`);
  }
  console.log(
    `  详情「${detail.title}」通过：共 ${episodes.length} 集（首集：${episodes[0].title} -> ${episodes[0].id}）`
  );

  // 5. 验证播放流解析（强制要求 resolvePlayStream 以匹配 ScriptJsExecutor）
  console.log('\n[5/5] 测试 resolvePlayStream() 与真实流可访性 ...');
  if (typeof ctx.resolvePlayStream !== 'function') {
    throw new Error('缺少必需的导出函数 resolvePlayStream(episodeId, existingJson)');
  }
  const stream = await ctx.resolvePlayStream(episodes[0].id, null);
  if (!stream || !stream.url) {
    throw new Error('resolvePlayUrl() 未返回有效流地址');
  }
  console.log(`  解析出播放流 [${stream.format || 'auto'}]: ${stream.url.slice(0, 96)}...`);
  const streamResp = await fetch(stream.url, {
    headers: mergeHeaders(stream.headers),
  });
  if (!streamResp.ok) {
    throw new Error(`播放流请求失败：HTTP ${streamResp.status}`);
  }
  const streamHead = (await streamResp.text()).slice(0, 120);
  if (stream.url.includes('.m3u8') && !streamHead.includes('#EXTM3U')) {
    throw new Error(`M3U8 响应不包含 #EXTM3U 标志：${streamHead}`);
  }
  console.log(`  通过：播放流返回 HTTP ${streamResp.status}（首行：${streamHead.split(/\r?\n/)[0]}）`);
  console.log('\n全部 5 项源协议与实机播放校验均已通过！');
}

main().catch((err) => {
  console.error(`\n[校验失败] ${err.message || err}`);
  process.exit(1);
});
