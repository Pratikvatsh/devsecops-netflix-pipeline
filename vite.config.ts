import { defineConfig, loadEnv } from 'vite'
import react from '@vitejs/plugin-react'
import tsconfigPaths from 'vite-tsconfig-paths'

export default defineConfig(({ mode, command }) => {
  const plugins = [react(), tsconfigPaths()]
  if (command === 'build') return { plugins }

  const token = loadEnv(mode, '.', 'TMDB_').TMDB_READ_TOKEN
  if (!token) throw new Error('Set TMDB_READ_TOKEN in .env to start the catalogue proxy')

  return {
    plugins,
    server: {
      proxy: {
        '^/tmdb/(configuration|genre/(movie|tv)/list|discover/(movie|tv)|(movie|tv)/(popular|top_rated|now_playing|upcoming|airing_today|on_the_air|[0-9]+(/similar)?))(?:[?]|$)': {
          target: 'https://api.themoviedb.org',
          changeOrigin: true,
          rewrite: path => path.replace(/^\/tmdb\//, '/3/'),
          configure(proxy) {
            proxy.on('proxyReq', request => {
              request.removeHeader('cookie')
              request.setHeader('Authorization', 'Bearer ' + token)
            })
          }
        }
      }
    }
  }
})
