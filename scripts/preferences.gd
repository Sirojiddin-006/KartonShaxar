extends RefCounted

const PATH := "user://preferences.cfg"
const CONTROLS := {
	"switch_weapon": ["Qurol almashtirish", KEY_Q],
	"slot_primary": ["Katta qurol sloti", KEY_1], "slot_pistol": ["Pistolet sloti", KEY_2],
	"slot_knife": ["Pichoq sloti", KEY_3],
	"slot_utility": ["Uloqtiriladigan jihozni tanlash", KEY_4],
	"move_up": ["Oldinga", KEY_W], "move_down": ["Orqaga", KEY_S],
	"move_left": ["Chapga", KEY_A], "move_right": ["O‘ngga", KEY_D],
	"jump": ["Sakrash", KEY_SPACE], "sprint": ["Yugurish", KEY_SHIFT],
	"crouch": ["Engashish", KEY_CTRL, KEY_C],
	"fire": ["Otish", -MOUSE_BUTTON_LEFT], "aim": ["Aniq nishon", -MOUSE_BUTTON_RIGHT],
	"reload": ["Qayta o‘qlash", KEY_R],
	"fold": ["Ishlatish / panel / qurol olish", KEY_E],
	"inspect": ["Qurolni ko‘zdan kechirish", KEY_F], "drop_weapon": ["Qurolni tashlash", KEY_G], "workshop": ["Ustaxona", KEY_B],
	"tactical_map": ["Taktik xarita", KEY_M], "scoreboard": ["Hisob jadvali (ushlab turing)", KEY_TAB], "map_picker": ["Xarita tanlash", KEY_X],
	"match_start": ["Boshlash / davom etish", KEY_ENTER], "new_round": ["Yangi xarita", KEY_N],
	"replay_seed": ["Shu xaritani takrorlash", KEY_R], "bot_level": ["Botlar darajasi", KEY_F2],
	"video_profile": ["Grafika profilini almashtirish", KEY_F3],
	"game_mode": ["O‘yin rejimi", KEY_F4],
	"fps_counter": ["FPS ko‘rsatkichi", KEY_F6],
	"aa_toggle": ["Qirralarni silliqlash (AA)", KEY_F7],
	"shop_one": ["Tanlov 1", KEY_1], "shop_two": ["Tanlov 2", KEY_2],
	"shop_three": ["Tanlov 3", KEY_3], "shop_four": ["Tanlov 4", KEY_4],
	"shop_five": ["Tanlov 5", KEY_5], "shop_six": ["Ustaxona · Pistoletlar", KEY_6],
	"shop_seven": ["Ustaxona · SMG va shotgun", KEY_7],
	"shop_eight": ["Ustaxona · Rifle va sniper", KEY_8], "shop_nine": ["Ustaxona · Uloqtiriladigan", KEY_9],
	"buy_kit": ["Ustaxona · Muhr kaliti", KEY_K],
	"buy_vest": ["Ustaxona · Karton jilet", KEY_J], "buy_helmet": ["Ustaxona · Karton dubulg‘a", KEY_H],
}
const CHOICES := {
	"scale": ["3D tasvir aniqligi", {50: "50%", 60: "60%", 75: "75%", 85: "85%", 100: "100%"}],
	"msaa": ["Qirralarni silliqlash (F7)", {0: "O‘chiq", 1: "2× MSAA", 2: "4× MSAA", 3: "8× MSAA"}],
	"shadows": ["Dinamik soyalar", {0: "O‘chiq", 1: "Yaqin", 2: "Uzoq"}],
	"texture": ["Karton teksturasi", {0: "Tekis", 1: "Oddiy", 2: "Batafsil"}],
	"fog": ["Masofadagi tuman", {0: "O‘chiq", 1: "Yoqiq"}],
	"occlusion": ["Devor ortidagi obyektlarni yashirish", {0: "O‘chiq", 1: "Yoqiq"}],
	"fps": ["FPS chegarasi", {0: "Cheklanmagan", 30: "30 FPS", 60: "60 FPS", 90: "90 FPS", 120: "120 FPS", 144: "144 FPS"}],
	"vsync": ["Vertikal sinxronlash (VSync)", {0: "O‘chiq", 1: "Yoqiq"}],
	"fullscreen": ["Ekran rejimi", {0: "Oyna", 1: "To‘liq ekran"}],
	"ui_scale": ["Interfeys o‘lchami", {85: "85%", 100: "100%", 110: "110%", 115: "115%"}],
	# Web only: caps the browser's device pixel ratio (a phone draws 3 pixels per CSS pixel otherwise).
	"pixel_ratio": ["Brauzer ekran aniqligi", {0: "Qurilma bo‘yicha", 100: "1×", 150: "1.5×", 200: "2×"}],
	"show_fps": ["FPS ko‘rsatish (F6)", {0: "O‘chiq", 1: "FPS", 2: "FPS va kadr vaqti"}],
}
## Video keys that only make sense in a browser (the settings page hides them elsewhere).
const WEB_ONLY := ["pixel_ratio"]
## Crosshair options (settings tab "Nishon"); values are pixels unless noted.
const CROSSHAIR := {
	"length": ["Chiziq uzunligi", {3: "3 px", 5: "5 px", 7: "7 px", 10: "10 px"}],
	"gap": ["Markazdan oraliq", {1: "1 px", 3: "3 px", 5: "5 px", 8: "8 px"}],
	"thickness": ["Chiziq qalinligi", {1: "1 px", 2: "2 px", 3: "3 px"}],
	"color": ["Rang", {0: "Krem", 1: "Yalpiz", 2: "Sariq", 3: "Marjon", 4: "Oq"}],
	"dot": ["Markaz nuqtasi", {0: "O‘chiq", 1: "Yoqiq"}],
	"outline": ["Qora hoshiya", {0: "O‘chiq", 1: "Yoqiq"}],
	"dynamic": ["Tarqalishni ko‘rsatish", {0: "Statik", 1: "Dinamik"}],
}
const CROSSHAIR_DEFAULTS := {"length": 5, "gap": 5, "thickness": 2, "color": 0, "dot": 1, "outline": 1, "dynamic": 1}
const CROSSHAIR_COLORS := [Color("#faf0da"), Color("#6deddb"), Color("#ffc96b"), Color("#ff826e"), Color.WHITE]
const VOLUME_STEPS := {0: "O‘chiq", 10: "10%", 20: "20%", 30: "30%", 40: "40%", 50: "50%", 60: "60%", 70: "70%",
	80: "80%", 90: "90%", 100: "100%"}
## Volumes per audio bus (settings tab "Ovoz"); keys are bus names.
const AUDIO := {
	"Master": ["Umumiy ovoz", VOLUME_STEPS],
	"Qurol": ["Qurollar", VOLUME_STEPS],
	"SFX": ["Effektlar va qadamlar", VOLUME_STEPS],
	"UI": ["Menyu va natija ovozlari", VOLUME_STEPS],
}
const AUDIO_DEFAULTS := {"Master": 80, "Qurol": 80, "SFX": 90, "UI": 70}
const SENSITIVITY_STEPS := {25: "0.25×", 50: "0.5×", 75: "0.75×", 100: "1×", 125: "1.25×", 150: "1.5×",
	200: "2×", 250: "2.5×", 300: "3×"}
## Mouse options (top of the settings tab "Boshqaruv"); sensitivities are percent of the default.
const MOUSE := {
	"sensitivity": ["Sichqoncha va barmoq sezgirligi", SENSITIVITY_STEPS],
	"scoped": ["Optikada sezgirlik", {50: "0.5×", 75: "0.75×", 100: "1×", 125: "1.25×", 150: "1.5×"}],
	"invert": ["Y o‘qi teskari", {0: "O‘chiq", 1: "Yoqiq"}],
	"gyro": ["Giroskop (telefon)", {0: "O‘chiq", 1: "Doim", 2: "Faqat nishonda"}],
	"gyro_speed": ["Giroskop sezgirligi", {50: "0.5×", 75: "0.75×", 100: "1×", 150: "1.5×", 200: "2×", 300: "3×"}],
}
const MOUSE_DEFAULTS := {"sensitivity": 100, "scoped": 100, "invert": 0, "gyro": 1, "gyro_speed": 100}
## Occlusion culling is on in LOW since 2026-12-06: on llvmpipe it cut the mean frame from 54 to
## 43 ms (draw calls 436 -> 272) with no extra RAM (peak RSS 566 -> 559 MiB).
const LOW := {"scale": 75, "msaa": 0, "shadows": 0, "texture": 1, "fog": 1, "occlusion": 1, "fps": 60}
const FULL := {"scale": 100, "msaa": 1, "shadows": 2, "texture": 2, "fog": 1, "occlusion": 1, "fps": 0}
const DISPLAY_DEFAULTS := {"vsync": 1, "fullscreen": 0, "ui_scale": 100, "pixel_ratio": 0, "show_fps": 0}
## Phones and tablets on their first start (or after TOUCH_PROFILE grows): lighter defaults.
const TOUCH_DEFAULTS := {"scale": 75, "pixel_ratio": 150, "show_fps": 1}
const TOUCH_PROFILE := 1
## Bumped when a preset default changes so old saved values of `PROFILE_RESETS` follow the preset.
const PROFILE_VERSION := 2
const PROFILE_RESETS := ["occlusion"]

var bindings := {}
var video := {}
var crosshair := CROSSHAIR_DEFAULTS.duplicate()
var audio := AUDIO_DEFAULTS.duplicate()
var mouse := MOUSE_DEFAULTS.duplicate()
## Online play: the name others see and an optional server address (empty = data/online.json).
var online := {"name": "", "server": ""}
## Touch buttons moved in the layout editor (scripts/touch_controls.gd): id -> [x, y, scale, hidden],
## x and y as fractions of the screen. Missing ids use the default layout.
var touch_layout := {}
## Touch buttons' paper opacity, percent.
var touch_opacity := 55
## TOUCH_DEFAULTS version this config has seen (0: never applied).
var touch_profile := 0
## Anti-aliasing the player picked (F7 or the Grafika row): the presets then keep it, and F7 turns
## `aa_level` back on. Until then each preset brings its own `msaa`.
var aa_chosen := false
var aa_level := 1


func load_config(config: ConfigFile) -> void:
	video = DISPLAY_DEFAULTS.duplicate()
	aa_chosen = false
	apply_preset(bool(config.get_value("video", "low_graphics", true)))
	aa_chosen = bool(config.get_value("video", "aa_chosen", false))
	aa_level = clampi(int(config.get_value("video", "aa_level", 1)), 1, 3)
	var outdated: bool = int(config.get_value("video", "profile_version", 1)) < PROFILE_VERSION
	for key in CHOICES:
		if outdated and PROFILE_RESETS.has(key):
			continue
		var value = config.get_value("video", key, video[key])
		if CHOICES[key][1].has(value):
			video[key] = value
	audio = AUDIO_DEFAULTS.duplicate()
	for key in AUDIO:
		var level = config.get_value("audio", key, audio[key])
		if VOLUME_STEPS.has(level):
			audio[key] = level
	mouse = MOUSE_DEFAULTS.duplicate()
	for key in MOUSE:
		var value = config.get_value("mouse", key, mouse[key])
		if MOUSE[key][1].has(value):
			mouse[key] = value
	crosshair = CROSSHAIR_DEFAULTS.duplicate()
	for key in CROSSHAIR:
		var value = config.get_value("crosshair", key, crosshair[key])
		if CROSSHAIR[key][1].has(value):
			crosshair[key] = value
	for action in CONTROLS:
		var defaults := default_bindings(action)
		var codes = config.get_value("controls", action, defaults)
		if codes is Array and codes.size() == 2 and valid_code(codes[0], false) and valid_code(codes[1], true) and codes[0] != codes[1]:
			bindings[action] = codes
		else:
			bindings[action] = defaults
	for action in ["slot_utility", "shop_nine"]:
		if config.has_section_key("controls", action):
			continue
		var codes: Array = bindings[action]
		for candidate in [codes[0], KEY_G, KEY_0, KEY_F4, KEY_F5]:
			if binding_conflict(action, candidate).is_empty():
				codes[0] = candidate
				break
	online = {"name": str(config.get_value("online", "name", "")), "server": str(config.get_value("online", "server", ""))}
	if online["name"].is_empty():
		online["name"] = "O‘yinchi %03d" % (randi() % 1000)
	touch_layout = {}
	var saved_layout = config.get_value("touch", "layout", {})
	if saved_layout is Dictionary:
		for id in saved_layout:
			var entry = saved_layout[id]
			if entry is Array and entry.size() == 4:
				touch_layout[str(id)] = [clampf(float(entry[0]), 0.0, 1.0), clampf(float(entry[1]), 0.0, 1.0),
					clampf(float(entry[2]), 0.5, 1.8), bool(entry[3])]
	touch_opacity = clampi(int(config.get_value("touch", "opacity", 55)), 20, 90)
	touch_profile = int(config.get_value("touch", "profile", 0))
	apply_controls()


func store_config(config: ConfigFile) -> void:
	for key in video:
		config.set_value("video", key, video[key])
	config.set_value("video", "profile_version", PROFILE_VERSION)
	config.set_value("video", "aa_chosen", aa_chosen)
	config.set_value("video", "aa_level", aa_level)
	for key in crosshair:
		config.set_value("crosshair", key, crosshair[key])
	for key in audio:
		config.set_value("audio", key, audio[key])
	for key in mouse:
		config.set_value("mouse", key, mouse[key])
	for action in bindings:
		config.set_value("controls", action, bindings[action])
	for key in online:
		config.set_value("online", key, online[key])
	config.set_value("touch", "layout", touch_layout)
	config.set_value("touch", "opacity", touch_opacity)
	config.set_value("touch", "profile", touch_profile)


func apply_preset(low: bool) -> void:
	var kept: int = video.get("msaa", 0)
	video.merge(LOW if low else FULL, true)
	if aa_chosen:
		video["msaa"] = kept


## The player sets anti-aliasing to `level` (0 = off); the presets keep it from now on.
func set_aa(level: int) -> void:
	video["msaa"] = level
	aa_chosen = true
	if level > 0:
		aa_level = level


## F7: anti-aliasing off, or back to the last level the player used (2× MSAA at first).
func toggle_aa() -> void:
	set_aa(0 if video["msaa"] > 0 else aa_level)


## Preset name ignoring anti-aliasing, which the player toggles on its own (F7).
func profile_name() -> String:
	if matches_preset(LOW):
		return "Yengil"
	if matches_preset(FULL):
		return "To‘liq"
	return "Maxsus"


## What the menus show: the preset and, where it differs from the preset's default, the AA state.
func profile_label() -> String:
	var name := profile_name()
	if name == "Yengil" and video["msaa"] > 0:
		return name + " · AA"
	if name == "To‘liq" and video["msaa"] == 0:
		return name + " · AA o‘chiq"
	return name


func matches_preset(preset: Dictionary) -> bool:
	for key in preset:
		if key == "msaa":
			continue
		if video[key] != preset[key]:
			return false
	return true


func default_bindings(action: String) -> Array:
	var control: Array = CONTROLS[action]
	return [control[1], control[2] if control.size() > 2 else 0]


func reset_controls() -> void:
	for action in CONTROLS:
		bindings[action] = default_bindings(action)
	apply_controls()


func apply_controls() -> void:
	for action in bindings:
		apply_binding(action, bindings[action])
	apply_binding("pause_match", [KEY_ESCAPE])
	apply_binding("settings", [KEY_F1])


func apply_binding(action: String, codes: Array) -> void:
	if InputMap.has_action(action):
		Input.action_release(action)
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action)
	for code: int in codes:
		if code > 0:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action, key)
		elif code < 0:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = -code
			InputMap.action_add_event(action, mouse)


func valid_code(code: Variant, allow_empty: bool) -> bool:
	if not code is int:
		return false
	if code == 0:
		return allow_empty
	if code > 0:
		return code != KEY_ESCAPE and code != KEY_F1 and not OS.get_keycode_string(code).is_empty()
	return code in [-MOUSE_BUTTON_LEFT, -MOUSE_BUTTON_RIGHT, -MOUSE_BUTTON_MIDDLE, -MOUSE_BUTTON_XBUTTON1, -MOUSE_BUTTON_XBUTTON2]


func rebind(action: String, index: int, code: int) -> String:
	if not valid_code(code, index == 1):
		return "Bu tugmani biriktirib bo‘lmaydi."
	var codes: Array = bindings[action]
	if codes[index] == code:
		return ""
	if code != 0:
		var conflict := binding_conflict(action, code)
		if not conflict.is_empty():
			return "Bu tugma «%s» amaliga biriktirilgan." % CONTROLS[conflict][0]
		if codes[1 - index] == code:
			return "Bu tugma shu amalning boshqa ustunida turibdi."
	codes[index] = code
	apply_binding(action, codes)
	return ""


func binding_conflict(action: String, code: int) -> String:
	for other in bindings:
		if other != action and not share_context_key(action, other) and code in bindings[other]:
			return other
	return ""


func share_context_key(first: String, second: String) -> bool:
	return (first in ["reload", "replay_seed"] and second in ["reload", "replay_seed"]
		or first.begins_with("slot_") and second.begins_with("shop_")
		or first.begins_with("shop_") and second.begins_with("slot_"))


func binding_label(action: String, both: bool = false) -> String:
	var codes: Array = bindings[action]
	var label := code_label(codes[0])
	if both and codes[1] != 0:
		label += " / " + code_label(codes[1])
	return label


func code_label(code: int) -> String:
	match code:
		0: return "—"
		-MOUSE_BUTTON_LEFT: return "Sichqoncha 1"
		-MOUSE_BUTTON_RIGHT: return "Sichqoncha 2"
		-MOUSE_BUTTON_MIDDLE: return "Sichqoncha 3"
		-MOUSE_BUTTON_XBUTTON1: return "Yon tugma 1"
		-MOUSE_BUTTON_XBUTTON2: return "Yon tugma 2"
	var layout_code := code
	# Headless and the web display server have no keyboard layout to ask.
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		layout_code = DisplayServer.keyboard_get_keycode_from_physical(code)
	return OS.get_keycode_string(code if layout_code == KEY_NONE else layout_code)
