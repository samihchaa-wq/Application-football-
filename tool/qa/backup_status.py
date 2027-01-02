"""Bilan des copies chiffrées. Ne lit ni les archives ni les accès."""
import os
from pathlib import Path


def report(event, private, vault, offsite):
    external = {
        "verified": "relue",
        "unconfigured": "non vérifiée (stockage externe non configuré)",
        "failure": "non vérifiée (échec de la copie ou du contrôle externe)",
        "skipped": "non vérifiée (étape ignorée)",
    }.get(offsite, "non vérifiée")
    lines = [
        "## Sauvegarde",
        "",
        "- Archive du projet " + ("relue" if private == "success" else "non vérifiée"),
        "- Export du coffre " + ("relu" if vault == "success" else "non vérifié"),
        "- Copie indépendante " + external,
        "",
        "La restauration doit être testée séparément.",
    ]
    if private != "success":
        return 1, lines, False
    if vault != "success" or offsite != "verified":
        # La publication lance une sauvegarde à la demande. Elle conserve
        # ses critères existants, dont la relecture de l'archive principale.
        lines.append("**Sauvegarde partielle. Vérifier les copies avant la reprise.**")
        return (0 if event == "workflow_dispatch" else 1), lines, True
    return 0, lines, False


if __name__ == "__main__":
    code, summary, partial = report(
        os.environ["GITHUB_EVENT_NAME"],
        os.environ.get("PRIVATE_RESULT"),
        os.environ.get("VAULT_RESULT"),
        os.environ.get("OFFSITE_RESULT"),
    )
    with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a", encoding="utf-8") as out:
        print(*summary, sep="\n", file=out)
    if code:
        print("::error::Sauvegarde incomplète. Vérifier le bilan des copies.")
    elif partial:
        print("::warning::Sauvegarde partielle. Vérifier le bilan des copies.")
    raise SystemExit(code)
