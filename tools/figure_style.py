"""Create a reference-bound technical illustration brief, or validate release artwork."""
import argparse
import hashlib
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
IMAGES = ROOT / "CraneExam/Resources/images"
RULES = ROOT / "docs/figure-style"
REFERENCE = "ch2_plate_03_20261129.png"
TECHNICAL = {"machine", "component", "worksite", "clearance"}
OTHER = {"formula", "circuit", "graph", "concept", "table", "gallery", "decoration"}
CHECKS = {"reference_match", "labels_clear", "read_at_320", "physical_accuracy"}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(name):
    return json.loads((RULES / name).read_bytes())


def validate_image(path, sha, baseline, reviews):
    entry = reviews.get(path.name)
    if entry is None and baseline.get(path.name) == sha:
        return
    if not entry or entry.get("sha256") != sha:
        raise ValueError(f"{path.name}: 追加・変更した画像の画風レビューが必要です")
    subject = entry.get("subject")
    if subject not in TECHNICAL | OTHER or not entry.get("visual_note", "").strip():
        raise ValueError(f"{path.name}: 用途と目視した内容を記録してください")
    if set(entry.get("checks", [])) != CHECKS:
        raise ValueError(f"{path.name}: 見本・文字・320px表示・内容のレビューが不足しています")
    if subject in TECHNICAL:
        if entry.get("style") != "standard-3d" or entry.get("reference") != REFERENCE:
            raise ValueError(f"{path.name}: 技術図には指定の3D見本が必要です")
        if path.suffix.lower() == ".svg":
            root = ET.parse(path).getroot()
            images = root.findall(".//{http://www.w3.org/2000/svg}image")
            hrefs = [node.get("href") or node.get("{http://www.w3.org/1999/xlink}href", "") for node in images]
            if not any(href.startswith(("data:image/jpeg;base64,", "data:image/png;base64,")) for href in hrefs):
                raise ValueError(f"{path.name}: 技術図には実体のある3D図版を埋め込んでください")


def verify(folder=IMAGES):
    baseline = read("legacy.json")
    reviews = read("reviews.json")
    if digest(folder / REFERENCE) != baseline[REFERENCE]:
        raise ValueError("標準3D見本の指紋が変わっています。規格と併せて確認してください")
    for path in folder.iterdir():
        if path.suffix.lower() in {".png", ".jpg", ".svg"}:
            validate_image(path, digest(path), baseline, reviews)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--brief", metavar="TOPIC", help="作画指示と添付する標準見本を表示")
    args = parser.parse_args()
    if args.brief:
        print((RULES / "technical-brief.md").read_text(encoding="utf-8"))
        print("\n図のテーマ", args.brief, "\n添付する見本", IMAGES / REFERENCE)
    else:
        verify()
        print("図の画風レビューと画像ファイルが一致しました")

