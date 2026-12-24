"""Le personnage de l'accueil (valides/1-accueil.html), tout seul sur sa pelouse : mêmes formes, même lumière, même herbe.
On ne redessine rien : ce fichier recopie les morceaux utiles, et sépare seulement la barbe de la coupe, pour choisir l'une sans l'autre.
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
corps = entre('const COUCHE=60*PI/180', "/* la pelouse qu'on tond")
corps = change(corps, 'else if(f===2)barbe(); /* crâne rasé et barbe */', 'else if(f===2)cale(.020,MELE(o.peau,o.ch,.40)); /* crâne rasé */')
corps = change(corps, '.048]]);barbe()} /* court et barbe */', '.048]])} /* très court */')
corps = change(corps, 'const barbe=()=>', '''const levre=()=>{for(const g of[-1,1])tet(H(g*.010,-.040,PEAU(.010,-.040)+.003),H(g*.056,-.054,PEAU(.056,-.054)),.0165,.0105,c,1,1,0)};
  /* la barbe, choisie à part : 1 naissante, 2 moustache, 3 bouc, 4 complète */
  const pousse=()=>{const b=o.ba;if(b===4)barbe();else if(b===2)levre();else if(b===3){levre();tet(H(-.018,-.128,PEAU(.018,-.128)-.020),H(.018,-.128,PEAU(.018,-.128)-.020),.040,.040,c,1,1,.5)}
   else if(b===1){const v=.036,q=H(0,-.050-.93*v,.014+.36*v),e=Math.sqrt(v*v+.0346-2*v*.046)-.004;tet(q,q,e,e,MELE(o.peau,o.ch,.38),1,1,.5)}};
  const barbe=()=>''')
i = corps.rindex('/* très court */') + len('/* très court */')
corps = corps[:i] + '\n  pousse();' + corps[i:]
sol = entre('/* ---------- le sol : tonte', "/* ---------- l'arrosage", 0) if s.count("/* ---------- l'arrosage") == 1 else entre('/* ---------- le sol : tonte', '#include <colorspace_fragment>\n}`;', len('#include <colorspace_fragment>\n}`;'))
sol = change(sol, '${PRE}', 'float herbe(vec2 P){return 1.;}vec2 haute(vec2 P,vec2 pas,float g,float aa,float ve){return vec2(0.);}vec2 fleurs(vec2 P,float aa,float ve){return vec2(0.);}')
sol = change(sol, '${PF.tonte.L.toFixed(4)}', '5.4286')
balle = entre('function ballon(){', 'R.sc.add(m,b)}', len('R.sc.add(m,b)}'))
(ici / 'a-2-joueur.js').write_text("""/* Fait par faire.py à partir de l'accueil validé : ne pas modifier ici. */
(function(){
PF.lerp=(a,b,t)=>a+(b-a)*t;PF.clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));PF.smooth=(a,b,x)=>{const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)};
const T=window.TROIS,{lerp,clamp,smooth}=PF,PI=Math.PI,TAU=PI*2,hyp=Math.hypot;
""" + corps + sol + '\n' + balle + '\n' + (ici / "scene.txt").read_text() + '})();\n')
