extends Node3D

const Workshop := preload("res://scripts/workshop.gd")
const SmokeVolume := preload("res://scripts/smoke_volume.gd")
const SMOKE_TIME := 9.0
const SMOKE_RADIUS := 3.0
const SMOKE_COLOR := Color("#687673")
const GRAVITY := 14.0
const BOUNCE := 0.48
const FUSE := 1.35
const DECOY_FUSE := 1.1
const DECOY_TIME := 6.0
## Farthest flat-ground landing reachable before the fuse (overhand); decoys burst sooner.
const MAX_THROW := 13.5
const DECOY_MAX_THROW := 12.0
const PREVIEW_STEP := 1.0 / 30.0
const OVERHAND_SPEED := 11.0
const OVERHAND_LIFT := 3.6
const UNDERHAND_SPEED := 5.2
const UNDERHAND_LIFT := 1.6
const MIDDLE_SPEED := 8.0
const MIDDLE_LIFT := 2.6
const DECOY_COLORS := [Color("#ff4fd8"), Color("#39e6ff"), Color("#c6ff3d"), Color("#ff9a2e")]

var game
var thrower
var kind: String
var tint: Color
var velocity := Vector3.ZERO
var fuse := 1.35
var remaining := 0.0
var effect_time := 0.0
var visual: Node3D
var effect: Node3D
var burst_in := 0.0
var volume: SmokeVolume


func launch(game_node, actor, index: int, origin: Vector3, direction: Vector3,
		speed: float = OVERHAND_SPEED, lift: float = OVERHAND_LIFT) -> void:
	game = game_node
	thrower = actor
	var item := Workshop.item_at(index)
	kind = item["effect"]
	tint = item["color"]
	fuse = DECOY_FUSE if kind == "decoy" else FUSE
	global_position = origin
	velocity = launch_velocity(direction, speed, lift)
	visual = item["model"].instantiate()
	add_child(visual)


static func launch_velocity(direction: Vector3, speed: float, lift: float) -> Vector3:
	return direction * speed + Vector3.UP * lift


## One integration step shared by the live projectile and the aim preview.
## Returns [position, velocity, resting].
static func integrate(space: PhysicsDirectSpaceState3D, position: Vector3, velocity: Vector3, delta: float) -> Array:
	velocity.y -= GRAVITY * delta
	var destination := position + velocity * delta
	var ray := PhysicsRayQueryParameters3D.create(position, destination, 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return [destination, velocity, false]
	var normal: Vector3 = hit["normal"]
	position = hit["position"] + normal * 0.09
	if normal.y > 0.55 and velocity.length_squared() < 5.0:
		return [position, Vector3.ZERO, true]
	return [position, velocity.bounce(normal) * BOUNCE, false]


## Points along the path the throw will follow until its fuse runs out.
static func predict(space: PhysicsDirectSpaceState3D, origin: Vector3, velocity: Vector3, duration: float) -> PackedVector3Array:
	var points := PackedVector3Array([origin])
	var position := origin
	var time := 0.0
	while time < duration:
		var state := integrate(space, position, velocity, PREVIEW_STEP)
		position = state[0]
		velocity = state[1]
		points.append(position)
		time += PREVIEW_STEP
		if state[2]:
			break
	return points


func step(delta: float) -> bool:
	if effect:
		remaining = maxf(0.0, remaining - delta)
		var progress := 1.0 - remaining / effect_time
		if kind == "decoy":
			visual.rotate_y(delta * 11.0)
			burst_in -= delta
			if burst_in <= 0.0 and remaining > 0.0:
				burst_in = randf_range(0.3, 0.75)
				game.decoy_burst(self)
			return remaining > 0.0
		if volume:
			volume.step(delta)
			return remaining > 0.0
		effect.scale = Vector3.ONE * lerpf(0.14, 1.0, progress)
		return remaining > 0.0

	if not velocity.is_zero_approx():
		var state := integrate(get_world_3d().direct_space_state, global_position, velocity, delta)
		global_position = state[0]
		velocity = state[1]
		visual.rotate_x(delta * 8.5)
		visual.rotate_z(delta * 5.0)

	fuse -= delta
	if fuse <= 0.0:
		detonate()
	return true


func detonate() -> void:
	effect = Node3D.new()
	add_child(effect)
	if kind == "decoy":
		effect_time = DECOY_TIME
		remaining = effect_time
		visual.rotation = Vector3.ZERO
		burst_in = 0.0
		game.apply_utility_burst(self)
		return
	visual.hide()
	if kind == "smoke":
		effect_time = SMOKE_TIME
		volume = SmokeVolume.new()
		add_child(volume)
		volume.fill(global_position + Vector3.UP * 0.3, get_world_3d().direct_space_state, SMOKE_TIME)
	else:
		effect_time = 0.22 if kind == "flash" else 0.34
		effect.scale = Vector3.ONE * 0.14
		add_burst()
	remaining = effect_time
	game.apply_utility_burst(self)


func add_burst() -> void:
	if kind == "flash":
		effect.add_child(sphere(Color("#fff3cf"), 0.60))
		return
	var mesh := TorusMesh.new()
	mesh.inner_radius = 1.7
	mesh.outer_radius = 2.1
	mesh.rings = 18
	mesh.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = flat_material(tint.lightened(0.43))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.add_child(ring)
	effect.add_child(sphere(tint.lightened(0.55), 0.55))


func sphere(color: Color, radius: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = flat_material(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func obscures(from: Vector3, to: Vector3) -> bool:
	if volume == null or remaining <= 0.0:
		return false
	if game.legacy.has("smoke"):
		# Demo 0.8 smoke: one sphere of SMOKE_RADIUS that grows over the first 10 %.
		var center := global_position + Vector3.UP * 0.66
		var size := lerpf(0.60, 1.0, smoothstep(0.0, 0.10, 1.0 - remaining / effect_time))
		var closest := Geometry3D.get_closest_point_to_segment(center, from, to) if from != to else from
		return center.distance_squared_to(closest) < pow(SMOKE_RADIUS * size, 2.0)
	return volume.obscures(from, to)
