"""Adresses des fichiers de démarrage : gardables par le téléphone sans risque."""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VERSION = "1.2.3+4-abcdef"


class WebReleaseTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)

    def publish(self, fonts: dict[str, bytes], name: str = "a") -> Path:
        """Un petit site construit, puis versionné comme à la mise en ligne."""
        site = Path(self.tmp.name) / name
        (site / "assets").mkdir(parents=True)
        for path, content in fonts.items():
            file = site / "assets" / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(content)
        manifest = [
            {"family": Path(p).stem, "fonts": [{"weight": 400, "asset": p}]}
            for p in fonts
        ]
        (site / "assets" / "FontManifest.json").write_text(
            json.dumps(manifest, separators=(",", ":")), encoding="utf-8"
        )
        html = (ROOT / "web/index.html").read_text(encoding="utf-8")
        (site / "index.html").write_text(
            html.replace("$FLUTTER_BASE_HREF", "/"), encoding="utf-8"
        )
        (site / "flutter_bootstrap.js").write_text(
            '_flutter.buildConfig = {"builds":[{"mainJsPath":"main.dart.js"}]};\n'
            "_flutter.loader.load();\n",
            encoding="utf-8",
        )
        subprocess.run(
            [sys.executable, str(ROOT / "tool/stamp_web_release.py")],
            check=True,
            capture_output=True,
            env={
                **os.environ,
                "WEB_VERSION": VERSION,
                "WEB_INDEX_PATH": str(site / "index.html"),
                "WEB_BOOTSTRAP_PATH": str(site / "flutter_bootstrap.js"),
                "WEB_CANVASKIT_DIR": str(site / "canvaskit"),
                "WEB_FONT_MANIFEST_PATH": str(site / "assets/FontManifest.json"),
            },
        )
        return site

    @staticmethod
    def addresses(site: Path) -> list[str]:
        manifest = json.loads((site / "assets/FontManifest.json").read_text())
        return [font["asset"] for family in manifest for font in family["fonts"]]

    def test_each_font_address_follows_its_content(self) -> None:
        fonts = {"fonts/Icones.otf": b"icones", "assets/fonts/Titre.ttf": b"titre"}
        before = self.addresses(self.publish(fonts, "avant"))
        same = self.addresses(self.publish(fonts, "pareil"))
        after = self.addresses(
            self.publish({**fonts, "fonts/Icones.otf": b"icones + une"}, "apres")
        )
        for path, address in zip(fonts, before):
            self.assertRegex(address, rf"^{re.escape(path)}\?v=[0-9a-f]{{12}}$")
        self.assertEqual(before, same)
        self.assertNotEqual(before[0], after[0])  # une icône en plus : redemandée
        self.assertEqual(before[1], after[1])  # rien de changé : gardée

    def test_fonts_start_downloading_with_the_page(self) -> None:
        site = self.publish({"fonts/Icones.otf": b"i", "assets/fonts/Titre.ttf": b"t"})
        html = (site / "index.html").read_text(encoding="utf-8")
        for address in self.addresses(site):
            tag = f'<link rel="preload" as="fetch" crossorigin href="/assets/{address}">'
            self.assertEqual(html.count(tag), 1, address)

    def test_start_scripts_are_asked_once_under_one_address(self) -> None:
        html = (self.publish({}) / "index.html").read_text(encoding="utf-8")
        for script in ("build_version.js", "history_swipe.js", "app_shell.js"):
            wanted = re.search(rf'<script src="([^"]*{re.escape(script)}[^"]*)"', html)
            self.assertIsNotNone(wanted, script)
            tag = f'<link rel="preload" as="script" href="{wanted.group(1)}">'
            self.assertEqual(html.count(tag), 1, script)


if __name__ == "__main__":
    unittest.main()
