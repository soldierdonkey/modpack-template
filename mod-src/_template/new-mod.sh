#!/usr/bin/env bash
# Creates a new __PACK_NAME__ mod from this template.
#
#   ./new-mod.sh <mod_id> "<Mod Name>" "<one-line description>" [--dev] [--standalone [--private]]
#   ./new-mod.sh __PACK_ID___foo "__PACK_NAME__: Foo" "Adds foo to __PACK_NAME__."
#   ./new-mod.sh foo "Foo" "Adds foo." --standalone
#
# --dev makes a DEV-ONLY mod (debug tooling): no CurseForge plugin, publish task or project id,
# and mods.toml gets displayTest="IGNORE_ALL_VERSION". Dev-only mods must never ship in the modpack export.
#
# --standalone gives the mod its own GitHub repo, mounted here as a git submodule. It asks for confirmation,
# then creates the repo (public, or private with --private) and pushes the new mod to it. Such a mod must not
# depend on a core mod specific to this modpack, must have use cases outside it, and its id has no
# __PACK_ID___ prefix. Needs gh, logged in. See docs/features/submodules.md.
set -euo pipefail

usage() { sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-1}"; }
die() { echo "new-mod: $*" >&2; exit 1; }

[ $# -ge 1 ] && { [ "$1" = -h ] || [ "$1" = --help ]; } && usage 0
[ $# -lt 3 ] && usage
ID="$1"; NAME="$2"; DESC="$3"; shift 3
DEV="" STANDALONE="" VISIBILITY=public
while [ $# -gt 0 ]; do
  case "$1" in
    --dev) DEV=--dev ;;
    --standalone) STANDALONE=yes ;;
    --private) VISIBILITY=private ;;
    *) die "unknown option $1" ;;
  esac
  shift
done
[[ "$ID" =~ ^[a-z][a-z0-9_]*$ ]] || die "mod_id must be lowercase letters, digits and underscores"
[ "$VISIBILITY" = public ] || [ -n "$STANDALONE" ] || die "--private only applies with --standalone"

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../.." && pwd -P)"
DEST="$HERE/../$ID"
[ -e "$DEST" ] && die "$DEST already exists"

# Everything that can fail is checked before asking, and nothing is created before a yes.
if [ -n "$STANDALONE" ]; then
  PACK_ID="__PACK_ID__"
  [[ "$PACK_ID" != __* ]] || die "--standalone only works in a pack created from the template, not in the template itself"
  if [ "$ID" = "$PACK_ID" ] || [[ "$ID" == "${PACK_ID}_"* ]]; then
    die "standalone mods skip the ${PACK_ID}_ prefix: pick an id that makes sense outside this modpack"
  fi
  [ "$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null || true)" = "$ROOT" ] || die "$ROOT is not a git repo"
  git -C "$ROOT" diff --quiet -- .gitmodules || die ".gitmodules has unstaged changes: stage or revert them first"
  if [ -n "$(git -C "$ROOT" ls-files -- "mod-src/$ID")" ] ||
     (cd "$ROOT" && [ -e "$(git rev-parse --git-path "modules/mod-src/$ID")" ]); then
    die "git already knows mod-src/$ID (tracked files, or a leftover submodule in .git/modules/mod-src/$ID)"
  fi
  command -v gh >/dev/null || die "--standalone needs the GitHub CLI (gh)"
  OWNER="$(gh api user --jq .login 2>/dev/null)" || die "gh can't reach GitHub or isn't logged in (gh auth login)"
  gh repo view "$OWNER/$ID" >/dev/null 2>&1 && die "https://github.com/$OWNER/$ID already exists"
  URL="https://github.com/$OWNER/$ID.git"

  [ -t 0 ] || die "--standalone asks for confirmation: run it in an interactive terminal"
  cat <<WARN
WARNING: this creates a NEW GitHub repository.

  Repository:  https://github.com/$OWNER/$ID  ($(echo "$VISIBILITY" | tr '[:lower:]' '[:upper:]'))
  Pushed:      the new mod, as its first commit on main
  This repo:   gets it as a git submodule at mod-src/$ID (staged, not committed)

A standalone mod must meet both:
  1. It does not depend on a core mod specific to this modpack.
  2. It has use cases outside this modpack.

WARN
  read -r -p "Create the repository? [y/N] " answer || answer=
  case "$answer" in [yY]|[yY][eE][sS]) ;; *) echo "Nothing was created."; exit 1 ;; esac

  # Scaffold outside this repo; the submodule is cloned into mod-src/ after the push.
  WORK="$(mktemp -d)"
  CREATED="" DONE=""
  cleanup() {
    if [ -n "$CREATED" ] && [ -z "$DONE" ]; then
      cat >&2 <<FAIL

new-mod: failed after creating https://github.com/$OWNER/$ID. The new mod is kept in $WORK/$ID.
To finish by hand (skip what already worked):
  git -C "$WORK/$ID" push $URL main
  git -C "$ROOT" submodule add -b main $URL mod-src/$ID
  add !mods/$ID-*.jar to .gitignore
Or delete the repository on GitHub, remove $ROOT/mod-src/$ID and
$ROOT/.git/modules/mod-src/$ID if present, and run this again.
FAIL
    else
      rm -rf "$WORK"
    fi
  }
  trap cleanup EXIT
  DEST="$WORK/$ID"
fi

# __PACK_ID___foo -> CamelCase class name
CLASS="$(echo "$ID" | awk -F_ '{for(i=1;i<=NF;i++) printf toupper(substr($i,1,1)) substr($i,2)}')"

mkdir "$DEST"
( cd "$HERE" && tar --exclude=new-mod.sh --exclude=build --exclude=.gradle --exclude=run -cf - . ) | tar -xf - -C "$DEST"

# Rename placeholder paths (deepest first)
find "$DEST" -depth -name '*__MOD_*' | while read -r p; do
  d="$(dirname "$p")"; b="$(basename "$p")"
  b="${b//__MOD_ID__/$ID}"; b="${b//__MOD_CLASS__/$CLASS}"
  mv "$p" "$d/$b"
done

# Replace placeholders inside text files
find "$DEST" -type f \( -name '*.java' -o -name '*.gradle' -o -name '*.properties' -o -name '*.toml' -o -name '*.md' -o -name '*.json' -o -name '*.mcmeta' \) ! -path '*/gradle/wrapper/*' |
while read -r f; do
  python3 - "$f" "$ID" "$CLASS" "$NAME" "$DESC" <<'PY'
import sys
f, i, c, n, d = sys.argv[1:]
s = open(f).read()
for k, v in (("__MOD_ID__", i), ("__MOD_CLASS__", c), ("__MOD_NAME__", n), ("__MOD_DESCRIPTION__", d)):
    s = s.replace(k, v)
open(f, "w").write(s)
PY
done

if [ "$DEV" = "--dev" ]; then
  python3 - "$DEST" <<'PY'
import re, sys
root = sys.argv[1]
p = root + "/build.gradle"
s = open(p).read()
s = re.sub(r"\n// ---- CurseForge publishing.*?// ---- end CurseForge publishing ----\n", "\n", s, flags=re.S)
s = s.replace("    id 'net.darkhax.curseforgegradle' version '1.1.28'\n", "")
open(p, "w").write(s)
p = root + "/gradle.properties"
s = open(p).read()
s = re.sub(r"\n## CurseForge.*", "\n", s, flags=re.S)
open(p, "w").write(s)
p = root + "/src/main/resources/META-INF/mods.toml"
s = open(p).read().replace('# displayTest=', 'displayTest=')
open(p, "w").write(s)
p = root + "/README.md"
s = open(p).read()
s = re.sub(r"### Publishing to CurseForge.*?(?=\n## Credits)", "", s, flags=re.S)
s = s.replace("**An add-on for the __PACK_NAME__ modpack.**", "**Internal tooling for the __PACK_NAME__ development instance.**")
s = s.replace("\nForge 1.20.1 mod by", "\n> **⚠ Do not ship this mod.** Leave `" + root.split('/')[-1] + "-*.jar` out of the modpack export. It is not published to CurseForge.\n\nForge 1.20.1 mod by", 1)
open(p, "w").write(s)
PY
fi

if [ -n "$STANDALONE" ]; then
  # The mod's own repo: no pack branding in the README, and its own ignore and line-ending rules.
  python3 - "$DEST/README.md" "$ID" <<'PY'
import sys
p, mod = sys.argv[1:]
s = open(p).read()
for old, new in (
    ("**An add-on for the __PACK_NAME__ modpack.** ", ""),
    ("**Internal tooling for the __PACK_NAME__ development instance.** ", ""),
    (" for the __PACK_NAME__ modpack. License:", ". License:"),
    (" and copied into the instance's `mods/` folder, replacing any older `%s-*.jar`." % mod,
     ". In a checkout at `mod-src/%s/` inside a modpack instance, it is also copied into the instance's `mods/` folder, replacing any older `%s-*.jar`." % (mod, mod)),
):
    s = s.replace(old, new)
open(p, "w").write(s)
PY
  printf '%s\n' .DS_Store .idea/ '*.iml' build/ .gradle/ bin/ out/ run/ > "$DEST/.gitignore"
  printf '%s\n' 'gradlew text eol=lf' '*.sh text eol=lf' '*.bat text eol=crlf' '*.jar binary' > "$DEST/.gitattributes"
  chmod +x "$DEST/gradlew"

  git -C "$DEST" init -q
  git -C "$DEST" symbolic-ref HEAD refs/heads/main
  # Commit as whoever commits to this repo.
  for key in user.name user.email; do
    value="$(git -C "$ROOT" config "$key" || true)"
    [ -z "$value" ] || git -C "$DEST" config "$key" "$value"
  done
  git -C "$DEST" add -A
  git -C "$DEST" commit -q -m "$ID: create from the mod template"

  gh repo create "$OWNER/$ID" "--$VISIBILITY" --description "$DESC" >/dev/null
  CREATED=yes
  # Authenticate as the gh account that now owns the repo, whatever git has cached.
  auth=(-c credential.helper= -c 'credential.helper=!gh auth git-credential')
  git -C "$DEST" "${auth[@]}" push -q "$URL" main
  git -C "$ROOT" "${auth[@]}" submodule add -q -b main "$URL" "mod-src/$ID"

  # The jar doesn't match the pack's own-mod pattern, so it needs its own exception to stay in git.
  python3 - "$ROOT/.gitignore" "!mods/$ID-*.jar" <<'PY'
import sys
p, line = sys.argv[1:]
lines = open(p).read().splitlines() if __import__("os").path.exists(p) else []
if line not in lines:
    at = next((i for i, l in enumerate(lines) if l.startswith("# Third-party jars kept in git")), len(lines))
    lines.insert(at, line)
    open(p, "w").write("\n".join(lines) + "\n")
PY

  DONE=yes
  echo "Created https://github.com/$OWNER/$ID and added it at mod-src/$ID ($CLASS${DEV:+, dev-only})"
  echo "Next: write the Java/data and a LICENSE if you want one, build, and commit in mod-src/$ID."
  echo "Then follow docs/features/submodules.md#adding-a-new-submodule-mod (doc, feature-map, README index, CHANGELOG, update-pointers.sh)."
else
  echo "Created $DEST ($CLASS${DEV:+, dev-only})"
  echo "Next: write the Java/data, then follow docs/features/mod-template.md (doc, feature-map, README index, CHANGELOG)."
fi
[ "$DEV" = "--dev" ] && echo "DEV-ONLY: add it to the never-export list (see docs/features/mod-template.md#dev-only-mods)."
exit 0
