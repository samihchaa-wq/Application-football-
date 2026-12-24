"""L'appli entière : toutes les maquettes réunies, chaque bouton ouvre le vrai écran suivant.
python3 docs/refonte/ecrans/appli/faire.py <dossier de sortie> [ecrans.json]
Sortie : index.html (la coque) et e/<page>.html. Trop lourd pour le dépôt (environ 15 Mo) : on le refait avec cette commande.
ecrans.json : les situations de chaque maquette, dans l’ordre de leur liste."""
import json, pathlib, re, subprocess, sys
ici = pathlib.Path(__file__).parent
R = ici.parent.parent
out = pathlib.Path(sys.argv[1])
(out / 'e').mkdir(parents=True, exist_ok=True)
subprocess.run([sys.executable, str(R / 'ecrans/photos-joueurs/faire.py'), str(out / 'tmp')], check=True, stdout=subprocess.DEVNULL)
PAGES = {'accueil': R / 'valides/1-accueil.html', 'fiche': out / 'tmp/2-fiche-match/index.html', 'live': out / 'tmp/3-live/index.html',
         'compte-rendu': out / 'tmp/4-compte-rendu/index.html', 'compo': R / 'valides/5-composition.html'}
for d in sorted((R / 'ecrans').iterdir()):
    if (d / 'page.json').exists() and d.name != 'composants':
        PAGES[d.name] = d / 'index.html'


def un(s, a, b, nom):
    assert s.count(a) >= 1, (nom, a)
    return s.replace(a, b)


for nom, f in PAGES.items():
    s = f.read_text()
    # l'appli d'aujourd'hui (avant / après) ne sert pas ici
    s = re.sub(r'(#avant\[[^{}]*\{[^{}]*?)url\(data:image/(?:webp|png);base64,[^)]*\)', r'\1none', s)
    # partout le même match : dimanche 10 janvier contre AS Montcornu, et « toi », c'est Karim
    if nom in ('live', 'compo'):
        i = s.index('/* cas.js */')
        c = s[i:]
        for a, b in (("EUX='FC Pont-Merlan'", "EUX='AS Montcornu'"), ("'3 janvier','2027','10h00'", "'10 janvier','2027','10h00'"), ('Championnat · J11', 'Championnat · J12')):
            c = un(c, a, b, nom)
        c = c.replace('Dimanche<br>3 janvier', 'Dimanche<br>10 janvier').replace('6 janvier', '13 janvier')
        c = c.replace("d:'Dimanche 20 décembre',comp:'Championnat · J10',a:'US Carvannes',s:'2 – 2',b:NOUS,r:'nul',ad:'Stade Émile-Roux, 12 route du Moulin'", "d:'Dimanche 3 janvier',comp:'Championnat · J11',a:NOUS,s:'3 – 1',b:'FC Pont-Merlan',r:'gagne',ad:ADR")
        s = s[:i] + c
    if nom in ('live', 'compo', 'compte-rendu'):
        i = s.index('/* cas.js */')
        s = s[:i] + s[i:].replace("['Nassim','NA'", "['Karim','KA'").replace('Nassim', 'Karim')
    if nom in ('live', 'compo'):
        s = un(s, "'1 – 1','nul'),L('22 mars 2026','3 – 0','gagne'),L('5 octobre 2025','2 – 4','perdu')", "'3 – 1','gagne'),L('22 mars 2026','4 – 1','gagne'),L('5 octobre 2025','0 – 0','nul')", nom)
    if nom == 'calendrier':
        s = un(s, "rep:{6:'present'}", "rep:{6:'present',...(PF.rep?{5:PF.rep}:{})}", nom)
    if nom == 'accueil':
        # le même écusson que sur les autres écrans
        ecu = lambda x: re.search(r'const ecu=PF\.ecu=\(\)=>`.*?`;', x).group(0)
        s = s.replace(ecu(s), ecu(PAGES['compo'].read_text()))
        s = un(s, 'const TOI={', 'const TOI=window.TOI={', nom)
    if nom == 'profil':
        s = un(s, 'E.a=E.b;PF.page(profil,-1)', 'E.a=E.b;PF.avatarGarde(E.a);PF.page(profil,-1)', nom)
        s = un(s, 'a:{...LUI},b:{...plus.a||LUI}', 'a:{...LUI,...PF.mien},b:{...plus.a||LUI,...PF.mien}', nom)
    plus = {'live': "PF.ailleurs=['compo']", 'compo': "PF.ailleurs=['prono','live']", 'fiche': "PF.ailleurs=['compo','prono','live']", 'pronos-vote': 'PF.pronos=1'}.get(nom, '')
    s = un(s, '</head>', '<style>\n' + (ici / 'pont.css').read_text() + '</style>\n</head>', nom)
    # tout ce qui dépend de la maquette est là quand le pont se branche, et rien n'a encore démarré
    a = '<script>PF.start()</script>'
    assert s.count(a) == 1, nom
    s = s.replace(a, '<script>' + plus + ';\n' + (ici / 'pont.js').read_text() + '</script>\n' + a)
    (out / 'e' / f'{nom}.html').write_text(s)
E_ = json.loads((ici / 'ecrans.json').read_text())
manque = [n for n in PAGES if n not in E_]
assert not manque, manque
h = (ici / 'coque.html').read_text().replace('/*ECRANS*/', json.dumps(E_, ensure_ascii=False, separators=(',', ':')))
css = (R / 'socle/page.css').read_text()
import base64
fonts = ''.join(m.replace(u, 'data:font/woff2;base64,' + base64.b64encode((R / 'socle' / u).read_bytes()).decode()) for m, u in re.findall(r'(@font-face\{[^}]*url\((f/(?:sofia|barlow400|barlow500)\.woff2)\)[^}]*\})', css))
h = h.replace('/*ECRITURES*/', fonts)
(out / 'index.html').write_text(h)
for f in sorted((out / 'e').iterdir()) + [out / 'index.html']:
    print(f.name, f.stat().st_size // 1024, 'Ko')
