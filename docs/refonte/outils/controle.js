// controle.js <écran> ["largeurs"] ["hauteurs"] : toutes les situations, puis les mêmes avec les gestes de ecrans/<écran>/parcours.json s'il existe
// ({ "situation": ["@geste,champ=texte", …] }). Vérifie : rien ne dépasse, aucun mot coupé, aucun texte sur un autre, tailles et épaisseurs de la DA,
// 44 px sous le doigt, rien de caché derrière le bas de l'écran, aucune erreur.
const {chromium, ouvre, situations, choisit, geste, R} = require('./commun.js'); const fs = require('fs'), path = require('path');
const [, , ecran, L = '340 360 393 430', H = '852 667'] = process.argv;
const regarde = () => {
  const S = document.querySelector('#stage'), sr = S.getBoundingClientRect(), pb = [], boite = S.querySelector('.voile:not([data-fin])'), F = boite || S;
  if (document.documentElement.scrollWidth > innerWidth) pb.push('la page dépasse en largeur : ' + document.documentElement.scrollWidth);
  const vis = e => { const r = e.getBoundingClientRect(), c = getComputedStyle(e); return r.width > 0 && r.height > 0 && c.visibility !== 'hidden' && !e.closest('.vh,.toast') && !(e.closest('.pli') && e.closest('.pli').getBoundingClientRect().height < 2); };
  const T = [], tw = document.createTreeWalker(F, NodeFilter.SHOW_TEXT), zone = e => e.closest('.fh,.hd,.rep,.nav,.boite') || S;
  while (tw.nextNode()) {
    const t = tw.currentNode, e = t.parentElement; if (!t.textContent.trim() || !vis(e)) continue;
    const g = document.createRange(); g.selectNodeContents(t);
    const cs = getComputedStyle(e), fs = parseFloat(cs.fontSize), q = [...g.getClientRects()].filter(r => r.width > 1), nom = t.textContent.trim().slice(0, 34);
    if (![15, 18, 24, 44].includes(fs)) pb.push(`taille ${fs} : ${nom}`);
    if (![400, 500, 600].includes(+cs.fontWeight)) pb.push(`épaisseur ${cs.fontWeight} : ${nom}`);
    if (+cs.fontWeight === 600 && !e.closest('.rouge,.act i,.p,b')) pb.push(`demi-gras hors date, score et bouton rouge : ${nom}`);
    for (const r of q) { if (r.left < sr.left - .5 || r.right > sr.right + .5) pb.push('texte hors de l’écran : ' + nom); T.push({t: nom, l: r.left, r: r.right, y: r.top + r.height * .22, b: r.bottom - r.height * .22, z: zone(e)}); }
    for (const s of ['button', '.bu', '.bloc', '.boite', '.seg', '.og', '.champ', '.ligne']) { const x = e.closest(s); if (!x) continue; const z = x.getBoundingClientRect(); for (const r of q) if (r.left < z.left - 1 || r.right > z.right + 1 || r.top < z.top - 4 || r.bottom > z.bottom + 4) pb.push(`texte qui sort de ${s} : ${nom}`); }
    for (const m of t.textContent.matchAll(/[^\s\-–—’'@./]{2,}/g)) { g.setStart(t, m.index); g.setEnd(t, m.index + m[0].length); if (new Set([...g.getClientRects()].filter(r => r.width > 1).map(r => Math.round(r.top))).size > 1) pb.push('mot coupé : ' + m[0]); }
    if (cs.textOverflow === 'ellipsis' && e.scrollWidth > e.clientWidth) pb.push('texte coupé par … : ' + nom);
  }
  for (let i = 0; i < T.length; i++) for (let j = i + 1; j < T.length; j++) { const a = T[i], c = T[j]; if (a.z === c.z && a.l < c.r - 1 && c.l < a.r - 1 && a.y < c.b - 1 && c.y < a.b - 1) pb.push('textes superposés : ' + a.t + ' / ' + c.t); }
  const B = [...F.querySelectorAll('button,input,textarea,[role=button]')].filter(vis);
  for (const e of B) { const r = e.getBoundingClientRect(); if (r.height < 43.5 || r.width < 43.5) pb.push(`trop petit pour le doigt, ${r.width.toFixed(0)}×${r.height.toFixed(0)} : ` + (e.getAttribute('aria-label') || e.textContent).trim().slice(0, 24)); if (!(e.getAttribute('aria-label') || e.textContent.trim() || e.labels && e.labels.length)) pb.push('un bouton sans nom : ' + e.outerHTML.slice(0, 60)); }
  for (let i = 0; i < B.length; i++) for (let j = i + 1; j < B.length; j++) { if (B[i].contains(B[j]) || B[j].closest('.z') && B[j].closest('.z') === B[i].closest('.z')) continue; const a = B[i].getBoundingClientRect(), c = B[j].getBoundingClientRect(); if (zone(B[i]) === zone(B[j]) && a.left < c.right - 1 && c.left < a.right - 1 && a.top < c.bottom - 1 && c.top < a.bottom - 1) pb.push('boutons qui se touchent : ' + B[i].textContent.trim().slice(0, 20) + ' / ' + B[j].textContent.trim().slice(0, 20)); }
  for (const e of F.querySelectorAll('.ecr .bloc:not(.rep)')) if (vis(e)) { const z = e.getBoundingClientRect(); if (z.left < sr.left + 9.5 || z.right > sr.right - 9.5) pb.push('une bulle touche le bord : ' + e.textContent.trim().slice(0, 24)); }
  const fc = S.querySelector('.fc'), rep = S.querySelector('.rep');
  if (fc && !boite) {
    if (fc.scrollWidth > fc.clientWidth + 1) pb.push('la page défile sur le côté');
    const y = fc.scrollTop; fc.scrollTop = 1e6; const d = [...fc.children].filter(vis).pop(), lim = (rep || S.querySelector('.nav:not([hidden])') || {getBoundingClientRect: () => ({top: sr.bottom})}).getBoundingClientRect().top;
    if (d && d.getBoundingClientRect().bottom > lim + 1) pb.push('la fin de la page est cachée'); fc.scrollTop = y;
  }
  if (boite) { const z = boite.querySelector('.boite').getBoundingClientRect(); if (z.top < sr.top + 20) pb.push('la feuille monte jusqu’en haut'); }
  return [...new Set(pb)];
};
(async () => {
  const b = await chromium.launch(), f = path.join(R, 'ecrans', ecran, 'parcours.json'), G = fs.existsSync(f) ? JSON.parse(fs.readFileSync(f)) : {};
  let n = 0, faux = 0;
  await Promise.all(H.split(' ').map(async h => {
    for (const w of L.split(' ')) {
      const p = await ouvre(b, ecran, {w, h, calme: true});
      for (const id of await situations(p)) for (const actes of ['', ...(G[id] || [])]) {
        await choisit(p, id); await p.waitForTimeout(60);
        try { for (const g of actes ? actes.split(',') : []) await geste(p, g); } catch (e) { faux++; console.log(w, h, id, actes, 'GESTE IMPOSSIBLE', e.message.split('\n')[0]); continue; }
        const r = await p.evaluate(regarde); n++; if (r.length) { faux++; console.log(`${w}×${h}`, id, actes, '\n   ' + r.slice(0, 10).join('\n   ')); }
      }
      if (p.erreurs.length) { faux++; console.log(w, h, 'ERREURS', p.erreurs); }
      await p.close();
    }
  }));
  console.log(`${n} écrans regardés, ${faux} avec un défaut`); await b.close(); process.exit(faux ? 1 : 0);
})();
