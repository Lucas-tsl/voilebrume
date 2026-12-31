import { describe, expect, it } from 'vitest';
import { Joueur } from '../src/joueur';

const rien = { avant: 0, cote: 0, saut: false, course: false, voile: false };
const sol = { solide: (_x: number, y: number) => y < 10 };
const simule = (j: Joueur, c: typeof rien, m: any, s: number) => { for (let t = 0; t < s; t += 1 / 60) j.avance(1 / 60, c, 0, m); };
const place = (x: number, y: number, z: number) => Object.assign(new Joueur(), { x, y, z });

describe('joueur', () => {
  it('se pose sur le sol', () => {
    const j = place(0.5, 15, 0.5); simule(j, rien, sol, 2);
    expect(j.y).toBe(10); expect(j.auSol).toBe(true);
  });
  it('enjambe un bloc mais pas deux', () => {
    const marche = (h: number) => ({ solide: (_x: number, y: number, z: number) => y < 10 || (z < -3 && y < 10 + h) });
    const a = place(0.5, 10, 0.5); simule(a, { ...rien, avant: 1 }, marche(1), 2);
    expect(a.y).toBe(11); expect(a.z).toBeLessThan(-4);
    const b = place(0.5, 10, 0.5); simule(b, { ...rien, avant: 1 }, marche(2), 2);
    expect(b.y).toBe(10); expect(b.z).toBeGreaterThan(-3);
  });
  it('plane bien plus loin qu’il ne tombe', () => {
    const vide = { solide: () => false }, j = place(0, 100, 0);
    simule(j, { ...rien, avant: 1, voile: true }, vide, 10);
    expect(100 - j.y).toBeLessThan(26); expect(-j.z).toBeGreaterThan(90);
  });
  it('est projeté par un souffleur', () => {
    const m = { ...sol, estSouffleur: (_x: number, y: number) => Math.floor(y) === 9 }, j = place(0.5, 10, 0.5);
    let max = 0; for (let i = 0; i < 90; i++) { j.avance(1 / 60, rien, 0, m); max = Math.max(max, j.y); }
    expect(max).toBeGreaterThan(27);
  });
});
