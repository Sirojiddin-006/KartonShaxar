extends Node3D

const INK := Color("#262d35")
const PAPER := Color("#d5ae78")
const LIGHT_PAPER := Color("#f0cd98")
const EDGE := Color("#694831")
const GOLD := Color("#ffd16a")
const SITE_COLOR := Color("#5fb8ff")
const PANEL_BUSY := "Panel atrofi band"
const PANEL_LOCKED := "Panel raqib nazoratida"
const POST_RADIUS := 3.5
const NEUTRAL := Color("#d9d2c3")
const NEAR_FOLD_RANGE := 4.7
const CRAWL_HEIGHT := 1.22
const CRAWL_COLOR := Color("#a1b8ef")
const TEAM := [Color("#50e0d1"), Color("#fa7763")]
const ArenaBatch := preload("res://scripts/arena_batch.gd")
const FoldBridge := preload("res://scripts/fold_bridge.gd")
const StreetLayout := preload("res://scripts/street_layout.gd")
const PANEL_MODEL := preload("res://assets/fold_panel.glb")
const COVER_LAYER := 8
## Loose cardboard boxes (RigidBody3D): pushed by actors, drops and grenades; they never block
## actors (actors do not collide with this layer) and are not part of the waypoint graph.
const PROP_LAYER := 16
const PROP_PAIRS := 5
const PROP_MASS := 2.5
const PANEL_COVER_COST := 40.0
const CELL := StreetLayout.CELL

var panels: Array[Dictionary] = []
## {"body": RigidBody3D, "transform": Transform3D at build time}
var props: Array[Dictionary] = []
## Runtime state of layout.posts: {owner, progress, team, flag}.
var posts: Array[Dictionary] = []
var bridges: Array = []
var layout: StreetLayout
var clearance := CapsuleShape3D.new()
var materials: Dictionary = {}
var unit_box := BoxMesh.new()
var batch: ArenaBatch
var tiles: Array[MultiMeshInstance3D] = []
var light_paper := StandardMaterial3D.new()
var sun: DirectionalLight3D
var environment: Environment
## Batched tile materials by texture level (1 = Oddiy, 2 = Batafsil) and ArenaBatch kind.
var tile_materials: Dictionary = {}
## Texture level the per-node cardboard materials currently use (preferences "texture").
var texture_level := 1
const SUN_ENERGY := 0.87
const SHADOW_SUN_SCALE := 0.5
const BOARD_SHADERS := [preload("res://scripts/cardboard_simple.gdshader"), preload("res://scripts/cardboard_detailed.gdshader")]
const DECAL_SHADER := preload("res://scripts/decal.gdshader")
const BOARD_ALBEDO := preload("res://assets/textures/cardboard_albedo.png")
const BOARD_NORMAL := preload("res://assets/textures/cardboard_normal.png")
const STREET_ALBEDO := preload("res://assets/textures/street_albedo.png")
const STREET_NORMAL := preload("res://assets/textures/street_normal.png")
const DECAL_ATLAS := preload("res://assets/textures/decals.png")
## Decal atlas cells (assets/textures/decals.png, built by tools/textures/build_textures.py).
enum Print { UP, FRAGILE, DRY, RECYCLE, BARCODE, STAMP, NUMBER, DROP_TEAL, DROP_CORAL, WARNING, LABEL, TAPE_X, OK, TEAM_Y, TEAM_M, FACE }
const WALL_PRINTS := [Print.UP, Print.FRAGILE, Print.DRY, Print.RECYCLE, Print.STAMP, Print.NUMBER, Print.WARNING, Print.TAPE_X, Print.OK]
const CRATE_PRINTS := [Print.UP, Print.FRAGILE, Print.DRY, Print.BARCODE, Print.LABEL, Print.RECYCLE]


func build(map_seed: int, video: Dictionary) -> void:
	batch = ArenaBatch.new()
	layout = StreetLayout.new(map_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map_seed, "decor"])
	clearance.radius = 0.4
	clearance.height = 1.52
	build_environment()
	var half := StreetLayout.half_size()
	solid_box(Vector3(0, -0.23, 0), Vector3(half.x * 2 + 2, 0.46, half.y * 2 + 2), Color("#b18055"))
	for side in [-1, 1]:
		solid_box(Vector3(0, 7, side * (half.y + 0.35)), Vector3(half.x * 2 + 1.4, 14, 0.7), EDGE)
		solid_box(Vector3(side * (half.x + 0.35), 7, 0), Vector3(0.7, 14, half.y * 2), EDGE)
	for j in range(StreetLayout.NZ):
		for i in range(StreetLayout.NX):
			build_cell(Vector2i(i, j), rng)
	build_center()
	for team in range(2):
		var base := StreetLayout.world(Vector2i(7, 0 if team == 0 else StreetLayout.NZ - 1))
		var facing := 0.0 if team == 0 else PI
		sign_at(base + Vector3(0, 3.4, -2.6 if team == 0 else 2.6), "01 / YALPIZ" if team == 0 else "02 / MARJON",
			TEAM[team], facing)
	for site in layout.sites:
		build_site(site)
	for index in range(layout.gates.size()):
		var gate: Dictionary = layout.gates[index]
		make_panel(gate["point"], index, true, gate["angle"])
	for index in range(layout.bridges.size()):
		var bridge := FoldBridge.new()
		add_child(bridge)
		var info: Dictionary = layout.bridges[index]
		bridge.build(self, info["center"], info["angle"], index)
		bridges.append(bridge)
		for side in [-1, 1]:
			filler(info["center"] + Vector3(0, 0.86, side * 2.46), Vector3(0.6, 1.72, 1.08))
	for crate in layout.cover:
		cover_box(crate["position"], crate["size"], crate["cost"], crate["wall"], rng)
	for post in layout.posts:
		make_post(post)
	light_paper.vertex_color_use_as_albedo = true
	light_paper.roughness = 0.94
	for level in [1, 2]:
		tile_materials[level] = {
			ArenaBatch.Kind.BOARD: board_material(level, Color.WHITE, true, true),
			ArenaBatch.Kind.TUBE: board_material(level, Color.WHITE, true, false),
		}
		tile_materials[level][ArenaBatch.Kind.BOARD].set_shader_parameter("jitter_amount", 1.0)
		tile_materials[level][ArenaBatch.Kind.TUBE].set_shader_parameter("smooth_projection", true)
	var decal := ShaderMaterial.new()
	decal.shader = DECAL_SHADER
	decal.set_shader_parameter("atlas", DECAL_ATLAS)
	decal.set_shader_parameter("use_custom", true)
	tile_materials["decal"] = decal
	tiles = batch.build(self, light_paper)
	batch = null
	build_props(rng)
	set_graphics(video)


func build_environment() -> void:
	var world := WorldEnvironment.new()
	environment = Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#547b94")
	sky_material.sky_horizon_color = Color("#c4d4ce")
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	sky_material.ground_bottom_color = Color("#8d9383")
	sky_material.sky_curve = 0.30
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dceaf1")
	environment.ambient_light_energy = 0.61
	environment.fog_enabled = true
	environment.fog_light_color = Color("#b6c6c1")
	environment.fog_density = 0.006
	environment.fog_sky_affect = 0.12
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53, -32, 0)
	sun.light_color = Color("#fff0db")
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 68.0
	add_child(sun)


func build_cell(cell: Vector2i, rng: RandomNumberGenerator) -> void:
	var point := StreetLayout.world(cell)
	var kind := layout.kind(cell)
	var height: float = layout.heights[cell.y * StreetLayout.NX + cell.x]
	match kind:
		StreetLayout.Cell.WALL:
			building(cell, point, Vector3(CELL, height, CELL), rng)
			return
		StreetLayout.Cell.CRAWL:
			build_crawl_cell(point, height, rng)
			return
	var color := Color("#b79b7d").darkened(rng.randf_range(0.0, 0.13))
	if kind == StreetLayout.Cell.BASE:
		color = TEAM[0 if cell.y < StreetLayout.MID else 1].darkened(0.73)
	elif kind == StreetLayout.Cell.PLAZA:
		color = Color("#c2a785").darkened(rng.randf_range(0.0, 0.1))
	elif kind == StreetLayout.Cell.CONNECTOR or kind == StreetLayout.Cell.GATE:
		color = Color("#a88f74")
	mesh_box(self, point + Vector3(0, 0.006, 0), Vector3(CELL - 0.1, 0.014, CELL - 0.1), color, true)
	if kind == StreetLayout.Cell.STREET and rng.randf() < 0.5:
		for mark in range(-1, 2):
			mesh_box(self, point + Vector3(0, 0.02, mark * 1.6), Vector3(0.16, 0.012, 0.7), Color("#8a6955"), false)


func build_crawl_cell(point: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	var half := StreetLayout.CRAWL_HALF_WIDTH
	var side_depth := CELL * 0.5 - half
	var color := Color("#e0ba89").lerp(Color("#ac754e"), rng.randf_range(0.0, 0.7))
	for side in [-1, 1]:
		solid_box(point + Vector3(0, height * 0.5, side * (half + side_depth * 0.5)), Vector3(CELL, height, side_depth), color)
	var roof := height - CRAWL_HEIGHT
	solid_box(point + Vector3(0, CRAWL_HEIGHT + roof * 0.5, 0), Vector3(CELL, roof, half * 2.0), Color("#7d6c56"))
	mesh_box(self, point + Vector3(0, 0.032, 0), Vector3(CELL, 0.025, half * 1.67), CRAWL_COLOR.darkened(0.30), true)
	for side in [-1, 1]:
		mesh_box(self, point + Vector3(side * (CELL * 0.5 + 0.02), CRAWL_HEIGHT + 0.09, 0),
			Vector3(0.042, 0.13, half * 1.96), CRAWL_COLOR, false)
		var label := sign_at(point + Vector3(side * (CELL * 0.5 + 0.05), 1.56, 0), "CTRL / PAST YO‘LAK",
			CRAWL_COLOR, side * PI / 2)
		label.pixel_size = 0.0019


func build_center() -> void:
	mesh_box(self, Vector3(0, 0.027, 0), Vector3(8.0, 0.045, 7.0), INK, true)
	for x in [-3.85, 3.85]:
		mesh_box(self, Vector3(x, 0.055, 0), Vector3(0.13, 0.024, 7), GOLD, false)
	for z in [-3.43, 3.43]:
		mesh_box(self, Vector3(0, 0.055, z), Vector3(7.57, 0.024, 0.13), GOLD, false)
		for i in range(-3, 4):
			mesh_box(self, Vector3(i * 0.73, 0.055, z * 0.9), Vector3(0.36, 0.024, 0.055), GOLD, false)
	sign_at(Vector3(0, 4.1, 0), "MARKAZ", GOLD, 0.0).billboard = BaseMaterial3D.BILLBOARD_ENABLED


func build_site(site: Dictionary) -> void:
	var center: Vector3 = site["center"]
	mesh_box(self, center + Vector3(0, 0.03, 0), Vector3(7.2, 0.03, 7.2), SITE_COLOR.darkened(0.55), true)
	for side in [-1, 1]:
		mesh_box(self, center + Vector3(side * 3.6, 0.05, 0), Vector3(0.14, 0.02, 7.2), SITE_COLOR, false)
		mesh_box(self, center + Vector3(0, 0.05, side * 3.6), Vector3(7.2, 0.02, 0.14), SITE_COLOR, false)
	var label := sign_at(center + Vector3(0, 4.4, 0), "SAYT " + site["name"], SITE_COLOR, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED


## Pierceable crate or low wall standing in a cell corner.
func cover_box(point: Vector3, size: Vector3, cost: float, wall: bool, rng: RandomNumberGenerator) -> void:
	var color := Color("#c79a62").darkened(rng.randf_range(0.0, 0.2)) if not wall else Color("#9c7b58")
	var body := StaticBody3D.new()
	body.position = point + Vector3.UP * size.y * 0.5
	make_cover(body, cost)
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	mesh_box(body, Vector3.ZERO, size, color, true)
	mesh_box(body, Vector3(0, size.y * 0.5 + 0.004, 0), Vector3(size.x * 0.25, 0.01, size.z + 0.01), Color("#8a6236"), false)
	var center := body.position
	if not wall:
		for side in [-1.0, 1.0]:
			var print_index: int = CRATE_PRINTS[rng.randi_range(0, CRATE_PRINTS.size() - 1)]
			var mark := minf(size.x, size.y) * rng.randf_range(0.5, 0.7)
			batch_decal(center + Vector3(rng.randf_range(-0.15, 0.15) * size.x, 0, side * size.z * 0.5 - side * 0.025),
				Vector3(0, 0, side), mark, print_index, rng)
	elif rng.randf() < 0.5:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		batch_decal(center + Vector3(0, 0, side * size.z * 0.5 - side * 0.025), Vector3(0, 0, side),
			minf(size.x, size.y) * 0.6, WALL_PRINTS[rng.randi_range(0, WALL_PRINTS.size() - 1)], rng)


## Mirrored pairs of loose boxes on open street and plaza cells, away from cover and spawns.
func build_props(rng: RandomNumberGenerator) -> void:
	var cells: Array[Vector2i] = []
	for j in range(StreetLayout.MID):
		for i in range(StreetLayout.NX):
			var cell := Vector2i(i, j)
			if layout.kind(cell) in [StreetLayout.Cell.STREET, StreetLayout.Cell.PLAZA]:
				cells.append(cell)
	for index in range(cells.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var held := cells[index]
		cells[index] = cells[swap]
		cells[swap] = held
	var placed := 0
	for cell in cells:
		if placed >= PROP_PAIRS:
			break
		var offset := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
		var point := StreetLayout.world(cell) + offset
		if not prop_spot_free(point):
			continue
		var size := Vector3(rng.randf_range(0.5, 0.78), rng.randf_range(0.42, 0.7), rng.randf_range(0.5, 0.78))
		var turn := rng.randf_range(0.0, TAU)
		make_prop(point, size, turn, rng)
		make_prop(StreetLayout.world(StreetLayout.mirror(cell)) - offset, size, turn + PI, rng)
		placed += 1


func prop_spot_free(point: Vector3) -> bool:
	for crate in layout.cover:
		if Vector3(crate["position"]).distance_to(point) < 2.4:
			return false
	for team in range(2):
		for spawn in layout.spawns[team]:
			if spawn.distance_to(point) < 3.0:
				return false
	return point.length() > 4.5


func make_prop(point: Vector3, size: Vector3, turn: float, rng: RandomNumberGenerator) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = PROP_LAYER
	body.collision_mask = 1 | 2 | COVER_LAYER | PROP_LAYER
	body.mass = PROP_MASS
	var surface := PhysicsMaterial.new()
	surface.friction = 0.9
	surface.bounce = 0.08
	body.physics_material_override = surface
	body.position = point + Vector3.UP * (size.y * 0.5 + 0.01)
	body.rotation.y = turn
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	mesh_box(body, Vector3.ZERO, size, Color("#c9a06a").darkened(rng.randf_range(0.0, 0.18)), true)
	mesh_box(body, Vector3(0, size.y * 0.5 + 0.004, 0), Vector3(size.x * 0.22, 0.01, size.z + 0.01), Color("#8a6236"), false)
	props.append({"body": body, "transform": body.transform})


## Grenades shove loose boxes away from the blast.
func push_props(origin: Vector3, radius: float, impulse: float) -> void:
	for prop in props:
		var body: RigidBody3D = prop["body"]
		var offset := body.global_position - origin
		var distance := offset.length()
		if distance < radius:
			var direction := (offset + Vector3.UP * 0.6).normalized()
			body.apply_central_impulse(direction * impulse * (1.0 - distance / radius) * PROP_MASS)


func filler(point: Vector3, size: Vector3) -> void:
	solid_box(point, size, EDGE)


## Z of the far (team 1) outer wall; used by tests.
func wall_z() -> float:
	return StreetLayout.half_size().y + 0.35


func spawn_point(team: int, slot: int) -> Vector3:
	return layout.spawns[team][slot]


func in_base(team: int, point: Vector3) -> bool:
	var cell := StreetLayout.cell_at(point)
	return layout.kind(cell) == StreetLayout.Cell.BASE and (cell.y < StreetLayout.MID) == (team == 0)


func set_graphics(video: Dictionary) -> void:
	sun.shadow_enabled = video["shadows"] > 0
	# With shadows on, the compatibility renderer adds the sun once more in its shadow pass and the lit
	# side of every board burned out (FULL looked twice as bright as LOW). Scale it back.
	sun.light_energy = SUN_ENERGY * (SHADOW_SUN_SCALE if sun.shadow_enabled else 1.0)
	sun.directional_shadow_max_distance = 34.0 if video["shadows"] == 1 else 68.0
	environment.fog_enabled = bool(video["fog"])
	texture_level = int(video["texture"])
	for tile in tiles:
		var kind: int = tile.get_meta("kind")
		if kind == ArenaBatch.Kind.DECAL:
			tile.material_override = tile_materials["decal"]
			tile.visible = texture_level > 0
		elif kind == ArenaBatch.Kind.FLAT or texture_level == 0:
			tile.material_override = light_paper
		else:
			tile.material_override = tile_materials[texture_level][kind]
	for key in materials:
		var paper = materials[key]
		if paper is ShaderMaterial and paper.has_meta("tint"):
			apply_board_level(paper)


func route_to_center(position_in_arena: Vector3, team: int, slot: int) -> PackedVector3Array:
	return route_to_waypoint(position_in_arena, layout.goals[team][slot])


func route_to_waypoint(position_in_arena: Vector3, goal_id: int) -> PackedVector3Array:
	var graph := layout.waypoints
	var origin := Vector3(position_in_arena.x, 0, position_in_arena.z)
	var goal := graph.get_point_position(goal_id)
	# Straight there only on the ground: a raised goal (a bridge deck) is reached up its ramp, walking
	# straight to it ends under the deck.
	if goal.y < 0.5 and origin.distance_to(goal) < CELL * 1.5 and clear_segment(origin, goal):
		return PackedVector3Array([goal])
	var start := layout.nearest_point(origin)
	var path := graph.get_point_path(start, goal_id)
	# Skip the first point when we are already past it towards the second.
	# (never towards a raised point: the first point is the foot of its ramp).
	if path.size() > 1 and path[1].y < 0.5 and origin.distance_to(path[1]) < path[0].distance_to(path[1]):
		path.remove_at(0)
	# A cell point next to a ramp foot lies on that ramp: walk to/from the foot instead.
	var ids := graph.get_id_path(start, goal_id)
	if ids.size() == path.size() + 1:
		ids.remove_at(0)
	if ids.size() == path.size():
		for index in range(ids.size() - 2, -1, -1):
			var beside: bool = (index + 1 < ids.size() and layout.ramp_feet.get(ids[index + 1], -1) == ids[index]) \
				or (index > 0 and layout.ramp_feet.get(ids[index - 1], -1) == ids[index])
			if beside:
				path.remove_at(index)
	return path


func clear_segment(from: Vector3, to: Vector3) -> bool:
	if from.distance_squared_to(to) < 0.01:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform.origin = from + Vector3.UP * 0.85
	query.motion = to - from
	query.collision_mask = 1
	return get_world_3d().direct_space_state.cast_motion(query)[0] >= 0.999


func building(cell: Vector2i, base: Vector3, dimensions: Vector3, rng: RandomNumberGenerator) -> void:
	var color := Color("#e0ba89").lerp(Color("#ac754e"), rng.randf_range(0.0, 0.7))
	var middle := base + Vector3.UP * dimensions.y * 0.5
	solid_box(middle, dimensions, color)
	var roof := base + Vector3.UP * dimensions.y
	mesh_box(self, roof, Vector3(dimensions.x - 0.018, 0.11, dimensions.z + 0.16), color.lightened(0.18), true)
	var any_open := false
	for direction in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if open_side(cell, direction):
			any_open = true
			facade(base, dimensions, Vector3(direction.x, 0, direction.y), color, rng)
	if any_open:
		roof_clutter(roof, dimensions, color, rng)


## True when the neighbour in `direction` is walkable, so that wall face can be seen from the street.
func open_side(cell: Vector2i, direction: Vector2i) -> bool:
	var other := cell + direction
	return StreetLayout.inside(other) and layout.kind(other) not in [StreetLayout.Cell.WALL, StreetLayout.Cell.CRAWL]


## Street face of a building: skirting, roof lip, corner boards, floors of windows, maybe a door
## with an awning, a drainpipe, tape strips and printed marks. All of it goes into the batch.
func facade(base: Vector3, dimensions: Vector3, normal: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var along := Vector3(absf(normal.z), 0, absf(normal.x))
	var width := dimensions.x if normal.z != 0.0 else dimensions.z
	var depth := dimensions.z if normal.z != 0.0 else dimensions.x
	var face := base + normal * (depth * 0.5)
	var roof := base + Vector3.UP * dimensions.y
	var middle := base + Vector3.UP * dimensions.y * 0.5
	face_box(face + Vector3.UP * 0.15, normal, Vector3(width - 0.02, 0.28, 0.028), color.darkened(0.24), false)
	face_box(Vector3(face.x, roof.y - 0.22, face.z), normal, Vector3(width - 0.02, 0.10, 0.033), EDGE.lightened(0.14), true)
	for edge in [-1, 1]:
		face_box(Vector3(face.x, middle.y, face.z) + along * edge * width * 0.46, normal,
			Vector3(0.062, dimensions.y - 0.09, 0.038), color.darkened(0.28), true)
	var floors := int((dimensions.y - 1.2) / 2.9)
	# Facade areas taken by windows (with the AC unit below), the door and its awning, and the pipe,
	# as Rect2(along the wall, height); printed marks are only placed where they do not overlap one.
	var taken: Array[Rect2] = []
	var door_slot := rng.randi_range(-1, 1) if rng.randf() < 0.55 else 9
	var columns := [-1, 0, 1]
	for level in range(floors):
		var y := 1.75 + level * 2.9
		if level > 0:
			face_box(face + Vector3.UP * (y - 1.45), normal, Vector3(width - 0.1, 0.08, 0.03), color.darkened(0.16), true)
		for column: int in columns:
			var offset := along * column * width * 0.26
			if level == 0 and column == door_slot:
				door(face + offset, along, normal, rng)
				taken.append(Rect2(column * width * 0.26 - 0.9, 0.0, 1.8, 2.95))
				continue
			window(face + offset + Vector3.UP * y, along, normal, width, rng)
			taken.append(window_rect(column * width * 0.26, y, width))
	if dimensions.y > 3.0 and floors == 0:
		window(face + Vector3.UP * (dimensions.y * 0.5 + 0.30), along, normal, width, rng)
		taken.append(window_rect(0.0, dimensions.y * 0.5 + 0.30, width))
	if rng.randf() < 0.5:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var pipe := face + along * side * width * 0.415 + normal * 0.09
		taken.append(Rect2(side * width * 0.415 - 0.2, 0.0, 0.4, dimensions.y))
		batch_tube(pipe + Vector3.UP * (dimensions.y - 0.25) * 0.5, 0.065, dimensions.y - 0.25, Color("#8d9aa0"))
		for bracket in range(1, int(dimensions.y / 2.2) + 1):
			face_box(face + along * side * width * 0.415 + Vector3.UP * bracket * 2.2, normal,
				Vector3(0.18, 0.05, 0.16), Color("#5e6a70"), false)
	for strip in range(rng.randi_range(0, 2)):
		var x := rng.randf_range(-0.42, 0.42) * width
		var length := rng.randf_range(0.8, 2.4)
		var tilt := rng.randf_range(-0.25, 0.25)
		var center := face + along * x + Vector3.UP * rng.randf_range(0.6, dimensions.y - length * 0.5 - 0.4)
		var basis := Basis(normal, tilt) * Basis.looking_at(-normal, Vector3.UP)
		batch.add(Transform3D(basis.scaled_local(Vector3(0.13, length, 0.008)), center + normal * 0.012),
			Color("#b48448"), false)
	var prints := rng.randi_range(1, 2)
	for index in range(prints):
		var print_index: int = WALL_PRINTS[rng.randi_range(0, WALL_PRINTS.size() - 1)]
		for attempt in range(6):
			var slot_x: float = [-0.39, -0.13, 0.13, 0.39][rng.randi_range(0, 3)] * width
			var size := rng.randf_range(0.6, 1.0) * (1.0 - attempt * 0.08)
			var y := rng.randf_range(0.35, 1.25) if dimensions.y < 4.6 or rng.randf() < 0.6 else rng.randf_range(2.2, 3.9)
			var area := Rect2(slot_x - size * 0.5, y, size, size)
			if y + size > dimensions.y - 0.35 or absf(slot_x) + size * 0.5 > width * 0.45 or taken.any(func(r: Rect2) -> bool: return r.intersects(area)):
				continue
			taken.append(area)
			batch_decal(face + along * slot_x + Vector3.UP * (y + size * 0.5), normal, size, print_index, rng)
			break


## Facade area of a window centred `x` along the wall at height `y`, with room for the AC unit.
func window_rect(x: float, y: float, width: float) -> Rect2:
	return Rect2(x - width * 0.12, y - 0.85, width * 0.24, 1.25)


func window(center: Vector3, along: Vector3, normal: Vector3, width: float, rng: RandomNumberGenerator) -> void:
	var frame_color := Color("#e9cf9f").darkened(rng.randf_range(0.0, 0.2))
	face_box(center, normal, Vector3(width * 0.20, 0.69, 0.03), frame_color, true)
	var glass := Color("#3f4c52") if rng.randf() < 0.75 else Color("#5f7a80")
	face_box(center + Vector3.UP * 0.022, normal, Vector3(width * 0.16, 0.54, 0.006), glass, false, 0.03)
	face_box(center + Vector3.UP * 0.022, normal, Vector3(0.035, 0.54, 0.008), frame_color, false, 0.036)
	face_box(center + Vector3.UP * 0.05, normal, Vector3(width * 0.16, 0.03, 0.008), frame_color, false, 0.036)
	face_box(center - Vector3.UP * 0.31, normal, Vector3(width * 0.22, 0.05, 0.07), EDGE, true)
	if rng.randf() < 0.22:
		var unit := center - Vector3.UP * 0.62
		face_box(unit, normal, Vector3(0.62, 0.40, 0.34), Color("#d7d2c4"), true)
		face_box(unit, normal, Vector3(0.46, 0.28, 0.01), Color("#5d6466"), false, 0.34)


func door(bottom: Vector3, along: Vector3, normal: Vector3, rng: RandomNumberGenerator) -> void:
	var paint: Color = [Color("#6b4a35"), Color("#3f5d63"), Color("#7c3b32"), Color("#4b4f63")][rng.randi_range(0, 3)]
	face_box(bottom + Vector3.UP * 1.12, normal, Vector3(1.35, 2.24, 0.04), Color("#e3c695"), true)
	face_box(bottom + Vector3.UP * 1.05, normal, Vector3(1.08, 2.06, 0.02), paint, true, 0.04)
	face_box(bottom + Vector3.UP * 1.05 + along * 0.38, normal, Vector3(0.06, 0.16, 0.04), GOLD.darkened(0.2), false, 0.06)
	if rng.randf() < 0.65:
		var stripe: Color = [Color("#c95b4a"), Color("#4e9aa0"), Color("#d8b25a")][rng.randi_range(0, 2)]
		var center := bottom + Vector3.UP * 2.52 + normal * 0.42
		var awning := Basis.looking_at(-normal, Vector3.UP)
		awning = awning.rotated(awning.x, deg_to_rad(24))
		batch.add(Transform3D(awning.scaled_local(Vector3(1.7, 0.04, 0.95)), center), stripe, true)


## Box against a facade: `size` is (along the wall, height, out of the wall) and its back face sits
## `lift` metres in front of the wall.
func face_box(center: Vector3, normal: Vector3, size: Vector3, color: Color, textured: bool, lift := 0.0) -> void:
	var out := normal.normalized()
	var basis := Basis(Vector3.UP.cross(out), Vector3.UP, out)
	batch.add(Transform3D(basis.scaled_local(size), center + out * (lift + size.z * 0.5)), color, textured)


func batch_tube(center: Vector3, radius: float, height: float, color: Color) -> void:
	batch.add_kind(Transform3D(Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), center), color, ArenaBatch.Kind.TUBE)


func batch_decal(center: Vector3, normal: Vector3, size: float, index: int, rng: RandomNumberGenerator) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD
	var basis := Basis.looking_at(-normal, up)
	basis = basis.rotated(normal, rng.randf_range(-0.12, 0.12))
	batch.add_decal(Transform3D(basis.scaled_local(Vector3(size, size, 1.0)), center + normal * 0.03), index,
		rng.randf_range(0.82, 1.0))


## Rooftop clutter seen against the sky: taped boxes and a cardboard tube tank.
func roof_clutter(roof: Vector3, dimensions: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	for index in range(rng.randi_range(0, 2)):
		var size := Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(0.4, 0.9), rng.randf_range(0.6, 1.4))
		var spot := roof + Vector3(rng.randf_range(-1.8, 1.8), 0.055 + size.y * 0.5, rng.randf_range(-1.8, 1.8))
		var turn := Basis(Vector3.UP, rng.randf_range(0, TAU))
		var crate := Color("#c79a62").darkened(rng.randf_range(0.0, 0.25))
		batch.add(Transform3D(turn.scaled_local(size), spot), crate, true)
		batch.add(Transform3D(turn.scaled_local(Vector3(size.x * 0.22, 0.012, size.z + 0.01)), spot + Vector3.UP * size.y * 0.5),
			Color("#8a6236"), false)
	if rng.randf() < 0.35:
		var radius := rng.randf_range(0.45, 0.7)
		var tall := rng.randf_range(0.9, 1.5)
		var spot := roof + Vector3(rng.randf_range(-1.5, 1.5), 0.055 + tall * 0.5, rng.randf_range(-1.5, 1.5))
		batch_tube(spot, radius, tall, color.lightened(0.1))
		batch_tube(spot + Vector3.UP * (tall * 0.5 + 0.03), radius * 1.04, 0.06, EDGE)
		batch_tube(spot - Vector3.UP * (tall * 0.2), radius * 1.02, 0.05, Color("#b48448"))


## Lane control post: a ring on the floor (batched) plus a pole and a flag whose colour shows the owner.
func make_post(post: Dictionary) -> void:
	var point: Vector3 = post["point"]
	for side in [-1, 1]:
		mesh_box(self, point + Vector3(side * POST_RADIUS, 0.05, 0), Vector3(0.12, 0.02, POST_RADIUS * 2), GOLD, false)
		mesh_box(self, point + Vector3(0, 0.05, side * POST_RADIUS), Vector3(POST_RADIUS * 2, 0.02, 0.12), GOLD, false)
	var holder := Node3D.new()
	holder.position = point + Vector3(2.2, 0, 2.2)
	add_child(holder)
	var pole := MeshInstance3D.new()
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.12, 3.4, 0.12)
	pole.mesh = pole_mesh
	pole.position.y = 1.7
	pole.material_override = material(EDGE, false)
	holder.add_child(pole)
	var flag := MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(1.1, 0.7, 0.04)
	flag.mesh = flag_mesh
	flag.position = Vector3(0.6, 3.0, 0)
	var flag_material := StandardMaterial3D.new()
	flag_material.albedo_color = NEUTRAL
	flag.material_override = flag_material
	holder.add_child(flag)
	var label := sign_at(point + Vector3(0, 4.0, 0), "USTUN L%d" % (int(post["lane"]) + 1), GOLD, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	posts.append({"owner": -1, "progress": 0.0, "team": -1, "flag": flag_material})


func set_post_owner(index: int, team: int) -> void:
	var post := posts[index]
	post["owner"] = team
	post["progress"] = 0.0
	post["team"] = -1
	var flag: StandardMaterial3D = post["flag"]
	flag.albedo_color = NEUTRAL if team < 0 else TEAM[team]


## Post that keys a panel/bridge toggle index, or -1.
func key_post(index: int) -> int:
	if index < panels.size():
		return layout.gates[index].get("post", -1)
	return layout.bridges[index - panels.size()].get("post", -1)


## A team may fold a panel/bridge unless the enemy owns the post that keys it. team -1 skips the lock.
func can_toggle(index: int, team: int) -> bool:
	if team < 0:
		return true
	var key := key_post(index)
	if key < 0 or key >= posts.size():
		return true
	var owner: int = posts[key]["owner"]
	return owner < 0 or owner == team


func make_panel(point: Vector3, index: int, raised: bool, angle: float = 0.0) -> void:
	var holder := Node3D.new()
	holder.position = point
	holder.rotation.y = angle
	add_child(holder)
	var pivot := Node3D.new()
	holder.add_child(pivot)
	var body := StaticBody3D.new()
	make_cover(body, PANEL_COVER_COST)
	holder.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.5, 2.45, 0.19)
	collision.shape = shape
	collision.position.y = 1.23
	body.add_child(collision)
	var model := PANEL_MODEL.instantiate()
	pivot.add_child(model)
	mesh_box(holder, Vector3(0, 0.08, 0), Vector3(3.65, 0.15, 0.26), INK, false)
	for side in [-1, 1]:
		var post := holder.transform * Vector3(side * 2.38, 1.3, 0)
		var size := Vector3(1.26, 2.6, 0.3) if is_zero_approx(angle) else Vector3(0.3, 2.6, 1.26)
		filler(post, size)
	var label := sign_at(point + Vector3(0, 2.72, 0), "E  /  BUKLA %02d" % (index + 1), GOLD, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	label.outline_size = 8
	pivot.rotation.x = 0.0 if raised else -PI / 2
	collision.disabled = not raised
	if not raised:
		pivot.position.y = 0.115
	panels.append({"holder": holder, "pivot": pivot, "collision": collision, "raised": raised, "point": point,
		"normal": holder.global_basis.z, "body": body})
	layout.set_gate_open(index, not raised)


func nearby_panel(player_position: Vector3, forward: Vector3) -> int:
	var best := -1
	var best_distance := NEAR_FOLD_RANGE
	for index in range(panels.size() + bridges.size()):
		var is_bridge := index >= panels.size()
		var target: Vector3
		if is_bridge:
			var bridge = bridges[index - panels.size()]
			target = bridge.position + Vector3.UP * FoldBridge.HEIGHT
		else:
			target = panels[index]["point"]
		var offset := target - player_position
		if is_bridge and (bridges[index - panels.size()].moving or absf(offset.y) > 1.3):
			continue
		offset.y = 0
		var distance := offset.length()
		if distance >= best_distance:
			continue
		if distance >= 1.4 and offset.normalized().dot(forward) <= 0.45:
			continue
		best = index
		best_distance = distance
	return best


func panel_action(index: int) -> String:
	if index >= panels.size():
		return "Ko‘prikni ko‘tarish" if bridges[index - panels.size()].open else "Ko‘prikni tushirish"
	return "Yo‘lni ochish" if panels[index]["raised"] else "Pana tiklash"


func toggle_panel(index: int, actors: Array, team := -1) -> String:
	if not can_toggle(index, team):
		return PANEL_LOCKED
	if index >= panels.size():
		return bridges[index - panels.size()].toggle(actors)
	var panel := panels[index]
	var holder: Node3D = panel["holder"]
	if not panel["raised"]:
		for actor in actors:
			var offset: Vector3 = holder.to_local(actor.global_position)
			if actor.alive and absf(offset.x) < 2.12 and offset.z > -2.85 and offset.z < 0.48:
				return PANEL_BUSY
	var raised: bool = not panel["raised"]
	panel["raised"] = raised
	var pivot: Node3D = panel["pivot"]
	var collision: CollisionShape3D = panel["collision"]
	collision.set_deferred("disabled", not raised)
	layout.set_gate_open.call_deferred(index, not raised)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(pivot, "rotation:x", 0.0 if raised else -PI / 2, 0.26)
	tween.tween_property(pivot, "position:y", 0.0 if raised else 0.115, 0.26)
	panel["animation"] = tween
	return "Pana tiklandi" if raised else "Yo‘l ochildi"


func reset_round() -> void:
	for index in range(panels.size()):
		var panel := panels[index]
		var animation: Tween = panel.get("animation")
		if is_instance_valid(animation):
			animation.kill()
		panel["raised"] = true
		panel["pivot"].rotation.x = 0.0
		panel["pivot"].position.y = 0.0
		panel["collision"].disabled = false
		layout.set_gate_open(index, false)
	for bridge in bridges:
		bridge.reset_round()
	for index in range(posts.size()):
		set_post_owner(index, -1)
	for prop in props:
		var body: RigidBody3D = prop["body"]
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.transform = prop["transform"]
		PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, prop["transform"])
		body.sleeping = true


## Thin cardboard that water can pierce. It still blocks movement and sight (layer 1).
static func make_cover(body: CollisionObject3D, cost: float) -> void:
	body.collision_layer = 1 | COVER_LAYER
	body.set_meta("cover_cost", cost)


func sign_at(point: Vector3, title: String, color: Color, angle: float) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position = point
	label.rotation.y = angle
	label.font_size = 62
	label.pixel_size = 0.009
	label.modulate = color
	label.outline_modulate = INK
	label.shaded = false
	add_child(label)
	return label


func solid_box(point: Vector3, size: Vector3, color: Color) -> void:
	if batch and size.x >= 2.1 and size.y >= 2.35 and size.z >= 1.1:
		batch.add_occluder(point, size)
	var body := StaticBody3D.new()
	body.position = point
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	mesh_box(body, Vector3.ZERO, size, color, true)


func mesh_box(parent: Node3D, point: Vector3, size: Vector3, color: Color, textured: bool) -> MeshInstance3D:
	if batch:
		var local := Transform3D(Basis.from_scale(size), point)
		batch.add(global_transform.affine_inverse() * parent.global_transform * local, color, textured)
		return null
	var instance := MeshInstance3D.new()
	instance.mesh = unit_box
	instance.scale = size
	instance.material_override = material(color, textured)
	instance.position = point
	parent.add_child(instance)
	return instance


func material(color: Color, textured: bool) -> Material:
	var key := color.to_html() + str(textured)
	if not materials.has(key):
		if textured:
			var paper := board_material(maxi(texture_level, 1), color, false, true)
			paper.set_meta("tint", color)
			apply_board_level(paper)
			materials[key] = paper
		else:
			var flat := StandardMaterial3D.new()
			flat.albedo_color = color
			flat.roughness = 0.89
			materials[key] = flat
	return materials[key]


## Cardboard ShaderMaterial for `level` 1 (albedo only) or 2 (with normal maps).
func board_material(level: int, color: Color, instance: bool, edges: bool) -> ShaderMaterial:
	var paper := ShaderMaterial.new()
	paper.shader = BOARD_SHADERS[clampi(level, 1, 2) - 1]
	paper.set_shader_parameter("tint", color)
	paper.set_shader_parameter("instance_tint", instance)
	paper.set_shader_parameter("cut_edges", edges)
	paper.set_shader_parameter("board_albedo", BOARD_ALBEDO)
	paper.set_shader_parameter("street_albedo", STREET_ALBEDO)
	paper.set_shader_parameter("board_normal", BOARD_NORMAL)
	paper.set_shader_parameter("street_normal", STREET_NORMAL)
	return paper


## Per-node cardboard (actors, panels, props) follows the texture setting; level 0 keeps the
## albedo shader but with a flat (white) board so it reads like the old plain colour.
func apply_board_level(paper: ShaderMaterial) -> void:
	paper.shader = BOARD_SHADERS[1 if texture_level == 2 else 0]
	paper.set_shader_parameter("board_albedo", BOARD_ALBEDO if texture_level > 0 else null)
	paper.set_shader_parameter("street_albedo", STREET_ALBEDO if texture_level > 0 else null)
	paper.set_shader_parameter("gain", 1.25 if texture_level > 0 else 1.0)


## Shared material of the actors' bodies (vertex-coloured merged boxes, no cut edges).
func body_material() -> ShaderMaterial:
	if not materials.has("body"):
		var paper := board_material(maxi(texture_level, 1), Color.WHITE, true, false)
		paper.set_shader_parameter("weathering", 0.0)
		paper.set_meta("tint", Color.WHITE)
		apply_board_level(paper)
		materials["body"] = paper
	return materials["body"]


## A single decal quad (not batched), e.g. the face printed on an actor's head.
func decal_quad(parent: Node3D, index: int, point: Vector3, size: Vector2, rotation_y := 0.0) -> MeshInstance3D:
	var key := "decal_%d" % index
	if not materials.has(key):
		var ink := ShaderMaterial.new()
		ink.shader = DECAL_SHADER
		ink.set_shader_parameter("atlas", DECAL_ATLAS)
		ink.set_shader_parameter("cell", float(index))
		materials[key] = ink
	var mesh := QuadMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = materials[key]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = point
	instance.rotation.y = rotation_y
	parent.add_child(instance)
	return instance
