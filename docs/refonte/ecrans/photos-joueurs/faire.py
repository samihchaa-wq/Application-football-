"""Les écrans validés (valides/), avec les photos des joueurs à la place des initiales. Rien d'autre ne change.
python3 docs/refonte/ecrans/photos-joueurs/faire.py [dossier de sortie]
Chaque page pèse plus de 1 Mo : elles ne sont pas gardées dans le dépôt, on les refait avec cette commande."""
import pathlib, sys
ici = pathlib.Path(__file__).parent
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/refonte/photos-joueurs')
CASE = ('<i class="av" aria-hidden="true">${j.i}</i>', '${PHOTO(j.n,j.i)}')
PION = ('<i class="pion" aria-hidden="true">${J[id].i}</i>', '${PION(id,J[id].i)}')
VOIX = ("""<i class="pion${A.J[n]&&A.J[n].g?' g':''}" aria-hidden="true">${A.J[n]?A.J[n].i:''}</i>""", "${PION(n,A.J[n]?A.J[n].i:'')}")
for nom, changes in {
    '2-fiche-match': [CASE, ('Sans photo, le rond est toujours de la même couleur.', 'La photo de chaque joueur, sans rond ni fond. Sans photo, il garde ses initiales.')],
    '3-live': [CASE, PION, ("Avec une photo, elle prend la place des initiales, comme aujourd'hui.", "La photo de chaque joueur. Ni rond ni fond, sauf pour Thomas Pe., qui a fourni une image avec un fond. Samba et Nassim n'ont pas de photo : ils gardent leurs initiales.")],
    '4-compte-rendu': [CASE, PION, VOIX],
}.items():
    s = (ici.parent.parent / f'valides/{nom}.html').read_text()
    changes = changes + [
        ('<script>/* fiche.js */', '<script>/* a-visages.js */\n' + (ici / 'a-visages.js').read_text() + "window.PION=(n,i)=>PHOTO(n,i).replace('class=\"av','aria-hidden=\"true\" class=\"pion');\n</script>\n<script>/* fiche.js */"),
        ('</head>', '<style>\n' + (ici / 'photos.css').read_text() + '</style>\n</head>')]
    for a, b in changes:
        assert s.count(a) == 1, (nom, a, s.count(a))
        s = s.replace(a, b)
    (out / nom).mkdir(parents=True, exist_ok=True)
    (out / nom / 'index.html').write_text(s)
    print(out / nom / 'index.html', len(s) // 1024, 'Ko')
