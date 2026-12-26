#!/usr/bin/env bash
# Build the store ZIP that MyCasa-AppManagement downloads, plus the image files its URLs point to.
#
#   site/store/main.zip     same layout as upstream's https://casaos.app/store/main.zip:
#                           build/sysroot/var/lib/casaos/appstore/default.new/{Apps,*.json,README.md}
#                           + build/scripts/setup/script.d/99-setup-appstore.sh
#                           (Apps/ keeps only docker-compose.y*ml / *.sh; images are not in the zip)
#   site/Apps/<App>/<img>   the icon/thumbnail/screenshot files referenced by the rewritten URLs
#
# Every icon/thumbnail/screenshot URL (https://cdn.jsdelivr.net/gh/IceWhaleTech/CasaOS-AppStore@main/, plus the
# one app that used LisonEvf's fork of it, and this store's own Pages URL) is rewritten to $BASE_URL, so the store no longer depends on IceWhale hosts.
#
# Usage: release/build-store.sh
# Env:   BASE_URL  where `site/` will be served (default https://craigmoyle.github.io/MyCasa-AppStore/)
#        OUT       output dir (default site)
#        SOURCE_DATE_EPOCH  mtime of zip entries (default: HEAD commit time) -> same inputs, same bytes
# Needs: bash, perl, zip, unzip, tar, find (all on ubuntu runners and macOS).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BASE_URL="${BASE_URL:-https://craigmoyle.github.io/MyCasa-AppStore/}"
BASE_URL="${BASE_URL%/}/"
OUT="${OUT:-$ROOT/site}"
EPOCH="${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null || date +%s)}"
export BASE_URL TZ=UTC

[ -d Apps ] && [ -d build ] || { echo "run from a checkout with Apps/ and build/" >&2; exit 1; }
rm -rf "$OUT"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
DEFAULT_NEW="$STAGE/build/sysroot/var/lib/casaos/appstore/default.new"
mkdir -p "$DEFAULT_NEW" "$OUT/store"

cp -R build/. "$STAGE/build/"
cp -R Apps "$DEFAULT_NEW/Apps"
cp category-list.json featured-apps.json recommend-list.json README.md "$DEFAULT_NEW/"

# same filter as upstream's build_store_v1.py: only metadata, compose files and scripts stay
find "$STAGE/build" -type f ! \( -name category-list.json -o -name featured-apps.json -o -name recommend-list.json \
  -o -name README.md -o -name '*.yml' -o -name '*.yaml' -o -name '*.sh' \) -delete

# rewrite asset URLs. First join YAML double-quoted URLs folded with a trailing backslash (Netronome).
find "$DEFAULT_NEW/Apps" -type f \( -name '*.yml' -o -name '*.yaml' \) -print0 | xargs -0 perl -0pi -e '
  s{(IceWhaleTech|LisonEvf)/\\\n\s*CasaOS-AppStore}{$1/CasaOS-AppStore}g;
  s{https://cdn\.jsdelivr\.net/gh/(?:IceWhaleTech|LisonEvf)/CasaOS-AppStore\@main/}{$ENV{BASE_URL}}g;
  s{https://craigmoyle\.github\.io/MyCasa-AppStore/}{$ENV{BASE_URL}}g;'

# copy exactly the files the rewritten URLs name; fail if any is missing (a broken image must not ship)
LIST="$STAGE/assets.txt"
grep -rhoE "${BASE_URL//./\\.}Apps/[^\"' )]+" "$DEFAULT_NEW/Apps" | sed "s|^${BASE_URL}||" | sort -u > "$LIST"
missing=0
while IFS= read -r f; do [ -f "$f" ] || { echo "MISSING asset: $f" >&2; missing=1; }; done < "$LIST"
[ "$missing" = 0 ] || exit 1
tar -cf - -T "$LIST" | tar -xf - -C "$OUT"

# leftovers: any IceWhale-hosted reference still in the store is a bug, other hosts are reported
if grep -rlE 'cdn\.jsdelivr\.net/gh/IceWhaleTech|icon\.casaos\.io' "$DEFAULT_NEW/Apps" >&2; then
  echo "ERROR: IceWhale host references remain (listed above)" >&2; exit 1
fi
echo "other hosts still referenced as images (not IceWhale):"
grep -rhoE 'https://(cdn\.jsdelivr\.net/gh/[^/]+/[^/]+@[^/]+|raw\.githubusercontent\.com/[^ "]+\.(png|svg|jpg))' "$DEFAULT_NEW/Apps" | sort | uniq -c | sed 's/^/  /' || true

# deterministic zip: fixed mtimes, sorted entries, no extra attributes
find "$STAGE/build" -print0 | xargs -0 perl -e '$e = shift; utime $e, $e, @ARGV' "$EPOCH"
(cd "$STAGE" && find build | LC_ALL=C sort | zip -X -q -9 "$OUT/store/main.zip" -@)
unzip -tq "$OUT/store/main.zip"
echo "apps in zip : $(unzip -Z1 "$OUT/store/main.zip" | grep -cE '/Apps/[^/]+/docker-compose\.ya?ml$')"
echo "asset files : $(wc -l < "$LIST" | tr -d ' ')"
echo "built       : $OUT/store/main.zip ($(wc -c < "$OUT/store/main.zip" | tr -d ' ') bytes) base=$BASE_URL"
