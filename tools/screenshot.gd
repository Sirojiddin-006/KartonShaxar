extends SceneTree
## Renders a few views of a map to PNG for visual checks (needs a display, not --headless).
## Godot --path . --script res://tools/screenshot.gd -- --seed=27019 --out=/tmp/shots [--weapon=14] [--aim] [--full]

var game
var out := "user://shots"
var seed_value := 27019
var weapon := -1
var aim := false
var full := false


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = int(argument.get_slice("=", 1))
		elif argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
		elif argument.begins_with("--weapon="):
			weapon = int(argument.get_slice("=", 1))
		elif argument == "--aim":
			aim = true
		elif argument == "--full":
			full = true
	call_deferred("run")


func frames(count: int) -> void:
	for index in range(count):
		await process_frame


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	game.preferences.apply_preset(not full)
	game.build_match(seed_value)
	game.apply_video_profile()
	game.set_running(true)
	game.show_tactical_map = true
	await frames(5)
	var player = game.player
	if weapon >= 0:
		game.workshop.tokens = 99
		game.workshop_open = true
		game.select_workshop_item(weapon)
		game.close_workshop()
	await frames(5)
	await shot("01_spawn")
	# Overhead of the whole map.
	var top := Camera3D.new()
	root.add_child(top)
	top.position = Vector3(0, 150, 0)
	top.rotation_degrees = Vector3(-90, 0, 0)
	top.fov = 50
	top.far = 400
	top.make_current()
	game.set_running(false)
	await frames(4)
	await shot("02_overhead")
	top.queue_free()
	player.camera.make_current()
	game.set_running(true)
	# Street level near the first site and the first bridge / gate.
	var layout = game.arena.layout
	for site in layout.sites:
		if site["team"] == 0:
			stand(site["center"] + Vector3(0, 0, -9), site["center"])
			await frames(6)
			await shot("03_site_" + site["name"])
	if not game.arena.bridges.is_empty():
		var bridge = game.arena.bridges[0]
		stand(bridge.ramp_foot(-1.0) + (bridge.ramp_foot(-1.0) - bridge.position).normalized() * 3.0, bridge.position)
		await frames(6)
		await shot("04_bridge")
	if not game.arena.panels.is_empty():
		var panel = game.arena.panels[0]
		stand(panel["point"] - panel["normal"] * 4.0, panel["point"])
		await frames(6)
		await shot("05_gate")
	# Fire a burst of water at a building to show drops and stains.
	stand(Vector3(0, 0.04, -6), Vector3(0, 1.2, 6))
	if aim:
		# Hold the real aim action so player_step keeps aiming (setting the flags lasts one frame).
		Input.action_press("aim")
		await frames(30)
		await shot("06_aim")
	for index in range(4):
		game.use_player_weapon(player)
		await frames(2)
	await shot("06_firing")
	await frames(40)
	await shot("07_stains")
	quit()


func stand(at: Vector3, look: Vector3) -> void:
	var player = game.player
	player.position = Vector3(at.x, 0.04, at.z)
	var direction: Vector3 = look - player.position
	player.rotation.y = atan2(-direction.x, -direction.z)
	player.pitch = -0.05
	player.update_view_angles()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(name + ".png"))
