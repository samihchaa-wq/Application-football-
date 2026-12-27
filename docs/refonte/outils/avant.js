// avant.js <écran> nom=photo.png … : range les photos de l'appli d'aujourd'hui dans ecrans/<écran>/avant/<nom>.webp (780 px de large, légères).
// Ensuite, dans une situation : avant: 'nom'. Le bouton Avant / Après de la maquette la montre à la place de l'écran.
const {chromium, R} = require('./commun.js'); const fs = require('fs'), path = require('path');
const [, , ecran, ...L] = process.argv;
if (!L.length) { console.log('node outils/avant.js connexion connexion=/tmp/refonte/avant/connexion.png'); process.exit(1); }
(async () => {
  const b = await chromium.launch(), p = await b.newPage(), D = path.join(R, 'ecrans', ecran, 'avant'); fs.mkdirSync(D, {recursive: true});
  for (const x of L) {
    const nom = x.slice(0, x.indexOf('=')), f = x.slice(x.indexOf('=') + 1);
    const u = await p.evaluate(async s => { const i = new Image(); i.src = s; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; c.getContext('2d').drawImage(i, 0, 0); return c.toDataURL('image/webp', .9); }, 'data:image/png;base64,' + fs.readFileSync(f).toString('base64'));
    const o = path.join(D, nom + '.webp'); fs.writeFileSync(o, Buffer.from(u.split(',')[1], 'base64')); console.log(o, Math.round(fs.statSync(o).size / 1024) + ' Ko');
  }
  await b.close();
})();
