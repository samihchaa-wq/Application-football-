// duo.js <image de sortie> "<titre>" [hauteur] "Avant=photo.png" "Après=photo.png" ["Après, une fois touché=photo.png" …] : l'image avant / après à envoyer
const {chromium, R} = require('./commun.js'); const fs = require('fs'), path = require('path'), os = require('os');
const [, , out, titre, ...reste] = process.argv, H = /^\d+$/.test(reste[0]) ? +reste.shift() : 845, V = reste.map(x => [x.slice(0, x.indexOf('=')), path.resolve(x.slice(x.indexOf('=') + 1))]);
if (!V.length) { console.log('node outils/duo.js sortie.png "Titre" "Avant=a.png" "Après=b.png"'); process.exit(1); }
(async () => {
  const b = await chromium.launch(), p = await b.newPage({viewport: {width: 36 + V.length * 418, height: 1000}, deviceScaleFactor: 2}), u = f => `data:image/${path.extname(f).slice(1)};base64,` + fs.readFileSync(f).toString('base64');
  await p.setContent(`<!doctype html><meta charset=utf-8><style>@font-face{font-family:B;src:url(data:font/woff2;base64,${fs.readFileSync(R + '/socle/f/barlow500.woff2').toString('base64')})}
  body{margin:0;background:#e6e8ea;color:#15181b;font:500 24px/1 B}main{padding:28px 32px 32px;display:grid;grid-template-columns:repeat(${V.length},390px);column-gap:28px}h1{grid-column:1/-1;margin:0 0 22px;font:inherit;font-size:28px;text-align:center}h2{margin:0 0 14px;font:inherit;text-align:center}
  div{width:390px;height:${H}px;border-radius:46px;overflow:hidden;background:#0b0f14}img{display:block;width:390px}</style>
  <main><h1>${titre}</h1>${V.map(([q, f]) => `<section><h2>${q}</h2><div><img src="${u(f)}"></div></section>`).join('')}</main>`);
  await p.waitForTimeout(300); await p.locator('main').screenshot({path: out}); console.log(out); await b.close();
})();
