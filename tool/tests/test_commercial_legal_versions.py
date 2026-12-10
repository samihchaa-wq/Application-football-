"""Les versions des textes légaux affichées par l'appli et celles acceptées
par le serveur doivent être identiques : sinon l'inscription est refusée, ou
la preuve enregistrée ne correspond pas aux textes présentés."""

import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DART = ROOT / "lib/features/legal/domain/legal_documents.dart"
DEMO_SCRIPT = ROOT / "supabase/demo/club_demo.sql"
CONSENT_FILES = [
    ROOT / "supabase/functions/register-account/consent.ts",
    ROOT / "supabase/functions/claim-club/consent.ts",
]


def _dart_const(name: str) -> str:
    match = re.search(rf"const String {name} = '([^']+)';", DART.read_text())
    assert match, name
    return match.group(1)


def _ts_const(path: pathlib.Path, name: str) -> str:
    match = re.search(rf'export const {name} = "([^"]+)";', path.read_text())
    assert match, (path, name)
    return match.group(1)


class LegalVersionsTest(unittest.TestCase):
    def test_server_accepts_exactly_the_published_versions(self) -> None:
        terms = _dart_const("legalVersion")
        contract = _dart_const("clubContractVersion")
        for path in CONSENT_FILES:
            with self.subTest(path=path.name):
                self.assertEqual(_ts_const(path, "CURRENT_TERMS_VERSION"), terms)
                self.assertEqual(
                    _ts_const(path, "CURRENT_CLUB_CONTRACT_VERSION"), contract
                )

    def test_database_accepts_only_the_published_terms(self) -> None:
        # accept_terms (dernière migration qui la redéfinit) compare à la version publiée.
        migrations = sorted((ROOT / "supabase/migrations").glob("*.sql"))
        last = [m for m in migrations
                if "function public.accept_terms" in m.read_text().lower()][-1]
        text = last.read_text()
        published = _dart_const("legalVersion")
        match = re.search(r"v_version <> '([^']+)'", text)
        if match:  # ancienne forme : version écrite en dur
            self.assertEqual(match.group(1), published)
            return
        # Forme actuelle (LJ5) : toute date valide, au plus tôt la version en
        # vigueur et au plus tard demain.
        floor = re.search(r"v_date < date '([0-9-]+)'", text)
        self.assertIsNotNone(floor, last.name)
        self.assertLessEqual(floor.group(1), published)
        self.assertIn("v_date > current_date + 1", text)

    def test_demo_accounts_accept_the_published_terms(self) -> None:
        # Sinon chaque prospect tombe d'abord sur « Les conditions ont changé ».
        match = re.search(r"terms_version = '([^']+)'", DEMO_SCRIPT.read_text())
        self.assertIsNotNone(match)
        self.assertEqual(match.group(1), _dart_const("legalVersion"))

    def test_both_registration_paths_share_the_same_rules(self) -> None:
        first, second = (path.read_text() for path in CONSENT_FILES)
        self.assertEqual(first, second)


if __name__ == "__main__":
    unittest.main()
