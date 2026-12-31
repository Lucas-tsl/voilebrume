import * as THREE from 'three';
import { B, OPAQUE } from './blocks';
import type { Joueur } from './joueur';
import type { Monde } from './monde';
import { embrume } from './rendu';
import type { Phare } from './worldgen';

export type Sorte = 'rongelueur' | 'echassier' | 'crachesel';
interface Fiche { nom: string; vie: number; force: number; vitesse: number; portee: number; arme: number; repos: number; larg: number; haut: number; butin: [number, number] }
/** Trois menaces propres à Voilebrume, chacune avec un geste d'attaque lisible. */
export const FICHES: Record<Sorte, Fiche> = {
  rongelueur: { nom: 'Rongelueur', vie: 20, force: 11, vitesse: 3.9, portee: 1.9, arme: 0.42, repos: 1.1, larg: 0.45, haut: 0.8, butin: [B.ECLAT, 0.45] },
  echassier: { nom: 'Échassier de brume', vie: 34, force: 18, vitesse: 2.7, portee: 3.1, arme: 0.75, repos: 1.7, larg: 0.45, haut: 2.7, butin: [B.ECLAT, 1] },
  crachesel: { nom: 'Crachesel', vie: 16, force: 9, vitesse: 0, portee: 17, arme: 0.6, repos: 2.1, larg: 0.45, haut: 1.2, butin: [B.AMBRE, 1] },
};

export interface Menace {
  sorte: Sorte; f: Fiche; g: THREE.Group; yeux: THREE.MeshLambertMaterial; anim: (t: number, marche: number, arme: number) => void;
  x: number; y: number; z: number; vx: number; vy: number; vz: number; cap: number; vie: number;
  arme: number; repos: number; sonne: number; blesse: number; eveil: boolean; but: number; phase: number; fuite: number; mort: number;
}
interface Tir { m: THREE.Mesh; v: THREE.Vector3; vie: number; force: number; joueur: boolean }
export interface Coup { force: number; x: number; z: number; auteur: Menace }
export interface Suites { touche(c: Coup): void; vaincu(m: Menace): void; son(q: 'alerte' | 'crache' | 'impact', d: number): void }

const L = (c: string, e = 0, o: THREE.MeshLambertMaterialParameters = {}) => embrume(new THREE.MeshLambertMaterial({ color: c, emissive: c, emissiveIntensity: e, ...o }));
const boule = new THREE.SphereGeometry(1, 18, 12);
const mesh = (g: THREE.BufferGeometry, m: THREE.Material, x = 0, y = 0, z = 0, s: [number, number, number] | number = 1) => {
  const o = new THREE.Mesh(g, m); o.position.set(x, y, z); if (typeof s === 'number') o.scale.setScalar(s); else o.scale.set(...s); o.castShadow = true; return o;
};

/** Croissant de coquille rampant, gueule en anneau qui aspire la lumière. */
function rongelueur() {
  const g = new THREE.Group(), coque = L('#4a2f52'), yeux = L('#ff6b5e', 1.2), segs: THREE.Mesh[] = [];
  for (let i = 0; i < 6; i++) { const s = mesh(boule, coque, 0, 0.34, i * 0.26 - 0.35, [0.46 - i * 0.055, 0.36 - i * 0.04, 0.24]); g.add(s); segs.push(s); }
  for (let i = 0; i < 4; i++) g.add(mesh(new THREE.ConeGeometry(0.07, 0.34, 7), L('#e7b7a0'), 0, 0.72 - i * 0.05, i * 0.26 - 0.25));
  const gueule = mesh(new THREE.TorusGeometry(0.24, 0.07, 10, 22), yeux, 0, 0.36, -0.62); g.add(gueule);
  const griffes: THREE.Mesh[] = [];
  for (let i = 0; i < 8; i++) { const p = mesh(new THREE.ConeGeometry(0.05, 0.42, 6).rotateX(Math.PI).translate(0, -0.18, 0), L('#7d5a80'), i % 2 ? 0.42 : -0.42, 0.36, Math.floor(i / 2) * 0.26 - 0.35); p.rotation.z = i % 2 ? 0.5 : -0.5; g.add(p); griffes.push(p); }
  return { g, yeux, anim: (t: number, m: number, a: number) => {
    segs.forEach((s, i) => (s.position.x = Math.sin(t * 7 - i * 0.8) * 0.05 * m)); griffes.forEach((p, i) => (p.rotation.x = Math.sin(t * 16 + i * 1.7) * 0.5 * m));
    gueule.scale.setScalar(1 + a * 0.8); gueule.position.z = -0.62 - a * 0.15;
  } };
}
/** Silhouette de voile sur trois échasses, un œil unique suspendu dedans. */
function echassier() {
  const g = new THREE.Group(), os = L('#cfd3e6'), yeux = L('#b48cff', 1.6), jambes: THREE.Group[] = [];
  for (let i = 0; i < 3; i++) {
    const j = new THREE.Group(), a = (i / 3) * 6.283 + Math.PI / 2; j.position.set(Math.cos(a) * 0.18, 1.75, Math.sin(a) * 0.18);
    const c = mesh(new THREE.CylinderGeometry(0.045, 0.028, 1.85, 7).translate(0, -0.9, 0), os); c.rotation.set(Math.sin(a) * -0.24, 0, Math.cos(a) * 0.24); j.add(c); g.add(j); jambes.push(j);
  }
  const profil = [[0.02, 1], [0.2, 0.92], [0.34, 0.6], [0.4, 0.2], [0.56, -0.22]].map(([x, y]) => new THREE.Vector2(x, y));
  const voile = mesh(new THREE.LatheGeometry(profil, 18), L('#6c7cb0', 0.12, { side: THREE.DoubleSide, transparent: true, opacity: 0.82 }), 0, 1.75, 0);
  const oeil = mesh(boule, yeux, 0, 2.12, -0.3, 0.13);
  const bras = mesh(new THREE.TorusGeometry(0.75, 0.045, 6, 20, 2.1).rotateX(Math.PI / 2), os, 0, 1.95, -0.1);
  g.add(voile, oeil, bras);
  return { g, yeux, anim: (t: number, m: number, a: number) => {
    jambes.forEach((j, i) => { j.rotation.x = Math.sin(t * 5 + i * 2.09) * 0.32 * m; });
    voile.rotation.y = Math.sin(t * 0.8) * 0.3; voile.scale.y = 1 + Math.sin(t * 2) * 0.04 + a * 0.2; bras.rotation.y = -1.05 + Math.sin(t) * 0.15 + a * 2.3; oeil.scale.setScalar(0.13 + a * 0.08);
  } };
}
/** Fleur minérale fixée au sol qui gonfle puis crache un éclat de sel. */
function crachesel() {
  const g = new THREE.Group(), yeux = L('#ffd1c4', 0.7), petales: THREE.Group[] = [];
  g.add(mesh(new THREE.CylinderGeometry(0.16, 0.38, 0.6, 10), L('#b8707c'), 0, 0.3, 0));
  const bulbe = mesh(boule, yeux, 0, 0.78, 0, 0.27); g.add(bulbe);
  for (let i = 0; i < 7; i++) { const p = new THREE.Group(); p.position.y = 0.6; p.rotation.y = (i / 7) * 6.283; const c = mesh(new THREE.ConeGeometry(0.13, 0.75, 5).translate(0, 0.36, 0), L('#f0a3a8')); c.position.z = 0.2; c.rotation.x = 0.5; p.add(c); g.add(p); petales.push(p); }
  return { g, yeux, anim: (t: number, _m: number, a: number) => { bulbe.scale.setScalar(0.27 + a * 0.16); petales.forEach((p, i) => (p.children[0].rotation.x = 0.4 + Math.sin(t * 1.5 + i) * 0.08 + a * 0.55)); } };
}
const FAB = { rongelueur, echassier, crachesel };
const angle = (a: number) => Math.atan2(Math.sin(a), Math.cos(a));

export class Menaces {
  readonly groupe = new THREE.Group(); readonly liste: Menace[] = [];
  private tirs: Tir[] = []; private essai = 0;
  private matTir = [L('#ffd9cf', 0.9), L('#ffb04d', 1.6)]; private geoTir = new THREE.OctahedronGeometry(0.15);
  constructor(private monde: Monde, private phares: Phare[], private suites: Suites) {}

  nait(sorte: Sorte, x: number, y: number, z: number): Menace {
    const r = FAB[sorte](), f = FICHES[sorte];
    const m: Menace = { sorte, f, ...r, x, y, z, vx: 0, vy: 0, vz: 0, cap: Math.random() * 6.28, vie: f.vie, arme: 0, repos: 0.6, sonne: 0, blesse: 0, eveil: false, but: 0, phase: Math.random() * 50, fuite: 0, mort: 0 };
    r.g.position.set(x, y, z); this.groupe.add(r.g); this.liste.push(m); return m;
  }

  /** Cherche un point sombre où une menace peut apparaître. */
  private peuple(q: Joueur, nuit: boolean) {
    const a = Math.random() * 6.283, d = 13 + Math.random() * 19, x = Math.floor(q.x + Math.cos(a) * d), z = Math.floor(q.z + Math.sin(a) * d);
    if (!this.monde.charge(x, z)) return;
    const nb = (s: Sorte) => this.liste.filter((m) => m.sorte === s).length, M = this.monde;
    const sousTerre = M.couvert(q.x, q.y + 3, q.z);
    let y: number | null;
    if (sousTerre || !nuit) {
      y = null; // sol de grotte à hauteur proche du joueur
      for (let k = Math.floor(q.y) + 8; k > q.y - 12; k--) if (OPAQUE[M.bloc(x, k - 1, z)] && !M.mur(x, k, z) && !M.mur(x, k + 1, z) && M.couvert(x, k + 2, z)) { y = k; break; }
      if (y === null || M.gen.sol(x, z)!?.haut - y < 5) return;
    } else y = M.solSous(x, 103, z);
    if (y === null || M.mur(x, y, z) || M.mur(x, y + 1, z) || M.bloc(x, y - 1, z) === B.SOUFFLEUR) return;
    if (this.phares.some((p) => Math.hypot(p.x - x, p.z - z) < 13 && Math.abs(p.y - y!) < 12) || M.eclaire(x, y, z, 9)) return;
    const s: Sorte = sousTerre || !nuit ? (Math.random() < 0.72 ? 'rongelueur' : 'crachesel') : Math.random() < 0.8 ? 'echassier' : 'crachesel';
    if (nb(s) >= { rongelueur: 5, echassier: 3, crachesel: 3 }[s]) return;
    if (s === 'echassier' && M.mur(x, y + 2, z)) return;
    this.nait(s, x + 0.5, y, z + 0.5);
  }

  private libre(m: Menace, x: number, y: number, z: number) {
    const l = m.f.larg;
    for (let j = Math.floor(y + 1e-3); j <= Math.floor(y + m.f.haut); j++) for (const i of [-l, l]) for (const k of [-l, l]) if (this.monde.mur(Math.floor(x + i), j, Math.floor(z + k))) return false;
    return true;
  }
  private vue(m: Menace, q: Joueur) {
    const o = new THREE.Vector3(m.x, m.y + m.f.haut * 0.75, m.z), d = new THREE.Vector3(q.x, q.y + 1.2, q.z).sub(o), l = d.length();
    const v = this.monde.vise(o, d.divideScalar(l), l); return !v || v.t >= l - 0.3;
  }

  actualise(t: number, dt: number, q: Joueur, nuit: boolean, actif: boolean) {
    if (actif && this.liste.length < 9 && (this.essai += dt) > 0.35) { this.essai = 0; this.peuple(q, nuit); }
    for (let i = this.liste.length - 1; i >= 0; i--) {
      const m = this.liste[i], dx = q.x - m.x, dz = q.z - m.z, dist = Math.hypot(dx, dz), dy = q.y - m.y;
      if (m.mort > 0) { m.mort += dt; m.g.scale.setScalar(Math.max(0.01, 1 - m.mort * 2.4)); m.g.position.y += dt * 0.8; if (m.mort > 0.4) this.retire(i); continue; }
      // Le jour dissipe les échassiers, l'éloignement oublie les autres.
      if (dist > 62 || m.y < 2 || (m.sorte === 'echassier' && !nuit && !this.monde.couvert(m.x, m.y + 3, m.z))) { m.mort = 0.001; continue; }
      m.repos = Math.max(0, m.repos - dt); m.sonne = Math.max(0, m.sonne - dt); m.blesse = Math.max(0, m.blesse - dt); m.fuite = Math.max(0, m.fuite - dt);
      if (t > m.but) {
        m.but = t + 0.35 + Math.random() * 0.2;
        const eveil = dist < (m.sorte === 'crachesel' ? 16 : 19) && Math.abs(dy) < 9 && this.vue(m, q);
        if (eveil && !m.eveil) this.suites.son('alerte', dist);
        m.eveil = eveil || (m.eveil && dist < 24 && m.sorte !== 'crachesel');
        if (!m.eveil && Math.random() < 0.3) m.cap += (Math.random() - 0.5) * 2.5;
        if (m.sorte === 'echassier' && this.monde.eclaire(m.x, m.y + 1, m.z, 6)) { m.fuite = 1.6; m.arme = 0; }
      }
      let v = 0;
      if (m.fuite > 0) { m.cap = Math.atan2(dx, dz); v = m.f.vitesse; }
      else if (m.eveil && m.sonne <= 0) {
        m.cap += angle(Math.atan2(-dx, -dz) - m.cap) * Math.min(1, dt * 7);
        const aPortee = dist < m.f.portee * 0.85 && Math.abs(dy) < (m.sorte === 'crachesel' ? 9 : 2.4);
        if (m.arme > 0) {
          m.arme += dt;
          if (m.arme >= m.f.arme) {
            m.arme = 0; m.repos = m.f.repos;
            if (m.sorte === 'crachesel') this.crache(m, q);
            else { if (m.sorte === 'rongelueur') { m.vx = -Math.sin(m.cap) * 6; m.vz = -Math.cos(m.cap) * 6; } if (dist < m.f.portee && Math.abs(dy) < 2.6 && this.vue(m, q)) this.suites.touche({ force: m.f.force, x: m.x, z: m.z, auteur: m }); }
          }
        } else if (aPortee && m.repos <= 0) m.arme = 0.001;
        else if (!aPortee || dist > 1.6) v = m.f.vitesse;
      } else if (!m.eveil) v = m.sorte === 'crachesel' ? 0 : m.f.vitesse * 0.3;
      const k = Math.min(1, dt * (m.sonne > 0 ? 2.5 : 8));
      m.vx += (-Math.sin(m.cap) * v - m.vx) * k; m.vz += (-Math.cos(m.cap) * v - m.vz) * k;
      this.bouge(m, dt);
      m.g.position.set(m.x, m.y, m.z); m.g.rotation.y = m.cap;
      m.yeux.emissiveIntensity = m.blesse > 0 ? 4 : 1 + (m.arme / m.f.arme) * 3;
      m.anim(t + m.phase, Math.min(1, Math.hypot(m.vx, m.vz) / 1.5), m.arme / m.f.arme);
    }
    this.tirsAvancent(dt, q);
  }
  private bouge(m: Menace, dt: number) {
    m.vy = Math.max(-25, m.vy - 24 * dt);
    const ny = m.y + m.vy * dt; let sol = false;
    if (this.libre(m, m.x, ny, m.z)) m.y = ny; else { if (m.vy < 0) { m.y = Math.floor(ny) + 1; sol = true; } m.vy = 0; }
    for (const [ax, d] of [['x', m.vx * dt], ['z', m.vz * dt]] as const) {
      const x = m.x + (ax === 'x' ? d : 0), z = m.z + (ax === 'z' ? d : 0);
      if (this.libre(m, x, m.y, z)) {
        const s = this.monde.solSous(x, m.y + 0.5, z); // ne se jette pas dans le vide
        if (sol && m.sonne <= 0 && (s === null || s < m.y - 4)) { if (!m.eveil) m.cap += 2; continue; }
        m.x = x; m.z = z;
      } else if (sol && m.f.vitesse && this.libre(m, x, Math.floor(m.y + 1e-3) + 1, z)) { m.y = Math.floor(m.y + 1e-3) + 1; m.x = x; m.z = z; }
      else if (!m.eveil) m.cap += dt * 4;
    }
  }

  private crache(m: Menace, q: Joueur) {
    const o = new THREE.Vector3(m.x, m.y + 1, m.z), d = new THREE.Vector3(q.x + q.vx * 0.3, q.y + 1.1, q.z + q.vz * 0.3).sub(o), l = d.length();
    this.lance(o, d.normalize().multiplyScalar(13).add(new THREE.Vector3(0, l * 0.12, 0)), m.f.force, false); this.suites.son('crache', l);
  }
  lance(o: THREE.Vector3, v: THREE.Vector3, force: number, joueur: boolean) {
    const m = new THREE.Mesh(this.geoTir, this.matTir[joueur ? 1 : 0]); m.position.copy(o); this.groupe.add(m); this.tirs.push({ m, v, vie: 4, force, joueur });
  }
  private tirsAvancent(dt: number, q: Joueur) {
    for (let i = this.tirs.length - 1; i >= 0; i--) {
      const s = this.tirs[i]; let fin = (s.vie -= dt) <= 0;
      for (let k = 0; k < 4 && !fin; k++) {
        const p = s.m.position.addScaledVector(s.v, dt / 4);
        if (this.monde.mur(Math.floor(p.x), Math.floor(p.y), Math.floor(p.z))) { this.suites.son('impact', Math.hypot(p.x - q.x, p.z - q.z)); fin = true; }
        else if (s.joueur) { const c = this.liste.find((m) => !m.mort && Math.hypot(m.x - p.x, m.z - p.z) < m.f.larg + 0.35 && p.y > m.y - 0.2 && p.y < m.y + m.f.haut + 0.3); if (c) { this.frappe(c, s.force, s.v.x, s.v.z, 4); fin = true; } }
        else if (Math.hypot(q.x - p.x, q.z - p.z) < 0.5 && p.y > q.y && p.y < q.y + 1.8) { this.suites.touche({ force: s.force, x: p.x - s.v.x, z: p.z - s.v.z, auteur: this.liste[0] }); fin = true; }
      }
      s.v.y -= 5 * dt; s.m.rotation.x += dt * 9; s.m.rotation.y += dt * 7;
      if (fin) { s.m.removeFromParent(); this.tirs.splice(i, 1); }
    }
  }

  /** Menace touchée par un coup porté depuis o dans la direction d. */
  vise(o: THREE.Vector3, d: THREE.Vector3, portee: number): Menace | null {
    let best: Menace | null = null, bd = portee;
    for (const m of this.liste) {
      if (m.mort) continue;
      const y = Math.min(m.y + m.f.haut, Math.max(m.y, o.y + d.y * Math.hypot(m.x - o.x, m.z - o.z))), v = new THREE.Vector3(m.x - o.x, y - o.y, m.z - o.z), l = v.length();
      if (l - m.f.larg < bd && v.dot(d) / l > Math.cos(Math.atan2(m.f.larg + 0.3, l))) { bd = l - m.f.larg; best = m; }
    }
    return best;
  }
  frappe(m: Menace, force: number, dx: number, dz: number, recul: number) {
    if (m.mort) return;
    const l = Math.hypot(dx, dz) || 1; m.vie -= force; m.blesse = 0.16; m.eveil = true; m.arme = 0; m.repos = Math.max(m.repos, 0.3);
    if (m.f.vitesse) { m.vx = (dx / l) * recul; m.vz = (dz / l) * recul; m.vy = 3; m.sonne = 0.3; }
    if (m.vie <= 0) { m.mort = 0.001; this.suites.vaincu(m); }
  }
  proches(q: Joueur, r: number) { return this.liste.some((m) => !m.mort && Math.hypot(m.x - q.x, m.z - q.z) < r && Math.abs(m.y - q.y) < 8); }
  vide() { while (this.liste.length) this.retire(0); for (const s of this.tirs) s.m.removeFromParent(); this.tirs = []; }
  private retire(i: number) {
    const [m] = this.liste.splice(i, 1); m.g.removeFromParent();
    m.g.traverse((o) => { const k = o as THREE.Mesh; if (k.isMesh) { if (k.geometry !== boule) k.geometry.dispose(); (k.material as THREE.Material).dispose(); } });
  }
  detruit() { this.vide(); this.geoTir.dispose(); this.matTir.forEach((m) => m.dispose()); this.groupe.removeFromParent(); }
}
