"""Transport du coffre privé Petit Filet, uniquement après chiffrement GPG.

Un petit export reste un .gpg. Pour un grand export, seul le manifeste
.parts.json publié en dernier rend les fragments visibles à la restauration.
Les fragments sont hors du répertoire paginé des points de restauration.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import sys
from pathlib import Path
from urllib.request import HTTPRedirectHandler, Request, build_opener

from backup_retention import _parse, to_delete
from commercial_backup_bundle import PROJECT_REF, UnsafeBackup

PART = 32 * 1024 * 1024
LEGACY_LIMIT = 50 * 1024 * 1024
MAX_PARTS = 10000
MANIFEST = '.parts.json'
ARCHIVE = re.compile(r'petit-filet-commercial-([0-9]+)\.tar\.gz\.gpg')
DIGEST = re.compile(r'[0-9a-f]{64}')


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


class Storage:
    """Transport REST limité au coffre du seul projet commercial."""
    def __init__(self, key):
        if not key or key == 'null':
            raise UnsafeBackup('Clé du coffre absente.')
        self.headers = {'Authorization': 'Bearer ' + key, 'apikey': key}
        self.client = build_opener(NoRedirect)
        bucket = json.loads(self.request('GET', 'bucket/sauvegardes'))
        if bucket.get('public') is not False or bucket.get('id') != 'sauvegardes':
            raise UnsafeBackup('Coffre privé non confirmé.')

    def request(self, method, route, data=None, mime='application/octet-stream'):
        url = f'https://{PROJECT_REF}.supabase.co/storage/v1/{route}'
        request = Request(url, method=method, data=data,
                          headers={**self.headers, 'Content-Type': mime})
        with self.client.open(request, timeout=300) as response:
            result = response.read(LEGACY_LIMIT + 1)
            if len(result) > LEGACY_LIMIT:
                raise UnsafeBackup('Objet trop grand pour le transport.')
            return result

    def get(self, name):
        return self.request('GET', 'object/authenticated/sauvegardes/' + name)

    def put(self, name, data):
        self.request('POST', 'object/sauvegardes/' + name, data)

    def delete(self, name):
        self.request('DELETE', 'object/sauvegardes/' + name)

    def entries(self):
        offset = 0
        while True:
            body = json.dumps({
                'prefix': 'backups', 'limit': 100, 'offset': offset,
                'sortBy': {'column': 'name', 'order': 'asc'},
            }).encode()
            page = json.loads(self.request('POST', 'object/list/sauvegardes',
                                           body, 'application/json'))
            if not isinstance(page, list):
                raise UnsafeBackup('Inventaire non reconnu.')
            for row in page:
                yield row['name'], row.get('created_at')
            if len(page) < 100:
                return
            offset += len(page)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def checksum(raw, name):
    fields = raw.decode('ascii').split()
    if len(fields) != 2 or not DIGEST.fullmatch(fields[0]) or fields[1] != name:
        raise UnsafeBackup('Empreinte invalide.')
    return fields[0]


def run_id(name):
    match = ARCHIVE.fullmatch(name)
    if not match:
        raise UnsafeBackup("Nom d’archive invalide.")
    return match[1]


def part_key(name, index):
    return f'parts/{run_id(name)}/{index:05d}'


def parse_manifest(raw, name):
    doc = json.loads(raw)
    parts = doc['parts']
    if (doc['version'] != 1 or doc['archive'] != name or
            not isinstance(parts, list) or not 1 < len(parts) <= MAX_PARTS or
            not all(isinstance(h, str) and DIGEST.fullmatch(h) for h in parts) or
            not isinstance(doc['size'], int) or
            not (len(parts) - 1) * PART < doc['size'] <= len(parts) * PART):
        raise UnsafeBackup('Manifeste de fragments invalide.')
    return doc


def publish(store, archive, vault=None):
    """N'écrire le point de restauration qu'après vérification des dépendances."""
    name = archive.name
    ident = run_id(name)
    size = archive.stat().st_size
    if not 0 < size <= PART * MAX_PARTS:
        raise UnsafeBackup('Taille de sauvegarde invalide.')
    if size >= 35 * 1024 * 1024:
        print(f'::notice::Archive de {size} octets, stockage fractionné.')
    uploaded = []

    def upload(key, data):
        store.put(key, data)
        uploaded.append(key)
        if store.get(key) != data:
            raise UnsafeBackup('Relecture différente après dépôt.')

    try:
        if vault is not None:
            if vault.name != f'petit-filet-coffre-{ident}.json.enc' or not 0 < vault.stat().st_size <= PART:
                raise UnsafeBackup('Copie du coffre invalide.')
            data = vault.read_bytes()
            receipt = Path(str(vault) + '.sha256').read_bytes()
            if digest(data) != checksum(receipt, vault.name):
                raise UnsafeBackup('Copie du coffre incohérente.')
            upload('backups/' + vault.name, data)
            upload('backups/' + vault.name + '.sha256', receipt)

        receipt = Path(str(archive) + '.sha256').read_bytes()
        expected = checksum(receipt, name)
        total = hashlib.sha256()
        hashes = []
        with archive.open('rb') as stream:
            for index in range((size + PART - 1) // PART):
                block = stream.read(PART)
                total.update(block)
                if size > PART:
                    upload(part_key(name, index), block)
                    hashes.append(digest(block))
            if stream.read(1) or total.hexdigest() != expected:
                raise UnsafeBackup('Empreinte de la sauvegarde incorrecte.')
        upload('backups/' + name + '.sha256', receipt)
        if hashes:
            doc = {'version': 1, 'archive': name, 'size': size, 'parts': hashes}
            upload('backups/' + name + MANIFEST, json.dumps(doc).encode())
        else:
            upload('backups/' + name, block)
    except Exception:
        # Ne retirer que les écritures confirmées de cette tentative, jamais
        # une ancienne sauvegarde en cas de doublon ou d'échec de transport.
        for key in reversed(uploaded):
            try:
                store.delete(key)
            except Exception:
                print('::warning::Fragment résiduel à contrôler dans le coffre.')
        raise


def inventory(store):
    result = {}
    for key, stamp in store.entries():
        name = key.removesuffix(MANIFEST)
        if not ARCHIVE.fullmatch(name):
            continue
        if name in result:
            raise UnsafeBackup("Inventaire d’archives ambigu.")
        result[name] = (key, _parse(stamp))
    return result


def restore_latest(store, directory):
    entries = inventory(store)
    if not entries:
        raise UnsafeBackup('Aucune sauvegarde disponible.')
    name = max(entries, key=lambda n: (entries[n][1], n))
    key, stamp = entries[name]
    receipt = store.get('backups/' + name + '.sha256')
    expected = checksum(receipt, name)
    target = directory / name
    temp = directory / (name + '.partial')
    total = hashlib.sha256()
    with temp.open('xb') as out:
        try:
            if key.endswith(MANIFEST):
                doc = parse_manifest(store.get('backups/' + key), name)
                for index, value in enumerate(doc['parts']):
                    block = store.get(part_key(name, index))
                    if digest(block) != value:
                        raise UnsafeBackup('Fragment altéré.')
                    out.write(block)
                    total.update(block)
                if out.tell() != doc['size']:
                    raise UnsafeBackup('Taille reconstituée incorrecte.')
            else:
                block = store.get('backups/' + name)
                out.write(block)
                total.update(block)
            if not out.tell() or total.hexdigest() != expected:
                raise UnsafeBackup('Empreinte finale incorrecte.')
        except Exception:
            temp.unlink(missing_ok=True)
            raise
    temp.replace(target)
    return run_id(name), stamp.isoformat()


def prune(store, latest):
    entries = inventory(store)
    if latest not in entries:
        raise UnsafeBackup('Nouvelle sauvegarde absente de l’inventaire.')
    old = to_delete([(n, t.isoformat()) for n, (_, t) in entries.items()])
    if latest in old:
        raise UnsafeBackup('Horodatage de la nouvelle sauvegarde incohérent.')
    if not old:
        return
    present = {key for key, _ in store.entries()}
    for name in old:
        key, _ = entries[name]
        extra = []
        if key.endswith(MANIFEST):
            doc = parse_manifest(store.get('backups/' + key), name)
            extra = [part_key(name, i) for i in range(len(doc['parts']))]
        # Masquer d'abord la génération expirée puis supprimer ses dépendances.
        store.delete('backups/' + key)
        vault = f'petit-filet-coffre-{run_id(name)}.json.enc'
        for item in extra + ['backups/' + n for n in (name + '.sha256', vault, vault + '.sha256') if n in present]:
            store.delete(item)


if __name__ == '__main__':
    os.umask(0o077)
    storage = Storage(os.environ.pop('PF_VAULT_KEY'))
    if sys.argv[1] == 'upload':
        source = Path(sys.argv[2])
        publish(storage, source, Path(sys.argv[3]) if len(sys.argv) > 3 else None)
        prune(storage, source.name)
    elif sys.argv[1] == 'restore':
        folder = Path(sys.argv[2])
        folder.mkdir(mode=0o700, exist_ok=False)
        ident, created = restore_latest(storage, folder)
        with open(os.environ['GITHUB_ENV'], 'a', encoding='utf-8') as env:
            print('PF_BACKUP_RUN_ID=' + ident, 'PF_BACKUP_CREATED_AT=' + created,
                  sep='\n', file=env)
    else:
        raise SystemExit('Commande inconnue.')
