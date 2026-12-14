extends Node
## In-game updates. Reads version.json from the site, downloads this platform's update in the
## background, checks its size and sha256 and, when the player picks the menu row, puts the new
## game in place and restarts it.
##   Windows, Linux install.sh / portable: the exported binary (pck embedded) is swapped in place:
##     the running file is renamed to *.old (deleted on the next start) and the new one copied in.
##   Linux .deb (/opt/karton-shahar, root-owned): the new .deb goes through `pkexec dpkg -i`.
##   macOS, a read-only folder, the editor: the row opens the download page instead.
##   Web (/play): nothing to download, the row reloads the page (nginx serves the new build).

enum State { IDLE, DOWNLOADING, READY, MANUAL }

const DIR := "user://update"
const DEB_ROOT := "/opt/karton-shahar"
## 0755: set_unix_permissions takes a plain integer.
const EXEC_MODE := 493

var game
var site_url := ""
var state := State.IDLE
var version := ""
var notes := ""
## Browser fallback: the installer / archive for this platform.
var page_url := ""
## "swap" (replace the binary) or "deb".
var method := ""
var file_url := ""
var file_size := 0
var file_sha := ""
var download_path := ""
## The extracted new binary (swap) or the .deb.
var ready_path := ""
var request: HTTPRequest
var error := ""
## `-- --update-now` (testing the updater on a real install): install as soon as the download is ready,
## as if the player picked the menu row.
var install_when_ready := false


func check(site: String) -> void:
	site_url = site.rstrip("/")
	if site_url.is_empty() or DisplayServer.get_name() == "headless":
		return
	if not OS.has_feature("web"):
		remove_old_binary()
		remove_shadow_install()
	var probe := HTTPRequest.new()
	probe.timeout = 8.0
	add_child(probe)
	probe.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		probe.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var data = JSON.parse_string(body.get_string_from_utf8())
		if data is Dictionary:
			on_version(data))
	probe.request(site_url + "/version.json")


func on_version(data: Dictionary) -> void:
	var latest := str(data.get("version", ""))
	if latest.is_empty() or not newer_version(latest, game.VERSION):
		return
	version = latest
	notes = str(data.get("notes", ""))
	if OS.has_feature("web"):
		method = "web"
		state = State.READY
		return
	var files: Dictionary = data.get("files", {})
	var key: String = {"Windows": "windows", "macOS": "macos"}.get(OS.get_name(), "linux")
	var deb_install := OS.get_executable_path().begins_with(DEB_ROOT)
	# Linux: the .deb for a .deb install, the archive for an install.sh one.
	if key == "linux" and not deb_install and files.has("linux_zip"):
		key = "linux_zip"
	page_url = absolute(str(files.get(key, {}).get("url", "#yuklab-olish")))
	state = State.MANUAL
	if not OS.has_feature("template"):
		return  # never overwrite the editor binary
	var entry: Dictionary = {}
	if OS.get_name() == "Linux" and deb_install:
		if has_pkexec():
			method = "deb"
			entry = files.get("linux", {})
	elif OS.get_name() in ["Windows", "Linux"] and folder_writable(OS.get_executable_path().get_base_dir()):
		method = "swap"
		entry = data.get("update", {}).get("windows" if OS.get_name() == "Windows" else "linux", {})
	if entry.is_empty() or str(entry.get("sha256", "")).is_empty():
		method = ""
		return
	file_url = absolute(str(entry.get("url", "")))
	file_size = int(entry.get("size", 0))
	file_sha = str(entry.get("sha256", "")).to_lower()
	download_path = DIR + "/" + str(entry.get("name", file_url.get_file()))
	start_download()


func start_download() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	clear_folder(download_path.get_file())
	if FileAccess.file_exists(download_path) and verify(download_path):
		finish_download()
		return
	request = HTTPRequest.new()
	request.use_threads = true
	request.download_chunk_size = 262144
	request.timeout = 0.0
	request.download_file = download_path
	add_child(request)
	request.request_completed.connect(on_downloaded)
	if request.request(file_url) != OK:
		fail("yuklab bo‘lmadi")
		return
	state = State.DOWNLOADING


func on_downloaded(result: int, code: int, _headers, _body) -> void:
	request.queue_free()
	request = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		fail("yuklab bo‘lmadi")
		return
	if not verify(download_path):
		DirAccess.remove_absolute(download_path)
		fail("fayl buzilgan")
		return
	finish_download()


func finish_download() -> void:
	if method == "swap":
		ready_path = extract_binary(download_path)
		if ready_path.is_empty():
			fail("arxiv ochilmadi")
			return
	else:
		ready_path = download_path
	state = State.READY
	if install_when_ready:
		print("Yangilanish tayyor, o‘rnatilmoqda: ", version)
		activate()
	game.notify("Yangi versiya %s yuklandi. Bosh menyuda o‘rnating." % version, 4.0)


func fail(reason: String) -> void:
	error = reason
	method = ""
	state = State.MANUAL
	push_warning("update: " + reason)


## 0..1 while downloading.
func progress() -> float:
	if request == null or file_size <= 0:
		return 0.0
	return clampf(float(request.get_downloaded_bytes()) / file_size, 0.0, 1.0)


func menu_label() -> String:
	if method == "web":
		return "Yangi versiya %s · sahifani yangilash" % version
	match state:
		State.DOWNLOADING:
			return "Yangi versiya %s · yuklanmoqda %d%%" % [version, roundi(progress() * 100.0)]
		State.READY:
			return "Yangi versiya %s · o‘rnatish" % version
	return "Yangi versiya %s · yuklab olish" % version


func available() -> bool:
	return state != State.IDLE


## The menu row.
func activate() -> void:
	if method == "web":
		JavaScriptBridge.eval("location.reload()")
		return
	match state:
		State.DOWNLOADING:
			game.notify("Yangilanish yuklanmoqda: %d%%" % roundi(progress() * 100.0), 2.0)
		State.READY:
			if not install():
				fail("o‘rnatib bo‘lmadi")
				game.notify("Yangilanishni o‘rnatib bo‘lmadi, sayt ochilmoqda.", 3.0)
				OS.shell_open(page_url)
		_:
			OS.shell_open(page_url)


## Puts the new version in place and restarts into it. False when nothing changed.
func install() -> bool:
	if method == "deb":
		var deb := ProjectSettings.globalize_path(ready_path)
		# The game closes first; pkexec asks for the password, then the (new or old) game reopens.
		var script := "pkexec dpkg -i \"$1\"; exec \"$2\""
		if OS.create_process("/bin/sh", ["-c", script, "karton-update", deb, DEB_ROOT + "/KartonShahar.x86_64"]) <= 0:
			return false
		game.get_tree().quit()
		return true
	if method != "swap":
		return false
	var exe := OS.get_executable_path()
	var old := exe + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	# A running binary cannot be overwritten on Windows, but it can be renamed.
	if DirAccess.rename_absolute(exe, old) != OK:
		return false
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(ready_path), exe) != OK:
		DirAccess.rename_absolute(old, exe)
		return false
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(exe, EXEC_MODE)
	else:
		mark_windows_version(exe.get_base_dir())
	clear_folder("")
	var args := OS.get_cmdline_args()
	if not OS.get_cmdline_user_args().is_empty():
		args += PackedStringArray(["--"]) + OS.get_cmdline_user_args()
	OS.create_process(exe, args)
	game.get_tree().quit()
	return true


## The installer's Apps & Features entry keeps showing the right version.
func mark_windows_version(folder: String) -> void:
	if not FileAccess.file_exists(folder.path_join("Uninstall.exe")):
		return
	OS.create_process("reg", ["add", "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\KartonShahar",
		"/v", "DisplayVersion", "/d", version, "/f"])


# ---- helpers --------------------------------------------------------------------------------

func verify(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or (file_size > 0 and file.get_length() != file_size):
		return false
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	while file.get_position() < file.get_length():
		hashing.update(file.get_buffer(1 << 20))
	return hashing.finish().hex_encode() == file_sha


## Writes the game binary from an update zip next to it; returns its path or "".
func extract_binary(zip_path: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return ""
	var wanted := ".exe" if OS.get_name() == "Windows" else ".x86_64"
	var out := ""
	for name in zip.get_files():
		if name.ends_with(wanted):
			out = DIR + "/" + name.get_file() + ".new"
			var file := FileAccess.open(out, FileAccess.WRITE)
			if file == null:
				out = ""
				break
			file.store_buffer(zip.read_file(name))
			file.close()
			break
	zip.close()
	return out


## A .deb install next to an older install.sh copy: the copy's menu entry and `karton-shahar`
## link (same names, earlier in the lookup order) would keep opening the old version.
func remove_shadow_install() -> void:
	var home := OS.get_environment("HOME")
	if OS.get_name() != "Linux" or home.is_empty() or not OS.get_executable_path().begins_with(DEB_ROOT):
		return
	var copy := home + "/.local/share/karton-shahar"
	var desktop := home + "/.local/share/applications/karton-shahar.desktop"
	if FileAccess.file_exists(desktop) and FileAccess.get_file_as_string(desktop).contains(copy):
		DirAccess.remove_absolute(desktop)
	var bin := DirAccess.open(home + "/.local/bin")
	if bin != null and bin.is_link("karton-shahar") and bin.read_link("karton-shahar").begins_with(copy):
		bin.remove("karton-shahar")
	var dir := DirAccess.open(copy)
	if dir == null:
		return
	for name in dir.get_files():
		dir.remove(name)
	DirAccess.remove_absolute(copy)


func remove_old_binary() -> void:
	var old := OS.get_executable_path() + ".old"
	if OS.has_feature("template") and FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)


## Deletes everything in the update folder except `keep`.
func clear_folder(keep: String) -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for name in dir.get_files():
		if name != keep:
			dir.remove(name)


func folder_writable(folder: String) -> bool:
	var probe := folder.path_join(".karton_write_test")
	var file := FileAccess.open(probe, FileAccess.WRITE)
	if file == null:
		return false
	file.close()
	DirAccess.remove_absolute(probe)
	return true


func has_pkexec() -> bool:
	return OS.execute("/bin/sh", ["-c", "command -v pkexec"]) == 0


func absolute(url: String) -> String:
	return url if url.begins_with("http") else site_url + "/" + url.trim_prefix("/")


static func newer_version(candidate: String, current: String) -> bool:
	var a := candidate.split(".")
	var b := current.split(".")
	for index in range(maxi(a.size(), b.size())):
		var x := int(a[index]) if index < a.size() else 0
		var y := int(b[index]) if index < b.size() else 0
		if x != y:
			return x > y
	return false
