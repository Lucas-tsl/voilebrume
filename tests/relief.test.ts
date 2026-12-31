import { expect, it } from 'vitest';
import { B } from '../src/blocks';
import { Joueur } from '../src/joueur';
import { Generateur, H, MER, T, idx } from '../src/worldgen';

it('le monde est continu, varié, et l’eau ne touche jamais une grotte ouverte', () => {
  const biomes = new Set<number>(); let eau = 0, cols = 0, fuites = 0, hMax = 0, trous = 0;
  for (const s of [11, 512]) {
    const g = new Generateur(s);
    for (let cx = -14; cx < 14; cx += 3) for (let cz = -14; cz < 14; cz += 3) {
      const p = g.parcelle(cx, cz);
      for (let z = 1; z < T - 1; z++) for (let x = 1; x < T - 1; x++) {
        cols++; if (p[idx(x, 0, z)] !== B.SOCLE) trous++;
        if (p[idx(x, MER, z)] === B.EAU) eau++;
        for (let y = 3; y <= MER; y++) if (p[idx(x, y, z)] === B.EAU) for (const d of [1, -1, T, -T, -T * T]) if (p[idx(x, y, z) + d] === 0) fuites++;
      }
      for (let k = 0; k < T; k += 6) { const c = g.sol(cx * T + k, cz * T + k); biomes.add(c.biome); hMax = Math.max(hMax, c.haut); }
    }
  }
  console.log('eau', ((eau / cols) * 100).toFixed(1), '%', 'biomes', [...biomes], 'haut', hMax, 'fuites', fuites);
  expect(trous).toBe(0); expect(biomes.size).toBe(5); expect(hMax).toBeLessThan(H - 8);
  expect(eau / cols).toBeGreaterThan(0.03); expect(eau / cols).toBeLessThan(0.4); expect(fuites).toBe(0);
}, 30000);
it('on flotte et on remonte sur la berge', () => {
  const m = { solide: (_x: number, y: number, z: number) => y < 5 || (z < -4 && y < 10), eau: (_x: number, y: number, z: number) => y >= 5 && y < 10 && z >= -4 };
  const j = Object.assign(new Joueur(), { x: 0.5, y: 6, z: 0.5 });
  for (let i = 0; i < 300; i++) j.avance(1 / 60, { avant: 1, cote: 0, saut: true, voile: true, course: false }, 0, m);
  expect(j.y).toBeGreaterThanOrEqual(10); expect(j.z).toBeLessThan(-4);
});
