extends RefCounted
## Static drawing helpers for the HUD's data panels (scoreboard, kill feed, round summary,
## damage direction, spectator bar). Every function takes the HUD Control as `hud` and draws
## through its text helpers, so these panels can be swapped out without touching game rules.

const SCOREBOARD_ROW := 24.0
const SCOREBOARD_HEADER := 40.0
const SCOREBOARD_TEAM_GAP := 12.0
const FEED_ROW := 30.0
## The kill feed starts under the top bar (stickers and the objective strip).
const FEED_TOP := 122.0
const Paper := preload("res://scripts/paper.gd")
const Avatar := preload("res://scripts/avatar.gd")
const WeaponIcons := preload("res://scripts/weapon_icons.gd")
const Workshop := preload("res://scripts/workshop.gd")
## Kill feed: weapon drawing size (2:1) and the square mark size is its height.
const FEED_ICON := Vector2(48, 22)
const FEED_GAP := 5.0


## Team ink on paper.
static func team_color(hud, team: int) -> Color:
	return Paper.TEAL if team == 0 else Paper.RED


static func scoreboard_height() -> float:
	return SCOREBOARD_HEADER + 2.0 * (26.0 + 5.0 * SCOREBOARD_ROW) + SCOREBOARD_TEAM_GAP


## Both teams with K/D/A, damage, MVPs and (own team only) tokens. Player's team on top.
static func draw_scoreboard(hud, rect: Rect2) -> void:
	var game = hud.game
	# A ruled sheet: one blue line under every row, team headings marked with a highlighter.
	Paper.panel(hud, rect, Paper.Style.SHEET)
	Paper.tape(hud, rect.position + Vector2(rect.size.x * 0.5, 2), 90, 0.02)
	var columns := column_positions(rect.size.x)
	var y := rect.position.y + 26.0
	hud.text("HISOB JADVALI · RAUND %d" % game.round_number, rect.position + Vector2(16, 26), 13, Paper.INK, true)
	var labels := ["O‘LD", "O‘LIM", "YORD", "ZARAR", "MVP", "JETON"]
	for index in range(labels.size()):
		hud.right_text(labels[index], Vector2(rect.position.x + columns[index], y), 10, Paper.INK_SOFT)
	y = rect.position.y + SCOREBOARD_HEADER
	var own: int = game.player.team
	for team in [own, 1 - own]:
		var color := team_color(hud, team)
		var members: Array = []
		var tokens := 0
		for actor in game.actors:
			if actor.team == team:
				members.append(actor)
				tokens += game.loadout_of(actor).tokens
		members.sort_custom(func(a, b) -> bool:
			if a.stats["kills"] != b.stats["kills"]:
				return a.stats["kills"] > b.stats["kills"]
			return a.stats["damage"] > b.stats["damage"])
		hud.draw_rect(Rect2(Vector2(rect.position.x + 8, y + 2), Vector2(rect.size.x - 16, 21)),
			Color(Paper.NOTE_MINT if team == 0 else Paper.NOTE_CORAL, 0.7))
		var heading := "%s · %d g‘alaba" % [game.TEAM_NAMES[team].to_upper(), game.round_wins[team]]
		if team == own:
			heading += " · jamoa jetoni %d" % tokens
		hud.text(heading, Vector2(rect.position.x + 16, y + 17), 12, color, true)
		y += 26.0
		for actor in members:
			draw_scoreboard_row(hud, rect, columns, y, actor, team == own)
			y += SCOREBOARD_ROW
		y += SCOREBOARD_TEAM_GAP


static func column_positions(width: float) -> Array:
	return [width - 352.0, width - 292.0, width - 232.0, width - 160.0, width - 96.0, width - 16.0]


static func draw_scoreboard_row(hud, rect: Rect2, columns: Array, y: float, actor, own_team: bool) -> void:
	var game = hud.game
	var color: Color = Paper.INK if actor.alive else Paper.INK_FAINT
	if actor == game.player:
		hud.draw_rect(Rect2(Vector2(rect.position.x + 8, y + 3), Vector2(rect.size.x - 16, SCOREBOARD_ROW - 4)), Color(Paper.HIGHLIGHT, 0.5))
	hud.draw_line(Vector2(rect.position.x + 10, y + SCOREBOARD_ROW), Vector2(rect.end.x - 10, y + SCOREBOARD_ROW),
		Color(Paper.BLUE, 0.22), 1.0)
	hud.draw_texture_rect(Avatar.texture_for(actor), Rect2(Vector2(rect.position.x + 12, y + 3), Vector2(18, 18)), false,
		Color.WHITE if actor.alive else Color(0.6, 0.58, 0.55))
	var name: String = actor.display_name
	if game.round_mvp == actor:
		name += "  ★"
	hud.text(name, Vector2(rect.position.x + 38, y + 17), 14, color)
	if not actor.alive and game.respawn_queue.has(actor):
		hud.text("qaytadi %d s" % ceili(game.respawn_queue[actor]), Vector2(rect.position.x + 150, y + 17), 10, Paper.TEAL, true)
	elif not actor.alive:
		hud.text("yiqilgan", Vector2(rect.position.x + 150, y + 17), 10, Paper.RED, true)
	elif own_team:
		# Teammates' armour as small pen drawings (faint when worn down below half).
		var worn = game.loadout_of(actor)
		var pieces := [[true, worn.vest, Workshop.VEST_POINTS], [false, worn.helmet, Workshop.HELMET_POINTS]]
		for piece_index in range(2):
			var piece: Array = pieces[piece_index]
			if int(piece[1]) > 0:
				var ink := Paper.BLUE if int(piece[1]) * 2 >= int(piece[2]) else Color(Paper.BLUE, 0.45)
				WeaponIcons.draw_armor(hud, piece[0], Rect2(Vector2(rect.position.x + 150 + piece_index * 20, y + 4), Vector2(17, 17)), ink, 1.4)
	var stats: Dictionary = actor.stats
	var values := [str(stats["kills"]), str(stats["deaths"]), str(stats["assists"]), str(stats["damage"]), str(stats["mvp"]),
		str(game.loadout_of(actor).tokens) if own_team else "—"]
	for index in range(values.size()):
		hud.right_text(values[index], Vector2(rect.position.x + columns[index], y + 17), 13, color)


## Kill feed in the top-right corner, newest at the bottom.
## One torn scrap per kill. Only names are written; the weapon is its pen drawing and every
## circumstance (assist, blind, jump, no scope, smoke, wall, head shot, a fall) has its own mark.
## Paper for every row is drawn first, then all icons (one texture), then the names.
static func draw_kill_feed(hud, screen: Vector2) -> void:
	var game = hud.game
	var rows: Array = []
	var y := FEED_TOP
	for entry in game.kill_feed:
		var killer = entry["killer"]
		var victim = entry["victim"]
		var pieces: Array = []
		if killer != null:
			pieces.append(["text", killer.display_name, team_color(hud, killer.team)])
			if entry["assist"] != null:
				pieces.append(["mark", WeaponIcons.Mark.ASSIST])
				pieces.append(["text", entry["assist"].display_name, team_color(hud, entry["assist"].team)])
			for flag in [["blind", WeaponIcons.Mark.BLIND], ["air", WeaponIcons.Mark.AIR], ["noscope", WeaponIcons.Mark.NOSCOPE]]:
				if entry.get(flag[0], false):
					pieces.append(["mark", flag[1]])
			var weapon := WeaponIcons.index_for_title(entry["weapon"])
			if weapon >= 0:
				pieces.append(["item", weapon])
			for flag in [["smoke", WeaponIcons.Mark.SMOKE], ["pierced", WeaponIcons.Mark.WALL], ["head", WeaponIcons.Mark.HEAD]]:
				if entry.get(flag[0], false):
					pieces.append(["mark", flag[1]])
		else:
			pieces.append(["mark", WeaponIcons.Mark.FALL])
		pieces.append(["text", victim.display_name, team_color(hud, victim.team)])
		var total := 20.0
		for piece in pieces:
			piece.append(feed_piece_width(hud, piece))
			total += piece[-1] + FEED_GAP
		total -= FEED_GAP
		var alpha := clampf(entry["life"] / 0.5, 0.0, 1.0)
		var box := Rect2(Vector2(screen.x - 27 - total, y), Vector2(total, FEED_ROW - 4))
		var involved: bool = killer == game.player or victim == game.player or entry["assist"] == game.player
		rows.append([box, pieces, alpha, involved, victim.display_name.hash()])
		y += FEED_ROW
	for row in rows:
		var scrap: Paper.Style = Paper.Style.TORN if row[3] else Paper.torn_for(row[4])
		Paper.panel(hud, row[0], scrap, Color(Paper.NOTE_YELLOW if row[3] else Color.WHITE, row[2]))
	for pass_index in range(2):
		for row in rows:
			var box: Rect2 = row[0]
			var x := box.position.x + 10.0
			var ink := Color(WeaponIcons.PEN, row[2])
			for piece in row[1]:
				var width: float = piece[-1]
				if pass_index == 0 and piece[0] == "item":
					WeaponIcons.draw_item(hud, piece[1], Rect2(Vector2(x, box.position.y + 1), Vector2(width, box.size.y - 2)), ink, true)
				elif pass_index == 0 and piece[0] == "mark":
					var mark_ink := Color(Paper.RED, row[2]) if piece[1] == WeaponIcons.Mark.HEAD else ink
					WeaponIcons.draw_mark(hud, piece[1], Rect2(Vector2(x, box.position.y + 2), Vector2(width, width)), mark_ink)
				elif pass_index == 1 and piece[0] == "text":
					hud.draw_string(hud.display_font, Vector2(x, box.position.y + 18), piece[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
						Color(piece[2], row[2]))
				x += width + FEED_GAP


static func feed_piece_width(hud, piece: Array) -> float:
	match piece[0]:
		"text":
			return hud.display_font.get_string_size(piece[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		"item":
			return FEED_ICON.x
	return FEED_ICON.y


static func draw_damage_marks(hud, center: Vector2) -> void:
	var game = hud.game
	var player = game.player
	for mark in game.damage_marks:
		var local: Vector3 = player.global_basis.inverse() * (Vector3(mark["from"]) - player.global_position)
		var angle := -PI / 2 + atan2(local.x, -local.z)
		var alpha := clampf(mark["life"] / game.DAMAGE_MARK_TIME, 0.0, 1.0)
		hud.draw_arc(center, 78.0, angle - 0.38, angle + 0.38, 18, Color(hud.CORAL, 0.85 * alpha), 6.0)


## Round result banner, reason, MVP, next-round tokens and series.
static func draw_round_summary(hud, rect: Rect2) -> void:
	var game = hud.game
	var winner: int = game.last_winner
	var color: Color = team_color(hud, winner) if winner >= 0 else Paper.OCHRE
	Paper.panel(hud, rect, Paper.Style.SHEET)
	Paper.tape(hud, rect.position + Vector2(18, 10), 46, -0.7)
	Paper.tape(hud, rect.position + Vector2(rect.size.x - 18, 10), 46, 0.7)
	var heading: String = game.round_result
	if game.match_finished and winner >= 0:
		heading = "%s seriyani yutdi" % game.TEAM_NAMES[winner]
	hud.text(("RAUND %d YAKUNI" % game.round_number) if not game.match_finished else "O‘YIN YAKUNI",
		rect.position + Vector2(28, 30), 12, Paper.INK_SOFT, true)
	hud.text(heading, rect.position + Vector2(26, 72), 34, color)
	# Winner's stamp in the corner.
	if winner >= 0:
		Paper.stamp(hud, rect.position + Vector2(rect.size.x - 70, 64), 34, Color(color, 0.8))
		hud.center_text("G‘OLIB", rect.position + Vector2(rect.size.x - 70, 68), 11, Color(color, 0.9), true)
	hud.text(game.round_reason, rect.position + Vector2(28, 100), 15, Paper.INK)
	var mvp = game.round_mvp
	var mvp_line := "Bu raundda MVP yo‘q"
	var mvp_x := 28.0
	if mvp != null:
		hud.draw_texture_rect(Avatar.texture_for(mvp), Rect2(rect.position + Vector2(28, 115), Vector2(22, 22)), false)
		mvp_x = 58.0
		mvp_line = "★ RAUND MVP · %s · %d o‘ldirish · %d zarar" % [mvp.display_name, mvp.stats["round_kills"],
			mvp.stats["round_damage"]]
		if game.mode == game.Mode.CORE and mvp == game.core.key_actor:
			mvp_line += " · yadro"
	hud.text(mvp_line, rect.position + Vector2(mvp_x, 132), 14, Paper.OCHRE if mvp != null else Paper.INK_SOFT)
	var series := "Seriya %d–%d" % [game.round_wins[0], game.round_wins[1]]
	if not game.match_finished:
		series += "  ·  Keyingi raund: %d jeton (%s)" % [game.projected_tokens(game.player), game.token_breakdown(game.player)]
		if game.mode == game.Mode.CORE and game.round_number == game.core.half_round:
			series += "  ·  tomonlar almashadi"
	hud.text(series, rect.position + Vector2(28, 160), 13, Paper.INK, true)


## Bottom label while the dead player watches a teammate.
static func draw_spectate_bar(hud, screen: Vector2) -> void:
	var game = hud.game
	var ally = game.spectate_ally()
	var rect := Rect2(Vector2(screen.x * 0.5 - 220, screen.y - 86), Vector2(440, 56))
	Paper.panel(hud, rect, Paper.Style.LABEL)
	# Who knocked the player out, with what, and how much paper they had left.
	var killer = game.player.last_attacker
	if is_instance_valid(killer) and killer != game.player:
		var line := "Sizni %s yiqitdi" % killer.display_name
		if not str(game.player.last_weapon).is_empty():
			line += " · %s" % game.player.last_weapon
		line += " · %d HP qoldi" % killer.hp if killer.alive else " · u ham yiqildi"
		hud.tag(line, Vector2(screen.x * 0.5, rect.position.y - 22), 13, Paper.RED)
	# Capture comeback: a big countdown above the bar while the player waits for it.
	if game.respawn_queue.has(game.player):
		hud.tag("Bazada qaytish: %d s" % ceili(game.respawn_queue[game.player]),
			Vector2(screen.x * 0.5, rect.position.y - 56), 18, Paper.TEAL, true)
	elif game.mode == game.Mode.CAPTURE and game.respawned.has(game.player):
		hud.tag("Bu raundda boshqa jon yo‘q", Vector2(screen.x * 0.5, rect.position.y - 56), 13, Paper.INK_SOFT)
	if ally == null:
		hud.center_text("Tirik jamoadosh qolmadi", rect.get_center() + Vector2(0, 6), 15, Paper.INK_SOFT)
		return
	hud.draw_texture_rect(Avatar.texture_for(ally), Rect2(rect.position + Vector2(12, 10), Vector2(36, 36)), false)
	hud.text("KUZATILMOQDA", rect.position + Vector2(58, 22), 10, Paper.INK_SOFT, true)
	hud.text(ally.display_name, rect.position + Vector2(58, 45), 19, Paper.INK)
	hud.right_text("%03d HP · %s" % [ally.hp, game.held_title(ally)], rect.position + Vector2(rect.size.x - 16, 26), 13, Paper.TEAL)
	hud.right_text("%s / %s · keyingisi" % [hud.key("fire"), hud.key("jump")], rect.position + Vector2(rect.size.x - 16, 46),
		11, Paper.INK_SOFT)
