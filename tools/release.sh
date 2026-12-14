#!/usr/bin/env bash
# Builds every download (Windows installer + zip, Linux tar.gz, macOS zip), writes version.json and,
# with --deploy, publishes the site and restarts the game server on this machine.
#   tools/release.sh            # build into build/dist
#   tools/release.sh --deploy   # build, then copy to /opt/karton and restart karton-server
# Before a release: bump VERSION in scripts/game.gd, config/version in project.godot,
# tools/installer/release.json and the Windows preset's file_version/product_version ("X.Y.0.0") in
# export_presets.cfg (and Net.PROTOCOL if the network messages changed). The script stops if they differ.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/godot/godot}"
WEB="${WEB:-/opt/karton/www}"
SERVER_DIR="${SERVER_DIR:-/opt/karton/server}"
VERSION=$(grep -oP 'const VERSION := "\K[^"]+' scripts/game.gd)
NOTES_VERSION=$(python3 -c 'import json;print(json.load(open("tools/installer/release.json"))["version"])')
[ "$VERSION" = "$NOTES_VERSION" ] || { echo "scripts/game.gd VERSION $VERSION != release.json $NOTES_VERSION"; exit 1; }
PROJECT_VERSION=$(grep -oP '^config/version="\K[^"]+' project.godot)
[ "$VERSION" = "$PROJECT_VERSION" ] || { echo "scripts/game.gd VERSION $VERSION != project.godot $PROJECT_VERSION"; exit 1; }
# Windows file properties: four numbers (0.17 -> 0.17.0.0).
WIN_VERSION=$(python3 -c 'import sys;p=sys.argv[1].split(".");print(".".join((p+["0"]*4)[:4]))' "$VERSION")
for key in file_version product_version; do
	grep -q "^application/$key=\"$WIN_VERSION\"" export_presets.cfg \
		|| { echo "export_presets.cfg application/$key is not \"$WIN_VERSION\""; exit 1; }
done
DIST=build/dist
rm -rf build/windows build/linux build/macos build/web "$DIST"
mkdir -p build/windows build/linux build/macos build/web "$DIST"

echo "== import + export $VERSION"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Windows" build/windows/KartonShahar.exe 2>&1 | grep -iE "error" || true
"$GODOT" --headless --path . --export-release "Linux" build/linux/KartonShahar.x86_64 2>&1 | grep -iE "error" || true
"$GODOT" --headless --path . --export-release "macOS" build/macos/KartonShahar.zip 2>&1 | grep -iE "error" || true
# Browser build for /play (needs the web_nothreads_* export templates).
"$GODOT" --headless --path . --export-release "Web" build/web/index.html 2>&1 | grep -iE "error" || true
for f in build/windows/KartonShahar.exe build/linux/KartonShahar.x86_64 build/macos/KartonShahar.zip build/web/index.pck build/web/index.wasm; do
	[ -s "$f" ] || { echo "export failed: $f"; exit 1; }
done
# Home screen app: manifest and icons (the shell links them).
cp tools/web/app/manifest.webmanifest tools/web/app/icon-*.png build/web/
# nginx serves these with gzip_static (/play/ in /etc/nginx/sites-available/karton): 39 MB wasm -> ~9 MB.
python3 tools/web/patch_engine.py build/web/index.js
gzip -9 -k -f build/web/index.wasm build/web/index.pck build/web/index.js

echo "== package"
makensis -V2 -DVERSION="$VERSION" -DSOURCE="$PWD/build/windows/KartonShahar.exe" \
	-DOUTFILE="$PWD/$DIST/KartonShahar-$VERSION-windows-setup.exe" tools/installer/windows.nsi
(cd build/windows && zip -q -9 "../../$DIST/KartonShahar-$VERSION-windows.zip" KartonShahar.exe)
stage="build/linux/KartonShahar-$VERSION"
mkdir -p "$stage"
cp build/linux/KartonShahar.x86_64 assets/ui/icon.png "$stage/"
cp tools/installer/linux_install.sh "$stage/install.sh"
tar -C build/linux -czf "$DIST/KartonShahar-$VERSION-linux-x86_64.tar.gz" "KartonShahar-$VERSION"
# In-game updater: just the binary (Windows reuses windows.zip, the .deb goes through pkexec).
(cd build/linux && zip -q -9 "../../$DIST/KartonShahar-$VERSION-linux-x86_64.zip" KartonShahar.x86_64)
cp build/macos/KartonShahar.zip "$DIST/KartonShahar-$VERSION-macos.zip"
tools/installer/build_deb.sh "$VERSION" build/linux/KartonShahar.x86_64 assets/ui/icon.png \
	"$DIST/KartonShahar-$VERSION-linux-amd64.deb"

python3 - "$VERSION" "$DIST" <<'PY'
import datetime, hashlib, json, os, sys
version, dist = sys.argv[1], sys.argv[2]
notes = json.load(open("tools/installer/release.json"))
online = json.load(open("data/online.json"))
protocol = int(open("scripts/net.gd").read().split("const PROTOCOL := ")[1].split()[0])
names = {"windows": f"KartonShahar-{version}-windows-setup.exe", "windows_zip": f"KartonShahar-{version}-windows.zip",
         "linux": f"KartonShahar-{version}-linux-amd64.deb", "linux_zip": f"KartonShahar-{version}-linux-x86_64.tar.gz",
         "linux_update": f"KartonShahar-{version}-linux-x86_64.zip", "macos": f"KartonShahar-{version}-macos.zip"}
files = {}
for key, name in names.items():
    path = os.path.join(dist, name)
    digest = hashlib.sha256(open(path, "rb").read()).hexdigest()
    files[key] = {"name": name, "url": f"downloads/{name}", "size": os.path.getsize(path), "sha256": digest}
data = {"version": version, "protocol": protocol, "date": datetime.date.today().isoformat(),
        "changes": notes["changes"], "server": online.get("server", ""), "files": files,
        # scripts/updater.gd: zips holding only the game binary, swapped in place by the game itself.
        "update": {"windows": files["windows_zip"], "linux": files["linux_update"]}}
json.dump(data, open(os.path.join(dist, "version.json"), "w"), ensure_ascii=False, indent=1)
print(json.dumps({k: (v["name"], v["size"]) for k, v in files.items()}, indent=1))
PY

if [ "${1:-}" != "--deploy" ]; then
	echo "Built into $DIST (add --deploy to publish)."
	exit 0
fi

echo "== deploy"
sudo mkdir -p "$WEB/downloads" "$SERVER_DIR"
sudo rsync -a --delete --exclude downloads --exclude status.json --exclude version.json --exclude play site/ "$WEB/"
sudo cp "$DIST"/KartonShahar-"$VERSION"-* "$WEB/downloads/"
# Keep this and the previous version's files only.
keep=$(ls "$WEB/downloads" | grep -oP 'KartonShahar-\K[0-9.]+(?=-)' | sort -uV | tail -2 | tr '\n' '|' | sed 's/|$//')
for f in "$WEB"/downloads/KartonShahar-*; do
	echo "$(basename "$f")" | grep -qE "KartonShahar-($keep)-" || sudo rm -f "$f"
done
sudo cp "$DIST/version.json" "$WEB/version.json"
# The browser version at /play (the site rsync above excludes it).
sudo rsync -a --delete --exclude /v/ build/web/ "$WEB/play/"
# A copy per version: a Wi-Fi server (scripts/lan.gd) serves phones the build of its own version.
sudo mkdir -p "$WEB/play/v"
sudo rsync -a --delete build/web/ "$WEB/play/v/$VERSION/"
# Accounts (tools/auth): the service the game server and the clients ask about logins.
sudo mkdir -p /opt/karton/auth
sudo install -m 644 tools/auth/karton_auth.py /opt/karton/auth/karton_auth.py
sudo install -m 644 tools/auth/karton-auth.service /etc/systemd/system/karton-auth.service
sudo chown -R karton:karton /opt/karton/auth
sudo systemctl daemon-reload
sudo systemctl enable --now karton-auth >/dev/null 2>&1
sudo systemctl restart karton-auth
sudo install -m 755 build/linux/KartonShahar.x86_64 "$SERVER_DIR/KartonShahar.x86_64"
sudo chown -R karton:karton "$SERVER_DIR"
sudo chown karton:karton "$WEB"
sudo systemctl restart karton-server
sleep 3
systemctl is-active karton-server
echo "Published $VERSION"
