# polices_appli.py : fabrique, à partir des maquettes, les deux polices du nouveau design de l'appli.
#   assets/fonts/NuitIcones.ttf + lib/core/nuit/nuit_icones.dart : toutes les icônes dessinées dans les maquettes
#   assets/fonts/SofiaSansCondensed-*.ttf : l'écriture, en trois épaisseurs
# Usage, à la racine : pip install fonttools brotli && python3 docs/refonte/outils/polices_appli.py
import glob, json, re
from fontTools.fontBuilder import FontBuilder
from fontTools.misc.transform import Transform
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

FICHIERS = ['docs/refonte/socle/ico.js',
            *sorted(glob.glob('docs/refonte/ecrans/*/icones.js')),
            *sorted(glob.glob('docs/refonte/sources/*/ico.js'))]


def nom_dart(n):
    m = re.split(r'[-_]', n)
    s = m[0] + ''.join(x.capitalize() for x in m[1:])
    return {'switch': 'echange'}.get(s, s)


L = {}
for f in FICHIERS:
    for n, d in re.findall(r'"?([\w-]+)"?\s*:\s*"([Mm][^"]+)"', open(f, encoding='utf-8').read()):
        k = nom_dart(n)
        i = 2
        while k in L and L[k] != d:
            k = f'{nom_dart(n)}{i}'
            i += 1
        L[k] = d

glyphes = ['.notdef', 'space', *L]
fb = FontBuilder(960, isTTF=True)
fb.setupGlyphOrder(glyphes)
fb.setupCharacterMap({32: 'space', **{0xE000 + i: k for i, k in enumerate(L)}})
vide = TTGlyphPen(None).glyph()
G = {'.notdef': vide, 'space': vide}
for k, d in L.items():
    p = TTGlyphPen(None)
    # le dessin va de -960 (haut) à 0 (bas) : on le retourne pour qu'il monte à partir de la ligne
    parse_path(d, TransformPen(Cu2QuPen(p, 0.5, reverse_direction=True), Transform(1, 0, 0, -1, 0, 0)))
    G[k] = p.glyph()
fb.setupGlyf(G)
# la marge de gauche doit être celle du dessin, sinon l'icône est décalée
for g in G.values():
    g.recalcBounds(fb.font['glyf'])
fb.setupHorizontalMetrics({g: (960, G[g].xMin) for g in glyphes})
fb.setupHorizontalHeader(ascent=960, descent=0)
fb.setupNameTable({'familyName': 'NuitIcones', 'styleName': 'Regular'})
fb.setupOS2(sTypoAscender=960, sTypoDescender=0, usWinAscent=960, usWinDescent=0)
fb.setupPost()
fb.save('assets/fonts/NuitIcones.ttf')

with open('lib/core/nuit/nuit_icones.dart', 'w', encoding='utf-8') as o:
    o.write("import 'package:flutter/widgets.dart';\n\n"
            "/// Les icônes des maquettes (Material Symbols, arrondies et pleines).\n"
            "/// Fichier fabriqué par `docs/refonte/outils/polices_appli.py`.\n"
            "abstract final class NuitIcones {\n  static const _f = 'NuitIcones';\n\n")
    for i, k in enumerate(L):
        o.write(f"  static const {k} = IconData(0x{0xE000 + i:x}, fontFamily: _f);\n")
    o.write('}\n')



def sofia(poids):
    return instantiateVariableFont(TTFont('docs/refonte/socle/f/sofia.woff2'), {'wght': poids})


def petites_lettres(f, grasse, taille=.66):
    """« 1ʳᵉ mi-temps », « 31ᵉ minute » : l'écriture n'a pas ces deux lettres. On prend r et e, en plus petit et en
    haut. [grasse] : la même écriture, plus épaisse, pour que le trait ne paraisse pas maigre une fois réduit."""
    haut = f['OS/2'].sCapHeight - f['OS/2'].sxHeight * taille
    for lettre, code in [('r', 0x2B3), ('e', 0x1D49)]:
        nom = f'uni{code:04X}'
        p = TTGlyphPen(None)
        grasse.getGlyphSet()[lettre].draw(TransformPen(p, Transform(taille, 0, 0, taille, 0, haut)))
        g = f['glyf'][nom] = p.glyph()
        g.recalcBounds(f['glyf'])
        f['hmtx'][nom] = (round(grasse['hmtx'][lettre][0] * taille), g.xMin)
        for table in f['cmap'].tables:
            if table.isUnicode():
                table.cmap[code] = nom


def trait_insecable(f):
    """« e-mail », « ouvre-le » : le trait d'union qui ne se coupe pas a le dessin de l'autre."""
    for table in f['cmap'].tables:
        if table.isUnicode():
            table.cmap[0x2011] = table.cmap[0x2D]


for nom, w in [('Regular', 400), ('Medium', 500), ('SemiBold', 600)]:
    f = sofia(w)
    petites_lettres(f, sofia(w * 1.5))
    trait_insecable(f)
    f.flavor = None
    f['OS/2'].usWeightClass = w
    f.save(f'assets/fonts/SofiaSansCondensed-{nom}.ttf')
print(len(L), 'icônes')
