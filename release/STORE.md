# App store (independent of IceWhale hosts)

MyCasa-AppManagement loads its catalogue from the `appstore =` URL(s) in `/etc/casaos/app-management.conf`.
Upstream's default was `https://casaos.app/store/main.zip` (a GitHub Pages file of IceWhale's repo) and every icon,
thumbnail and screenshot pointed at `cdn.jsdelivr.net/gh/IceWhaleTech/CasaOS-AppStore@main/...`.
This fork publishes its own copy of both to its GitHub Pages site.

## URL and config line

Store: `https://craigmoyle.github.io/MyCasa-AppStore/store/main.zip`
Images: `https://craigmoyle.github.io/MyCasa-AppStore/Apps/<App>/<icon|thumbnail|screenshot-N>.<ext>`

In `/etc/casaos/app-management.conf`, section `[server]`, use exactly one line (remove the casaos.app and the dead
big-bear lines), then `sudo systemctl restart casaos-app-management`:

```
appstore = https://craigmoyle.github.io/MyCasa-AppStore/store/main.zip
```

The repo was renamed from CasaOS-AppStore; the old Pages URL `https://craigmoyle.github.io/CasaOS-AppStore/store/main.zip` returns 404
(Pages does not redirect). `update.sh` rewrites a conf that still has it.

Pages sends `Content-Length`, which AppManagement uses to detect a changed store (it re-downloads when the size
differs, checked every 10 minutes; Pages caches for 10 minutes). Do not point it at a `/archive/refs/heads/*.zip`
URL: those are 250+ MB and have no Content-Length, so updates would never be noticed.

## How it is built and published

* `release/validate-apps.sh` checks every `Apps/*/docker-compose.yml`: YAML parses, `name` matches `^[a-z0-9_-]+$` and is
  unique, every service has an image, `x-casaos` exists and `main` is a service, every asset URL points at a file that
  exists in the repo (case-sensitive), no `icon.casaos.io`. Errors fail the build; warnings (missing thumbnail,
  developer, port_map...) are printed only. Needs python3 + PyYAML.
* `release/build-store.sh` writes `site/`:
  * `site/store/main.zip`: same layout as upstream's main.zip (`build/sysroot/var/lib/casaos/appstore/default.new/{Apps,
    category-list.json,featured-apps.json,recommend-list.json,README.md}` and `build/scripts/setup/script.d/99-setup-appstore.sh`),
    only compose files/scripts/metadata, no images. Every asset URL
    `https://cdn.jsdelivr.net/gh/IceWhaleTech/CasaOS-AppStore@main/` (and the one app that used `LisonEvf/CasaOS-AppStore@main`)
    is rewritten to `$BASE_URL` (default `https://craigmoyle.github.io/MyCasa-AppStore/`). Reproducible: same commit, same bytes.
  * `site/Apps/<App>/...`: exactly the image files those URLs name (the build fails if one is missing).
* `.github/workflows/publish-store.yml` runs validate + build and deploys `site/` with
  `configure-pages` / `upload-pages-artifact` / `deploy-pages` on every push to `main` that touches
  `Apps/**`, `build/**`, `release/**`, `*.json` or `README.md`, and on manual dispatch. Pages is enabled with
  `build_type=workflow` (source: Actions). If deploy-pages fails with "no artifacts", start a **new** run
  (re-running failed jobs duplicates the artifact).

Why Pages for the images and not jsDelivr/raw: it is the same host as the zip (one dependency, GitHub, instead of two),
serves correct content types (raw.githubusercontent.com serves SVG as text/plain, which browsers refuse in `<img>`),
and the images are versioned together with the zip, with no CDN cache to purge. Cost: the site is about 250 MB and is re-uploaded on each publish.

## Adding and syncing apps

* Add or edit an app: change `Apps/<App>/` (compose file + `icon.*`, optional `thumbnail.*`, `screenshot-N.*`). In the
  compose file use asset URLs of the form `https://cdn.jsdelivr.net/gh/IceWhaleTech/CasaOS-AppStore@main/Apps/<App>/icon.png`
  (what upstream apps use; the build rewrites them) or the final `https://craigmoyle.github.io/MyCasa-AppStore/Apps/<App>/icon.png`.
  New apps of this store use the final URL (they have no file upstream). Both forms are checked and rewritten.
  Run `release/validate-apps.sh`, push to `main`; the workflow publishes.
* Pull in upstream changes (manual): Actions -> `sync-upstream-apps` -> Run workflow. It copies apps that are new or
  changed in `IceWhaleTech/CasaOS-AppStore` main since the commit in `release/UPSTREAM_SYNCED` onto a `sync/upstream-<sha>`
  branch and opens a PR (the PR body has the validation result and the apps upstream removed). It never merges; merging
  republishes the store. Apps upstream did not touch keep local edits, and folders listed in `release/LOCAL_APPS`
  are never copied (the PR body names the ones upstream changed). If PR creation is refused, enable
  "Allow GitHub Actions to create and approve pull requests" in the repo's Actions settings or open the PR from the branch.
  Upstream is EOL, so expect this to find little.
* Local build: `release/build-store.sh` (needs perl, zip, unzip; on Linux the missing-file check is case-sensitive, macOS is not).

## Apps that diverge from upstream

Listed in `release/LOCAL_APPS`, so `sync-upstream-apps` leaves them alone. Update them here by hand.

* `Immich`: upstream is on v2.7.2; this entry follows the official compose of the latest Immich release
  (<https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml>). Before the next major version:
  * Keep the four service names. AppManagement's "Check then update" refuses a different set, and otherwise rewrites
    only image tags that are strictly newer with the same tag shape (server and machine learning; not the database).
  * Installs from the old 2.7.2 entry keep `/DATA/Gallery/immich` mounted at `/usr/src/app/upload` and Postgres 14.
    4.0.1 still detects that path and supports Postgres 14 (tested: 2.7.2 -> 4.0.1 kept the photos). Immich plans to
    deprecate Postgres <18 in v5; check both before publishing v5.
  * The database `depends_on: condition: service_healthy` is needed: without it the server starts before Postgres 19
    has initialised and AppManagement reports the install as failed.

* `Jellyfin`, `Jellyfin_Nvidia`, `Emby`, `Emby_Nvidia`: upstream's Raspberry Pi devices (and Jellyfin's `/opt/vc/lib`)
  are removed; Jellyfin's discovery ports 7359 and 1900 are UDP. Copy upstream image bumps in by hand and keep these edits.
  DLNA needs host networking and Jellyfin's DLNA plugin, so it does not work in this bridge-mode entry.
* `Immich` also passes `/dev/dri` to `immich-server` (hardware transcoding). AppManagement drops it on hosts without one.
  Machine learning stays on CPU: OpenVINO needs the `-openvino` image tag.
* `Seerr` and `Backrest` are not in upstream. Seerr's `seerr-init` service gives the config folder to the image's
  user (1000); keep its tag equal to `seerr`'s. Backrest mounts `/DATA` read-only and must not get the Docker socket or `/`.

"Check then update" writes only image tags. Changed devices, ports and volumes reach new installs only.

## Relation to the installer asset

`release/build.sh` + `release-craig.yml` build `linux-all-appstore-<tag>.tar.gz` from a tag. The installer extracts it to
`/var/lib/casaos/appstore/default` (same `default.new/` layout as the zip). That copy is only used by AppManagement as a
fallback when no configured store can be loaded; the ZIP above is what a running system normally uses. The installer
asset keeps images stripped, so apps from the fallback still use the URLs in their compose files (upstream's jsDelivr
ones unless the tarball is built from a tree that was rewritten). The v0.4.5 asset is unchanged (87 apps).

## Known limits

* Third-party image hosts remain in the data: AlbyHub (`cdn.jsdelivr.net/gh/getAlby/...`, 4 URLs), DeepSeekHarness
  (`cdn.jsdelivr.net/gh/selfhst/icons`, 2), Downtify (`raw.githubusercontent.com/henriquesebastiao/...`, 3), HFS
  (`raw.githubusercontent.com/rejetto/hfs/...`, 1). They are not IceWhale hosts and are left alone.
* Already installed apps keep the icon URL that was written into `/var/lib/casaos/apps/<app>/docker-compose.yml` at install
  time (upstream jsDelivr). Not changed by this store. (Untested one-off: `sudo sed -i 's#https://cdn.jsdelivr.net/gh/IceWhaleTech/CasaOS-AppStore@main/#https://craigmoyle.github.io/MyCasa-AppStore/#g' /var/lib/casaos/apps/*/docker-compose.yml`.)
* The UI itself still references `icon.casaos.io` (fallback icon), `awesome.casaos.io` and the ZimaSpace blog feed; those are in MyCasa-UI, not in the store.
