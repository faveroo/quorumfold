"""Check every locked Hex release, including development tools. Requires Python 3.11+."""
import hashlib
import json
import re
import tomllib
import urllib.request
from pathlib import Path


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "quorumfold-dependency-audit"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return response.read()


packages = tomllib.loads(Path("manifest.toml").read_text(encoding="utf-8"))["packages"]
for package in packages:
    name, version = package["name"], package["version"]
    if package["source"] != "hex" or not re.fullmatch(r"[a-z][a-z0-9_]*", name):
        raise SystemExit("Unrecognized dependency source")
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise SystemExit("Unexpected dependency version")
    release = json.loads(fetch(f"https://hex.pm/api/packages/{name}/releases/{version}"))
    archive = fetch(f"https://repo.hex.pm/tarballs/{name}-{version}.tar")
    expected = package["outer_checksum"].lower()
    if hashlib.sha256(archive).hexdigest() != expected or release["checksum"].lower() != expected:
        raise SystemExit(f"{name} {version}: checksum discrepancy")
    if release["retirement"] or release["security_advisories"] != []:
        raise SystemExit(f"{name} {version}: retired release or published advisory; inspect Hex")
    print(f"{name} {version}: archive verified, active release, zero Hex advisories")
