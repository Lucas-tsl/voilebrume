// Démarre la vraie application Electron et vérifie qu'un monde se charge.
import { _electron } from 'playwright-core';
const app = await _electron.launch({ args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '.'], env: { ...process.env, VOILEBRUME_ESSAI: '1' } });
const p = await app.firstWindow(), err = [];
p.on('console', (m) => m.type() === 'error' && err.push(m.text())); p.on('pageerror', (e) => err.push(String(e)));
await p.evaluate(() => { localStorage.reglages = JSON.stringify({ nettete: 0.75, portee: 4 }); }); await p.reload();
await p.click('text=Nouvel archipel'); await p.click('text=Ouvrir l’atelier libre');
await p.waitForFunction(() => window.essai.etat() === 'jeu', null, { timeout: 60000 });
await p.evaluate(() => essai.sauve());
console.log('application lancée,', await p.evaluate(() => location.href), 'bureau', await p.evaluate(() => window.bureau), 'erreurs', err);
await app.close(); process.exit(err.length ? 1 : 0);
