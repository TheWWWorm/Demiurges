"""Receive a short-lived, encrypted list of downloads for this exact public commit."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from urllib.parse import urlparse


def run(*args, **kwargs):
    return subprocess.check_output(args, **kwargs).decode().strip()


def require(condition, message):
    if not condition:
        raise SystemExit(message)


branch = os.environ["GITHUB_REF_NAME"]
require(re.fullmatch(r"release-transfer-\d+-\d+", branch), "Unexpected transfer branch")
head = run("git", "rev-parse", "HEAD^")
require(run("git", "diff", "--name-only", "HEAD^", "HEAD") == "transfer.gpg", "Unexpected transfer files")
payload = json.loads(run("gpg", "--quiet", "--batch", "--pinentry-mode", "loopback", "--passphrase-fd", "0",
                         "--decrypt", "transfer.gpg", input=os.environ.pop("RELEASE_HANDOFF").encode()))
require(payload["head"] == head and payload["branch"] == branch, "Wrong release target")
version = payload["version"]
require(re.fullmatch(r"\d+\.\d+\.\d+", version), "Invalid version")
require(f'config/version="{version}"' in Path("game/project.godot").read_text(), "Version mismatch")
launcher = json.loads(Path("launcher/package.json").read_text())["version"]
expected = {f"Demiurges-{version}-{suffix}" for suffix in (
    "windows-x86_64.zip", "game-windows-x86_64.zip", "android.apk", "web.zip", "macos-universal.zip", "linux-x86_64.tar.gz")}
expected.update({f"Demiurges-Launcher-{launcher}-windows-x86_64.zip", "launcher-update.json", "SHA256SUMS"})
require(set(payload["files"]) == expected, "Unexpected release files")
repo = os.environ["GITHUB_REPOSITORY"]
tag = "v" + version
with tempfile.TemporaryDirectory() as folder:
    paths = []
    hashes = {}
    for name, item in payload["files"].items():
        url = urlparse(item["url"])
        require(url.scheme == "https" and url.netloc == "release-assets.githubusercontent.com", "Unexpected download host")
        path = Path(folder) / name
        result = subprocess.run(["curl", "--silent", "--fail", "--retry", "3", "-o", str(path), item["url"]])
        require(result.returncode == 0, f"Could not download {name}")
        with path.open("rb") as stream:
            hashes[name] = hashlib.file_digest(stream, "sha256").hexdigest()
        require(hashes[name] == item["sha256"], f"Checksum mismatch for {name}")
        paths.append(str(path))
        print("Verified", name, flush=True)
    sums = "".join(f"{hashes[n]}  {n}\n" for n in sorted(expected - {"SHA256SUMS"}))
    require((Path(folder) / "SHA256SUMS").read_text() == sums, "Inconsistent SHA256SUMS")
    if payload["publish"] is True:
        require(run("gh", "api", f"repos/{repo}/git/ref/tags/{tag}", "--jq", ".object.sha") == head, "Tag moved")
        require(run("gh", "api", f"repos/{repo}/git/ref/heads/main", "--jq", ".object.sha") == head, "Main moved")
        notes = Path(folder) / "notes.md"
        notes.write_text(payload["notes"])
        run("gh", "release", "create", tag, "--verify-tag", "--draft", "--title", f"Demiurges {version}",
            "--notes-file", str(notes), *paths)
        assets = json.loads(run("gh", "release", "view", tag, "--json", "assets"))["assets"]
        require({a["name"]: a["digest"] for a in assets} == {n: "sha256:" + h for n,h in hashes.items()}, "Upload mismatch")
        print(run("gh", "release", "edit", tag, "--draft=false", "--latest"))
    else:
        print("Verification only. No release created.")
# The sender treats deletion as acknowledgement only after all checks pass.
run("gh", "api", "-X", "DELETE", f"repos/{repo}/git/refs/heads/{branch}")
