import * as THREE from 'three';
import { B, BLOQUE, OPAQUE } from './blocks';
import { M, W } from './mesher';
import { Generateur, H, T, idx } from './worldgen';

interface Parcelle {
  cx: number; cz: number; k: string; blocs: Uint8Array | null;
  version: number; faite: number; enCours: boolean; urgent: boolean;
  opaque: THREE.Mesh | null; profond: THREE.Mesh | null; clair: THREE.Mesh | null;
}
export type Modifs = Record<string, Record<number, number>>;
const cle = (x: number, z: number) => `${x},${z}`;

/** Un seul jeu d'indices, jamais modifié : Metal n'aime pas les mises à jour fréquentes. */
const INDICES = [4096, 16384, 65536, 200000].map((quads) => ({ quads, attr: null as THREE.BufferAttribute | null }));
function indices(q: number) {
  const p = INDICES.find((x) => x.quads >= q) ?? INDICES[INDICES.length - 1];
  if (!p.attr) {
    const a = new Uint32Array(p.quads * 6);
    for (let i = 0, v = 0; i < a.length; i += 6, v += 4) a.set([v, v + 1, v + 2, v, v + 2, v + 3], i);
    p.attr = new THREE.BufferAttribute(a, 1);
  }
  return p.attr;
}

export class Monde {
  readonly groupe = new THREE.Group();
  readonly gen: Generateur;
  private parcelles = new Map<string, Parcelle>();
  private ouvriers: { w: Worker; charge: number }[] = [];
  private spirale: [number, number][] = [];
  rayon = 7;
  sale = false;

  constructor(readonly seed: number, readonly modifs: Modifs, private mats: { opaque: THREE.Material; clair: THREE.Material }) {
    this.gen = new Generateur(seed);
    const n = Math.max(2, Math.min(6, (navigator.hardwareConcurrency || 4) - 1));
    for (let i = 0; i < n; i++) {
      const w = new Worker(new URL('./worker.ts', import.meta.url), { type: 'module' }), o = { w, charge: 0 };
      w.postMessage({ t: 'init', seed });
      w.onmessage = (e) => { o.charge--; this.recoit(e.data); };
      w.onerror = (e) => console.error('Ouvrier de monde :', e.message);
      this.ouvriers.push(o);
    }
    this.regle(this.rayon);
  }
  regle(r: number) {
    this.rayon = r; this.spirale = [];
    for (let x = -r - 1; x <= r + 1; x++) for (let z = -r - 1; z <= r + 1; z++) if (x * x + z * z <= (r + 1.5) ** 2) this.spirale.push([x, z]);
    this.spirale.sort((a, b) => a[0] ** 2 + a[1] ** 2 - b[0] ** 2 - b[1] ** 2);
  }

  bloc(x: number, y: number, z: number): number {
    if (y < 0 || y >= H) return 0;
    const cx = Math.floor(x / T), cz = Math.floor(z / T), p = this.parcelles.get(cle(cx, cz));
    return p?.blocs ? p.blocs[idx(x - cx * T, y, z - cz * T)] : 0;
  }
  solide(x: number, y: number, z: number) { return BLOQUE[this.bloc(x, y, z)] !== 0; }
  eau(x: number, y: number, z: number) { return this.bloc(Math.floor(x), Math.floor(y), Math.floor(z)) === B.EAU; }
  /** Libère un bloc ; l'eau voisine s'y engouffre et tombe jusqu'au fond. */
  creuse(x: number, y: number, z: number) {
    const m = [[1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1], [0, 1, 0]].some(([i, j, k]) => this.bloc(x + i, y + j, z + k) === B.EAU);
    this.pose(x, y, z, m ? B.EAU : 0);
    for (let j = y - 1; m && j > 1 && this.bloc(x, j, z) === 0; j--) this.pose(x, j, z, B.EAU);
  }
  /** Pour les monstres, le rideau de brume est un mur. */
  mur(x: number, y: number, z: number) { return this.bloc(x, y, z) !== 0; }
  /** Un plafond opaque se trouve-t-il au-dessus ? */
  couvert(x: number, y: number, z: number) { for (let k = Math.floor(y); k < H; k++) if (OPAQUE[this.bloc(Math.floor(x), k, Math.floor(z))]) return true; return false; }
  /** Une lumière de sécurité (lanterne, cœur de phare) brille-t-elle à moins de r blocs ? */
  eclaire(x: number, y: number, z: number, r: number) {
    const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z);
    for (let i = -r; i <= r; i++) for (let k = -r; k <= r; k++) for (let j = -4; j <= 5; j++) { const b = this.bloc(X + i, Y + j, Z + k); if (b === B.LANTERNE || b === B.COEUR_VIF) return true; }
    return false;
  }
  charge(x: number, z: number) { return !!this.parcelles.get(cle(Math.floor(x / T), Math.floor(z / T)))?.blocs; }

  pose(x: number, y: number, z: number, b: number) {
    if (y < 1 || y >= H - 1) return false;
    const cx = Math.floor(x / T), cz = Math.floor(z / T), p = this.parcelles.get(cle(cx, cz));
    if (!p?.blocs) return false;
    const i = idx(x - cx * T, y, z - cz * T);
    p.blocs[i] = b;
    (this.modifs[p.k] ??= {})[i] = b; this.sale = true;
    // La lumière porte à 10 blocs : on rafraîchit aussi les voisines touchées.
    for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) {
      const ox = x - (cx + i) * T, oz = z - (cz + j) * T;
      if (ox < -M || oz < -M || ox >= T + M || oz >= T + M) continue;
      const v = this.parcelles.get(cle(cx + i, cz + j));
      if (v) { v.version++; if (ox >= -1 && oz >= -1 && ox <= T && oz <= T) v.urgent = true; }
    }
    return true;
  }

  private libre() { return this.ouvriers.reduce((a, b) => (b.charge < a.charge ? b : a)); }

  actualise(px: number, pz: number) {
    const cx = Math.floor(px / T), cz = Math.floor(pz / T);
    for (const p of this.parcelles.values()) if (p.profond) p.profond.visible = Math.max(Math.abs(p.cx - cx), Math.abs(p.cz - cz)) <= 3;
    for (const p of this.parcelles.values()) if (p.urgent && !p.enCours) this.demande(p);
    for (const [dx, dz] of this.spirale) {
      const o = this.libre();
      if (o.charge >= 2) break;
      const k = cle(cx + dx, cz + dz);
      let p = this.parcelles.get(k);
      if (!p) {
        p = { cx: cx + dx, cz: cz + dz, k, blocs: null, version: 1, faite: 0, enCours: false, urgent: false, opaque: null, profond: null, clair: null };
        this.parcelles.set(k, p); o.charge++;
        o.w.postMessage({ t: 'gen', k, cx: p.cx, cz: p.cz });
      } else if (p.faite < p.version && !p.enCours && dx * dx + dz * dz <= (this.rayon + 0.5) ** 2) this.demande(p);
    }
    for (const p of this.parcelles.values())
      if (Math.hypot(p.cx - cx, p.cz - cz) > this.rayon + 4 && !p.enCours && p.blocs) { this.retire(p); this.parcelles.delete(p.k); }
  }

  private demande(p: Parcelle): boolean {
    const v: Uint8Array[] = [];
    for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) {
      const b = this.parcelles.get(cle(p.cx + i, p.cz + j))?.blocs;
      if (!b) return false;
      v.push(b);
    }
    const g = new Uint8Array(W * W * H);
    for (let j = 0; j < 3; j++) for (let i = 0; i < 3; i++) {
      const b = v[j * 3 + i], x0 = i === 0 ? T - M : 0, x1 = i === 2 ? M : T, z0 = j === 0 ? T - M : 0, z1 = j === 2 ? M : T;
      const dx = (i - 1) * T + M, dz = (j - 1) * T + M;
      for (let y = 0; y < H; y++) for (let z = z0; z < z1; z++) {
        const s = idx(x0, y, z);
        g.set(b.subarray(s, s + x1 - x0), x0 + dx + (z + dz) * W + y * W * W);
      }
    }
    p.enCours = true; p.urgent = false;
    const o = this.libre(); o.charge++;
    o.w.postMessage({ t: 'maille', k: p.k, v: p.version, blocs: g }, [g.buffer]);
    return true;
  }

  private recoit(d: any) {
    const p = this.parcelles.get(d.k);
    if (!p) return;
    if (d.t === 'gen') {
      p.blocs = d.blocs as Uint8Array;
      for (const [i, b] of Object.entries(this.modifs[p.k] ?? {})) p.blocs[+i] = b;
      return;
    }
    p.enCours = false; p.faite = d.v; this.retire(p);
    const fait = (o: Uint8Array<ArrayBuffer>, mat: THREE.Material, clair: boolean) => {
      if (!o.length) return null;
      const g = new THREE.BufferGeometry(), ib = new THREE.InterleavedBuffer(o, 8), q = Math.min(o.length / 32, 200000);
      g.setAttribute('position', new THREE.InterleavedBufferAttribute(ib, 3, 0));
      g.setAttribute('aCoin', new THREE.InterleavedBufferAttribute(ib, 1, 3));
      g.setAttribute('aInfo', new THREE.InterleavedBufferAttribute(ib, 4, 4));
      g.setIndex(indices(q)); g.setDrawRange(0, q * 6);
      const hy = (d.yMax - d.yMin) / 2;
      g.boundingSphere = new THREE.Sphere(new THREE.Vector3(T / 2, d.yMin + hy, T / 2), Math.hypot(T / 2, T / 2, hy) + 1);
      const m = new THREE.Mesh(g, mat);
      m.position.set(p.cx * T, 0, p.cz * T); m.matrixAutoUpdate = false; m.updateMatrix();
      m.castShadow = !clair; m.receiveShadow = true; m.renderOrder = clair ? 2 : 0;
      this.groupe.add(m);
      return m;
    };
    p.opaque = fait(d.opaque, this.mats.opaque, false);
    p.profond = fait(d.profond, this.mats.opaque, false);
    if (p.profond) p.profond.castShadow = false;
    p.clair = fait(d.clair, this.mats.clair, true);
  }
  private retire(p: Parcelle) {
    for (const m of [p.opaque, p.profond, p.clair]) if (m) { this.groupe.remove(m); m.geometry.setIndex(null); m.geometry.dispose(); }
    p.opaque = p.profond = p.clair = null;
  }

  /** Part des parcelles proches déjà visibles, de 0 à 1. */
  avancement(px: number, pz: number, r = 3) {
    const cx = Math.floor(px / T), cz = Math.floor(pz / T);
    let n = 0, t = 0;
    for (let i = -r; i <= r; i++) for (let j = -r; j <= r; j++) { t++; if (this.parcelles.get(cle(cx + i, cz + j))?.faite) n++; }
    return n / t;
  }

  /** Lancer de rayon bloc par bloc. */
  vise(o: THREE.Vector3, d: THREE.Vector3, max: number) {
    const p = [Math.floor(o.x), Math.floor(o.y), Math.floor(o.z)], dir = [d.x, d.y, d.z], org = [o.x, o.y, o.z];
    const pas = dir.map(Math.sign), dt = dir.map((v) => Math.abs(1 / v));
    const tm = dir.map((v, i) => (v > 0 ? p[i] + 1 - org[i] : org[i] - p[i]) * dt[i]).map((v) => (Number.isNaN(v) ? Infinity : v));
    let n = [0, 0, 0];
    for (let t = 0; t <= max;) {
      const b = this.bloc(p[0], p[1], p[2]);
      if (b && b !== B.EAU) return { x: p[0], y: p[1], z: p[2], n, b, t };
      const i = tm[0] < tm[1] ? (tm[0] < tm[2] ? 0 : 2) : tm[1] < tm[2] ? 1 : 2;
      t = tm[i]; tm[i] += dt[i]; p[i] += pas[i]; n = [0, 0, 0]; n[i] = -pas[i];
    }
    return null;
  }

  /** Premier sol sous un point, ou null au-dessus du vide. */
  solSous(x: number, y: number, z: number) {
    const fx = Math.floor(x), fz = Math.floor(z);
    for (let k = Math.min(H - 1, Math.floor(y)); k > 0; k--) if (OPAQUE[this.bloc(fx, k, fz)]) return k + 1;
    return null;
  }
  estSouffleur(x: number, y: number, z: number) { return this.bloc(Math.floor(x), Math.floor(y), Math.floor(z)) === B.SOUFFLEUR; }

  detruit() {
    for (const o of this.ouvriers) o.w.terminate();
    for (const p of this.parcelles.values()) this.retire(p);
    this.parcelles.clear(); this.groupe.removeFromParent();
  }
}
