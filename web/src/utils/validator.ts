import type { SourceCapability, SourceEngineType, SourceManifest, ValidationResult } from '../types.ts';

// 与 packages/ysp_protocol/lib/src/validation/manifest_validator.dart 对齐的正则规则
const ID_PATTERN = /^[a-zA-Z0-9][a-zA-Z0-9._-]{1,63}$/;
const SEMVER_PATTERN = /^v?\d+(?:\.\d+)?(?:\.\d+)?(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/;
const SHA256_PATTERN = /^[a-fA-F0-9]{64}$/;

const VALID_ENGINES = new Set<SourceEngineType>(['catalog', 'cms', 'rule', 'js', 'legacyJsV1']);
const VALID_CAPS = new Set<SourceCapability>([
  'home',
  'search',
  'filter',
  'detail',
  'play',
  'shortFeed',
  'danmaku',
  'creator',
  'download',
  'sniff',
]);

/**
 * 在浏览器端实时校验 YSP-v2 SourceManifest 对象是否合规
 */
export function validateSourceManifest(input: unknown): ValidationResult {
  const errors: string[] = [];
  const warnings: string[] = [];

  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    return { valid: false, errors: ['根节点必须是合法的 JSON 对象'], warnings: [] };
  }

  const m = input as Partial<SourceManifest>;
  const id = typeof m.id === 'string' ? m.id.trim() : '';
  if (!id) {
    errors.push('缺少必填字段 id');
  } else if (!ID_PATTERN.test(id)) {
    errors.push('字段 id 格式无效：仅允许 2-64 位字母、数字、点、下划线和横线');
  }

  if (typeof m.name !== 'string' || !m.name.trim()) {
    errors.push('缺少必填字段 name（源展示名称）');
  }

  const version = typeof m.version === 'string' ? m.version.trim() : '';
  if (!version || !SEMVER_PATTERN.test(version)) {
    errors.push(`版本号 version (${version || '空'}) 不符合 SemVer 规范`);
  }

  if (!m.engineType || !VALID_ENGINES.has(m.engineType)) {
    errors.push(`engineType (${String(m.engineType)}) 无效，仅支持 catalog / cms / rule / js / legacyJsV1`);
  }

  if (m.sha256 != null && (typeof m.sha256 !== 'string' || !SHA256_PATTERN.test(m.sha256))) {
    errors.push('字段 sha256 必须是 64 位十六进制字符串');
  }

  if (Array.isArray(m.capabilities)) {
    for (const cap of m.capabilities) {
      if (!VALID_CAPS.has(cap)) {
        errors.push(`存在未定义的能力枚举值: ${String(cap)}`);
      }
    }
    if (m.capabilities.length === 0) {
      warnings.push('capabilities 为空，建议至少勾选 home 与 play');
    }
  } else {
    warnings.push('未声明 capabilities 能力标签，客户端将按默认能力展示');
  }

  const cfg = (m.config && typeof m.config === 'object' ? m.config : {}) as Record<string, unknown>;
  switch (m.engineType) {
    case 'catalog': {
      const hasInline = Array.isArray(cfg.tabs) || Array.isArray(cfg.sections) || Array.isArray(cfg.items);
      const hasRemote =
        (typeof cfg.catalogUrl === 'string' && cfg.catalogUrl.trim().length > 0) ||
        (typeof cfg.m3uUrl === 'string' && cfg.m3uUrl.trim().length > 0);
      if (!hasInline && !hasRemote) {
        errors.push('catalog 引擎必须在 config 中提供 tabs/sections/items 或 catalogUrl/m3uUrl');
      }
      break;
    }
    case 'cms': {
      if (typeof cfg.apiBase !== 'string' || !cfg.apiBase.trim()) {
        errors.push('cms 引擎必须在 config.apiBase 中填写采集接口地址');
      }
      break;
    }
    case 'rule': {
      const hasHome = cfg.home && typeof cfg.home === 'object';
      const hasSearch = cfg.search && typeof cfg.search === 'object';
      if (!hasHome && !hasSearch) {
        errors.push('rule 引擎必须在 config 中至少定义 home 或 search 抓取规则');
      }
      break;
    }
    case 'js':
    case 'legacyJsV1': {
      const hasCode = typeof m.scriptCode === 'string' && m.scriptCode.trim().length > 0;
      const hasUrl = typeof m.scriptUrl === 'string' && m.scriptUrl.trim().length > 0;
      if (!hasCode && !hasUrl) {
        errors.push(`${m.engineType} 引擎必须提供 scriptCode 或 scriptUrl`);
      }
      break;
    }
  }

  if (!m.updateUrl && !m.homepage) {
    warnings.push('建议补充 updateUrl 或 homepage 以便于开源仓库更新检查');
  }

  return { valid: errors.length === 0, errors, warnings };
}

/**
 * 利用浏览器 Web Crypto API 计算 UTF-8 文本的 SHA-256 小写十六进制摘要
 */
export async function computeSha256Hex(text: string): Promise<string> {
  const data = new TextEncoder().encode(text);
  const hashBuffer = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

/**
 * HTML 安全转义工具，防止不可信源名称或描述触发 XSS
 */
export function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}
