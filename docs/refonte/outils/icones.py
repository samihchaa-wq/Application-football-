# icones.py <écran> nom=symbole … : ajoute des icônes à un écran, dans ecrans/<écran>/icones.js. Le socle ne change pas.
# Famille : Material Symbols, arrondies et pleines, épaisseur 400 (la même que l'appli). Les noms : https://fonts.google.com/icons
# Exemple : python3 outils/icones.py connexion valise=luggage key
import json, os, re, subprocess, sys, tarfile, tempfile

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAQUET = '@material-symbols/svg-400@0.51.0'
CACHE = os.path.join(tempfile.gettempdir(), 'refonte-icones')


def archive():
    f = os.path.join(CACHE, 'material-symbols-svg-400-0.51.0.tgz')
    if not os.path.exists(f):
        os.makedirs(CACHE, exist_ok=True)
        subprocess.run(['npm', 'pack', PAQUET, '--silent'], cwd=CACHE, check=True, stdout=subprocess.DEVNULL)
    return tarfile.open(f)


def dessin(t, s):
    try:
        x = t.extractfile(f'package/rounded/{s}-fill.svg').read().decode()
    except KeyError:
        sys.exit(f'« {s} » n’existe pas dans Material Symbols')
    d = re.findall(r' d="([^"]+)"', x)
    assert len(d) == 1 and 'viewBox="0 -960 960 960"' in x, s
    return d[0]


def main(ecran, noms):
    f = os.path.join(R, 'socle/ico.js') if ecran == 'SOCLE' else os.path.join(R, 'ecrans', ecran, 'icones.js')
    L = {}
    if os.path.exists(f):
        L = json.loads(re.search(r'(\{.*\})', open(f, encoding='utf-8').read(), re.S).group(1))
    t = archive()
    for n in noms:
        k, _, s = n.partition('=')
        L[k] = dessin(t, s or k)
    corps = '{\n' + ',\n'.join(f'{json.dumps(k)}: {json.dumps(v)}' for k, v in L.items()) + '\n}'
    open(f, 'w', encoding='utf-8').write((f'window.ICO={corps};\n' if ecran == 'SOCLE' else f'Object.assign(window.ICO,{corps});\n'))
    print(f, ':', ' '.join(L))


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit('python3 outils/icones.py <écran> nom=symbole …')
    main(sys.argv[1], sys.argv[2:])
