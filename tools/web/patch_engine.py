#!/usr/bin/env python3
"""Patches the exported Godot web engine (build/web/index.js) after export (tools/release.sh).

A Wi-Fi server (scripts/lan_web.gd) serves the game over plain http://, where browsers give no
AudioWorklet. Godot 4.7 then still loads its sample "position reporting" worklet unconditionally
and fails to start. That worklet only reports playback positions (sound goes source -> bus
directly), so without AudioWorklet it is skipped; the main mixer already falls back to
ScriptProcessor by itself. Fails loudly if the engine code no longer matches (new Godot version).
"""
import sys

PATCHES = [
	("GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet.addModule(path)",
		"GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet?ctx.audioWorklet.addModule(path):Promise.resolve()"),
	("this._source.connect(this.getPositionWorklet());",
		"if(GodotAudio.ctx.audioWorklet){this._source.connect(this.getPositionWorklet())}"),
]

path = sys.argv[1] if len(sys.argv) > 1 else "build/web/index.js"
text = open(path, encoding="utf-8").read()
for old, new in PATCHES:
	if text.count(new) == 1:
		continue
	if text.count(old) != 1:
		sys.exit("patch_engine: pattern not found once in %s: %s" % (path, old))
	text = text.replace(old, new)
open(path, "w", encoding="utf-8").write(text)
print("patch_engine: index.js patched for http:// (no AudioWorklet)")
