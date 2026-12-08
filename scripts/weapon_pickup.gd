extends Node3D
## A weapon lying in the world (dropped with G or on death). It keeps its own magazine state and is
## picked up with E by the player or walked over by bots. Cleared at the start of each round.

const WeaponModel := preload("res://scripts/weapon_model.gd")
const GRAVITY := 14.0
const REST_HEIGHT := 0.07
const SEAL_KIT_INDEX := -2

var index := -1
var ammo: Dictionary = {}
var velocity := Vector3.ZERO
var resting := false
var spin := 0.0


func setup(weapon_index: int, ammo_state: Dictionary, from: Vector3, throw_velocity: Vector3) -> void:
	index = weapon_index
	ammo = ammo_state.duplicate()
	position = from
	velocity = throw_velocity
	spin = randf_range(-6.0, 6.0)
	if index == SEAL_KIT_INDEX:
		build_kit_model()
		return
	var model := WeaponModel.new()
	add_child(model)
	model.build(index)
	model.scale = Vector3.ONE * 1.25


## Small cardboard case with a blue band for a dropped seal kit.
func build_kit_model() -> void:
	for part in [[Vector3(0.34, 0.12, 0.24), Color("#c9a26b"), Vector3.ZERO], [Vector3(0.36, 0.05, 0.08), Color("#5fb8ff"), Vector3(0, 0.03, 0)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = part[1]
		mesh.material_override = material
		mesh.position = part[2]
		add_child(mesh)


func _physics_process(delta: float) -> void:
	if resting:
		return
	velocity.y -= GRAVITY * delta
	var next := position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(position, next + Vector3.DOWN * REST_HEIGHT, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		position = next
		rotation.y += spin * delta
		return
	if hit["normal"].y > 0.55:
		position = hit["position"] + Vector3.UP * REST_HEIGHT
		rotation = Vector3(0, rotation.y, PI / 2)
		resting = true
	else:
		# Bounce off walls and keep falling.
		position = hit["position"] + hit["normal"] * 0.05
		velocity = velocity.bounce(hit["normal"]) * 0.35


func title() -> String:
	if index == SEAL_KIT_INDEX:
		return "Muhr kaliti"
	return str(preload("res://scripts/workshop.gd").STOCK[index]["title"])
