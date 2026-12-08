#!/usr/bin/env bash
# Prepares a Linux server for overnight bot training (see TUNGI_OQITISH.md next to this file).
# Installs: tmux, unzip, python3-numpy, Godot 4.7.2 (headless-capable official build, x86_64 or arm64),
# Claude Code (native installer). Then imports the project once so assets are cached in .godot/.
set -euo pipefail
cd "$(dirname "$0")/../.."
PROJECT="$(pwd)"
VERSION="4.7.2-stable"

sudo apt-get update -y
sudo apt-get install -y tmux unzip curl python3 python3-numpy

case "$(uname -m)" in
	x86_64) ARCH="linux.x86_64" ;;
	aarch64|arm64) ARCH="linux.arm64" ;;
	*) echo "unsupported CPU $(uname -m)"; exit 1 ;;
esac
mkdir -p "$HOME/godot"
if [ ! -x "$HOME/godot/godot" ]; then
	curl -fL -o /tmp/godot.zip "https://github.com/godotengine/godot/releases/download/${VERSION}/Godot_v${VERSION}_${ARCH}.zip"
	unzip -o /tmp/godot.zip -d "$HOME/godot"
	mv "$HOME/godot/Godot_v${VERSION}_${ARCH}" "$HOME/godot/godot"
	chmod +x "$HOME/godot/godot"
fi
"$HOME/godot/godot" --version

if ! command -v claude >/dev/null 2>&1; then
	curl -fsSL https://claude.ai/install.sh | bash
fi

# First import builds .godot/ (GLB weapon models, etc.); headless runs fail without it.
"$HOME/godot/godot" --headless --path "$PROJECT" --import || true
echo "GODOT=$HOME/godot/godot" > "$PROJECT/tools/overnight/env.sh"
echo "setup done: export GODOT=$HOME/godot/godot"
