import * as THREE from 'three';
import { MATIERES, NB } from './blocks';
import { hash } from './noise';
import { FACES } from './mesher';

/** Bruit périodique : les textures se raccordent sur `per` cases. */
function bp(seed: number, x: number, y: number, per: number): number {
  const xi = Math.floor(x), yi = Math.floor(y), u = x - xi, v = y - yi;
  const h = (a: number, b: number) => hash(seed, ((a % per) + per) % per, ((b % per) + per) % per);
  const su = u * u * (3 - 2 * u), sv = v * v * (3 - 2 * v);
  const a = h(xi, yi) + (h(xi + 1, yi) - h(xi, yi)) * su, b = h(xi, yi + 1) + (h(xi + 1, yi + 1) - h(xi, yi + 1)) * su;
  return a + (b - a) * sv;
}
const TX = 128;
type Motif = (x: number, y: number, n: (f: number, s?: number) => number) => [number, number]; // [clarté, émission]
const vagues = (v: number) => 0.5 + 0.5 * Math.sin(v * Math.PI * 2);
const defaut: Motif = (_x, _y, n) => [n(8) * 0.3 + n(24, 2) * 0.15 - 0.2, 0];
/** Motifs peints par calcul, sur une dalle de 4 × 4 blocs. x et y vont de 0 à 1. */
const MOTIFS: Record<number, Motif> = {
  1: (_x, _y, n) => [(n(16) > 0.6 ? 0.12 : 0) + n(5) * 0.3 + n(32, 3) * 0.2 - 0.28, n(20, 5) > 0.88 ? 0.35 : 0],
  2: (_x, _y, n) => [n(7) * 0.3 + (n(22, 4) > 0.72 ? 0.18 : 0) - 0.2, 0],
  3: (_x, y, n) => [vagues(y * 8 + n(4) * 1.6) * 0.13 + n(24, 2) * 0.2 + n(7, 5) * 0.14 - 0.24, 0],
  4: (x, _y, n) => [vagues(x * 12 + n(4) * 0.7) ** 3 * 0.3 + n(16, 2) * 0.12 - 0.14, 0],
  5: (x, y, n) => [Math.abs(vagues((x + y) * 5 + n(5) * 1.2) - 0.5) * 0.4 + n(24, 2) * 0.08 - 0.16, 0],
  6: (x, y, n) => [vagues(y * 9 + x * 2 + n(3) * 1.5) * 0.11 + n(40, 2) * 0.09 - 0.1, 0],
  7: (_x, _y, n) => [(Math.abs(n(9) - 0.5) < 0.07 ? 0.3 : 0) + n(5, 2) * 0.24 - 0.16, 0],
  8: (_x, _y, n) => [(n(26) > 0.62 ? 0.24 : 0) + n(6, 2) * 0.3 + n(40, 4) * 0.16 - 0.32, 0],
  9: (x, y, n) => [vagues(x * 12 + Math.sin(y * Math.PI * 4) * 0.15 + n(3) * 0.5) * 0.16 + n(20, 3) * 0.2 - 0.18, 0],
  10: (_x, _y, n) => [(n(14) > 0.56 ? 0.16 : 0) + (n(22, 5) < 0.36 ? -0.2 : 0) + n(5, 3) * 0.26 + n(34, 2) * 0.16 - 0.24, 0.03],
  11: (_x, _y, n) => [n(4) * 0.2 - 0.05, 0.1],
  12: (_x, _y, n) => [n(6) * 0.4 - 0.2, 0.25 + n(6) * 0.75],
  13: (x, y, n) => [vagues((x + y * 2) * 8) * 0.25, 0.65 + n(8) * 0.35],
  14: (x, y) => { const d = Math.hypot((x * 4) % 1 - 0.5, (y * 4) % 1 - 0.5); const v = vagues(d * 4); return [v * 0.2 - 0.1, v * 0.7]; },
  15: (x, y) => { const a = vagues(x * 16), b = vagues(y * 16), c = (Math.floor(x * 16) + Math.floor(y * 16)) % 2; return [(c ? a : b) * 0.28 - 0.14, 0]; },
  16: (x, y, n) => { const l = vagues(y * 12 + Math.sin(x * Math.PI * 8) * 0.3); return [(l < 0.12 ? -0.3 : l * 0.12) + n(16) * 0.08 - 0.06, 0]; },
  17: (x, y) => { const d = Math.hypot((x * 4) % 1 - 0.5, (y * 4) % 1 - 0.5); return [0, d < 0.38 ? 1 - d : 0.12]; },
  18: (x, y) => { const v = Math.abs(((x + y) * 8) % 1 - 0.5) + Math.abs(((x - y + 2) * 8) % 1 - 0.5); return [v * 0.35 - 0.2, 0.25]; },
  19: (x, y, n) => [vagues((x * 4 + Math.sin(y * 12.566) * 0.2)) * 0.1 + n(20) * 0.08 - 0.1, 0],
  20: (_x, _y, n) => [n(8) * 0.3 - 0.1, n(8) > 0.7 ? 0.25 : 0],
  21: (_x, _y, n) => [0.05, 0.8 + n(8) * 0.2],
  23: (x, y, n) => { const v = vagues(Math.hypot(n(4), n(4, 7)) * 7 + x * 2 + y); return [(v > 0.7 ? 0.45 : -0.15) + n(16) * 0.1, v > 0.7 ? 0.28 : 0]; },
  24: (x, y, n) => { const a = Math.atan2((y * 4) % 1 - 0.5, (x * 4) % 1 - 0.5), d = Math.hypot((x * 4) % 1 - 0.5, (y * 4) % 1 - 0.5), e = d < 0.2 + 0.17 * Math.cos(a * 6) ? 1 : 0; return [e * 0.45 - 0.3 + n(12) * 0.1, e * 0.45]; },
  25: (x, _y, n) => [vagues(x * 12 + n(3)) * 0.12 - 0.04, 0.3],
  26: (x, y) => { const d = Math.hypot((x * 4) % 1 - 0.5, (y * 4) % 1 - 0.5), a = Math.atan2((y * 4) % 1 - 0.5, (x * 4) % 1 - 0.5); return [vagues(d * 7 + a / 6.283) * 0.4 - 0.25, 0]; },
  27: (_x, _y, n) => [(n(14) > 0.56 ? 0.16 : 0) + (n(22, 5) < 0.36 ? -0.2 : 0) + n(5, 3) * 0.26 + n(34, 2) * 0.16 - 0.24, 0.02],
  28: (_x, y, n) => [vagues(n(4) * 3 + y * 2) * 0.16 - 0.08, 0.05],
  29: (_x, _y, n) => [n(8) * 0.06 + n(32, 2) * 0.05 - 0.06, 0],
  22: (x, y, n) => { const d = Math.max(Math.abs((x * 4) % 1 - 0.5), Math.abs((y * 4) % 1 - 0.5)); return [(d > 0.36 && d < 0.4 ? 0.2 : 0) + n(12) * 0.07 - 0.04, 0]; },
};

export function peintTextures(): Uint8Array<ArrayBuffer> {
  const data = new Uint8Array(TX * TX * 4 * NB), c = new THREE.Color(), hsl = { h: 0, s: 0, l: 0 };
  for (let m = 1; m < NB; m++) {
    const f = MOTIFS[m] ?? defaut;
    for (let j = 0; j < TX; j++) for (let i = 0; i < TX; i++) {
      const x = i / TX, y = j / TX;
      const [l, e] = f(x, y, (fr, s = 1) => bp(m * 97 + s, x * fr, y * fr, fr));
      c.set(MATIERES[m].couleur).getHSL(hsl, THREE.SRGBColorSpace);
      c.setHSL((hsl.h - l * 0.06 + 1) % 1, hsl.s, Math.min(0.97, Math.max(0.03, hsl.l * (1 + l * 1.1))), THREE.SRGBColorSpace);
      const o = (m * TX * TX + j * TX + i) * 4, hex = c.getHex(THREE.SRGBColorSpace);
      data[o] = hex >> 16; data[o + 1] = (hex >> 8) & 255; data[o + 2] = hex & 255; data[o + 3] = Math.min(1, e) * 255;
    }
  }
  return data;
}

/** Petites pastilles rondes pour l'interface, tirées des mêmes textures. */
export function pastilles(data: Uint8Array): string[] {
  const cv = document.createElement('canvas'); cv.width = cv.height = 96;
  const g = cv.getContext('2d')!;
  return MATIERES.map((_, m) => {
    if (!m) return '';
    const im = g.createImageData(96, 96);
    for (let y = 0; y < 96; y++) for (let x = 0; x < 96; x++) {
      const nx = (x - 47.5) / 46, ny = (y - 47.5) / 46, r2 = nx * nx + ny * ny, o = (y * 96 + x) * 4;
      if (r2 > 1) continue;
      const nz = Math.sqrt(1 - r2), s = (m * TX * TX + ((y * 0.8) | 0) * TX + ((x * 0.8) | 0)) * 4, e = data[s + 3] / 255;
      const l = Math.max(e, 0.45 + 0.65 * Math.max(0, -nx * 0.45 - ny * 0.6 + nz * 0.65));
      for (let k = 0; k < 3; k++) im.data[o + k] = Math.min(255, data[s + k] * l + 255 * Math.max(0, nz * 0.5 - ny * 0.7 - nx * 0.5 - 0.85) * 0.9);
      im.data[o + 3] = Math.min(1, (1 - Math.sqrt(r2)) * 40) * 255 * (MATIERES[m].transparent ? 0.75 : 1);
    }
    g.putImageData(im, 0, 0);
    return cv.toDataURL();
  });
}

/** Valeurs partagées par tous les nuanceurs. */
export const U = {
  uTemps: { value: 0 }, uHaze: { value: new THREE.Color() }, uHazeSol: { value: new THREE.Color() },
  uSoleil: { value: new THREE.Vector3(0, 1, 0) }, uPortee: { value: 180 }, uJour: { value: 1 },
  uBrumeY: { value: -40 }, uCible: { value: new THREE.Vector4(0, -99, 0, 0) },
};

const BRUME_GLSL = /* glsl */ `
uniform vec3 uHaze, uHazeSol, uSoleil; uniform float uPortee, uBrumeY;
vec3 voileDeBrume(vec3 c, vec3 p){
  vec3 v = p - cameraPosition; float d = length(v);
  float f = 1. - exp(-pow(d / uPortee * 1.4, 3.2));
  float bas = (1. - smoothstep(uBrumeY, uBrumeY + 16., p.y)) * smoothstep(4., 60., d) * .75;
  vec3 h = mix(uHaze, uHazeSol, pow(max(dot(v / d, uSoleil), 0.), 5.) * .7);
  return mix(c, h, max(f, bas));
}`;

/** Ajoute la brume du monde à un matériau standard (créatures, etc.). */
export function embrume<T extends THREE.Material>(mat: T): T {
  mat.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, U);
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vMonde;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvMonde = (modelMatrix * vec4(transformed, 1.)).xyz;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>\nvarying vec3 vMonde;${BRUME_GLSL}`)
      .replace('#include <opaque_fragment>', '#include <opaque_fragment>\ngl_FragColor.rgb = voileDeBrume(gl_FragColor.rgb, vMonde);');
  };
  return mat;
}

export function materiauxBlocs(data: Uint8Array<ArrayBuffer>) {
  const tex = new THREE.DataArrayTexture(data, TX, TX, NB);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.magFilter = THREE.LinearFilter; tex.minFilter = THREE.LinearMipmapLinearFilter;
  tex.generateMipmaps = true; tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4; tex.needsUpdate = true;
  const v3 = (a: number[]) => `vec3(${a.map((x) => x.toFixed(1)).join(',')})`;
  const tab = (n: string, k: 'N' | 'T' | 'B') => `const vec3 ${n}[6] = vec3[6](${FACES.map((f) => v3(f[k])).join(',')});`;
  const fabrique = (clair: boolean) => {
    const mat = new THREE.MeshLambertMaterial({ transparent: clair, opacity: clair ? 0.5 : 1, depthWrite: !clair });
    mat.customProgramCacheKey = () => `blocs${clair}`;
    mat.onBeforeCompile = (s) => {
      Object.assign(s.uniforms, U, { uTex: { value: tex } });
      s.vertexShader = s.vertexShader
        .replace('#include <common>', `#include <common>
attribute float aCoin; attribute vec4 aInfo; ${tab('FN', 'N')}
varying vec3 vMonde; varying vec2 vUvB; varying vec3 vLum; flat varying int vFace; flat varying int vMasque; flat varying float vCouche;`)
        .replace('#include <beginnormal_vertex>', `
int bits = int(aInfo.w + .5), coin = int(aCoin + .5);
vFace = bits & 7; vMasque = bits >> 3; vCouche = aInfo.x;
vUvB = vec2(float(coin & 1), float((coin >> 1) & 1));
vLum = vec3(aInfo.y / 250., aInfo.z / 250., float(coin >> 2) / 3.);
vec3 objectNormal = FN[vFace];`)
        .replace('#include <project_vertex>', '#include <project_vertex>\nvMonde = (modelMatrix * vec4(transformed, 1.)).xyz;');
      s.fragmentShader = s.fragmentShader
        .replace('#include <common>', `#include <common>
precision highp sampler2DArray;
uniform sampler2DArray uTex; uniform float uJour, uTemps; uniform vec4 uCible;
varying vec3 vMonde; varying vec2 vUvB; varying vec3 vLum; flat varying int vFace; flat varying int vMasque; flat varying float vCouche;
${tab('FT', 'T')} ${tab('FB', 'B')} ${tab('FNf', 'N')} ${BRUME_GLSL}`)
        .replace('#include <map_fragment>', `
vec2 uvm = vFace < 2 ? vMonde.zy : vFace < 4 ? vMonde.xz : vMonde.xy;
vec4 tx = texture(uTex, vec3(uvm * .25, vCouche));
diffuseColor.rgb *= tx.rgb;
// Arêtes libres adoucies : chaque bloc exposé paraît poli par le vent.
vec4 bord = vec4((vMasque & 1) != 0 ? vUvB.x : 1., (vMasque & 2) != 0 ? 1. - vUvB.x : 1., (vMasque & 4) != 0 ? vUvB.y : 1., (vMasque & 8) != 0 ? 1. - vUvB.y : 1.);
vec4 kb = 1. - smoothstep(0., .2, bord);
if (vCouche > 27.5 && vCouche < 28.5) kb = vec4(0.);
vec3 incl = FT[vFace] * (kb.y - kb.x) + FB[vFace] * (kb.w - kb.z);
float arete = max(max(kb.x, kb.y), max(kb.z, kb.w));
diffuseColor.rgb *= 1. + arete * .16;`)
        .replace('#include <normal_fragment_maps>', `
normal = normalize((viewMatrix * vec4(normalize(FNf[vFace] + incl * .85), 0.)).xyz);`)
        .replace('#include <lights_fragment_end>', `#include <lights_fragment_end>
float ombre = mix(.42, 1., vLum.z), cielL = vLum.x * vLum.x;
reflectedLight.directDiffuse *= smoothstep(.55, .92, vLum.x);
reflectedLight.indirectDiffuse *= ombre * mix(.05, 1., cielL);
float dc = length(vMonde - cameraPosition);
reflectedLight.indirectDiffuse += diffuseColor.rgb * ombre * (vec3(1., .72, .42) * pow(vLum.y, 1.6) * 1.25 + vec3(.75, .9, 1.) * .16 * (1. - smoothstep(1., 10., dc)) * (1. - cielL * uJour));
totalEmissiveRadiance += tx.rgb * tx.a * mix(1.25, .7, uJour * cielL);
vec3 dcib = abs(vMonde - FNf[vFace] * .01 - uCible.xyz);
if (max(dcib.x, max(dcib.y, dcib.z)) < .5) {
  float on = .5 + .5 * sin(length(vUvB - .5) * 22. - uTemps * 14.);
  totalEmissiveRadiance += vec3(.45, 1., .9) * (arete * .22 + .04 + uCible.w * (.25 + on * .6));
}`)
        .replace('#include <opaque_fragment>', `#include <opaque_fragment>
${clair ? `float eau = step(27.5, vCouche) * step(vCouche, 28.5);
gl_FragColor.a = mix(clamp(opacity * .75 + arete * .45, 0., .95), .74, eau);
if (eau > .5) {
  vec2 q = vMonde.xz; float w = sin(q.x * 1.3 + uTemps * 1.2 + sin(q.y * .9 + uTemps * .7)) * sin(q.y * 1.1 - uTemps * .9 + sin(q.x * .6));
  gl_FragColor.rgb += vec3(.55, .7, .75) * smoothstep(.72, 1., w) * .16 * (uJour + .15) * vLum.x;
  gl_FragColor.rgb = mix(gl_FragColor.rgb, uHaze, .28 * pow(1. - abs(normalize(vMonde - cameraPosition).y), 3.));
}` : ''}
gl_FragColor.rgb = voileDeBrume(gl_FragColor.rgb, vMonde);`);
    };
    return mat;
  };
  return { opaque: fabrique(false), clair: fabrique(true) };
}

/** Ciel, mer de brume, lucioles. */
export class Decor {
  readonly groupe = new THREE.Group();
  readonly soleil = new THREE.DirectionalLight(0xffffff, 2);
  readonly ambiance = new THREE.HemisphereLight(0xffffff, 0xffffff, 1);
  private uc = { uZenith: { value: new THREE.Color() }, uNuit: { value: 0 }, uAurore: { value: 0 }, uLune: { value: new THREE.Vector3() } };
  private ciel: THREE.Mesh; private mer: THREE.Mesh; private poussieres: THREE.Points;

  constructor() {
    const commun = { ...U, ...this.uc };
    this.ciel = new THREE.Mesh(new THREE.SphereGeometry(1, 48, 32), new THREE.ShaderMaterial({
      uniforms: commun, side: THREE.BackSide, depthWrite: false, depthTest: false,
      vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * mat4(mat3(modelViewMatrix)) * vec4(position, 1.); gl_Position = p.xyww; }',
      fragmentShader: /* glsl */ `
varying vec3 vD; uniform vec3 uZenith, uHaze, uHazeSol, uSoleil, uLune; uniform float uNuit, uAurore, uTemps;
float h3(vec3 p){ p = fract(p * .3183099 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.-2.*f);
 return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z); }
void main(){
  vec3 d = normalize(vD); float s = max(dot(d, uSoleil), 0.), y = max(d.y, 0.);
  vec3 bas = mix(uHaze, uHazeSol, pow(s, 5.) * .7);
  vec3 c = mix(bas, uZenith, pow(smoothstep(-.02, .85, d.y), .62));
  // Voiles d'altitude, longs rubans étirés par le vent.
  vec2 q = d.xz / (y + .18); float r = n3(vec3(q.x * 1.1 + uTemps * .01, q.y * 5., 2.)) * .6 + n3(vec3(q.x * 3., q.y * 13. + uTemps * .02, 5.)) * .4;
  c = mix(c, mix(uHaze, uHazeSol, .4) * 1.12, smoothstep(.52, .85, r) * .5 * smoothstep(.02, .2, d.y));
  c += uHazeSol * (smoothstep(.9988, .9993, s) * 5. + pow(s, 220.) * .8) * smoothstep(-.12, .02, uSoleil.y);
  float l = dot(d, uLune);
  float anneau = smoothstep(.9935, .9940, l) * (1. - smoothstep(.9952, .9957, l));
  c += vec3(.75, .9, .95) * (smoothstep(.9975, .9979, l) * .9 + anneau * .4 + pow(max(l, 0.), 60.) * .08) * uNuit;
  vec3 g = floor(d * 170.); float e = h3(g);
  c += step(.9972, e) * uNuit * smoothstep(.05, .3, d.y) * (.5 + .5 * sin(uTemps * 2. + e * 9000.)) * vec3(.9, .95, 1.);
  float a = n3(vec3(q * .8, uTemps * .05)), b = smoothstep(.16, 0., abs(a - .5)) * smoothstep(.08, .35, d.y) * (1. - smoothstep(.6, .95, d.y));
  c += mix(vec3(.2, 1., .75), vec3(.85, .4, 1.), n3(vec3(q, 3.))) * b * uAurore * (.12 + .7 * uNuit);
  gl_FragColor = vec4(c, 1.);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}` }));
    this.ciel.renderOrder = -10; this.ciel.frustumCulled = false;

    const g = new THREE.CircleGeometry(900, 96); g.rotateX(-Math.PI / 2);
    this.mer = new THREE.Mesh(g, new THREE.ShaderMaterial({
      uniforms: { ...commun, uSol: { value: this.ambiance.color } },
      vertexShader: 'varying vec3 vMonde; void main(){ vec4 w = modelMatrix * vec4(position, 1.); vMonde = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }',
      fragmentShader: /* glsl */ `
varying vec3 vMonde; uniform float uTemps, uJour; ${BRUME_GLSL}
float h2(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 x){ vec2 i = floor(x), f = fract(x); f = f*f*(3.-2.*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+1.),f.x),f.y); }
float fb(vec2 p){ return n2(p)*.5 + n2(p*2.1+3.)*.27 + n2(p*4.3+7.)*.15 + n2(p*9.+1.)*.08; }
void main(){
  vec2 p = vMonde.xz * .022; float t = uTemps * .03;
  float w = fb(p + vec2(t, t * .4)); float c = fb(p * 1.4 + vec2(w * 2.2 - t, w * 1.6));
  vec3 col = mix(uHaze * .62, mix(uHaze, uHazeSol, .35) * 1.12, smoothstep(.25, .72, c));
  float d = length(vMonde - cameraPosition);
  gl_FragColor = vec4(mix(voileDeBrume(col, vMonde), uHaze, smoothstep(uPortee * .8, uPortee * 3., d)), 1.);
  #include <tonemapping_fragment>
  #include <colorspace_fragment>
}` }));
    this.mer.frustumCulled = false;

    const n = 260, pos = new Float32Array(n * 3);
    for (let i = 0; i < n * 3; i++) pos[i] = Math.random();
    const pg = new THREE.BufferGeometry(); pg.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    this.poussieres = new THREE.Points(pg, new THREE.ShaderMaterial({
      uniforms: commun, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
      vertexShader: `uniform float uTemps; varying float vA; void main(){
  vec3 b = vec3(44., 26., 44.), p = position * b + vec3(sin(uTemps*.3+position.y*20.), uTemps*.35, cos(uTemps*.25+position.x*20.));
  p = mod(p - cameraPosition, b) - b*.5 + cameraPosition; vec4 v = viewMatrix * vec4(p, 1.);
  vA = (.4+.6*sin(uTemps*1.5+position.z*50.)) * smoothstep(22., 12., -v.z); gl_PointSize = clamp(46. / -v.z, 1., 9.); gl_Position = projectionMatrix * v; }`,
      fragmentShader: `varying float vA; uniform vec3 uHazeSol; uniform float uNuit; void main(){ float d = length(gl_PointCoord - .5);
  gl_FragColor = vec4(mix(uHazeSol, vec3(.5,1.,.85), uNuit), smoothstep(.5, .0, d) * max(vA, 0.) * mix(.35, .8, uNuit)); }`,
    }));
    this.poussieres.frustumCulled = false;

    const o = this.soleil.shadow; this.soleil.castShadow = true;
    o.mapSize.set(2048, 2048); o.camera.left = o.camera.bottom = -58; o.camera.right = o.camera.top = 58;
    o.camera.near = 1; o.camera.far = 260; o.bias = -0.0006; o.normalBias = 0.06;
    this.groupe.add(this.ciel, this.mer, this.poussieres, this.soleil, this.soleil.target, this.ambiance);
  }

  /** heure : 0 = aube, 0.25 = midi, 0.5 = crépuscule, 0.75 = minuit. */
  actualise(heure: number, cam: THREE.Vector3, aurore: number) {
    const a = heure * Math.PI * 2, e = Math.sin(a);
    const s = U.uSoleil.value.set(Math.cos(a) * 0.86, e, 0.42).normalize();
    const jour = THREE.MathUtils.smoothstep(e, -0.12, 0.35), rase = Math.exp(-((e / 0.24) ** 2));
    const c = (n: string, j: string, r: string, out: THREE.Color) => out.set(n).lerp(TMP.set(j), jour).lerp(TMP.set(r), rase * 0.8);
    c('#0b1230', '#3d7fc0', '#5a5f9c', this.uc.uZenith.value);
    c('#1f2c55', '#bcd6e6', '#eda27c', U.uHaze.value);
    c('#33507a', '#fff0cf', '#ffc070', U.uHazeSol.value);
    U.uJour.value = jour; this.uc.uNuit.value = 1 - jour; this.uc.uAurore.value = aurore;
    this.uc.uLune.value.set(-s.x, -s.y + 0.25, -s.z).normalize();
    c('#7fa4e0', '#fff1dc', '#ffb27a', this.soleil.color);
    const deNuit = e < -0.06;
    this.soleil.intensity = deNuit ? 0.55 * THREE.MathUtils.smoothstep(-e, 0.06, 0.3) : 2.5 * THREE.MathUtils.smoothstep(e, -0.06, 0.25);
    c('#38508c', '#b9dbe0', '#c39ac4', this.ambiance.color);
    c('#28345e', '#dcb9a4', '#b87a80', this.ambiance.groundColor);
    this.ambiance.intensity = 0.95 + jour * 0.75;
    const dir = deNuit ? this.uc.uLune.value : s, pas = 116 / 2048;
    const t = this.soleil.target.position.set(Math.round(cam.x / pas) * pas, Math.round(cam.y / pas) * pas, Math.round(cam.z / pas) * pas);
    this.soleil.position.copy(t).addScaledVector(dir, 130);
    // Sous terre, ce grand disque passerait devant le sol des grottes : on le masque.
    this.mer.visible = cam.y > 30; this.mer.position.set(cam.x, -20, cam.z);
  }
}
const TMP = new THREE.Color();
