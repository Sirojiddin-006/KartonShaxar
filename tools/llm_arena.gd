extends SceneTree
## Lockstep playtest harness: external agents (LLM subagents) drive chosen bots with high-level
## commands while movement, aim and shooting stay in the normal bot code.
##
## godot --headless --path . --fixed-fps 60 --script res://tools/llm_arena.gd -- \
##     --mode=capture --seed=27019 --rounds=6 --step=6 --dir=/abs/session --controlled=0:1,0:3,1:1,1:3
##
## Protocol (all files in --dir):
##   tick.txt              "<tick> <phase>"  (phase: buy | play | round_end | final); written last
##   obs_<t>_<s>.txt       observation for team t, slot s for the current tick
##   cmd_<t>_<s>_<tick>.json  the agent's command for that tick (tools/llm_turn.sh writes it)
##   chat_<t>.txt, notes_<t>_<s>.md, events.jsonl, summary.json, final.txt

const StreetLayout := preload("res://scripts/street_layout.gd")
const Workshop := preload("res://scripts/workshop.gd")
const Throwable := preload("res://scripts/throwable.gd")
const TEAM_NAMES := ["Yalpiz", "Marjon"]
const TEAM_LETTERS := ["Y", "M"]
const UTILITY_NAMES := {15: "grenade", 16: "smoke", 17: "flash", 18: "decoy"}
const ZONES := ["home", "own", "middle", "enemy", "enemy-home"]

var game
var options := {"mode": "capture", "seed": "27019", "rounds": "6", "step": "6", "dir": "", "half": "0",
	"controlled": "0:1,0:3,1:1,1:3", "timeout": "240", "level": "2"}
var dir := ""
var controlled: Array = []
var tick := 0
var pending_events: Array[String] = []
var feedback: Dictionary = {}
var summary := {"rounds": [], "timeouts": {}, "commands": {}, "rejected": {}}
var round_stats: Dictionary = {}
var last_hp: Dictionary = {}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	dir = options["dir"]
	if dir.is_empty():
		push_error("--dir is required")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	call_deferred("run")


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.autoplay = true
	game.bot_level = int(options["level"])
	game.mode = game.Mode.CORE if options["mode"] == "core" else game.Mode.CAPTURE
	if int(options["half"]) > 0:
		game.core.half_round = int(options["half"])
	game.event_sink = on_event
	game.build_match(int(options["seed"]))
	for pair in options["controlled"].split(","):
		var bits: PackedStringArray = pair.split(":")
		var actor = actor_at(int(bits[0]), int(bits[1]))
		controlled.append(actor)
		summary["timeouts"][label(actor)] = 0
		summary["commands"][label(actor)] = 0
		summary["rejected"][label(actor)] = 0
	var step_seconds := float(options["step"])
	var round_cap := int(options["rounds"])
	var rounds := 0
	while true:
		mark_controlled()
		start_round_stats()
		await turn("buy")
		game.set_running(true)
		var since_turn := 0.0
		while not game.finished:
			await physics_frame
			since_turn += 1.0 / 60.0
			if game.round_remaining <= -1.0:
				break
			if since_turn >= step_seconds and not game.finished:
				since_turn = 0.0
				game.set_running(false)
				await turn("play")
				if not game.finished:
					game.set_running(true)
		if not game.finished:
			game.end_round()
		await process_frame
		rounds += 1
		finish_round_stats()
		await turn("round_end")
		if game.match_finished or rounds >= round_cap:
			break
		game.next_round()
		game.set_running(false)
	write_text("summary.json", JSON.stringify(summary, "  "))
	for actor in controlled:
		write_text("obs_%d_%d.txt" % [actor.team, actor.slot], final_text(actor))
	write_text("final.txt", final_text(null))
	tick += 1
	write_text("tick.txt", "%d final" % tick)
	print("LLM ARENA done: ", JSON.stringify(summary["rounds"]))
	quit(0)


func actor_at(team: int, slot: int):
	for actor in game.actors:
		if actor.team == team and actor.slot == slot:
			return actor
	return null


func mark_controlled() -> void:
	for brain in game.team_brains:
		brain.controlled.clear()
	for actor in controlled:
		game.team_brains[actor.team].controlled[actor] = true


func label(actor) -> String:
	if actor == null or not is_instance_valid(actor):
		return "?"
	return "%s%d" % [TEAM_LETTERS[actor.team], actor.slot]


# ---- turn: write observations, wait for commands, apply ------------------------------------

func turn(phase: String) -> void:
	tick += 1
	for actor in controlled:
		write_text("obs_%d_%d.txt" % [actor.team, actor.slot], observation(actor, phase))
	pending_events.clear()
	write_text("tick.txt", "%d %s" % [tick, phase])
	var deadline := Time.get_ticks_msec() + int(options["timeout"]) * 1000
	var waiting: Array = controlled.duplicate()
	while not waiting.is_empty() and Time.get_ticks_msec() < deadline:
		for index in range(waiting.size() - 1, -1, -1):
			if FileAccess.file_exists(command_path(waiting[index])):
				waiting.remove_at(index)
		if not waiting.is_empty():
			OS.delay_msec(200)
	for actor in waiting:
		summary["timeouts"][label(actor)] += 1
	feedback.clear()
	for actor in controlled:
		var path := command_path(actor)
		if not FileAccess.file_exists(path):
			feedback[actor] = "no command received in time; your bot followed the team AI"
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY:
			feedback[actor] = "REJECTED: command was not a JSON object"
			summary["rejected"][label(actor)] += 1
			continue
		summary["commands"][label(actor)] += 1
		feedback[actor] = apply_command(actor, data, phase)
	await process_frame


func command_path(actor) -> String:
	return dir.path_join("cmd_%d_%d_%d.json" % [actor.team, actor.slot, tick])


func apply_command(actor, data: Dictionary, phase: String) -> String:
	var results: Array[String] = []
	var brain = game.team_brains[actor.team]
	if data.has("say") and str(data["say"]).strip_edges() != "":
		append_text("chat_%d.txt" % actor.team, "[t%d %s] %s\n" % [tick, label(actor), str(data["say"]).strip_edges()])
	if data.has("note") and str(data["note"]).strip_edges() != "":
		append_text("notes_%d_%d.md" % [actor.team, actor.slot], "- r%d t%d (%s): %s\n" % [game.round_number, tick, phase, str(data["note"]).strip_edges()])
	if data.has("buy"):
		results.append(apply_buy(actor, data["buy"], phase))
	if not actor.alive:
		return "; ".join(results) if not results.is_empty() else "ok (you are out this round)"
	if phase == "round_end":
		return "; ".join(results) if not results.is_empty() else "ok"
	if data.get("take_core", false):
		results.append(take_core(actor))
	var goal := -1
	var target := ""
	if data.get("retreat", false):
		target = "base"
	if data.has("go"):
		target = str(data["go"])
	if not target.is_empty():
		goal = resolve(actor, target)
		if goal < 0:
			results.append("REJECTED go '%s': unknown place" % target)
			summary["rejected"][label(actor)] += 1
	var hold: bool = data.get("hold", false)
	if goal >= 0 or data.has("hold"):
		if goal < 0:
			var current: Dictionary = brain.orders.get(actor, {})
			goal = game.arena.layout.nearest_point(actor.position) if hold or current.is_empty() else int(current["goal"])
		var new_order: Dictionary = brain.order([], goal, 0.0, brain.role_of(actor), hold)
		new_order["site"] = target if target in ["A", "B"] else ""
		brain.orders[actor] = new_order
		results.append("moving to %s%s" % [target if not target.is_empty() else "current spot", " then holding" if hold else ""])
	if data.has("fold"):
		results.append(start_fold(actor, data["fold"]))
	if data.has("throw") and typeof(data["throw"]) == TYPE_DICTIONARY:
		results.append(apply_throw(actor, data["throw"]))
	if data.get("drop", false):
		results.append(apply_drop(actor))
	if data.get("pickup", false):
		results.append(apply_pickup(actor))
	return "; ".join(results) if not results.is_empty() else "ok (no change, keep current order)"


func apply_buy(actor, items, phase: String) -> String:
	if phase != "buy":
		return "REJECTED buy: only allowed in the buy phase"
	if typeof(items) != TYPE_ARRAY:
		return "REJECTED buy: expected a list of item numbers"
	var old: Workshop = actor.loadout
	var budget: int = old.tokens
	for index in [old.slots[Workshop.Slot.PISTOL], old.slots[Workshop.Slot.PRIMARY]]:
		if index > 0:
			budget += int(Workshop.STOCK[index]["cost"])
	for index in old.utilities:
		budget += int(Workshop.STOCK[index]["cost"])
	var fresh := Workshop.new()
	fresh.tokens = budget
	var bought: Array[String] = []
	for item in items:
		var index := int(item)
		if index < 0 or index >= Workshop.FIRST_UTILITY + 4:
			bought.append("#%d invalid" % index)
			continue
		var message := fresh.select_item(index)
		bought.append("%s: %s" % [Workshop.STOCK[index]["title"], message])
	fresh.equip_slot(Workshop.Slot.PRIMARY if fresh.slots[Workshop.Slot.PRIMARY] >= 0 else Workshop.Slot.PISTOL)
	actor.loadout = fresh
	actor.equip_bot_weapon(fresh.slots[Workshop.Slot.PRIMARY] if fresh.slots[Workshop.Slot.PRIMARY] >= 0 else fresh.slots[Workshop.Slot.PISTOL])
	return "buy -> %s (tokens left %d)" % [", ".join(bought), fresh.tokens]


func take_core(actor) -> String:
	if game.mode != game.Mode.CORE:
		return "REJECTED take_core: not core mode"
	var core = game.core
	if actor.team != core.attackers():
		return "REJECTED take_core: your team defends"
	if core.state != core.State.CARRIED:
		return "REJECTED take_core: core is %s. A dropped core is picked up by walking over it: send {\"go\":\"core\"}" % core.State.keys()[core.state]
	if core.carrier == actor:
		return "you already carry the core"
	if is_instance_valid(core.carrier) and core.carrier.position.distance_to(actor.position) > 3.0 and game.round_remaining < game.round_time() - 1.0:
		return "REJECTED take_core: stand within 3 m of the carrier %s" % label(core.carrier)
	core.carrier = actor
	game.log_event("core_handoff", {"actor": actor})
	return "you now carry the core"


func apply_throw(actor, plan: Dictionary) -> String:
	var kind := str(plan.get("kind", ""))
	var index := -1
	for key in UTILITY_NAMES:
		if UTILITY_NAMES[key] == kind:
			index = key
	if index < 0:
		return "REJECTED throw: kind must be grenade|smoke|flash|decoy"
	if not actor.loadout.utilities.has(index):
		return "REJECTED throw: you have no %s" % kind
	var goal := resolve(actor, str(plan.get("at", "")))
	if goal < 0:
		return "REJECTED throw: unknown place '%s'" % str(plan.get("at", ""))
	var point: Vector3 = game.arena.layout.waypoints.get_point_position(goal)
	if game.bot_throw(actor, index, point):
		game.log_event("throw", {"actor": actor, "kind": kind, "at": place_name(point, actor.team)})
		return "threw %s at %s" % [kind, place_name(point, actor.team)]
	var reach: float = Throwable.DECOY_MAX_THROW if index == 18 else Throwable.MAX_THROW
	var distance := Vector2(point.x - actor.position.x, point.z - actor.position.z).length()
	if distance > reach + 1.0:
		return "throw failed: %s target is %.0f m away, max reach is %.1f m; move closer first" % [kind, distance, reach]
	return "throw failed: no clear arc to %s from here (walls in the way); try another spot" % plan.get("at", "")


func start_fold(actor, value) -> String:
	var index := fold_index(str(value))
	var arena = game.arena
	if index < 0 or index >= arena.panels.size() + arena.bridges.size():
		return "REJECTED fold: unknown panel/bridge '%s'" % str(value)
	if not arena.can_toggle(index, actor.team):
		return "REJECTED fold: %s is LOCKED, the enemy owns its key post L%d (take the post first)" % [fold_name(index),
			int(arena.layout.posts[arena.key_post(index)]["lane"]) + 1]
	var brain = game.team_brains[actor.team]
	var want_open: bool = not brain.is_open(index)
	if not brain.assign_fold(index, want_open, actor):
		return "fold failed: no route to %s" % fold_name(index)
	return "walking to %s to %s it" % [fold_name(index), "open" if want_open else "close"]


func apply_pickup(actor) -> String:
	var pickup = game.nearest_pickup(actor, 8.0)
	if pickup == null:
		return "REJECTED pickup: no weapon within 8 m"
	var distance := Vector2(pickup.position.x - actor.position.x, pickup.position.z - actor.position.z).length()
	if distance > game.PICKUP_RANGE + 0.5:
		var brain = game.team_brains[actor.team]
		brain.orders[actor] = brain.order([], game.arena.layout.nearest_point(pickup.position), 0.0, brain.role_of(actor), true)
		return "walking to the %s (%.0f m); send pickup again when there" % [pickup.title(), distance]
	var title: String = pickup.title()
	game.take_pickup(actor, pickup)
	return "picked up %s" % title


func apply_drop(actor) -> String:
	var index: int = game.droppable_weapon(actor)
	if index < 0:
		return "REJECTED drop: nothing to drop"
	game.drop_weapon(actor, index, -actor.global_basis.z * 3.0 + Vector3.UP * 1.5)
	actor.equip_bot_weapon(actor.loadout.slots[Workshop.Slot.PISTOL] if actor.loadout.slots[Workshop.Slot.PISTOL] >= 0 else 0)
	return "dropped %s" % Workshop.STOCK[index]["title"]


func fold_index(text: String) -> int:
	var arena = game.arena
	if text.begins_with("panel"):
		var panel := int(text.trim_prefix("panel"))
		return panel if panel >= 0 and panel < arena.panels.size() else -1
	if text.begins_with("bridge"):
		var bridge := int(text.trim_prefix("bridge"))
		return arena.panels.size() + bridge if bridge >= 0 and bridge < arena.bridges.size() else -1
	return int(text) if text.is_valid_int() else -1


func fold_point(index: int) -> Vector3:
	var arena = game.arena
	if index < arena.panels.size():
		return arena.panels[index]["point"]
	return arena.bridges[index - arena.panels.size()].position


func fold_name(index: int) -> String:
	var count: int = game.arena.panels.size()
	return "panel%d" % index if index < count else "bridge%d" % (index - count)


# ---- places --------------------------------------------------------------------------------

## Waypoint id for a place name, or -1. Names: center, A, B, base, enemy_base, core,
## L<n>:<zone> (zone = home|own|middle|enemy|enemy-home), panel<i>, bridge<i>, "<col>,<row>", ally Y2/M3.
func resolve(actor, text: String) -> int:
	var layout = game.arena.layout
	var brain = game.team_brains[actor.team]
	text = text.strip_edges()
	var lower := text.to_lower()
	match lower:
		"center", "markaz":
			return layout.goals[actor.team][actor.slot]
		"base":
			return layout.nearest_point(game.arena.spawn_point(actor.team, actor.slot))
		"enemy_base", "enemy-base":
			return layout.nearest_point(game.arena.spawn_point(1 - actor.team, actor.slot))
		"core":
			if game.mode != game.Mode.CORE:
				return -1
			return layout.nearest_point(game.core.core_position)
		"a", "b":
			if game.mode != game.Mode.CORE:
				return -1
			return brain.site_goals(text.to_upper())[actor.slot]
	if lower.begins_with("post") and lower.trim_prefix("post").is_valid_int():
		var post := int(lower.trim_prefix("post"))
		if post < 0 or post >= layout.posts.size():
			return -1
		return layout.point_at_cell(layout.posts[post]["cell"])
	if lower.begins_with("panel") or lower.begins_with("bridge"):
		var index := fold_index(lower)
		if index < 0 or index >= game.arena.panels.size() + game.arena.bridges.size():
			return -1
		return layout.nearest_point(fold_point(index))
	if lower.begins_with("l") and ":" in lower:
		var bits := lower.trim_prefix("l").split(":")
		var lane := int(bits[0]) - 1
		var zone := ZONES.find(bits[1])
		if lane < 0 or lane >= layout.lane_count or zone < 0:
			return -1
		var half: int = actor.team if zone < 2 else (1 - actor.team)
		var depth: int = [2, 6, 10, 6, 2][zone]
		return brain.lane_anchor(lane, half, depth)
	if "," in lower:
		var bits := lower.split(",")
		if bits.size() == 2 and bits[0].strip_edges().is_valid_int() and bits[1].strip_edges().is_valid_int():
			var cell := Vector2i(int(bits[0]), int(bits[1]))
			if not StreetLayout.inside(cell):
				return -1
			var id: int = layout.point_at_cell(cell)
			return id if id >= 0 else layout.nearest_point(StreetLayout.world(cell))
	for other in game.actors:
		if label(other).to_lower() == lower and other.team == actor.team:
			return layout.nearest_point(other.position)
	return -1


func place_name(point: Vector3, viewer_team: int) -> String:
	var layout = game.arena.layout
	var cell := StreetLayout.cell_at(point)
	var coord := "(%d,%d)" % [cell.x, cell.y]
	if absf(point.x) < 3.85 and absf(point.z) < 3.43:
		return "center " + coord
	var kind: int = layout.kind(cell)
	if kind == StreetLayout.Cell.SITE and game.mode == game.Mode.CORE:
		for site in layout.sites:
			if cell in site["cells"]:
				var active: bool = game.mode == game.Mode.CORE and site["team"] == game.core.defenders()
				return "site %s%s %s" % [site["name"], "" if active else "(inactive)", coord]
	var rows_from_home: int = cell.y if viewer_team == 0 else StreetLayout.NZ - 1 - cell.y
	var zone := "middle"
	if rows_from_home <= 3:
		zone = "home"
	elif rows_from_home <= 7:
		zone = "own"
	elif rows_from_home >= 17:
		zone = "enemy-home"
	elif rows_from_home >= 13:
		zone = "enemy"
	if kind == StreetLayout.Cell.BASE:
		return ("your base " if rows_from_home < 10 else "enemy base ") + coord
	var lane: int = layout.lane_of[cell.y * StreetLayout.NX + cell.x] if StreetLayout.inside(cell) else -1
	var extra := ""
	match kind:
		StreetLayout.Cell.CRAWL:
			extra = " tunnel"
		StreetLayout.Cell.BRIDGE:
			extra = " bridge"
		StreetLayout.Cell.GATE:
			extra = " gate"
	if lane >= 0:
		return "L%d:%s%s %s" % [lane + 1, zone, extra, coord]
	return "%s%s %s" % [zone, extra, coord]


func ascii_map(viewer_team: int) -> String:
	var layout = game.arena.layout
	var lines: Array[String] = []
	lines.append("Map %s (%d lanes). Columns 0-%d left->right, rows 0-%d. Yalpiz (team 0) home = row 0 (bottom), Marjon (team 1) home = row %d (top). You are %s." % [
		layout.title, layout.lane_count, StreetLayout.NX - 1, StreetLayout.NZ - 1, StreetLayout.NZ - 1, TEAM_NAMES[viewer_team]])
	lines.append("Legend: # wall, 1-3 lane street, . open street/plaza, C center zone, b base, A/B site (a/b = inactive), g panel gate, = bridge, t crawl tunnel")
	var header := "    "
	for i in range(StreetLayout.NX):
		header += str(i % 10)
	lines.append(header)
	for j in range(StreetLayout.NZ - 1, -1, -1):
		var row := "%3d " % j
		for i in range(StreetLayout.NX):
			var cell := Vector2i(i, j)
			var kind: int = layout.kind(cell)
			var glyph := "."
			match kind:
				StreetLayout.Cell.WALL:
					glyph = "#"
				StreetLayout.Cell.BASE:
					glyph = "b"
				StreetLayout.Cell.CRAWL:
					glyph = "t"
				StreetLayout.Cell.GATE:
					glyph = "g"
				StreetLayout.Cell.BRIDGE:
					glyph = "="
				StreetLayout.Cell.SITE:
					glyph = "?"
					for site in layout.sites:
						if cell in site["cells"]:
							var active: bool = game.mode == game.Mode.CORE and site["team"] == game.core.defenders()
							glyph = (site["name"] if active else site["name"].to_lower()) if game.mode == game.Mode.CORE else "."
				_:
					var lane: int = layout.lane_of[j * StreetLayout.NX + i]
					if lane >= 0:
						glyph = str(lane + 1)
			if StreetLayout.world(cell).length() < 4.0:
				glyph = "C"
			row += glyph
		lines.append(row)
	return "\n".join(lines)


# ---- observation text ------------------------------------------------------------------------

func observation(actor, phase: String) -> String:
	var lines: Array[String] = []
	var team: int = actor.team
	var brain = game.team_brains[team]
	lines.append("=== TICK %d | phase: %s | round %d | you are %s (team %s, slot %d) ===" % [tick, phase, game.round_number, label(actor), TEAM_NAMES[team], actor.slot])
	lines.append(mode_line(team))
	lines.append("Round wins: %s %d - %d %s (match is first to %d, this playtest stops after %s rounds). Time left: %.0f s of %.0f." % [
		TEAM_NAMES[0], game.round_wins[0], game.round_wins[1], TEAM_NAMES[1], game.series_target(), options["rounds"], game.round_remaining, game.round_time()])
	if feedback.has(actor):
		lines.append("Result of your last command: " + str(feedback[actor]))
	if phase == "buy" or tick <= 2:
		lines.append("")
		lines.append(ascii_map(team))
		lines.append(objects_text(team))
	if phase == "buy":
		lines.append("")
		lines.append(shop_text(actor))
	if phase == "round_end":
		lines.append("")
		lines.append("ROUND OVER: %s (winner: %s)." % [game.round_result, TEAM_NAMES[game.last_winner] if game.last_winner >= 0 else "none"])
		lines.append(round_stats_text())
		lines.append("Reply with {\"note\": \"...\"} describing problems/ideas you noticed this round (rules, balance, map, bots, map control).")
	lines.append("")
	if actor.alive:
		lines.append("YOU: %s | HP %d | weapon %s | ammo %d%% | utilities [%s] | tokens %d | bot action: %s" % [
			place_name(actor.position, team), actor.hp, weapon_title(actor), roundi(actor.ammo_ratio() * 100.0),
			", ".join(utility_list(actor)), actor.loadout.tokens, actor.brain.ACTION_NAMES[actor.brain.action]])
		if int(last_hp.get(actor, actor.hp)) > actor.hp and actor.last_hit_from != Vector3.INF:
			lines.append("You lost %d HP since the last tick; the last shot came from %s (%.0f m away)." % [
				int(last_hp[actor]) - actor.hp, place_name(actor.last_hit_from, team), actor.last_hit_from.distance_to(actor.position)])
		last_hp[actor] = actor.hp
		var current: Dictionary = brain.orders.get(actor, {})
		if not current.is_empty():
			var goal_point: Vector3 = game.arena.layout.waypoints.get_point_position(current["goal"])
			lines.append("Your current order: go to %s%s (role %s)." % [place_name(goal_point, team), ", hold there" if current["hold"] else "", brain.ROLE_NAMES[current["role"]]])
			if current.has("fold"):
				lines.append("Fold job in progress: walking to %s to %s it (%.0f s so far, gives up after %.0f s)." % [
					fold_name(current["fold"]), "open" if current["fold_open"] else "close",
					brain.clock - float(current["fold_time"]), brain.FOLD_GIVE_UP])
	else:
		lines.append("YOU ARE OUT for this round (spectating). Send {} or a note.")
	lines.append("Teammates:")
	for mate in game.actors:
		if mate.team != team or mate == actor:
			continue
		if not mate.alive:
			lines.append("  %s: down" % label(mate))
			continue
		lines.append("  %s%s: %s | HP %d | %s | %s" % [label(mate), " (agent)" if mate in controlled else " (bot)",
			place_name(mate.position, team), mate.hp, weapon_title(mate), mate.brain.ACTION_NAMES[mate.brain.action]])
	lines.append("Enemies alive: %d. Known enemy positions (team callouts):" % game.alive_counts[1 - team])
	var perception = brain.perception
	var any := false
	for key in perception.sightings:
		var sighting: Dictionary = perception.sightings[key]
		if perception.clock < sighting["shared"]:
			continue
		var point: Vector3 = sighting["position"]
		lines.append("  %s, %.0f m from you, seen %.0f s ago" % [place_name(point, team), point.distance_to(actor.position), perception.clock - sighting["time"]])
		any = true
	if not any:
		lines.append("  none")
	if phase == "play":
		lines.append(objects_text(team))
	var chat := read_text("chat_%d.txt" % team)
	if not chat.is_empty():
		var chat_lines := chat.strip_edges().split("\n")
		lines.append("Team chat (latest):")
		for index in range(maxi(0, chat_lines.size() - 6), chat_lines.size()):
			lines.append("  " + chat_lines[index])
	if not pending_events.is_empty():
		lines.append("Events since last tick:")
		for event in pending_events:
			lines.append("  " + event)
	lines.append("")
	lines.append(command_help(phase))
	return "\n".join(lines) + "\n"


func mode_line(team: int) -> String:
	if game.mode != game.Mode.CORE:
		var owner: String = "nobody" if game.capture_owner < 0 else TEAM_NAMES[game.capture_owner]
		return "MODE Markaz (capture): the team with more players in the center zone scores (faster with more players and fewer enemies inside; equal numbers score nothing); %d points wins the round. A wipe does not: the survivors get at most %d s to pass the fallen team's points in the center (they win at once when ahead), else points at time-out. Points %s %.1f - %.1f %s. Zone held by: %s (inside: %d vs %d)." % [
			int(game.TARGET_SCORE), int(game.SWEEP_TIME), TEAM_NAMES[0], game.scores[0], game.scores[1], TEAM_NAMES[1], owner, game.occupants[0], game.occupants[1]]
	var core = game.core
	var side := "ATTACK" if core.attackers() == team else "DEFEND"
	var text := "MODE Suv yadrosi (core): your team is on %s. Attackers carry the core to site A or B of the defenders and plant it (%.0f s); it bursts after %.0f s unless a defender seals it: stand next to it ({\"go\":\"core\"}) with no enemy in sight for %.0f s (%.0f s with a seal kit). Once planted, wiping the attackers does not win: the core must still be sealed. Sides swap after round %d. Core: %s" % [
		side, core.PLANT_TIME, core.CORE_TIME, core.SEAL_TIME, core.SEAL_TIME_KIT, core.half_round, core.State.keys()[core.state]]
	match core.state:
		core.State.CARRIED:
			if core.attackers() == team:
				text += " (carrier %s; planned site %s)" % [label(core.carrier), ["A", "B"][core.target_site]]
		core.State.DROPPED:
			text += " on the ground at %s" % place_name(core.core_position, team)
			if core.attackers() == team:
				text += " (an attacker picks it up by walking over it: {\"go\":\"core\"}; if nobody plants before time runs out, the defenders win)"
		core.State.PLANTED:
			text += " on site %s, %.0f s left%s" % [core.site["name"], core.timer, " (lid used)" if core.lid_used else ""]
			if is_instance_valid(core.user):
				text += "; %s is sealing it (%.1f of %.0f s)" % [label(core.user), core.progress, core.seal_time(core.user)]
	return text + "."


func objects_text(team: int) -> String:
	var arena = game.arena
	var parts: Array[String] = []
	for index in range(arena.panels.size()):
		var panel: Dictionary = arena.panels[index]
		parts.append("panel%d at %s: %s" % [index, place_name(panel["point"], team), "RAISED (path blocked, cover)" if panel["raised"] else "FOLDED (path open)"])
	for index in range(arena.bridges.size()):
		var bridge = arena.bridges[index]
		parts.append("bridge%d at %s: %s" % [index, place_name(bridge.position, team), "DOWN (walkable)" if bridge.open else "UP (cover, not walkable)"])
	var text := "Panels/bridges: none on this map." if parts.is_empty() else "Panels/bridges (fold with {\"fold\":\"panel0\"}): " + "; ".join(parts)
	var posts: Array[String] = []
	for index in range(arena.posts.size()):
		var state: Dictionary = arena.posts[index]
		var owner := "neutral" if state["owner"] < 0 else ("YOURS" if state["owner"] == team else "ENEMY")
		var keyed: Array[String] = []
		for toggle in range(arena.panels.size() + arena.bridges.size()):
			if arena.key_post(toggle) == index:
				keyed.append(fold_name(toggle))
		posts.append("post%d (lane L%d) at %s: %s%s, keys [%s]" % [index, int(arena.layout.posts[index]["lane"]) + 1,
			place_name(arena.layout.posts[index]["point"], team), owner,
			" (being taken by %s %.0f%%)" % [TEAM_NAMES[state["team"]], 100.0 * state["progress"] / game.POST_TIME] if state["team"] >= 0 and state["progress"] > 0.0 else "",
			", ".join(keyed)])
	text += "\nLane posts (stand alone in the ring 3 s to take one; the owner team alone can fold the panels/bridges it keys; go to one with {\"go\":\"post0\"}): " + ("; ".join(posts) if not posts.is_empty() else "none")
	var weapons: Array[String] = []
	for pickup in game.pickups:
		if is_instance_valid(pickup):
			weapons.append("%s at %s" % [pickup.title(), place_name(pickup.position, team)])
	if not weapons.is_empty():
		text += "\nWeapons on the ground (walk there, then {\"pickup\":true}): " + "; ".join(weapons)
	return text


func shop_text(actor) -> String:
	var lines: Array[String] = ["SHOP (buy phase). Your bot already auto-bought; send {\"buy\":[ids]} to replace it. Budget = your tokens + current gear value."]
	var row: Array[String] = []
	for index in range(Workshop.FIRST_UTILITY + 4):
		var item: Dictionary = Workshop.STOCK[index]
		var tag := "pistol" if index < 5 else ("smg/shotgun" if index < 10 else ("rifle/sniper" if index < 15 else "utility"))
		row.append("%d %s [%s] %dt" % [index, item["title"], tag, int(item["cost"])])
	lines.append("  " + " | ".join(row))
	return "\n".join(lines)


func command_help(phase: String) -> String:
	return "COMMAND (JSON object, all keys optional; {} = keep current order): go:<place>, hold:true, retreat:true, fold:\"panel0\"|\"bridge0\" (opens a closed one, closes an open one), throw:{kind:grenade|smoke|flash|decoy, at:<place>} (max reach 13.5 m, about 2 map cells: one cell is 6 m; checked when the command arrives, so walk closer first), take_core:true, pickup:true, drop:true, buy:[ids] (buy phase only), say:\"to team\" (read only by the other agent on your team; AI bots ignore chat), note:\"playtest feedback\". Places: center, A, B, core, base, enemy_base, post<i>, L<n>:<home|own|middle|enemy|enemy-home>, panel<i>, bridge<i>, \"<col>,<row>\", teammate label (e.g. Y3)."


func weapon_title(actor) -> String:
	var slots: Array = actor.loadout.slots
	var index: int = slots[Workshop.Slot.PRIMARY] if slots[Workshop.Slot.PRIMARY] >= 0 else slots[Workshop.Slot.PISTOL]
	return Workshop.STOCK[index]["title"] if index >= 0 else "none"


func utility_list(actor) -> Array[String]:
	var result: Array[String] = []
	for index in actor.loadout.utilities:
		result.append(UTILITY_NAMES.get(index, str(index)))
	return result


func final_text(_actor) -> String:
	var lines: Array[String] = ["=== MATCH OVER ===", "Round wins: %s %d - %d %s." % [TEAM_NAMES[0], game.round_wins[0], game.round_wins[1], TEAM_NAMES[1]]]
	for entry in summary["rounds"]:
		lines.append("  round %d: %s" % [entry["round"], entry["text"]])
	lines.append("Now write your final playtest report (see your instructions). Do not call the turn tool again.")
	return "\n".join(lines) + "\n"


# ---- events and stats -------------------------------------------------------------------------

func on_event(kind: String, data: Dictionary) -> void:
	var record := {"tick": tick, "round": game.round_number, "time": snappedf(game.round_elapsed, 0.1), "kind": kind}
	var text := ""
	match kind:
		"kill":
			var victim = data["victim"]
			var killer = data["killer"]
			record["victim"] = label(victim)
			record["killer"] = label(killer) if killer != null and is_instance_valid(killer) else "?"
			record["place"] = place_name(data["position"], 0)
			text = "%s was knocked out by %s at %s" % [record["victim"], record["killer"], place_name(data["position"], 0)]
			if round_stats.has("kills"):
				round_stats["kills"][victim.team] += 1
		"fold":
			record["actor"] = label(data["actor"])
			record["index"] = data["index"]
			record["result"] = data["result"]
			text = "%s folded %s (%s)" % [record["actor"], fold_name(data["index"]), data["result"]]
			if data["actor"] in controlled:
				feedback[data["actor"]] = text
			if round_stats.has("folds"):
				round_stats["folds"] += 1
		"plant":
			record["site"] = data["site"]
			text = "core planted on site %s" % data["site"]
		"seal":
			record["actor"] = label(data["actor"])
			text = "core sealed by %s" % record["actor"]
		"burst":
			text = "core burst"
		"throw":
			record["actor"] = label(data["actor"])
			record["what"] = data["kind"]
			text = "%s threw %s at %s" % [record["actor"], data["kind"], data["at"]]
		"post":
			record["lane"] = data["lane"]
			record["team"] = data["team"]
			text = "%s took post L%d" % [TEAM_NAMES[data["team"]], data["lane"]]
			if round_stats.has("posts"):
				round_stats["posts"] += 1
		"fold_fail":
			record["actor"] = label(data["actor"])
			record["index"] = data["index"]
			record["reason"] = data["reason"]
			text = "%s could not fold %s (%s)" % [record["actor"], fold_name(data["index"]), data["reason"]]
			if data["actor"] in controlled:
				feedback[data["actor"]] = text
		"drop", "pickup":
			record["actor"] = label(data["actor"])
			record["weapon"] = Workshop.STOCK[data["weapon"]]["title"]
			text = "%s %s %s" % [record["actor"], "dropped" if kind == "drop" else "picked up", record["weapon"]]
		"core_handoff":
			record["actor"] = label(data["actor"])
			text = "%s took the core" % record["actor"]
		"round_end":
			record["winner"] = data["winner"]
			record["result"] = data["result"]
			if data.has("scores"):
				record["scores"] = [snappedf(data["scores"][0], 0.1), snappedf(data["scores"][1], 0.1)]
			text = "round over: %s" % data["result"]
	append_text("events.jsonl", JSON.stringify(record) + "\n")
	if not text.is_empty():
		pending_events.append("[%.0fs] %s" % [record["time"], text])


func start_round_stats() -> void:
	var strategies: Array[String] = []
	for brain in game.team_brains:
		strategies.append(brain.strategy_name())
	round_stats = {"round": game.round_number, "kills": [0, 0], "folds": 0, "posts": 0, "strategies": strategies}
	on_event("round_start", {})


func finish_round_stats() -> void:
	var stats := round_stats.duplicate(true)
	stats["winner"] = game.last_winner
	stats["result"] = game.round_result
	stats["duration"] = snappedf(game.round_elapsed, 0.1)
	stats["scores"] = [snappedf(game.scores[0], 0.1), snappedf(game.scores[1], 0.1)]
	stats["alive"] = game.alive_counts.duplicate()
	if game.mode == game.Mode.CORE:
		stats["core"] = game.core.State.keys()[game.core.state]
		stats["attackers"] = game.core.attackers()
	stats["text"] = "%s in %.0f s (Yalpiz lost %d, Marjon lost %d; AI strategies %s)" % [game.round_result, stats["duration"],
		stats["kills"][0], stats["kills"][1], " / ".join(stats["strategies"])]
	summary["rounds"].append(stats)


func round_stats_text() -> String:
	if summary["rounds"].is_empty():
		return ""
	var stats: Dictionary = summary["rounds"].back()
	var points := "" if game.mode == game.Mode.CORE else " Centre points %s." % str(stats["scores"])
	return "Round stats: %s. Panel/bridge folds: %d. Posts taken: %d.%s" % [stats["text"], stats["folds"], stats["posts"], points]


# ---- files ----------------------------------------------------------------------------------

func write_text(name: String, text: String) -> void:
	var path := dir.path_join(name)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(temp, path)


func append_text(name: String, text: String) -> void:
	var path := dir.path_join(name)
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_string(text)
	file.close()


func read_text(name: String) -> String:
	var path := dir.path_join(name)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
