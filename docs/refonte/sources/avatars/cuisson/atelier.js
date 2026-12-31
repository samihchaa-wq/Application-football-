/* La page où tourne l'avatar complet, pour en tirer les pièces des joueurs vus en petit. Pilotée par legers.mjs. */
import * as T from 'three';
import { Reserve } from '../moteur/reserve.js';
import { poseLumieres } from '../moteur/matiere.js';
import { Avatar } from '../moteur/avatar.js';
import { Squelette } from '../moteur/poses.js';
import { BOUCHES } from '../moteur/humeurs.js';
import { reglage, tenue } from '../moteur/choix.js';
import * as X from '../moteur/traits.js';
import { plat, haut } from '../moteur/semis.js';
import { image, poils } from './cuis.js';
const TAILLE = 256;
const D = { coupes: { aucune: { pieces: [] } } };
let R, av, S, rendu;
export async function demarre(manifeste) {
  R = new Reserve(manifeste, async (f) => new Uint8Array(await (await fetch('/avatars/' + f)).arrayBuffer()));
  const [t, c] = await R.prends('tete', 'corps');
  poseLumieres(t.lumieres);
  Object.assign(D, { tete: t.tete, os: t.os, tapis: t.tapis, ore: t.ore, corps: c.corps });
  rendu = new T.WebGLRenderer({ antialias: false });
  rendu.toneMapping = T.NoToneMapping;
  av = new Avatar(D);
  S = new Squelette(av);
  return av.noms;
}
const KIT = tenue(['#d02f3a', '#ffffff', 0], {});
/* l'avatar demandé, debout, le visage au repos, comme quand on le cuit */
export async function montre(choix) {
  const c = reglage(choix, KIT),
    nom = 'coupe-' + c.coupe;
  if (!D.coupes[c.coupe] && R.a(nom)) {
    const [k] = await R.prends(nom);
    D.coupes[c.coupe] = { pieces: k.base || [], brins: k.brins };
  }
  av.regle(c);
  av.humeur({ ...BOUCHES[c.bouche], gx: 0, gy: 0 });
  av.g.updateMatrixWorld(true);
  return av;
}
/* l'image du visage à plat : TAILLE × 1,5 TAILLE, quatre octets par point, la première ligne en bas */
function photo() {
  const c = image(av, rendu, TAILLE),
    o = new Uint8Array(TAILLE * TAILLE * 1.5 * 4);
  rendu.readRenderTargetPixels(c, 0, 0, TAILLE, TAILLE * 1.5, o);
  c.dispose();
  return o;
}
/* remplace des couleurs le temps d'une photo ; rend de quoi les remettre */
function teinte(q) {
  const U = av.U,
    M = av.M,
    G = {
      peau: [U.peau.value, ...[M.peau, M.peauP, M.peauB, M.peauN].map((m) => m.color)],
      stries: [U.traitC.value, U.traitM.value],
      levre: [U.lev.value],
      ras: [U.poilP.value],
      tondu: [M.brinsRas.color],
      brins: [M.brins.color],
      sourcil: [U.poilS.value],
      barbe: [U.poilB.value],
      poil: [U.poil.value],
      iris: (av.vi.gl || []).map((n) => n.mat.userData.u.uIris.value),
    },
    avant = [];
  for (const [k, v] of Object.entries(q))
    for (const c of G[k]) {
      avant.push([c, c.clone()]);
      c.setRGB(...(Array.isArray(v) ? v : [v, v, v]));
    }
  return () => {
    for (const [c, a] of avant) c.copy(a);
  };
}
const enB64 = (a) => {
  const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength);
  let s = '';
  for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768));
  return btoa(s);
};
const texte = (o) => btoa(JSON.stringify(o)),
  rvb = (c) => [c.r, c.g, c.b];
/* les points d'un volume, dans le repère de la tête */
const points = (a, T0) => Float32Array.from(a, (v, i) => v - T0.getComponent(i % 3));
/* une prise de prises.mjs : rend {nom de fichier : contenu} */
export async function prends(j) {
  const o = {},
    a = await montre(j.c),
    U = a.U,
    /* la peau seule : sans yeux, sans bouche, sans nez */ V = a.vi.g.children,
    vu = V.map((m) => m.visible);
  if (j.nu) V.forEach((m) => (m.visible = false));
  for (const [s, q] of j.s) {
    const remets = teinte(q);
    o[j.n + (s ? '~' + s : '')] = enB64(photo());
    remets();
  }
  V.forEach((m, i) => (m.visible = vu[i]));
  if (j.brins) {
    const b = poils(a, { tri: 4800 }),
      e = { fond: [...U.fond.value.toArray(), U.fondA.value], branches: branches(a._dehors()) };
    if (b) {
      /* poils() donne deux points par point du cheveu, un de chaque côté : on n'en garde qu'un */
      const m = b.n * b.nt,
        un = (s, t, k, l = k) => {
          const d = new s.constructor(m * t);
          for (let i = 0; i < m; i++) for (let c = 0; c < t; c++) d[i * t + c] = s[i * 2 * l + c];
          return enB64(d);
        };
      Object.assign(e, { n: b.n, nt: b.nt, l: b.l });
      o[j.n + '.p'] = un(b.p, 3, 3);
      o[j.n + '.n'] = un(b.no, 3, 4);
      o[j.n + '.vi'] = un(b.vi, 4, 4);
      o[j.n + '.vj'] = un(b.vj, 4, 4);
      o[j.n + '.w'] = enB64(Uint8Array.from({ length: b.n }, (_, i) => b.la[i * b.nt * 8]));
    }
    o[j.n + '.j'] = texte(e);
  }
  if (j.couleurs)
    o[j.n + '.j'] = texte({
      barbe: rvb(U.poilB.value),
      ras: rvb(U.poilP.value),
      brins: rvb(a.M.brins.color),
      levre: rvb(U.lev.value),
    });
  if (j.tete) {
    const A = a.tete.geometry.attributes;
    o['tete.p'] = enB64(points(A.position.array, a.T0));
    o['tete.n'] = enB64(A.normal.array);
    o['tete.r'] = enB64(A.aRepos.array);
    o['tete.i'] = enB64(Uint32Array.from(a.tete.geometry.index.array));
    o['tete.l'] = enB64(A.aLis.array);
    /* le relief du visage, sous les lunettes */ const G = { x0: 0, y0: -0.05, x1: 0.115, y1: 0.045, l: 24, h: 20 },
      z = [];
    for (let y = 0; y < G.h; y++)
      for (let x = 0; x < G.l; x++)
        z.push(a.R.z(G.x0 + ((G.x1 - G.x0) * x) / (G.l - 1), G.y0 + ((G.y1 - G.y0) * y) / (G.h - 1)));
    o['tete.j'] = texte({ relief: { ...G, z } });
  }
  if (j.nez) {
    const A = a.vi.nez.g.attributes;
    o[j.n + '.p'] = enB64(Float32Array.from(A.position.array));
    o[j.n + '.n'] = enB64(Float32Array.from(A.normal.array));
  }
  if (j.barbe) {
    const r = a.tete.geometry.attributes.aRepos.array,
      e = new Float32Array((r.length / 3) * 2),
      p = [0, 0, 0],
      q = [0, 0];
    for (let i = 0; i < r.length / 3; i++) {
      plat(r[i * 3], r[i * 3 + 1], r[i * 3 + 2], p);
      haut(a.pB.Z, p[0], p[1], q);
      e.set(q, i * 2);
    }
    o[j.n] = enB64(e);
  }
  return o;
}
/* jusqu'où les cheveux dépassent sur les tempes, là où passent les branches de lunettes : [z, dehors] */
const branches = (f) => X.CHEMIN.map(([, y, z]) => [z, +Math.max(f(1, y, z), f(-1, y, z)).toFixed(4)]);
/* pour les essais */
export { T };
export const interne = () => ({ av, S, rendu, D, R });
