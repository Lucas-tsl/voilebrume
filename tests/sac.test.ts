import { expect, it } from 'vitest';
import { B, RECETTES } from '../src/blocks';
import { Sac } from '../src/sac';

const partie = (mode: string): any => ({ mode, sac: {}, ceinture: [0, 0, 0, 0, 0, 0, 0], choix: 0, eclats: 0 });

it('récolte, pose et façonne', () => {
  const s = new Sac(partie('voyage')), tresse = RECETTES.find((r) => r.sortie === B.TRESSE)!;
  expect(s.faconne(tresse)).toBe(false);
  s.ajoute(B.RUBAN, 2); expect(s.p.ceinture[0]).toBe(B.RUBAN);
  expect(s.faconne(tresse)).toBe(true);
  expect(s.nb(B.RUBAN)).toBe(0); expect(s.nb(B.TRESSE)).toBe(4); expect(s.p.ceinture[0]).toBe(B.TRESSE);
  expect(s.retire(B.TRESSE, 5)).toBe(false);
  s.ajoute(B.ECLAT); expect(s.p.eclats).toBe(1);
});
it('ne duplique jamais une matière à la ceinture', () => {
  const s = new Sac(partie('atelier')); s.equipe(B.SEL, 0); s.equipe(B.MOUSSE, 1); s.equipe(B.SEL, 1);
  expect(s.p.ceinture.slice(0, 2)).toEqual([B.MOUSSE, B.SEL]);
});
