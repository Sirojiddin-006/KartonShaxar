extends SceneTree
## Writes every synthesised sound to a WAV file so it can be listened to outside the game.
## Godot --headless --path . --script res://tools/sfx_preview.gd -- --out=/abs/dir [--only=rifle,flash]

const Sfx := preload("res://scripts/sfx.gd")


func _initialize() -> void:
	var out := "user://sfx_preview"
	var only: PackedStringArray = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
		elif argument.begins_with("--only="):
			only = argument.get_slice("=", 1).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	for key: String in Sfx.RECIPES:
		var stream := Sfx.render(Sfx.RECIPES[key], rng)
		if only.is_empty() or key in only:
			stream.save_to_wav(out.path_join(key + ".wav"))
			print("%s  %.2f s" % [key, float(Sfx.RECIPES[key]["dur"])])
	print("WAV files: ", ProjectSettings.globalize_path(out))
	quit()
