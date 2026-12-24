// commun.js : ouvre une maquette dans un navigateur, choisit une situation, joue des gestes. Utilisé par les autres outils.
const {chromium} = require('playwright');
const path = require('path'), fs = require('fs'), os = require('os');
const R = path.dirname(__dirname);
const page = e => path.join(R, 'ecrans', e, 'index.html');
// les images d'essai restent hors du dépôt
const sortie = e => { const d = path.join(process.env.SORTIE || path.join(os.tmpdir(), 'refonte', e)); fs.mkdirSync(d, {recursive: true}); return d; };
async function ouvre(b, ecran, {w = 393, h = 852, ech = 1, calme = false} = {}) {
  if (!fs.existsSync(page(ecran))) { console.log(`pas de ${page(ecran)} : python3 outils/construire.py ${ecran}`); process.exit(1); }
  const p = await b.newPage({viewport: {width: +w, height: +h}, deviceScaleFactor: +ech});
  p.erreurs = [];
  p.on('pageerror', e => p.erreurs.push(e.message));
  p.on('console', m => { if (m.type() === 'error') p.erreurs.push(m.text().slice(0, 300)); });
  if (calme) await p.emulateMedia({reducedMotion: 'reduce'});
  await p.goto('file://' + page(ecran));
  await p.waitForFunction(() => window.PF && PF.courante && PF.courante(), null, {timeout: 15000});
  return p;
}
const situations = p => p.evaluate(() => PF.liste.map(s => s.id));
const choisit = (p, id) => p.evaluate(i => { if (!PF.liste.some(s => s.id === i)) throw Error('pas de situation « ' + i + ' »'); PF.va(i); }, id);
// un geste : « .rouge » touche le premier, « @connecter » touche data-f="connecter", « nom=texte » écrit dans le champ « nom », « ^300 » fait défiler, « !500 » attend, « +essai » joue un essai d'à côté du téléphone
async function geste(p, g) {
  if (g[0] === '!') return p.waitForTimeout(+g.slice(1));
  if (g[0] === '^') await p.evaluate(n => { document.querySelector('.fc').scrollTop = n; }, +g.slice(1));
  else if (g[0] === '+') await p.evaluate(n => PF.gestes[n](), g.slice(1));
  else if (/^[\w-]+=/.test(g)) { const [c, t] = [g.slice(0, g.indexOf('=')), g.slice(g.indexOf('=') + 1).replace(/_/g, ' ')]; await p.fill('#c-' + c, t); }
  else {
    const s = g[0] === '@' ? `[data-f="${g.slice(1).split('/')[0]}"]${g.includes('/') ? `[data-v="${g.split('/')[1]}"]` : ''}` : g.replace(/_/g, ' ');
    const n = p.locator((await p.locator('.voile').count() ? '.voile ' : '#stage ') + s).first(); await n.click({timeout: 4000});
  }
  await p.waitForTimeout(g[0] === '^' ? 60 : 650);
}
module.exports = {chromium, ouvre, situations, choisit, geste, sortie, page, R};
