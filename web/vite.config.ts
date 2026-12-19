import { defineConfig, type Plugin } from 'vite';
import { execSync } from 'node:child_process';

function sha(): string {
  try { return execSync('git rev-parse --short HEAD').toString().trim(); } catch { return 'dev'; }
}
const BUILD = `${new Date().toISOString().slice(0, 16).replace(/[-:T]/g, '')}-${sha()}`;

// Writes version.json next to the game so open tabs can tell a newer build is live.
const versionFile = (): Plugin => ({
  name: 'version-file',
  apply: 'build',
  generateBundle() {
    this.emitFile({ type: 'asset', fileName: 'version.json', source: JSON.stringify({ build: BUILD }) });
  },
});

export default defineConfig({
  base: './',
  define: { __BUILD__: JSON.stringify(BUILD) },
  build: { target: 'es2022', chunkSizeWarningLimit: 2000 },
  plugins: [versionFile()],
});
