extends RefCounted
## Seed → cell grid → 2–3 winding lanes → connectors → objectives → validation.
## Pure data (no scene nodes), so the HUD can preview maps and tests can scan many seeds.
## The map is point-symmetric: cell (i, j) mirrors (NX-1-i, NZ-1-j), so both teams get the same
## routes. Team 0 starts in the south (negative Z), team 1 in the north.

const VERSION := 2
const CELL := 6.0
## Ramp foot waypoints sit this far from a bridge's centre (FoldBridge.RAMP_FOOT 5.2 plus a step).
const RAMP_FOOT_POINT := 5.6
const NX := 15
const NZ := 21
const MID := 10
const MAX_ATTEMPTS := 12
const FALLBACK_SEED := 27019

enum Cell {WALL, STREET, BASE, PLAZA, CONNECTOR, CRAWL, GATE, BRIDGE, SITE}
enum Link {STREET, GATE, CRAWL, BRIDGE}

const LINK_NAMES := ["ko‘cha", "panel", "tunnel", "ko‘prik"]
const PREFIXES := ["Qog‘oz", "Karton", "Bukma", "Yelim", "Tasma", "Qatlam", "Sim", "Qirra", "Ho‘l", "Nam"]
const SUFFIXES := ["guzar", "mahalla", "dahasi", "bozor", "chorsu", "qo‘rg‘on", "kvartal", "ko‘cha"]
const GATE_HALF_WIDTH := 1.75
const CRAWL_HALF_WIDTH := 0.92

var seed_value := 0
var attempt := 0
var used_fallback := false
var title := ""
var signature := ""
var lane_count := 0
var cells := PackedByteArray()
var lane_of := PackedInt32Array()
var links: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var crawls: Array[Dictionary] = []
var bridges: Array[Dictionary] = []
var cover: Array[Dictionary] = []
var sites: Array[Dictionary] = []
var heights := PackedFloat32Array()
var spawns: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var waypoints := AStar3D.new()
var point_ids := PackedInt64Array()
var goals: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array()]
var site_goals: Array[PackedInt64Array] = []
## Lane control posts on the middle row: {lane, cell, point}. Each gate/bridge stores the index of
## the post that keys it in its "post" field.
var posts: Array[Dictionary] = []
var revision := 0
## Bridge ramp foot waypoint -> the cell point under that ramp (arena.route_to_waypoint skips the latter).
var ramp_feet := {}
var with_feet := false
var problems: Array[String] = []
var rng := RandomNumberGenerator.new()


func _init(map_seed: int) -> void:
	seed_value = map_seed
	for index in range(MAX_ATTEMPTS):
		attempt = index
		generate(map_seed, index)
		if validate():
			add_ramp_feet()
			return
	used_fallback = true
	attempt = 0
	generate(FALLBACK_SEED, 0)
	validate()
	add_ramp_feet()


## The ramp foot points join the graph only after validation: validating with them would pick a
## different map for a few seeds than older builds (clients rebuild the map from the seed).
func add_ramp_feet() -> void:
	with_feet = true
	build_graph()


# ---- grid helpers ---------------------------------------------------------------

static func world(cell: Vector2i) -> Vector3:
	return Vector3((cell.x - (NX - 1) * 0.5) * CELL, 0.0, (cell.y - (NZ - 1) * 0.5) * CELL)


static func cell_at(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / CELL + (NX - 1) * 0.5), roundi(point.z / CELL + (NZ - 1) * 0.5))


static func mirror(cell: Vector2i) -> Vector2i:
	return Vector2i(NX - 1 - cell.x, NZ - 1 - cell.y)


static func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < NX and cell.y < NZ


static func half_size() -> Vector2:
	return Vector2(NX * CELL * 0.5, NZ * CELL * 0.5)


func kind(cell: Vector2i) -> int:
	return cells[cell.y * NX + cell.x] if inside(cell) else Cell.WALL


func is_open(cell: Vector2i) -> bool:
	return kind(cell) != Cell.WALL


func set_cell(cell: Vector2i, value: int, lane := -1) -> void:
	# Write the cell and its mirror. Never downgrade special cells back to plain street.
	for target in [cell, mirror(cell)]:
		var index: int = target.y * NX + target.x
		var current := cells[index]
		if current == Cell.WALL or value != Cell.STREET:
			cells[index] = value
		if lane >= 0 and lane_of[index] < 0:
			lane_of[index] = lane if target == cell else lane_count - 1 - lane


func is_crawl(point: Vector3) -> bool:
	return kind(cell_at(point)) == Cell.CRAWL


# ---- generation -------------------------------------------------------------------

func generate(map_seed: int, try_index: int) -> void:
	rng.seed = hash([map_seed, VERSION, try_index])
	cells = PackedByteArray()
	cells.resize(NX * NZ)
	lane_of = PackedInt32Array()
	lane_of.resize(NX * NZ)
	lane_of.fill(-1)
	links.clear()
	gates.clear()
	crawls.clear()
	bridges.clear()
	cover.clear()
	sites.clear()
	problems.clear()
	lane_count = 3 if rng.randf() < 0.6 else 2
	carve_bases()
	var lane_cells := carve_lanes()
	carve_center()
	carve_yards(lane_cells)
	carve_links(lane_cells)
	carve_sites(lane_cells)
	place_cover()
	pick_heights()
	place_spawns()
	build_graph()
	signature = make_signature()
	title = "%s %s · %d yo‘lak · #%s" % [PREFIXES[posmod(hash(signature), PREFIXES.size())],
		SUFFIXES[posmod(hash(signature + "s"), SUFFIXES.size())], lane_count, signature.left(4).to_upper()]


func carve_bases() -> void:
	for j in range(2):
		for i in range(2, NX - 2):
			set_cell(Vector2i(i, j), Cell.BASE)


## Constrained random walk per lane in the south half; the mirror builds the north half.
func carve_lanes() -> Array[Array]:
	var bands: Array = [[1, 3], [6, 8], [11, 13]] if lane_count == 3 else [[1, 5], [9, 13]]
	var side_end := rng.randi_range(1, 3) if lane_count == 3 else rng.randi_range(2, 5)
	var ends: Array = [side_end, 7, NX - 1 - side_end] if lane_count == 3 else [side_end, NX - 1 - side_end]
	var result: Array[Array] = []
	for lane in range(lane_count):
		var low: int = bands[lane][0]
		var high: int = bands[lane][1]
		var column := rng.randi_range(maxi(low, 2), mini(high, NX - 3))
		var path: Array = []
		for j in range(2, MID + 1):
			set_cell(Vector2i(column, j), Cell.STREET, lane)
			path.append(Vector2i(column, j))
			if j == MID:
				break
			var remaining := MID - j
			var needed: int = ends[lane] - column
			var step := 0
			if absi(needed) >= remaining:
				step = signi(needed) * (absi(needed) - remaining + 1)
			else:
				var roll := rng.randf()
				if roll < 0.24:
					step = -1
				elif roll < 0.48:
					step = 1
				elif roll < 0.56:
					step = 2 if rng.randf() < 0.5 else -2
			var target := clampi(column + step, low, high)
			while column != target:
				column += signi(target - column)
				set_cell(Vector2i(column, j), Cell.STREET, lane)
				path.append(Vector2i(column, j))
		result.append(path)
	return result


func carve_center() -> void:
	for j in range(MID - 1, MID + 2):
		for i in range(6, 9):
			set_cell(Vector2i(i, j), Cell.PLAZA)
	if lane_count == 2:
		for i in range(1, NX - 1):
			if i <= 6 or i >= 8:
				var cell := Vector2i(i, MID)
				if is_between_lane_ends(i):
					set_cell(cell, Cell.STREET)


func is_between_lane_ends(i: int) -> bool:
	var ends: Array[int] = []
	for column in range(NX):
		if kind(Vector2i(column, MID)) != Cell.WALL and lane_of[MID * NX + column] >= 0:
			ends.append(column)
	return not ends.is_empty() and i >= ends.min() and i <= ends.max()


## Small courtyards widen some lane cells into 2×2 yards.
func carve_yards(lane_cells: Array[Array]) -> void:
	for count in range(rng.randi_range(1, 3)):
		var lane: Array = lane_cells[rng.randi_range(0, lane_cells.size() - 1)]
		var cell: Vector2i = lane[rng.randi_range(1, lane.size() - 3)]
		var dx := 1 if rng.randf() < 0.5 else -1
		for offset in [Vector2i(dx, 0), Vector2i(0, 1), Vector2i(dx, 1)]:
			var target: Vector2i = cell + offset
			if target.x >= 1 and target.x <= NX - 2 and target.y >= 3 and target.y < MID - 1:
				set_cell(target, Cell.PLAZA)


func carve_links(lane_cells: Array[Array]) -> void:
	for pair in range(lane_count - 1):
		var used_rows: Array[int] = []
		var count := rng.randi_range(1, 2) + (1 if lane_count == 2 else 0)
		for index in range(count):
			var j := rng.randi_range(3, MID - 2)
			if used_rows.any(func(row: int) -> bool: return absi(row - j) < 2):
				continue
			var left := lane_column(lane_cells[pair], j, true)
			var right := lane_column(lane_cells[pair + 1], j, false)
			if right - left < 2:
				continue
			used_rows.append(j)
			carve_link(Vector2i(left, j), Vector2i(right, j))


func lane_column(lane: Array, j: int, rightmost: bool) -> int:
	var best := -1
	for cell: Vector2i in lane:
		if cell.y == j and (best < 0 or (cell.x > best if rightmost else cell.x < best)):
			best = cell.x
	return best


func carve_link(from: Vector2i, to: Vector2i) -> void:
	var gap := to.x - from.x - 1
	var roll := rng.randf()
	var link_type := Link.STREET
	if roll < 0.28:
		link_type = Link.GATE
	elif roll < 0.5:
		link_type = Link.CRAWL
	elif roll < 0.74 and gap >= 2:
		link_type = Link.BRIDGE
	var gap_cells: Array[Vector2i] = []
	for i in range(from.x + 1, to.x):
		gap_cells.append(Vector2i(i, from.y))
	# Never put a special connector into an already open cell (yard, other lane).
	for cell in gap_cells:
		if is_open(cell) and link_type != Link.STREET:
			link_type = Link.STREET
	match link_type:
		Link.STREET:
			for cell in gap_cells:
				set_cell(cell, Cell.CONNECTOR)
		Link.GATE:
			for cell in gap_cells:
				set_cell(cell, Cell.CONNECTOR)
			var gate_cell := gap_cells[gap_cells.size() / 2]
			set_cell(gate_cell, Cell.GATE)
			var before := gate_cell - Vector2i(1, 0)
			for pair in [[before, gate_cell], [mirror(gate_cell), mirror(before)]]:
				gates.append({"cells": pair, "point": (world(pair[0]) + world(pair[1])) * 0.5, "angle": PI / 2})
		Link.CRAWL:
			var crawl_cell := gap_cells[gap_cells.size() / 2]
			for cell in gap_cells:
				set_cell(cell, Cell.CRAWL if cell == crawl_cell else Cell.CONNECTOR)
			for target in [crawl_cell, mirror(crawl_cell)]:
				crawls.append({"cell": target, "point": world(target)})
		Link.BRIDGE:
			var first := (gap_cells.size() - 2) / 2
			for index in range(gap_cells.size()):
				var on_bridge := index == first or index == first + 1
				set_cell(gap_cells[index], Cell.BRIDGE if on_bridge else Cell.CONNECTOR)
			gap_cells = [gap_cells[first], gap_cells[first + 1]]
			var center := (world(gap_cells[0]) + world(gap_cells[1])) * 0.5
			bridges.append({"cells": [gap_cells[0], gap_cells[1]], "center": center, "angle": PI / 2})
			bridges.append({"cells": [mirror(gap_cells[1]), mirror(gap_cells[0])], "center": -center, "angle": -PI / 2})
	links.append({"type": link_type, "from": from, "to": to})


## Two objective sites on the outer lanes of each half; the mode uses the defenders' pair.
func carve_sites(lane_cells: Array[Array]) -> void:
	var outer := [0, lane_count - 1]
	var names := ["A", "B"]
	for index in range(2):
		var lane: Array = lane_cells[outer[index]]
		var candidates: Array[Vector2i] = []
		for cell: Vector2i in lane:
			if cell.y >= 4 and cell.y <= 6:
				candidates.append(cell)
		var cell: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		var dx := 1 if cell.x < NX / 2 else -1
		var block: Array[Vector2i] = [cell, cell + Vector2i(dx, 0), cell + Vector2i(0, 1), cell + Vector2i(dx, 1)]
		var center := Vector3.ZERO
		for target in block:
			set_cell(target, Cell.SITE)
			center += world(target) / 4.0
		sites.append({"name": names[index], "team": 0, "center": center, "cells": block})
		var mirrored: Array[Vector2i] = []
		for target in block:
			mirrored.append(mirror(target))
		sites.append({"name": names[index], "team": 1, "center": -center, "cells": mirrored})


func place_cover() -> void:
	for j in range(2, MID + 1):
		for i in range(NX):
			var cell := Vector2i(i, j)
			var value := kind(cell)
			if value not in [Cell.STREET, Cell.PLAZA, Cell.CONNECTOR, Cell.SITE]:
				continue
			if j == MID and i >= 6 and i <= 8:
				continue
			if rng.randf() > (0.5 if value == Cell.SITE else 0.3):
				continue
			var corner := Vector2(1 if rng.randf() < 0.5 else -1, 1 if rng.randf() < 0.5 else -1)
			var wall := rng.randf() < 0.35
			var size := Vector3(rng.randf_range(1.1, 1.5), rng.randf_range(0.9, 1.35), rng.randf_range(1.1, 1.5))
			if wall:
				size = Vector3(1.4, rng.randf_range(1.0, 1.25), 0.32) if rng.randf() < 0.5 else Vector3(0.32, 1.1, 1.4)
			var offset := Vector3(corner.x * 1.95, 0, corner.y * 1.95)
			var crate := {"position": world(cell) + offset, "size": size, "cost": 30.0 if wall else 42.0,
				"wall": wall}
			cover.append(crate)
			cover.append({"position": world(mirror(cell)) - offset, "size": size, "cost": crate["cost"], "wall": wall})


func pick_heights() -> void:
	heights = PackedFloat32Array()
	heights.resize(NX * NZ)
	for j in range(NZ):
		for i in range(NX):
			var cell := Vector2i(i, j)
			var other := mirror(cell)
			if j > other.y or (j == other.y and i > other.x):
				continue
			var height := rng.randf_range(4.2, 11.5)
			heights[j * NX + i] = height
			heights[other.y * NX + other.x] = height


func place_spawns() -> void:
	spawns = [PackedVector3Array(), PackedVector3Array()]
	for slot in range(5):
		var point := world(Vector2i(7, 0)) + Vector3((slot - 2) * 2.1, 0.04, 2.0 + (slot % 2) * 1.6)
		spawns[0].append(point)
		spawns[1].append(Vector3(-point.x, 0.04, -point.z))


func make_signature() -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(cells)
	var extra := PackedStringArray()
	for link in links:
		extra.append("%d:%s:%s" % [link["type"], link["from"], link["to"]])
	for site in sites:
		extra.append(str(site["cells"]))
	context.update(",".join(extra).to_utf8_buffer())
	return context.finish().hex_encode().left(12)


# ---- waypoint graph -----------------------------------------------------------------

func build_graph() -> void:
	waypoints = AStar3D.new()
	ramp_feet.clear()
	waypoints.reserve_space(NX * NZ + 64)
	point_ids = PackedInt64Array()
	point_ids.resize(NX * NZ)
	point_ids.fill(-1)
	for j in range(NZ):
		for i in range(NX):
			var cell := Vector2i(i, j)
			if is_open(cell):
				var id := waypoints.get_available_point_id()
				waypoints.add_point(id, world(cell))
				point_ids[j * NX + i] = id
	for j in range(NZ):
		for i in range(NX):
			var cell := Vector2i(i, j)
			if not is_open(cell):
				continue
			for step in [Vector2i(1, 0), Vector2i(0, 1)]:
				var next: Vector2i = cell + step
				if is_open(next) and passable(cell, next):
					waypoints.connect_points(point_ids[j * NX + i], point_at_cell(next))
	for gate in gates:
		gate["approach"] = point_at_cell(gate["cells"][0])
		gate["exit"] = point_at_cell(gate["cells"][1])
	for bridge in bridges:
		var ends: Array = bridge["cells"]
		var center: Vector3 = bridge["center"]
		var axis := (world(ends[1]) - world(ends[0])).normalized()
		var top_a := waypoints.get_available_point_id()
		waypoints.add_point(top_a, center - axis * 2.08 + Vector3.UP * 2.12)
		var top_b := waypoints.get_available_point_id()
		waypoints.add_point(top_b, center + axis * 2.08 + Vector3.UP * 2.12)
		# The ramps run past the end cells' centres (a bridge spans the border of two cells), so a cell's
		# point lies on its ramp, 1.5 m up: from a side street it is a wall. Each ramp gets its own point
		# on the ground just past its foot, and the climb goes cell -> foot -> deck.
		var feet: Array[int] = [-1, -1]
		for side in range(2 if with_feet else 0):
			var foot := waypoints.get_available_point_id()
			waypoints.add_point(foot, center + (world(ends[side]) - center).normalized() * RAMP_FOOT_POINT)
			waypoints.connect_points(point_at_cell(ends[side]), foot)
			waypoints.connect_points(foot, top_a if side == 0 else top_b)
			ramp_feet[foot] = point_at_cell(ends[side])
			feet[side] = foot
		if not with_feet:
			waypoints.connect_points(point_at_cell(ends[0]), top_a)
			waypoints.connect_points(point_at_cell(ends[1]), top_b)
		bridge["top_a"] = top_a
		bridge["top_b"] = top_b
		bridge["foot_a"] = feet[0]
		bridge["foot_b"] = feet[1]
	goals = [PackedInt64Array(), PackedInt64Array()]
	for team in range(2):
		var side := -1.0 if team == 0 else 1.0
		for slot in range(5):
			goals[team].append(add_goal(Vector3((slot - 2) * 1.6, 0, side * (1.2 + (slot % 2) * 1.0))))
	site_goals.clear()
	for site in sites:
		var cluster := PackedInt64Array()
		var center: Vector3 = site["center"]
		for slot in range(5):
			var angle := TAU * slot / 5.0
			cluster.append(add_goal(center + Vector3(cos(angle), 0, sin(angle)) * 1.8))
		site_goals.append(cluster)
	place_posts()


## One post per side lane where it crosses the middle row (the middle lane of a 3-lane map ends in
## the centre plaza, so it gets none). MID mirrors onto itself, so the posts come in mirrored pairs.
func place_posts() -> void:
	posts.clear()
	# West lane(s) pick a cell; the east twin is its mirror, so the pair is exactly symmetric.
	for lane in range(lane_count / 2):
		for i in range(NX):
			var cell := Vector2i(i, MID)
			if is_open(cell) and lane_of[MID * NX + i] == lane and absi(i - 7) > 1:
				var twin := mirror(cell)
				posts.append({"lane": lane, "cell": cell, "point": world(cell)})
				posts.append({"lane": lane_count - 1 - lane, "cell": twin, "point": world(twin)})
				break
	for list in [gates, bridges]:
		for item in list:
			var point: Vector3 = item["point"] if item.has("point") else item["center"]
			var best := -1
			var best_distance := INF
			for index in range(posts.size()):
				var distance: float = point.distance_to(posts[index]["point"])
				if distance < best_distance:
					best = index
					best_distance = distance
			item["post"] = best


## Walking length of the shortest route between two waypoints (INF when there is none).
func path_length(from_id: int, to_id: int) -> float:
	var path := waypoints.get_point_path(from_id, to_id)
	if path.is_empty():
		return INF
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return length


## Route length with gate/bridge `index` (bridges after gates) forced open or closed, without
## touching `revision`: the graph is restored before returning.
func measure_toggled(index: int, open: bool, from_id: int, to_id: int) -> float:
	var a: int
	var b: int
	if index < gates.size():
		a = gates[index]["approach"]
		b = gates[index]["exit"]
	else:
		a = bridges[index - gates.size()]["top_a"]
		b = bridges[index - gates.size()]["top_b"]
	var was := waypoints.are_points_connected(a, b)
	if open and not was:
		waypoints.connect_points(a, b)
	elif not open and was:
		waypoints.disconnect_points(a, b)
	var length := path_length(from_id, to_id)
	if was and not waypoints.are_points_connected(a, b):
		waypoints.connect_points(a, b)
	elif not was and waypoints.are_points_connected(a, b):
		waypoints.disconnect_points(a, b)
	return length


func passable(cell: Vector2i, next: Vector2i) -> bool:
	var a := kind(cell)
	var b := kind(next)
	# The bridge wall sits between its two cells; crossing is via the deck only. Checked by the
	# link's cells, not the cell kind: a site carved later can overwrite one end's kind.
	for bridge in bridges:
		if cell in bridge["cells"] and next in bridge["cells"]:
			return false
	# Gates block travel across their own cell edge (closed by default).
	for gate in gates:
		if cell in gate["cells"] and next in gate["cells"]:
			return false
	# Crawl tunnels run along X only.
	if (a == Cell.CRAWL or b == Cell.CRAWL) and cell.y != next.y:
		return false
	return true


func add_goal(point: Vector3) -> int:
	var id := waypoints.get_available_point_id()
	waypoints.add_point(id, point)
	waypoints.connect_points(id, nearest_point(point))
	return id


func point_at_cell(cell: Vector2i) -> int:
	return point_ids[cell.y * NX + cell.x] if inside(cell) else -1


## Nearest walkable grid point; looks at neighbours when standing on a wall cell edge.
func nearest_point(point: Vector3) -> int:
	var cell := cell_at(point)
	var direct := point_at_cell(cell)
	if direct >= 0:
		return direct
	var best := -1
	var best_distance := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var id := point_at_cell(cell + Vector2i(dx, dy))
			if id < 0:
				continue
			var distance := waypoints.get_point_position(id).distance_squared_to(point)
			if distance < best_distance:
				best = id
				best_distance = distance
	return best if best >= 0 else waypoints.get_closest_point(point)


func set_gate_open(index: int, open: bool) -> void:
	var gate := gates[index]
	var approach: int = gate["approach"]
	var exit: int = gate["exit"]
	if waypoints.are_points_connected(approach, exit) == open:
		return
	if open:
		waypoints.connect_points(approach, exit)
	else:
		waypoints.disconnect_points(approach, exit)
	revision += 1


func set_bridge_open(index: int, open: bool) -> void:
	var bridge := bridges[index]
	var top_a: int = bridge["top_a"]
	var top_b: int = bridge["top_b"]
	if waypoints.are_points_connected(top_a, top_b) == open:
		return
	if open:
		waypoints.connect_points(top_a, top_b)
	else:
		waypoints.disconnect_points(top_a, top_b)
	revision += 1


# ---- validation ----------------------------------------------------------------------

func validate() -> bool:
	problems.clear()
	var base := point_at_cell(Vector2i(7, 1))
	if base < 0:
		problems.append("no base")
		return false
	var targets := {"markaz": nearest_point(Vector3.ZERO)}
	for site in sites:
		if site["team"] == 0:
			targets["sayt " + site["name"]] = nearest_point(site["center"])
	var enemy_base := point_at_cell(Vector2i(7, NZ - 2))
	for target_name in targets:
		# Attackers come from the north base towards the south sites, and both reach the centre.
		var start := enemy_base if target_name != "markaz" else base
		if disjoint_paths(start, targets[target_name]) < 2:
			problems.append("%s: ikki mustaqil yo‘l yo‘q" % target_name)
	if spawns_see_each_other():
		problems.append("spawnlar bir-birini ko‘radi")
	build_graph()
	return problems.is_empty()


## Counts edge-disjoint shortest paths (up to 3) by removing each found path's edges.
func disjoint_paths(from: int, to: int) -> int:
	var count := 0
	for round_index in range(3):
		var path := waypoints.get_id_path(from, to)
		if path.is_empty():
			break
		count += 1
		for index in range(1, path.size()):
			waypoints.disconnect_points(path[index - 1], path[index])
	build_graph()
	return count


func spawns_see_each_other() -> bool:
	for from in spawns[0]:
		for to in spawns[1]:
			if line_open(Vector3(from), Vector3(to)):
				return true
	return false


func line_open(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to))
	for index in range(steps + 1):
		if not is_open(cell_at(from.lerp(to, float(index) / steps))):
			return false
	return true


func balance() -> float:
	var times: Array[float] = []
	for team in range(2):
		var path := waypoints.get_point_path(nearest_point(spawns[team][2]), nearest_point(Vector3.ZERO))
		var length := 0.0
		for index in range(1, path.size()):
			length += path[index - 1].distance_to(path[index])
		times.append(length)
	return absf(times[0] - times[1]) / maxf(times[0], times[1])
