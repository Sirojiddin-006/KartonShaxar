extends RefCounted
## "Suv yadrosi": attackers carry a pressurised water core to one of the defenders' two sites.
## Once planted it leaks: nearby cardboard cover soaks and gets easier to pierce, and fold panels
## near the site sag open. Defenders hold E on it: after LID_TIME a cardboard lid snaps on and
## buys LID_BONUS seconds once per plant; holding to SEAL_TIME seals the core.

const ROUND_TIME := 105.0
const CORE_TIME := 40.0
const PLANT_TIME := 3.0
## Sealing by hand; a defender with a seal kit ("Muhr kaliti") needs SEAL_TIME_KIT.
const SEAL_TIME := 8.0
const SEAL_TIME_KIT := 4.0
## Defenders notice a dropped core within this range with a clear line (or when it drops this close).
const SPOT_RANGE := 26.0
const LID_TIME := 1.5
const LID_BONUS := 8.0
const SERIES_TARGET := 7
const HALF := 6
const USE_RANGE := 1.7
const PICKUP_RANGE := 1.3
const SOAK_RADIUS := 10.0
const START_TOKENS := 13
const WIN_INCOME := 9
const LOSS_INCOME := 6
const MAX_TOKENS := 30
const CORE_MODEL := preload("res://assets/weapons/suv_yadrosi.glb")

enum State {CARRIED, DROPPED, PLANTED, SEALED, BURST}

var game
var state := State.CARRIED
var carrier = null
## Who planted (or sealed) this round: the round MVP on the winning side.
var key_actor = null
## Whether the defenders know where the dropped core lies (marker, guard orders).
var spotted := false
var spot_check_in := 0.0
var core_position := Vector3.ZERO
var site: Dictionary = {}
var timer := 0.0
var beep_in := 0.0
var progress := 0.0
var user = null
var lid_used := false
var visual: Node3D
var lid: Node3D
var soaked: Dictionary = {}
var sagged: Array[int] = []
var target_site := 0
## Rounds before sides swap (HALF by default; playtests may shorten it).
var half_round := HALF


func _init(owner_game) -> void:
	game = owner_game


func attackers() -> int:
	return 0 if game.round_number <= half_round else 1


func defenders() -> int:
	return 1 - attackers()


func sites() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for candidate in game.arena.layout.sites:
		if candidate["team"] == defenders():
			result.append(candidate)
	return result


func reset_round() -> void:
	state = State.CARRIED
	site = {}
	timer = 0.0
	progress = 0.0
	user = null
	key_actor = null
	spotted = false
	lid_used = false
	soaked.clear()
	sagged.clear()
	target_site = game.random.randi_range(0, 1)
	if is_instance_valid(visual):
		visual.queue_free()
	visual = CORE_MODEL.instantiate()
	visual.scale = Vector3.ONE * 1.6
	game.add_child(visual)
	lid = null
	carrier = null
	var candidates: Array = []
	for actor in game.actors:
		if actor.team == attackers():
			candidates.append(actor)
	# A random attacker carries the core, the player included (the player used to get it every round).
	if not candidates.is_empty():
		carrier = candidates[game.random.randi_range(0, candidates.size() - 1)]


func site_at(point: Vector3) -> Dictionary:
	for candidate in sites():
		var center: Vector3 = candidate["center"]
		if absf(point.x - center.x) < 6.0 and absf(point.z - center.z) < 6.0:
			return candidate
	return {}


## Called every physics tick while the round runs.
func step(delta: float) -> void:
	match state:
		State.CARRIED:
			if not is_instance_valid(carrier) or not carrier.alive:
				state = State.DROPPED
				core_position = carrier.position if is_instance_valid(carrier) else core_position
				carrier = null
				spotted = false
				spot_check_in = 0.0
				game.log_event("core_drop", {"position": core_position})
			else:
				core_position = carrier.position
		State.DROPPED:
			spot_check_in -= delta
			if not spotted and spot_check_in <= 0.0:
				spot_check_in = 0.5
				spotted = defenders_see_core()
			for actor in game.actors:
				if actor.alive and actor.team == attackers() and actor.position.distance_to(core_position) < PICKUP_RANGE:
					carrier = actor
					state = State.CARRIED
					if actor.is_player:
						game.notify("Suv yadrosi olindi", 1.4)
					break
		State.PLANTED:
			timer = maxf(timer - delta, 0.0)
			beep_in -= delta
			if beep_in <= 0.0:
				# Beeps speed up as the core runs dry, so everyone can hear how much time is left.
				beep_in = lerpf(0.25, 1.2, timer / CORE_TIME)
				game.play_sound("beep", core_position)
				game.emit_noise(core_position, 0.5, "core", attackers())
			leak(delta)
	update_use(delta)
	update_visual()


func update_use(delta: float) -> void:
	if user == null:
		return
	if not is_instance_valid(user) or not user.alive or not can_use(user):
		cancel_use()
		return
	progress += delta
	user.velocity.x = 0
	user.velocity.z = 0
	if state == State.CARRIED and progress >= PLANT_TIME:
		plant()
	elif state == State.PLANTED:
		if not lid_used and progress >= LID_TIME:
			lid_used = true
			timer += LID_BONUS
			add_lid()
			game.play_sound("fold", core_position)
			game.notify("Qopqoq yopildi · +%d s" % int(LID_BONUS), 1.4)
		if progress >= seal_time(user):
			state = State.SEALED
			key_actor = user
			game.log_event("seal", {"actor": user, "lid": lid_used})
			user = null
			progress = 0.0
			game.play_sound("seal", core_position)
			game.end_round()


## Starts or keeps holding the use action. Returns true when the mode consumed it.
func begin_use(actor) -> bool:
	if not can_use(actor):
		return false
	# Someone else is already planting or sealing: do not take over and reset their progress
	# (two defenders next to the core used to swap the seal every frame and never finish).
	if user != actor and is_instance_valid(user) and user.alive and can_use(user):
		return false
	if user != actor:
		user = actor
		progress = 0.0
		game.play_sound("reload", actor.position)
		game.emit_noise(actor.position, 0.6, "core", actor.team)
	return true


func seal_time(actor) -> float:
	return SEAL_TIME_KIT if is_instance_valid(actor) and game.loadout_of(actor).seal_kit else SEAL_TIME


## A living defender within SPOT_RANGE with nothing solid between its eyes and the core.
func defenders_see_core() -> bool:
	var space = game.get_world_3d().direct_space_state
	var target := core_position + Vector3.UP * 0.4
	for actor in game.actors:
		if not actor.alive or actor.team != defenders() or actor.position.distance_to(core_position) > SPOT_RANGE:
			continue
		var eye: Vector3 = actor.position + Vector3.UP * 1.4
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, 1)).is_empty():
			return true
	return false


## Whether `team` should see the dropped core's marker.
func core_known_by(team: int) -> bool:
	return state != State.DROPPED or team == attackers() or spotted


func cancel_use() -> void:
	user = null
	progress = 0.0


func can_use(actor) -> bool:
	if not actor.alive:
		return false
	if state == State.CARRIED:
		return actor == carrier and not site_at(actor.position).is_empty() and (actor.grounded() or actor.position.y < 0.2)
	if state == State.PLANTED:
		return actor.team == defenders() and actor.position.distance_to(core_position) < USE_RANGE
	return false


func plant() -> void:
	site = site_at(carrier.position)
	core_position = carrier.position
	key_actor = carrier
	carrier = null
	state = State.PLANTED
	timer = CORE_TIME
	user = null
	progress = 0.0
	game.play_sound("plant", core_position)
	game.emit_noise(core_position, 1.0, "core", attackers())
	game.notify("Suv yadrosi %s saytda o‘rnatildi" % site["name"], 2.0)
	game.log_event("plant", {"site": site["name"], "position": core_position})


## Soak cardboard near the core so it is easier to pierce; sag nearby fold panels halfway through.
func leak(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = SOAK_RADIUS
	query.shape = sphere
	query.transform.origin = core_position
	query.collision_mask = game.WaterDrop.COVER_LAYER
	for hit in space.intersect_shape(query, 32):
		var body = hit["collider"]
		if not body is CollisionObject3D or not body.has_meta("cover_cost"):
			continue
		var id: int = body.get_instance_id()
		if not soaked.has(id):
			soaked[id] = body.get_meta("cover_cost")
		var floor_cost: float = soaked[id] * 0.3
		body.set_meta("cover_cost", maxf(floor_cost, body.get_meta("cover_cost") - soaked[id] * 0.025 * delta))
	if timer < CORE_TIME * 0.5:
		var panels: Array = game.arena.panels
		for index in range(panels.size()):
			if index in sagged or not panels[index]["raised"]:
				continue
			if Vector3(panels[index]["point"]).distance_to(core_position) < SOAK_RADIUS * 1.4:
				sagged.append(index)
				game.arena.toggle_panel(index, [])
	if game.random.randf() < delta * 6.0:
		var angle: float = game.random.randf() * TAU
		var drip := {"speed": 4.0, "range": 4.0, "drop_size": 0.08, "pressure": 1.0}
		game.water.spawn(null, core_position + Vector3.UP * 0.5,
			Vector3(cos(angle), 0.6, sin(angle)).normalized(), drip, Color("#3fb6ff"), false, true)
	if timer <= 0.0:
		state = State.BURST
		game.log_event("burst", {"site": site.get("name", "")})
		game.play_sound("grenade", core_position)
		game.end_round()


func add_lid() -> void:
	lid = Node3D.new()
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.9, 0.7, 0.7)
	box.mesh = mesh
	box.material_override = game.arena.material(Color("#c79a62"), true)
	box.position.y = 0.35
	lid.add_child(box)
	visual.add_child(lid)


func update_visual() -> void:
	if not is_instance_valid(visual):
		return
	visual.visible = state != State.CARRIED or not (is_instance_valid(carrier) and carrier.is_player)
	if state == State.CARRIED and is_instance_valid(carrier):
		visual.position = carrier.position + Vector3(0, 1.05, 0) + carrier.global_basis.z * 0.32
		visual.rotation.y = carrier.rotation.y
		visual.scale = Vector3.ONE * 0.9
	else:
		visual.position = core_position
		visual.scale = Vector3.ONE * 1.6


## Winner when the round ends, or -1 for a draw (never happens in this mode).
func winner() -> int:
	match state:
		State.SEALED:
			return defenders()
		State.BURST:
			return attackers()
	if game.alive_counts[defenders()] == 0:
		return attackers()
	if game.alive_counts[attackers()] == 0 and state != State.PLANTED:
		return defenders()
	return defenders() if game.round_remaining <= 0.0 else -1


func should_end() -> bool:
	if state == State.PLANTED:
		return game.alive_counts[defenders()] == 0
	return game.alive_counts[0] == 0 or game.alive_counts[1] == 0 or game.round_remaining <= 0.0


func round_result_text(win_team: int) -> String:
	match state:
		State.SEALED:
			return "Yadro muhrlandi"
		State.BURST:
			return "Yadro yorildi"
	if win_team < 0:
		return "Durrang"
	return "Yalpiz g‘olib" if win_team == 0 else "Marjon g‘olib"


## One line explaining why the round ended (round-end screen).
func round_reason(win_team: int) -> String:
	match state:
		State.SEALED:
			return "Himoya yadroni muhrladi"
		State.BURST:
			return "Yadro %s saytda yorildi" % site.get("name", "")
	if win_team == attackers():
		return "Himoyachilar to‘liq yiqitildi"
	if win_team == defenders():
		if game.alive_counts[attackers()] == 0:
			return "Hujumchilar to‘liq yiqitildi"
		return "Vaqt tugadi · yadro o‘rnatilmadi"
	return ""


func status() -> String:
	match state:
		State.CARRIED:
			var side := "YALPIZ" if attackers() == 0 else "MARJON"
			if is_instance_valid(carrier) and carrier.is_player:
				return "YADRO SIZDA · %s HUJUMDA" % side
			# Teammates see who has the core; defenders only know an attacker has it.
			if is_instance_valid(carrier) and carrier.team == game.player.team:
				return "YADRO: %s · %s HUJUMDA" % [carrier.display_name.to_upper(), side]
			return "YADRO HUJUMCHIDA · %s HUJUMDA" % side
		State.DROPPED:
			return "YADRO YERDA"
		State.PLANTED:
			return "YADRO %s · %.0f s%s" % [site["name"], ceilf(timer), "  · QOPQOQ" if lid_used else ""]
	return "YADRO"


func objective_point() -> Vector3:
	if state == State.PLANTED or state == State.DROPPED:
		return core_position + Vector3.UP * 1.8
	var list := sites()
	return Vector3(list[target_site]["center"]) + Vector3.UP * 2.4


## Next-round tokens: the winner and loser get different income on top of what they kept.
static func income(previous: int, won: bool) -> int:
	return mini(MAX_TOKENS, previous + (WIN_INCOME if won else LOSS_INCOME))
