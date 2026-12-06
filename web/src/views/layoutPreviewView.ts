import { LAYOUT_HINT_META, type LayoutHint } from '../types.ts';
import { escapeHtml } from '../utils/validator.ts';

type ViewportSize = 'mobile' | 'tablet' | 'desktop';

interface DemoCardItem {
  id: string;
  title: string;
  subtitle: string;
  badge: string;
  score: string;
  cover: string;
  aspectRatio: number;
  creator: string;
  likes: string;
  streamUrl: string;
}

const PREVIEW_ITEMS: DemoCardItem[] = [
  {
    id: 'bbb',
    title: '大雄兔 Big Buck Bunny',
    subtitle: 'Blender 开源动画经典 · 双线路正片',
    badge: '1080P',
    score: '9.6',
    cover: 'https://peach.blender.org/wp-content/uploads/title_anouncement.jpg',
    aspectRatio: 1.77,
    creator: 'Peach 动画工坊',
    likes: '1.8w',
    streamUrl: 'https://media.w3.org/2010/05/bunny/movie.mp4',
  },
  {
    id: 'sintel',
    title: '辛特尔 Sintel',
    subtitle: '冰原与幼龙的奇幻冒险短片',
    badge: '高清预告',
    score: '9.5',
    cover: 'https://media.w3.org/2010/05/sintel/poster.png',
    aspectRatio: 0.72,
    creator: 'Durian 实验室',
    likes: '2.5w',
    streamUrl: 'https://media.w3.org/2010/05/sintel/trailer.mp4',
  },
  {
    id: 'tos',
    title: '钢铁之泪 Tears of Steel',
    subtitle: '阿姆斯特丹实拍 CG 科幻电影',
    badge: '中文字幕',
    score: '9.3',
    cover: 'https://mango.blender.org/wp-content/uploads/2012/09/tos-poster.jpg',
    aspectRatio: 0.68,
    creator: 'Mango 工作室',
    likes: '3.1w',
    streamUrl: 'https://download.blender.org/demo/movies/ToS/tears_of_steel_720p.mov',
  },
  {
    id: 'ed',
    title: '大象之梦 Elephants Dream',
    subtitle: '全球首部开源 3D 动画长片',
    badge: '720P',
    score: '8.9',
    cover: 'https://download.blender.org/ED/cover.jpg',
    aspectRatio: 0.75,
    creator: 'Orange 团队',
    likes: '9.8k',
    streamUrl: 'https://download.blender.org/ED/elephantsdream-720-h264-st-aac.mov',
  },
  {
    id: 'lighthouse',
    title: '海岸灯塔 Lighthouse',
    subtitle: '流体模拟与海浪光影实验短片',
    badge: '物理特效',
    score: '8.8',
    cover: 'https://download.blender.org/demo/movies/gallery/lighthouse.jpg',
    aspectRatio: 1.33,
    creator: 'Blender 画廊',
    likes: '9.3k',
    streamUrl: 'https://download.blender.org/demo/movies/gallery/lighthouse.mov',
  },
  {
    id: 'meischeid',
    title: '机械光影舞动实验',
    subtitle: '几何节点与刚体动画测试',
    badge: '实验片',
    score: '8.7',
    cover: 'https://download.blender.org/demo/movies/gallery/meischeid.jpg',
    aspectRatio: 0.9,
    creator: 'Blender 画廊',
    likes: '6.7k',
    streamUrl: 'https://download.blender.org/demo/movies/gallery/meischeid.mov',
  },
];

const VIEWPORT_SPECS: Record<ViewportSize, { label: string; widthPx: number; colsPoster: number; colsLandscape: number }> = {
  mobile: { label: '手机视口（390px）', widthPx: 390, colsPoster: 2, colsLandscape: 1 },
  tablet: { label: '平板视口（820px）', widthPx: 820, colsPoster: 4, colsLandscape: 2 },
  desktop: { label: '桌面视口（1280px）', widthPx: 1280, colsPoster: 6, colsLandscape: 4 },
};

/**
 * 渲染响应式布局预览工坊视图：支持 7 种 LayoutHint 与 390 / 820 / 1280 三端断点实时切换
 */
export function renderLayoutPreviewView(): HTMLElement {
  const root = document.createElement('div');
  let activeLayout: LayoutHint = 'posterGrid';
  let activeViewport: ViewportSize = 'desktop';

  const closePlayerModal = () => {
    const old = document.getElementById('ysp-preview-player-modal');
    if (old) old.remove();
  };

  const openVideoModal = (item: DemoCardItem) => {
    closePlayerModal();
    const modal = document.createElement('div');
    modal.id = 'ysp-preview-player-modal';
    modal.className = 'modal-backdrop';
    modal.innerHTML = `
      <div class="modal-panel" style="max-width:740px;">
        <div class="modal-header">
          <div>
            <strong style="font-size:16px;">${escapeHtml(item.title)}</strong>
            <div style="font-size:12px;color:var(--text-muted);">${escapeHtml(item.subtitle)}</div>
          </div>
          <button class="btn btn-sm" id="pv-close">关闭</button>
        </div>
        <video
          controls
          autoplay
          playsinline
          poster="${escapeHtml(item.cover)}"
          src="${escapeHtml(item.streamUrl)}"
          style="width:100%;max-height:420px;border-radius:12px;background:#000;"
        ></video>
        <div style="margin-top:10px;font-size:12px;color:var(--text-muted);word-break:break-all;">
          直连测试流：<code>${escapeHtml(item.streamUrl)}</code>
        </div>
      </div>
    `;
    modal.addEventListener('click', (e) => {
      if (e.target === modal) closePlayerModal();
    });
    modal.querySelector('#pv-close')?.addEventListener('click', closePlayerModal);
    document.body.appendChild(modal);
  };

  const renderStage = () => {
    const frame = root.querySelector<HTMLElement>('#pv-frame');
    const specBar = root.querySelector<HTMLElement>('#pv-spec-bar');
    if (!frame || !specBar) return;

    const vp = VIEWPORT_SPECS[activeViewport];
    const layoutMeta = LAYOUT_HINT_META[activeLayout];
    frame.style.width = `${vp.widthPx}px`;

    let ruleDesc = '';
    if (activeLayout === 'posterGrid') ruleDesc = `${vp.colsPoster} 列竖版海报（2:3）`;
    else if (activeLayout === 'landscapeGrid') ruleDesc = `${vp.colsLandscape} 列横屏缩略图（16:9）`;
    else if (activeLayout === 'waterfall') ruleDesc = `${activeViewport === 'mobile' ? 2 : activeViewport === 'tablet' ? 3 : 4} 列瀑布流`;
    else if (activeLayout === 'bannerCarousel') ruleDesc = activeViewport === 'mobile' ? '单卡轮播焦点' : '宽幅双卡并排焦点';
    else if (activeLayout === 'horizontalRail') ruleDesc = '横向单行可滑动推荐栏';
    else if (activeLayout === 'shortFeed') ruleDesc = `${activeViewport === 'mobile' ? 2 : activeViewport === 'tablet' ? 3 : 5} 列 9:16 沉浸竖卡`;
    else ruleDesc = `${activeViewport === 'desktop' ? 2 : 1} 列紧凑图文列表`;

    specBar.innerHTML = `
      <div style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;justify-content:space-between;">
        <div>
          <span class="badge badge-primary">${escapeHtml(activeLayout)}</span>
          <strong style="margin-left:6px;">${escapeHtml(layoutMeta.name)}</strong>
          <span style="margin-left:8px;font-size:12px;color:var(--text-muted);">${escapeHtml(layoutMeta.desc)}</span>
        </div>
        <div style="display:flex;gap:6px;align-items:center;">
          <span class="badge badge-success">当前断点规则：${escapeHtml(ruleDesc)}</span>
        </div>
      </div>
    `;

    let bodyHtml = '';
    if (activeLayout === 'posterGrid') {
      bodyHtml = `
        <div style="display:grid;grid-template-columns:repeat(${vp.colsPoster},minmax(0,1fr));gap:12px;">
          ${PREVIEW_ITEMS.map(
            (item) => `
            <div class="preview-card" data-play="${item.id}">
              <div class="preview-thumb" style="aspect-ratio:2/3;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <span class="preview-badge">${escapeHtml(item.badge)}</span>
              </div>
              <div style="padding:8px 10px;">
                <div style="font-size:13px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(item.title)}</div>
                <div style="font-size:11px;color:var(--text-muted);margin-top:2px;">评分 ${escapeHtml(item.score)}</div>
              </div>
            </div>
          `
          ).join('')}
        </div>
      `;
    } else if (activeLayout === 'landscapeGrid') {
      bodyHtml = `
        <div style="display:grid;grid-template-columns:repeat(${vp.colsLandscape},minmax(0,1fr));gap:12px;">
          ${PREVIEW_ITEMS.map(
            (item) => `
            <div class="preview-card" data-play="${item.id}">
              <div class="preview-thumb" style="aspect-ratio:16/9;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <span class="preview-badge">${escapeHtml(item.badge)}</span>
              </div>
              <div style="padding:10px;">
                <div style="font-size:13px;font-weight:700;">${escapeHtml(item.title)}</div>
                <div style="font-size:11.5px;color:var(--text-muted);margin-top:2px;">${escapeHtml(item.subtitle)}</div>
              </div>
            </div>
          `
          ).join('')}
        </div>
      `;
    } else if (activeLayout === 'waterfall') {
      const cols = activeViewport === 'mobile' ? 2 : activeViewport === 'tablet' ? 3 : 4;
      bodyHtml = `
        <div style="column-count:${cols};column-gap:12px;">
          ${PREVIEW_ITEMS.map(
            (item) => `
            <div class="preview-card" data-play="${item.id}" style="break-inside:avoid;margin-bottom:12px;">
              <div class="preview-thumb" style="aspect-ratio:${item.aspectRatio};">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <span class="preview-badge">${escapeHtml(item.badge)}</span>
              </div>
              <div style="padding:8px 10px;">
                <div style="font-size:13px;font-weight:700;">${escapeHtml(item.title)}</div>
                <div style="font-size:11px;color:var(--text-muted);">比例 ${item.aspectRatio} · ${escapeHtml(item.creator)}</div>
              </div>
            </div>
          `
          ).join('')}
        </div>
      `;
    } else if (activeLayout === 'bannerCarousel') {
      const cols = activeViewport === 'mobile' ? 1 : 2;
      bodyHtml = `
        <div style="display:grid;grid-template-columns:repeat(${cols},minmax(0,1fr));gap:14px;">
          ${PREVIEW_ITEMS.slice(0, 2)
            .map(
              (item) => `
            <div class="preview-card" data-play="${item.id}" style="position:relative;">
              <div class="preview-thumb" style="aspect-ratio:16/9;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <div style="position:absolute;inset:0;background:linear-gradient(to top,rgba(7,10,17,0.86),transparent 55%);display:flex;flex-direction:column;justify-content:flex-end;padding:16px;color:#fff;">
                  <span class="badge badge-primary" style="width:fit-content;margin-bottom:6px;background:#4F5BD5;color:#fff;">焦点推荐 · ${escapeHtml(item.badge)}</span>
                  <strong style="font-size:16px;">${escapeHtml(item.title)}</strong>
                  <span style="font-size:12px;opacity:0.85;">${escapeHtml(item.subtitle)}</span>
                </div>
              </div>
            </div>
          `
            )
            .join('')}
        </div>
      `;
    } else if (activeLayout === 'horizontalRail') {
      const cardW = activeViewport === 'mobile' ? '150px' : '210px';
      bodyHtml = `
        <div style="display:flex;gap:12px;overflow-x:auto;padding-bottom:8px;">
          ${PREVIEW_ITEMS.map(
            (item) => `
            <div class="preview-card" data-play="${item.id}" style="flex:0 0 ${cardW};">
              <div class="preview-thumb" style="aspect-ratio:16/10;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <span class="preview-badge">${escapeHtml(item.badge)}</span>
              </div>
              <div style="padding:8px 10px;">
                <div style="font-size:13px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(item.title)}</div>
                <div style="font-size:11px;color:var(--text-muted);">${escapeHtml(item.creator)}</div>
              </div>
            </div>
          `
          ).join('')}
        </div>
      `;
    } else if (activeLayout === 'shortFeed') {
      const cols = activeViewport === 'mobile' ? 2 : activeViewport === 'tablet' ? 3 : 5;
      bodyHtml = `
        <div style="display:grid;grid-template-columns:repeat(${cols},minmax(0,1fr));gap:12px;">
          ${PREVIEW_ITEMS.slice(0, 5)
            .map(
              (item) => `
            <div class="preview-card" data-play="${item.id}" style="position:relative;">
              <div class="preview-thumb" style="aspect-ratio:9/16;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
                <div style="position:absolute;inset:0;background:linear-gradient(to top,rgba(7,10,17,0.88),transparent 48%);display:flex;flex-direction:column;justify-content:flex-end;padding:10px;color:#fff;">
                  <div style="font-size:12px;font-weight:700;line-height:1.3;">${escapeHtml(item.title)}</div>
                  <div style="display:flex;justify-content:space-between;font-size:10.5px;opacity:0.85;margin-top:6px;">
                    <span>@${escapeHtml(item.creator)}</span>
                    <span>♥ ${escapeHtml(item.likes)}</span>
                  </div>
                </div>
              </div>
            </div>
          `
            )
            .join('')}
        </div>
      `;
    } else {
      const cols = activeViewport === 'desktop' ? 2 : 1;
      bodyHtml = `
        <div style="display:grid;grid-template-columns:repeat(${cols},minmax(0,1fr));gap:10px;">
          ${PREVIEW_ITEMS.map(
            (item) => `
            <div class="preview-card" data-play="${item.id}" style="display:flex;align-items:center;gap:12px;padding:10px;">
              <div class="preview-thumb" style="width:108px;aspect-ratio:16/9;border-radius:8px;flex-shrink:0;">
                <img src="${escapeHtml(item.cover)}" alt="${escapeHtml(item.title)}" />
              </div>
              <div style="min-width:0;flex:1;">
                <div style="display:flex;align-items:center;gap:6px;">
                  <strong style="font-size:13.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(item.title)}</strong>
                  <span class="badge badge-primary">${escapeHtml(item.badge)}</span>
                </div>
                <div style="font-size:12px;color:var(--text-muted);margin-top:3px;">${escapeHtml(item.subtitle)}</div>
              </div>
            </div>
          `
          ).join('')}
        </div>
      `;
    }

    frame.innerHTML = `
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:12px;">
        <strong style="font-size:14px;">模拟客户端内容区 · ${escapeHtml(vp.label)}</strong>
        <span style="font-size:11.5px;color:var(--text-muted);">点击任意卡片可试播开源测试流</span>
      </div>
      ${bodyHtml}
    `;

    frame.querySelectorAll<HTMLElement>('[data-play]').forEach((card) => {
      card.addEventListener('click', () => {
        const id = card.getAttribute('data-play');
        const found = PREVIEW_ITEMS.find((i) => i.id === id);
        if (found) openVideoModal(found);
      });
    });
  };

  const layoutKeys = Object.keys(LAYOUT_HINT_META) as LayoutHint[];
  const viewportKeys = Object.keys(VIEWPORT_SPECS) as ViewportSize[];

  root.innerHTML = `
    <div class="section-header">
      <div>
        <h2 class="section-title">响应式布局预览工坊（LayoutHint 模拟器）</h2>
        <p class="section-desc">YSP-v2 用 7 种语义化排版提示取代了旧版繁琐的 24 项像素级样式参数，由客户端随屏幕断点自适应渲染。</p>
      </div>
    </div>

    <div class="card" style="margin-bottom:16px;">
      <div style="display:flex;flex-wrap:wrap;gap:14px;align-items:center;justify-content:space-between;margin-bottom:12px;">
        <div>
          <div class="form-label">1. 切换语义化布局（layoutHint）</div>
          <div class="pill-group" id="pv-layout-pills">
            ${layoutKeys
              .map(
                (key) =>
                  `<button class="pill ${key === activeLayout ? 'active' : ''}" data-layout="${key}">${escapeHtml(LAYOUT_HINT_META[key].name)} (${key})</button>`
              )
              .join('')}
          </div>
        </div>
        <div>
          <div class="form-label">2. 切换目标设备视口</div>
          <div class="pill-group" id="pv-vp-pills">
            ${viewportKeys
              .map(
                (vp) =>
                  `<button class="pill ${vp === activeViewport ? 'active' : ''}" data-vp="${vp}">${escapeHtml(VIEWPORT_SPECS[vp].label)}</button>`
              )
              .join('')}
          </div>
        </div>
      </div>
      <div id="pv-spec-bar" style="padding-top:12px;border-top:1px solid var(--border);"></div>
    </div>

    <div class="viewport-stage-wrap">
      <div class="viewport-frame" id="pv-frame"></div>
    </div>
  `;

  root.querySelectorAll<HTMLButtonElement>('[data-layout]').forEach((btn) => {
    btn.addEventListener('click', () => {
      root.querySelectorAll('[data-layout]').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      activeLayout = btn.getAttribute('data-layout') as LayoutHint;
      renderStage();
    });
  });

  root.querySelectorAll<HTMLButtonElement>('[data-vp]').forEach((btn) => {
    btn.addEventListener('click', () => {
      root.querySelectorAll('[data-vp]').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      activeViewport = btn.getAttribute('data-vp') as ViewportSize;
      renderStage();
    });
  });

  renderStage();
  return root;
}
