extends Control

const StreetLayout := preload("res://scripts/street_layout.gd")
const TacticalMap := preload("res://scripts/tactical_map.gd")
const BotBrain := preload("res://scripts/bot_brain.gd")
const Workshop := preload("res://scripts/workshop.gd")
const Throwable := preload("res://scripts/throwable.gd")
const HudPanels := preload("res://scripts/hud_panels.gd")
const Paper := preload("res://scripts/paper.gd")
const Avatar := preload("res://scripts/avatar.gd")
const WeaponIcons := preload("res://scripts/weapon_icons.gd")
const MENU_WIDTH := 400.0
const MENU_HEIGHT := 560.0
## The menu is a ruled notebook page: one item per rule. Rules are MENU_ROW apart, the first one
## MENU_RULE_TOP below the page top (they come from the NOTEBOOK atlas piece, keep in step).
const MENU_ROW := 32.0
const MENU_RULE_TOP := 100.0
const MENU_FIRST_ROW := MENU_RULE_TOP + MENU_ROW * 3 - 24.0
const MENU_MARGIN := 60.0
const WORKSHOP_CLOSE := -2
## Seal-kit button in the shop (core mode); far below the tab codes (FIRST_SHOP_TAB - category).
const WORKSHOP_KIT := -20
const WORKSHOP_VEST := -21
const WORKSHOP_HELMET := -22
const FIRST_SHOP_TAB := -3
const REPLAY_MAP := -2
const CLOSE_MAP_PICKER := -3
const MINIMAP_SPAN := 58.0
const MAP_PICKER_SIZE := Vector2(832, 473)
## Workshop (CS-style buy menu): category columns of item cards on the left, the figure holding
## the hovered item on the right. The board shrinks to the screen (interface scale).
const SHOP_MAX := Vector2(1220, 620)
const PREVIEW_WIDTH := 300.0
const ShopPreview := preload("res://scripts/shop_preview.gd")
const CREAM := Color("#faf0da")
const MUTED := Color("#bfc6b9")
const GOLD := Color("#ffc96b")
const MINT := Color("#6deddb")
const CORAL := Color("#ff826e")
const BLACK := Color("#161e25")
const TINT := Color("#182129ef")
## Ink on paper (every text surface is a paper piece, see paper.gd).
const INK := Paper.INK
const INK_SOFT := Paper.INK_SOFT
const INK_FAINT := Paper.INK_FAINT
const TEAL := Paper.TEAL
const RED := Paper.RED
const OCHRE := Paper.OCHRE
const BLUE := Paper.BLUE
## Light ink for text written on kraft board.
const CHALK := Color("#fff4dc")
const STICKER := Vector2(40, 50)
const STICKER_STEP := 44.0

var game
## Handwriting: everything on paper is written by hand; numbers and key names stay typewritten.
var display_font: Font = Paper.hand_font()
var mono_font: Font = load(Paper.WEB_MONO_PATH) if OS.has_feature("web") else SystemFont.new()
var map_previews: Array[StreetLayout] = []
## 3D figure for the workshop; null in headless runs.
var preview: ShopPreview
## Largest damage, fire rate and magazine in the catalogue, for the workshop's stat bars.
var stat_peaks := Vector3.ZERO
## Armour points seen last frame and when each piece last lost points (msec), for the hit flash.
var armor_seen := Vector2i.ZERO
var armor_hit_at := Vector2i(-100000, -100000)
## Set by draw_score when the core-mode prompt block is on screen (the fold/pickup prompt then waits).
var core_prompt := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The pen icons are drawn well below their atlas size (kill feed): sample their mipmaps.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if mono_font is SystemFont:
		mono_font.font_names = PackedStringArray(["IBM Plex Mono", "DejaVu Sans Mono", "monospace"])
	for seed_value in game.MAP_SEEDS:
		map_previews.append(StreetLayout.new(seed_value))
	if DisplayServer.get_name() != "headless":
		preview = ShopPreview.new()
		add_child(preview)
	for index in range(Workshop.FIRST_UTILITY):
		var item: Dictionary = Workshop.STOCK[index]
		stat_peaks = stat_peaks.max(Vector3(item["damage"] * item.get("drops", 1), 1.0 / item["interval"], item["capacity"]))


## Recent frame deltas for the FPS strip's frame times.
var frame_times := PackedFloat32Array()


func _process(delta: float) -> void:
	frame_times.append(delta)
	if frame_times.size() > 120:
		frame_times.remove_at(0)
	if preview != null:
		if game.workshop_open and not game.settings_open:
			preview.show_item(game, workshop_focus(), delta)
		else:
			preview.idle()
	queue_redraw()


## The item the workshop shows on the right: the hovered card, else the equipped item.
func workshop_focus() -> int:
	var pointer := workshop_option_at(get_viewport().get_mouse_position())
	return pointer if pointer >= 0 and pointer < Workshop.FIRST_UTILITY + 4 else game.workshop.equipped


func _draw() -> void:
	draw_screen()
	if game.settings_open:
		return
	var right := get_viewport_rect().size.x - 12.0
	if game.online():
		right = draw_ping(right)
	if game.preferences.video["show_fps"]:
		draw_fps(right)


## Online: the round trip to the server on a small strip in the top right corner. Returns the
## strip's left edge (the FPS strip goes beside it).
func draw_ping(right: float) -> float:
	var ping: int = game.net.shown_ping()
	var label := "%d ms" % ping if ping >= 0 else "… ms"
	var color := INK_SOFT
	if ping >= 0:
		color = TEAL if ping < 80 else (OCHRE if ping < 160 else RED)
	var width := mono_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 30.0
	var rect := Rect2(Vector2(right - width, 10), Vector2(width, 20))
	Paper.panel(self, rect, Paper.Style.STRIP, Color("#fbf6ea"))
	draw_circle(rect.position + Vector2(11, 10), 3.5, color)
	text(label, rect.position + Vector2(20, 15), 12, color if ping >= 160 else INK, true)
	return rect.position.x - 10.0


## Frames per second (Grafika → "FPS ko‘rsatish", F6; on by default on phones). Mode 2 adds the
## mean frame time and the slowest frame of the last ~2 seconds (the stutter a mean hides).
func draw_fps(right: float) -> void:
	var fps := roundi(Engine.get_frames_per_second())
	var label := "%d FPS" % fps
	if int(game.preferences.video["show_fps"]) == 2 and not frame_times.is_empty():
		var total := 0.0
		var worst := 0.0
		for time in frame_times:
			total += time
			worst = maxf(worst, time)
		label += " · %.1f ms · eng sekin %.0f ms" % [total * 1000.0 / frame_times.size(), worst * 1000.0]
	var width := mono_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18.0
	var rect := Rect2(Vector2(right - width, 10), Vector2(width, 20))
	Paper.panel(self, rect, Paper.Style.STRIP, Color("#fbf6ea"))
	text(label, rect.position + Vector2(9, 15), 12, INK if fps >= 45 else (OCHRE if fps >= 28 else RED), true)


## Touch screen controls are on screen (they replace the slot list and the key hints).
func touch_layout() -> bool:
	return game.touch != null and game.touch.shown()


func draw_screen() -> void:
	if not is_instance_valid(game.player) or game.player.camera == null:
		return
	if game.touch != null and game.touch.editing:
		return  # the touch layout editor covers the screen
	var screen := get_viewport_rect().size
	if game.settings_open:
		return
	if game.map_picker_open:
		draw_map_picker(screen)
		return
	if game.workshop_open:
		draw_workshop(screen)
		return
	if not game.running or game.menu_open:
		draw_menu(screen)
		return
	var center := screen / 2
	if game.player.alive:
		var eye: Vector3 = game.player.camera.global_position
		if game.smoke_between(eye, eye):
			draw_rect(Rect2(Vector2.ZERO, screen), Color(Throwable.SMOKE_COLOR, 0.97))
		if game.player.flash_in > 0.0:
			var opacity := minf(game.player.flash_in * 1.5, 0.95)
			draw_rect(Rect2(Vector2.ZERO, screen), Color("#fff4de", opacity))
		if game.player.scoped():
			draw_scope(screen, center)
		else:
			draw_crosshair(center)
		if game.player.hit_flash > 0.0:
			var danger := Color(CORAL, game.player.hit_flash * 0.5)
			draw_rect(Rect2(Vector2.ZERO, screen), danger, false, 10.0)
		HudPanels.draw_damage_marks(self, center)
	else:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(BLACK, 0.18))
		HudPanels.draw_spectate_bar(self, screen)
	HudPanels.draw_kill_feed(self, screen)

	draw_score(screen)
	if game.show_tactical_map:
		draw_tactical_map()
	# While spectating, the spectate bar shows the followed teammate; the player's own HP and slots are hidden.
	if game.player.alive:
		var base := Vector2(27, screen.y - 79)
		Paper.panel(self, Rect2(base, Vector2(190, 50)), Paper.Style.LABEL)
		text("QOG‘OZ ZAXIRASI", base + Vector2(14, 18), 11, INK_SOFT, true)
		if game.player.crouching:
			tag("ENGASHGAN", base + Vector2(52, -16), 11, BLUE)
		text("%03d" % game.player.hp, base + Vector2(14, 41), 23, INK if game.player.hp > 30 else RED)
		draw_rect(Rect2(base + Vector2(74, 32), Vector2(99, 6)), Paper.PAPER_GREY)
		draw_rect(Rect2(base + Vector2(74, 32), Vector2(game.player.hp * 0.99, 6)), TEAL if game.player.hp > 30 else RED)
		draw_armor_status(base + Vector2(196, 0))
		# Touch: the fire button shows the magazine and the weapon buttons the slots.
		if not touch_layout():
			draw_slots(screen)
			if Workshop.is_utility(game.workshop.equipped):
				tag("%s  Uloqtirish" % key("fire"), screen - Vector2(110, SLOT_PANEL.y + 28 + 30), 12, OCHRE)
			elif game.workshop.equipped != Workshop.KNIFE_INDEX:
				draw_ammo(screen)
	if game.can_open_workshop() and not touch_layout():
		tag("%s  Ustaxona  /  %d jeton" % [key("workshop"), game.workshop.tokens], Vector2(screen.x * 0.5, screen.y - 40), 14, OCHRE)

	if core_prompt:
		pass
	elif game.player.alive and game.fold_index >= 0:
		var action: String = game.arena.panel_action(game.fold_index)
		var prompt := "%s   %s" % [key("fold"), action]
		var prompt_color := OCHRE
		if not game.arena.can_toggle(game.fold_index, game.player.team):
			var key_post: int = game.arena.key_post(game.fold_index)
			prompt = "Qulf · L%d ustuni raqibda" % (int(game.arena.layout.posts[key_post]["lane"]) + 1)
			prompt_color = RED
		tag(prompt, center + Vector2(0, 71), 14, prompt_color)
	elif game.player.alive and game.running:
		var pickup = game.nearest_pickup(game.player)
		if pickup != null:
			tag("%s   %sni olish" % [key("fold"), pickup.title()], center + Vector2(0, 71), 14, OCHRE)
	if game.pointer_lock_missing():
		tag("Sichqonchani ulash uchun ekranni bosing", center + Vector2(0, -96), 15, OCHRE, true)
	if game.notice_time > 0.0:
		# Under the top bar, on a taped strip: at the screen centre it sat on the weapon.
		tag(game.notice, Vector2(screen.x / 2, 136), 15, INK, true)
	if Input.is_action_pressed("scoreboard"):
		var width := minf(780.0, screen.x - 80.0)
		var height := HudPanels.scoreboard_height()
		HudPanels.draw_scoreboard(self, Rect2(Vector2((screen.x - width) / 2, (screen.y - height) / 2), Vector2(width, height)))


func draw_score(screen: Vector2) -> void:
	core_prompt = false
	var x := screen.x * 0.5
	# Timer on a ticket stub, round wins on two kraft scraps, players as sticky notes beside them.
	var ticket := Rect2(x - 82, 16, 164, 62)
	Paper.panel(self, ticket, Paper.Style.TICKET)
	var seconds := ceili(game.round_remaining)
	center_text("RAUND %02d" % game.round_number, Vector2(x, 34), 10, INK_SOFT, true)
	center_text("%02d:%02d" % [floori(seconds / 60.0), seconds % 60], Vector2(x, 62), 25,
		RED if seconds <= 10 and game.running else INK, true)
	for team in range(2):
		var side := -1.0 if team == 0 else 1.0
		var scrap := Rect2(x + side * 92.0 - (66.0 if team == 0 else 0.0), 18, 66, 58)
		Paper.panel(self, scrap, Paper.Style.KRAFT)
		draw_rect(Rect2(scrap.position + Vector2(8, 7), Vector2(scrap.size.x - 16, 4)), team_paper(team))
		center_text(game.TEAM_NAMES[team].to_upper(), scrap.get_center() + Vector2(0, -8), 10, CHALK, true)
		center_text("%d" % game.round_wins[team], scrap.get_center() + Vector2(0, 22), 27, CHALK)
		var first := x + side * (92.0 + 66.0 + 10.0) - (STICKER_STEP * 5.0 - 4.0 if team == 0 else 0.0)
		draw_team_stickers(team, first)

	var callout := "MARKAZ BO‘SH"
	var color := OCHRE
	var objective := Vector3(0, 2.4, 0)
	var line := ""
	if game.mode == game.Mode.CORE:
		color = BLUE
		line = game.core.status()
		objective = game.core.objective_point()
	else:
		if game.capture_owner == 0:
			callout = "MARKAZ YALPIZDA"
			color = TEAL
		elif game.capture_owner == 1:
			callout = "MARKAZ MARJONDA"
			color = RED
		if game.capture_owner >= 0 and game.lonely_factor(game.capture_owner) < 0.6:
			# Most opponents are down: the centre fills slowly until they are back.
			callout += " · SEKIN"
		if game.occupants[0] > 0 and game.occupants[1] > 0:
			callout = "BAHS %d:%d" % [game.occupants[0], game.occupants[1]]
			if game.capture_owner < 0:
				color = OCHRE
		if game.sweep_team >= 0:
			callout = "%s SO‘NGGI HUJUMDA" % ["YALPIZ", "MARJON"][game.sweep_team]
			color = TEAL if game.sweep_team == 0 else RED
		line = "%s · %d–%d / %d" % [callout, int(game.scores[0]), int(game.scores[1]), int(game.target_score)]
	var width := mono_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 44.0
	Paper.panel(self, Rect2(x - width / 2, 84, width, 24), Paper.Style.TORN)
	center_text(line, Vector2(x, 100), 11, color, true)
	draw_post_pips(x, width)
	if game.mode == game.Mode.CORE:
		if game.core.core_known_by(game.player.team):
			draw_objective(screen, objective, Color("#5fb8ff"))
		core_prompt = draw_core_progress(screen)
		return
	draw_objective(screen, objective, MINT if color == TEAL else CORAL if color == RED else GOLD)


## Five sticky notes with profile pictures for `team`, left to right from `first`. Knocked-out
## players' notes go grey and crumpled; teammates show a thin paper-reserve bar.
func draw_team_stickers(team: int, first: float) -> void:
	var members: Array = []
	for actor in game.actors:
		if actor.team == team:
			members.append(actor)
	members.sort_custom(func(a, b) -> bool: return a.slot < b.slot)
	var own: bool = team == game.player.team
	# Three passes (paper, pictures, ink) so each texture is drawn in one run and the canvas
	# renderer can batch the ten notes instead of switching textures per note.
	for layer in range(3):
		for index in range(members.size()):
			var actor = members[index]
			var center := Vector2(first + index * STICKER_STEP + STICKER.x * 0.5, 18 + STICKER.y * 0.5)
			var local := Rect2(-STICKER * 0.5, STICKER)
			Paper.begin_tilt(self, center, Paper.tilt_for(team * 5 + actor.slot, 0.07) + (0.12 if not actor.alive else 0.0))
			if layer == 0:
				Paper.panel(self, local, Paper.Style.NOTE, team_paper(team) if actor.alive else Paper.PAPER_GREY)
				if not actor.alive:
					Paper.crumple(self, local, 0.85)
			elif layer == 1:
				draw_texture_rect(Avatar.texture_for(actor), Rect2(-15, -21, 30, 30), false,
					Color.WHITE if actor.alive else Color(0.62, 0.6, 0.57))
			else:
				draw_rect(Rect2(-15, -21, 30, 30), Color(INK, 0.5), false, 1.0)
				center_text(fit_text(actor.display_name, mono_font, 8, STICKER.x - 4.0), Vector2(0, 19), 8,
					INK if actor.alive else INK_SOFT, true)
				if own and actor.alive:
					draw_rect(Rect2(-15, 11, 30, 2), Color(INK, 0.15))
					draw_rect(Rect2(-15, 11, 30.0 * actor.hp / 100.0, 2), TEAL if actor.hp > 30 else RED)
				if not actor.alive:
					draw_line(Vector2(-13, -19), Vector2(13, 7), Color(RED, 0.85), 2.5)
					draw_line(Vector2(13, -19), Vector2(-13, 7), Color(RED, 0.85), 2.5)
			Paper.end_tilt(self)
			if layer == 0 and actor == game.player:
				Paper.tape(self, center + Vector2(0, -STICKER.y * 0.5 + 2), 26, 0.12)


## Sticky-note colour of a team.
func team_paper(team: int) -> Color:
	return Paper.NOTE_MINT if team == 0 else Paper.NOTE_CORAL


## Lane posts as ink stamps at both ends of the objective strip: owner colour, capture progress arc.
func draw_post_pips(x: float, strip_width: float) -> void:
	var layout = game.arena.layout
	var order: Array = range(layout.posts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return layout.posts[a]["point"].x < layout.posts[b]["point"].x)
	var spacing := 26.0
	var half: int = order.size() / 2
	for rank in range(order.size()):
		var index: int = order[rank]
		var reach := strip_width * 0.5 + 16.0
		var offset: float = -(reach + (half - 1 - rank) * spacing) if rank < half else reach + (rank - half) * spacing
		var at := Vector2(x + offset, 96)
		var state: Dictionary = game.arena.posts[index]
		var owner: int = state["owner"]
		draw_circle(at, 10, Paper.NOTE_MINT if owner == 0 else Paper.NOTE_CORAL if owner == 1 else Color("#f3ede0"))
		Paper.stamp(self, at, 10.5, TEAL if owner == 0 else RED if owner == 1 else INK_SOFT)
		if state["team"] >= 0 and state["progress"] > 0.0:
			draw_arc(at, 13, -PI / 2, -PI / 2 + TAU * clampf(state["progress"] / game.POST_TIME, 0, 1), 20,
				TEAL if state["team"] == 0 else RED, 2.5)
		center_text("L%d" % (int(layout.posts[index]["lane"]) + 1), at + Vector2(0, 3.5), 9, INK, true)


func draw_objective(screen: Vector2, objective: Vector3, color: Color) -> void:
	var camera: Camera3D = game.player.camera
	var flat := Vector3(objective.x, 0, objective.z)
	var distance: float = game.player.position.distance_to(flat)
	if game.player.alive and not camera.is_position_behind(objective) and distance > 6.0:
		var point := camera.unproject_position(objective)
		if Rect2(Vector2(30, 108), screen - Vector2(60, 220)).has_point(point):
			# Near the crosshair the marker fades and drops its distance, so it never covers the aim point.
			var near_aim := point.distance_to(screen / 2) < 40.0
			draw_colored_polygon(PackedVector2Array([point + Vector2(-6, 0), point + Vector2(0, -6),
				point + Vector2(6, 0), point + Vector2(0, 6)]), Color(color, 0.3 if near_aim else 1.0))
			if not near_aim:
				tag("%d m" % roundi(distance), point + Vector2(0, 20), 10, INK)


## Plant/seal prompt, hint and progress in one boxed block where the fold prompt goes (above the
## first-person weapon). Returns whether it drew anything, so the fold/pickup prompt can step aside.
func draw_core_progress(screen: Vector2) -> bool:
	var core = game.core
	var center := screen / 2
	if core.user == game.player:
		var planting: bool = core.state == core.State.CARRIED
		var total: float = core.PLANT_TIME if planting else core.seal_time(game.player)
		var label := "O‘rnatilmoqda" if planting else ("Qopqoq yopilmoqda" if not core.lid_used else "Muhrlanmoqda")
		if not planting:
			label += " · kalit bilan" if game.workshop.seal_kit else " · qo‘lda (kalit yo‘q)"
		var box_width := maxf(300.0, display_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 32.0)
		Paper.panel(self, Rect2(center + Vector2(-box_width / 2, 54), Vector2(box_width, 46)), Paper.Style.SHEET)
		center_text(label, center + Vector2(0, 74), 13, INK)
		var rect := Rect2(center + Vector2(-130, 82), Vector2(260, 8))
		draw_rect(rect, Paper.PAPER_GREY)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(core.progress / total, 0, 1), rect.size.y)), BLUE)
		if not planting and not core.lid_used:
			var mark: float = rect.position.x + rect.size.x * core.LID_TIME / total
			draw_line(Vector2(mark, rect.position.y - 3), Vector2(mark, rect.end.y + 3), OCHRE, 2)
		return true
	var lines: Array = []
	if game.player.alive and core.can_use(game.player):
		var planted: bool = core.state == core.State.PLANTED
		lines.append(["%s   %s" % [key("fold"), "Qopqoq / muhrlash (ushlab turing)" if planted else "Yadroni o‘rnatish (ushlab turing)"], 14, BLUE])
		if planted:
			var seal := int(core.seal_time(game.player))
			var hint := "%.1f s: qopqoq +%d s (bir marta) · %d s: muhr" % [core.LID_TIME, int(core.LID_BONUS), seal]
			if core.lid_used:
				hint = "Qopqoq ishlatilgan · %d s ushlab muhrlang" % seal
			if not game.workshop.seal_kit:
				hint += " (kalit bilan %d s)" % int(core.SEAL_TIME_KIT)
			lines.append([hint, 12, INK])
	elif game.player.alive and core.state == core.State.DROPPED and game.player.team == core.attackers() \
			and game.player.position.distance_to(core.core_position) < 6.0:
		lines.append(["Yadroni olish uchun ustidan yuring", 14, BLUE])
	if lines.is_empty():
		return false
	var width := 0.0
	for line in lines:
		width = maxf(width, display_font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1]).x)
	var height := 14.0 + 20.0 * lines.size()
	Paper.panel(self, Rect2(center + Vector2(-(width + 32.0) / 2, 54), Vector2(width + 32.0, height)), Paper.Style.SHEET)
	for index in range(lines.size()):
		center_text(lines[index][0], center + Vector2(0, 76 + 20 * index), lines[index][1], lines[index][2])
	return true


## Weapon slots on a sheet, CS-style: each row is the pen drawing of the weapon with a small name.
const SLOT_ROW := 38.0
const SLOT_PANEL := Vector2(240, 4 * SLOT_ROW + 30)


func draw_slots(screen: Vector2) -> void:
	var origin := screen - Vector2(267, SLOT_PANEL.y + 28)
	Paper.panel(self, Rect2(origin, SLOT_PANEL), Paper.Style.SHEET)
	var utility_active: bool = Workshop.is_utility(game.workshop.equipped)
	var rows: Array = []
	for slot in [Workshop.Slot.PRIMARY, Workshop.Slot.PISTOL, Workshop.Slot.KNIFE]:
		var index: int = game.workshop.slots[slot]
		var title: String = Workshop.item_at(index)["title"] if index >= 0 else "bo‘sh"
		rows.append([Workshop.SLOT_ACTIONS[slot], [index] if index >= 0 else [], title, index >= 0 and index == game.workshop.equipped])
	var utility_title := "jihoz yo‘q"
	if utility_active:
		utility_title = game.workshop.active_item()["title"]
	elif not game.workshop.utilities.is_empty():
		utility_title = "uloqtiriladigan"
	rows.append(["slot_utility", game.workshop.utilities.duplicate(), utility_title, utility_active])
	# Highlighter first, then all pen drawings (one texture), then the writing.
	for row in range(rows.size()):
		if rows[row][3]:
			var top := origin + Vector2(6, 6 + row * SLOT_ROW)
			draw_colored_polygon(PackedVector2Array([top + Vector2(0, 3), top + Vector2(228, 0), top + Vector2(226, SLOT_ROW - 2),
				top + Vector2(2, SLOT_ROW)]), Color(Paper.HIGHLIGHT, 0.6))
	for row in range(rows.size()):
		var top := origin + Vector2(0, 6 + row * SLOT_ROW)
		var icons: Array = rows[row][1]
		var tint := WeaponIcons.PEN if rows[row][3] else Color(INK_SOFT, 0.75)
		if icons.size() == 1:
			WeaponIcons.draw_item(self, icons[0], Rect2(top + Vector2(118, 2), Vector2(112, SLOT_ROW - 4)), tint, true)
		else:
			# Every throwable carried, side by side, the active one in front.
			for slot in range(icons.size()):
				var index: int = icons[slot]
				WeaponIcons.draw_item(self, index, Rect2(top + Vector2(196 - slot * 30, 4), Vector2(36, SLOT_ROW - 8)),
					WeaponIcons.PEN if index == game.workshop.equipped else Color(INK_SOFT, 0.75), true)
	for row in range(rows.size()):
		var top := origin + Vector2(0, 6 + row * SLOT_ROW)
		var color := INK if rows[row][3] else INK_SOFT
		text(key(rows[row][0]), top + Vector2(12, 23), 11, color, true)
		text(fit_text(rows[row][2], display_font, 13, 84), top + Vector2(34, 24), 13, color)
	draw_line(origin + Vector2(10, SLOT_PANEL.y - 22), origin + Vector2(230, SLOT_PANEL.y - 22), Color(INK, 0.15), 1.0)
	right_text("%s  Almashtirish" % game.preferences.binding_label("switch_weapon", true), origin + Vector2(228, SLOT_PANEL.y - 7),
		11, INK_SOFT)


func draw_ammo(screen: Vector2) -> void:
	var player = game.player
	var origin := screen - Vector2(188, SLOT_PANEL.y + 28 + 76)
	Paper.panel(self, Rect2(origin, Vector2(161, 63)), Paper.Style.LABEL)
	right_text("%02d / %02d" % [player.ammo["loaded"], player.ammo["reserve"]],
		origin + Vector2(149, 32), 24, INK if player.ammo["loaded"] > 4 else RED)
	var message := "%s  Qayta o‘qlash" % key("reload")
	if player.ammo["loaded"] >= game.workshop.active_item().get("capacity", 0):
		message = ""
	if player.reload_in > 0.0:
		message = "O‘qlanmoqda"
		var progress: float = 1.0 - player.reload_in / game.workshop.active_item()["reload"]
		draw_rect(Rect2(origin + Vector2(8, 56), Vector2(145.0 * progress, 3)), OCHRE)
	elif player.ammo["reserve"] == 0:
		message = "Zaxira tugadi"
	right_text(message, origin + Vector2(149, 51), 11, INK_SOFT)


## Crosshair from the player's "Nishon" settings; the dynamic gap opens with recoil and spread.
func draw_crosshair(center: Vector2) -> void:
	var style: Dictionary = game.preferences.crosshair
	var color: Color = game.preferences.CROSSHAIR_COLORS[style["color"]]
	var length := float(style["length"])
	var thickness := float(style["thickness"])
	var gap := float(style["gap"])
	if style["dynamic"]:
		gap += game.player.recoil.x * 61.0 + game.player.crosshair_spread() - game.player.aim_blend * 2.0
	gap = maxf(gap, 0.0)
	for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if style["outline"]:
			draw_line(center + direction * (gap - 1.0), center + direction * (gap + length + 1.0), BLACK, thickness + 2.0)
		draw_line(center + direction * gap, center + direction * (gap + length), color, thickness)
	if style["dot"]:
		if style["outline"]:
			draw_circle(center, thickness * 0.5 + 1.6, BLACK)
		draw_circle(center, thickness * 0.5 + 0.6, color)
	if game.hit_marker > 0.0:
		var marker_color := CREAM
		var reach := 13.0
		if game.hit_kind == game.HitKind.HEAD:
			marker_color = GOLD
			reach = 16.0
		elif game.hit_kind == game.HitKind.KILL:
			marker_color = CORAL
			reach = 20.0
		elif game.hit_kind == game.HitKind.ARMOR:
			marker_color = Color("#8fb6ff")
			reach = 11.0
		for direction in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			draw_line(center + direction * 8, center + direction * reach, marker_color, 2.5 if reach > 13.0 else 2.0)
		if not str(game.hit_message).is_empty():
			tag(game.hit_message, center + Vector2(0, -34), 12, RED if marker_color == CORAL else OCHRE if marker_color == GOLD
				else BLUE if game.hit_kind == game.HitKind.ARMOR else INK)


## Scope view: dark vignette around a round lens with a fine reticle.
func draw_scope(screen: Vector2, center: Vector2) -> void:
	var radius := screen.y * 0.46
	var dark := Color("#06090c")
	draw_rect(Rect2(Vector2.ZERO, Vector2(center.x - radius, screen.y)), dark)
	draw_rect(Rect2(Vector2(center.x + radius, 0), Vector2(screen.x - center.x - radius, screen.y)), dark)
	var band := screen.length()
	draw_arc(center, radius + band * 0.5, 0, TAU, 128, dark, band)
	draw_arc(center, radius, 0, TAU, 96, Color("#1c2a31"), 10.0)
	draw_arc(center, radius - 7, 0, TAU, 96, Color(MINT, 0.25), 2.0)
	var line := Color("#0c1216")
	draw_line(center - Vector2(radius, 0), center - Vector2(18, 0), line, 2.0)
	draw_line(center + Vector2(18, 0), center + Vector2(radius, 0), line, 2.0)
	draw_line(center - Vector2(0, radius), center - Vector2(0, 18), line, 2.0)
	draw_line(center + Vector2(0, 18), center + Vector2(0, radius), line, 2.0)
	for mark in range(1, 5):
		var y := center.y + mark * radius * 0.09
		draw_line(Vector2(center.x - 12 + mark * 2, y), Vector2(center.x + 12 - mark * 2, y), line, 1.5)
	draw_circle(center, 2.0, CORAL)
	if game.hit_marker > 0.0:
		if not str(game.hit_message).is_empty():
			tag(game.hit_message, center + Vector2(0, -40), 12, OCHRE)


func draw_menu(screen: Vector2) -> void:
	var page: int = game.menu_screen()
	draw_rect(Rect2(Vector2.ZERO, screen), Color(BLACK, 0.46 if page == game.MenuScreen.MAIN else 0.36))
	var origin := menu_origin(screen)
	# A page of a spiral notebook; everything on it is written by hand on the rules.
	Paper.panel_tiled(self, Rect2(origin, Vector2(MENU_WIDTH, MENU_HEIGHT)), Paper.Style.NOTEBOOK)
	var left := origin.x + MENU_MARGIN
	var rule := origin.y + MENU_RULE_TOP
	text("Karton shahar", Vector2(left, rule), 40, INK)
	var title_width := display_font.get_string_size("Karton shahar", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_polyline(PackedVector2Array([Vector2(left - 2, rule + 6), Vector2(left + title_width * 0.5, rule + 4),
		Vector2(left + title_width + 6, rule + 7)]), Color(RED, 0.8), 2.0)
	var subtitle := "Mahalliy demo %s · %s" % [game.VERSION, game.MODE_NAMES[game.mode]]
	if page == game.MenuScreen.PAUSE:
		subtitle = "Pauza · %d-raund" % game.round_number
	elif page == game.MenuScreen.ROUND_END:
		subtitle = "%d-raund tugadi" % game.round_number
	elif page == game.MenuScreen.MATCH_END:
		subtitle = "Seriya tugadi"
	var subtitle_color := BLUE
	if game.online():
		subtitle = "Onlayn · %d-raund · %s" % [game.round_number, game.MODE_NAMES[game.mode]]
		if game.finished:
			subtitle = "Onlayn · %s" % ("seriya tugadi" if game.match_finished else "%d-raund tugadi" % game.round_number)
	if not game.net.status.is_empty():
		subtitle = game.net.status
		subtitle_color = RED if game.net.status_error else TEAL
	text(subtitle, Vector2(left, rule + MENU_ROW), 19 if subtitle.length() < 48 else 14, subtitle_color)
	var items: Array = game.menu_items()
	var hovered := menu_item_at(get_viewport().get_mouse_position())
	for row in range(items.size()):
		var rect := menu_item_rect(screen, row)
		var selected: bool = row == hovered or (hovered < 0 and row == game.menu_cursor)
		var armed: bool = str(items[row][1]).ends_with("yana bosing")
		var label: String = items[row][1]
		var baseline := Vector2(left, rect.position.y + 24)
		if selected or armed:
			var width := display_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			# Highlighter stroke, a little uneven, behind the words.
			draw_colored_polygon(PackedVector2Array([baseline + Vector2(-7, -18), baseline + Vector2(width + 9, -20),
				baseline + Vector2(width + 7, 4), baseline + Vector2(-9, 3)]),
				Color(Paper.NOTE_CORAL if armed else Paper.HIGHLIGHT, 0.8))
			text("→", Vector2(origin.x + 22, baseline.y - 1), 20, RED)
		text(label, baseline, 24, RED if armed else TEAL if row == 0 else INK)
		if row == 0:
			right_text(key("match_start"), Vector2(origin.x + MENU_WIDTH - 22, baseline.y - 2), 11, INK_FAINT)
	var footer := ["%s · urug‘ %05d" % [short_title(game.arena.layout), game.match_seed],
		"%s/%s tanlash · %s tasdiqlash · F1 sozlamalar" % [key("move_up"), key("move_down"), key("match_start")]]
	var footer_color := INK_SOFT
	if game.lan != null and game.lan.hosting():
		# Hosting a Wi-Fi server: how the others get in, on every menu page.
		footer = game.lan.address_lines()
		footer_color = TEAL
		if footer.size() < 2:
			footer.push_front("Wi-Fi server ochiq")
	# Ten rows (the update row, or the touch layout row) reach the first footer line: it gives way.
	if items.size() <= 9:
		text(fit_text(footer[0], mono_font, 11, MENU_WIDTH - MENU_MARGIN - 16), Vector2(left, rule + MENU_ROW * 12 - 4), 11, footer_color, true)
	text(fit_text(footer[1], mono_font, 11, MENU_WIDTH - MENU_MARGIN - 16), Vector2(left, rule + MENU_ROW * 13 - 4), 11, footer_color, true)
	var side := Rect2(Vector2(origin.x + MENU_WIDTH + 24, origin.y), Vector2(screen.x - origin.x * 2 - MENU_WIDTH - 24, MENU_HEIGHT))
	if side.size.x < 360:
		return
	match page:
		game.MenuScreen.MAIN:
			if game.menu_page == "online":
				draw_lan_card(side)
			else:
				draw_controls_card(side)
		game.MenuScreen.PAUSE:
			HudPanels.draw_scoreboard(self, Rect2(side.position, Vector2(side.size.x, HudPanels.scoreboard_height())))
		_:
			var summary := Rect2(side.position, Vector2(side.size.x, 180))
			HudPanels.draw_round_summary(self, summary)
			HudPanels.draw_scoreboard(self, Rect2(side.position + Vector2(0, 194),
				Vector2(side.size.x, minf(HudPanels.scoreboard_height(), side.size.y - 194))))


## Title screen side card: controls and the current mode's goal, on kraft board with key labels.
## The online page's board: how Wi-Fi play works, and this computer's addresses.
func draw_lan_card(rect: Rect2) -> void:
	Paper.panel(self, rect, Paper.Style.KRAFT)
	text("Wi-Fi’da o‘ynash", rect.position + Vector2(26, 48), 34, CHALK)
	var note := Rect2(Vector2(-(rect.size.x - 60) * 0.5, -34), Vector2(rect.size.x - 60, 68))
	var note_center := rect.position + Vector2(rect.size.x * 0.5, 104)
	Paper.begin_tilt(self, note_center, -0.012)
	Paper.panel(self, note, Paper.Style.NOTE, Paper.NOTE_YELLOW)
	draw_multiline_string(display_font, note.position + Vector2(16, 26),
		"Bir Wi-Fi’dagi do‘stlar bilan internetsiz va juda past kechikish bilan o‘ynang. Bo‘sh o‘rinlarni botlar to‘ldiradi.",
		HORIZONTAL_ALIGNMENT_LEFT, note.size.x - 40, 18, 2, INK)
	Paper.end_tilt(self)
	Paper.tape(self, note_center + Vector2(0, -36), 70, 0.02)
	var steps := [
		"1. «Wi-Fi server ochish»: shu kompyuter server bo‘ladi (rejim va botlar bosh menyudagidek).",
		"2. Boshqa kompyuterlar shu sahifada «Wi-Fi · …» qatorini tanlaydi.",
		"3. Telefon va planshetlar brauzerda pastdagi http:// manzilni ochadi.",
		"Windows ruxsat so‘rasa, «Ruxsat berish»ni bosing (xususiy tarmoq).",
	]
	if OS.has_feature("web"):
		steps = ["Brauzerda server ochib bo‘lmaydi: Wi-Fi serverni kompyuterdagi o‘yin ochadi.",
			"Server ochgan kompyuter ko‘rsatgan http:// manzilni shu brauzerda oching."]
	var y := rect.position.y + 172
	for line in steps:
		draw_multiline_string(display_font, Vector2(rect.position.x + 28, y), line, HORIZONTAL_ALIGNMENT_LEFT,
			rect.size.x - 56, 19, 2, CHALK)
		y += 50
	if game.lan == null or OS.has_feature("web"):
		return
	var lines: Array = game.lan.address_lines() if game.lan.hosting() else []
	if not game.lan.message.is_empty():
		lines.push_front(game.lan.message)
	for line in lines:
		var size := Vector2(rect.size.x - 56, 26)
		Paper.panel(self, Rect2(Vector2(rect.position.x + 22, y - 19), size), Paper.Style.LABEL)
		text(fit_text(line, mono_font, 12, size.x - 20), Vector2(rect.position.x + 32, y), 12,
			RED if game.lan.message_error and line == game.lan.message else INK, true)
		y += 32


func draw_controls_card(rect: Rect2) -> void:
	Paper.panel(self, rect, Paper.Style.KRAFT)
	text("Boshqaruv", rect.position + Vector2(26, 48), 34, CHALK)
	var goal := "%d soniyali raundlar. Markazni egallang yoki raqibni yiqiting. Birinchi %d g‘alaba." % [
		int(game.round_length), game.SERIES_TARGET]
	if game.mode == game.Mode.CORE:
		goal = "Yadroni saytga o‘rnating yoki himoyada muhrlang. Birinchi %d g‘alaba." % game.series_target()
	# The goal is a reminder on a sticky note, stuck on the board a little crooked.
	var note := Rect2(Vector2(-(rect.size.x - 60) * 0.5, -34), Vector2(rect.size.x - 60, 68))
	var note_center := rect.position + Vector2(rect.size.x * 0.5, 104)
	Paper.begin_tilt(self, note_center, -0.012)
	Paper.panel(self, note, Paper.Style.NOTE, Paper.NOTE_YELLOW)
	draw_multiline_string(display_font, note.position + Vector2(16, 26), goal, HORIZONTAL_ALIGNMENT_LEFT,
		note.size.x - 40, 18, 2, INK)
	Paper.end_tilt(self)
	Paper.tape(self, note_center + Vector2(0, -36), 70, 0.02)
	var rows := [
		["%s %s %s %s" % [key("move_up"), key("move_left"), key("move_down"), key("move_right")], "Yurish", key("sprint"), "Yugurish"],
		[key("jump"), "Sakrash", key("crouch"), "Engashish"],
		[key("fire"), "Otish", key("aim"), "Aniq nishon"],
		[key("reload"), "Qayta o‘qlash", key("switch_weapon"), "Qurol almashtirish"],
		[key("fold"), "Ishlatish / buklash", key("drop_weapon"), "Qurolni tashlash"],
		[key("workshop"), "Ustaxona", key("scoreboard"), "Hisob jadvali"],
		[key("tactical_map"), "Taktik xarita", key("inspect"), "Ko‘zdan kechirish"],
		[key("bot_level"), "Bot darajasi", key("game_mode"), "Rejim"],
	]
	var column := maxf((rect.size.x - 56) * 0.5, 220.0)
	# Paper first, then the writing, so the key labels batch as one texture run.
	for index in range(rows.size()):
		var at := rect.position + Vector2(28, 178 + index * 40)
		for half in range(2):
			var label_width := mono_font.get_string_size(rows[index][half * 2], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
			Paper.panel(self, Rect2(Vector2(at.x + half * column - 6, at.y - 16), Vector2(maxf(label_width, 30.0), 22)),
				Paper.Style.LABEL)
	for index in range(rows.size()):
		var at := rect.position + Vector2(28, 178 + index * 40)
		for half in range(2):
			var x := at.x + half * column
			text(rows[index][half * 2], Vector2(x + 2, at.y), 11, INK, true)
			text(rows[index][half * 2 + 1], Vector2(x + 126, at.y + 1), 19, CHALK)


func menu_origin(screen: Vector2) -> Vector2:
	return Vector2(44, maxf((screen.y - MENU_HEIGHT) * 0.5, 12.0))


func menu_item_rect(screen: Vector2, row: int) -> Rect2:
	return Rect2(menu_origin(screen) + Vector2(14, MENU_FIRST_ROW + row * MENU_ROW), Vector2(MENU_WIDTH - 28, MENU_ROW))


## Row of the menu under `point`, or -1.
func menu_item_at(point: Vector2) -> int:
	var screen := get_viewport_rect().size
	for row in range(game.menu_items().size()):
		if menu_item_rect(screen, row).has_point(point):
			return row
	return -1


func key(action: String) -> String:
	if touch_layout():
		return game.touch.label(action)
	return game.preferences.binding_label(action)



func draw_tactical_map() -> void:
	var card := Rect2(27, 23, 211, 266)
	var layout_rect := Rect2(card.position + Vector2(12, 31), Vector2(187, 196))
	Paper.panel(self, card, Paper.Style.SHEET)
	Paper.tape(self, card.position + Vector2(card.size.x * 0.5, 2), 60, 0.05)
	var map_key := key("tactical_map")
	var key_width := mono_font.get_string_size(map_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	text(fit_text(short_title(game.arena.layout), display_font, 12, card.size.x - 30.0 - key_width), card.position + Vector2(12, 21), 12, INK)
	right_text(map_key, card.position + Vector2(card.size.x - 12, 21), 12, INK_SOFT)
	var gates: Array[bool] = []
	for panel in game.arena.panels:
		gates.append(not panel["raised"])
	var bridges: Array[bool] = []
	var open_count := 0
	for bridge in game.arena.bridges:
		bridges.append(bridge.open)
		open_count += int(bridge.open)
	var watched = game.player if game.player.alive else game.spectate_ally()
	# While spectating, the map turns with the watched teammate and marks them with the arrow.
	var heading: float = watched.rotation.y if watched != null else game.player.rotation.y
	var focus := Vector2.ZERO
	if watched != null:
		focus = Vector2(watched.position.x, watched.position.z)
	var posts: Array = []
	for index in range(game.arena.posts.size()):
		posts.append([game.arena.layout.posts[index]["point"], game.arena.posts[index]["owner"]])
	TacticalMap.draw_layout(self, layout_rect, game.arena.layout, gates, bridges, heading, focus, MINIMAP_SPAN,
		game.defending_team(), posts)
	TacticalMap.draw_team(self, layout_rect, watched if watched != null else game.player, game.actors, heading, focus, MINIMAP_SPAN)
	if game.mode == game.Mode.CORE and game.core.state in [game.core.State.DROPPED, game.core.State.PLANTED] \
			and game.core.core_known_by(game.player.team):
		var at := Vector2(game.core.core_position.x, game.core.core_position.z)
		var point := TacticalMap.project(layout_rect, at, heading, focus, MINIMAP_SPAN)
		if layout_rect.has_point(point):
			draw_colored_polygon(PackedVector2Array([point + Vector2(0, -6), point + Vector2(6, 0), point + Vector2(0, 6),
				point + Vector2(-6, 0)]), Color("#5fb8ff"))
			draw_arc(point, 8.0, 0, TAU, 16, CREAM, 1.2)
	var status := "Ko‘priklar: %d/%d ochiq" % [open_count, bridges.size()] if not bridges.is_empty() else "Ko‘prik yo‘q"
	text(status, card.position + Vector2(12, 251), 11, TEAL if open_count > 0 else OCHRE, true)


func short_title(layout) -> String:
	return layout.title.get_slice(" · ", 0) + " · " + layout.title.get_slice(" · ", 2)


func map_card(origin: Vector2, index: int) -> Rect2:
	return Rect2(origin + Vector2(28 + index * 261, 115), Vector2(248, 262))


func map_choice_at(point: Vector2) -> int:
	var origin := (get_viewport_rect().size - MAP_PICKER_SIZE) / 2
	if Rect2(origin + Vector2(28, 406), Vector2(350, 39)).has_point(point):
		return REPLAY_MAP
	if Rect2(origin + Vector2(672, 406), Vector2(132, 39)).has_point(point):
		return CLOSE_MAP_PICKER
	for index in range(map_previews.size()):
		if map_card(origin, index).has_point(point):
			return index
	return -1


func draw_map_picker(screen: Vector2) -> void:
	var origin := (screen - MAP_PICKER_SIZE) / 2
	var pointer := map_choice_at(get_viewport().get_mouse_position())
	draw_rect(Rect2(Vector2.ZERO, screen), Color(BLACK, 0.65))
	Paper.panel(self, Rect2(origin, MAP_PICKER_SIZE), Paper.Style.KRAFT)
	text("Xarita tanlash", origin + Vector2(28, 57), 34, CHALK)
	var hint := Rect2(origin + Vector2(24, 68), Vector2(560, 26))
	Paper.panel(self, hint, Paper.Style.TORN, Paper.NOTE_CORAL if game.map_confirm >= 0 else Color.WHITE)
	if game.map_confirm >= 0:
		text("Seriya %d–%d yo‘qoladi. Tasdiqlash uchun shu xaritani yana tanlang." % [game.round_wins[0], game.round_wins[1]],
			hint.position + Vector2(12, 18), 13, RED)
	else:
		text("Xaritani tanlash joriy o‘yinni tugatib, yangisini boshlaydi.", hint.position + Vector2(12, 18), 13, INK_SOFT)
	for index in range(map_previews.size()):
		var card := map_card(origin, index)
		var layout := map_previews[index]
		var seed_value: int = game.MAP_SEEDS[index]
		Paper.panel(self, card, Paper.Style.SHEET, Paper.NOTE_YELLOW if pointer == index or game.map_confirm == seed_value else Color.WHITE)
		Paper.tape(self, card.position + Vector2(card.size.x * 0.5, 0), 70, Paper.tilt_for(index, 0.08))
		TacticalMap.draw_layout(self, Rect2(card.position + Vector2(14, 14), Vector2(220, 190)),
			layout, [], [], PI, Vector2.ZERO, 132.0)
		text("%s   %s" % [key(Workshop.SHOP_ACTIONS[index]), short_title(layout)], card.position + Vector2(14, 228), 15, INK)
		text("Urug‘ %05d · %d yo‘lak · %d ulagich" % [seed_value, layout.lane_count, layout.links.size()],
			card.position + Vector2(14, 248), 11, INK_SOFT, true)
	Paper.panel(self, Rect2(origin + Vector2(28, 406), Vector2(350, 39)), Paper.Style.BUTTON,
		Paper.NOTE_YELLOW if pointer == REPLAY_MAP else Color("#f6f0e2"))
	text("%s   Shu xaritani qayta o‘ynash · %05d" % [key("replay_seed"), game.match_seed], origin + Vector2(42, 431), 14, INK)
	Paper.panel(self, Rect2(origin + Vector2(672, 406), Vector2(132, 39)), Paper.Style.BUTTON,
		Paper.NOTE_YELLOW if pointer == CLOSE_MAP_PICKER else Color("#f6f0e2"))
	center_text("Esc   Yopish", origin + Vector2(738, 430), 13, INK)


func shop_size() -> Vector2:
	var screen := get_viewport_rect().size
	return Vector2(minf(SHOP_MAX.x, screen.x - 24.0), minf(SHOP_MAX.y, screen.y - 24.0))


func shop_column() -> float:
	return floorf((shop_size().x - 60.0 - PREVIEW_WIDTH - 24.0 - 3 * 12.0) / 4.0)


func shop_card_height() -> float:
	return floorf((shop_size().y - 140.0 - 112.0) / 5.0) - 6.0


func workshop_origin(screen: Vector2) -> Vector2:
	return ((screen - shop_size()) / 2).floor()


## Column header of one category; clicking it selects the column for the 1–5 keys.
func workshop_tab(origin: Vector2, category: int) -> Rect2:
	return Rect2(origin + Vector2(30 + category * (shop_column() + 12), 102), Vector2(shop_column(), 30))


## Card of catalogue item `index`: every category is a column, all visible at once (CS-style).
func workshop_card(origin: Vector2, index: int) -> Rect2:
	var category := index / Workshop.CATEGORY_SIZE
	var row := index % Workshop.CATEGORY_SIZE
	return Rect2(origin + Vector2(30 + category * (shop_column() + 12), 140 + row * (shop_card_height() + 6)),
		Vector2(shop_column(), shop_card_height()))


func workshop_close(origin: Vector2) -> Rect2:
	return Rect2(origin + shop_size() - Vector2(165, 50), Vector2(135, 35))


func workshop_kit(origin: Vector2) -> Rect2:
	return Rect2(origin + Vector2(446, shop_size().y - 50), Vector2(250, 35))


## Armour buttons on the bottom row: vest first, helmet next to it.
func workshop_armor(origin: Vector2, is_vest: bool) -> Rect2:
	return Rect2(origin + Vector2(30 if is_vest else 238, shop_size().y - 50), Vector2(200, 35))


func workshop_preview(origin: Vector2) -> Rect2:
	var board := shop_size()
	return Rect2(origin + Vector2(board.x - 30 - PREVIEW_WIDTH, 92), Vector2(PREVIEW_WIDTH, board.y - 92 - 66))


func workshop_option_at(point: Vector2) -> int:
	var origin := workshop_origin(get_viewport_rect().size)
	if workshop_close(origin).has_point(point):
		return WORKSHOP_CLOSE
	if game.mode == game.Mode.CORE and workshop_kit(origin).has_point(point):
		return WORKSHOP_KIT
	if workshop_armor(origin, true).has_point(point):
		return WORKSHOP_VEST
	if workshop_armor(origin, false).has_point(point):
		return WORKSHOP_HELMET
	for category in range(Workshop.CATEGORY_NAMES.size()):
		if workshop_tab(origin, category).has_point(point):
			return FIRST_SHOP_TAB - category
	for index in range(Workshop.FIRST_UTILITY + 4):
		if workshop_card(origin, index).has_point(point):
			return index
	return -1


func draw_workshop(screen: Vector2) -> void:
	var origin := workshop_origin(screen)
	var board := shop_size()
	var pointer := workshop_option_at(get_viewport().get_mouse_position())
	var category: int = game.workshop_category
	draw_rect(Rect2(Vector2.ZERO, screen), Color(BLACK, 0.64))
	Paper.panel(self, Rect2(origin, board), Paper.Style.KRAFT)
	text("Baza ustaxonasi", origin + Vector2(29, 55), 35, CHALK)
	var hint := "Bosing yoki raqam bilan oling: avval turkum (%s–%s), keyin qator (%s–%s). Xarid shu turdagi slotni almashtiradi." % [
		key(Workshop.SHOP_ACTIONS[0]), key(Workshop.SHOP_ACTIONS[3]), key(Workshop.SHOP_ACTIONS[0]), key(Workshop.SHOP_ACTIONS[4])]
	if game.workshop_pick >= 0:
		hint = "%s-turkum tanlandi: endi qator raqamini bosing." % key(Workshop.SHOP_ACTIONS[game.workshop_pick])
	text(hint, origin + Vector2(31, 80), 15, Color(CHALK, 0.85))
	var wallet := Rect2(origin + Vector2(board.x - 170, 22), Vector2(142, 46))
	Paper.begin_tilt(self, wallet.get_center(), 0.04)
	Paper.panel(self, Rect2(-wallet.size * 0.5, wallet.size), Paper.Style.NOTE, Paper.NOTE_YELLOW)
	price(game.workshop.tokens, Vector2(price_width(game.workshop.tokens, 24) * 0.5, 9), 24, OCHRE)
	Paper.end_tilt(self)
	for tab in range(Workshop.CATEGORY_NAMES.size()):
		var rect := workshop_tab(origin, tab)
		var hovered := pointer == FIRST_SHOP_TAB - tab
		Paper.panel(self, rect, Paper.Style.BOOKMARK,
			Paper.NOTE_YELLOW if tab == category else Color("#fff8e8") if hovered else Color("#e6dccb"))
		var label := "%s  %s" % [key(Workshop.SHOP_ACTIONS[tab]), Workshop.CATEGORY_NAMES[tab]]
		center_text(fit_text(label, display_font, 15, rect.size.x - 12), rect.get_center() + Vector2(0, 5), 15,
			INK if tab == category else INK_SOFT)
	# Cards in three passes (paper, pen drawings, writing) so each pass is one texture.
	for index in range(Workshop.FIRST_UTILITY + 4):
		draw_workshop_card(origin, index, pointer == index, index / Workshop.CATEGORY_SIZE == category, 0)
	for index in range(Workshop.FIRST_UTILITY + 4):
		draw_workshop_card(origin, index, pointer == index, index / Workshop.CATEGORY_SIZE == category, 1)
	for index in range(Workshop.FIRST_UTILITY + 4):
		draw_workshop_card(origin, index, pointer == index, index / Workshop.CATEGORY_SIZE == category, 2)
	var focus := workshop_focus()
	if focus >= 0 and focus < Workshop.FIRST_UTILITY + 4:
		draw_workshop_detail(origin, focus)
	draw_workshop_preview(origin, focus)
	var close_rect := workshop_close(origin)
	Paper.panel(self, close_rect, Paper.Style.BUTTON, Paper.NOTE_YELLOW if pointer == WORKSHOP_CLOSE else Color("#f6f0e2"))
	center_text("Yopish", close_rect.get_center() + Vector2(0, 6), 18, INK)
	var message_x := 446.0
	draw_armor_button(origin, true, pointer == WORKSHOP_VEST)
	draw_armor_button(origin, false, pointer == WORKSHOP_HELMET)
	if game.mode == game.Mode.CORE:
		message_x = 716.0
		var kit_rect := workshop_kit(origin)
		var owned: bool = game.workshop.seal_kit
		var allowed: bool = game.player.team == game.core.defenders()
		Paper.panel(self, kit_rect, Paper.Style.BUTTON, Paper.NOTE_BLUE if owned else Paper.NOTE_YELLOW if pointer == WORKSHOP_KIT
			else Color("#f6f0e2") if allowed else Paper.PAPER_GREY)
		var label := "Muhr kaliti · olingan" if owned else "%s  Muhr kaliti" % key("buy_kit")
		var affordable: bool = game.workshop.tokens >= Workshop.SEAL_KIT_COST
		if not allowed:
			label = "Muhr kaliti · faqat himoyaga"
		elif not owned and not affordable:
			label += " · yetmaydi"
		var kit_ink := INK if owned or pointer == WORKSHOP_KIT else (INK if allowed and affordable else RED if allowed else INK_SOFT)
		if owned or not allowed:
			center_text(label, kit_rect.get_center() + Vector2(0, 5), 15, kit_ink)
		else:
			text(label, kit_rect.position + Vector2(14, 23), 15, kit_ink)
			price(Workshop.SEAL_KIT_COST, kit_rect.position + Vector2(kit_rect.size.x - 12, 23), 15, kit_ink)
	if not game.workshop_message.is_empty():
		# Purchases on a yellow note, refusals on a coral one.
		var done: bool = game.workshop_message.ends_with("jihozlandi.") or game.workshop_message.ends_with("olindi.") \
			or game.workshop_message.ends_with("tuzatildi.")
		var width := display_font.get_string_size(game.workshop_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28.0
		Paper.panel(self, Rect2(origin + Vector2(message_x - 6, board.y - 46), Vector2(width, 28)), Paper.Style.TORN,
			Paper.NOTE_YELLOW if done else Paper.NOTE_CORAL)
		text(game.workshop_message, origin + Vector2(message_x + 8, board.y - 26), 16, INK if done else RED)


## Worn armour next to the health label: the pen vest and helmet with their points as short bars.
## The row flashes coral for a moment when that piece soaks a hit.
func draw_armor_status(base: Vector2) -> void:
	var vest: int = game.workshop.vest
	var helmet: int = game.workshop.helmet
	var now := Time.get_ticks_msec()
	if vest < armor_seen.x:
		armor_hit_at.x = now
	if helmet < armor_seen.y:
		armor_hit_at.y = now
	armor_seen = Vector2i(vest, helmet)
	if vest <= 0 and helmet <= 0:
		return
	Paper.panel(self, Rect2(base, Vector2(118, 50)), Paper.Style.LABEL)
	var rows := [[true, vest, Workshop.VEST_POINTS, armor_hit_at.x], [false, helmet, Workshop.HELMET_POINTS, armor_hit_at.y]]
	for row in range(2):
		var y := 20.0 + row * 17.0
		var points: int = rows[row][1]
		var flash := clampf(1.0 - (now - int(rows[row][3])) / 400.0, 0.0, 1.0)
		var ink := BLUE.lerp(RED, flash) if points > 0 else Color(INK_SOFT, 0.35)
		WeaponIcons.draw_armor(self, rows[row][0], Rect2(base + Vector2(12, y - 13), Vector2(16, 16)), ink, 1.5)
		text(str(points), base + Vector2(32, y), 10, INK_SOFT if points > 0 else Color(INK_SOFT, 0.4), true)
		draw_rect(Rect2(base + Vector2(56, y - 7), Vector2(48, 5)), Paper.PAPER_GREY)
		if points > 0:
			draw_rect(Rect2(base + Vector2(56, y - 7), Vector2(48.0 * points / rows[row][2], 5)), ink)


## Vest or helmet button: pen drawing, key, name and price; once worn, the points left (buying
## again repairs it for the missing share of the price).
func draw_armor_button(origin: Vector2, is_vest: bool, hovered: bool) -> void:
	var rect := workshop_armor(origin, is_vest)
	var points: int = game.workshop.vest if is_vest else game.workshop.helmet
	var full := Workshop.VEST_POINTS if is_vest else Workshop.HELMET_POINTS
	var cost: int = game.workshop.armor_cost(is_vest)
	var affordable: bool = game.workshop.tokens >= cost
	Paper.panel(self, rect, Paper.Style.BUTTON, Paper.NOTE_YELLOW if hovered
		else Paper.NOTE_BLUE if points >= full else Color("#f6f0e2"))
	WeaponIcons.draw_armor(self, is_vest, Rect2(rect.position + Vector2(8, 5), Vector2(25, 25)), WeaponIcons.PEN, 1.6)
	var title := "Jilet" if is_vest else "Dubulg‘a"
	if points >= full:
		text("%s · %d/%d" % [title, points, full], rect.position + Vector2(40, 23), 15, INK)
		return
	var label := "%s %s" % [key("buy_vest" if is_vest else "buy_helmet"), title]
	if points > 0:
		label += " %d/%d" % [points, full]
	var ink := INK if affordable or hovered else RED
	text(label, rect.position + Vector2(40, 23), 15, ink)
	price(cost, rect.position + Vector2(rect.size.x - 12, 23), 15, ink)


## One catalogue card, CS-style: the pen drawing large in the middle, a small name, the price.
## `layer` 0 draws the paper, 1 the drawing, 2 the writing.
func draw_workshop_card(origin: Vector2, index: int, hovered: bool, active_column: bool, layer: int) -> void:
	var item: Dictionary = Workshop.STOCK[index]
	var rect := workshop_card(origin, index)
	var row := index % Workshop.CATEGORY_SIZE
	var selected: bool = game.workshop.equipped == index
	var owned: bool = game.workshop.owns(index)
	var spent: bool = index in game.workshop.purchased_utilities and not owned
	var affordable: bool = game.workshop.tokens >= item["cost"]
	if layer == 0:
		var paper := Paper.NOTE_MINT if selected else Paper.NOTE_YELLOW if hovered else Color.WHITE if active_column else Color("#e9e1d2")
		Paper.panel(self, rect, Paper.Style.LABEL, paper)
		draw_rect(Rect2(rect.position + Vector2(6, 8), Vector2(3, rect.size.y - 16)), TEAL if selected else Color(item["color"]).darkened(0.25))
		return
	if layer == 1:
		var ink := WeaponIcons.PEN if affordable or owned else Color(INK_SOFT, 0.6)
		WeaponIcons.draw_item(self, index, Rect2(rect.position + Vector2(16, 5), rect.size - Vector2(50, 30)), ink)
		if spent:
			Paper.crumple(self, rect, 0.5)
		if item["cost"] > 0 and not selected and not owned and not spent:
			price(item["cost"], rect.position + rect.size - Vector2(10, 14), 13, card_accent(index), 1)
		return
	var accent := card_accent(index)
	var status := "bepul" if item["cost"] == 0 else ""
	if selected:
		status = "qo‘lda"
	elif owned:
		status = "olingan"
	elif spent:
		status = "ishlatilgan"
	# Row number top right (the category number is on the column header; CS-style, both are
	# pressed in turn); name bottom left, price (or status) bottom right, above the printed border.
	var category := index / Workshop.CATEGORY_SIZE
	right_text(key(Workshop.SHOP_ACTIONS[row]).left(2), rect.position + Vector2(rect.size.x - 12, 20), 12,
		BLUE if game.workshop_pick == category else INK_SOFT)
	var corner := rect.position + rect.size - Vector2(10, 14)
	var used := 0.0
	if status.is_empty():
		price(item["cost"], corner, 13, accent, 2)
		used = price_width(item["cost"], 13)
	else:
		right_text(status, corner, 12, accent)
		used = mono_font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	text(fit_text(item["title"], display_font, 13, rect.size.x - 34 - used), rect.position + Vector2(16, rect.size.y - 14), 13,
		INK if affordable or owned else INK_FAINT)


## Ink of a card's price or status: teal in hand, ochre owned or affordable, red too dear.
func card_accent(index: int) -> Color:
	var owned: bool = game.workshop.owns(index)
	var spent: bool = index in game.workshop.purchased_utilities and not owned
	if game.workshop.equipped == index:
		return TEAL
	if owned or (game.workshop.tokens >= Workshop.STOCK[index]["cost"] and not spent):
		return OCHRE
	return INK_SOFT if spent else RED


## Full stats of the hovered (or equipped) item under the grid, on a torn strip.
func draw_workshop_detail(origin: Vector2, index: int) -> void:
	var item: Dictionary = Workshop.item_at(index)
	var width := shop_column() * 4 + 36
	var rect := Rect2(origin + Vector2(30, 140 + 5 * (shop_card_height() + 6) + 2), Vector2(width, 46))
	Paper.panel(self, rect, Paper.Style.TORN)
	var detail: String = item.get("detail", "")
	if detail.is_empty() and item.has("capacity"):
		detail = "%s · o‘q %d / zaxira %d · bosim %d · tezlik %d m/s · itarish %.1f" % [item["type"], item["capacity"],
			item["reserve"], item["pressure"], item["speed"], item["force"]]
		if item.has("armor_pierce"):
			detail += " · zirhni %d%% teshadi" % roundi(item["armor_pierce"] * 100.0)
		var stats := "Tana %d HP · Bosh %d HP" % [item["damage"], item["head"]]
		if item.has("drops"):
			stats = "%d tomchi  ·  %d HP / tomchi" % [item["drops"], item["damage"]]
		right_text(stats, rect.position + Vector2(rect.size.x - 14, 20), 13, INK)
	else:
		detail = "%s · %s" % [item.get("type", ""), detail]
	text(item["title"], rect.position + Vector2(14, 20), 17, OCHRE)
	text(fit_text(detail, display_font, 14, rect.size.x - 28), rect.position + Vector2(14, 39), 14, INK_SOFT)


## Right side of the workshop: a photo of the figure holding the item, taped to a sheet, with the
## item's name, price and hand-drawn stat bars.
func draw_workshop_preview(origin: Vector2, index: int) -> void:
	var rect := workshop_preview(origin)
	Paper.panel(self, rect, Paper.Style.SHEET)
	var photo := Rect2(rect.position + Vector2(16, 16), Vector2(rect.size.x - 32, minf(rect.size.y - 158, (rect.size.x - 32) * 4.0 / 3.0)))
	draw_rect(photo, Color("#e9dfc9"))
	if preview != null:
		var texture := preview.get_texture()
		var fit := minf(photo.size.x / ShopPreview.RESOLUTION.x, photo.size.y / ShopPreview.RESOLUTION.y)
		var board := Vector2(ShopPreview.RESOLUTION) * fit
		draw_texture_rect(texture, Rect2(photo.get_center() - board * 0.5, board), false)
	draw_rect(photo, Color(INK, 0.35), false, 1.0)
	Paper.tape(self, photo.position + Vector2(10, 2), 54, -0.6)
	Paper.tape(self, Vector2(photo.end.x - 10, photo.position.y + 2), 54, 0.6)
	if index < 0:
		return
	var item: Dictionary = Workshop.item_at(index)
	var at := Vector2(rect.position.x + 18, photo.end.y + 30)
	text(fit_text(item["title"], display_font, 24, rect.size.x - 100), at, 24, INK)
	if item.get("cost", 0) == 0:
		right_text("bepul", Vector2(rect.end.x - 18, at.y), 14, OCHRE)
	else:
		price(item["cost"], Vector2(rect.end.x - 18, at.y), 18, OCHRE if game.workshop.tokens >= item["cost"] else RED)
	text(item.get("type", ""), at + Vector2(0, 22), 15, INK_SOFT)
	if not item.has("capacity") or stat_peaks == Vector3.ZERO:
		return
	var values := [item["damage"] * item.get("drops", 1) / stat_peaks.x, (1.0 / item["interval"]) / stat_peaks.y,
		float(item["capacity"]) / stat_peaks.z]
	var labels := ["Zarar", "Tezlik", "Magazin"]
	for bar in range(3):
		var y := at.y + 46 + bar * 22
		if y > rect.end.y - 8:
			break
		text(labels[bar], Vector2(at.x, y), 15, INK)
		var track := Rect2(Vector2(at.x + 80, y - 11), Vector2(rect.size.x - 116, 10))
		draw_colored_polygon(PackedVector2Array([track.position, track.position + Vector2(track.size.x * values[bar], -1),
			track.position + Vector2(track.size.x * values[bar], track.size.y), track.position + Vector2(0, track.size.y + 1)]),
			Color(Paper.HIGHLIGHT, 0.9))
		draw_rect(track, Color(INK_SOFT, 0.8), false, 1.2)


func key_row(origin: Vector2, first_key: String, first_label: String, second_key: String, second_label: String) -> void:
	text(first_key, origin, 11, OCHRE, true)
	text(first_label, origin + Vector2(112, 0), 14, INK)
	text(second_key, origin + Vector2(232, 0), 11, OCHRE, true)
	text(second_label, origin + Vector2(322, 0), 14, INK)


## A word or two on a torn paper strip centred on `center` (prompts, notices, markers); `taped`
## adds a strip of tape on top.
func tag(value: String, center: Vector2, font_size: int, color: Color, taped := false) -> void:
	# Handwriting reads smaller than print at the same size: scraps get at least 14 px.
	font_size = maxi(font_size + 2, 14)
	var width := display_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 30.0
	var height := font_size + 14.0
	# Each notice is its own scrap: torn from a sheet, a notebook or a newspaper, stuck on slightly
	# askew. The kind and the tilt come from the text, so a message never jumps between frames.
	var key := value.hash()
	var scrap := Transform2D(Paper.tilt_for(key, 0.022), center)
	draw_set_transform_matrix(scrap)
	Paper.panel(self, Rect2(-Vector2(width, height) * 0.5, Vector2(width, height)), Paper.torn_for(key))
	center_text(value, Vector2(0, font_size * 0.36), font_size, color)
	if taped:
		for side in [-1.0, 1.0]:
			draw_set_transform_matrix(scrap * Transform2D(side * 0.5, Vector2(side * (width * 0.5 - 6), -height * 0.5 + 2)))
			Paper.panel(self, Rect2(-15, -9, 30, 18), Paper.Style.TAPE)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func text(value: String, point: Vector2, font_size: int, color: Color, mono: bool = false) -> void:
	var font := mono_font if mono else display_font
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Shortens `value` with an ellipsis so it fits in `width` pixels (the full text is in the detail line).
func fit_text(value: String, font: Font, font_size: int, width: float) -> String:
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return value
	var cut := value.length()
	while cut > 1 and font.get_string_size(value.left(cut).strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		cut -= 1
	return value.left(cut).strip_edges() + "…"


func center_text(value: String, point: Vector2, font_size: int, color: Color, mono: bool = false) -> void:
	var font := mono_font if mono else display_font
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	text(value, point - Vector2(width / 2, 0), font_size, color, mono)


## A price as the number and the token drawing, right-aligned on `point` (a text baseline).
## `part` 0 draws both, 1 only the token (icon pass), 2 only the number (writing pass).
func price(value: int, point: Vector2, font_size: int, color: Color, part := 0) -> void:
	var icon := font_size + 5.0
	if part != 2:
		WeaponIcons.draw_token(self, Rect2(point + Vector2(-icon, -font_size * 0.92), Vector2(icon, icon)), color)
	if part != 1:
		right_text(str(value), point - Vector2(icon + 3.0, 0), font_size, color)


func price_width(value: int, font_size: int) -> float:
	return mono_font.get_string_size(str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + font_size + 8.0


func right_text(value: String, point: Vector2, font_size: int, color: Color) -> void:
	var width := mono_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	text(value, point - Vector2(width, 0), font_size, color, true)
