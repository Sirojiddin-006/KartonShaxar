#!/usr/bin/env bash
# Runs every headless test; fails on test failures or any GDScript error.
# GODOT defaults to the Steam copy of Godot.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.steam/steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64}"
status=0
for test in ${@:-gameplay_smoke water_smoke bridge_smoke bridge_fold_smoke core_mode_smoke mapgen_smoke bot_smoke net_smoke}; do
	[ -f "tests/$test.gd" ] || continue
	output=$(timeout 600 "$GODOT" --headless --path . --fixed-fps 60 --script "res://tests/$test.gd" 2>&1)
	code=$?
	echo "$output" | grep -E 'failures:|SCRIPT ERROR|^ERROR|Parse Error' | head -12
	echo "$output" | grep -vE '^(Godot Engine|\s*$|   at:|       \[)' | grep -vE 'failures:|SCRIPT ERROR|^ERROR' | head -15
	if [ $code -ne 0 ] || echo "$output" | grep -q 'SCRIPT ERROR'; then
		echo "FAILED: $test"
		status=1
	fi
done
exit $status
