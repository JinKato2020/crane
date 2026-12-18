"""Exercise TestFlight publication without credentials or network access."""
import io
import json
import tempfile
import unittest
from pathlib import Path
import publish_testflight as ota
from publish_chapter_practice import meta


class FakeBucket:
    class exceptions:
        class NoSuchKey(Exception):
            pass

    def __init__(self):
        self.items = {}
        self.writes = []
        self.fail = False

    def get_object(self, Bucket, Key):
        if Key not in self.items:
            raise self.exceptions.NoSuchKey()
        return {"Body": io.BytesIO(self.items[Key]), "ETag": "current"}

    def get_paginator(self, name):
        return self

    def paginate(self, Bucket, Prefix):
        return [{"Contents": [{"Key": k, "Size": len(b)} for k, b in self.items.items() if k.startswith(Prefix)]}]

    def put_object(self, Bucket, Key, Body, **opts):
        if not Key.startswith("crane-testflight/"):
            raise AssertionError(Key)
        if self.fail:
            raise OSError("interrupted")
        if Key == ota.CATALOG:
            assert opts.get("IfMatch") == "current" if Key in self.items else opts.get("IfNoneMatch") == "*"
        self.writes.append(Key)
        self.items[Key] = Body


class PreviewTests(unittest.TestCase):
    def test_immutable_data_and_atomic_release(self):
        with tempfile.TemporaryDirectory() as directory:
            f = Path(directory) / "textbook.json"
            key = "content/textbook.json"
            bucket = FakeBucket()
            def release(data):
                f.write_bytes(data)
                manifest = {"schema": 1, "appId": "crane-testflight", "files": {key: meta(data)}}
                ota.publish(bucket, "test", manifest, {key: f})
            release(b"one")
            first = bucket.items.copy()
            self.assertEqual(bucket.writes[-1], "crane-testflight/_manifest.json")
            release(b"one")
            self.assertEqual(len(bucket.writes), 2)
            bucket.fail = True
            with self.assertRaises(OSError):
                release(b"two")
            self.assertEqual(bucket.items, first)
            bucket.fail = False
            release(b"two")
            self.assertEqual(len(bucket.items), 3)
            self.assertEqual(bucket.items[bucket.writes[0]], b"one")
            self.assertEqual(json.loads(bucket.items[ota.CATALOG])["files"][key], meta(b"two"))

    def test_reject_live(self):
        with self.assertRaises((ValueError, RuntimeError, SystemExit, AssertionError)):
            ota.publish(FakeBucket(), "test", {"appId": "crane", "schema": 1, "files": {}}, {})


if __name__ == "__main__":
    unittest.main()
