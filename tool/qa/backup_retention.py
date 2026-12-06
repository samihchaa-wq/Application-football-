"""Rétention des sauvegardes : 7 quotidiennes, 4 hebdomadaires, 3 mensuelles.

Entrée (stdin) : une ligne par archive principale, « nom horodatage-ISO ».
Sortie (stdout) : les noms à supprimer, un par ligne. Ne lit ni ne supprime
rien : le workflow supprime, ce script décide seulement.

Règles : on garde la plus récente de chacun des 7 derniers jours qui ont une
sauvegarde, de chacune des 4 dernières semaines, de chacun des 3 derniers
mois. La plus récente est toujours gardée (le test de restauration prend la
dernière). Une ligne illisible fait échouer le script : rien n'est supprimé.
"""
import sys
from datetime import datetime, timezone

DAILY, WEEKLY, MONTHLY = 7, 4, 3


def _parse(stamp):
    value = datetime.fromisoformat(stamp.strip().replace('Z', '+00:00'))
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


def to_delete(entries):
    """entries : liste de (nom, horodatage). Retourne les noms à supprimer."""
    parsed = sorted(((_parse(t), n) for n, t in entries), reverse=True)
    keep = set()
    for keyer, limit in (
        (lambda d: d.date(), DAILY),
        (lambda d: d.isocalendar()[:2], WEEKLY),
        (lambda d: (d.year, d.month), MONTHLY),
    ):
        seen = set()
        for when, name in parsed:  # du plus récent au plus ancien
            key = keyer(when)
            if key in seen:
                continue
            if len(seen) >= limit:
                break
            seen.add(key)
            keep.add(name)
    return [name for _, name in parsed if name not in keep]


def main():
    entries = []
    for line in sys.stdin:
        if not line.strip():
            continue
        name, _, stamp = line.strip().partition(' ')
        if not name or not stamp:
            raise SystemExit('Ligne illisible : aucune suppression.')
        entries.append((name, stamp))
    for name in to_delete(entries):
        print(name)


if __name__ == '__main__':
    main()
