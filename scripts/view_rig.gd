extends Node3D
## First-person hands and the weapon animations layered on top of the aim/bob pose in actor.gd.
## Lives inside actor.emitter (so the hands move with the gun). `offset` is the extra transform
## the actor applies to the emitter every frame.
##
## Firing drives a damped spring per weapon class; shotguns and snipers also cycle the pump after
## each shot. Reloading plays a class-specific timeline:
##   PISTOL  swap the water cartridge from below and slap it home
##   SMG     cartridge from below, then a quick charging pull
##   SHOTGUN three pump strokes with the gun rolled to the side
##   RIFLE   cartridge from below and two pump strokes
##   SNIPER  pour a refill bottle into the tank, then one long pump stroke

enum Style { PISTOL, SMG, SHOTGUN, RIFLE, SNIPER, OTHER }

## Per class: [back kick (m), pitch kick (rad), roll jitter (rad), stiffness, damping ratio]
const KICK := {
	Style.PISTOL: [0.035, 0.16, 0.05, 210.0, 0.55],
	Style.SMG: [0.018, 0.05, 0.035, 320.0, 0.7],
	Style.SHOTGUN: [0.085, 0.22, 0.06, 150.0, 0.6],
	Style.RIFLE: [0.03, 0.06, 0.025, 260.0, 0.65],
	Style.SNIPER: [0.09, 0.2, 0.04, 140.0, 0.6],
	Style.OTHER: [0.0, 0.0, 0.0, 200.0, 0.7],
}
## Pistol grip of every firearm in model space: `grip()` in tools/blender/build_weapons.py puts it at
## Blender y = -0.02 (Godot z = +0.02), 0.105 tall and tilted back.
const GRIP := Vector3(0.0, -0.05, 0.028)
## Support hand per long gun (STOCK index), from the same script: SMG fore grip at front - 0.04,
## shotgun pump and rifle handguard at front + 0.06, sniper tank front (front = -0.07 + length).
## The old guess from the mesh bounds put the right hand on the stock butt and the left one in the receiver.
const FORE := {
	5: Vector3(0, -0.045, -0.16), 6: Vector3(0, -0.045, -0.20), 7: Vector3(0, -0.045, -0.19),
	8: Vector3(0, -0.05, -0.35), 9: Vector3(0, -0.05, -0.31),
	10: Vector3(0, -0.045, -0.39), 11: Vector3(0, -0.045, -0.43), 12: Vector3(0, -0.045, -0.42),
	13: Vector3(0, -0.095, -0.22), 14: Vector3(0, -0.095, -0.25),
}
## Knife handle and throwables: held in the right hand only.
const ONE_HAND := Vector3(0.0, -0.035, 0.035)
const PUMP_AFTER_SHOT := 0.42
const DRAW_TIME := 0.32
const HAND_SIZE := Vector3(0.05, 0.065, 0.075)
const ARM_SIZE := Vector3(0.062, 0.062, 0.34)

var style := Style.OTHER
var offset := Transform3D.IDENTITY
var spring_position := Vector3.ZERO
var spring_velocity := Vector3.ZERO
var spring_rotation := Vector3.ZERO
var spring_spin := Vector3.ZERO
var pump_in := 0.0
var draw_in := 0.0
var length := 0.3
var grip := Vector3.ZERO
var fore := Vector3.ZERO
var tank := Vector3.ZERO
var right_hand: Node3D
var left_hand: Node3D
var bottle: Node3D
var bottle_mouth: Node3D
var effects
var tint := Color.WHITE
var pour_in := 0.0


static func style_for(index: int) -> Style:
	if index < 0 or index >= 15:
		return Style.OTHER
	if index < 5:
		return Style.PISTOL
	if index < 8:
		return Style.SMG
	if index < 10:
		return Style.SHOTGUN
	if index < 13:
		return Style.RIFLE
	return Style.SNIPER


## `sleeve` is the team colour, `board` a cardboard material for the mittens and the bottle.
func build(sleeve: Material, board: Material, cap: Material, water: Material) -> void:
	right_hand = hand(sleeve, board, 1.0)
	left_hand = hand(sleeve, board, -1.0)
	bottle = Node3D.new()
	add_child(bottle)
	var body := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.032
	tube.bottom_radius = 0.034
	tube.height = 0.15
	tube.radial_segments = 10
	tube.rings = 1
	body.mesh = tube
	body.material_override = water
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottle.add_child(body)
	var lid := MeshInstance3D.new()
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.018
	lid_mesh.bottom_radius = 0.022
	lid_mesh.height = 0.035
	lid_mesh.radial_segments = 8
	lid_mesh.rings = 1
	lid.mesh = lid_mesh
	lid.material_override = cap
	lid.position.y = 0.09
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottle.add_child(lid)
	bottle_mouth = Node3D.new()
	bottle_mouth.position.y = 0.11
	bottle.add_child(bottle_mouth)
	bottle.visible = false


func hand(sleeve: Material, board: Material, side: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var mitten := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = HAND_SIZE
	mitten.mesh = box
	mitten.material_override = board
	mitten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mitten)
	var thumb := MeshInstance3D.new()
	var thumb_box := BoxMesh.new()
	thumb_box.size = Vector3(0.02, 0.024, 0.045)
	thumb.mesh = thumb_box
	thumb.material_override = board
	thumb.position = Vector3(-side * 0.03, 0.022, -0.015)
	thumb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(thumb)
	var arm := MeshInstance3D.new()
	var arm_box := BoxMesh.new()
	arm_box.size = ARM_SIZE
	arm.mesh = arm_box
	arm.material_override = sleeve
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The forearm runs down and back from the wrist, out of the bottom of the screen.
	var direction := Vector3(side * 0.3, -0.85, 0.45).normalized()
	arm.basis = Basis.looking_at(direction, Vector3.FORWARD)
	arm.position = direction * (ARM_SIZE.z * 0.5 + 0.02)
	root.add_child(arm)
	var cuff := MeshInstance3D.new()
	var cuff_box := BoxMesh.new()
	cuff_box.size = Vector3(0.072, 0.072, 0.025)
	cuff.mesh = cuff_box
	cuff.material_override = board
	cuff.position = Vector3(side * 0.006, -0.04, 0.025)
	cuff.basis = Basis.looking_at(direction, Vector3.FORWARD)
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cuff)
	return root


## Reads the grip / fore-grip / tank spots from the weapon mesh bounds (models face -Z).
func set_weapon(index: int, bounds: AABB, colour: Color) -> void:
	style = style_for(index)
	tint = colour
	pump_in = 0.0
	pour_in = 0.0
	spring_position = Vector3.ZERO
	spring_velocity = Vector3.ZERO
	spring_rotation = Vector3.ZERO
	spring_spin = Vector3.ZERO
	draw_in = DRAW_TIME
	length = bounds.size.z
	var rear := bounds.end.z
	var bottom := bounds.position.y
	grip = GRIP
	fore = FORE.get(index, Vector3(0.0, bottom * 0.35, rear - length * 0.42))
	if style == Style.PISTOL:
		fore = grip + Vector3(-0.02, -0.035, 0.0)
	tank = Vector3(0.0, bottom * 0.45, rear - length * 0.3)
	if style == Style.OTHER:
		grip = ONE_HAND
		fore = ONE_HAND
	right_hand.visible = true
	left_hand.visible = style != Style.OTHER
	bottle.visible = false


func fire() -> void:
	var kick: Array = KICK[style]
	spring_velocity += Vector3(0, kick[0] * 4.0, kick[0] * 30.0)
	spring_spin += Vector3(kick[1] * 30.0, 0.0, randf_range(-1.0, 1.0) * kick[2] * 30.0)
	if style == Style.SHOTGUN or style == Style.SNIPER:
		pump_in = PUMP_AFTER_SHOT


## `reload` is 0 when idle, else the progress of the reload (0..1).
func update(delta: float, reload: float, effect_host) -> void:
	effects = effect_host
	var kick: Array = KICK[style]
	var stiffness: float = kick[3]
	var damping := 2.0 * sqrt(stiffness) * float(kick[4])
	spring_velocity += (-stiffness * spring_position - damping * spring_velocity) * delta
	spring_position += spring_velocity * delta
	spring_spin += (-stiffness * spring_rotation - damping * spring_spin) * delta
	spring_rotation += spring_spin * delta
	draw_in = maxf(draw_in - delta, 0.0)
	pump_in = maxf(pump_in - delta, 0.0)
	var position_offset := spring_position
	var rotation_offset := spring_rotation
	var left := fore
	var right := grip
	bottle.visible = false
	if draw_in > 0.0:
		var t := ease(draw_in / DRAW_TIME, 2.0)
		position_offset += Vector3(0.02, -0.22, 0.05) * t
		rotation_offset += Vector3(-0.9, 0.25, 0.4) * t
	if pump_in > 0.0 and reload <= 0.0:
		var stroke := sin(PI * (1.0 - pump_in / PUMP_AFTER_SHOT))
		left += Vector3(0, -0.01, 0.09) * stroke
		position_offset += Vector3(0, 0, 0.012) * stroke
		rotation_offset += Vector3(0.04, 0, -0.18) * stroke
	if reload > 0.0:
		var pose := reload_pose(clampf(reload, 0.0, 1.0), delta)
		position_offset += pose[0]
		rotation_offset += pose[1]
		left = pose[2]
	offset = Transform3D(Basis.from_euler(rotation_offset), position_offset)
	right_hand.position = right
	right_hand.rotation = Vector3(-0.25, 0.0, 0.0)
	left_hand.position = left
	left_hand.rotation = Vector3(-0.1, 0.0, 0.2 if style == Style.PISTOL else 0.0)


## Returns [gun position offset, gun rotation offset, left hand position].
func reload_pose(t: float, delta: float) -> Array:
	var lowered := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.86, 1.0, t))
	var position_offset := Vector3(0, -0.05, 0.02) * lowered
	var rotation_offset := Vector3.ZERO
	var left := fore
	var below := tank + Vector3(0, -0.12, 0.02)
	match style:
		Style.PISTOL, Style.SMG, Style.RIFLE:
			rotation_offset = Vector3(0.28, 0.12, 0.55) * lowered
			# Old cartridge out (hand drops away), new one in from below, slap, hand back.
			var away := Vector3(-0.08, -0.32, 0.12)
			if t < 0.3:
				left = fore.lerp(below + away, smoothstep(0.1, 0.3, t))
			elif t < 0.58:
				var k := smoothstep(0.3, 0.58, t)
				left = (below + away).lerp(below, k)
				show_bottle(left + Vector3(0, 0.07, 0), Vector3(0.0, 0.0, 0.0))
			elif t < 0.66:
				var k := smoothstep(0.58, 0.66, t)
				left = below.lerp(tank + Vector3(0, -0.06, 0.0), k)
				show_bottle(left + Vector3(0, 0.07, 0), Vector3.ZERO)
				position_offset.y += 0.03 * sin(PI * k)
			else:
				left = (tank + Vector3(0, -0.06, 0)).lerp(fore, smoothstep(0.66, 0.8, t))
			if style == Style.SMG and t > 0.8:
				var pull := sin(PI * smoothstep(0.8, 0.95, t))
				position_offset.z += 0.03 * pull
				rotation_offset.z -= 0.2 * pull
			if style == Style.RIFLE and t > 0.74:
				var strokes := sin(PI * 2.0 * smoothstep(0.74, 0.96, t))
				left = fore + Vector3(0, 0, 0.08) * absf(strokes)
				position_offset.z += 0.008 * absf(strokes)
		Style.SHOTGUN:
			rotation_offset = Vector3(0.2, -0.1, -0.5) * lowered
			var strokes := smoothstep(0.15, 0.85, t) * 3.0
			var stroke := absf(sin(PI * strokes)) if t > 0.15 and t < 0.85 else 0.0
			left = fore + Vector3(0, -0.01, 0.1) * stroke
			position_offset.z += 0.015 * stroke
		Style.SNIPER:
			rotation_offset = Vector3(0.18, 0.2, 0.75) * lowered
			if t < 0.62:
				# Bottle tips over the tank and pours.
				var lift := smoothstep(0.08, 0.25, t) * (1.0 - smoothstep(0.52, 0.62, t))
				var tilt := smoothstep(0.22, 0.32, t) * (1.0 - smoothstep(0.5, 0.58, t))
				left = tank + Vector3(-0.05, 0.16, 0.03).lerp(Vector3(-0.02, 0.12, 0.03), tilt)
				left = fore.lerp(left, lift)
				if lift > 0.05:
					show_bottle(left + Vector3(0.0, 0.05, 0.0), Vector3(0, 0, -2.1 * tilt))
				if tilt > 0.6:
					pour_in -= delta
					if pour_in <= 0.0 and effects != null:
						pour_in = 0.07
						effects.trickle(bottle_mouth.global_position, -bottle_mouth.global_basis.y.lerp(Vector3.DOWN, 0.5), tint, 3)
			else:
				var stroke := sin(PI * smoothstep(0.64, 0.9, t))
				left = fore + Vector3(0, -0.01, 0.13) * stroke
				position_offset.z += 0.02 * stroke
		_:
			pass
	return [position_offset, rotation_offset, left]


func show_bottle(at: Vector3, turn: Vector3) -> void:
	bottle.visible = true
	bottle.position = at
	bottle.rotation = turn
