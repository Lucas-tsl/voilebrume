/** Bruits déterministes, écrits pour le jeu : aucune dépendance. */
export function hash(seed: number, x: number, y: number, z = 0): number {
  let h = Math.imul(seed ^ 0x9e3779b9, 0x85ebca6b) ^ Math.imul(x | 0, 0x27d4eb2f);
  h = Math.imul(h ^ (h >>> 15), 0x2c1b3c6d) ^ Math.imul(y | 0, 0x165667b1);
  h = Math.imul(h ^ (h >>> 13), 0x297a2d39) ^ Math.imul(z | 0, 0x1b873593);
  h = Math.imul(h ^ (h >>> 16), 0x7feb352d);
  return ((h ^ (h >>> 14)) >>> 0) / 4294967296;
}
const lisse = (t: number) => t * t * t * (t * (t * 6 - 15) + 10);
const mix = (a: number, b: number, t: number) => a + (b - a) * t;

/** Bruit de valeur 2D dans [-1, 1]. */
export function bruit2(seed: number, x: number, y: number): number {
  const xi = Math.floor(x), yi = Math.floor(y), u = lisse(x - xi), v = lisse(y - yi);
  return mix(
    mix(hash(seed, xi, yi), hash(seed, xi + 1, yi), u),
    mix(hash(seed, xi, yi + 1), hash(seed, xi + 1, yi + 1), u), v) * 2 - 1;
}
/** Bruit de valeur 3D dans [-1, 1]. */
export function bruit3(seed: number, x: number, y: number, z: number): number {
  const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
  const u = lisse(x - xi), v = lisse(y - yi), w = lisse(z - zi);
  const f = (k: number) => mix(
    mix(hash(seed, xi, yi, k), hash(seed, xi + 1, yi, k), u),
    mix(hash(seed, xi, yi + 1, k), hash(seed, xi + 1, yi + 1, k), u), v);
  return mix(f(zi), f(zi + 1), w) * 2 - 1;
}
export function fbm2(seed: number, x: number, y: number, n: number): number {
  let s = 0, a = 1, t = 0;
  for (let i = 0; i < n; i++) { s += a * bruit2(seed + i * 131, x, y); t += a; a *= 0.5; x *= 2.03; y *= 2.03; }
  return s / t;
}
/** Transforme un texte de graine en entier. */
export function graine(s: string): number {
  let h = 2166136261;
  for (const c of s) h = Math.imul(h ^ c.codePointAt(0)!, 16777619);
  return h >>> 0;
}
