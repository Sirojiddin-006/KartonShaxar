extends RefCounted

const StreetLayout := preload("res://scripts/street_layout.gd")
const INK := Color("#19242b")
const STREET := Color("#28373c")
const WALL := Color("#947958")
const MINT := Color("#86e6d0")
const MARJON := Color("#d98777")
const CRAWL := Color("#a1b8ef")
const SIGNAL := Color("#ffd16a")
const SITE := Color("#5fb8ff")
const COVER := Color("#6d5a45")


# Project XZ onto the same right and backward axes used by player movement.
# `focus` is the world XZ point at the rect centre and `span` the metres shown across.
static func project(rect: Rect2, point: Vector2, heading: float, focus := Vector2.ZERO, span := 66.0) -> Vector2:
	var right := Vector2(cos(heading), -sin(heading))
	var back := Vector2(sin(heading), cos(heading))
	var local := point - focus
	return rect.get_center() + Vector2(local.dot(right), local.dot(back)) * (minf(rect.size.x, rect.size.y) / span)


static func rectangle(canvas: Control, rect: Rect2, world: Rect2, heading: float, color: Color,
		focus := Vector2.ZERO, span := 66.0) -> void:
	var corners := PackedVector2Array([
		project(rect, world.position, heading, focus, span),
		project(rect, Vector2(world.end.x, world.position.y), heading, focus, span),
		project(rect, world.end, heading, focus, span),
		project(rect, Vector2(world.position.x, world.end.y), heading, focus, span),
	])
	for corner in corners:
		if not rect.grow(2).has_point(corner):
			return
	canvas.draw_colored_polygon(corners, color)


static func line(canvas: Control, rect: Rect2, first: Vector2, second: Vector2,
		heading: float, color: Color, width: float, focus := Vector2.ZERO, span := 66.0) -> void:
	var a := project(rect, first, heading, focus, span)
	var b := project(rect, second, heading, focus, span)
	if rect.has_point(a) and rect.has_point(b):
		canvas.draw_line(a, b, color, width)


static func dot(canvas: Control, rect: Rect2, point: Vector2, heading: float, radius: float, color: Color,
		focus := Vector2.ZERO, span := 66.0) -> void:
	var at := project(rect, point, heading, focus, span)
	if rect.has_point(at):
		canvas.draw_circle(at, radius, color)


static func draw_layout(canvas: Control, rect: Rect2, layout, open_gates: Array[bool], open_bridges: Array[bool],
		heading: float = PI, focus := Vector2.ZERO, span := 132.0, defending := -1, posts: Array = []) -> void:
	canvas.draw_rect(rect, INK)
	var cell := StreetLayout.CELL
	for j in range(StreetLayout.NZ):
		for i in range(StreetLayout.NX):
			var at := Vector2i(i, j)
			var center := StreetLayout.world(at)
			var area := Rect2(center.x - cell * 0.5, center.z - cell * 0.5, cell, cell)
			var kind: int = layout.kind(at)
			var color := WALL
			match kind:
				StreetLayout.Cell.BASE:
					color = Color(MINT if j < StreetLayout.MID else MARJON, 0.35)
				StreetLayout.Cell.CRAWL:
					color = WALL.darkened(0.2)
				StreetLayout.Cell.WALL:
					color = WALL
				_:
					color = STREET
			rectangle(canvas, rect, area, heading, color, focus, span)
			if kind == StreetLayout.Cell.CRAWL:
				line(canvas, rect, Vector2(area.position.x, center.z), Vector2(area.end.x, center.z), heading,
					CRAWL, 2.0, focus, span)
	for site in layout.sites:
		if defending >= 0 and site["team"] != defending:
			continue
		var center: Vector3 = site["center"]
		rectangle(canvas, rect, Rect2(center.x - 3.6, center.z - 3.6, 7.2, 7.2), heading, Color(SITE, 0.45), focus, span)
	rectangle(canvas, rect, Rect2(-3.85, -3.43, 7.7, 6.86), heading, Color(SIGNAL, 0.56), focus, span)
	for index in range(layout.gates.size()):
		var gate: Dictionary = layout.gates[index]
		var point: Vector3 = gate["point"]
		var open: bool = index < open_gates.size() and open_gates[index]
		line(canvas, rect, Vector2(point.x, point.z - 1.75), Vector2(point.x, point.z + 1.75), heading,
			MINT if open else SIGNAL, 2.1 if open else 3.1, focus, span)
	for index in range(layout.bridges.size()):
		var bridge: Dictionary = layout.bridges[index]
		var center: Vector3 = bridge["center"]
		var open: bool = index < open_bridges.size() and open_bridges[index]
		line(canvas, rect, Vector2(center.x - 5.2, center.z), Vector2(center.x + 5.2, center.z), heading,
			Color(MINT, 0.55), 2, focus, span)
		line(canvas, rect, Vector2(center.x - 1.9, center.z), Vector2(center.x + 1.9, center.z), heading,
			MINT if open else SIGNAL, 3, focus, span)
	# Lane posts: [point, owner] pairs, coloured by owner (grey while neutral).
	for post in posts:
		var point: Vector3 = post[0]
		var owner: int = post[1]
		dot(canvas, rect, Vector2(point.x, point.z), heading, 4.5, INK, focus, span)
		dot(canvas, rect, Vector2(point.x, point.z), heading, 3.4,
			MINT if owner == 0 else MARJON if owner == 1 else Color("#d9d2c3"), focus, span)
	canvas.draw_rect(rect, Color("#52625f"), false, 1)


static func draw_team(canvas: Control, rect: Rect2, player, actors: Array, heading: float,
		focus := Vector2.ZERO, span := 66.0) -> void:
	for actor in actors:
		if not actor.alive or actor == player or actor.team != player.team:
			continue
		var point := Vector2(actor.position.x, actor.position.z)
		dot(canvas, rect, point, heading, 3.1, INK, focus, span)
		dot(canvas, rect, point, heading, 2.1, MINT, focus, span)
	if not player.alive:
		return
	var center := project(rect, Vector2(player.position.x, player.position.z), heading, focus, span)
	canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -6),
		center + Vector2(4.5, 4), center + Vector2(-4.5, 4)]), Color("#fff3d3"))
