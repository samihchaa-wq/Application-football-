/* Les petites images des choix de « Mon avatar », photographiées avec le vrai personnage.

     node docs/refonte/sources/avatars/images.cjs [motif]     (motif : ne refaire que celles dont le nom correspond)

   La liste vient de l'appli elle-même (lib/features/avatar/domain/avatar.dart) : un choix ajouté là-bas a son image ici.
   Sortie : assets/images/avatar/<trait>-<valeur>.webp, 176 px, fond transparent. À lancer après construire.mjs. */
const { chromium } = require('playwright'),
  fs = require('fs'),
  http = require('http'),
  path = require('path');

const depot = path.resolve(__dirname, '../../../..'),
  web = path.join(depot, 'web'),
  sortie = path.join(depot, 'assets/images/avatar'),
  motif = process.argv[2] && new RegExp(process.argv[2]);

/* ---------- la liste, lue dans l'appli */
const dart = fs.readFileSync(path.join(depot, 'lib/features/avatar/domain/avatar.dart'), 'utf8'),
  listes = {};
for (const [, cle, corps] of dart.matchAll(/^ {2}\w+\('(\w+)', '[^']+', \d+, \[\n([\s\S]*?)^ {2}\]\)/gm)) {
  listes[cle] = [...corps.matchAll(/_V\(('[^']*'|-?\d+|null),\s*'[^']+'(,\s*Color)?/g)].map((v) => ({
    valeur: v[1][0] === "'" ? v[1].slice(1, -1) : JSON.parse(v[1]),
    teinte: !!v[2],
  }));
}

/* ---------- le cadre de chaque trait : angle, puis milieu et hauteur montrés, dans le repère de la tête */
const CADRES = {
  visage: [0, [0, -0.012, 0], 0.39, { coupe: 'tresCourt' }],
  yeux: [0, [0, 0, 0], 0.15],
  longs: [0, [0.049, 0.002, 0], 0.085],
  sourcils: [0, [0, 0.022, 0], 0.15, { coupe: 'tresCourt' }],
  nez: [-82, [0, -0.036, 0.112], 0.15],
  bouche: [0, [0, -0.088, 0], 0.135],
  levres: [0, [0, -0.086, 0], 0.105],
  oreilles: [0, [0, -0.03, 0], 0.3, { coupe: 'tresCourt' }],
  marques: [0, [0, -0.035, 0], 0.19],
  coupe: [-28],
  cotes: [-68],
  barbe: [-28, [0, -0.06, 0.03], 0.29],
  lunettes: [-22, [0, -0.004, 0.04], 0.27],
};
/* attachés derrière : on les voit de côté */
const DE_COTE = { queue: -66, chignon: -66 };

const photos = [];
for (const [cle, [az, centre, h, avec]] of Object.entries(CADRES))
  for (const { valeur } of listes[cle] || [])
    photos.push({
      nom: `${cle}-${valeur === '' ? 'sans' : valeur}`,
      avatar: { ...avec, [cle]: valeur },
      az: DE_COTE[valeur] ?? az,
      centre,
      h,
    });
const aFaire = photos.filter((p) => !motif || motif.test(p.nom));

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.bin': 'application/octet-stream' };
const serveur = http.createServer((q, r) => {
  const u = q.url.split('?')[0];
  if (u === '/')
    return r
      .writeHead(200, { 'content-type': 'text/html' })
      .end(
        '<!doctype html><body style="margin:0"><div id="h" style="position:relative;width:352px;height:352px"></div>' +
          '<script src="/pelouse/trois.js"></script><script src="/avatars/moteur.js"></script>',
      );
  fs.readFile(path.join(web, path.normalize(u)), (e, b) =>
    e
      ? r.writeHead(404).end()
      : r.writeHead(200, { 'content-type': TYPES[path.extname(u)] || 'application/octet-stream' }).end(b),
  );
});

(async () => {
  await new Promise((r) => serveur.listen(0, '127.0.0.1', r));
  const b = await chromium.launch({
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  fs.mkdirSync(sortie, { recursive: true });
  let poids = 0;
  /* trois pages à la fois : assez pour aller vite, sans étouffer la machine */
  await Promise.all(
    [0, 1, 2].map(async (i) => {
      const lot = aFaire.filter((_, k) => k % 3 === i);
      if (!lot.length) return;
      const p = await b.newPage({ viewport: { width: 352, height: 352 }, deviceScaleFactor: 1 });
      p.on('pageerror', (e) => console.log('ERREUR', e.message));
      await p.goto(`http://127.0.0.1:${serveur.address().port}/`);
      for (const [n, q] of lot.entries()) {
        const image = await p.evaluate(
          async ([q, n]) => {
            const hote = document.getElementById('h'),
              etat = JSON.stringify({
                avatar: q.avatar,
                /* un maillot sans couleur : celui du club change d'un club à l'autre */
                kit: ['#46556a', '#c3cbd4', 0],
                gardien: false,
                niveau: 1,
                vue: 'cheveux',
              });
            let rate = null;
            if (n) PFAvatar.etat(hote, etat);
            else PFAvatar.monter(hote, etat, (m) => (rate = m));
            while (!(PFAvatar._.V && PFAvatar._.libre)) {
              if (rate) throw new Error(rate);
              await new Promise((r) => setTimeout(r, 8));
            }
            const V = PFAvatar._.V;
            /* on arrête la boucle : une photo à la fois */
            V.vu = V.prete = false;
            V.vue = '';
            V.t = 0;
            V.az = V.cible = 0;
            V.regarde('cheveux');
            V.cible = null;
            V.az = q.az;
            if (q.centre) {
              const c = V.a.fromArray(q.centre);
              V.av.gt.localToWorld(c);
              V.plateau.worldToLocal(c);
              Object.assign(V.C, V.but, { x: c.x, y: c.y, z: c.z, h: q.h, l: 0.05 });
            } else Object.assign(V.C, V.but);
            V._taille();
            V._place();
            V._pose(0);
            V.rendu.render(V.sc, V.cam);
            const t = document.createElement('canvas');
            t.width = t.height = 176;
            const g = t.getContext('2d');
            g.imageSmoothingQuality = 'high';
            g.drawImage(V.toile, 0, 0, 176, 176);
            return t.toDataURL('image/webp', 0.82).split(',')[1];
          },
          [q, n],
        );
        const octets = Buffer.from(image, 'base64');
        poids += octets.length;
        fs.writeFileSync(path.join(sortie, q.nom + '.webp'), octets);
      }
    }),
  );
  await b.close();
  serveur.close();
  console.log(`${aFaire.length} images, ${Math.round(poids / 1024)} Ko`);
})().catch((e) => {
  console.error(String(e).slice(0, 800));
  process.exit(1);
});
