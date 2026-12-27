import json
import tempfile
import unittest
from pathlib import Path

from figure_style import CHECKS, IMAGES, REFERENCE, digest, validate_image


class FigureStyleTests(unittest.TestCase):
    def test_gallery_sources_and_sky_tree_portraits(self):
        gallery = json.loads((IMAGES.parent / "crane_gallery.json").read_bytes())
        featured = gallery["entries"]
        entries = featured + gallery.get("referenceEntries", [])
        self.assertEqual(len({e["id"] for e in entries}), len(entries))
        self.assertGreaterEqual(len(featured), 10)
        for entry in gallery.get("referenceEntries", []):
            self.assertIn("イメージCG", entry["exterior"]["caption"])
        for entry in featured:
            self.assertTrue(entry["fieldCase"]["location"])
            self.assertTrue(entry["fieldCase"]["sourceURL"].startswith("https://"))
            self.assertTrue(entry["specifications"]["sourceURL"].startswith("https://"))
            self.assertTrue(entry["details"])
            fields = entry["specifications"]["items"]
            labels = {item["label"] for item in fields if item["value"]}
            self.assertEqual(len(labels), len(fields))
            self.assertLessEqual(len(fields), 10)
            self.assertTrue({"メーカー", "施工会社"} <= labels, entry["title"])
            self.assertTrue(labels & {"建設対象", "用途"}, entry["title"])
        for entry in entries:
            for figure in [entry["exterior"], *entry["details"]]:
                caption = figure["caption"]
                if "\n\n写真「" in caption:
                    self.assertIn("\nhttps://", caption)
                    if "CC BY" in caption:
                        self.assertIn("https://creativecommons.org/licenses/", caption)
                else:
                    self.assertIn("イメージCG", caption)
                asset = figure["asset"]
                self.assertTrue(any((IMAGES / (asset + ext)).is_file() for ext in [".jpg", ".png"]), asset)
                if asset not in {"atlas_skytree_cranes_20101103", "atlas_skytree_site_20101103"}:
                    continue
                # The original JPEGs had orientation 6 in IFD1 only. Checking
                # just the top-level EXIF orientation would miss the regression.
                header = (IMAGES / (asset + ".jpg")).read_bytes().split(b"\xff\xda", 1)[0]
                self.assertNotIn(b"Exif\x00\x00", header)
                frame = header.index(b"\xff\xc0")
                height = int.from_bytes(header[frame + 5:frame + 7], "big")
                width = int.from_bytes(header[frame + 7:frame + 9], "big")
                self.assertGreater(height, width)

    def test_unreviewed_new_and_replaced_figures_are_blocked(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "headroom.png"
            path.write_bytes(b"changed pixels")
            for baseline in [{}, {path.name: "previous digest"}]:
                with self.subTest(baseline=baseline), self.assertRaises(ValueError):
                    validate_image(path, digest(path), baseline, {})

    def test_plain_vector_cannot_be_published_as_technical_3d(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "headroom.svg"
            path.write_text('<svg xmlns="http://www.w3.org/2000/svg"><line/></svg>')
            entry = dict(subject="clearance", style="standard-3d", reference=REFERENCE,
                         sha256=digest(path), checks=sorted(CHECKS), visual_note="寸法面を確認")
            with self.assertRaisesRegex(ValueError, "埋め込んで"):
                validate_image(path, digest(path), {}, {path.name: entry})
            entry["reference"] = "unrelated-style.png"
            with self.assertRaisesRegex(ValueError, "指定の3D見本"):
                validate_image(path, digest(path), {}, {path.name: entry})


if __name__ == "__main__":
    unittest.main()

