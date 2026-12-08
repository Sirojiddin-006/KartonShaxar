#!/bin/sh
# Karton shahar: installs for the current user (no root): ~/.local/share/karton-shahar,
# a launcher in ~/.local/bin and a menu entry. Run again to update; --remove uninstalls.
set -e
here="$(cd "$(dirname "$0")" && pwd)"
target="$HOME/.local/share/karton-shahar"
apps="$HOME/.local/share/applications"
if [ "${1:-}" = "--remove" ]; then
	rm -rf "$target" "$apps/karton-shahar.desktop" "$HOME/.local/bin/karton-shahar"
	echo "Karton shahar o'chirildi."
	exit 0
fi
if [ -d /opt/karton-shahar ]; then
	echo "Karton shahar .deb orqali o'rnatilgan (/opt/karton-shahar). U o'zi yangilanadi; bu nusxa o'rnatilmadi."
	echo "Baribir shu nusxani o'rnatish uchun avval: sudo apt remove karton-shahar"
	exit 1
fi
mkdir -p "$target" "$apps" "$HOME/.local/bin"
cp "$here/KartonShahar.x86_64" "$here/icon.png" "$target/"
chmod +x "$target/KartonShahar.x86_64"
ln -sf "$target/KartonShahar.x86_64" "$HOME/.local/bin/karton-shahar"
cat > "$apps/karton-shahar.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Karton shahar
Comment=Karton shaharda 5v5 suv jangi
Exec=$target/KartonShahar.x86_64
Icon=$target/icon.png
Terminal=false
Categories=Game;ActionGame;
DESKTOP
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$apps" >/dev/null 2>&1 || true
echo "Karton shahar o'rnatildi. Menyudan yoki 'karton-shahar' buyrug'i bilan oching."
