#!/usr/bin/env bash
# Builds dist/BattleLedgerForever-<version>.zip: one BattleLedgerForever/
# folder with the TOC, the files it lists and Bindings.xml. No tests, no
# documentation. The version comes from the TOC.
#
# Usage: tools/build.sh   (from anywhere; needs zip, or python3)
set -euo pipefail

ADDON="BattleLedgerForever"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOC="$ROOT/$ADDON.toc"
DIST="$ROOT/dist"

fail() {
    echo "build: $*" >&2
    exit 1
}

[ -f "$TOC" ] || fail "$ADDON.toc not found"
VERSION="$(sed -n 's/^## Version: *\([^[:space:]]*\).*/\1/p' "$TOC" | head -n 1)"
[ -n "$VERSION" ] || fail "no '## Version:' line in the TOC"

# The files listed by the TOC (lines that are neither empty nor comments),
# with Windows separators turned into slashes.
FILES=("$ADDON.toc" "Bindings.xml")
while IFS= read -r line; do
    line="${line%$'\r'}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    case "$line" in
        "" | "#"*) continue ;;
    esac
    FILES+=("${line//\\//}")
done < "$TOC"

for file in "${FILES[@]}"; do
    [ -f "$ROOT/$file" ] || fail "missing file listed by the TOC: $file"
done

# Every Lua file of the add-on must be in the TOC, or it would never load.
while IFS= read -r file; do
    file="${file#"$ROOT"/}"
    listed=no
    for wanted in "${FILES[@]}"; do
        [ "$wanted" = "$file" ] && listed=yes
    done
    [ "$listed" = yes ] || fail "Lua file not listed in the TOC: $file"
done < <(find "$ROOT" -maxdepth 1 -name '*.lua' ; find "$ROOT/UI" -maxdepth 1 -name '*.lua')

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
for file in "${FILES[@]}"; do
    mkdir -p "$STAGE/$ADDON/$(dirname "$file")"
    cp "$ROOT/$file" "$STAGE/$ADDON/$file"
done

mkdir -p "$DIST"
ZIP="$DIST/$ADDON-$VERSION.zip"
rm -f "$ZIP"
if command -v zip > /dev/null; then
    (cd "$STAGE" && zip -q -r -X "$ZIP" "$ADDON")
elif command -v python3 > /dev/null; then
    python3 - "$STAGE" "$ADDON" "$ZIP" << 'EOF'
import os, sys, zipfile
stage, addon, target = sys.argv[1:4]
with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
    for folder, _, names in sorted(os.walk(os.path.join(stage, addon))):
        for name in sorted(names):
            path = os.path.join(folder, name)
            z.write(path, os.path.relpath(path, stage))
EOF
else
    fail "neither zip nor python3 is available"
fi

# Check: one top folder, the right number of files.
COUNT="$(cd "$STAGE" && find "$ADDON" -type f | wc -l | tr -d ' ')"
[ "$COUNT" -eq "${#FILES[@]}" ] || fail "expected ${#FILES[@]} files, staged $COUNT"
echo "$ZIP"
echo "$COUNT files in $ADDON/, version $VERSION"
