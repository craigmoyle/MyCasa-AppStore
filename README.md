# MyCasa-AppStore

This is the MyCasa fork of IceWhale's [CasaOS-AppStore](https://github.com/IceWhaleTech/CasaOS-AppStore). [MyCasa](https://github.com/craigmoyle/MyCasa) is a maintained fork of CasaOS, which is end-of-life upstream. It is not affiliated with or endorsed by IceWhale.

The app catalogue for CasaOS: one `docker-compose.yml` per app under `Apps/`, with icons and screenshots, plus the category, featured and recommended lists. AppManagement loads it from a URL (a zip) and, as a fallback, from the tarball the installer extracts.

## Version

v0.4.5 (the content of the installer asset, unchanged: 87 apps). Release: [v0.4.5](https://github.com/craigmoyle/MyCasa-AppStore/releases/tag/v0.4.5); asset `linux-all-appstore-v0.4.5.tar.gz` (with a `.sha256` file next to it). The catalogue in this repository is newer than that asset (synced to upstream `main` at `00d7a65`, the latest upstream commit at the time; 183 apps, plus Seerr and Backrest added here, 185) and is published separately as the store below.

## What MyCasa changed

- **Independent store.** A workflow validates `Apps/` and publishes `store/main.zip` and the images to GitHub Pages: `https://craigmoyle.github.io/MyCasa-AppStore/store/main.zip`. Upstream used `casaos.app` and jsDelivr copies of IceWhale's repository. `update.sh` points `app-management.conf` at the new URL. How it is built, URLs, limits and how to add or sync apps: [release/STORE.md](release/STORE.md).
- Catalogue synced to upstream `main` `00d7a65`. A manual `sync-upstream-apps` workflow can pull later upstream changes (expect few).
- Fixed: wrong-case asset URLs (WebDAV, Dispatcharr) that returned 404, a PsiTransfer `ports.target` that AppManagement skipped, and the Jenkins and WebDAV icons that pointed at `icon.casaos.io`.
- `release/validate-apps.sh` checks every app; `release/build-store.sh` builds the site; `release/build.sh` builds the installer asset.

## Build

- `release/build.sh` builds `dist/linux-all-appstore-<version>.tar.gz` and its `.sha256` (needs bash, GNU tar, gzip, find, sha256sum).
- `release/validate-apps.sh` then `release/build-store.sh` build the Pages site into `site/` (needs python3 with PyYAML, perl, zip, unzip).

## Release

- Push a tag `v*` that matches `release/VERSION`: `.github/workflows/release-craig.yml` builds the tarball and uploads it, with its `.sha256`, to the GitHub release.
- Push to `main` touching `Apps/**`, `build/**`, `release/**`, `*.json` or `README.md`: `publish-store.yml` publishes the store to GitHub Pages.

## Install and update

This component is installed as part of the MyCasa release set, not on its own. On an existing CasaOS install:

```bash
curl -fsSLo update.sh https://raw.githubusercontent.com/craigmoyle/MyCasa/main/update.sh
sudo bash update.sh --check
sudo bash update.sh
```

See the [MyCasa README](https://github.com/craigmoyle/MyCasa#readme) for scope, what is tested, rollback, and the other components.
Binaries, services, config paths (`/etc/casaos`, `/var/lib/casaos`), Go module paths and release asset names keep the CasaOS names on purpose, so existing installs and updates keep working.

Adding an app: see [CONTRIBUTING.md](CONTRIBUTING.md) for the compose format. Upstream's guidance to test on your own CasaOS first still applies.

## Credits and licence

CasaOS and its app catalogue were created by IceWhale Technology and its contributors; each app belongs to its own authors and licence. MyCasa keeps upstream's history and licence: Apache License 2.0, in [LICENSE](LICENSE). Not endorsed by IceWhale. Upstream: <https://github.com/IceWhaleTech/CasaOS-AppStore>.
