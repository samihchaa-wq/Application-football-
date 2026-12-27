// photos.js <écran> ["situation[:geste,geste][:suffixe] …"] [largeur] [hauteur] [échelle]
// Sans liste : toutes les situations. Les images vont dans /tmp/refonte/<écran>/ (ou $SORTIE).
// Pour l'image « après » à côté d'une photo « avant » de 390×845 : largeur 390, hauteur 927, échelle 2 (l'écran fait alors 390×845).
const {chromium, ouvre, situations, choisit, geste, sortie} = require('./commun.js');
const [, , ecran, liste = '', w = 393, h = 852, ech = 2] = process.argv;
(async () => {
  const b = await chromium.launch(), D = sortie(ecran), p = await ouvre(b, ecran, {w, h, ech});
  for (const x of liste ? liste.split(' ') : await situations(p)) {
    const [id, actes = '', suf = ''] = x.split(':');
    await choisit(p, id); await p.waitForTimeout(500);
    for (const g of actes ? actes.split(',') : []) await geste(p, g);
    const f = `${D}/${id}${suf && '-' + suf}.png`;
    await p.locator('#stage').screenshot({path: f}); console.log(f);
  }
  if (p.erreurs.length) console.log('ERREURS', p.erreurs);
  await b.close();
})();
