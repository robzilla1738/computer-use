"""Build a versioned, unsigned SDK candidate twice from a clean source archive."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
NUMBER = r"(?:0|[1-9][0-9]*)"
VERSION = rf"{NUMBER}\.{NUMBER}\.{NUMBER}(?:-(?:alpha|beta|rc)\.{NUMBER})?"


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def build(archive, workspace, version, *, test):
    # The archive is produced in this process from the local reviewed checkout.
    with tarfile.open(archive) as source:
        source.extractall(workspace, filter="data")
    checkout, = workspace.iterdir()
    env = dict(os.environ, AUXCU_BUILD_DIR=str(workspace / "build"),
               AUXCU_OUTPUT_DIR=str(workspace / "output"), GIT_ALLOW_PROTOCOL="file")

    def run(*args):
        subprocess.run(args, cwd=checkout, env=env, check=True)

    if test:
        run(sys.executable, "-B", "scripts/check-source.py")
        run("swift", "test")
        run("swift", "run", "--package-path", "Examples/Inspector", "Inspector")
    run("./scripts/package.sh", version)
    return workspace / "output" / f"AuxComputerUseC-{version}.zip"


def release(version, destination):
    if not re.fullmatch(VERSION, version):
        raise ValueError("Use a numeric version like 1.2.3 or 1.2.3-beta.1")
    if destination.is_relative_to(ROOT) or destination.exists():
        raise ValueError("Choose a new output directory outside the checkout")
    if not hasattr(tarfile, "data_filter"):
        raise RuntimeError("Use Python 3.11.4 or newer with tar extraction filters")
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    if os.environ.get("GITHUB_SHA", revision) != revision:
        raise ValueError("The checked-out commit differs from the requested revision")
    with tempfile.TemporaryDirectory(dir=destination.parent) as work:
        scratch = Path(work)
        payload = scratch / "candidate"
        subprocess.run([sys.executable, "-B", "scripts/source.py", "--package", payload],
                       cwd=ROOT, check=True)
        archive = payload / f"computer-use-{revision}.tar.gz"
        first = build(archive, scratch / "first", version, test=True)
        second = build(archive, scratch / "independent-rebuild", version, test=False)
        if sha(first) != sha(second):
            raise ValueError("The independent XCFramework builds differ")
        shutil.copyfile(first, payload / first.name)
        shutil.copyfile(str(first) + ".sha256", payload / (first.name + ".sha256"))
        receipt = {
            "version": version, "commit": revision, "abi": 1, "target": "arm64-apple-macosx15.0",
            "xcode": subprocess.check_output(["xcodebuild", "-version"], text=True).splitlines(),
            "files": {f.name: sha(f) for f in sorted(payload.iterdir())},
        }
        (payload / "release.json").write_text(json.dumps(receipt, indent=2) + "\n")
        checksums = "".join(f"{sha(f)}  {f.name}\n" for f in sorted(payload.iterdir()))
        (payload / "SHA256SUMS").write_text(checksums)
        subprocess.run(["shasum", "-a", "256", "-c", "SHA256SUMS"], cwd=payload, check=True)
        destination.mkdir()
        for path in payload.iterdir():
            shutil.copyfile(path, destination / path.name)
    print(f"Verified unsigned candidate {version} from {revision}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    release(args.version, args.output.resolve())
