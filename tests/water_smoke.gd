extends SceneTree
## Godot --headless --path . --script res://tests/water_smoke.gd

const Workshop := preload("res://scripts/workshop.gd")
const PISTOL := 0
const SNIPER := 14
const RIFLE := 11
const Throwable := preload("res://scripts/throwable.gd")
const DECOY := 18

var game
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
	await physics_frame
	park_everyone()
	await check_pierce_actors()
	await check_cover()
	await check_building_wall()
	await check_paint()
	await check_throws()
	await check_smoke_volume()
	await check_props_and_spread()
	print("Water smoke test failures: ", failures)
	quit(1 if failures else 0)


func park_everyone() -> void:
	for index in range(game.actors.size()):
		var actor = game.actors[index]
		actor.position = Vector3(60 + index * 3, 0.04, 60)
		actor.shield_in = 0.0


func reset_targets() -> void:
	for actor in game.actors:
		actor.hp = actor.MAX_HP
		actor.alive = true
		actor.collision_layer = 2
		actor.hurtbox.collision_layer = actor.HURT_LAYER
		actor.shield_in = 0.0


func shoot(origin: Vector3, direction: Vector3, index: int) -> void:
	game.fire_drop(game.player, origin, direction, Workshop.STOCK[index])
	game.water.flush()


func place(actor, point: Vector3) -> void:
	actor.position = point
	actor.velocity = Vector3.ZERO


func check_pierce_actors() -> void:
	reset_targets()
	var first = game.actors[5]
	var second = game.actors[6]
	place(first, Vector3(0, 0.04, 0))
	place(second, Vector3(0, 0.04, 2.0))
	await physics_frame
	await physics_frame
	shoot(Vector3(0, 1.0, -1.4), Vector3.BACK, SNIPER)
	expect(first.hp < first.MAX_HP and second.hp < second.MAX_HP, "A sniper drop pierces two lined-up enemies")
	expect(second.hp > first.hp or not first.alive, "The second enemy takes less damage after piercing")
	reset_targets()
	place(first, Vector3(0, 0.04, 0))
	place(second, Vector3(0, 0.04, 2.0))
	await physics_frame
	await physics_frame
	shoot(Vector3(0, 1.0, -1.4), Vector3.BACK, 6)
	expect(first.hp < first.MAX_HP and second.hp == second.MAX_HP, "Low-pressure SMG drops stop in the first enemy")
	park_everyone()


func check_cover() -> void:
	reset_targets()
	var panel: Dictionary = game.arena.panels[0]
	var point: Vector3 = panel["point"]
	var normal: Vector3 = panel["normal"]
	var target = game.actors[5]
	place(target, point + normal * 1.5 + Vector3(0, 0.04, 0))
	await physics_frame
	await physics_frame
	shoot(point - normal * 1.5 + Vector3(0, 1.0, 0), normal, PISTOL)
	expect(target.hp == target.MAX_HP, "A starter pistol drop stops in a raised cardboard panel")
	shoot(point - normal * 1.5 + Vector3(0, 1.0, 0), normal, SNIPER)
	expect(target.hp < target.MAX_HP, "A sniper drop pierces a raised cardboard panel")
	park_everyone()


func check_building_wall() -> void:
	reset_targets()
	var target = game.actors[5]
	var wall: float = game.arena.wall_z()
	place(target, Vector3(0, 0.04, wall + 1.2))
	await physics_frame
	await physics_frame
	shoot(Vector3(0, 1.0, wall - 1.5), Vector3.BACK, SNIPER)
	expect(target.hp == target.MAX_HP, "Building walls are never pierced")
	park_everyone()


func check_paint() -> void:
	reset_targets()
	var target = game.actors[5]
	place(target, Vector3(0, 0.04, 0))
	await physics_frame
	await physics_frame
	var paint := {"damage": 0, "head": 0, "speed": 40.0, "pressure": 10.0, "range": 20.0}
	game.water.spawn(game.player, Vector3(0, 1.0, -1.4), Vector3.BACK, paint, Color("#e24ad8"), true)
	game.water.flush()
	expect(target.hp == target.MAX_HP and target.paint_marks.size() == 1, "Paint drops mark enemies without damage")
	park_everyone()


func check_throws() -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	# High above the map so neither path bounces off a building.
	var origin := Vector3(0, 40.0, 0)
	var forward := Vector3.BACK
	var over := Throwable.predict(space, origin, Throwable.launch_velocity(forward, Throwable.OVERHAND_SPEED,
		Throwable.OVERHAND_LIFT), 0.9)
	var under := Throwable.predict(space, origin - Vector3.UP * 0.55, Throwable.launch_velocity(forward,
		Throwable.UNDERHAND_SPEED, Throwable.UNDERHAND_LIFT), 0.9)
	expect(over[over.size() - 1].z > under[under.size() - 1].z + 2.0, "Overhand throws land farther than underhand lobs")

	reset_targets()
	var target = game.actors[5]
	place(target, Vector3(1.5, 0.04, 0))
	await physics_frame
	await physics_frame
	var decoy := Throwable.new()
	game.add_child(decoy)
	game.throwables.append(decoy)
	decoy.launch(game, game.player, DECOY, Vector3(0, 0.3, 0), Vector3.DOWN, 0.1, 0.0)
	decoy.detonate()
	for tick in range(240):
		decoy.step(1.0 / 30.0)
		game.water.step(1.0 / 30.0)
	expect(game.water.stains_near(Vector3.ZERO, 12.0) > 0, "The decoy leaves coloured stains around it")
	expect(target.hp == target.MAX_HP, "Decoy paint never damages")
	expect(not decoy.step(0.1), "The decoy stops after its active time")
	park_everyone()


func detonate(index: int, at: Vector3):
	var thrown = Throwable.new()
	game.add_child(thrown)
	game.throwables.append(thrown)
	thrown.launch(game, game.player, index, at, Vector3.DOWN, 0.0, 0.0)
	thrown.velocity = Vector3.ZERO
	thrown.global_position = at
	thrown.detonate()
	return thrown


## Volumetric smoke: blocks sight, a drop through it opens a hole for about a second,
## a grenade blows it away for a moment and it never leaks through building walls.
func check_smoke_volume() -> void:
	park_everyone()
	var smoke = detonate(16, Vector3(0, 0.1, 0))
	smoke.step(1.3)
	var a := Vector3(0, 1.1, -5)
	var b := Vector3(0, 1.1, 5)
	expect(game.smoke_between(a, b), "Grown smoke blocks a sight line through its middle")
	shoot(Vector3(0, 1.1, -6), Vector3.BACK, RIFLE)
	expect(not game.smoke_between(a, b), "A drop through the smoke leaves an open tunnel")
	smoke.step(0.6)
	expect(not game.smoke_between(a, b), "The tunnel stays open for a moment")
	smoke.step(0.8)
	expect(game.smoke_between(a, b), "The tunnel refills after about a second")
	var near_a := Vector3(0, 1.1, -1.5)
	var near_b := Vector3(0, 1.1, 1.5)
	expect(game.smoke_between(near_a, near_b), "The smoke core is dense")
	detonate(15, Vector3(0, 0.1, 0.5))
	expect(not game.smoke_between(near_a, near_b), "A grenade blast clears the smoke around it")
	smoke.step(game.GRENADE_SMOKE_TIME + 0.5)
	expect(game.smoke_between(near_a, near_b), "Cleared smoke rolls back in")
	expect(not smoke.step(20.0) and not game.smoke_between(a, b), "Expired smoke no longer blocks vision")
	var wall: float = game.arena.wall_z()
	var against = detonate(16, Vector3(0, 0.1, wall - 1.2))
	against.step(1.3)
	var leaked := 0
	for center in against.volume.centers:
		if center.z > wall + 0.6:
			leaked += 1
	expect(against.volume.centers.size() > 40 and leaked == 0, "Smoke spreads but never passes a building wall")
	for thrown in game.throwables:
		thrown.queue_free()
	game.throwables.clear()


## Loose boxes: mirrored, knocked by drops and grenades, back in place next round.
## Moving and jumping widen the spread.
func check_props_and_spread() -> void:
	var props: Array = game.arena.props
	expect(props.size() >= 6 and props.size() % 2 == 0, "Each map has mirrored pairs of loose boxes")
	var body: RigidBody3D = props[0]["body"]
	var start := body.global_position
	for index in range(30):
		await physics_frame
	var settled := body.global_position
	var muzzle := settled + Vector3(0, 0.05, -2.0)
	game.fire_drop(game.player, muzzle, (settled - muzzle).normalized(), Workshop.STOCK[SNIPER])
	game.water.flush()
	for index in range(20):
		await physics_frame
	expect(body.global_position.distance_to(settled) > 0.05, "A drop knocks a loose box")
	game.arena.push_props(body.global_position + Vector3(0.5, 0, 0), 5.5, 9.0)
	for index in range(10):
		await physics_frame
	expect(body.global_position.distance_to(settled) > 0.4, "A grenade blast throws a loose box")
	game.arena.reset_round()
	await physics_frame
	expect(body.global_position.distance_to(start) < 0.05, "Loose boxes return to their spots each round")
	var actor = game.player
	actor.velocity = Vector3.ZERO
	place(actor, Vector3(0, 0.04, 0))
	game.set_running(true)
	for index in range(4):
		await physics_frame
	game.set_running(false)
	var still: float = actor.movement_spread()
	actor.velocity = Vector3(5.5, 0, 0)
	var running: float = actor.movement_spread()
	expect(is_equal_approx(still, 1.0) and running > 3.0, "Running spreads shots about three times wider than standing")
	actor.velocity = Vector3.ZERO
	park_everyone()
