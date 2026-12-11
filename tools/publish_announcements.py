"""Validate the in-app announcements, or publish just that catalog with --publish."""
import argparse
import json
import re
import time
from datetime import datetime, timezone
from urllib.request import urlopen

from publish_chapter_practice import CATALOG, RES, R2, check, matches, meta

KEY = "content/announcements.json"
PUBLIC = "https://content.safa-lang.com/crane/"


def validate(blob):
    check(len(blob) <= 256_000, "お知らせファイルが大きすぎます")
    catalog = json.loads(blob)
    check(isinstance(catalog, dict) and type(catalog.get("schema")) is int and catalog["schema"] == 1,
          "お知らせファイルの形式が異なります")
    items = catalog.get("announcements")
    check(isinstance(items, list) and len(items) <= 50, "お知らせは配列で最大50件です")
    seen = set()
    for item in items:
        check(isinstance(item, dict), "お知らせをオブジェクトで指定してください")
        identifier = item.get("id")
        check(isinstance(identifier, str) and re.fullmatch(r"[a-z0-9_-]{1,80}", identifier)
              and identifier not in seen, "お知らせのIDが不正または重複しています")
        seen.add(identifier)
        for field in ("title", "body"):
            value = item.get(field)
            check(isinstance(value, str) and value.strip(), f"{identifier}: {field} を入力してください")
        timestamp = item.get("publishedAt")
        check(isinstance(timestamp, str) and re.fullmatch(
            r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:Z|[+-]\d{2}:\d{2})", timestamp
        ), f"{identifier}: 日時はタイムゾーン付きのISO 8601で指定してください")
        datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
        check(item.get("destination") in (None, "chapterPractice"), f"{identifier}: 未対応のリンク先です")
    return len(items)


def publish(remote, blob):
    raw, catalog_tag = remote.read(CATALOG)
    check(raw is not None, "本番の配信目録がありません")
    catalog = json.loads(raw)
    check(catalog.get("appId") == "crane" and catalog.get("schema") == 1, "配信先または目録形式が異なります")
    entries = catalog["files"]
    old, tag = remote.read(KEY)
    if old != blob:
        entry = entries.get(KEY)
        check((old is None and entry is None) or (old is not None and matches(entry, old)),
              "本番のお知らせと配信目録が一致しません")
        remote.put(KEY, blob, tag)
    if not matches(entries.get(KEY), blob):
        entries[KEY] = {**meta(blob), "publishedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}
        updated = json.dumps(catalog, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n"
        remote.put(CATALOG, updated.encode(), catalog_tag)


def verify_public(blob):
    with urlopen(f"{PUBLIC}{CATALOG}?t={time.time_ns()}", timeout=30) as response:
        entry = json.load(response)["files"].get(KEY)
    check(matches(entry, blob), "公開目録のお知らせが一致しません")
    with urlopen(f"{PUBLIC}{KEY}?v={entry['sha256']}", timeout=30) as response:
        check(response.read() == blob, "公開のお知らせが一致しません")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--publish", action="store_true", help="お知らせだけを本番へ配信し、公開URLを検証")
    args = parser.parse_args()
    blob = (RES / "announcements.json").read_bytes()
    print(f"お知らせ {validate(blob)}件")
    if args.publish:
        publish(R2(), blob)
        verify_public(blob)
        print("公開URLでお知らせを確認しました")


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError) as error:
        raise SystemExit(str(error))
