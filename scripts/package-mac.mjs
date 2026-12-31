// Fabrique Voilebrume.app pour Mac Apple Silicon et Intel, puis une archive par architecture.
// Signature ad hoc : `codesign` sur Mac, `rcodesign` (variable RCODESIGN) ailleurs.
import { execFileSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { packager } from '@electron/packager';
const { version } = JSON.parse(readFileSync('package.json', 'utf8'));
const lance = (c, a, o = {}) => execFileSync(c, a, { stdio: ['ignore', 'ignore', 'pipe'], ...o });
const archs = process.argv[2] ? [process.argv[2]] : ['arm64', 'x64'];
rmSync('release/tmp', { recursive: true, force: true }); mkdirSync('release/tmp/src', { recursive: true });
for (const f of ['dist', 'electron', 'LICENSE', 'CREDITS.md']) cpSync(f, `release/tmp/src/${f}`, { recursive: true });
const { name, productName, description, main, author, license } = JSON.parse(readFileSync('package.json', 'utf8'));
writeFileSync('release/tmp/src/package.json', JSON.stringify({ name, productName, version, description, main, author, license }));
const electronVersion = JSON.parse(readFileSync('node_modules/electron/package.json', 'utf8')).version;
await Promise.all(archs.map(async (arch) => {
  const [sortie] = await packager({
    dir: 'release/tmp/src', name: 'Voilebrume', platform: 'darwin', arch, out: 'release/tmp', overwrite: true, asar: true, electronVersion,
    icon: 'build/icone.icns', appBundleId: 'io.github.lucas-tsl.voilebrume', appCategoryType: 'public.app-category.adventure-games', prune: false, quiet: true,
  });
  const app = path.join(sortie, 'Voilebrume.app');
  if (process.platform === 'darwin') lance('codesign', ['--force', '--deep', '--sign', '-', app]);
  else if (process.env.RCODESIGN) lance(process.env.RCODESIGN, ['sign', app]);
  else console.warn('Application non signée : elle ne démarrera pas sur Apple Silicon.');
  const zip = path.resolve(`release/Voilebrume-${version}-${arch === 'arm64' ? 'Apple-Silicon' : 'Intel'}.zip`);
  if (existsSync(zip)) rmSync(zip);
  const lic = path.join(sortie, 'Licences'); mkdirSync(lic, { recursive: true });
  for (const [de, vers] of [[path.join(sortie, 'LICENSE'), 'Electron.txt'], [path.join(sortie, 'LICENSES.chromium.html'), 'Chromium.html'], ['LICENSE', 'Voilebrume.txt'], ['CREDITS.md', 'Credits.md'],
    ['node_modules/three/LICENSE', 'Three.js.txt'], ['node_modules/@fontsource/bellota/LICENSE', 'Bellota.txt'], ['node_modules/@fontsource/bellota-text/LICENSE', 'Bellota-Text.txt']]) cpSync(de, path.join(lic, vers));
  lance('zip', ['-qry', zip, 'Voilebrume.app', 'Licences'], { cwd: sortie });
  console.log(zip);
}));
