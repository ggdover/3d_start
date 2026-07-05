import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fbxDir = path.resolve(__dirname, '../fbx');
const root = path.resolve(__dirname, '..');
const publicDir = path.join(root, 'public');

const files = fs
  .readdirSync(fbxDir)
  .filter((f) => f.endsWith('.fbx'))
  .sort((a, b) => a.localeCompare(b, undefined, { sensitivity: 'base' }));

const manifest = JSON.stringify(files, null, 2);
fs.writeFileSync(path.join(root, 'fbx-manifest.json'), manifest);
fs.mkdirSync(publicDir, { recursive: true });
fs.writeFileSync(path.join(publicDir, 'fbx-manifest.json'), manifest);
console.log(`Generated manifest with ${files.length} FBX files.`);
