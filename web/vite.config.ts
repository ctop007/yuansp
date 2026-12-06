import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin } from 'vite';

// 获取当前配置文件目录
const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SOURCES_DIR = path.resolve(__dirname, '../sources');
const PUBLIC_SOURCES_DIR = path.resolve(__dirname, 'public/sources');

/**
 * 递归复制目录内容到目标位置（用于将 ../sources 同步到 web/public/sources）
 */
function copyDirRecursive(srcDir: string, destDir: string): void {
  if (!fs.existsSync(srcDir)) return;
  fs.mkdirSync(destDir, { recursive: true });
  for (const entry of fs.readdirSync(srcDir, { withFileTypes: true })) {
    const srcPath = path.join(srcDir, entry.name);
    const destPath = path.join(destDir, entry.name);
    if (entry.isDirectory()) {
      copyDirRecursive(srcPath, destPath);
    } else if (entry.isFile()) {
      fs.copyFileSync(srcPath, destPath);
    }
  }
}

/**
 * 同步源仓库索引、示例源与 Schema 到 public/sources，确保 dev 与 build 均能直接访问
 */
function syncSourcesToPublic(): void {
  fs.mkdirSync(PUBLIC_SOURCES_DIR, { recursive: true });
  for (const sub of ['registry', 'demos', 'schema']) {
    copyDirRecursive(path.join(SOURCES_DIR, sub), path.join(PUBLIC_SOURCES_DIR, sub));
  }
}

/**
 * Vite 插件：在开发服务器启动与构建开始时自动执行源文件同步
 */
function syncSourcesPlugin(): Plugin {
  return {
    name: 'yuansp-sync-sources',
    buildStart() {
      syncSourcesToPublic();
    },
    configureServer(server) {
      syncSourcesToPublic();
      // 监听 ../sources 目录变动，实时刷新同步到 public/sources
      server.watcher.add(SOURCES_DIR);
      server.watcher.on('change', (changedPath) => {
        if (changedPath.startsWith(SOURCES_DIR)) {
          syncSourcesToPublic();
        }
      });
    },
  };
}

export default defineConfig({
  // 使用相对路径以兼容根目录部署与 GitHub Pages 子路径部署
  base: './',
  plugins: [syncSourcesPlugin()],
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    sourcemap: false,
  },
});
