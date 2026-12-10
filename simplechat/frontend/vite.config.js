import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  build: {
    // Terraform, terraform/frontend_upload.tf से frontend/build अपलोड करता है।
    outDir: 'build',
    // Amplify कंपोनेंट की वजह से JS बंडल लगभग 800 kB का है। आकार की चेतावनी बंद रखें।
    chunkSizeWarningLimit: 1000,
  },
});
