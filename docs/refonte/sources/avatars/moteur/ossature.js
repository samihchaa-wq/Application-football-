/* Le squelette au repos et la carrure : les mêmes en grand et vu de loin. `o` est un personnage : {g, os, repos, pere, noms, pieces}. */
import * as T from 'three';
/* le squelette au repos */
export function monteOs(o, D) {
  const N = D.os.noms,
    Os = D.os.os,
    par = (n) => {
      const c = n.slice(-1),
        b = n.slice(0, -1);
      return (
        { dos: 'bassin', buste: 'dos', cou: 'buste', tete: 'cou' }[n] ||
        (N.includes(n) &&
          {
            clav: 'buste',
            bras: 'clav' + c,
            coude: 'bras' + c,
            avbras: 'bras' + c,
            main: 'avbras' + c,
            doigts: 'main' + c,
            cuisse: 'bassin',
            genou: 'cuisse' + c,
            tibia: 'cuisse' + c,
            pied: 'tibia' + c,
            orteil: 'pied' + c,
          }[b]) ||
        null
      );
    };
  o.noms = N;
  o.pere = {};
  const pos = (n) => {
    const c = n.slice(-1),
      b = n.slice(0, -1);
    return b === 'coude' ? Os['avbras' + c] : b === 'genou' ? Os['tibia' + c] : Os[n];
  };
  for (const n of N) {
    const b = new T.Bone();
    b.name = n;
    o.os[n] = b;
    o.repos[n] = new T.Vector3(...pos(n));
    o.pere[n] = par(n);
  }
  for (const n of N) {
    const p = o.pere[n];
    if (p) {
      o.os[p].add(o.os[n]);
      o.os[n].position.copy(o.repos[n]).sub(o.repos[p]);
    } else {
      o.g.add(o.os[n]);
      o.os[n].position.copy(o.repos[n]);
    }
  }
}
/* plus fin, plus costaud, plus large d'épaules : on écarte la surface de l'axe des os */
export function carrure(o, c, e, co = 0) {
  const R = o.repos,
    ax = { bras: [R.brasG, R.avbrasG, R.mainG], jambe: [R.cuisseG, R.tibiaG, R.piedG] },
    ss = T.MathUtils.smoothstep,
    zt = (y) =>
      y > 1.25
        ? 0.055 - (y - 1.25) * 0.09
        : y > 1.1
          ? 0.07 - (y - 1.1) * 0.1
          : y > 0.95
            ? 0.085 - (y - 0.95) * 0.1
            : 0.095 - (y - 0.8) * 0.067;
  for (const m of o.pieces) {
    const z = m.userData.zone;
    if (!z || z === 'chaussure' || z === 'tete') continue;
    const g = m.geometry,
      p = g.attributes.position;
    g.userData.p1 = g.userData.p1 || p.array.slice();
    const P = g.userData.p1;
    const A = new T.Vector3(),
      q = new T.Vector3(),
      b = new T.Vector3(),
      d = new T.Vector3();
    const proche = (L) => {
      let best = 1e9;
      for (let j = 0; j < 2; j++) {
        d.copy(L[j + 1]).sub(L[j]);
        const t = Math.max(0, Math.min(1, b.copy(q).sub(L[j]).dot(d) / d.lengthSq()));
        b.copy(L[j]).addScaledVector(d, t);
        const D2 = b.distanceToSquared(q);
        if (D2 < best) {
          best = D2;
          A.copy(b);
        }
      }
    };
    for (let i = 0; i < P.length; i += 3) {
      q.set(P[i], P[i + 1], P[i + 2]);
      const s = q.x < 0 ? -1 : 1;
      q.x *= s;
      let k = c * 0.075;
      if (z === 'bras') {
        proche(ax.bras);
        k *= ss(q.y, 0.8, 0.92) * (k > 0 ? 1 - ss(q.y, 1.1, 1.21) : 1);
      } else if (z === 'jambe' || z === 'chaussette') {
        proche(ax.jambe);
        k *= ss(q.y, 0.14, 0.26) * (k < 0 ? 1 : 1 - 0.25 * ss(q.y, 0.6, 0.72));
      } else if (z === 'maillot' || z === 'col') {
        const w = ss(q.x, 0.165, 0.225) * ss(q.y, 1.1, 1.16);
        proche(ax.bras);
        b.copy(A);
        A.set(0, q.y, zt(q.y)).lerp(b, w);
        const cou = ss(q.y, 1.24, 1.36) * (1 - ss(Math.hypot(q.x, q.z - 0.05), 0.095, 0.165));
        k *= 1 - 0.8 * cou;
      } else {
        const w = 1 - ss(q.y, 0.74, 0.86);
        A.set(0.108 * w, q.y, 0.09);
        k *= 0.95;
      }
      q.sub(A)
        .multiplyScalar(1 + k)
        .add(A);
      if (co && (z === 'maillot' || z === 'col')) {
        const w = ss(q.y, 1.29, 1.35) * (1 - ss(Math.hypot(q.x, q.z - 0.055), 0.085, 0.15)) * co;
        q.x *= 1 + w;
        q.z = 0.055 + (q.z - 0.055) * (1 + w);
      }
      if (z === 'short' && P[i] * s > 0.004) q.x = Math.max(q.x, 0.0025);
      p.setXYZ(i / 3, q.x * s, q.y, q.z);
    }
    p.needsUpdate = true;
  }
  for (const k of ['G', 'D']) {
    const s = k === 'G' ? 1 : -1;
    o.os['clav' + k].position.x = R['clav' + k].x - R.buste.x + s * e * 0.005;
    o.os['bras' + k].position.x = R['bras' + k].x - R['clav' + k].x + s * (e * 0.011 + c * 0.006);
  }
}
