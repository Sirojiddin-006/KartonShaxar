extends RefCounted
## Paper pieces for the whole interface: every panel, card, button and prompt is a 9-slice of
## assets/ui/paper_atlas.png (built by tools/textures/build_ui_paper.py; keep REGIONS in step).
## One texture for everything, so the canvas renderer batches all pieces of a frame together.
## Text on paper uses the INK colours below (dark on light paper), not the old HUD colours.

const ATLAS := preload("res://assets/ui/paper_atlas.png")

enum Style { SHEET, KRAFT, NOTEBOOK, LABEL, TORN, TICKET, NOTE, CRUMPLE, TAPE, BOOKMARK, STAMP, BUTTON,
	TORN_NEWS, TORN_LINED, STRIP, PIN }

## [atlas rect, 9-slice margin, inset]: the inset is how far the paper edge (plus its shadow) sits
## inside the region, so `panel(rect)` puts the visible paper on `rect`.
const REGIONS := {
	Style.SHEET: [Rect2(0, 0, 320, 320), 34.0, 12.0],
	Style.KRAFT: [Rect2(320, 0, 320, 320), 30.0, 11.0],
	Style.NOTEBOOK: [Rect2(640, 0, 384, 384), 80.0, 10.0],
	Style.LABEL: [Rect2(0, 320, 384, 96), 26.0, 10.0],
	Style.TORN: [Rect2(0, 416, 384, 96), 28.0, 9.0],
	Style.TICKET: [Rect2(384, 320, 256, 128), 50.0, 10.0],
	Style.NOTE: [Rect2(384, 448, 128, 128), 40.0, 8.0],
	Style.CRUMPLE: [Rect2(512, 448, 128, 128), 20.0, 8.0],
	Style.TAPE: [Rect2(0, 512, 192, 48), 14.0, 8.0],
	Style.BOOKMARK: [Rect2(192, 512, 128, 48), 16.0, 6.0],
	Style.STAMP: [Rect2(912, 384, 96, 96), 0.0, 0.0],
	Style.BUTTON: [Rect2(640, 384, 256, 80), 22.0, 9.0],
	Style.TORN_NEWS: [Rect2(0, 576, 384, 96), 28.0, 9.0],
	Style.TORN_LINED: [Rect2(0, 672, 384, 96), 28.0, 9.0],
	Style.STRIP: [Rect2(0, 768, 256, 32), 12.0, 8.0],
	Style.PIN: [Rect2(256, 768, 48, 48), 0.0, 0.0],
}
## Scraps a small notice can be torn from; `torn_for` picks one per text so it stays put.
const TORN_KINDS := [Style.TORN, Style.TORN_LINED, Style.TORN_NEWS]
const HAND_FONT_PATH := "res://assets/fonts/PatrickHand-Regular.ttf"
## Browsers have no system fonts: the web build writes numbers and the arrows/stars with this.
const WEB_MONO_PATH := "res://assets/fonts/DejaVuSansMono.ttf"

static var hand: Font

## Handwriting for everything written on paper (Patrick Hand, OFL: assets/fonts/OFL.txt). Glyphs it
## lacks (arrows, stars) fall back to DejaVu Sans.
static func hand_font() -> Font:
	if hand == null:
		var file: FontFile = (load(HAND_FONT_PATH) as FontFile).duplicate()
		var fallback: Font = load(WEB_MONO_PATH) if OS.has_feature("web") else SystemFont.new()
		if fallback is SystemFont:
			fallback.font_names = PackedStringArray(["DejaVu Sans", "sans-serif"])
		file.fallbacks = [fallback]
		hand = file
	return hand


## Ink on paper.
const INK := Color("#2a2420")
const INK_SOFT := Color("#6e6255")
const INK_FAINT := Color("#a49684")
const TEAL := Color("#0f7068")
const RED := Color("#ad3b2b")
const OCHRE := Color("#8c5a08")
const BLUE := Color("#2c5f9c")
## Paper tints (modulate on the white pieces: notes, bookmarks, buttons).
const NOTE_YELLOW := Color("#ffe98a")
const NOTE_MINT := Color("#9ff0dd")
const NOTE_CORAL := Color("#ffb3a4")
const NOTE_BLUE := Color("#b7d8ff")
const PAPER_GREY := Color("#d9d3c6")
const HIGHLIGHT := Color("#ffe06b")


## Draws `style` so that its paper covers `rect` (9-slice; corners keep their size).
static func panel(canvas: CanvasItem, rect: Rect2, style: Style, tint := Color.WHITE) -> void:
	var info: Array = REGIONS[style]
	var source: Rect2 = info[0]
	var margin: float = info[1]
	var outer := rect.grow(info[2])
	# Small pieces: shrink the corners so they never overlap.
	var ms := minf(margin, minf(outer.size.x, outer.size.y) * 0.5)
	if margin <= 0.0:
		canvas.draw_texture_rect_region(ATLAS, outer, source, tint)
		return
	var sx := [source.position.x, source.position.x + margin, source.end.x - margin, source.end.x]
	var sy := [source.position.y, source.position.y + margin, source.end.y - margin, source.end.y]
	var dx := [outer.position.x, outer.position.x + ms, outer.end.x - ms, outer.end.x]
	var dy := [outer.position.y, outer.position.y + ms, outer.end.y - ms, outer.end.y]
	for row in range(3):
		for column in range(3):
			var destination := Rect2(dx[column], dy[row], dx[column + 1] - dx[column], dy[row + 1] - dy[row])
			if destination.size.x <= 0.0 or destination.size.y <= 0.0:
				continue
			canvas.draw_texture_rect_region(ATLAS, destination,
				Rect2(sx[column], sy[row], sx[column + 1] - sx[column], sy[row + 1] - sy[row]), tint)


## Same as `panel`, but the middle of the piece repeats instead of stretching (ruled pages keep
## their line spacing at any size). Costs more rectangles: for menus, not the in-round HUD.
static func panel_tiled(canvas: CanvasItem, rect: Rect2, style: Style, tint := Color.WHITE) -> void:
	var info: Array = REGIONS[style]
	var source: Rect2 = info[0]
	var margin: float = info[1]
	var outer := rect.grow(info[2])
	var columns := spans(source.position.x, source.size.x, outer.position.x, outer.size.x, margin)
	var rows := spans(source.position.y, source.size.y, outer.position.y, outer.size.y, margin)
	for row in rows:
		for column in columns:
			canvas.draw_texture_rect_region(ATLAS, Rect2(column[2], row[2], column[1], row[1]),
				Rect2(column[0], row[0], column[1], row[1]), tint)


## [source start, length, destination start] runs along one axis: margin, repeated middle, margin.
static func spans(source_start: float, source_size: float, start: float, size: float, margin: float) -> Array:
	var result := [[source_start, margin, start]]
	var middle := source_size - margin * 2.0
	var at := margin
	while at < size - margin - 0.5:
		var length := minf(middle, size - margin - at)
		result.append([source_start + margin, length, start + at])
		at += length
	result.append([source_start + source_size - margin, margin, start + size - margin])
	return result


## A strip of tape centred on `at`, `length` pixels long, turned by `angle` radians.
static func tape(canvas: CanvasItem, at: Vector2, length: float, angle := 0.0) -> void:
	canvas.draw_set_transform(at, angle, Vector2.ONE)
	panel(canvas, Rect2(-length / 2, -9, length, 18), Style.TAPE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Rubber-stamp ring of `radius` in `color` ink.
static func stamp(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var scale := radius / 40.0
	canvas.draw_texture_rect_region(ATLAS, Rect2(center - Vector2(48, 48) * scale, Vector2(96, 96) * scale),
		REGIONS[Style.STAMP][0], color)


## Crease lines over `rect` (a knocked-out sticker, a used item).
static func crumple(canvas: CanvasItem, rect: Rect2, strength := 1.0) -> void:
	panel(canvas, rect, Style.CRUMPLE, Color(1, 1, 1, strength))


## A sticky note slightly turned: draws in note space and returns nothing; callers draw on top
## with `begin_tilt`/`end_tilt` so the content turns with the paper.
static func begin_tilt(canvas: CanvasItem, center: Vector2, angle: float) -> void:
	canvas.draw_set_transform(center, angle, Vector2.ONE)


static func end_tilt(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func torn_for(key: int) -> Style:
	return TORN_KINDS[absi(key) % TORN_KINDS.size()]


## Stable small tilt (radians) for a piece identified by `key`, so it does not jitter per frame.
static func tilt_for(key: int, amount := 0.035) -> float:
	var hashed := (key * 2654435761) & 0xffff
	return (float(hashed) / 65535.0 - 0.5) * 2.0 * amount
