import './style.css';
import { renderHomeView } from './views/homeView.ts';
import { renderStoreView } from './views/storeView.ts';
import { renderStudioView } from './views/studioView.ts';
import { renderLayoutPreviewView } from './views/layoutPreviewView.ts';

type TabKey = 'home' | 'store' | 'studio' | 'preview';

const THEME_STORAGE_KEY = 'yuansp_web_theme';

/**
 * 初始化全局主题（默认读取本地记忆或跟随系统明暗偏好）
 */
function initTheme(): 'light' | 'dark' {
  const saved = localStorage.getItem(THEME_STORAGE_KEY);
  if (saved === 'light' || saved === 'dark') {
    document.documentElement.setAttribute('data-theme', saved);
    return saved;
  }
  const prefersDark = window.matchMedia?.('(prefers-color-scheme: dark)').matches;
  const resolved = prefersDark ? 'dark' : 'light';
  document.documentElement.setAttribute('data-theme', resolved);
  return resolved;
}

/**
 * 弹出轻量操作提示吐司
 */
function showToast(message: string): void {
  const existing = document.querySelector('.toast');
  if (existing) existing.remove();
  const toast = document.createElement('div');
  toast.className = 'toast';
  toast.textContent = message;
  document.body.appendChild(toast);
  window.setTimeout(() => {
    toast.remove();
  }, 2400);
}

/**
 * 挂载单页应用框架与 4 大交互视图切换逻辑
 */
function mountApp(): void {
  const appEl = document.querySelector<HTMLElement>('#app');
  if (!appEl) return;

  let currentTheme = initTheme();
  let activeTab: TabKey = 'home';
  let studioInitialJson: string | undefined;

  // 支持通过 URL Hash 恢复页签（如 #store / #studio / #preview）
  const hashTab = window.location.hash.replace(/^#/, '') as TabKey;
  if (['home', 'store', 'studio', 'preview'].includes(hashTab)) {
    activeTab = hashTab;
  }

  appEl.innerHTML = `
    <header class="topbar">
      <div class="topbar-inner">
        <div class="brand" id="brand-home">
          <span class="brand-mark">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
              <polygon points="6,4 20,12 6,20"></polygon>
            </svg>
          </span>
          <span>猿视频 YuanSP</span>
          <span class="brand-sub">YSP-v2</span>
        </div>

        <nav class="nav-tabs" aria-label="主导航">
          <button class="nav-tab" data-tab="home">开源主页</button>
          <button class="nav-tab" data-tab="store">源商店浏览器</button>
          <button class="nav-tab" data-tab="studio">YSP-v2 源工坊</button>
          <button class="nav-tab" data-tab="preview">响应式布局工坊</button>
        </nav>

        <div class="topbar-actions">
          <button class="btn btn-sm" id="theme-toggle-btn" title="切换明暗主题">
            ${currentTheme === 'dark' ? '切换浅色' : '切换深色'}
          </button>
          <a class="btn btn-sm btn-primary" href="https://github.com/yuansp/yuansp" target="_blank" rel="noopener noreferrer">
            GitHub 仓库
          </a>
        </div>
      </div>
    </header>

    <main class="main-container" id="view-outlet"></main>

    <footer class="footer">
      <div>猿视频（YuanSP 261206）· 纯净无后台开源模块化媒体框架 · 仅支持公开合法开源测试资源</div>
    </footer>
  `;

  const outlet = appEl.querySelector<HTMLElement>('#view-outlet')!;
  const themeBtn = appEl.querySelector<HTMLButtonElement>('#theme-toggle-btn')!;

  const switchTab = (next: TabKey, extraJson?: string) => {
    activeTab = next;
    if (extraJson !== undefined) {
      studioInitialJson = extraJson;
    }
    window.history.replaceState(null, '', `#${next}`);
    renderCurrentView();
  };

  const renderCurrentView = () => {
    appEl.querySelectorAll<HTMLButtonElement>('.nav-tab').forEach((btn) => {
      btn.classList.toggle('active', btn.getAttribute('data-tab') === activeTab);
    });

    outlet.innerHTML = '';
    if (activeTab === 'home') {
      outlet.appendChild(renderHomeView((target) => switchTab(target as TabKey)));
    } else if (activeTab === 'store') {
      outlet.appendChild(
        renderStoreView({
          onToast: showToast,
          onEditInStudio: (jsonText) => switchTab('studio', jsonText),
        })
      );
    } else if (activeTab === 'studio') {
      outlet.appendChild(renderStudioView({ onToast: showToast }, studioInitialJson));
      studioInitialJson = undefined;
    } else if (activeTab === 'preview') {
      outlet.appendChild(renderLayoutPreviewView());
    }
  };

  appEl.querySelector('#brand-home')?.addEventListener('click', () => switchTab('home'));
  appEl.querySelectorAll<HTMLButtonElement>('.nav-tab').forEach((btn) => {
    btn.addEventListener('click', () => {
      const tab = btn.getAttribute('data-tab') as TabKey;
      if (tab) switchTab(tab);
    });
  });

  themeBtn.addEventListener('click', () => {
    currentTheme = currentTheme === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', currentTheme);
    localStorage.setItem(THEME_STORAGE_KEY, currentTheme);
    themeBtn.textContent = currentTheme === 'dark' ? '切换浅色' : '切换深色';
  });

  renderCurrentView();
}

mountApp();
