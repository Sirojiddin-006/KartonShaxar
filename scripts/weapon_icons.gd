extends RefCounted
## Ballpoint-pen drawings of every catalogue item and the kill-feed marks, from one texture
## (assets/ui/weapon_icons.png, built by tools/textures/build_weapon_icons.py; keep the layout in
## step). The ink is white, so callers tint it: blue pen on paper, team colours in the feed.

const Workshop := preload("res://scripts/workshop.gd")
const ATLAS := preload("res://assets/ui/weapon_icons.png")
const CELL := Vector2(256, 128)
const COLUMNS := 4
const MARK_ROW := 640.0
const MARK_SIZE := 128.0
## Bold set (thick outline, hatched fill) for small sizes: kill feed and HUD slots.
const BOLD_CELL := Vector2(128, 64)
const BOLD_COLUMNS := 8
const BOLD_ROW := 768.0
## The workshop currency, a pen-drawn coin with a water drop.
const TOKEN := Rect2(0, 960, 64, 64)
## Marks in atlas order.
enum Mark { HEAD, WALL, SMOKE, BLIND, AIR, NOSCOPE, FALL, ASSIST }
## Ballpoint blue for drawings on paper.
const PEN := Color("#2b4a9a")

static var titles: Dictionary = {}


static func item_region(index: int, bold := false) -> Rect2:
	if bold:
		return Rect2(Vector2(index % BOLD_COLUMNS, index / BOLD_COLUMNS) * BOLD_CELL + Vector2(0, BOLD_ROW), BOLD_CELL)
	return Rect2(Vector2(index % COLUMNS, index / COLUMNS) * CELL, CELL)


## Draws item `index` as large as fits in `rect`, centred, keeping its 2:1 cell shape. Use `bold`
## below about 60 px of height.
static func draw_item(canvas: CanvasItem, index: int, rect: Rect2, tint := PEN, bold := false) -> void:
	if index < 0 or index > Workshop.KNIFE_INDEX:
		return
	var scale := minf(rect.size.x / CELL.x, rect.size.y / CELL.y)
	var size := CELL * scale
	canvas.draw_texture_rect_region(ATLAS, Rect2(rect.get_center() - size * 0.5, size), item_region(index, bold), tint)


## Armour in pen strokes (not in the atlas): the vest with its corrugation lines and tape, or the
## box helmet with its brim. `rect` is a square; `width` the stroke in pixels.
const VEST_LINES := [
	[Vector2(0.28, 0.08), Vector2(0.42, 0.08), Vector2(0.5, 0.3), Vector2(0.58, 0.08), Vector2(0.72, 0.08),
		Vector2(0.75, 0.33), Vector2(0.87, 0.41), Vector2(0.87, 0.92), Vector2(0.13, 0.92), Vector2(0.13, 0.41),
		Vector2(0.25, 0.33), Vector2(0.28, 0.08)],
	[Vector2(0.19, 0.56), Vector2(0.81, 0.56)],
	[Vector2(0.19, 0.73), Vector2(0.81, 0.73)],
	[Vector2(0.5, 0.32), Vector2(0.5, 0.92)],
]
const HELMET_LINES := [
	[Vector2(0.17, 0.7), Vector2(0.21, 0.3), Vector2(0.31, 0.19), Vector2(0.69, 0.19), Vector2(0.79, 0.3),
		Vector2(0.83, 0.7)],
	[Vector2(0.06, 0.7), Vector2(0.94, 0.7), Vector2(0.9, 0.8), Vector2(0.1, 0.8), Vector2(0.06, 0.7)],
	[Vector2(0.5, 0.19), Vector2(0.5, 0.7)],
	[Vector2(0.27, 0.45), Vector2(0.37, 0.35)],
	[Vector2(0.63, 0.35), Vector2(0.73, 0.45)],
]


static func draw_armor(canvas: CanvasItem, is_vest: bool, rect: Rect2, tint := PEN, width := 2.0) -> void:
	var side := minf(rect.size.x, rect.size.y)
	var origin := rect.get_center() - Vector2(side, side) * 0.5
	for line in (VEST_LINES if is_vest else HELMET_LINES):
		var points := PackedVector2Array()
		for point in line:
			points.append(origin + point * side)
		canvas.draw_polyline(points, tint, width, true)


static func draw_token(canvas: CanvasItem, rect: Rect2, tint := PEN) -> void:
	canvas.draw_texture_rect_region(ATLAS, rect, TOKEN, tint)


static func draw_mark(canvas: CanvasItem, mark: Mark, rect: Rect2, tint := PEN) -> void:
	canvas.draw_texture_rect_region(ATLAS, rect, Rect2(mark * MARK_SIZE, MARK_ROW, MARK_SIZE, MARK_SIZE), tint)


## Catalogue index for a weapon title as the kill feed stores it, or -1.
static func index_for_title(title: String) -> int:
	if titles.is_empty():
		for index in range(Workshop.KNIFE_INDEX + 1):
			titles[String(Workshop.item_at(index)["title"])] = index
		titles["Granata"] = Workshop.FIRST_UTILITY
	return titles.get(title, -1)
