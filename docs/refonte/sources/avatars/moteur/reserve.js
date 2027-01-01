/* La réserve : va chercher chaque pièce le jour où on en a besoin, une seule fois, et la déplie. Écrite par ranger.mjs. */
import { gunzipSync } from 'fflate';

async function decompresse(octets) {
  /* les navigateurs d'avant 2023 n'ont pas la version rapide */
  if (typeof DecompressionStream === 'undefined') return gunzipSync(octets);
  const flux = new Blob([octets]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(flux).arrayBuffer());
}

/* ---------- l'inverse des écritures serrées de ranger.mjs */
const plans = (a, n, k) => {
  const o = new Uint16Array(n * k);
  for (let c = 0; c < k; c++) {
    let p = 0;
    for (let i = 0; i < n; i++) {
      const z = a[c * 2 * n + i] | (a[(c * 2 + 1) * n + i] << 8);
      o[i * k + c] = p = (p + ((z >>> 1) ^ -(z & 1))) & 65535;
    }
  }
  return o;
};
const cumul = (a) => {
  const o = new Uint8Array(a.length);
  let p = 0;
  for (let i = 0; i < a.length; i++) o[i] = p = (p + a[i]) & 255;
  return o;
};
const tresse = (a, n, k = 3) => {
  const o = new Uint8Array(n * k);
  for (let i = 0; i < n; i++) for (let c = 0; c < k; c++) o[i * k + c] = a[c * n + i];
  return o;
};

/* un volume : positions, orientations, ombres, os */
function volume(q, b) {
  const n = q.n,
    Q = plans(b(q.pos), n, 3),
    O = plans(b(q.nor), n, 2),
    P = new Float32Array(n * 3),
    N = new Float32Array(n * 3),
    I = new Uint32Array(q.t);
  for (let i = 0; i < n; i++) {
    for (let c = 0; c < 3; c++) P[i * 3 + c] = q.lo[c] + (Q[i * 3 + c] / 65535) * (q.hi[c] - q.lo[c]);
    let x = (O[i * 2] - 2048) / 2047,
      y = (O[i * 2 + 1] - 2048) / 2047;
    const z = 1 - Math.abs(x) - Math.abs(y);
    if (z < 0) {
      const t = (1 - Math.abs(y)) * (x < 0 ? -1 : 1);
      y = (1 - Math.abs(x)) * (y < 0 ? -1 : 1);
      x = t;
    }
    const l = Math.hypot(x, y, z) || 1;
    N[i * 3] = x / l;
    N[i * 3 + 1] = y / l;
    N[i * 3 + 2] = z / l;
  }
  const V = b(q.idx);
  let j = 0,
    h = 0;
  for (let i = 0; i < q.t; i++) {
    let d = 0,
      s = 0,
      c;
    do {
      c = V[j++];
      d |= (c & 127) << s;
      s += 7;
    } while (c & 128);
    I[i] = d === 0 ? h++ : h - d;
  }
  const r = { mat: q.mat, zone: q.zone, pos: P, nor: N, idx: I, oc: tresse(cumul(b(q.oc)), n) };
  if (q.fil) {
    const K = plans(b(q.fil), n, 4),
      M = plans(b(q.fim), n, 1),
      F = (r.fil = new Float32Array(n * 4));
    for (let i = 0; i < n; i++) {
      for (let c = 0; c < 4; c++) F[i * 4 + c] = q.fl[c] + (K[i * 4 + c] / 65535) * (q.fg[c] - q.fl[c]);
      F[i * 4] += M[i] * 400;
    }
  }
  if (q.si) {
    const A = b(q.si),
      W = cumul(b(q.sw));
    r.si = new Uint8Array(n * 4);
    r.sw = new Float32Array(n * 4);
    for (let i = 0; i < n; i++)
      for (let c = 0; c < 4; c++) {
        r.si[i * 4 + c] = A[c * n + i];
        r.sw[i * 4 + c] = W[c * n + i] / 255;
      }
  }
  if (q.face) {
    const f = q.face;
    r.face = { ...f, z: Float32Array.from(plans(b(f.z), f.zn, 1), (z) => f.zl + (z / 65535) * (f.zg - f.zl)) };
  }
  for (const [c, k] of [
    ['lis', 1],
    ['zo', 2],
    ['ore', 1],
    ['omt', 3],
    ['ren', 1],
  ])
    if (q[c]) {
      const a = cumul(b(q[c]));
      r[c] = tresse(a, a.length / k, k);
    }
  return r;
}

/* une image, k couches l'une après l'autre : chaque point = ce qu'annonçaient ses trois voisins déjà lus, plus une surprise */
function image(a, l, k) {
  const h = a.length / l / k,
    o = new Uint8Array(a.length);
  for (let c = 0, i = 0; c < k; c++)
    for (let y = 0; y < h; y++)
      for (let x = 0; x < l; x++, i++) {
        const g = x ? o[i - 1] : 0,
          b = y ? o[i - l] : 0,
          d = x && y ? o[i - l - 1] : 0,
          m = g < b ? g : b,
          M = g < b ? b : g;
        o[i] = a[i] + (d >= M ? m : d <= m ? M : g + b - d);
      }
  return o;
}
/* les données : chaque tableau rangé redevient un tableau simple */
function tableau(q, b) {
  const a = b(q.b),
    k = q.k;
  if (q.t === 'img') return image(a, q.l, k);
  if (q.t === 'u16' || q.t === 'i16') {
    const o = plans(a, a.length / 2 / k, k);
    return q.t === 'i16' ? new Int16Array(o.buffer) : o;
  }
  const v = q.e ? cumul(a) : a,
    o = k > 1 ? tresse(v, v.length / k, k) : v.slice();
  return q.t === 'i8' ? new Int8Array(o.buffer) : o;
}
function donnees(o, b) {
  if (Array.isArray(o))
    return o[0] && typeof o[0] === 'object' && !Array.isArray(o[0]) ? o.map((x) => donnees(x, b)) : o;
  if (!o || typeof o !== 'object') return o;
  if (o.b && o.t && o.k) return tableau(o, b);
  return Object.fromEntries(Object.entries(o).map(([c, v]) => [c, donnees(v, b)]));
}

export function deplie(brut) {
  const n = new DataView(brut.buffer, brut.byteOffset).getUint32(0, true),
    { P, D } = JSON.parse(new TextDecoder().decode(brut.subarray(4, 4 + n))),
    b = ([p, l]) => brut.subarray(4 + n + p, 4 + n + p + l),
    r = donnees(D, b);
  for (const k in P) r[k] = P[k].map((q) => volume(q, b));
  return r;
}

export class Reserve {
  /* lis(fichier) rend les octets d'un fichier */
  constructor(manifeste, lis) {
    this.manifeste = manifeste;
    this.lis = lis;
    this.pieces = {};
    this.route = new Map();
  }
  a(nom) {
    return nom in this.manifeste;
  }
  async prends(...noms) {
    await Promise.all(noms.map((n) => (n in this.pieces ? null : this._une(n))));
    return noms.map((n) => this.pieces[n]);
  }
  _une(nom) {
    let p = this.route.get(nom);
    if (!p) {
      p = this.lis(this.manifeste[nom][0])
        .then(decompresse)
        .then((o) => {
          this.pieces[nom] = deplie(o);
        })
        /* une coupure de réseau : on réessaiera à la prochaine demande */
        .finally(() => this.route.delete(nom));
      this.route.set(nom, p);
    }
    return p;
  }
}
