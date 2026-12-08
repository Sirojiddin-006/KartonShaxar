extends SceneTree
## Frame-time probe for graphics changes (needs a display, e.g. Xvfb + Mesa llvmpipe).
## godot --path . --script res://tools/perf_probe.gd -- --seed=27019 --preset=low [--frames=90]
## [--texture=0|1|2] [--scale=N] [--video=occlusion:1,msaa:0] [--hide=tiles0,tiles1,actors,hud,...] [--bots]
## Prints the mean and 90th percentile frame time over a few fixed views at 960x540.

var game
var seed_value := 27019
var preset := "low"
var sample_frames := 90
var texture_level := -1
var scale_override := -1
var bots := false
## Experiment: hide parts of the scene (tiles0..tiles3, actors, props, hud, fog, sky, decor).
var hide: PackedStringArray = []
var video_overrides := {}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = int(argument.get_slice("=", 1))
		elif argument.begins_with("--preset="):
			preset = argument.get_slice("=", 1)
		elif argument.begins_with("--texture="):
			texture_level = int(argument.get_slice("=", 1))
		elif argument.begins_with("--scale="):
			scale_override = int(argument.get_slice("=", 1))
		elif argument.begins_with("--video="):
			# --video=occlusion:1,msaa:0 overrides single video options after the preset.
			for pair in argument.get_slice("=", 1).split(","):
				video_overrides[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
		elif argument.begins_with("--hide="):
			hide = argument.get_slice("=", 1).split(",")
		elif argument == "--bots":
			bots = true
		elif argument.begins_with("--frames="):
			sample_frames = int(argument.get_slice("=", 1))
	call_deferred("run")


func run() -> void:
	DisplayServer.window_set_size(Vector2i(960, 540))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for index in range(3):
		await process_frame
	game.preferences.apply_preset(preset == "low")
	if texture_level >= 0:
		game.preferences.video["texture"] = texture_level
	game.build_match(seed_value)
	game.preferences.video.merge(video_overrides, true)
	if scale_override > 0:
		game.preferences.video["scale"] = scale_override
	game.apply_video_profile()
	Engine.max_fps = 0
	game.set_running(true)
	if not bots:
		# Freeze the bots so every run renders the same scene (--bots keeps the AI running).
		for actor in game.actors:
			if actor != game.player:
				actor.process_mode = Node.PROCESS_MODE_DISABLED
	apply_hide()
	var layout = game.arena.layout
	var views := [[Vector3(0, 0, -6), Vector3(0, 1.2, 6)]]
	for site in layout.sites:
		views.append([site["center"] + Vector3(0, 0, -9), site["center"]])
	views.append([game.arena.spawn_point(0, 2), Vector3.ZERO])
	var times: Array[float] = []
	var monitors := {"process": 0.0, "physics": 0.0, "objects": 0.0, "primitives": 0.0, "draws": 0.0}
	var monitor_samples := 0
	for view in views:
		stand(view[0], view[1])
		for index in range(10):
			await process_frame
		var last := Time.get_ticks_usec()
		for index in range(sample_frames):
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			monitors["process"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			monitors["physics"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			monitors["objects"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			monitors["primitives"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			monitors["draws"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			monitor_samples += 1
	times.sort()
	var instances := {}
	for tile in game.arena.tiles:
		var kind: int = tile.get_meta("kind")
		instances[kind] = instances.get(kind, 0) + tile.multimesh.instance_count
	print("PERF tiles=%d instances by kind=%s" % [game.arena.tiles.size(), instances])
	var total := 0.0
	for value in times:
		total += value
	print("PERF preset=%s texture=%d seed=%d mean=%.1f ms p90=%.1f ms draw_calls=%d" % [preset, game.preferences.video["texture"], seed_value,
		total / times.size(), times[int(times.size() * 0.9)],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for key in monitors:
		monitors[key] = snappedf(monitors[key] / maxi(monitor_samples, 1), 0.01)
	print("PERF averages %s" % monitors)
	quit()


func apply_hide() -> void:
	for tile in game.arena.tiles:
		if hide.has("tiles%d" % tile.get_meta("kind")):
			tile.visible = false
	if hide.has("actors"):
		for actor in game.actors:
			if actor != game.player:
				actor.visible = false
	if hide.has("props"):
		for prop in game.arena.props:
			prop.visible = false
	if hide.has("hud"):
		game.hud.visible = false
	if hide.has("fog"):
		game.arena.environment.fog_enabled = false
	if hide.has("sky"):
		game.arena.environment.background_mode = Environment.BG_COLOR
	if hide.has("decor"):
		for child in game.arena.get_children():
			if child is GeometryInstance3D and not child is MultiMeshInstance3D:
				child.visible = false
	if hide.has("view"):
		game.player.emitter.visible = false


func stand(at: Vector3, look: Vector3) -> void:
	var player = game.player
	player.position = Vector3(at.x, 0.04, at.z)
	var direction: Vector3 = look - player.position
	player.rotation.y = atan2(-direction.x, -direction.z)
	player.pitch = -0.05
	player.update_view_angles()
