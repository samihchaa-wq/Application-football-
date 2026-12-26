// contraste.js <écran> ["situation[:geste,…] …"] : chaque texte et chaque icône, comparés aux couleurs réellement peintes derrière eux.
// Seuils : 4,5 pour un texte, 3 pour les titres de 24 px et les icônes.
const {chromium, ouvre, situations, choisit, geste} = require('./commun.js');
const [, , ecran, liste = ''] = process.argv;
(async () => {
  const b = await chromium.launch(), p = await ouvre(b, ecran, {h: 1500, calme: true}), t = await b.newPage(), vus = new Map(); let n = 0;
  for (const x of liste ? liste.split(' ') : await situations(p)) {
    const [id, actes = ''] = x.split(':'); await choisit(p, id); await p.waitForTimeout(80);
    for (const g of actes ? actes.split(',') : []) await geste(p, g);
    const T = await p.evaluate(() => {
      const S = document.querySelector('.voile .boite') || document.querySelector('#stage'), o = document.querySelector('#stage').getBoundingClientRect(), L = [], tw = document.createTreeWalker(S, NodeFilter.SHOW_TEXT), rgb = c => c.match(/[\d.]+/g).map(Number);
      const garde = e => { const c = getComputedStyle(e); return c.visibility !== 'hidden' && !e.closest('.vh,.toast,[hidden],:disabled'); };
      while (tw.nextNode()) { const k = tw.currentNode, e = k.parentElement; if (!k.textContent.trim() || !garde(e)) continue; const q = document.createRange(); q.selectNodeContents(k); const z = q.getBoundingClientRect(), c = getComputedStyle(e); if (z.width > 2) L.push({t: k.textContent.trim().slice(0, 40), x: z.x - o.x, y: z.y - o.y, w: z.width, h: z.height, s: parseFloat(c.fontSize) >= 24 ? 3 : 4.5, c: rgb(c.color)}); }
      S.querySelectorAll('svg.ico').forEach(e => { const z = e.getBoundingClientRect(); if (z.width && garde(e)) L.push({t: '[icône] ' + (e.closest('button') || e.parentElement).textContent.trim().slice(0, 24), x: z.x - o.x, y: z.y - o.y, w: z.width, h: z.height, s: 3, c: rgb(getComputedStyle(e).fill)}); });
      const st = document.createElement('style'); st.id = 'nu'; st.textContent = '#stage *{color:transparent!important;-webkit-text-fill-color:transparent!important;transition:none!important}#stage svg.ico{opacity:0!important}'; document.head.append(st); return L;
    });
    await p.waitForTimeout(60); const im = await p.locator('#stage').screenshot(); await p.evaluate(() => document.querySelector('#nu').remove());
    const R = await t.evaluate(async ([u, T]) => {
      const i = new Image(); i.src = u; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d', {willReadFrequently: true}); g.drawImage(i, 0, 0);
      const l = v => { v /= 255; return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }, lum = (r, v, b) => .2126 * l(r) + .7152 * l(v) + .0722 * l(b);
      return T.map(o => { const x = Math.max(0, o.x | 0), y = Math.max(0, o.y | 0), w = Math.min(c.width - x, Math.ceil(o.w)), h = Math.min(c.height - y, Math.ceil(o.h)); if (w < 1 || h < 1) return null; const d = g.getImageData(x, y, w, h).data, V = [], a = o.c[3] === undefined ? 1 : o.c[3]; for (let k = 0; k < d.length; k += 16) { const F = [0, 1, 2].map(j => o.c[j] * a + d[k + j] * (1 - a)), p = lum(...F), q = lum(d[k], d[k + 1], d[k + 2]); V.push((Math.max(p, q) + .05) / (Math.min(p, q) + .05)); } V.sort((p, q) => p - q); return V[V.length >> 1]; });
    }, ['data:image/png;base64,' + im.toString('base64'), T]);
    T.forEach((o, i) => { if (R[i] === null) return; n++; const k = o.t + o.c, v = vus.get(k); if (!v || R[i] < v.r) vus.set(k, {r: R[i], s: o.s, t: o.t, id}); });
  }
  const L = [...vus.values()].sort((a, c) => a.r / a.s - c.r / c.s), F = L.filter(v => v.r < v.s);
  console.log(`${n} textes et icônes mesurés, ${F.length} trop faibles. Les plus justes :`); for (const v of [...F, ...L.slice(F.length, F.length + 6)]) console.log(v.r < v.s ? 'ÉCHEC' : 'ok   ', v.r.toFixed(2), `(seuil ${v.s})`, v.id, v.t);
  await b.close(); process.exit(F.length ? 1 : 0);
})();
