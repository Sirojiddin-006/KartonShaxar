extends SceneTree
## Godot --headless --path . --script res://tests/core_mode_smoke.gd

const CoreMode := preload("res://scripts/core_mode.gd")

var game
var core
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.mode = game.Mode.CORE
	game.build_match(27019)
	game.set_physics_process(false)
	core = game.core
	await physics_frame
	check_setup()
	await check_plant_and_seal()
	await check_burst_and_soak()
	check_seal_kit()
	check_wipe_rules()
	check_series()
	await check_bots_fetch_dropped_core()
	print("Core mode smoke test failures: ", failures)
	quit(1 if failures else 0)


func step(seconds: float) -> void:
	var dt := 1.0 / 30.0
	for index in range(int(seconds / dt)):
		core.step(dt)


func defender_site() -> Dictionary:
	return core.sites()[0]


func check_setup() -> void:
	expect(core.attackers() == 0 and core.defenders() == 1, "Team 0 attacks first")
	expect(core.carrier != null and core.carrier.team == core.attackers(), "An attacker carries the core")
	var carriers := {}
	for attempt in range(40):
		core.reset_round()
		carriers[core.carrier] = true
	expect(carriers.size() >= 3 and carriers.has(game.player), "The core goes to a random attacker, the player included")
	# The checks below plant with the player.
	core.carrier = game.player
	expect(core.sites().size() == 2, "Defenders own two sites")
	expect(game.round_remaining == CoreMode.ROUND_TIME, "Core rounds are longer")
	expect(game.defending_team() == 1, "HUD shows the defenders' sites")


func check_plant_and_seal() -> void:
	var site := defender_site()
	game.player.position = Vector3(site["center"]) + Vector3(0, 0.04, 0)
	expect(not core.can_use(game.actors[6]), "Only the carrier can plant")
	expect(core.begin_use(game.player), "The carrier can start planting on a site")
	step(CoreMode.PLANT_TIME * 0.5)
	expect(core.state == CoreMode.State.CARRIED, "Planting takes time")
	step(CoreMode.PLANT_TIME * 0.6)
	expect(core.state == CoreMode.State.PLANTED and core.site["name"] == site["name"], "The core is planted")
	var defender = game.actors[7]
	defender.position = core.core_position + Vector3(0.6, 0, 0)
	var before: float = core.timer
	expect(core.begin_use(defender), "A defender next to the core can work on it")
	step(CoreMode.LID_TIME + 0.1)
	expect(core.lid_used and core.timer > before + CoreMode.LID_BONUS - CoreMode.LID_TIME - 0.5,
		"The lid buys extra time once")
	core.cancel_use()
	core.begin_use(defender)
	# A second defender next to the core must not take over (and reset) the seal every frame.
	var helper = game.actors[8]
	helper.position = core.core_position + Vector3(-0.6, 0, 0)
	expect(not core.begin_use(helper), "A second defender cannot take over a seal in progress")
	for index in range(int((CoreMode.SEAL_TIME + 0.2) * 30.0)):
		core.begin_use(defender)
		core.begin_use(helper)
		core.step(1.0 / 30.0)
		if core.state != CoreMode.State.PLANTED:
			break
	expect(core.state == CoreMode.State.SEALED and game.finished, "Holding long enough seals the core")
	expect(game.round_wins == [0, 1] and game.round_result == "Yadro muhrlandi", "Sealing wins for defenders")
	var tokens: int = game.workshop.tokens
	game.next_round()
	expect(game.workshop.tokens == CoreMode.income(tokens, false), "Losers keep tokens plus loss income")
	await physics_frame


func check_burst_and_soak() -> void:
	game.set_running(false)
	var site := defender_site()
	game.player.position = Vector3(site["center"]) + Vector3(0, 0.04, 0)
	core.carrier = game.player
	core.state = CoreMode.State.CARRIED
	core.begin_use(game.player)
	step(CoreMode.PLANT_TIME + 0.1)
	var crates := 0
	var softened := 0
	for child in game.arena.get_children():
		if child is StaticBody3D and child.has_meta("cover_cost") and child.position.distance_to(core.core_position) < CoreMode.SOAK_RADIUS - 2.0:
			crates += 1
			var start: float = child.get_meta("cover_cost")
			step(1.0)
			if child.get_meta("cover_cost") < start:
				softened += 1
			break
	expect(crates == 0 or softened == 1, "Leaking water softens nearby cardboard cover")
	step(CoreMode.CORE_TIME + 1.0)
	expect(core.state == CoreMode.State.BURST and game.round_wins[0] == 1, "An unsealed core bursts for the attackers")


func plant_at(site: Dictionary) -> void:
	game.finished = false
	core.state = CoreMode.State.PLANTED
	core.site = site
	core.core_position = Vector3(site["center"])
	core.timer = CoreMode.CORE_TIME
	core.lid_used = true
	core.user = null
	core.progress = 0.0


func check_seal_kit() -> void:
	var site := defender_site()
	var defender = game.actors[7]
	plant_at(site)
	defender.position = core.core_position + Vector3(0.6, 0, 0)
	game.loadout_of(defender).seal_kit = true
	expect(core.begin_use(defender), "A defender can start sealing")
	step(CoreMode.SEAL_TIME_KIT + 0.1)
	expect(core.state == CoreMode.State.SEALED, "A seal kit seals in SEAL_TIME_KIT")
	plant_at(site)
	game.loadout_of(defender).seal_kit = false
	core.begin_use(defender)
	step(CoreMode.SEAL_TIME_KIT + 0.1)
	expect(core.state == CoreMode.State.PLANTED, "Sealing by hand is slower than with a kit")
	step(CoreMode.SEAL_TIME - CoreMode.SEAL_TIME_KIT)
	expect(core.state == CoreMode.State.SEALED, "Sealing by hand still finishes in SEAL_TIME")
	expect(not game.buy_seal_kit(game.player).is_empty() and not game.workshop.seal_kit, "Attackers cannot buy a seal kit")
	var loadout = game.loadout_of(defender)
	loadout.tokens = 5
	game.buy_seal_kit(defender)
	expect(loadout.seal_kit and loadout.tokens == 5 - game.Workshop.SEAL_KIT_COST, "Defenders buy a seal kit for tokens")
	var before: int = game.pickups.size()
	defender.shield_in = 0.0
	defender.take_hit(500)
	expect(game.pickups.size() > before and game.pickups.back().index == game.Workshop.SEAL_KIT_INDEX,
		"A dead defender drops the seal kit")
	var mate = game.actors[8]
	game.loadout_of(mate).seal_kit = false
	mate.position = game.pickups.back().position
	expect(game.take_pickup(mate, game.pickups.back()) and game.loadout_of(mate).seal_kit, "A teammate can pick the kit up")


## CS-style: a wipe wins before the plant; after the plant only the core (seal/burst) or a defender
## wipe decides.
func check_wipe_rules() -> void:
	game.round_wins = [0, 0]
	game.finished = false
	core.state = CoreMode.State.CARRIED
	game.alive_counts = [0, 5]
	expect(core.should_end() and core.winner() == core.defenders(), "Wiping the attackers before a plant wins for the defenders")
	game.alive_counts = [5, 0]
	expect(core.should_end() and core.winner() == core.attackers(), "Wiping the defenders wins for the attackers")
	core.state = CoreMode.State.PLANTED
	game.alive_counts = [0, 3]
	expect(not core.should_end(), "With the core planted, wiping the attackers does not end the round")
	game.round_remaining = 0.0
	expect(not core.should_end(), "A planted core keeps the round alive past the clock")
	game.alive_counts = [5, 5]
	game.round_remaining = game.round_time()
	core.state = CoreMode.State.BURST
	game.finished = true


func check_series() -> void:
	game.round_wins = [0, 0]
	game.round_number = CoreMode.HALF
	game.next_round()
	expect(core.attackers() == 1 and core.carrier != game.player, "Sides swap after the half")
	expect(game.workshop.tokens == game.Workshop.STARTING_TOKENS, "The second half starts with fresh tokens")
	for index in range(CoreMode.SERIES_TARGET):
		game.finished = false
		core.state = CoreMode.State.SEALED
		game.end_round()
		if not game.match_finished:
			game.next_round()
	expect(game.match_finished and game.round_wins[0] == CoreMode.SERIES_TARGET, "Seven wins end the series")


## The carrier falls in base: the core lies ~2 m off the waypoint graph. A bot that reached the nearest
## waypoint must still be steered onto the core (it used to stop there, out of pickup reach).
func check_bots_fetch_dropped_core() -> void:
	game.build_match(63107)
	game.set_running(true)
	core = game.core
	var player = game.player
	player.shield_in = 0.0
	player.last_attacker = game.actors[7]
	core.carrier = player
	player.take_hit(500, game.actors[7].position)
	core.step(0.1)
	expect(core.state == core.State.DROPPED, "Test setup: the carrier's core drops")
	var layout = game.arena.layout
	var spot: Vector3 = core.core_position
	var waypoint: Vector3 = layout.waypoints.get_point_position(layout.nearest_point(spot))
	expect(Vector2(waypoint.x - spot.x, waypoint.z - spot.z).length() > CoreMode.PICKUP_RANGE,
		"Test setup: the dropped core lies off the nearest waypoint")
	var brain = game.team_brains[core.attackers()]
	var fetcher = brain.core_fetcher()
	fetcher.position = waypoint
	var goal: Vector3 = fetcher.core_pickup_goal(waypoint, brain)
	expect(Vector2(goal.x - spot.x, goal.z - spot.z).length() < CoreMode.PICKUP_RANGE,
		"A bot on the core's nearest waypoint walks onto the dropped core")
	var defender = game.actors[5] if game.actors[5].team == core.defenders() else game.actors[0]
	defender.position = waypoint
	expect(defender.core_pickup_goal(waypoint, game.team_brains[defender.team]) == waypoint,
		"Defenders do not walk onto a dropped core")
	# Planted off the waypoint graph: the nearest waypoint is out of seal reach, so defenders
	# near it must walk onto the core (they used to stand there until it burst).
	core.state = core.State.PLANTED
	goal = defender.core_pickup_goal(waypoint, game.team_brains[defender.team])
	expect(Vector2(goal.x - spot.x, goal.z - spot.z).length() < CoreMode.USE_RANGE,
		"A defender on the planted core's nearest waypoint walks into seal reach")
	expect(fetcher.core_pickup_goal(waypoint, brain) == waypoint, "Attackers do not walk onto a planted core")
	game.set_running(false)
