#!/usr/bin/env python3
"""Writes minecraftinstance.json, the CurseForge app's instance file, for a clone that has none.

Lists the files of mods.json that CurseForge knows and that are on disk, so run ./fetch.sh first.
See docs/features/instance-file.md.
"""
import argparse
import datetime
import hashlib
import json
import os
import struct
import sys
import uuid
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK_NAME = "__PACK_NAME__"
FORGE_VERSION = "__FORGE_VERSION__"
MINECRAFT_VERSION = "1.20.1"
GAME_ID = 432  # Minecraft on CurseForge
NEVER = "0001-01-01T00:00:00"
FILE = "minecraftinstance.json"

# mods.json list -> the launcher's category section. Shader packs aren't here: no launcher file to copy the
# section from was available, and the app doesn't need them listed to run the pack.
SECTIONS = {
    "mods": {"id": 8, "gameId": GAME_ID, "name": "Mods", "packageType": 6, "path": "mods",
             "initialInclusionPattern": ".", "gameCategoryId": 6},
    "resourcepacks": {"id": 9, "gameId": GAME_ID, "name": "Resource Packs", "packageType": 3, "path": "resourcepacks",
                      "initialInclusionPattern": r"([^\/\\]+\.zip)$", "extraIncludePattern": r"([^\/\\]+\.zip)$",
                      "gameCategoryId": 12},
}


def fingerprint(data):
    """CurseForge's file fingerprint: MurmurHash2 (seed 1) of the bytes without whitespace."""
    data = data.translate(None, b"\t\n\r ")
    m, mask = 0x5BD1E995, 0xFFFFFFFF
    h = 1 ^ (len(data) & mask)
    whole = len(data) & ~3
    for (k,) in struct.iter_unpack("<I", memoryview(data)[:whole]):
        k = (k * m) & mask
        k = ((k ^ (k >> 24)) * m) & mask
        h = ((h * m) & mask) ^ k
    if whole < len(data):
        h = ((h ^ int.from_bytes(data[whole:], "little")) * m) & mask
    h = ((h ^ (h >> 13)) * m) & mask
    return h ^ (h >> 15)


def inspect(path):
    """What addon() needs to know about a file, or None if it isn't there."""
    if not path.is_file():
        return None
    data = path.read_bytes()
    return {"size": len(data), "sha1": hashlib.sha1(data).hexdigest(), "md5": hashlib.md5(data).hexdigest(),
            "fingerprint": fingerprint(data)}


def mod_loader(forge, install, instances):
    """The baseModLoader block, and where it came from."""
    name = f"forge-{forge}"
    # Another instance on the same build has the complete block, install profile included.
    for path in sorted(instances.glob(f"*/{FILE}")):
        try:
            loader = json.loads(path.read_text(encoding="utf-8")).get("baseModLoader") or {}
        except (OSError, ValueError, AttributeError):
            continue
        complete = loader.get("versionJson") and loader.get("installProfileJson")
        if complete and loader.get("name") == name and loader.get("minecraftVersion") == MINECRAFT_VERSION:
            return loader, f"copied from {path.parent.name}"
    full = f"{MINECRAFT_VERSION}-{forge}"
    version = install / "versions" / name / f"{name}.json"
    installed = version.is_file()
    return {
        "forgeVersion": forge,
        "name": name,
        "type": 1,
        "downloadUrl": f"https://modloaders.forgecdn.net/647622546/maven/net/minecraftforge/forge/{full}/forge-{full}.jar",
        "filename": f"forge-{full}.jar",
        "installMethod": 3,
        "latest": False,
        "recommended": False,
        "versionJson": version.read_text(encoding="utf-8") if installed else None,
        "librariesInstallLocation": "{0}/libraries/net/minecraftforge/forge/" + full,
        "minecraftVersion": MINECRAFT_VERSION,
        "installProfileJson": None,
    }, "from the installed Forge, without its install profile" if installed else "name only, this Forge build isn't installed"


def addon(entry, kind, info, root, guid, now):
    section = SECTIONS[kind]
    name, project, file_id = entry["file"], entry["projectId"], entry["fileId"]
    # fetch --generate uses another source only when the author opted out of third-party downloads.
    open_download = entry["source"] == "curseforge"
    page = entry.get("page") or ""
    site = page.split("/files/")[0] if page.startswith("https://www.curseforge.com/") else None
    return {
        "instanceID": str(uuid.uuid4()),
        "modSource": 0,
        "addonID": project,
        "gameID": GAME_ID,
        "categoryClassID": section["gameCategoryId"],
        "categorySection": section,
        "categoryIds": [],
        "gameInstanceID": guid,
        "name": site.rsplit("/", 1)[-1].replace("-", " ").title() if site else os.path.splitext(name)[0],
        "modFolderPath": str(root / kind),
        "fileNameOnDisk": name,
        "authors": [],
        "primaryAuthor": None,
        "primaryCategoryId": 0,
        "packageType": section["packageType"],
        "webSiteURL": site,
        "issuesURL": None,
        "wikiURL": None,
        "thumbnailUrl": None,
        "tags": [],
        "installedFile": {
            "id": file_id,
            "fileName": name,
            "fileDate": NEVER,
            "fileLength": info["size"],
            "releaseType": 1,
            "fileStatus": 4,
            "downloadUrl": entry.get("url") if open_download else None,
            "isAlternate": False,
            "alternateFileId": 0,
            "serverPackFileId": 0,
            "dependencies": [],
            "isAvailable": True,
            "modules": [],
            "packageFingerprint": info["fingerprint"],
            "gameVersion": [MINECRAFT_VERSION],
            "sortableGameVersion": [],
            "isCompatibleWithClient": False,
            "isEarlyAccessContent": False,
            "restrictProjectFileAccess": 0,
            "projectStatus": 4,
            "projectId": project,
            "fileNameOnDisk": name,
            "hashes": [{"type": 1, "value": entry["sha1"]}, {"type": 2, "value": info["md5"]}],
        },
        "dateInstalled": now,
        "dateUpdated": now,
        "status": 5,  # up to date
        "installSource": 0,
        "preferenceReleaseType": None,
        "preferenceAutoInstallUpdates": None,
        "preferenceAlternateFile": False,
        "isEnabled": True,
        "isLocked": False,
        "filePaths": [str(root / kind / name)],
        "preferenceIsIgnored": False,
        "isModified": False,
        "isWorkingCopy": False,
        "isFuzzyMatch": False,
        "manifestName": None,
        "installedTargets": [],
        "latestFile": None,
        "allowModDistribution": open_download,
        "exportDisabledReason": 0,
        "groupId": None,
    }


def addons(manifest, root, guid, now):
    """The addons to list, and the files that should be on disk but aren't."""
    wanted = [(kind, entry) for kind in SECTIONS for entry in manifest.get(kind, [])
              if entry.get("projectId") and entry.get("fileId")]
    found, missing = [], []
    paths = {root / kind / entry["file"] for kind, entry in wanted}
    # Fingerprinting is slow in Python (about 10 MB/s), so spread it over a few processes, biggest files first.
    paths = sorted(paths, key=lambda p: p.stat().st_size if p.is_file() else 0, reverse=True)
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as pool:
        infos = dict(zip(paths, pool.map(inspect, paths)))
    for kind, entry in wanted:
        info = infos[root / kind / entry["file"]]
        if info is None or info["sha1"] != entry["sha1"]:
            missing.append(f"{kind}/{entry['file']}")
        else:
            found.append(addon(entry, kind, info, root, guid, now))
    return found, missing


def main():
    parser = argparse.ArgumentParser(description=f"Write {FILE} for a clone that has none. Run ./fetch.sh first.")
    parser.add_argument("--name", default=PACK_NAME, help="instance name in the app (default: %(default)s)")
    parser.add_argument("--forge", default=FORGE_VERSION, help="Forge build, e.g. 47.4.10 (default: %(default)s)")
    parser.add_argument("--memory", type=int, metavar="MB", help="heap size (default: the app's own setting)")
    parser.add_argument("--force", action="store_true", help=f"replace an existing {FILE}, keeping it as a .bak file")
    args = parser.parse_args()
    if not args.forge[:1].isdigit():
        parser.error(f"--forge must be a version such as 47.4.10 (got {args.forge})")
    if args.memory is not None and args.memory <= 0:
        parser.error("--memory must be positive")

    target = ROOT / FILE
    if target.exists() and not args.force:
        sys.exit(f"{FILE} already exists. The app keeps more in it than this script can write; pass --force to replace it.")
    install = Path(os.environ.get("MC_INSTALL") or Path.home() / "Documents/curseforge/minecraft/Install")
    manifest = json.loads((ROOT / "mods.json").read_text(encoding="utf-8"))
    guid = str(uuid.uuid4())
    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")
    loader, origin = mod_loader(args.forge, install, ROOT.parent)
    listed, missing = addons(manifest, ROOT, guid, now)
    if missing:
        sys.exit("Missing or different from mods.json, run ./fetch.sh first:\n  " + "\n  ".join(missing))

    instance = {
        "baseModLoader": loader,
        "isUnlocked": True,
        "javaArgsOverride": None,
        "lastPlayed": NEVER,
        "playedCount": 0,
        "timePlayed": 0,
        "manifest": None,
        "fileDate": NEVER,
        "installedModpack": None,
        "projectID": 0,
        "fileID": 0,
        "customAuthor": None,
        "modpackOverrides": [],
        "isMemoryOverride": args.memory is not None,
        "allocatedMemory": args.memory or 0,
        "memoryAllocatedType": 1 if args.memory else 0,
        "profileImagePath": None,
        "groupId": None,
        "isVanilla": False,
        "guid": guid,
        "gameTypeID": GAME_ID,
        "installPath": str(ROOT) + os.sep,
        "name": args.name,
        "cachedScans": [],
        "isValid": True,
        "lastPreviousMatchUpdate": NEVER,
        "lastRefreshAttempt": NEVER,
        "isEnabled": True,
        "gameVersion": MINECRAFT_VERSION,
        "gameVersionFlavor": None,
        "gameVersionTypeId": None,
        "preferenceAlternateFile": False,
        "preferenceAutoInstallUpdates": False,
        "preferenceDeleteOrphanedDependencies": False,
        "preferenceDeleteSavedVariables": False,
        "preferenceReleaseType": 1,
        "preferenceModdingFolderPath": None,
        "syncProfile": {
            "PreferenceEnabled": False,
            "PreferenceAutoSync": True,
            "PreferenceAutoDelete": False,
            "PreferenceBackupSavedVariables": False,
            "GameInstanceGuid": "00000000-0000-0000-0000-000000000000",
            "SyncProfileID": 0,
            "SavedVariablesProfile": None,
            "LastSyncDate": NEVER,
        },
        "installDate": now,
        "installedAddons": listed,
        "installedGamePrerequisites": [],
        "wasNameManuallyChanged": False,
        "wasGameVersionTypeIdManuallyChanged": False,
    }
    # Written aside first, so a failure never leaves a half-written file.
    partial = ROOT / ".cache" / FILE
    partial.parent.mkdir(exist_ok=True)
    partial.write_text(json.dumps(instance, ensure_ascii=False), encoding="utf-8")
    if target.exists():
        backup = ROOT / f"{FILE}.{datetime.datetime.now():%Y%m%d-%H%M%S}.bak"
        target.rename(backup)
        print(f"Kept the old file as {backup.name}")
    partial.replace(target)
    print(f"Wrote {FILE}: {args.name}, Minecraft {MINECRAFT_VERSION}, {loader['name']} ({origin}), {len(listed)} addons")


if __name__ == "__main__":
    main()
