import tempfile
import unittest
from pathlib import Path

from figure_style import CHECKS, REFERENCE, digest, validate_image


class FigureStyleTests(unittest.TestCase):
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

