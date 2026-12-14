extends Control

const Preferences := preload("res://scripts/preferences.gd")
const Hud := preload("res://scripts/hud.gd")
const Paper := preload("res://scripts/paper.gd")
const FIELD_WIDTH := 152.0

var game
enum Page {CONTROLS, VIDEO, CROSSHAIR, AUDIO, ONLINE}
const PAGE_TITLES := ["Boshqaruv", "Grafika", "Nishon", "Ovoz", "Onlayn"]
var online_fields := {}
## Account block on the Onlayn page (shown when signed out / in, then the last result).
var account_login: LineEdit
var account_password: LineEdit
var account_out: VBoxContainer
var account_in: Control
var account_who: Label
var account_status: Label
var pages: Array[ScrollContainer] = []
var tabs: Array[Button] = []
var page := Page.VIDEO
var binding_buttons := {}
var video_options := {}
var crosshair_options := {}
var audio_options := {}
var mouse_options := {}
var profile_buttons: Array[Button] = []
var profile_custom: Label
var panel: PanelContainer
var status: Label
var awaiting_action := ""
var awaiting_slot := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = make_theme()
	var shade := ColorRect.new()
	shade.color = Color("#10171bd6")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The settings open in a spiral notebook: ruled page, bookmark tabs, paper-card buttons.
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(800, 640)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var heading := HBoxContainer.new()
	column.add_child(heading)
	var title := Label.new()
	title.text = "Sozlamalar"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Paper.BLUE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var close := Button.new()
	close.text = "Yopish · Esc"
	close.pressed.connect(func(): game.close_settings())
	heading.add_child(close)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	column.add_child(tab_row)
	var group := ButtonGroup.new()
	for index in range(PAGE_TITLES.size()):
		tabs.append(make_tab(tab_row, group, PAGE_TITLES[index], index))
		pages.append(make_scroll(column))
	build_controls()
	build_video()
	build_crosshair()
	build_audio()
	build_online()

	var footer := HBoxContainer.new()
	column.add_child(footer)
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(status)
	var reset := Button.new()
	reset.text = "Bu sahifani tiklash"
	reset.pressed.connect(reset_page)
	footer.add_child(reset)
	show_tab(page)
	hide()


func make_theme() -> Theme:
	var ui := Theme.new()
	# Written by hand in the notebook, like the rest of the paper interface.
	ui.default_font = Paper.hand_font()
	ui.default_font_size = 19
	for type in ["Label", "Button", "OptionButton", "PopupMenu"]:
		ui.set_color("font_color", type, Paper.INK)
		ui.set_color("font_hover_color", type, Paper.INK)
		ui.set_color("font_pressed_color", type, Paper.INK)
		ui.set_color("font_focus_color", type, Paper.INK)
		ui.set_color("font_hover_pressed_color", type, Paper.INK)
	ui.set_color("font_disabled_color", "Button", Paper.INK_FAINT)
	ui.set_stylebox("panel", "PanelContainer", notebook_page())
	for type in ["Button", "OptionButton"]:
		ui.set_stylebox("normal", type, paper(Paper.Style.BUTTON, Color("#f6f0e2"), 10))
		ui.set_stylebox("hover", type, paper(Paper.Style.BUTTON, Color("#fffaf0"), 10))
		ui.set_stylebox("pressed", type, paper(Paper.Style.BUTTON, Paper.NOTE_YELLOW, 10))
		ui.set_stylebox("hover_pressed", type, paper(Paper.Style.BUTTON, Paper.NOTE_YELLOW, 10))
		ui.set_stylebox("focus", type, StyleBoxEmpty.new())
	ui.set_stylebox("panel", "PopupMenu", paper(Paper.Style.SHEET, Color.WHITE, 16))
	ui.set_stylebox("hover", "PopupMenu", flat(Color(Paper.HIGHLIGHT, 0.7)))
	ui.set_color("font_separator_color", "PopupMenu", Paper.INK_SOFT)
	# Sliders: a torn paper strip, the filled part highlighted, a push pin as the handle.
	var groove := paper(Paper.Style.STRIP, Paper.PAPER_GREY, 0)
	groove.content_margin_top = 5
	groove.content_margin_bottom = 5
	ui.set_stylebox("slider", "HSlider", groove)
	var filled := paper(Paper.Style.STRIP, Paper.HIGHLIGHT, 0)
	filled.content_margin_top = 5
	filled.content_margin_bottom = 5
	ui.set_stylebox("grabber_area", "HSlider", filled)
	ui.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var pin := AtlasTexture.new()
	pin.atlas = Paper.ATLAS
	pin.region = Paper.REGIONS[Paper.Style.PIN][0]
	ui.set_icon("grabber", "HSlider", pin)
	ui.set_icon("grabber_highlight", "HSlider", pin)
	ui.set_icon("grabber_disabled", "HSlider", pin)
	ui.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())
	return ui


## Ruled spiral page: the middle tiles, so the lines keep their spacing at any panel height.
func notebook_page() -> StyleBoxTexture:
	var style := paper(Paper.Style.NOTEBOOK, Color.WHITE, 0)
	style.texture_margin_left = 64
	style.texture_margin_right = 32
	style.texture_margin_top = 80
	style.texture_margin_bottom = 48
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_left = 84
	style.content_margin_right = 34
	style.content_margin_top = 62
	style.content_margin_bottom = 30
	return style


## A paper piece from the UI atlas as a stylebox, tinted by `tint`.
func paper(style: Paper.Style, tint: Color, padding: int) -> StyleBoxTexture:
	var info: Array = Paper.REGIONS[style]
	var box := StyleBoxTexture.new()
	box.texture = Paper.ATLAS
	box.region_rect = info[0]
	var margin: float = info[1]
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = margin
	box.texture_margin_bottom = margin
	box.expand_margin_left = info[2]
	box.expand_margin_right = info[2]
	box.expand_margin_top = info[2]
	box.expand_margin_bottom = info[2]
	box.modulate_color = tint
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = maxi(padding - 3, 0)
	box.content_margin_bottom = maxi(padding - 3, 0)
	return box


func flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style


func make_tab(parent: HBoxContainer, group: ButtonGroup, caption: String, index: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size.x = FIELD_WIDTH
	# Bookmark tabs: grey when closed, yellow for the open page.
	button.add_theme_stylebox_override("normal", paper(Paper.Style.BOOKMARK, Color("#ddd3c2"), 10))
	button.add_theme_stylebox_override("hover", paper(Paper.Style.BOOKMARK, Color("#efe7d8"), 10))
	button.add_theme_stylebox_override("pressed", paper(Paper.Style.BOOKMARK, Paper.NOTE_YELLOW, 10))
	button.add_theme_stylebox_override("hover_pressed", paper(Paper.Style.BOOKMARK, Paper.NOTE_YELLOW, 10))
	button.pressed.connect(show_tab.bind(index))
	parent.add_child(button)
	return button


func make_scroll(parent: VBoxContainer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	return scroll


func rows_for(scroll: ScrollContainer) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	return rows


func make_row(rows: VBoxContainer, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	row.add_theme_constant_override("separation", 9)
	rows.add_child(row)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func build_controls() -> void:
	var rows := rows_for(pages[Page.CONTROLS])
	for key: String in Preferences.MOUSE:
		var info: Array = Preferences.MOUSE[key]
		var mouse_row := make_row(rows, info[0])
		var option := OptionButton.new()
		option.custom_minimum_size.x = FIELD_WIDTH
		for value: int in info[1]:
			option.add_item(info[1][value], value)
		option.item_selected.connect(change_mouse.bind(key, option))
		mouse_row.add_child(option)
		mouse_options[key] = option
	var header := make_row(rows, "Amal")
	for caption in ["Asosiy tugma", "Qo‘shimcha tugma"]:
		var label := Label.new()
		label.text = caption
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", Paper.INK_SOFT)
		label.custom_minimum_size.x = FIELD_WIDTH
		header.add_child(label)
	for action: String in Preferences.CONTROLS:
		var row := make_row(rows, Preferences.CONTROLS[action][0])
		binding_buttons[action] = []
		for index in range(2):
			var button := Button.new()
			button.custom_minimum_size.x = FIELD_WIDTH
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.pressed.connect(begin_binding.bind(action, index))
			row.add_child(button)
			binding_buttons[action].append(button)


func build_video() -> void:
	var rows := rows_for(pages[Page.VIDEO])
	var row := make_row(rows, "Grafika profili")
	# Two paper cards side by side; when a single option is changed neither stays pressed ("maxsus").
	profile_custom = Label.new()
	profile_custom.text = "maxsus"
	profile_custom.add_theme_color_override("font_color", Paper.RED)
	row.add_child(profile_custom)
	var presets := ButtonGroup.new()
	presets.allow_unpress = true
	for index in range(2):
		var button := Button.new()
		button.text = ["Yengil", "To‘liq"][index]
		button.toggle_mode = true
		button.button_group = presets
		button.custom_minimum_size.x = FIELD_WIDTH * 0.5 - 4
		button.pressed.connect(select_preset.bind(index))
		row.add_child(button)
		profile_buttons.append(button)
	for key: String in Preferences.CHOICES:
		if key in Preferences.WEB_ONLY and not OS.has_feature("web"):
			continue
		var info: Array = Preferences.CHOICES[key]
		row = make_row(rows, info[0])
		var option := OptionButton.new()
		option.custom_minimum_size.x = FIELD_WIDTH
		for value: int in info[1]:
			option.add_item(info[1][value], value)
		option.item_selected.connect(change_video.bind(key, option))
		row.add_child(option)
		video_options[key] = option


func build_crosshair() -> void:
	var rows := rows_for(pages[Page.CROSSHAIR])
	for key: String in Preferences.CROSSHAIR:
		var info: Array = Preferences.CROSSHAIR[key]
		var row := make_row(rows, info[0])
		var option := OptionButton.new()
		option.custom_minimum_size.x = FIELD_WIDTH
		for value: int in info[1]:
			option.add_item(info[1][value], value)
		option.item_selected.connect(change_crosshair.bind(key, option))
		row.add_child(option)
		crosshair_options[key] = option


func build_audio() -> void:
	var rows := rows_for(pages[Page.AUDIO])
	for key: String in Preferences.AUDIO:
		var info: Array = Preferences.AUDIO[key]
		var row := make_row(rows, info[0])
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 10
		slider.custom_minimum_size = Vector2(FIELD_WIDTH * 1.4, 32)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slider)
		var value := Label.new()
		value.custom_minimum_size.x = 54
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		slider.value_changed.connect(change_audio.bind(key, value))
		audio_options[key] = [slider, value]


func build_online() -> void:
	var rows := rows_for(pages[Page.ONLINE])
	if game.account != null:
		build_account(rows)
	for entry in [["name", "Ismingiz (boshqalar ko‘radi)", "O‘yinchi"], ["server", "Server manzili", "bo‘sh = rasmiy server"]]:
		var row := make_row(rows, entry[1])
		var field := LineEdit.new()
		field.custom_minimum_size.x = FIELD_WIDTH * 2.0
		field.placeholder_text = entry[2]
		field.max_length = 16 if entry[0] == "name" else 200
		field.text_changed.connect(func(text: String):
			game.preferences.online[entry[0]] = text.strip_edges()
			game.save_preferences())
		row.add_child(field)
		online_fields[entry[0]] = field
	var hint := Label.new()
	hint.text = "Rasmiy server: %s\nO‘z serveringiz: ws://manzil:7777 yoki wss://domen/ws" % (
		game.net.default_server if not game.net.default_server.is_empty() else "hali sozlanmagan")
	hint.add_theme_color_override("font_color", Paper.INK_SOFT)
	rows.add_child(hint)


func build_account(rows: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "Hisob"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Paper.BLUE)
	rows.add_child(title)
	account_out = VBoxContainer.new()
	account_out.add_theme_constant_override("separation", 5)
	rows.add_child(account_out)
	for entry in [["Login", "3–16 belgi"], ["Parol", "kamida 4 belgi"]]:
		var row := make_row(account_out, entry[0])
		var field := LineEdit.new()
		field.custom_minimum_size.x = FIELD_WIDTH * 2.0
		field.placeholder_text = entry[1]
		field.max_length = 16 if entry[0] == "Login" else 128
		field.secret = entry[0] == "Parol"
		row.add_child(field)
		if entry[0] == "Login":
			account_login = field
		else:
			account_password = field
			field.text_submitted.connect(func(_text: String): submit_account(false))
	var buttons := make_row(account_out, "")
	for entry in [["Kirish", false], ["Ro‘yxatdan o‘tish", true]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.x = FIELD_WIDTH
		button.pressed.connect(submit_account.bind(entry[1]))
		buttons.add_child(button)
	account_in = make_row(rows, "")
	account_who = account_in.get_child(0)
	var leave := Button.new()
	leave.text = "Hisobdan chiqish"
	leave.custom_minimum_size.x = FIELD_WIDTH
	leave.pressed.connect(func(): game.account.logout())
	account_in.add_child(leave)
	account_status = Label.new()
	account_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(account_status)
	var rule := HSeparator.new()
	rows.add_child(rule)
	game.account.changed.connect(refresh_account)


func submit_account(create: bool) -> void:
	if game.account.busy:
		return
	var login := account_login.text.strip_edges()
	if login.is_empty() or account_password.text.is_empty():
		game.account.set_message("Login va parolni yozing.", true)
		return
	if create:
		game.account.register(login, account_password.text)
	else:
		game.account.login(login, account_password.text)


func refresh_account() -> void:
	if game.account == null or account_out == null:
		return
	var signed: bool = game.account.logged_in()
	account_out.visible = not signed
	account_in.visible = signed
	if signed:
		account_password.text = ""
		var days := maxi(ceili((game.account.expires - Time.get_unix_time_from_system()) / 86400.0), 0)
		account_who.text = "Siz %s sifatida kirgansiz · sessiya %d kun" % [game.account.account_name, days]
	account_status.text = "Tekshirilmoqda…" if game.account.busy else game.account.message
	account_status.add_theme_color_override("font_color", Paper.RED if game.account.message_error else Paper.TEAL)
	# Online the account name is the name others see.
	if online_fields.has("name"):
		online_fields["name"].editable = not signed
		online_fields["name"].text = game.account.account_name if signed else game.preferences.online["name"]


func refresh_online() -> void:
	for key in online_fields:
		online_fields[key].text = game.preferences.online[key]
	refresh_account()


func refresh_mouse() -> void:
	for key in mouse_options:
		var option: OptionButton = mouse_options[key]
		option.select(option.get_item_index(game.preferences.mouse[key]))


func change_mouse(index: int, key: String, option: OptionButton) -> void:
	game.preferences.mouse[key] = option.get_item_id(index)
	save()


func refresh_audio() -> void:
	for key in audio_options:
		var slider: HSlider = audio_options[key][0]
		slider.set_value_no_signal(game.preferences.audio[key])
		show_volume(audio_options[key][1], game.preferences.audio[key])


func change_audio(level: float, key: String, value: Label) -> void:
	game.preferences.audio[key] = int(level)
	show_volume(value, int(level))
	game.apply_audio()
	save()


func show_volume(value: Label, level: int) -> void:
	value.text = Preferences.VOLUME_STEPS.get(level, "%d%%" % level)


func open() -> void:
	awaiting_action = ""
	refresh_bindings()
	refresh_video()
	refresh_crosshair()
	refresh_audio()
	refresh_mouse()
	refresh_online()
	fit_panel()
	show_tab(page)
	show()


func show_tab(index: int) -> void:
	awaiting_action = ""
	page = index
	refresh_bindings()
	for other in range(pages.size()):
		tabs[other].set_pressed_no_signal(other == index)
		pages[other].visible = other == index
	status.text = "Amal yonidagi tugmani tanlang." if index == Page.CONTROLS else ""


func refresh_bindings() -> void:
	for action in binding_buttons:
		for index in range(2):
			var button: Button = binding_buttons[action][index]
			button.text = game.preferences.code_label(game.preferences.bindings[action][index])


func refresh_video() -> void:
	var profile := ["Yengil", "To‘liq"].find(game.preferences.profile_name())
	for index in range(profile_buttons.size()):
		profile_buttons[index].set_pressed_no_signal(index == profile)
	profile_custom.visible = profile < 0
	for key in video_options:
		var option: OptionButton = video_options[key]
		option.select(option.get_item_index(game.preferences.video[key]))


func begin_binding(action: String, index: int) -> void:
	awaiting_action = action
	awaiting_slot = index
	binding_buttons[action][index].text = "Tugmani bosing…"
	status.text = "Esc · bekor qilish   /   Backspace · bo‘shatish" if index == 1 else "Klaviatura yoki sichqoncha tugmasini bosing. Esc · bekor qilish."


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("pause_match") or event.is_action_pressed("settings"):
		get_viewport().set_input_as_handled()
		if awaiting_action.is_empty():
			game.close_settings()
		else:
			awaiting_action = ""
			refresh_bindings()
			status.text = "Tugma o‘zgarmadi."
		return
	if awaiting_action.is_empty():
		return
	var code := 0
	if event is InputEventKey:
		code = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_BACKSPACE and awaiting_slot == 1:
			code = 0
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		code = -event.button_index
	else:
		return
	get_viewport().set_input_as_handled()
	var error: String = game.preferences.rebind(awaiting_action, awaiting_slot, code)
	if not error.is_empty():
		status.text = error
		return
	awaiting_action = ""
	refresh_bindings()
	save()


func select_preset(index: int) -> void:
	game.preferences.apply_preset(index == 0)
	apply_video()


func refresh_crosshair() -> void:
	for key in crosshair_options:
		var option: OptionButton = crosshair_options[key]
		option.select(option.get_item_index(game.preferences.crosshair[key]))


func change_crosshair(index: int, key: String, option: OptionButton) -> void:
	game.preferences.crosshair[key] = option.get_item_id(index)
	save()


func change_video(index: int, key: String, option: OptionButton) -> void:
	if key == "msaa":
		game.preferences.set_aa(option.get_item_id(index))
	else:
		game.preferences.video[key] = option.get_item_id(index)
	apply_video()


## The notebook fits the screen at any interface scale (the stretch base is 1280x720).
func fit_panel() -> void:
	panel.custom_minimum_size.y = minf(640.0, get_viewport_rect().size.y - 24.0)


func apply_video() -> void:
	game.apply_video_profile()
	fit_panel.call_deferred()
	refresh_video()
	save()


func reset_page() -> void:
	if page == Page.VIDEO:
		game.preferences.apply_preset(true)
		game.preferences.video.merge(Preferences.DISPLAY_DEFAULTS, true)
		apply_video()
	elif page == Page.AUDIO:
		game.preferences.audio = Preferences.AUDIO_DEFAULTS.duplicate()
		game.apply_audio()
		refresh_audio()
		save()
	elif page == Page.CROSSHAIR:
		game.preferences.crosshair = Preferences.CROSSHAIR_DEFAULTS.duplicate()
		refresh_crosshair()
		save()
	elif page == Page.ONLINE:
		game.preferences.online["server"] = ""
		refresh_online()
		save()
	else:
		awaiting_action = ""
		game.preferences.reset_controls()
		game.preferences.mouse = Preferences.MOUSE_DEFAULTS.duplicate()
		refresh_bindings()
		refresh_mouse()
		save()


func save() -> void:
	status.text = "Saqlandi." if game.save_preferences() == OK else "Sozlamalarni faylga saqlab bo‘lmadi."
