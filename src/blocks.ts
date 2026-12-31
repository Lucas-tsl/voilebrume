/** Catalogue des matières de Voilebrume. L'identifiant est aussi l'indice de texture. */
export type Son = 'mou' | 'pierre' | 'cristal' | 'bois' | 'sable';

export interface Matiere {
  nom: string;
  /** Secondes nécessaires pour la dissoudre au résonateur. Infinity = inaltérable. */
  durete: number;
  son: Son;
  /** Lumière émise, de 0 à 10. */
  lueur: number;
  transparent: boolean;
  couleur: string;
  /** Peut être posée par le joueur. */
  posable: boolean;
}

const m = (nom: string, couleur: string, durete: number, son: Son, o: Partial<Matiere> = {}): Matiere =>
  ({ nom, couleur, durete, son, lueur: 0, transparent: false, posable: true, ...o });

export const B = {
  VIDE: 0, MOUSSE: 1, TERREAU: 2, FEUILLETEE: 3, BASALTE: 4, SEL: 5, POUDRE: 6, CORAIL: 7, LILAS: 8,
  RUBAN: 9, VOILE: 10, VERRE: 11, AMBRE: 12, ECLAT: 13, SOUFFLEUR: 14, TRESSE: 15, ONDULEE: 16,
  LANTERNE: 17, VITRAIL: 18, SOCLE: 19, COEUR: 20, COEUR_VIF: 21, POLI: 22,
} as const;

export const MATIERES: Matiere[] = [
  m('Vide', '#000000', Infinity, 'mou', { transparent: true, posable: false }),
  m('Mousse-lune', '#4fae98', 0.35, 'mou'),
  m('Terreau bleu', '#47597f', 0.4, 'mou'),
  m('Roche feuilletée', '#8d7f9c', 0.9, 'pierre'),
  m('Basalte strié', '#3f4358', 1.1, 'pierre'),
  m('Sel rose', '#efa6a6', 0.7, 'cristal'),
  m('Sel poudreux', '#f6d9cd', 0.3, 'sable'),
  m('Corail braise', '#e8704f', 0.55, 'pierre'),
  m('Corail lilas', '#a884cf', 0.55, 'pierre'),
  m('Bois-ruban', '#a86f58', 0.6, 'bois'),
  m('Feuille-voile', '#edb650', 0.2, 'mou'),
  m('Verre-brume', '#bfe8e6', 0.4, 'cristal', { transparent: true }),
  m('Ambre luisant', '#f59a3c', 0.8, 'cristal', { lueur: 6 }),
  m('Éclat de lueur', '#7ff5e2', 0.5, 'cristal', { lueur: 8, posable: false }),
  m('Souffleur', '#d9f2e6', Infinity, 'pierre', { lueur: 4, posable: false }),
  m('Ruban tressé', '#c98e6a', 0.5, 'bois'),
  m('Brique ondulée', '#e58f93', 0.8, 'pierre'),
  m('Lanterne de brume', '#ffe3a1', 0.4, 'cristal', { lueur: 10 }),
  m('Vitrail lilas', '#c9a0f0', 0.4, 'cristal', { transparent: true, lueur: 2 }),
  m('Pierre de phare', '#ddd6e6', Infinity, 'pierre', { posable: false }),
  m('Cœur endormi', '#54607a', Infinity, 'cristal', { posable: false }),
  m('Cœur ravivé', '#fff0b8', Infinity, 'cristal', { lueur: 10, posable: false }),
  m('Basalte poli', '#565c78', 0.9, 'pierre'),
];

export interface Recette { sortie: number; quantite: number; cout: [number, number][] }
export const RECETTES: Recette[] = [
  { sortie: B.TRESSE, quantite: 4, cout: [[B.RUBAN, 2]] },
  { sortie: B.ONDULEE, quantite: 3, cout: [[B.SEL, 2]] },
  { sortie: B.POLI, quantite: 2, cout: [[B.BASALTE, 2]] },
  { sortie: B.VERRE, quantite: 2, cout: [[B.POUDRE, 3]] },
  { sortie: B.VITRAIL, quantite: 2, cout: [[B.VERRE, 1], [B.LILAS, 1]] },
  { sortie: B.LANTERNE, quantite: 2, cout: [[B.AMBRE, 1], [B.VERRE, 1]] },
  { sortie: B.VOILE, quantite: 2, cout: [[B.MOUSSE, 2], [B.RUBAN, 1]] },
];

export const NB = MATIERES.length;
export const OPAQUE = Uint8Array.from(MATIERES, (x) => (x.transparent ? 0 : 1));
export const LUEUR = Uint8Array.from(MATIERES, (x) => x.lueur);
