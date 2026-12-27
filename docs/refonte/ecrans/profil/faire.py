"""Le visage du personnage de l'accueil (valides/1-accueil.html), en image fixe : mêmes formes, même lumière.
On ne redessine rien : ce fichier recopie les morceaux utiles.
python3 docs/refonte/ecrans/profil/faire.py   (puis outils/construire.py profil)"""
import pathlib
ici = pathlib.Path(__file__).parent
s = (ici.parent.parent / 'valides/1-accueil.html').read_text()


def entre(a, b, dedans=0):
    assert s.count(a) == 1, (a, s.count(a))
    i = s.index(a)
    return s[i:s.index(b, i) + dedans]


def change(t, a, b):
    assert t.count(a) == 1, (a, t.count(a))
    return t.replace(a, b)


trois = entre('<script>/* three.min.js */', '</script>').split('*/', 1)[1]
(ici / 'a-1-trois.js').write_text(trois.strip() + '\n')
corps = entre('const COUCHE=60*PI/180', '/* ---------- comment le corps')
(ici / 'a-2-joueur.js').write_text("""/* Fait par faire.py à partir de l'accueil validé : ne pas modifier ici. */
(function(){
PF.lerp=(a,b,t)=>a+(b-a)*t;PF.clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));PF.smooth=(a,b,x)=>{const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)};
const T=window.TROIS,{lerp,clamp,smooth}=PF,PI=Math.PI,TAU=PI*2,hyp=Math.hypot;
""" + corps + (ici / 'scene.txt').read_text() + '})();\n')
