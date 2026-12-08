extends Node
## The browser build over plain HTTP on the local network (a LAN server started with `--web-dir`).
## A phone on the same Wi-Fi opens http://<host>:7780 and plays against this server: the page
## comes from here, so its ws:// connection is not blocked as mixed content (the HTTPS site
## could not reach a LAN address). Files are the release's /play build, downloaded by the hosting
## game into `web_dir` (Lan.prepare_web); `ready` marks a complete copy.

const CHUNK := 65536
const MAX_CLIENTS := 48
const IDLE_TIMEOUT := 30.0
const MAX_REQUEST := 8192
## Served path -> [file in web_dir, content type]. Nothing outside this list is ever read.
const FILES := {
	"/play/": ["index.html", "text/html; charset=utf-8"],
	"/play/index.html": ["index.html", "text/html; charset=utf-8"],
	"/play/index.js": ["index.js.gz", "application/javascript"],
	"/play/index.wasm": ["index.wasm.gz", "application/wasm"],
	"/play/index.pck": ["index.pck.gz", "application/octet-stream"],
	"/play/index.audio.worklet.js": ["index.audio.worklet.js", "application/javascript"],
	"/play/index.audio.position.worklet.js": ["index.audio.position.worklet.js", "application/javascript"],
	"/play/manifest.webmanifest": ["manifest.webmanifest", "application/manifest+json"],
	"/play/icon-192.png": ["icon-192.png", "image/png"],
	"/play/icon-512.png": ["icon-512.png", "image/png"],
	"/play/icon-maskable-512.png": ["icon-maskable-512.png", "image/png"],
	"/play/index.icon.png": ["index.icon.png", "image/png"],
	"/play/index.apple-touch-icon.png": ["index.apple-touch-icon.png", "image/png"],
	"/play/index.png": ["index.png", "image/png"],
	"/fonts/PatrickHand-Regular.ttf": ["fonts/PatrickHand-Regular.ttf", "font/ttf"],
	"/img/paper/board.jpg": ["img/paper/board.jpg", "image/jpeg"],
}

var web_dir := ""
## The game server's WebSocket port, handed to the page as ?lan=PORT.
var ws_port := 7777
var server := TCPServer.new()
var clients: Array = []


func start(port: int, directory: String, game_port: int) -> Error:
	web_dir = directory.rstrip("/")
	ws_port = game_port
	var error := server.listen(port, "*")
	if error == OK:
		print("Brauzer uchun: http://<shu kompyuter>:%d (fayllar: %s)" % [port, web_dir])
	else:
		push_warning("Lokal brauzer serveri: %d-port ochilmadi (%s)" % [port, error_string(error)])
	return error


func ready_files() -> bool:
	return FileAccess.file_exists(web_dir.path_join("ready"))


func _process(delta: float) -> void:
	if not server.is_listening():
		return
	while server.is_connection_available() and clients.size() < MAX_CLIENTS:
		var tcp := server.take_connection()
		tcp.set_no_delay(true)
		clients.append({"tcp": tcp, "request": PackedByteArray(), "file": null, "pending": PackedByteArray(), "idle": 0.0})
	for client in clients.duplicate():
		if not step(client, delta):
			close(client)


## False when the connection is done (answered, broken or idle).
func step(client: Dictionary, delta: float) -> bool:
	var tcp: StreamPeerTCP = client["tcp"]
	tcp.poll()
	if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	client["idle"] += delta
	if client["idle"] > IDLE_TIMEOUT:
		return false
	if client["file"] == null and client["pending"].is_empty():
		var available := tcp.get_available_bytes()
		if available > 0:
			var got: Array = tcp.get_partial_data(available)
			client["request"].append_array(got[1])
			client["idle"] = 0.0
		var head: String = client["request"].get_string_from_utf8()
		if not head.contains("\r\n\r\n"):
			return client["request"].size() < MAX_REQUEST
		answer(client, head)
	return send_some(client)


## Queues the response for the request in `head`.
func answer(client: Dictionary, head: String) -> void:
	var line := head.get_slice("\r\n", 0).split(" ")
	var method := line[0] if line.size() > 0 else ""
	var path := (line[1] if line.size() > 1 else "/").get_slice("?", 0)
	if method != "GET" and method != "HEAD":
		respond(client, 405, "text/plain; charset=utf-8", "Faqat GET.".to_utf8_buffer())
		return
	if path == "/" or path == "/play":
		respond(client, 302, "text/plain", PackedByteArray(), ["Location: /play/?lan=%d" % ws_port])
		return
	if not FILES.has(path):
		respond(client, 404, "text/plain; charset=utf-8", "Topilmadi.".to_utf8_buffer())
		return
	var entry: Array = FILES[path]
	if not ready_files():
		if entry[0] == "index.html":
			respond(client, 503, "text/html; charset=utf-8", WAIT_PAGE.to_utf8_buffer(), ["Refresh: 4"])
		else:
			respond(client, 503, "text/plain; charset=utf-8", "Hali tayyor emas.".to_utf8_buffer())
		return
	var file := FileAccess.open(web_dir.path_join(entry[0]), FileAccess.READ)
	if file == null:
		respond(client, 404, "text/plain; charset=utf-8", "Topilmadi.".to_utf8_buffer())
		return
	var extra := ["Content-Length: %d" % file.get_length()]
	if str(entry[0]).ends_with(".gz"):
		extra.append("Content-Encoding: gzip")
	client["pending"] = header(200, entry[1], extra)
	client["file"] = file if method == "GET" else null


func respond(client: Dictionary, code: int, type: String, body: PackedByteArray, extra := []) -> void:
	var data := header(code, type, extra + ["Content-Length: %d" % body.size()])
	data.append_array(body)
	client["pending"] = data


func header(code: int, type: String, extra: Array) -> PackedByteArray:
	var reason: String = {200: "OK", 302: "Found", 404: "Not Found", 405: "Method Not Allowed",
		503: "Service Unavailable"}.get(code, "OK")
	var lines := ["HTTP/1.1 %d %s" % [code, reason], "Content-Type: " + type, "Cache-Control: no-cache",
		"Connection: close"] + extra
	return ("\r\n".join(lines) + "\r\n\r\n").to_utf8_buffer()


## Writes as much as the socket takes; true while there is more to send.
func send_some(client: Dictionary) -> bool:
	var tcp: StreamPeerTCP = client["tcp"]
	for _round in range(32):
		if client["pending"].is_empty():
			var file: FileAccess = client["file"]
			if file == null:
				return false  # the whole answer is out
			if file.eof_reached() or file.get_position() >= file.get_length():
				client["file"] = null
				return false
			client["pending"] = file.get_buffer(CHUNK)
		var result: Array = tcp.put_partial_data(client["pending"])
		if result[0] != OK:
			return false
		var sent: int = result[1]
		if sent > 0:
			client["idle"] = 0.0
		client["pending"] = client["pending"].slice(sent)
		if not client["pending"].is_empty():
			return true  # socket buffer full: carry on next frame
	return true


func close(client: Dictionary) -> void:
	clients.erase(client)
	var tcp: StreamPeerTCP = client["tcp"]
	tcp.disconnect_from_host()


const WAIT_PAGE := """<!DOCTYPE html><html lang="uz"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Karton shahar</title>
<style>body{font-family:sans-serif;background:#7a5830;color:#243447;display:flex;align-items:center;
justify-content:center;height:100vh;margin:0}div{background:#fbf6ea;padding:24px 28px;border-radius:4px;
max-width:420px;font-size:19px;line-height:1.4}</style></head><body><div><b>Karton shahar</b><br>
Server o‘yinning brauzer fayllarini yuklab olmoqda. Sahifa o‘zi yangilanadi…</div></body></html>"""
