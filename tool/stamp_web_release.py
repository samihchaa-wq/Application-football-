#!/usr/bin/env python3
"""Version critical Web shell scripts inside the built deployment artifact."""

from __future__ import annotations

import hashlib
import json
import os
import re
from pathlib import Path
from urllib.parse import quote

INDEX_PATH = Path(os.environ.get("WEB_INDEX_PATH", "build/web/index.html"))
BOOTSTRAP_PATH = Path(
    os.environ.get("WEB_BOOTSTRAP_PATH", "build/web/flutter_bootstrap.js")
)
WEB_VERSION = os.environ.get("WEB_VERSION", "").strip()

# Adresse du programme principal dans la configuration générée par Flutter.
MAIN_JS_REFERENCE = '"mainJsPath":"main.dart.js"'


def encode_version(version: str) -> str:
    """Encode comme `encodeURIComponent` en JavaScript (web/sw.js)."""
    return quote(version, safe="-_.!~*'()")


CANVASKIT_DIR = Path(os.environ.get("WEB_CANVASKIT_DIR", "build/web/canvaskit"))
LOADER_CALL = "_flutter.loader.load();"


def stamp_canvaskit(prefix: str) -> None:
    """Donne au moteur graphique (2 Mo) une adresse propre à son contenu.

    L'adresse `canvaskit/…` ne change pas quand Flutter est mis à jour : on ne
    pouvait donc pas la garder longtemps dans le navigateur. Le dossier prend
    un nom tiré du contenu (`canvaskit-<empreinte>`) et le chargeur est
    pointé dessus ; le serveur peut alors le servir « pour toujours »
    (`immutable`, voir _headers) sans risque de moteur périmé.
    """
    if not CANVASKIT_DIR.is_dir():
        print(f"Moteur graphique absent ({CANVASKIT_DIR}) : adresse non versionnée.")
        return
    digest = hashlib.sha256()
    for path in sorted(CANVASKIT_DIR.rglob("*")):
        if path.is_file():
            digest.update(path.relative_to(CANVASKIT_DIR).as_posix().encode())
            digest.update(path.read_bytes())
    target = CANVASKIT_DIR.with_name(f"canvaskit-{digest.hexdigest()[:12]}")
    script = BOOTSTRAP_PATH.read_text(encoding="utf-8")
    if script.count(LOADER_CALL) != 1:
        raise SystemExit(
            f"Appel du chargeur introuvable ou ambigu dans {BOOTSTRAP_PATH}: {LOADER_CALL}"
        )
    CANVASKIT_DIR.rename(target)
    base = f"{prefix}{target.name}/"
    stamped = f'_flutter.loader.load({{ config: {{ canvasKitBaseUrl: "{base}" }} }});'
    BOOTSTRAP_PATH.write_text(script.replace(LOADER_CALL, stamped, 1), encoding="utf-8")
    print(f"Moteur graphique versionné : {base}")


BASE_HREF_PATTERN = re.compile(r'<base href="([^"]*)">')


def absolute_prefix(html: str) -> str:
    """Préfixe absolu des fichiers du site, tiré de `<base href>`.

    Sur un lien direct (`/auth/sign-in`), une adresse relative dépend de la
    bonne lecture de `<base>` par chaque outil ; une adresse absolue ne
    dépend de rien. Sans base absolue (fichier source non construit), les
    adresses restent relatives.
    """
    match = BASE_HREF_PATTERN.search(html)
    base = match.group(1) if match else ""
    if base.startswith("/") and base.endswith("/") and not base.startswith("//"):
        return base
    return ""


def stamp_index() -> None:
    html = INDEX_PATH.read_text(encoding="utf-8")
    prefix = absolute_prefix(html)
    replacements = {
        'src="build_version.js"': f'src="{prefix}build_version.js?v={WEB_VERSION}"',
        'src="history_swipe.js"': f'src="{prefix}history_swipe.js"',
        'src="app_shell.js"': f'src="{prefix}app_shell.js?v={WEB_VERSION}"',
    }

    for source, stamped in replacements.items():
        if source not in html:
            raise SystemExit(f"Référence de shell introuvable dans {INDEX_PATH}: {source}")
        html = html.replace(source, stamped, 1)

    # Préchargements : exactement l'adresse demandée ensuite, sinon le fichier
    # serait téléchargé deux fois. Celle des balises <script> ci-dessus pour
    # les trois petits fichiers ; encodée comme encodeURIComponent pour ceux
    # que demandent app_shell.js (flutter_bootstrap.js) et le chargeur Flutter
    # (mainJsPath).
    encoded = encode_version(WEB_VERSION)
    preloads = {
        'href="build_version.js"': f'href="{prefix}build_version.js?v={WEB_VERSION}"',
        'href="history_swipe.js"': f'href="{prefix}history_swipe.js"',
        'href="app_shell.js"': f'href="{prefix}app_shell.js?v={WEB_VERSION}"',
        'href="flutter_bootstrap.js"': f'href="{prefix}flutter_bootstrap.js?v={encoded}"',
        'href="main.dart.js"': f'href="{prefix}main.dart.js?v={encoded}"',
    }
    for source, stamped in preloads.items():
        if html.count(source) != 1:
            raise SystemExit(f"Préchargement introuvable ou ambigu dans {INDEX_PATH}: {source}")
        html = html.replace(source, stamped, 1)

    INDEX_PATH.write_text(html, encoding="utf-8")


FONT_MANIFEST_PATH = Path(
    os.environ.get("WEB_FONT_MANIFEST_PATH", "build/web/assets/FontManifest.json")
)
FONT_MANIFEST_LINK = re.compile(
    r'  <link rel="preload" as="fetch" crossorigin href="assets/FontManifest\.json">\n'
)


def stamp_fonts(prefix: str) -> None:
    """Donne à chaque police une adresse propre à son contenu.

    La police des icônes change dès qu'une version ajoute une icône, sans que
    son adresse change : le téléphone devait donc redemander toutes les polices
    au réseau à chaque ouverture (300 Ko) avant d'afficher l'appli. Avec
    `?v=<empreinte>`, il garde celles qu'il a (web/sw.js) et ne télécharge que
    celles qui ont changé. La page les demande aussi dès son arrivée, sans
    attendre que le programme ait démarré.
    """
    if not FONT_MANIFEST_PATH.is_file():
        print(f"Polices absentes ({FONT_MANIFEST_PATH}) : adresses non versionnées.")
        return
    manifest = json.loads(FONT_MANIFEST_PATH.read_text(encoding="utf-8"))
    links = ""
    for family in manifest:
        for font in family["fonts"]:
            content = (FONT_MANIFEST_PATH.parent / font["asset"]).read_bytes()
            font["asset"] += f"?v={hashlib.sha256(content).hexdigest()[:12]}"
            links += (
                '  <link rel="preload" as="fetch" crossorigin '
                f'href="{prefix}assets/{font["asset"]}">\n'
            )
    FONT_MANIFEST_PATH.write_text(
        json.dumps(manifest, separators=(",", ":")), encoding="utf-8"
    )
    html = INDEX_PATH.read_text(encoding="utf-8")
    if len(FONT_MANIFEST_LINK.findall(html)) != 1:
        raise SystemExit(f"Préchargement des polices introuvable dans {INDEX_PATH}")
    html = FONT_MANIFEST_LINK.sub(lambda found: found.group() + links, html)
    INDEX_PATH.write_text(html, encoding="utf-8")


def stamp_bootstrap() -> None:
    """Donne au programme principal une adresse propre à la version.

    Le service worker garde alors ce programme sur le téléphone sans risque :
    une page d'une version ne peut jamais recevoir celui d'une autre.
    """
    script = BOOTSTRAP_PATH.read_text(encoding="utf-8")
    if script.count(MAIN_JS_REFERENCE) != 1:
        raise SystemExit(
            f"Adresse du programme principal introuvable ou ambiguë dans "
            f"{BOOTSTRAP_PATH}: {MAIN_JS_REFERENCE}"
        )
    stamped = f'"mainJsPath":"main.dart.js?v={encode_version(WEB_VERSION)}"'
    BOOTSTRAP_PATH.write_text(
        script.replace(MAIN_JS_REFERENCE, stamped, 1), encoding="utf-8"
    )


def main() -> int:
    if not WEB_VERSION:
        raise SystemExit("WEB_VERSION est requis pour versionner le shell Web.")
    if not INDEX_PATH.is_file():
        raise SystemExit(f"Index Web absent : {INDEX_PATH}")
    if not BOOTSTRAP_PATH.is_file():
        raise SystemExit(f"Bootstrap Web absent : {BOOTSTRAP_PATH}")

    prefix = absolute_prefix(INDEX_PATH.read_text(encoding="utf-8"))
    stamp_index()
    stamp_fonts(prefix)
    stamp_bootstrap()
    stamp_canvaskit(prefix)
    print(f"Shell Web versionné pour {WEB_VERSION}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
