import './style.css';
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { Audio } from './audio';
import { B, MATIERES, O, OBJETS, info } from './blocks';
import { Faune } from './creatures';
import { HAUT, Joueur, LARG, OEIL } from './joueur';
import { type Coup, type Menace, Menaces } from './menaces';
import { Monde } from './monde';
import { graine } from './noise';
import { Decor, U, embrume, materiauxBlocs, pastilles, peintTextures } from './rendu';
import { Main, batit, iconesObjets, passerelle, refuge } from './outils';
import { Sac } from './sac';
import { type Mode, type Partie, efface, garde, gardeReglages, lisReglages, liste, nouvelle } from './sauvegarde';
import { BIOMES, H, type Phare } from './worldgen';

const $ = <T extends Element = HTMLElement>(s: string) => document.querySelector(s) as T;
const el = (tag: string, props: Record<string, any> = {}, ...enfants: (Node | string)[]) => {
  const e = Object.assign(document.createElement(tag), props); e.append(...enfants); return e;
};
const DUREE_JOUR = 900; // secondes
const ESSAI = new URLSearchParams(location.search).has('essai');

const toile = $<HTMLCanvasElement>('#vue'), hud = $('#hud'), ecran = $('#ecran');
const reglages = lisReglages(), audio = new Audio();
const rendu = new THREE.WebGLRenderer({ canvas: toile, antialias: false, powerPreference: 'high-performance' });
rendu.toneMapping = THREE.ACESFilmicToneMapping; rendu.toneMappingExposure = 1.08;
rendu.shadowMap.type = THREE.PCFShadowMap;
const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(72, 1, 0.08, 1200);
cam.rotation.order = 'YXZ';
const donnees = peintTextures(), icones: Record<number, string> = { ...pastilles(donnees), ...iconesObjets() }, mats = materiauxBlocs(donnees), decor = new Decor();
scene.add(decor.groupe);
const main = new Main(); cam.add(main.groupe); scene.add(cam);
const compo = new EffectComposer(rendu, new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4 }));
const halo = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.38, 0.65, 0.92);
compo.addPass(new RenderPass(scene, cam)); compo.addPass(halo); compo.addPass(new OutputPass());

function taille() {
  const w = innerWidth, h = innerHeight, r = Math.min(devicePixelRatio, reglages.nettete);
  rendu.setPixelRatio(r); rendu.setSize(w, h, false); compo.setPixelRatio(r); compo.setSize(w, h);
  cam.aspect = w / h; cam.updateProjectionMatrix();
}
function applique() {
  halo.enabled = reglages.halo;
  if (rendu.shadowMap.enabled !== reglages.ombres) {
    rendu.shadowMap.enabled = decor.soleil.castShadow = reglages.ombres;
    mats.opaque.needsUpdate = mats.clair.needsUpdate = true;
  }
  if (jeu) { jeu.monde.regle(reglages.portee); }
  U.uPortee.value = reglages.portee * 24;
  audio.regle(reglages.volume, reglages.musique); taille(); gardeReglages(reglages);
}
addEventListener('resize', taille);

// ---------------------------------------------------------------- touches
const touches = new Set<string>();
let clavier: Map<string, string> | null = null;
void (navigator as any).keyboard?.getLayoutMap?.().then((m: Map<string, string>) => (clavier = m)).catch(() => {});
const nomTouche = (code: string) => (clavier?.get(code) ?? code.replace(/^Key/, '')).toUpperCase();
const deplacements = () => ['KeyW', 'KeyA', 'KeyS', 'KeyD'].map(nomTouche).join(' ');

// ---------------------------------------------------------------- partie en cours
interface Jeu {
  partie: Partie; monde: Monde; sac: Sac; faune: Faune; menaces: Menaces; joueur: Joueur; phares: Phare[]; faisceaux: Map<number, THREE.Group>;
  lacet: number; tangage: number; demo: boolean; pret: boolean; temps: number; repit: number; invul: number;
}
let jeu: Jeu | null = null, etat: 'titre' | 'charge' | 'jeu' | 'pause' | 'sac' = 'titre';
let appui = { creuse: false, pose: false }, creuse = { k: '', p: 0 }, delaiPose = 0, ilePrec = '', dernierNom = 0;

const geoFaisceau = new THREE.CylinderGeometry(0.35, 1.1, 90, 20, 1, true).translate(0, 45, 0);
function faisceau(p: Phare) {
  const g = new THREE.Group();
  g.add(new THREE.Mesh(geoFaisceau, new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { uTemps: U.uTemps },
    vertexShader: 'varying vec2 vU; varying vec3 vN, vV; void main(){ vU = uv; vec4 p = modelViewMatrix * vec4(position,1.); vN = normalMatrix * normal; vV = -p.xyz; gl_Position = projectionMatrix * p; }',
    fragmentShader: 'varying vec2 vU; varying vec3 vN, vV; uniform float uTemps; void main(){ float r = abs(dot(normalize(vN), normalize(vV))); float o = .7 + .3 * sin(vU.y * 40. - uTemps * 3.); gl_FragColor = vec4(mix(vec3(1.,.75,.4), vec3(.5,1.,.88), vU.y) * r * r * o * pow(1. - vU.y, 1.6) * smoothstep(0., .1, vU.y) * .5, 1.); }',
  })));
  const anneau = new THREE.Mesh(new THREE.TorusGeometry(1.5, 0.05, 8, 48).rotateX(Math.PI / 2), embrume(new THREE.MeshLambertMaterial({ color: '#ffd9a0', emissive: '#ffb860', emissiveIntensity: 1.6 })));
  g.add(anneau); g.position.set(p.x + 0.5, p.y + 0.5, p.z + 0.5); scene.add(g);
  return g;
}

function ouvre(partie: Partie, demo = false) {
  ferme();
  const monde = new Monde(partie.graine, partie.modifs, mats), joueur = new Joueur(), phares = monde.gen.phares(), o = phares[0];
  scene.add(monde.groupe);
  const faune = new Faune(monde); scene.add(faune.groupe);
  const menaces = new Menaces(monde, phares, { touche: subit, vaincu, son: (q, d) => audio.un(q, Math.max(0, 1 - d / 22)) }); scene.add(menaces.groupe);
  jeu = { partie, monde, sac: new Sac(partie), faune, menaces, repit: 0, invul: 0, joueur, phares, faisceaux: new Map(), lacet: 0, tangage: 0, demo, pret: demo, temps: 0 };
  for (const p of phares) if (p.n < 0 || partie.phares.includes(p.n)) jeu.faisceaux.set(p.n, faisceau(p));
  if (partie.joueur) { Object.assign(joueur, { x: partie.joueur.x, y: partie.joueur.y, z: partie.joueur.z }); jeu.lacet = partie.joueur.lacet; jeu.tangage = partie.joueur.tangage; }
  else retourAuPhare(jeu, o);
  audio.couches = partie.phares.length; ilePrec = '';
  applique();
}
function ferme() {
  if (!jeu) return;
  for (const f of jeu.faisceaux.values()) f.removeFromParent();
  jeu.faune.detruit(); jeu.menaces.detruit(); jeu.monde.detruit(); jeu = null;
}
function retourAuPhare(j: Jeu, p: Phare) {
  Object.assign(j.joueur, { x: p.x + 0.5, y: p.y - 3, z: p.z + 10.5, vx: 0, vy: 0, vz: 0, lissage: 0 });
  j.lacet = 0; j.tangage = 0.06;
}
async function sauve() {
  if (!jeu || jeu.demo || !jeu.pret) return;
  const { partie: p, joueur: q } = jeu;
  p.joueur = { x: q.x, y: q.y, z: q.z, lacet: jeu.lacet, tangage: jeu.tangage }; p.jouee = Date.now(); jeu.monde.sale = false;
  try { await garde(p); } catch (e) { console.error(e); annonce('Sauvegarde impossible', 'L’espace de stockage du jeu ne répond pas.'); }
}

// ---------------------------------------------------------------- interface
function annonce(t: string, s = '') {
  const d = el('div', { textContent: t }); if (s) d.append(el('small', { textContent: s }));
  $('#annonces').replaceChildren(d);
}
const perle = (b: number, n: number, tag = 'div') => {
  const p = el(tag, { className: 'perle', title: b ? info(b).nom : '' });
  if (b) { p.style.backgroundImage = `url(${icones[b]})`; if (tag === 'button') p.setAttribute('aria-label', info(b).nom); if (n !== Infinity && n > (OBJETS[b] ? 1 : 0)) p.append(el('i', { textContent: String(n) })); }
  return p;
};
function majCeinture() {
  if (!jeu) return;
  const { partie: p, sac } = jeu;
  $('#ceinture').replaceChildren(...p.ceinture.map((b, i) => { const e = perle(b, b ? sac.nb(b) : 0); if (i === p.choix) e.classList.add('choisie'); return e; }));
  $('#eclats').textContent = String(p.eclats);
  $('#nom').textContent = sac.actif ? [info(sac.actif).nom, info(sac.actif).aide].filter(Boolean).join(' : ') : ''; $('#nom').style.opacity = '1'; dernierNom = performance.now();
  main.montre(sac.actif); objectif();
}
/** Le prochain pas utile, pour ne jamais laisser le joueur sans piste. */
function objectif() {
  if (!jeu) return;
  const { partie: p, sac } = jeu, reste = 5 - p.phares.length, d = sac.diapason().palier, lame = [O.LAME1, O.LAME2, O.LAME3, O.PIQUE].some((o) => sac.nb(o) > 0), e = nomTouche('KeyE');
  const guide = sac.libre || p.phares.length ? '' : d < 1 ? (sac.nb(B.RUBAN) < 3 ? 'Récolte du bois-ruban sur un tronc' : sac.nb(B.FEUILLETEE) < 3 ? 'Creuse sous le terreau pour trouver de la roche feuilletée' : `Façonne un diapason de roche dans ta besace (${e})`)
    : p.hostile && !lame ? `Façonne un éventail pour te défendre (${e})` : d < 2 ? 'Descends dans une grotte chercher du cuivre-chant' : 'Rassemble des éclats et rejoins un phare endormi';
  $('#but').textContent = guide || (reste ? `${p.phares.length} phare${p.phares.length > 1 ? 's' : ''} sur 5 ravivé${p.phares.length > 1 ? 's' : ''}` : 'Le pays est éveillé');
}
function capture() { if (!ESSAI) void (toile.requestPointerLock() as any)?.catch?.(() => {}); }
function joue() { etat = 'jeu'; ecran.replaceChildren(); hud.hidden = false; toile.focus(); majCeinture(); majFlamme(); capture(); }

async function titre() {
  etat = 'titre'; hud.hidden = true;
  if (!jeu?.demo) { ouvre(nouvelle('', 20260, 'voyage'), true); }
  let ps: Partie[] = [];
  try { ps = await liste(); } catch (e) { console.error(e); }
  const page = el('div', { className: 'titre' }, el('h1', { textContent: 'Voilebrume' }),
    el('p', { textContent: 'Un vaste pays de forêts, de crêtes et de grottes, dont les phares se sont endormis. Récolte, bâtis, défends-toi et ravive-les.' }));
  if (ps.length) page.append(el('div', { className: 'parties' }, ...ps.map((p) => {
    const suppr = el('button', { className: 'sobre', textContent: 'Supprimer' });
    suppr.onclick = async () => { if (suppr.textContent === 'Supprimer') { suppr.textContent = 'Confirmer ?'; return; } await efface(p.id); void titre(); };
    const go = el('button', { className: 'sobre' }, p.nom, el('small', { textContent: `${p.mode === 'atelier' ? 'Atelier libre' : p.hostile ? 'Voyage' : 'Voyage paisible'}, ${p.phares.length} phare${p.phares.length > 1 ? 's' : ''} sur 5, ${Math.max(1, Math.round(p.temps / 60))} min de jeu` }));
    go.onclick = () => void lance(p);
    if (p.monde !== 2) { (go as HTMLButtonElement).disabled = true; go.lastElementChild!.textContent = 'Créée avec l’ancienne version, celle des îles : elle ne s’ouvre plus ici.'; }
    return el('div', { className: 'partie' }, go, suppr);
  })));
  const n = el('button', { textContent: 'Nouveau monde' }), r = el('button', { className: 'sobre', textContent: 'Réglages' });
  n.onclick = creation; r.onclick = () => pageReglages(titre);
  page.append(el('div', { className: 'rang' }, n, r));
  if ((window as any).bureau) { const q = el('button', { className: 'sobre', textContent: 'Quitter' }); q.onclick = () => window.close(); page.lastElementChild!.append(q); }
  ecran.replaceChildren(page);
}
function creation() {
  const nom = el('input', { type: 'text', value: 'Mon pays', maxLength: 32 }) as HTMLInputElement;
  const gr = el('input', { type: 'text', placeholder: 'Au hasard', maxLength: 40 }) as HTMLInputElement;
  const bouton = (mode: Mode, hostile: boolean, t: string, d: string, c = 'sobre') => {
    const b = el('button', { className: c }, t, el('small', { textContent: d }));
    b.onclick = () => void lance(nouvelle(nom.value.trim() || 'Mon pays', gr.value.trim() ? graine(gr.value.trim()) : crypto.getRandomValues(new Uint32Array(1))[0], mode, hostile));
    return b;
  };
  const ret = el('button', { className: 'sobre', textContent: 'Retour' }); ret.onclick = () => void titre();
  ecran.replaceChildren(el('div', { className: 'fond' }, el('div', { className: 'panneau etroit' }, el('h2', { textContent: 'Nouveau monde' }),
    el('label', {}, 'Nom', nom), el('label', {}, 'Graine du monde (facultatif)', gr),
    el('div', { className: 'modes' }, bouton('voyage', true, 'Partir en voyage', 'Récolte, façonne et défends-toi. Des menaces rôdent dans les grottes et la nuit.', ''),
      bouton('voyage', false, 'Voyage paisible', 'La même aventure, sans menaces.'), bouton('atelier', false, 'Atelier libre', 'Toutes les matières et tous les objets, sans limite.')), ret)));
  nom.select();
}
async function lance(p: Partie) {
  audio.reveille(); etat = 'charge'; ouvre(p);
  const barre = el('i');
  ecran.replaceChildren(el('div', { className: 'charge' }, el('h2', { textContent: 'Le pays s’éveille' }), el('div', {}, barre)));
  const j = jeu!;
  await new Promise<void>((ok) => {
    const f = () => { if (jeu !== j) return; const a = j.monde.avancement(j.joueur.x, j.joueur.z, 2); barre.style.width = `${a * 100}%`; if (a >= 1) ok(); else setTimeout(f, 60); };
    f();
  });
  if (jeu !== j) return;
  while (j.joueur.occupe(j.monde)) j.joueur.y++;
  j.pret = true; joue();
  if (!p.temps) annonce('Voilebrume', 'Commence par récolter du bois-ruban en gardant le clic enfoncé sur un tronc.');
  void sauve();
}
function pause() {
  if (etat !== 'jeu' && etat !== 'sac') return;
  etat = 'pause'; void sauve(); document.exitPointerLock();
  const b = (t: string, f: () => void, c = 'sobre') => { const x = el('button', { textContent: t, className: c }); x.onclick = f; return x; };
  const dl = el('dl', { className: 'touches' });
  for (const [k, v] of [[deplacements(), 'se déplacer'], ['Espace', 'sauter, puis planer en restant appuyé'], ['Maj', 'courir'], ['Clic gauche', 'frapper, ou creuser en restant appuyé'], [`Clic droit ou ${nomTouche('KeyR')}`, 'poser, parer ou utiliser l’objet'], [nomTouche('KeyF'), 'raviver un phare, saluer une créature, dormir dans un nid'], [nomTouche('KeyE'), 'ouvrir la besace et façonner'], ['1 à 7, molette', 'choisir une matière'], [nomTouche('KeyH'), 'rentrer au dernier phare ravivé']])
    dl.append(el('dt', { textContent: k }), el('dd', { textContent: v }));
  ecran.replaceChildren(el('div', { className: 'fond' }, el('div', { className: 'panneau etroit' }, el('h2', { textContent: 'Pause' }), dl,
    el('div', { className: 'rang' }, b('Reprendre', joue, ''), b('Réglages', () => pageReglages(() => { etat = 'jeu'; pause(); })), b('Sauver et quitter', async () => { await sauve(); void titre(); })))));
}
function pageReglages(retour: () => void) {
  const curseur = (t: string, k: 'portee' | 'volume' | 'musique' | 'sensibilite' | 'nettete', min: number, max: number, step: number) => {
    const i = el('input', { type: 'range', min, max, step, value: reglages[k] }) as HTMLInputElement;
    i.oninput = () => { reglages[k] = +i.value; if (k !== 'portee') applique(); }; i.onchange = applique;
    return el('label', {}, t, i);
  };
  const coche = (t: string, k: 'halo' | 'ombres') => {
    const i = el('input', { type: 'checkbox', checked: reglages[k] }) as HTMLInputElement; i.onchange = () => { reglages[k] = i.checked; applique(); };
    return el('label', { className: 'case' }, i, t);
  };
  const r = el('button', { textContent: 'Retour' }); r.onclick = retour;
  ecran.replaceChildren(el('div', { className: 'fond' }, el('div', { className: 'panneau etroit' }, el('h2', { textContent: 'Réglages' }),
    curseur('Distance de vue', 'portee', 4, 13, 1), curseur('Netteté de l’image', 'nettete', 0.75, 2, 0.25), curseur('Sensibilité du regard', 'sensibilite', 0.3, 2.5, 0.1),
    curseur('Volume général', 'volume', 0, 1, 0.05), curseur('Musique', 'musique', 0, 1, 0.05), coche('Halo lumineux', 'halo'), coche('Ombres portées', 'ombres'), r)));
}
function besace() {
  if (!jeu) return;
  etat = 'sac'; document.exitPointerLock(); const { sac } = jeu;
  const mt = sac.contenu().map((b) => { const p = perle(b, sac.nb(b), 'button'); p.onclick = () => { sac.equipe(b); audio.un('ui'); majCeinture(); besace(); }; if (sac.p.ceinture.includes(b)) p.style.borderColor = 'var(--abricot)'; return p; });
  const rc = sac.recettes().map((r) => {
    const x = el('button', { className: 'recette', disabled: sac.libre || !sac.possible(r) }, perle(r.sortie, r.quantite), el('span', {}, info(r.sortie).nom, el('small', { textContent: r.cout.map(([b, n]) => `${n} ${MATIERES[b].nom.toLowerCase()}`).join(' + ') })));
    x.onclick = () => { if (sac.faconne(r)) { audio.un('facon'); majCeinture(); besace(); } };
    return x;
  });
  const f = el('button', { textContent: 'Refermer' }); f.onclick = joue;
  ecran.replaceChildren(el('div', { className: 'fond' }, el('div', { className: 'panneau' }, el('div', { className: 'deux' },
    el('section', {}, el('h2', { textContent: 'Besace' }), el('p', { textContent: mt.length ? `Clique une matière pour la placer dans la perle ${sac.p.choix + 1} de ta ceinture.` : 'Ta besace est vide. Creuse quelques blocs pour la remplir.' }), el('div', { className: 'matieres' }, ...mt)),
    el('section', {}, el('h2', { textContent: 'Façonner' }), el('div', { className: 'recettes' }, ...rc))), el('p', {}, f))));
}

// ---------------------------------------------------------------- actions
function choisis(i: number) { if (!jeu) return; jeu.partie.choix = ((i % 7) + 7) % 7; audio.un('ui'); majCeinture(); }
function phareProche(j: Jeu) { return j.phares.find((p) => Math.hypot(p.x + 0.5 - j.joueur.x, p.y - 2 - j.joueur.y, p.z + 0.5 - j.joueur.z) < 6.5); }
function interagit() {
  const j = jeu; if (!j) return;
  const c = j.faune.proche(cam.position, regard());
  if (c) {
    c.suit = 25; audio.un('creature'); j.partie.caresses++;
    if (!c.don) { c.don = true; if (c.espece === 'dodeline') { j.sac.ajoute(B.ECLAT); audio.un('eclat'); annonce('La dodeline t’offre un éclat', 'Elle va te suivre un moment.'); } else { j.sac.ajoute(B.AMBRE, 2); annonce('Le lampillon t’a adopté', 'Il éclaire ta route et te laisse deux ambres.'); } majCeinture(); }
    return;
  }
  const vis = j.monde.vise(cam.position, regard(), 5);
  if (vis?.b === B.NID) {
    if (j.menaces.proches(j.joueur, 14)) { audio.un('refus'); annonce('Impossible de dormir ici', 'Une menace rôde tout près.'); return; }
    j.partie.nid = [vis.x + 0.5, vis.y + 1, vis.z + 0.5];
    if (U.uJour.value < 0.35) { j.partie.heure = 0.04; j.partie.flamme = 100; j.menaces.vide(); voileBlanc(); annonce('Une nouvelle aube', 'Tu reviendras à ce nid si ta flamme s’éteint.'); majFlamme(); }
    else annonce('Nid choisi', 'Tu reviendras ici si ta flamme s’éteint. La nuit, tu pourras y dormir.');
    void sauve(); return;
  }
  const p = phareProche(j);
  if (!p || p.n < 0 || j.partie.phares.includes(p.n)) return;
  if (j.partie.eclats < p.cout) { audio.un('refus'); annonce(`Il manque ${p.cout - j.partie.eclats} éclat${p.cout - j.partie.eclats > 1 ? 's' : ''} de lueur`, 'On les trouve en surface, dans les grottes, ou auprès des dodelines.'); return; }
  j.partie.eclats -= p.cout; j.partie.phares.push(p.n); j.monde.pose(p.x, p.y, p.z, B.COEUR_VIF);
  j.faisceaux.set(p.n, faisceau(p)); audio.phare(); audio.couches = j.partie.phares.length; majCeinture(); void sauve();
  if (j.partie.phares.length === 5) annonce('Le pays s’éveille', 'Les cinq phares brillent. Cette nuit, regarde le ciel.');
  else annonce('Un phare se ravive', 'Une nouvelle voix rejoint la musique. Tu reviendras ici si la brume t’emporte.');
}
const voileBlanc = () => { const v = $('#voile'); v.hidden = false; v.style.animation = 'none'; void v.offsetWidth; v.style.animation = ''; };
function rentre(raison: string, detail = '') {
  const j = jeu!, n = j.partie.phares.at(-1) ?? -1, nid = j.partie.nid;
  retourAuPhare(j, j.phares.find((p) => p.n === n)!);
  if (nid) Object.assign(j.joueur, { x: nid[0], y: nid[1], z: nid[2] });
  j.menaces.vide(); j.invul = 3; appui = { creuse: false, pose: false }; voileBlanc(); audio.un('brume'); annonce(raison, detail);
}
function majFlamme() {
  if (!jeu) return; const v = Math.max(0, Math.ceil(jeu.partie.flamme)), f = $('#flamme');
  f.hidden = jeu.sac.libre; f.classList.toggle('faible', v <= 30); f.lastElementChild!.textContent = String(v);
  $('#plein').setAttribute('y', String(2 + 48 * (1 - v / 100)));
}
function perdFlamme(n: number) {
  const j = jeu!; if (j.sac.libre) return;
  j.partie.flamme -= n; j.repit = 6; audio.un('blesse'); $('#blessure').animate([{ opacity: 0.85 }, { opacity: 0 }], 550);
  if (j.partie.flamme <= 0) {
    const perdu = Math.floor(j.partie.eclats / 2); j.partie.eclats -= perdu; j.partie.flamme = 100;
    rentre('Ta flamme s’est éteinte', perdu ? `Tu te réveilles à l’abri, avec ${perdu} éclat${perdu > 1 ? 's' : ''} en moins.` : 'Tu te réveilles à l’abri, besace intacte.'); majCeinture();
  }
  majFlamme();
}
function subit(c: Coup) {
  const j = jeu; if (!j || j.invul > 0) return;
  const q = j.joueur, dx = q.x - c.x, dz = q.z - c.z, l = Math.hypot(dx, dz) || 1; j.invul = 0.5;
  const face = (Math.sin(j.lacet) * dx + Math.cos(j.lacet) * dz) / l > 0.35;
  if (pare() && face) { audio.un('pare'); if (c.auteur) { c.auteur.sonne = 1.1; c.auteur.arme = 0; } q.vx += (dx / l) * 2.5; q.vz += (dz / l) * 2.5; perdFlamme(Math.round(c.force * 0.2)); return; }
  q.vx += (dx / l) * 7; q.vz += (dz / l) * 7; if (q.auSol) q.vy = 4.5;
  perdFlamme(c.force);
}
function vaincu(m: Menace) {
  const j = jeu!; j.partie.vaincus++; audio.un('dissipe'); eclabousse(m.x - 0.5, m.y + 0.3, m.z - 0.5, m.sorte === 'crachesel' ? B.SEL : B.LILAS);
  if (Math.random() < m.f.butin[1]) { j.sac.ajoute(m.f.butin[0]); audio.un('eclat'); majCeinture(); }
}
const pare = () => appui.pose && OBJETS[jeu?.sac.actif ?? 0]?.genre === 'lame';
let dernierBiome = -99, recharge = 0, avertiPalier = 0;
/** Clic droit avec un objet en main. */
function utilise(j: Jeu, id: number) {
  const o = OBJETS[id], q = j.joueur;
  if (o.genre === 'fruit') { if (j.partie.flamme >= 100) return; j.partie.flamme = Math.min(100, j.partie.flamme + 35); j.sac.retire(id); audio.un('mange'); majCeinture(); majFlamme(); }
  if (o.genre === 'plan') {
    const d = regard(), ax = Math.abs(d.x) > Math.abs(d.z), dx = ax ? Math.sign(d.x) : 0, dz = ax ? 0 : Math.sign(d.z), x = Math.floor(q.x), y = Math.floor(q.y + 0.01), z = Math.floor(q.z);
    let plan = passerelle(x + dx, y - 1, z + dz, dx, dz);
    if (id === O.REFUGE) { const cx = x + dx * 6, cz = z + dz * 6, s = j.monde.solSous(cx, y + 4, cz); if (s === null || Math.abs(s - y) > 5) { audio.un('refus'); annonce('Il faut un sol devant toi'); return; } plan = refuge(cx, s, cz); }
    const n = batit(j.monde, plan, (a, b, c) => !(a + 1 > q.x - LARG && a < q.x + LARG && c + 1 > q.z - LARG && c < q.z + LARG && b + 1 > q.y && b < q.y + HAUT));
    if (n < plan.length * 0.4) audio.un('refus'); 
    if (n) { j.sac.retire(id); audio.un('facon'); majCeinture(); }
  }
}
function combat(j: Jeu, dt: number): boolean {
  recharge -= dt; j.invul = Math.max(0, j.invul - dt);
  const id = j.sac.actif, o = OBJETS[id], arme = o && ['lame', 'pique', 'fronde', 'diapason'].includes(o.genre) ? o : null;
  if (!appui.creuse || pare()) return false;
  if (arme?.genre === 'fronde') {
    if (recharge <= 0) {
      if (j.sac.nb(B.AMBRE) < 1) { audio.un('refus'); annonce('Il te faut de l’ambre', 'La fronde consomme un ambre par tir.'); recharge = 1.5; return true; }
      j.sac.retire(B.AMBRE); recharge = arme.cadence; main.frappe(0.35); audio.un('elan'); const d = regard();
      j.menaces.lance(cam.position.clone().addScaledVector(d, 0.6), d.multiplyScalar(27).add(new THREE.Vector3(0, 1.2, 0)), arme.force, true); majCeinture();
    }
    return true;
  }
  const d = regard(), m = j.menaces.vise(cam.position, d, arme?.portee ?? 2.8), v = m && j.monde.vise(cam.position, d, 6);
  const cache = m && v && v.t < Math.hypot(m.x - cam.position.x, m.z - cam.position.z) - 0.8;
  const pourArme = arme && arme.genre !== 'diapason';
  if (m && !cache) {
    if (recharge <= 0) { recharge = arme?.cadence ?? 0.5; main.frappe(recharge * 0.8); audio.un('coup'); j.menaces.frappe(m, arme?.force ?? 3, d.x, d.z, arme?.genre === 'pique' ? 9 : 5); eclabousse(m.x - 0.5, m.y + m.f.haut * 0.4, m.z - 0.5, B.LILAS); }
    return true;
  }
  if (pourArme) { if (recharge <= 0) { recharge = arme.cadence; main.frappe(recharge * 0.8); audio.un('elan'); } return j.menaces.proches(j.joueur, 7); }
  return false;
}
const regard = () => new THREE.Vector3(0, 0, -1).applyEuler(cam.rotation);
const SONS_PAS = { t: 0 };

function agit(dt: number, j: Jeu) {
  const bagarre = combat(j, dt);
  const v = j.monde.vise(cam.position, regard(), 6);
  U.uCible.value.set(v ? v.x + 0.5 : 0, v ? v.y + 0.5 : -99, v ? v.z + 0.5 : 0, 0);
  let prog = 0;
  if (appui.creuse && v && !bagarre) {
    const k = `${v.x},${v.y},${v.z}`, m = MATIERES[v.b];
    if (creuse.k !== k) creuse = { k, p: 0 };
    if (m.durete < Infinity) {
      const dia = j.sac.diapason();
      if (dia.palier < m.palier && !j.sac.libre) {
        if (U.uTemps.value > avertiPalier) { avertiPalier = U.uTemps.value + 4; audio.un('refus'); annonce('Trop dur pour ton outil', `Il faut un ${m.palier === 1 ? 'diapason de roche' : 'diapason de cuivre'} pour l’extraire.`); }
      } else creuse.p += dt / (j.sac.libre ? Math.min(0.12, m.durete) : (m.durete * (m.son === 'pierre' && !dia.palier ? 1.6 : 1)) / dia.vitesse); prog = Math.min(1, creuse.p);
      if (creuse.p >= 1) {
        j.monde.creuse(v.x, v.y, v.z); audio.matiere(m.son, 'casse'); eclabousse(v.x, v.y, v.z, v.b);
        j.sac.ajoute(v.b); if (v.b === B.VOILE && Math.random() < 0.22) { j.sac.ajoute(O.FRUIT); audio.un('mange'); }
        if (v.b === B.ECLAT) audio.un('eclat'); creuse = { k: '', p: 0 }; majCeinture();
      }
    }
  } else creuse = { k: '', p: 0 };
  U.uCible.value.w = prog;
  const an = $('#anneau'); an.style.strokeDasharray = `${prog * 100} 100`; an.style.opacity = prog ? '1' : '0';
  main.garde += ((pare() ? 1 : 0) - main.garde) * Math.min(1, dt * 14); main.actualise(U.uTemps.value, dt, j.joueur.marche, prog > 0);
  audio.actualise(Math.min(1, Math.hypot(j.joueur.vx, j.joueur.vy, j.joueur.vz) / 26) * (j.joueur.auSol ? 0.25 : 1), prog);
  delaiPose -= dt;
  if (!appui.pose) delaiPose = 0;
  else if (OBJETS[j.sac.actif]) { if (delaiPose <= 0) utilise(j, j.sac.actif); delaiPose = 0.6; }
  else if (v && delaiPose <= 0 && j.sac.actif) {
    const [x, y, z] = [v.x + v.n[0], v.y + v.n[1], v.z + v.n[2]], q = j.joueur, b = j.sac.actif;
    const gene = x + 1 > q.x - LARG && x < q.x + LARG && z + 1 > q.z - LARG && z < q.z + LARG && y + 1 > q.y && y < q.y + HAUT;
    if (!gene && [0, B.EAU].includes(j.monde.bloc(x, y, z)) && j.sac.nb(b) > 0 && j.monde.pose(x, y, z, b)) { j.sac.retire(b); audio.matiere(MATIERES[b].son, 'pose'); majCeinture(); }
    delaiPose = 0.2;
  }
}

// Poussière lumineuse libérée quand un bloc se dissout.
const NBP = 240, pPos = new Float32Array(NBP * 3).fill(-999), pVit = new Float32Array(NBP * 3), pCol = new Float32Array(NBP * 3), pVie = new Float32Array(NBP);
const pGeo = new THREE.BufferGeometry(); let pSuiv = 0;
pGeo.setAttribute('position', new THREE.BufferAttribute(pPos, 3)); pGeo.setAttribute('color', new THREE.BufferAttribute(pCol, 3)); pGeo.setAttribute('vie', new THREE.BufferAttribute(pVie, 1));
const pMesh = new THREE.Points(pGeo, new THREE.ShaderMaterial({
  transparent: true, depthWrite: false,
  vertexShader: 'attribute vec3 color; attribute float vie; varying vec3 vC; varying float vV; void main(){ vC = color; vV = vie; vec4 p = modelViewMatrix * vec4(position, 1.); gl_PointSize = vie * 95. / max(.3, -p.z); gl_Position = projectionMatrix * p; }',
  fragmentShader: 'varying vec3 vC; varying float vV; void main(){ float d = length(gl_PointCoord - .5); if (d > .5) discard; gl_FragColor = vec4(vC * (1.25 - d), vV); }',
}));
pMesh.frustumCulled = false; scene.add(pMesh);
function eclabousse(x: number, y: number, z: number, b: number) {
  const c = new THREE.Color(MATIERES[b].couleur);
  for (let i = 0; i < 20; i++) {
    const k = pSuiv++ % NBP; pVie[k] = 0.6 + Math.random() * 0.4;
    [x, y, z].forEach((v, e) => { pPos[k * 3 + e] = v + Math.random(); pVit[k * 3 + e] = (Math.random() - 0.5) * 2.4 + (e === 1 ? 1.4 : 0); });
    c.toArray(pCol, k * 3);
  }
}
function poussiere(dt: number) {
  for (let k = 0; k < NBP; k++) if (pVie[k] > 0) {
    pVie[k] = Math.max(0, pVie[k] - dt * 1.1);
    for (let e = 0; e < 3; e++) { pVit[k * 3 + e] *= 1 - dt * 1.8; pPos[k * 3 + e] += pVit[k * 3 + e] * dt; }
    if (!pVie[k]) pPos[k * 3 + 1] = -999;
  }
  for (const a of Object.values(pGeo.attributes)) (a as THREE.BufferAttribute).needsUpdate = true;
}

const reperes = new Map<string, HTMLElement>();
function boussole(j: Jeu) {
  const vus = new Set<string>();
  const marque = (k: string, x: number, z: number, classe: string, texte: string) => {
    const a = Math.atan2(-(x - j.joueur.x), -(z - j.joueur.z)), e = Math.atan2(Math.sin(j.lacet - a), Math.cos(j.lacet - a));
    if (Math.abs(e) > 1.15) return;
    let s = reperes.get(k); if (!s) { s = el('span'); reperes.set(k, s); $('#cap').append(s); }
    vus.add(k); s.className = classe; s.style.left = `${50 + (e / 1.15) * 50}%`; s.style.marginTop = `${(e * e) * 8}px`;
    const h = classe === 'vent' ? texte : `<b></b>${texte}`; if (s.dataset.h !== h) { s.innerHTML = h; s.dataset.h = h; }
  };
  for (const p of j.phares) if (p.n >= 0) marque(`p${p.n}`, p.x, p.z, j.partie.phares.includes(p.n) ? 'vif' : '', j.partie.phares.includes(p.n) ? '' : `${Math.round(Math.hypot(p.x - j.joueur.x, p.z - j.joueur.z))} m`);
  let v: { x: number; z: number } | null = null, d = 60;
  for (const i of j.monde.gen.ilesAutour(j.joueur.x, j.joueur.z)) { const s = j.monde.gen.souffleur(i), l = Math.hypot(s.x - j.joueur.x, s.z - j.joueur.z); if (l < d) { d = l; v = s; } }
  if (v) marque('vent', v.x + 0.5, v.z + 0.5, 'vent', 'souffleur');
  for (const [k, s] of reperes) if (!vus.has(k)) { s.remove(); reperes.delete(k); }
}

// ---------------------------------------------------------------- boucle
let avant = performance.now(), fps = 60, image = 0;
function boucle(t: number) {
  requestAnimationFrame(boucle);
  const reel = Math.max(0.0001, (t - avant) / 1000), dt = Math.min(0.05, reel); avant = t; fps += (1 / reel - fps) * 0.05; image++;
  const j = jeu; if (!j) return;
  const actif = etat === 'jeu';
  U.uTemps.value += dt;
  if (j.demo) {
    const p = j.phares[0], a = U.uTemps.value * 0.035 + 0.6;
    const X = p.x + Math.cos(a) * 46, Z = p.z + Math.sin(a) * 46, sol = Math.max(...[0, 0.2, 0.4].map((k) => j.monde.gen.haut(Math.floor(X + (p.x - X) * k), Math.floor(Z + (p.z - Z) * k))));
    cam.position.set(X, cam.position.y + (Math.min(H + 12, Math.max(p.y + 16, sol + 14)) - cam.position.y) * Math.min(1, dt * 1.5), Z); cam.lookAt(p.x, p.y - 2, p.z);
    main.groupe.visible = false; j.partie.heure = 0.045; j.faune.actualise(U.uTemps.value, dt, { x: p.x, y: p.y, z: p.z });
  } else {
    const q = j.joueur, p = j.partie;
    if (actif && j.pret) {
      p.temps += dt; p.heure = (p.heure + dt / DUREE_JOUR) % 1;
      const k = (c: string) => (touches.has(c) ? 1 : 0);
      if (j.monde.charge(q.x, q.z))
        q.avance(dt, { avant: k('KeyW') + k('ArrowUp') - k('KeyS') - k('ArrowDown'), cote: k('KeyD') + k('ArrowRight') - k('KeyA') - k('ArrowLeft'), saut: touches.has('Space'), voile: touches.has('Space'), course: touches.has('ShiftLeft') || touches.has('ShiftRight') }, j.lacet, j.monde);
      if (q.evenement === 'souffle') audio.un('souffleur');
      if (q.evenement === 'saute') audio.un('saut');
      if (q.evenement === 'atterrit') audio.un('atterrit');
      if (q.auSol && q.marche - SONS_PAS.t > 2.1) { SONS_PAS.t = q.marche; const b = j.monde.bloc(Math.floor(q.x), Math.floor(q.y - 0.5), Math.floor(q.z)); if (b) audio.matiere(MATIERES[b].son, 'pas'); }
      if (q.y < -4) { rentre('La brume te rejette', 'La chute a entamé ta flamme.'); if (!j.sac.libre) { p.flamme = Math.max(10, p.flamme - 20); j.repit = 4; majFlamme(); } }
      j.menaces.actualise(U.uTemps.value, dt, q, U.uJour.value < 0.3, p.hostile);
      if (p.flamme < 100 && (j.repit -= dt) <= 0) { const a = Math.ceil(p.flamme); p.flamme = Math.min(100, p.flamme + dt * 3); if (Math.ceil(p.flamme) !== a) majFlamme(); }
      j.faune.actualise(U.uTemps.value, dt, q);
      main.groupe.visible = true;
      if ((j.temps += dt) > 20) { j.temps = 0; void sauve(); }
    }
    cam.position.set(q.x, q.y + OEIL + q.lissage + (q.auSol ? Math.sin(q.marche * 3) * 0.035 : 0), q.z);
    const roulis = q.plane ? THREE.MathUtils.clamp((q.vx * Math.cos(j.lacet) - q.vz * Math.sin(j.lacet)) * -0.02, -0.15, 0.15) : 0;
    cam.rotation.set(j.tangage, j.lacet, cam.rotation.z + (roulis - cam.rotation.z) * Math.min(1, dt * 5));
    const champ = 72 + (q.plane ? 9 : 0); if (Math.abs(cam.fov - champ) > 0.05) { cam.fov += (champ - cam.fov) * Math.min(1, dt * 4); cam.updateProjectionMatrix(); }
    if (actif && j.pret) {
      agit(dt, j);
      if (image % 3 === 0) {
        boussole(j);
        const c = j.faune.proche(cam.position, regard()), ph = phareProche(j), f = nomTouche('KeyF');
        const nv = j.monde.vise(cam.position, regard(), 5)?.b === B.NID; $('#invite').textContent = nv ? `${f} : ${U.uJour.value < 0.35 ? 'dormir jusqu’à l’aube' : 'choisir ce nid comme refuge'}` : c ? `${f} : saluer le ${c.nom.toLowerCase()}`.replace('le dodeline', 'la dodeline') : ph && ph.n >= 0 && !p.phares.includes(ph.n) ? `${f} : raviver le phare (${p.eclats} éclat${p.eclats > 1 ? 's' : ''} sur ${ph.cout})` : '';
        const s = j.monde.gen.sol(Math.floor(q.x), Math.floor(q.z)), k = String(s.biome);
        if (q.auSol && k !== ilePrec && U.uTemps.value > dernierBiome + 20) { if (ilePrec) annonce(BIOMES[s.biome]); ilePrec = k; dernierBiome = U.uTemps.value; }
        if (performance.now() - dernierNom > 1800) $('#nom').style.opacity = '0';
        const mz = $('#mesures'); if (!mz.hidden) mz.textContent = `${fps.toFixed(0)} images/s\n${rendu.info.render.triangles} triangles\n${q.x.toFixed(1)} ${q.y.toFixed(1)} ${q.z.toFixed(1)}\ngraine ${p.graine}`;
      }
    }
  }
  poussiere(dt);
  for (const f of j.faisceaux.values()) { f.children[1].rotation.set(Math.sin(U.uTemps.value) * 0.3, U.uTemps.value, 0); }
  $('#onde').hidden = j.demo || !j.monde.eau(cam.position.x, cam.position.y, cam.position.z);
  j.monde.actualise(j.demo ? j.phares[0].x : j.joueur.x, j.demo ? j.phares[0].z : j.joueur.z);
  decor.actualise(j.partie.heure, cam.position, j.partie.phares.length / 5); audio.nuit = 1 - U.uJour.value;
  rendu.info.autoReset = false; rendu.info.reset();
  if (etat !== 'charge') compo.render();
}

// ---------------------------------------------------------------- entrées
document.addEventListener('pointerlockchange', () => { if (!document.pointerLockElement && etat === 'jeu' && !ESSAI) pause(); });
toile.tabIndex = -1;
toile.addEventListener('mousedown', (e) => {
  if (etat !== 'jeu') return;
  if (!document.pointerLockElement && !ESSAI) { capture(); return; }
  if (e.button === 0 && !e.ctrlKey) appui.creuse = true;
  if (e.button === 2 || (e.button === 0 && e.ctrlKey)) appui.pose = true;
  if (e.button === 1 && jeu) { const v = jeu.monde.vise(cam.position, regard(), 6); if (v && v.b && MATIERES[v.b].posable && jeu.sac.nb(v.b) > 0) { jeu.sac.equipe(v.b); majCeinture(); } e.preventDefault(); }
});
addEventListener('mouseup', () => { appui = { creuse: false, pose: false }; });
addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('mousemove', (e) => {
  if (etat !== 'jeu' || !jeu || (!document.pointerLockElement && !ESSAI)) return;
  const s = 0.0021 * reglages.sensibilite;
  jeu.lacet -= e.movementX * s; jeu.tangage = THREE.MathUtils.clamp(jeu.tangage - e.movementY * s, -1.55, 1.55);
});
let molette = 0;
addEventListener('wheel', (e) => { if (etat !== 'jeu' || !jeu) return; molette += e.deltaY; if (Math.abs(molette) > 40) { choisis(jeu.partie.choix + Math.sign(molette)); molette = 0; } }, { passive: true });
addEventListener('keydown', (e) => {
  if ((e.target as HTMLElement).tagName === 'INPUT' || e.metaKey) return;
  if (etat === 'jeu') {
    if (['Space', 'Tab'].includes(e.code) || e.code.startsWith('Arrow')) e.preventDefault();
    if (e.repeat) return;
    touches.add(e.code);
    if (/^Digit[1-7]$/.test(e.code)) choisis(+e.code[5] - 1);
    if (e.code === 'KeyR') appui.pose = true;
    if (e.code === 'KeyF') interagit();
    if (e.code === 'KeyE' || e.code === 'Tab') { touches.clear(); appui = { creuse: false, pose: false }; besace(); }
    if (e.code === 'KeyH') rentre('Retour au phare');
    if (e.code === 'F3') $('#mesures').hidden = !$('#mesures').hidden;
    if (e.code === 'Escape' && (ESSAI || !document.pointerLockElement)) pause();
  } else if (etat === 'sac' && !e.repeat && ['KeyE', 'Tab', 'Escape'].includes(e.code)) { e.preventDefault(); joue(); }
  else if (etat === 'pause' && e.code === 'Escape' && !e.repeat) joue();
});
addEventListener('keyup', (e) => { touches.delete(e.code); if (e.code === 'KeyR') appui.pose = false; });
addEventListener('blur', () => { touches.clear(); appui = { creuse: false, pose: false }; if (etat === 'jeu' && !ESSAI) pause(); });
document.addEventListener('visibilitychange', () => { if (document.hidden) void sauve(); });
addEventListener('pagehide', () => void sauve());

if (ESSAI) Object.assign(window, { essai: { jeu: () => jeu, etat: () => etat, cam, reglages, applique, sauve, rendu, lance, nouvelle, B, O, U, majCeinture, appui: () => appui, fps: () => fps } });
applique(); void titre(); requestAnimationFrame(boucle);
