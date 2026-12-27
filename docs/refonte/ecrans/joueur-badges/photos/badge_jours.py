# badge_jours.py : met les photos du badge des jours dans a-emblemes.js, sans toucher aux autres. À lancer depuis ecrans/joueur-badges
import base64, io, re
from PIL import Image
t = open('a-emblemes.js', encoding='utf-8').read()
for k in ['j10', 'j20', 'p-j10', 'p-j20', 'p-j50', 'p-j100']:
    o = io.BytesIO(); Image.open(f'/tmp/refonte/avant/embleme-{k}.png').save(o, 'WEBP', lossless=True)
    t = re.sub(rf",?\n?\s*'{k}':'[^']*'", '', t)
    i = t.rindex('}'); t = t[:i].rstrip().rstrip(',') + f",\n'{k}':'data:image/webp;base64,{base64.b64encode(o.getvalue()).decode()}'\n" + t[i:]
open('a-emblemes.js', 'w', encoding='utf-8').write(t)
