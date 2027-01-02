"""Tests sans réseau, sans clé et sans export réel."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from backup_status import report
import backup_vault as bv
from commercial_backup_bundle import UnsafeBackup


class MemoryVault:
    def __init__(self):
        self.items = {}

    def put(self, key, data):
        if key in self.items:
            raise FileExistsError(key)
        self.items[key] = data

    def get(self, key):
        return self.items[key]

    def delete(self, key):
        del self.items[key]

    def entries(self):
        for i, key in enumerate(self.items):
            if key.startswith('backups/'):
                yield key.split('/')[1], f'2026-01-01T01:02:{i:02}Z'


class BackupVaultTests(unittest.TestCase):
    def setUp(self):
        self.db = MemoryVault()
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        parts = patch.object(bv, 'PART', 64)
        parts.start()
        self.addCleanup(parts.stop)

    def source(self, data, ident=17, vault=False):
        name = f'petit-filet-commercial-{ident}.tar.gz.gpg'
        if vault:
            name = f'petit-filet-coffre-{ident}.json.enc'
        path = self.folder / name
        path.write_bytes(data)
        (self.folder / (name + '.sha256')).write_text(
            hashlib.sha256(data).hexdigest() + '  ' + name + '\n')
        return path

    def restore(self):
        dest = self.folder / 'restored'
        dest.mkdir(exist_ok=True)
        return bv.restore_latest(self.db, dest)

    def test_roundtrip_boundaries(self):
        for size in (1, 63, 64, 65, 128, 129, 400):
            with self.subTest(size=size):
                self.db = MemoryVault()
                data = bytes(i % 256 for i in range(size))
                path = self.source(data)
                bv.publish(self.db, path)
                self.assertEqual(self.restore()[0], '17')
                self.assertEqual((self.folder / 'restored' / path.name).read_bytes(), data)
                self.assertEqual('backups/' + path.name in self.db.items, size <= bv.PART)

    def test_legacy_and_new(self):
        legacy = self.source(b'x' * 81)
        for obj in [legacy, Path(str(legacy) + '.sha256')]:
            self.db.put('backups/' + obj.name, obj.read_bytes())
        self.assertEqual(self.restore()[0], '17')
        new = self.source(b'new' * 70, 18)
        bv.publish(self.db, new)
        self.assertEqual(self.restore()[0], '18')
        bv.prune(self.db, new.name)
        self.assertNotIn('backups/' + legacy.name, self.db.items)

    def test_prune_drops_only_expired_set_including_parts_and_vault(self):
        old = self.source(b'a' * 200)
        bv.publish(self.db, old, self.source(b'vault', vault=True))
        self.db.put('backups/unrelated', b'keep')
        latest = self.source(b'new' * 77, 18)
        bv.publish(self.db, latest)
        bv.prune(self.db, latest.name)
        self.assertTrue(all('17' not in key for key in self.db.items))
        self.assertEqual(self.db.get('backups/unrelated'), b'keep')
        self.assertEqual(self.restore()[0], '18')

    def test_incomplete_upload_is_not_a_restore_point(self):
        bv.publish(self.db, self.source(b'previous'))
        saved = self.db.items.copy()
        get = self.db.get
        self.db.get = lambda key: b'corrupt' if key.endswith('/00001') else get(key)
        with self.assertRaises(UnsafeBackup):
            bv.publish(self.db, self.source(b'x' * 150, 18))
        self.assertEqual(self.db.items, saved)
        self.assertEqual(self.restore()[0], '17')

    def test_duplicate_run_preserves_existing_data(self):
        path = self.source(b'x' * 165)
        bv.publish(self.db, path)
        saved = self.db.items.copy()
        with self.assertRaises(FileExistsError):
            bv.publish(self.db, path)
        self.assertEqual(self.db.items, saved)

    def test_missing_part_corrupt_same_length_and_wrong_checksum(self):
        path = self.source(b'a' * 64 + b'b' * 64)
        bv.publish(self.db, path)
        items = self.db.items.copy()
        for key, value in [
            ('parts/17/00000', None),
            ('parts/17/00001', b'c' * 64),
            ('backups/' + path.name + '.sha256', ('0' * 64 + '  ' + path.name).encode()),
        ]:
            with self.subTest(key=key):
                self.db.items = items.copy()
                if value is None:
                    del self.db.items[key]
                else:
                    self.db.items[key] = value
                with self.assertRaises((UnsafeBackup, KeyError)):
                    self.restore()
                self.assertFalse(list((self.folder / 'restored').iterdir()))

    def test_bad_manifest_and_path_rejected(self):
        path = self.source(b'a' * 200)
        bv.publish(self.db, path)
        key = 'backups/' + path.name + bv.MANIFEST
        doc = json.loads(self.db.get(key))
        for field, value in [('version', 9), ('archive', '../other'), ('size', 199), ('parts', [])]:
            self.db.items[key] = json.dumps({**doc, field: value}).encode()
            with self.assertRaises(UnsafeBackup):
                self.restore()

    def test_checksum_error_prevents_publication_and_retention(self):
        path = self.source(b'initial')
        path.write_bytes(b'changed')
        with self.assertRaises(UnsafeBackup):
            bv.publish(self.db, path)
        self.assertFalse(self.db.items)
        with self.assertRaises(UnsafeBackup):
            bv.prune(self.db, path.name)

    def test_no_public_bucket(self):
        with patch.object(bv.Storage, 'request', return_value=b'{"id":"sauvegardes","public":true}'):
            with self.assertRaises(UnsafeBackup):
                bv.Storage('fake')

    def test_pagination(self):
        pages = [[{'name': str(i)} for i in range(100)], [{'name': '100'}]]
        with patch.object(bv.Storage, 'request', side_effect=[
            '{"id":"sauvegardes","public":false}', *[json.dumps(p) for p in pages],
        ]) as send:
            self.assertEqual(len(list(bv.Storage('fake').entries())), 101)
            self.assertEqual(json.loads(send.call_args.args[2])['offset'], 100)


class LargeEncryptedBackupTests(unittest.TestCase):
    def test_encrypted_sql_and_storage_over_50_mib(self):
        import os
        import shutil
        import subprocess
        import test_verify_commercial_backup_tar as fixtures
        from check_encrypted_backup import check_encrypted

        if not shutil.which('gpg'):
            self.skipTest('GPG absent')
        fixture = fixtures.VerifyCommercialBackupTarTests()
        fixture.setUp()
        self.addCleanup(fixture.doCleanups)
        payload = os.urandom(51 * 1024 * 1024)
        fixture.files[fixture.file] = payload
        fixture.manifest['objects'][0].update(bytes=len(payload), sha256=bv.digest(payload))
        fixture.files['payload/manifest.json'] = json.dumps(fixture.manifest).encode()
        fixture.build()
        home = fixture.path.parent / 'gpg'
        home.mkdir(mode=0o700)
        phrase = b'fixture-local-only'
        source = fixture.path.parent / 'petit-filet-commercial-42.tar.gz.gpg'
        subprocess.run(
            ['gpg', '--no-options', '--homedir', str(home), '--batch', '--pinentry-mode',
             'loopback', '--passphrase-fd', '0', '--symmetric', '--cipher-algo', 'AES256',
             '--output', str(source), str(fixture.path)],
            input=phrase + b'\n', capture_output=True, check=True, timeout=180)
        self.assertGreater(source.stat().st_size, 50 * 1024 * 1024)
        expected = bv.digest(source.read_bytes())
        Path(str(source) + '.sha256').write_text(expected + '  ' + source.name + '\n')
        store = MemoryVault()
        bv.publish(store, source)
        self.assertEqual(len([k for k in store.items if k.startswith('parts/')]), 2)
        self.assertLessEqual(max(map(len, store.items.values())), bv.PART)
        dest = fixture.path.parent / 'restore'
        dest.mkdir()
        bv.restore_latest(store, dest)
        result = check_encrypted(dest / source.name, expected, phrase)
        self.assertEqual(result['sql_files_checked'], 3)
        self.assertEqual(result['objects_checked'], 1)


class BackupReportTests(unittest.TestCase):
    def test_schedule_requires_all_copies(self):
        self.assertEqual(report("schedule", "success", "success", "verified")[0], 0)
        for missing in ("", None, "skipped", "failure", "success"):
            with self.subTest(missing=missing):
                code, lines, partial = report("schedule", "success", "success", missing)
                self.assertTrue(partial)
                self.assertEqual(code, 1)
                self.assertIn("Copie indépendante non vérifiée", "\n".join(lines))
        self.assertEqual(report("schedule", "success", "failure", "verified")[0], 1)

    def test_dispatch_preserves_primary_check_and_reports_partial_copy(self):
        code, lines, partial = report("workflow_dispatch", "success", "success", "")
        self.assertTrue(partial)
        self.assertEqual(code, 0)
        self.assertIn("Sauvegarde partielle", "\n".join(lines))
        for event in ("schedule", "workflow_dispatch"):
            for status in ("failure", "skipped", ""):
                self.assertEqual(report(event, status, "success", "verified")[0], 1)

    def test_external_diagnostics_and_daily_schedule(self):
        for result, reason in (("unconfigured", "non configuré"),
                               ("failure", "échec"), ("skipped", "ignorée")):
            code, lines, partial = report("schedule", "success", "success", result)
            self.assertEqual(code, 1)
            self.assertTrue(partial)
            self.assertIn(reason, str(lines))
        workflow = (Path(__file__).resolve().parents[2] /
                    ".github/workflows/production_backup.yml").read_text()
        self.assertIn("cron: '23 2 * * *'", workflow)
        self.assertIn("result=unconfigured", workflow)
        self.assertIn("steps.offsite.outputs.result || steps.offsite.outcome", workflow)
