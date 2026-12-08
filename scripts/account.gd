extends Node
## The player's account (tools/auth/karton_auth.py behind <site>/api): log in, register, log out.
## The session token is kept in user://account.cfg; the service keeps a session alive for 30 days
## from its last use, and the game checks it once at start (refresh). Online play sends the token
## instead of a typed name (net.zc_login) and the game server asks the service who it belongs to.

signal changed

const PATH := "user://account.cfg"

var game
## <site>/api, or `-- --api=URL`.
var api_url := ""
var account_name := ""
var token := ""
## Unix time the session runs out (as last told by the service).
var expires := 0
var busy := false
## Last result for the settings page.
var message := ""
var message_error := false


func setup(url: String) -> void:
	api_url = url.rstrip("/")
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		account_name = str(config.get_value("account", "name", ""))
		token = str(config.get_value("account", "token", ""))
		expires = int(config.get_value("account", "expires", 0))
	if logged_in():
		refresh()


func logged_in() -> bool:
	return not token.is_empty() and not account_name.is_empty()


func login(login_name: String, password: String) -> void:
	send("login", {"name": login_name.strip_edges(), "password": password}, on_session)


func register(login_name: String, password: String) -> void:
	send("register", {"name": login_name.strip_edges(), "password": password}, on_session)


func logout() -> void:
	if not token.is_empty():
		send("logout", {"token": token}, func(_code: int, _data: Dictionary): pass)
	forget()
	set_message("Hisobdan chiqdingiz.", false)


## Asks the service whether the saved session still holds (and extends it).
func refresh() -> void:
	send("session", {"token": token}, func(code: int, data: Dictionary):
		if code == 200:
			account_name = str(data.get("name", account_name))
			expires = int(data.get("expires", expires))
			save()
			changed.emit()
		elif code == 401:
			forget()
			set_message("Sessiya tugagan. Qayta kiring.", true))


func on_session(code: int, data: Dictionary) -> void:
	if code == 200 and data.has("token"):
		account_name = str(data["name"])
		token = str(data["token"])
		expires = int(data.get("expires", 0))
		save()
		set_message("Xush kelibsiz, %s!" % account_name, false)
	elif code == 0:
		set_message("Hisob serveriga ulanib bo‘lmadi. Internetni tekshiring.", true)
	else:
		set_message(str(data.get("error", "Xato (%d)." % code)), true)


func forget() -> void:
	account_name = ""
	token = ""
	expires = 0
	save()
	changed.emit()


func save() -> void:
	var config := ConfigFile.new()
	config.set_value("account", "name", account_name)
	config.set_value("account", "token", token)
	config.set_value("account", "expires", expires)
	config.save(PATH)


func set_message(text: String, error: bool) -> void:
	message = text
	message_error = error
	changed.emit()


## POSTs `body` to <api>/<path>; `done(code, data)` gets code 0 when the service was not reached.
func send(path: String, body: Dictionary, done: Callable) -> void:
	if api_url.is_empty():
		done.call(0, {})
		return
	var request := HTTPRequest.new()
	request.timeout = 10.0
	add_child(request)
	busy = true
	changed.emit()
	request.request_completed.connect(func(result: int, code: int, _headers, raw: PackedByteArray):
		request.queue_free()
		busy = false
		var data = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, data if data is Dictionary else {})
		changed.emit())
	var error := request.request(api_url + "/" + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST,
		JSON.stringify(body))
	if error != OK:
		request.queue_free()
		busy = false
		done.call(0, {})
