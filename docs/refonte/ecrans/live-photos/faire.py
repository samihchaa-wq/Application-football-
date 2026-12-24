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
une('.gb .pion{background:var(--g1);color:var(--g2)}', '.gb .pion{background:var(--g1);color:var(--g2)}\n/* la photo : découpée, sans rond ni fond. Le joueur choisi, visé ou prévu se voit à un contour blanc qui suit sa silhouette, et à son nom */\n.pion.ph,.av.ph{background:none!important;border-radius:0}\n.stage .pion.ph:not(.fo){box-shadow:none!important}\n.pion.ph svg,.av.ph svg{display:block;width:100%;height:100%;filter:drop-shadow(0 0 .7px rgba(255,255,255,.75))}\n.ter .pion.ph:not(.fo) svg{filter:drop-shadow(0 1px 1.5px rgba(0,0,0,.6))}\n.pion.fo,.av.fo{border-radius:50%}.fo svg{border-radius:50%;filter:none!important}\n.jt[aria-pressed=true] .pion.ph:not(.fo) svg,.ter.vise .jt .pion.ph:not(.fo) svg,.jt.prevu .pion.ph:not(.fo) svg{filter:drop-shadow(1.2px 0 0 #fff) drop-shadow(-1.2px 0 0 #fff) drop-shadow(0 -1.2px 0 #fff)}\n.jt.prevu .pion.ph:not(.fo)::after{display:none}\n.jt.prevu .et{outline:2px dashed #fff;outline-offset:1px}\n')
une('"Avec une photo, elle prend la place des initiales, comme aujourd\'hui."', '"La photo de chaque joueur. Ni rond ni fond, sauf pour Thomas Pe., qui a fourni une image avec un fond. Samba et Nassim n\'ont pas de photo : ils gardent leurs initiales."')
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/refonte/live-photos/index.html')
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(s)
print(out, len(s) // 1024, 'Ko')
