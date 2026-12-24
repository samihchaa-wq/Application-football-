"""Le live validé (valides/3-live.html), avec les photos des joueurs à la place des initiales. Rien d'autre ne change.
python3 docs/refonte/ecrans/live-photos/faire.py [sortie] : la page pèse 1,3 Mo, elle n'est pas gardée dans le dépôt."""
import pathlib, sys
ici = pathlib.Path(__file__).parent
s = (ici.parent.parent / 'valides/3-live.html').read_text()
def une(a, b):
    global s
    assert s.count(a) == 1, (a, s.count(a))
    s = s.replace(a, b)
une('<script>/* fiche.js */', '<script>/* a-visages.js */\n' + (ici / 'a-visages.js').read_text() + '</script>\n<script>/* fiche.js */')
une('<i class="av" aria-hidden="true">${j.i}</i>', '${PHOTO(j.n,j.i)}')
une('<i class="pion" aria-hidden="true">${J[id].i}</i>', "${PHOTO(id,J[id].i).replace('class=\"av','aria-hidden=\"true\" class=\"pion')}")
une('.gb .pion{background:var(--g1);color:var(--g2)}', '.gb .pion{background:var(--g1);color:var(--g2)}\n.pion.ph svg,.av.ph svg{display:block;width:100%;height:100%;border-radius:50%}')
une('"Avec une photo, elle prend la place des initiales, comme aujourd\'hui."', '"La photo de chaque joueur. Samba et Nassim n\'en ont pas : ils gardent leurs initiales."')
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/refonte/live-photos/index.html')
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(s)
print(out, len(s) // 1024, 'Ko')
