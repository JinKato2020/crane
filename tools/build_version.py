"""Reserve one patch version per iOS build, including retries without a new commit."""
from pathlib import Path
import argparse
import os
import re
import subprocess


def next_version(floor, refs):
    major, minor, patch = map(int, floor.split("."))
    pattern = re.compile(rf"refs/tags/(?:ios/)?v{major}\.{minor}\.(\d+)(?:\+\d+)?$")
    taken = [int(m[1]) for ref in refs if (m := pattern.search(ref))]
    return f"{major}.{minor}.{max(patch, max(taken, default=-1) + 1)}"


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--reserve", action="store_true")
    args.add_argument("--expected", default="")
    opts = args.parse_args()
    config = Path("project.yml").read_text(encoding="utf-8")
    floor = re.search(r'^\s*MARKETING_VERSION:\s*"(\d+\.\d+\.\d+)"', config, re.M)[1]
    refs = subprocess.check_output(["git", "ls-remote", "--refs", "--tags", "origin"], text=True)
    version = next_version(floor, refs.splitlines())
    if opts.expected and version != opts.expected:
        raise SystemExit(f"Requested {opts.expected}, next available is {version}. Do not reuse a version.")
    if opts.reserve:
        tag = f"refs/tags/ios/v{version}"
        # No force push. Concurrent reservations may not overwrite an existing tag.
        subprocess.run(["git", "push", "origin", f"HEAD:{tag}"], check=True)
        for key, value in [("GITHUB_OUTPUT", f"version={version}"), ("GITHUB_STEP_SUMMARY", f"## iOS v{version}")]:
            with open(os.environ[key], "a", encoding="utf-8") as output:
                print(value, file=output)
    print(version)


if __name__ == "__main__":
    main()
