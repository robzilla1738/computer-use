#!/usr/bin/env python3
"""Reject local workstation dependencies before the standalone SDK build."""

import argparse
import json
import os
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRATCH = Path(os.environ.get("AUXCU_BUILD_DIR", ROOT / ".build")) / "source-check"
IGNORE = {".git", ".build", ".swiftpm", "dist", "DerivedData", "__pycache__"}
LOCAL_PATH = re.compile(
    r"/(?:Users|home|Volumes)/[^/\s]+/|/private/(?:tmp|var/folders)/"
    r"|(?:\$\{?HOME\}?|~)/|(?<![\w$])(?:out|private)/[\w.-]+/"
)
RELATIVE_PATH = re.compile(r"""["']((?:\.\./)+[^"'\n]*)["']""")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def check_files():
    for base, directories, files in os.walk(ROOT):
        directories[:] = [name for name in directories if name not in IGNORE]
        for name in directories + files:
            path = Path(base, name)
            relative = path.relative_to(ROOT)
            require(not path.is_symlink(), f"Unexpected symlink in SDK source {relative}")
            if path.is_dir() or path.suffix not in {".swift", ".h", ".c", ".py", ".sh", ".yml", ".modulemap"}:
                continue
            for line_number, text in enumerate(path.read_text().splitlines(), start=1):
                location = f"{relative} line {line_number}"
                require(not LOCAL_PATH.search(text), f"Workstation path in {location}")
                for match in RELATIVE_PATH.finditer(text):
                    destination = (path.parent / match[1]).resolve()
                    require(destination == ROOT or ROOT in destination.parents, f"Path leaves the SDK in {location}")


def dependencies(package):
    manifest = subprocess.check_output([
        "swift", "package", "--package-path", str(package),
        "--scratch-path", str(SCRATCH / "manifest"), "--cache-path", str(SCRATCH / "cache"),
        "dump-package",
    ])
    return json.loads(manifest)["dependencies"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="Check the stripped library for embedded build paths")
    options = parser.parse_args()
    if options.archive:
        text = options.archive.read_bytes().decode("latin-1")
        require(not LOCAL_PATH.search(text), "Workstation path embedded in the static library.")
        return
    check_files()
    require(not dependencies(ROOT), "The SDK must build without external package dependencies.")
    for package in ("Examples/Inspector", "Rigs"):
        found = dependencies(ROOT / package)
        local = found[0].get("fileSystem", []) if len(found) == 1 else []
        require(len(local) == 1 and Path(local[0]["path"]).resolve() == ROOT,
                f"{package} must depend only on this SDK.")
    print("Standalone SDK source and SwiftPM dependencies verified.")


if __name__ == "__main__":
    main()
