"""Validate, append, or publish individual question banks. See docs/chapter-practice-ota.md."""
import argparse
import hashlib
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote

import upload_content_r2 as ota

RES = Path(__file__).resolve().parents[1] / "CraneExam" / "Resources"
CATALOG = "_manifest.json"
BOOK = "content/textbook.json"
SUBJECTS = ["クレーンに関する知識", "関係法令", "原動機・電気", "力学"]


def encode(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode()


def meta(blob):
    return {"sha256": hashlib.sha256(blob).hexdigest(), "size": len(blob)}


def matches(entry, blob):
    return entry is not None and all(entry.get(k) == v for k, v in meta(blob).items())


def book_ids(book):
    return {(s["id"], b["id"]) for c in book["chapters"] for s in c["sections"] for b in s["blocks"]}


def bank_name(n):
    return f"chapter_practice_{n}.json"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def validate_guide(q, at):
    guide = q.get("studyGuide")
    if guide is None:
        return
    check(isinstance(guide, dict) and isinstance(guide.get("summary"), str) and guide["summary"].strip(),
          at + " 解説の見出しが不正")
    check(("choices" in guide) != ("statements" in guide), at + " 解説の対象が不明")
    check(isinstance(guide.get("legend", ""), str), at + " 解説の凡例が不正")
    key = q["choices"][q["answer"] - 1]
    if "choices" in guide:
        items = guide["choices"]
        check(isinstance(items, dict) and set(items) == set(q["choices"]), at + " 選択肢と解説が不一致")
        inverted = guide["summary"].startswith("誤っている記述")
        expected = {s: (s == key) != inverted for s in q["choices"]}
    else:
        items = guide["statements"]
        lines = [s for s in q["text"].splitlines() if len(s) > 2 and s[0] in "ABCDE" and s[1] == "　"]
        expected = {s[2:]: s[0] in key for s in lines}
        check(isinstance(items, dict) and items and set(items) == set(expected)
              and len(expected) == len(lines), at + " 記述と解説が不一致")
    for statement, item in items.items():
        check(isinstance(item, dict) and item.get("valid") is expected[statement], at + " 解説の○×が不一致")
        reason = item.get("reason", statement)
        check(isinstance(reason, str) and reason.strip() and len(reason.splitlines()) == 1, at + " 解説文が不正")
        if not item["valid"]:
            fragment, focus = item.get("fragment"), item.get("focus")
            if q.get("choiceRows") and "choices" in guide:
                selected = q["choiceRows"][q["choices"].index(statement)]
                correct = q["choiceRows"][q["answer"] - 1]
                cells = [f"{h}は「{right}」" for h, value, right in zip(q["choiceHeaders"], selected, correct)
                         if value != right]
                check(focus == "、".join(cells), at + " 表の訂正箇所が不一致")
            else:
                check(isinstance(fragment, str) and fragment and statement.count(fragment) == 1, at + " 誤りの強調箇所が不正")
            check(isinstance(focus, str) and focus and focus in reason, at + " 訂正の強調箇所が不正")


def validate(bank, n, anchors, resources, stems):
    check(bank["round"] == n and bank["title"].strip() and bank["questions"], f"第{n}章の見出し・問題が必要です")
    figures, seen = set(), set()
    retired = bank.get("retiredNos", [])
    check(isinstance(retired, list) and all(type(v) is int and v > 0 for v in retired)
          and len(set(retired)) == len(retired), "廃止した保存番号の一覧が不正です")
    for q in bank["questions"]:
        no = q["no"]
        at = f"第{n}章 問{no}"
        check(type(no) is int and no > 0 and no not in seen and no not in retired, at + " 問題番号が不正、重複または廃止済み")
        seen.add(no)
        stem = q["text"].strip()
        check(stem and stem not in stems and q["explanation"].strip(), at + " 重複した設問または本文・解説の不足")
        stems.add(stem)
        check(q["subject"] == SUBJECTS[n-1], at + " 科目が章と一致しません")
        choices = q["choices"]
        check(isinstance(choices, list) and len(choices) == 5 and
              len({s.strip() for s in choices if isinstance(s, str) and s.strip()}) == 5 and
              type(q["answer"]) is int and 1 <= q["answer"] <= 5, at + " 五択または正解番号が不正")
        headers, rows = q.get("choiceHeaders"), q.get("choiceRows")
        if headers is not None or rows is not None:
            check(isinstance(headers, list) and headers and all(isinstance(s, str) and s.strip() for s in headers)
                  and isinstance(rows, list) and len(rows) == 5 and all(isinstance(row, list) and
                  len(row) == len(headers) and all(isinstance(s, str) and s.strip() for s in row) for row in rows)
                  and len({tuple(row) for row in rows}) == 5, at + " 選択肢表が不正")
        validate_guide(q, at)
        refs = q.get("refs") or ([q["ref"]] if q.get("ref") else [])
        check(refs and all((r["section"], r["blockID"]) in anchors for r in refs), at + " 教材リンクが見つかりません")
        for name in filter(None, (q.get("figImg"), q.get("figImgExp"))):
            check(isinstance(name, str) and Path(name).name == name and not any(c in name for c in "/\\:#?"),
                  at + " 図は拡張子なしのアセット名で指定してください")
            files = [f"images/{name}.{ext}" for ext in ("jpg", "png") if (resources / f"images/{name}.{ext}").is_file()]
            check(len(files) == 1, at + f" 図 {name} のJPGまたはPNGを一つ指定してください")
            figures.add("content/" + files[0])
    return figures


def append_questions(bank, draft, n):
    check(isinstance(draft, list) and draft, "追加データには問題の配列を指定してください")
    number = max(bank.get("lastAssignedNo", 0), max(bank.get("retiredNos", []) or [0]),
                 max(q["no"] for q in bank["questions"]))
    additions = []
    for offset, row in enumerate(draft, start=1):
        check(isinstance(row, dict) and "no" not in row, "追加する問題の no は自動採番です")
        additions.append({"no": number + offset, "subject": SUBJECTS[n-1], **row})
    return {**bank, "questions": bank["questions"] + additions, "lastAssignedNo": number + len(additions)}


def save_append(path, original, updated):
    import tempfile
    # An exclusive writer and a re-read prevent concurrent imports from assigning
    # the same number and silently replacing the first writer's work.
    lock = path.with_suffix(".append-lock")
    lock.touch(exist_ok=False)
    temp_path = None
    try:
        check(path.read_bytes() == original, "追加中に章が更新されました。再実行してください")
        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
            temp_path = Path(tmp.name)
            tmp.write(encode(updated))
        os.replace(temp_path, path)
    finally:
        if temp_path:
            temp_path.unlink(missing_ok=True)
        lock.unlink()


class R2:
    def __init__(self):
        import boto3
        from botocore.config import Config
        ota.load_env_file()
        self.bucket = os.environ["R2_BUCKET"].strip()
        check(os.environ.get("R2_PREFIX", "crane/").strip() == "crane/", "クレーン配信先の設定を確認してください")
        self.client = boto3.client("s3", endpoint_url=f"https://{os.environ['R2_ACCOUNT_ID'].strip()}.r2.cloudflarestorage.com",
            aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"].strip(), aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"].strip(),
            config=Config(signature_version="s3v4", region_name="auto", connect_timeout=10, read_timeout=45))

    def read(self, key):
        from botocore.exceptions import ClientError
        try:
            obj = self.client.get_object(Bucket=self.bucket, Key="crane/" + key)
        except ClientError as error:
            if error.response["Error"]["Code"] in ("NoSuchKey", "404"):
                return None, None
            raise
        with obj["Body"] as stream:
            return stream.read(), obj["ETag"]

    def put(self, key, blob, tag):
        condition = {"IfMatch": tag} if tag is not None else {"IfNoneMatch": "*"}
        self.client.put_object(Bucket=self.bucket, Key="crane/" + key, Body=blob, **condition,
                               ContentType=ota.content_type(key), CacheControl="no-cache")
        check(self.read(key)[0] == blob, "アップロード後の不一致 " + key)


def release(remote, banks, resources, publish):
    raw, catalog_tag = remote.read(CATALOG)
    check(raw is not None, "本番の配信目録がありません")
    catalog = json.loads(raw)
    check(catalog["appId"] == "crane" and catalog["schema"] == 1, "配信先または目録形式が異なります")
    entries = catalog["files"]
    book, _ = remote.read(BOOK)
    check(book is not None and matches(entries.get(BOOK), book), "本番教材と目録の指紋が一致しません")
    anchors = book_ids(json.loads(book))
    from question_patterns import check_groups
    def published_json(key):
        data, _ = remote.read(key)
        check(data is not None and matches(entries.get(key), data), "公開中の問題と目録が一致しません " + key)
        return json.loads(data)

    other_banks = [published_json("content/" + bank_name(n)) for n in range(1, 5)
                   if n not in banks and "content/" + bank_name(n) in entries]
    check_groups(published_json("content/exams.json"), [*banks.values(), *other_banks])
    blobs, stems = {}, set()
    for n, bank in banks.items():
        for key in sorted(validate(bank, n, anchors, resources, stems)):
            blob = (resources / key.removeprefix("content/")).read_bytes()
            check(key not in entries or matches(entries[key], blob),
                  f"公開図 {key} と内容が異なります。別の図として配信する場合は新しいファイル名を使用してください")
            blobs[key] = blob
    # Images are published before the chapter that uses them. The catalog switches last.
    for n, bank in banks.items():
        blob = (resources / bank_name(n)).read_bytes()
        check(json.loads(blob) == bank, "検証中に章データが変更されました")
        blobs["content/" + bank_name(n)] = blob
    changes = {}
    for key, blob in blobs.items():
        if matches(entries.get(key), blob):
            continue
        old, tag = remote.read(key)
        if old != blob:
            if old is not None:
                check(matches(entries.get(key), old), "本番ファイルと目録が一致しません " + key)
                if key.endswith(".json"):
                    previous, updated = json.loads(old), json.loads(blob)
                    existing = {q["no"] for q in previous["questions"]}
                    incoming = {q["no"] for q in updated["questions"]}
                    retired = set(updated.get("retiredNos", []))
                    check(existing <= incoming | retired and set(previous.get("retiredNos", [])) <= retired,
                          "公開済みの問題番号が廃止一覧にもありません " + key)
            else:
                check(key not in entries, "公開ファイルが見つかりません " + key)
        changes[key] = (blob, tag, old != blob)
    print("配信差分:", ", ".join(changes) or "なし")
    if not publish or not changes:
        return
    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    for key, (blob, tag, needed) in changes.items():
        if needed:
            remote.put(key, blob, tag)
        entries[key] = {**meta(blob), "publishedAt": stamp}
    # Some older diagrams are new to an installed bundle. Make these dependencies
    # eligible for the same OTA even when their public bytes did not change.
    for key in blobs:
        if key.startswith("content/images/"):
            entries[key]["publishedAt"] = stamp
    # Preserve the general release date: an independent chapter release must not
    # make older, unrelated production resources look newer than the app bundle.
    released = (json.dumps(catalog, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode()
    remote.put(CATALOG, released, catalog_tag)


def verify_public(banks):
    import subprocess
    import time
    def fetch(key, query):
        return subprocess.check_output(["curl.exe" if os.name == "nt" else "curl", "--fail", "--silent", "--show-error",
            "--retry", "2", "--max-time", "45", "https://content.safa-lang.com/crane/" + quote(key) + query])
    entries = json.loads(fetch(CATALOG, f"?t={time.time_ns()}"))["files"]
    anchors = book_ids(json.loads((RES / "textbook.json").read_bytes()))
    keys = set()
    for n, bank in banks.items():
        key = "content/" + bank_name(n)
        check(matches(entries.get(key), (RES / bank_name(n)).read_bytes()), "公開目録の章データが一致しません " + key)
        keys.add(key)
        keys.update(validate(bank, n, anchors, RES, set()))
    for key in keys:
        entry = entries[key]
        check(matches(entry, fetch(key, "?v=" + entry["sha256"])), "公開データが一致しません " + key)
    print(f"公開URLで{len(keys)}ファイルを確認しました")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--chapter", nargs="+", type=int, choices=range(1, 5), default=[1, 2, 3, 4])
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--append", type=Path, metavar="DRAFT.json", help="指定した1章にローカル追加")
    action.add_argument("--plan", action="store_true", help="本番との差分を確認")
    action.add_argument("--publish", action="store_true", help="差分を本番へ配信")
    args = parser.parse_args()
    anchors = book_ids(json.loads((RES / "textbook.json").read_bytes()))
    stems = {q["text"].strip() for exam in json.loads((RES / "exams.json").read_bytes()) for q in exam["questions"]}
    banks = {}
    for n in dict.fromkeys(args.chapter):
        path = RES / bank_name(n)
        original = path.read_bytes()
        bank = json.loads(original)
        if args.append:
            check(len(args.chapter) == 1, "--append は対象章を1つ選んでください")
            bank = append_questions(bank, json.loads(args.append.read_bytes()), n)
        validate(bank, n, anchors, RES, stems)
        banks[n] = bank
        print(f"第{n}章 {len(bank['questions'])}問")
    from question_patterns import check_patterns
    check_patterns(RES, overrides=banks)
    if args.append:
        save_append(path, original, bank)
    if args.plan or args.publish:
        from figure_style import verify as verify_artwork
        verify_artwork(RES / "images")
        release(R2(), banks, RES, args.publish)
    if args.publish:
        verify_public(banks)


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, TypeError) as error:
        sys.exit(str(error))
