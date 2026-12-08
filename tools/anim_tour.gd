extends SceneTree
## Captures the weapon and body animations as PNGs for visual checks (needs a display).
## godot --path . --script res://tools/anim_tour.gd -- --out=/abs/dir [--seed=27019]
## Files: view_<weapon>_<phase>.png (first person: idle, fire, reload stages) and
## body_<pose>.png (a bot seen from the front: stand, armour, helmet off, walk, crouch, fire, reload, fall, flat).

const Workshop := preload("res://scripts/workshop.gd")

var game
var out := "user://anim"
var seed_value := 27019


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = int(argument.get_slice("=", 1))
		elif argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
	call_deferred("run")


func frames(count: int) -> void:
	for index in range(count):
		await process_frame


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	game.build_match(seed_value)
	game.set_running(true)
	await frames(5)
	var player = game.player
	# Freeze everyone else so nobody walks into the shots or knocks the player out.
	for actor in game.actors:
		if actor != player:
			actor.set_physics_process(false)
	player.shield_in = 9999.0
	stand(player, Vector3(0, 0.04, -6), Vector3(0, 1.2, 6))
	for weapon in [0, 6, 8, 10, 13]:
		game.workshop.tokens = 99
		game.workshop_open = true
		game.select_workshop_item(weapon)
		game.close_workshop()
		game.workshop.equipped = weapon
		player.equip_weapon(weapon)
		var name := "view_%02d" % weapon
		await frames(30)
		await shot(name + "_a_idle")
		Input.action_press("fire")
		await frames(2)
		Input.action_release("fire")
		await frames(1)
		await shot(name + "_b_fire")
		await frames(20)
		var item: Dictionary = Workshop.STOCK[weapon]
		player.ammo["loaded"] = 0
		player.begin_reload()
		var duration: float = item["reload"]
		var marks := [0.25, 0.45, 0.62, 0.8]
		var elapsed := 0.0
		for mark in marks:
			while elapsed < mark * duration:
				await physics_frame
				elapsed += 1.0 / Engine.physics_ticks_per_second
			await shot(name + "_c_reload_%02d" % int(mark * 100))
		await frames(60)
	# A bot close-up: put a teammate in front of the camera and pose it.
	var bot = null
	for actor in game.actors:
		if actor != player and actor.team == player.team:
			bot = actor
			break
	game.team_brains[bot.team].controlled[bot] = true
	var spot: Vector3 = player.position + Vector3(0, 0, 2.6)
	bot.position = spot
	bot.rotation.y = 0.0
	bot.equip_bot_weapon(10)
	await frames(10)
	await shot("body_a_stand")
	# Armour: vest and helmet worn, then the helmet breaks and flies off.
	bot.loadout.vest = Workshop.VEST_POINTS
	bot.loadout.helmet = Workshop.HELMET_POINTS
	await frames(3)
	await shot("body_a_armor")
	bot.loadout.helmet = 0
	await frames(8)
	await shot("body_a_helmet_off")
	bot.loadout.vest = 0
	await frames(3)
	bot.velocity = Vector3(0, 0, -5.0)
	await frames(9)
	await shot("body_b_walk")
	bot.velocity = Vector3.ZERO
	bot.set_crouching(true)
	await frames(20)
	await shot("body_c_crouch")
	bot.set_crouching(false)
	await frames(20)
	bot.body.fire()
	await frames(1)
	await shot("body_d_fire")
	await frames(20)
	bot.body.start_reload(1.0)
	bot.reload_in = 0.6
	await frames(1)
	await shot("body_e_reload")
	bot.reload_in = 0.0
	await frames(10)
	bot.body.die(Vector3(0, 0, 1))
	await frames(12)
	await shot("body_f_fall")
	await frames(40)
	await shot("body_g_down")
	quit()


func stand(player, at: Vector3, look: Vector3) -> void:
	player.position = Vector3(at.x, 0.04, at.z)
	var direction: Vector3 = look - player.position
	player.rotation.y = atan2(-direction.x, -direction.z)
	player.pitch = -0.05
	player.update_view_angles()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(name + ".png"))
