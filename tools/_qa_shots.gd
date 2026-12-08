extends SceneTree
## Throwaway QA capture tool (delete after use).

const StreetLayout := preload("res://scripts/street_layout.gd")
const Workshop := preload("res://scripts/workshop.gd")

var game
var out := "/tmp/qa"
var seed_value := 27019
var full := false
var part := "all"
var cam: Camera3D


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = int(argument.get_slice("=", 1))
		elif argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
		elif argument.begins_with("--part="):
			part = argument.get_slice("=", 1)
		elif argument == "--full":
			full = true
	call_deferred("run")


func frames(count: int) -> void:
	for index in range(count):
		if game:
			game.round_remaining = 60.0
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
	await frames(5)
	for actor in game.actors:
		if actor != game.player:
			actor.set_physics_process(false)
	game.player.shield_in = 99999.0
	if part == "all" or part == "facade":
		await facades()
	if part == "all" or part == "rig":
		await rig()
	if part == "wind":
		await wind()
	if part == "all" or part == "weapons":
		await weapons()
	quit()


func free_cam(at: Vector3, look: Vector3, fov := 70.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		root.add_child(cam)
	cam.fov = fov
	cam.position = at
	cam.look_at(look, Vector3.UP)
	cam.make_current()


func facades() -> void:
	game.hud.visible = false
	var layout = game.arena.layout
	var shots := 0
	var candidates := []
	for j in range(StreetLayout.NZ):
		for i in range(StreetLayout.NX):
			var cell := Vector2i(i, j)
			var kind = layout.kind(cell)
			if kind == StreetLayout.Cell.WALL or kind == StreetLayout.Cell.CRAWL:
				continue
			for direction in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				var other: Vector2i = cell + direction
				if StreetLayout.inside(other) and layout.kind(other) == StreetLayout.Cell.WALL:
					candidates.append([cell, direction])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var step := maxi(1, candidates.size() / 14)
	for index in range(0, candidates.size(), step):
		var cell: Vector2i = candidates[index][0]
		var direction: Vector2i = candidates[index][1]
		var center: Vector3 = StreetLayout.world(cell)
		var d := Vector3(direction.x, 0, direction.y)
		var side := Vector3(d.z, 0, -d.x)
		# Straight-on view of the wall face, then an oblique one along it.
		free_cam(center - d * 2.6 + Vector3.UP * 1.7, center + d * 3.0 + Vector3.UP * 2.6, 75.0)
		await frames(3)
		await shot("facade_%02d_a" % shots)
		free_cam(center + d * 1.6 - side * 2.8 + Vector3.UP * 1.6, center + d * 3.0 + side * 3.0 + Vector3.UP * 1.8, 75.0)
		await frames(3)
		await shot("facade_%02d_b" % shots)
		shots += 1
	# Rooftops from above at a low angle.
	free_cam(Vector3(0, 22, -40), Vector3(0, 6, -10), 60.0)
	await frames(3)
	await shot("facade_roofs_a")
	free_cam(Vector3(30, 18, 0), Vector3(10, 6, 0), 60.0)
	await frames(3)
	await shot("facade_roofs_b")
	game.hud.visible = true
	game.player.camera.make_current()


var overlays: Array = []


func show_zones(actor, on: bool) -> void:
	for mesh in overlays:
		mesh.queue_free()
	overlays.clear()
	if not on:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1, 0, 1, 0.25)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	for collision in actor.hurtbox.get_children():
		var box := BoxMesh.new()
		box.size = collision.shape.size
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.material_override = material
		collision.add_child(mesh)
		overlays.append(mesh)


func pose_shots(bot, name: String, center: Vector3) -> void:
	for view in [["side", Vector3(3.6, 0.9, 0)], ["front", Vector3(0, 0.9, -3.6)], ["back", Vector3(1.2, 1.3, 3.3)], ["hands", Vector3(1.1, 1.5, -1.1)]]:
		free_cam(center + view[1], center + Vector3(0, 0.85 if view[0] != "hands" else 1.0, 0), 42.0)
		show_zones(bot, false)
		await frames(2)
		await shot("rig_%s_%s" % [name, view[0]])
		if view[0] == "side" or view[0] == "front":
			show_zones(bot, true)
			await frames(2)
			await shot("rig_%s_%s_zones" % [name, view[0]])
	show_zones(bot, false)


func rig() -> void:
	game.hud.visible = false
	var player = game.player
	player.position = Vector3(0, 0.04, 6)
	var bot = null
	for actor in game.actors:
		if actor != player and actor.team == player.team:
			bot = actor
			break
	game.team_brains[bot.team].controlled[bot] = true
	var spot: Vector3 = game.arena.spawn_point(0, 2) + Vector3(0, 0.04, 0)
	spot.y = 0.04
	player.position = game.arena.spawn_point(1, 2)
	bot.position = spot
	bot.rotation.y = 0.0
	for weapon in [2, 6, 8, 11, 13]:
		bot.equip_bot_weapon(weapon)
		bot.velocity = Vector3.ZERO
		await frames(8)
		await pose_shots(bot, "stand_w%02d" % weapon, spot)
	bot.equip_bot_weapon(11)
	bot.velocity = Vector3(0, 0, -5.0)
	for k in range(3):
		await frames(7)
		await pose_shots(bot, "walk%d" % k, spot)
	bot.velocity = Vector3.ZERO
	bot.set_crouching(true)
	await frames(30)
	await pose_shots(bot, "crouch", spot)
	bot.velocity = Vector3(0, 0, -2.0)
	await frames(10)
	await pose_shots(bot, "crouchwalk", spot)
	bot.velocity = Vector3.ZERO
	bot.set_crouching(false)
	await frames(30)
	bot.body.start_reload(1.0)
	bot.reload_in = 0.5
	await frames(2)
	await pose_shots(bot, "reload", spot)
	bot.reload_in = 0.0
	await frames(10)
	bot.body.hit(Vector3(1, 0, 0))
	await frames(2)
	await pose_shots(bot, "flinch", spot)
	await frames(30)
	# Deaths: backwards and forwards in the open.
	for fall in [["back", Vector3(0, 0, 1)], ["fwd", Vector3(0, 0, -1)]]:
		bot.body.revive()
		bot.body.dead_for = -1.0
		await frames(5)
		bot.body.die(fall[1])
		await frames(50)
		await pose_shots(bot, "dead_" + fall[0], spot)
		await wait_seconds(3.5)
		await pose_shots(bot, "flat_" + fall[0], spot)
	# Death next to a wall, falling into it.
	var layout = game.arena.layout
	var found := false
	for j in range(StreetLayout.NZ):
		for i in range(StreetLayout.NX):
			var cell := Vector2i(i, j)
			if found or layout.kind(cell) != StreetLayout.Cell.STREET:
				continue
			var other := cell + Vector2i(0, -1)
			if StreetLayout.inside(other) and layout.kind(other) == StreetLayout.Cell.WALL:
				found = true
				var wall_spot: Vector3 = StreetLayout.world(cell) + Vector3(0, 0.04, -3.0 + 0.45)
				bot.body.revive()
				bot.body.dead_for = -1.0
				bot.position = wall_spot
				bot.rotation.y = 0.0
				await frames(5)
				bot.body.die(Vector3(0, 0, -1))
				await frames(50)
				free_cam(wall_spot + Vector3(2.6, 1.2, 0.8), wall_spot + Vector3(0, 0.6, 0), 55.0)
				await frames(2)
				await shot("rig_wall_dead_side")
				free_cam(wall_spot + Vector3(0.3, 1.6, 2.6), wall_spot + Vector3(0, 0.6, 0), 55.0)
				await frames(2)
				await shot("rig_wall_dead_back")
				# Crouched against the wall.
				bot.body.revive()
				bot.body.dead_for = -1.0
				bot.set_crouching(true)
				await frames(30)
				free_cam(wall_spot + Vector3(2.4, 1.0, 0.8), wall_spot + Vector3(0, 0.6, 0), 55.0)
				await frames(2)
				await shot("rig_wall_crouch_side")
				bot.set_crouching(false)
	bot.body.revive()
	game.hud.visible = true
	player.camera.make_current()


func wait_seconds(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		game.round_remaining = 60.0
		await process_frame


func weapons() -> void:
	var player = game.player
	player.position = Vector3(0, 0.04, -6)
	var direction: Vector3 = Vector3(0, 1.2, 6) - player.position
	player.rotation.y = atan2(-direction.x, -direction.z)
	player.pitch = -0.05
	player.update_view_angles()
	player.camera.make_current()
	for weapon in range(15):
		game.workshop.tokens = 99
		game.workshop_open = true
		game.select_workshop_item(weapon)
		game.close_workshop()
		game.workshop.equipped = weapon
		player.equip_weapon(weapon)
		var name := "wpn_%02d" % weapon
		await frames(30)
		await shot(name + "_a_idle")
		Input.action_press("fire")
		await frames(1)
		Input.action_release("fire")
		await shot(name + "_b_fire1")
		await frames(2)
		await shot(name + "_b_fire3")
		await frames(40)
		var item: Dictionary = Workshop.STOCK[weapon]
		player.ammo["loaded"] = 0
		player.begin_reload()
		var duration: float = item["reload"]
		var elapsed := 0.0
		for mark in [0.3, 0.55, 0.8]:
			while elapsed < mark * duration:
				game.round_remaining = 60.0
				await physics_frame
				elapsed += 1.0 / Engine.physics_ticks_per_second
			await shot(name + "_c_reload_%02d" % int(mark * 100))
		await frames(60)
		Input.action_press("aim")
		await frames(25)
		await shot(name + "_d_aim")
		Input.action_press("fire")
		await frames(1)
		Input.action_release("fire")
		await frames(1)
		await shot(name + "_e_aimfire")
		Input.action_release("aim")
		await frames(25)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(name + ".png"))


func flip_meshes(node: Node) -> void:
	for child in node.get_children():
		flip_meshes(child)
	if node is MeshInstance3D and node.mesh is ArrayMesh and node.mesh.get_surface_count() == 1 and not (node.mesh is PrimitiveMesh):
		var arrays: Array = node.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] != null or v.size() % 3 != 0:
			return
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for t in range(0, v.size(), 3):
			var tmp := v[t + 1]; v[t + 1] = v[t + 2]; v[t + 2] = tmp
			var tn := n[t + 1]; n[t + 1] = n[t + 2]; n[t + 2] = tn
			var tc := c[t + 1]; c[t + 1] = c[t + 2]; c[t + 2] = tc
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		node.mesh = mesh


func wind() -> void:
	game.hud.visible = false
	var player = game.player
	player.position = Vector3(0, 0.04, 6)
	var bots := []
	for actor in game.actors:
		if actor != player and actor.team == player.team:
			bots.append(actor)
	for index in range(2):
		var bot = bots[index]
		game.team_brains[bot.team].controlled[bot] = true
		bot.position = Vector3(-0.8 + index * 1.6, 0.04, -2)
		bot.rotation.y = 0.0
		bot.equip_bot_weapon(11)
	flip_meshes(bots[1].body)
	await frames(10)
	for view in [["front", Vector3(0, 1.4, -3.2)], ["above", Vector3(0.5, 3.4, -1.8)], ["side", Vector3(3.5, 1.2, -0.5)]]:
		free_cam(Vector3(0, 0.04, -2) + view[1], Vector3(0, 0.9, -2), 50.0)
		await frames(3)
		await shot("wind_" + view[0])
