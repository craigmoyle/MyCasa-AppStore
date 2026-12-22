#!/usr/bin/env bash
# Build dist/linux-all-appstore-<version>.tar.gz with the same layout/recipe as upstream's
# .github/workflows/release.yml (icons, screenshots, thumbnails and appfile.json stripped from Apps/).
#
# Usage: release/build.sh [version]            (default: contents of release/VERSION)
# Env:   CONTENT_DIR  checkout holding Apps/, build/, *.json, README.md (default: repo root)
#        SOURCE_DATE_EPOCH  mtime for tar entries (default: HEAD commit time of CONTENT_DIR)
# Needs only bash, GNU tar, gzip, find, sha256sum (e.g. `docker run --platform linux/amd64 golang:1`).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
SRC="$(cd "${CONTENT_DIR:-$ROOT}" && pwd)"
VERSION="${1:-$(tr -d '[:space:]' < release/VERSION)}"
EPOCH="${SOURCE_DATE_EPOCH:-$(git -C "$SRC" log -1 --format=%ct 2>/dev/null || date +%s)}"
ASSET="linux-all-appstore-${VERSION}.tar.gz"
OUT="$ROOT/dist"

[ ! -d "$OUT" ] || rm -rf "$OUT" # (guarded: avoids a docker-on-macOS stale dir entry error)
STAGE="$OUT/stage"
STORE="$STAGE/build/sysroot/var/lib/casaos/appstore/default.new"
mkdir -p "$STORE"
cp -R "$SRC/build/." "$STAGE/build/"
cp -R "$SRC/Apps" "$STORE/"
cp "$SRC/category-list.json" "$SRC/recommend-list.json" "$SRC/README.md" "$STORE/"
find "$STORE/Apps" \( -name 'screenshot*' -o -name 'thumbnail*' -o -name 'icon.png' -o -name 'appfile.json' \) -type f -delete

# sorted, fixed owner/mtime, gzip without a timestamp: same inputs give the same bytes
(cd "$STAGE" && find build | LC_ALL=C sort > ../files.txt)
tar -C "$STAGE" -cf - --owner=0 --group=0 --numeric-owner --mtime="@${EPOCH}" --no-recursion -T "$OUT/files.txt" \
  | gzip -9n > "$OUT/$ASSET"
rm -rf "$STAGE" "$OUT/files.txt"
(cd "$OUT" && sha256sum "$ASSET" > "$ASSET.sha256")
echo "built $OUT/$ASSET"
