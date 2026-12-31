import { B, MATIERES, OBJETS, RECETTES, type Recette } from './blocks';
import type { Partie } from './sauvegarde';

/** Règles d'inventaire, sans affichage. */
export class Sac {
  constructor(readonly p: Partie) {}
  get libre() { return this.p.mode === 'atelier'; }
  get actif() { return this.p.ceinture[this.p.choix]; }
  nb(b: number) { return this.libre ? Infinity : this.p.sac[b] ?? 0; }
  ajoute(b: number, n = 1) {
    if (b === B.ECLAT) { this.p.eclats += n; return; }
    if (this.libre) return;
    this.p.sac[b] = (this.p.sac[b] ?? 0) + n;
    if (!this.p.ceinture.includes(b)) { const i = this.p.ceinture.indexOf(0); if (i >= 0) this.p.ceinture[i] = b; }
  }
  retire(b: number, n = 1): boolean {
    if (this.libre) return true;
    if (this.nb(b) < n) return false;
    if (!(this.p.sac[b] -= n)) { delete this.p.sac[b]; const i = this.p.ceinture.indexOf(b); if (i >= 0) this.p.ceinture[i] = 0; }
    return true;
  }
  /** Meilleur diapason possédé : il sert dès qu'on creuse, même rangé. */
  diapason() { let p = 0, v = 1; for (const [id, o] of Object.entries(OBJETS)) if (o.genre === 'diapason' && this.nb(+id) > 0 && o.palier > p) { p = o.palier; v = o.vitesse; } return { palier: p, vitesse: v }; }
  possible(r: Recette) { return r.cout.every(([b, n]) => this.nb(b) >= n); }
  faconne(r: Recette): boolean {
    if (!this.possible(r)) return false;
    for (const [b, n] of r.cout) this.retire(b, n);
    this.ajoute(r.sortie, r.quantite);
    return true;
  }
  /** Place une matière dans l'emplacement choisi ; échange si elle est déjà à la ceinture. */
  equipe(b: number, i = this.p.choix) {
    const c = this.p.ceinture, j = c.indexOf(b);
    if (j >= 0) c[j] = c[i];
    c[i] = b;
  }
  contenu(): number[] {
    return [...Object.keys(OBJETS).map(Number), ...MATIERES.map((_, i) => i).filter((i) => MATIERES[i].posable)].filter((i) => this.libre || this.nb(i) > 0);
  }
  recettes() { return RECETTES; }
}
