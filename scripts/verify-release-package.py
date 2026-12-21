"""Check the release envelope against Git; this does not replace native tests."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zipfile


def git(*args):
    return subprocess.check_output(["git", "-c", "core.fsmonitor=false", *args])


def verify(tag):
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag):
        raise ValueError("expected a version tag")
    metadata = json.loads(Path("update.json").read_text(encoding="utf-8"))
    if metadata["name"] != "tigr_http" or metadata["latest"] != tag:
        raise ValueError("module name/latest does not match the requested release")
    entry = metadata["versions"][tag]
    filename = f"tigr_http-{tag}.zip"
    expected_url = f"https://github.com/conkiubebong/tigr_http/releases/download/{tag}/{filename}"
    if entry["url"] != expected_url:
        raise ValueError("release URL must name the official versioned GitHub asset")
    source = entry["source_commit"]
    if not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("source_commit must be a full Git commit")
    subprocess.run(["git", "-c", "core.fsmonitor=false", "merge-base", "--is-ancestor", source, "HEAD"], check=True)
    source_tree = git("rev-parse", source + ":tigr_http").strip()
    if source_tree != git("rev-parse", "HEAD:tigr_http").strip():
        raise ValueError("archive source differs from the tagged module tree")
    archive = Path("releases") / filename
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest != entry["sha256"]:
        raise ValueError("ZIP SHA-256 differs from update.json")
    sidecar = archive.with_suffix(".zip.sha256").read_text(encoding="ascii").split()
    if sidecar != [digest, filename]:
        raise ValueError("checksum sidecar differs from update.json")
    files = git("ls-tree", "-r", "--name-only", "-z", source, "--", "tigr_http").decode().split("\0")
    expected = {name for name in files if name}
    with zipfile.ZipFile(archive) as package:
        entries = package.infolist()
        if not 1 <= len(entries) <= 2048 or archive.stat().st_size > 67108864:
            raise ValueError("ZIP exceeds installer bounds")
        for item in entries:
            if item.compress_type != zipfile.ZIP_STORED or item.compress_size != item.file_size:
                raise ValueError("installer requires ZIP_STORED entries")
            if item.flag_bits & ~0x800 or (item.external_attr >> 16) & 0xF000 == 0xA000:
                raise ValueError("installer requires unencrypted regular entries")
            if not item.filename.isascii() or len(item.filename) > 512:
                raise ValueError("installer requires portable ASCII paths")
            parts = item.filename.rstrip("/").split("/")
            for part in parts:
                if (not re.fullmatch(r"[A-Za-z0-9_ .-]{1,100}", part)
                        or part[0] in ". " or part[-1] in ". "):
                    raise ValueError("unsafe installer path: " + item.filename)
                stem = part.split(".")[0].upper()
                if stem in {"CON", "PRN", "AUX", "NUL"} or re.fullmatch(r"(?:COM|LPT)[0-9]", stem):
                    raise ValueError("reserved installer path: " + item.filename)
        names = [item.filename for item in package.infolist() if not item.is_dir()]
        if len(names) != len(set(names)) or set(names) != expected:
            raise ValueError("ZIP file inventory differs from source")
        if package.testzip() is not None:
            raise ValueError("ZIP CRC check failed")
        for name in names:
            if package.read(name) != git("show", source + ":" + name):
                raise ValueError("ZIP content differs from source: " + name)
    for required in ("tigr_http/__init__.tg", "tigr_http/LICENSE", "tigr_http/LICENSE-UPSTREAM"):
        if required not in expected:
            raise ValueError("missing package entry: " + required)
    result = {"tag": tag, "source_commit": source, "module_tree": source_tree.decode(),
              "asset": str(archive), "sha256": digest, "files": len(expected),
              "native_tests": "separate prerequisite; not executed by this envelope check"}
    Path("release-envelope.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True)
    verify(parser.parse_args().tag)
