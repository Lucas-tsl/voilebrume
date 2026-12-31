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
  /** Palier de diapason requis pour l'extraire. */
  palier: number;
  /** Peut être posée par le joueur. */
  posable: boolean;
}

const m = (nom: string, couleur: string, durete: number, son: Son, o: Partial<Matiere> = {}): Matiere =>
  ({ nom, couleur, durete, son, lueur: 0, palier: 0, transparent: false, posable: true, ...o });

export const B = {
  VIDE: 0, MOUSSE: 1, TERREAU: 2, FEUILLETEE: 3, BASALTE: 4, SEL: 5, POUDRE: 6, CORAIL: 7, LILAS: 8,
  RUBAN: 9, VOILE: 10, VERRE: 11, AMBRE: 12, ECLAT: 13, SOUFFLEUR: 14, TRESSE: 15, ONDULEE: 16,
  LANTERNE: 17, VITRAIL: 18, SOCLE: 19, COEUR: 20, COEUR_VIF: 21, POLI: 22, CUIVRE: 23, ETOILITE: 24, RIDEAU: 25, NID: 26, ROUSSE: 27, EAU: 28, NEIGE: 29,
} as const;

export const MATIERES: Matiere[] = [
  m('Vide', '#000000', Infinity, 'mou', { transparent: true, posable: false }),
  m('Mousse', '#87965a', 0.35, 'mou'),
  m('Terreau', '#76553c', 0.4, 'mou'),
  m('Roche feuilletée', '#908c84', 0.9, 'pierre'),
  m('Basalte strié', '#4c4b4e', 1.1, 'pierre'),
  m('Argile rose', '#cf9a80', 0.6, 'pierre'),
  m('Sable', '#dcc796', 0.3, 'sable'),
  m('Argile rouge', '#b2603e', 0.55, 'pierre'),
  m('Bruyère', '#94789c', 0.35, 'mou'),
  m('Bois-ruban', '#7d5a41', 0.6, 'bois'),
  m('Feuille-voile', '#687f50', 0.2, 'mou'),
  m('Verre-brume', '#bfe8e6', 0.4, 'cristal', { transparent: true }),
  m('Ambre luisant', '#f59a3c', 0.8, 'cristal', { lueur: 6 }),
  m('Éclat de lueur', '#7ff5e2', 0.5, 'cristal', { lueur: 8, posable: false }),
  m('Souffleur', '#d9f2e6', Infinity, 'pierre', { lueur: 4, posable: false }),
  m('Ruban tressé', '#b98a5c', 0.5, 'bois'),
  m('Brique ondulée', '#bd6a50', 0.8, 'pierre'),
  m('Lanterne de brume', '#ffe3a1', 0.4, 'cristal', { lueur: 10 }),
  m('Vitrail lilas', '#c9a0f0', 0.4, 'cristal', { transparent: true, lueur: 2 }),
  m('Pierre de phare', '#d9d3c4', Infinity, 'pierre', { posable: false }),
  m('Cœur endormi', '#54607a', Infinity, 'cristal', { posable: false }),
  m('Cœur ravivé', '#fff0b8', Infinity, 'cristal', { lueur: 10, posable: false }),
  m('Basalte poli', '#565c78', 0.9, 'pierre'),
  m('Cuivre-chant', '#4f9d8f', 1.6, 'pierre', { palier: 1 }),
  m('Étoilite', '#8a7bff', 2.4, 'cristal', { palier: 2, lueur: 3 }),
  m('Rideau de brume', '#d8f0f4', 0.3, 'mou', { transparent: true }),
  m('Nid de mousse', '#e9c46a', 0.4, 'mou'),
  m('Feuille rousse', '#b5804f', 0.2, 'mou'),
  m('Eau', '#3f7f96', Infinity, 'mou', { transparent: true, posable: false }),
  m('Neige', '#e4ebef', 0.25, 'sable'),
];

/** Objets tenus en main. Leurs identifiants commencent à 100 pour ne jamais croiser une matière. */
export type Genre = 'diapason' | 'lame' | 'pique' | 'fronde' | 'fruit' | 'plan';
export interface Objet { nom: string; aide: string; genre: Genre; palier: number; force: number; portee: number; cadence: number; vitesse: number; couleur: string }
const ob = (nom: string, genre: Genre, couleur: string, aide: string, o: Partial<Objet> = {}): Objet =>
  ({ nom, genre, couleur, aide, palier: 0, force: 3, portee: 3, cadence: 0.5, vitesse: 1, ...o });
export const O = { DIA1: 100, DIA2: 101, DIA3: 102, LAME1: 103, LAME2: 104, LAME3: 105, PIQUE: 106, FRONDE: 107, FRUIT: 108, REFUGE: 109, PASSERELLE: 110 } as const;
export const OBJETS: Record<number, Objet> = {
  [O.DIA1]: ob('Diapason de roche', 'diapason', '#a99bb8', 'Creuse deux fois plus vite, extrait le cuivre-chant', { palier: 1, vitesse: 2, force: 4 }),
  [O.DIA2]: ob('Diapason de cuivre', 'diapason', '#5fc2ae', 'Creuse trois fois plus vite, extrait l’étoilite', { palier: 2, vitesse: 3.2, force: 5 }),
  [O.DIA3]: ob('Diapason d’étoilite', 'diapason', '#9d8fff', 'Creuse cinq fois plus vite', { palier: 3, vitesse: 5, force: 6 }),
  [O.LAME1]: ob('Éventail de roche', 'lame', '#a99bb8', 'Lame rapide. Clic droit : parer', { force: 7, portee: 3.4, cadence: 0.42 }),
  [O.LAME2]: ob('Éventail de cuivre', 'lame', '#5fc2ae', 'Lame rapide. Clic droit : parer', { force: 11, portee: 3.4, cadence: 0.4 }),
  [O.LAME3]: ob('Éventail d’étoilite', 'lame', '#9d8fff', 'Lame rapide. Clic droit : parer', { force: 17, portee: 3.6, cadence: 0.36 }),
  [O.PIQUE]: ob('Pique-lune', 'pique', '#5fc2ae', 'Lente, mais touche de loin et repousse', { force: 14, portee: 5.4, cadence: 0.85 }),
  [O.FRONDE]: ob('Fronde à ambre', 'fronde', '#f59a3c', 'Tire à distance, consomme un ambre par tir', { force: 10, portee: 40, cadence: 0.6 }),
  [O.FRUIT]: ob('Fruit-voile', 'fruit', '#f08a5c', 'Clic droit : rend 35 de flamme'),
  [O.REFUGE]: ob('Plan de refuge', 'plan', '#c98e6a', 'Clic droit : bâtit un abri rond et éclairé'),
  [O.PASSERELLE]: ob('Plan de passerelle', 'plan', '#c98e6a', 'Clic droit : déroule un pont de 14 blocs'),
};
export const info = (id: number): { nom: string; aide: string } => OBJETS[id] ?? { nom: MATIERES[id].nom, aide: '' };

export interface Recette { sortie: number; quantite: number; cout: [number, number][] }
export const RECETTES: Recette[] = [
  { sortie: O.DIA1, quantite: 1, cout: [[B.RUBAN, 3], [B.FEUILLETEE, 3]] },
  { sortie: O.LAME1, quantite: 1, cout: [[B.RUBAN, 2], [B.FEUILLETEE, 5]] },
  { sortie: B.LANTERNE, quantite: 2, cout: [[B.AMBRE, 1], [B.VOILE, 2]] },
  { sortie: B.NID, quantite: 1, cout: [[B.MOUSSE, 6], [B.VOILE, 4]] },
  { sortie: B.RIDEAU, quantite: 2, cout: [[B.VOILE, 3]] },
  { sortie: O.REFUGE, quantite: 1, cout: [[B.TRESSE, 24], [B.LANTERNE, 1]] },
  { sortie: O.PASSERELLE, quantite: 1, cout: [[B.TRESSE, 14]] },
  { sortie: O.DIA2, quantite: 1, cout: [[B.CUIVRE, 5], [B.TRESSE, 4]] },
  { sortie: O.LAME2, quantite: 1, cout: [[B.CUIVRE, 7], [B.RUBAN, 2]] },
  { sortie: O.PIQUE, quantite: 1, cout: [[B.CUIVRE, 4], [B.TRESSE, 6]] },
  { sortie: O.FRONDE, quantite: 1, cout: [[B.RUBAN, 4], [B.VOILE, 6], [B.AMBRE, 2]] },
  { sortie: O.DIA3, quantite: 1, cout: [[B.ETOILITE, 4], [B.CUIVRE, 4]] },
  { sortie: O.LAME3, quantite: 1, cout: [[B.ETOILITE, 6], [B.CUIVRE, 3]] },
  { sortie: B.TRESSE, quantite: 4, cout: [[B.RUBAN, 2]] },
  { sortie: B.ONDULEE, quantite: 3, cout: [[B.SEL, 2]] },
  { sortie: B.POLI, quantite: 2, cout: [[B.BASALTE, 2]] },
  { sortie: B.VERRE, quantite: 2, cout: [[B.POUDRE, 3]] },
  { sortie: B.VITRAIL, quantite: 2, cout: [[B.VERRE, 1], [B.LILAS, 1]] },
  { sortie: B.VOILE, quantite: 2, cout: [[B.MOUSSE, 2], [B.RUBAN, 1]] },
];

export const NB = MATIERES.length;
export const OPAQUE = Uint8Array.from(MATIERES, (x) => (x.transparent ? 0 : 1));
/** Ce qui arrête le joueur : le rideau de brume le laisse passer, pas les monstres. */
export const BLOQUE = Uint8Array.from(MATIERES, (_, i) => (i === B.VIDE || i === B.RIDEAU || i === B.EAU ? 0 : 1));
export const LUEUR = Uint8Array.from(MATIERES, (x) => x.lueur);
