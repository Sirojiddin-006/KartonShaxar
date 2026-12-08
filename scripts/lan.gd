extends Node
## Local network play (Wi-Fi / LAN), low latency without the internet.
##
## Hosting: the game starts a second, headless copy of itself as a dedicated server
## (`--server --lan`, all interfaces) and joins it on 127.0.0.1; it keeps a heartbeat file fresh,
## and the server quits when the heartbeat stops (game closed or crashed).
## Finding: a LAN server broadcasts a small JSON packet on UDP DISCOVERY_PORT every second;
## desktop games listen and list them on the online page ("Wi-Fi · name · 3/10").
## Browsers cannot hear UDP or reach ws:// from the HTTPS site, so the server also serves the
## browser build itself (lan_web.gd, http://<host>:HTTP_PORT); the hosting game downloads that
## build once per version from the site (prepare_web).

const LanWeb := preload("res://scripts/lan_web.gd")
const Net := preload("res://scripts/net.gd")

const DISCOVERY_PORT := 7779
const HTTP_PORT := 7780
const ANNOUNCE_RATE := 1.0
const FORGET_AFTER := 3.5
const HEARTBEAT_RATE := 2.0
const HEARTBEAT_STALE := 12.0
const HEARTBEAT_PATH := "user://lan_host_alive"
const START_TIMEOUT := 25.0
## The site's /play build files, fetched into user://web/<version>/ for phones on the LAN.
const WEB_FILES := ["index.html", "index.js.gz", "index.wasm.gz", "index.pck.gz", "index.audio.worklet.js",
	"index.audio.position.worklet.js", "manifest.webmanifest", "icon-192.png", "icon-512.png",
	"icon-maskable-512.png", "index.icon.png", "index.apple-touch-icon.png", "index.png"]
const SITE_FILES := ["fonts/PatrickHand-Regular.ttf", "img/paper/board.jpg"]

var game

# ---- client: finding servers
var listener: PacketPeerUDP
## "ip:port" -> {name, address, http, players, slots, version, protocol, mode, seen}
var found: Dictionary = {}

# ---- hosting game
var server_pid := -1
var host_port := 7777
## Seconds left to wait for our server to accept connections (-1: not waiting).
var start_wait := -1.0
var probe: StreamPeerTCP
var probe_in := 0.0
var heartbeat_in := 0.0
var message := ""
var message_error := false
## Browser build download: "" (not started), "busy", "ready" or "error".
var web_state := ""
var web_progress := 0.0
var web_queue: Array = []
var web_request: HTTPRequest
var web_done_bytes := 0

# ---- LAN server process
var announcer: PacketPeerUDP
var announce_in := 0.0
var host_name := ""
var heartbeat_file := ""
var heartbeat_check := 0.0
var web: LanWeb
var web_port := HTTP_PORT


func _ready() -> void:
	if game.hosting() or OS.has_feature("web"):
		return
	listener = PacketPeerUDP.new()
	# Another game on this computer may hold the port already: then this one just does not list.
	if listener.bind(DISCOVERY_PORT, "*") != OK:
		listener = null


func _process(delta: float) -> void:
	if announcer != null:
		server_step(delta)
		return
	listen()
	web_step()
	if server_pid >= 0:
		host_step(delta)


func _exit_tree() -> void:
	stop_host()


# ==== finding servers =======================================================================

func listen() -> void:
	if listener == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	while listener.get_available_packet_count() > 0:
		var packet := listener.get_packet()
		var ip := listener.get_packet_ip()
		var data = JSON.parse_string(packet.get_string_from_utf8())
		if not data is Dictionary or int(data.get("karton", 0)) != 1 or ip.is_empty():
			continue
		var port := int(data.get("port", 7777))
		found["%s:%d" % [ip, port]] = {"name": Net.clean_name(str(data.get("name", ip))), "address": "ws://%s:%d" % [ip, port],
			"ip": ip, "http": int(data.get("http", 0)), "players": int(data.get("players", 0)),
			"slots": int(data.get("slots", 10)), "version": str(data.get("v", "")), "protocol": int(data.get("p", 0)),
			"mode": str(data.get("mode", "")), "seen": now}
	for key in found.keys():
		if now - float(found[key]["seen"]) > FORGET_AFTER:
			found.erase(key)


## Servers heard lately, nearest first (this computer's own server first).
func servers() -> Array:
	var list: Array = found.values()
	list.sort_custom(func(a, b): return str(a["name"]) < str(b["name"]))
	return list


## This computer's private IPv4 addresses, home Wi-Fi ranges first.
static func local_addresses() -> Array:
	var result: Array = []
	for address in IP.get_local_addresses():
		if address.contains(":") or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		if address.begins_with("192.168.") or address.begins_with("10.") or private_172(address):
			result.append(address)
	result.sort_custom(func(a, b): return rank(a) < rank(b))
	return result


static func private_172(address: String) -> bool:
	if not address.begins_with("172."):
		return false
	var second := int(address.get_slice(".", 1))
	return second >= 16 and second <= 31


static func rank(address: String) -> int:
	if address.begins_with("192.168."):
		return 0
	if address.begins_with("10."):
		return 1
	return 2


# ==== hosting (the player's game) ===========================================================

func hosting() -> bool:
	return server_pid >= 0


## Starts a LAN server on this computer and joins it.
func host() -> void:
	if hosting() or OS.has_feature("web"):
		return
	touch_heartbeat()
	var args: Array = []
	if not OS.has_feature("template"):
		args += ["--path", ProjectSettings.globalize_path("res://")]
	var name: String = game.account.account_name if game.account != null and game.account.logged_in() \
		else str(game.preferences.online["name"])
	args += ["--headless", "--audio-driver", "Dummy", "--", "--server", "--lan", "--port=%d" % host_port, "--bind=*",
		"--mode=%s" % ("core" if game.mode == game.Mode.CORE else "capture"), "--bots=%d" % game.bot_level,
		"--host-name=%s" % Net.clean_name(name), "--heartbeat=%s" % ProjectSettings.globalize_path(HEARTBEAT_PATH),
		"--web-dir=%s" % ProjectSettings.globalize_path(web_dir())]
	server_pid = OS.create_process(OS.get_executable_path(), args)
	if server_pid < 0:
		set_message("Lokal serverni ishga tushirib bo‘lmadi.", true)
		return
	start_wait = START_TIMEOUT
	probe_in = 0.6
	set_message("Lokal server ishga tushmoqda…", false)
	game.net.set_status("Lokal server ishga tushmoqda…", false)
	prepare_web()


func stop_host() -> void:
	if server_pid < 0:
		return
	if game.net.is_client() and game.net.peer != null and game.net.server_address.begins_with("ws://127.0.0.1"):
		game.net.leave()
	OS.kill(server_pid)
	server_pid = -1
	start_wait = -1.0
	if FileAccess.file_exists(HEARTBEAT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HEARTBEAT_PATH))
	set_message("Lokal server yopildi.", false)


func join_own() -> void:
	game.net.join("ws://127.0.0.1:%d" % host_port, str(game.preferences.online["name"]))


func host_step(delta: float) -> void:
	heartbeat_in -= delta
	if heartbeat_in <= 0.0:
		heartbeat_in = HEARTBEAT_RATE
		touch_heartbeat()
		if not OS.is_process_running(server_pid):
			server_pid = -1
			start_wait = -1.0
			set_message("Lokal server to‘xtadi (%d-port band bo‘lishi mumkin)." % host_port, true)
			game.net.set_status(message, true)
			return
	if start_wait < 0.0:
		return
	start_wait -= delta
	if start_wait <= 0.0:
		start_wait = -1.0
		set_message("Lokal server javob bermadi.", true)
		game.net.set_status(message, true)
		return
	# Wait until the server accepts connections, then join it.
	if probe != null:
		probe.poll()
		var state := probe.get_status()
		if state == StreamPeerTCP.STATUS_CONNECTED:
			probe.disconnect_from_host()
			probe = null
			start_wait = -1.0
			set_message("Lokal server ochiq.", false)
			join_own()
			return
		if state == StreamPeerTCP.STATUS_CONNECTING:
			return
		probe = null
	probe_in -= delta
	if probe_in <= 0.0:
		probe_in = 0.4
		probe = StreamPeerTCP.new()
		probe.connect_to_host("127.0.0.1", host_port)


func touch_heartbeat() -> void:
	var file := FileAccess.open(HEARTBEAT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(str(Time.get_unix_time_from_system()))


func set_message(text: String, error: bool) -> void:
	message = text
	message_error = error


## Lines for the online page and the pause menu: how others reach this server.
func address_lines() -> Array:
	var addresses := local_addresses()
	if addresses.is_empty():
		return ["Wi-Fi tarmog‘i topilmadi: kompyuter routerga ulanganmi?"]
	var lines := ["Kompyuter: Wi-Fi ro‘yxati yoki %s" % addresses[0]]
	match web_state:
		"ready":
			lines.append("Telefon: http://%s:%d" % [addresses[0], HTTP_PORT])
		"busy":
			lines.append("Telefon uchun fayllar: %d%%" % roundi(web_progress * 100.0))
		"error":
			lines.append("Telefon fayllari yuklanmadi (internet kerak)")
	return lines


# ==== browser build for the LAN =============================================================

func web_dir() -> String:
	return "user://web/%s" % game.VERSION


## Downloads this version's browser build from the site once (about 15 MB).
func prepare_web() -> void:
	if web_state == "busy":
		return
	if FileAccess.file_exists(web_dir().path_join("ready")):
		web_state = "ready"
		return
	var site: String = game.net.site_url
	if site.is_empty():
		web_state = "error"
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(web_dir().path_join("fonts")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(web_dir().path_join("img/paper")))
	web_queue.clear()
	for file in WEB_FILES:
		web_queue.append([site + "/play/v/%s/%s" % [game.VERSION, file], file])
	for file in SITE_FILES:
		web_queue.append([site + "/" + file, file])
	web_state = "busy"
	web_progress = 0.0
	web_done_bytes = 0
	if web_request == null:
		web_request = HTTPRequest.new()
		web_request.timeout = 120.0
		web_request.use_threads = true
		add_child(web_request)
		web_request.request_completed.connect(_on_web_file)
	download_next()


func download_next() -> void:
	if web_queue.is_empty():
		var marker := FileAccess.open(web_dir().path_join("ready"), FileAccess.WRITE)
		if marker != null:
			marker.store_string(game.VERSION)
		web_state = "ready"
		web_progress = 1.0
		return
	web_request.download_file = web_dir().path_join(web_queue[0][1])
	if web_request.request(web_queue[0][0]) != OK:
		web_state = "error"


func _on_web_file(result: int, code: int, _headers, _body) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		web_state = "error"
		push_warning("Lokal brauzer fayli yuklanmadi: %s (%d/%d)" % [web_queue[0][0], result, code])
		return
	web_done_bytes += web_request.get_downloaded_bytes()
	web_queue.pop_front()
	download_next()


func web_step() -> void:
	if web_state == "busy" and web_request != null:
		# ~15 MB in all, the wasm is two thirds of it.
		web_progress = clampf((web_done_bytes + web_request.get_downloaded_bytes()) / 15500000.0, 0.0, 0.99)


# ==== LAN server process ====================================================================

## `--lan` on a dedicated server: announce on the network, serve the browser build, and quit when
## the hosting game's heartbeat stops.
func start_server_side(args: Dictionary) -> void:
	if listener != null:
		listener.close()
		listener = null
	host_name = Net.clean_name(str(args.get("host-name", "Lokal server")))
	heartbeat_file = str(args.get("heartbeat", ""))
	announcer = PacketPeerUDP.new()
	announcer.set_broadcast_enabled(true)
	if args.has("web-dir"):
		web = LanWeb.new()
		add_child(web)
		web_port = int(args.get("http-port", HTTP_PORT))
		if web.start(web_port, str(args["web-dir"]), int(args.get("port", 7777))) != OK:
			web.queue_free()
			web = null


func server_step(delta: float) -> void:
	announce_in -= delta
	if announce_in <= 0.0:
		announce_in = ANNOUNCE_RATE
		announce()
	if heartbeat_file.is_empty():
		return
	heartbeat_check -= delta
	if heartbeat_check <= 0.0:
		heartbeat_check = HEARTBEAT_RATE
		var age := Time.get_unix_time_from_system() - FileAccess.get_modified_time(heartbeat_file)
		if not FileAccess.file_exists(heartbeat_file) or age > HEARTBEAT_STALE:
			print("Lokal server: o‘yin yopildi, server ham to‘xtaydi.")
			get_tree().quit()


func announce() -> void:
	var data := JSON.stringify({"karton": 1, "name": host_name, "v": game.VERSION, "p": Net.PROTOCOL,
		"port": int(game.net.peer_port), "http": web_port if web != null else 0, "players": game.net.humans.size(),
		"slots": game.actors.size(), "mode": game.MODE_NAMES[game.mode]}).to_utf8_buffer()
	var targets := ["255.255.255.255"]
	for address in local_addresses():
		# Directed broadcast for a /24 home network: some systems send 255.255.255.255 on one card only.
		targets.append(address.substr(0, address.rfind(".")) + ".255")
	for target in targets:
		announcer.set_dest_address(target, DISCOVERY_PORT)
		announcer.put_packet(data)
