"""Publish the verified Android artifacts for one main-branch workflow run."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def publish(artifacts, revisions):
    repo = os.environ["GITHUB_REPOSITORY"]
    url = f"https://github.com/{repo}"
    pages = json.loads(subprocess.check_output([
        "gh", "api", "--paginate", "--slurp", f"repos/{repo}/releases?per_page=100"
    ]))
    releases = {r["tag_name"]: r for page in pages for r in page}
    highest = max((int(tag[6:]) for tag, r in releases.items()
                   if re.fullmatch(r"build-[0-9]+", tag) and not r["draft"]
                   and not r["prerelease"]), default=0)

    missing = []
    for revision in revisions:
        code, sha = revision["code"], revision["sha"]
        tag = f"build-{code}"
        apk = artifacts / f"Witch-{code}-{sha}" / f"Witch-{code}.apk"
        sums = apk.with_name("SHA256SUMS.txt")
        previous = releases.get(tag)
        if previous and not previous["draft"]:
            print(f"Already published {tag}, keeping the original files.")
            continue
        if not apk.exists():
            missing.append(tag)
            continue
        with apk.open("rb") as file:
            digest = hashlib.file_digest(file, "sha256").hexdigest()
        if sums.read_text().strip() != f"{digest}  {apk.name}":
            sys.exit(f"Checksum mismatch for {apk.name}")

        notes = (f"[Download {apk.name}]({url}/releases/download/{tag}/{apk.name}) "
                 f"for Android (ARM).\n\n"
                 f"[Commit {sha[:7]}]({url}/commit/{sha}) · "
                 f"[Build log]({url}/actions/runs/{os.environ['GITHUB_RUN_ID']})")
        options = ["--target", sha, "--title", f"Witch — Build {code}", "--notes", notes,
                   "--latest=true" if code > highest else "--latest=false"]
        if previous:
            # An interrupted upload can leave a draft. Only replace draft assets.
            subprocess.run(["gh", "release", "upload", tag, apk, sums, "--clobber"], check=True)
            subprocess.run(["gh", "release", "edit", tag, "--draft=false", *options], check=True)
        else:
            subprocess.run(["gh", "release", "create", tag, apk, sums, *options], check=True)
        highest = max(highest, code)

    if missing:
        sys.exit("Missing Android artifacts for " + ", ".join(missing))


if __name__ == "__main__":
    publish(Path(sys.argv[1]), json.loads(os.environ["REVISIONS"])["include"])
