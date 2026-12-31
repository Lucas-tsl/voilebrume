import type { Modifs } from './monde';

export type Mode = 'voyage' | 'atelier';
export interface Partie {
  id: string; nom: string; graine: number; mode: Mode; creee: number; jouee: number; temps: number;
  joueur: { x: number; y: number; z: number; lacet: number; tangage: number } | null;
  heure: number; sac: Record<number, number>; ceinture: number[]; choix: number; eclats: number;
  phares: number[]; modifs: Modifs; caresses: number;
  /** Version du générateur : une partie des îles ne se relit pas dans le nouveau relief. */
  monde: number;
  flamme: number; hostile: boolean; nid: [number, number, number] | null; vaincus: number;
}
export const nouvelle = (nom: string, graine: number, mode: Mode, hostile = false): Partie => ({
  id: crypto.randomUUID(), nom, graine, mode, creee: Date.now(), jouee: Date.now(), temps: 0, joueur: null, heure: 0.07,
  sac: {}, ceinture: mode === 'atelier' ? [102, 1, 15, 16, 22, 11, 17] : [0, 0, 0, 0, 0, 0, 0], choix: 0, eclats: 0, phares: [], modifs: {}, caresses: 0, monde: 2, flamme: 100, hostile, nid: null, vaincus: 0,
});

const base = new Promise<IDBDatabase>((ok, ko) => {
  const r = indexedDB.open('voilebrume', 1);
  r.onupgradeneeded = () => r.result.createObjectStore('parties', { keyPath: 'id' });
  r.onsuccess = () => ok(r.result); r.onerror = () => ko(r.error);
});
async function op<R>(mode: IDBTransactionMode, f: (s: IDBObjectStore) => IDBRequest<R>): Promise<R> {
  const tx = (await base).transaction('parties', mode), r = f(tx.objectStore('parties'));
  return new Promise((ok, ko) => { tx.oncomplete = () => ok(r.result); tx.onerror = tx.onabort = () => ko(tx.error); });
}
export const liste = async () => (await op<Partie[]>('readonly', (s) => s.getAll())).map((p) => ({ ...nouvelle(p.nom, p.graine, p.mode), ...p, monde: p.monde ?? 1 })).sort((a, b) => b.jouee - a.jouee);
export const garde = (p: Partie) => op('readwrite', (s) => s.put(p));
export const efface = (id: string) => op('readwrite', (s) => s.delete(id));

export interface Reglages { portee: number; volume: number; musique: number; sensibilite: number; halo: boolean; ombres: boolean; nettete: number }
const DEF: Reglages = { portee: 7, volume: 0.8, musique: 0.6, sensibilite: 1, halo: true, ombres: true, nettete: 1.5 };
export function lisReglages(): Reglages {
  try { return { ...DEF, ...JSON.parse(localStorage.getItem('reglages') ?? '{}') }; } catch { return { ...DEF }; }
}
export const gardeReglages = (r: Reglages) => localStorage.setItem('reglages', JSON.stringify(r));
