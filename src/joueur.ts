export interface Terrain { solide(x: number, y: number, z: number): boolean }
/** Terrain avec ses éléments actifs : souffleurs et eau. */
export interface Milieu extends Terrain { estSouffleur?(x: number, y: number, z: number): boolean; eau?(x: number, y: number, z: number): boolean }
export interface Commandes { avant: number; cote: number; saut: boolean; course: boolean; voile: boolean }

export const LARG = 0.3, HAUT = 1.7, OEIL = 1.55;
const G = 24;

/** Physique du personnage, indépendante de l'affichage pour être testable. */
export class Joueur {
  x = 0; y = 0; z = 0; vx = 0; vy = 0; vz = 0;
  auSol = false; plane = false; nage = false; marche = 0;
  /** Décalage de caméra résorbé après une montée automatique. */
  lissage = 0;
  evenement: 'souffle' | 'atterrit' | 'saute' | null = null;
  private tSol = 0;

  occupe(m: Terrain, x = this.x, y = this.y, z = this.z) {
    for (let i = Math.floor(x - LARG); i <= Math.floor(x + LARG); i++)
      for (let k = Math.floor(z - LARG); k <= Math.floor(z + LARG); k++)
        for (let j = Math.floor(y + 1e-4); j <= Math.floor(y + HAUT); j++) if (m.solide(i, j, k)) return true;
    return false;
  }

  avance(dt: number, c: Commandes, lacet: number, m: Milieu) {
    this.evenement = null;
    const n = Math.ceil(dt / 0.012);
    for (let i = 0; i < n; i++) this.pas(dt / n, c, lacet, m);
    this.lissage *= Math.exp(-dt * 14);
  }

  private pas(dt: number, c: Commandes, lacet: number, m: Milieu) {
    const l = Math.hypot(c.avant, c.cote) || 1, s = Math.sin(lacet), k = Math.cos(lacet);
    const a = c.avant / l, b = c.cote / l;
    this.nage = !!m.eau?.(this.x, this.y + 0.7, this.z);
    this.plane = !this.auSol && !this.nage && !m.eau?.(this.x, this.y - 0.6, this.z) && c.voile && this.vy < 1.5;
    const v = this.plane ? 11.5 : this.nage ? (c.course ? 4.6 : 3.4) : c.course ? 7.4 : 4.7;
    // En vol plané, la voile avance toujours un peu dans la direction du regard.
    const av = this.plane ? Math.max(a, 0.35) : a;
    const cx = (-s * av + k * b) * v, cz = (-k * av - s * b) * v;
    const acc = 1 - Math.exp(-dt * (this.auSol ? 13 : this.plane ? 2.2 : 3.5));
    this.vx += (cx - this.vx) * acc; this.vz += (cz - this.vz) * acc;
    if (this.nage) this.vy += ((c.voile ? 3.6 : -1.3) - this.vy) * (1 - Math.exp(-dt * 6));
    else if (this.plane && this.vy < -1.9) this.vy += (-1.9 - this.vy) * (1 - Math.exp(-dt * 6));
    else this.vy -= G * dt;
    this.vy = Math.max(this.vy, -42);
    this.tSol = this.auSol ? 0.1 : this.tSol - dt;
    if (c.saut && this.tSol > 0) { this.vy = 8.6; this.tSol = 0; this.auSol = false; this.evenement = 'saute'; }

    this.deplace('x', this.vx * dt, m); this.deplace('z', this.vz * dt, m);
    const avant = this.auSol, vy = this.vy;
    this.auSol = false;
    const ny = this.y + this.vy * dt;
    if (this.occupe(m, this.x, ny, this.z)) {
      if (this.vy < 0) {
        this.y = Math.floor(ny) + 1;
        if (this.occupe(m)) this.y = Math.ceil(this.y);
        this.auSol = true;
        if (!avant && vy < -5) this.evenement = 'atterrit';
      }
      this.vy = 0;
    } else this.y = ny;
    if (this.auSol) {
      this.marche += Math.hypot(this.vx, this.vz) * dt;
      if (m.estSouffleur?.(this.x, this.y - 0.5, this.z)) { this.vy = 31; this.auSol = false; this.tSol = 0; this.evenement = 'souffle'; }
    }
  }

  private deplace(ax: 'x' | 'z', d: number, m: Milieu) {
    if (!d) return;
    const x = this.x + (ax === 'x' ? d : 0), z = this.z + (ax === 'z' ? d : 0);
    if (!this.occupe(m, x, this.y, z)) { this.x = x; this.z = z; return; }
    // En nageant contre une berge, on s'y hisse.
    if (m.eau?.(this.x, this.y + 0.2, this.z) && this.vy > 0) this.vy = Math.max(this.vy, 6.5);
    // Enjambe un bloc sans avoir à sauter.
    const y1 = Math.floor(this.y + 1e-3) + 1;
    if (this.auSol && !this.occupe(m, x, y1, z) && !this.occupe(m, this.x, y1, this.z)) {
      this.lissage += this.y - y1; this.x = x; this.z = z; this.y = y1; return;
    }
    if (ax === 'x') this.vx = 0; else this.vz = 0;
  }
}
