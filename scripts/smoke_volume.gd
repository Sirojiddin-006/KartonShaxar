extends Node3D
## Volumetric smoke: a flood fill of CELL-sized voxels from the burst point that flows around walls,
## cover and closed panels (layers 1|8) and into doorways and lanes. Each voxel is one puff of a
## MultiMesh, so it works on the gl_compatibility renderer.
## Drops flying through it carve a short-lived tunnel (carve); grenades clear a sphere (clear_sphere).
## Cleared voxels refill after their timer. Vision checks count dense voxels along a segment.

const CELL := 0.75
const CAPACITY := 640
const MAX_RADIUS := 5.6
const MAX_HEIGHT := 3.0
## A sight line through this many dense voxels is blocked (about 1.5 m of smoke).
const BLOCK_CELLS := 2
const GROW_TIME := 1.1
const FADE_TIME := 1.4
const START_RADIUS := 1.9
const REFILL_TIME := 0.3
const HOLE_RADIUS := 0.5
const HOLE_TIME := 1.0
const COLOR := Color("#687673")
const NEIGHBOURS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0),
	Vector3i(0, -1, 0)]

var origin := Vector3.ZERO
var lifetime := 9.0
var age := 0.0
var cells: Dictionary = {}
var centers := PackedVector3Array()
var depths := PackedFloat32Array()
var clear_until := PackedFloat32Array()
var sizes := PackedFloat32Array()
var mesh: MultiMeshInstance3D


## Fills the voxels reachable from `point` (world space) without crossing solid geometry.
func fill(point: Vector3, space: PhysicsDirectSpaceState3D, duration: float) -> void:
	lifetime = duration
	origin = point
	var start := Vector3i(roundi(point.x / CELL), maxi(roundi((point.y - CELL * 0.5) / CELL), 0), roundi(point.z / CELL))
	# Also seed the voxel above, so a can resting on a crate edge still finds air.
	var queue: Array[Vector3i] = [start, start + Vector3i(0, 1, 0)]
	var seen := {start: 0, start + Vector3i(0, 1, 0): 0}
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = 1 | 8
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(start)
	var head := 0
	while head < queue.size() and centers.size() < CAPACITY:
		var cell := queue[head]
		head += 1
		var center := cell_center(cell)
		query.position = center
		if not space.intersect_point(query, 1).is_empty():
			continue
		cells[cell] = centers.size()
		centers.append(center)
		# Round cloud in the open, but voxels reached around corners count their longer path.
		depths.append(maxf(center.distance_to(point), float(seen[cell]) * CELL * 0.72))
		clear_until.append(-1.0)
		sizes.append(rng.randf_range(0.46, 0.6))
		for offset: Vector3i in NEIGHBOURS:
			var next: Vector3i = cell + offset
			if seen.has(next):
				continue
			var next_center := cell_center(next)
			if next_center.y < 0.0 or next_center.y > MAX_HEIGHT or Vector2(next_center.x - point.x, next_center.z - point.z).length() > MAX_RADIUS:
				continue
			seen[next] = int(seen[cell]) + 1
			queue.append(next)
	build_mesh()
	refresh()


static func cell_center(cell: Vector3i) -> Vector3:
	return Vector3(cell.x * CELL, cell.y * CELL + CELL * 0.5, cell.z * CELL)


## How far from the burst (in BFS metres) the cloud reaches right now.
func reach() -> float:
	var grown := lerpf(START_RADIUS, MAX_RADIUS + CELL * 3.0, smoothstep(0.0, GROW_TIME, age))
	var left := lifetime - age
	if left < FADE_TIME:
		grown *= clampf(left / FADE_TIME, 0.0, 1.0)
	return grown


func alive() -> bool:
	return age < lifetime


## 0..1 thickness of voxel `index` (0 = empty or carved).
func density(index: int) -> float:
	if depths[index] > reach():
		return 0.0
	var cleared := clear_until[index]
	if cleared < 0.0:
		return 1.0
	return smoothstep(cleared, cleared + REFILL_TIME, age)


func dense_at(point: Vector3) -> bool:
	var cell := Vector3i(roundi(point.x / CELL), floori(point.y / CELL), roundi(point.z / CELL))
	return cells.has(cell) and density(cells[cell]) > 0.5


## True when the segment passes through BLOCK_CELLS or more dense voxels.
func obscures(from: Vector3, to: Vector3) -> bool:
	if not alive():
		return false
	if from == to:
		return dense_at(from)
	var nearest := Geometry3D.get_closest_point_to_segment(origin, from, to)
	if nearest.distance_to(origin) > MAX_RADIUS + MAX_HEIGHT:
		return false
	var length := from.distance_to(to)
	var steps := int(ceil(length / (CELL * 0.5)))
	var counted := {}
	for index in range(steps + 1):
		var point := from.lerp(to, float(index) / steps)
		var cell := Vector3i(roundi(point.x / CELL), floori(point.y / CELL), roundi(point.z / CELL))
		if counted.has(cell) or not cells.has(cell):
			continue
		if density(cells[cell]) > 0.5:
			counted[cell] = true
			if counted.size() >= BLOCK_CELLS:
				return true
	return false


## Opens a tunnel of HOLE_RADIUS around the segment for `duration` seconds. Returns true if it cut any.
func carve(from: Vector3, to: Vector3, radius := HOLE_RADIUS, duration := HOLE_TIME) -> bool:
	if not alive():
		return false
	var nearest := Geometry3D.get_closest_point_to_segment(origin, from, to)
	if nearest.distance_to(origin) > MAX_RADIUS + MAX_HEIGHT:
		return false
	var cut := false
	var limit := (radius + CELL * 0.5) * (radius + CELL * 0.5)
	var span := ceili((radius + CELL * 0.5) / CELL)
	var steps := maxi(int(ceil(from.distance_to(to) / CELL)), 1)
	var visited := {}
	for step_index in range(steps + 1):
		var point := from.lerp(to, float(step_index) / steps)
		var base := Vector3i(roundi(point.x / CELL), floori(point.y / CELL), roundi(point.z / CELL))
		for x in range(-span, span + 1):
			for y in range(-span, span + 1):
				for z in range(-span, span + 1):
					var cell := base + Vector3i(x, y, z)
					if visited.has(cell) or not cells.has(cell):
						continue
					visited[cell] = true
					var index: int = cells[cell]
					var center := centers[index]
					if Geometry3D.get_closest_point_to_segment(center, from, to).distance_squared_to(center) <= limit:
						if density(index) > 0.0:
							cut = true
						clear_until[index] = maxf(clear_until[index], age + duration)
	return cut


## Grenade blast: empties every voxel within `radius` of `point` for `duration` seconds.
func clear_sphere(point: Vector3, radius: float, duration: float) -> void:
	for index in range(centers.size()):
		if centers[index].distance_to(point) <= radius:
			clear_until[index] = maxf(clear_until[index], age + duration)


func step(delta: float) -> void:
	age += delta
	refresh()


func build_mesh() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	sphere.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = sphere
	multimesh.instance_count = centers.size()
	for index in range(centers.size()):
		multimesh.set_instance_color(index, COLOR.lightened(float(index % 4) * 0.045))
	mesh = MultiMeshInstance3D.new()
	mesh.multimesh = multimesh
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


## Scales every puff by its density (carved or not-yet-reached voxels shrink to nothing).
func refresh() -> void:
	if mesh == null:
		return
	var multimesh := mesh.multimesh
	for index in range(centers.size()):
		var scale := sizes[index] * density(index)
		var basis := Basis.from_scale(Vector3.ONE * maxf(scale, 0.001))
		multimesh.set_instance_transform(index, Transform3D(basis, centers[index] - global_position))
