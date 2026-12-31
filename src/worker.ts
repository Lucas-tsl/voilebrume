import { maille } from './mesher';
import { Generateur } from './worldgen';

let gen: Generateur;
const envoie = (m: unknown, t: Transferable[]) => (self as unknown as Worker).postMessage(m, t);
self.onmessage = (e: MessageEvent) => {
  const d = e.data;
  if (d.t === 'init') gen = new Generateur(d.seed);
  else if (d.t === 'gen') {
    const blocs = gen.parcelle(d.cx, d.cz);
    envoie({ t: 'gen', k: d.k, blocs }, [blocs.buffer]);
  } else if (d.t === 'maille') {
    const r = maille(d.blocs);
    envoie({ t: 'maille', k: d.k, v: d.v, ...r }, [r.opaque.buffer, r.profond.buffer, r.clair.buffer]);
  }
};
