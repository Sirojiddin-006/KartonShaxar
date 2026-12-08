extends Node3D
## Pooled water drop projectiles. Each drop carries a pressure budget that pays for
## piercing actors and thin cover. Building walls (layer 1 without COVER_LAYER) always stop it.

const Combat := preload("res://scripts/combat.gd")
const MAX_DROPS := 320
const MAX_STAINS := 120
const GRAVITY := 3.4
const ACTOR_COST := 35.0
const DEFAULT_COVER_COST := 40.0
const WORLD_LAYER := 1
const HURT_LAYER := 4
const COVER_LAYER := 8
const PROP_LAYER := 16
## Impulse per unit of weapon force on a loose box, and the pressure a box takes from a drop.
const PROP_PUSH := 1.6
const PROP_COST := 6.0
const MAX_LIFE := 3.0
const STAIN_LIFE := 14.0

var game
var drops: Array[Dictionary] = []
var drop_mesh: MultiMeshInstance3D
var stain_mesh: MultiMeshInstance3D
var stains: Array[Dictionary] = []
var stain_cursor := 0
var hits_this_frame := 0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 3
	var drop_material := StandardMaterial3D.new()
	drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_material.vertex_color_use_as_albedo = true
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mesh = make_pool(sphere, drop_material, MAX_DROPS)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Z
	var stain_material := StandardMaterial3D.new()
	stain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stain_material.vertex_color_use_as_albedo = true
	stain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	stain_mesh = make_pool(quad, stain_material, MAX_STAINS)


func make_pool(mesh: Mesh, material: Material, count: int) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	multimesh.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drops span the whole map; skip culling against a stale AABB.
	instance.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 200, 800))
	add_child(instance)
	return instance


## Launches one drop. `weapon` needs damage/head; speed, pressure, force, range and
## drop_size fall back to pistol-like values for bot profiles.
func spawn(shooter, origin: Vector3, direction: Vector3, weapon: Dictionary, tint: Color,
		paint := false, cosmetic := false, visual_from := Vector3.INF) -> void:
	if drops.size() >= MAX_DROPS:
		drops.pop_front()
	var pressure: float = weapon.get("pressure", 40.0)
	var exclude: Array[RID] = []
	if shooter != null and is_instance_valid(shooter):
		exclude.append(shooter.hurtbox.get_rid())
		exclude.append(shooter.get_rid())
	drops.append({
		"shooter": shooter, "team": shooter.team if shooter != null else -1,
		"position": origin, "velocity": direction.normalized() * float(weapon.get("speed", 68.0)),
		"weapon": weapon, "pressure": pressure, "start_pressure": pressure,
		"range": float(weapon.get("range", 40.0)), "travelled": 0.0, "life": 0.0,
		"size": float(weapon.get("drop_size", 0.07)), "tint": tint,
		"paint": paint, "cosmetic": cosmetic, "exclude": exclude, "pierced": false,
		"offset": Vector3.ZERO if visual_from == Vector3.INF else visual_from - origin,
	})


func active_count() -> int:
	return drops.size()


func clear() -> void:
	drops.clear()
	stains.clear()
	stain_cursor = 0
	drop_mesh.multimesh.visible_instance_count = 0
	stain_mesh.multimesh.visible_instance_count = 0


## Steps every drop until all have landed. Used by tests and instant bot resolution.
func flush(step_time := 1.0 / 120.0) -> void:
	var guard := 0
	while not drops.is_empty() and guard < 2000:
		step(step_time)
		guard += 1


func step(delta: float) -> void:
	hits_this_frame = 0
	var space := get_world_3d().direct_space_state
	for index in range(drops.size() - 1, -1, -1):
		if not advance(drops[index], delta, space):
			drops.remove_at(index)
	for stain in stains:
		stain["life"] -= delta
	refresh_visuals()


func advance(drop: Dictionary, delta: float, space: PhysicsDirectSpaceState3D) -> bool:
	drop["life"] += delta
	if drop["life"] > MAX_LIFE:
		return false
	var velocity: Vector3 = drop["velocity"]
	velocity.y -= GRAVITY * delta
	drop["velocity"] = velocity
	var from: Vector3 = drop["position"]
	var to: Vector3 = from + velocity * delta
	var mask := WORLD_LAYER if drop["cosmetic"] else WORLD_LAYER | HURT_LAYER | COVER_LAYER | PROP_LAYER
	if not drop["cosmetic"] and not drop["paint"] and not game.throwables.is_empty():
		game.carve_smoke(from, to)
	for _pass in range(5):
		var query := PhysicsRayQueryParameters3D.create(from, to, mask, drop["exclude"])
		query.collide_with_areas = not drop["cosmetic"]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var point: Vector3 = hit["position"]
		drop["travelled"] += from.distance_to(point)
		from = point
		var collider = hit["collider"]
		var area := collider as Area3D
		if area and area.get_parent() != null and area.get_parent().has_method("take_hit"):
			if not hit_actor(drop, area.get_parent(), hit):
				return false
			drop["exclude"].append(area.get_rid())
			continue
		var body := collider as CollisionObject3D
		if body is RigidBody3D and body.collision_layer & PROP_LAYER:
			# Loose boxes get knocked about and cost a little pressure.
			var direction: Vector3 = Vector3(drop["velocity"]).normalized()
			(body as RigidBody3D).apply_central_impulse(direction * float(drop["weapon"].get("force", 1.0)) * PROP_PUSH)
			drop["pressure"] -= PROP_COST
			drop["exclude"].append(body.get_rid())
			if drop["pressure"] <= 0.0:
				splash(drop, point, hit["normal"])
				return false
			continue
		if body and body.collision_layer & COVER_LAYER and not drop["cosmetic"]:
			var cost: float = body.get_meta("cover_cost", DEFAULT_COVER_COST)
			add_stain(point, hit["normal"], drop)
			if drop["pressure"] <= cost:
				splash(drop, point, hit["normal"])
				return false
			drop["pressure"] -= cost
			drop["pierced"] = true
			drop["exclude"].append(body.get_rid())
			game.on_cover_pierced(point, drop)
			continue
		add_stain(point, hit["normal"], drop)
		if not drop["cosmetic"]:
			splash(drop, point, hit["normal"])
		return false
	drop["travelled"] += from.distance_to(to)
	drop["position"] = to
	return drop["travelled"] < drop["range"] * 1.25


## Pressure that is left after the drop's own travel loss.
func effective_scale(drop: Dictionary) -> float:
	var range_value: float = drop["range"]
	var fade := clampf((drop["travelled"] - range_value * 0.4) / (range_value * 0.85), 0.0, 0.55)
	return clampf(drop["pressure"] / drop["start_pressure"], 0.0, 1.0) * (1.0 - fade)


func hit_actor(drop: Dictionary, target, hit: Dictionary) -> bool:
	if not target.alive:
		return true
	if drop["paint"]:
		if target.team == drop["team"]:
			return true
		target.add_paint(drop["tint"])
		return false
	if target.team == drop["team"]:
		return true
	if game.online():
		# Online clients only draw drops; the server deals the damage.
		drop["pressure"] -= ACTOR_COST
		return drop["pressure"] > 0.0
	var weapon: Dictionary = drop["weapon"]
	var zone: Combat.Zone = target.hit_zone(hit["shape"])
	var damage: int = game.armor_damage(target, roundi(Combat.damage(weapon, zone) * effective_scale(drop)), zone, weapon)
	var direction: Vector3 = Vector3(drop["velocity"]).normalized()
	var source: Vector3 = drop["shooter"].position if is_instance_valid(drop["shooter"]) else Vector3.INF
	if damage > 0:
		target.last_attacker = drop["shooter"]
		target.last_weapon = String(weapon.get("title", ""))
		target.last_zone = zone
		target.last_pierced = bool(drop.get("pierced", false))
	if damage > 0 and target.take_hit(damage, source):
		target.apply_force(direction, float(weapon.get("force", 1.0)))
		game.on_drop_hit(drop["shooter"], target, zone, damage)
	drop["pressure"] -= ACTOR_COST
	return drop["pressure"] > 0.0


func splash(drop: Dictionary, point: Vector3, normal: Vector3) -> void:
	if hits_this_frame > 24:
		return
	hits_this_frame += 1
	var spray := {"speed": 5.5, "range": 3.0, "drop_size": float(drop["size"]) * 0.55}
	for index in range(3):
		var scatter := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1))
		spawn(null, point + normal * 0.04, (normal + scatter * 0.8).normalized(), spray, drop["tint"], false, true)
	game.on_splash(point, drop)


func add_stain(point: Vector3, normal: Vector3, drop: Dictionary) -> void:
	var size: float = drop["size"] * (2.6 if drop["paint"] else 3.4) * randf_range(0.8, 1.35)
	if drop["cosmetic"]:
		size *= 0.5
	var color: Color = drop["tint"]
	color = Color(color.lerp(Color("#3d6f8f"), 0.0 if drop["paint"] else 0.55), 0.75 if drop["paint"] else 0.42)
	var stain := {"position": point + normal * 0.012, "normal": normal, "size": size, "color": color,
		"life": STAIN_LIFE * (2.5 if drop["paint"] else 1.0)}
	if stains.size() < MAX_STAINS:
		stains.append(stain)
	else:
		stains[stain_cursor] = stain
		stain_cursor = (stain_cursor + 1) % MAX_STAINS


func stains_near(point: Vector3, radius: float, paint_only := true) -> int:
	var count := 0
	for stain in stains:
		if stain["life"] > 0.0 and Vector3(stain["position"]).distance_to(point) < radius:
			if not paint_only or Color(stain["color"]).a > 0.6:
				count += 1
	return count


func refresh_visuals() -> void:
	var multimesh := drop_mesh.multimesh
	var shown := 0
	for drop in drops:
		var velocity: Vector3 = drop["velocity"]
		var width: float = drop["size"] * (1.2 if drop["cosmetic"] else 2.4)
		# Streak covers roughly one frame of travel so a burst reads as a jet of water.
		var length := maxf(width, velocity.length() * 0.018)
		var forward := velocity.normalized()
		var basis := Basis.looking_at(forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)
		basis = basis.scaled_local(Vector3(width, width, length))
		var offset: Vector3 = drop.get("offset", Vector3.ZERO) * maxf(0.0, 1.0 - drop["life"] / 0.12)
		multimesh.set_instance_transform(shown, Transform3D(basis, drop["position"] + offset - forward * length * 0.4))
		var tint: Color = drop["tint"]
		multimesh.set_instance_color(shown, Color(tint.lerp(Color("#8fdcff"), 0.0 if drop["paint"] else 0.72), 0.9))
		shown += 1
	multimesh.visible_instance_count = shown
	var stain_multimesh := stain_mesh.multimesh
	shown = 0
	for stain in stains:
		var life: float = stain["life"]
		if life <= 0.0:
			continue
		var normal: Vector3 = stain["normal"]
		var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
		var basis := Basis.looking_at(-normal, up).scaled_local(Vector3.ONE * float(stain["size"]))
		stain_multimesh.set_instance_transform(shown, Transform3D(basis, stain["position"]))
		var color: Color = stain["color"]
		color.a *= clampf(life / 3.0, 0.0, 1.0)
		stain_multimesh.set_instance_color(shown, color)
		shown += 1
	stain_multimesh.visible_instance_count = shown
