"""Récupération en lecture seule d'une copie externe chiffrée pour M09."""
import hashlib
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit

from backup_vault import checksum
from commercial_backup_bundle import UnsafeBackup


def download(name, target):
    endpoint = os.environ.get("OFFSITE_S3_ENDPOINT", "")
    bucket = os.environ.get("OFFSITE_S3_BUCKET", "")
    url = urlsplit(endpoint)
    if (url.scheme != "https" or not url.hostname or url.username is not None
            or url.query or url.fragment or not bucket
            or not os.environ.get("AWS_ACCESS_KEY_ID")
            or not os.environ.get("AWS_SECRET_ACCESS_KEY")):
        raise UnsafeBackup("Configuration externe incomplète.")
    # Aucun parcours du stockage ni droit de suppression nécessaire.
    result = subprocess.run(
        ["aws", "--endpoint-url", endpoint, "s3api", "get-object", "--bucket", bucket,
         "--key", "backups/" + name, "--query", "LastModified", "--output", "json",
         str(target)],
        check=True, capture_output=True, timeout=600,
    )
    return json.loads(result.stdout)


def prepare(root, run, auth, storage):
    if not re.fullmatch(r"[1-9][0-9]{0,19}", run):
        raise UnsafeBackup("Numéro de sauvegarde invalide.")
    for version in (auth, storage):
        if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", version):
            raise UnsafeBackup("Versions Auth et Storage requises.")
    folder = root / "pf-backup"
    folder.mkdir(mode=0o700)
    name = f"petit-filet-commercial-{run}.tar.gz.gpg"
    receipt = folder / (name + ".sha256")
    download(receipt.name, receipt)
    expected = checksum(receipt.read_bytes(), name)
    archive = folder / name
    partial = archive.with_suffix(".partial")
    try:
        stamp = datetime.fromisoformat(download(name, partial).replace("Z", "+00:00"))
        if stamp.tzinfo is None or stamp > datetime.now(timezone.utc):
            raise UnsafeBackup("Date de copie externe invalide.")
        with partial.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if not partial.stat().st_size or digest != expected:
            raise UnsafeBackup("Copie externe incohérente.")
        versions = root / "pf-versions"
        versions.mkdir(mode=0o700)
        (versions / "gotrue-version").write_text(auth)
        (versions / "storage-version").write_text(storage)
        partial.rename(archive)
        return stamp.astimezone(timezone.utc).isoformat()
    finally:
        partial.unlink(missing_ok=True)


if __name__ == "__main__":
    os.umask(0o077)
    try:
        run = os.environ["BACKUP_RUN"]
        created = prepare(Path(os.environ["RUNNER_TEMP"]), run,
                          os.environ["AUTH_VERSION"], os.environ["STORAGE_VERSION"])
        with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env:
            print("PF_BACKUP_RUN_ID=" + run, "PF_BACKUP_CREATED_AT=" + created,
                  sep="\n", file=env)
    except (OSError, KeyError, ValueError, AttributeError, TypeError, UnsafeBackup,
            subprocess.SubprocessError):
        # Ni sortie du client S3 ni paramètres privés dans le journal.
        sys.exit("Copie externe non vérifiée. Contrôler les entrées, les accès et l’archive.")
