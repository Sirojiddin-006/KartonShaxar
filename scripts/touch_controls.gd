extends Control
## Touch screen controls (phones and tablets, mostly the web build at /play): a floating stick on
## the left, looking by dragging anywhere on the right (and by the phone's gyroscope), round paper
## buttons for the actions and the weapon cards along the bottom.
##
## Buttons send InputEventAction through Input.parse_input_event, so game.gd and actor.gd read them
## exactly like keys (pressed state and events); the stick uses action strengths for move_*; a look
## drag calls player.look_with_mouse. While the controls (or the layout editor) are on screen,
## touches are not turned into mouse clicks (a tap would also be "fire", bound to the left button);
## menus, the workshop, the map picker and the settings get the emulated clicks back.
##
## The layout editor (menu row "Tugmalarni joylashtirish") lets the player drag every button, make
## it bigger or smaller, hide it and change the paper's opacity; preferences.touch_layout keeps it.
##
## `enabled` turns on with the first touch (or at start on a phone/tablet browser) and off with a
## key on a real keyboard, so a laptop with a touch screen still plays with mouse and keys.

const Paper := preload("res://scripts/paper.gd")
const Workshop := preload("res://scripts/workshop.gd")
const WeaponIcons := preload("res://scripts/weapon_icons.gd")

const STICK_RADIUS := 72.0
## Stick pushed this far forward also sprints.
const SPRINT_PUSH := 0.95
## Radians per screen pixel are the mouse ones (sensitivity setting included) times this.
const LOOK_SCALE := 1.15
const PAPER_TINT := Color("#fbf6ea")
const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
## Default layout on the 720 px high HUD: id -> [screen anchor, offset from it, radius, action, label,
## held (pressed while the finger stays; otherwise one tap)]. Right thumb: fire in the middle of a
## ring of aim, reload, use, jump and crouch; left thumb: the stick and a second fire button.
const BUTTONS := {
	"fire": [Vector2(1, 1), Vector2(-178, -168), 64.0, "fire", "O‘q", true],
	"fire_left": [Vector2(0, 1), Vector2(150, -372), 40.0, "fire", "O‘q", true],
	"aim": [Vector2(1, 1), Vector2(-308, -118), 40.0, "aim", "Nishon", true],
	"reload": [Vector2(1, 1), Vector2(-282, -252), 32.0, "reload", "O‘qlash", false],
	"fold": [Vector2(1, 1), Vector2(-168, -308), 34.0, "fold", "Ishlat", true],
	"jump": [Vector2(1, 1), Vector2(-58, -222), 40.0, "jump", "Sakrash", true],
	"crouch": [Vector2(1, 1), Vector2(-58, -98), 36.0, "crouch", "Engash", false],
	"drop": [Vector2(1, 1), Vector2(-60, -330), 26.0, "drop_weapon", "Tashla", false],
	"shop": [Vector2(1, 0), Vector2(-166, 64), 30.0, "workshop", "Do‘kon", false],
	"score": [Vector2(1, 0), Vector2(-100, 64), 24.0, "scoreboard", "Hisob", true],
	"menu": [Vector2(1, 0), Vector2(-40, 64), 24.0, "pause_match", "Menyu", false],
}
const HIDDEN_BY_DEFAULT := ["drop"]
## The weapon cards move as one piece ("cards"): centre of the row by default.
const CARDS_ANCHOR := Vector2(0.5, 1)
const CARDS_OFFSET := Vector2(0, -35)
const CARD_SIZE := Vector2(78, 42)
## What the HUD writes for a key while the touch controls are on.
const LABELS := {
	"fire": "O‘Q", "aim": "NISHON", "reload": "O‘QLASH", "jump": "SAKRASH", "crouch": "ENGASH",
	"fold": "ISHLAT", "workshop": "DO‘KON", "scoreboard": "HISOB", "pause_match": "MENYU",
	"switch_weapon": "QUROL", "slot_primary": "1", "slot_pistol": "2", "slot_knife": "3", "slot_utility": "4",
	"drop_weapon": "TASHLA", "sprint": "YUGURISH",
}
const EDIT_TOOLS := [["bigger", "Kattaroq"], ["smaller", "Kichikroq"], ["hide", "Yashirish"], ["opacity", "Shaffoflik"],
	["reset", "Asl holiga"], ["done", "Tayyor"]]

var game
var enabled := false
var was_shown := false
## Finger on the stick (-1: none), where it went down and the current push (length <= 1).
var stick_touch := -1
var stick_origin := Vector2.ZERO
var stick_vector := Vector2.ZERO
var sprinting := false
## index -> last position, for fingers that turn the view.
var look_touches: Dictionary = {}
## index -> button id held by that finger.
var button_touches: Dictionary = {}
## action -> fingers holding it (two fire buttons share "fire").
var held_actions: Dictionary = {}
var crouch_on := false
## Button id -> [center, radius, action, label, hold]; rebuilt every frame from the screen size.
var buttons: Dictionary = {}
var cards: Array = []
## The page's window.kartonGyro (tools/web/shell.html); null outside a browser.
var gyro: JavaScriptObject
## Layout editor: on, the picked piece, and the finger dragging it (with its grab offset).
var editing := false
var selected := ""
var drag_index := -1
var drag_grab := Vector2.ZERO
## Frame the editor opened on: the menu tap that opened it must not also pick a button.
var edit_frame := -1


static func touch_device() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") \
		or OS.has_feature("ios")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	enabled = touch_device()


## The controls are on screen: a round is being played and no menu is open over it.
func shown() -> bool:
	if editing:
		return false
	if not enabled or game.hosting() or not game.running or not is_instance_valid(game.player):
		return false
	return not (game.workshop_open or game.map_picker_open or game.settings_open or game.menu_open)


func label(action: String) -> String:
	return LABELS.get(action, game.preferences.binding_label(action))


func _process(_delta: float) -> void:
	var on := shown()
	if on or editing or on != was_shown:
		queue_redraw()
	if on != was_shown:
		was_shown = on
		release_all()
		# The tap that started the round went down as an emulated left click ("fire").
		Input.action_release("fire")
		Input.action_release("aim")
		Input.emulate_mouse_from_touch = not (on or editing)
	if on or editing:
		layout_buttons()
	if enabled:
		apply_gyro(on)


## Phone gyroscope: the angles the phone turned since the last frame turn the view (Boshqaruv:
## "Giroskop" always or only while aiming, and its speed). Read every frame so nothing piles up.
func apply_gyro(on: bool) -> void:
	if not OS.has_feature("web"):
		return
	if gyro == null:
		gyro = JavaScriptBridge.get_interface("kartonGyro")
		if gyro == null:
			return
	var yaw := float(gyro.takeYaw())
	var lift := float(gyro.takeLift())
	var mouse: Dictionary = game.preferences.mouse
	var mode := int(mouse["gyro"])
	if not on or mode == 0 or not game.player.alive or game.input_blocked():
		return
	if mode == 2 and not game.player.aiming:
		return
	var speed: float = mouse["gyro_speed"] / 100.0
	game.player.turn_view(yaw * speed, lift * speed * (-1.0 if mouse["invert"] else 1.0))


func release_all() -> void:
	for action in held_actions:
		send(action, false)
	held_actions.clear()
	button_touches.clear()
	look_touches.clear()
	stick_touch = -1
	set_stick(Vector2.ZERO)
	if crouch_on:
		crouch_on = false
		send("crouch", false)


func send(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)


func hold(action: String) -> void:
	held_actions[action] = int(held_actions.get(action, 0)) + 1
	if held_actions[action] == 1:
		send(action, true)


func unhold(action: String) -> void:
	if not held_actions.has(action):
		return
	held_actions[action] -= 1
	if held_actions[action] <= 0:
		held_actions.erase(action)
		send(action, false)


func set_stick(value: Vector2) -> void:
	stick_vector = value
	var strengths := [maxf(-value.x, 0.0), maxf(value.x, 0.0), maxf(-value.y, 0.0), maxf(value.y, 0.0)]
	for index in range(MOVE_ACTIONS.size()):
		if strengths[index] > 0.05:
			Input.action_press(MOVE_ACTIONS[index], strengths[index])
		else:
			Input.action_release(MOVE_ACTIONS[index])
	var sprint: bool = value.length() >= SPRINT_PUSH and value.y < -0.7
	if sprint != sprinting:
		sprinting = sprint
		if sprint:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")


# ---- layout ---------------------------------------------------------------------------------

## [x, y, scale, hidden] of a piece: the player's own placement, else the default.
func placement(id: String, screen: Vector2) -> Array:
	var custom: Dictionary = game.preferences.touch_layout
	if custom.has(id):
		var entry: Array = custom[id]
		return [Vector2(entry[0] * screen.x, entry[1] * screen.y), entry[2], entry[3]]
	if id == "cards":
		return [screen * CARDS_ANCHOR + CARDS_OFFSET, 1.0, false]
	var info: Array = BUTTONS[id]
	return [screen * (info[0] as Vector2) + (info[1] as Vector2), 1.0, HIDDEN_BY_DEFAULT.has(id)]


func store_placement(id: String, center: Vector2, scale: float, hidden: bool) -> void:
	var screen := get_viewport_rect().size
	game.preferences.touch_layout[id] = [clampf(center.x / screen.x, 0.0, 1.0), clampf(center.y / screen.y, 0.0, 1.0),
		clampf(scale, 0.6, 1.6), hidden]


func layout_buttons() -> void:
	var screen := get_viewport_rect().size
	buttons.clear()
	var alive: bool = editing or not is_instance_valid(game.player) or game.player.alive
	for id in BUTTONS:
		var info: Array = BUTTONS[id]
		var place := placement(id, screen)
		if not editing:
			if place[2]:
				continue
			if not alive and id not in ["fire", "score", "menu"]:
				continue
			if id == "shop" and not game.can_open_workshop():
				continue
		var title: String = info[4]
		if id == "fire" and not alive:
			title = "Keyingi"
		buttons[id] = [place[0], info[2] * place[1], info[3], title, info[5]]
	cards.clear()
	var row := placement("cards", screen)
	if not alive or (row[2] and not editing):
		return
	var entries := []
	if editing:
		entries = [["slot_primary", 10, true], ["slot_pistol", 0, false], ["slot_knife", Workshop.KNIFE_INDEX, false]]
	else:
		var slots: Array = game.workshop.slots
		for slot in [Workshop.Slot.PRIMARY, Workshop.Slot.PISTOL, Workshop.Slot.KNIFE]:
			if slots[slot] >= 0:
				entries.append([Workshop.SLOT_ACTIONS[slot], slots[slot], slots[slot] == game.workshop.equipped])
		if not game.workshop.utilities.is_empty():
			var active := Workshop.is_utility(game.workshop.equipped)
			entries.append(["slot_utility", game.workshop.equipped if active else game.workshop.utilities[0], active])
	var size_card: Vector2 = CARD_SIZE * float(row[1])
	var gap := 8.0
	var total := entries.size() * size_card.x + (entries.size() - 1) * gap
	var x: float = row[0].x - total * 0.5
	for entry in entries:
		cards.append([Rect2(Vector2(x, row[0].y - size_card.y * 0.5), size_card)] + entry)
		x += size_card.x + gap


func cards_rect() -> Rect2:
	if cards.is_empty():
		return Rect2()
	var rect: Rect2 = cards[0][0]
	for card in cards:
		rect = rect.merge(card[0])
	return rect


func button_at(point: Vector2) -> String:
	var best := ""
	var best_gap := INF
	for id in buttons:
		var info: Array = buttons[id]
		# A little larger than drawn (thumbs are not precise); the nearest wins where rings overlap.
		var gap: float = point.distance_to(info[0]) - info[1]
		if gap <= 10.0 and gap < best_gap:
			best = id
			best_gap = gap
	return best


func card_at(point: Vector2) -> int:
	for index in range(cards.size()):
		if (cards[index][0] as Rect2).grow(4.0).has_point(point):
			return index
	return -1


# ---- input ----------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if editing:
		edit_input(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and not enabled:
			enabled = true
		if shown():
			on_touch(event)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if shown():
			on_drag(event)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and enabled and not game.settings_open:
		# A real keyboard: back to keys and mouse (the settings' name field types with the phone's).
		enabled = false


func on_touch(event: InputEventScreenTouch) -> void:
	var index: int = event.index
	if event.pressed:
		var id := button_at(event.position)
		if not id.is_empty():
			button_touches[index] = id
			press_button(id)
			# The main fire button also turns the view, so a thumb can shoot and aim at once.
			if id == "fire":
				look_touches[index] = event.position
			return
		var card := card_at(event.position)
		if card >= 0:
			var action: String = cards[card][1]
			send(action, true)
			send(action, false)
			return
		if event.position.x < get_viewport_rect().size.x * 0.42 and stick_touch < 0:
			stick_touch = index
			stick_origin = event.position
			set_stick(Vector2.ZERO)
		else:
			look_touches[index] = event.position
		return
	# Lifted (or cancelled by the browser).
	if button_touches.has(index):
		var info: Array = buttons.get(button_touches[index], [])
		button_touches.erase(index)
		if not info.is_empty() and info[4]:
			unhold(info[2])
	if index == stick_touch:
		stick_touch = -1
		set_stick(Vector2.ZERO)
	look_touches.erase(index)


func press_button(id: String) -> void:
	var info: Array = buttons[id]
	if id == "crouch":
		crouch_on = not crouch_on
		send("crouch", crouch_on)
		return
	if info[4]:
		hold(info[2])
	else:
		send(info[2], true)
		send(info[2], false)


func on_drag(event: InputEventScreenDrag) -> void:
	var index: int = event.index
	if index == stick_touch:
		var push: Vector2 = (event.position - stick_origin) / STICK_RADIUS
		if push.length() > 1.0:
			# The base follows a thumb that slides past the ring.
			stick_origin = event.position - push.normalized() * STICK_RADIUS
			push = push.normalized()
		set_stick(push)
		return
	if look_touches.has(index):
		var motion: Vector2 = event.position - look_touches[index]
		look_touches[index] = event.position
		if game.player.alive and not game.input_blocked():
			game.player.look_with_mouse(motion * LOOK_SCALE)


# ---- layout editor --------------------------------------------------------------------------

func begin_edit() -> void:
	release_all()
	editing = true
	selected = ""
	drag_index = -1
	edit_frame = Engine.get_process_frames()
	Input.emulate_mouse_from_touch = false
	layout_buttons()


func end_edit() -> void:
	editing = false
	drag_index = -1
	Input.emulate_mouse_from_touch = not shown()
	game.save_preferences()


func tool_rects() -> Array:
	var screen := get_viewport_rect().size
	var result := []
	var width := 128.0
	var total := EDIT_TOOLS.size() * (width + 8.0) - 8.0
	var x := screen.x * 0.5 - total * 0.5
	for tool in EDIT_TOOLS:
		result.append([Rect2(Vector2(x, 112), Vector2(width, 44)), tool[0]])
		x += width + 8.0
	return result


## Touches, or a mouse on a computer, move and change the pieces.
func edit_input(event: InputEvent) -> void:
	var pressed := false
	var released := false
	var point := Vector2.ZERO
	var index := 0
	if event is InputEventScreenTouch:
		pressed = event.pressed
		released = not event.pressed
		point = event.position
		index = event.index
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		released = not event.pressed
		point = event.position
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		point = event.position
		index = event.index if event is InputEventScreenDrag else 0
		if index == drag_index and not selected.is_empty():
			move_selected(point + drag_grab)
		return
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		end_edit()
		return
	else:
		return
	if released:
		if index == drag_index:
			drag_index = -1
		return
	if not pressed or Engine.get_process_frames() <= edit_frame + 1:
		return
	for tool in tool_rects():
		if (tool[0] as Rect2).has_point(point):
			use_tool(tool[1])
			return
	var id := button_at(point)
	var center := Vector2.ZERO
	if not id.is_empty():
		center = buttons[id][0]
	elif cards_rect().grow(6.0).has_point(point):
		id = "cards"
		center = cards_rect().get_center()
	if id.is_empty():
		selected = ""
		return
	selected = id
	drag_index = index
	drag_grab = center - point


func move_selected(center: Vector2) -> void:
	var screen := get_viewport_rect().size
	var place := placement(selected, screen)
	store_placement(selected, center.clamp(Vector2(20, 20), screen - Vector2(20, 20)), place[1], place[2])


func use_tool(tool: String) -> void:
	var screen := get_viewport_rect().size
	match tool:
		"done":
			end_edit()
		"reset":
			game.preferences.touch_layout.clear()
			game.preferences.touch_opacity = 55
			selected = ""
		"opacity":
			var steps := [35, 55, 75, 90]
			var at := steps.find(game.preferences.touch_opacity)
			game.preferences.touch_opacity = steps[(at + 1) % steps.size()]
		"bigger", "smaller", "hide":
			if selected.is_empty():
				return
			var place := placement(selected, screen)
			var scale: float = place[1]
			var hidden: bool = place[2]
			if tool == "hide":
				hidden = not hidden
			else:
				scale += 0.1 if tool == "bigger" else -0.1
			store_placement(selected, place[0], scale, hidden)


# ---- drawing --------------------------------------------------------------------------------

func _draw() -> void:
	if not was_shown and not editing:
		return
	var font: Font = game.hud.display_font
	var screen := get_viewport_rect().size
	var opacity: float = game.preferences.touch_opacity / 100.0
	if editing:
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.06, 0.08, 0.1, 0.55))
	# Stick: where the thumb is, else a faint ring where it usually goes.
	var base := stick_origin if stick_touch >= 0 else Vector2(170, screen.y - 215)
	draw_circle(base, STICK_RADIUS, Color(PAPER_TINT, opacity * (0.3 if stick_touch >= 0 else 0.15)))
	draw_arc(base, STICK_RADIUS, 0.0, TAU, 48, Color(Paper.INK, 0.35), 2.0, true)
	draw_circle(base + stick_vector * STICK_RADIUS, 30.0, Color(PAPER_TINT, opacity))
	draw_arc(base + stick_vector * STICK_RADIUS, 30.0, 0.0, TAU, 32, Color(Paper.INK, 0.5), 2.0, true)
	var held := {}
	for index in button_touches:
		held[button_touches[index]] = true
	if crouch_on:
		held["crouch"] = true
	for id in buttons:
		var info: Array = buttons[id]
		var center: Vector2 = info[0]
		var radius: float = info[1]
		var down: bool = held.has(id) or (editing and id == selected)
		var hidden: bool = editing and placement(id, screen)[2]
		var fill := Color(Paper.HIGHLIGHT, minf(opacity + 0.25, 0.95)) if down else Color(PAPER_TINT, opacity)
		if hidden:
			fill = Color(Paper.PAPER_GREY, 0.6)
		draw_circle(center, radius, fill)
		draw_arc(center, radius, 0.0, TAU, 40, Color(Paper.RED if editing and id == selected else Paper.INK, 0.6),
			3.0 if editing and id == selected else 2.0, true)
		if id == "fire" and not editing and game.player.alive:
			draw_fire(center, radius, font)
			continue
		var ink := Paper.OCHRE if id == "shop" else Paper.INK
		if hidden:
			ink = Color(Paper.INK, 0.6)
		var font_size := 15 if radius >= 30.0 else 13
		var width := font.get_string_size(info[3], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, center + Vector2(-width * 0.5, font_size * 0.35), info[3], HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, ink)
	for card in cards:
		var rect: Rect2 = card[0]
		var tint := Color(Paper.HIGHLIGHT, 0.9) if card[3] else Color(PAPER_TINT, minf(opacity + 0.2, 0.9))
		Paper.panel(self, rect, Paper.Style.LABEL, tint)
		if card[2] >= 0:
			WeaponIcons.draw_item(self, card[2], rect.grow(-6.0), WeaponIcons.PEN if card[3] else Color(Paper.INK_SOFT, 0.8), true)
	if editing:
		if selected == "cards" and not cards.is_empty():
			draw_rect(cards_rect().grow(5.0), Paper.RED, false, 3.0)
		draw_editor(screen, font)


func draw_editor(screen: Vector2, font: Font) -> void:
	var note := Rect2(Vector2(screen.x * 0.5 - 330, 26), Vector2(660, 66))
	Paper.panel(self, note, Paper.Style.NOTE, Paper.NOTE_YELLOW)
	var line := "Tugmani bosib suring. Tanlanganini kattalashtiring, kichraytiring yoki yashiring."
	draw_string(font, note.position + Vector2(18, 28), line, HORIZONTAL_ALIGNMENT_LEFT, note.size.x - 36, 17, Paper.INK)
	var picked: String = "Tanlangan: " + (BUTTONS[selected][4] if BUTTONS.has(selected) else ("qurol kartochkalari" if selected == "cards" else "—"))
	draw_string(font, note.position + Vector2(18, 52), picked, HORIZONTAL_ALIGNMENT_LEFT, note.size.x - 36, 15, Paper.INK_SOFT)
	for tool in tool_rects():
		var rect: Rect2 = tool[0]
		var title: String = ""
		for entry in EDIT_TOOLS:
			if entry[0] == tool[1]:
				title = entry[1]
		if tool[1] == "opacity":
			title = "Shaffoflik %d%%" % (100 - game.preferences.touch_opacity)
		elif tool[1] == "hide" and not selected.is_empty() and placement(selected, screen)[2]:
			title = "Ko‘rsatish"
		var tint := Paper.NOTE_MINT if tool[1] == "done" else Color("#f6f0e2")
		Paper.panel(self, rect, Paper.Style.BUTTON, tint)
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, rect.get_center() + Vector2(-width * 0.5, 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Paper.INK)


## The fire button carries the weapon's pen drawing and the magazine (the slot list is hidden).
func draw_fire(center: Vector2, radius: float, font: Font) -> void:
	var player = game.player
	var index: int = game.workshop.equipped
	WeaponIcons.draw_item(self, index, Rect2(center - Vector2(radius * 0.7, radius * 0.62), Vector2(radius * 1.4, radius * 0.8)),
		Color(WeaponIcons.PEN, 0.85), true)
	var line := "O‘q"
	var color := Paper.INK
	if Workshop.is_utility(index):
		line = "Otish"
	elif index != Workshop.KNIFE_INDEX:
		line = "%d / %d" % [player.ammo["loaded"], player.ammo["reserve"]]
		if player.reload_in > 0.0:
			line = "o‘qlanmoqda"
		elif player.ammo["loaded"] <= 4:
			color = Paper.RED
	var mono: Font = game.hud.mono_font if line.contains("/") else font
	var font_size := 17
	var width := mono.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(mono, center + Vector2(-width * 0.5, radius * 0.55), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
