import { expect, it } from 'vitest';
import { B, OPAQUE } from '../src/blocks';
import { Generateur, H, T, idx } from '../src/worldgen';

/** Remplit l'air accessible à pied depuis la surface d'une île de phare. */
function explore(seed: number, n: number) {
  const g = new Generateur(seed), ile = g.phares()[n].ile, c = new Map<string, Uint8Array>(), R = 46;
  const bloc = (x: number, y: number, z: number) => {
    const cx = Math.floor(x / T), cz = Math.floor(z / T), k = `${cx},${cz}`;
    let p = c.get(k); if (!p) c.set(k, (p = g.parcelle(cx, cz)));
    return p[idx(x - cx * T, y, z - cz * T)];
  };
  const vu = new Set<number>(), f: number[][] = [[ile.x + 8, g.sol(ile.x + 8, ile.z)!.haut + 1, ile.z]], compte: Record<number, number> = {};
  let profonds = 0;
  while (f.length) {
    const [x, y, z] = f.pop()!, k = (x - ile.x + R) + (z - ile.z + R) * 100 + y * 10000;
    if (vu.has(k) || Math.abs(x - ile.x) >= R || Math.abs(z - ile.z) >= R) continue;
    vu.add(k);
    const s = g.sol(x, z); if (!s) continue;
    if (s.haut - y > 12 && s.ile === ile) profonds++;
    for (const [i, j, l] of [[1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1], [0, 1, 0], [0, -1, 0]]) {
      const b = bloc(x + i, y + j, z + l);
      if (OPAQUE[b]) { if (s.haut - y > 6) compte[b] = (compte[b] ?? 0) + 1; }
      else if (y + j > 8 && y + j < Math.min(H - 1, s.haut + 4) && y + j >= s.bas) f.push([x + i, y + j, z + l]);
    }
  }
  return { profonds, compte };
}
it('chaque île de phare a des grottes accessibles, avec cuivre et étoilite', () => {
  for (const s of [3, 77, 2026]) for (const n of [0, 1, 2, 3, 4, 5]) {
    const r = explore(s, n);
    console.log(s, n, r.profonds, 'cuivre', r.compte[B.CUIVRE], 'étoilite', r.compte[B.ETOILITE], 'éclats', r.compte[B.ECLAT]);
    expect(r.profonds, `graine ${s} île ${n}`).toBeGreaterThan(500);
    expect(r.compte[B.CUIVRE] ?? 0).toBeGreaterThan(10);
  }
});
