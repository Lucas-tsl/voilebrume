import type { Son } from './blocks';

/** Tout le son est synthétisé : aucun fichier audio, aucune licence à suivre. */
export class Audio {
  private c: AudioContext | null = null;
  private maitre!: GainNode; private effets!: GainNode; private musique!: GainNode; private echo!: ConvolverNode;
  private vent!: { g: GainNode; f: BiquadFilterNode }; private reso!: { g: GainNode; o: OscillatorNode };
  private bruit!: AudioBuffer; private suivant = 0; private pas = 0; private vMus = 0.6; private vol = 0.8;
  couches = 0; nuit = 0;

  reveille() {
    if (this.c) { void this.c.resume(); return; }
    const c = (this.c = new AudioContext());
    const g = (v: number, d: AudioNode) => { const n = c.createGain(); n.gain.value = v; n.connect(d); return n; };
    const comp = c.createDynamicsCompressor(); comp.connect(c.destination);
    this.maitre = g(this.vol, comp); this.effets = g(0.8, this.maitre); this.musique = g(this.vMus, this.maitre);
    this.bruit = c.createBuffer(1, c.sampleRate * 2, c.sampleRate);
    const d = this.bruit.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const ir = c.createBuffer(2, c.sampleRate * 3.2, c.sampleRate);
    for (let k = 0; k < 2; k++) { const e = ir.getChannelData(k); for (let i = 0; i < e.length; i++) e[i] = (Math.random() * 2 - 1) * (1 - i / e.length) ** 3; }
    this.echo = c.createConvolver(); this.echo.buffer = ir; this.echo.connect(g(0.5, this.musique));
    const src = c.createBufferSource(); src.buffer = this.bruit; src.loop = true;
    const f = c.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 300; f.Q.value = 0.7;
    this.vent = { g: g(0, this.effets), f }; src.connect(f).connect(this.vent.g); src.start();
    const o = c.createOscillator(); o.type = 'triangle'; o.frequency.value = 140;
    this.reso = { g: g(0, this.effets), o }; o.connect(this.reso.g); o.start();
    this.suivant = c.currentTime + 1;
  }
  regle(v: number, m: number) {
    this.vol = v; this.vMus = m;
    if (this.c) { this.maitre.gain.value = v; this.musique.gain.value = m; }
  }
  private note(f: number, t: number, d: number, v: number, type: OscillatorType, sortie: AudioNode[], att = 0.01, vers = f) {
    const c = this.c!, o = c.createOscillator(), g = c.createGain();
    o.type = type; o.frequency.setValueAtTime(f, t); if (vers !== f) o.frequency.exponentialRampToValueAtTime(vers, t + d);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + att); g.gain.exponentialRampToValueAtTime(0.0001, t + d);
    o.connect(g); for (const s of sortie) g.connect(s); o.start(t); o.stop(t + d + 0.05);
  }
  private souffle(t: number, d: number, v: number, f: number, q = 1, vers = f) {
    const c = this.c!, s = c.createBufferSource(), b = c.createBiquadFilter(), g = c.createGain();
    s.buffer = this.bruit; b.type = 'bandpass'; b.Q.value = q; b.frequency.setValueAtTime(f, t); b.frequency.exponentialRampToValueAtTime(vers, t + d);
    g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(0.0001, t + d);
    s.connect(b).connect(g).connect(this.effets); s.start(t, Math.random()); s.stop(t + d + 0.05);
  }
  matiere(s: Son, quoi: 'pas' | 'casse' | 'pose') {
    if (!this.c) return;
    const t = this.c.currentTime, v = quoi === 'pas' ? 0.13 : 0.4, d = quoi === 'casse' ? 0.28 : 0.12, r = 0.9 + Math.random() * 0.2, e = [this.effets];
    if (s === 'mou') this.souffle(t, d, v, 420 * r, 1.2, 200);
    if (s === 'sable') this.souffle(t, d * 1.3, v * 0.8, 2600 * r, 0.8, 1100);
    if (s === 'pierre') { this.souffle(t, d, v, 900 * r, 2, 400); this.note(170 * r, t, d, v * 0.6, 'sine', e, 0.003, 80); }
    if (s === 'bois') { this.note(310 * r, t, d, v * 0.7, 'triangle', e, 0.003, 190); this.souffle(t, d * 0.5, v * 0.5, 700, 3); }
    if (s === 'cristal') for (const k of [1, 1.51, 2.27]) this.note(880 * k * r, t, d * 3, (v * 0.22) / k, 'sine', e, 0.003);
  }
  un(q: 'saut' | 'souffleur' | 'atterrit' | 'eclat' | 'refus' | 'facon' | 'creature' | 'brume' | 'ui' | 'elan' | 'coup' | 'blesse' | 'pare' | 'alerte' | 'crache' | 'impact' | 'mange' | 'dissipe', force = 1) {
    if (!this.c) return;
    const t = this.c.currentTime, e = [this.effets], ech = [this.effets, this.echo];
    if (q === 'saut') this.souffle(t, 0.15, 0.1, 500, 1, 900);
    if (q === 'atterrit') this.souffle(t, 0.2, 0.3, 300, 1, 120);
    if (q === 'souffleur') { this.souffle(t, 1.4, 0.8, 300, 1.5, 2200); this.note(130, t, 1, 0.2, 'sine', e, 0.02, 520); }
    if (q === 'eclat') [784, 1175, 1568].forEach((f, i) => this.note(f, t + i * 0.07, 0.7, 0.13, 'sine', ech));
    if (q === 'refus') this.note(200, t, 0.25, 0.15, 'triangle', e, 0.01, 150);
    if (q === 'facon') [330, 440, 660].forEach((f, i) => this.note(f, t + i * 0.05, 0.25, 0.13, 'triangle', e));
    if (q === 'elan') this.souffle(t, 0.16, 0.16, 700, 1.4, 1900);
    if (q === 'coup') { this.souffle(t, 0.14, 0.55, 520, 1.2, 160); this.note(210, t, 0.16, 0.25, 'triangle', e, 0.003, 90); }
    if (q === 'blesse') { this.note(290, t, 0.3, 0.28, 'sawtooth', e, 0.005, 110); this.souffle(t, 0.22, 0.4, 260, 1, 100); }
    if (q === 'pare') [1240, 1870, 2610].forEach((f) => this.note(f, t, 0.5, 0.08, 'sine', ech, 0.002));
    if (q === 'alerte') { this.note(96, t, 0.7, 0.24 * force, 'sawtooth', e, 0.12, 61); this.note(410, t + 0.1, 0.45, 0.06 * force, 'triangle', ech, 0.08, 230); }
    if (q === 'crache') this.note(520, t, 0.2, 0.18 * force, 'square', e, 0.005, 140);
    if (q === 'impact') this.note(1500, t, 0.12, 0.08 * force, 'sine', e, 0.002, 700);
    if (q === 'mange') [260, 310, 390].forEach((f, i) => this.note(f, t + i * 0.09, 0.12, 0.13, 'triangle', e));
    if (q === 'dissipe') { this.souffle(t, 0.7, 0.35, 900, 1, 2600); [587, 440, 294].forEach((f, i) => this.note(f, t + i * 0.09, 0.5, 0.09, 'sine', ech)); }
    if (q === 'ui') this.note(620, t, 0.08, 0.06, 'sine', e);
    if (q === 'brume') this.souffle(t, 2, 0.6, 1400, 0.8, 160);
    if (q === 'creature') { const f = 420 + Math.random() * 260; [1, 1.33, 1.12].forEach((k, i) => this.note(f * k, t + i * 0.13, 0.22, 0.12, 'sine', ech, 0.03, f * k * 1.18)); }
  }
  phare() {
    if (!this.c) return;
    const t = this.c.currentTime;
    [147, 220, 294, 370, 440, 587, 880].forEach((f, i) => this.note(f, t + i * 0.18, 4.5, 0.12, i % 2 ? 'sine' : 'triangle', [this.effets, this.echo], 0.08));
  }
  /** Appelé à chaque image : vent, résonateur et musique générative. */
  actualise(vent: number, reso: number) {
    const c = this.c; if (!c) return;
    const t = c.currentTime;
    this.vent.g.gain.setTargetAtTime(0.025 + vent * 0.3, t, 0.2); this.vent.f.frequency.setTargetAtTime(220 + vent * 900, t, 0.3);
    this.reso.g.gain.setTargetAtTime(reso > 0 ? 0.09 : 0, t, 0.04); this.reso.o.frequency.setTargetAtTime(130 + reso * 260, t, 0.03);
    // Mode de ré, sans tierce au début ; chaque phare ravivé ajoute une voix.
    while (this.suivant < t + 0.3) {
      const s = this.suivant, n = this.pas++, G = [0, 2, 5, 7, 9, 12, 14, 17], R = [0, -2, 3, -4][Math.floor(n / 32) % 4];
      const hz = (d: number) => 146.83 * 2 ** ((d + R) / 12), m = [this.musique, this.echo], h = () => G[Math.floor(Math.random() * G.length)];
      if (n % 16 === 0) for (const d of [0, 7, this.couches > 1 ? 14 : 12]) this.note(hz(d) * (this.nuit > 0.5 ? 0.5 : 1), s, 8, 0.045, 'triangle', m, 2.5);
      if (Math.random() < 0.2 + this.couches * 0.05) this.note(hz(h() + 12), s, 2.4, 0.06, 'sine', m, 0.01);
      if (this.couches >= 1 && n % 8 === 0) this.note(hz(-12), s, 2.5, 0.12, 'sine', m, 0.05);
      if (this.couches >= 2 && n % 4 === 2 && Math.random() < 0.6) this.note(hz(h() + 24), s, 1.2, 0.022, 'triangle', m, 0.005);
      if (this.couches >= 3 && n % 2 === 0) this.note(hz(G[(n / 2) % 5]), s, 0.6, 0.035, 'triangle', m, 0.01);
      if (this.couches >= 4 && n % 16 === 8) this.note(hz(h() + 12), s, 5, 0.035, 'sawtooth', [this.echo], 1.2);
      this.suivant += 0.42;
    }
    if (this.suivant < t - 1) this.suivant = t;
  }
}
