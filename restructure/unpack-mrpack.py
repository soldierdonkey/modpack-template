#!/usr/bin/env python3
"""Unpacks a Modrinth .mrpack into an instance folder. See restructure/README.md.

    python3 -I restructure/unpack-mrpack.py <pack.mrpack> <instance-dir> [--dry-run]
    python3 -I restructure/unpack-mrpack.py <pack.mrpack> <instance-dir> --manifest

Without --manifest: downloads every client file listed in modrinth.index.json, checking its size and SHA-1, then copies overrides/
and client-overrides/ on top. Never replaces a file that differs from what it would write, except an override
replacing another file from the same pack.

With --manifest (after new-pack.sh): only adds the index's mods, resource packs and shader packs to <instance-dir>/mods.json,
with the index's URL and SHA-1, for ./fetch.sh --generate to keep.
"""
import argparse
import hashlib
import json
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

INDEX = "modrinth.index.json"
# The download hosts the mrpack format allows.
HOSTS = {"cdn.modrinth.com", "github.com", "raw.githubusercontent.com", "gitlab.com"}
OVERRIDES = ("overrides/", "client-overrides/")  # later wins


def die(message):
    sys.exit(f"unpack-mrpack: {message}")


def target(root, name):
    """root/name, refusing anything that would land outside root or in a git folder."""
    parts = PurePosixPath(name).parts
    if not parts or name.startswith("/") or "\\" in name or ":" in name or ".." in parts or ".git" in parts:
        die(f"unsafe path in the pack: {name!r}")
    path = root.joinpath(*parts)
    if root not in path.resolve().parents:  # also catches a symlink that leads outside
        die(f"unsafe path in the pack: {name!r}")
    return path


def download(entry):
    for url in entry["downloads"]:
        parsed = urllib.parse.urlparse(url)
        if parsed.scheme != "https" or parsed.hostname not in HOSTS:
            die(f"{entry['path']}: download host not allowed: {url}")
        request = urllib.request.Request(url, headers={"User-Agent": "unpack-mrpack"})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                data = response.read(entry["fileSize"] + 1)
        except OSError as error:
            print(f"  {url}: {error}", file=sys.stderr)
            continue
        if len(data) == entry["fileSize"] and hashlib.sha1(data).hexdigest() == entry["hashes"]["sha1"]:
            return data
        print(f"  {url}: size or SHA-1 mismatch", file=sys.stderr)
    die(f"no working download for {entry['path']}")


def seed_manifest(root, entries, overrides):
    """Adds the Modrinth-hosted mods, resource packs and shader packs that mods.json doesn't list yet."""
    path = root / "mods.json"
    if not path.is_file():
        die(f"{path} not found: run new-pack.sh first")
    manifest = json.loads(path.read_text(encoding="utf-8"))
    added = 0
    for entry in entries:
        name = PurePosixPath(entry["path"])
        folder, url = str(name.parent), entry["downloads"][0]
        if entry["path"] in overrides or {"mods": ".jar", "resourcepacks": ".zip", "shaderpacks": ".zip"}.get(folder) != name.suffix:
            continue
        listed = manifest.setdefault(folder, [])
        parts = urllib.parse.urlparse(url).path.split("/")  # /data/<project>/versions/<version>/<file>
        if any(e["file"] == name.name for e in listed) or not url.startswith("https://cdn.modrinth.com/data/"):
            continue
        new = {"file": name.name, "source": "modrinth", "sha1": entry["hashes"]["sha1"], "size": entry["fileSize"], "url": url}
        if len(parts) > 4 and parts[3] == "versions":
            new["page"] = f"https://modrinth.com/mod/{parts[2]}/version/{parts[4]}"
        listed.append(new)
        added += 1
    path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Added {added} entries to {path}. Now run ./fetch.sh --generate there.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("pack", type=Path)
    parser.add_argument("instance", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="list what would be written")
    mode.add_argument("--manifest", action="store_true", help="only seed mods.json from the index")
    args = parser.parse_args()
    root = args.instance.resolve()
    if not root.is_dir():
        die(f"{root} is not a folder: create the instance first")

    with zipfile.ZipFile(args.pack) as pack:
        index = json.loads(pack.read(INDEX))
        if index.get("formatVersion") != 1 or index.get("game") != "minecraft":
            die(f"{INDEX}: unsupported format")
        deps = ", ".join(f"{k} {v}" for k, v in sorted(index["dependencies"].items()))
        print(f"{index['name']} {index['versionId']} ({deps})")

        overrides = {}
        for prefix in OVERRIDES:
            for info in pack.infolist():
                if info.filename.startswith(prefix) and not info.is_dir():
                    overrides[info.filename[len(prefix):]] = info
        downloads, skipped = [], []
        for entry in index["files"]:
            (skipped if entry.get("env", {}).get("client") == "unsupported" else downloads).append(entry)

        if args.manifest:
            seed_manifest(root, downloads, overrides)
            return

        # Check every path and conflict before writing anything.
        conflicts = []
        for entry in downloads:
            path = target(root, entry["path"])
            if entry["path"] not in overrides and path.exists() \
                    and hashlib.sha1(path.read_bytes()).hexdigest() != entry["hashes"]["sha1"]:
                conflicts.append(entry["path"])
        for name, info in overrides.items():
            path = target(root, name)
            if path.exists() and path.read_bytes() != pack.read(info):
                conflicts.append(name)
        if conflicts:
            die("these exist with other contents, nothing was written:\n  " + "\n  ".join(sorted(conflicts)))

        if args.dry_run:
            for name in sorted({e["path"] for e in downloads} | set(overrides)):
                print(("override  " if name in overrides else "download  ") + name)
        else:
            for number, entry in enumerate(downloads, 1):
                path = target(root, entry["path"])
                if entry["path"] in overrides or path.exists():
                    continue
                print(f"[{number}/{len(downloads)}] {entry['path']}")
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(download(entry))
            for name, info in overrides.items():
                path = target(root, name)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(pack.read(info))

    verb = "Would write" if args.dry_run else "Wrote"
    print(f"{verb} {len(downloads)} downloads and {len(overrides)} override files to {root}")
    for entry in skipped:
        print(f"skipped (server only): {entry['path']}")


if __name__ == "__main__":
    main()
