import { defineConfig, type Plugin } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'

function kbContentPlugin(): Plugin {
  const repoRoot = path.resolve(__dirname, '..')
  const scriptPath = path.join(repoRoot, 'scripts', 'build_site_data.py')
  const watchedDirs = [
    '10-knowledge',
    '20-findings',
    '30-experience',
    '40-courses',
    '50-resources',
    '60-glossary',
    'assets',
  ].map((d) => path.join(repoRoot, d))
  const roadmapFile = path.join(repoRoot, 'ROADMAP.md')

  function copySqlWasm() {
    const wasmSrc = path.resolve(__dirname, 'node_modules', 'sql.js', 'dist', 'sql-wasm.wasm')
    const publicDir = path.resolve(__dirname, 'public')
    if (fs.existsSync(wasmSrc)) {
      fs.mkdirSync(publicDir, { recursive: true })
      fs.copyFileSync(wasmSrc, path.join(publicDir, 'sql-wasm.wasm'))
    }
  }

  return {
    name: 'kb-content-sync',
    buildStart() {
      copySqlWasm()
    },
    configureServer(server) {
      copySqlWasm()
      for (const dir of watchedDirs) {
        if (fs.existsSync(dir)) server.watcher.add(dir)
      }
      if (fs.existsSync(roadmapFile)) server.watcher.add(roadmapFile)

      let timer: ReturnType<typeof setTimeout> | null = null
      const rebuild = (changedPath: string) => {
        const rel = path.relative(repoRoot, changedPath).replace(/\\/g, '/')
        if (rel.startsWith('web/') || rel.startsWith('.git/')) return
        if (!/\.(md|yml|yaml|sql|py|png)$/i.test(rel)) return
        if (timer) clearTimeout(timer)
        timer = setTimeout(() => {
          try {
            execFileSync('python', [scriptPath], { cwd: repoRoot, stdio: 'inherit' })
            server.ws.send({ type: 'custom', event: 'kb-data-updated' })
          } catch (err) {
            console.error('[kb-content-sync] rebuild failed:', err)
          }
        }, 180)
      }

      server.watcher.on('change', rebuild)
      server.watcher.on('add', rebuild)
      server.watcher.on('unlink', rebuild)
    },
    closeBundle() {
      const distDir = path.resolve(__dirname, 'dist')
      const indexHtml = path.join(distDir, 'index.html')
      if (fs.existsSync(indexHtml)) {
        fs.copyFileSync(indexHtml, path.join(distDir, '404.html'))
        fs.writeFileSync(path.join(distDir, '.nojekyll'), '')
      }
    },
  }
}

export default defineConfig({
  base: process.env.GITHUB_PAGES === 'true' ? '/verzol-knowledge-base/' : '/',
  plugins: [react(), tailwindcss(), kbContentPlugin()],
  server: {
    port: 5173,
    fs: {
      allow: ['..'],
    },
  },
})
