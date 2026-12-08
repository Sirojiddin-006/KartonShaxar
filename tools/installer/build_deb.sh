#!/usr/bin/env bash
# Builds a .deb for Debian/Ubuntu/Mint: double-click opens the system installer, the game goes to
# /opt/karton-shahar with a menu entry, icon and the `karton-shahar` command. A newer .deb upgrades it.
#   tools/installer/build_deb.sh VERSION BINARY ICON OUT.deb
set -euo pipefail
umask 022
version="$1" binary="$2" icon="$3" out="$4"
root=$(mktemp -d)
chmod 755 "$root"
trap 'rm -rf "$root"' EXIT
install -Dm755 "$binary" "$root/opt/karton-shahar/KartonShahar.x86_64"
install -Dm644 "$icon" "$root/usr/share/icons/hicolor/512x512/apps/karton-shahar.png"
mkdir -p "$root/usr/bin" "$root/DEBIAN"
ln -s /opt/karton-shahar/KartonShahar.x86_64 "$root/usr/bin/karton-shahar"
install -Dm644 /dev/stdin "$root/usr/share/applications/karton-shahar.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Karton shahar
Comment=Karton shaharda 5v5 suv jangi
Exec=/opt/karton-shahar/KartonShahar.x86_64
Icon=karton-shahar
Terminal=false
Categories=Game;ActionGame;
StartupWMClass=Karton Shahar
DESKTOP
size=$(du -sk --exclude=DEBIAN "$root" | cut -f1)
cat > "$root/DEBIAN/control" <<CONTROL
Package: karton-shahar
Version: $version
Section: games
Priority: optional
Architecture: amd64
Depends: libc6 (>= 2.28), libgl1
Installed-Size: $size
Maintainer: Karton shahar <noreply@game.ziro.uz>
Homepage: https://game.ziro.uz
Description: Karton shahar - 5v5 water fight in a cardboard city
 Online and offline team shooter: capture the centre or carry the water core.
 Windows, Linux and macOS players share one server.
CONTROL
cat > "$root/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
POST
cp "$root/DEBIAN/postinst" "$root/DEBIAN/postrm"
chmod 755 "$root/DEBIAN/postinst" "$root/DEBIAN/postrm"
fakeroot dpkg-deb --build -Zxz "$root" "$out" >/dev/null
