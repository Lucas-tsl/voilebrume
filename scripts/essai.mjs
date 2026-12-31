// Joue réellement au jeu construit dans un navigateur sans écran et vérifie les gestes clés.
import { chromium } from 'playwright-core';
import { mkdirSync } from 'node:fs';
import { preview } from 'vite';
const quoi = process.argv[2] ?? 'gestes', port = { gestes: 4179, monde: 4180, combat: 4181 }[quoi]; // 'gestes', 'monde' ou 'combat'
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
  await page.click('text=Nouveau monde'); await page.fill('input >> nth=1', 'brise'); await photo('02-creation');
  await page.click(quoi === 'combat' ? 'text=Partir en voyage' : 'text=Voyage paisible');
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
  await page.keyboard.press('KeyE'); await page.click('.recette:has(small:text-is("2 bois-ruban"))'); await photo('05-besace');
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
  await J(() => { essai.jeu().joueur.y = -10; });
  await page.waitForFunction(() => essai.jeu().joueur.y > 20, null, { timeout: 20000 }); ok('une chute hors du monde ramène au phare', true);
  } else if (quoi === 'combat') {
  await J(() => { const j = essai.jeu(); j.menaces.peuple = () => {}; }); // apparitions pilotées par l'essai
  const face = (s, d) => J(([s, d]) => { const j = essai.jeu(), q = j.joueur; j.menaces.vide(); j.lacet = 0; j.tangage = -0.25; const z = q.z - d, y = j.monde.solSous(q.x, q.y + 4, z); j.menaces.nait(s, q.x, y, z); }, [s, d]);
  const attend = (f, a, ms = 20000) => page.waitForFunction(f, a, { timeout: ms }).then(() => true, () => false);
  await J(() => { const j = essai.jeu(), q = j.joueur, i = j.phares[0].ile; let best = null; for (let a = 0; a < 6.28; a += .3) { const x = Math.floor(i.x + Math.cos(a) * 18) + .5, z = Math.floor(i.z + Math.sin(a) * 18) + .5; for (let k = -2; k < 8; k++) for (let l = -1; l < 2; l++) { const y = j.monde.solSous(x + l, 103, z - k); if (y !== null) j.monde.pose(Math.floor(x + l), y, Math.floor(z - k), 0); } const ys = [0, 2, 4, 6].map((d) => j.monde.solSous(x, 103, z - d)); if (ys.every((y) => y !== null && Math.abs(y - ys[0]) < 2)) { best = [x, ys[0], z]; break; } } Object.assign(q, { x: best[0], y: best[1], z: best[2], vx: 0, vy: 0, vz: 0 }); });
  await face('rongelueur', 6);
  ok('le rongelueur approche et entame la flamme', await attend(() => essai.jeu().partie.flamme < 100)); await photo('10-rongelueur');
  await J(() => { const j = essai.jeu(); j.sac.ajoute(essai.O.LAME2); j.partie.choix = j.partie.ceinture.indexOf(essai.O.LAME2); j.partie.flamme = 100; essai.majCeinture(); });
  await face('rongelueur', 3); await page.mouse.move(560, 350); await page.mouse.down();
  ok("l'éventail vainc le rongelueur", await attend(() => essai.jeu().partie.vaincus === 1)); await page.mouse.up();
  await J(() => { essai.jeu().partie.flamme = 100; }); await face('rongelueur', 3); await page.keyboard.down('KeyR');
  ok('la parade réduit le coup', await attend(() => essai.jeu().partie.flamme < 100) && await J(() => essai.jeu().partie.flamme > 95)); await page.keyboard.up('KeyR');
  await J(() => { const j = essai.jeu(); j.partie.heure = 0.75; j.partie.flamme = 100; }); await page.waitForTimeout(500); await face('echassier', 7); await page.waitForTimeout(500); await photo('11-echassier');
  ok("l'échassier frappe la nuit", await attend(() => essai.jeu().partie.flamme < 100));
  await J(() => { essai.jeu().partie.heure = 0.2; }); ok('le jour dissipe les échassiers', await attend(() => essai.jeu().menaces.liste.length === 0));
  await J(() => { essai.jeu().partie.flamme = 100; }); await face('crachesel', 6); await page.waitForTimeout(700); await photo('12-crachesel');
  ok('le crachesel touche à distance', await attend(() => essai.jeu().partie.flamme < 100));
  await J(() => { const j = essai.jeu(); j.partie.flamme = 100; j.sac.ajoute(essai.O.FRONDE); j.sac.ajoute(essai.B.AMBRE, 12); j.partie.choix = j.partie.ceinture.indexOf(essai.O.FRONDE); essai.majCeinture(); j.menaces.vide(); });
  await face('crachesel', 6); await J(() => { const j = essai.jeu(), m = j.menaces.liste[0]; j.tangage = Math.atan2(m.y + .5 - essai.cam.position.y, 6) ; }); await page.mouse.down();
  ok('la fronde vainc à distance et consomme de l’ambre', await attend(() => essai.jeu().partie.vaincus === 2) && await J(() => essai.jeu().sac.nb(essai.B.AMBRE) < 12)); await page.mouse.up();
  // Paliers d'outil : le cuivre résiste à la main, cède au diapason.
  await J(() => { const j = essai.jeu(), q = j.joueur; j.menaces.vide(); j.partie.choix = 6; j.lacet = 0; j.tangage = 0; j.monde.pose(Math.floor(q.x), Math.floor(q.y) + 1, Math.floor(q.z) - 2, essai.B.CUIVRE); });
  await page.mouse.down(); await page.waitForTimeout(3500); ok('le cuivre-chant résiste à la main', await J(() => !essai.jeu().sac.nb(essai.B.CUIVRE)));
  await J(() => essai.jeu().sac.ajoute(essai.O.DIA1)); ok('il cède au diapason de roche', await attend(() => essai.jeu().sac.nb(essai.B.CUIVRE) > 0)); await page.mouse.up();
  // Refuge, nid, fruit, extinction.
  await J(() => { const j = essai.jeu(); j.sac.ajoute(essai.O.REFUGE); j.partie.ceinture[0] = essai.O.REFUGE; j.partie.choix = 0; j.partie.heure = 0.45; }); await page.keyboard.press('KeyR', { delay: 700 }); await page.waitForTimeout(2500); await photo('13-refuge');
  ok('le plan bâtit un refuge', await J(() => Object.values(essai.jeu().partie.modifs).flatMap((m) => Object.values(m)).filter((b) => b === essai.B.TRESSE).length > 60));
  await J(() => { const j = essai.jeu(); j.partie.flamme = 40; j.sac.ajoute(essai.O.FRUIT); j.partie.ceinture[0] = essai.O.FRUIT; j.partie.choix = 0; }); await page.keyboard.press('KeyR', { delay: 700 }); ok('le fruit ranime la flamme', await J(() => essai.jeu().partie.flamme >= 74));
  await J(() => { const j = essai.jeu(), q = j.joueur; j.partie.heure = 0.75; j.lacet = Math.PI; j.tangage = -.6; j.monde.pose(Math.floor(q.x), Math.floor(q.y), Math.floor(q.z) + 2, essai.B.NID); }); await page.waitForTimeout(900); await page.keyboard.press('KeyF');
  ok('dormir au nid mène à l’aube', await J(() => essai.jeu().partie.heure < 0.1 && !!essai.jeu().partie.nid));
  await J(() => { const j = essai.jeu(); j.partie.flamme = 5; j.partie.eclats = 6; j.invul = 0; j.lacet = 0; }); await face('rongelueur', 1.3); // devant le refuge, pas sur son toit
  const fin = await attend(() => essai.jeu().partie.eclats === 3); if (!fin) console.log(await J(() => { const j = essai.jeu(), m = j.menaces.liste[0]; return JSON.stringify({ e: essai.etat(), f: j.partie.flamme, ec: j.partie.eclats, inv: j.invul, q: [j.joueur.x, j.joueur.y, j.joueur.z], m: m && [m.sorte, m.x, m.y, m.z, m.eveil, m.arme] }); }));
  ok("s'éteindre ramène au nid, avec la moitié des éclats", fin && await J(() => { const j = essai.jeu(); return Math.hypot(j.joueur.x - j.partie.nid[0], j.joueur.z - j.partie.nid[2]) < 2; }));
  // Grotte réelle, avec apparitions naturelles.
  await J(() => { const j = essai.jeu(), i = j.phares[0].ile; delete j.menaces.peuple; j.menaces.vide(); j.sac.ajoute(essai.O.PIQUE); j.partie.ceinture[1] = essai.O.PIQUE; j.partie.choix = 1; j.partie.flamme = 100; j.invul = 999; essai.majCeinture(); let y = 4; while (!(j.monde.solide(i.x, y - 1, i.z) && !j.monde.solide(i.x, y, i.z) && !j.monde.solide(i.x, y + 1, i.z))) y++; Object.assign(j.joueur, { x: i.x + .5, y, z: i.z + .5 }); while (j.joueur.occupe(j.monde)) j.joueur.y++; j.tangage = 0; j.lacet = 1; });
  ok('des menaces apparaissent dans les grottes', await J(() => { const j = essai.jeu(); let n = 0; for (let i = 0; i < 600; i++) { j.menaces.actualise(i * .05, .05, j.joueur, false, true); n = Math.max(n, j.menaces.liste.length); } console.log('max', n); return n > 0; })); await page.waitForTimeout(600); await photo('14-grotte');
  } else {
  await J(() => { const j = essai.jeu(), p = j.phares[0]; j.monde.pose(p.x + 3, p.y, p.z, essai.B.LANTERNE); });
  await J(() => { const j = essai.jeu(); j.partie.heure = 0.72; j.partie.phares = [0, 1, 2, 3, 4]; j.lacet = 2.5; j.tangage = .25; }); await page.waitForTimeout(3500); await photo('08-nuit');
  // Sauvegarde relue après rechargement.
  await J(() => essai.sauve()); const modifs = await J(() => JSON.stringify(essai.jeu().partie.modifs));
  await page.reload(); await page.waitForSelector('.partie'); await page.click('.partie button');
  await page.waitForFunction(() => window.essai.etat() === 'jeu', null, { timeout: 90000 });
  ok('la partie est relue à l’identique', (await J(() => JSON.stringify(essai.jeu().partie.modifs))) === modifs);
  await page.keyboard.press('Escape'); await photo('09-pause');
  await J(() => { [...document.querySelectorAll('button')].find((x) => x.textContent === 'Reprendre')?.click(); essai.jeu().joueur.avance = () => {}; });
  // Un point de vue par paysage, plus une rive.
  for (const [k, nom, heure] of [[0, 'bocage', .1], [1, 'foret', .2], [2, 'lande', .44], [3, 'dunes', .3], [4, 'cretes', .12], [9, 'rive', .06]]) {
    const vu = await J(([k, heure]) => {
      const j = essai.jeu(), g = j.monde.gen; let best = null, bs = -1;
      for (let n = 0; n < 2500; n++) { const a = n * 2.4, d = 20 + n * .35, x = Math.round(Math.cos(a) * d), z = Math.round(Math.sin(a) * d), c = g.sol(x, z); if (k === 9 ? c.haut !== 35 : c.biome !== k) continue;
        let t = 0; for (let i = 6; i < 46; i += 8) { const e = g.sol(x, z - i); if (k === 9 ? e.haut < 34 : e.biome === k) t++; if (e.haut > c.haut + 6 && k !== 4) t -= 2; } if (t > bs) { bs = t; best = [x, c.haut, z]; } if (bs >= 5) break; }
      if (!best) return false;
      j.partie.heure = heure; Object.assign(j.joueur, { x: best[0] + .5, y: best[1] + (k === 9 ? 2.2 : k === 4 ? 9 : 5), z: best[2] + .5 }); j.lacet = 0; j.tangage = -.12; return true;
    }, [k, heure]);
    if (!vu) { console.log('paysage absent près du départ :', nom); continue; }
    await page.waitForFunction(() => { const j = essai.jeu(); return j.monde.avancement(j.joueur.x, j.joueur.z, 3) >= 1; }, null, { timeout: 60000 }); 
    // Se dégage des feuillages avant la photo.
    await J(() => { const j = essai.jeu(), q = j.joueur, libre = () => [0, 1, 2, 3, 4, 5, 6, 7, 8].every((k) => [-1, 0, 1].every((l) => !j.monde.bloc(Math.floor(q.x + l), Math.floor(q.y + 1.6), Math.floor(q.z - k)))); for (let n = 0; n < 14 && !libre(); n++) q.y++; if (q.y > j.monde.gen.haut(Math.floor(q.x), Math.floor(q.z)) + 7) j.tangage = -.35; });
    await page.waitForTimeout(1800); await photo('biome-' + nom);
  }
  }
  console.log(quoi, 'triangles', await J(() => essai.rendu.info.render.triangles), 'appels', await J(() => essai.rendu.info.render.calls), 'créatures', await J(() => essai.jeu().faune.liste.length));
} catch (e) { ok('interrompu : ' + e.message.slice(0, 500), false); await photo('erreur').catch(() => {}); }
ok('aucune erreur dans la console', !err.length); if (err.length) console.log([...new Set(err)].slice(0, 6).join('\n---\n'));
await nav.close(); await srv.close(); process.exit();
