extends RefCounted
## Profile pictures for the sticky notes in the top bar and the scoreboard. Each actor gets a small
## blocky portrait of a cardboard-box head in its team colour, with eyes, brows, mouth and flaps
## picked from a hash of its name, so the picture stays the same every match. The player's own
## picture is user://avatar.png when that file exists (any size; it is scaled to SIZE).
## Pictures are built once into ImageTextures and cached: no per-frame cost.

const SIZE := 64
const USER_PICTURE := "user://avatar.png"
const BACKGROUNDS := [Color("#f4e3c1"), Color("#dfe9d8"), Color("#e8dcef"), Color("#f6d9cc"), Color("#d8e6ef"), Color("#efe8c8")]
const TEAM_BOX := [Color("#55c9b6"), Color("#e9846f")]

## All portraits live in one sheet texture (SHEET_SLOTS of SIZE×SIZE) and are handed out as
## AtlasTextures, so the HUD draws every picture of a frame from one texture and keeps batching.
const SHEET_COLUMNS := 8
const SHEET_SLOTS := 32

static var cache: Dictionary = {}
static var sheet_image: Image
static var sheet: ImageTexture


static func texture_for(actor) -> Texture2D:
	var key := "%s|%d|%s" % [actor.display_name, actor.team, str(actor.is_player)]
	if cache.has(key):
		return cache[key]
	var picture: Image = null
	if actor.is_player and FileAccess.file_exists(USER_PICTURE):
		picture = Image.load_from_file(ProjectSettings.globalize_path(USER_PICTURE))
		if picture != null and not picture.is_empty():
			picture.convert(Image.FORMAT_RGBA8)
			picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		else:
			picture = null
	if picture == null:
		picture = portrait(actor.display_name, actor.team)
	var texture: Texture2D
	var slot := cache.size()
	if slot < SHEET_SLOTS:
		if sheet_image == null:
			sheet_image = Image.create(SIZE * SHEET_COLUMNS, SIZE * (SHEET_SLOTS / SHEET_COLUMNS), false, Image.FORMAT_RGBA8)
		var corner := Vector2i(slot % SHEET_COLUMNS, slot / SHEET_COLUMNS) * SIZE
		sheet_image.blit_rect(picture, Rect2i(0, 0, SIZE, SIZE), corner)
		# Built once per new face (a match start), never per frame.
		if sheet == null:
			sheet = ImageTexture.create_from_image(sheet_image)
		else:
			sheet.update(sheet_image)
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(corner, Vector2(SIZE, SIZE))
		texture = atlas
	else:
		texture = ImageTexture.create_from_image(picture)
	cache[key] = texture
	return texture


static func portrait(name: String, team: int) -> Image:
	var seed_value := hash(name) & 0x7fffffff
	var pick := func(count: int, salt: int) -> int:
		return ((seed_value >> salt) ^ (seed_value * (salt + 7))) % count
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(BACKGROUNDS[pick.call(BACKGROUNDS.size(), 3)])
	# Corrugation stripes in the background, like the board behind a photo booth.
	for x in range(0, SIZE, 6):
		image.fill_rect(Rect2i(x, 0, 2, SIZE), Color(BACKGROUNDS[pick.call(BACKGROUNDS.size(), 3)].darkened(0.06)))
	var box: Color = TEAM_BOX[team].darkened(0.08 * pick.call(3, 5))
	# Shoulders, head box with a darker lower rim, open flaps on top.
	image.fill_rect(Rect2i(8, 52, 48, 12), TEAM_BOX[team].darkened(0.3))
	image.fill_rect(Rect2i(26, 46, 12, 8), Color("#d8b98c"))
	image.fill_rect(Rect2i(13, 16, 38, 32), box)
	image.fill_rect(Rect2i(13, 44, 38, 4), box.darkened(0.2))
	image.fill_rect(Rect2i(13, 16, 38, 2), box.lightened(0.25))
	var flap: int = pick.call(3, 7)
	if flap == 0:
		image.fill_rect(Rect2i(7, 10, 14, 4), box.lightened(0.12))
		image.fill_rect(Rect2i(43, 10, 14, 4), box.lightened(0.12))
	elif flap == 1:
		image.fill_rect(Rect2i(10, 6, 4, 12), box.lightened(0.12))
		image.fill_rect(Rect2i(50, 6, 4, 12), box.lightened(0.12))
	else:
		image.fill_rect(Rect2i(16, 11, 32, 5), box.lightened(0.12))
	# Tape across the head on some boxes.
	if pick.call(4, 9) == 0:
		image.fill_rect(Rect2i(28, 16, 7, 32), Color("#c9a46a"))
	var ink := Color("#1d1a18")
	var eyes: int = pick.call(4, 11)
	var eye_height: int = [5, 3, 6, 4][eyes]
	for side in [21, 37]:
		image.fill_rect(Rect2i(side, 27, 6, eye_height), ink)
		if eyes == 2:
			image.fill_rect(Rect2i(side + 1, 28, 2, 2), Color.WHITE)
	var brows: int = pick.call(3, 13)
	if brows == 0:
		image.fill_rect(Rect2i(20, 23, 8, 2), ink)
		image.fill_rect(Rect2i(36, 23, 8, 2), ink)
	elif brows == 1:
		for step in range(4):
			image.fill_rect(Rect2i(20 + step * 2, 21 + step, 2, 2), ink)
			image.fill_rect(Rect2i(42 - step * 2, 21 + step, 2, 2), ink)
	var mouth: int = pick.call(4, 15)
	match mouth:
		0:
			image.fill_rect(Rect2i(26, 38, 12, 2), ink)
		1:
			image.fill_rect(Rect2i(26, 39, 12, 2), ink)
			image.fill_rect(Rect2i(24, 37, 2, 2), ink)
			image.fill_rect(Rect2i(38, 37, 2, 2), ink)
		2:
			image.fill_rect(Rect2i(28, 36, 8, 6), ink)
			image.fill_rect(Rect2i(30, 40, 4, 2), Color("#c4544a"))
		_:
			image.fill_rect(Rect2i(25, 38, 4, 2), ink)
			image.fill_rect(Rect2i(29, 40, 6, 2), ink)
			image.fill_rect(Rect2i(35, 38, 4, 2), ink)
	return image
