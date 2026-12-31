import * as THREE from 'three';
import { B, OBJETS, type Genre } from './blocks';
import type { Monde } from './monde';

/** Icônes d'objets, dessinées au trait plein dans une pastille. */
export function iconesObjets(): Record<number, string> {
  const cv = document.createElement('canvas'); cv.width = cv.height = 96; const g = cv.getContext('2d')!;
  const D: Record<Genre, (c: string) => void> = {
    diapason: (c) => { g.strokeStyle = '#b98362'; g.lineWidth = 9; trait([[26, 74], [47, 50]]); g.strokeStyle = c; g.lineWidth = 9; g.beginPath(); g.moveTo(58, 14); g.quadraticCurveTo(30, 40, 47, 50); g.quadraticCurveTo(58, 66, 82, 38); g.stroke(); },
    lame: (c) => { for (const a of [-0.5, 0, 0.5]) { g.save(); g.translate(30, 72); g.rotate(0.78 + a); g.fillStyle = c; g.globalAlpha = a ? 0.8 : 1; g.beginPath(); g.moveTo(-4, 0); g.quadraticCurveTo(-15, -36, 4, -62); g.quadraticCurveTo(14, -32, 5, 0); g.fill(); g.restore(); } g.fillStyle = '#b98362'; g.beginPath(); g.arc(30, 72, 9, 0, 7); g.fill(); },
    pique: (c) => { g.strokeStyle = '#b98362'; g.lineWidth = 6; trait([[18, 80], [62, 34]]); g.fillStyle = c; g.beginPath(); g.arc(66, 30, 20, 2.2, 5.9); g.arc(72, 38, 17, 5.6, 2.5, true); g.fill(); g.beginPath(); g.moveTo(57, 31); g.lineTo(84, 12); g.lineTo(65, 40); g.fill(); },
    fronde: (c) => { g.strokeStyle = '#b98362'; g.lineWidth = 8; trait([[48, 84], [48, 54], [24, 24]]); trait([[48, 54], [72, 24]]); g.strokeStyle = '#f6efe4'; g.lineWidth = 3; trait([[24, 24], [48, 40], [72, 24]]); g.fillStyle = c; g.beginPath(); g.arc(48, 36, 9, 0, 7); g.fill(); },
    fruit: (c) => { g.fillStyle = c; g.beginPath(); g.ellipse(48, 54, 24, 28, 0, 0, 7); g.fill(); g.strokeStyle = '#ffd9a8'; g.lineWidth = 3; for (const k of [-12, 0, 12]) { g.beginPath(); g.moveTo(48, 27); g.quadraticCurveTo(48 + k * 2.4, 54, 48, 81); g.stroke(); } g.fillStyle = '#edb650'; g.beginPath(); g.moveTo(48, 28); g.quadraticCurveTo(58, 6, 78, 16); g.quadraticCurveTo(66, 30, 48, 28); g.fill(); },
    plan: (c) => { g.fillStyle = '#f6efe4'; g.save(); g.translate(48, 48); g.rotate(-0.14); g.beginPath(); g.roundRect(-27, -27, 54, 54, 8); g.fill(); g.strokeStyle = c; g.lineWidth = 5; g.beginPath(); g.arc(0, 11, 17, Math.PI, 0); g.lineTo(-17, 11); g.stroke(); g.restore(); },
  };
  const trait = (p: number[][]) => { g.lineCap = g.lineJoin = 'round'; g.beginPath(); p.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.stroke(); };
  return Object.fromEntries(Object.entries(OBJETS).map(([id, o]) => {
    g.clearRect(0, 0, 96, 96); g.fillStyle = '#24415a'; g.beginPath(); g.arc(48, 48, 46, 0, 7); g.fill(); D[o.genre](o.couleur);
    if (+id === 110) { g.fillStyle = '#24415a'; g.fillRect(28, 40, 40, 26); g.fillStyle = o.couleur; g.fillRect(24, 48, 48, 7); }
    return [id, cv.toDataURL()];
  }));
}

/** Objet tenu, attaché à la caméra. */
export class Main {
  readonly groupe = new THREE.Group(); private id = -1; private geste = 1; private duree = 0.3; garde = 0;
  montre(id: number) {
    if (id === this.id) return; this.id = id;
    this.groupe.traverse((o) => { const m = o as THREE.Mesh; if (m.isMesh) { m.geometry.dispose(); (m.material as THREE.Material).dispose(); } }); this.groupe.clear();
    const o = OBJETS[id]; if (!o) return;
    const mt = (c: string, e = 0.12) => new THREE.MeshLambertMaterial({ color: c, emissive: c, emissiveIntensity: e, side: THREE.DoubleSide });
    const add = (g: THREE.BufferGeometry, c: string, e?: number) => { const m = new THREE.Mesh(g, mt(c, e)); this.groupe.add(m); return m; };
    const bois = '#a86f58';
    if (o.genre === 'diapason') {
      add(new THREE.CylinderGeometry(0.022, 0.03, 0.42, 9), bois);
      const c = new THREE.CatmullRomCurve3([[-0.13, 0.5], [-0.12, 0.33], [0, 0.22], [0.12, 0.33], [0.13, 0.5]].map(([x, y]) => new THREE.Vector3(x, y, 0)));
      add(new THREE.TubeGeometry(c, 26, 0.028, 9), o.couleur, 0.3);
    } else if (o.genre === 'lame') {
      const s = new THREE.Shape(); s.moveTo(-0.02, 0); s.quadraticCurveTo(-0.09, 0.3, 0.03, 0.56); s.quadraticCurveTo(0.1, 0.28, 0.03, 0);
      for (const a of [-0.42, 0, 0.42]) { const m = add(new THREE.ExtrudeGeometry(s, { depth: 0.012, bevelSize: 0.006, bevelThickness: 0.006, bevelSegments: 1 }), o.couleur, 0.25); m.rotation.z = a; m.position.z = a * 0.03; }
      add(new THREE.CylinderGeometry(0.028, 0.028, 0.2, 9).translate(0, -0.09, 0), bois);
    } else if (o.genre === 'pique') {
      add(new THREE.CylinderGeometry(0.018, 0.022, 1.3, 9), bois);
      add(new THREE.TorusGeometry(0.13, 0.022, 7, 20, 3.4).rotateZ(-0.13).translate(0, 0.72, 0).rotateZ(0), o.couleur, 0.35); add(new THREE.ConeGeometry(0.035, 0.34, 7).translate(0, 0.86, 0), o.couleur, 0.35);
    } else if (o.genre === 'fronde') {
      add(new THREE.CylinderGeometry(0.024, 0.028, 0.32, 9).translate(0, -0.1, 0), bois);
      for (const s of [-1, 1]) add(new THREE.CylinderGeometry(0.018, 0.022, 0.3, 9).translate(0, 0.14, 0).rotateZ(s * 0.6), bois);
      add(new THREE.SphereGeometry(0.055, 14, 10).translate(0, 0.2, 0), o.couleur, 1.2);
    } else if (o.genre === 'fruit') { add(new THREE.SphereGeometry(0.11, 16, 12).scale(0.9, 1.15, 0.9), o.couleur, 0.3); }
    else add(new THREE.CylinderGeometry(0.045, 0.045, 0.42, 12).rotateZ(1.2), '#f6efe4');
  }
  frappe(d: number) { this.geste = 0; this.duree = d; }
  actualise(t: number, dt: number, marche: number, creuse: boolean) {
    this.geste = Math.min(1, this.geste + dt / this.duree); const s = Math.sin(this.geste * Math.PI), G = OBJETS[this.id]?.genre, p = G === 'pique', v = creuse ? Math.sin(t * 34) * 0.012 : 0;
    this.groupe.position.set(0.4 - this.garde * 0.26 - (p ? 0 : s * 0.22) + v, -0.38 + this.garde * 0.12 + Math.sin(marche * 3) * 0.012 + (p ? 0.05 : s * 0.09), -0.72 - s * (p ? 0.65 : 0.22) - (creuse ? 0.08 : 0));
    this.groupe.rotation.set(p ? -1.25 : -0.35 - s * 1.15 - (creuse ? 0.45 : 0), p ? 0.12 : -0.35 + s * 0.5, (p ? 0 : 0.12) + this.garde * 1.15);
  }
}

type Bati = [number, number, number, number][];
/** Refuge rond en ruban tressé, avec une porte fermée par un rideau de brume. */
export function refuge(x: number, y: number, z: number): Bati {
  const out: Bati = [];
  for (let i = -3; i <= 3; i++) for (let k = -3; k <= 3; k++) for (let j = -1; j <= 4; j++) {
    const d = Math.hypot(i, k, Math.max(0, j) * 0.82);
    if (j === -1 ? Math.hypot(i, k) <= 3.4 : d > 2.65 && d <= 3.55) out.push([x + i, y + j, z + k, k === 3 && i === 0 && (j === 0 || j === 1) ? B.RIDEAU : j === 1 && (Math.abs(i) === 3) && k === 0 ? B.VERRE : B.TRESSE]);
  }
  out.push([x, y + 2, z, B.LANTERNE]);
  return out;
}
export function passerelle(x: number, y: number, z: number, dx: number, dz: number): Bati {
  const out: Bati = [];
  for (let i = 0; i < 14; i++) for (const c of [0, 1]) out.push([x + dx * i + (dz ? c : 0), y, z + dz * i + (dx ? c : 0), i % 5 === 4 && c ? B.VERRE : B.TRESSE]);
  return out;
}
/** Bâtit sans rien écraser ni enfermer le joueur dans un bloc. */
export function batit(m: Monde, plan: Bati, libre: (x: number, y: number, z: number) => boolean) {
  let n = 0;
  for (const [x, y, z, b] of plan) if ((!m.bloc(x, y, z) || m.bloc(x, y, z) === B.EAU) && libre(x, y, z) && m.pose(x, y, z, b)) n++;
  return n;
}
