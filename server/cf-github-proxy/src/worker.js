// 猿视频（YuanSP）可选 GitHub 边缘加速代理模板（Cloudflare Workers）
// 功能：仅对 GitHub 官方域名白名单提供 HTTPS 加速代理、CORS 跨域头与边缘缓存，内建防 SSRF 校验。
// 注意：本组件完全可选，即使不部署此 Worker，猿视频客户端也可直连 GitHub 或使用内置公共镜像正常工作。

// 严格域名白名单（仅允许 GitHub 源码、仓库、API 与 Release 资产主机）
const ALLOWED_HOSTS = new Set([
  'raw.githubusercontent.com',
  'github.com',
  'api.github.com',
  'objects.githubusercontent.com',
]);

// 统一 CORS 响应头（支持 Web 源工坊与多端客户端读取元数据）
const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Range, If-None-Match, Accept',
  'Access-Control-Expose-Headers': 'Content-Length, Content-Range, ETag',
};

/**
 * 校验并解析目标 URL，阻断非 HTTPS、端口指定、凭证注入及非白名单域名（防 SSRF）
 */
function parseSafeTargetUrl(rawTarget) {
  if (!rawTarget || typeof rawTarget !== 'string') return null;
  const trimmed = rawTarget.trim();
  if (!trimmed.startsWith('https://')) return null;

  let parsed;
  try {
    parsed = new URL(trimmed);
  } catch {
    return null;
  }

  if (parsed.protocol !== 'https:') return null;
  if (parsed.username || parsed.password || parsed.port) return null;
  if (!ALLOWED_HOSTS.has(parsed.hostname.toLowerCase())) return null;
  return parsed;
}

/**
 * 从请求路径前缀或查询参数提取目标地址（兼容镜像前缀拼接与 ?url= 两种形式）
 */
function extractTargetFromRequest(requestUrl) {
  const queryUrl = requestUrl.searchParams.get('url');
  if (queryUrl) return queryUrl;

  const rawPath = requestUrl.pathname.replace(/^\/+/, '');
  if (!rawPath) return '';
  const decoded = decodeURIComponent(rawPath) + requestUrl.search;
  // 处理某些代理规范将 https:// 折叠为 https:/ 的情形
  return decoded.replace(/^https:\/(?!\/)/, 'https://');
}

/**
 * 根据上游域名计算合理的边缘缓存时长（秒）
 */
function getCacheMaxAge(hostname) {
  if (hostname === 'api.github.com') return 60;
  if (hostname === 'objects.githubusercontent.com') return 86400;
  return 300;
}

/**
 * 构造 JSON 格式错误响应
 */
function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload, null, 2), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
    },
  });
}

export default {
  async fetch(request) {
    // 处理浏览器预检请求
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    // 仅允许只读 HTTP 方法
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return jsonResponse({ error: '仅允许 GET / HEAD 请求' }, 405);
    }

    const reqUrl = new URL(request.url);
    if (reqUrl.pathname === '/' && !reqUrl.searchParams.has('url')) {
      return jsonResponse({
        service: '猿视频 GitHub 边缘加速代理',
        status: 'ok',
        allowedHosts: Array.from(ALLOWED_HOSTS),
        usage: '将本域名填入客户端设置 -> GitHub 镜像加速前缀，或访问 /https://raw.githubusercontent.com/...',
      });
    }

    const rawTarget = extractTargetFromRequest(reqUrl);
    let currentUrl = parseSafeTargetUrl(rawTarget);
    if (!currentUrl) {
      return jsonResponse(
        { error: '目标 URL 非法或不在 GitHub 白名单域名范围内' },
        403
      );
    }

    // 安全转发请求头，剥离 Cookie 与敏感客户端信息
    const forwardHeaders = new Headers();
    forwardHeaders.set('User-Agent', 'YuanSP-CF-Proxy/2.0');
    for (const key of ['Accept', 'Range', 'If-None-Match']) {
      const val = request.headers.get(key);
      if (val) forwardHeaders.set(key, val);
    }

    // 手动跟随重定向并逐跳复核白名单，杜绝重定向 SSRF 绕过
    let upstreamResponse;
    for (let hop = 0; hop < 3; hop += 1) {
      upstreamResponse = await fetch(currentUrl.toString(), {
        method: request.method,
        headers: forwardHeaders,
        redirect: 'manual',
      });

      const isRedirect =
        upstreamResponse.status >= 300 && upstreamResponse.status < 400;
      const location = upstreamResponse.headers.get('Location');
      if (!isRedirect || !location) break;

      const nextUrl = parseSafeTargetUrl(new URL(location, currentUrl).toString());
      if (!nextUrl) {
        return jsonResponse({ error: '上游重定向至非白名单域名，已安全拦截' }, 403);
      }
      currentUrl = nextUrl;
    }

    const outHeaders = new Headers(upstreamResponse.headers);
    for (const [k, v] of Object.entries(CORS_HEADERS)) {
      outHeaders.set(k, v);
    }
    outHeaders.set(
      'Cache-Control',
      `public, max-age=${getCacheMaxAge(currentUrl.hostname)}`
    );
    outHeaders.delete('Set-Cookie');

    return new Response(upstreamResponse.body, {
      status: upstreamResponse.status,
      statusText: upstreamResponse.statusText,
      headers: outHeaders,
    });
  },
};
