"""Aucun workflow lancé par une pull request ne doit recevoir un secret.

Une PR peut modifier le workflow lui-même : si elle le déclenche, elle lit
les secrets. Le dépôt est public, donc ce contrôle est une barrière réelle.
"""
import re
import unittest
from pathlib import Path

WORKFLOWS = Path(__file__).resolve().parents[2] / ".github" / "workflows"
# Jeton automatique de GitHub, sans droit en dehors du dépôt.
ALLOWED_SECRETS = {"GITHUB_TOKEN"}


def triggers(text: str) -> str:
    match = re.search(r"^on:\s*\n(.*?)(?=^\S)", text, re.S | re.M)
    return match.group(1) if match else ""


class WorkflowSecretsGuard(unittest.TestCase):
    def test_no_pull_request_target(self):
        for path in WORKFLOWS.glob("*.yml"):
            self.assertNotIn(
                "pull_request_target", path.read_text(encoding="utf-8"), path.name
            )

    def test_pull_request_workflows_receive_no_secret(self):
        checked = 0
        for path in WORKFLOWS.glob("*.yml"):
            text = path.read_text(encoding="utf-8")
            if not re.search(r"^\s+pull_request:", triggers(text), re.M):
                continue
            checked += 1
            used = set(re.findall(r"secrets\.([A-Za-z0-9_]+)", text))
            self.assertEqual(used - ALLOWED_SECRETS, set(), path.name)
        self.assertGreater(checked, 5)

    def test_restore_drill_is_not_triggered_by_pull_request(self):
        text = (WORKFLOWS / "commercial_restore_drill.yml").read_text(
            encoding="utf-8"
        )
        self.assertNotRegex(triggers(text), r"(?m)^\s+pull_request:")


if __name__ == "__main__":
    unittest.main()
