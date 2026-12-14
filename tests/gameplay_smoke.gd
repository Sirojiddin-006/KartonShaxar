extends SceneTree
## Godot --headless --path . --script res://tests/gameplay_smoke.gd

const TacticalMap := preload("res://scripts/tactical_map.gd")
const Workshop := preload("res://scripts/workshop.gd")
const Combat := preload("res://scripts/combat.gd")
const BotBrain := preload("res://scripts/bot_brain.gd")
const Preferences := preload("res://scripts/preferences.gd")
const Updater := preload("res://scripts/updater.gd")
const R30 := 11
const SHOTGUN := 8

var game
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	check_map()
	check_catalog()
	await check_shot()
	check_magazine()
	await check_slots()
	await check_throwables()
	check_preferences()
	check_updater()
	check_posts()
	check_perception_and_throws()
	check_drop_and_pickup()
	check_pickup_cluster()
	check_series_confirm()
	check_shop_layout()
	check_stats_and_menu()
	check_contest_and_post_bonus()
	check_series()
	check_carry_and_armor()
	check_armor_mechanics()
	check_wipe_sweep()
	check_capture_respawn()
	check_lonely_scoring()
	check_fold_jobs()
	check_bot_profiles()
	await create_timer(0.35).timeout
	print("Gameplay smoke test failures: ", failures)
	quit(1 if failures else 0)


func check_map() -> void:
	var map := Rect2(100, 100, 190, 190)
	for angle in [0.0, PI / 4, PI / 2, PI, -2.1]:
		var view := Basis(Vector3.UP, angle)
		var left := -view.x
		var forward := -view.z
		var center := TacticalMap.project(map, Vector2.ZERO, angle)
		expect(TacticalMap.project(map, Vector2(left.x, left.z), angle).x < center.x, "A must move left on the map")
		expect(TacticalMap.project(map, Vector2(forward.x, forward.z), angle).y < center.y, "W must move up on the map")


func check_catalog() -> void:
	var models := {}
	for category in range(Workshop.CATEGORY_NAMES.size()):
		expect(Workshop.category_count(category) == (4 if category == 3 else 5),
			"Each firearm category has five entries and the utility category has four")
	for index in range(Workshop.STOCK.size()):
		var item: Dictionary = Workshop.item_at(index)
		var model: PackedScene = item["model"]
		expect(not models.has(model.resource_path), "Each item has a distinct model")
		models[model.resource_path] = true
		var instance := model.instantiate()
		expect(instance.has_node("FoldedCardboard") and instance.has_node("PulseOrigin"), "Assets have a mesh and an origin")
		instance.free()
		if Workshop.is_utility(index):
			expect(item.has("effect") and not item.has("capacity"), "Each throwable has its own effect instead of ammo")
			continue
		expect(Workshop.slot_for(index) == (Workshop.Slot.PISTOL if index < 5 else Workshop.Slot.PRIMARY),
			"Every pistol and primary is assigned to its own slot")
		expect(Combat.damage(item, Combat.Zone.TORSO) > Combat.damage(item, Combat.Zone.ARM),
			"Torso hits must do more damage than arm hits")
		expect(Combat.damage(item, Combat.Zone.ARM) > Combat.damage(item, Combat.Zone.LEG),
			"Arm hits must do more damage than leg hits")
		expect(item["capacity"] > 0 and item["reserve"] > 0, "Each gun has a magazine and finite reserve")
	expect(models.size() == 19 and Workshop.STOCK[0]["cost"] == 0, "The complete catalog includes the free starter pistol")


func check_shot() -> void:
	var actor = game.actors[5]
	actor.position = Vector3(0, 0.04, 0)
	actor.shield_in = 0
	# Hit zones only: bots may have bought armour.
	actor.loadout.vest = 0
	actor.loadout.helmet = 0
	game.player.position = Vector3(0, 0.04, -2)
	await physics_frame
	await physics_frame
	fire(Vector3(0.405, 1.07, -1.4), Vector3.BACK, Workshop.STOCK[0])
	expect(actor.hp == 80, "A hit on the visible arm has independent damage")
	actor.hp = 100
	fire(Vector3(0.17, 0.40, -1.4), Vector3.BACK, Workshop.STOCK[0])
	expect(actor.hp == 84, "A hit on the visible leg has independent damage")
	actor.hp = 100
	actor.set_crouching(true)
	await physics_frame
	await physics_frame
	fire(Vector3(0, 0.94, -1.4), Vector3.BACK, Workshop.STOCK[0])
	expect(actor.hp == 16, "The head hitbox follows the crouched pose")
	actor.set_crouching(false)
	await physics_frame
	await physics_frame
	actor.hp = 100
	var aim := Vector3(0, 1.56, -1.4)
	fire(aim, Vector3.BACK, Workshop.STOCK[0])
	expect(actor.alive and actor.hp == 16, "A real pistol ray should do 84 head damage")
	actor.hp = 100
	fire(aim, Vector3.BACK, Workshop.STOCK[R30])
	expect(not actor.alive and actor.hp == 0, "A real R-30 head ray should eliminate a full-health actor")
	game.build_match(game.match_seed)


func fire(origin: Vector3, direction: Vector3, weapon: Dictionary) -> void:
	game.fire_drop(game.player, origin, direction, weapon)
	game.water.flush()


func check_magazine() -> void:
	game.workshop_open = true
	game.select_workshop_item(R30)
	var actor = game.player
	expect(game.workshop.tokens == Workshop.STARTING_TOKENS - Workshop.STOCK[R30]["cost"] and actor.ammo == {"loaded": 30, "reserve": 60}, "R-30 purchased with 30/60 ammo")
	actor.ammo["loaded"] = 24
	actor.begin_reload()
	actor.update_weapon(2.0, 6.1)
	expect(actor.ammo["loaded"] == 30 and actor.ammo["reserve"] == 54, "Reload moves rounds from reserve to magazine")
	game.select_workshop_item(0)
	game.select_workshop_item(R30)
	expect(actor.ammo["reserve"] == 54, "Re-equipping a gun does not duplicate ammo")
	game.close_workshop()


func check_slots() -> void:
	var actor = game.player
	expect(game.workshop.slots == [0, R30, Workshop.KNIFE_INDEX], "The purchased R-30, pistol and knife fill separate slots")
	game.set_running(true)
	game.switch_player_weapon()
	expect(actor.weapon_index == 0, "Quick switch selects the other firearm")
	var knife := InputEventKey.new()
	knife.physical_keycode = KEY_3
	knife.pressed = true
	var existing := ConfigFile.new()
	game.preferences.store_config(existing)
	game.preferences.reset_controls()
	game._unhandled_input(knife)
	expect(actor.weapon_index == Workshop.KNIFE_INDEX and actor.ammo.is_empty(), "Slot 3 equips the knife without ammo")
	game.switch_player_weapon()
	expect(actor.weapon_index == 0, "Quick switch from the knife restores the last firearm")
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	side.pressed = true
	expect(game.preferences.rebind("switch_weapon", 1, -side.button_index).is_empty(), "Side button can supplement Q")
	game._unhandled_input(side)
	expect(actor.weapon_index == R30 and actor.ammo["reserve"] == 54, "Side button switches weapons and preserves the magazine")
	game.preferences.load_config(existing)
	game.set_running(false)

	var loadout := Workshop.new()
	loadout.select_item(5)
	loadout.select_item(10)
	expect(loadout.slots == [0, 10, Workshop.KNIFE_INDEX] and not loadout.owns(5),
		"A new primary replaces the old primary while keeping the pistol and knife")
	loadout = Workshop.new()
	loadout.select_item(2)
	expect(loadout.slots == [2, -1, Workshop.KNIFE_INDEX] and not loadout.owns(0),
		"A new pistol replaces the old pistol")

	game.workshop.equip_slot(Workshop.Slot.KNIFE)
	game.equip_active_weapon()
	var target = game.actors[5]
	target.position = Vector3(0, 0.04, 0)
	target.shield_in = 0
	actor.position = Vector3(0, 0.04, -1.2)
	actor.rotation = Vector3(0, PI, 0)
	actor.camera.rotation.x = -0.36
	await physics_frame
	await physics_frame
	game.use_player_weapon(actor)
	expect(target.hp < actor.MAX_HP and game.water.active_count() == 0,
		"The knife can hit at close range without firing water")
	game.build_match(game.match_seed)


func check_throwables() -> void:
	var actor = game.player
	var target = game.actors[5]
	game.workshop_open = true
	game.select_workshop_item(SHOTGUN)
	game.water.clear()
	game.use_player_weapon(actor)
	expect(game.water.active_count() == Workshop.STOCK[SHOTGUN]["drops"],
		"A shotgun shot actually fires multiple drops")
	game.water.clear()
	var previous: int = game.workshop.equipped
	for index in range(Workshop.FIRST_UTILITY, Workshop.KNIFE_INDEX):
		game.select_workshop_item(index)
	game.close_workshop()
	expect(game.workshop.utilities.size() == 4, "All four kinds of throwable fit the inventory")
	expect(game.workshop.cycle_utility(), "Utility slot cycles through purchased throwables")
	game.equip_active_weapon()
	var grenade: int = game.workshop.equipped
	game.throw_player_utility(actor)
	expect(game.workshop.equipped == previous and not game.workshop.owns(grenade),
		"Throwing consumes one item and returns to the last firearm")
	actor.position = Vector3(0, 0.04, -2)
	actor.rotation.y = PI
	target.position = Vector3(0, 0.04, -1)
	target.shield_in = 0
	await physics_frame
	await physics_frame
	var thrown = game.throwables[0]
	var launch_point: Vector3 = thrown.global_position
	thrown.step(0.10)
	expect(thrown.global_position.distance_to(launch_point) > 0.5, "The released model travels before detonation")
	thrown.global_position = Vector3(0, 0.1, 0)
	thrown.detonate()
	expect(target.hp < target.MAX_HP, "Grenade damages a nearby visible enemy")
	game.workshop.select_item(grenade)
	expect(not game.workshop.owns(grenade), "A spent utility cannot be purchased again that round")
	game.workshop.cycle_utility()
	game.workshop.cycle_utility()
	game.equip_active_weapon()
	game.throw_player_utility(actor)
	thrown = game.throwables.back()
	thrown.global_position = Vector3(0, 1.0, 1)
	thrown.detonate()
	expect(actor.flash_in > 0.0, "Facing a visible flash temporarily affects the player")
	game.workshop.cycle_utility()
	game.equip_active_weapon()
	game.throw_player_utility(actor)
	thrown = game.throwables.back()
	thrown.global_position = Vector3(0, 0.1, 0)
	thrown.detonate()
	expect(game.smoke_between(Vector3(0, 1, -4), Vector3(0, 1, 4)), "Smoke obstructs sight across its volume")
	expect(not thrown.step(10.0) and not game.smoke_between(Vector3(0, 1, -4), Vector3(0, 1, 4)),
		"Expired smoke no longer blocks vision")
	game.build_match(game.match_seed)
	expect(game.throwables.is_empty() and game.workshop.utilities.is_empty(), "New matches clear active and carried utility")


## F7 without game.toggle_aa(), which would save into the real user://preferences.cfg.
func aa_toggle() -> void:
	game.preferences.toggle_aa()
	game.apply_video_profile()


func check_preferences() -> void:
	var config := ConfigFile.new()
	game.preferences.store_config(config)
	var legacy := ConfigFile.new()
	legacy.set_value("video", "low_graphics", false)
	legacy.set_value("controls", "fire", [KEY_9, 0])
	legacy.set_value("controls", "slot_primary", [KEY_4, 0])
	game.preferences.load_config(legacy)
	expect(game.video_label() == "To‘liq", "Existing full-profile preferences migrate")
	expect(game.preferences.bindings["fire"][0] == KEY_9 and game.preferences.bindings["shop_nine"][0] != KEY_9
		and game.preferences.bindings["slot_utility"][0] != KEY_4, "New actions respect existing custom bindings")
	expect(not game.preferences.rebind("switch_weapon", 1, KEY_W).is_empty(), "Conflicting gameplay bindings are rejected")
	game.preferences.video["scale"] = 60
	game.preferences.video["fog"] = 0
	game.apply_video_profile()
	expect(game.video_label() == "Maxsus" and is_equal_approx(root.scaling_3d_scale, 0.60)
		and not game.arena.environment.fog_enabled, "Custom graphics apply to the viewport and arena")
	# F7 anti-aliasing: on and off in the light preset without leaving it; presets keep the choice.
	game.preferences.apply_preset(true)
	expect(game.preferences.video["msaa"] == 0 and game.video_label() == "Yengil", "The light preset starts without AA")
	aa_toggle()
	expect(game.preferences.video["msaa"] == 1 and root.msaa_3d == Viewport.MSAA_2X and game.video_label() == "Yengil · AA",
		"F7 turns 2x MSAA on and the preset stays Yengil")
	game.preferences.apply_preset(false)
	game.preferences.apply_preset(true)
	expect(game.preferences.video["msaa"] == 1, "Switching presets keeps the chosen AA")
	game.preferences.set_aa(2)
	aa_toggle()
	expect(game.preferences.video["msaa"] == 0 and root.msaa_3d == Viewport.MSAA_DISABLED, "F7 turns AA off")
	aa_toggle()
	expect(game.preferences.video["msaa"] == 2, "F7 brings back the last AA level")
	var with_aa := ConfigFile.new()
	game.preferences.store_config(with_aa)
	game.preferences.load_config(legacy)
	expect(not game.preferences.aa_chosen and game.preferences.video["msaa"] == 1, "Old configs keep the preset's AA")
	game.preferences.load_config(with_aa)
	expect(game.preferences.aa_chosen and game.preferences.video["msaa"] == 2, "The AA choice is saved")
	# Mouse: sensitivity and invert-Y are saved and change how far the view turns.
	var player = game.player
	player.alive = true
	game.preferences.mouse = {"sensitivity": 200, "scoped": 100, "invert": 1}
	var saved := ConfigFile.new()
	game.preferences.store_config(saved)
	game.preferences.mouse = game.preferences.MOUSE_DEFAULTS.duplicate()
	game.preferences.load_config(saved)
	expect(game.preferences.mouse["sensitivity"] == 200 and game.preferences.mouse["invert"] == 1, "Mouse settings are saved")
	var yaw: float = player.rotation.y
	var pitch: float = player.pitch
	player.look_with_mouse(Vector2(10, 10))
	var fast_turn: float = absf(player.rotation.y - yaw)
	expect(player.pitch > pitch, "Inverted Y looks up when the mouse moves down")
	game.preferences.mouse = game.preferences.MOUSE_DEFAULTS.duplicate()
	yaw = player.rotation.y
	pitch = player.pitch
	player.look_with_mouse(Vector2(10, 10))
	expect(is_equal_approx(fast_turn, 2.0 * absf(player.rotation.y - yaw)) and player.pitch < pitch,
		"Double sensitivity turns twice as far; default Y looks down")
	game.preferences.load_config(config)
	game.apply_video_profile()


func park_actors() -> void:
	for index in range(game.actors.size()):
		var actor = game.actors[index]
		actor.position = game.arena.spawn_point(actor.team, actor.slot)


func check_posts() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(27019)
	var arena = game.arena
	expect(arena.posts.size() == arena.layout.posts.size() and arena.posts.size() >= 2, "The arena builds every lane post")
	park_actors()
	var point: Vector3 = arena.layout.posts[0]["point"]
	var ally = game.actors[1]
	var enemy = game.actors[6]
	ally.position = point
	game.update_posts(1.5)
	expect(arena.posts[0]["owner"] == -1, "A post is not taken instantly")
	game.update_posts(1.6)
	expect(arena.posts[0]["owner"] == 0, "Standing alone at a post for three seconds takes it")
	enemy.position = point + Vector3(1, 0, 0)
	game.update_posts(5.0)
	expect(arena.posts[0]["owner"] == 0, "A contested post does not change hands")
	ally.position = game.arena.spawn_point(0, 1)
	game.update_posts(3.1)
	expect(arena.posts[0]["owner"] == 1, "The enemy takes an uncontested post back")
	var keyed := -1
	for index in range(arena.panels.size() + arena.bridges.size()):
		if arena.key_post(index) == 0:
			keyed = index
	if keyed >= 0:
		expect(arena.toggle_panel(keyed, [], 0) == arena.PANEL_LOCKED, "A panel keyed by an enemy post is locked")
		expect(arena.toggle_panel(keyed, [], 1) != arena.PANEL_LOCKED, "The post owner can fold its panel")
	arena.reset_round()
	expect(arena.posts[0]["owner"] == -1, "Posts are neutral again at the start of a round")
	park_actors()


func check_perception_and_throws() -> void:
	var enemy = game.actors[6]
	var perception = game.team_brains[0].perception
	enemy.position = Vector3(0, 0.04, 0)
	perception.report(enemy)
	expect(perception.sightings.size() == 1, "A seen enemy is remembered")
	game.knocked_out(enemy)
	expect(perception.sightings.is_empty(), "A knocked-out enemy is forgotten at once")
	var bot = game.actors[1]
	bot.position = Vector3(0, 0.04, -2)
	bot.loadout.utilities.append(16)
	expect(not game.bot_throw(bot, 16, Vector3(0, 0, 18)), "Bots do not try throws beyond the real reach")
	expect(game.bot_throw(bot, 16, Vector3(0, 0, 6)), "Bots throw within the real reach")
	game.build_match(game.match_seed)


func check_pickup_cluster() -> void:
	game.build_match(game.match_seed)
	var spot: Vector3 = game.arena.spawn_point(0, 2) + Vector3.UP
	var first = null
	for count in range(7):
		var pickup = game.spawn_pickup(5, {"loaded": 10, "reserve": 20}, spot, Vector3.ZERO)
		if first == null:
			first = pickup
	var near := 0
	for pickup in game.pickups:
		if is_instance_valid(pickup) and pickup.position.distance_to(spot) < 1.0:
			near += 1
	expect(near == game.PICKUP_CLUSTER and not game.pickups.has(first), "A heap of dropped guns keeps only the newest few")
	game.build_match(game.match_seed)


func check_series_confirm() -> void:
	game.build_match(game.match_seed)
	game.set_running(true)
	game.round_wins = [2, 1]
	game.set_running(false)
	expect(game.menu_screen() == game.MenuScreen.PAUSE, "Escape mid-series shows the pause menu")
	game.activate_menu("main")
	expect(game.confirm_pending == "main" and game.round_wins == [2, 1], "Leaving mid-series asks for a second press")
	var labels: Array = []
	for item in game.menu_items():
		labels.append(item[1])
	expect(labels.has("Bosh menyuga · yana bosing"), "The armed menu entry says it needs another press")
	game.pick_map(game.MAP_SEEDS[1])
	expect(game.map_confirm == game.MAP_SEEDS[1], "Picking a map mid-series asks for a second choice")
	game.map_confirm = -1
	game.round_wins = [0, 0]
	game.build_match(game.match_seed)


func check_drop_and_pickup() -> void:
	game.build_match(game.match_seed)
	var player = game.player
	game.workshop_open = true
	game.select_workshop_item(R30)
	game.close_workshop()
	player.position = Vector3(0, 0.04, -2)
	player.magazines[R30]["loaded"] = 7
	player.begin_inspect()
	expect(player.inspect_in > 0.0, "F starts a weapon inspect")
	game.drop_player_weapon()
	expect(player.inspect_in == 0.0, "Switching away from a weapon cancels the inspect")
	expect(game.workshop.slots[Workshop.Slot.PRIMARY] == -1 and game.pickups.size() == 1,
		"G drops the held rifle into the world")
	var pickup = game.pickups[0]
	expect(pickup.index == R30 and pickup.ammo["loaded"] == 7, "A dropped weapon keeps its magazine")
	expect(game.workshop.equipped == 0, "After dropping the rifle the player holds the pistol")
	pickup.position = player.position + Vector3(0.6, 0, 0)
	expect(game.nearest_pickup(player) == pickup, "A weapon at the player's feet can be picked up")
	game.use_action(false, true)
	expect(game.workshop.slots[Workshop.Slot.PRIMARY] == R30 and player.ammo["loaded"] == 7 and game.pickups.is_empty(),
		"E picks the weapon back up with its magazine")
	var bot = game.actors[6]
	bot.loadout.slots[Workshop.Slot.PRIMARY] = R30
	game.knocked_out(bot)
	expect(game.pickups.size() == 1 and game.pickups[0].index == R30, "A knocked-out bot drops its rifle")
	game.build_match(game.match_seed)
	expect(game.pickups.is_empty(), "Dropped weapons are cleared for the next round")


func check_shop_layout() -> void:
	var hud = game.hud
	var origin: Vector2 = hud.workshop_origin(hud.get_viewport_rect().size)
	var found := 0
	for index in range(Workshop.FIRST_UTILITY + 4):
		if hud.workshop_option_at(hud.workshop_card(origin, index).get_center()) == index:
			found += 1
	expect(found == Workshop.FIRST_UTILITY + 4, "Every catalogue item has its own card in the one-window shop")
	expect(hud.workshop_option_at(hud.workshop_tab(origin, 2).get_center()) == hud.FIRST_SHOP_TAB - 2,
		"Column headers still select a category for the number keys")
	expect(not hud.workshop_preview(origin).intersects(hud.workshop_card(origin, Workshop.FIRST_UTILITY + 3)),
		"The figure on the right does not cover the last column of cards")
	# CS-style number keys: category first (4 = throwables), then the row in it.
	game.workshop_open = true
	game.press_workshop_number(3)
	expect(game.workshop_pick == 3 and game.workshop_category == 3, "The first number key picks a category")
	game.press_workshop_number(1)
	expect(game.workshop_pick == -1, "The second number key buys a row and clears the pending category")
	game.press_workshop_number(4)
	expect(game.workshop_pick == -1 and game.workshop_category == 3, "Number 5 is not a category")
	game.workshop_open = false
	var icons := preload("res://scripts/weapon_icons.gd")
	var mapped := 0
	for index in range(Workshop.KNIFE_INDEX + 1):
		if icons.index_for_title(Workshop.item_at(index)["title"]) == index:
			mapped += 1
	expect(mapped == Workshop.KNIFE_INDEX + 1 and icons.index_for_title("Granata") == Workshop.FIRST_UTILITY,
		"Every weapon title the kill feed stores finds its pen drawing")


func check_stats_and_menu() -> void:
	if game.mode != game.Mode.CAPTURE:
		game.mode = game.Mode.CAPTURE
	game.return_to_main()
	expect(game.menu_screen() == game.MenuScreen.MAIN and game.menu_items()[0][0] == "play", "A fresh match opens on the title menu")
	var victim = game.actors[5]
	var helper = game.actors[1]
	victim.shield_in = 0.0
	victim.last_attacker = helper
	victim.last_weapon = "Test"
	victim.take_hit(50)
	victim.last_attacker = game.player
	victim.last_weapon = "R-30"
	victim.last_zone = Combat.Zone.HEAD
	victim.last_pierced = true
	victim.take_hit(120)
	expect(not victim.alive and victim.stats["deaths"] == 1, "The victim records a death")
	expect(game.player.stats["kills"] == 1 and game.player.stats["heads"] == 1 and game.player.stats["damage"] == 50,
		"The killer gets the kill, the head shot and only the HP actually removed as damage")
	expect(helper.stats["assists"] == 1 and helper.stats["damage"] == 50, "40+ damage on a victim someone else finishes is an assist")
	expect(game.kill_feed.size() == 1 and game.kill_feed[0]["head"] and game.kill_feed[0]["assist"] == helper
		and game.kill_feed[0]["weapon"] == "R-30", "The kill feed shows weapon, head shot and assist")
	expect(game.kill_feed[0]["pierced"] and game.kill_feed[0].has("smoke") and game.kill_feed[0].has("blind")
		and game.kill_feed[0].has("air") and game.kill_feed[0].has("noscope"), "The kill feed records the circumstances it draws as marks")
	game.scores[0] = game.TARGET_SCORE
	game.end_round()
	expect(game.menu_screen() == game.MenuScreen.ROUND_END and game.round_mvp == game.player and game.player.stats["mvp"] == 1,
		"The winning side's top fragger is the round MVP")
	expect(not game.round_reason.is_empty(), "The round end explains why the round ended")
	game.next_round()
	expect(game.kill_feed.is_empty() and game.player.stats["round_kills"] == 0 and game.player.stats["kills"] == 1,
		"Round stats reset each round, match stats persist")
	game.set_running(false)
	expect(game.menu_screen() == game.MenuScreen.PAUSE and game.menu_items()[0][1] == "Davom etish", "Escape mid-round shows the pause menu")
	game.return_to_main()
	expect(game.menu_screen() == game.MenuScreen.MAIN and game.player.stats["kills"] == 0, "Back to main menu starts a fresh match")


func check_contest_and_post_bonus() -> void:
	expect(is_equal_approx(game.capture_rate_for(1, 0), 1.0), "One uncontested occupant earns the base rate")
	expect(game.capture_rate_for(2, 2) == 0.0, "An even contest earns nothing")
	expect(is_equal_approx(game.capture_rate_for(3, 1), (1.0 + 2.0 * game.CAPTURE_CROWD) * 2.0 / 3.0), "3 v 1 earns 2/3 of an uncontested three")
	if game.mode != game.Mode.CAPTURE:
		game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.arena.set_post_owner(0, 0)
	expect(game.projected_tokens(game.player) == Workshop.STARTING_TOKENS + game.POST_BONUS
		and game.projected_tokens(game.actors[5]) == Workshop.STARTING_TOKENS, "A held lane post adds next-round tokens")
	expect(game.token_breakdown(game.player) == "%d boshlang‘ich + %d ustun" % [Workshop.STARTING_TOKENS, game.POST_BONUS],
		"The round-end screen explains where next round's tokens come from")
	game.scores[0] = game.TARGET_SCORE
	game.end_round()
	game.next_round()
	expect(game.workshop.tokens == Workshop.STARTING_TOKENS + game.POST_BONUS, "The post bonus is paid at the next round")
	game.set_running(false)
	game.build_match(game.match_seed)


func check_series() -> void:
	if game.mode != game.Mode.CAPTURE:
		# The saved preference may be the core mode; this check is about the capture series.
		game.mode = game.Mode.CAPTURE
		game.build_match(game.match_seed)
	var first_arena = game.arena
	game.end_round()
	expect(game.round_wins == [0, 0], "A draw must not award a round win")
	game.next_round()
	for winner in [0, 1, 0, 1, 0, 0, 0]:
		game.scores[winner] = game.TARGET_SCORE
		game.end_round()
		if not game.match_finished:
			game.next_round()
			expect(game.round_remaining == game.ROUND_TIME and game.arena == first_arena, "Short rounds reuse the same arena")
	expect(game.match_finished and game.round_wins == [5, 2], "The first team to five wins ends the series")


## Survivors keep guns, unused utilities and armour into the next round; the fallen start over.
## Armour takes its share of torso and head hits, never of leg hits, and snipers push through.
## Demo 0.14: repair price, the shooter's armour marker, the vest's grip under fire, visible pieces.
func check_armor_mechanics() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.set_running(true)
	var shop: Workshop = game.workshop
	shop.tokens = 30
	expect(shop.armor_cost(true) == Workshop.VEST_COST, "A new vest costs the full price")
	shop.buy_vest()
	shop.vest = Workshop.VEST_POINTS - 10
	expect(shop.armor_cost(true) == 1, "A slightly worn vest is repaired for 1 token")
	shop.vest = 5
	expect(shop.armor_cost(true) == Workshop.VEST_COST, "A nearly broken vest costs the full price again")
	var before: int = shop.tokens
	expect(shop.buy_vest() == "Karton jilet tuzatildi." and shop.tokens == before - Workshop.VEST_COST, "Repair takes the price")
	var bot = game.actors[0]
	var enemy_team: int = 1 - game.player.team
	for actor in game.actors:
		if actor.team == enemy_team:
			bot = actor
			break
	bot.shield_in = 0.0
	bot.loadout.vest = Workshop.VEST_POINTS
	bot.loadout.helmet = Workshop.HELMET_POINTS
	var rifle: Dictionary = Workshop.STOCK[R30]
	var damage: int = game.armor_damage(bot, Combat.damage(rifle, Combat.Zone.TORSO), Combat.Zone.TORSO, rifle)
	expect(bot.take_hit(damage), "An armoured bot takes the rest of the hit")
	game.on_drop_hit(game.player, bot, Combat.Zone.TORSO, damage)
	expect(game.hit_kind == game.HitKind.ARMOR and "jilet" in game.hit_message, "The shooter sees the vest soak the hit")
	expect(bot.armor_soaked == 0, "The soak is cleared after the hit is reported")
	var head: int = game.armor_damage(bot, Combat.damage(rifle, Combat.Zone.HEAD), Combat.Zone.HEAD, rifle)
	bot.take_hit(head)
	game.on_drop_hit(game.player, bot, Combat.Zone.HEAD, head)
	expect(bot.loadout.helmet == 0 and (not bot.alive or game.hit_message.ends_with("sindi")), "A broken helmet is reported")
	bot.hp = 100
	bot.alive = true
	bot.velocity = Vector3.ZERO
	bot.loadout.vest = Workshop.VEST_POINTS
	bot.apply_force(Vector3.FORWARD, 1.0)
	var armoured := Vector2(bot.velocity.x, bot.velocity.z).length()
	bot.velocity = Vector3.ZERO
	bot.loadout.vest = 0
	bot.apply_force(Vector3.FORWARD, 1.0)
	expect(armoured < Vector2(bot.velocity.x, bot.velocity.z).length() * 0.7, "A vest takes part of the shove")
	bot.velocity = Vector3.ZERO
	if bot.body:
		bot.loadout.vest = 20
		bot.loadout.helmet = 0
		bot._process(0.016)
		expect(bot.body.wears_vest and not bot.body.wears_helmet, "Bots wear the armour they have")
	var worn: Workshop = Workshop.new()
	worn.vest = 30
	expect(BotBrain.armor_head_bias(worn) > 0.0, "Bots go for the head of a vest without a helmet")
	game.set_running(false)


func check_carry_and_armor() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.set_running(true)
	var shop: Workshop = game.workshop
	shop.tokens = 30
	shop.select_item(R30)
	shop.select_item(Workshop.FIRST_UTILITY + 1)
	expect(shop.buy_vest() == "Karton jilet olindi." and shop.vest == Workshop.VEST_POINTS, "A vest can be bought")
	expect(shop.buy_vest().ends_with("shart emas."), "A whole vest is not sold twice")
	shop.buy_helmet()
	var rifle: Dictionary = Workshop.STOCK[R30]
	var head: int = Combat.damage(rifle, Combat.Zone.HEAD)
	game.player.shield_in = 0.0
	var taken: int = game.armor_damage(game.player, head, Combat.Zone.HEAD, rifle)
	expect(taken < 100 and taken == head - Workshop.HELMET_POINTS and shop.helmet == 0, "A helmet saves from one rifle headshot")
	expect(game.armor_damage(game.player, 30, Combat.Zone.LEG, rifle) == 30, "Legs are never covered")
	var sniper: Dictionary = Workshop.STOCK[14]
	expect(game.armor_damage(game.player, 90, Combat.Zone.TORSO, sniper) > 70, "Snipers push through the vest")
	expect(shop.vest < Workshop.VEST_POINTS, "The vest loses the points it soaked up")
	var vest_left: int = shop.vest
	var bot = game.actors[0]
	var dead = game.actors[1]
	bot.loadout.select_item(R30)
	dead.loadout.tokens = 20
	dead.loadout.select_item(12)
	dead.alive = false
	var bot_gun: int = bot.loadout.slots[Workshop.Slot.PRIMARY]
	game.finished = true
	game.next_round()
	shop = game.workshop
	expect(shop.slots[Workshop.Slot.PRIMARY] == R30 and shop.equipped == R30 and game.player.weapon_index == R30,
		"A surviving player keeps the rifle and holds it")
	expect(Workshop.FIRST_UTILITY + 1 in shop.utilities, "Unused utilities are kept")
	expect(shop.vest == vest_left and shop.helmet == 0, "Armour carries over as it is")
	expect(shop.tokens == game.projected_tokens(game.player) or shop.tokens == Workshop.STARTING_TOKENS, "Tokens follow the economy")
	expect(game.player.ammo["loaded"] == rifle["capacity"], "A kept gun starts with a full magazine")
	expect(bot.loadout.slots[Workshop.Slot.PRIMARY] == bot_gun, "A surviving bot keeps its gun")
	expect(dead.loadout.slots[Workshop.Slot.PRIMARY] != 12 or dead.loadout.tokens < 20, "A fallen bot starts over")
	game.player.alive = false
	game.finished = true
	game.next_round()
	expect(game.workshop.slots[Workshop.Slot.PRIMARY] == -1 and game.workshop.vest == 0, "A fallen player starts over")
	game.set_running(false)
	game.build_match(game.match_seed)


## Capture: a wipe starts a short sweep instead of ending the round; the centre points still decide.
func check_wipe_sweep() -> void:
	if game.mode != game.Mode.CAPTURE:
		game.mode = game.Mode.CAPTURE
	# The fallen team led on points and the survivors never reach the centre: the leaders win.
	game.build_match(game.match_seed)
	game.set_running(true)
	game.scores = [9.0, 4.0]
	for actor in game.actors:
		if actor.team == 0:
			actor.alive = false
	game._physics_process(0.1)
	expect(not game.finished and game.sweep_team == 1 and game.round_remaining <= game.SWEEP_TIME,
		"A wipe starts the sweep window instead of ending the round")
	for step in range(200):
		if game.finished:
			break
		game._physics_process(0.1)
	expect(game.finished and game.last_winner == 0, "Survivors who never overtake the centre points lose the round")
	# Nobody had points: the survivors win as soon as they score in the centre.
	game.build_match(game.match_seed)
	game.set_running(true)
	for actor in game.actors:
		if actor.team == 1:
			actor.alive = false
	game.player.position = Vector3(0, game.player.position.y, 0)
	for step in range(20):
		if game.finished:
			break
		game._physics_process(0.1)
	expect(game.finished and game.last_winner == 0 and game.round_remaining > 10.0, "Survivors who take the lead in the centre win at once")
	game.set_running(false)
	game.build_match(game.match_seed)


## Capture comeback: one extra life a round, back at base after respawn_delay without the dropped
## gun; a team waiting for its comeback is not wiped.
func check_capture_respawn() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.set_running(true)
	var marjon: Array = game.actors.filter(func(actor): return actor.team == 1)
	var bot = marjon[0]
	bot.loadout.slots[Workshop.Slot.PRIMARY] = 10
	for actor in marjon:
		actor.alive = false
		game.knocked_out(actor)
	expect(game.respawn_queue.has(bot) and game.waiting(1) == marjon.size(), "Fallen capture actors wait for a comeback")
	expect(game.pickups.size() > 0, "The fallen bot drops its main gun")
	game._physics_process(0.1)
	expect(game.sweep_team == -1 and not game.finished, "A team waiting for its comeback is not wiped")
	for step in range(int(game.respawn_delay * 10.0) + 2):
		game._physics_process(0.1)
	expect(bot.alive and game.arena.in_base(1, bot.position), "The bot is back at its base after the delay")
	expect(bot.loadout.slots[Workshop.Slot.PRIMARY] == -1 and bot.weapon_index == bot.loadout.slots[Workshop.Slot.PISTOL],
		"The comeback holds the pistol, the main gun stayed where it fell")
	for actor in marjon:
		actor.alive = false
		game.knocked_out(actor)
	expect(not game.respawn_queue.has(bot), "Only one comeback per round")
	game._physics_process(0.1)
	expect(game.sweep_team == 0, "With no lives left the wipe starts the sweep")
	game.set_running(false)
	game.build_match(game.match_seed)
	expect(game.respawn_queue.is_empty() and game.respawned.is_empty(), "A new match clears the comebacks")


## The centre fills at full speed against a full team and at LONELY_RATE while every opponent is down.
func check_lonely_scoring() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.set_running(true)
	expect(game.round_remaining == 60.0 and game.target_score == 26.0, "Capture rounds last 60 s for 26 points")
	game.alive_counts = [5, 5]
	expect(is_equal_approx(game.lonely_factor(0), 1.0), "Full rate against five standing opponents")
	game.alive_counts = [5, 0]
	expect(is_equal_approx(game.lonely_factor(0), game.LONELY_RATE), "LONELY_RATE while every opponent is down")
	var bot = game.actors.filter(func(actor): return actor.team == 0 and actor != game.player)[0]
	bot.position = Vector3(0, bot.position.y, 0)
	for actor in game.actors:
		if actor.team == 1:
			actor.alive = false
			game.knocked_out(actor)
	game._physics_process(0.1)
	var slow: float = game.capture_rate
	expect(slow > 0.0 and is_equal_approx(slow, game.capture_rate_for(1, 0) * game.LONELY_RATE),
		"The holder scores at the lonely rate while the opponents wait for their comeback")
	game.set_running(false)
	game.build_match(game.match_seed)


## A fallen bot hands its fold job back to the team; far jobs are not handed out at all.
func check_fold_jobs() -> void:
	game.mode = game.Mode.CAPTURE
	game.build_match(game.match_seed)
	game.set_running(true)
	var brain = game.team_brains[1]
	var bot = game.actors.filter(func(actor): return actor.team == 1)[0]
	expect(game.arena.panels.size() > 0, "The test map has panels")
	var index := 0
	var near: Vector3 = game.arena.layout.waypoints.get_point_position(game.arena.layout.gates[0]["approach"])
	bot.position = Vector3(near.x, bot.position.y, near.z)
	expect(brain.assign_fold(index, not brain.is_open(index), bot) and brain.fold_job(bot) == index, "A bot takes a fold job")
	bot.alive = false
	game.knocked_out(bot)
	expect(brain.fold_job(bot) < 0, "A fallen bot's fold job is cancelled")
	# Only one bot left standing: a panel further than FOLD_MAX_ROUTE from it gets no job.
	var walker = game.actors.filter(func(actor): return actor.team == 1 and actor.alive and actor.brain != null)[0]
	for actor in game.actors:
		if actor.team == 1 and actor != walker:
			actor.alive = false
	var layout = game.arena.layout
	for candidate in range(game.arena.panels.size()):
		var gate: Dictionary = layout.gates[candidate]
		var start: int = layout.nearest_point(walker.position)
		if minf(layout.path_length(start, gate["approach"]), layout.path_length(start, gate["exit"])) > brain.FOLD_MAX_ROUTE:
			expect(not brain.assign_fold(candidate, not brain.is_open(candidate)), "Fold jobs beyond FOLD_MAX_ROUTE are not handed out")
			break
	game.set_running(false)
	game.build_match(game.match_seed)


func check_bot_profiles() -> void:
	expect(BotBrain.NAMES == ["Oson", "O‘rta", "Qiyin", "Ekstremal"], "Four difficulty levels are available")
	for index in range(1, BotBrain.PROFILES.size()):
		expect(BotBrain.PROFILES[index]["reaction"] < BotBrain.PROFILES[index - 1]["reaction"],
			"Reaction time improves with difficulty")
	expect(BotBrain.PROFILES[3]["cover_health"] > BotBrain.PROFILES[1]["cover_health"],
		"Advanced bots consider cover earlier")


func check_updater() -> void:
	expect(Updater.newer_version("0.13", "0.12"), "0.13 is newer than 0.12")
	expect(Updater.newer_version("1.0", "0.99"), "1.0 is newer than 0.99")
	expect(not Updater.newer_version("0.12", "0.12"), "same version is not newer")
	expect(not Updater.newer_version("0.9", "0.12"), "0.9 is older than 0.12")
	var updater: Updater = game.updater
	expect(not updater.available(), "no update row without a newer version.json")
	# A zip with a fake binary: size + sha256 check and extraction.
	DirAccess.make_dir_recursive_absolute(Updater.DIR)
	var zip_path := Updater.DIR + "/test.zip"
	var packer := ZIPPacker.new()
	packer.open(zip_path)
	var name := "KartonShahar.exe" if OS.get_name() == "Windows" else "KartonShahar.x86_64"
	packer.start_file(name)
	packer.write_file("yangi o'yin".to_utf8_buffer())
	packer.close_file()
	packer.close()
	var bytes := FileAccess.get_file_as_bytes(zip_path)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	var probe := Updater.new()
	probe.file_size = bytes.size()
	probe.file_sha = hashing.finish().hex_encode()
	expect(probe.verify(zip_path), "update zip passes the sha256 check")
	probe.file_sha = "00" + probe.file_sha.substr(2)
	expect(not probe.verify(zip_path), "a wrong sha256 is refused")
	var extracted := probe.extract_binary(zip_path)
	expect(FileAccess.get_file_as_string(extracted) == "yangi o'yin", "the binary comes out of the zip")
	probe.clear_folder("")
	expect(not FileAccess.file_exists(zip_path), "the update folder is emptied")
	probe.free()
	updater.state = Updater.State.READY
	updater.version = "9.9"
	expect(game.main_menu_items().any(func(item): return item[0] == "update"), "a ready update shows in the main menu")
	updater.state = Updater.State.IDLE
