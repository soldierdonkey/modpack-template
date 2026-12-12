#!/usr/bin/env bash
# Creates a new modpack repository from this template. See TEMPLATE.md.
#
#   ./new-pack.sh <target-dir> <pack_id> "<Pack Name>" [options]
#   ./new-pack.sh ../Frostbite frostbite "Frostbite" --description "A frozen-sea survival pack."
#
# <target-dir> is usually the CurseForge instance folder (create the instance in the app first). It may exist,
# but must not be a git repo yet, and no template file may already exist in it.
#
# The template's git submodules are added to the new pack from their own repos, at the commits recorded here,
# so this needs network access and a git clone of the template.
#
# Options:
#   --description TEXT  one sentence for README.md (default: a TODO)
#   --author NAME       mod author (default: git config user.name)
#   --group GROUP       Java group, e.g. io.github.name (default: io.github.<author, lowercased>)
#   --forge VERSION     Forge build, e.g. 47.4.10 (default: from <target-dir>/minecraftinstance.json, else 47.4.10)
#   --rcon-port PORT    run-pack's command listener port, unique per instance (default: 25578)
#   --no-git            don't run git init; submodules are then left out, with the commands to add them
#   --force-version     continue when minecraftinstance.json isn't Minecraft 1.20.1 with Forge
set -euo pipefail

usage() { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-1}"; }
[ $# -ge 1 ] && { [ "$1" = -h ] || [ "$1" = --help ]; } && usage 0
[ $# -lt 3 ] && usage

TARGET="$1"; ID="$2"; NAME="$3"; shift 3
DESC="" AUTHOR="" GROUP="" FORGE="" PORT=25578 GIT=yes FORCE=no
while [ $# -gt 0 ]; do
  case "$1" in
    --description) DESC="$2"; shift 2 ;;
    --author) AUTHOR="$2"; shift 2 ;;
    --group) GROUP="$2"; shift 2 ;;
    --forge) FORGE="$2"; shift 2 ;;
    --rcon-port) PORT="$2"; shift 2 ;;
    --no-git) GIT=no; shift ;;
    --force-version) FORCE=yes; shift ;;
    *) echo "Unknown option: $1" >&2; usage ;;
  esac
done

[[ "$ID" =~ ^[a-z][a-z0-9_]*$ ]] || { echo "pack_id must be lowercase letters, digits and underscores, starting with a letter" >&2; exit 1; }
[[ "$PORT" =~ ^[0-9]+$ ]] && [ "$PORT" -ge 1024 ] && [ "$PORT" -le 65535 ] || { echo "--rcon-port must be 1024-65535" >&2; exit 1; }
[ -n "$AUTHOR" ] || AUTHOR="$(git config user.name 2>/dev/null || true)"
[ -n "$AUTHOR" ] || { echo "No author: pass --author or set git config user.name" >&2; exit 1; }
[ -n "$GROUP" ] || GROUP="io.github.$(echo "$AUTHOR" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')"
[[ "$GROUP" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$ ]] || { echo "--group must be a Java package name, e.g. io.github.name (got $GROUP)" >&2; exit 1; }
[ -n "$DESC" ] || DESC="TODO: one sentence on what the pack is."

HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"
[ "$TARGET" = "$HERE" ] && { echo "Target is the template itself" >&2; exit 1; }
[ -e "$TARGET/.git" ] && { echo "$TARGET is already a git repo" >&2; exit 1; }

# Minecraft and Forge versions from the CurseForge instance, if there is one
INSTANCE="$TARGET/minecraftinstance.json"
if [ -f "$INSTANCE" ]; then
  read -r MC LOADER < <(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("gameVersion",""), (d.get("baseModLoader") or {}).get("name",""))' "$INSTANCE")
  if [ "$MC" != 1.20.1 ] || [[ "$LOADER" != forge-* ]]; then
    echo "The instance is Minecraft '$MC' with '$LOADER'. The template is built for Minecraft 1.20.1 with Forge." >&2
    [ "$FORCE" = yes ] || { echo "Pass --force-version to continue anyway." >&2; exit 1; }
  fi
  [ -n "$FORGE" ] || [[ "$LOADER" != forge-* ]] || FORGE="${LOADER#forge-}"
fi
[ -n "$FORGE" ] || FORGE=47.4.10

# pack_id -> PackId, PACK_ID
CLASS="$(echo "$ID" | awk -F_ '{for(i=1;i<=NF;i++) printf toupper(substr($i,1,1)) substr($i,2)}')"
UPPER="$(echo "$ID" | tr '[:lower:]' '[:upper:]')"
GROUP_PATH="${GROUP//.//}"
TODAY="$(date +%Y-%m-%d)"

# The template's submodules, as "path url branch commit"
SUBMODULES=()
# Tracked paths the template keeps to itself, as a grep -E pattern (submodules are added below)
EXCLUDE='^(new-pack\.sh|TEMPLATE\.md|\.gitmodules|restructure/.*)$|(^|/)\.DS_Store$|^\.git/'
if [ -f "$HERE/.gitmodules" ]; then
  while read -r key path; do
    key="${key%.path}"
    url="$(git config -f "$HERE/.gitmodules" "$key.url")"
    branch="$(git config -f "$HERE/.gitmodules" "$key.branch" || echo main)"
    commit="$(git -C "$HERE" ls-files -s -- "$path" 2>/dev/null | awk '$1 == "160000" {print $2}' || true)"
    [ -n "$commit" ] || { echo "No recorded commit for the submodule $path: the template must be a git clone" >&2; exit 1; }
    SUBMODULES+=("$path $url $branch $commit")
  done < <(git config -f "$HERE/.gitmodules" --get-regexp '\.path$')
fi

# Files to copy: the files git tracks, minus the template's own files and submodules. Untracked and ignored
# files (build output, editor files, a stray world) are never copied. Tracked files that .gitignore also
# matches (mods/packfinder-*.jar) are included. Gitlinks (mode 160000, the submodules) and symlinks are left out.
git -C "$HERE" rev-parse --is-inside-work-tree >/dev/null 2>&1 &&
  [ "$(git -C "$HERE" rev-parse --show-toplevel)" = "$(cd "$HERE" && pwd -P)" ] ||
  { echo "$HERE is not the root of a git work tree: the template must be a git clone" >&2; exit 1; }
if [ -n "$(git -C "$HERE" status --porcelain --untracked-files=no)" ]; then
  echo "Warning: the template has uncommitted changes to tracked files; copying the working-copy content." >&2
fi
FILES=""
MISSING=()
while IFS= read -r f; do
  [[ "$f" =~ $EXCLUDE ]] && continue
  # A tracked file that was deleted in the working copy can't be copied. Skip it with a warning, so a
  # half-finished edit to the template can still be tried out.
  if [ ! -f "$HERE/$f" ]; then MISSING+=("$f"); continue; fi
  FILES+="$f"$'\n'
done < <(git -c core.quotepath=off -C "$HERE" ls-files -s | awk -F'\t' '{split($1, a, " "); if (a[1] == "100644" || a[1] == "100755") print $2}')
FILES="$(printf '%s' "$FILES" | sort)"
if [ ${#MISSING[@]} -gt 0 ]; then
  echo "Warning: tracked files missing from the working copy are not copied:" >&2
  printf '  %s\n' "${MISSING[@]}" >&2
fi

# Where each file lands once placeholders in its path are filled; refuse to overwrite anything
dest_path() {
  local p="$1"
  p="${p//__GROUP_PATH__/$GROUP_PATH}"; p="${p//__PACK_ID__/$ID}"; p="${p//__PACK_CLASS__/$CLASS}"
  echo "$p"
}
conflicts=()
while IFS= read -r f; do
  d="$(dest_path "$f")"
  # mod-src/_core/ is merged into the core mod below, so check the final path
  d="${d/#mod-src\/_core\//mod-src/$ID/}"
  [ -e "$TARGET/$d" ] && conflicts+=("$d")
done <<< "$FILES"
[ -e "$TARGET/mod-src/$ID" ] && conflicts+=("mod-src/$ID/")
[ -e "$TARGET/.gitmodules" ] && conflicts+=(".gitmodules")
for entry in ${SUBMODULES[@]+"${SUBMODULES[@]}"}; do
  read -r path _ <<< "$entry"
  [ "$path" = "mod-src/$ID" ] && { echo "pack_id $ID is taken by the template's submodule $path" >&2; exit 1; }
  [ -e "$TARGET/$path" ] && conflicts+=("$path/")
done
if [ ${#conflicts[@]} -gt 0 ]; then
  echo "These already exist in $TARGET, nothing was copied:" >&2
  printf '  %s\n' "${conflicts[@]}" >&2
  exit 1
fi

# A submodule that can't be fetched would leave a half-made pack, so check before copying anything.
if [ "$GIT" = yes ]; then
  for entry in ${SUBMODULES[@]+"${SUBMODULES[@]}"}; do
    read -r path url _ commit <<< "$entry"
    probe="$(mktemp -d)"
    if ! git clone -q --bare "$url" "$probe" || ! git -C "$probe" cat-file -e "$commit^{commit}"; then
      rm -rf "$probe"
      echo "Can't get commit $commit of $path from $url. Nothing was copied." >&2
      exit 1
    fi
    rm -rf "$probe"
  done
fi

# Copy, filling placeholders in paths
COPIED=()
while IFS= read -r f; do
  rel="$(dest_path "$f")"
  mkdir -p "$TARGET/$(dirname "$rel")"
  cp -p "$HERE/$f" "$TARGET/$rel"
  COPIED+=("$rel")
done <<< "$FILES"

# Fill placeholders in the copied text files. Leaves __MOD_*__ alone: those belong to mod-src/_template/.
LIST="$(mktemp)"; trap 'rm -f "$LIST"' EXIT
printf '%s\n' "${COPIED[@]}" > "$LIST"
python3 - "$LIST" "$TARGET" "$ID" "$NAME" "$CLASS" "$UPPER" "$DESC" "$AUTHOR" "$GROUP" "$GROUP_PATH" "$FORGE" "$PORT" "$TODAY" <<'PY2'
import os, sys
listfile, root, *vals = sys.argv[1:]
keys = ["__PACK_ID__", "__PACK_NAME__", "__PACK_CLASS__", "__PACK_UPPER__", "__PACK_DESCRIPTION__", "__AUTHOR__",
        "__GROUP__", "__GROUP_PATH__", "__FORGE_VERSION__", "__RCON_PORT__", "__DATE__"]
for rel in open(listfile).read().splitlines():
    p = os.path.join(root, rel)
    try:
        s = open(p, encoding="utf-8").read()
    except UnicodeDecodeError:
        continue  # jars and other binaries
    t = s
    for k, v in zip(keys, vals):
        t = t.replace(k, v)
    if t != s:
        open(p, "w", encoding="utf-8").write(t)
PY2

# Core mod: scaffold it from the mod template, then overlay its sources (main class, run-pack listener)
chmod +x "$TARGET"/*.sh "$TARGET"/mod-src/*/gradlew "$TARGET/mod-src/_template/new-mod.sh"
(cd "$TARGET/mod-src" && ./_template/new-mod.sh "$ID" "$NAME" "Core mod of $NAME: shared code and run-pack's command listener." >/dev/null)
cp -R "$TARGET/mod-src/_core/src/." "$TARGET/mod-src/$ID/src/"
rm -rf "$TARGET/mod-src/_core"

# Anything left unfilled is a template bug
left="$(cd "$TARGET" && for f in "${COPIED[@]}"; do [ -f "$f" ] && echo "$f"; done | tr '\n' '\0' |
  xargs -0 grep -IlE '__(PACK_[A-Z]+|AUTHOR|GROUP|GROUP_PATH|FORGE_VERSION|RCON_PORT|DATE)__' 2>/dev/null || true)"
[ -n "$left" ] && { echo "Warning: unfilled placeholders in:" >&2; echo "$left" >&2; }

# The commands that add one submodule at the template's commit
submodule_commands() {
  read -r path url branch commit <<< "$1"
  echo "git submodule add -b $branch $url $path"
  echo "git -C $path checkout -q $commit"
  echo "git add $path"
}

MANUAL=""
if [ "$GIT" = yes ]; then
  git -C "$TARGET" init -q -b main
  for entry in ${SUBMODULES[@]+"${SUBMODULES[@]}"}; do
    read -r path url branch commit <<< "$entry"
    if ! { git -C "$TARGET" submodule add -q -b "$branch" "$url" "$path" &&
           { [ "$(git -C "$TARGET/$path" rev-parse HEAD)" = "$commit" ] || git -C "$TARGET/$path" checkout -q "$commit"; } &&
           git -C "$TARGET" add "$path"; }; then
      echo "The pack was copied, but adding the submodule $path failed. In $TARGET, finish it with:" >&2
      submodule_commands "$entry" | sed 's/^/  /' >&2
      exit 1
    fi
  done
  echo "Initialised a git repo (nothing committed; submodules are staged)."
else
  for entry in ${SUBMODULES[@]+"${SUBMODULES[@]}"}; do
    MANUAL+=$'\n'"$(submodule_commands "$entry" | sed 's/^/       /')"
  done
fi

cat <<EOF
Created $NAME ($ID) in $TARGET
  Forge $FORGE, author $AUTHOR, Java group $GROUP.$ID, run-pack port $PORT
${MANUAL:+
Submodules were left out (--no-git). In $TARGET, after git init:$MANUAL
}
Next steps (in $TARGET):
  1. cd mod-src/$ID && ./gradlew build        # needs JDK 17 or 21; copies the jar into mods/
  2. ./fetch.sh --generate                     # lists the instance's mods in mods.json (needs Rust)
  3. ./run-pack.sh --headless --world "<save>" # smoke test (AGENTS.md rule 7)
  4. Fill in the TODOs in README.md, datapacks/${ID}_core/README.md, resourcepacks/${ID}_assets/README.md
  5. Check git status (an existing instance may hold files .gitignore misses), stage the template files and
     commit: general: create $ID from the modpack template
EOF
