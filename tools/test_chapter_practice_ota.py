import copy
import json
from pathlib import Path
import tempfile
import unittest

import publish_chapter_practice as ota


class Storage:
    """R2 conditional writes, including an interruption between payload and catalog."""
    def __init__(self, objects):
        self.objects = objects
        self.writes = []
        self.interrupt_catalog = False

    def read(self, key):
        blob = self.objects.get(key)
        return blob, ota.meta(blob)["sha256"] if blob is not None else None

    def put(self, key, blob, tag):
        if self.read(key)[1] != tag or (key == ota.CATALOG and self.interrupt_catalog):
            raise RuntimeError("Precondition failed")
        self.objects[key] = blob
        self.writes.append(key)


class ChapterOTATests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.res = Path(temp.name)
        (self.res / "images").mkdir()
        self.path = self.res / ota.bank_name(2)
        self.bank = json.loads((ota.RES / self.path.name).read_bytes())
        # Start with one published text-only question. The new image below is
        # the only new dependency, regardless of the production bank's artwork.
        first = self.bank["questions"][0]
        self.bank["questions"] = [{k: v for k, v in first.items() if k not in ("figImg", "figImgExp")}]
        self.path.write_bytes(ota.encode(self.bank))
        self.key = "content/" + self.path.name
        self.book = (ota.RES / "textbook.json").read_bytes()
        initial = {ota.BOOK: self.book, self.key: self.path.read_bytes(),
                   "content/exams.json": (ota.RES / "exams.json").read_bytes()}
        self.catalog = {"appId": "crane", "schema": 1, "generatedAt": "2026-01-01T00:00:00Z",
                        "files": {key: ota.meta(blob) for key, blob in initial.items()}}
        self.remote = Storage({**initial, ota.CATALOG: ota.encode(self.catalog)})
        draft = dict(self.bank["questions"][0], text="追加時の教材リンク・画像取得の検証設問",
                     pattern="図の取得テスト用設問", figImg="practice_new")
        del draft["no"]
        (self.res / "images/practice_new.png").write_bytes(b"image fixture")
        self.updated = ota.append_questions(self.bank, [draft], 2)
        ota.save_append(self.path, self.path.read_bytes(), self.updated)

    def release(self, publish=True):
        ota.release(self.remote, {2: self.updated}, self.res, publish)

    def test_append_publish_and_retry(self):
        self.assertEqual(self.updated["questions"][:-1], self.bank["questions"])
        self.assertEqual(self.updated["questions"][-1]["no"], max(self.bank["lastAssignedNo"], max(q["no"] for q in self.bank["questions"])) + 1)
        self.release(False)
        self.assertFalse(self.remote.writes)
        self.remote.interrupt_catalog = True
        with self.assertRaises(RuntimeError):
            self.release()
        self.assertEqual(json.loads(self.remote.objects[ota.CATALOG]), self.catalog)
        self.remote.interrupt_catalog = False
        self.release()
        self.release()
        self.assertEqual(self.remote.writes, ["content/images/practice_new.png", self.key, ota.CATALOG])
        current = json.loads(self.remote.objects[ota.CATALOG])
        self.assertEqual(current["generatedAt"], self.catalog["generatedAt"])
        self.assertEqual(current["files"]["content/exams.json"], self.catalog["files"]["content/exams.json"])
        self.assertEqual(current["files"][self.key]["publishedAt"], current["files"]["content/images/practice_new.png"]["publishedAt"])
        self.assertTrue(ota.matches(current["files"][self.key], self.path.read_bytes()))

    def test_bad_references_or_missing_published_ids_do_not_write(self):
        bad = copy.deepcopy(self.updated)
        bad["questions"][0]["refs"][0]["blockID"] = "missing"
        with self.assertRaises(ValueError):
            ota.release(self.remote, {2: bad}, self.res, True)
        self.updated["questions"].pop(0)
        self.path.write_bytes(ota.encode(self.updated))
        with self.assertRaises(ValueError):
            self.release()
        self.assertFalse(self.remote.writes)

    def test_stale_local_append_keeps_latest_file(self):
        saved = self.path.read_bytes()
        with self.assertRaises(ValueError):
            ota.save_append(self.path, ota.encode(self.bank), self.updated)
        self.assertEqual(saved, self.path.read_bytes())
        self.assertFalse(self.path.with_suffix(".append-lock").exists())

    def test_retire_question_without_reusing_its_history(self):
        removed = self.updated["questions"].pop(0)
        self.updated.setdefault("retiredNos", []).append(removed["no"])
        self.path.write_bytes(ota.encode(self.updated))
        self.release()
        self.updated["questions"][0]["no"] = removed["no"]
        self.path.write_bytes(ota.encode(self.updated))
        with self.assertRaises(ValueError):
            self.release()

    def test_partial_release_counts_patterns_in_other_published_chapters(self):
        peer = copy.deepcopy(self.updated["questions"][-1])
        bank = {"round": 3, "questions": [dict(peer, no=i, text=f"別章の確認例 {i}") for i in (1, 2)]}
        key = "content/" + ota.bank_name(3)
        self.remote.objects[key] = ota.encode(bank)
        self.catalog["files"][key] = ota.meta(self.remote.objects[key])
        self.remote.objects[ota.CATALOG] = ota.encode(self.catalog)
        with self.assertRaisesRegex(ValueError, "上限2問"):
            self.release()
        self.assertFalse(self.remote.writes)


if __name__ == "__main__":
    unittest.main()
