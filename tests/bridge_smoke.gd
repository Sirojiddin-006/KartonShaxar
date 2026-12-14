extends SceneTree
## Run with Godot --headless --fixed-fps 60 --script res://tests/bridge_smoke.gd.

var game
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func ticks(count: int) -> void:
	for index in range(count):
		await physics_frame


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await ticks(4)
	var checked := 0
	for seed_value in [27018, 27019, 27020, 31337, 4242, 90001]:
		game.build_match(seed_value)
		await ticks(4)
		if game.arena.bridges.is_empty():
			continue
		checked += 1
		check_route_up()
		await check_crossing()
	expect(checked >= 2, "At least two test seeds contain a bridge")
	print("Bridge smoke test failures: ", failures)
	quit(1 if failures else 0)


## From the street under a bridge the way to its deck goes up a ramp, not straight under the deck.
func check_route_up() -> void:
	var arena = game.arena
	var bridge = arena.bridges[0]
	var top_a: int = arena.layout.bridges[0]["top_a"]
	var deck: Vector3 = arena.layout.waypoints.get_point_position(top_a)
	var below := Vector3(deck.x, 0, deck.z)
	var route: PackedVector3Array = arena.route_to_waypoint(below, top_a)
	expect(route.size() >= 2 and route[0].y < 0.5, "From under the deck the route climbs a ramp first (got %s)" % [route])


func check_crossing() -> void:
	var arena = game.arena
	var bridge = arena.bridges[0]
	var bridge_index: int = arena.panels.size()
	for actor in game.actors:
		if not actor.is_player:
			actor.alive = false
			actor.position = Vector3(200, 0, 200)
	var top_a: int = arena.layout.bridges[0]["top_a"]
	var top_b: int = arena.layout.bridges[0]["top_b"]
	expect(not arena.layout.waypoints.are_points_connected(top_a, top_b), "A raised bridge is not in the route graph.")
	arena.toggle_panel(bridge_index, game.actors)
	await ticks(45)
	expect(bridge.open and not bridge.deck.disabled, "Lowering should deploy the bridge floor.")
	expect(arena.layout.waypoints.are_points_connected(top_a, top_b), "An open bridge joins the route graph.")

	var start: Vector3 = bridge.ramp_foot(-1.0)
	var finish: Vector3 = bridge.ramp_foot(1.0)
	game.player.position = start + Vector3.UP * 0.04
	game.player.look_at_from_position(game.player.position, Vector3(finish.x, game.player.position.y, finish.z))
	game.player.rotation.x = 0
	game.player.rotation.z = 0
	game.set_running(true)
	Input.action_press("move_up")
	await ticks(130)
	Input.action_release("move_up")
	var progress: float = bridge.to_local(game.player.global_position).z
	expect(progress > 3.5, "The player should reach the opposite ramp (got %.2f)." % progress)
	game.set_running(false)

	game.player.position = bridge.top(-1.0) + Vector3.UP * 0.05
	arena.toggle_panel(bridge_index, game.actors)
	await ticks(10)
	game.player.position = bridge.position + Vector3.UP * (bridge.HEIGHT + 0.05)
	await ticks(75)
	expect(bridge.open and not bridge.deck.disabled,
		"The bridge must retain its floor if somebody steps on it during lifting.")
	game.player.position = start + Vector3.UP * 0.04
	await ticks(4)
