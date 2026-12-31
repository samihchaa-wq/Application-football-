/* Ce qu'on photographie sur l'avatar complet : un choix à la fois, toujours sur le même joueur neutre.
   Une photo = {n : son nom, c : les choix, s : [suffixe, couleurs remplacées le temps de la photo], …}. Relu par couches.mjs et volumes.mjs */
import { BARBE, BOUCHE, LEVRES, MARQUES, NEZ, SOURCILS, YEUX } from './couches.mjs';
export const NEUTRE = {
  coupe: 'aucune',
  barbe: 'aucune',
  sourcils: 'aucun',
  marques: '',
  levres: 'aucune',
  bouche: 'neutre',
  nez: 'droit',
  visage: 'ovale',
  yeux: 'amande',
  peau: 3,
};
export const COTES = ['naturels', 'bas', 'haut', 'blanc'];
/* les coupes dont on choisit aussi les côtés, puis les autres */
const AVEC =
    'rase tresCourt court raie arriere brosse crop ondule quiff undercut waves afroCourt bouclesCourt twists crete',
  SANS = 'afro boucles tresses locks long miLong carre queue chignon mulet';
export const COUPES = [
  ...AVEC.split(' ').flatMap((coupe) => COTES.map((cotes) => ({ coupe, cotes }))),
  ...SANS.split(' ').map((coupe) => ({ coupe, cotes: 'naturels' })),
];
export const nomCoupe = ({ coupe, cotes }) => `coupe_${coupe}_${cotes}`;
/* pour mesurer les couleurs : une coupe de chaque sorte, avec une barbe */
export const TEINTES = [
  ['court', 'courte'],
  ['afroCourt', 'pleine'],
  ['boucles', 'dixJours'],
];
export function prises() {
  const L = [],
    p = (n, c, s, plus = {}) => L.push({ n, c: { ...NEUTRE, ...c }, s, ...plus });
  for (let peau = 0; peau < 8; peau++) p('peau_' + peau, { peau }, [['', {}]], { nu: 1 });
  for (const nez of NEZ) for (const peau of [0, 3, 7]) p(`nez_${nez}_${peau}`, { nez, peau }, [['', {}]]);
  for (const yeux of YEUX)
    for (const longs of [0, 1])
      for (const peau of [0, 7])
        p(`yeux_${yeux}_${longs}_${peau}`, { yeux, longs, peau }, [
          ['n', { iris: 0 }],
          ...(peau ? [] : [['b', { iris: 1 }]]),
        ]);
  for (const bouche of BOUCHE)
    for (const levres of LEVRES)
      for (const peau of [0, 7])
        p(`bouche_${bouche}_${levres}_${peau}`, { bouche, levres, peau }, [
          ['', {}],
          ...(levres === 'aucune' ? [] : [['n', { levre: 0 }]]),
        ]);
  for (const barbe of BARBE)
    p('barbe_' + barbe, { barbe, peau: 0 }, [
      ['n', { barbe: 0, poil: 0 }],
      ['b', { barbe: 1, poil: 0 }],
    ]);
  for (const sourcils of SOURCILS)
    p('sourcils_' + sourcils, { sourcils, peau: 0 }, [
      ['n', { sourcil: 0 }],
      ['b', { sourcil: 1 }],
    ]);
  for (const marques of MARQUES)
    for (const peau of [0, 3, 7]) p(`marques_${marques}_${peau}`, { marques, peau }, [['', {}]]);
  for (const c of COUPES)
    p(
      nomCoupe(c),
      { ...c, cheveuxC: 0 },
      [
        ['n', { ras: 0, poil: 0, tondu: 0, brins: 0 }],
        ['r', { ras: 0.3, poil: 0.3, tondu: 0, brins: 0 }],
        ['b', { ras: 0, poil: 0, tondu: 0.234, brins: 0.3 }],
      ],
      { brins: 1 },
    );
  for (const [coupe, barbe] of TEINTES)
    for (let k = 0; k < 9; k++) {
      p(`t_${coupe}_${k}`, { coupe, barbe, cheveuxC: k, barbeC: null }, [['', {}]], { couleurs: 1 });
      p(`u_${coupe}_${k}`, { coupe, barbe, cheveuxC: k, barbeC: k }, [['', {}]], { couleurs: 1 });
    }
  /* la tête elle-même : ses points, son nez, l'épaisseur de ses barbes, la couleur de ses lèvres */
  p('tete', {}, [], { tete: 1 });
  for (const nez of NEZ) p('volume_' + nez, { nez }, [], { nez: 1 });
  for (const barbe of BARBE) p('epaisseur_' + barbe, { barbe }, [], { barbe: 1 });
  for (const peau of [0, 7]) p('levre_' + peau, { peau }, [], { couleurs: 1 });
  return L;
}
