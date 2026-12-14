extends Node3D

const Arena := preload("res://scripts/arena.gd")
const Actor := preload("res://scripts/actor.gd")
const Hud := preload("res://scripts/hud.gd")
const BotBrain := preload("res://scripts/bot_brain.gd")
const Combat := preload("res://scripts/combat.gd")
const Workshop := preload("res://scripts/workshop.gd")
const Preferences := preload("res://scripts/preferences.gd")
const SettingsMenu := preload("res://scripts/settings_menu.gd")
const Throwable := preload("res://scripts/throwable.gd")
const WaterDrop := preload("res://scripts/water_drop.gd")
const CoreMode := preload("res://scripts/core_mode.gd")
const Sfx := preload("res://scripts/sfx.gd")
const TeamBrain := preload("res://scripts/team_brain.gd")
const TinyMlp := preload("res://scripts/tiny_mlp.gd")
const WeaponPickup := preload("res://scripts/weapon_pickup.gd")
const MuzzleFx := preload("res://scripts/muzzle_fx.gd")
const ViewRig := preload("res://scripts/view_rig.gd")
const Net := preload("res://scripts/net.gd")
const Updater := preload("res://scripts/updater.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Account := preload("res://scripts/account.gd")
const Lan := preload("res://scripts/lan.gd")
const PICKUP_RANGE := 2.0
const PICKUP_CLUSTER := 4
const PICKUP_CLUSTER_RADIUS := 3.5
const ROUND_TIME := 60.0
const TARGET_SCORE := 26.0
## Capture points slow down while the holder's opponents are down (waiting for their comeback): the
## rate goes from LONELY_RATE with nobody standing up to 1 with the whole team alive.
const LONELY_RATE := 0.25
const SERIES_TARGET := 5
const MAP_SEEDS := [27018, 27019, 27020]
## Seconds a team must stand alone at a lane post to take it.
const POST_TIME := 3.0
const VERSION := "0.17"
const TEAM_NAMES := ["Yalpiz", "Marjon"]
const KILL_FEED_TIME := 5.0
const KILL_FEED_SIZE := 5
## Damage an attacker must deal to a victim someone else finishes to earn an assist.
const ASSIST_DAMAGE := 40
const DAMAGE_MARK_TIME := 1.2
## Extra next-round tokens per lane post a team holds when the round ends (each member).
const POST_BONUS := 1
## Capture: base rate for one occupant and the bonus per extra one.
const CAPTURE_RATE := 1.0
## Was 0.36 (4 uncontested: 2.08/s, 30 points in 14 s); playtests said "whoever arrives first wins".
const CAPTURE_CROWD := 0.2
## Capture: a wipe no longer ends the round. The survivors get this long (at most) to overtake the
## points of the fallen team in the centre; then the points decide.
const SWEEP_TIME := 12.0
## Capture: everyone has one extra life per round, back at base RESPAWN_DELAY seconds after the fall
## (85% of rounds used to end in a wipe). No comeback when less than respawn_delay + RESPAWN_MARGIN
## is left; a team is wiped only with nobody alive and nobody waiting.
const RESPAWN_DELAY := 10.0
const RESPAWN_MARGIN := 2.0
## Grenade knockback at the centre (velocity units) for loose boxes and for actors, and how much smoke it blows away.
## The actor push was 9 like the boxes; that let attackers clear sites too easily in the core mode (attack ~65%).
const GRENADE_PUSH := 9.0
const GRENADE_ACTOR_PUSH := 4.0
const GRENADE_SMOKE_CLEAR := 3.6
const GRENADE_SMOKE_TIME := 1.5
const GRENADE_PROP_RADIUS := 5.5
## ARMOR: the hit was partly soaked by a vest or helmet and the target is still up.
enum HitKind {BODY, HEAD, KILL, ARMOR}
## Menu screens are derived from the round flags (see menu_screen()).
enum MenuScreen {MAIN, PAUSE, ROUND_END, MATCH_END}

var arena
var hud
## On-screen stick and buttons for touch screens (scripts/touch_controls.gd).
var touch: TouchControls
## Web: the pointer lock was held this round (losing it then means the browser's own Esc).
var lock_held := false
var lock_lost := 0.0
var player
var actors: Array = []
var random := RandomNumberGenerator.new()
var match_seed := 27019
var running := false
var ready_to_play := false
var finished := false
var match_finished := false
var round_wins := [0, 0]
var round_number := 1
var alive_counts := [5, 5]
var round_remaining := ROUND_TIME
## Seconds played this round (round_remaining can jump: capture sweep, core timers).
var round_elapsed := 0.0
var scores := [0.0, 0.0]
var occupants := [0, 0]
var capture_owner := -1
## Capture: team whose opponents were all knocked out (sweep window running), else -1.
var sweep_team := -1
## Seconds before a fallen actor's comeback (bot_arena --respawn=N; 0 turns it off).
var respawn_delay := RESPAWN_DELAY
## Capture round length and points goal (bot_arena --round=N --target=N for balance runs).
var round_length := ROUND_TIME
var target_score := TARGET_SCORE
## LONELY_RATE for this match (bot_arena --lonely=X; 1 turns the slowdown off; online from s_match).
var lonely_rate := LONELY_RATE
## Capture: actor -> seconds until it is back; actors that used their extra life this round.
var respawn_queue: Dictionary = {}
var respawned: Dictionary = {}
## Points per second the centre owner is earning right now (contested centres earn less).
var capture_rate := 0.0
var fold_index := -1
var workshop := Workshop.new()
var workshop_open := false
var workshop_category := 0
## CS-style buying: the first number key picks a category (1–4), the second the row in it.
## -1 while no category is waiting for its row.
var workshop_pick := -1
var map_picker_open := false
var show_tactical_map := true
var bot_level := 1
var preferences := Preferences.new()
var settings_menu: SettingsMenu
var settings_open := false
var player_folds := 0
var workshop_message := ""
var fold_cooldown := 0.0
var notice := ""
var notice_time := 0.0
var hit_marker := 0.0
var hit_message := ""
var round_result := ""
var knocked := 0
var hit_kind := HitKind.BODY
## Recent kills, newest last: {killer, victim, weapon, head, assist, life}.
var kill_feed: Array = []
## Directions the player was hit from: {from: Vector3, life}.
var damage_marks: Array = []
## Per-round damage ledger for assists: victim instance id -> {attacker instance id: damage}.
var round_damage: Dictionary = {}
var round_mvp = null
var round_reason := ""
## Which living teammate the dead player watches (index into actors), -1 = first alive.
var spectate_index := -1
var menu_cursor := 0
## Menu entry / map seed that ends the series in progress and is waiting for a second press.
var confirm_pending := ""
var map_confirm := -1
var sfx: Sfx
var throwables: Array[Throwable] = []
## Weapons lying in the world (dropped with G or on death); cleared every round.
var pickups: Array = []
var water: WaterDrop
## Cosmetic nozzle bursts and refill trickles (null in headless runs).
var effects: MuzzleFx
var throw_arc: MeshInstance3D
var throw_marker: MeshInstance3D

enum ThrowMode {NONE, OVERHAND, UNDERHAND, MIDDLE}
enum Mode {CAPTURE, CORE}
const MODE_NAMES := ["Markaz", "Suv yadrosi"]

var mode := Mode.CAPTURE
var core: CoreMode
var last_winner := -1
var team_brains: Array = []
var networks: Array = [null, null]
## Per-team neural action selection for bots (scripts/action_net.gd); null = hand-written utility scores.
var action_nets: Array = [null, null]
## bot_arena --record: every bot decision is written here as a training sample (FileAccess) when set.
var action_record = null
var use_networks := [true, true]
## Training and bot arenas let the AI drive the "player" slot too.
var autoplay := false
var noise_cooldown: Dictionary = {}
## Optional observer (playtest harness): called as event_sink.call(kind, data) for match events.
var event_sink := Callable()
## Balance experiments only (bot_arena --legacy=spread,smoke,guard,push): switch Demo 0.9 physics back to 0.8.
var legacy := {}
## Online play (scripts/net.gd): a dedicated server, or a client of one. Offline when neither.
var net: Net
var updater: Updater
## Login, password and the 30-day session (scripts/account.gd); null on a dedicated server.
var account: Account
## Local network play: hosting, finding servers on the Wi-Fi, the browser build for phones.
var lan: Lan
## Sub-page of the main menu: "" or "online" (official server, LAN servers, hosting).
var menu_page := ""
## Online client: the escape menu is open over a running round (the round goes on underneath).
var menu_open := false
## Team of the local player (teammate markers); 0 offline.
var local_team := 0


func _ready() -> void:
	net = Net.new()
	net.name = "Net"
	net.game = self
	add_child(net)
	updater = Updater.new()
	updater.name = "Updater"
	updater.game = self
	add_child(updater)
	var args := parse_user_args()
	var serving := args.has("server")
	if serving:
		net.auth_url = str(args.get("auth", net.auth_url)).rstrip("/")
	else:
		account = Account.new()
		account.name = "Account"
		account.game = self
		add_child(account)
		# `-- --api=http://127.0.0.1:8091/api`: another account service (tests).
		account.setup(str(args.get("api", net.site_url + "/api" if not net.site_url.is_empty() else "")))
	if serving:
		autoplay = true
	water = WaterDrop.new()
	water.game = self
	add_child(water)
	if DisplayServer.get_name() != "headless":
		effects = MuzzleFx.new()
		add_child(effects)
	build_throw_preview()
	random.randomize()
	sfx = Sfx.new()
	add_child(sfx)
	var config := ConfigFile.new()
	config.load(Preferences.PATH)
	preferences.load_config(config)
	if TouchControls.touch_device() and preferences.touch_profile < Preferences.TOUCH_PROFILE:
		# Phones: 1.5 browser pixels per CSS pixel, 3D at 75% of that, FPS in the corner.
		preferences.video.merge(Preferences.TOUCH_DEFAULTS, true)
		# Stored with the next save (any settings change), so a player's own choice wins from then on.
		preferences.touch_profile = Preferences.TOUCH_PROFILE
	if OS.has_feature("web"):
		# Browser windows come in every shape: the HUD follows the edges instead of letterboxing.
		get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	bot_level = clampi(config.get_value("game", "bot_level", 1), 0, BotBrain.NAMES.size() - 1)
	mode = clampi(config.get_value("game", "mode", Mode.CAPTURE), 0, Mode.size() - 1)
	core = CoreMode.new(self)
	apply_video_profile()
	apply_audio()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	touch = TouchControls.new()
	touch.game = self
	layer.add_child(touch)
	settings_menu = SettingsMenu.new()
	settings_menu.game = self
	layer.add_child(settings_menu)
	if serving:
		mode = Mode.CORE if str(args.get("mode", "capture")) == "core" else Mode.CAPTURE
		bot_level = clampi(int(args.get("bots", 1)), 0, BotBrain.NAMES.size() - 1)
		Engine.max_fps = 60
	build_match(match_seed)
	if serving:
		if args.has("lan"):
			net.snapshot_rate = Net.LAN_SNAPSHOT_RATE
			net.client_send_rate = Net.LAN_SEND_RATE
		if net.start_server(int(args.get("port", Net.DEFAULT_PORT)), str(args.get("bind", "127.0.0.1")),
				str(args.get("status", ""))) != OK:
			get_tree().quit(1)
			return
	lan = Lan.new()
	lan.name = "Lan"
	lan.game = self
	add_child(lan)
	if serving:
		if args.has("lan"):
			lan.start_server_side(args)
	else:
		# `-- --update-site=http://...`: another version.json source (testing a release).
		updater.install_when_ready = args.has("update-now")
		updater.check(str(args.get("update-site", net.site_url)))
		if args.has("net-lag"):
			# `-- --net-lag=150`: test a bad connection; requests leave 150 ms late (state ±1/3 jitter).
			net.lag_ms = float(args["net-lag"])
			net.lag_jitter_ms = net.lag_ms / 3.0
		if args.has("join"):
			# `-- --join=wss://domen/ws`: straight into a server (testing, shortcuts).
			net.join(str(args["join"]), preferences.online["name"])
		elif not web_lan_server().is_empty():
			# The page came from a LAN server (http://<host>:7780/play/?lan=7777): play there, once
			# the first (slow, shader compiling) frames are over.
			net.set_status("Wi-Fi serverga ulanmoqda…", false)
			get_tree().create_timer(1.0).timeout.connect(func():
				if not online():
					net.join(web_lan_server(), preferences.online["name"]))


## Browser build served by a LAN server: its game address (ws://<page host>:<?lan=port>), else "".
func web_lan_server() -> String:
	if not OS.has_feature("web"):
		return ""
	var address = JavaScriptBridge.eval("""(function () {
		var port = new URLSearchParams(location.search).get('lan');
		return port && /^[0-9]+$/.test(port) ? 'ws://' + location.hostname + ':' + port : '';
	})()""")
	return str(address) if address != null else ""


## `-- --server --port=7777` style arguments after the engine's own.
func parse_user_args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var text := arg.trim_prefix("--")
		var parts := text.split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else true
	return result


func online() -> bool:
	return net != null and net.role == Net.Role.CLIENT


func hosting() -> bool:
	return net != null and net.role == Net.Role.SERVER


## Actors and the round clock stand still (offline menus pause; online only the server decides).
func sim_paused() -> bool:
	if online():
		return not running
	return not running or workshop_open or map_picker_open or settings_open


## Online: menus are open over the round, so the player's keys must not move them.
func input_blocked() -> bool:
	return online() and (menu_open or workshop_open or settings_open or map_picker_open)


## `local_index` is the actor the local player controls online (offline: team 0, slot 2).
func build_match(seed_value: int, local_index := -1) -> void:
	for actor in actors:
		remove_child(actor)
		actor.queue_free()
	actors.clear()
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	match_seed = seed_value
	round_wins = [0, 0]
	round_number = 1
	match_finished = false
	reset_round_state()
	arena = Arena.new()
	add_child(arena)
	arena.build(match_seed, preferences.video)
	local_team = local_index / 5 if local_index >= 0 else 0
	for team in range(2):
		for slot in range(5):
			var actor := Actor.new()
			add_child(actor)
			var controlled := team * 5 + slot == local_index if local_index >= 0 else (team == 0 and slot == 2)
			actor.setup(self, team, slot, controlled and not autoplay)
			actors.append(actor)
			if controlled:
				player = actor
	last_winner = -1
	team_brains.clear()
	for team in range(2):
		if networks[team] == null:
			networks[team] = TinyMlp.load_default()
		var brain := TeamBrain.new(self, team, networks[team])
		brain.use_mlp = use_networks[team]
		team_brains.append(brain)
	begin_mode_round()
	if hosting():
		net.on_match_built()


## `planned` maps actors to their tokens for this round (from projected_tokens at the end of the last).
## `kept` maps survivors of the last round to the loadout they carry over (Workshop.carried).
func begin_mode_round(planned: Dictionary = {}, kept: Dictionary = {}) -> void:
	for actor in actors:
		if actor.brain == null:
			continue
		actor.loadout = kept[actor] if kept.has(actor) else Workshop.new()
		actor.loadout.tokens = planned.get(actor, Workshop.STARTING_TOKENS)
	if is_instance_valid(player) and player.brain == null:
		if kept.has(player):
			workshop = kept[player]
		workshop.tokens = planned.get(player, Workshop.STARTING_TOKENS)
	if mode == Mode.CORE:
		core.reset_round()
	for brain in team_brains:
		brain.begin_round()
	for actor in actors:
		if actor.brain != null:
			actor.equip_bot_weapon(actor.loadout.slots[Workshop.Slot.PRIMARY] if actor.loadout.slots[Workshop.Slot.PRIMARY] >= 0
				else actor.loadout.slots[Workshop.Slot.PISTOL])
	if mode == Mode.CORE and not hosting():
		var side := "hujum" if core.attackers() == player.team else "himoya"
		notify("Raund %d · jamoangiz %sda" % [round_number, side], 2.2)


func reset_round_state() -> void:
	round_remaining = round_time()
	round_elapsed = 0.0
	scores = [0.0, 0.0]
	occupants = [0, 0]
	alive_counts = [5, 5]
	capture_owner = -1
	capture_rate = 0.0
	sweep_team = -1
	respawn_queue.clear()
	respawned.clear()
	fold_index = -1
	workshop = Workshop.new()
	workshop_open = false
	workshop_category = 0
	workshop_pick = -1
	map_picker_open = false
	player_folds = 0
	workshop_message = ""
	fold_cooldown = 0.0
	finished = false
	round_result = ""
	knocked = 0
	notice_time = 0.0
	hit_marker = 0.0
	hit_message = ""
	kill_feed.clear()
	damage_marks.clear()
	round_damage.clear()
	round_mvp = null
	round_reason = ""
	spectate_index = -1
	menu_cursor = 0
	for actor in actors:
		actor.stats["round_kills"] = 0
		actor.stats["round_damage"] = 0
	for throwable in throwables:
		remove_child(throwable)
		throwable.queue_free()
	throwables.clear()
	for pickup in pickups:
		if is_instance_valid(pickup):
			pickup.queue_free()
	pickups.clear()
	if water:
		water.clear()
	hide_throw_preview()


func round_time() -> float:
	return CoreMode.ROUND_TIME if mode == Mode.CORE else round_length


func series_target() -> int:
	return CoreMode.SERIES_TARGET if mode == Mode.CORE else SERIES_TARGET


func next_round() -> void:
	if not finished or match_finished:
		return
	var planned := {}
	var kept := {}
	# Survivors keep what they carry (guns, unused utilities, armour), except at the core mode's side
	# swap, where everyone starts over like the tokens do.
	var carry := not (mode == Mode.CORE and round_number == core.half_round)
	for actor in actors:
		planned[actor] = projected_tokens(actor)
		if carry and actor.alive:
			kept[actor] = loadout_of(actor).carried(planned[actor])
	round_number += 1
	reset_round_state()
	arena.reset_round()
	for actor in actors:
		actor.reset_at_base()
	begin_mode_round(planned, kept)
	if player.is_player:
		player.reset_equipment()
		equip_active_weapon()
	set_running(true)
	player.shot_in = 0.28
	if hosting():
		net.on_round_started()


func advance_play() -> void:
	if match_finished:
		start_new_map()
	elif finished:
		next_round()
	else:
		set_running(true)
	player.shot_in = maxf(player.shot_in, 0.24)


func _unhandled_input(event: InputEvent) -> void:
	if settings_open or hosting():
		return
	if event.is_action_pressed("settings"):
		open_settings()
		return
	if online():
		handle_online_input(event)
		return
	if workshop_open:
		handle_workshop_input(event)
		return
	if map_picker_open:
		handle_map_input(event)
		return
	if running and not player.alive and (event.is_action_pressed("fire") or event.is_action_pressed("jump")):
		next_spectate()
		return
	if not running and not event.is_action_pressed("pause_match") and handle_menu_input(event):
		return
	if event.is_action_pressed("map_picker"):
		map_picker_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event.is_action_pressed("bot_level"):
		bot_level = (bot_level + 1) % BotBrain.NAMES.size()
		notify("Botlar · " + BotBrain.NAMES[bot_level], 1.5)
		save_preferences()
		return
	if event.is_action_pressed("game_mode") and not running:
		toggle_mode()
		return
	if event.is_action_pressed("video_profile"):
		preferences.apply_preset(preferences.profile_name() != "Yengil")
		apply_video_profile()
		notify("Grafika · " + video_label(), 1.4)
		save_preferences()
		return
	if event.is_action_pressed("fps_counter"):
		cycle_fps_counter()
		return
	if event.is_action_pressed("aa_toggle"):
		toggle_aa()
		return
	if event.is_action_pressed("tactical_map"):
		show_tactical_map = not show_tactical_map
		return
	if event.is_action_pressed("replay_seed") and not running:
		call_deferred("play_seed", match_seed)
		return
	if event.is_action_pressed("workshop"):
		if can_open_workshop():
			workshop_open = true
			workshop_message = ""
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif running:
			notify("Ustaxona jamoa bazasida.", 1.4)
		return
	if handle_weapon_keys(event):
		return
	if event is InputEventMouseMotion and running:
		player.look_with_mouse(event.relative)
	elif event.is_action_pressed("pause_match") and ready_to_play and not finished:
		set_running(not running)
	elif event.is_action_pressed("new_round"):
		call_deferred("start_new_map")
	elif event.is_action_pressed("match_start") and not running:
		call_deferred("advance_play")


## Weapon switching, inspect, drop and slot keys (offline and online). True when handled.
func handle_weapon_keys(event: InputEvent) -> bool:
	if not running or not player.alive:
		return false
	if event.is_action_pressed("switch_weapon"):
		switch_player_weapon()
		return true
	if event.is_action_pressed("inspect"):
		player.begin_inspect()
		return true
	if event.is_action_pressed("drop_weapon"):
		drop_player_weapon()
		return true
	if event.is_action_pressed("slot_utility"):
		if workshop.cycle_utility():
			equip_active_weapon()
		elif workshop.utilities.is_empty():
			notify("Uloqtiriladigan jihoz yo‘q.", 1.15)
		return true
	for slot in range(Workshop.SLOT_ACTIONS.size()):
		if event.is_action_pressed(Workshop.SLOT_ACTIONS[slot]):
			if workshop.equip_slot(slot):
				equip_active_weapon()
			elif workshop.slots[slot] < 0:
				notify("Katta qurol sloti bo‘sh.", 1.15)
			return true
	return false


## Online client input: the round never pauses; Esc opens the menu over it.
func handle_online_input(event: InputEvent) -> void:
	if workshop_open:
		handle_workshop_input(event)
		return
	if menu_open or not running:
		if event.is_action_pressed("pause_match") and running:
			close_online_menu()
			return
		handle_menu_input(event)
		return
	if event.is_action_pressed("pause_match"):
		menu_open = true
		menu_cursor = 0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if not player.alive and (event.is_action_pressed("fire") or event.is_action_pressed("jump")):
		next_spectate()
		return
	if event.is_action_pressed("tactical_map"):
		show_tactical_map = not show_tactical_map
		return
	if event.is_action_pressed("video_profile"):
		preferences.apply_preset(preferences.profile_name() != "Yengil")
		apply_video_profile()
		notify("Grafika · " + video_label(), 1.4)
		save_preferences()
		return
	if event.is_action_pressed("fps_counter"):
		cycle_fps_counter()
		return
	if event.is_action_pressed("aa_toggle"):
		toggle_aa()
		return
	if event.is_action_pressed("workshop"):
		if can_open_workshop():
			workshop_open = true
			workshop_message = ""
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			notify("Ustaxona jamoa bazasida.", 1.4)
		return
	if handle_weapon_keys(event):
		return
	if event is InputEventMouseMotion:
		player.look_with_mouse(event.relative)


func close_online_menu() -> void:
	menu_open = false
	confirm_pending = ""
	player.shot_in = maxf(player.shot_in, 0.25)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if running else Input.MOUSE_MODE_VISIBLE


func open_settings() -> void:
	settings_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings_menu.open()


func close_settings() -> void:
	settings_menu.hide()
	settings_open = false
	if running and not workshop_open and not map_picker_open and not menu_open:
		player.shot_in = maxf(player.shot_in, 0.25)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func apply_video_profile() -> void:
	var video: Dictionary = preferences.video
	var viewport := get_viewport()
	# Web builds of the engine come without occlusion culling.
	viewport.use_occlusion_culling = bool(video["occlusion"]) and not OS.has_feature("web")
	viewport.scaling_3d_scale = video["scale"] / 100.0
	viewport.msaa_3d = video["msaa"]
	Engine.max_fps = video["fps"]
	if is_instance_valid(arena):
		arena.set_graphics(video)
	if OS.has_feature("web"):
		# tools/web/shell.html caps window.devicePixelRatio by this; a resize makes Godot re-read it.
		JavaScriptBridge.eval("window.kartonPixelRatio = %f; window.dispatchEvent(new Event('resize'));"
			% (video["pixel_ratio"] / 100.0))
	if DisplayServer.get_name() != "headless":
		var window := get_window()
		# Interface scale on top of the canvas_items stretch: the HUD and the settings grow, 3D does not.
		window.content_scale_factor = video["ui_scale"] / 100.0
		var mode := Window.MODE_FULLSCREEN if video["fullscreen"] else Window.MODE_WINDOWED
		if window.mode != mode:
			window.mode = mode
		var vsync := DisplayServer.VSYNC_ENABLED if video["vsync"] else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode(window.get_window_id()) != vsync:
			DisplayServer.window_set_vsync_mode(vsync, window.get_window_id())


func apply_audio() -> void:
	for bus in preferences.audio:
		Sfx.set_volume(bus, preferences.audio[bus])


func video_label() -> String:
	return preferences.profile_label()


func save_preferences() -> Error:
	var config := ConfigFile.new()
	config.load(Preferences.PATH)
	# Online the mode and bot level are the server's; keep the local choice on disk.
	if not online():
		config.set_value("game", "bot_level", bot_level)
		config.set_value("game", "mode", mode)
	preferences.store_config(config)
	return config.save(Preferences.PATH)


func switch_player_weapon() -> void:
	if workshop.switch_weapon():
		equip_active_weapon()
	else:
		notify("Katta qurol sloti bo‘sh.", 1.15)


func equip_active_weapon() -> void:
	player.equip_weapon(workshop.equipped)
	player.shot_in = maxf(player.shot_in, 0.18)


func can_open_workshop() -> bool:
	if finished or not is_instance_valid(player) or not player.alive:
		return false
	return arena.in_base(player.team, player.position)


func handle_workshop_input(event: InputEvent) -> void:
	if event.is_action_pressed("workshop") or event.is_action_pressed("pause_match") or event.is_action_pressed("match_start"):
		close_workshop()
		return
	if event.is_action_pressed("buy_kit"):
		buy_player_kit()
		return
	if event.is_action_pressed("buy_vest") or event.is_action_pressed("buy_helmet"):
		buy_player_armor(event.is_action_pressed("buy_vest"))
		return
	for category in range(Workshop.CATEGORY_ACTIONS.size()):
		if event.is_action_pressed(Workshop.CATEGORY_ACTIONS[category]):
			change_workshop_category(category)
			return
	for number in range(Workshop.SHOP_ACTIONS.size()):
		if event.is_action_pressed(Workshop.SHOP_ACTIONS[number]):
			press_workshop_number(number)
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var index: int = hud.workshop_option_at(event.position)
		if index == Hud.WORKSHOP_CLOSE:
			close_workshop()
		elif index == Hud.WORKSHOP_KIT:
			buy_player_kit()
		elif index == Hud.WORKSHOP_VEST or index == Hud.WORKSHOP_HELMET:
			buy_player_armor(index == Hud.WORKSHOP_VEST)
		elif index <= Hud.FIRST_SHOP_TAB:
			change_workshop_category(Hud.FIRST_SHOP_TAB - index)
		elif index >= 0:
			select_workshop_item(index)


## Number key `number` (0-based) in the workshop: a category first, then the row in it.
func press_workshop_number(number: int) -> void:
	if workshop_pick < 0:
		if number < Workshop.CATEGORY_NAMES.size():
			change_workshop_category(number)
		return
	var category := workshop_pick
	workshop_pick = -1
	if number < Workshop.category_count(category):
		select_workshop_item(category * Workshop.CATEGORY_SIZE + number)


func change_workshop_category(category: int) -> void:
	workshop_category = category
	workshop_pick = category
	workshop_message = ""


func close_workshop() -> void:
	workshop_open = false
	workshop_pick = -1
	player.shot_in = maxf(player.shot_in, 0.25)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if running and not menu_open else Input.MOUSE_MODE_VISIBLE


## Vest (`is_vest`) or helmet from the workshop.
func buy_player_armor(is_vest: bool) -> void:
	if not workshop_open or not can_open_workshop():
		return
	workshop_message = workshop.buy_armor(is_vest)
	if online():
		net.send_buy(Workshop.VEST_INDEX if is_vest else Workshop.HELMET_INDEX)


## Damage left after the target's armour took its share (and lost that many points).
func armor_damage(target, damage: int, zone: Combat.Zone, weapon: Dictionary) -> int:
	if damage <= 0 or not target.alive or target.shield_in > 0.0:
		return damage
	var loadout = loadout_of(target)
	if loadout == null:
		return damage
	var head := zone == Combat.Zone.HEAD
	var points: int = loadout.helmet if head else loadout.vest
	var absorbed := Combat.absorbed(damage, zone, weapon, points)
	if head:
		loadout.helmet -= absorbed
	else:
		loadout.vest -= absorbed
	# on_drop_hit reads these for the shooter's marker; the actor's rig shows the piece breaking.
	target.armor_soaked = absorbed
	target.armor_broke = absorbed > 0 and absorbed >= points
	if absorbed > 0:
		play_sound("helmet" if head else "armor", target.global_position + Vector3.UP * (1.5 if head else 1.0))
	return damage - absorbed


func buy_player_kit() -> void:
	workshop_message = buy_seal_kit(player)
	if online():
		net.send_buy(-1)


func select_workshop_item(index: int) -> void:
	if not workshop_open or not can_open_workshop():
		return
	var previous := workshop.equipped
	workshop_message = workshop.select_item(index)
	if online():
		# Optimistic: the same rules run here and on the server, whose answer (s_loadout) wins.
		net.send_buy(index)
	if workshop.equipped != previous:
		equip_active_weapon()


func handle_map_input(event: InputEvent) -> void:
	if event.is_action_pressed("map_picker") or event.is_action_pressed("pause_match"):
		close_map_picker()
		return
	for index in range(MAP_SEEDS.size()):
		if event.is_action_pressed(Workshop.SHOP_ACTIONS[index]):
			pick_map(MAP_SEEDS[index])
			return
	if event.is_action_pressed("replay_seed"):
		pick_map(match_seed)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var target: int = hud.map_choice_at(event.position)
		if target == Hud.CLOSE_MAP_PICKER:
			close_map_picker()
		elif target == Hud.REPLAY_MAP:
			pick_map(match_seed)
		elif target >= 0:
			pick_map(MAP_SEEDS[target])


## Starts `seed_value`; mid-series the first choice only arms it (the picker says what is lost).
func pick_map(seed_value: int) -> void:
	if map_series_at_stake() and map_confirm != seed_value:
		map_confirm = seed_value
		return
	map_confirm = -1
	call_deferred("play_seed", seed_value)


## The picker is open over a series that has rounds played or running.
func map_series_at_stake() -> bool:
	return ready_to_play and not match_finished


func close_map_picker() -> void:
	map_confirm = -1
	map_picker_open = false
	player.shot_in = maxf(player.shot_in, 0.25)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if running else Input.MOUSE_MODE_VISIBLE


func play_seed(seed_value: int) -> void:
	build_match(seed_value)
	set_running(true)
	player.shot_in = 0.25


func start_new_map() -> void:
	var seed_step := random.randi_range(0, 29999) * 3 + random.randi_range(1, 2)
	var next_seed := 10000 + (match_seed - 10000 + seed_step) % 90000
	play_seed(next_seed)


## Web: the browser drops the pointer lock on its own Esc (often without passing the key on); the
## round then pauses like Esc. A lock that never took (no click yet) waits for a click instead.
func _process(delta: float) -> void:
	if not OS.has_feature("web") or hosting():
		return
	if not wants_pointer_lock():
		lock_held = false
		lock_lost = 0.0
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		lock_held = true
		lock_lost = 0.0
		return
	lock_lost += delta
	if lock_held and lock_lost > 0.2:
		lock_held = false
		if online():
			menu_open = true
			menu_cursor = 0
		elif ready_to_play and not finished:
			set_running(false)


func wants_pointer_lock() -> bool:
	return running and not (workshop_open or map_picker_open or settings_open or menu_open) \
		and not (touch != null and touch.enabled)


## Web: the HUD asks for a click while the round wants the mouse but the browser has not locked it.
func pointer_lock_missing() -> bool:
	return OS.has_feature("web") and wants_pointer_lock() and lock_lost > 0.6 and not lock_held


func _input(event: InputEvent) -> void:
	# The browser only grants the pointer lock during a click or key press.
	if OS.has_feature("web") and event is InputEventMouseButton and event.pressed and wants_pointer_lock() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func set_running(value: bool) -> void:
	running = value
	confirm_pending = ""
	ready_to_play = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if online():
		client_physics(delta)
		return
	if not running or workshop_open or map_picker_open or settings_open:
		return
	round_remaining = maxf(round_remaining - delta, 0.0)
	round_elapsed += delta
	step_respawns(delta)
	fold_cooldown = maxf(fold_cooldown - delta, 0.0)
	notice_time = maxf(notice_time - delta, 0.0)
	hit_marker = maxf(hit_marker - delta, 0.0)
	age_entries(kill_feed, delta)
	age_entries(damage_marks, delta)
	sfx.set_muffle(player.flash_in / 1.5 if player.alive and player.is_player else 0.0)
	water.step(delta)
	for brain in team_brains:
		brain.update(delta)
	for index in range(throwables.size() - 1, -1, -1):
		var throwable := throwables[index]
		if not throwable.step(delta):
			throwables.remove_at(index)
			remove_child(throwable)
			throwable.queue_free()
	var forward: Vector3 = -player.global_basis.z
	fold_index = arena.nearby_panel(player.position, forward) if player.alive else -1
	occupants = [0, 0]
	alive_counts = [0, 0]
	for actor in actors:
		if not actor.alive:
			continue
		alive_counts[actor.team] += 1
		if absf(actor.position.x) < 3.85 and absf(actor.position.z) < 3.43:
			occupants[actor.team] += 1
	update_posts(delta)
	if mode == Mode.CORE:
		core.step(delta)
		if not finished and core.should_end():
			end_round()
		return
	capture_owner = -1
	capture_rate = 0.0
	if occupants[0] != occupants[1]:
		capture_owner = 0 if occupants[0] > occupants[1] else 1
		capture_rate = capture_rate_for(occupants[capture_owner], occupants[1 - capture_owner])
		capture_rate *= lonely_factor(capture_owner)
		scores[capture_owner] += delta * capture_rate
	var out := [alive_counts[0] == 0 and waiting(0) == 0, alive_counts[1] == 0 and waiting(1) == 0]
	if sweep_team == -1 and out[0] != out[1]:
		begin_sweep(1 if out[0] else 0)
	if out[0] and out[1] or maxf(scores[0], scores[1]) >= target_score or round_remaining <= 0.0:
		end_round()
	elif sweep_team >= 0 and scores[sweep_team] > scores[1 - sweep_team]:
		# The survivors lead and nobody is left to take it back.
		end_round()


## Online client: the server runs the rules; here only timers, effects and the local prompts.
func client_physics(delta: float) -> void:
	notice_time = maxf(notice_time - delta, 0.0)
	if not running:
		return
	for actor in respawn_queue:
		respawn_queue[actor] = maxf(respawn_queue[actor] - delta, 0.0)
	fold_cooldown = maxf(fold_cooldown - delta, 0.0)
	hit_marker = maxf(hit_marker - delta, 0.0)
	age_entries(kill_feed, delta)
	age_entries(damage_marks, delta)
	sfx.set_muffle(player.flash_in / 1.5 if player.alive else 0.0)
	water.step(delta)
	for index in range(throwables.size() - 1, -1, -1):
		var throwable := throwables[index]
		if not throwable.step(delta):
			throwables.remove_at(index)
			remove_child(throwable)
			throwable.queue_free()
	fold_index = arena.nearby_panel(player.position, -player.global_basis.z) if player.alive else -1
	if mode == Mode.CORE:
		core.update_visual()


## Capture: a fallen actor comes back once a round, if there is time left to matter.
func schedule_respawn(actor) -> void:
	if mode != Mode.CAPTURE or respawn_delay <= 0.0 or respawned.has(actor) or sweep_team >= 0:
		return
	if round_remaining <= respawn_delay + RESPAWN_MARGIN:
		return
	respawn_queue[actor] = respawn_delay


## Members of `team` waiting for their comeback.
func waiting(team: int) -> int:
	var count := 0
	for actor in respawn_queue:
		if actor.team == team:
			count += 1
	return count


func step_respawns(delta: float) -> void:
	for actor in respawn_queue.keys():
		respawn_queue[actor] -= delta
		if respawn_queue[actor] <= 0.0:
			respawn_actor(actor)


## Back at base with what the actor still carries (the main gun stayed where it fell).
func respawn_actor(actor) -> void:
	respawn_queue.erase(actor)
	respawned[actor] = true
	actor.reset_at_base()
	var kit := loadout_of(actor)
	var best: int = kit.slots[Workshop.Slot.PRIMARY] if kit.slots[Workshop.Slot.PRIMARY] >= 0 else kit.slots[Workshop.Slot.PISTOL]
	if actor.is_player:
		spectate_index = -1
		actor.reset_equipment()
		kit.equipped = best if best >= 0 else Workshop.KNIFE_INDEX
		equip_active_weapon()
		notify("Bazada qaytdingiz · bu raundda boshqa jon yo‘q", 2.0)
	else:
		actor.equip_bot_weapon(best if best >= 0 else 0)
	log_event("respawn", {"actor": actor})
	if hosting():
		net.on_respawn(actor)


## Capture: every opponent of `team` is down. The round goes on for at most SWEEP_TIME so the
## survivors still have to win the centre points; a team that was ahead keeps its lead.
func begin_sweep(team: int) -> void:
	sweep_team = team
	round_remaining = minf(round_remaining, SWEEP_TIME)
	notify("%s to‘liq yiqildi · %s %d s ichida markaz ochkosida o‘zib ketishi kerak" % [TEAM_NAMES[1 - team], TEAM_NAMES[team], ceili(round_remaining)], 3.0)
	log_event("sweep", {"team": team, "scores": scores.duplicate()})


func end_round() -> void:
	if finished:
		return
	finished = true
	set_running(false)
	last_winner = -1
	call_deferred("report_round_to_brains")
	if mode == Mode.CORE:
		var core_winner := core.winner()
		last_winner = core_winner
		core.cancel_use()
		round_result = core.round_result_text(core_winner)
		round_reason = core.round_reason(core_winner)
		if core_winner >= 0:
			round_wins[core_winner] += 1
			match_finished = round_wins[core_winner] >= series_target()
		pick_round_mvp(core_winner)
		log_event("round_end", {"winner": last_winner, "result": round_result, "core": CoreMode.State.keys()[core.state]})
		return
	var winner := -1
	if int(scores[0]) != int(scores[1]) or sweep_team >= 0 and scores[0] != scores[1]:
		winner = 0 if scores[0] > scores[1] else 1
		round_reason = "Markaz ochkolari %d–%d" % [int(scores[0]), int(scores[1])]
		if maxf(scores[0], scores[1]) >= target_score:
			round_reason = "Markaz to‘liq egallandi · %d–%d" % [int(scores[0]), int(scores[1])]
		elif sweep_team >= 0:
			round_reason = ("Raqib yiqitildi, markaz olindi · %d–%d" if winner == sweep_team
				else "Raqib yiqitdi, lekin markaz ochkolari yetmadi · %d–%d") % [int(scores[0]), int(scores[1])]
	elif alive_counts[0] == 0 and alive_counts[1] == 0:
		round_reason = "Ikkala jamoa ham yiqildi · hisob teng"
	elif sweep_team >= 0:
		winner = sweep_team
		round_reason = "Raqib jamoa to‘liq yiqitildi · hisob teng"
	elif alive_counts[0] != alive_counts[1]:
		winner = 0 if alive_counts[0] > alive_counts[1] else 1
		round_reason = "Vaqt tugadi · tiriklar soni %d–%d" % [alive_counts[0], alive_counts[1]]
	else:
		round_reason = "Vaqt tugadi · hisob teng"
	pick_round_mvp(winner)
	if winner == -1:
		round_result = "Durrang"
		log_event("round_end", {"winner": -1, "result": round_result, "scores": scores.duplicate()})
		return
	last_winner = winner
	round_wins[winner] += 1
	match_finished = round_wins[winner] >= series_target()
	round_result = "Yalpiz g‘olib" if winner == 0 else "Marjon g‘olib"
	log_event("round_end", {"winner": winner, "result": round_result, "scores": scores.duplicate()})


## Round MVP: on the winning side, the core planter/sealer if any, else most kills then damage.
func pick_round_mvp(winner: int) -> void:
	round_mvp = null
	if winner < 0:
		return
	if mode == Mode.CORE and is_instance_valid(core.key_actor) and core.key_actor.team == winner:
		round_mvp = core.key_actor
	else:
		var best := -1
		for actor in actors:
			if actor.team != winner:
				continue
			var value: int = actor.stats["round_kills"] * 1000 + actor.stats["round_damage"]
			if value > best:
				best = value
				round_mvp = actor
		if best <= 0:
			round_mvp = null
	if round_mvp != null:
		round_mvp.stats["mvp"] += 1


func age_entries(entries: Array, delta: float) -> void:
	for index in range(entries.size() - 1, -1, -1):
		entries[index]["life"] -= delta
		if entries[index]["life"] <= 0.0:
			entries.remove_at(index)


## Called by actor.take_hit with the HP actually removed.
func record_damage(victim, attacker, dealt: int) -> void:
	if dealt <= 0 or attacker == null or not is_instance_valid(attacker) or attacker == victim or attacker.team == victim.team:
		return
	attacker.stats["damage"] += dealt
	attacker.stats["round_damage"] += dealt
	var ledger: Dictionary = round_damage.get(victim.get_instance_id(), {})
	ledger[attacker.get_instance_id()] = int(ledger.get(attacker.get_instance_id(), 0)) + dealt
	round_damage[victim.get_instance_id()] = ledger


func on_player_damaged(from: Vector3) -> void:
	damage_marks.append({"from": from, "life": DAMAGE_MARK_TIME})
	if damage_marks.size() > 6:
		damage_marks.pop_front()


## Teammate with the most damage on `victim` (other than the killer), if it reaches ASSIST_DAMAGE.
func assister_for(victim, killer):
	var ledger: Dictionary = round_damage.get(victim.get_instance_id(), {})
	var best = null
	var best_damage := ASSIST_DAMAGE - 1
	for actor in actors:
		if actor == killer or actor.team == victim.team:
			continue
		var dealt := int(ledger.get(actor.get_instance_id(), 0))
		if dealt > best_damage:
			best = actor
			best_damage = dealt
	return best


## Centre points per second for `more` occupants against `fewer` enemies: the crowd bonus scaled by
## the share of the zone the majority holds outright (3 v 1 earns 2/3 of an uncontested 3).
## Share of the full capture rate `team` gets while some of its opponents are down.
func lonely_factor(team: int) -> float:
	var standing := float(alive_counts[1 - team]) / maxf(float(actors.size()) / 2.0, 1.0)
	return lerpf(lonely_rate, 1.0, clampf(standing, 0.0, 1.0))


static func capture_rate_for(more: int, fewer: int) -> float:
	if more <= fewer:
		return 0.0
	return CAPTURE_RATE * (1.0 + CAPTURE_CROWD * (more - 1)) * float(more - fewer) / more


## Next-round tokens one member of `team` gets for the lane posts it holds right now.
func post_bonus(team: int) -> int:
	var held := 0
	for state in arena.posts:
		if state["owner"] == team:
			held += 1
	return held * POST_BONUS


## Where projected_tokens comes from, for the round-end screen: "12 qoldi + 9 g‘alaba + 1 ustun".
func token_breakdown(actor) -> String:
	var parts: Array[String] = []
	if mode == Mode.CORE and round_number != core.half_round:
		parts.append("%d qoldi" % loadout_of(actor).tokens)
		var won: bool = last_winner == actor.team
		parts.append("%d %s" % [CoreMode.WIN_INCOME if won else CoreMode.LOSS_INCOME, "g‘alaba" if won else "mag‘lubiyat"])
	else:
		parts.append("%d boshlang‘ich" % Workshop.STARTING_TOKENS)
	var bonus := post_bonus(actor.team)
	if bonus > 0:
		parts.append("%d ustun" % bonus)
	var text := " + ".join(parts)
	if projected_tokens(actor) == CoreMode.MAX_TOKENS:
		text += ", eng ko‘pi %d" % CoreMode.MAX_TOKENS
	return text


## Spending power at the start of the next round (round-end screen and scoreboard preview).
func projected_tokens(actor) -> int:
	var base := Workshop.STARTING_TOKENS
	if mode == Mode.CORE and round_number != core.half_round:
		base = CoreMode.income(loadout_of(actor).tokens, last_winner == actor.team)
	return mini(base + post_bonus(actor.team), CoreMode.MAX_TOKENS)


## Seal kits are sold to defenders in the core mode only.
func can_buy_seal_kit(actor) -> bool:
	return mode == Mode.CORE and actor.team == core.defenders() and not loadout_of(actor).seal_kit


func buy_seal_kit(actor) -> String:
	if mode != Mode.CORE or actor.team != core.defenders():
		return "Muhr kaliti faqat himoyachilarga sotiladi."
	return loadout_of(actor).buy_seal_kit()


## Title of whatever the actor is holding right now.
func held_title(actor) -> String:
	var index: int = workshop.equipped if actor.is_player else actor.weapon_index
	return Workshop.item_at(index)["title"] if index >= 0 else ""


func menu_screen() -> MenuScreen:
	if match_finished:
		return MenuScreen.MATCH_END
	if finished:
		return MenuScreen.ROUND_END
	if ready_to_play:
		return MenuScreen.PAUSE
	return MenuScreen.MAIN


## Menu rows for the current screen: [id, label]. The first row is the default (Enter).
func menu_items() -> Array:
	var items := screen_menu_items()
	if not confirm_pending.is_empty():
		for item in items:
			if item[0] == confirm_pending:
				item[1] += " · yana bosing"
	return items


## Ends the series in progress: these entries ask for a second press first.
const SERIES_ENDING := ["new_map", "main", "quit"]


func series_in_progress() -> bool:
	return menu_screen() in [MenuScreen.PAUSE, MenuScreen.ROUND_END] and not match_finished


func screen_menu_items() -> Array:
	if online():
		var first := ["resume", "Davom etish"]
		if match_finished:
			first = ["wait", "Yangi xarita · %d s" % net.seconds_to_next_round()]
		elif finished:
			first = ["wait", "Keyingi raund · %d s" % net.seconds_to_next_round()]
		elif not running:
			first = ["wait", "Server kutilmoqda…"]
		return [first, ["settings", "Sozlamalar"]] + touch_item() + [["leave", "Serverdan chiqish"]]
	match menu_screen():
		MenuScreen.PAUSE:
			return [["play", "Davom etish"], ["settings", "Sozlamalar"]] + touch_item() + [["maps", "Xarita tanlash"],
				["new_map", "Yangi xarita"], ["main", "Bosh menyuga"]] + quit_item("O‘yindan chiqish")
		MenuScreen.ROUND_END:
			return [["play", "Keyingi raund"], ["settings", "Sozlamalar"], ["main", "Bosh menyuga"]]
		MenuScreen.MATCH_END:
			return [["new_map", "Yangi o‘yin"], ["replay", "Shu xaritada qayta"], ["main", "Bosh menyuga"]]
	return main_menu_items()


func main_menu_items() -> Array:
	if menu_page == "online":
		return online_menu_items()
	var items := [["play", "O‘ynash"], ["online", "Onlayn o‘ynash" if net.status.is_empty() or net.status_error else "Ulanishni bekor qilish"],
		["account", "Hisob · " + account.account_name if account.logged_in() else "Hisobga kirish"]]
	if updater.available():
		items.append(["update", updater.menu_label()])
	return items + [["mode", "Rejim · " + MODE_NAMES[mode]], ["maps", "Xarita tanlash"],
		["bots", "Botlar · " + BotBrain.NAMES[bot_level]], ["video", "Grafika · " + video_label()],
		["settings", "Sozlamalar"]] + touch_item() + quit_item("Chiqish")


## "Onlayn o‘ynash" page: the official server, servers on this Wi-Fi, hosting one.
func online_menu_items() -> Array:
	var items: Array = []
	if net.role == Net.Role.CLIENT:
		items.append(["online", "Ulanishni bekor qilish"])
	var lan_page := web_lan_server()
	if not lan_page.is_empty():
		items.append(["join:" + lan_page, "Wi-Fi server · " + lan_page.get_slice("://", 1)])
	var custom: String = preferences.online["server"]
	if not custom.is_empty():
		items.append(["join:" + custom, "Server · " + custom.get_slice("://", custom.get_slice_count("://") - 1)])
	items.append(["join:" + net.default_server, "Rasmiy server · internet"])
	if not OS.has_feature("web"):
		if lan.hosting():
			items.append(["lan_join", "O‘z Wi-Fi serverimga kirish"])
			items.append(["lan_stop", "Wi-Fi serverni yopish"])
		else:
			items.append(["lan_host", "Wi-Fi server ochish (shu kompyuter)"])
		for server in lan.servers().slice(0, 4):
			if server["ip"] in Lan.local_addresses() and lan.hosting():
				continue
			var label := "Wi-Fi · %s · %d/%d" % [server["name"], server["players"], server["slots"]]
			if server["protocol"] != Net.PROTOCOL:
				label += " · boshqa versiya"
			items.append(["join:" + server["address"], label])
	items.append(["back", "Orqaga"])
	return items


## Touch screens: the row that opens the button layout editor.
func touch_item() -> Array:
	return [["touch_edit", "Tugmalarni joylashtirish"]] if touch != null and touch.enabled else []


## The quit row; a browser tab has nothing to quit to.
func quit_item(title: String) -> Array:
	return [] if OS.has_feature("web") else [["quit", title]]


func activate_menu(id: String) -> void:
	if SERIES_ENDING.has(id) and series_in_progress() and confirm_pending != id:
		confirm_pending = id
		notify("Seriya %d–%d yo‘qoladi. Tasdiqlash uchun yana bosing." % [round_wins[0], round_wins[1]], 2.5)
		return
	confirm_pending = ""
	match id:
		"resume":
			close_online_menu()
		"wait":
			pass
		"leave":
			net.leave()
		"online":
			if net.role == Net.Role.CLIENT:
				net.leave(false)
			else:
				menu_page = "online"
				menu_cursor = 0
		"back":
			menu_page = ""
			menu_cursor = 0
		"lan_host":
			lan.host()
		"lan_join":
			lan.join_own()
		"lan_stop":
			lan.stop_host()
		"update":
			updater.activate()
		"touch_edit":
			touch.begin_edit()
		"account":
			open_settings()
			settings_menu.show_tab(SettingsMenu.Page.ONLINE)
		"play":
			call_deferred("advance_play")
		"settings":
			open_settings()
		"maps":
			map_picker_open = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"new_map":
			call_deferred("start_new_map")
		"replay":
			call_deferred("play_seed", match_seed)
		"mode":
			toggle_mode()
		"bots":
			bot_level = (bot_level + 1) % BotBrain.NAMES.size()
			save_preferences()
		"video":
			preferences.apply_preset(preferences.profile_name() != "Yengil")
			apply_video_profile()
			save_preferences()
		"main":
			call_deferred("return_to_main")
		"quit":
			get_tree().quit()
		_:
			if id.begins_with("join:"):
				net.join(id.trim_prefix("join:"), preferences.online["name"])


## F6: FPS counter off → FPS → FPS with frame times (Grafika → "FPS ko‘rsatish").
## F7: anti-aliasing (MSAA) on/off in any preset.
func toggle_aa() -> void:
	preferences.toggle_aa()
	apply_video_profile()
	var options: Dictionary = Preferences.CHOICES["msaa"][1]
	notify("Qirralarni silliqlash · " + options[preferences.video["msaa"]], 1.4)
	save_preferences()
	if settings_open:
		settings_menu.refresh_video()


func cycle_fps_counter() -> void:
	var options: Dictionary = Preferences.CHOICES["show_fps"][1]
	video_choice_step("show_fps", options)
	notify("FPS ko‘rsatkichi · " + options[preferences.video["show_fps"]], 1.4)
	save_preferences()


func video_choice_step(key: String, options: Dictionary) -> void:
	var keys := options.keys()
	preferences.video[key] = keys[(keys.find(preferences.video[key]) + 1) % keys.size()]


## Back to the title screen on a fresh copy of the current map.
func return_to_main() -> void:
	build_match(match_seed)
	running = false
	ready_to_play = false
	menu_cursor = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func handle_menu_input(event: InputEvent) -> bool:
	var items := menu_items()
	if menu_page != "" and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		activate_menu("back")
		return true
	if event.is_action_pressed("move_down") or (event is InputEventKey and event.pressed and event.keycode == KEY_DOWN):
		menu_cursor = (menu_cursor + 1) % items.size()
		confirm_pending = ""
		return true
	if event.is_action_pressed("move_up") or (event is InputEventKey and event.pressed and event.keycode == KEY_UP):
		menu_cursor = (menu_cursor - 1 + items.size()) % items.size()
		confirm_pending = ""
		return true
	if event.is_action_pressed("match_start"):
		activate_menu(items[clampi(menu_cursor, 0, items.size() - 1)][0])
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row: int = hud.menu_item_at(event.position)
		if row >= 0 and row < items.size():
			menu_cursor = row
			activate_menu(items[row][0])
		return true
	return false


func log_event(kind: String, data: Dictionary) -> void:
	if event_sink.is_valid():
		event_sink.call(kind, data)


## Team defending the objective sites this round; -1 when the mode has no sites.
func defending_team() -> int:
	return core.defenders() if mode == Mode.CORE else -1


## Waypoint goal for a bot this tick (the AI layer refines this).
func bot_goal(actor) -> int:
	var layout = arena.layout
	if mode != Mode.CORE:
		return layout.goals[actor.team][actor.slot]
	var attacking: bool = actor.team == core.attackers()
	if core.state == CoreMode.State.DROPPED and attacking:
		return layout.nearest_point(core.core_position)
	if core.state == CoreMode.State.PLANTED:
		if attacking:
			return site_goal(core.site["name"], actor.slot)
		return layout.nearest_point(core.core_position)
	if attacking:
		return site_goal(["A", "B"][core.target_site], actor.slot)
	if actor.slot == 4:
		return layout.goals[actor.team][actor.slot]
	return site_goal("A" if actor.slot < 2 else "B", actor.slot)


func site_goal(site_name: String, slot: int) -> int:
	var layout = arena.layout
	for index in range(layout.sites.size()):
		var site: Dictionary = layout.sites[index]
		if site["team"] == core.defenders() and site["name"] == site_name:
			return layout.site_goals[index][slot]
	return layout.goals[0][slot]


func toggle_mode() -> void:
	mode = Mode.CORE if mode == Mode.CAPTURE else Mode.CAPTURE
	save_preferences()
	build_match(match_seed)
	notify("Rejim · " + MODE_NAMES[mode], 1.6)


func report_round_to_brains() -> void:
	if hosting():
		net.on_round_ended()
	for brain in team_brains:
		brain.end_round(last_winner == brain.team)
	if not autoplay and last_winner >= 0:
		play_sound("win" if last_winner == player.team else "lose")


func spectate_ally():
	if spectate_index >= 0 and spectate_index < actors.size():
		var chosen = actors[spectate_index]
		if chosen.alive and chosen.team == player.team and chosen != player:
			return chosen
	for actor in actors:
		if actor != player and actor.team == player.team and actor.alive:
			return actor
	return null


## Dead player: LMB or jump watches the next living teammate.
func next_spectate() -> void:
	var current = spectate_ally()
	var start: int = actors.find(current) if current != null else -1
	for step in range(1, actors.size() + 1):
		var index := (start + step) % actors.size()
		var actor = actors[index]
		if actor != player and actor.team == player.team and actor.alive:
			spectate_index = index
			return


## E key: plant / seal the water core when possible, otherwise fold the nearest panel.
func use_action(held: bool, pressed: bool) -> void:
	if online():
		net.use_held = held
		if pressed and fold_cooldown <= 0.0:
			fold_cooldown = 0.35
			net.send_use(fold_index)
		return
	if mode == Mode.CORE:
		if held and core.begin_use(player):
			return
		if core.user == player:
			core.cancel_use()
	if pressed and take_pickup(player, nearest_pickup(player)):
		return
	if pressed:
		fold_at_player()


func fold_at_player() -> void:
	if fold_index < 0 or fold_cooldown > 0.0:
		return
	var result := actor_fold(player, fold_index)
	notify(result, 1.15)
	fold_cooldown = 0.55
	if result != Arena.PANEL_BUSY and result != Arena.PANEL_LOCKED:
		player_folds += 1


# ---- dropped weapons ------------------------------------------------------------------------

func spawn_pickup(index: int, ammo_state: Dictionary, from: Vector3, throw_velocity: Vector3):
	var pickup := WeaponPickup.new()
	add_child(pickup)
	pickup.setup(index, ammo_state, from, throw_velocity)
	if not online():
		trim_pickups(from)
	pickups.append(pickup)
	if hosting():
		net.on_pickup_spawned(pickup, from, throw_velocity)
	return pickup


## Keeps at most PICKUP_CLUSTER guns near `point` (the oldest go first), so a long fight does not
## leave a heap of 5-9 models in one cell. Seal kits are never removed.
func trim_pickups(point: Vector3) -> void:
	var near: Array = []
	for pickup in pickups:
		if is_instance_valid(pickup) and pickup.index != Workshop.SEAL_KIT_INDEX \
				and Vector2(pickup.position.x - point.x, pickup.position.z - point.z).length() < PICKUP_CLUSTER_RADIUS:
			near.append(pickup)
	while near.size() >= PICKUP_CLUSTER:
		var oldest = near.pop_front()
		pickups.erase(oldest)
		oldest.queue_free()


func loadout_of(actor) -> Workshop:
	return workshop if actor.is_player else actor.loadout


## Weapon the actor would drop or lose: the equipped firearm for the player, the primary for bots.
func droppable_weapon(actor) -> int:
	var loadout := loadout_of(actor)
	var index: int = loadout.equipped if actor.is_player else loadout.slots[Workshop.Slot.PRIMARY]
	if index < 0 or index == Workshop.KNIFE_INDEX or Workshop.is_utility(index):
		return -1
	if index == 0 and actor.is_player:
		return -1
	return index


## Removes `index` from the actor's loadout and throws it into the world.
func drop_weapon(actor, index: int, throw_velocity: Vector3):
	var loadout := loadout_of(actor)
	var slot := Workshop.slot_for(index)
	var state: Dictionary = actor.magazines.get(index, {})
	if state.is_empty():
		var item: Dictionary = Workshop.STOCK[index]
		state = {"loaded": item["capacity"], "reserve": item["reserve"]}
	var from: Vector3 = actor.position + Vector3.UP * 1.2
	var pickup = spawn_pickup(index, state, from, throw_velocity)
	actor.magazines.erase(index)
	loadout.slots[slot] = -1
	if loadout.equipped == index:
		loadout.equipped = -1
		for next in [Workshop.Slot.PRIMARY, Workshop.Slot.PISTOL, Workshop.Slot.KNIFE]:
			if loadout.equip_slot(next):
				break
	log_event("drop", {"actor": actor, "weapon": index})
	return pickup


func drop_player_weapon() -> void:
	var index := droppable_weapon(player)
	if index < 0:
		notify("Bu qurolni tashlab bo‘lmaydi.", 1.1)
		return
	var forward: Vector3 = -player.camera.global_basis.z
	var throw_velocity: Vector3 = forward * 4.5 + Vector3.UP * 1.6 + player.velocity * 0.5
	if online():
		# The server drops it (and tells everyone); the slot empties here at once.
		net.send_drop(index, throw_velocity)
		var slot := Workshop.slot_for(index)
		player.magazines.erase(index)
		workshop.slots[slot] = -1
		workshop.equipped = -1
		for next in [Workshop.Slot.PRIMARY, Workshop.Slot.PISTOL, Workshop.Slot.KNIFE]:
			if workshop.equip_slot(next):
				break
		equip_active_weapon()
		return
	drop_weapon(player, index, throw_velocity)
	equip_active_weapon()


func nearest_pickup(actor, radius := PICKUP_RANGE):
	var best = null
	var best_distance := radius
	for pickup in pickups:
		if not is_instance_valid(pickup):
			continue
		var offset: Vector3 = pickup.position - actor.position
		var distance := Vector2(offset.x, offset.z).length()
		if distance < best_distance and absf(offset.y) < 2.2:
			best = pickup
			best_distance = distance
	return best


## Takes a pickup into the matching slot, dropping whatever was there. Returns true if taken.
func take_pickup(actor, pickup) -> bool:
	if pickup == null or not actor.alive:
		return false
	var loadout := loadout_of(actor)
	if pickup.index == Workshop.SEAL_KIT_INDEX:
		if not can_buy_seal_kit(actor):
			return false
		loadout.seal_kit = true
		pickups.erase(pickup)
		pickup.queue_free()
		log_event("pickup", {"actor": actor, "weapon": "seal_kit"})
		if actor.is_player:
			notify("Muhr kaliti olindi", 1.2)
		return true
	var slot := Workshop.slot_for(pickup.index)
	var old: int = loadout.slots[slot]
	if old >= 0 and old != Workshop.KNIFE_INDEX:
		drop_weapon(actor, old, Vector3(0, 1.5, 0))
	pickups.erase(pickup)
	loadout.slots[slot] = pickup.index
	actor.magazines[pickup.index] = pickup.ammo
	log_event("pickup", {"actor": actor, "weapon": pickup.index})
	if actor.is_player:
		loadout.equipped = -1
		loadout.equip_slot(slot)
		equip_active_weapon()
		player.ammo = player.magazines[pickup.index]
		notify("%s olindi" % pickup.title(), 1.2)
	else:
		var state: Dictionary = pickup.ammo
		actor.equip_bot_weapon(pickup.index)
		actor.magazines[pickup.index] = state
		actor.ammo = state
	pickup.queue_free()
	return true


## Where panel/bridge `index` stands (server range check for online folds).
func panel_point(index: int) -> Vector3:
	if index < arena.panels.size():
		return arena.panels[index]["point"]
	return arena.bridges[index - arena.panels.size()].position


## Folds or raises panel/bridge `index` on behalf of `actor` (player or bot), respecting post locks.
func actor_fold(actor, index: int) -> String:
	var result: String = arena.toggle_panel(index, actors, actor.team)
	if result != Arena.PANEL_BUSY and result != Arena.PANEL_LOCKED:
		play_sound("fold", null if actor.is_player else actor.position)
		emit_noise(actor.position, 0.7, "fold", actor.team)
		log_event("fold", {"actor": actor, "index": index, "result": result})
	return result


## Lane posts: a team standing alone in the ring for POST_TIME takes it; contested posts pause.
func update_posts(delta: float) -> void:
	for index in range(arena.posts.size()):
		var state: Dictionary = arena.posts[index]
		var point: Vector3 = arena.layout.posts[index]["point"]
		var present := [0, 0]
		for actor in actors:
			if actor.alive and Vector2(actor.position.x - point.x, actor.position.z - point.z).length() < Arena.POST_RADIUS:
				present[actor.team] += 1
		var team := -1
		if present[0] > 0 and present[1] == 0:
			team = 0
		elif present[1] > 0 and present[0] == 0:
			team = 1
		if team >= 0 and team != state["owner"]:
			if state["team"] != team:
				state["team"] = team
				state["progress"] = 0.0
			state["progress"] += delta
			if state["progress"] >= POST_TIME:
				capture_post(index, team)
		elif present[0] + present[1] == 0:
			state["progress"] = maxf(state["progress"] - delta, 0.0)


func capture_post(index: int, team: int) -> void:
	arena.set_post_owner(index, team)
	var lane: int = int(arena.layout.posts[index]["lane"]) + 1
	var point: Vector3 = arena.layout.posts[index]["point"]
	notify("L%d ustuni %s nazoratida" % [lane, ["Yalpiz", "Marjon"][team]], 1.6)
	play_sound("fold", point)
	emit_noise(point, 0.8, "post", team)
	log_event("post", {"index": index, "lane": lane, "team": team})
	for brain in team_brains:
		brain.on_post_changed()


func visible_enemy(actor, vision: float, cosine: float):
	if actor.flash_in > 0.15:
		return null
	var target
	var best := vision
	var origin: Vector3 = actor.position + Vector3.UP * 1.30
	for candidate in actors:
		if candidate.team == actor.team or not candidate.alive:
			continue
		var destination: Vector3 = candidate.position + Vector3.UP * candidate.target_height()
		var distance := origin.distance_to(destination)
		if distance >= best:
			continue
		if distance > 4.0 and (-actor.global_basis.z).dot(origin.direction_to(destination)) < cosine:
			continue
		if smoke_between(origin, destination):
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, destination, 3, [actor.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.get("collider") == candidate:
			target = candidate
			best = distance
	return target


func use_player_weapon(actor) -> float:
	var weapon := workshop.active_item()
	var origin: Vector3 = actor.camera.global_position
	play_sound(weapon["sound"])
	if weapon.get("melee", false):
		if online():
			net.send_melee(origin, -actor.camera.global_basis.z)
		else:
			melee_hit(actor, origin, -actor.camera.global_basis.z, weapon)
		return weapon["interval"]
	var muzzle: Vector3 = actor.muzzle_position()
	muzzle_burst(muzzle, -actor.camera.global_basis.z, weapon, workshop.equipped)
	var starts := PackedVector3Array()
	var directions := PackedVector3Array()
	for drop in range(weapon.get("drops", 1)):
		var direction: Vector3 = actor.shot_direction(weapon.get("spread", 0.0))
		# Start on the camera ray so drops land where the crosshair points, but near the muzzle.
		var start := origin + direction * clampf(origin.distance_to(muzzle), 0.2, 0.6)
		fire_drop(actor, start, direction, weapon, weapon.get("color", Color.TRANSPARENT), muzzle)
		starts.append(start)
		directions.append(direction)
	if online():
		net.send_fire(workshop.equipped, starts, directions, muzzle)
	return weapon["interval"]


## Cosmetic water burst at a nozzle; skipped far from the camera and in headless runs.
func muzzle_burst(point: Vector3, direction: Vector3, weapon: Dictionary, index: int) -> void:
	if effects == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(point) > 45.0 * 45.0:
		return
	var strength: float = {ViewRig.Style.PISTOL: 1.0, ViewRig.Style.SMG: 0.8, ViewRig.Style.SHOTGUN: 2.2,
		ViewRig.Style.RIFLE: 1.2, ViewRig.Style.SNIPER: 2.0}.get(ViewRig.style_for(index), 1.0)
	effects.burst(point, direction, weapon.get("color", Color("#8fdcff")), strength)


func throw_player_utility(actor, mode: int = ThrowMode.OVERHAND) -> void:
	var index: int = workshop.equipped
	if not workshop.consume_utility():
		return
	var params := throw_parameters(actor, mode)
	launch_throwable(actor, index, params[0], params[1], params[2], params[3])
	if online():
		net.send_throw(index, params[0], params[1], params[2], params[3])
	hide_throw_preview()
	equip_active_weapon()
	actor.shot_in = maxf(actor.shot_in, 0.35)


func launch_throwable(actor, index: int, origin: Vector3, direction: Vector3, speed: float, lift: float) -> void:
	var throwable := Throwable.new()
	add_child(throwable)
	throwables.append(throwable)
	throwable.launch(self, actor, index, origin, direction, speed, lift)


## [origin, direction, speed, lift] for a throw from the actor's view.
func throw_parameters(actor, mode: int) -> Array:
	var direction: Vector3 = -actor.camera.global_basis.z if actor.is_player else -actor.global_basis.z
	var eye: Vector3 = actor.camera.global_position if actor.is_player else actor.global_position + Vector3.UP * 1.4
	match mode:
		ThrowMode.UNDERHAND:
			return [eye - Vector3.UP * 0.55 + direction * 0.3, direction, Throwable.UNDERHAND_SPEED, Throwable.UNDERHAND_LIFT]
		ThrowMode.MIDDLE:
			return [eye - Vector3.UP * 0.25 + direction * 0.25, direction, Throwable.MIDDLE_SPEED, Throwable.MIDDLE_LIFT]
	return [eye + direction * 0.23, direction, Throwable.OVERHAND_SPEED, Throwable.OVERHAND_LIFT]


func show_throw_preview(actor, mode: int) -> void:
	var params := throw_parameters(actor, mode)
	var item := Workshop.item_at(workshop.equipped)
	var duration: float = Throwable.DECOY_FUSE if item.get("effect", "") == "decoy" else Throwable.FUSE
	var points := Throwable.predict(get_world_3d().direct_space_state, params[0],
		Throwable.launch_velocity(params[1], params[2], params[3]), duration + 0.6)
	var mesh := throw_arc.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for index in range(1, points.size()):
		if index % 2 == 1:
			mesh.surface_add_vertex(points[index - 1])
			mesh.surface_add_vertex(points[index])
	mesh.surface_end()
	(throw_arc.material_override as StandardMaterial3D).albedo_color = Color(item.get("color", Color.WHITE), 0.9)
	throw_marker.position = points[points.size() - 1] + Vector3.UP * 0.03
	throw_arc.show()
	throw_marker.show()


func hide_throw_preview() -> void:
	if throw_arc:
		throw_arc.hide()
		throw_marker.hide()


func build_throw_preview() -> void:
	throw_arc = MeshInstance3D.new()
	throw_arc.mesh = ImmediateMesh.new()
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.no_depth_test = true
	throw_arc.material_override = line
	throw_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(throw_arc)
	throw_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.36
	throw_marker.mesh = ring
	var marker := StandardMaterial3D.new()
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.albedo_color = Color("#fff3cf")
	throw_marker.material_override = marker
	add_child(throw_marker)
	hide_throw_preview()


## Bots search launch angles with the same trajectory preview the player sees.
func bot_throw(actor, index: int, target: Vector3) -> bool:
	if not actor.loadout.utilities.has(index):
		return false
	var space := get_world_3d().direct_space_state
	var flat: Vector3 = (target - actor.position).slide(Vector3.UP)
	var reach: float = Throwable.DECOY_MAX_THROW if index == 18 else Throwable.MAX_THROW
	if flat.length() < 2.0 or flat.length() > reach + 1.0:
		return false
	var heading: Vector3 = flat.normalized()
	var duration: float = Throwable.DECOY_FUSE if index == 18 else Throwable.FUSE
	var best_error := INF
	var best: Array = []
	for mode_index in [ThrowMode.OVERHAND, ThrowMode.UNDERHAND]:
		var speed: float = Throwable.OVERHAND_SPEED if mode_index == ThrowMode.OVERHAND else Throwable.UNDERHAND_SPEED
		var lift: float = Throwable.OVERHAND_LIFT if mode_index == ThrowMode.OVERHAND else Throwable.UNDERHAND_LIFT
		var eye: Vector3 = actor.position + Vector3.UP * (1.4 if mode_index == ThrowMode.OVERHAND else 0.85)
		for step in range(-2, 9):
			var pitch := step * 0.12
			var direction: Vector3 = (heading * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
			var origin: Vector3 = eye + heading * 0.3
			var points := Throwable.predict(space, origin, Throwable.launch_velocity(direction, speed, lift), duration)
			var error := points[points.size() - 1].distance_to(target)
			if error < best_error:
				best_error = error
				best = [origin, direction, speed, lift]
	if best.is_empty() or best_error > 5.0:
		return false
	actor.loadout.utilities.erase(index)
	launch_throwable(actor, index, best[0], best[1], best[2], best[3])
	if hosting():
		net.broadcast("s_throw", [net.actor_index(actor), index, best[0], best[1], best[2], best[3]])
	return true


## Decoy tick: a fake weapon sound plus harmless paint drops around the canister.
func decoy_burst(throwable: Throwable) -> void:
	var weapon: Dictionary = Workshop.STOCK[random.randi_range(0, Workshop.FIRST_UTILITY - 1)]
	play_sound(weapon["sound"], throwable.global_position, -6.0)
	emit_noise(throwable.global_position, 1.0, "shot", throwable.thrower.team)
	var paint := {"damage": 0, "head": 0, "speed": 13.0, "pressure": 10.0, "range": 11.0, "drop_size": 0.07}
	for index in range(3):
		var angle := random.randf() * TAU
		var direction := Vector3(cos(angle), random.randf_range(0.15, 0.6), sin(angle)).normalized()
		var color: Color = Throwable.DECOY_COLORS[random.randi_range(0, Throwable.DECOY_COLORS.size() - 1)]
		water.spawn(throwable.thrower, throwable.global_position + Vector3.UP * 0.18, direction, paint, color, true)


## A drop flying from `from` to `to` punches a short-lived hole through any smoke on its way.
func carve_smoke(from: Vector3, to: Vector3) -> void:
	for throwable in throwables:
		if throwable.volume and throwable.remaining > 0.0:
			throwable.volume.carve(from, to)


func smoke_between(from: Vector3, to: Vector3) -> bool:
	for throwable in throwables:
		if throwable.obscures(from, to):
			return true
	return false


func apply_utility_burst(throwable: Throwable) -> void:
	play_sound(throwable.kind, throwable.global_position)
	emit_noise(throwable.global_position, 0.8, throwable.kind, throwable.thrower.team)
	if throwable.kind == "smoke" or throwable.kind == "decoy":
		return
	var flash := throwable.kind == "flash"
	var radius := 11.0 if flash else 4.4
	var origin := throwable.global_position + Vector3.UP * 0.16
	if not flash:
		arena.push_props(origin, GRENADE_PROP_RADIUS, GRENADE_PUSH)
		# The blast pushes smoke away for a moment.
		for other in throwables:
			if other.volume and other.remaining > 0.0:
				other.volume.clear_sphere(origin, GRENADE_SMOKE_CLEAR, GRENADE_SMOKE_TIME)
	if online():
		# Damage and blinding come from the server (snapshots, s_hurt).
		return
	for actor in actors:
		if not actor.alive or (not flash and actor.team == throwable.thrower.team and actor != throwable.thrower):
			continue
		var eye: Vector3 = actor.camera.global_position if actor.is_player else actor.global_position + Vector3.UP * actor.target_height()
		var offset := origin - eye
		var distance := offset.length()
		if distance >= radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, eye, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var strength := 1.0 - distance / radius
		if flash:
			if smoke_between(origin, eye):
				continue
			var forward: Vector3 = -actor.camera.global_basis.z if actor.is_player else -actor.global_basis.z
			var facing := clampf((forward.dot(offset.normalized()) + 0.15) / 1.15, 0.0, 1.0)
			actor.flash_in = maxf(actor.flash_in, strength * facing * 2.5)
		else:
			var damage := armor_damage(actor, roundi(strength * 86.0), Combat.Zone.TORSO, {})
			if damage > 0:
				actor.last_attacker = throwable.thrower
				actor.last_weapon = "Granata"
				actor.last_zone = Combat.Zone.TORSO
				actor.last_pierced = false
				if actor.take_hit(damage, origin):
					on_drop_hit(throwable.thrower, actor, Combat.Zone.TORSO, damage)
				if actor.alive and not legacy.has("push"):
					actor.apply_force(eye - origin, GRENADE_ACTOR_PUSH * strength)


func fire_drop(actor, origin: Vector3, direction: Vector3, weapon: Dictionary, tint: Color = Color.TRANSPARENT,
		visual_from := Vector3.INF) -> void:
	var color: Color = arena.TEAM[actor.team] if tint.a == 0.0 else tint
	water.spawn(actor, origin, direction, weapon, color, false, false, visual_from)
	if online():
		return
	if hosting():
		net.queue_shot(actor, origin, direction, visual_from)
	var key: int = actor.get_instance_id()
	var now := Time.get_ticks_msec()
	if now - int(noise_cooldown.get(key, -1000)) > 200:
		noise_cooldown[key] = now
		emit_noise(actor.position, 0.6 + float(weapon.get("pressure", 40.0)) / 300.0, "shot", actor.team)


## Short ray used by melee weapons. Returns true when it hit an enemy.
func melee_hit(actor, origin: Vector3, direction: Vector3, weapon: Dictionary) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * float(weapon["range"]),
		1 | Actor.HURT_LAYER, [actor.hurtbox.get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var area := hit["collider"] as Area3D
	if not area or not area.get_parent() is Actor:
		return false
	var target := area.get_parent() as Actor
	if target.team == actor.team:
		return false
	target.last_attacker = actor
	var zone := target.hit_zone(hit["shape"])
	target.last_weapon = String(weapon.get("title", ""))
	target.last_zone = zone
	target.last_pierced = false
	var damage := armor_damage(target, Combat.damage(weapon, zone), zone, weapon)
	if target.take_hit(damage):
		on_drop_hit(actor, target, zone, damage)
	return true


func on_drop_hit(shooter, target, zone: Combat.Zone, damage: int) -> void:
	var kind := hit_kind_for(target, zone)
	var message := hit_text(target, zone, damage)
	target.armor_soaked = 0
	target.armor_broke = false
	if hosting() and shooter != null and is_instance_valid(shooter) and shooter.remote_peer != 0:
		net.send_hit(shooter, kind, message)
		return
	if shooter != null and is_instance_valid(shooter) and shooter.is_player:
		hit_kind = kind
		hit_marker = 0.36 if hit_kind == HitKind.KILL else 0.24
		hit_message = message
		play_sound("armor" if kind == HitKind.ARMOR else "hit")
	elif is_instance_valid(target):
		play_sound("hit", target.global_position + Vector3.UP)


func hit_kind_for(target, zone: Combat.Zone) -> HitKind:
	if not target.alive:
		return HitKind.KILL
	if target.armor_soaked > 0:
		return HitKind.ARMOR
	return HitKind.HEAD if zone == Combat.Zone.HEAD else HitKind.BODY


## Shooter's note: zone and damage, plus what the armour did ("dubulg‘a −30", or that it broke).
func hit_text(target, zone: Combat.Zone, damage: int) -> String:
	var text := "%s · %d" % [Combat.LABELS[zone], damage]
	if target.armor_soaked <= 0:
		return text
	var piece := "dubulg‘a" if zone == Combat.Zone.HEAD else "jilet"
	if target.armor_broke:
		return "%s · %s sindi" % [text, piece]
	return "%s · %s −%d" % [text, piece, target.armor_soaked]


func on_cover_pierced(point: Vector3, _drop: Dictionary) -> void:
	play_sound("pierce", point)


func on_splash(point: Vector3, drop: Dictionary) -> void:
	if not drop.get("cosmetic", false) or random.randf() < 0.2:
		play_sound("splash", point)


func knocked_out(actor) -> void:
	var dropped := droppable_weapon(actor)
	if dropped < 0 and actor.is_player and workshop.slots[Workshop.Slot.PRIMARY] >= 0:
		dropped = workshop.slots[Workshop.Slot.PRIMARY]
	if dropped >= 0:
		drop_weapon(actor, dropped, Vector3(random.randf_range(-1, 1), 2.0, random.randf_range(-1, 1)))
	if loadout_of(actor).seal_kit:
		loadout_of(actor).seal_kit = false
		spawn_pickup(Workshop.SEAL_KIT_INDEX, {}, actor.position + Vector3.UP * 1.0,
			Vector3(random.randf_range(-1, 1), 1.5, random.randf_range(-1, 1)))
	record_kill(actor)
	schedule_respawn(actor)
	if team_brains.size() == 2:
		var killer: Vector3 = actor.last_hit_from if actor.last_hit_from != Vector3.INF else actor.position
		team_brains[actor.team].perception.teammate_down(actor.position, killer)
		team_brains[1 - actor.team].perception.forget(actor)
		# A fallen bot's fold job goes back to the team (plan_folds hands out one job at a time).
		team_brains[actor.team].finish_fold(actor, "fell")
		for other in actors:
			if other.brain != null and other.brain.target == actor:
				other.brain.target = null
				other.brain.memory_in = 0.0
	if actor.is_player:
		notify("Jamoadoshni kuzatyapsiz", 1.5)
	elif actor.team == 1:
		knocked += 1


func record_kill(victim) -> void:
	var killer = victim.last_attacker if is_instance_valid(victim.last_attacker) else null
	var head: bool = victim.last_zone == Combat.Zone.HEAD
	victim.stats["deaths"] += 1
	var enemy_kill: bool = killer != null and killer.team != victim.team
	if enemy_kill:
		killer.stats["kills"] += 1
		killer.stats["round_kills"] += 1
		if head:
			killer.stats["heads"] += 1
	var assist = assister_for(victim, killer) if enemy_kill else null
	if assist != null:
		assist.stats["assists"] += 1
	# Circumstances of the kill, drawn as marks in the kill feed (only names are written there).
	var through_smoke := false
	var blind := false
	var airborne := false
	var no_scope := false
	if enemy_kill:
		through_smoke = smoke_between(killer.position + Vector3.UP * 1.5, victim.position + Vector3.UP * 1.2)
		blind = killer.flash_in > 0.0
		airborne = not killer.grounded()
		no_scope = killer.is_player and Workshop.has_scope(killer.weapon_index) and killer.aim_blend < 0.5
	kill_feed.append({"killer": killer, "victim": victim, "weapon": victim.last_weapon, "head": head and enemy_kill,
		"assist": assist, "life": KILL_FEED_TIME, "pierced": victim.last_pierced and enemy_kill, "smoke": through_smoke,
		"blind": blind, "air": airborne, "noscope": no_scope})
	while kill_feed.size() > KILL_FEED_SIZE:
		kill_feed.pop_front()
	if hosting():
		net.on_kill(kill_feed[kill_feed.size() - 1])
	log_event("kill", {"victim": victim, "killer": killer, "position": victim.position, "weapon": victim.last_weapon,
		"head": head, "assist": assist})


func notify(message: String, duration: float) -> void:
	notice = message
	notice_time = duration
	if hosting():
		net.send_notice(message, duration)


## Bots of the other team hear this through their team's perception.
func emit_noise(point: Vector3, loudness: float, kind: String, team: int) -> void:
	for brain in team_brains:
		if brain.team != team:
			brain.perception.hear(point, kind, loudness)


func play_sound(key: String, point: Variant = null, volume_db := 0.0) -> void:
	var listener := Vector3.INF
	if is_instance_valid(player) and player.camera != null:
		listener = player.camera.global_position
	sfx.play(key, point, listener, volume_db)


# ---- online client ------------------------------------------------------------------------

## s_match: build the server's map with the local player in the given slot.
func net_enter_match(info: Dictionary) -> void:
	mode = int(info["mode"])
	bot_level = int(info["bot_level"])
	settings_open = false
	settings_menu.hide()
	build_match(int(info["seed"]), int(info["index"]))
	round_number = int(info["round"])
	round_wins = info["wins"]
	core.half_round = int(info["half"])
	round_remaining = float(info["remaining"])
	round_length = float(info.get("round_length", ROUND_TIME))
	target_score = float(info.get("target", TARGET_SCORE))
	lonely_rate = float(info.get("lonely", LONELY_RATE))
	finished = bool(info["finished"])
	match_finished = bool(info["match_finished"])
	menu_open = false
	menu_cursor = 0
	set_running(bool(info["running"]))
	if running:
		notify("Onlayn · %s jamoasidasiz" % TEAM_NAMES[player.team], 2.5)


## s_round: everyone back at base for the next round.
func net_round_start(info: Dictionary) -> void:
	round_number = int(info["round"])
	round_wins = info["wins"]
	reset_round_state()
	round_remaining = float(info["remaining"])
	arena.reset_round()
	for actor in actors:
		actor.reset_at_base()
	player.reset_equipment()
	if mode == Mode.CORE:
		core.reset_round()
		var side := "hujum" if core.attackers() == player.team else "himoya"
		notify("Raund %d · jamoangiz %sda" % [round_number, side], 2.2)
	menu_open = false
	finished = false
	set_running(not settings_open)
	running = true
	player.shot_in = 0.28


func net_round_end(info: Dictionary) -> void:
	finished = true
	last_winner = int(info["winner"])
	round_result = str(info["result"])
	round_reason = str(info["reason"])
	round_wins = info["wins"]
	match_finished = bool(info["match_finished"])
	scores = info["scores"]
	alive_counts = info["alive"]
	var mvp: int = int(info["mvp"])
	round_mvp = actors[mvp] if mvp >= 0 and mvp < actors.size() else null
	workshop_open = false
	menu_open = false
	menu_cursor = 0
	set_running(false)
	hide_throw_preview()
	if last_winner >= 0:
		play_sound("win" if last_winner == player.team else "lose")


## s_loadout: the server's copy of the local loadout wins (tokens, slots, utilities).
func net_apply_loadout(info: Dictionary) -> void:
	workshop.tokens = int(info["tokens"])
	workshop.slots = Array(info["slots"]).duplicate()
	var utilities: Array[int] = []
	for index in info["utilities"]:
		utilities.append(int(index))
	workshop.utilities = utilities
	var purchased: Array[int] = []
	for index in info["purchased"]:
		purchased.append(int(index))
	workshop.purchased_utilities = purchased
	workshop.seal_kit = bool(info["seal_kit"])
	workshop.vest = int(info.get("vest", 0))
	workshop.helmet = int(info.get("helmet", 0))
	var mags: Dictionary = info["mags"]
	var equip := int(info["equip"])
	for index in mags:
		if int(index) not in player.magazines or int(index) == equip:
			player.magazines[int(index)] = mags[index]
	if not str(info["message"]).is_empty():
		workshop_message = str(info["message"])
	if equip >= 0 and workshop.owns(equip):
		workshop.equipped = -1
		workshop.equip_slot(Workshop.slot_for(equip))
	elif not workshop.owns(workshop.equipped):
		workshop.equipped = -1
		for next in [Workshop.Slot.PRIMARY, Workshop.Slot.PISTOL, Workshop.Slot.KNIFE]:
			if workshop.equip_slot(next):
				break
	if workshop.equipped != player.weapon_index or equip >= 0:
		var index := workshop.equipped
		if is_instance_valid(player.weapon_model) and index == player.weapon_index and player.magazines.has(index):
			player.ammo = player.magazines[index]
		equip_active_weapon()


## Leaving the server (or losing it): back to the local title screen.
func leave_online() -> void:
	menu_open = false
	workshop_open = false
	var config := ConfigFile.new()
	config.load(Preferences.PATH)
	mode = clampi(config.get_value("game", "mode", Mode.CAPTURE), 0, Mode.size() - 1)
	bot_level = clampi(config.get_value("game", "bot_level", 1), 0, BotBrain.NAMES.size() - 1)
	return_to_main()
