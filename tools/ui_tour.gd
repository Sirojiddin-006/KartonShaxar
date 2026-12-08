extends SceneTree
## Screenshots of the main UI states for visual review (needs a display, not --headless).
## Godot --path . --script res://tools/ui_tour.gd -- --out=/abs/dir [--seed=63107] [--mode=core]
## Also shoots two settings pages and the menu at 115% interface scale (09_*, 10_*).

var game
var out := "user://ui_tour"
var seed_value := 63107
var core := false


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = int(argument.get_slice("=", 1))
		elif argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
		elif argument == "--mode=core":
			core = true
	call_deferred("run")


func frames(count: int) -> void:
	for index in range(count):
		await process_frame


func physics(count: int) -> void:
	for index in range(count):
		await physics_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	game.mode = game.Mode.CORE if core else game.Mode.CAPTURE
	game.build_match(seed_value)
	game.return_to_main()
	await frames(6)
	await shot("01_main_menu")
	game.set_running(true)
	await frames(4)
	await shot("02_round_start")
	game.workshop_open = true
	await frames(4)
	await shot("03_workshop")
	# Armour: a new vest and a worn helmet, so both buttons and the HUD bars show.
	game.workshop.buy_vest()
	game.workshop.buy_helmet()
	game.workshop.helmet = 12
	await frames(4)
	await shot("03_workshop_armor")
	game.workshop_open = false
	await physics(60 * 18)
	await shot("04_mid_round")
	Input.action_press("scoreboard")
	await frames(4)
	await shot("05_scoreboard")
	Input.action_release("scoreboard")
	# Knock the player out so the spectator view shows.
	if game.player.alive and not game.finished:
		game.player.shield_in = 0.0
		game.player.last_attacker = game.actors[7]
		game.player.last_weapon = "Karton karabin"
		game.player.take_hit(500, game.actors[7].position)
	await physics(90)
	await shot("06_spectator")
	var guard := 0
	while not game.finished and guard < 60 * 120:
		await physics_frame
		guard += 1
	await frames(10)
	await shot("07_round_end")
	game.set_running(false)
	await frames(4)
	await shot("08_pause_or_menu")
	# The settings notebook, two pages, then the menu at the largest interface scale.
	game.open_settings()
	for page in [1, 3]:
		game.settings_menu.show_tab(page)
		await frames(4)
		await shot("09_settings_%d" % page)
	game.close_settings()
	game.preferences.video["ui_scale"] = 115
	game.apply_video_profile()
	await frames(4)
	await shot("10_menu_ui_115")
	game.preferences.video["ui_scale"] = 100
	game.apply_video_profile()
	quit(0)
