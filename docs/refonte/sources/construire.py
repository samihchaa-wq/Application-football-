# construire.py <dossier source> <page.html> : assemble une page de l'accueil ou des écrans de match en un seul fichier.
# Exemples : python3 docs/refonte/sources/construire.py docs/refonte/sources/1-accueil /tmp/accueil.html
#            python3 docs/refonte/sources/construire.py docs/refonte/ecrans/jonglage/src docs/refonte/ecrans/jonglage/index.html
# three.min.js ne contient que les morceaux de three 0.187.0 cités « T.Xxx » dans scene3d.src.js. Pour en ajouter un : esbuild --bundle --format=iife --minify --target=es2020
# sur « import {…} from 'three'; window.TROIS={…}; ».
import base64, os, re, sys
D, O = sys.argv[1].rstrip('/') + '/', sys.argv[2]
lire = lambda f: open(D + f, encoding='utf-8').read()
b64 = lambda f: base64.b64encode(open(D + f, 'rb').read()).decode()
src = lire('scene3d.src.js').replace('/*JOUEUR*/', lire('joueur.src.js'))
if os.path.exists(D + 'gestes.src.js'): src = src.replace('/*GESTES*/', lire('gestes.src.js'))
js = re.sub(r"^import \* as T from 'three';\n", '', src, flags=re.M)
js = "/* La pelouse, les joueurs et le ballon. Une lumière blanche, égale partout et sans ombre : le jour ou les projecteurs, on ne sait pas. */\n(function(){\nconst T=window.TROIS;if(!T)return;\n" + js + "\n})();\n"
open(D + 'scene3d.js', 'w', encoding='utf-8').write(js)
def css(m):
    s = re.sub(r'url\(f/([\w.]+)\)', lambda k: 'url(data:font/woff2;base64,' + b64('f/' + k.group(1)) + ')', lire(m.group(1)))
    s = re.sub(r'url\(a/([\w.]+)\)', lambda k: 'url(data:image/webp;base64,' + b64('a/' + k.group(1)) + ')', s)
    return f'<style>/* {m.group(1)} */\n{s}</style>'
def un(m):
    t = lire(m.group(1)); assert '</script' not in t.lower(), m.group(1)
    return f'<script>/* {m.group(1)} */\n{t}</script>'
h = re.sub(r'<link rel="stylesheet" href="([\w.]+)">', css, lire('index.html'))
h = re.sub(r'<script src="([\w.]+)"></script>', un, h)
open(O, 'w', encoding='utf-8').write(h); print(O, os.path.getsize(O))
