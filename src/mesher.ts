import { LUEUR, OPAQUE } from './blocks';
import { H, T } from './worldgen';

/** Marge copiée autour de la parcelle : égale à la portée maximale de la lumière. */
export const M = 10;
export const W = T + 2 * M;
const A = W * W, VOL = A * H;

// Axes tangents de chaque face, avec T × B = N.
const DX = 1, DZ = W, DY = A;
export const FACES: { n: number; t: number; b: number; N: number[]; T: number[]; B: number[] }[] = [
  { n: DX, t: DY, b: DZ, N: [1, 0, 0], T: [0, 1, 0], B: [0, 0, 1] },
  { n: -DX, t: DZ, b: DY, N: [-1, 0, 0], T: [0, 0, 1], B: [0, 1, 0] },
  { n: DY, t: DZ, b: DX, N: [0, 1, 0], T: [0, 0, 1], B: [1, 0, 0] },
  { n: -DY, t: DX, b: DZ, N: [0, -1, 0], T: [1, 0, 0], B: [0, 0, 1] },
  { n: DZ, t: DX, b: DY, N: [0, 0, 1], T: [1, 0, 0], B: [0, 1, 0] },
  { n: -DZ, t: DY, b: DX, N: [0, 0, -1], T: [0, 1, 0], B: [1, 0, 0] },
];

export interface Maillage { opaque: Uint8Array; profond: Uint8Array; clair: Uint8Array; yMin: number; yMax: number }

const ciel = new Uint8Array(VOL), halo = new Uint8Array(VOL);

function propage(v: Uint8Array, b: Uint8Array, files: number[][]) {
  for (let L = 10; L > 1; L--) {
    const f = files[L];
    for (let k = 0; k < f.length; k++) {
      const i = f[k];
      if (v[i] !== L) continue;
      const x = i % W, z = ((i / W) | 0) % W, y = (i / A) | 0;
      const va = (j: number) => { if (!OPAQUE[b[j]] && v[j] < L - 1) { v[j] = L - 1; files[L - 1].push(j); } };
      if (x > 0) va(i - DX); if (x < W - 1) va(i + DX);
      if (z > 0) va(i - DZ); if (z < W - 1) va(i + DZ);
      if (y > 0) va(i - DY); if (y < H - 1) va(i + DY);
    }
  }
}

export function eclaire(b: Uint8Array) {
  ciel.fill(0); halo.fill(0);
  const fc: number[][] = Array.from({ length: 11 }, () => []), fh: number[][] = Array.from({ length: 11 }, () => []);
  for (let c = 0; c < A; c++) {
    for (let i = c + (H - 1) * A; i >= 0 && !OPAQUE[b[i]]; i -= A) ciel[i] = 10;
    // La mer de brume éclaire doucement le dessous des surplombs, si le fond est ouvert.
    for (let i = c; i < VOL && !OPAQUE[b[i]] && ciel[i] < 6; i += A) { ciel[i] = 6; fc[6].push(i); }
  }
  for (let i = 0; i < VOL; i++) {
    if (ciel[i] === 10) {
      const x = i % W, z = ((i / W) | 0) % W;
      if ((x > 0 && ciel[i - DX] < 9) || (x < W - 1 && ciel[i + DX] < 9) || (z > 0 && ciel[i - DZ] < 9) || (z < W - 1 && ciel[i + DZ] < 9)) fc[10].push(i);
    }
    const e = LUEUR[b[i]];
    if (e) { halo[i] = e; fh[e].push(i); }
  }
  propage(ciel, b, fc); propage(halo, b, fh);
  return { ciel, halo };
}

let tampon = new Uint8Array(1 << 20);
export function maille(b: Uint8Array): Maillage {
  eclaire(b);
  let yMin = H, yMax = 0;
  // `profond` : faces sans aucune lumière du ciel, inutiles à dessiner de loin.
  const passe = (transp: boolean, sombre = false) => {
    let o = 0;
    for (let y = 1; y < H - 1; y++) for (let z = 0; z < T; z++) for (let x = 0; x < T; x++) {
      const i = x + M + (z + M) * W + y * A, m = b[i];
      if (!m || !!OPAQUE[m] === transp) continue;
      for (let f = 0; f < 6; f++) {
        const F = FACES[f], j = i + F.n, vo = b[j];
        if (OPAQUE[vo] || (transp && vo === m) || (!transp && (ciel[j] === 0) !== sombre)) continue;
        if (y < yMin) yMin = y; if (y > yMax) yMax = y;
        const lib = (k: number) => (OPAQUE[b[k]] ? 0 : 1);
        const masque = lib(i - F.t) | (lib(i + F.t) << 1) | (lib(i - F.b) << 2) | (lib(i + F.b) << 3);
        const ao = [0, 0, 0, 0], lc = [0, 0, 0, 0], lh = [0, 0, 0, 0];
        for (let c = 0; c < 4; c++) {
          const st = c === 1 || c === 2 ? F.t : -F.t, sb = c >= 2 ? F.b : -F.b;
          const p = OPAQUE[b[j + st]], q = OPAQUE[b[j + sb]], r = p && q ? 1 : OPAQUE[b[j + st + sb]];
          ao[c] = 3 - p - q - r;
          let n = 1, s = ciel[j], g = halo[j];
          if (!p) { n++; s += ciel[j + st]; g += halo[j + st]; }
          if (!q) { n++; s += ciel[j + sb]; g += halo[j + sb]; }
          if (!r) { n++; s += ciel[j + st + sb]; g += halo[j + st + sb]; }
          lc[c] = (s / n) * 25; lh[c] = (g / n) * 25;
        }
        if (o + 32 > tampon.length) { const n = new Uint8Array(tampon.length * 2); n.set(tampon); tampon = n; }
        const d = ao[0] + ao[2] < ao[1] + ao[3] ? 1 : 0;
        for (let k = 0; k < 4; k++) {
          const c = (k + d) & 3, u = c === 1 || c === 2 ? 1 : 0, v = c >= 2 ? 1 : 0;
          for (let e = 0; e < 3; e++) tampon[o + e] = [x, y, z][e] + (F.N[e] > 0 ? 1 : 0) + F.T[e] * u + F.B[e] * v;
          tampon[o + 3] = u | (v << 1) | (ao[c] << 2);
          tampon[o + 4] = m; tampon[o + 5] = lc[c]; tampon[o + 6] = lh[c]; tampon[o + 7] = f | (masque << 3);
          o += 8;
        }
      }
    }
    return tampon.slice(0, o);
  };
  const opaque = passe(false), profond = passe(false, true), clair = passe(true);
  return { opaque, profond, clair, yMin, yMax: yMax + 1 };
}
