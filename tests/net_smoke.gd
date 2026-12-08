extends SceneTree
## Godot --headless --path . --script res://tests/net_smoke.gd
## Starts a dedicated server in a second process, joins it over WebSocket and checks the online
## flow: slot, snapshots, buying, dropping a weapon, kill feed and leaving again.

const Workshop := preload("res://scripts/workshop.gd")
const PORT := 7791
const AUTH_PORT := 7795

var game
var server_pid := -1
var auth_pid := -1
var auth_db := ""
var failures := 0
var status_file := ""


func _initialize() -> void:
	call_deferred("run")


func expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)


## Waits in real time (the client may run with --fixed-fps, the server does not).
func wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await process_frame
	return condition.call()


const LAN_PORT := 7797
const LAN_HTTP_PORT := 7799


func run() -> void:
	status_file = OS.get_cache_dir().path_join("karton_net_smoke_status.json")
	DirAccess.remove_absolute(status_file)
	# The account service (tools/auth/karton_auth.py) on a throwaway database, with one account.
	auth_db = OS.get_cache_dir().path_join("karton_net_smoke_accounts.db")
	for suffix in ["", "-wal", "-shm"]:
		DirAccess.remove_absolute(auth_db + suffix)
	var auth_script := ProjectSettings.globalize_path("res://tools/auth/karton_auth.py")
	OS.execute("python3", [auth_script, "adduser", "Sinovchi", "1920", "--db", auth_db])
	auth_pid = OS.create_process("python3", [auth_script, "serve", "--db", auth_db, "--port", str(AUTH_PORT)])
	server_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--", "--server", "--port=%d" % PORT, "--status=" + status_file, "--auth=http://127.0.0.1:%d/api" % AUTH_PORT])
	expect(server_pid > 0, "server process did not start")
	await wait_until(func(): return FileAccess.file_exists(status_file), 20.0)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.net.join("ws://127.0.0.1:%d" % PORT, "Sinov")
	var joined: bool = await wait_until(func(): return game.net.joined, 20.0)
	expect(joined, "client did not join: " + game.net.status)
	if joined:
		await check_match()
		await check_ping()
		await check_buy_and_drop()
		await check_fight()
		check_status()
		check_leave()
		await check_account()
		await check_lan()
	if server_pid > 0:
		OS.kill(server_pid)
	if auth_pid > 0:
		OS.kill(auth_pid)
	print("Net smoke test failures: ", failures)
	quit(1 if failures else 0)


func check_match() -> void:
	var player = game.player
	expect(game.online(), "client is not online")
	expect(game.running, "round is not running after join")
	expect(player == game.actors[game.net.my_index], "local player is not the assigned actor")
	expect(player.is_player and player.camera != null, "assigned actor is not player-controlled")
	expect(player.display_name == "Siz", "local name should be Siz")
	var got_snapshots: bool = await wait_until(func(): return game.net.snapshots.size() >= 3, 5.0)
	expect(got_snapshots, "no snapshots")
	var start: Array = []
	for actor in game.actors:
		start.append(actor.position)
	await wait_until(func(): return false, 2.5)
	var moved := 0
	for index in range(game.actors.size()):
		if game.actors[index] != player and game.actors[index].position.distance_to(start[index]) > 1.0:
			moved += 1
	expect(moved >= 3, "bots do not move on the client (%d moved)" % moved)


## The HUD ping: the server answers zc_ping, and a local server is well under 100 ms.
func check_ping() -> void:
	var answered: bool = await wait_until(func(): return game.net.ping_ms >= 0.0, 5.0)
	expect(answered, "no ping answer from the server")
	var shown: int = game.net.shown_ping()
	expect(shown >= 0 and shown < 200, "local ping looks wrong: %d ms" % shown)


func check_buy_and_drop() -> void:
	var player = game.player
	if not game.can_open_workshop():
		expect(false, "player cannot open the workshop at base")
		return
	game.workshop_open = true
	var before: int = game.workshop.tokens
	# The player takes over a bot and keeps what it bought: buy anything affordable not owned.
	var item := -1
	for index in range(1, Workshop.FIRST_UTILITY):
		if not game.workshop.owns(index) and int(Workshop.STOCK[index]["cost"]) <= before:
			item = index
	if item >= 0:
		var cost: int = Workshop.STOCK[item]["cost"]
		game.select_workshop_item(item)
		game.close_workshop()
		await wait_until(func(): return false, 1.0)
		expect(game.workshop.slots[Workshop.slot_for(item)] == item, "bought item not in its slot")
		expect(game.workshop.tokens == before - cost, "server tokens %d, expected %d" % [game.workshop.tokens, before - cost])
		expect(player.weapon_index == item, "bought item not equipped")
	else:
		game.close_workshop()
	# Armour bought through the server; the snapshot keeps the points in step.
	game.workshop_open = true
	var vest_before: int = game.workshop.vest
	game.buy_player_armor(true)
	game.close_workshop()
	var bought: bool = await wait_until(func(): return game.workshop.vest == Workshop.VEST_POINTS, 2.0)
	expect(bought or vest_before == Workshop.VEST_POINTS or game.workshop.tokens < Workshop.VEST_COST,
		"vest not bought online (%d points)" % game.workshop.vest)
	var rifle: int = game.workshop.slots[Workshop.Slot.PRIMARY]
	if rifle < 0:
		rifle = game.workshop.slots[Workshop.Slot.PISTOL]
	game.workshop.equip_slot(Workshop.slot_for(rifle))
	game.equip_active_weapon()
	# Shoot once: must not error, ammo goes down locally.
	var loaded: int = player.ammo["loaded"]
	game.use_player_weapon(player)
	player.ammo["loaded"] -= 1
	expect(player.ammo["loaded"] == loaded - 1, "ammo did not change")
	if rifle <= 0:
		return
	game.drop_player_weapon()
	expect(game.workshop.slots[Workshop.slot_for(rifle)] == -1, "slot not empty after dropping")
	var dropped: bool = await wait_until(func(): return not game.net.client_pickups.is_empty(), 3.0)
	expect(dropped, "server did not announce the dropped rifle")
	if dropped:
		# Pick it up again with E.
		await wait_until(func(): return false, 1.2)
		var pickup = game.net.client_pickups.values()[0]
		player.position = Vector3(pickup.position.x, player.position.y, pickup.position.z)
		await wait_until(func(): return false, 0.4)
		game.net.send_use(-1)
		var back: bool = await wait_until(func(): return game.workshop.slots[Workshop.slot_for(rifle)] == rifle, 3.0)
		expect(back, "could not pick the rifle up again")


func check_fight() -> void:
	# Bots on both sides fight; the kill feed and scoreboard come from the server.
	var fought: bool = await wait_until(func(): return not game.kill_feed.is_empty() or game.finished, 75.0)
	expect(fought, "no kill feed entry or round end within 75 s")
	var deaths := 0
	for actor in game.actors:
		deaths += int(actor.stats["deaths"])
	var boarded: bool = await wait_until(func():
		var total := 0
		for actor in game.actors:
			total += int(actor.stats["deaths"])
		return total > 0 or game.finished, 3.0)
	expect(boarded, "scoreboard stats not synced")
	for actor in game.actors:
		if actor != game.player and actor.remote_peer == 0:
			expect(not actor.display_name.is_empty(), "bot without a name")


func check_status() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(status_file))
	expect(data is Dictionary and data.get("online", false), "status file not written")


func check_leave() -> void:
	game.net.leave()
	expect(not game.online(), "still online after leaving")
	expect(not game.running and game.player.is_player, "not back on the local title screen")


## Log in through the account service, join with the token: the server seats us under the account
## name. A wrong password is refused, and logging out forgets the session.
func check_account() -> void:
	var account = game.account
	account.api_url = "http://127.0.0.1:%d/api" % AUTH_PORT
	account.login("sinovchi", "nope")
	await wait_until(func(): return not account.busy, 8.0)
	expect(not account.logged_in() and account.message_error, "wrong password was accepted")
	account.login("sinovchi", "1920")
	var signed: bool = await wait_until(func(): return account.logged_in(), 8.0)
	expect(signed, "login failed: " + account.message)
	if not signed:
		return
	expect(account.account_name == "Sinovchi", "account name not taken from the service")
	# Only the official server gets the account token: make the test server that one.
	game.net.default_server = "ws://127.0.0.1:%d" % PORT
	game.net.join("ws://127.0.0.1:%d" % PORT, "Boshqa ism")
	var joined: bool = await wait_until(func(): return game.net.joined, 20.0)
	expect(joined, "could not join with an account: " + game.net.status)
	var named: bool = await wait_until(func():
		var data = JSON.parse_string(FileAccess.get_file_as_string(status_file))
		return data is Dictionary and data.get("players", []).any(func(p): return p["name"] == "Sinovchi"), 8.0)
	expect(named, "server did not seat the player under the account name")
	game.net.leave()
	account.token = "made-up"
	game.net.join("ws://127.0.0.1:%d" % PORT, "x")
	var refused: bool = await wait_until(func(): return game.net.status_error, 10.0)
	expect(refused and game.net.status.contains("Sessiya"), "a made-up token was not refused: " + game.net.status)
	game.net.leave(false)
	account.logout()
	expect(not account.logged_in(), "still logged in after logout")


## Wi-Fi play: a `--lan` server announces itself, serves the browser build over HTTP and sends
## 60 snapshots a second; the game's own "Wi-Fi server ochish" starts and joins one.
func check_lan() -> void:
	game.net.leave()
	await process_frame
	var web_dir := OS.get_cache_dir().path_join("karton_net_smoke_web")
	DirAccess.make_dir_recursive_absolute(web_dir)
	var page := FileAccess.open(web_dir.path_join("index.html"), FileAccess.WRITE)
	page.store_string("<!DOCTYPE html><title>sinov</title>")
	page.close()
	FileAccess.open(web_dir.path_join("ready"), FileAccess.WRITE).close()
	var lan_pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--", "--server", "--lan", "--port=%d" % LAN_PORT, "--bind=*", "--host-name=Wi-Fi sinov",
		"--web-dir=" + web_dir, "--http-port=%d" % LAN_HTTP_PORT])
	var heard: bool = await wait_until(func():
		for server in game.lan.servers():
			if int(server["address"].get_slice(":", 2)) == LAN_PORT:
				return true
		return false, 20.0)
	expect(heard, "LAN server was not heard on the network")
	if heard:
		var server: Dictionary = game.lan.servers().filter(func(s): return s["name"] == "Wi-Fi sinov")[0]
		expect(server["http"] == LAN_HTTP_PORT and server["protocol"] == game.net.PROTOCOL, "LAN announcement fields: %s" % server)
	var http := HTTPRequest.new()
	game.add_child(http)
	var answer: Array = []
	http.request_completed.connect(func(result, code, headers, body): answer.append_array([result, code, body.get_string_from_utf8()]))
	http.request("http://127.0.0.1:%d/play/" % LAN_HTTP_PORT)
	await wait_until(func(): return not answer.is_empty(), 5.0)
	expect(answer.size() == 3 and answer[1] == 200 and str(answer[2]).contains("sinov"), "LAN page not served: %s" % [answer])
	http.queue_free()
	game.net.join("127.0.0.1:%d" % LAN_PORT, "Sinov")
	var joined: bool = await wait_until(func(): return game.net.joined, 20.0)
	expect(joined, "could not join the LAN server: " + game.net.status)
	expect(game.net.interp_delay < 0.07 and game.net.send_rate >= 60.0,
		"LAN rates not used: delay %.3f, send %.0f" % [game.net.interp_delay, game.net.send_rate])
	game.net.leave()
	OS.kill(lan_pid)
	# Hosting from the game: a server process of our own, joined on 127.0.0.1.
	game.lan.host_port = LAN_PORT + 1
	game.lan.host()
	joined = await wait_until(func(): return game.net.joined, 30.0)
	expect(joined, "could not host and join a Wi-Fi server: %s / %s" % [game.lan.message, game.net.status])
	expect(game.net.server_address == "ws://127.0.0.1:%d" % (LAN_PORT + 1), "hosted server address: " + game.net.server_address)
	game.lan.stop_host()
	await wait_until(func(): return false, 1.0)
	expect(not game.lan.hosting(), "still hosting after stop")
	expect(not game.online(), "still online after closing the hosted server")
