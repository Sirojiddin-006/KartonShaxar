extends Node3D
## Pooled cosmetic water effects: the burst at a nozzle when a gun fires, the trickle poured from a
## refill bottle and drips. Purely visual; nothing here touches gameplay or physics queries.

const POOL := 14
const RING_TIME := 0.09

var bursts: Array[CPUParticles3D] = []
var rings: Array[MeshInstance3D] = []
var ring_life: Array[float] = []
var ring_size: Array[float] = []
var cursor := 0
var droplet := SphereMesh.new()
var ring_mesh := QuadMesh.new()
var droplet_material := StandardMaterial3D.new()
var ring_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	droplet.radius = 0.5
	droplet.height = 1.0
	droplet.radial_segments = 6
	droplet.rings = 3
	droplet_material.vertex_color_use_as_albedo = true
	droplet_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	droplet_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet.material = droplet_material
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.95))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.add_point(0.55, Color(1, 1, 1, 0.55))
	var puff := GradientTexture2D.new()
	puff.gradient = gradient
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	ring_mesh.size = Vector2.ONE
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.15))
	for index in range(POOL):
		var burst := CPUParticles3D.new()
		burst.emitting = false
		burst.one_shot = true
		burst.amount = 10
		burst.lifetime = 0.32
		burst.explosiveness = 0.92
		burst.local_coords = false
		burst.mesh = droplet
		burst.direction = Vector3(0, 0, -1)
		burst.spread = 11.0
		burst.initial_velocity_min = 2.5
		burst.initial_velocity_max = 6.0
		burst.gravity = Vector3(0, -9.8, 0)
		burst.scale_amount_min = 0.012
		burst.scale_amount_max = 0.03
		burst.scale_amount_curve = fade
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(burst)
		bursts.append(burst)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.albedo_texture = puff
		material.no_depth_test = false
		ring_materials.append(material)
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		rings.append(ring)
		ring_life.append(0.0)
		ring_size.append(0.0)


## Water burst at a nozzle. `strength` ~1 for a pistol, ~2 for a shotgun or sniper.
func burst(point: Vector3, direction: Vector3, tint: Color, strength := 1.0) -> void:
	if not is_inside_tree() or direction.length_squared() < 0.0001:
		return
	var particles := bursts[cursor]
	var ring := rings[cursor]
	var material := ring_materials[cursor]
	particles.global_position = point
	var forward := direction.normalized()
	particles.global_basis = Basis.looking_at(forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)
	particles.amount = clampi(int(6 + 6 * strength), 6, 20)
	particles.initial_velocity_max = 4.0 + 2.5 * strength
	particles.spread = 8.0 + 6.0 * strength
	particles.color = Color(tint.lerp(Color("#bfeeff"), 0.6), 0.85)
	particles.restart()
	ring.global_position = point + forward * 0.03
	ring.visible = true
	material.albedo_color = Color(tint.lerp(Color.WHITE, 0.7), 0.8)
	ring_life[cursor] = RING_TIME
	ring_size[cursor] = 0.10 + 0.08 * strength
	cursor = (cursor + 1) % POOL


## A short stream: used by the refill animation (bottle pouring) and nozzle drips.
func trickle(point: Vector3, direction: Vector3, tint: Color, amount := 4) -> void:
	if not is_inside_tree():
		return
	var particles := bursts[cursor]
	particles.global_position = point
	var forward := direction.normalized() if direction.length_squared() > 0.0001 else Vector3.DOWN
	particles.global_basis = Basis.looking_at(forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)
	particles.amount = amount
	particles.initial_velocity_max = 1.2
	particles.spread = 6.0
	particles.color = Color(tint.lerp(Color("#bfeeff"), 0.6), 0.85)
	particles.restart()
	cursor = (cursor + 1) % POOL


func _process(delta: float) -> void:
	for index in range(POOL):
		if ring_life[index] <= 0.0:
			continue
		ring_life[index] -= delta
		var ring := rings[index]
		if ring_life[index] <= 0.0:
			ring.visible = false
			continue
		var t := 1.0 - ring_life[index] / RING_TIME
		ring.scale = Vector3.ONE * ring_size[index] * (0.5 + t)
		ring_materials[index].albedo_color.a = 0.8 * (1.0 - t)
