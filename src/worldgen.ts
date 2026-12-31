import { B } from './blocks';
import { bruit2, bruit3, fbm2, hash } from './noise';

export const T = 24;           // côté d'une parcelle
export const H = 104;          // hauteur du monde
export const BRUME = 6;        // surface de la mer de brume
export const MAILLE = 84;      // espacement moyen des îles
export const idx = (x: number, y: number, z: number) => x + z * T + y * T * T;

export type Biome = 0 | 1 | 2 | 3;
export const BIOMES = ['Prairie de mousse-lune', 'Salines roses', 'Jardin de corail', 'Orgues d’ambre'];

export interface Ile {
  ci: number; cj: number; x: number; z: number; r: number; alt: number; biome: Biome;
  /** -1 = île d'origine, 0..4 = phare à raviver, null = île simple. */
  phare: number | null;
}
export interface Phare { n: number; x: number; y: number; z: number; ile: Ile; cout: number }
interface Colonne { haut: number; bas: number; d: number; ile: Ile }

const COUTS = [3, 4, 5, 6, 8];

export class Generateur {
  private iles = new Map<string, Ile | null>();
  private sites = new Map<string, number>();
  constructor(readonly seed: number) {
    this.sites.set('0,0', -1);
    const a0 = hash(seed, 7, 7) * Math.PI * 2;
    const dist = [1.5, 2, 2.6, 3.1, 3.8];
    for (let n = 0; n < 5; n++) {
      const a = a0 + (n * 2 * Math.PI * 2) / 5 + (hash(seed, n, 91) - 0.5) * 0.5;
      this.sites.set(`${Math.round(Math.cos(a) * dist[n])},${Math.round(Math.sin(a) * dist[n])}`, n);
    }
  }

  ile(ci: number, cj: number): Ile | null {
    const k = `${ci},${cj}`;
    let v = this.iles.get(k);
    if (v === undefined) {
      const s = this.seed, phare = this.sites.get(k) ?? null;
      if (phare === null && hash(s, ci, cj, 1) < 0.24) v = null;
      else {
        const j = phare === -1 ? 0 : MAILLE * 0.2;
        v = {
          ci, cj, phare,
          x: Math.round(ci * MAILLE + (hash(s, ci, cj, 2) - 0.5) * 2 * j),
          z: Math.round(cj * MAILLE + (hash(s, ci, cj, 3) - 0.5) * 2 * j),
          r: phare !== null ? 32 + hash(s, ci, cj, 4) * 5 : 17 + hash(s, ci, cj, 4) * 19,
          alt: phare === -1 ? 60 : Math.round((phare !== null ? 54 : 44) + hash(s, ci, cj, 5) * 16),
          biome: (phare === -1 ? 0 : phare !== null ? (phare + 1) % 4 : Math.floor(hash(s, ci, cj, 6) * 4)) as Biome,
        };
      }
      this.iles.set(k, v);
    }
    return v;
  }

  ilesAutour(x: number, z: number, n = 1): Ile[] {
    const ci = Math.round(x / MAILLE), cj = Math.round(z / MAILLE), out: Ile[] = [];
    for (let i = -n; i <= n; i++) for (let j = -n; j <= n; j++) {
      const v = this.ile(ci + i, cj + j);
      if (v) out.push(v);
    }
    return out;
  }

  private colonne(ile: Ile, x: number, z: number): Colonne | null {
    const s = this.seed, dx = x - ile.x, dz = z - ile.z, dist = Math.hypot(dx, dz);
    if (dist > ile.r * 1.35) return null;
    const d = dist / (ile.r * (1 + (ile.phare !== null ? 0.16 : 0.3) * fbm2(s + 11, x * 0.035, z * 0.035, 2)));
    if (d >= 1) return null;
    let relief: number;
    const n = fbm2(s + 21, x * 0.03, z * 0.03, 3);
    switch (ile.biome) {
      case 0: relief = n * 9 + 3 * (1 - d * d); break;
      case 1: relief = 3.5 * Math.sin(x * 0.16 + n * 5) * Math.cos(z * 0.09 + n * 3) + 3; break;
      case 2: relief = n * 6 + Math.max(0, bruit2(s + 31, x * 0.11, z * 0.11)) * 5; break;
      default: relief = Math.round((n * 11 + 4) / 3) * 3;
    }
    relief *= 1 - d ** 4;
    // Terrain adouci au centre, pour poser le phare et le souffleur.
    const plat = Math.min(1, Math.max(0, (dist - 5) / 8));
    const v = this.souffleurXZ(ile), dv = Math.min(1, Math.max(0, (Math.hypot(x - v.x, z - v.z) - 1.5) / 5));
    relief = 2 + (relief - 2) * plat * dv;
    const fond = ile.r * 1.6 * (1 - d) ** 0.7 * (0.88 + 0.3 * bruit2(s + 41, x * 0.09, z * 0.09));
    return { haut: Math.round(ile.alt + relief), bas: Math.max(BRUME + 4, Math.round(ile.alt - 1 - fond)), d, ile };
  }

  /** Colonne pleine la plus haute à cette position, ou null au-dessus du vide. */
  sol(x: number, z: number): Colonne | null {
    let best: Colonne | null = null;
    for (const i of this.ilesAutour(x, z)) {
      const c = this.colonne(i, x, z);
      if (c && (!best || c.haut > best.haut)) best = c;
    }
    return best;
  }

  private souffleurXZ(ile: Ile) {
    const a = hash(this.seed, ile.ci, ile.cj, 8) * Math.PI * 2, r = ile.r * 0.5;
    return { x: Math.round(ile.x + Math.cos(a) * r), z: Math.round(ile.z + Math.sin(a) * r) };
  }
  souffleur(ile: Ile) {
    const p = this.souffleurXZ(ile);
    return { ...p, y: this.sol(p.x, p.z)?.haut ?? ile.alt };
  }

  phares(): Phare[] {
    const out: Phare[] = [];
    for (const [k, n] of this.sites) {
      const [ci, cj] = k.split(',').map(Number), ile = this.ile(ci, cj)!;
      out.push({ n, x: ile.x, z: ile.z, y: (this.sol(ile.x, ile.z)?.haut ?? ile.alt) + 4, ile, cout: n < 0 ? 0 : COUTS[n] });
    }
    return out.sort((a, b) => a.n - b.n);
  }

  parcelle(cx: number, cz: number): Uint8Array {
    const s = this.seed, out = new Uint8Array(T * T * H), ox = cx * T, oz = cz * T;
    const iles = this.ilesAutour(ox + T / 2, oz + T / 2);
    for (let z = 0; z < T; z++) for (let x = 0; x < T; x++) {
      const wx = ox + x, wz = oz + z;
      for (const ile of iles) {
        const c = this.colonne(ile, wx, wz);
        if (!c) continue;
        for (let y = c.bas; y <= c.haut && y < H; y++) out[idx(x, y, z)] = this.matiere(c, wx, y, wz);
      }
      // Grappes d'éclats sous les îles et dans les grottes.
      for (let y = BRUME + 5; y < H - 1; y++) {
        const i = idx(x, y, z);
        if (out[i] === B.FEUILLETEE && out[i - T * T] === 0 && hash(s + 51, wx, y, wz) < 0.012) out[i - T * T] = B.ECLAT;
      }
    }
    const pose = (x: number, y: number, z: number, b: number, force = false) => {
      const lx = Math.round(x) - ox, lz = Math.round(z) - oz, ly = Math.round(y);
      if (lx < 0 || lz < 0 || lx >= T || lz >= T || ly < 1 || ly >= H) return;
      const i = idx(lx, ly, lz);
      if (force || out[i] === 0) out[i] = b;
    };
    this.vegetation(ox, oz, pose);
    for (const ile of iles) {
      const v = this.souffleur(ile);
      for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) {
        pose(v.x + i, v.y, v.z + j, i || j ? B.SOCLE : B.SOUFFLEUR, true);
        for (let h = 1; h < 12; h++) pose(v.x + i, v.y + h, v.z + j, 0, true);
      }
      if (ile.phare !== null) this.tour(ile, pose);
    }
    return out;
  }

  private matiere(c: Colonne, x: number, y: number, z: number): number {
    const s = this.seed, p = c.haut - y;
    if (y > c.bas + 2 && this.creux(c, x, y, z, p)) return 0;
    if (p > 7) { // filons : le cuivre-chant à mi-profondeur, l'étoilite tout au fond
      if (p > 19 && bruit3(s + 85, x * 0.29, y * 0.29, z * 0.29) > 0.63) return B.ETOILITE;
      if (bruit3(s + 83, x * 0.24, y * 0.24, z * 0.24) > 0.64) return B.CUIVRE;
    }
    if (p > 5 && bruit3(s + 81, x * 0.21, y * 0.21, z * 0.21) > 0.66) return B.AMBRE;
    switch (c.ile.biome) {
      case 0: return p === 0 ? B.MOUSSE : p < 4 ? B.TERREAU : B.FEUILLETEE;
      case 1: return p < 2 ? B.POUDRE : p < 9 ? B.SEL : B.FEUILLETEE;
      case 2: {
        const t = bruit2(s + 91, x * 0.08, z * 0.08);
        return p < 2 ? (t > 0.25 ? B.LILAS : t < -0.35 ? B.POUDRE : B.MOUSSE) : p < 5 ? B.TERREAU : B.FEUILLETEE;
      }
      default: return p < 7 ? (hash(s + 95, x, y, z) < 0.015 ? B.AMBRE : B.BASALTE) : B.FEUILLETEE;
    }
  }

  /** Galeries et salles. Quelques galeries débouchent à l'air libre pour servir d'entrées. */
  private creux(c: Colonne, x: number, y: number, z: number, p: number): boolean {
    const s = this.seed, i = c.ile;
    const v = this.souffleurXZ(i);
    if (p < 6 && (Math.hypot(x - v.x, z - v.z) < 5 || (i.phare !== null && Math.hypot(x - i.x, z - i.z) < 13))) return false;
    // Puits en pente douce : une entrée garantie par île, à l'opposé du souffleur.
    const a = Math.atan2(i.z - v.z, i.x - v.x), t = i.alt + 3 - y;
    if (t > -8 && t < 28) {
      const R = i.r * 0.46, w = a + Math.max(0, t) * 0.075, px = i.x + Math.cos(w) * R * (1 - Math.max(0, t) * 0.032), pz = i.z + Math.sin(w) * R * (1 - Math.max(0, t) * 0.032);
      if (Math.hypot(x - px, z - pz) < 2.7) return true;
    }
    // Grande salle au cœur de l'île, au pied du puits.
    const hx = x - i.x, hy = y - (i.alt - 25), hz = z - i.z, rs = Math.min(12, i.r * 0.36) * (1 + 0.25 * bruit3(s + 65, x * 0.15, y * 0.15, z * 0.15));
    if ((hx * hx + hz * hz) / (rs * rs) + (hy * hy) / 30 < 1) return true;
    if (p < 5) return false;
    // Salles basses et larges.
    if (p > 8 && bruit3(s + 63, x * 0.055, y * 0.12, z * 0.055) > 0.42) return true;
    const g = bruit3(s + 61, x * 0.06, y * 0.09, z * 0.06), h = bruit3(s + 71, x * 0.06, y * 0.09, z * 0.06);
    return Math.abs(g) < 0.17 && Math.abs(h) < 0.2;
  }

  private vegetation(ox: number, oz: number, pose: (x: number, y: number, z: number, b: number) => void) {
    const s = this.seed, G = 6, M = 8;
    for (let gi = Math.floor((ox - M) / G); gi <= Math.floor((ox + T + M) / G); gi++)
      for (let gj = Math.floor((oz - M) / G); gj <= Math.floor((oz + T + M) / G); gj++) {
        const x = gi * G + Math.floor(hash(s, gi, gj, 101) * G), z = gj * G + Math.floor(hash(s, gi, gj, 102) * G);
        const c = this.sol(x, z);
        if (!c || c.d > 0.86) continue;
        const v = this.souffleurXZ(c.ile);
        if (Math.hypot(x - v.x, z - v.z) < 7) continue;
        if (c.ile.phare !== null && Math.hypot(x - c.ile.x, z - c.ile.z) < 10) continue;
        const h = hash(s, gi, gj, 103), r = (n: number) => hash(s + 200 + n, gi, gj, 104), y = c.haut;
        if (h > 0.965) { // affleurement d'éclats en surface
          pose(x, y + 1, z, B.ECLAT);
          if (r(1) > 0.4) pose(x + 1, y + 1, z, B.ECLAT);
          continue;
        }
        if (c.ile.biome === 0 && h < 0.3) this.parasol(x, y, z, r, pose);
        else if (c.ile.biome === 1 && h < 0.13) this.spirale(x, y, z, r, pose);
        else if (c.ile.biome === 2 && h < 0.26) this.corail(x, y, z, r, pose);
        else if (c.ile.biome === 3 && h < 0.24) this.orgues(x, z, r, pose);
      }
  }

  /** Tronc penché coiffé d'ombrelles superposées. */
  private parasol(x: number, y: number, z: number, r: (n: number) => number, pose: (x: number, y: number, z: number, b: number) => void) {
    const h = 6 + Math.floor(r(1) * 7), a = r(2) * 6.283, pli = r(3) * 2.6;
    let tx = x, tz = z;
    for (let i = 0; i <= h; i++) {
      const c = Math.sin((i / h) * Math.PI * 0.6) * pli;
      tx = x + Math.cos(a) * c; tz = z + Math.sin(a) * c;
      pose(tx, y + i + (i ? 0 : 0), tz, B.RUBAN); pose(tx, y + i + 1, tz, B.RUBAN);
    }
    const ombrelle = (cy: number, R: number) => {
      for (let i = -5; i <= 5; i++) for (let j = -5; j <= 5; j++) {
        const d = Math.hypot(i, j);
        if (d <= R) pose(tx + i, cy - (d > R - 0.9 ? 1 : 0), tz + j, B.VOILE);
      }
    };
    const R = 3.2 + r(4) * 1.4;
    ombrelle(y + h + 1, R);
    ombrelle(y + h + 3, R * 0.6);
    pose(tx, y + h + 2, tz, B.RUBAN); pose(tx, y + h + 4, tz, B.VOILE);
    if (r(5) > 0.6) { pose(tx + 2, y + h, tz, B.AMBRE); }
  }
  /** Double hélice de sel autour d'un vide. */
  private spirale(x: number, y: number, z: number, r: (n: number) => number, pose: (x: number, y: number, z: number, b: number) => void) {
    const h = 8 + Math.floor(r(1) * 9), R = 2 + r(2) * 1.6, sens = r(3) > 0.5 ? 1 : -1;
    for (let i = 0; i < h * 2; i++) for (const p of [0, Math.PI]) {
      const t = i / 2, k = R * (1 - (t / h) * 0.75), a = p + sens * t * 0.55;
      pose(x + Math.cos(a) * k, y + t, z + Math.sin(a) * k, B.SEL);
      pose(x + Math.cos(a) * k, y + t + 1, z + Math.sin(a) * k, B.SEL);
    }
    pose(x, y + h, z, B.VERRE); pose(x, y + h + 1, z, B.VERRE);
  }
  /** Éventail de branches qui s'écartent. */
  private corail(x: number, y: number, z: number, r: (n: number) => number, pose: (x: number, y: number, z: number, b: number) => void) {
    const b = r(1) > 0.45 ? B.CORAIL : B.LILAS, n = 3 + Math.floor(r(2) * 4);
    for (let k = 0; k < n; k++) {
      const a = (k / n) * 6.283 + r(3) * 6, L = 4 + r(10 + k) * 5, pente = 0.35 + r(20 + k) * 0.45;
      for (let t = 0; t <= L; t += 0.5) pose(x + Math.cos(a) * t * pente, y + 1 + t, z + Math.sin(a) * t * pente, b);
      const ex = x + Math.cos(a) * L * pente, ez = z + Math.sin(a) * L * pente;
      for (const [i, j] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (r(30 + k * 4 + i + j * 2) > 0.45) pose(ex + i, y + 1 + L, ez + j, b);
      if (r(60 + k) > 0.8) pose(ex, y + 2 + L, ez, B.AMBRE);
    }
  }
  /** Faisceau de colonnes de basalte de hauteurs inégales. */
  private orgues(x: number, z: number, r: (n: number) => number, pose: (x: number, y: number, z: number, b: number) => void) {
    for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) {
      const q = r(5 + (i + 2) * 5 + j + 2), d = Math.hypot(i, j);
      if (q < 0.25 + d * 0.12) continue;
      const c = this.sol(x + i, z + j);
      if (!c) continue;
      const h = Math.round((9 - d * 2.6) * q);
      for (let t = 1; t <= h; t++) pose(x + i, c.haut + t, z + j, B.BASALTE);
      if (h > 3 && q > 0.8) pose(x + i, c.haut + h + 1, z + j, B.AMBRE);
    }
  }
  /** Phare : cœur posé sur un pied, encadré de six griffes courbes. */
  private tour(ile: Ile, pose: (x: number, y: number, z: number, b: number, f?: boolean) => void) {
    const y = this.sol(ile.x, ile.z)!.haut;
    for (let i = -5; i <= 5; i++) for (let j = -5; j <= 5; j++) {
      if (Math.hypot(i, j) > 5.3) continue;
      pose(ile.x + i, y, ile.z + j, B.SOCLE, true);
      for (let h = 1; h < 14; h++) pose(ile.x + i, y + h, ile.z + j, 0, true);
    }
    for (let h = 1; h < 4; h++) pose(ile.x, y + h, ile.z, B.SOCLE, true);
    pose(ile.x, y + 4, ile.z, ile.phare === -1 ? B.COEUR_VIF : B.COEUR, true);
    for (let k = 0; k < 6; k++) for (let t = 0; t <= 9; t += 0.5) {
      const a = (k / 6) * 6.283, R = 4.4 - 2.6 * (t / 9) ** 2;
      pose(ile.x + Math.cos(a) * R, y + 1 + t, ile.z + Math.sin(a) * R, B.SOCLE, true);
    }
  }
}
