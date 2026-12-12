extends Node
## Keeps the copy of the game sold on slowsundaygames.com up to date; the same file in every game. A little after
## the start, and every few hours while the game runs, it reads the game's version file there (updates/<game>.json)
## and its signature, made with the studio's update key and checked against PUBLIC_KEY. A newer version for this
## computer downloads in the background, is checked against the SHA-256 in the version file, and is unpacked into a
## hidden folder beside the game. update_ready then lets the game offer "Update & restart", which saves as closing the
## window does, swaps the files by renaming them inside the game's own folder (so Windows never asks for an
## administrator), starts the new version and closes this one; the new version opens where the player was, from what
## resume_state gave, through take_resume(). A player who closes the game instead gets the new version at the next
## start. A game the player cannot write to, such as one in Program Files or a Mac app run from its download, gets
## update_available instead, for a link to the download page. Only an exported website build (the "web_store" feature)
## updates itself; Steam, the phones and the editor never do. SLOWSUNDAY_UPDATE_URL points it at another server for
## checks, SLOWSUNDAY_UPDATE_DELAY sets the seconds before the first check, and SLOWSUNDAY_UPDATE_AUTO=1 installs as soon
## as an update is ready, for the cloud checks of the Mac and Linux builds. As the first autoload it also ends the game
## at once when the Windows installer (Velopack) starts it for a setup step, which the game has none of.

## A newer version is unpacked and waits for install_and_restart().
signal update_ready(version: String)
## A newer version exists but cannot be installed in place; `page` is where the player can download it.
signal update_available(version: String, page: String)

const DEFAULT_URL := "https://slowsundaygames.com/updates/"
const FIRST_CHECK := 20.0
const CHECK_EVERY := 4.0 * 3600.0
## How soon a check that could not finish, such as one made offline, is tried again.
const RETRY := 20.0 * 60.0
## A restart that took longer than this, say a computer that went to sleep, opens normally rather than where it left off.
const RESUME_SECONDS := 600.0
const RESUME_PATH := "user://update_resume.json"
const DOWNLOADS := "user://updates"
const STAGED_PATH := "user://updates/staged.json"
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAywWJtWFy9Wn5aTWwC8mn
T5lyjwdQgAe9EQQLAJ+l95Xfuh7BDyspDjWLrYUxj1GbxacD4yM56s9SmFdptyFU
GktX93zfJJ4K+cFhEnmQfcu89pa7iAituN/g8uZY3iBx4k455P82Zus7G+ScAxB4
LeVqM5Uy7Ph89jN/yZPv4Ew6/ZcGXpdboIDyT5DFWpIIfom2TZvAhhsRX9cjWN1D
LwT8s3eFXOLZO1DCaX8he97H3DXXNiHj8HMS4Ivko5BfubL+uYmoU6pouc+v7DOQ
6twaDoVrkrtYw+lzsSjrJTxC4bc5faNpNsg2MVO90JoION3IhsmJkjpxc5GQxY6w
0er4tAHjHSdm7Mi/6cuAo5hFlje5GxPy5szz0BQILzXJrhtecWeSmm65uHKpHpRy
r9VQRyAR8v0/U4V1SdXshqcagRIo2aYZwFo1f0s6p+rtXoFSdCnRsFwldBlMl1Dv
6X+5GBEIsrp/ESxL5UHHwLdxZLZu2tzFKEsGQDy28Uf9AgMBAAE=
-----END PUBLIC KEY-----
"""

## False everywhere but an exported website build on Windows, macOS or Linux.
var enabled := false
## The version unpacked and waiting, or "" while there is none.
var ready_version := ""
## A newer version that cannot be installed in place, and its download page, or "" while there is none.
var available_version := ""
var available_page := ""
## Set by the game: returns a Dictionary saying where the player is, kept across the restart for take_resume().
var resume_state: Callable
## How the game closes once the new version has started: get_tree().quit() unless the game gives its own, for one that
## has to wait for its own work to finish before it can exit cleanly.
var quit_game: Callable
var base_url := DEFAULT_URL

var _game := ""
var _platform := ""
var _exe := ""
## The folder the game runs from on Windows and Linux, or its .app on a Mac.
var _target := ""
var _resume := {}
var _busy := false
var _timer: Timer
var _thread: Thread


func _init() -> void:
	if setup_step(OS.get_cmdline_args()):
		# The installer waits for the game to close, and closing before the first frame keeps the step free of side effects.
		OS.kill(OS.get_process_id())
		return
	_game = str(ProjectSettings.get_setting("slowsunday/store_game", ""))
	_platform = platform_key(OS.get_name())
	# The path is read before anything is renamed, since Linux would afterwards report where the old file went.
	_exe = OS.get_executable_path()
	_target = _exe.get_base_dir()
	if _platform == "macos":
		_target = _exe.get_base_dir().get_base_dir().get_base_dir()
	enabled = OS.has_feature("template") and OS.has_feature("web_store") and _platform != "" and _game != "" \
		and not "--no-update" in OS.get_cmdline_user_args() and (_platform != "macos" or _target.ends_with(".app"))
	var url := OS.get_environment("SLOWSUNDAY_UPDATE_URL")
	base_url = url if url != "" else str(ProjectSettings.get_setting("slowsunday/update_url", DEFAULT_URL))
	if not base_url.ends_with("/"):
		base_url += "/"
	if enabled:
		_take_over()
		_clean_up()


func _ready() -> void:
	if not enabled:
		return
	print("Updater: %s %s on %s, from %s" % [_game, current_version(), _platform, base_url])
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(check)
	add_child(_timer)
	var staged := _read_json(STAGED_PATH)
	if not staged.is_empty() and DirAccess.dir_exists_absolute(_staging()):
		ready_version = str(staged["version"])
		_announce.call_deferred()
		return
	var delay := OS.get_environment("SLOWSUNDAY_UPDATE_DELAY")
	_timer.start(float(delay) if delay.is_valid_float() else FIRST_CHECK)


## Closing the game with an update waiting installs it, so the next start is the new version.
func _exit_tree() -> void:
	if enabled and ready_version != "":
		_install()


func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## Where the player was before an update restarted the game, given once; empty on any other start.
func take_resume() -> Dictionary:
	var r := _resume
	_resume = {}
	return r


## Where the player was, without giving it away, for parts of the game set up before the one that calls take_resume().
func peek_resume() -> Dictionary:
	return _resume


## True on the start just after an update, until take_resume() is called.
func resuming() -> bool:
	return not _resume.is_empty()


## Saves as closing the window does, installs the waiting update and starts it where the player is. False, with
## everything as it was, when the files could not be swapped.
func install_and_restart() -> bool:
	if ready_version == "":
		return false
	var where: Dictionary = {}
	if resume_state.is_valid():
		var got: Variant = resume_state.call()
		if got is Dictionary:
			where = got
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_write_json(RESUME_PATH, {"pid": OS.get_process_id(), "version": ready_version, "at": Time.get_unix_time_from_system(), "state": where})
	if not _install():
		DirAccess.remove_absolute(RESUME_PATH)
		return false
	var args := PackedStringArray()
	if OS.get_environment("SLOWSUNDAY_UPDATE_AUTO") != "":
		args = OS.get_cmdline_user_args()
		args.insert(0, "--")
		if DisplayServer.get_name() == "headless":
			args.insert(0, "--headless")
	var pid := -1
	if _platform == "macos":
		var open := PackedStringArray(["-n", _target])
		if not args.is_empty():
			open.append("--args")
			open.append_array(args)
		pid = OS.create_process("/usr/bin/open", open)
	else:
		pid = OS.create_process(_exe, args)
	print("Updater: installed, started the new version (%d)" % pid)
	if quit_game.is_valid():
		quit_game.call()
	else:
		get_tree().quit()
	return true


## Reads the version file now, and downloads and unpacks a newer version for this computer.
func check() -> void:
	if not enabled or _busy or ready_version != "":
		return
	_busy = true
	_fetch(base_url + _game + ".json", func(code: int, body: PackedByteArray) -> void:
		if code != 200:
			print("Updater: no version file (%d)" % code)
			_done(RETRY)
			return
		_fetch(base_url + _game + ".json.sig", func(sig_code: int, sig: PackedByteArray) -> void:
			if sig_code != 200:
				print("Updater: no signature (%d)" % sig_code)
				_done(RETRY)
				return
			var info := read_manifest(body, sig.get_string_from_utf8(), PUBLIC_KEY, _game)
			if info.is_empty():
				print("Updater: the version file failed its signature check")
				_done(CHECK_EVERY)
				return
			var version := str(info.get("version", ""))
			var files: Variant = info.get("files", {})
			var entry: Variant = files.get(_platform, {}) if files is Dictionary else {}
			if not newer(version, current_version()) or not entry is Dictionary or entry.is_empty():
				print("Updater: up to date")
				_done(CHECK_EVERY)
				return
			if not can_install_here():
				available_version = version
				available_page = str(info.get("page", ""))
				print("Updater: %s is out, but this copy cannot be updated in place" % version)
				_done(CHECK_EVERY)
				update_available.emit(version, available_page)
				return
			_download(version, entry)))


## Whether the game can swap its own files: its folder (a Mac app's, the folder holding it) takes new files, and a Mac
## app is not running from the read-only copy macOS makes of an app opened where it was downloaded.
func can_install_here() -> bool:
	if _platform == "macos" and "/AppTranslocation/" in _target:
		return false
	return writable(_target.get_base_dir() if _platform == "macos" else _target)


func _download(version: String, entry: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DOWNLOADS)
	var url := str(entry.get("url", ""))
	var file := DOWNLOADS.path_join("%s-%s.%s" % [version, _platform, "tar.gz" if url.ends_with(".tar.gz") else "zip"])
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_chunk_size = 1 << 18
	http.download_file = file + ".part"
	add_child(http)
	print("Updater: downloading %s from %s" % [version, url])
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			DirAccess.remove_absolute(file + ".part")
			print("Updater: the download stopped (%d, %d)" % [result, code])
			_done(RETRY)
			return
		DirAccess.remove_absolute(file)
		DirAccess.rename_absolute(file + ".part", file)
		_thread = Thread.new()
		_thread.start(_stage.bind(file, version, entry)))
	if http.request(url) != OK:
		http.queue_free()
		print("Updater: the download could not start")
		_done(RETRY)


## Runs on its own thread: checks the download and unpacks it beside the game.
func _stage(file: String, version: String, entry: Dictionary) -> void:
	var ok := file_matches(file, int(entry.get("size", -1)), str(entry.get("sha256", "")))
	if not ok:
		print("Updater: the download does not match the version file")
	elif not _unpack(file, _staging()):
		ok = false
		print("Updater: the download could not be unpacked")
	elif _platform == "macos" and not _mac_app_trusted(find_app(_staging())):
		ok = false
		print("Updater: the new app is not signed by the studio")
	DirAccess.remove_absolute(file)
	_staged.call_deferred(ok, version)


func _staged(ok: bool, version: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	if not ok:
		remove_tree(_staging())
		_done(RETRY)
		return
	_write_json(STAGED_PATH, {"version": version, "platform": _platform})
	_busy = false
	ready_version = version
	print("Updater: %s is ready" % version)
	_announce()


func _announce() -> void:
	update_ready.emit(ready_version)
	if OS.get_environment("SLOWSUNDAY_UPDATE_AUTO") != "":
		install_and_restart()


func _unpack(file: String, dest: String) -> bool:
	remove_tree(dest)
	DirAccess.make_dir_recursive_absolute(dest)
	var path := ProjectSettings.globalize_path(file)
	match _platform:
		"windows":
			return unzip(file, dest)
		"linux":
			return OS.execute("tar", ["-xzf", path, "-C", dest, "--strip-components=1"]) == 0 and not files_under(dest).is_empty()
		"macos":
			return OS.execute("/usr/bin/ditto", ["-x", "-k", path, dest]) == 0 and find_app(dest) != ""
	return false


## The swap itself; the update stays waiting if it fails.
func _install() -> bool:
	var ok := false
	if _platform == "macos":
		ok = swap_app(_target, find_app(_staging()), _old())
		if ok:
			remove_tree(_staging())
	else:
		ok = swap_files(_target, _staging(), _old())
	print("Updater: installing %s %s" % [ready_version, "worked" if ok else "failed"])
	if ok:
		DirAccess.remove_absolute(STAGED_PATH)
		ready_version = ""
	return ok


## The start after an update: waits for the old version to close, so it has finished writing before anything is read,
## and keeps where the player was.
func _take_over() -> void:
	var data := _read_json(RESUME_PATH)
	if data.is_empty():
		return
	DirAccess.remove_absolute(RESUME_PATH)
	var pid := int(data.get("pid", 0))
	var since := Time.get_ticks_msec()
	while pid > 0 and pid != OS.get_process_id() and OS.is_process_running(pid) and Time.get_ticks_msec() - since < 10000:
		OS.delay_msec(50)
	var fresh := Time.get_unix_time_from_system() - float(data.get("at", 0)) < RESUME_SECONDS
	if str(data.get("version", "")) == current_version() and fresh and data.get("state") is Dictionary:
		_resume = data["state"]
		if _resume.is_empty():
			_resume = {"restarted": true}
		print("Updater: updated to %s" % current_version())


## Clears what an earlier update left: the old files, and a download or unpacked version that is no longer newer.
func _clean_up() -> void:
	remove_tree(_old())
	var staged := _read_json(STAGED_PATH)
	if staged.is_empty() or str(staged.get("platform", "")) != _platform or not newer(str(staged.get("version", "")), current_version()):
		DirAccess.remove_absolute(STAGED_PATH)
		remove_tree(_staging())
	if DirAccess.dir_exists_absolute(DOWNLOADS):
		for f in DirAccess.get_files_at(DOWNLOADS):
			if f != STAGED_PATH.get_file():
				DirAccess.remove_absolute(DOWNLOADS.path_join(f))


func _staging() -> String:
	if _platform == "macos":
		return _target.get_base_dir().path_join(".%s.update" % _target.get_file().get_basename())
	return _target.path_join(".update")


func _old() -> String:
	if _platform == "macos":
		return _target.get_base_dir().path_join(".%s.old.app" % _target.get_file().get_basename())
	return _target.path_join(".update-old")


func _done(next: float) -> void:
	_busy = false
	_timer.start(next)


func _fetch(url: String, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	http.body_size_limit = 1 << 20
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, body))
	if http.request(url, ["Cache-Control: no-cache"]) != OK:
		http.queue_free()
		done.call(0, PackedByteArray())


## The new app must pass Apple's signature check and, when this app is signed, carry the same team.
func _mac_app_trusted(app: String) -> bool:
	if app == "" or OS.execute("/usr/bin/codesign", ["--verify", "--deep", "--strict", app]) != 0:
		return false
	var mine := _mac_team(_target)
	return mine == "" or mine == _mac_team(app)


func _mac_team(app: String) -> String:
	var out := []
	OS.execute("/usr/bin/codesign", ["-dv", app], out, true)
	for line in "\n".join(out).split("\n"):
		var team := line.trim_prefix("TeamIdentifier=").strip_edges()
		# An app signed without a team says so in words, which hold a space where a team id never does.
		if line.begins_with("TeamIdentifier=") and not " " in team:
			return team
	return ""


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func _write_json(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


## Whether the Windows installer (Velopack) started the game to run a setup step, such as after installing it or before
## removing it.
static func setup_step(args: PackedStringArray) -> bool:
	for arg in args:
		if arg.begins_with("--veloapp-"):
			return true
	return false


static func platform_key(os_name: String) -> String:
	var key := os_name.to_lower()
	return key if key in ["windows", "macos", "linux"] else ""


## Whether version `a` is later than `b`, comparing the numbers between the dots; a suffix such as -beta1 is ignored.
static func newer(a: String, b: String) -> bool:
	var x := a.get_slice("-", 0).split(".")
	var y := b.get_slice("-", 0).split(".")
	if a == "" or not a.get_slice("-", 0).replace(".", "").is_valid_int():
		return false
	for i in maxi(x.size(), y.size()):
		var p := x[i].to_int() if i < x.size() else 0
		var q := y[i].to_int() if i < y.size() else 0
		if p != q:
			return p > q
	return false


## The version file's contents when `signature` (base64) is the update key's signature of exactly these bytes and the
## file is for `game`, or an empty Dictionary.
static func read_manifest(body: PackedByteArray, signature: String, key_pem: String, game: String) -> Dictionary:
	# The trimmed engines of the Steam builds have no crypto module; only the website build, which has it, reads the file.
	if body.is_empty() or not ClassDB.can_instantiate("CryptoKey"):
		return {}
	var key: Object = ClassDB.instantiate("CryptoKey")
	if key.call("load_from_string", key_pem, true) != OK:
		return {}
	var text := signature.strip_edges()
	# Godot reports an error for text that is not base64, such as a server's error page, so that is turned away first.
	if text == "" or text.length() % 4 != 0 or not _base64_chars(text.trim_suffix("=").trim_suffix("=")):
		return {}
	var sig := Marshalls.base64_to_raw(text)
	if sig.is_empty():
		return {}
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(body)
	if not Crypto.new().verify(HashingContext.HASH_SHA256, hashing.finish(), sig, key):
		return {}
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or str(data.get("game", "")) != game:
		return {}
	return data


static func _base64_chars(text: String) -> bool:
	const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for c in text:
		if not c in LETTERS:
			return false
	return true


## Whether the file is `size` bytes long (when size is not negative) and has this SHA-256.
static func file_matches(path: String, size: int, sha256: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or sha256 == "" or (size >= 0 and f.get_length() != size):
		return false
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		hashing.update(f.get_buffer(1 << 20))
	return hashing.finish().hex_encode() == sha256.to_lower()


## Unpacks a .zip holding one top folder into `dest`, without that folder; false for a path that would leave `dest`.
static func unzip(file: String, dest: String) -> bool:
	var zip: Object = ClassDB.instantiate("ZIPReader") if ClassDB.can_instantiate("ZIPReader") else null
	if zip == null or zip.call("open", file) != OK:
		return false
	var ok := true
	for name: String in zip.call("get_files"):
		var rel := name.replace("\\", "/")
		rel = rel.substr(rel.find("/") + 1)
		if rel == "" or rel.ends_with("/"):
			continue
		if rel.begins_with("/") or ":" in rel or ".." in rel.split("/"):
			ok = false
			break
		var path := dest.path_join(rel)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			ok = false
			break
		f.store_buffer(zip.call("read_file", name))
		f.close()
	zip.call("close")
	return ok


## Moves every file unpacked in `staging` into `install`, each old file first moved into `old`; renaming within the
## game's own folder works on a running game and never needs an administrator. On any failure every move is undone.
static func swap_files(install: String, staging: String, old: String) -> bool:
	var files := files_under(staging)
	if files.is_empty():
		return false
	remove_tree(old)
	var moved: Array[String] = []
	var placed: Array[String] = []
	for rel in files:
		var target := install.path_join(rel)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if FileAccess.file_exists(target):
			DirAccess.make_dir_recursive_absolute(old.path_join(rel).get_base_dir())
			if DirAccess.rename_absolute(target, old.path_join(rel)) != OK:
				_undo(install, staging, old, moved, placed)
				return false
			moved.append(rel)
		if DirAccess.rename_absolute(staging.path_join(rel), target) != OK:
			_undo(install, staging, old, moved, placed)
			return false
		placed.append(rel)
	remove_tree(staging)
	return true


static func _undo(install: String, staging: String, old: String, moved: Array[String], placed: Array[String]) -> void:
	for rel in placed:
		DirAccess.rename_absolute(install.path_join(rel), staging.path_join(rel))
	for rel in moved:
		DirAccess.rename_absolute(old.path_join(rel), install.path_join(rel))


## Puts the new .app where the running one is, which moves to `old`; puts it back if the new one cannot follow.
static func swap_app(app: String, new_app: String, old: String) -> bool:
	if new_app == "" or not DirAccess.dir_exists_absolute(new_app):
		return false
	remove_tree(old)
	if DirAccess.rename_absolute(app, old) != OK:
		return false
	if DirAccess.rename_absolute(new_app, app) != OK:
		DirAccess.rename_absolute(old, app)
		return false
	return true


## The first .app in `dir` or one folder down, or "".
static func find_app(dir: String) -> String:
	for d in DirAccess.get_directories_at(dir):
		if d.ends_with(".app"):
			return dir.path_join(d)
	for d in DirAccess.get_directories_at(dir):
		for inner in DirAccess.get_directories_at(dir.path_join(d)):
			if inner.ends_with(".app"):
				return dir.path_join(d).path_join(inner)
	return ""


## Every file under `dir`, as paths relative to it.
static func files_under(dir: String, prefix := "") -> Array[String]:
	var out: Array[String] = []
	var here := dir if prefix == "" else dir.path_join(prefix)
	if not DirAccess.dir_exists_absolute(here):
		return out
	for f in DirAccess.get_files_at(here):
		out.append(f if prefix == "" else prefix.path_join(f))
	for d in DirAccess.get_directories_at(here):
		out.append_array(files_under(dir, d if prefix == "" else prefix.path_join(d)))
	return out


static func writable(folder: String) -> bool:
	var probe := folder.path_join(".update-check")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## Deletes a folder and everything in it; only the updater's own hidden folders, whose names start with a dot.
static func remove_tree(path: String) -> void:
	if not path.get_file().begins_with(".") or not DirAccess.dir_exists_absolute(path):
		return
	if platform_key(OS.get_name()) != "windows" and not path.begins_with("user://") and not path.begins_with("res://"):
		# rm leaves symbolic links in a Mac app's frameworks as links, rather than following them.
		OS.execute("rm", ["-rf", path])
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		_remove_inside(path.path_join(d))
	DirAccess.remove_absolute(path)


static func _remove_inside(path: String) -> void:
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		_remove_inside(path.path_join(d))
	DirAccess.remove_absolute(path)
