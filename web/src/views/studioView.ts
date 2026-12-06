import {
  CAPABILITY_META,
  type LayoutHint,
  type SourceCapability,
  type SourceEngineType,
  type SourceManifest,
} from '../types.ts';
import { computeSha256Hex, escapeHtml, validateSourceManifest } from '../utils/validator.ts';

interface StudioCallbacks {
  onToast: (msg: string) => void;
}

// 4 种典型引擎快捷模板预设
const ENGINE_PRESETS: Record<SourceEngineType, SourceManifest> = {
  catalog: {
    id: 'custom.catalog.demo',
    name: '自定义开源片单源',
    version: '1.0.0',
    protocolVersion: '2.0',
    author: 'community',
    description: '基于 Catalog 零代码引擎编写的公开片单源，可直接播放开源测试流。',
    tags: ['片单', '开源测试'],
    nsfw: false,
    engineType: 'catalog',
    capabilities: ['home', 'detail', 'play'],
    config: {
      sections: [
        {
          id: 'default_sec',
          title: '开源精选示例',
          layoutHint: 'posterGrid',
          items: [
            {
              id: 'bbb_demo',
              sourceId: 'custom.catalog.demo',
              title: '大雄兔 Big Buck Bunny',
              subtitle: 'Mux 自适应 HLS 流',
              cover: { url: 'https://peach.blender.org/wp-content/uploads/title_anouncement.jpg' },
              badge: 'HLS',
              playStream: {
                url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
                format: 'hls',
                quality: '1080P',
              },
            },
          ],
        },
      ],
    },
  },
  cms: {
    id: 'custom.maccms.source',
    name: '自定义 MacCMS v10 源',
    version: '1.0.0',
    protocolVersion: '2.0',
    author: 'community',
    description: '标准苹果 CMS v10 采集接口源模板，使用前请替换 config.apiBase 为合法站点地址。',
    tags: ['MacCMS', '长视频'],
    nsfw: false,
    engineType: 'cms',
    capabilities: ['home', 'search', 'filter', 'detail', 'play'],
    config: {
      apiBase: 'https://example-cms.org/api.php/provide/vod/',
      defaultParams: { ac: 'detail' },
      searchSupport: true,
      userAgent: 'YuanSP/2.0',
      routeFilter: {
        preferHls: true,
        exclude: [],
      },
    },
  },
  rule: {
    id: 'custom.rule.source',
    name: '自定义声明式抓取源',
    version: '1.0.0',
    protocolVersion: '2.0',
    author: 'community',
    description: '声明式 CSS / JSONPath / Regex 抓站模板，请替换为实际目标站点规则。',
    tags: ['声明式规则', '免代码'],
    nsfw: false,
    engineType: 'rule',
    capabilities: ['home', 'search', 'detail', 'play'],
    config: {
      baseUrl: 'https://example-site.org',
      home: {
        request: { url: 'https://example-site.org/list.json', method: 'GET' },
        layoutHint: 'posterGrid',
        list: { mode: 'jsonpath', selector: '$.data[*]' },
        fields: {
          id: { mode: 'jsonpath', selector: '$.id' },
          title: { mode: 'jsonpath', selector: '$.title' },
          cover: { mode: 'jsonpath', selector: '$.cover' },
        },
      },
      search: {
        request: { url: 'https://example-site.org/search?wd={{keyword}}', method: 'GET' },
        layoutHint: 'compactList',
        list: { mode: 'css', selector: '.result-item' },
        fields: {
          id: { mode: 'css', selector: 'a', attr: 'href' },
          title: { mode: 'css', selector: '.title' },
        },
      },
    },
  },
  js: {
    id: 'custom.js.source',
    name: '自定义异步 JS 沙盒源',
    version: '1.0.0',
    protocolVersion: '2.0',
    author: 'community',
    description: '基于 YSP-v2 异步 JS 沙盒引擎的脚本源示例。',
    tags: ['JS沙盒', '异步'],
    nsfw: false,
    engineType: 'js',
    capabilities: ['home', 'search', 'detail', 'play'],
    config: {
      baseUrl: 'https://example-site.org',
      timeoutMs: 15000,
    },
    scriptCode: `// YSP-v2 异步 JS 沙盒示例脚本
async function loadHomeTabs() {
  return [{ id: 'hot', title: '热门推荐', layoutHint: 'posterGrid', target: { type: 'category', id: 'hot' } }];
}

async function loadSectionPage(target, page) {
  return {
    sections: [{
      id: 'demo',
      title: '演示内容',
      layoutHint: 'posterGrid',
      items: [{
        id: 'bbb_1',
        sourceId: 'custom.js.source',
        title: '大雄兔 Big Buck Bunny',
        cover: { url: 'https://peach.blender.org/wp-content/uploads/title_anouncement.jpg' },
        playStream: { url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', format: 'hls' }
      }]
    }],
    hasMore: false
  };
}`,
  },
  legacyJsV1: {
    id: 'custom.legacy.v1',
    name: '旧版安卓 v1 兼容脚本源',
    version: '1.0.0',
    protocolVersion: '1.0',
    author: 'community',
    description: '通过 legacyJsV1 兼容垫片运行的旧版同步接口示例。',
    tags: ['旧版兼容'],
    nsfw: false,
    engineType: 'legacyJsV1',
    capabilities: ['home', 'search', 'detail', 'play'],
    config: {},
    scriptCode: `// 旧版安卓 lib-model 兼容脚本示例
function getModuleConfig() {
  return JSON.stringify({ mid: 'custom.legacy.v1', moduleName: '旧版兼容示例', version: '1.0.0' });
}
function getCommonList(pageIndex, categoryId) {
  return JSON.stringify({ hasMore: false, list: [] });
}`,
  },
};

const JS_SNIPPETS: Record<string, string> = {
  httpGet: `\n// 异步 GET 请求示例\nconst resp = await ysp.httpGet('https://example-site.org/api/list', { headers: { Accept: 'application/json' } });\n`,
  httpRace: `\n// 多路竞速请求示例（返回最快成功的结果）\nconst fastest = await ysp.httpRace([\n  'https://example-site.org/mirror1/data.json',\n  'https://example-site.org/mirror2/data.json'\n]);\n`,
  crypto: `\n// 沙盒加解密示例\nconst hash = await ysp.crypto.sha256('payload');\n`,
  kv: `\n// 源隔离 KV 缓存读写示例\nawait ysp.kvSet('token', 'demo_val');\nconst cached = await ysp.kvGet('token');\n`,
};

/**
 * 渲染 YSP-v2 源可视化生成器与实时校验工坊
 */
export function renderStudioView(
  callbacks: StudioCallbacks,
  initialJsonText?: string
): HTMLElement {
  const root = document.createElement('div');

  let manifest: SourceManifest = structuredClone(ENGINE_PRESETS.catalog);
  if (initialJsonText) {
    try {
      manifest = JSON.parse(initialJsonText) as SourceManifest;
    } catch {
      // 解析失败时安全回退默认预设
    }
  }

  let jsonParseError = '';

  const getFormattedJson = (): string => JSON.stringify(manifest, null, 2);

  const updateValidationUi = async (rawJson: string) => {
    const statusBox = root.querySelector('#studio-validation-box');
    const shaEl = root.querySelector('#studio-sha256');
    if (!statusBox) return;

    if (jsonParseError) {
      statusBox.innerHTML = `
        <div class="badge badge-danger" style="margin-bottom:6px;">JSON 语法错误</div>
        <div style="font-size:12px;color:var(--danger);">${escapeHtml(jsonParseError)}</div>
      `;
      return;
    }

    const res = validateSourceManifest(manifest);
    const errList = res.errors.map((e) => `<li>${escapeHtml(e)}</li>`).join('');
    const warnList = res.warnings.map((w) => `<li>${escapeHtml(w)}</li>`).join('');

    statusBox.innerHTML = `
      <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:${res.errors.length || res.warnings.length ? '8px' : '0'};">
        <span class="badge ${res.valid ? 'badge-success' : 'badge-danger'}">
          ${res.valid ? '校验通过 · 符合 YSP-v2 协议规范' : `校验未通过（${res.errors.length} 项阻断错误）`}
        </span>
        ${
          res.warnings.length > 0
            ? `<span class="badge badge-warning">${res.warnings.length} 项优化建议</span>`
            : ''
        }
      </div>
      ${res.errors.length ? `<ul style="margin:4px 0 0 18px;padding:0;font-size:12px;color:var(--danger);">${errList}</ul>` : ''}
      ${res.warnings.length ? `<ul style="margin:4px 0 0 18px;padding:0;font-size:12px;color:var(--warning);">${warnList}</ul>` : ''}
    `;

    if (shaEl) {
      const digest = await computeSha256Hex(rawJson);
      shaEl.textContent = `当前文件 SHA-256：${digest}`;
    }
  };

  const syncEditorFromManifest = () => {
    jsonParseError = '';
    const editor = root.querySelector<HTMLTextAreaElement>('#studio-json-editor');
    const formatted = getFormattedJson();
    if (editor) {
      editor.value = formatted;
    }
    void updateValidationUi(formatted);
  };

  const renderEngineConfigForm = (): string => {
    const cfg = (manifest.config ?? {}) as Record<string, unknown>;
    if (manifest.engineType === 'cms') {
      const routeFilter = (cfg.routeFilter ?? {}) as Record<string, unknown>;
      return `
        <div class="form-group">
          <label class="form-label">MacCMS v10 接口地址（config.apiBase）*</label>
          <input class="form-control" id="cfg-cms-api" value="${escapeHtml(String(cfg.apiBase ?? ''))}" placeholder="https://example-cms.org/api.php/provide/vod/" />
        </div>
        <div class="grid-2">
          <div class="form-group">
            <label class="form-label">自定义 User-Agent</label>
            <input class="form-control" id="cfg-cms-ua" value="${escapeHtml(String(cfg.userAgent ?? ''))}" placeholder="YuanSP/2.0" />
          </div>
          <div class="form-group">
            <label class="form-label">选项</label>
            <label class="checkbox-item">
              <input type="checkbox" id="cfg-cms-prefer-hls" ${routeFilter.preferHls !== false ? 'checked' : ''} />
              优先选择 HLS (.m3u8) 线路
            </label>
          </div>
        </div>
      `;
    }

    if (manifest.engineType === 'rule') {
      const home = (cfg.home ?? {}) as Record<string, unknown>;
      const homeReq = (home.request ?? {}) as Record<string, unknown>;
      const homeList = (home.list ?? {}) as Record<string, unknown>;
      const search = (cfg.search ?? {}) as Record<string, unknown>;
      const searchReq = (search.request ?? {}) as Record<string, unknown>;
      return `
        <div class="form-group">
          <label class="form-label">站点根域名（config.baseUrl）</label>
          <input class="form-control" id="cfg-rule-base" value="${escapeHtml(String(cfg.baseUrl ?? ''))}" placeholder="https://example-site.org" />
        </div>
        <div class="grid-2">
          <div class="form-group">
            <label class="form-label">首页抓取 URL（config.home.request.url）*</label>
            <input class="form-control" id="cfg-rule-home-url" value="${escapeHtml(String(homeReq.url ?? ''))}" />
          </div>
          <div class="form-group">
            <label class="form-label">首页列表选择器（list.selector）</label>
            <input class="form-control" id="cfg-rule-home-sel" value="${escapeHtml(String(homeList.selector ?? ''))}" />
          </div>
        </div>
        <div class="form-group">
          <label class="form-label">搜索抓取 URL（config.search.request.url）</label>
          <input class="form-control" id="cfg-rule-search-url" value="${escapeHtml(String(searchReq.url ?? ''))}" />
        </div>
      `;
    }

    if (manifest.engineType === 'js' || manifest.engineType === 'legacyJsV1') {
      return `
        <div class="form-group">
          <label class="form-label">远程脚本地址（scriptUrl，若填内联代码可留空）</label>
          <input class="form-control" id="cfg-js-url" value="${escapeHtml(manifest.scriptUrl ?? '')}" placeholder="https://raw.githubusercontent.com/..." />
        </div>
        <div class="form-group">
          <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:6px;flex-wrap:wrap;">
            <label class="form-label" style="margin:0;">内联脚本代码（scriptCode）</label>
            <div style="display:flex;gap:4px;flex-wrap:wrap;">
              <button type="button" class="btn btn-sm" data-snippet="httpGet">+ httpGet</button>
              <button type="button" class="btn btn-sm" data-snippet="httpRace">+ httpRace</button>
              <button type="button" class="btn btn-sm" data-snippet="crypto">+ crypto</button>
              <button type="button" class="btn btn-sm" data-snippet="kv">+ kvGet/Set</button>
            </div>
          </div>
          <textarea class="form-textarea" id="cfg-js-code" rows="8" style="font-family:var(--font-mono);font-size:12px;">${escapeHtml(manifest.scriptCode ?? '')}</textarea>
        </div>
      `;
    }

    // Catalog 表单：支持填写远程 URL 或快速添加一条开源测试影片
    const sections = Array.isArray(cfg.sections) ? (cfg.sections as Array<Record<string, unknown>>) : [];
    const firstSec = sections[0] ?? {};
    const layoutVal = String(firstSec.layoutHint ?? 'posterGrid') as LayoutHint;
    return `
      <div class="grid-2">
        <div class="form-group">
          <label class="form-label">远程片单 JSON 地址（可选 catalogUrl）</label>
          <input class="form-control" id="cfg-cat-url" value="${escapeHtml(String(cfg.catalogUrl ?? ''))}" placeholder="留空则使用内联 sections/items" />
        </div>
        <div class="form-group">
          <label class="form-label">默认排版布局提示（layoutHint）</label>
          <select class="form-select" id="cfg-cat-layout">
            ${(['posterGrid', 'landscapeGrid', 'waterfall', 'bannerCarousel', 'horizontalRail', 'shortFeed', 'compactList'] as LayoutHint[])
              .map((h) => `<option value="${h}" ${layoutVal === h ? 'selected' : ''}>${h}</option>`)
              .join('')}
          </select>
        </div>
      </div>
      <div class="card" style="padding:12px;background:var(--bg);">
        <div style="font-size:12px;font-weight:700;margin-bottom:8px;">快速向首分区追加一条可播演示影片</div>
        <div class="grid-2">
          <input class="form-control" id="quick-item-title" placeholder="影片标题（如：辛特尔 Sintel）" />
          <input class="form-control" id="quick-item-stream" placeholder="播放流 URL（.mp4 / .m3u8）" />
        </div>
        <div style="display:flex;gap:8px;margin-top:8px;align-items:center;">
          <input class="form-control" id="quick-item-cover" placeholder="封面图片 URL（可选）" />
          <button type="button" class="btn btn-sm btn-primary" id="quick-item-add" style="white-space:nowrap;">添加条目</button>
        </div>
      </div>
    `;
  };

  const renderFormColumn = () => {
    const formHost = root.querySelector('#studio-form-host');
    if (!formHost) return;
    const selectedCaps = new Set(manifest.capabilities ?? []);

    formHost.innerHTML = `
      <div class="grid-2">
        <div class="form-group">
          <label class="form-label">源唯一 ID *</label>
          <input class="form-control" id="f-id" value="${escapeHtml(manifest.id ?? '')}" placeholder="demo.my.source" />
        </div>
        <div class="form-group">
          <label class="form-label">源名称 *</label>
          <input class="form-control" id="f-name" value="${escapeHtml(manifest.name ?? '')}" placeholder="我的开源视频源" />
        </div>
      </div>
      <div class="grid-3">
        <div class="form-group">
          <label class="form-label">SemVer 版本号 *</label>
          <input class="form-control" id="f-version" value="${escapeHtml(manifest.version ?? '1.0.0')}" />
        </div>
        <div class="form-group">
          <label class="form-label">执行引擎（engineType）*</label>
          <select class="form-select" id="f-engine">
            ${(['catalog', 'cms', 'rule', 'js', 'legacyJsV1'] as SourceEngineType[])
              .map((t) => `<option value="${t}" ${manifest.engineType === t ? 'selected' : ''}>${t}</option>`)
              .join('')}
          </select>
        </div>
        <div class="form-group">
          <label class="form-label">作者</label>
          <input class="form-control" id="f-author" value="${escapeHtml(manifest.author ?? '')}" />
        </div>
      </div>
      <div class="form-group">
        <label class="form-label">简介说明</label>
        <input class="form-control" id="f-desc" value="${escapeHtml(manifest.description ?? '')}" />
      </div>
      <div class="grid-2">
        <div class="form-group">
          <label class="form-label">标签（逗号分隔）</label>
          <input class="form-control" id="f-tags" value="${escapeHtml((manifest.tags ?? []).join(', '))}" />
        </div>
        <div class="form-group">
          <label class="form-label">更新地址 updateUrl（可选）</label>
          <input class="form-control" id="f-update-url" value="${escapeHtml(manifest.updateUrl ?? '')}" placeholder="https://raw.githubusercontent.com/..." />
        </div>
      </div>

      <div class="form-group">
        <label class="form-label">功能能力声明（capabilities）</label>
        <div class="checkbox-grid">
          ${(Object.keys(CAPABILITY_META) as SourceCapability[])
            .map(
              (cap) => `
              <label class="checkbox-item">
                <input type="checkbox" class="f-cap" value="${cap}" ${selectedCaps.has(cap) ? 'checked' : ''} />
                <span>${escapeHtml(CAPABILITY_META[cap])} (<code>${cap}</code>)</span>
              </label>
            `
            )
            .join('')}
        </div>
      </div>

      <div style="border-top:1px solid var(--border);padding-top:14px;margin-top:8px;">
        <div style="font-size:13px;font-weight:700;margin-bottom:10px;">引擎专属配置（config / script）</div>
        <div id="studio-engine-config">${renderEngineConfigForm()}</div>
      </div>
    `;

    // 绑定基础字段监听
    const bindInput = (id: string, onChange: (val: string) => void) => {
      formHost.querySelector<HTMLInputElement | HTMLTextAreaElement>(id)?.addEventListener('input', (e) => {
        onChange((e.target as HTMLInputElement).value);
        syncEditorFromManifest();
      });
    };

    bindInput('#f-id', (v) => {
      manifest.id = v.trim();
    });
    bindInput('#f-name', (v) => {
      manifest.name = v;
    });
    bindInput('#f-version', (v) => {
      manifest.version = v.trim();
    });
    bindInput('#f-author', (v) => {
      manifest.author = v;
    });
    bindInput('#f-desc', (v) => {
      manifest.description = v;
    });
    bindInput('#f-tags', (v) => {
      manifest.tags = v
        .split(/[,，]/)
        .map((s) => s.trim())
        .filter(Boolean);
    });
    bindInput('#f-update-url', (v) => {
      if (v.trim()) manifest.updateUrl = v.trim();
      else delete manifest.updateUrl;
    });

    formHost.querySelector<HTMLSelectElement>('#f-engine')?.addEventListener('change', (e) => {
      const nextEngine = (e.target as HTMLSelectElement).value as SourceEngineType;
      const preset = ENGINE_PRESETS[nextEngine];
      manifest = {
        ...manifest,
        engineType: nextEngine,
        protocolVersion: nextEngine === 'legacyJsV1' ? '1.0' : '2.0',
        config: structuredClone(preset.config ?? {}),
        ...(preset.scriptCode ? { scriptCode: preset.scriptCode } : {}),
      };
      if (nextEngine !== 'js' && nextEngine !== 'legacyJsV1') {
        delete manifest.scriptCode;
        delete manifest.scriptUrl;
      }
      renderFormColumn();
      syncEditorFromManifest();
    });

    formHost.querySelectorAll<HTMLInputElement>('.f-cap').forEach((chk) => {
      chk.addEventListener('change', () => {
        const checked: SourceCapability[] = [];
        formHost.querySelectorAll<HTMLInputElement>('.f-cap:checked').forEach((el) => {
          checked.push(el.value as SourceCapability);
        });
        manifest.capabilities = checked;
        syncEditorFromManifest();
      });
    });

    bindEngineConfigListeners(formHost);
  };

  const bindEngineConfigListeners = (formHost: Element) => {
    const ensureConfig = (): Record<string, unknown> => {
      if (!manifest.config || typeof manifest.config !== 'object') {
        manifest.config = {};
      }
      return manifest.config;
    };

    // MacCMS 字段
    formHost.querySelector<HTMLInputElement>('#cfg-cms-api')?.addEventListener('input', (e) => {
      ensureConfig().apiBase = (e.target as HTMLInputElement).value;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLInputElement>('#cfg-cms-ua')?.addEventListener('input', (e) => {
      ensureConfig().userAgent = (e.target as HTMLInputElement).value;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLInputElement>('#cfg-cms-prefer-hls')?.addEventListener('change', (e) => {
      const cfg = ensureConfig();
      const rf = (cfg.routeFilter ?? {}) as Record<string, unknown>;
      rf.preferHls = (e.target as HTMLInputElement).checked;
      cfg.routeFilter = rf;
      syncEditorFromManifest();
    });

    // Rule 字段
    formHost.querySelector<HTMLInputElement>('#cfg-rule-base')?.addEventListener('input', (e) => {
      ensureConfig().baseUrl = (e.target as HTMLInputElement).value;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLInputElement>('#cfg-rule-home-url')?.addEventListener('input', (e) => {
      const cfg = ensureConfig();
      const home = (cfg.home ?? {}) as Record<string, unknown>;
      const req = (home.request ?? {}) as Record<string, unknown>;
      req.url = (e.target as HTMLInputElement).value;
      home.request = req;
      cfg.home = home;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLInputElement>('#cfg-rule-home-sel')?.addEventListener('input', (e) => {
      const cfg = ensureConfig();
      const home = (cfg.home ?? {}) as Record<string, unknown>;
      const list = (home.list ?? {}) as Record<string, unknown>;
      list.selector = (e.target as HTMLInputElement).value;
      home.list = list;
      cfg.home = home;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLInputElement>('#cfg-rule-search-url')?.addEventListener('input', (e) => {
      const cfg = ensureConfig();
      const search = (cfg.search ?? {}) as Record<string, unknown>;
      const req = (search.request ?? {}) as Record<string, unknown>;
      req.url = (e.target as HTMLInputElement).value;
      search.request = req;
      cfg.search = search;
      syncEditorFromManifest();
    });

    // JS / Legacy 字段
    formHost.querySelector<HTMLInputElement>('#cfg-js-url')?.addEventListener('input', (e) => {
      const v = (e.target as HTMLInputElement).value.trim();
      if (v) manifest.scriptUrl = v;
      else delete manifest.scriptUrl;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLTextAreaElement>('#cfg-js-code')?.addEventListener('input', (e) => {
      manifest.scriptCode = (e.target as HTMLTextAreaElement).value;
      syncEditorFromManifest();
    });
    formHost.querySelectorAll<HTMLButtonElement>('[data-snippet]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const key = btn.getAttribute('data-snippet') ?? '';
        const snippet = JS_SNIPPETS[key] ?? '';
        const area = formHost.querySelector<HTMLTextAreaElement>('#cfg-js-code');
        if (area) {
          area.value += snippet;
          manifest.scriptCode = area.value;
          syncEditorFromManifest();
          callbacks.onToast(`已插入 ${key} 代码片段`);
        }
      });
    });

    // Catalog 字段
    formHost.querySelector<HTMLInputElement>('#cfg-cat-url')?.addEventListener('input', (e) => {
      const v = (e.target as HTMLInputElement).value.trim();
      const cfg = ensureConfig();
      if (v) cfg.catalogUrl = v;
      else delete cfg.catalogUrl;
      syncEditorFromManifest();
    });
    formHost.querySelector<HTMLSelectElement>('#cfg-cat-layout')?.addEventListener('change', (e) => {
      const cfg = ensureConfig();
      const secs = Array.isArray(cfg.sections) ? (cfg.sections as Array<Record<string, unknown>>) : [];
      if (secs.length > 0) {
        secs[0].layoutHint = (e.target as HTMLSelectElement).value;
        syncEditorFromManifest();
      }
    });
    formHost.querySelector<HTMLButtonElement>('#quick-item-add')?.addEventListener('click', () => {
      const title = formHost.querySelector<HTMLInputElement>('#quick-item-title')?.value.trim() || '开源测试视频';
      const streamUrl =
        formHost.querySelector<HTMLInputElement>('#quick-item-stream')?.value.trim() ||
        'https://media.w3.org/2010/05/bunny/movie.mp4';
      const coverUrl =
        formHost.querySelector<HTMLInputElement>('#quick-item-cover')?.value.trim() ||
        'https://media.w3.org/2010/05/bunny/poster.png';
      const cfg = ensureConfig();
      if (!Array.isArray(cfg.sections) || cfg.sections.length === 0) {
        cfg.sections = [{ id: 'default_sec', title: '片单列表', layoutHint: 'posterGrid', items: [] }];
      }
      const first = (cfg.sections as Array<Record<string, unknown>>)[0];
      const items = Array.isArray(first.items) ? (first.items as Array<Record<string, unknown>>) : [];
      items.push({
        id: `item_${Date.now().toString(36)}`,
        sourceId: manifest.id,
        title,
        cover: { url: coverUrl },
        playStream: {
          url: streamUrl,
          format: streamUrl.includes('.m3u8') ? 'hls' : 'mp4',
          quality: '高清',
        },
      });
      first.items = items;
      syncEditorFromManifest();
      callbacks.onToast(`已添加影片「${title}」`);
    });
  };

  root.innerHTML = `
    <div class="section-header">
      <div>
        <h2 class="section-title">YSP-v2 源可视化生成器与校验工坊</h2>
        <p class="section-desc">左侧图形化填写与快捷插码，右侧实时输出合规 JSON 并校验字段完整性与 SHA-256。</p>
      </div>
      <div style="display:flex;flex-wrap:wrap;gap:8px;">
        <button class="btn btn-sm" data-preset="catalog">导入 Catalog 示例</button>
        <button class="btn btn-sm" data-preset="cms">导入 MacCMS 模板</button>
        <button class="btn btn-sm" data-preset="rule">导入 Rule 模板</button>
        <button class="btn btn-sm" data-preset="js">导入 JS 沙盒模板</button>
      </div>
    </div>

    <div class="studio-split">
      <div class="card" id="studio-form-host"></div>

      <div class="card">
        <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:10px;flex-wrap:wrap;">
          <strong style="font-size:15px;">实时源清单 JSON 与协议校验</strong>
          <div style="display:flex;gap:6px;flex-wrap:wrap;">
            <button class="btn btn-sm" id="studio-format-btn">格式化</button>
            <button class="btn btn-sm" id="studio-copy-btn">复制 JSON</button>
            <button class="btn btn-sm btn-primary" id="studio-download-btn">下载 .ysp.json</button>
          </div>
        </div>

        <div id="studio-validation-box" style="margin-bottom:10px;padding:10px 12px;border-radius:10px;background:var(--bg);border:1px solid var(--border);"></div>
        <textarea class="code-editor" id="studio-json-editor" spellcheck="false"></textarea>
        <div id="studio-sha256" style="margin-top:8px;font-family:var(--font-mono);font-size:11px;color:var(--text-muted);word-break:break-all;"></div>
      </div>
    </div>
  `;

  // 预设导入按钮
  root.querySelectorAll<HTMLButtonElement>('[data-preset]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.getAttribute('data-preset') as SourceEngineType;
      manifest = structuredClone(ENGINE_PRESETS[key]);
      renderFormColumn();
      syncEditorFromManifest();
      callbacks.onToast(`已载入 ${key} 模板预设`);
    });
  });

  // 右侧 JSON 编辑器双向同步与实时校验
  const editorEl = root.querySelector<HTMLTextAreaElement>('#studio-json-editor');
  editorEl?.addEventListener('input', () => {
    const raw = editorEl.value;
    try {
      manifest = JSON.parse(raw) as SourceManifest;
      jsonParseError = '';
      renderFormColumn();
    } catch (err) {
      jsonParseError = String(err);
    }
    void updateValidationUi(raw);
  });

  root.querySelector('#studio-format-btn')?.addEventListener('click', () => {
    if (!editorEl) return;
    try {
      manifest = JSON.parse(editorEl.value) as SourceManifest;
      syncEditorFromManifest();
      callbacks.onToast('JSON 已重新格式化');
    } catch (err) {
      jsonParseError = String(err);
      void updateValidationUi(editorEl.value);
    }
  });

  root.querySelector('#studio-copy-btn')?.addEventListener('click', async () => {
    if (!editorEl) return;
    await navigator.clipboard.writeText(editorEl.value);
    callbacks.onToast('已复制源 JSON 到剪贴板');
  });

  root.querySelector('#studio-download-btn')?.addEventListener('click', () => {
    if (!editorEl) return;
    const blob = new Blob([editorEl.value + '\n'], { type: 'application/json;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${manifest.id || 'custom-source'}.ysp.json`;
    a.click();
    URL.revokeObjectURL(url);
    callbacks.onToast(`已导出 ${a.download}`);
  });

  renderFormColumn();
  syncEditorFromManifest();
  return root;
}
