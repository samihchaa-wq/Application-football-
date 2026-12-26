# construire.py <écran> : assemble socle/ et ecrans/<écran>/ en une seule page, ecrans/<écran>/index.html
# Un artefact ne charge pas toujours un second fichier : images, écriture et code sont donc dedans.
# Dans ecrans/<écran>/ : page.json {"titre","recherche"}, des .css et des .js (lus dans l'ordre alphabétique), avant/<nom>.webp ou .png
import base64, glob, html, json, os, re, struct, sys

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TYPES = {'woff2': 'font/woff2', 'webp': 'image/webp', 'png': 'image/png', 'jpg': 'image/jpeg', 'svg': 'image/svg+xml'}


def lire(p):
    return open(p, encoding='utf-8').read()


def data(p):
    return f"data:{TYPES[p.rsplit('.', 1)[1]]};base64,{base64.b64encode(open(p, 'rb').read()).decode()}"


def taille(p):
    """Largeur et hauteur d'une image webp ou png."""
    b = open(p, 'rb').read(40)
    if b[:4] == b'\x89PNG':
        return struct.unpack('>II', b[16:24])
    k = b[12:16]
    if k == b'VP8X':
        return 1 + int.from_bytes(b[24:27], 'little'), 1 + int.from_bytes(b[27:30], 'little')
    if k == b'VP8L':
        n = int.from_bytes(b[21:25], 'little')
        return 1 + (n & 0x3FFF), 1 + (n >> 14 & 0x3FFF)
    if k == b'VP8 ':
        w, h = struct.unpack('<HH', b[26:30])
        return w & 0x3FFF, h & 0x3FFF
    sys.exit(f'{p} : image webp ou png attendue')


def style(p):
    d = os.path.dirname(p)
    s = re.sub(r'url\((?!["\']?(?:data:|#))["\']?([^)"\']+)["\']?\)', lambda m: f'url({data(os.path.join(d, m.group(1)))})', lire(p))
    return f'<style>/* {os.path.basename(p)} */\n{s}</style>'


def script(p):
    t = lire(p)
    assert '</script' not in t.lower(), p
    return f'<script>/* {os.path.basename(p)} */\n{t}</script>'


def main(nom):
    E, S = os.path.join(R, 'ecrans', nom), os.path.join(R, 'socle')
    if not os.path.exists(os.path.join(E, 'page.json')):
        sys.exit(f'il manque {E}/page.json : {{"titre": "…", "recherche": "Maquette … (600 signes au plus)"}}')
    P = json.loads(lire(os.path.join(E, 'page.json')))
    assert len(P['recherche']) < 600, 'recherche : 600 signes au plus'
    styles = [style(os.path.join(S, f)) for f in ('page.css', 'appli.css')] + [style(f) for f in sorted(glob.glob(E + '/*.css'))]
    photos = []
    for f in sorted(glob.glob(E + '/avant/*.webp') + glob.glob(E + '/avant/*.png')):
        w, h = taille(f)
        q = os.path.basename(f).rsplit('.', 1)[0]
        # la photo a toute la largeur ; sans son menu du bas (65 px sur 390), qui reste fixe
        photos.append(f'#avant[data-q="{q}"]{{--photo:url({data(f)});--forme:{w}/{h - w * 65 / 390:.0f}}}#avant.sans-menu[data-q="{q}"]{{--forme:{w}/{h}}}')
    if photos:
        styles.append('<style>/* les photos de l’appli d’aujourd’hui */\n' + '\n'.join(photos) + '</style>')
    locaux = sorted(glob.glob(E + '/*.js'), key=lambda f: (os.path.basename(f) != 'icones.js', f))
    js = [os.path.join(S, 'ico.js')] + [f for f in locaux if os.path.basename(f) == 'icones.js'] + [os.path.join(S, 'appli.js')] + [f for f in locaux if os.path.basename(f) != 'icones.js'] + [os.path.join(S, 'page.js')]
    h = lire(os.path.join(S, 'index.html'))
    for k, v in {'titre': html.escape(P['titre']), 'recherche': html.escape(P['recherche']), 'styles': '\n'.join(styles), 'scripts': '\n'.join(map(script, js))}.items():
        h = h.replace('{{' + k + '}}', v)
    assert not re.search(r'(src|href)="(?!data:)', h), 'un fichier est resté dehors'
    o = os.path.join(E, 'index.html')
    open(o, 'w', encoding='utf-8').write(h)
    print(o, f'{os.path.getsize(o) / 1024:.0f} Ko')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__ or 'python3 outils/construire.py <écran>')
    main(sys.argv[1])
