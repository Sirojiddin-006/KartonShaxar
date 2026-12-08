extends Node3D
## Visual cardboard body of a bot: a small rig (hips, torso, head with box flaps, arms, thighs,
## shins) built from boxes. The boxes of every bone go into ONE skinned mesh (one draw call per bot
## instead of one per bone): the bone pivots stay plain Node3Ds that the animation moves, and
## `sync_skeleton` copies their transforms into the Skeleton3D after each animation step. It animates walking, crouching, aiming
## with both hands on the gun, firing kick, reloading, flinching on hits and folding up when the
## actor is knocked out. Hit zones live on the actor (hurtbox) and never depend on this rig.
##
## Proportions follow the actor's hit zones: legs 0.04-0.66 m, torso 0.67-1.30 m, head 1.30-1.68 m.

const Arena := preload("res://scripts/arena.gd")
const HIP_HEIGHT := 0.66
const THIGH := 0.33
const SHIN := 0.33
const SHOULDER := Vector3(0.39, 0.56, 0.0)
const ARM_LENGTH := 0.42
const FALL_TIME := 0.55
const FLATTEN_DELAY := 3.0
## Scale of an armour bone that is not worn (a zero scale cannot be decomposed into a bone pose).
const HIDDEN := Vector3(0.001, 0.001, 0.001)

var hips: Node3D
var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var gun_mount: Node3D
var flaps: Array[Node3D] = []
var phase := 0.0
var kick := 0.0
var flinch := Vector3.ZERO
var crouch_blend := 0.0
var dead_for := -1.0
var fall_side := 1.0
var reload_time := 0.0
var material: Material
## Pivots in skeleton bone order (parents first) and the boxes each one carries.
var pivots: Array[Node3D] = []
var pivot_boxes: Array = []
var skeleton: Skeleton3D
## Worn armour pieces: bones shrunk to HIDDEN while the piece is not worn (same skinned mesh).
var vest_pivot: Node3D
var helmet_pivot: Node3D
var helmet_color := Color.WHITE
var wears_vest := false
var wears_helmet := false


func build(arena, color: Color, team: int) -> void:
	material = arena.body_material()
	var dark := color.darkened(0.24)
	hips = bone(self, Vector3(0, HIP_HEIGHT, 0))
	add_box(hips, [[Vector3(0, -0.02, 0), Vector3(0.5, 0.12, 0.3), Arena.EDGE.darkened(0.1)]])
	torso = bone(hips, Vector3(0, 0.02, 0))
	add_box(torso, [
		[Vector3(0, 0.32, 0), Vector3(0.6, 0.62, 0.36), dark],
		# Packing-tape cross band and a gold buckle on the chest.
		[Vector3(0, 0.36, -0.183), Vector3(0.1, 0.6, 0.012), Color("#b48448")],
		[Vector3(0, 0.12, -0.186), Vector3(0.2, 0.075, 0.02), Arena.GOLD],
		[Vector3(0, 0.62, 0), Vector3(0.62, 0.05, 0.38), color],
		# Water tank backpack.
		[Vector3(0, 0.36, 0.25), Vector3(0.36, 0.44, 0.16), Color("#7fc3d6").lerp(color, 0.35)],
		[Vector3(0, 0.36, 0.335), Vector3(0.38, 0.06, 0.02), Color("#b48448")],
		[Vector3(0.13, 0.62, 0.25), Vector3(0.05, 0.1, 0.05), Color("#5e6a70")],
	])
	arena.decal_quad(torso, Arena.Print.DROP_TEAL if team == 0 else Arena.Print.DROP_CORAL,
		Vector3(0.17, 0.46, -0.187), Vector2(0.14, 0.14), PI)
	# "Karton jilet": thick corrugated plates front and back held by two tape straps.
	var plate := Color("#c9a774")
	vest_pivot = bone(torso, Vector3.ZERO)
	add_box(vest_pivot, [
		[Vector3(0, 0.22, -0.2), Vector3(0.54, 0.3, 0.05), plate],
		[Vector3(0, 0.12, -0.226), Vector3(0.5, 0.025, 0.006), plate.darkened(0.25)],
		[Vector3(0, 0.25, -0.226), Vector3(0.5, 0.025, 0.006), plate.darkened(0.25)],
		[Vector3(-0.315, 0.3, 0.0), Vector3(0.04, 0.38, 0.32), plate.darkened(0.08)],
		[Vector3(0.315, 0.3, 0.0), Vector3(0.04, 0.38, 0.32), plate.darkened(0.08)],
		[Vector3(-0.2, 0.58, 0), Vector3(0.09, 0.05, 0.42), Color("#b48448")],
		[Vector3(0.2, 0.58, 0), Vector3(0.09, 0.05, 0.42), Color("#b48448")],
	])
	head = bone(torso, Vector3(0, 0.64, 0))
	add_box(head, [
		[Vector3(0, 0.19, 0.0), Vector3(0.44, 0.36, 0.4), color],
		[Vector3(0, 0.025, 0.0), Vector3(0.46, 0.05, 0.42), color.darkened(0.12)],
	])
	arena.decal_quad(head, Arena.Print.FACE, Vector3(0, 0.2, -0.203), Vector2(0.34, 0.34), PI)
	# Open box flaps on top of the head.
	for side in [-1.0, 1.0]:
		var flap := bone(head, Vector3(side * 0.22, 0.37, 0))
		add_box(flap, [[Vector3(side * 0.1, 0, 0), Vector3(0.2, 0.014, 0.38), color.lightened(0.1)]])
		flap.rotation.z = side * 0.55
		flaps.append(flap)
	# "Karton dubulg‘a": a taped box cap with a short brim over the face.
	helmet_color = Color("#9c8a62").lerp(color, 0.25)
	helmet_pivot = bone(head, Vector3(0, 0.37, 0))
	add_box(helmet_pivot, [
		[Vector3(0, 0.02, 0), Vector3(0.5, 0.13, 0.46), helmet_color],
		[Vector3(0, 0.1, 0), Vector3(0.42, 0.05, 0.38), helmet_color.lightened(0.08)],
		[Vector3(0, -0.035, -0.25), Vector3(0.46, 0.025, 0.08), helmet_color.darkened(0.2)],
		[Vector3(0, 0.02, 0), Vector3(0.08, 0.135, 0.47), Color("#b48448")],
	])
	for side in [-1.0, 1.0]:
		var arm := bone(torso, SHOULDER * Vector3(side, 1, 1))
		add_box(arm, [
			[Vector3(0, -ARM_LENGTH * 0.5, 0), Vector3(0.15, ARM_LENGTH, 0.19), color],
			[Vector3(0, -ARM_LENGTH + 0.03, 0), Vector3(0.13, 0.08, 0.15), Color("#d8b98c")],
		])
		arms.append(arm)
		var thigh := bone(hips, Vector3(side * 0.15, 0, 0))
		add_box(thigh, [[Vector3(0, -THIGH * 0.5, 0), Vector3(0.22, THIGH + 0.02, 0.23), Arena.EDGE]])
		thighs.append(thigh)
		var shin := bone(thigh, Vector3(0, -THIGH, 0))
		add_box(shin, [
			[Vector3(0, -SHIN * 0.5 + 0.02, 0), Vector3(0.2, SHIN - 0.02, 0.21), Arena.EDGE.lightened(0.08)],
			[Vector3(0, -SHIN + 0.04, -0.04), Vector3(0.22, 0.08, 0.3), Arena.INK.lightened(0.15)],
		])
		shins.append(shin)
	gun_mount = bone(torso, Vector3(0.16, 0.42, -0.3))
	build_skin()
	# Armour is bound at full size and shrunk away until worn.
	vest_pivot.scale = HIDDEN
	helmet_pivot.scale = HIDDEN
	sync_skeleton()


func bone(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


## Boxes carried by a bone pivot: each entry is [centre, size, colour] (colour goes to vertex colour).
func add_box(parent: Node3D, boxes: Array) -> void:
	pivots.append(parent)
	pivot_boxes.append(boxes)


## One skinned mesh for every bone: each vertex is bound with full weight to its pivot's bone.
func build_skin() -> void:
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	var skin := Skin.new()
	var tool := SurfaceTool.new()
	tool.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(pivots.size()):
		var pivot := pivots[index]
		skeleton.add_bone(pivot.name)
		var parent_index := pivots.find(pivot.get_parent())
		var rest := pivot.transform
		if parent_index >= 0:
			skeleton.set_bone_parent(index, parent_index)
		else:
			# Pivots without a skinned parent (hips, or a bone under a box-less node): fold the chain in.
			rest = rest_to_body(pivot.get_parent()) * rest
		skeleton.set_bone_rest(index, rest)
		skeleton.set_bone_pose(index, rest)
		var rest_global := rest_to_body(pivot)
		skin.add_bind(index, rest_global.affine_inverse())
		tool.set_bones(PackedInt32Array([index, 0, 0, 0]))
		tool.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		append_boxes(tool, pivot_boxes[index], rest_global)
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.skin = skin
	skeleton.add_child(instance)
	instance.skeleton = NodePath("..")
	pivot_boxes.clear()


## Transform of `node` relative to this body, from the pivots' current (rest) transforms.
func rest_to_body(node: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != null and node != self:
		result = (node as Node3D).transform * result
		node = node.get_parent()
	return result


## Copies the animated pivot transforms into the skeleton (call after every pose change).
func sync_skeleton() -> void:
	for index in range(pivots.size()):
		var pivot := pivots[index]
		var pose := pivot.transform
		if skeleton.get_bone_parent(index) < 0:
			pose = rest_to_body(pivot.get_parent()) * pose
		skeleton.set_bone_pose(index, pose)


func append_boxes(tool: SurfaceTool, boxes: Array, to_body: Transform3D) -> void:
	for box in boxes:
		var center: Vector3 = box[0]
		var half: Vector3 = box[1] * 0.5
		var color: Color = box[2]
		tool.set_color(color)
		for axis in range(3):
			for sign_value in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis] = sign_value
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				v[(axis + 2) % 3] = 1.0
				var corners: Array[Vector3] = []
				for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					corners.append(center + (normal + u * corner.x + v * corner.y) * half)
				var order := [0, 1, 2, 0, 2, 3] if sign_value > 0.0 else [0, 2, 1, 0, 3, 2]
				for index in order:
					tool.set_normal(to_body.basis * normal)
					tool.add_vertex(to_body * corners[index])


func attach_gun(gun: Node3D) -> void:
	if gun.get_parent():
		gun.get_parent().remove_child(gun)
	gun_mount.add_child(gun)
	gun.position = Vector3.ZERO
	gun.rotation = Vector3.ZERO


func fire() -> void:
	kick = 1.0


func start_reload(duration: float) -> void:
	reload_time = maxf(duration, 0.01)


func hit(direction: Vector3) -> void:
	var local := global_basis.inverse() * direction
	flinch = Vector3(clampf(local.z, -1, 1) * 0.3, 0, clampf(-local.x, -1, 1) * 0.3)


func die(direction: Vector3) -> void:
	dead_for = 0.0
	var local := global_basis.inverse() * direction
	fall_side = -1.0 if local.z <= 0.0 else 1.0


func revive() -> void:
	dead_for = -1.0
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	scale = Vector3.ONE
	kick = 0.0
	flinch = Vector3.ZERO
	reload_time = 0.0
	visible = true
	# A new round's loadout decides the armour again; nothing flies off on the reset itself.
	wears_vest = false
	wears_helmet = false
	vest_pivot.scale = HIDDEN
	helmet_pivot.scale = HIDDEN


## Shows or hides the vest and helmet. A helmet that is lost while alive flies off the head.
func set_armor(vest: bool, helmet: bool, fly := true) -> void:
	if vest == wears_vest and helmet == wears_helmet:
		return
	if fly and wears_helmet and not helmet and dead_for < 0.0:
		knock_helmet()
	wears_vest = vest
	wears_helmet = helmet
	vest_pivot.scale = Vector3.ONE if vest else HIDDEN
	helmet_pivot.scale = Vector3.ONE if helmet else HIDDEN
	sync_skeleton()


## The broken helmet tumbles off the head and is gone after a moment (visual only).
func knock_helmet() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.5, 0.13, 0.46)
	piece.mesh = mesh
	var tint := StandardMaterial3D.new()
	tint.albedo_color = helmet_color
	piece.material_override = tint
	var scene := get_tree().current_scene
	(scene if scene != null else get_tree().root).add_child(piece)
	var start := helmet_pivot.global_position
	piece.global_position = start
	var away := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.9
	var floor_y := global_position.y + 0.07
	var tween := piece.create_tween()
	tween.set_parallel(true)
	tween.tween_method(func(t: float) -> void:
		piece.global_position = start + away * t + Vector3.UP * (1.6 * t - 2.4 * t * t) * 1.0
		piece.global_position.y = maxf(piece.global_position.y, floor_y), 0.0, 1.0, 0.7)
	tween.tween_property(piece, "rotation", Vector3(randf_range(2, 4), randf_range(-2, 2), randf_range(1, 3)), 0.7)
	tween.chain().tween_interval(1.6)
	tween.chain().tween_property(piece, "scale", Vector3(1, 0.05, 1), 0.3)
	tween.chain().tween_callback(piece.queue_free)


## `velocity` is the actor's (world), `reload_left` its remaining reload time (0 when idle).
func animate(delta: float, velocity: Vector3, crouching: bool, reload_left: float) -> void:
	if dead_for >= 0.0:
		fold_up(delta)
		return
	var local_velocity := global_basis.inverse() * Vector3(velocity.x, 0, velocity.z)
	var speed := local_velocity.length()
	var motion := clampf(speed / 5.5, 0.0, 1.0)
	phase += delta * (4.0 + 7.0 * motion)
	crouch_blend = move_toward(crouch_blend, 1.0 if crouching else 0.0, delta * 6.0)
	kick = move_toward(kick, 0.0, delta * 7.0)
	flinch = flinch.move_toward(Vector3.ZERO, delta * 2.2)
	var backwards := -1.0 if local_velocity.z > 0.5 else 1.0
	var swing := sin(phase) * 0.55 * motion * backwards
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var leg_swing := swing * side
		var thigh_angle := lerpf(leg_swing, -1.05, crouch_blend)
		var knee := maxf(0.0, -sin(phase + (PI if index == 1 else 0.0))) * 0.9 * motion
		thighs[index].rotation.x = thigh_angle
		shins[index].rotation.x = lerpf(knee, 1.6, crouch_blend)
	# Keep the feet on the floor: the hips drop as the legs bend.
	var thigh_drop := THIGH * (1.0 - cos(thighs[0].rotation.x))
	var crouch_height := THIGH * cos(1.05) + SHIN * cos(1.6 - 1.05)
	var height := lerpf(HIP_HEIGHT - thigh_drop * 0.5, crouch_height + 0.04, crouch_blend)
	hips.position.y = height + absf(sin(phase)) * 0.035 * motion
	hips.position.z = lerpf(0.0, 0.15, crouch_blend)
	# Crouched hit zones are squashed to 62%: the bent pose plus a vertical squash keeps the head
	# where the head zone is.
	scale = Vector3(1.0, lerpf(1.0, 0.75, crouch_blend), 1.0)
	torso.rotation = Vector3(-0.06 * motion - 0.32 * crouch_blend + kick * 0.08, 0, 0) + flinch
	head.rotation = Vector3(0.22 * crouch_blend - kick * 0.05, 0, -flinch.z * 0.5)
	for flap_index in range(flaps.size()):
		var side := -1.0 if flap_index == 0 else 1.0
		flaps[flap_index].rotation.z = side * (0.55 + 0.15 * sin(phase * 2.0) * motion + kick * 0.3)
	# Gun: kick back, tilt and lower while reloading.
	var reloading := 0.0
	if reload_left > 0.0 and reload_time > 0.0:
		var t := 1.0 - reload_left / reload_time
		reloading = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.85, 1.0, t))
	else:
		reload_time = 0.0
	gun_mount.position = Vector3(0.16, 0.42 - 0.12 * reloading, -0.3 + kick * 0.07)
	gun_mount.rotation = Vector3(kick * 0.35 - reloading * 0.5, 0.0, reloading * 0.7)
	# Hands on the gun: right on the grip, left under the front.
	var grip := gun_mount.position + Vector3(0, -0.05, 0.05)
	var fore := gun_mount.position + Vector3(-0.02, -0.04, -0.22)
	if reloading > 0.0:
		fore = fore.lerp(gun_mount.position + Vector3(-0.1, -0.2, 0.0), reloading * absf(sin(phase * 1.5)))
	reach(arms[1], grip)
	reach(arms[0], fore)
	sync_skeleton()


## Points an arm (whose box hangs along -Y) at `target` in torso space, stretching it if needed.
func reach(arm: Node3D, target: Vector3) -> void:
	var direction := target - arm.position
	var distance := direction.length()
	if distance < 0.01:
		return
	var turn := Quaternion(Vector3.DOWN, direction / distance)
	arm.basis = Basis(turn).scaled_local(Vector3(1.0, clampf(distance / ARM_LENGTH, 0.6, 1.6), 1.0))


## Knocked out: the cardboard figure tips over, the head flaps fall open, the body flattens.
func fold_up(delta: float) -> void:
	dead_for += delta
	var t := clampf(dead_for / FALL_TIME, 0.0, 1.0)
	var fall := ease(t, 2.4)
	rotation.x = fall_side * 1.45 * fall
	position.y = 0.12 * fall
	torso.rotation.x = -0.4 * fall
	head.rotation.x = 0.5 * fall
	for index in range(2):
		thighs[index].rotation.x = -0.5 * fall
		shins[index].rotation.x = 0.9 * fall
		arms[index].rotation.z = (-1.0 if index == 0 else 1.0) * 1.2 * fall
	for flap_index in range(flaps.size()):
		flaps[flap_index].rotation.z = (-1.0 if flap_index == 0 else 1.0) * lerpf(0.55, 1.6, fall)
	if dead_for > FLATTEN_DELAY:
		var squash := clampf((dead_for - FLATTEN_DELAY) / 0.8, 0.0, 1.0)
		scale = Vector3(1.0 + 0.15 * squash, 1.0, 1.0 - 0.75 * squash)
	sync_skeleton()
