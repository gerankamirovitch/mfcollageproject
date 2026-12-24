import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  server: {
    // Запросы /api перенаправляются на backend, поэтому CORS не нужен
    proxy: { '/api': 'http://localhost:5000' },
  },
})
