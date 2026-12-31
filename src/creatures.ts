import * as THREE from 'three';
import type { Monde } from './monde';
import { embrume } from './rendu';

type Espece = 'lampillon' | 'dodeline' | 'voilier';
const NOMS: Record<Espece, string> = { lampillon: 'Lampillon', dodeline: 'Dodeline', voilier: 'Voilier des brumes' };

export interface Creature {
  espece: Espece; nom: string; g: THREE.Group; anim: (t: number, dt: number, v: number) => void;
  x: number; y: number; z: number; cap: number; but: number; phase: number; suit: number; don: boolean; vy: number;
  cx: number; cz: number; cy: number;
}
const mat = (c: string, e = 0, o: THREE.MeshLambertMaterialParameters = {}) => embrume(new THREE.MeshLambertMaterial({ color: c, emissive: c, emissiveIntensity: e, ...o }));
const sph = new THREE.SphereGeometry(1, 20, 14);

/** Petite méduse-lanterne portée par l'air. */
function lampillon() {
  const g = new THREE.Group(), teinte = ['#ffc37a', '#ff9f9a', '#9ff0dc', '#d3b1ff'][Math.floor(Math.random() * 4)];
  const profil = [[0, .42], [.2, .4], [.36, .28], [.44, .08], [.4, -.06], [.32, -.02]].map(([x, y]) => new THREE.Vector2(x, y));
  const cloche = new THREE.Mesh(new THREE.LatheGeometry(profil, 20), mat(teinte, 0.35, { side: THREE.DoubleSide, transparent: true, opacity: 0.85 }));
  const coeur = new THREE.Mesh(sph, mat('#fff2c4', 1.6)); coeur.scale.setScalar(0.13); coeur.position.y = 0.12;
  g.add(cloche, coeur);
  const fils: THREE.Mesh[] = [];
  for (let i = 0; i < 6; i++) {
    const a = (i / 6) * 6.283, f = new THREE.Mesh(new THREE.CapsuleGeometry(0.022, 0.55, 3, 6).translate(0, -0.3, 0), mat(teinte, 0.5));
    f.position.set(Math.cos(a) * 0.25, 0, Math.sin(a) * 0.25); g.add(f); fils.push(f);
  }
  return { g, anim: (t: number) => { const p = Math.sin(t * 2.6); cloche.scale.set(1 + p * 0.09, 1 - p * 0.1, 1 + p * 0.09); fils.forEach((f, i) => { f.rotation.x = Math.sin(t * 2 + i) * 0.3; f.rotation.z = Math.cos(t * 1.7 + i) * 0.3; }); } };
}
/** Dôme à six pattes couvert de mousse, avec deux antennes à bulle. */
function dodeline() {
  const g = new THREE.Group(), corps = new THREE.Group(); g.add(corps);
  const dome = new THREE.Mesh(new THREE.SphereGeometry(0.62, 22, 12, 0, 6.2832, 0, 1.75), mat('#6cc0a2')); dome.scale.set(1, 0.85, 1.2);
  const ventre = new THREE.Mesh(sph, mat('#f3dccb')); ventre.scale.set(0.52, 0.24, 0.64); ventre.position.y = -0.04;
  const tete = new THREE.Mesh(sph, mat('#f3dccb')); tete.scale.set(0.3, 0.26, 0.28); tete.position.set(0, 0.06, -0.78);
  corps.add(dome, ventre, tete); corps.position.y = 0.48;
  for (let i = 0; i < 7; i++) {
    const b = new THREE.Mesh(sph, mat(i % 2 ? '#f0b85a' : '#e98a78', 0.15)), a = i * 0.9; b.scale.setScalar(0.07 + (i % 3) * 0.025);
    b.position.set(Math.cos(a) * 0.36, 0.42, Math.sin(a) * 0.46); corps.add(b);
  }
  for (const s of [-1, 1]) {
    const o = new THREE.Mesh(sph, mat('#24304a')); o.scale.setScalar(0.045); o.position.set(s * 0.14, 0.12, -1.02);
    const t = new THREE.Mesh(new THREE.CapsuleGeometry(0.018, 0.3, 3, 6), mat('#f3dccb')); t.position.set(s * 0.13, 0.42, -0.84); t.rotation.set(-0.3, 0, -s * 0.3);
    const b = new THREE.Mesh(sph, mat('#9ff0dc', 0.9)); b.scale.setScalar(0.06); b.position.set(s * 0.19, 0.6, -0.9);
    corps.add(o, t, b);
  }
  const pattes: THREE.Mesh[] = [];
  for (let i = 0; i < 6; i++) {
    const p = new THREE.Mesh(new THREE.CapsuleGeometry(0.085, 0.26, 4, 8).translate(0, -0.17, 0), mat('#d9b6a8'));
    p.position.set(i % 2 ? 0.4 : -0.4, 0.42, (Math.floor(i / 2) - 1) * 0.42); g.add(p); pattes.push(p);
  }
  return { g, anim: (t: number, _d: number, v: number) => { pattes.forEach((p, i) => (p.rotation.x = Math.sin(t * 9 + (i % 2 ? i : i + 3) * 2.1) * 0.6 * v)); corps.position.y = 0.48 + Math.sin(t * (v ? 9 : 2)) * 0.03; tete.rotation.z = Math.sin(t * 1.3) * 0.2; } };
}
/** Grande raie planante aux ailes souples. */
function voilier() {
  const g = new THREE.Group(), geo = new THREE.PlaneGeometry(7, 3.4, 20, 8); geo.rotateX(-Math.PI / 2);
  const p = geo.attributes.position as THREE.BufferAttribute;
  for (let i = 0; i < p.count; i++) { const x = p.getX(i), u = Math.abs(x) / 3.5; p.setZ(i, p.getZ(i) * (1 - u ** 1.5 * 0.92) + u * 1.1); }
  const base = Float32Array.from(p.array);
  const aile = new THREE.Mesh(geo, mat('#7d8fc9', 0.12, { side: THREE.DoubleSide }));
  const dos = new THREE.Mesh(sph, mat('#5a6bab', 0.05)); dos.scale.set(0.62, 0.3, 1.7);
  const queue = new THREE.Mesh(new THREE.ConeGeometry(0.12, 4, 8).rotateX(Math.PI / 2), mat('#ffc37a', 0.5)); queue.position.z = 3.2;
  g.add(aile, dos, queue);
  return { g, anim: (t: number) => { for (let i = 0; i < p.count; i++) { const u = Math.abs(base[i * 3]) / 3.5; p.setY(i, Math.sin(t * 1.6 - u * 1.8) * u * 1.1 + (1 - u) * 0.12); } p.needsUpdate = true; geo.computeVertexNormals(); queue.rotation.y = Math.sin(t * 1.2) * 0.15; } };
}
const FAB = { lampillon, dodeline, voilier };

export class Faune {
  readonly groupe = new THREE.Group(); readonly liste: Creature[] = [];
  constructor(private monde: Monde) {}

  private nait(espece: Espece, x: number, y: number, z: number) {
    const { g, anim } = FAB[espece]();
    g.traverse((o) => { if (espece !== 'lampillon') o.castShadow = true; });
    this.groupe.add(g);
    this.liste.push({ espece, nom: NOMS[espece], g, anim, x, y, z, cx: x, cy: y, cz: z, cap: Math.random() * 6.28, but: 0, phase: Math.random() * 100, suit: 0, don: false, vy: 0 });
  }
  /** Peuple les alentours, hors du champ immédiat. */
  private peuple(px: number, pz: number) {
    const n = (e: Espece) => this.liste.filter((c) => c.espece === e).length;
    const a = Math.random() * 6.283, d = 22 + Math.random() * 45, x = Math.floor(px + Math.cos(a) * d) + 0.5, z = Math.floor(pz + Math.sin(a) * d) + 0.5;
    if (n('voilier') < 3) { this.nait('voilier', px + Math.cos(a) * 70, 74 + Math.random() * 20, pz + Math.sin(a) * 70); return; }
    const y = this.monde.solSous(x, 103, z);
    if (y === null || !this.monde.charge(x, z) || this.monde.eau(x, y, z)) return;
    if (n('dodeline') < 7) this.nait('dodeline', x, y, z);
    else if (n('lampillon') < 10) this.nait('lampillon', x, y + 2 + Math.random() * 3, z);
  }

  actualise(t: number, dt: number, p: { x: number; y: number; z: number }) {
    if (this.liste.length < 20 && Math.random() < dt * 6) this.peuple(p.x, p.z);
    for (let i = this.liste.length - 1; i >= 0; i--) {
      const c = this.liste[i], dx = p.x - c.x, dz = p.z - c.z, dist = Math.hypot(dx, dz);
      if (dist > 130) { this.retire(i); continue; }
      c.suit = Math.max(0, c.suit - dt);
      if (t > c.but) { c.but = t + 2 + Math.random() * 4; if (c.espece !== 'voilier') c.cap += (Math.random() - 0.5) * 3; }
      if (c.suit > 0 && dist > 2.5) c.cap = Math.atan2(-dx, -dz);
      let v = 0;
      if (c.espece === 'voilier') {
        v = 6; const a = Math.atan2(c.z - c.cz, c.x - c.cx) + 0.01; // grands cercles autour de son territoire
        const R = 34, tx = c.cx + Math.cos(a + 0.3) * R, tz = c.cz + Math.sin(a + 0.3) * R;
        const vise = Math.atan2(-(tx - c.x), -(tz - c.z)), e = Math.atan2(Math.sin(vise - c.cap), Math.cos(vise - c.cap));
        c.cap += e * dt * 0.8; c.g.rotation.z = e * 0.5; c.y = c.cy + Math.sin(t * 0.3 + c.phase) * 4;
      } else if (c.espece === 'lampillon') {
        v = c.suit > 0 && dist < 2.5 ? 0 : c.suit > 0 ? 3.4 : 0.7;
        const s = this.monde.solSous(c.x, c.y + 3, c.z), h = (c.suit > 0 ? p.y + 1.8 : (s ?? c.cy) + 2.6) + Math.sin(t * 0.8 + c.phase) * 0.6;
        c.y += (h - c.y) * dt * 0.9; if (s === null && !c.suit) c.cap = Math.atan2(c.x - c.cx, c.z - c.cz);
      } else v = c.suit > 0 ? (dist < 2.5 ? 0 : 2.8) : Math.sin(c.but * 7) > 0 ? 1.1 : 0;
      const nx = c.x - Math.sin(c.cap) * v * dt, nz = c.z - Math.cos(c.cap) * v * dt;
      if (c.espece === 'dodeline') {
        const s = this.monde.solSous(nx, c.y + 1.2, nz);
        // Une dodeline évite l'eau et les à-pics, et ne grimpe qu'un bloc.
        if (s === null || s < c.y - 2.2 || this.monde.eau(nx, s, nz) || this.monde.solide(Math.floor(nx), Math.floor(s) , Math.floor(nz))) c.cap += 2 * dt + (v ? 0.6 : 0);
        else { c.x = nx; c.z = nz; }
        const sol = this.monde.solSous(c.x, c.y + 1.2, c.z);
        if (sol !== null) c.y += (sol - c.y) * Math.min(1, dt * 12);
        else if ((c.y -= dt * 8) < 0) { this.retire(i); continue; }
      } else { c.x = nx; c.z = nz; }
      c.g.position.set(c.x, c.y, c.z);
      c.g.rotation.y += Math.atan2(Math.sin(c.cap - c.g.rotation.y), Math.cos(c.cap - c.g.rotation.y)) * Math.min(1, dt * 5);
      c.g.visible = dist < 120;
      if (dist < 90) c.anim(t + c.phase, dt, v ? 1 : 0);
    }
  }
  private retire(i: number) {
    const [c] = this.liste.splice(i, 1); this.groupe.remove(c.g);
    c.g.traverse((o) => { const m = o as THREE.Mesh; if (m.isMesh) { if (m.geometry !== sph) m.geometry.dispose(); (m.material as THREE.Material).dispose(); } });
  }
  proche(o: THREE.Vector3, d: THREE.Vector3, max = 4.5): Creature | null {
    let best: Creature | null = null, bd = max;
    for (const c of this.liste) {
      if (c.espece === 'voilier') continue;
      const v = new THREE.Vector3(c.x, c.y + (c.espece === 'dodeline' ? 0.5 : 0), c.z).sub(o), l = v.length();
      if (l < bd && v.dot(d) / l > 0.9) { bd = l; best = c; }
    }
    return best;
  }
  detruit() { while (this.liste.length) this.retire(0); this.groupe.removeFromParent(); }
}
