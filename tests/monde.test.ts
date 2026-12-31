import { describe, expect, it } from 'vitest';
import { B, MATIERES, OBJETS, RECETTES, info } from '../src/blocks';
import { FACES, M, W, eclaire, maille } from '../src/mesher';
import { Generateur, H, T, idx } from '../src/worldgen';

const vide = () => new Uint8Array(W * W * H);
const at = (x: number, y: number, z: number) => x + M + (z + M) * W + y * W * W;

describe('génération', () => {
  it('est déterministe', () => {
    expect(new Generateur(42).parcelle(0, 0)).toEqual(new Generateur(42).parcelle(0, 0));
    expect(new Generateur(42).parcelle(0, 0)).not.toEqual(new Generateur(43).parcelle(0, 0));
  });
  it('place toujours six phares distincts, avec leur cœur au bon endroit', () => {
    for (let s = 1; s <= 40; s++) {
      const g = new Generateur(s * 7919), ph = g.phares();
      expect(ph.map((p) => p.n), `graine ${s}`).toEqual([-1, 0, 1, 2, 3, 4]);
      if (s > 6) continue;
      for (const p of ph) {
        const cx = Math.floor(p.x / T), cz = Math.floor(p.z / T);
        expect(g.parcelle(cx, cz)[idx(p.x - cx * T, p.y, p.z - cz * T)]).toBe(p.n < 0 ? B.COEUR_VIF : B.COEUR);
      }
    }
  });
  it('offre assez d’éclats pour raviver tous les phares', () => {
    const g = new Generateur(5);
    let n = 0;
    for (let x = -8; x <= 8; x++) for (let z = -8; z <= 8; z++) for (const b of g.parcelle(x, z)) if (b === B.ECLAT) n++;
    expect(n).toBeGreaterThan(26 * 3);
  });
  it('dispose un souffleur dégagé sur chaque île', () => {
    const g = new Generateur(9);
    for (const ile of g.ilesAutour(0, 0, 2)) {
      const v = g.souffleur(ile), cx = Math.floor(v.x / T), cz = Math.floor(v.z / T), p = g.parcelle(cx, cz);
      expect(p[idx(v.x - cx * T, v.y, v.z - cz * T)]).toBe(B.SOUFFLEUR);
      expect(p[idx(v.x - cx * T, v.y + 1, v.z - cz * T)]).toBe(B.VIDE);
    }
  });
});

describe('maillage', () => {
  it('oriente les faces vers l’extérieur', () => {
    for (const { N, T: t, B: b } of FACES)
      expect([t[1] * b[2] - t[2] * b[1], t[2] * b[0] - t[0] * b[2], t[0] * b[1] - t[1] * b[0]].map((v) => v + 0)).toEqual(N);
  });
  it('donne 6 faces à un bloc isolé et masque les faces cachées', () => {
    const v = vide(); v[at(5, 40, 5)] = B.SEL;
    expect(maille(v).opaque.length).toBe(6 * 32);
    v[at(6, 40, 5)] = B.SEL;
    expect(maille(v).opaque.length).toBe(10 * 32);
  });
  it('sépare les matières transparentes', () => {
    const v = vide(); v[at(5, 40, 5)] = B.VERRE; v[at(6, 40, 5)] = B.VERRE;
    const r = maille(v);
    expect(r.opaque.length).toBe(0); expect(r.clair.length).toBe(10 * 32);
  });
  it('propage la lumière avec atténuation', () => {
    const v = vide(); v[at(5, 40, 5)] = B.LANTERNE;
    const { halo, ciel } = eclaire(v);
    expect(halo[at(5, 40, 5)]).toBe(10); expect(halo[at(8, 40, 5)]).toBe(7); expect(ciel[at(5, 41, 5)]).toBe(10);
  });
});

describe('matières', () => {
  it('ont des recettes réalisables', () => {
    for (const r of RECETTES) {
      expect(info(r.sortie).nom).toBeTruthy(); expect(r.sortie in OBJETS || MATIERES[r.sortie].posable).toBe(true);
      for (const [b] of r.cout) expect(MATIERES[b].durete).toBeLessThan(Infinity);
    }
  });
});
