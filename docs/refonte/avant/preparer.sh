#!/usr/bin/env bash
# preparer.sh : fait une copie de l'appli dans /tmp/refonte/appli, prête à être photographiée. Le dépôt, lui, ne change jamais.
# Usage, depuis la racine du dépôt : bash docs/refonte/avant/preparer.sh
set -euo pipefail
ICI="$(cd "$(dirname "$0")" && pwd)"
DEPOT="$(cd "$ICI/../../.." && pwd)"
COPIE="${COPIE:-/tmp/refonte/appli}"
command -v flutter >/dev/null || { echo "Flutter manque. Voir LISEZ-MOI.md, « Installer Flutter »."; exit 1; }
[ -f /usr/share/fonts/truetype/noto/NotoColorEmoji.ttf ] || echo "Les emojis manqueront sur les photos : apt-get install -y fonts-noto-color-emoji"
mkdir -p "$COPIE"
tar -C "$DEPOT" --exclude=./.git --exclude=./build --exclude=./docs --exclude=./graphify-out -cf - . | tar -C "$COPIE" -xf -
# Dans un essai, Flutter ne trouve ni Roboto ni les emojis tout seul : on les nomme, dans la copie seulement.
python3 - "$COPIE" <<'PY'
import re, sys
r = sys.argv[1]
for f, a, b in [('lib/core/theme/app_theme.dart', r'const TextStyle\((?=fontSize: 15, fontWeight: FontWeight\.w500\)|fontWeight: FontWeight\.w500\))', "const TextStyle(fontFamily: 'Roboto', "),
                ('lib/core/widgets/match_contribution_icons.dart', r'const TextStyle\(height: 1\)', "const TextStyle(height: 1, fontFamily: 'Emoji')")]:
    p = f'{r}/{f}'
    t, n = re.subn(a, b, open(p, encoding='utf-8').read())
    open(p, 'w', encoding='utf-8').write(t)
    print(f, ':', n, 'endroits')
PY
mkdir -p "$COPIE/test/photos"
cp "$DEPOT"/test/architecture/nouveau_design/*.dart "$COPIE/test/photos/"
for f in "$DEPOT"/docs/refonte/ecrans/*/photos/*.dart.txt; do [ -e "$f" ] && cp "$f" "$COPIE/test/photos/$(basename "${f%.txt}")"; done
(cd "$COPIE" && flutter pub get >/dev/null)
echo "Prêt : cd $COPIE && SORTIE=/tmp/refonte/avant NOUVEAU=0 flutter test --no-pub test/photos/photo_connexion_test.dart"
