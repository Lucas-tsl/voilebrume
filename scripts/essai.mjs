// Joue réellement au jeu construit dans un navigateur sans écran et vérifie les gestes clés.
import { chromium } from 'playwright-core';
import { mkdirSync } from 'node:fs';
import { preview } from 'vite';
const quoi = process.argv[2] ?? 'gestes', port = quoi === 'gestes' ? 4179 : 4180; // 'gestes' ou 'monde'
mkdirSync('captures', { recursive: true });
const srv = await preview({ preview: { port, strictPort: true } });
const nav = await chromium.launch({ executablePath: process.env.CHROME || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox', '--autoplay-policy=no-user-gesture-required'] });
const page = await nav.newPage({ viewport: { width: 1120, height: 700 } });
const err = [];
page.on('console', (m) => { if (m.type() === 'error' || /THREE|shader/i.test(m.text())) err.push(m.text().slice(0, 900)); });
page.on('pageerror', (e) => err.push(String(e.stack).slice(0, 600)));
const ok = (n, v) => { console.log(v ? 'OK   ' : 'ÉCHEC', n); if (!v) process.exitCode = 1; };
const photo = (n) => page.screenshot({ path: `captures/${n}.png` });
const J = (f, a) => page.evaluate(f, a);
try {
  await page.addInitScript(() => { if (!localStorage.reglages) localStorage.reglages = JSON.stringify({ nettete: 0.75, portee: 5 }); });
  await page.goto(`http://localhost:${port}/?essai`);
  await page.waitForTimeout(quoi === 'gestes' ? 7000 : 300); if (quoi === 'gestes') await photo('01-titre');
  await page.click('text=Nouvel archipel'); await page.fill('input >> nth=1', 'brise'); await photo('02-creation');
  await page.click('text=Partir en voyage');
  await page.waitForFunction(() => window.essai.etat() === 'jeu', null, { timeout: 90000 });
  if (quoi === 'gestes') {
  await page.waitForTimeout(3500); await photo('03-depart');
  ok('le personnage est posé au sol', await J(() => essai.jeu().joueur.auSol));
  const z0 = await J(() => ({ ...essai.jeu().joueur }));
  await page.keyboard.down('KeyS'); await page.waitForTimeout(4000); await page.keyboard.up('KeyS');
  ok('il marche', await J((a) => Math.hypot(essai.jeu().joueur.x - a.x, essai.jeu().joueur.z - a.z) > 1, z0));
  await J(() => { essai.jeu().tangage = -1.2; }); await page.waitForTimeout(700);
  await page.mouse.move(560, 350); await J(() => { essai.jeu().tangage = -1.2; });
  await page.mouse.down();
  await page.waitForFunction(() => Object.keys(essai.jeu().partie.sac).length > 0, null, { timeout: 40000 }); await photo('04-creuse'); await page.mouse.up();
  const sac = await J(() => ({ ...essai.jeu().partie.sac })); ok('creuser remplit la besace : ' + JSON.stringify(sac), true);
  const n = await J(() => Object.values(essai.jeu().partie.sac).reduce((a, b) => a + b, 0));
  await J(() => { essai.jeu().tangage = -0.33; }); await page.waitForTimeout(800);
  await page.keyboard.down('KeyR');
  const pose = await page.waitForFunction((n) => Object.values(essai.jeu().partie.sac).reduce((a, b) => a + b, 0) < n, n, { timeout: 12000 }).then(() => true, () => false); await page.keyboard.up('KeyR');
  if (!pose) console.log(await J(() => { const j = essai.jeu(), d = essai.cam.getWorldDirection(essai.cam.position.clone()); return JSON.stringify({ q: [j.joueur.x, j.joueur.y, j.joueur.z], v: j.monde.vise(essai.cam.position, d, 6), c: j.partie.ceinture }); }));
  ok('poser consomme un bloc', pose);
  await J(() => { essai.jeu().sac.ajoute(essai.B.RUBAN, 4); essai.jeu().sac.ajoute(essai.B.SEL, 5); });
  await page.keyboard.press('KeyE'); await page.click('.recette:has-text("Ruban tressé")'); await photo('05-besace');
  ok('façonner fonctionne', await J(() => essai.jeu().partie.sac[essai.B.TRESSE] === 4));
  await page.keyboard.press('KeyE');
  // Phare : on se place à côté avec les éclats requis.
  await J(() => { const j = essai.jeu(), p = j.phares[1]; Object.assign(j.joueur, { x: p.x + .5, y: p.y - 3, z: p.z + 5.5, vx: 0, vy: 0, vz: 0 }); j.lacet = 0; j.tangage = .3; });
  await page.waitForFunction(() => { const j = essai.jeu(); return j.monde.avancement(j.joueur.x, j.joueur.z, 2) >= 1; }, null, { timeout: 90000 });
  await page.waitForTimeout(1500); await page.keyboard.press('KeyF');
  ok('sans éclats, le phare refuse', await J(() => essai.jeu().partie.phares.length === 0));
  await J(() => { essai.jeu().partie.eclats = 9; }); await page.keyboard.press('KeyF'); await page.waitForTimeout(2500); await photo('06-phare');
  ok('avec éclats, il se ravive et les consomme', await J(() => essai.jeu().partie.phares.length === 1 && essai.jeu().partie.eclats === 6));
  // Souffleur puis vol plané.
  await J(() => { const j = essai.jeu(), i = j.phares[1].ile, v = j.monde.gen.souffleur(i); Object.assign(j.joueur, { x: v.x + .5, y: v.y + 1.2, z: v.z + .5, vy: 0 }); j.tangage = -.2; j.lacet = Math.atan2(i.x - v.x, i.z - v.z); });
  await page.keyboard.down('Space'); await page.keyboard.down('KeyW');
  await page.waitForFunction(() => essai.jeu().joueur.plane, null, { timeout: 30000 }); await page.waitForTimeout(3500); await photo('07-vol');
  ok('le souffleur lance en vol plané', true);
  await page.keyboard.up('Space'); await page.keyboard.up('KeyW');
  await J(() => { essai.jeu().joueur.y = 2; });
  await page.waitForFunction(() => essai.jeu().joueur.y > 20, null, { timeout: 20000 }); ok('la brume ramène au phare', true);
  } else {
  await J(() => { const j = essai.jeu(), p = j.phares[0]; j.monde.pose(p.x + 3, p.y, p.z, essai.B.LANTERNE); });
  await J(() => { const j = essai.jeu(); j.partie.heure = 0.72; j.partie.phares = [0, 1, 2, 3, 4]; j.lacet = 2.5; j.tangage = .25; }); await page.waitForTimeout(3500); await photo('08-nuit');
  // Sauvegarde relue après rechargement.
  await J(() => essai.sauve()); const modifs = await J(() => JSON.stringify(essai.jeu().partie.modifs));
  await page.reload(); await page.waitForSelector('.partie'); await page.click('.partie button');
  await page.waitForFunction(() => window.essai.etat() === 'jeu', null, { timeout: 90000 });
  ok('la partie est relue à l’identique', (await J(() => JSON.stringify(essai.jeu().partie.modifs))) === modifs);
  await page.keyboard.press('Escape'); await photo('09-pause');
  for (const [k, nom] of [[1, 'salines'], [2, 'corail'], [3, 'orgues'], [0, 'prairie']]) {
    await J(() => { const b = [...document.querySelectorAll('button')].find((x) => x.textContent === 'Reprendre'); b?.click(); });
    await J((k) => { const j = essai.jeu(), i = j.phares.filter((p) => p.n >= -1).map((p) => p.ile).find((i) => i.biome === k); j.partie.heure = [.12, .2, .47, .08][k]; const s = j.monde.gen.sol(i.x + 14, i.z + 10) ?? { haut: 60 }; j.joueur.avance = () => {}; Object.assign(j.joueur, { x: i.x + 27, y: s.haut + 13, z: i.z + 27 }); j.lacet = .78; j.tangage = -.35; }, k);
    await page.waitForFunction(() => { const j = essai.jeu(); return j.monde.avancement(j.joueur.x, j.joueur.z, 2) >= 1; }, null, { timeout: 90000 }); await page.waitForTimeout(2500); await photo('biome-' + nom);
  }
  }
  console.log(quoi, 'triangles', await J(() => essai.rendu.info.render.triangles), 'appels', await J(() => essai.rendu.info.render.calls), 'créatures', await J(() => essai.jeu().faune.liste.length));
} catch (e) { ok('interrompu : ' + e.message.slice(0, 500), false); await photo('erreur').catch(() => {}); }
ok('aucune erreur dans la console', !err.length); if (err.length) console.log([...new Set(err)].slice(0, 6).join('\n---\n'));
await nav.close(); await srv.close(); process.exit();
