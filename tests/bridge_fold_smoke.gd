extends SceneTree
## Run with Godot --headless --fixed-fps 60 --script res://tests/bridge_fold_smoke.gd.
## A bot sent to fold a bridge from every street next to its ramps must get onto the deck and fold it.
## Map 111866 has bridges whose end cells are reached from side streets: before the ramp foot points
## (street_layout.add_ramp_feet) bots walked into the side of the ramp and stood under the deck.

const SEED := 111866
const LIMIT := 60 * 15

var game
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for index in range(4):
		await physics_frame
	game.autoplay = true
	game.mode = game.Mode.CORE
	game.build_match(SEED)
	var layout = game.arena.layout
	var starts: Array = []
	for bridge_index in range(layout.bridges.size()):
		for side in range(2):
			var end_cell: Vector2i = layout.bridges[bridge_index]["cells"][side]
			for step in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var from_id: int = layout.point_at_cell(end_cell + step)
				if from_id >= 0 and layout.waypoints.are_points_connected(from_id, layout.point_at_cell(end_cell)):
					starts.append([bridge_index, from_id])
	expect(starts.size() >= 8, "Map %d has bridges reached from several streets" % SEED)
	for start in starts:
		await check_fold(start[0], start[1])
	print("Bridge fold smoke test failures: ", failures)
	quit(1 if failures else 0)


func check_fold(bridge_index: int, from_id: int) -> void:
	game.build_match(SEED)
	game.set_running(true)
	var arena = game.arena
	var brain = game.team_brains[0]
	var bot = null
	for actor in game.actors:
		if bot == null and actor.team == 0 and actor.brain != null:
			bot = actor
		elif actor != bot:
			# Everyone else stays alive (a wipe would end the round) but out of the way.
			actor.set_physics_process(false)
			actor.position = Vector3(300 + actor.slot * 3, 50, 300 + actor.team * 3)
	var spot: Vector3 = arena.layout.waypoints.get_point_position(from_id)
	bot.position = Vector3(spot.x, 0.1, spot.z)
	var index: int = arena.panels.size() + bridge_index
	var was_open: bool = brain.is_open(index)
	expect(brain.assign_fold(index, not was_open, bot), "Bridge %d: the bot takes the job" % bridge_index)
	for tick in range(LIMIT):
		await physics_frame
		if brain.fold_job(bot) < 0:
			break
	var finished: bool = brain.fold_job(bot) < 0
	# The bridge swings for a moment before its state flips.
	for tick in range(90):
		await physics_frame
	expect(finished and arena.bridges[bridge_index].open != was_open,
		"Bridge %d from %s: the bot folds it (stopped at %s)" % [bridge_index, spot, bot.position])
	game.set_running(false)
