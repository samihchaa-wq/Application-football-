"""Essais sans réseau, sans secret réel ni fichier de production."""
import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import restore_offsite as restore

NAME = "petit-filet-commercial-123.tar.gz.gpg"
DATA = b"archive fictive"
ENV = {
    "OFFSITE_S3_ENDPOINT": "https://storage.example.invalid",
    "OFFSITE_S3_BUCKET": "prive",
    "AWS_ACCESS_KEY_ID": "id-fictif",
    "AWS_SECRET_ACCESS_KEY": "secret-fictif",
}


@patch.dict(os.environ, ENV, clear=True)
class TestOffsite(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.archive = self.root / "pf-backup" / NAME
        self.objects = {
            NAME: DATA,
            NAME + ".sha256": (hashlib.sha256(DATA).hexdigest() + "  " + NAME).encode(),
        }
        self.stamp = "2026-12-29T01:02:03Z"
        mock = patch.object(restore.subprocess, "run", side_effect=self.aws)
        self.run_aws = mock.start()
        self.addCleanup(mock.stop)

    def aws(self, args, **kwargs):
        self.assertEqual(args[:5], ["aws", "--endpoint-url", ENV["OFFSITE_S3_ENDPOINT"],
                                   "s3api", "get-object"])
        key = args[args.index("--key") + 1]
        self.assertTrue(key.startswith("backups/"))
        data = self.objects.get(key.removeprefix("backups/"))
        if data is None:
            raise subprocess.CalledProcessError(1, args)
        Path(args[-1]).write_bytes(data)
        return subprocess.CompletedProcess(args, 0, json.dumps(self.stamp).encode())

    def prepare(self, run="123", auth="v2.1.0", storage="v1.2.3"):
        return restore.prepare(self.root, run, auth, storage)

    def test_exact_generation_without_supabase(self):
        self.assertEqual(self.prepare(), "2026-12-29T01:02:03+00:00")
        self.assertEqual(self.run_aws.call_count, 2)
        self.assertEqual(self.archive.read_bytes(), DATA)
        versions = self.root / "pf-versions"
        self.assertEqual((versions / "gotrue-version").read_text(), "v2.1.0")
        self.assertEqual((versions / "storage-version").read_text(), "v1.2.3")

    def test_bad_inputs_never_download(self):
        for run, auth, storage in [("", "v1.0.0", "v2.1.0"), ("../123", "v1.0.0", "v2.1.0"),
                                   ("123", "latest", "v2.1.0"), ("123", "v1.0.0", "")]:
            with self.assertRaises(restore.UnsafeBackup):
                self.prepare(run, auth, storage)
        self.run_aws.assert_not_called()

    def test_missing_credentials_no_fallback(self):
        del os.environ["AWS_ACCESS_KEY_ID"]
        with self.assertRaises(restore.UnsafeBackup):
            self.prepare()
        self.run_aws.assert_not_called()

    def test_wrong_receipt(self):
        self.objects[NAME + ".sha256"] = self.objects[NAME + ".sha256"].replace(b"123", b"456")
        with self.assertRaises(restore.UnsafeBackup):
            self.prepare()
        self.assertEqual(self.run_aws.call_count, 1)
        self.assertFalse(self.archive.exists())

    def test_corrupt_archive_never_reaches_decryption(self):
        self.objects[NAME] += b"!"
        with self.assertRaises(restore.UnsafeBackup):
            self.prepare()
        self.assertFalse(self.archive.exists())
        self.assertFalse(self.archive.with_suffix(".partial").exists())

    def test_missing_object_no_fallback(self):
        del self.objects[NAME]
        with self.assertRaises(subprocess.CalledProcessError):
            self.prepare()
        self.assertFalse(self.archive.exists())

    def test_invalid_date(self):
        self.stamp = "2026-01-01"
        with self.assertRaises(restore.UnsafeBackup):
            self.prepare()
        self.assertFalse(self.archive.exists())
