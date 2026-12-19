"""Publish a complete QA snapshot. No production prefix or arbitrary target accepted."""
import argparse
import hashlib
import json
import os
import base64
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
from uuid import uuid4

import upload_content_r2 as ota
from content_manifest import CONTENT_FILES
from publish_chapter_practice import RES, check, matches

CHANNEL = "crane-testflight"
PREFIX = CHANNEL + "/"
CATALOG = PREFIX + "_manifest.json"


def prepare(resources=RES):
    from figure_style import verify as verify_artwork
    verify_artwork(resources / "images")
    catalog = json.loads((resources / "_manifest.json").read_bytes())
    check(catalog["appId"] == "crane" and catalog["schema"] == 1, "同梱教材の識別子が不正です")
    files = catalog["files"]
    sources = {"content/" + name: resources / name for name in CONTENT_FILES}
    for path in (resources / "images").iterdir():
        if path.suffix in (".jpg", ".png", ".svg"):
            sources["content/images/" + path.name] = path
    check(files.keys() == sources.keys(), "教材と同梱目録に過不足があります。content_manifest.py で更新してください")
    for key, path in sources.items():
        check(matches(files[key], path.read_bytes()), "目録とファイルが不一致 " + key)
    catalog["appId"] = CHANNEL
    catalog["generatedAt"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    return catalog, sources


def object_key(key, entry):
    return PREFIX + "objects/" + entry["sha256"] + Path(key).suffix


def connect():
    import boto3
    from botocore.config import Config
    ota.load_env_file()
    endpoint = os.environ.get("R2_ENDPOINT", "").strip() or (
        "https://" + os.environ["R2_ACCOUNT_ID"].strip() + ".r2.cloudflarestorage.com")
    check(endpoint.startswith("https://") and endpoint.rstrip("/").endswith(".r2.cloudflarestorage.com"),
          "R2の接続先を確認してください")
    return boto3.client("s3", endpoint_url=endpoint,
        aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"].strip(),
        aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"].strip(),
        config=Config(signature_version="s3v4", region_name="auto", connect_timeout=10,
                      read_timeout=60, max_pool_connections=12, retries={"max_attempts": 4})), os.environ["R2_BUCKET"].strip()


def publish(client, bucket, catalog, sources):
    check(catalog["appId"] == CHANNEL and catalog["schema"] == 1, "テスト用目録が必要です")
    try:
        response = client.get_object(Bucket=bucket, Key=CATALOG)
        old = json.loads(response["Body"].read())
        check(old["appId"] == CHANNEL and old["schema"] == 1, "異なる配信先です")
        condition = {"IfMatch": response["ETag"]}
    except client.exceptions.NoSuchKey:
        old = {"files": {}}
        condition = {"IfNoneMatch": "*"}
    existing = {}
    for page in client.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=PREFIX + "objects/"):
        existing.update({obj["Key"]: obj["Size"] for obj in page.get("Contents", [])})
    todo = {}
    for key, entry in catalog["files"].items():
        dest = object_key(key, entry)
        if existing.get(dest) != entry["size"]:
            todo[dest] = key

    def upload(item):
        dest, key = item
        data = sources[key].read_bytes()
        check(matches(catalog["files"][key], data), "検証後の変更 " + key)
        client.put_object(Bucket=bucket, Key=dest, Body=data, ContentType=ota.content_type(key),
                          CacheControl="public, max-age=31536000, immutable",
                          ContentMD5=base64.b64encode(hashlib.md5(data).digest()).decode())

    print(f"{PREFIX} 更新対象 {len(todo)} 件 / {len(sources)} 件", flush=True)
    with ThreadPoolExecutor(max_workers=10) as workers:
        list(workers.map(upload, todo.items()))
    if old["files"] == catalog["files"]:
        return old
    # Existing snapshots remain usable until the last, conditional manifest write.
    blob = json.dumps(catalog, sort_keys=True, separators=(",", ":")).encode()
    client.put_object(Bucket=bucket, Key=CATALOG, Body=blob, ContentType="application/json",
                      CacheControl="no-store", **condition)
    return catalog


def verify(catalog):
    def read(key):
        req = Request("https://content.safa-lang.com/" + key + "?check=" + uuid4().hex,
                      headers={"User-Agent": "CraneExam/1 CFNetwork/1568.200.51 Darwin/24.1.0",
                               "Cache-Control": "no-store"})
        with urlopen(req, timeout=40) as res:
            return res.read()
    from figure_style import read as read_style
    reviewed_images = read_style("reviews.json")
    check(json.loads(read(CATALOG)) == catalog, "配信目録を確認できません")
    for key, entry in catalog["files"].items():
        if key.endswith(".json") or "study_crane_" in key or Path(key).name in reviewed_images:
            data = read(object_key(key, entry))
            check(matches(entry, data), "公開データの不一致 " + key)
            if key == "content/textbook.json":
                print("配信教材 第1章", len(json.loads(data)["chapters"][0]["sections"]), "節")
    print("TestFlight 配信確認", catalog["generatedAt"])


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--publish", action="store_true")
    args.add_argument("--verify", action="store_true")
    options = args.parse_args()
    manifest, paths = prepare()
    print(CHANNEL, len(paths), "files")
    if options.publish:
        manifest = publish(*connect(), manifest, paths)
    if options.verify:
        if not options.publish:
            client, bucket = connect()
            current = json.loads(client.get_object(Bucket=bucket, Key=CATALOG)["Body"].read())
            check(current["appId"] == CHANNEL and current["files"] == manifest["files"], "配信内容が異なります")
            manifest = current
        verify(manifest)
