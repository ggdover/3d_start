import { defineConfig } from 'vite';
import path from 'path';
import fs from 'fs';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fbxDir = path.resolve(__dirname, 'fbx');

function serveFbx() {
  return {
    name: 'serve-fbx',
    configureServer(server) {
      server.middlewares.use('/fbx', (req, res, next) => {
        const filePath = path.join(fbxDir, decodeURIComponent(req.url.split('?')[0]));
        if (!filePath.startsWith(fbxDir) || !fs.existsSync(filePath)) {
          return next();
        }
        res.setHeader('Content-Type', 'application/octet-stream');
        fs.createReadStream(filePath).pipe(res);
      });
    },
    configurePreviewServer(server) {
      server.middlewares.use('/fbx', (req, res, next) => {
        const filePath = path.join(fbxDir, decodeURIComponent(req.url.split('?')[0]));
        if (!filePath.startsWith(fbxDir) || !fs.existsSync(filePath)) {
          return next();
        }
        res.setHeader('Content-Type', 'application/octet-stream');
        fs.createReadStream(filePath).pipe(res);
      });
    },
  };
}

export default defineConfig({
  plugins: [serveFbx()],
});
