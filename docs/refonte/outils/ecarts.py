# python3 docs/refonte/outils/ecarts.py <dossier maquettes> <dossier appli> id[=photo]… : ce qui diffère entre la maquette et l'appli
import sys, json, re, difflib, os
RACINE = os.path.abspath(os.path.dirname(__file__) + '/../../..')
M, A, *noms = sys.argv[1:]
seuil = 1.6; BAS = 2500
def norme(t): return re.sub(r'\s+', ' ', t.replace('\u00a0', ' ').replace('\u202f', ' ').replace('\u200b', '').replace("'", '’')).strip()
def coul(a, b): return abs(a[3] - b[3]) <= .06 and (all(abs(x - y) <= 7 for x, y in zip(a[:3], b[:3])) or a[3] * b[3] < .004)
def nomico():
    d = {}
    for l in open(RACINE + '/lib/core/nuit/nuit_icones.dart', encoding='utf-8'):
        m = re.search(r'const (\w+) = IconData\((0x[0-9a-f]+)', l)
        if m: d.setdefault(int(m.group(2), 16), m.group(1).lower())
    return d
ICO = nomico()
def alias():
    # deux noms pour un même dessin dans les maquettes
    import glob; R = RACINE + '/docs/refonte/'; g = {}
    for f in [R + 'socle/ico.js', *glob.glob(R + 'ecrans/*/icones.js')]:
        for n, d in re.findall(r'"([^"]+)": "([^"]+)"', open(f, encoding='utf-8').read()): g.setdefault(d, set()).add(n.replace('_', '').lower())
    return {n: v for v in g.values() for n in v}
MEMES = alias()
def colle(T):
    # deux morceaux d'une même phrase, écrits à la suite, n'en font qu'un
    l = []
    for t in sorted(T, key=lambda t: (round(t['y']), t['x'])):
        p = l[-1] if l else None
        if p and abs(p['y'] - t['y']) < .7 and p['n'] <= 1 and t['n'] <= 1 and abs(p['fs'] - t['fs']) < .3 and p['fw'] == t['fw'] and coul(p['c'], t['c']) and -1 <= t['x'] - p['d'] <= 4.6:
            l[-1] = dict(p, t=norme(p['t']) + (' ' if t['x'] - p['d'] > 1.4 or p['t'][-1:].isspace() or t['t'][:1].isspace() else '') + norme(t['t']), d=t['d'])
        else: l.append(dict(t))
    return l
SOUS = float(os.environ.get('SOUS', 0))  # ne compare que ce qui est plus bas que ce point de la maquette
SAUF = tuple(x for x in os.environ.get('SAUF', '').split(',') if x)  # fonds à ne pas chercher
def rapport(m, a):
    if SOUS or SAUF:
        m = {k: [x for x in l if x['y'] >= SOUS and not (k == 'fonds' and str(x.get('q', '')).split(' ')[0] in SAUF)] for k, l in m.items()}
    m, a = dict(m, textes=colle(m['textes'])), dict(a, textes=colle(a['textes']))
    # sans photo, l'appli montre une silhouette à la place des initiales (décision de Samih) : elle n'est pas relevée ici
    ronds = [f for f in m['fonds'] if str(f.get('q', '')).split(' ')[0] in ('.av', '.pav', '.jav', '.pion') and abs(f['l'] - f['h']) < 1.5]
    m = dict(m, fonds=[f for f in m['fonds'] if f not in ronds],
             textes=[t for t in m['textes'] if not (re.fullmatch(r'[A-ZÀ-Ý]{1,3}', norme(t['t'])) and any(f['x'] - 1 <= t['x'] and t['d'] <= f['x'] + f['l'] + 1 and f['y'] <= t['y'] <= f['y'] + f['h'] for f in ronds))])
    # le menu du bas se compare à part : il ne suit pas la page
    out = []
    if BAS:
        def coupe(r, bas): return {k: [x for x in l if (x['y'] > BAS and not (k == 'fonds' and x['h'] > 2500)) == bas] for k, l in r.items()}
        if any(x['y'] > BAS for x in m['textes'] + m['fonds']): return rapport2(coupe(m, 0), coupe(a, 0)) + ['menu du bas : ' + x for x in rapport2(coupe(m, 1), coupe(a, 1))]
    return rapport2(m, a)
def rapport2(m, a):
    out = []; dy = 0
    T = sorted(m['textes'], key=lambda t: (t['y'], t['x'])); U = sorted(a['textes'], key=lambda t: (t['y'], t['x'])); pris = set(); seuls = []
    paires = []
    for t in T:
        c = [(abs(u['y'] - dy - t['y']) + abs(u['x'] - t['x']) * .3, i) for i, u in enumerate(U) if i not in pris and norme(u['t']) == norme(t['t'])]
        if not c: seuls.append(t); continue
        i = min(c)[1]; pris.add(i); u = U[i]; paires.append((t, u)); dy = u['y'] - t['y']
    # ceux dont les mots ont un peu changé
    for t in list(seuls):
        c = [(difflib.SequenceMatcher(None, norme(t['t']), norme(u['t'])).ratio(), i) for i, u in enumerate(U) if i not in pris and abs(u['fs'] - t['fs']) < 5]
        if c and max(c)[0] > .6: i = max(c)[1]; pris.add(i); seuls.remove(t); paires.append((t, U[i])); out.append((t['y'], f"MOTS  « {norme(t['t'])} » → « {norme(U[i]['t'])} »"))
    paires.sort(key=lambda p: (p[0]['y'], p[0]['x'])); dy = 0
    for t, u in paires:
        e = []
        if abs(t['fs'] - u['fs']) > .6: e.append(f"taille {t['fs']}→{u['fs']}")
        if abs(t['fw'] - u['fw']) > 50: e.append(f"graisse {t['fw']}→{u['fw']}")
        if not coul(t['c'], u['c']): e.append(f"couleur {t['c']}→{u['c']}")
        if min(abs(t['x'] - u['x']), abs(t['d'] - u['d']), abs((t['x'] + t['d'] - u['x'] - u['d']) / 2)) > seuil: e.append(f"x {t['x']}…{t['d']}→{u['x']}…{u['d']}")
        if t['n'] and u['n'] and t['n'] != u['n']: e.append(f"lignes {t['n']}→{u['n']}")
        d = u['y'] - t['y']
        if abs(d - dy) > seuil: e.append(f"hauteur {d - dy:+.1f} (cumul {d:+.1f})"); dy = d
        if t['n'] and u['n'] and t['n'] != u['n']: dy += (u['y2'] - u['y']) - (t['y2'] - t['y'])
        if e: out.append((t['y'], f"« {norme(t['t'])[:44]} » " + ', '.join(e)))
    for t in seuls: out.append((t['y'], f"MANQUE dans l'appli : « {norme(t['t'])[:80]} » (y{t['y']} fs{t['fs']})"))
    for i, u in enumerate(U):
        if i not in pris: out.append((u['y'], f"EN PLUS dans l'appli : « {norme(u['t'])[:80]} » (y{u['y']} fs{u['fs']})"))
    # décalage vertical à un endroit donné : celui du texte le plus proche au-dessus
    P = sorted((t['y'], u['y'] - t['y']) for t, u in paires)
    def dec(y):
        b = [d for (h, d) in P if h <= y + 14]; n = [d for (h, d) in P if h > y + 14][:1]
        return (b[-1:] + n) or [0]
    def proche(l, x, f):
        c = [(min(f(x, v, d) for d in dec(x['y'])), i) for i, v in enumerate(l) if v is not None]
        return min(c) if c else (1e9, -1)
    I = [dict(i, nom=ICO.get(i['code'], hex(i['code']))) for i in a['icones']]
    for i in sorted(m['icones'], key=lambda i: i['y']):
        q, k = proche(I, i, lambda x, v, d: abs(x['x'] - v['x']) + abs(x['y'] + d - v['y']))
        nom = i['nom'].replace('_', '').lower()
        if q > 26: out.append((i['y'], f"ICÔNE manque : {i['nom']} (x{i['x']} y{i['y']} t{i['t']})")); continue
        v = I[k]; I[k] = None; e = []
        if v['nom'] != nom and nom != '?' and v['nom'] not in MEMES.get(nom, ()): e.append(f"dessin {nom}→{v['nom']}")
        if abs(v['t'] - i['t']) > .8: e.append(f"taille {i['t']}→{v['t']}")
        if not coul(i['c'], v['c']): e.append(f"couleur {i['c']}→{v['c']}")
        if q > 3.2: e.append(f"place x{i['x']} y{i['y']}→x{v['x']} y{v['y']}")
        if e: out.append((i['y'], f"ICÔNE {i['nom']} : " + ', '.join(e)))
    for v in I:
        if v: out.append((v['y'], f"ICÔNE en plus : {v['nom']} (x{v['x']} y{v['y']} t{v['t']})"))
    L = list(a['traits'])
    for i in m['traits']:
        q, k = proche(L, i, lambda x, v, d: abs(x['y'] + d - v['y']) + abs(x['l'] - v['l']) * .2 + abs(x['x'] - v['x']) * .2)
        if q > 9: out.append((i['y'], f"TRAIT manque (x{i['x']} y{i['y']} l{i['l']})")); continue
        v = L[k]; L[k] = None
        if not coul(i['c'], v['c']): out.append((i['y'], f"TRAIT couleur {i['c']}→{v['c']}"))
    for v in L:
        if v: out.append((v['y'], f"TRAIT en plus (x{v['x']} y{v['y']} l{v['l']})"))
    F = [f for f in a['fonds'] if f['h'] < 2500]
    def dans(p, i): return p is not i and p['c'] == i['c'] and i['c'][3] > .98 and p['x'] <= i['x'] + .6 and p['y'] <= i['y'] + .6 and p['x'] + p['l'] >= i['x'] + i['l'] - .6 and p['y'] + p['h'] >= i['y'] + i['h'] - .6
    def cache(l, k):
        # une boîte de la même couleur que celle qui l'entoure ne se voit pas
        i = l[k]; deja = [p for p in l[:k] if p['h'] < 2500 and p['x'] <= i['x'] + .6 and p['y'] <= i['y'] + .6 and p['x'] + p['l'] >= i['x'] + i['l'] - .6 and p['y'] + p['h'] >= i['y'] + i['h'] - .6]
        return bool(deja) and dans(deja[-1], i)
    F = [f for k, f in enumerate(F) if not cache(F, k)]
    for k0, i in enumerate(m['fonds']):
        if i['h'] > 2500 or i['c'][3] < .04 or cache(m['fonds'], k0): continue
        q, k = proche(F, i, lambda x, v, d: abs(x['y'] + d - v['y']) * .5 + abs(x['h'] - v['h']) * .5 + abs(x['l'] - v['l']) + abs(x['x'] - v['x']) + (0 if coul(x['c'], v['c']) else 14))
        if q > 24: out.append((i['y'], f"FOND manque {i['q']} (x{i['x']} y{i['y']} {i['l']}×{i['h']} {i['c']})")); continue
        v = F[k]; F[k] = None; e = []
        if not coul(i['c'], v['c']): e.append(f"couleur {i['c']}→{v['c']}")
        if abs(i['l'] - v['l']) > seuil or abs(i['h'] - v['h']) > seuil: e.append(f"{i['l']}×{i['h']}→{v['l']}×{v['h']}")
        if abs(i['x'] - v['x']) > seuil: e.append(f"x{i['x']}→{v['x']}")
        if e: out.append((i['y'], f"FOND {i['q'][:28]} : " + ', '.join(e)))
    return [t for _, t in sorted(out, key=lambda o: o[0])]
for n in noms:
    m, _, a = n.partition('='); a = a or m
    f, g = f'{M}/{m}.json', f'{A}/{a}.json'
    if not os.path.exists(f) or not os.path.exists(g): print(f'### {m} : relevé absent ({f if not os.path.exists(f) else g})'); continue
    r = rapport(json.load(open(f)), json.load(open(g)))
    print(f'### {m} ({a}) : {len(r)}'); print('\n'.join('  ' + x for x in r))
