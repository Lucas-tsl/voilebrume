import { B } from './blocks';
import { bruit2, bruit3, fbm2, hash } from './noise';

export const T = 24;           // côté d'une parcelle
export const H = 104;          // hauteur du monde
export const MER = 34;         // niveau des lacs et des rivières
export const MAILLE = 84;      // espacement moyen des sites remarquables
export const idx = (x: number, y: number, z: number) => x + z * T + y * T * T;

export type Biome = 0 | 1 | 2 | 3 | 4;
export const BIOMES = ['Bocage', 'Forêt des fuseaux', 'Lande rousse', 'Dunes d’argile', 'Crêtes'];

/** Site remarquable : un souffleur, un gouffre, parfois un phare. */
export interface Site {
  ci: number; cj: number; x: number; z: number; r: number; alt: number;
  /** -1 = phare d'origine, 0..4 = phare à raviver, null = site simple. */
  phare: number | null;
}
export interface Phare { n: number; x: number; y: number; z: number; ile: Site; cout: number }
interface Colonne { haut: number; biome: Biome; ile: Site }
interface Gouffre { a: number; haut: number; ouvert: boolean }
type Pose = (x: number, y: number, z: number, b: number, force?: boolean) => void;
type Alea = (n: number) => number;

const COUTS = [3, 4, 5, 6, 8];
const pente = (a: number, b: number, v: number) => { const t = Math.min(1, Math.max(0, (v - a) / (b - a))); return t * t * (3 - 2 * t); };

export class Generateur {
  private iles = new Map<string, Site>();
  private gouffres = new Map<string, Gouffre>();
  private sites = new Map<string, number>();
  private plateaux: Site[] = [];
  constructor(readonly seed: number) {
    this.sites.set('0,0', -1);
    const a0 = hash(seed, 7, 7) * Math.PI * 2, dist = [1.5, 2, 2.6, 3.1, 3.8];
    for (let n = 0; n < 5; n++) {
      const a = a0 + (n * 2 * Math.PI * 2) / 5 + (hash(seed, n, 91) - 0.5) * 0.5;
      this.sites.set(`${Math.round(Math.cos(a) * dist[n])},${Math.round(Math.sin(a) * dist[n])}`, n);
    }
    this.plateaux = [...this.sites.keys()].map((k) => { const [i, j] = k.split(',').map(Number); return this.site(i, j); });
  }

  site(ci: number, cj: number): Site {
    const k = `${ci},${cj}`;
    let v = this.iles.get(k);
    if (!v) {
      const s = this.seed, phare = this.sites.get(k) ?? null, j = phare === -1 ? 0 : MAILLE * 0.2;
      const x = Math.round(ci * MAILLE + (hash(s, ci, cj, 2) - 0.5) * 2 * j), z = Math.round(cj * MAILLE + (hash(s, ci, cj, 3) - 0.5) * 2 * j);
      const h = Math.round(this.relief(x, z));
      v = { ci, cj, x, z, phare, r: 34, alt: phare !== null ? Math.min(64, Math.max(MER + 8, h)) : h };
      this.iles.set(k, v);
    }
    return v;
  }
  ilesAutour(x: number, z: number, n = 1): Site[] {
    const ci = Math.round(x / MAILLE), cj = Math.round(z / MAILLE), out: Site[] = [];
    for (let i = -n; i <= n; i++) for (let j = -n; j <= n; j++) out.push(this.site(ci + i, cj + j));
    return out;
  }
  private proche(x: number, z: number): Site {
    let best!: Site, d = Infinity;
    for (const i of this.ilesAutour(x, z)) { const l = (i.x - x) ** 2 + (i.z - z) ** 2; if (l < d) { d = l; best = i; } }
    return best;
  }

  /** Relief brut : collines, chaînes de montagnes, vallées de rivières. */
  private relief(x: number, z: number): number {
    const s = this.seed;
    const monts = pente(0.02, 0.42, fbm2(s + 301, x * 0.0052, z * 0.0052, 2));
    const crete = 1 - Math.abs(fbm2(s + 311, x * 0.016, z * 0.016, 3)) * 1.7;
    const val = Math.abs(fbm2(s + 321, x * 0.0048 + 9, z * 0.0048, 2));
    let h = 42 + fbm2(s + 331, x * 0.011, z * 0.011, 4) * 13 + monts * Math.max(0, crete) ** 2 * 44;
    const lit = 1 - pente(0.012, 0.085 + monts * 0.02, val);
    h += (MER - 5 + bruit2(s + 341, x * 0.05, z * 0.05) * 1.5 - h) * lit;
    return Math.min(92, h);
  }
  /** Hauteur finale, aplanie autour des phares. */
  haut(x: number, z: number): number {
    let h = this.relief(x, z);
    for (const p of this.plateaux) { const d = Math.hypot(x - p.x, z - p.z); if (d < 34) h += (p.alt - h) * (1 - pente(9, 34, d)); }
    return Math.round(h);
  }
  private biome(x: number, z: number, h: number): Biome {
    const s = this.seed;
    if (h > 66 + bruit2(s + 351, x * 0.08, z * 0.08) * 4) return 4;
    const chaud = fbm2(s + 361, x * 0.0058, z * 0.0058, 2), humide = fbm2(s + 371, x * 0.0065, z * 0.0065, 2);
    // Le départ se fait toujours dans le bocage, où le bois est à portée de main.
    const k = pente(45, 110, Math.hypot(x, z));
    if (chaud * k > 0.27) return 3;
    return humide * k > 0.12 ? 1 : humide * k < -0.17 ? 2 : 0;
  }
  sol(x: number, z: number): Colonne { const haut = this.haut(x, z); return { haut, biome: this.biome(x, z, haut), ile: this.proche(x, z) }; }

  private souffleurXZ(i: Site) {
    const a = hash(this.seed, i.ci, i.cj, 8) * Math.PI * 2, r = i.r * 0.5;
    return { x: Math.round(i.x + Math.cos(a) * r), z: Math.round(i.z + Math.sin(a) * r) };
  }
  souffleur(i: Site) { const p = this.souffleurXZ(i); return { ...p, y: Math.max(MER + 1, this.haut(p.x, p.z)) }; }
  private gouffre(i: Site): Gouffre {
    const k = `${i.ci},${i.cj}`; let g = this.gouffres.get(k);
    if (!g) {
      const v = this.souffleurXZ(i), a = Math.atan2(i.z - v.z, i.x - v.x), R = i.r * 0.46;
      const haut = this.haut(Math.round(i.x + Math.cos(a) * R), Math.round(i.z + Math.sin(a) * R));
      this.gouffres.set(k, (g = { a, haut, ouvert: haut > MER + 5 }));
    }
    return g;
  }

  phares(): Phare[] {
    return [...this.sites].map(([k, n]) => {
      const [ci, cj] = k.split(',').map(Number), ile = this.site(ci, cj);
      return { n, x: ile.x, z: ile.z, y: this.haut(ile.x, ile.z) + 4, ile, cout: n < 0 ? 0 : COUTS[n] };
    }).sort((a, b) => a.n - b.n);
  }

  parcelle(cx: number, cz: number): Uint8Array {
    const s = this.seed, out = new Uint8Array(T * T * H), ox = cx * T, oz = cz * T, M = 2, L = T + 2 * M;
    const hs = new Int16Array(L * L); // hauteurs avec marge, pour protéger les berges des grottes
    for (let z = 0; z < L; z++) for (let x = 0; x < L; x++) hs[x + z * L] = this.haut(ox + x - M, oz + z - M);
    for (let z = 0; z < T; z++) for (let x = 0; x < T; x++) {
      const wx = ox + x, wz = oz + z, haut = hs[x + M + (z + M) * L], c: Colonne = { haut, biome: this.biome(wx, wz, haut), ile: this.proche(wx, wz) };
      let fond = H; // lit le plus bas sous une eau voisine : rien ne s'ouvre au-dessus
      for (let i = -M; i <= M; i++) for (let j = -M; j <= M; j++) { const h = hs[x + M + i + (z + M + j) * L]; if (h < MER) fond = Math.min(fond, h); }
      for (let y = 0; y <= Math.max(haut, MER); y++) out[idx(x, y, z)] = y > haut ? B.EAU : this.matiere(c, wx, y, wz, y > fond - 3 && y <= MER + 1);
      for (let y = 5; y < H - 1; y++) {
        const i = idx(x, y, z);
        if (out[i] === B.FEUILLETEE && out[i - T * T] === 0 && hash(s + 51, wx, y, wz) < 0.012) out[i - T * T] = B.ECLAT;
      }
    }
    const pose: Pose = (x, y, z, b, force = false) => {
      const lx = Math.round(x) - ox, lz = Math.round(z) - oz, ly = Math.round(y);
      if (lx < 0 || lz < 0 || lx >= T || lz >= T || ly < 1 || ly >= H) return;
      const i = idx(lx, ly, lz);
      if (force || out[i] === 0) out[i] = b;
    };
    this.vegetation(ox, oz, pose);
    for (const i of this.ilesAutour(ox + T / 2, oz + T / 2)) {
      const v = this.souffleur(i);
      for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) {
        pose(v.x + a, v.y, v.z + b, a || b ? B.SOCLE : B.SOUFFLEUR, true);
        for (let h = 1; h < 14; h++) pose(v.x + a, v.y + h, v.z + b, 0, true);
      }
      if (i.phare !== null) this.tour(i, pose);
    }
    return out;
  }

  private matiere(c: Colonne, x: number, y: number, z: number, etanche: boolean): number {
    const s = this.seed, p = c.haut - y;
    if (y < 2) return B.SOCLE;
    if (y > 3 && !etanche && this.creux(c, x, y, z, p)) return 0;
    if (p > 7) { // filons : le cuivre-chant à mi-profondeur, l'étoilite tout au fond
      if (p > 19 && bruit3(s + 85, x * 0.29, y * 0.29, z * 0.29) > 0.63) return B.ETOILITE;
      if (bruit3(s + 83, x * 0.24, y * 0.24, z * 0.24) > 0.64) return B.CUIVRE;
      if (bruit3(s + 81, x * 0.21, y * 0.21, z * 0.21) > 0.66) return B.AMBRE;
      if (y < 14 && bruit3(s + 87, x * 0.06, y * 0.1, z * 0.06) > 0.1) return B.BASALTE;
    }
    if (c.haut <= MER + 1 && p < 4) return bruit2(s + 91, x * 0.1, z * 0.1) > 0.45 ? B.SEL : B.POUDRE;
    switch (c.biome) {
      case 2: return p === 0 ? (bruit2(s + 91, x * 0.07, z * 0.07) > 0.02 ? B.LILAS : B.MOUSSE) : p < 3 ? B.TERREAU : B.FEUILLETEE;
      case 3: { if (p < 3) return B.POUDRE; const b = Math.floor((y + bruit2(s + 93, x * 0.05, z * 0.05) * 2) / 3) % 3; return p < 13 ? (b ? B.SEL : B.CORAIL) : B.FEUILLETEE; }
      case 4: return p < 2 && c.haut > 77 + bruit2(s + 95, x * 0.1, z * 0.1) * 4 ? B.NEIGE : B.FEUILLETEE;
      default: return p === 0 ? B.MOUSSE : p < 4 ? B.TERREAU : B.FEUILLETEE;
    }
  }

  /** Galeries et salles. Un gouffre en spirale par site y descend depuis la surface. */
  private creux(c: Colonne, x: number, y: number, z: number, p: number): boolean {
    const s = this.seed, i = c.ile, v = this.souffleurXZ(i), dc = Math.hypot(x - i.x, z - i.z);
    if (p < 6 && (Math.hypot(x - v.x, z - v.z) < 5 || (i.phare !== null && dc < 12))) return false;
    if (dc < 24) {
      const g = this.gouffre(i);
      if (g.ouvert) {
        const t = g.haut + 3 - y, q = Math.max(0, t);
        if (t > -8 && t < 28) {
          const R = i.r * 0.46 * (1 - q * 0.032), w = g.a + q * 0.075;
          if (Math.hypot(x - i.x - Math.cos(w) * R, z - i.z - Math.sin(w) * R) < 2.7) return true;
        }
        const hy = y - Math.max(11, g.haut - 25), rs = 12 * (1 + 0.25 * bruit3(s + 65, x * 0.15, y * 0.15, z * 0.15));
        if (p > 5 && (dc * dc) / (rs * rs) + (hy * hy) / 30 < 1) return true;
      }
    }
    // Quelques galeries débouchent à flanc de colline.
    if (p < (c.haut > MER + 6 && bruit2(s + 67, x * 0.02, z * 0.02) > 0.3 ? 0 : 6)) return false;
    if (p > 9 && bruit3(s + 63, x * 0.05, y * 0.11, z * 0.05) > 0.45) return true;
    return Math.abs(bruit3(s + 61, x * 0.055, y * 0.085, z * 0.055)) < 0.15 && Math.abs(bruit3(s + 71, x * 0.055, y * 0.085, z * 0.055)) < 0.18;
  }

  private vegetation(ox: number, oz: number, pose: Pose) {
    const s = this.seed, G = 5, M = 7;
    for (let gi = Math.floor((ox - M) / G); gi <= Math.floor((ox + T + M) / G); gi++)
      for (let gj = Math.floor((oz - M) / G); gj <= Math.floor((oz + T + M) / G); gj++) {
        const x = gi * G + Math.floor(hash(s, gi, gj, 101) * G), z = gj * G + Math.floor(hash(s, gi, gj, 102) * G), h = hash(s, gi, gj, 103);
        if (h > 0.42 && h < 0.975) continue;
        const c = this.sol(x, z), i = c.ile, v = this.souffleurXZ(i), g = this.gouffre(i), y = c.haut, R = i.r * 0.46;
        if (y <= MER + 1 || Math.hypot(x - v.x, z - v.z) < 7 || (i.phare !== null && Math.hypot(x - i.x, z - i.z) < 11)) continue;
        if (g.ouvert && Math.hypot(x - i.x - Math.cos(g.a) * R, z - i.z - Math.sin(g.a) * R) < 7) continue;
        if (this.creux(c, x, y, z, 0) || this.creux(c, x, y - 1, z, 1)) continue; // rien ne pousse au-dessus d'un trou
        const r: Alea = (n) => hash(s + 200 + n, gi, gj, 104);
        if (h >= 0.975) { pose(x, y + 1, z, B.ECLAT); continue; }
        const bois = bruit2(s + 111, x * 0.03, z * 0.03); // les arbres se regroupent en bosquets
        if (c.biome === 0) { if (h < 0.06 + Math.max(0, bois) * 0.25) this.houppier(x, y, z, r, B.VOILE, pose); else if (h > 0.415) this.rocher(x, y, z, r, pose); }
        else if (c.biome === 1) { if (h < 0.34 + bois * 0.08) { if (r(9) > 0.42) this.fuseau(x, y, z, r, pose); else this.parasol(x, y, z, r, pose); } }
        else if (c.biome === 2) { if (h < 0.07 + Math.max(0, bois) * 0.22) this.houppier(x, y, z, r, B.ROUSSE, pose); else if (h > 0.39) this.rocher(x, y, z, r, pose); else if (h > 0.375) this.orgues(x, z, r, pose); }
        else if (c.biome === 3) { if (h < 0.05) this.cheminee(x, y, z, r, pose); }
        else if (h < 0.05 && y < 74) this.fuseau(x, y, z, r, pose);
      }
  }

  /** Arbre large : pied évasé, trois houppiers ronds décalés portés par des branches. */
  private houppier(x: number, y: number, z: number, r: Alea, f: number, pose: Pose) {
    const h = 4 + Math.floor(r(1) * 3), a = r(2) * 6.283;
    for (let i = 0; i <= h + 1; i++) pose(x, y + i, z, B.RUBAN);
    [[1, 0], [-1, 0], [0, 1], [0, -1]].forEach(([i, j], n) => { if (r(3 + n) > 0.5) pose(x + i, y + 1, z + j, B.RUBAN); });
    for (let k = 0; k < 3; k++) {
      const w = a + k * 2.1, e = 1.7 + r(10 + k), X = x + Math.cos(w) * e, Z = z + Math.sin(w) * e, Y = y + h + 1 + k * 0.8, R = 2.1 + r(20 + k) * 0.8;
      for (let t = 0; t < 1; t += 0.34) pose(x + Math.cos(w) * e * t, y + h - 0.5 + t * 1.4, z + Math.sin(w) * e * t, B.RUBAN);
      for (let i = -3; i <= 3; i++) for (let j = -2; j <= 2; j++) for (let l = -3; l <= 3; l++) if (Math.hypot(i, j * 1.25, l) <= R) pose(X + i, Y + j, Z + l, f);
    }
  }
  /** Arbre élancé en forme de flamme. */
  private fuseau(x: number, y: number, z: number, r: Alea, pose: Pose) {
    const h = 8 + Math.floor(r(1) * 7);
    for (let i = 0; i < h - 1; i++) pose(x, y + i, z, B.RUBAN);
    for (let t = 2; t <= h + 1; t++) {
      const u = (t - 2) / (h - 1), R = Math.sin(Math.min(1, u * 1.6 + 0.25) * 1.57) * Math.max(0, 1 - u) ** 0.55 * 2.35 + 0.25;
      for (let i = -2; i <= 2; i++) for (let l = -2; l <= 2; l++) if (Math.hypot(i, l) <= R) pose(x + i, y + t, z + l, B.VOILE);
    }
  }
  private rocher(x: number, y: number, z: number, r: Alea, pose: Pose) {
    const R = 1.2 + r(1) * 1.5, k = 0.8 + r(2) * 0.4;
    for (let i = -3; i <= 3; i++) for (let j = -1; j <= 2; j++) for (let l = -3; l <= 3; l++) if (Math.hypot(i * k, j * 1.3, l) <= R) pose(x + i, y + j, z + l, B.FEUILLETEE);
  }
  /** Colonne d'argile rongée par le vent, coiffée d'une dalle. */
  private cheminee(x: number, y: number, z: number, r: Alea, pose: Pose) {
    const h = 5 + Math.floor(r(1) * 8);
    for (let t = 0; t <= h; t++) {
      const R = t === h ? 2.3 : 1.1 + Math.abs(Math.sin(t * 0.9 + r(2) * 6)) * 0.8 + (1 - t / h) * 0.7;
      for (let i = -2; i <= 2; i++) for (let l = -2; l <= 2; l++) if (Math.hypot(i, l) <= R) pose(x + i, y + t, z + l, Math.floor((y + t) / 2) % 2 ? B.SEL : B.CORAIL);
    }
  }

  /** Tronc penché coiffé d'ombrelles superposées. */
  private parasol(x: number, y: number, z: number, r: Alea, pose: Pose) {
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
  /** Faisceau de colonnes de basalte de hauteurs inégales. */
  private orgues(x: number, z: number, r: Alea, pose: Pose) {
    for (let i = -2; i <= 2; i++) for (let j = -2; j <= 2; j++) {
      const q = r(5 + (i + 2) * 5 + j + 2), d = Math.hypot(i, j);
      if (q < 0.25 + d * 0.12) continue;
      const c = this.sol(x + i, z + j);
      const h = Math.round((9 - d * 2.6) * q);
      for (let t = 1; t <= h; t++) pose(x + i, c.haut + t, z + j, B.BASALTE);
      if (h > 3 && q > 0.8) pose(x + i, c.haut + h + 1, z + j, B.AMBRE);
    }
  }
  /** Phare : cœur posé sur un pied, encadré de six griffes courbes. */
  private tour(ile: Site, pose: Pose) {
    const y = this.haut(ile.x, ile.z);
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
