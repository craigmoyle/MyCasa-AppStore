#!/usr/bin/env bash
# Validate every Apps/*/docker-compose.y*ml of the store.
# Errors  = AppManagement would skip the app, or the UI would break (exit status 1).
# Warnings = metadata the UI expects is missing; the app still loads.
# Mirrors upstream check_yaml_name.yml (name ^[a-z0-9_-]+$) and AppManagement's BuildCatalog
# (catalog keyed by compose `name`, x-casaos extension required, main must be a service).
# Usage: release/validate-apps.sh [app-dir-name ...]     Needs python3 + PyYAML.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - "$@" <<'PY'
import glob, os, re, sys
import yaml

only = set(sys.argv[1:])
errors, warnings, names = [], [], {}
files = sorted(glob.glob("Apps/*/docker-compose.yml") + glob.glob("Apps/*/docker-compose.yaml"))
if only:
    files = [f for f in files if f.split("/")[1] in only]
if not files:
    sys.exit("no compose files found")

def err(app, msg): errors.append((app, msg))
def warn(app, msg): warnings.append((app, msg))

for f in files:
    app = f.split("/")[1]
    try:
        with open(f, encoding="utf-8") as fh:
            doc = yaml.safe_load(fh)
    except Exception as e:
        err(app, "YAML does not parse: " + str(e).splitlines()[0]); continue
    if not isinstance(doc, dict):
        err(app, "compose file is not a mapping"); continue
    name = doc.get("name")
    if not isinstance(name, str) or not re.fullmatch(r"[a-z0-9_-]+", name):
        err(app, f"top-level name {name!r} must match ^[a-z0-9_-]+$")
    elif name in names:
        err(app, f"name {name!r} duplicates app {names[name]} (catalog is keyed by name)")
    else:
        names[name] = app
    services = doc.get("services")
    if not isinstance(services, dict) or not services:
        err(app, "no services"); continue
    for sname, svc in services.items():
        if not isinstance(svc, dict) or not svc.get("image"):
            err(app, f"service {sname} has no image")
    x = doc.get("x-casaos")
    if not isinstance(x, dict):
        err(app, "missing top-level x-casaos"); continue
    main = x.get("main")
    if main and main not in services:
        err(app, f"x-casaos.main {main!r} is not a service")
    for k in ("title", "tagline", "description"):
        v = x.get(k)
        if not isinstance(v, dict) or not (v.get("en_US") or v.get("en_us")):
            warn(app, f"x-casaos.{k}.en_US missing")
    for k in ("category", "author", "developer", "icon", "thumbnail", "port_map"):
        if not x.get(k):
            warn(app, f"x-casaos.{k} missing")
    if not x.get("architectures"):
        warn(app, "x-casaos.architectures missing")
    if not x.get("id"):
        warn(app, "x-casaos.id missing (only required by upstream's newer v2 store)")
    # every asset URL must point at a file that exists in the repo
    text = open(f, encoding="utf-8").read()
    text = re.sub(r"/\\\n\s*", "/", text)  # YAML folded double-quoted URLs (Netronome)
    for m in re.finditer(r"(?:https://cdn\.jsdelivr\.net/gh/(?:IceWhaleTech|LisonEvf)/CasaOS-AppStore@main|https://craigmoyle\.github\.io/MyCasa-AppStore)/(Apps/\S+?)[\"')\s]", text + " "):
        if not os.path.isfile(m.group(1)):
            err(app, "asset URL has no file in the repo: " + m.group(1))
    if "icon.casaos.io" in text:
        err(app, "references icon.casaos.io (IceWhale host)")

for app, m in errors:
    print(f"ERROR {app}: {m}")
for app, m in warnings:
    print(f"WARN  {app}: {m}")
print(f"{len(files)} apps checked, {len({a for a,_ in errors})} with errors, {len({a for a,_ in warnings})} with warnings")
sys.exit(1 if errors else 0)
PY
