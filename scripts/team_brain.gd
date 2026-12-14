extends RefCounted
## Team-level tactics: picks a round strategy (utility prior + tiny MLP bias, sampled so it is not
## predictable), hands each bot a role, a lane and timing, plans smokes/flashes, buys loadouts and
## adapts during the round (rotations, regroup, retake).

const TinyMlp := preload("res://scripts/tiny_mlp.gd")
const Perception := preload("res://scripts/perception.gd")
const Workshop := preload("res://scripts/workshop.gd")
const StreetLayout := preload("res://scripts/street_layout.gd")

enum Role {ENTRY, SUPPORT, LURKER, ANCHOR, ROTATOR}
const ROLE_NAMES := ["entry", "support", "lurker", "anchor", "rotator"]
const ATTACK_NAMES := ["Tez kirish", "Bo‘linib kirish", "Sekin nazorat", "Soxta hujum"]
const DEFEND_NAMES := ["2-1-2", "Zichlash", "Oldinga razvedka", "Chuqur himoya"]
const SMOKE := 16
const FLASH := 17
const GRENADE := 15
const DECOY := 18
const SNIPERS := [13, 14]
const RIFLES := [10, 11, 12]
const SMGS := [5, 6, 7, 8, 9]
## Attackers within this range of a dropped core cover the fetcher; defenders send GUARDS bots.
const COVER_RADIUS := 14.0
const GUARDS := 2
## A panel/bridge is worth a detour when toggling it changes a route by at least this many metres.
const FOLD_GAIN := 12.0
const FOLD_GIVE_UP := 25.0
## Fold jobs further than this (route metres) are not handed out: the bot would arrive too late to matter.
const FOLD_MAX_ROUTE := 50.0
## Walking pace used to give a long fold job more time than FOLD_GIVE_UP (seconds = route / pace + margin).
const FOLD_PACE := 4.0
const FOLD_MARGIN := 8.0
const FOLD_KEYS := ["fold", "fold_open", "fold_target", "fold_time", "fold_give_up", "fold_tick", "fold_acts", "fold_length"]
const REGROUP_TIME := 5.0
const REGROUP_RADIUS := 10.0
const Throwable := preload("res://scripts/throwable.gd")

var game
var team := 0
var perception: Perception
var mlp: TinyMlp
var use_mlp := true
var strategy := 0
var attacking := true
var target_site := "A"
var fake_site := "B"
var orders: Dictionary = {}
## Actors driven by an external controller (playtest harness); in-round adaptation leaves them alone.
var controlled: Dictionary = {}
var clock := 0.0
var think_in := 0.0
var executed := false
var fold_check_in := 0.0
var retake_in := 0.0
var entry_cache: Dictionary = {}
var history: Array[Dictionary] = []
var last_features := PackedFloat32Array()
var rng := RandomNumberGenerator.new()


func _init(owner_game, team_index: int, network: TinyMlp) -> void:
	game = owner_game
	team = team_index
	perception = Perception.new(team_index)
	mlp = network
	rng.seed = hash([team_index, Time.get_ticks_usec()])


func strategy_name() -> String:
	return (ATTACK_NAMES if attacking else DEFEND_NAMES)[strategy]


# ---- round start -----------------------------------------------------------------------

func begin_round() -> void:
	perception.reset()
	orders.clear()
	entry_cache.clear()
	clock = 0.0
	think_in = 0.0
	fold_check_in = 0.5
	retake_in = 8.0
	executed = false
	attacking = game.mode != game.Mode.CORE or game.core.attackers() == team
	last_features = features()
	strategy = choose_strategy(last_features)
	var sites := ["A", "B"]
	if game.mode == game.Mode.CORE:
		if attacking:
			target_site = sites[game.core.target_site]
			fake_site = sites[1 - game.core.target_site]
		else:
			target_site = "A" if site_heat("A") >= site_heat("B") else "B"
			fake_site = "B" if target_site == "A" else "A"
	assign_orders()
	for actor in bots():
		if actor.remote_peer == 0:
			buy(actor)


func bots() -> Array:
	var result: Array = []
	for actor in game.actors:
		if actor.team == team and actor.brain != null:
			result.append(actor)
	return result


func features() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	data.resize(TinyMlp.INPUTS)
	var layout = game.arena.layout
	data[0] = 1.0 if game.mode == game.Mode.CORE else 0.0
	data[1] = (1.0 if attacking else 0.0) if game.mode == game.Mode.CORE else 0.5
	data[2] = game.round_number / 13.0
	data[3] = (game.round_wins[team] - game.round_wins[1 - team]) / 7.0
	var tokens := 0.0
	for actor in bots():
		tokens += actor.loadout.tokens if actor.loadout else 13
	data[4] = tokens / maxf(1.0, bots().size()) / 30.0
	var last: Dictionary = history.back() if not history.is_empty() else {}
	data[5] = 0.5 if last.is_empty() else (1.0 if last["won"] else 0.0)
	if not last.is_empty():
		data[6 + int(last["strategy"])] = 1.0
	data[10] = 1.0 if layout.lane_count == 3 else 0.0
	data[11] = site_distance("A") / 200.0
	data[12] = site_distance("B") / 200.0
	data[13] = layout.links.size() / 8.0
	data[14] = site_heat("A") / maxf(1.0, site_heat("A") + site_heat("B"))
	data[15] = 1.0
	return data


func site_heat(site_name: String) -> float:
	var heat := 0.0
	for entry in history:
		heat += float(entry["heat"].get(site_name, 0.0))
	return heat


func site_distance(site_name: String) -> float:
	var site := site_info(site_name)
	if site.is_empty():
		return 100.0
	var layout = game.arena.layout
	var start: int = layout.nearest_point(game.arena.spawn_point(team, 2))
	var path: PackedVector3Array = layout.waypoints.get_point_path(start, layout.nearest_point(site["center"]))
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return length


func choose_strategy(data: PackedFloat32Array) -> int:
	var scores := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	# Hand-written prior: repeat what worked, avoid what just failed, read the opponents.
	var last: Dictionary = history.back() if not history.is_empty() else {}
	if not last.is_empty():
		scores[int(last["strategy"])] += 0.6 if last["won"] else -0.8
	if attacking:
		scores[2] += 0.3
		if game.round_remaining < 60.0:
			scores[0] += 0.4
	else:
		scores[0] += 0.4
		if absf(site_heat("A") - site_heat("B")) > 3.0:
			scores[1] += 0.5
	if use_mlp and mlp != null and mlp.ready():
		var bias := mlp.forward(data)
		for index in range(4):
			scores[index] += bias[index]
	var profile: Dictionary = game.BotBrain.PROFILES[game.bot_level]
	var temperature: float = profile.get("temperature", 0.6)
	var total := 0.0
	var weights := PackedFloat32Array()
	for score in scores:
		var weight := exp(score / temperature)
		weights.append(weight)
		total += weight
	var roll := rng.randf() * total
	for index in range(4):
		roll -= weights[index]
		if roll <= 0.0:
			return index
	return 3


func end_round(won: bool) -> void:
	history.append({"strategy": strategy, "won": won, "attacking": attacking, "features": last_features,
		"heat": perception.site_heat.duplicate()})
	if history.size() > 6:
		history.pop_front()


# ---- orders ---------------------------------------------------------------------------

func site_info(site_name: String) -> Dictionary:
	if game.mode != game.Mode.CORE:
		return {}
	for site in game.arena.layout.sites:
		if site["team"] == game.core.defenders() and site["name"] == site_name:
			return site
	return {}


func site_goals(site_name: String) -> PackedInt64Array:
	var layout = game.arena.layout
	for index in range(layout.sites.size()):
		var site: Dictionary = layout.sites[index]
		if site["team"] == game.core.defenders() and site["name"] == site_name:
			return layout.site_goals[index]
	return layout.goals[team]


## A waypoint on `lane` in the half that belongs to `half_team`, at the given depth from that base.
func lane_anchor(lane: int, half_team: int, depth := 7) -> int:
	var layout = game.arena.layout
	var row := depth if half_team == 0 else StreetLayout.NZ - 1 - depth
	var best := -1
	for offset in [0, 1, -1, 2, -2]:
		for i in range(StreetLayout.NX):
			var cell := Vector2i(i, row + offset)
			if StreetLayout.inside(cell) and layout.is_open(cell) and layout.lane_of[cell.y * StreetLayout.NX + cell.x] == lane:
				best = layout.point_at_cell(cell)
				break
		if best >= 0:
			return best
	return layout.nearest_point(Vector3.ZERO)


func site_lane(site_name: String) -> int:
	var site := site_info(site_name)
	if site.is_empty():
		return 0
	var layout = game.arena.layout
	for cell: Vector2i in site["cells"]:
		var lane: int = layout.lane_of[cell.y * StreetLayout.NX + cell.x]
		if lane >= 0:
			return lane
	return 0


## Open cells next to a site (where attackers come from), nearest to the middle first.
func site_entries(site_name: String) -> Array[Vector3]:
	var site := site_info(site_name)
	var result: Array[Vector3] = []
	if site.is_empty():
		return result
	var layout = game.arena.layout
	var block: Array = site["cells"]
	for cell: Vector2i in block:
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if next in block or not layout.is_open(next):
				continue
			var point := StreetLayout.world(next)
			if point not in result:
				result.append(point)
	result.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.z) < absf(b.z))
	return result


func order(via: Array, goal: int, wait := 0.0, role := Role.SUPPORT, hold := false) -> Dictionary:
	return {"via": PackedInt64Array(via), "goal": goal, "wait_until": wait, "role": role, "hold": hold,
		"via_index": 0, "throws": []}


func assign_orders() -> void:
	var members := bots()
	members.sort_custom(func(a, b) -> bool: return a.slot < b.slot)
	if game.mode != game.Mode.CORE:
		assign_capture(members)
	elif attacking:
		assign_attack(members)
	else:
		assign_defense(members)
	assign_post_taker(members)


## The lurker (or the last bot) first takes the lane post closest to the team's spawn.
func assign_post_taker(members: Array) -> void:
	var layout = game.arena.layout
	if layout.posts.is_empty() or members.is_empty():
		return
	var taker = null
	for actor in members:
		if is_carrier(actor) or controlled.has(actor):
			continue
		if taker == null or orders.get(actor, {}).get("role", -1) == Role.LURKER:
			taker = actor
	if taker == null:
		return
	var start: int = layout.nearest_point(game.arena.spawn_point(team, taker.slot))
	var best := -1
	var best_length := INF
	for index in range(layout.posts.size()):
		var length: float = layout.path_length(start, layout.point_at_cell(layout.posts[index]["cell"]))
		if length < best_length:
			best = index
			best_length = length
	if best >= 0 and orders.has(taker):
		send_to_post(taker, best)


func is_carrier(actor) -> bool:
	return game.mode == game.Mode.CORE and game.core.carrier == actor


func send_to_post(actor, post_index: int) -> void:
	var layout = game.arena.layout
	var current: Dictionary = orders[actor]
	var via := PackedInt64Array([layout.point_at_cell(layout.posts[post_index]["cell"])])
	via.append_array(PackedInt64Array(current["via"]).slice(current["via_index"]))
	current["via"] = via
	current["via_index"] = 0
	current["post"] = post_index


func assign_capture(members: Array) -> void:
	var layout = game.arena.layout
	var lanes: int = layout.lane_count
	var enemy_half := 1 - team
	for index in range(members.size()):
		var actor = members[index]
		var goal: int = layout.goals[team][actor.slot]
		var lane := lanes / 2
		var wait := 0.0
		var role: int = [Role.ENTRY, Role.SUPPORT, Role.ENTRY, Role.SUPPORT, Role.LURKER][index % 5]
		match strategy:
			0:
				lane = lanes / 2
			1:
				lane = 0 if index % 2 == 0 else lanes - 1
			2:
				lane = index % lanes
				wait = 15.0
			3:
				lane = lanes - 1 if index < 2 else lanes / 2
		orders[actor] = order([lane_anchor(lane, team, 8)], goal, wait, role)
		if role == Role.LURKER:
			orders[actor]["via"].append(lane_anchor(lane, enemy_half, 8))
		# Utility for the centre: supports smoke the enemy-facing edge, entries flash and nade it
		# once the enemy is known to be there ("contest").
		var enemy_side := signf(Vector3(layout.spawns[enemy_half][0]).z)
		if role == Role.SUPPORT:
			orders[actor]["throws"].append({"kind": SMOKE, "point": Vector3(0, 0, enemy_side * 6.5)})
			orders[actor]["throws"].append({"kind": FLASH, "point": Vector3(0, 1.4, 0), "when": "contest"})
		elif role == Role.ENTRY:
			orders[actor]["throws"].append({"kind": FLASH, "point": Vector3(0, 1.4, enemy_side * 1.5), "when": "contest"})
			orders[actor]["throws"].append({"kind": GRENADE, "point": Vector3(0, 0, 0), "when": "contest"})


func assign_attack(members: Array) -> void:
	var layout = game.arena.layout
	var defenders: int = game.core.defenders()
	var goals := site_goals(target_site)
	var main_lane := site_lane(target_site)
	var other_lane := clampi(main_lane + (1 if main_lane == 0 else -1), 0, layout.lane_count - 1)
	var fake_lane := site_lane(fake_site)
	var entries := site_entries(target_site)
	for index in range(members.size()):
		var actor = members[index]
		var goal: int = goals[actor.slot]
		var role: int = [Role.ENTRY, Role.SUPPORT, Role.ENTRY, Role.SUPPORT, Role.LURKER][index % 5]
		var via: Array = [lane_anchor(main_lane, defenders, 8)]
		var wait := 0.0
		match strategy:
			0:
				wait = 0.0
			1:
				if index >= 3:
					via = [lane_anchor(other_lane, defenders, 8)]
				wait = 24.0
			2:
				via = [lane_anchor(index % layout.lane_count, defenders, 9)]
				wait = 42.0
			3:
				if index < 2:
					via = [lane_anchor(fake_lane, defenders, 7), lane_anchor(main_lane, defenders, 8)]
					role = Role.LURKER
				wait = 30.0
		var new_order := order(via, goal, wait, role)
		if role == Role.SUPPORT and not entries.is_empty():
			new_order["throws"].append({"kind": SMOKE, "point": entries[0] + (entries[0] - site_info(target_site)["center"]).normalized() * 2.0})
		if role == Role.ENTRY and not entries.is_empty():
			new_order["throws"].append({"kind": FLASH, "point": site_info(target_site)["center"] + Vector3.UP})
		if strategy == 3 and index < 2:
			var fake_entries := site_entries(fake_site)
			if not fake_entries.is_empty():
				new_order["throws"] = [{"kind": SMOKE, "point": fake_entries[0]}, {"kind": DECOY, "point": site_info(fake_site)["center"]}]
		orders[actor] = new_order


func assign_defense(members: Array) -> void:
	var layout = game.arena.layout
	var a_goals := site_goals("A")
	var b_goals := site_goals("B")
	var stacked := target_site
	for index in range(members.size()):
		var actor = members[index]
		var site := "A" if index < 2 else ("B" if index < 4 else "")
		var role := Role.ANCHOR if index in [0, 2] else Role.SUPPORT
		match strategy:
			1:
				site = stacked if index < 4 else fake_site
			2:
				if index == 4:
					var lane: int = index % layout.lane_count
					orders[actor] = order([lane_anchor(lane, 1 - team, 9)], layout.goals[team][actor.slot], 22.0, Role.LURKER, true)
					continue
			3:
				site = "A" if index == 0 else ("B" if index == 1 else "")
		var goal: int = layout.goals[team][actor.slot] if site.is_empty() else (a_goals if site == "A" else b_goals)[actor.slot]
		if site.is_empty():
			role = Role.ROTATOR
		var new_order := order([], goal, 0.0, role, true)
		new_order["site"] = site
		orders[actor] = new_order


# ---- in-round adaptation -------------------------------------------------------------

func update(delta: float) -> void:
	clock += delta
	perception.tick(delta)
	think_in -= delta
	if think_in > 0.0:
		return
	think_in = 0.5
	fold_check_in -= 0.5
	if fold_check_in <= 0.0:
		fold_check_in = 3.0
		plan_folds()
	retake_in -= 0.5
	if retake_in <= 0.0:
		retake_in = 10.0
		retake_posts()
	if game.mode != game.Mode.CORE:
		# Every enemy is down: the round ends in SWEEP_TIME, only centre points count now.
		if game.sweep_team == team:
			sweep_centre()
			return
		# Enemies sit in the centre and nobody of ours is there: stop waiting and go.
		if not executed and game.capture_owner == 1 - team and game.occupants[team] == 0:
			release_all()
			# The enemy is scoring: no time to wait for teammates at the last via point.
			for actor in orders:
				orders[actor]["regroup_until"] = clock
		return
	var core = game.core
	if core.state == core.State.PLANTED:
		post_plant()
		return
	if attacking:
		# Execute early when the defenders show heavy presence elsewhere, or when time runs short.
		if not executed and strategy >= 2:
			var here := perception.enemies_near(site_info(target_site)["center"], 16.0)
			var there := perception.enemies_near(site_info(fake_site)["center"], 16.0)
			if there >= 2 and here == 0 or game.round_remaining < 45.0:
				release_all()
	else:
		update_core_guard()
		for site_name in ["A", "B"]:
			var center: Vector3 = site_info(site_name)["center"]
			if perception.enemies_near(center, 18.0) >= 2:
				perception.site_heat[site_name] = perception.site_heat.get(site_name, 0.0) + 0.5
				rotate_to(site_name)


## Attackers: the living bot nearest to a dropped core goes to pick it up.
func core_fetcher():
	var best = null
	var best_distance := INF
	for mate in bots():
		if not mate.alive or controlled.has(mate):
			continue
		var distance: float = mate.position.distance_to(game.core.core_position)
		if distance < best_distance:
			best = mate
			best_distance = distance
	return best


## Defenders: once the dropped core is spotted, the two nearest bots wait on it in ambush;
## when it is picked up again they go back to their previous goals.
func update_core_guard() -> void:
	var core = game.core
	var guarding: bool = core.state == core.State.DROPPED and core.spotted and not game.legacy.has("guard")
	var guards := 0
	for actor in orders:
		if orders[actor].has("guard"):
			if guarding and actor.alive:
				guards += 1
			else:
				var current: Dictionary = orders[actor]
				current["goal"] = current["guard"]["goal"]
				current["hold"] = current["guard"]["hold"]
				current.erase("guard")
	if not guarding or guards >= GUARDS:
		return
	var candidates: Array = []
	for actor in orders:
		if actor.alive and not controlled.has(actor) and not orders[actor].has("guard") and not orders[actor].has("fold"):
			candidates.append(actor)
	candidates.sort_custom(func(a, b) -> bool:
		return a.position.distance_to(core.core_position) < b.position.distance_to(core.core_position))
	var target: int = game.arena.layout.nearest_point(core.core_position)
	for actor in candidates.slice(0, GUARDS - guards):
		var current: Dictionary = orders[actor]
		current["guard"] = {"goal": current["goal"], "hold": current["hold"]}
		current["goal"] = target
		current["hold"] = true
		current["via_index"] = Array(current["via"]).size()
		current["wait_until"] = 0.0


## Capture sweep: everyone (except externally controlled bots) walks straight to their centre goal.
func sweep_centre() -> void:
	var layout = game.arena.layout
	release_all()
	for actor in orders:
		if controlled.has(actor):
			continue
		var current: Dictionary = orders[actor]
		for key in FOLD_KEYS:
			current.erase(key)
		current["goal"] = layout.goals[team][actor.slot]
		current["hold"] = true
		current["via"] = PackedInt64Array()
		current["via_index"] = 0
		current["regroup_until"] = clock


func release_all() -> void:
	executed = true
	for actor in orders:
		if not controlled.has(actor):
			orders[actor]["wait_until"] = 0.0


func rotate_to(site_name: String) -> void:
	var goals := site_goals(site_name)
	for actor in orders:
		var current: Dictionary = orders[actor]
		if controlled.has(actor) or current.get("site", "") == site_name or current["role"] == Role.ANCHOR or current.has("guard"):
			continue
		if current["role"] in [Role.ROTATOR, Role.SUPPORT, Role.LURKER]:
			current["goal"] = goals[actor.slot]
			current["site"] = site_name
			current["via"] = PackedInt64Array()


func post_plant() -> void:
	var layout = game.arena.layout
	var core = game.core
	var target: int = layout.nearest_point(core.core_position)
	for actor in orders:
		if controlled.has(actor):
			continue
		var current: Dictionary = orders[actor]
		current["via"] = PackedInt64Array()
		current["wait_until"] = 0.0
		if attacking:
			current["goal"] = site_goals(core.site["name"])[actor.slot]
			current["hold"] = true
		else:
			current["goal"] = target
			current["hold"] = false


## The waypoint a bot should walk to right now, following its order's via points and timing.
func goal_for(actor) -> int:
	var current: Dictionary = orders.get(actor, {})
	if current.is_empty():
		return game.bot_goal(actor)
	if current.has("fold"):
		note_fold_progress(actor, current)
		if clock - float(current["fold_time"]) > float(current.get("fold_give_up", FOLD_GIVE_UP)):
			finish_fold(actor, "timeout")
		else:
			return current["fold_target"]
	if game.mode == game.Mode.CORE and attacking and game.core.state == game.core.State.DROPPED:
		if actor == core_fetcher() or actor.position.distance_to(game.core.core_position) < COVER_RADIUS:
			return game.arena.layout.nearest_point(game.core.core_position)
	var via: PackedInt64Array = current["via"]
	var layout = game.arena.layout
	while current["via_index"] < via.size():
		var point: Vector3 = layout.waypoints.get_point_position(via[current["via_index"]])
		if Vector2(point.x - actor.position.x, point.z - actor.position.z).length() > 2.6:
			return via[current["via_index"]]
		if current["via_index"] == via.size() - 1:
			if clock < current["wait_until"]:
				return via[current["via_index"]]
			if should_regroup(actor, current, point):
				return via[current["via_index"]]
		current["via_index"] += 1
	return current["goal"]


## Entry and support bots wait (at most REGROUP_TIME) at their last via point until two teammates
## are close, so they do not walk into a choke one at a time.
func should_regroup(actor, current: Dictionary, point: Vector3) -> bool:
	if controlled.has(actor) or is_carrier(actor) or current["hold"] or not current["role"] in [Role.ENTRY, Role.SUPPORT]:
		return false
	if not current.has("regroup_until"):
		current["regroup_until"] = clock + REGROUP_TIME
	if clock >= current["regroup_until"]:
		return false
	var near := 0
	for mate in bots():
		if mate != actor and mate.alive and mate.position.distance_to(point) < REGROUP_RADIUS:
			near += 1
	return near < 2


## Hold point a holding bot is leashed to, or Vector3.INF when it is free to roam.
func leash_anchor(actor) -> Vector3:
	var current: Dictionary = orders.get(actor, {})
	if current.is_empty() or current.has("fold") or not holding(actor):
		return Vector3.INF
	var layout = game.arena.layout
	var via: PackedInt64Array = current["via"]
	if current["via_index"] < via.size():
		return layout.waypoints.get_point_position(via[current["via_index"]])
	return layout.waypoints.get_point_position(current["goal"])


# ---- panels, bridges and lane posts -----------------------------------------------------------

func on_post_changed() -> void:
	fold_check_in = minf(fold_check_in, 0.5)


func toggle_count() -> int:
	return game.arena.panels.size() + game.arena.bridges.size()


func is_open(index: int) -> bool:
	var arena = game.arena
	if index < arena.panels.size():
		return not arena.panels[index]["raised"]
	return arena.bridges[index - arena.panels.size()].open


## Waypoint this team is heading for, and the one the enemy is heading for (-1 when it does not matter).
func objectives() -> Array[int]:
	var layout = game.arena.layout
	if game.mode != game.Mode.CORE:
		return [layout.goals[team][2], layout.goals[1 - team][2]]
	var site := site_info(target_site)
	var site_id: int = layout.nearest_point(site["center"]) if not site.is_empty() else layout.goals[team][2]
	return [site_id, -1] if attacking else [-1, site_id]


## Opens a panel/bridge that shortens our bots' current routes, or raises one that shortens the
## enemy's. Routes are measured from where everyone is now: the bases reach every lane, so the
## panels only matter once the teams have spread out (rotations, flanks, retakes).
func plan_folds() -> void:
	if toggle_count() == 0:
		return
	for actor in orders:
		if orders[actor].has("fold"):
			return
	var arena = game.arena
	var layout = arena.layout
	var theirs: int = objectives()[1]
	var routes: Array = []
	for actor in bots():
		if actor.alive and orders.has(actor) and not controlled.has(actor):
			routes.append([layout.nearest_point(actor.position), int(orders[actor]["goal"])])
	var enemy_routes: Array = []
	if theirs >= 0:
		var points: Array[Vector3] = perception.known_enemies()
		if points.is_empty():
			for lane in range(layout.lane_count):
				points.append(layout.waypoints.get_point_position(lane_anchor(lane, 1 - team, 7)))
		for point in points:
			enemy_routes.append([layout.nearest_point(point), theirs])
	var best := -1
	var best_gain := FOLD_GAIN
	var best_open := false
	for index in range(toggle_count()):
		if not arena.can_toggle(index, team):
			continue
		if index >= arena.panels.size() and arena.bridges[index - arena.panels.size()].moving:
			continue
		var open := is_open(index)
		# Positive: metres saved for us (summed) minus metres saved for the enemy (best case).
		var gain := route_change(routes, index, not open, true) - route_change(enemy_routes, index, not open, false)
		if gain > best_gain:
			best = index
			best_gain = gain
			best_open = not open
	if best >= 0:
		assign_fold(best, best_open)


## Metres the routes get shorter if panel/bridge `index` is set to `open` (sum, or the largest single change).
func route_change(routes: Array, index: int, open: bool, summed: bool) -> float:
	var layout = game.arena.layout
	var total := 0.0
	for route in routes:
		var now := minf(layout.path_length(route[0], route[1]), 400.0)
		var then := minf(layout.measure_toggled(index, open, route[0], route[1]), 400.0)
		total = total + (now - then) if summed else maxf(total, now - then)
	return total


## Sends the nearest free support/lurker/rotator (or anyone) to set panel/bridge `index` to `want_open`.
func assign_fold(index: int, want_open: bool, chosen = null) -> bool:
	var layout = game.arena.layout
	var arena = game.arena
	var targets: Array[int] = []
	if index < arena.panels.size():
		targets = [layout.gates[index]["approach"], layout.gates[index]["exit"]]
	else:
		var bridge: Dictionary = layout.bridges[index - arena.panels.size()]
		targets = [bridge["top_a"], bridge["top_b"]]
	var best_actor = chosen
	var best_target := -1
	var best_length := INF
	for actor in bots():
		if not actor.alive or not orders.has(actor) or orders[actor].has("fold"):
			continue
		if chosen == null and is_carrier(actor):
			continue
		if chosen != null and actor != chosen:
			continue
		if chosen == null and controlled.has(actor):
			continue
		var preferred: bool = orders[actor]["role"] in [Role.SUPPORT, Role.LURKER, Role.ROTATOR]
		var start: int = layout.nearest_point(actor.position)
		for target in targets:
			var route: float = layout.path_length(start, target)
			if route > FOLD_MAX_ROUTE and chosen == null:
				continue
			var length: float = route * (1.0 if preferred else 1.6)
			if length < best_length:
				best_length = length
				best_target = target
				best_actor = actor
	if best_actor == null or best_target < 0 or best_length == INF:
		return false
	var current: Dictionary = orders[best_actor]
	current["fold"] = index
	current["fold_open"] = want_open
	current["fold_target"] = best_target
	current["fold_time"] = clock
	var route_length: float = layout.path_length(layout.nearest_point(best_actor.position), best_target)
	current["fold_length"] = route_length
	current["fold_give_up"] = maxf(FOLD_GIVE_UP, route_length / FOLD_PACE + FOLD_MARGIN)
	return true


func fold_job(actor) -> int:
	return int(orders.get(actor, {}).get("fold", -1))


## Close enough to work the panel/bridge of the actor's fold job?
func fold_reach(actor, index: int) -> bool:
	var arena = game.arena
	if index < arena.panels.size():
		var point: Vector3 = arena.panels[index]["point"]
		return Vector2(point.x - actor.position.x, point.z - actor.position.z).length() < 3.4
	var bridge = arena.bridges[index - arena.panels.size()]
	var top: Vector3 = bridge.position + Vector3.UP * bridge.HEIGHT
	return Vector2(top.x - actor.position.x, top.z - actor.position.z).length() < 3.6 and absf(actor.position.y - top.y) < 1.4


## Where a fold job is worked from: the panel's middle or the bridge's deck.
func fold_point(index: int) -> Vector3:
	var arena = game.arena
	if index < arena.panels.size():
		return arena.panels[index]["point"]
	var bridge = arena.bridges[index - arena.panels.size()]
	return bridge.position + Vector3.UP * bridge.HEIGHT


## Diagnostics for bot_arena: seconds spent in each bot action and stuck while on a fold job.
func note_fold_progress(actor, current: Dictionary) -> void:
	var step: float = clock - float(current.get("fold_tick", clock))
	current["fold_tick"] = clock
	var acts: Dictionary = current.get("fold_acts", {})
	var name: String = actor.brain.ACTION_NAMES[actor.brain.action] if actor.brain else "?"
	if actor.stalled_for > 0.5:
		name = "stuck"
	acts[name] = float(acts.get(name, 0.0)) + step
	current["fold_acts"] = acts


## Why a fold job failed, for bot_arena's report.
func fold_detail(actor, current: Dictionary) -> Dictionary:
	var layout = game.arena.layout
	var index: int = current["fold"]
	var point := fold_point(index)
	var target: int = current["fold_target"]
	var target_spot: Vector3 = layout.waypoints.get_point_position(target)
	return {"bridge": index >= game.arena.panels.size(), "alive": actor.alive,
		"distance": Vector2(point.x - actor.position.x, point.z - actor.position.z).length(),
		"height": actor.position.y - point.y,
		"target_gap": Vector2(point.x - target_spot.x, point.z - target_spot.z).length(),
		"left": layout.path_length(layout.nearest_point(actor.position), target),
		"length": float(current.get("fold_length", -1.0)), "acts": current.get("fold_acts", {})}


## Called by the actor when it reaches its fold job.
func work_fold(actor) -> void:
	var index := fold_job(actor)
	if index < 0:
		return
	if is_open(index) == bool(orders[actor]["fold_open"]):
		finish_fold(actor, "done")
		return
	var result: String = game.actor_fold(actor, index)
	finish_fold(actor, result)


func finish_fold(actor, result: String) -> void:
	var current: Dictionary = orders.get(actor, {})
	if not current.has("fold"):
		return
	if result in ["timeout", game.Arena.PANEL_BUSY, game.Arena.PANEL_LOCKED]:
		game.log_event("fold_fail", {"actor": actor, "index": current["fold"], "reason": result,
			"detail": fold_detail(actor, current)})
	for key in FOLD_KEYS:
		current.erase(key)


## Every few seconds: if the enemy holds a post, send the post-taker (or a rotator) to take it back.
func retake_posts() -> void:
	var layout = game.arena.layout
	var arena = game.arena
	for index in range(arena.posts.size()):
		if arena.posts[index]["owner"] != 1 - team:
			continue
		for actor in bots():
			if not actor.alive or controlled.has(actor) or is_carrier(actor) or not orders.has(actor) or orders[actor].has("fold"):
				continue
			if orders[actor].get("post", -1) == index or orders[actor]["role"] in [Role.LURKER, Role.ROTATOR]:
				send_to_post(actor, index)
				return


func holding(actor) -> bool:
	var current: Dictionary = orders.get(actor, {})
	if current.is_empty() or current.has("fold"):
		return false
	var via: PackedInt64Array = current["via"]
	if current["via_index"] >= via.size() - 1 and clock < current["wait_until"] and not via.is_empty():
		return true
	return current["hold"] and current["via_index"] >= via.size()


func next_throw(actor) -> Dictionary:
	var current: Dictionary = orders.get(actor, {})
	if current.is_empty() or current["throws"].is_empty():
		return {}
	# Throw on the way in: once released from the hold point, or immediately for a rush.
	if clock < current["wait_until"] - 1.5:
		return {}
	for plan in current["throws"]:
		if plan.get("when", "") == "contest" and not centre_contested():
			continue
		var reach: float = Throwable.DECOY_MAX_THROW if plan["kind"] == DECOY else Throwable.MAX_THROW
		if actor.loadout.utilities.has(plan["kind"]) and Vector3(plan["point"]).distance_to(actor.position) <= reach:
			return plan
	return {}


## Capture: enemies hold the centre or are known to be in it.
func centre_contested() -> bool:
	return game.capture_owner == 1 - team or game.occupants[1 - team] > 0 or perception.enemies_near(Vector3.ZERO, 9.0) > 0


## Where a holding bot should pre-aim: a site entry for defenders, the objective otherwise.
func watch_point(actor) -> Vector3:
	var current: Dictionary = orders.get(actor, {})
	if current.is_empty():
		return Vector3.INF
	if game.mode == game.Mode.CORE and not attacking:
		var site: String = current.get("site", "")
		if not site.is_empty():
			if not entry_cache.has(site):
				entry_cache[site] = site_entries(site)
			var entries: Array = entry_cache[site]
			if not entries.is_empty():
				return Vector3(entries[actor.slot % entries.size()]) + Vector3.UP * 1.3
	return game.arena.layout.waypoints.get_point_position(current["goal"]) + Vector3.UP * 1.3


func role_of(actor) -> int:
	return orders.get(actor, {}).get("role", Role.SUPPORT)


# ---- economy -------------------------------------------------------------------------

func buy(actor) -> void:
	var loadout: Workshop = actor.loadout
	var role := role_of(actor)
	# Core defence: every defender takes a seal kit first when it still leaves money for a gun.
	var defending_core: bool = game.mode == game.Mode.CORE and not attacking
	if defending_core and loadout.tokens >= Workshop.SEAL_KIT_COST + 6:
		loadout.buy_seal_kit()
	var tokens := loadout.tokens
	var primary := -1
	var has_sniper := false
	for mate in bots():
		if mate != actor and mate.loadout and mate.loadout.slots[Workshop.Slot.PRIMARY] in SNIPERS:
			has_sniper = true
	if role in [Role.ANCHOR, Role.LURKER] and not has_sniper and tokens >= 9 and rng.randf() < 0.55:
		primary = 13 if tokens < 11 else 14
	elif role == Role.ENTRY and tokens >= 4:
		primary = [5, 6, 8][rng.randi_range(0, 2)] if tokens < 7 else [6, 7, 9][rng.randi_range(0, 2)]
	elif tokens >= 6:
		primary = RIFLES[rng.randi_range(0, RIFLES.size() - 1)]
	elif tokens >= 4:
		primary = SMGS[rng.randi_range(0, SMGS.size() - 1)]
	# A survivor keeps its gun: no new one, the tokens go to armour and utilities.
	if loadout.slots[Workshop.Slot.PRIMARY] >= 0:
		pass
	elif primary >= 0:
		loadout.select_item(primary)
	elif tokens >= 3 and loadout.slots[Workshop.Slot.PISTOL] == 0:
		loadout.select_item([2, 3][rng.randi_range(0, 1)])
	# Armour once the gun is paid: the vest (or a worn-out one) first, a helmet when it still leaves a utility.
	# A worn piece is repaired for the missing share of its price.
	if loadout.vest < Workshop.VEST_POINTS / 2 and loadout.tokens >= loadout.armor_cost(true):
		loadout.buy_vest()
	if loadout.helmet < Workshop.HELMET_POINTS / 2 and loadout.tokens >= loadout.armor_cost(false) + 2:
		loadout.buy_helmet()
	# Otherwise any defender buys one with what is left after the gun.
	if defending_core and not loadout.seal_kit and loadout.tokens >= Workshop.SEAL_KIT_COST:
		loadout.buy_seal_kit()
	var wanted: Array[int] = []
	match role:
		Role.SUPPORT:
			wanted = [SMOKE, FLASH]
		Role.ENTRY:
			wanted = [FLASH, GRENADE]
		Role.LURKER:
			wanted = [DECOY, SMOKE]
		_:
			wanted = [GRENADE]
	for item in wanted:
		loadout.select_item(item)
	loadout.equip_slot(Workshop.Slot.PRIMARY if loadout.slots[Workshop.Slot.PRIMARY] >= 0 else Workshop.Slot.PISTOL)
