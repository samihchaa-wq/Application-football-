/* Écrire les pièces de web/avatars : de petits fichiers compressés, un par besoin. Sert à ranger.mjs et à legers.mjs.
   Un fichier = [taille de l'entête][entête JSON : P les volumes, D les données][blocs], le tout en gzip. `moteur/reserve.js` les relit.
   Son nom porte l'empreinte de son contenu : un fichier qui change change de nom, les autres restent dans le téléphone. */
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

export const ICI = path.dirname(fileURLToPath(import.meta.url)),
  SORTIE = path.join(ICI, '../../../../web/avatars');
export const dec = (s, Type) => {
  const b = Buffer.from(s, 'base64');
  return new Type(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
};

/* ---------- l'écriture serrée : un nombre ressemble au précédent, on garde les écarts */
let blocs = [];
export const bloc = (a) => {
  const place = blocs.reduce((s, x) => s + x.length, 0);
  blocs.push(Buffer.from(a.buffer, a.byteOffset, a.byteLength));
  return [place, a.byteLength];
};
/* 16 bits, k colonnes : l'écart d'une ligne à l'autre, octets faibles puis octets forts */
export const plans = (Q, n, k) => {
  const o = new Uint8Array(n * k * 2);
  for (let c = 0; c < k; c++) {
    let p = 0;
    for (let i = 0; i < n; i++) {
      const v = Q[i * k + c];
      let d = (v - p) & 65535;
      p = v;
      d = d & 32768 ? ~(d << 1) & 65535 : (d << 1) & 65535;
      o[c * 2 * n + i] = d & 255;
      o[(c * 2 + 1) * n + i] = d >> 8;
    }
  }
  return o;
};
export const ecarts = (a) => {
  const o = new Uint8Array(a.length);
  let p = 0;
  for (let i = 0; i < a.length; i++) {
    o[i] = (a[i] - p) & 255;
    p = a[i];
  }
  return o;
};
/* une direction sur deux nombres de 12 bits */
export const oct = (x, y, z, m = 2047) => {
  const l = Math.abs(x) + Math.abs(y) + Math.abs(z) || 1;
  let a = x / l,
    b = y / l;
  if (z < 0) {
    const t = (1 - Math.abs(b)) * (a < 0 ? -1 : 1);
    b = (1 - Math.abs(a)) * (b < 0 ? -1 : 1);
    a = t;
  }
  return [Math.round(a * m), Math.round(b * m)];
};
/* ---------- les données : chaque tableau = {b: [place, longueur], t: genre, k: colonnes, e: écarts} */
const GENRES = { u16: Uint16Array, i16: Int16Array, i8: Int8Array, u8: Uint8Array };
export function tableau(s, t, k, e) {
  const a = typeof s === 'string' ? dec(s, GENRES[t]) : s,
    n = a.length / k;
  if (t === 'u16' || t === 'i16')
    return { b: bloc(plans(new Uint16Array(a.buffer, a.byteOffset, a.length), n, k)), t, k };
  const o = new Uint8Array(a.length),
    u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength);
  for (let i = 0; i < n; i++) for (let c = 0; c < k; c++) o[c * n + i] = u[i * k + c];
  return { b: bloc(e ? ecarts(o) : o), t, k, ...(e ? { e: 1 } : {}) };
}
/* une image (l × h points, k couches l'une après l'autre) : ce qui surprend par rapport aux trois voisins déjà lus */
export function image(a, l, h, k = 1) {
  const o = new Uint8Array(l * h * k);
  for (let c = 0, i = 0; c < k; c++)
    for (let y = 0; y < h; y++)
      for (let x = 0; x < l; x++, i++) {
        const g = x ? a[i - 1] : 0,
          b = y ? a[i - l] : 0,
          d = x && y ? a[i - l - 1] : 0,
          m = Math.min(g, b),
          M = Math.max(g, b);
        o[i] = (a[i] - (d >= M ? m : d <= m ? M : g + b - d)) & 255;
      }
  return { b: bloc(o), t: 'img', k, l };
}

/* ---------- écrire un fichier. famille(nom) dit quels anciens fichiers cette fabrique remplace */
export function etagere(famille) {
  const manifeste = {};
  fs.mkdirSync(SORTIE, { recursive: true });
  for (const f of fs.readdirSync(SORTIE)) if (f.endsWith('.bin') && famille(f)) fs.unlinkSync(path.join(SORTIE, f));
  return {
    manifeste,
    ecris(nom, { P = {}, D = {} }) {
      const entete = Buffer.from(JSON.stringify({ P, D })),
        taille = Buffer.alloc(4);
      taille.writeUInt32LE(entete.length);
      const z = zlib.gzipSync(Buffer.concat([taille, entete, ...blocs]), { level: 9 });
      blocs = [];
      const fichier = `${nom}.${createHash('sha256').update(z).digest('hex').slice(0, 8)}.bin`;
      fs.writeFileSync(path.join(SORTIE, fichier), z);
      manifeste[nom] = [fichier, z.length];
    },
    /* la liste des pièces, et leur poids */
    fini(liste) {
      fs.writeFileSync(path.join(ICI, liste), JSON.stringify(manifeste, null, 1) + '\n');
      for (const [n, [, t]] of Object.entries(manifeste))
        console.log(n.padEnd(22), (t / 1024).toFixed(0).padStart(5), 'Ko');
      console.log('total', (Object.values(manifeste).reduce((s, x) => s + x[1], 0) / 1024).toFixed(0), 'Ko');
    },
  };
}
