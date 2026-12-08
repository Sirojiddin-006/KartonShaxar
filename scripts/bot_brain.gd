extends RefCounted
## Per-bot utility AI. Every think tick it scores a handful of actions from what the bot sees,
## hears and has been told by its team, keeps the current action unless another is clearly
## better (hysteresis), and exposes where to move, where to look and whether to crouch or fire.
## Aim is human-like: a flick error on acquisition that shrinks while tracking, not per-shot noise.

const ActionNet := preload("res://scripts/action_net.gd")

const NAMES := ["Oson", "O‘rta", "Qiyin", "Ekstremal"]
const PROFILES := [
	{"sense": 0.46, "reaction": 0.43, "spread": 0.145, "fire_delay": 0.92, "speed": 4.05,
		"vision": 15.0, "cosine": 0.12, "memory": 0.15, "cover_health": 0, "damage": 13, "head": 34,
		"turn": 4.5, "track": 1.4, "head_bias": 0.05, "damage_scale": 0.55, "temperature": 1.2,
		"caution": 0.3, "utility": 0.25, "counter_strafe": false, "flick": 1.9},
	{"sense": 0.35, "reaction": 0.28, "spread": 0.092, "fire_delay": 0.72, "speed": 4.55,
		"vision": 18.5, "cosine": -0.04, "memory": 0.42, "cover_health": 0, "damage": 15, "head": 42,
		"turn": 6.5, "track": 2.4, "head_bias": 0.15, "damage_scale": 0.65, "temperature": 0.8,
		"caution": 0.5, "utility": 0.55, "counter_strafe": false, "flick": 1.5},
	{"sense": 0.29, "reaction": 0.19, "spread": 0.067, "fire_delay": 0.61, "speed": 4.9,
		"vision": 22.0, "cosine": -0.18, "memory": 0.85, "cover_health": 44, "damage": 17, "head": 53,
		"turn": 9.0, "track": 3.6, "head_bias": 0.3, "damage_scale": 0.75, "temperature": 0.55,
		"caution": 0.75, "utility": 0.85, "counter_strafe": true, "flick": 1.15},
	{"sense": 0.24, "reaction": 0.12, "spread": 0.047, "fire_delay": 0.52, "speed": 5.15,
		"vision": 25.0, "cosine": -0.28, "memory": 1.25, "cover_health": 66, "damage": 19, "head": 65,
		"turn": 12.0, "track": 5.0, "head_bias": 0.45, "damage_scale": 0.85, "temperature": 0.4,
		"caution": 0.9, "utility": 1.0, "counter_strafe": true, "flick": 0.85},
]

enum Action {FOLLOW, ENGAGE, RETREAT, RELOAD, TRADE, INVESTIGATE, THROW, SEEK}
## Holding bots do not chase (seek/trade/investigate) further than this from their hold point.
const HOLD_LEASH := 10.0
const ACTION_NAMES := ["follow", "engage", "retreat", "reload", "trade", "investigate", "throw", "seek"]

var target
var scan_in := 0.0
var reaction_in := 0.0
var memory_in := 0.0
var last_seen := Vector3.ZERO
var cover_goal := Vector3.ZERO
var has_cover := false
var action := Action.FOLLOW
var action_time := 0.0
var aim_error := Vector3.ZERO
var look_point := Vector3.INF
var move_point := Vector3.INF
var throw_plan: Dictionary = {}
var strafe := 0.0
var strafe_in := 0.0
var burst := 0
var aim_head := false
var alert_from := Vector3.INF


func reset(slot: int, team: int) -> void:
	target = null
	scan_in = (slot * 2 + team) * 0.026
	reaction_in = 0.0
	memory_in = 0.0
	has_cover = false
	action = Action.FOLLOW
	action_time = 0.0
	aim_error = Vector3.ZERO
	look_point = Vector3.INF
	move_point = Vector3.INF
	throw_plan = {}
	burst = 0
	alert_from = Vector3.INF


## Damage from somewhere: turn towards it even without seeing the shooter.
func alert(from: Vector3, profile: Dictionary) -> void:
	alert_from = from
	last_seen = from
	memory_in = maxf(memory_in, profile["memory"] + 0.8)
	scan_in = minf(scan_in, 0.05)


func update(actor, profile: Dictionary, delta: float) -> void:
	scan_in -= delta
	action_time += delta
	reaction_in = maxf(reaction_in - delta, 0.0)
	memory_in = maxf(memory_in - delta, 0.0)
	if target != null and is_instance_valid(target):
		# Tracking: the flick error shrinks while the bot keeps its eyes on the same enemy.
		aim_error = aim_error * exp(-profile["track"] * delta)
		aim_error += Vector3(target.velocity.x, 0, target.velocity.z) * delta * 0.05
	strafe_in -= delta
	if scan_in > 0:
		return
	scan_in = profile["sense"]
	var game = actor.game
	var team_brain = game.team_brains[actor.team]
	var perception = team_brain.perception
	var seen = game.visible_enemy(actor, profile["vision"], profile["cosine"])
	if seen != target:
		reaction_in = profile["reaction"] * game.random.randf_range(0.8, 1.3)
		if seen != null:
			var distance: float = actor.position.distance_to(seen.position)
			var flick: Vector3 = Vector3(game.random.randf_range(-1, 1), game.random.randf_range(-0.6, 0.6),
				game.random.randf_range(-1, 1)).normalized()
			aim_error = flick * distance * profile["spread"] * profile["flick"]
			aim_head = game.random.randf() < profile["head_bias"] + armor_head_bias(game.loadout_of(seen))
	target = seen
	if target != null:
		last_seen = target.position
		memory_in = profile["memory"]
		alert_from = Vector3.INF
		perception.report(target, site_near(game, target.position))
	decide(actor, profile, team_brain, perception)


func site_near(game, point: Vector3) -> String:
	if game.mode != game.Mode.CORE:
		return ""
	for site in game.core.sites():
		if Vector3(site["center"]).distance_to(point) < 16.0:
			return site["name"]
	return ""


func decide(actor, profile: Dictionary, team_brain, perception) -> void:
	var game = actor.game
	var scores := PackedFloat32Array()
	scores.resize(Action.size())
	# Which actions the situation allows at all; the network (if any) only chooses among these.
	var allowed := PackedByteArray()
	allowed.resize(Action.size())
	var hp_ratio: float = actor.hp / float(actor.MAX_HP)
	var ammo_ratio: float = actor.ammo_ratio()
	var visible: bool = target != null
	var noise: Dictionary = {}
	var death: Dictionary = {}
	var holding: bool = team_brain.holding(actor)
	var throw_ready := false
	var seek_blocked := false
	var must_plant := false
	if visible:
		scores[Action.ENGAGE] = 1.2
		allowed[Action.ENGAGE] = 1
		allowed[Action.RETREAT] = 1
		if actor.hp <= profile["cover_health"]:
			scores[Action.RETREAT] = 1.0 + profile["caution"] * (1.0 - hp_ratio)
		if ammo_ratio == 0.0:
			scores[Action.RETREAT] = maxf(scores[Action.RETREAT], 1.5)
	else:
		scores[Action.FOLLOW] = 0.6
		allowed[Action.FOLLOW] = 1
		if ammo_ratio < 1.0:
			allowed[Action.RELOAD] = 1
		if ammo_ratio < 0.3:
			scores[Action.RELOAD] = 0.95 if ammo_ratio > 0.0 else 1.6
		if memory_in > 0.0:
			scores[Action.SEEK] = 0.75 + profile["caution"] * 0.1
			allowed[Action.SEEK] = 1
		var anchor: Vector3 = team_brain.leash_anchor(actor)
		if anchor != Vector3.INF and last_seen.distance_to(anchor) > HOLD_LEASH:
			scores[Action.SEEK] = 0.0
			allowed[Action.SEEK] = 0
			seek_blocked = true
		death = perception.recent_death_near(actor.position, 20.0)
		if not death.is_empty() and (anchor == Vector3.INF or Vector3(death["position"]).distance_to(anchor) <= HOLD_LEASH):
			scores[Action.TRADE] = 0.85
			allowed[Action.TRADE] = 1
		noise = perception.noise_for(actor.position)
		if not noise.is_empty():
			scores[Action.INVESTIGATE] = (0.35 if holding else 0.55) + 0.3 * float(noise["loudness"])
			allowed[Action.INVESTIGATE] = 1
			if noise["kind"] == "step" and holding:
				scores[Action.INVESTIGATE] -= 0.2
		var plan: Dictionary = team_brain.next_throw(actor)
		if not plan.is_empty() and game.random.randf() < profile["utility"]:
			scores[Action.THROW] = 0.9
			allowed[Action.THROW] = 1
			throw_ready = true
			throw_plan = plan
		if game.mode == game.Mode.CORE and game.core.can_use(actor):
			scores[Action.FOLLOW] = 2.0
			must_plant = true
	var best := Action.FOLLOW
	for index in range(scores.size()):
		var score: float = scores[index] + (0.15 if index == action else 0.0)
		if score > scores[best] + (0.15 if best == action else 0.0):
			best = index
	var net = game.action_nets[actor.team]
	if net != null and not net.ready():
		net = null
	if net != null or game.action_record != null:
		var inputs := ActionNet.features(actor, self, profile, team_brain, perception, visible, noise, death,
			holding, throw_ready, seek_blocked)
		if game.action_record != null:
			game.action_record.store_line(JSON.stringify({"x": Array(inputs), "y": best, "mask": Array(allowed)}))
		# Planting/sealing on the spot stays a hard rule.
		if net != null and not must_plant:
			var outputs: PackedFloat32Array = net.forward(inputs)
			var chosen := -1
			for index in range(outputs.size()):
				if allowed[index] and (chosen < 0 or outputs[index] > outputs[chosen]):
					chosen = index
			if chosen >= 0:
				best = chosen
	if best != action:
		action = best
		action_time = 0.0
		has_cover = false
	plan_action(actor, profile, team_brain, perception)


func plan_action(actor, profile: Dictionary, team_brain, perception) -> void:
	var game = actor.game
	move_point = Vector3.INF
	look_point = Vector3.INF
	match action:
		Action.ENGAGE:
			look_point = target.position
			# Strong bots stop to shoot and shuffle between bursts; weak bots keep walking.
			if profile["counter_strafe"]:
				move_point = actor.position
				if strafe_in <= 0.0:
					strafe = [-1.0, 0.0, 1.0][game.random.randi_range(0, 2)]
					strafe_in = game.random.randf_range(0.35, 0.8)
		Action.RETREAT:
			if not has_cover:
				find_cover(actor)
			move_point = cover_goal if has_cover else actor.position - (last_seen - actor.position).normalized() * 3.0
			look_point = last_seen
		Action.RELOAD:
			actor.begin_bot_reload()
			if not has_cover and memory_in > 0.0:
				find_cover(actor)
			move_point = cover_goal if has_cover else actor.position
			look_point = last_seen if memory_in > 0.0 else Vector3.INF
		Action.SEEK:
			move_point = last_seen
			look_point = last_seen if alert_from == Vector3.INF else alert_from
		Action.TRADE:
			var death: Dictionary = perception.recent_death_near(actor.position, 20.0)
			if not death.is_empty():
				move_point = death["position"]
				look_point = death["killer"]
		Action.INVESTIGATE:
			var noise: Dictionary = perception.noise_for(actor.position)
			if not noise.is_empty():
				look_point = noise["position"]
				if not team_brain.holding(actor) or team_brain.role_of(actor) == team_brain.Role.ROTATOR:
					move_point = noise["position"]
		Action.THROW:
			look_point = throw_plan.get("point", Vector3.INF)
			if not throw_plan.is_empty() and game.bot_throw(actor, throw_plan["kind"], throw_plan["point"]):
				throw_plan = {}
				action = Action.FOLLOW
		Action.FOLLOW:
			var known: Array[Vector3] = perception.known_enemies()
			var nearest := INF
			for point in known:
				var distance: float = point.distance_to(actor.position)
				if distance < 26.0 and distance < nearest:
					nearest = distance
					look_point = point
			if look_point == Vector3.INF and team_brain.holding(actor):
				look_point = team_brain.watch_point(actor)
	# A bot on its way to fold a panel/bridge only turns to look at noises, deaths and lost targets.
	if action in [Action.SEEK, Action.TRADE, Action.INVESTIGATE] and team_brain.fold_job(actor) >= 0:
		move_point = Vector3.INF
	if move_point != Vector3.INF:
		var anchor: Vector3 = team_brain.leash_anchor(actor)
		if anchor != Vector3.INF and move_point.distance_to(anchor) > HOLD_LEASH:
			move_point = anchor + (move_point - anchor).normalized() * HOLD_LEASH


func find_cover(actor) -> void:
	var origin: Vector3 = actor.position
	var away := (origin - last_seen).slide(Vector3.UP).normalized()
	var across := away.cross(Vector3.UP)
	var arena = actor.game.arena
	for direction in [across, -across, away, (across + away).normalized(), (away - across).normalized()]:
		var candidate: Vector3 = origin + direction * 2.7
		if not arena.clear_segment(origin, candidate):
			continue
		var from := candidate + Vector3.UP * 1.25
		var to := last_seen + Vector3.UP * 1.3
		var query := PhysicsRayQueryParameters3D.create(from, to, 1)
		if not actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			cover_goal = candidate
			has_cover = true
			return


## Bots go for the head more often on a target with a vest but no helmet, less on a helmet over
## a bare body.
static func armor_head_bias(worn) -> float:
	if worn == null:
		return 0.0
	if worn.vest > 0 and worn.helmet <= 0:
		return 0.15
	if worn.helmet > 0 and worn.vest <= 0:
		return -0.1
	return 0.0
