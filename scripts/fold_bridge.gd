extends Node3D

const PANEL_MODEL := preload("res://assets/fold_panel.glb")
const HEIGHT := 2.12
const HALF_SPAN := 1.86
const RAMP_TOP := 2.16
const RAMP_FOOT := 5.20
const WIDTH := 2.7
const LAYER_COLOR := Color("#3c716a")
const STRIPE := Color("#84dcc1")

var arena
var pivot: Node3D
var collider: StaticBody3D
var blocked: CollisionShape3D
var deck: CollisionShape3D
var open := false
var moving := false
var animation: Tween
var index := 0


func build(backing_arena, center: Vector3, angle: float, bridge_index: int) -> void:
	arena = backing_arena
	index = bridge_index
	position = center
	rotation.y = angle
	for side in [-1, 1]:
		build_ramp(side)
	solid(Vector3(0, 0.86, 0), Vector3(3.85, 1.72, 0.60), arena.EDGE)
	arena.mesh_box(self, Vector3(0, 1.56, 0), Vector3(3.92, 0.18, 0.67), LAYER_COLOR, true)
	pivot = Node3D.new()
	pivot.position = Vector3(0, HEIGHT - 0.095, HALF_SPAN)
	add_child(pivot)
	var panel := PANEL_MODEL.instantiate() as Node3D
	panel.scale = Vector3(WIDTH / 3.48, HALF_SPAN * 2 / 2.45, 1)
	pivot.add_child(panel)
	collider = StaticBody3D.new()
	arena.make_cover(collider, 45.0)
	add_child(collider)
	blocked = box_shape(collider, Vector3(0, HEIGHT - 0.095 + HALF_SPAN, HALF_SPAN),
		Vector3(WIDTH, HALF_SPAN * 2, 0.19))
	deck = box_shape(collider, Vector3(0, HEIGHT - 0.095, 0), Vector3(WIDTH, 0.19, HALF_SPAN * 2))
	deck.disabled = true
	var sign := arena.sign_at(center + Vector3(0, HEIGHT + 2.05, 0), "BUKLAMA KO‘PRIK", STRIPE, 0.0) as Label3D
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = 0.0036


func build_ramp(side: int) -> void:
	var low := Vector3(0, 0.025, side * RAMP_FOOT)
	var high := Vector3(0, HEIGHT, side * RAMP_TOP)
	var angle := atan2(high.y - low.y, low.z - high.z) if side > 0 else -atan2(high.y - low.y, high.z - low.z)
	var normal := Vector3.UP.rotated(Vector3.RIGHT, angle)
	var center := (low + high) * 0.5 - normal * 0.13
	var structure := Node3D.new()
	structure.position = center
	structure.rotation.x = angle
	add_child(structure)
	arena.mesh_box(structure, Vector3.ZERO, Vector3(WIDTH, 0.26, low.distance_to(high)), arena.PAPER, true)
	for edge in [-1, 1]:
		arena.mesh_box(structure, Vector3(edge * (WIDTH * 0.5 - 0.12), 0.143, 0),
			Vector3(0.11, 0.03, low.distance_to(high) - 0.15), STRIPE, false)
		arena.mesh_box(structure, Vector3(edge * (WIDTH * 0.5 - 0.10), -0.04, 0),
			Vector3(0.19, 0.30, low.distance_to(high)), LAYER_COLOR, true)
	var landing := (RAMP_TOP + HALF_SPAN) * 0.5
	arena.mesh_box(self, Vector3(0, HEIGHT - 0.12, side * landing),
		Vector3(WIDTH, 0.24, RAMP_TOP - HALF_SPAN + 0.03), LAYER_COLOR, true)
	var tip := Vector3(0, HEIGHT, side * (HALF_SPAN - 0.015))
	build_ramp_surface(low, high, tip)
	for mark in [-1, 0, 1]:
		arena.mesh_box(self, Vector3(mark * 0.65, HEIGHT + 0.012, side * landing),
			Vector3(0.31, 0.022, 0.07), STRIPE, false)


func build_ramp_surface(low: Vector3, high: Vector3, tip: Vector3) -> void:
	var side := Vector3.RIGHT * WIDTH * 0.5
	var faces := PackedVector3Array([
		low - side, low + side, high + side,
		low - side, high + side, high - side,
		high - side, high + side, tip + side,
		high - side, tip + side, tip - side,
	])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func solid(center: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = center
	add_child(body)
	box_shape(body, Vector3.ZERO, dimensions)
	arena.mesh_box(body, Vector3.ZERO, dimensions, color, true)


func box_shape(body: StaticBody3D, center: Vector3, dimensions: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	collision.position = center
	body.add_child(collision)
	return collision


func occupied(actors: Array) -> bool:
	for actor in actors:
		if not actor.alive:
			continue
		var offset: Vector3 = to_local(actor.global_position)
		if absf(offset.x) < WIDTH * 0.5 + 0.35 and absf(offset.z) < HALF_SPAN + 0.42 and offset.y > HEIGHT - 0.75:
			return true
	return false


func toggle(actors: Array) -> String:
	if moving or occupied(actors):
		return arena.PANEL_BUSY
	var lowering := not open
	moving = true
	# Remove the route before lifting. Leave the floor intact until it is safe to remove.
	if not lowering:
		open = false
		arena.layout.set_bridge_open(index, false)
	animate(lowering, actors)
	return "Ko‘prik tushirilmoqda" if lowering else "Ko‘prik ko‘tarilmoqda"


func animate(lowering: bool, actors: Array) -> void:
	animation = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	animation.tween_property(pivot, "rotation:x", -PI / 2 if lowering else 0.0, 0.38)
	animation.tween_callback(finish_toggle.bind(lowering, actors))


func finish_toggle(lowering: bool, actors: Array) -> void:
	if not lowering and occupied(actors):
		animate(true, actors)
		return
	blocked.disabled = lowering
	deck.disabled = not lowering
	moving = false
	if lowering:
		open = true
		arena.layout.set_bridge_open(index, true)


func reset_round() -> void:
	if is_instance_valid(animation):
		animation.kill()
	pivot.rotation.x = 0.0
	blocked.disabled = false
	deck.disabled = true
	open = false
	moving = false
	arena.layout.set_bridge_open(index, false)


## Ground point at the foot of a ramp; side -1/+1 along the bridge's local Z.
func ramp_foot(side: float) -> Vector3:
	return to_global(Vector3(0, 0, side * (RAMP_FOOT + 0.04)))


func top(side: float) -> Vector3:
	return to_global(Vector3(0, HEIGHT, side * (RAMP_TOP - 0.08)))
