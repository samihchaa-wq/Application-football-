/* Construit ce que l'appli télécharge, à partir du moteur de ce dossier :
     node docs/refonte/sources/avatars/construire.mjs <dossier des outils>
   - web/pelouse/trois.js    les morceaux de three (licence MIT) dont la pelouse et les avatars ont besoin, une seule fois ;
   - web/avatars/moteur.js   le personnage en grand, ses gestes, et ce que l'appli demande (PFAvatar) ;
   - web/avatars/ouvrier.js  ses longs calculs, à part ;
   - web/avatars/equipe.js   les joueurs vus en petit, sur l'accueil (PFEquipe) ;
   - web/avatars/equipier.js leurs calculs, à part.
   Les pièces (web/avatars/*.bin) viennent de ranger.mjs, avec leur liste, manifeste.json, et de legers.mjs (equipe.json).

     node docs/refonte/sources/avatars/construire.mjs --verifie
   vérifie, sans outil, que ce qui est livré vient bien de ces sources, et qu'il n'y manque ni n'y traîne rien. */
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const ici = path.dirname(fileURLToPath(import.meta.url)),
  racine = path.join(ici, '../../../..'),
  moteur = path.join(ici, 'moteur'),
  sortie = path.join(racine, 'web/avatars'),
  scripts = ['moteur.js', 'ouvrier.js', 'equipe.js', 'equipier.js'],
  livres = ['web/pelouse/trois.js', ...scripts.map((f) => 'web/avatars/' + f)].map((f) => path.join(racine, f)),
  liste = (f) => JSON.parse(fs.readFileSync(path.join(ici, f), 'utf8')),
  manifeste = liste('manifeste.json'),
  equipe = liste('equipe.json'),
  sha = (...morceaux) => {
    const h = createHash('sha256');
    for (const m of morceaux) h.update(m);
    return h.digest('hex');
  },
  /* les sources, la liste des pièces, puis ce qui en est sorti */
  empreinte = () => {
    const S = fs.readdirSync(moteur).sort();
    return [
      sha(...S.flatMap((f) => [f, fs.readFileSync(path.join(moteur, f))]), JSON.stringify([manifeste, equipe])),
      ...livres.map((f) => sha(fs.readFileSync(f))),
    ].join('\n');
  };

if (process.argv[2] === '--verifie') {
  const fautes = [],
    dit = fs.readFileSync(path.join(ici, 'empreinte.txt'), 'utf8').trim();
  if (dit !== empreinte()) fautes.push('le moteur livré ne vient pas de ces sources : relancer construire.mjs');
  const attendus = new Set(scripts);
  for (const [nom, [fichier, taille]] of Object.entries({ ...manifeste, ...equipe })) {
    attendus.add(fichier);
    const f = path.join(sortie, fichier);
    if (!fs.existsSync(f)) fautes.push(`pièce absente : ${nom}`);
    else if (fs.statSync(f).size !== taille || !fichier.includes(sha(fs.readFileSync(f)).slice(0, 8)))
      fautes.push(`pièce modifiée : ${nom}`);
  }
  for (const f of fs.readdirSync(sortie)) if (!attendus.has(f)) fautes.push(`fichier de trop : ${f}`);
  if (fautes.length) {
    console.error(fautes.join('\n'));
    process.exit(1);
  }
  process.exit(0);
}

if (!process.argv[2]) throw new Error('node construire.mjs <dossier des outils> : voir LISEZ-MOI.md');
const outils = path.resolve(process.argv[2]),
  { build } = createRequire(path.join(outils, 'x.js'))('esbuild');

/* ce que chacun prend dans three : « T.Xxx » dans les sources */
const cites = new Set(),
  sources = [
    ...fs.readdirSync(moteur).map((f) => path.join(moteur, f)),
    path.join(racine, 'docs/refonte/sources/1-accueil/scene3d.src.js'),
    path.join(racine, 'docs/refonte/sources/1-accueil/joueur.src.js'),
    path.join(racine, 'web/pelouse/pont.js'),
    path.join(racine, 'web/pelouse/visage.js'),
  ].filter((f) => fs.existsSync(f));
for (const f of sources)
  for (const m of fs.readFileSync(f, 'utf8').matchAll(/\bT\.([A-Z][A-Za-z0-9]+)/g)) cites.add(m[1]);
const noms = [...cites].sort();

const commun = {
  bundle: true,
  write: false,
  format: 'iife',
  minify: true,
  target: 'es2020',
  charset: 'utf8',
  legalComments: 'none',
  nodePaths: [path.join(outils, 'node_modules')],
  logLevel: 'warning',
};
const un = async (o) => (await build({ ...commun, ...o })).outputFiles[0].text;

/* three : le même fichier pour toute l'appli */
fs.writeFileSync(
  livres[0],
  await un({
    stdin: { contents: `import {${noms}} from 'three';window.TROIS={${noms}};`, resolveDir: outils },
  }),
);
/* le moteur s'en sert sans l'emporter */
const partage = {
  name: 'three-partagé',
  setup(b) {
    b.onResolve({ filter: /^three$/ }, () => ({ path: 'three', namespace: 'partage' }));
    b.onLoad({ filter: /.*/, namespace: 'partage' }, () => ({
      contents: `const T=window.TROIS;export const ${noms.map((n) => `${n}=T.${n}`)};`,
    }));
  },
};
/* un script et son aide : l'adresse de l'aide change avec son contenu, pour ne jamais marier deux versions */
async function paire(nom, entree, aide, define, defineAide = {}) {
  const pose = (f, texte) => fs.writeFileSync(path.join(sortie, f), texte),
    a = await un({ entryPoints: [path.join(moteur, aide)], define: defineAide });
  pose(aide, a);
  pose(
    nom,
    await un({
      entryPoints: [path.join(moteur, entree)],
      plugins: [partage],
      define: define(JSON.stringify(`${aide}?v=${sha(a).slice(0, 8)}`)),
    }),
  );
}
const gestes = Object.fromEntries(Object.entries(manifeste).filter(([n]) => n.startsWith('gestes-')));
await paire('moteur.js', 'pont.js', 'ouvrier.js', (a) => ({
  __MANIFESTE__: JSON.stringify(manifeste),
  __OUVRIER__: a,
}));
await paire('equipe.js', 'equipe.js', 'equipier.js', (a) => ({ __EQUIPIER__: a }), {
  __EQUIPE__: JSON.stringify(equipe),
  __GESTES__: JSON.stringify(gestes),
});
fs.writeFileSync(path.join(ici, 'empreinte.txt'), empreinte() + '\n');
for (const f of livres) console.log(path.relative(racine, f), (fs.statSync(f).size / 1024).toFixed(0), 'Ko');
