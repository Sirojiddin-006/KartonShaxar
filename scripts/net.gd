extends Node
## Online play: one dedicated, authoritative server per match over WebSocket (so it runs behind a
## Cloudflare tunnel / nginx as plain HTTPS traffic). The server runs the whole simulation (bots,
## water drops, damage, rounds); humans take over bot slots and give them back when they leave.
##
## Clients own only their own movement and aim: they send their state ~30 times a second and
## their shots/throws/purchases as requests. Everything else (other actors, round state, kills,
## panels, posts, the core, dropped weapons) comes from the server; other actors are drawn
## INTERP_DELAY behind the newest snapshot so they move smoothly.
##
## The node is always called "Net" and is a child of the game, so RPC paths match on both sides.

const Workshop := preload("res://scripts/workshop.gd")
const Throwable := preload("res://scripts/throwable.gd")
const CoreMode := preload("res://scripts/core_mode.gd")
const NetGuard := preload("res://scripts/net_guard.gd")

## Bump when any RPC below changes; the server refuses clients with another number.
const PROTOCOL := 8
const DEFAULT_PORT := 7777
const CONFIG_PATH := "res://data/online.json"
const SNAPSHOT_RATE := 20.0
const WORLD_RATE := 4.0
const BOARD_RATE := 1.0
const SEND_RATE := 30.0
const STATUS_RATE := 5.0
const INTERP_DELAY := 0.12
## A LAN server sends a snapshot every frame and clients send their own state as often, so on a
## Wi-Fi the other players are drawn ~60 ms behind instead of ~170 ms (interp_delay follows the rate).
const LAN_SNAPSHOT_RATE := 60.0
const LAN_SEND_RATE := 60.0
## Pause between rounds and after a finished series (the server moves on by itself).
const ROUND_BREAK := 7.0
const MATCH_BREAK := 12.0
const HELLO_TIMEOUT := 10.0
const MAX_NAME := 16
## Round trip probe (client -> server -> client), shown in the HUD corner.
const PING_RATE := 1.0
## Fields per actor in a snapshot.
const ACTOR_FIELDS := 15
enum Role {OFFLINE, SERVER, CLIENT}
## Snapshot actor flags.
const F_ALIVE := 1
const F_CROUCH := 2
const F_FLOOR := 4
const F_AIM := 8
const F_USE := 16

var game
var role := Role.OFFLINE
var peer: WebSocketMultiplayerPeer
## Site and default server from data/online.json (empty until the tunnel/domain exists).
var site_url := ""
var default_server := ""
## Line shown in the menu while connecting or after a failure.
var status := ""
var status_error := false

# ---- server -------------------------------------------------------------------------------
## peer id -> {actor, name, team, slot, joined, account}
var humans: Dictionary = {}
## peer id -> seconds left to say hello
var greeting: Dictionary = {}
var pending_shots: Array = []
var snapshot_in := 0.0
var world_in := 0.0
var board_in := 0.0
var status_in := 0.0
var break_in := -1.0
var server_clock := 0.0
var status_path := ""
## Account service the server asks about session tokens (`--auth=URL`; tools/auth/karton_auth.py).
var auth_url := "http://127.0.0.1:8091/api"
## Port this server listens on (LAN announcements).
var peer_port := DEFAULT_PORT
## Snapshots per second this server sends (a LAN server, `--lan`, sends LAN_SNAPSHOT_RATE).
var snapshot_rate := SNAPSHOT_RATE
var client_send_rate := SEND_RATE
## peer id -> true while its token is being checked.
var checking: Dictionary = {}
## Server: checks on what clients claim (movement, ammo, rates); see net_guard.gd.
var guard := NetGuard.new(self)
var next_pickup_id := 1
## pickup id -> node, as last told to the clients
var shared_pickups: Dictionary = {}

# ---- client -------------------------------------------------------------------------------
var my_index := -1
## Address of the server joined (the official one gets the account token, others a name).
var server_address := ""
## How far behind the newest snapshot others are drawn; set from the server's rate in s_match.
var interp_delay := INTERP_DELAY
var send_rate := SEND_RATE
var player_name := ""
var joined := false
## [server time, PackedFloat32Array of all actors] newest last
var snapshots: Array = []
var latest_time := 0.0
var latest_received := 0
var render_time := -1.0
var send_in := 0.0
var use_held := false
var break_until := 0.0
## pickup id -> node
var client_pickups: Dictionary = {}
var shot_sound_gate: Dictionary = {}
## Smoothed round trip in milliseconds; -1 until the first answer.
var ping_ms := -1.0
var ping_in := 0.0
## Last time an answer came back (msec), to show a stalled connection.
var pong_at := 0


func _ready() -> void:
	load_config()


func load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if data is Dictionary:
		site_url = str(data.get("site", "")).rstrip("/")
		default_server = str(data.get("server", ""))


func is_server() -> bool:
	return role == Role.SERVER


func is_client() -> bool:
	return role == Role.CLIENT


func actor_index(actor) -> int:
	return game.actors.find(actor) if actor != null else -1


func actor_at(index: int):
	return game.actors[index] if index >= 0 and index < game.actors.size() else null


static func clean_name(text: String) -> String:
	var result := ""
	for character in text.strip_edges():
		if character.unicode_at(0) >= 32 and character not in ["[", "]", "<", ">", "\\"]:
			result += character
	result = result.strip_edges().substr(0, MAX_NAME)
	return result if not result.is_empty() else "O‘yinchi"


# ==== server ================================================================================

func start_server(port: int, bind_address: String, status_file: String) -> Error:
	peer = WebSocketMultiplayerPeer.new()
	var error := peer.create_server(port, bind_address)
	if error != OK:
		push_error("Karton server: port %d band yoki ochilmadi (%s)" % [port, error_string(error)])
		return error
	multiplayer.multiplayer_peer = peer
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	role = Role.SERVER
	peer_port = port
	status_path = status_file
	print("Karton server %s tinglayapti: %s:%d (protokol %d)" % [game.VERSION, bind_address, port, PROTOCOL])
	write_status()
	return OK


func _on_peer_connected(id: int) -> void:
	if role == Role.SERVER:
		if not guard.admit_connection():
			print("Ulanish rad etildi: salomlashmagan ulanishlar juda ko‘p")
			peer.disconnect_peer(id)
			return
		greeting[id] = HELLO_TIMEOUT
		no_delay(id)


## Small packets leave at once instead of waiting to be merged (Nagle), every millisecond counts.
func no_delay(id: int) -> void:
	if OS.has_feature("web"):
		return  # browsers send WebSocket frames at once already, and refuse the call
	var socket := peer.get_peer(id) if peer != null and multiplayer.get_peers().has(id) else null
	if socket != null:
		socket.set_no_delay(true)


func _on_peer_disconnected(id: int) -> void:
	if role != Role.SERVER:
		return
	greeting.erase(id)
	checking.erase(id)
	guard.forget(id)
	if not humans.has(id):
		return
	var info: Dictionary = humans[id]
	humans.erase(id)
	release_actor(info["actor"])
	print("Chiqdi: %s (%d o‘yinchi qoldi)" % [info["name"], humans.size()])
	game.notify("%s o‘yindan chiqdi" % info["name"], 2.0)
	if humans.is_empty():
		# Nobody left: stop the simulation until the next player arrives.
		game.set_running(false)
		break_in = -1.0
	write_status()


@rpc("any_peer", "call_remote", "reliable")
func c_hello(name: String, protocol: int, version: String) -> void:
	if role != Role.SERVER:
		return
	var id := multiplayer.get_remote_sender_id()
	if humans.has(id) or checking.has(id):
		return
	greeting.erase(id)
	if protocol != PROTOCOL:
		reject(id, version_message(version))
		return
	admit(id, clean_name(name), "")


func version_message(version: String) -> String:
	return "Versiya mos emas (server %s, sizda %s). Yangi versiyani saytdan yuklab oling." % [game.VERSION, version]


## A player with an account: the token goes to the account service, the name comes back from it.
@rpc("any_peer", "call_remote", "reliable")
func zc_login(token: String, protocol: int, version: String) -> void:
	if role != Role.SERVER:
		return
	var id := multiplayer.get_remote_sender_id()
	if humans.has(id) or checking.has(id):
		return
	greeting.erase(id)
	if protocol != PROTOCOL:
		reject(id, version_message(version))
		return
	checking[id] = true
	var request := HTTPRequest.new()
	request.timeout = 6.0
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		request.queue_free()
		checking.erase(id)
		if not peer_open(id):
			return
		var data = JSON.parse_string(body.get_string_from_utf8()) if body.size() > 0 else null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and data is Dictionary:
			admit(id, clean_name(str(data.get("name", ""))), str(data.get("name", "")))
		elif result == HTTPRequest.RESULT_SUCCESS and code == 401:
			reject(id, "Sessiya tugagan. Sozlamalar → Onlayn’da qayta kiring.")
		else:
			reject(id, "Hisob serveri javob bermadi. Birozdan keyin qayta urining."))
	if request.request(auth_url + "/session", ["Content-Type: application/json"], HTTPClient.METHOD_POST,
			JSON.stringify({"token": token})) != OK:
		request.queue_free()
		checking.erase(id)
		reject(id, "Hisob serveri javob bermadi. Birozdan keyin qayta urining.")


## Seats peer `id` as `nick` (`account` is the verified account name, empty for a guest).
func admit(id: int, nick: String, account: String) -> void:
	var first: bool = humans.is_empty()
	if first:
		# A fresh series on a new map for the first player.
		game.start_new_map()
		break_in = -1.0
	var actor = pick_actor()
	if actor == null:
		reject(id, "Server to‘la: barcha 10 o‘rin band.")
		return
	# An account keeps its name: a guest who typed the same one gives way.
	if not account.is_empty():
		for other in humans:
			if humans[other]["name"] == nick and humans[other]["account"].is_empty():
				humans[other]["name"] = unique_name(nick + " (mehmon)")
				humans[other]["actor"].display_name = humans[other]["name"]
	nick = unique_name(nick)
	humans[id] = {"actor": actor, "name": nick, "team": actor.team, "slot": actor.slot,
		"joined": Time.get_unix_time_from_system(), "account": account}
	attach_actor(actor, id, nick)
	print("Kirdi: %s%s -> %s, %d-o‘rin (%d o‘yinchi)" % [nick, " [hisob]" if not account.is_empty() else "",
		game.TEAM_NAMES[actor.team], actor.slot + 1, humans.size()])
	if not first:
		game.notify("%s qo‘shildi · %s" % [nick, game.TEAM_NAMES[actor.team]], 2.0)
	send_match(id)
	write_status()


func reject(id: int, reason: String) -> void:
	rpc_id(id, "s_reject", reason)
	get_tree().create_timer(0.5).timeout.connect(func():
		if peer_open(id):
			peer.disconnect_peer(id))


func unique_name(nick: String) -> String:
	var taken: Array = []
	for info in humans.values():
		taken.append(info["name"])
	var result := nick
	var number := 2
	while result in taken:
		result = "%s %d" % [nick, number]
		number += 1
	return result


## The team with fewer humans; a bot slot in it (alive bots first, the middle slot first).
func pick_actor():
	var counts := [0, 0]
	for info in humans.values():
		counts[info["team"]] += 1
	var order := [0, 1] if counts[0] <= counts[1] else [1, 0]
	for team in order:
		var best = null
		var best_score := -1
		for actor in game.actors:
			if actor.team != team or actor.remote_peer != 0:
				continue
			var score: int = (10 if actor.alive else 0) + [1, 3, 4, 2, 0][actor.slot]
			if score > best_score:
				best = actor
				best_score = score
		if best != null:
			return best
	return null


func attach_actor(actor, id: int, nick: String) -> void:
	actor.remote_peer = id
	actor.display_name = nick
	actor.velocity = Vector3.ZERO
	guard.restart_move(id)
	game.team_brains[actor.team].controlled[actor] = true
	if actor.brain != null:
		actor.brain.target = null
	if game.core and game.core.user == actor:
		game.core.cancel_use()


func release_actor(actor) -> void:
	if not is_instance_valid(actor):
		return
	actor.remote_peer = 0
	actor.display_name = actor.NAMES[actor.team][actor.slot]
	actor.velocity = Vector3.ZERO
	actor.route_revision = -1
	if game.team_brains.size() > actor.team:
		game.team_brains[actor.team].controlled.erase(actor)
	if game.core and game.core.user == actor:
		game.core.cancel_use()


## After build_match the actors are new nodes: humans keep their team and slot.
func reattach_humans() -> void:
	for id in humans:
		var info: Dictionary = humans[id]
		var actor = game.actors[info["team"] * 5 + info["slot"]]
		info["actor"] = actor
		attach_actor(actor, id, info["name"])
	shared_pickups.clear()


func human_of(id: int):
	var info: Dictionary = humans.get(id, {})
	var actor = info.get("actor")
	return actor if is_instance_valid(actor) else null


func send_match(id: int) -> void:
	var actor = human_of(id)
	rpc_id(id, "s_match", match_info(actor))
	send_board(id)
	send_loadout(actor)
	rpc_id(id, "s_place", actor.position, actor.rotation.y)
	send_world(id)
	for pickup_id in shared_pickups:
		var pickup = shared_pickups[pickup_id]
		if is_instance_valid(pickup):
			rpc_id(id, "s_pickup", pickup_id, pickup.index, pickup.position, pickup.velocity, pickup.ammo)


func match_info(actor) -> Dictionary:
	return {"seed": game.match_seed, "mode": game.mode, "bot_level": game.bot_level, "round": game.round_number,
		"wins": game.round_wins, "index": actor_index(actor), "running": game.running, "finished": game.finished,
		"match_finished": game.match_finished, "half": game.core.half_round, "remaining": game.round_remaining,
		"version": game.VERSION, "rate": snapshot_rate, "send": client_send_rate,
		"round_length": game.round_length, "target": game.target_score, "lonely": game.lonely_rate}


## Capture comeback (game.respawn_actor): a human's client gets its place and what it carries; the
## snapshot's F_ALIVE brings everyone else's puppet back.
func on_respawn(actor) -> void:
	if actor.remote_peer == 0 or not peer_open(actor.remote_peer):
		return
	rpc_id(actor.remote_peer, "s_place", actor.position, actor.rotation.y)
	send_loadout(actor, "Bazada qaytdingiz · bu raundda boshqa jon yo‘q", actor.weapon_index)


func send_loadout(actor, message := "", equip := -1) -> void:
	if actor == null or actor.remote_peer == 0:
		return
	var loadout: Workshop = actor.loadout
	var mags := {}
	for index in actor.magazines:
		mags[index] = actor.magazines[index]
	rpc_id(actor.remote_peer, "s_loadout", {"tokens": loadout.tokens, "slots": loadout.slots, "utilities": loadout.utilities,
		"purchased": loadout.purchased_utilities, "seal_kit": loadout.seal_kit, "vest": loadout.vest,
		"helmet": loadout.helmet, "equip": equip, "mags": mags,
		"message": message})


func server_step(delta: float) -> void:
	server_clock += delta
	guard.step(delta)
	for id in greeting.keys():
		greeting[id] -= delta
		if greeting[id] <= 0.0:
			greeting.erase(id)
			if peer_open(id):
				peer.disconnect_peer(id)
	status_in -= delta
	if status_in <= 0.0:
		status_in = STATUS_RATE
		write_status()
	if humans.is_empty():
		return
	if game.finished:
		if break_in < 0.0:
			break_in = MATCH_BREAK if game.match_finished else ROUND_BREAK
		break_in -= delta
		if break_in <= 0.0:
			break_in = -1.0
			advance_after_break()
	if game.running and game.mode == game.Mode.CORE:
		for info in humans.values():
			var actor = info["actor"]
			if not is_instance_valid(actor) or not actor.alive:
				continue
			if actor.net_use and game.core.begin_use(actor):
				continue
			if game.core.user == actor:
				game.core.cancel_use()
	snapshot_in -= delta
	if snapshot_in <= 0.0:
		snapshot_in += 1.0 / snapshot_rate
		send_snapshot()
	world_in -= delta
	if world_in <= 0.0:
		world_in = 1.0 / WORLD_RATE
		track_pickups()
		send_world(0)
	board_in -= delta
	if board_in <= 0.0:
		board_in = 1.0 / BOARD_RATE
		send_board(0)


func advance_after_break() -> void:
	if game.match_finished:
		game.start_new_map()
		return
	game.next_round()


## Called by game.build_match on the server (new map or first player).
func on_match_built() -> void:
	reattach_humans()
	for id in humans:
		if peer_open(id):
			send_match(id)


## Called by game.next_round on the server after everyone is back at base.
func on_round_started() -> void:
	shared_pickups.clear()
	for id in humans:
		var actor = human_of(id)
		if actor == null or not peer_open(id):
			continue
		rpc_id(id, "s_round", {"round": game.round_number, "wins": game.round_wins, "remaining": game.round_remaining})
		# A survivor starts with what it kept: hold that gun again.
		send_loadout(actor, "", actor.loadout.equipped)


func on_round_ended() -> void:
	var info := {"winner": game.last_winner, "result": game.round_result, "reason": game.round_reason,
		"wins": game.round_wins, "match_finished": game.match_finished, "mvp": actor_index(game.round_mvp),
		"scores": game.scores, "alive": game.alive_counts,
		"break": MATCH_BREAK if game.match_finished else ROUND_BREAK}
	break_in = info["break"]
	send_board(0)
	for id in humans:
		if peer_open(id):
			rpc_id(id, "s_round_end", info)


## Whether peer `id` can still be written to (a closing socket refuses sends).
func peer_open(id: int) -> bool:
	if peer == null or not multiplayer.get_peers().has(id):
		return false
	var socket := peer.get_peer(id)
	return socket != null and socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func broadcast(method: String, args: Array, skip := 0) -> void:
	for id in humans:
		if id != skip and peer_open(id):
			callv("rpc_id", [id, method] + args)


func send_snapshot() -> void:
	var head := PackedFloat32Array([server_clock, game.round_remaining, game.round_elapsed, game.scores[0], game.scores[1],
		game.capture_owner, game.capture_rate, game.occupants[0], game.occupants[1], game.alive_counts[0],
		game.alive_counts[1], game.sweep_team])
	var data := PackedFloat32Array()
	data.resize(game.actors.size() * ACTOR_FIELDS)
	var at := 0
	for actor in game.actors:
		var flags := (F_ALIVE if actor.alive else 0) | (F_CROUCH if actor.crouching else 0) \
			| (F_FLOOR if actor.grounded() else 0) | (F_AIM if actor.aiming else 0)
		var values := [actor.position.x, actor.position.y, actor.position.z, actor.rotation.y, actor.pitch,
			actor.velocity.x, actor.velocity.y, actor.velocity.z, flags, actor.hp, actor.weapon_index, actor.flash_in,
			actor.reload_in, game.loadout_of(actor).vest, game.loadout_of(actor).helmet]
		for value in values:
			data[at] = value
			at += 1
	var shots := pending_shots
	pending_shots = []
	for id in humans:
		if peer_open(id):
			rpc_id(id, "s_snapshot", head, data, shots)


## game.fire_drop on the server: every real drop is drawn by the clients too.
func queue_shot(actor, origin: Vector3, direction: Vector3, visual_from: Vector3) -> void:
	if humans.is_empty():
		return
	pending_shots.append([actor_index(actor), origin, direction, actor.weapon_index,
		origin if visual_from == Vector3.INF else visual_from])


func send_world(id: int) -> void:
	var arena = game.arena
	var panels := PackedByteArray()
	for panel in arena.panels:
		panels.append(1 if panel["raised"] else 0)
	var bridges := PackedByteArray()
	for bridge in arena.bridges:
		bridges.append(1 if bridge.open else 0)
	var posts := PackedFloat32Array()
	for post in arena.posts:
		posts.append_array([post["owner"], post["team"], post["progress"]])
	var core: Array = []
	if game.mode == game.Mode.CORE:
		var c = game.core
		core = [c.state, actor_index(c.carrier), actor_index(c.key_actor), c.spotted, c.core_position,
			game.arena.layout.sites.find(c.site), c.timer, c.progress, actor_index(c.user), c.lid_used, c.target_site,
			c.half_round]
	if id == 0:
		broadcast("s_world", [panels, bridges, posts, core])
	else:
		rpc_id(id, "s_world", panels, bridges, posts, core)


func send_board(id: int) -> void:
	var names: Array = []
	var peers := PackedInt32Array()
	var stats: Array = []
	for actor in game.actors:
		names.append(actor.display_name)
		peers.append(actor.remote_peer)
		var s: Dictionary = actor.stats
		stats.append(PackedInt32Array([s["kills"], s["deaths"], s["assists"], s["damage"], s["heads"], s["mvp"],
			s["round_kills"], s["round_damage"]]))
	if id == 0:
		broadcast("s_board", [names, peers, stats])
	else:
		rpc_id(id, "s_board", names, peers, stats)


## Pickups are announced when they appear and when they are gone (taken, trimmed or cleared).
func on_pickup_spawned(pickup, from: Vector3, throw_velocity: Vector3) -> void:
	var id := next_pickup_id
	next_pickup_id += 1
	pickup.set_meta("net_id", id)
	shared_pickups[id] = pickup
	broadcast("s_pickup", [id, pickup.index, from, throw_velocity, pickup.ammo])


func track_pickups() -> void:
	for id in shared_pickups.keys():
		var pickup = shared_pickups[id]
		if not is_instance_valid(pickup) or pickup.is_queued_for_deletion() or not game.pickups.has(pickup):
			shared_pickups.erase(id)
			broadcast("s_pickup_gone", [id])


func on_kill(entry: Dictionary) -> void:
	var data := entry.duplicate()
	for key in ["killer", "victim", "assist"]:
		data[key] = actor_index(entry[key])
	broadcast("s_kill", [data])


func send_hit(shooter, kind: int, message: String) -> void:
	if shooter.remote_peer != 0:
		rpc_id(shooter.remote_peer, "s_hit", kind, message)


func send_hurt(victim, from: Vector3) -> void:
	if victim.remote_peer != 0:
		rpc_id(victim.remote_peer, "s_hurt", from)


func send_push(victim, push: Vector3, kick: float) -> void:
	if victim.remote_peer != 0:
		guard.pushed(victim.remote_peer, push)
		rpc_id(victim.remote_peer, "s_push", push, kick)


func send_notice(text: String, duration: float) -> void:
	broadcast("s_notice", [text, duration])


func write_status() -> void:
	if status_path.is_empty():
		return
	var players: Array = []
	for info in humans.values():
		players.append({"name": info["name"], "team": game.TEAM_NAMES[info["team"]]})
	var layout = game.arena.layout if is_instance_valid(game.arena) else null
	var data := {"online": true, "version": game.VERSION, "protocol": PROTOCOL, "players": players,
		"slots": 10, "mode": game.MODE_NAMES[game.mode], "seed": game.match_seed, "round": game.round_number,
		"wins": game.round_wins, "running": game.running, "updated": int(Time.get_unix_time_from_system())}
	if layout != null and "name" in layout:
		data["map"] = layout.name
	var file := FileAccess.open(status_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(status_path + ".tmp", status_path)


# ---- client requests (handled on the server) ----------------------------------------------

func sender_actor():
	return human_of(multiplayer.get_remote_sender_id())


## A seated human's reliable request within its rate (a flood disconnects it); null otherwise.
func requester():
	var actor = sender_actor()
	if actor == null or not guard.allow_call(actor.remote_peer):
		return null
	return actor


@rpc("any_peer", "call_remote", "unreliable_ordered")
func c_state(values: PackedFloat32Array) -> void:
	var actor = sender_actor() if role == Role.SERVER else null
	if actor == null or not guard.allow_state(actor.remote_peer):
		return
	if values.size() < 13 or not actor.alive or not game.running:
		return
	for value in values:
		if is_nan(value) or is_inf(value):
			return
	var flags := int(values[8])
	var where := Vector3(values[0], values[1], values[2])
	if not guard.check_move(actor.remote_peer, actor, where, flags & F_CROUCH != 0):
		return
	actor.position = where
	actor.rotation.y = values[3]
	actor.pitch = clampf(values[4], -1.5, 1.5)
	actor.velocity = Vector3(values[5], values[6], values[7]).limit_length(30.0)
	actor.set_crouching(flags & F_CROUCH != 0)
	actor.net_floor = flags & F_FLOOR != 0
	actor.aiming = flags & F_AIM != 0
	actor.net_use = flags & F_USE != 0
	var weapon := int(values[9])
	if weapon >= 0 and weapon <= Workshop.KNIFE_INDEX and actor.loadout.owns(weapon):
		actor.weapon_index = weapon
		# Ammo is the server's own (net_guard): the client's count is not taken over.
		guard.note_weapon(actor.remote_peer, actor, weapon, maxf(values[12], 0.0))
	actor.reload_in = clampf(values[12], 0.0, 10.0)


@rpc("any_peer", "call_remote", "reliable")
func c_fire(index: int, starts: PackedVector3Array, directions: PackedVector3Array, muzzle: Vector3) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null or not actor.alive or not game.running or starts.size() != directions.size() or starts.is_empty():
		return
	if index < 0 or index >= Workshop.FIRST_UTILITY or not actor.loadout.owns(index):
		return
	var weapon: Dictionary = Workshop.STOCK[index]
	if starts.size() > int(weapon.get("drops", 1)):
		return
	for start in starts:
		if start.distance_to(actor.position + Vector3.UP * 1.3) > 2.5:
			return
	# Rate, reload and a round in the server's magazine (net_guard).
	if not guard.take_shot(actor.remote_peer, actor, index):
		return
	actor.weapon_index = index
	for drop in range(starts.size()):
		game.fire_drop(actor, starts[drop], directions[drop].normalized(), weapon, weapon.get("color", Color.TRANSPARENT), muzzle)


@rpc("any_peer", "call_remote", "reliable")
func c_melee(origin: Vector3, direction: Vector3) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null or not actor.alive or not game.running:
		return
	if origin.distance_to(actor.position + Vector3.UP * 1.3) > 2.0 or not guard.take_melee(actor.remote_peer):
		return
	game.melee_hit(actor, origin, direction.normalized(), Workshop.KNIFE)


@rpc("any_peer", "call_remote", "reliable")
func c_throw(index: int, origin: Vector3, direction: Vector3, speed: float, lift: float) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null or not actor.alive or not game.running or not actor.loadout.utilities.has(index):
		return
	if origin.distance_to(actor.position + Vector3.UP * 1.2) > 2.5:
		return
	speed = clampf(speed, 0.0, Throwable.OVERHAND_SPEED * 1.05)
	lift = clampf(lift, 0.0, maxf(Throwable.OVERHAND_LIFT, Throwable.UNDERHAND_LIFT) * 1.05)
	actor.loadout.utilities.erase(index)
	game.launch_throwable(actor, index, origin, direction.normalized(), speed, lift)
	broadcast("s_throw", [actor_index(actor), index, origin, direction.normalized(), speed, lift], actor.remote_peer)
	send_loadout(actor)


@rpc("any_peer", "call_remote", "reliable")
func c_buy(index: int) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null:
		return
	var message := "Ustaxona faqat raund davomida, bazada ishlaydi."
	if game.running and actor.alive and game.arena.in_base(actor.team, actor.position):
		if index == -1:
			message = game.buy_seal_kit(actor)
		elif index == Workshop.VEST_INDEX or index == Workshop.HELMET_INDEX:
			message = actor.loadout.buy_armor(index == Workshop.VEST_INDEX)
		else:
			message = actor.loadout.select_item(index)
	send_loadout(actor, message)


@rpc("any_peer", "call_remote", "reliable")
func c_drop(index: int, throw_velocity: Vector3) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null or not actor.alive or not game.running:
		return
	if index <= 0 or index == Workshop.KNIFE_INDEX or Workshop.is_utility(index) or not actor.loadout.owns(index):
		send_loadout(actor)
		return
	game.drop_weapon(actor, index, throw_velocity.limit_length(12.0))
	send_loadout(actor)


@rpc("any_peer", "call_remote", "reliable")
func c_use(fold_index: int) -> void:
	var actor = requester() if role == Role.SERVER else null
	if actor == null or not actor.alive or not game.running:
		return
	if game.mode == game.Mode.CORE and game.core.can_use(actor):
		return
	var pickup = game.nearest_pickup(actor)
	if pickup != null:
		var title: String = pickup.title()
		var index: int = pickup.index
		if game.take_pickup(actor, pickup):
			send_loadout(actor, "", index if index >= 0 else -1)
			rpc_id(actor.remote_peer, "s_notice", "%s olindi" % title, 1.2)
		return
	var count: int = game.arena.panels.size() + game.arena.bridges.size()
	if fold_index < 0 or fold_index >= count:
		return
	if game.panel_point(fold_index).distance_to(actor.position) > 4.6:
		return
	var result: String = game.actor_fold(actor, fold_index)
	rpc_id(actor.remote_peer, "s_notice", result, 1.15)


# ==== client ================================================================================

func join(address: String, nick: String) -> void:
	leave(false)
	address = address.strip_edges()
	if address.is_empty():
		set_status("Server manzili kiritilmagan (Sozlamalar → Onlayn).", true)
		return
	if not address.contains("://"):
		address = "ws://" + address
	# "192.168.1.5" typed without a port means the game's own port.
	var host_part := address.get_slice("://", 1).get_slice("/", 0)
	if address.begins_with("ws://") and not host_part.contains(":"):
		address = address.replace("://" + host_part, "://%s:%d" % [host_part, DEFAULT_PORT])
	server_address = address
	peer = WebSocketMultiplayerPeer.new()
	# The default 3 s is short for a phone still compiling shaders in its first frames.
	peer.handshake_timeout = 12.0
	var error := peer.create_client(address)
	if error != OK:
		set_status("Manzil noto‘g‘ri: %s" % address, true)
		peer = null
		return
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_failed)
		multiplayer.server_disconnected.connect(_on_lost)
	role = Role.CLIENT
	joined = false
	player_name = clean_name(nick)
	set_status("Serverga ulanmoqda…", false)


func set_status(text: String, error: bool) -> void:
	status = text
	status_error = error


func _on_connected() -> void:
	set_status("Ulandi · o‘rin kutilmoqda…", false)
	no_delay(1)
	var account = game.account
	if account != null and account.logged_in() and server_address == default_server:
		rpc_id(1, "zc_login", account.token, PROTOCOL, game.VERSION)
	else:
		# Other servers (LAN, self-hosted) cannot check a token: the account name goes as a plain name.
		rpc_id(1, "c_hello", account.account_name if account != null and account.logged_in() else player_name,
			PROTOCOL, game.VERSION)


func _on_failed() -> void:
	leave(false)
	set_status("Serverga ulanib bo‘lmadi. Manzil va internetni tekshiring.", true)


func _on_lost() -> void:
	var was_joined := joined
	leave(was_joined)
	set_status("Server bilan aloqa uzildi.", true)


## Back to offline play. `rebuild` returns to the title screen on a local copy of the map.
func leave(rebuild := true) -> void:
	outbox.clear()
	if role == Role.CLIENT and peer != null:
		peer.close()
	if role == Role.CLIENT:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null
	role = Role.OFFLINE if role == Role.CLIENT else role
	joined = false
	my_index = -1
	ping_ms = -1.0
	snapshots.clear()
	render_time = -1.0
	client_pickups.clear()
	set_status("", false)
	if rebuild:
		game.leave_online()


@rpc("authority", "call_remote", "reliable")
func s_reject(reason: String) -> void:
	leave(joined)
	set_status(reason, true)


@rpc("authority", "call_remote", "reliable")
func s_match(info: Dictionary) -> void:
	if role != Role.CLIENT:
		return
	joined = true
	my_index = int(info["index"])
	var rate := float(info.get("rate", SNAPSHOT_RATE))
	interp_delay = clampf(3.5 / maxf(rate, 1.0), 0.05, INTERP_DELAY)
	send_rate = clampf(float(info.get("send", SEND_RATE)), 10.0, LAN_SEND_RATE)
	snapshots.clear()
	render_time = -1.0
	client_pickups.clear()
	set_status("", false)
	game.net_enter_match(info)


@rpc("authority", "call_remote", "reliable")
func s_place(where: Vector3, yaw: float) -> void:
	if role != Role.CLIENT or not is_instance_valid(game.player):
		return
	placed_count += 1
	game.player.position = where
	game.player.rotation.y = yaw
	game.player.velocity = Vector3.ZERO


@rpc("authority", "call_remote", "reliable")
func s_round(info: Dictionary) -> void:
	if role != Role.CLIENT:
		return
	snapshots.clear()
	render_time = -1.0
	for pickup in client_pickups.values():
		if is_instance_valid(pickup):
			pickup.queue_free()
	client_pickups.clear()
	game.net_round_start(info)


@rpc("authority", "call_remote", "reliable")
func s_round_end(info: Dictionary) -> void:
	if role != Role.CLIENT:
		return
	break_until = Time.get_ticks_msec() / 1000.0 + float(info["break"])
	game.net_round_end(info)


@rpc("authority", "call_remote", "unreliable_ordered")
func s_snapshot(head: PackedFloat32Array, data: PackedFloat32Array, shots: Array) -> void:
	if role != Role.CLIENT or not joined or data.size() != game.actors.size() * ACTOR_FIELDS:
		return
	var time := head[0]
	if time <= latest_time - 5.0:
		# Server restarted its clock: start over.
		snapshots.clear()
		render_time = -1.0
	latest_time = time
	latest_received = Time.get_ticks_msec()
	snapshots.append([time, data])
	while snapshots.size() > 12:
		snapshots.pop_front()
	if render_time < 0.0 or absf(render_time - (time - interp_delay)) > 0.6:
		render_time = time - interp_delay
	game.round_remaining = head[1]
	game.round_elapsed = head[2]
	game.scores = [head[3], head[4]]
	game.capture_owner = int(head[5])
	game.capture_rate = head[6]
	game.occupants = [int(head[7]), int(head[8])]
	game.alive_counts = [int(head[9]), int(head[10])]
	game.sweep_team = int(head[11])
	apply_own_state(data)
	for shot in shots:
		draw_shot(shot)


## The server's word on the local player: health, life, flash. Position stays the client's own.
func apply_own_state(data: PackedFloat32Array) -> void:
	var player = game.player
	if my_index < 0 or not is_instance_valid(player):
		return
	var at := my_index * ACTOR_FIELDS
	var alive := int(data[at + 8]) & F_ALIVE != 0
	var hp := int(data[at + 9])
	if hp < player.hp:
		player.hit_flash = 0.22
	player.hp = hp
	game.workshop.vest = int(data[at + 13])
	game.workshop.helmet = int(data[at + 14])
	player.flash_in = maxf(player.flash_in, data[at + 11]) if data[at + 11] > player.flash_in + 0.3 else player.flash_in
	if player.alive and not alive:
		player.net_knock_out()
		# The comeback timer the server keeps, mirrored for the HUD (counts down in client_physics).
		game.schedule_respawn(player)
	elif not player.alive and alive and game.running:
		# Back from the dead (capture comeback): view, hands and collisions as at a round start;
		# s_place and s_loadout from the server follow with the exact place and the gun.
		var health: int = player.hp
		player.reset_at_base()
		player.hp = health
		game.spectate_index = -1
		game.respawn_queue.erase(player)
		game.respawned[player] = true


func draw_shot(shot: Array) -> void:
	var actor = actor_at(int(shot[0]))
	if actor == null or actor == game.player:
		return
	var index := int(shot[3])
	var item: Dictionary = Workshop.item_at(index) if index >= 0 and index <= Workshop.KNIFE_INDEX else Workshop.STOCK[0]
	var color: Color = item.get("color", game.arena.TEAM[actor.team])
	game.water.spawn(actor, shot[1], shot[2], item, color, false, false, shot[4])
	var now := Time.get_ticks_msec()
	if now - int(shot_sound_gate.get(actor, 0)) > 60:
		shot_sound_gate[actor] = now
		if item.has("sound"):
			game.play_sound(item["sound"], actor.position)
		if actor.body:
			actor.body.fire()
		if is_instance_valid(actor.bot_gun):
			game.muzzle_burst(actor.bot_gun.pulse_origin.global_position, shot[2], item, index)


@rpc("authority", "call_remote", "reliable")
func s_world(panels: PackedByteArray, bridges: PackedByteArray, posts: PackedFloat32Array, core: Array) -> void:
	if role != Role.CLIENT or not joined:
		return
	var arena = game.arena
	for index in range(mini(panels.size(), arena.panels.size())):
		if bool(panels[index]) != bool(arena.panels[index]["raised"]):
			arena.toggle_panel(index, [], -1)
			game.play_sound("fold", arena.panels[index]["point"])
	for index in range(mini(bridges.size(), arena.bridges.size())):
		var bridge = arena.bridges[index]
		if bool(bridges[index]) != bool(bridge.open) and not bridge.moving:
			bridge.toggle([])
			game.play_sound("fold", bridge.position)
	for index in range(mini(posts.size() / 3, arena.posts.size())):
		var state: Dictionary = arena.posts[index]
		var owner := int(posts[index * 3])
		if owner != state["owner"]:
			arena.set_post_owner(index, owner)
			game.play_sound("fold", arena.layout.posts[index]["point"])
		state["team"] = int(posts[index * 3 + 1])
		state["progress"] = posts[index * 3 + 2]
	if core.size() >= 12 and game.mode == game.Mode.CORE:
		apply_core(core)


func apply_core(data: Array) -> void:
	var core = game.core
	var state := int(data[0])
	if state != core.state:
		if state == CoreMode.State.PLANTED:
			game.play_sound("plant", data[4])
		elif state == CoreMode.State.BURST:
			game.play_sound("grenade", data[4])
	core.state = state
	core.carrier = actor_at(int(data[1]))
	core.key_actor = actor_at(int(data[2]))
	core.spotted = bool(data[3])
	core.core_position = data[4]
	var site_index := int(data[5])
	var sites: Array = game.arena.layout.sites
	core.site = sites[site_index] if site_index >= 0 and site_index < sites.size() else {}
	core.timer = data[6]
	core.progress = data[7]
	core.user = actor_at(int(data[8]))
	if bool(data[9]) and not core.lid_used:
		core.lid_used = true
		if is_instance_valid(core.visual) and core.lid == null:
			core.add_lid()
	core.target_site = int(data[10])
	core.half_round = int(data[11])


@rpc("authority", "call_remote", "reliable")
func s_board(names: Array, peers: PackedInt32Array, stats: Array) -> void:
	if role != Role.CLIENT or not joined or names.size() != game.actors.size():
		return
	var keys := ["kills", "deaths", "assists", "damage", "heads", "mvp", "round_kills", "round_damage"]
	for index in range(game.actors.size()):
		var actor = game.actors[index]
		actor.display_name = "Siz" if actor == game.player else str(names[index])
		actor.remote_peer = peers[index] if actor != game.player else 0
		var row: PackedInt32Array = stats[index]
		for key in range(keys.size()):
			actor.stats[keys[key]] = row[key]


@rpc("authority", "call_remote", "reliable")
func s_loadout(info: Dictionary) -> void:
	if role != Role.CLIENT or not joined:
		return
	game.net_apply_loadout(info)


@rpc("authority", "call_remote", "reliable")
func s_pickup(id: int, index: int, from: Vector3, throw_velocity: Vector3, ammo: Dictionary) -> void:
	if role != Role.CLIENT or not joined:
		return
	var pickup = game.spawn_pickup(index, ammo, from, throw_velocity)
	pickup.set_meta("net_id", id)
	client_pickups[id] = pickup


@rpc("authority", "call_remote", "reliable")
func s_pickup_gone(id: int) -> void:
	var pickup = client_pickups.get(id)
	client_pickups.erase(id)
	if is_instance_valid(pickup):
		game.pickups.erase(pickup)
		pickup.queue_free()


@rpc("authority", "call_remote", "reliable")
func s_kill(data: Dictionary) -> void:
	if role != Role.CLIENT or not joined:
		return
	data["killer"] = actor_at(int(data["killer"]))
	data["victim"] = actor_at(int(data["victim"]))
	data["assist"] = actor_at(int(data["assist"]))
	data["life"] = game.KILL_FEED_TIME
	game.kill_feed.append(data)
	while game.kill_feed.size() > game.KILL_FEED_SIZE:
		game.kill_feed.pop_front()
	var victim = data["victim"]
	if victim != null and victim != game.player and victim.alive:
		victim.net_knock_out()


@rpc("authority", "call_remote", "reliable")
func s_hit(kind: int, message: String) -> void:
	if role != Role.CLIENT:
		return
	game.hit_kind = kind
	game.hit_marker = 0.36 if kind == game.HitKind.KILL else 0.24
	game.hit_message = message
	game.play_sound("armor" if kind == game.HitKind.ARMOR else "hit")


@rpc("authority", "call_remote", "reliable")
func s_hurt(from: Vector3) -> void:
	if role == Role.CLIENT and is_instance_valid(game.player):
		game.on_player_damaged(from)
		game.player.last_hit_from = from


@rpc("authority", "call_remote", "reliable")
func s_push(push: Vector3, kick: float) -> void:
	var player = game.player
	if role != Role.CLIENT or not is_instance_valid(player) or not player.alive:
		return
	player.velocity.x += push.x
	player.velocity.z += push.z
	player.recoil.x = minf(player.recoil.x + kick, 0.235)


@rpc("authority", "call_remote", "reliable")
func s_notice(text: String, duration: float) -> void:
	if role == Role.CLIENT:
		game.notify(text, duration)


@rpc("authority", "call_remote", "reliable")
func s_throw(actor_slot: int, index: int, origin: Vector3, direction: Vector3, speed: float, lift: float) -> void:
	var actor = actor_at(actor_slot)
	if role == Role.CLIENT and joined and actor != null:
		game.launch_throwable(actor, index, origin, direction, speed, lift)


# ---- client sending ---------------------------------------------------------------------

## Test and debug lag (`-- --net-lag=150`, tests/net_smoke.gd): requests to the server leave this
## many ms late; the state stream also gets up to `lag_jitter_ms` of random jitter. Everything stays
## in order, as on the real connection (WebSocket runs over TCP): a late packet holds back the ones
## behind it, so jitter arrives as bursts. 0 sends at once.
## s_place received (comebacks and movement corrections; tests count them).
var placed_count := 0
var lag_ms := 0.0
var lag_jitter_ms := 0.0
var outbox: Array = []


func to_server(method: String, args: Array, jitter := false) -> void:
	if lag_ms <= 0.0:
		callv("rpc_id", [1, method] + args)
		return
	var due := Time.get_ticks_msec() + lag_ms + (randf_range(-lag_jitter_ms, lag_jitter_ms) if jitter else 0.0)
	if not outbox.is_empty():
		due = maxf(due, outbox.back()[0])
	outbox.append([due, method, args])


func flush_outbox() -> void:
	var now := Time.get_ticks_msec()
	while not outbox.is_empty() and outbox[0][0] <= now:
		var entry: Array = outbox.pop_front()
		if joined:
			callv("rpc_id", [1, entry[1]] + entry[2])


func send_fire(index: int, starts: PackedVector3Array, directions: PackedVector3Array, muzzle: Vector3) -> void:
	if joined:
		to_server("c_fire", [index, starts, directions, muzzle])


func send_melee(origin: Vector3, direction: Vector3) -> void:
	if joined:
		to_server("c_melee", [origin, direction])


func send_throw(index: int, origin: Vector3, direction: Vector3, speed: float, lift: float) -> void:
	if joined:
		to_server("c_throw", [index, origin, direction, speed, lift])


func send_buy(index: int) -> void:
	if joined:
		to_server("c_buy", [index])


func send_drop(index: int, throw_velocity: Vector3) -> void:
	if joined:
		to_server("c_drop", [index, throw_velocity])


func send_use(fold_index: int) -> void:
	if joined:
		to_server("c_use", [fold_index])


func send_own_state() -> void:
	var player = game.player
	if not joined or not is_instance_valid(player) or not player.alive or not game.running:
		return
	var flags := (F_CROUCH if player.crouching else 0) | (F_FLOOR if player.is_on_floor() else 0) \
		| (F_AIM if player.aiming else 0) | (F_USE if use_held else 0)
	var ammo: Dictionary = player.ammo
	to_server("c_state", [PackedFloat32Array([player.position.x, player.position.y, player.position.z, player.rotation.y,
		player.pitch, player.velocity.x, player.velocity.y, player.velocity.z, flags, player.weapon_index,
		ammo.get("loaded", 0), ammo.get("reserve", 0), player.reload_in])], true)


# ---- client interpolation -----------------------------------------------------------------

func client_step(delta: float) -> void:
	ping_in -= delta
	if ping_in <= 0.0 and peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		ping_in = PING_RATE
		rpc_id(1, "zc_ping", Time.get_ticks_msec())
	flush_outbox()
	if not joined:
		return
	send_in -= delta
	if send_in <= 0.0:
		send_in += 1.0 / send_rate
		send_own_state()
	if snapshots.size() < 1 or render_time < 0.0:
		return
	render_time += delta
	# Drift back towards the newest snapshot minus the delay (clock skew, hiccups).
	var newest := latest_time + (Time.get_ticks_msec() - latest_received) / 1000.0
	render_time = lerpf(render_time, newest - interp_delay, minf(delta * 2.0, 1.0))
	var older: Array = snapshots[0]
	var newer: Array = snapshots[snapshots.size() - 1]
	for index in range(snapshots.size() - 1):
		if snapshots[index][0] <= render_time and snapshots[index + 1][0] >= render_time:
			older = snapshots[index]
			newer = snapshots[index + 1]
			break
	if render_time > newer[0]:
		older = newer
	var span: float = newer[0] - older[0]
	var weight := clampf((render_time - older[0]) / span, 0.0, 1.0) if span > 0.0001 else 1.0
	var a: PackedFloat32Array = older[1]
	var b: PackedFloat32Array = newer[1]
	for index in range(game.actors.size()):
		var actor = game.actors[index]
		if actor == game.player:
			continue
		var at := index * ACTOR_FIELDS
		var flags := int(b[at + 8])
		var from := Vector3(a[at], a[at + 1], a[at + 2])
		var to := Vector3(b[at], b[at + 1], b[at + 2])
		var place := from.lerp(to, weight) if from.distance_squared_to(to) < 25.0 else to
		var worn: Workshop = game.loadout_of(actor)
		if worn != null:
			worn.vest = int(b[at + 13])
			worn.helmet = int(b[at + 14])
		actor.net_puppet(place, lerp_angle(a[at + 3], b[at + 3], weight), Vector3(b[at + 5], b[at + 6], b[at + 7]),
			flags & F_ALIVE != 0, flags & F_CROUCH != 0, int(b[at + 9]), int(b[at + 10]), b[at + 12], delta)


# ---- ping ---------------------------------------------------------------------------------
# Named z* (like zc_login) so they sort after every other RPC (Godot numbers RPCs by sorted name):
# an older client still gets c_hello/s_reject through and reads the "Versiya mos emas" message.

@rpc("any_peer", "call_remote", "unreliable")
func zc_ping(stamp: int) -> void:
	if role != Role.SERVER:
		return
	var id := multiplayer.get_remote_sender_id()
	if peer_open(id) and guard.allow_call(id):
		rpc_id(id, "zs_pong", stamp)


@rpc("authority", "call_remote", "unreliable")
func zs_pong(stamp: int) -> void:
	if role != Role.CLIENT:
		return
	var trip := float(Time.get_ticks_msec() - stamp)
	if trip < 0.0 or trip > 30000.0:
		return
	ping_ms = trip if ping_ms < 0.0 else lerpf(ping_ms, trip, 0.35)
	pong_at = Time.get_ticks_msec()


## Ping for the HUD: -1 before the first answer; grows when answers stop coming.
func shown_ping() -> int:
	if role != Role.CLIENT or ping_ms < 0.0:
		return -1
	var silent := Time.get_ticks_msec() - pong_at - int(PING_RATE * 1000.0)
	return roundi(maxf(ping_ms, float(silent)))


func seconds_to_next_round() -> int:
	return maxi(ceili(break_until - Time.get_ticks_msec() / 1000.0), 0)


func _physics_process(delta: float) -> void:
	if role == Role.SERVER:
		server_step(delta)
	elif role == Role.CLIENT:
		client_step(delta)


