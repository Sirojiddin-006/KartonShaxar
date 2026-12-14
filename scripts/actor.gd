extends CharacterBody3D

const Workshop := preload("res://scripts/workshop.gd")
const Combat := preload("res://scripts/combat.gd")
const BotBrain := preload("res://scripts/bot_brain.gd")
const WeaponModel := preload("res://scripts/weapon_model.gd")
const ActorBody := preload("res://scripts/actor_body.gd")
const ViewRig := preload("res://scripts/view_rig.gd")
const HEIGHT := 1.73
const CROUCH_HEIGHT := 1.07
const BODY_RADIUS := 0.33
const VIEW_HEIGHT := 1.52
const CROUCH_VIEW_HEIGHT := 0.86
const MAX_HP := 100
const HURT_LAYER := 4
const KNIFE_SWING_TIME := 0.29
const BOT_DROP_SPEED := 78.0
const MAX_PAINT := 10
const CELL_REACH := 3.2
## Movement inaccuracy: spread grows with ground speed (relative to SPREAD_SPEED) and is at least
## AIR_SPREAD times the base in the air. Stopping (no input or reversing) brakes with STOP_ACCEL.
const SPREAD_SPEED := 5.5
const MOVE_SPREAD := 2.2
const AIR_SPREAD := 4.0
const MOVE_ACCEL := 34.0
const STOP_ACCEL := 62.0
## Display names: team 0 (Yalpiz), team 1 (Marjon). The human player is shown as "Siz".
const NAMES := [["Qaychi", "Skotch", "Bukla", "Yelim", "Burchak"], ["Tasma", "Quti", "Qatlam", "Shtamp", "Gofra"]]

var game
var team := 0
var slot := 0
var is_player := false
var alive := true
var hp := MAX_HP
var shot_in := 0.0
var shield_in := 0.0
var pitch := 0.0
var body_collider: CollisionShape3D
var body_capsule: CapsuleShape3D
var standing_capsule: CapsuleShape3D
var hurtbox: Area3D
var crouching := false
var aiming := false
var aim_blend := 0.0
var recoil := Vector2.ZERO
var model_kick := 0.0
var weapon_index := 0
var ammo: Dictionary = {}
var magazines: Dictionary = {}
var reload_in := 0.0
var knife_swing := 0.0
var weapon_model: WeaponModel
var route := PackedVector3Array()
var route_index := 0
var route_revision := -1
var stalled_for := 0.0
## Counts the times the game placed this actor itself (round start, comeback): the online server's
## movement check (net_guard.gd) restarts from the new place.
var placed := 0
var last_route_position := Vector3.ZERO
var goal_id := -1
var route_goal := -2
var brain: BotBrain
var camera: Camera3D
var model: Node3D
## Bots: the animated cardboard rig (same node as `model`). Player: first-person hands (`rig`).
var body: ActorBody
var rig: ViewRig
var emitter: Node3D
var hit_flash := 0.0
var flash_in := 0.0
var stride := 0.0
var paint_marks: Array[MeshInstance3D] = []
var throw_mode := 0
var loadout: Workshop
## Set by game.armor_damage for the hit being dealt: points the armour took, and whether it broke.
var armor_soaked := 0
var armor_broke := false
var step_noise_in := 0.0
var bot_gun: WeaponModel
var last_hit_from := Vector3.INF
## Who dealt the most recent damage, with which weapon title and zone (kill feed, stats).
var last_attacker = null
var last_weapon := ""
var last_zone := -1
## Whether the hit that set last_zone came through cover (the kill feed draws a wall mark).
var last_pierced := false
var display_name := ""
## Match statistics; round_* keys reset every round (game.reset_round_state).
var stats := {"kills": 0, "deaths": 0, "assists": 0, "damage": 0, "heads": 0, "mvp": 0, "round_kills": 0, "round_damage": 0}
## Weapon inspect animation time left (F); cancelled by firing, reloading or switching.
var inspect_in := 0.0
const INSPECT_TIME := 1.6
var paint_time := 0.0
## Online server: peer id of the human driving this actor (0 = a bot). Online client: the
## human's peer for other actors (scoreboard), always 0 for the local player.
var remote_peer := 0
## Server: whether the remote client reports standing on the floor / holding E.
var net_floor := true
var net_use := false
var net_step_in := 0.0


func setup(owner_game, team_index: int, number: int, controlled: bool) -> void:
	game = owner_game
	team = team_index
	slot = number
	is_player = controlled
	display_name = "Siz" if controlled else NAMES[team][slot]
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.26
	body_collider = CollisionShape3D.new()
	body_capsule = CapsuleShape3D.new()
	body_capsule.height = HEIGHT
	body_capsule.radius = BODY_RADIUS
	body_collider.shape = body_capsule
	body_collider.position.y = HEIGHT * 0.5
	add_child(body_collider)
	build_hurtbox()
	standing_capsule = body_capsule.duplicate()
	if is_player:

		camera = Camera3D.new()
		camera.position.y = VIEW_HEIGHT
		camera.fov = 80.0
		camera.near = 0.04
		camera.current = true
		add_child(camera)
		build_emitter()
	else:
		brain = BotBrain.new()
		build_model()
	reset_at_base()


func build_hurtbox() -> void:
	hurtbox = Area3D.new()
	hurtbox.monitoring = false
	hurtbox.monitorable = false
	hurtbox.collision_layer = HURT_LAYER
	hurtbox.collision_mask = 0
	add_child(hurtbox)
	add_hit_zone(Combat.Zone.HEAD, Vector3(0, 1.49, 0.01), Vector3(0.45, 0.38, 0.39))
	add_hit_zone(Combat.Zone.TORSO, Vector3(0, 0.985, 0), Vector3(0.63, 0.63, 0.38))
	for side in [-1, 1]:
		add_hit_zone(Combat.Zone.ARM, Vector3(side * 0.405, 1.03, 0), Vector3(0.16, 0.42, 0.22))
		add_hit_zone(Combat.Zone.LEG, Vector3(side * 0.17, 0.35, 0), Vector3(0.23, 0.62, 0.24))


func add_hit_zone(zone: Combat.Zone, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	collision.set_meta("zone", zone)
	collision.set_meta("standing_y", center.y)
	collision.set_meta("standing_height", size.y)
	hurtbox.add_child(collision)


func hit_zone(shape_index: int) -> Combat.Zone:
	var owner := hurtbox.shape_find_owner(shape_index)
	return hurtbox.shape_owner_get_owner(owner).get_meta("zone")


func build_model() -> void:
	var color: Color = game.arena.TEAM[team]
	body = ActorBody.new()
	model = body
	add_child(body)
	body.build(game.arena, color, team)
	if team == game.local_team:
		var marker := Label3D.new()
		marker.text = "◆"
		marker.font_size = 38
		marker.pixel_size = 0.004
		marker.modulate = color
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.position.y = 1.95
		body.add_child(marker)


func build_emitter() -> void:
	emitter = Node3D.new()
	camera.add_child(emitter)
	emitter.position = Vector3(0.255, -0.215, -0.65)
	emitter.rotation.y = 0.19
	rig = ViewRig.new()
	emitter.add_child(rig)
	var arena = game.arena
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = arena.TEAM[team].darkened(0.2)
	sleeve.roughness = 0.9
	var cap := StandardMaterial3D.new()
	cap.albedo_color = arena.TEAM[team]
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#8fd6f0")
	water.roughness = 0.15
	rig.build(sleeve, arena.material(Color("#d8b98c"), true), cap, water)
	equip_weapon(0)


func equip_weapon(index: int) -> void:
	if is_instance_valid(weapon_model) and index == weapon_index:
		return
	weapon_index = index
	throw_mode = 0
	inspect_in = 0.0
	if is_player:
		game.hide_throw_preview()
		emitter.show()
	if index != Workshop.KNIFE_INDEX and not Workshop.is_utility(index):
		var item: Dictionary = Workshop.STOCK[index]
		if not magazines.has(index):
			magazines[index] = {"loaded": item["capacity"], "reserve": item["reserve"]}
	ammo = magazines.get(index, {})
	reload_in = 0.0
	knife_swing = 0.0
	if is_instance_valid(weapon_model):
		emitter.remove_child(weapon_model)
		weapon_model.queue_free()
	weapon_model = WeaponModel.new()
	emitter.add_child(weapon_model)
	weapon_model.build(index, false)
	if rig:
		rig.set_weapon(index, weapon_model.bounds, Workshop.item_at(index).get("color", game.arena.TEAM[team]))


## Bots hold their bought weapon as a small model in front of the body.
func equip_bot_weapon(index: int) -> void:
	weapon_index = index
	var item: Dictionary = Workshop.STOCK[index]
	magazines.clear()
	magazines[index] = {"loaded": item["capacity"], "reserve": item["reserve"]}
	ammo = magazines[index]
	reload_in = 0.0
	if is_instance_valid(bot_gun):
		bot_gun.queue_free()
	bot_gun = WeaponModel.new()
	model.add_child(bot_gun)
	bot_gun.build(index)
	body.attach_gun(bot_gun)


func reset_equipment() -> void:
	magazines.clear()
	if is_instance_valid(weapon_model):
		emitter.remove_child(weapon_model)
		weapon_model.queue_free()
		weapon_model = null
	equip_weapon(0)


func reset_at_base() -> void:
	position = game.arena.spawn_point(team, slot)
	placed += 1
	rotation.y = PI if team == 0 else 0.0
	pitch = 0.0
	set_crouching(false)
	if camera:
		camera.position = Vector3(0, VIEW_HEIGHT, 0)
		camera.rotation = Vector3.ZERO
		camera.fov = 80.0
		aiming = false
		aim_blend = 0.0
		recoil = Vector2.ZERO
		model_kick = 0.0
		reload_in = 0.0
		knife_swing = 0.0
		throw_mode = 0
		emitter.show()
	if body:
		body.revive()
	hp = MAX_HP
	alive = true
	shield_in = 1.0
	flash_in = 0.0
	shot_in = 0.15
	velocity = Vector3.ZERO
	collision_layer = 2
	collision_mask = 3
	hurtbox.collision_layer = HURT_LAYER
	route.clear()
	route_goal = -2
	route_revision = -1
	stalled_for = 0.0
	last_route_position = position
	clear_paint()
	last_hit_from = Vector3.INF
	last_attacker = null
	last_weapon = ""
	last_zone = -1
	last_pierced = false
	if brain:
		brain.reset(slot, team)


## Turns the view by angles in radians (the phone's gyroscope): `yaw` left, `lift` up.
func turn_view(yaw: float, lift: float) -> void:
	if not alive:
		return
	rotation.y += yaw
	pitch = clampf(pitch + lift, -1.48, 1.48)
	update_view_angles()


func look_with_mouse(motion: Vector2) -> void:
	if not alive:
		return
	var mouse: Dictionary = game.preferences.mouse
	var sensitivity: float = lerpf(0.00255, 0.00165 * mouse["scoped"] / 100.0, aim_blend) * mouse["sensitivity"] / 100.0
	rotation.y -= motion.x * sensitivity
	pitch = clampf(pitch - motion.y * sensitivity * (-1.0 if mouse["invert"] else 1.0), -1.48, 1.48)
	update_view_angles()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or game.sim_paused():
		return
	if game.online() and not is_player:
		# Drawn from snapshots (net.client_step -> net_puppet).
		return
	if not alive:
		if is_player:
			update_spectator(delta)
		return
	shot_in = maxf(shot_in - delta, 0)
	shield_in = maxf(shield_in - delta, 0)
	hit_flash = maxf(hit_flash - delta, 0)
	if paint_time > 0.0:
		paint_time -= delta
		if paint_time <= 0.0:
			clear_paint()
	flash_in = maxf(flash_in - delta, 0.0)
	if remote_peer != 0 and not is_player:
		# Server: a human moves this actor; position comes from their client.
		return
	if not is_on_floor():
		velocity.y -= 19.0 * delta
	if is_player and game.input_blocked():
		velocity.x = move_toward(velocity.x, 0.0, STOP_ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, STOP_ACCEL * delta)
		game.net.use_held = false
	elif is_player:
		player_step(delta)
	else:
		bot_step(delta)
	move_and_slide()


## Visual only: the bot rig follows movement, crouch, reload and keeps folding after a knock-out.
func _process(delta: float) -> void:
	if body == null or not is_instance_valid(game) or game.sim_paused():
		return
	var worn: Workshop = game.loadout_of(self)
	if worn != null:
		body.set_armor(worn.vest > 0, worn.helmet > 0)
	body.animate(delta, velocity, crouching, reload_in)


## On the floor: remote humans report it, everyone else asks the physics body.
func grounded() -> bool:
	return net_floor if remote_peer != 0 and not is_player and game.hosting() else is_on_floor()


## Online client: place another actor from the interpolated snapshots.
func net_puppet(place: Vector3, yaw: float, motion: Vector3, is_alive: bool, crouch: bool, health: int,
		weapon: int, reload: float, delta: float) -> void:
	if alive and not is_alive:
		net_knock_out()
	elif not alive and is_alive and game.running:
		reset_alive()
	hp = health
	if not alive:
		return
	position = place
	rotation.y = yaw
	velocity = motion
	set_crouching(crouch)
	if reload > 0.0 and reload_in <= 0.0 and body:
		body.start_reload(reload)
	reload_in = reload
	if weapon != weapon_index or not is_instance_valid(bot_gun):
		show_held(weapon)
	if Vector2(motion.x, motion.z).length() > 4.2 and not crouch:
		net_step_in -= delta
		if net_step_in <= 0.0:
			net_step_in = 0.42
			game.play_sound("step", position)


## A puppet's model holds `index` (any item, knife and utilities included).
func show_held(index: int) -> void:
	weapon_index = index
	if model == null or index < 0 or index > Workshop.KNIFE_INDEX:
		return
	if is_instance_valid(bot_gun):
		bot_gun.queue_free()
	bot_gun = WeaponModel.new()
	model.add_child(bot_gun)
	bot_gun.build(index)
	body.attach_gun(bot_gun)


func reset_alive() -> void:
	alive = true
	collision_layer = 2
	collision_mask = 3
	hurtbox.collision_layer = HURT_LAYER
	if body:
		body.revive()


## Online client: the server knocked this actor out (no damage is dealt on clients).
func net_knock_out() -> void:
	if not alive:
		return
	alive = false
	hp = 0
	collision_layer = 0
	collision_mask = 0
	hurtbox.collision_layer = 0
	if body:
		body.die(global_position - last_hit_from if last_hit_from != Vector3.INF else -global_basis.z)
	if is_player:
		emitter.hide()
		throw_mode = 0
		game.hide_throw_preview()
		game.workshop_open = false
		game.notify("Jamoadoshni kuzatyapsiz", 1.5)


func update_spectator(delta: float) -> void:
	var ally = game.spectate_ally()
	if ally == null:
		return
	# Over the right shoulder, pulled in front of walls so the view never ends up inside a building.
	var pivot: Vector3 = ally.global_position + Vector3.UP * 1.9
	var desired: Vector3 = pivot + ally.global_basis.z * 2.6 + ally.global_basis.x * 0.6 + Vector3.UP * 0.35
	var ray := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = pivot + (Vector3(hit["position"]) - pivot) * 0.85
	camera.global_position = camera.global_position.lerp(desired, minf(delta * 10.0, 1.0))
	camera.global_rotation.y = lerp_angle(camera.global_rotation.y, ally.rotation.y, minf(delta * 10.0, 1.0))
	camera.global_rotation.x = -0.18
	camera.global_rotation.z = 0.0


func player_step(delta: float) -> void:
	update_stance(delta)
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := transform.basis * Vector3(input.x, 0.0, input.y)
	aiming = weapon_index != Workshop.KNIFE_INDEX and not Workshop.is_utility(weapon_index) and Input.is_action_pressed("aim")
	var sprinting := not crouching and Input.is_action_pressed("sprint") and not aiming
	var speed := 6.1
	if crouching:
		speed = 3.15
	elif aiming:
		speed = 4.25
	elif sprinting:
		speed = 8.35
	var wanted := Vector2(direction.x, direction.z) * speed
	var accel := MOVE_ACCEL
	if is_on_floor() and (wanted.length() < 0.1 or Vector2(velocity.x, velocity.z).dot(wanted) < 0.0):
		accel = STOP_ACCEL
	velocity.x = move_toward(velocity.x, wanted.x, accel * delta)
	velocity.z = move_toward(velocity.z, wanted.y, accel * delta)
	if is_on_floor() and not crouching and Input.is_action_just_pressed("jump"):
		velocity.y = 6.1
	# Walking and sprinting are audible to enemy bots; crouching or aiming moves quietly.
	if is_on_floor() and Vector2(velocity.x, velocity.z).length() > 5.0:
		step_noise_in -= delta
		if step_noise_in <= 0.0:
			step_noise_in = 0.32 if sprinting else 0.42
			game.emit_noise(position, 0.55 if sprinting else 0.35, "step", team)
			game.play_sound("step")
	game.use_action(Input.is_action_pressed("fold"), Input.is_action_just_pressed("fold"))
	if weapon_index == Workshop.KNIFE_INDEX:
		update_knife(delta, speed)
	elif Workshop.is_utility(weapon_index):
		update_held_utility(delta, speed)
	else:
		update_weapon(delta, speed)


func update_stance(delta: float) -> void:
	if Input.is_action_pressed("crouch"):
		set_crouching(true)
	elif crouching and can_stand():
		set_crouching(false)
	var view_height := CROUCH_VIEW_HEIGHT if crouching else VIEW_HEIGHT
	camera.position.y = move_toward(camera.position.y, view_height, delta * 6.3)


func set_crouching(value: bool) -> void:
	if crouching == value:
		return
	crouching = value
	body_capsule.height = CROUCH_HEIGHT if value else HEIGHT
	body_collider.position.y = body_capsule.height * 0.5
	var height_scale := body_capsule.height / HEIGHT
	for collision in hurtbox.get_children():
		collision.position.y = collision.get_meta("standing_y") * height_scale
		collision.shape.size.y = collision.get_meta("standing_height") * height_scale


func can_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_capsule
	query.transform.origin = global_position + Vector3.UP * (HEIGHT * 0.5 + 0.03)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func target_height() -> float:
	return 0.76 if crouching else 1.30


func update_weapon(delta: float, speed: float) -> void:
	var item: Dictionary = Workshop.STOCK[weapon_index]
	if reload_in > 0.0:
		reload_in = maxf(reload_in - delta, 0.0)
		if reload_in == 0.0:
			var amount := mini(item["capacity"] - ammo["loaded"], ammo["reserve"])
			ammo["loaded"] += amount
			ammo["reserve"] -= amount
	var firing := Input.is_action_pressed("fire")
	var trigger := Input.is_action_just_pressed("fire") if item.get("semi", false) else firing
	var recovering := 0.10 if firing and reload_in == 0.0 else 0.56
	recoil = recoil.move_toward(Vector2.ZERO, delta * recovering)
	model_kick = move_toward(model_kick, 0.0, delta * 3.0)
	update_view_angles()
	if trigger:
		inspect_in = 0.0
	if Input.is_action_just_pressed("reload") or (trigger and ammo["loaded"] == 0 and shot_in <= 0.0):
		inspect_in = 0.0
		begin_reload()
	if trigger and reload_in == 0.0 and shot_in <= 0.0 and ammo["loaded"] > 0:
		shot_in = game.use_player_weapon(self)
		ammo["loaded"] -= 1
		var rise: float = item["kick"] * stability()
		recoil.x = minf(recoil.x + rise, 0.235)
		recoil.y = clampf(recoil.y + game.random.randf_range(-0.55, 0.55) * rise, -0.065, 0.065)
		model_kick = minf(model_kick + 0.38, 0.75)
		rig.fire()
		update_view_angles()

	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 7.0)
	var aim_fov: float = item.get("aim_fov", 62.0)
	camera.fov = lerpf(80.0, aim_fov, aim_blend)
	var motion := clampf(Vector2(velocity.x, velocity.z).length() / speed, 0.0, 1.0)
	stride += delta * (7.0 + 5.0 * motion)
	# Rear sight a hair under the eye line (the barrel must not cover the target); scoped guns sit
	# lower since the scope overlay takes over at the end of the blend.
	var aim_height := -0.18 if aim_fov < 45.0 else -0.13
	if is_instance_valid(weapon_model) and aim_fov >= 45.0:
		aim_height = -weapon_model.sight_height - 0.014
	var pose := Vector3(0.255, -0.215, -0.65).lerp(Vector3(0, aim_height, -0.61), aim_blend)
	pose += Vector3(sin(stride) * motion * 0.012, cos(stride * 2.0) * motion * 0.007, 0.0)
	var reload_progress := 1.0 - reload_in / float(item["reload"]) if reload_in > 0.0 else 0.0
	rig.update(delta, reload_progress, game.effects)
	# Aiming steadies the animation: kicks and the reload swing shrink while aiming down sights.
	var steady := lerpf(1.0, 0.45, aim_blend)
	var base := Transform3D(Basis.from_euler(Vector3(0.0, lerpf(0.19, 0.0, aim_blend), 0.0)), pose)
	var animated := base * Transform3D(rig.offset.basis.slerp(Basis.IDENTITY, 1.0 - steady), rig.offset.origin * steady)
	emitter.transform = animated
	emitter.visible = not scoped()
	if inspect_in > 0.0:
		inspect_in = maxf(inspect_in - delta, 0.0)
		# Swing the weapon sideways to show its flank, then bring it back.
		var swing := sin(PI * (1.0 - inspect_in / INSPECT_TIME))
		emitter.position += Vector3(-0.14, 0.07, 0.10) * swing
		emitter.rotation += Vector3(-0.12, 1.2, 0.45) * swing


func begin_inspect() -> void:
	if weapon_index == Workshop.KNIFE_INDEX or Workshop.is_utility(weapon_index) or reload_in > 0.0 or aiming:
		return
	inspect_in = INSPECT_TIME


func update_knife(delta: float, speed: float) -> void:
	if Input.is_action_just_pressed("fire") and shot_in <= 0.0:
		shot_in = game.use_player_weapon(self)
		knife_swing = KNIFE_SWING_TIME
	knife_swing = move_toward(knife_swing, 0.0, delta)
	var swing := sin(PI * knife_swing / KNIFE_SWING_TIME)
	aim_blend = move_toward(aim_blend, 0.0, delta * 7.0)
	camera.fov = lerpf(80.0, 62.0, aim_blend)
	recoil = recoil.move_toward(Vector2.ZERO, delta * 0.56)
	model_kick = move_toward(model_kick, 0.0, delta * 3.0)
	update_view_angles()
	var motion := clampf(Vector2(velocity.x, velocity.z).length() / speed, 0.0, 1.0)
	stride += delta * (7.0 + 5.0 * motion)
	emitter.position = Vector3(0.30 - swing * 0.37, -0.265 + swing * 0.13, -0.65 - swing * 0.19)
	emitter.position.y += cos(stride * 2.0) * motion * 0.009
	emitter.rotation = Vector3(0.04 - swing * 0.42, 0.32 + swing * 0.87, -0.30 - swing * 0.55)


func begin_reload() -> void:
	if weapon_index == Workshop.KNIFE_INDEX or Workshop.is_utility(weapon_index):
		return
	var item: Dictionary = Workshop.STOCK[weapon_index]
	if reload_in == 0.0 and ammo["loaded"] < item["capacity"] and ammo["reserve"] > 0:
		reload_in = item["reload"]
		game.play_sound("reload")


func scoped() -> bool:
	return is_player and alive and aim_blend > 0.82 and Workshop.has_scope(weapon_index)


func stability() -> float:
	var scale := 0.63 if crouching else 1.0
	return scale * lerpf(1.0, 0.65, aim_blend)


## Half-width (as a tangent) of the random cone for a weapon with base `spread` right now.
func spread_extent(spread: float) -> float:
	return spread * stability() * movement_spread()


## Spread multiplier from moving: 1 standing still, up to ~3.9 at a sprint, AIR_SPREAD in the air.
func movement_spread() -> float:
	if game.legacy.has("spread"):
		return 1.0 + (velocity.length() * 0.08 if is_player else Vector2(velocity.x, velocity.z).length() * 0.12)
	var ratio := clampf(Vector2(velocity.x, velocity.z).length() / SPREAD_SPEED, 0.0, 1.6)
	var factor := 1.0 + pow(ratio, 1.5) * MOVE_SPREAD
	if not is_on_floor():
		factor = maxf(factor, AIR_SPREAD)
	return factor


## Extra crosshair gap in pixels caused by movement (dynamic crosshair); 0 when standing still.
func crosshair_spread() -> float:
	if camera == null or not is_instance_valid(game) or not game.workshop:
		return 0.0
	var spread := float(game.workshop.active_item().get("spread", 0.0))
	var extra := spread_extent(spread) - spread * stability()
	var half_height := get_viewport().get_visible_rect().size.y * 0.5
	return clampf(extra * half_height / tan(deg_to_rad(camera.fov) * 0.5), 0.0, 60.0)


func shot_direction(spread: float) -> Vector3:
	var extent := spread_extent(spread)
	var local := Vector3(game.random.randf_range(-extent, extent), game.random.randf_range(-extent, extent), -1)
	return (camera.global_basis * local).normalized()


func muzzle_position() -> Vector3:
	return weapon_model.pulse_origin.global_position


func update_view_angles() -> void:
	camera.rotation.x = clampf(pitch + recoil.x, -1.48, 1.48)
	camera.rotation.y = recoil.y


func update_held_utility(delta: float, speed: float) -> void:
	aim_blend = move_toward(aim_blend, 0.0, delta * 7.0)
	camera.fov = move_toward(camera.fov, 80.0, delta * 180.0)
	recoil = recoil.move_toward(Vector2.ZERO, delta * 0.56)
	model_kick = move_toward(model_kick, 0.0, delta * 3.0)
	update_view_angles()
	var motion := clampf(Vector2(velocity.x, velocity.z).length() / speed, 0.0, 1.0)
	stride += delta * (7.0 + 5.0 * motion)
	var over := Input.is_action_pressed("fire")
	var under := Input.is_action_pressed("aim")
	if over or under:
		# Hold to aim: left = overhand, right = underhand, both = middle lob.
		throw_mode = game.ThrowMode.MIDDLE if over and under else (game.ThrowMode.OVERHAND if over else game.ThrowMode.UNDERHAND)
		game.show_throw_preview(self, throw_mode)
	elif throw_mode != game.ThrowMode.NONE:
		var mode := throw_mode
		throw_mode = game.ThrowMode.NONE
		game.hide_throw_preview()
		if shot_in <= 0.0:
			game.throw_player_utility(self, mode)
			return
	var pose := Vector3(0.31, -0.25, -0.65)
	var turn := Vector3(-0.21, 0.20, -0.22)
	if throw_mode == game.ThrowMode.OVERHAND:
		pose = Vector3(0.27, -0.05, -0.42)
		turn = Vector3(0.55, 0.10, -0.30)
	elif throw_mode == game.ThrowMode.UNDERHAND:
		pose = Vector3(0.24, -0.43, -0.52)
		turn = Vector3(-0.65, 0.15, 0.10)
	elif throw_mode == game.ThrowMode.MIDDLE:
		pose = Vector3(0.28, -0.22, -0.48)
	emitter.position = emitter.position.lerp(pose + Vector3(0, cos(stride * 2.0) * motion * 0.009, 0), minf(delta * 12.0, 1.0))
	emitter.rotation = emitter.rotation.lerp(turn, minf(delta * 12.0, 1.0))


func bot_step(delta: float) -> void:
	var profile: Dictionary = BotBrain.PROFILES[game.bot_level]
	brain.update(self, profile, delta)
	update_bot_reload(delta)
	var team_brain = game.team_brains[team]
	goal_id = team_brain.goal_for(self)
	if team_brain.fold_job(self) >= 0 and team_brain.fold_reach(self, team_brain.fold_job(self)):
		team_brain.work_fold(self)
	if loadout.slots[Workshop.Slot.PRIMARY] < 0 and brain.target == null and not team_brain.controlled.has(self):
		var pickup = game.nearest_pickup(self, 8.0)
		if pickup != null and pickup.resting and Workshop.slot_for(pickup.index) == Workshop.Slot.PRIMARY:
			if Vector2(pickup.position.x - position.x, pickup.position.z - position.z).length() < 1.3:
				game.take_pickup(self, pickup)
			else:
				goal_id = game.arena.layout.nearest_point(pickup.position)
	if game.mode == game.Mode.CORE and brain.target == null and game.can_buy_seal_kit(self):
		var kit = game.nearest_pickup(self, 1.3)
		if kit != null and kit.index == Workshop.SEAL_KIT_INDEX:
			game.take_pickup(self, kit)
	if brain.move_point != Vector3.INF:
		goal_id = game.arena.layout.nearest_point(brain.move_point)
	var goal := path_goal(delta)
	if brain.move_point != Vector3.INF and Vector2(brain.move_point.x - position.x, brain.move_point.z - position.z).length() < CELL_REACH:
		goal = brain.move_point
	goal = core_pickup_goal(goal, team_brain)
	var using_core := false
	if game.mode == game.Mode.CORE and brain.target == null and game.core.can_use(self):
		using_core = game.core.begin_use(self)
	elif game.mode == game.Mode.CORE and game.core.user == self:
		game.core.cancel_use()
	var holding: bool = team_brain.holding(self) and brain.action == BotBrain.Action.FOLLOW and goal_reached()
	if using_core or holding:
		goal = position
	var enemy = brain.target
	var has_target: bool = enemy != null and enemy.alive
	var facing := Vector3.ZERO
	var speed: float = profile["speed"]
	if has_target:
		facing = (enemy.position - position).slide(Vector3.UP)
		if shot_in <= 0.0 and brain.reaction_in <= 0.0 and reload_in <= 0.0:
			shoot_bot(enemy, profile)
		if profile["counter_strafe"] and brain.action == BotBrain.Action.ENGAGE:
			goal = position + global_basis.x * brain.strafe * 1.5
			speed *= 0.55
	elif brain.look_point != Vector3.INF:
		facing = (brain.look_point - position).slide(Vector3.UP)
	# Hold angles crouched sometimes; tunnels force a crouch in path_goal.
	if holding and profile["caution"] > 0.6 and not layout_crawl():
		set_crouching(slot % 2 == 0)

	var movement := (goal - position).slide(Vector3.UP)
	if movement.length() > 0.45:
		movement = movement.normalized()
		var origin := position + Vector3.UP * 0.65
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + movement * 0.85, 3, [get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			var bias := 1.0 if slot % 2 == 0 else -1.0
			movement = movement.rotated(Vector3.UP, bias * 0.87)
	else:
		movement = Vector3.ZERO
	if crouching:
		speed *= 0.6
	velocity.x = move_toward(velocity.x, movement.x * speed, delta * 19.0)
	velocity.z = move_toward(velocity.z, movement.z * speed, delta * 19.0)
	if movement.length_squared() > 0.1 and speed > 4.2 and not crouching:
		step_noise_in -= delta
		if step_noise_in <= 0.0:
			step_noise_in = 0.45
			game.emit_noise(position, 0.3, "step", team)
			game.play_sound("step", position)
	if facing.length_squared() < 0.03:
		facing = movement
	if facing.length_squared() > 0.03:
		# Turn at a human-limited speed instead of snapping.
		var desired := atan2(-facing.x, -facing.z)
		var difference := wrapf(desired - rotation.y, -PI, PI)
		rotation.y += clampf(difference, -profile["turn"] * delta, profile["turn"] * delta)


## The nearest waypoint can lie a couple of metres from a dropped core, out of pickup reach:
## the fetcher (or any attacker passing within 3 m) walks the last steps onto the core itself.
## Defenders do the same with a planted core, which they must stand next to to seal.
func core_pickup_goal(goal: Vector3, team_brain) -> Vector3:
	if game.mode != game.Mode.CORE:
		return goal
	var spot: Vector3 = game.core.core_position
	var near := Vector2(spot.x - position.x, spot.z - position.z).length()
	# A planted core usually lies between waypoints, out of seal reach of the nearest one:
	# defenders close by walk the last metres onto it.
	if game.core.state == game.core.State.PLANTED and team == game.core.defenders():
		return Vector3(spot.x, position.y, spot.z) if near < 6.0 else goal
	if game.core.state != game.core.State.DROPPED or team != game.core.attackers():
		return goal
	if near < 6.0 and (near < 3.0 or self == team_brain.core_fetcher()):
		return Vector3(spot.x, position.y, spot.z)
	return goal


func goal_reached() -> bool:
	if route.is_empty():
		return true
	var last := route[route.size() - 1]
	return Vector2(last.x - position.x, last.z - position.z).length() < 1.2


func layout_crawl() -> bool:
	return game.arena.layout.is_crawl(position)


func ammo_ratio() -> float:
	if ammo.is_empty():
		return 1.0
	var item: Dictionary = Workshop.STOCK[weapon_index]
	return float(ammo["loaded"]) / float(item["capacity"])


func begin_bot_reload() -> void:
	if ammo.is_empty() or reload_in > 0.0:
		return
	var item: Dictionary = Workshop.STOCK[weapon_index]
	if ammo["loaded"] < item["capacity"] and ammo["reserve"] > 0:
		reload_in = item["reload"] * 1.1
		body.start_reload(reload_in)
		game.play_sound("reload", position)


func update_bot_reload(delta: float) -> void:
	if reload_in <= 0.0 or ammo.is_empty():
		return
	reload_in = maxf(reload_in - delta, 0.0)
	if reload_in == 0.0:
		var item: Dictionary = Workshop.STOCK[weapon_index]
		var amount := mini(item["capacity"] - ammo["loaded"], ammo["reserve"])
		ammo["loaded"] += amount
		ammo["reserve"] -= amount


## Bots fire their bought weapon. Aim error comes from the brain's tracking model.
func shoot_bot(enemy, profile: Dictionary) -> void:
	if flash_in > 0.15:
		return
	if ammo.is_empty() or ammo["loaded"] <= 0:
		begin_bot_reload()
		return
	var origin := position + Vector3.UP * (0.8 if crouching else 1.33)
	var height: float = enemy.target_height() * (1.12 if brain.aim_head else 0.78)
	var aim: Vector3 = enemy.global_position + Vector3.UP * height + brain.aim_error - origin
	var to_target := aim.slide(Vector3.UP).normalized()
	if (-global_basis.z).dot(to_target) < 0.97:
		return
	if game.smoke_between(origin, origin + aim):
		return
	var item: Dictionary = Workshop.STOCK[weapon_index]
	var scale: float = profile["damage_scale"]
	var weapon: Dictionary = item.merged({"damage": roundi(item["damage"] * scale), "head": roundi(item["head"] * scale)}, true)
	var flight := aim.length() / float(item["speed"])
	aim += enemy.velocity * flight * 0.8
	aim.y += 0.5 * game.water.GRAVITY * flight * flight
	var spread: float = float(item["spread"]) * movement_spread() + float(profile["spread"]) * 0.12
	for drop in range(item.get("drops", 1)):
		var jitter := Vector3(game.random.randf_range(-spread, spread), game.random.randf_range(-spread, spread),
			game.random.randf_range(-spread, spread))
		game.fire_drop(self, origin, (aim.normalized() + jitter).normalized(), weapon, item["color"])
	game.play_sound(item["sound"], position)
	body.fire()
	if is_instance_valid(bot_gun):
		game.muzzle_burst(bot_gun.pulse_origin.global_position, aim, item, weapon_index)
	ammo["loaded"] -= 1
	brain.burst += 1
	var delay: float = item["interval"] * lerpf(1.0, 1.45, 1.0 - float(profile["damage_scale"]))
	# Automatic weapons fire short bursts at range so recoil-free bots do not laser.
	if not item.get("semi", false) and brain.burst >= 4 and position.distance_to(enemy.position) > 14.0:
		brain.burst = 0
		delay += 0.32
	shot_in = delay


func path_goal(delta: float) -> Vector3:
	var flat_position := Vector3(position.x, 0, position.z)
	var arena = game.arena
	if route_revision != arena.layout.revision or stalled_for >= 0.9 or goal_id != route_goal:
		route = arena.route_to_waypoint(flat_position, goal_id)
		route_goal = goal_id
		route_index = 0
		route_revision = arena.layout.revision
		stalled_for = 0.0
		last_route_position = flat_position
	if route.is_empty():
		stalled_for += delta
		return flat_position

	if flat_position.distance_squared_to(last_route_position) > 0.25:
		stalled_for = 0.0
		last_route_position = flat_position
	var target := route[route_index]
	var horizontal_target := Vector3(target.x, 0, target.z)
	var vertical_ready := target.y < 0.1 or absf(target.y - position.y) < 0.48
	if route_index < route.size() - 1 and flat_position.distance_to(horizontal_target) < 0.8 and vertical_ready:
		route_index += 1
		target = route[route_index]
	if flat_position.distance_to(Vector3(target.x, 0, target.z)) > 0.67:
		stalled_for += delta
	# Crouch through low tunnels on the way.
	var layout = arena.layout
	var crawling: bool = layout.is_crawl(position) or layout.is_crawl(position.lerp(Vector3(target.x, 0, target.z),
		minf(1.0, 2.2 / maxf(position.distance_to(target), 0.01))))
	if crawling:
		set_crouching(true)
	elif crouching and can_stand():
		set_crouching(false)
	return target


## A vest takes 40% of the water's shove and of the aim punch ("tagging"): armoured fighters
## hold their line and crosshair better under fire (grenade blasts included).
const VEST_PUSH := 0.6


## Water pressure shoves the target and punches the player's aim.
func apply_force(direction: Vector3, force: float) -> void:
	var worn: Workshop = game.loadout_of(self)
	if worn != null and worn.vest > 0:
		force *= VEST_PUSH
	var push := direction.slide(Vector3.UP).normalized() * force * 0.9
	if remote_peer != 0 and not is_player and game.hosting():
		game.net.send_push(self, push, force * 0.012)
		return
	velocity.x += push.x
	velocity.z += push.z
	if is_player:
		recoil.x = minf(recoil.x + force * 0.012, 0.235)
		update_view_angles()


## Harmless coloured splats from the decoy.
func add_paint(color: Color) -> void:
	paint_time = 9.0
	if paint_marks.size() >= MAX_PAINT:
		var oldest: MeshInstance3D = paint_marks.pop_front()
		oldest.queue_free()
	var mark := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = randf_range(0.07, 0.13)
	mesh.height = mesh.radius * 0.7
	mark.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mark.material_override = material
	var angle := randf() * TAU
	mark.position = Vector3(sin(angle) * 0.3, randf_range(0.4, 1.6), cos(angle) * 0.2)
	add_child(mark)
	paint_marks.append(mark)


func clear_paint() -> void:
	for mark in paint_marks:
		mark.queue_free()
	paint_marks.clear()
	paint_time = 0.0


func take_hit(damage: int, from := Vector3.INF) -> bool:
	if shield_in > 0.0 or not alive:
		return false
	var before := hp
	hp = maxi(hp - damage, 0)
	hit_flash = 0.22
	if body and from != Vector3.INF:
		body.hit(global_position - from)
	game.record_damage(self, last_attacker, before - hp)
	if from != Vector3.INF:
		last_hit_from = from
		if is_player:
			game.on_player_damaged(from)
		elif remote_peer != 0 and game.hosting():
			game.net.send_hurt(self, from)
		if brain:
			brain.alert(from, BotBrain.PROFILES[game.bot_level])
	if hp == 0:
		alive = false
		collision_layer = 0
		collision_mask = 0
		hurtbox.collision_layer = 0
		if body:
			body.die(global_position - from if from != Vector3.INF else -global_basis.z)
		if emitter:
			emitter.hide()
		game.knocked_out(self)
	return true
