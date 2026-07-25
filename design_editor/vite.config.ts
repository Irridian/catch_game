import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  server: {
    port: 3000,
    open: true,
    proxy: {
      '/kie-api': {
        target: 'https://api.kie.ai',
        changeOrigin: true,
        secure: false,
        rewrite: (path) => path.replace(/^\/kie-api/, ''),
      },
    },
  },
});
