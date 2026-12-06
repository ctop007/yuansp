import {
  CAPABILITY_META,
  ENGINE_META,
  type RepositoryManifest,
  type RepositorySourceEntry,
  type SourceEngineType,
} from '../types.ts';
import { renderQrSvg } from '../utils/qr.ts';
import { computeSha256Hex, escapeHtml } from '../utils/validator.ts';

interface StoreCallbacks {
  onToast: (msg: string) => void;
  onEditInStudio: (manifestJsonText: string) => void;
}

/**
 * 渲染源商店浏览器视图：支持搜索、引擎筛选、SHA-256 核验、yuansp:// 深链与纯前端 SVG 二维码
 */
export function renderStoreView(callbacks: StoreCallbacks): HTMLElement {
  const root = document.createElement('div');
  let repo: RepositoryManifest | null = null;
  let keyword = '';
  let activeEngine: 'all' | SourceEngineType = 'all';

  const resolvePublicSourceUrl = (relativePath: string): string => {
    const clean = relativePath.replace(/^\/+/, '');
    if (/^https?:\/\//i.test(clean)) return clean;
    return new URL(`./sources/${clean}`, window.location.href).toString();
  };

  const repoIndexUrl = (): string => resolvePublicSourceUrl('registry/index.json');

  const closeModal = () => {
    const old = document.getElementById('ysp-store-modal');
    if (old) old.remove();
  };

  const openQrModal = (title: string, targetUrl: string, kind: 'import' | 'repo' = 'import') => {
    closeModal();
    const deepLink =
      kind === 'repo'
        ? `yuansp://import?repo=${encodeURIComponent(targetUrl)}`
        : `yuansp://import?url=${encodeURIComponent(targetUrl)}`;

    let qrHtml = '';
    try {
      qrHtml = renderQrSvg(deepLink, 224);
    } catch (err) {
      qrHtml = `<p class="badge badge-danger">${escapeHtml(String(err))}</p>`;
    }

    const modal = document.createElement('div');
    modal.id = 'ysp-store-modal';
    modal.className = 'modal-backdrop';
    modal.innerHTML = `
      <div class="modal-panel" style="max-width:480px;">
        <div class="modal-header">
          <strong style="font-size:16px;">${escapeHtml(title)}</strong>
          <button class="btn btn-sm" id="modal-close-btn">关闭</button>
        </div>
        <p class="source-desc">使用手机端猿视频扫一扫下方二维码，或在已安装客户端的设备上直接点击唤醒链接：</p>
        <div class="qr-box">
          ${qrHtml}
          <code style="font-size:11px;word-break:break-all;text-align:center;color:var(--text-muted);">${escapeHtml(deepLink)}</code>
        </div>
        <div style="display:flex;flex-wrap:wrap;gap:8px;justify-content:flex-end;">
          <button class="btn btn-sm" id="modal-copy-link">复制导入深链</button>
          <a class="btn btn-sm btn-primary" href="${escapeHtml(deepLink)}">唤起猿视频 App 导入</a>
        </div>
      </div>
    `;

    modal.addEventListener('click', (e) => {
      if (e.target === modal) closeModal();
    });
    modal.querySelector('#modal-close-btn')?.addEventListener('click', closeModal);
    modal.querySelector('#modal-copy-link')?.addEventListener('click', async () => {
      await navigator.clipboard.writeText(deepLink);
      callbacks.onToast('已复制 yuansp:// 深链到剪贴板');
    });
    document.body.appendChild(modal);
  };

  const openJsonInspectorModal = async (entry: RepositorySourceEntry) => {
    closeModal();
    const modal = document.createElement('div');
    modal.id = 'ysp-store-modal';
    modal.className = 'modal-backdrop';
    modal.innerHTML = `
      <div class="modal-panel">
        <div class="modal-header">
          <div>
            <strong style="font-size:16px;">${escapeHtml(entry.name)}</strong>
            <div class="source-id">${escapeHtml(entry.id)} · v${escapeHtml(entry.version)}</div>
          </div>
          <button class="btn btn-sm" id="modal-close-btn">关闭</button>
        </div>
        <div id="json-verify-status" style="margin-bottom:12px;">
          <span class="badge">正在拉取文件并计算 SHA-256 摘要...</span>
        </div>
        <pre class="code-pre" id="json-preview-body">加载中...</pre>
        <div style="display:flex;flex-wrap:wrap;gap:8px;justify-content:flex-end;margin-top:14px;">
          <button class="btn btn-sm" id="modal-copy-json">复制完整 JSON</button>
          <button class="btn btn-sm btn-primary" id="modal-open-studio">载入源工坊编辑</button>
        </div>
      </div>
    `;

    modal.addEventListener('click', (e) => {
      if (e.target === modal) closeModal();
    });
    modal.querySelector('#modal-close-btn')?.addEventListener('click', closeModal);
    document.body.appendChild(modal);

    try {
      const resp = await fetch(`./sources/${entry.url.replace(/^\/+/, '')}`);
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status}`);
      }
      const rawText = await resp.text();
      const computedHash = await computeSha256Hex(rawText);
      const matched =
        entry.sha256 != null &&
        computedHash.toLowerCase() === entry.sha256.trim().toLowerCase();

      const statusEl = modal.querySelector('#json-verify-status');
      const bodyEl = modal.querySelector('#json-preview-body');
      if (statusEl) {
        statusEl.innerHTML = `
          <div style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;">
            <span class="badge ${matched ? 'badge-success' : 'badge-warning'}">
              ${matched ? 'SHA-256 校验一致（文件未被篡改）' : '未提供索引哈希或校验不一致'}
            </span>
            <code style="font-size:11px;color:var(--text-muted);word-break:break-all;">SHA-256: ${escapeHtml(computedHash)}</code>
          </div>
        `;
      }
      if (bodyEl) {
        bodyEl.textContent = rawText;
      }

      modal.querySelector('#modal-copy-json')?.addEventListener('click', async () => {
        await navigator.clipboard.writeText(rawText);
        callbacks.onToast('已复制完整源清单 JSON');
      });
      modal.querySelector('#modal-open-studio')?.addEventListener('click', () => {
        closeModal();
        callbacks.onEditInStudio(rawText);
      });
    } catch (err) {
      const statusEl = modal.querySelector('#json-verify-status');
      const bodyEl = modal.querySelector('#json-preview-body');
      if (statusEl) {
        statusEl.innerHTML = `<span class="badge badge-danger">拉取源文件失败：${escapeHtml(String(err))}</span>`;
      }
      if (bodyEl) bodyEl.textContent = '';
    }
  };

  const renderGrid = () => {
    const gridEl = root.querySelector('#store-grid');
    const summaryEl = root.querySelector('#store-count');
    if (!gridEl || !repo) return;

    const kw = keyword.trim().toLowerCase();
    const filtered = repo.sources.filter((item) => {
      if (activeEngine !== 'all' && item.engineType !== activeEngine) return false;
      if (!kw) return true;
      const haystack = [
        item.name,
        item.id,
        item.description ?? '',
        ...(item.tags ?? []),
      ]
        .join(' ')
        .toLowerCase();
      return haystack.includes(kw);
    });

    if (summaryEl) {
      summaryEl.textContent = `当前共匹配 ${filtered.length} / ${repo.sources.length} 个公开开源源`;
    }

    if (filtered.length === 0) {
      gridEl.innerHTML = `
        <div class="card" style="grid-column:1 / -1;text-align:center;padding:36px;">
          <p class="source-desc">没有找到符合条件的源，请尝试清除搜索词或切换引擎分类。</p>
        </div>
      `;
      return;
    }

    gridEl.innerHTML = filtered
      .map((entry) => {
        const meta = ENGINE_META[entry.engineType];
        const caps = (entry.capabilities ?? [])
          .slice(0, 5)
          .map((c) => `<span class="badge">${escapeHtml(CAPABILITY_META[c] ?? c)}</span>`)
          .join('');
        const tags = (entry.tags ?? [])
          .map((t) => `<span class="badge badge-primary">#${escapeHtml(t)}</span>`)
          .join('');
        const initials = escapeHtml(entry.name.slice(0, 2));
        const iconHtml = entry.icon
          ? `<img class="source-icon" src="${escapeHtml(entry.icon)}" alt="${escapeHtml(entry.name)}" onerror="this.style.display='none';this.nextElementSibling.style.display='flex';" /><div class="source-icon" style="display:none;">${initials}</div>`
          : `<div class="source-icon">${initials}</div>`;

        return `
          <article class="card source-card" data-entry-id="${escapeHtml(entry.id)}">
            <div>
              <div class="source-card-top">
                ${iconHtml}
                <div class="source-meta">
                  <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
                    <h3 class="source-title">${escapeHtml(entry.name)}</h3>
                    <span class="badge badge-primary">${escapeHtml(meta.badge)}</span>
                  </div>
                  <div class="source-id">${escapeHtml(entry.id)} · v${escapeHtml(entry.version)} · ${escapeHtml(entry.engineType)}</div>
                </div>
              </div>
              <p class="source-desc" style="margin:12px 0 10px;">${escapeHtml(entry.description ?? '')}</p>
              <div class="tag-row" style="margin-bottom:8px;">${tags}</div>
              <div class="tag-row">${caps}</div>
              ${
                entry.sha256
                  ? `<div style="margin-top:10px;font-size:11px;color:var(--text-muted);font-family:var(--font-mono);">SHA-256: ${escapeHtml(entry.sha256.slice(0, 16))}...</div>`
                  : ''
              }
            </div>
            <div class="card-actions">
              <button class="btn btn-sm" data-action="inspect" data-id="${escapeHtml(entry.id)}">查看 JSON & 校验</button>
              <button class="btn btn-sm" data-action="copy-url" data-id="${escapeHtml(entry.id)}">复制源链接</button>
              <button class="btn btn-sm btn-primary" data-action="qr-import" data-id="${escapeHtml(entry.id)}">深链 & 二维码</button>
            </div>
          </article>
        `;
      })
      .join('');

    gridEl.querySelectorAll<HTMLButtonElement>('button[data-action]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const id = btn.getAttribute('data-id');
        const action = btn.getAttribute('data-action');
        const entry = repo?.sources.find((s) => s.id === id);
        if (!entry) return;
        const absUrl = resolvePublicSourceUrl(entry.url);

        if (action === 'inspect') {
          await openJsonInspectorModal(entry);
        } else if (action === 'copy-url') {
          await navigator.clipboard.writeText(absUrl);
          callbacks.onToast(`已复制 ${entry.name} 源地址`);
        } else if (action === 'qr-import') {
          openQrModal(`导入「${entry.name}」`, absUrl, 'import');
        }
      });
    });
  };

  root.innerHTML = `
    <div class="section-header">
      <div>
        <h2 class="section-title">YSP-v2 开源源商店浏览器</h2>
        <p class="section-desc">直接读取仓库索引 <code>sources/registry/index.json</code>，支持实时哈希核验、一键复制订阅与扫码导入。</p>
      </div>
      <div style="display:flex;gap:8px;flex-wrap:wrap;">
        <button class="btn btn-sm" id="copy-repo-url">复制仓库订阅地址</button>
        <button class="btn btn-sm btn-primary" id="qr-repo-btn">订阅整仓二维码</button>
      </div>
    </div>

    <div class="card" id="repo-banner" style="margin-bottom:18px;">
      <span class="badge">正在加载源仓库索引...</span>
    </div>

    <div class="toolbar">
      <input
        id="store-search"
        class="form-control"
        style="max-width:320px;"
        type="search"
        placeholder="搜索源名称、ID、标签或简介..."
      />
      <div class="pill-group" id="engine-pills">
        <button class="pill active" data-engine="all">全部引擎</button>
        <button class="pill" data-engine="catalog">Catalog 片单</button>
        <button class="pill" data-engine="cms">MacCMS v10</button>
        <button class="pill" data-engine="rule">Rule 声明式</button>
        <button class="pill" data-engine="js">JS 沙盒</button>
      </div>
      <span id="store-count" style="font-size:12px;color:var(--text-muted);margin-left:auto;"></span>
    </div>

    <div class="grid-3" id="store-grid"></div>
  `;

  root.querySelector('#copy-repo-url')?.addEventListener('click', async () => {
    await navigator.clipboard.writeText(repoIndexUrl());
    callbacks.onToast('已复制仓库 index.json 订阅地址');
  });

  root.querySelector('#qr-repo-btn')?.addEventListener('click', () => {
    openQrModal('订阅完整源仓库', repoIndexUrl(), 'repo');
  });

  root.querySelector('#store-search')?.addEventListener('input', (e) => {
    keyword = (e.target as HTMLInputElement).value;
    renderGrid();
  });

  root.querySelectorAll<HTMLButtonElement>('#engine-pills .pill').forEach((pill) => {
    pill.addEventListener('click', () => {
      root.querySelectorAll('#engine-pills .pill').forEach((p) => p.classList.remove('active'));
      pill.classList.add('active');
      activeEngine = (pill.getAttribute('data-engine') as 'all' | SourceEngineType) ?? 'all';
      renderGrid();
    });
  });

  // 异步拉取构建同步后的仓库索引
  fetch('./sources/registry/index.json')
    .then((res) => {
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      return res.json() as Promise<RepositoryManifest>;
    })
    .then((data) => {
      repo = data;
      const banner = root.querySelector('#repo-banner');
      if (banner) {
        const mirrors = (data.mirrors ?? [])
          .map((m) => `<span class="badge">${escapeHtml(m)}</span>`)
          .join('');
        banner.innerHTML = `
          <div style="display:flex;flex-wrap:wrap;justify-content:space-between;gap:12px;align-items:center;">
            <div>
              <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;">
                <strong style="font-size:16px;">${escapeHtml(data.name)}</strong>
                <span class="badge badge-success">已校验索引</span>
                <code style="font-size:11px;color:var(--text-muted);">${escapeHtml(data.id)}</code>
              </div>
              <p class="source-desc" style="margin:6px 0 0;">${escapeHtml(data.description ?? '')}</p>
            </div>
            <div style="text-align:right;font-size:12px;color:var(--text-muted);">
              <div>维护者：<strong>${escapeHtml(data.author ?? 'yuansp')}</strong></div>
              <div>更新时间：${escapeHtml(data.updatedAt ? new Date(data.updatedAt).toLocaleString('zh-CN') : '-')}</div>
            </div>
          </div>
          ${
            mirrors
              ? `<div style="margin-top:10px;display:flex;flex-wrap:wrap;gap:6px;align-items:center;"><span style="font-size:12px;color:var(--text-muted);">推荐公共镜像：</span>${mirrors}</div>`
              : ''
          }
        `;
      }
      renderGrid();
    })
    .catch((err) => {
      const banner = root.querySelector('#repo-banner');
      if (banner) {
        banner.innerHTML = `<span class="badge badge-danger">无法加载 ./sources/registry/index.json：${escapeHtml(String(err))}</span>`;
      }
    });

  return root;
}
