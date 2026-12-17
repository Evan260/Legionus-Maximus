extends Node
## Anonymous play stats for slowsundaygames.com: how long the game ran and how long its window had the focus, and the
## milestones the player reached (achievements, the stages of the road, the end of the free part, buying). Each report is a
## JSON POST to <base>play.php, sent once the game has started, every EVERY seconds and once more as the game quits, which
## waits at most LAST_WAIT seconds for its answer. The only id is the SHA-256 of a random key kept in play.cfg. A computer's
## exported copy reports, and the editor only with --play-stats-url=<address>; a phone, a look and a test never do, and
## nothing is sent or kept waiting while the player has turned the play_stats setting off. It is an autoload named PlayStats.

const EVERY := 300.0
## The longest quitting waits for the last report's answer, in seconds.
const LAST_WAIT := 2.0
const MAX_SECONDS := 3600
## A gap between two frames longer than this means the computer slept, which is not play.
const MAX_GAP_USEC := 10_000_000
const MAX_MILESTONES := 50
const REQUEST_SECONDS := 20.0
const TRIAL_END := "trial_end"
const DEMO_END := "demo_end"
const BOUGHT := "bought"
## The stages of the road, in the order every player reaches them: a run marched, a run five minutes long, a run that lasted
## until the chieftain came, then each province won along the road.
const FIRST_MARCH := "stage:01-first-march"
const FIVE_MINUTES := "stage:02-five-minutes"
const CHIEFTAIN := "stage:03-chieftain"
const PROVINCES_WON := {"germania": "stage:04-won-germania", "gaul": "stage:05-won-gaul", "britannia": "stage:06-won-britannia",
	"hispania": "stage:07-won-hispania", "aegyptus": "stage:08-won-aegyptus", "parthia": "stage:09-won-parthia",
	"dacia": "stage:10-won-dacia", "sarmatia": "stage:11-won-sarmatia"}
## The file the itch.io download carries beside the game, the only thing that tells it from the website's copy.
const ITCH_MARKER := "itch.txt"
## The letters an achievement's id keeps in its milestone.
const ID_LETTERS := "abcdefghijklmnopqrstuvwxyz0123456789_-"

## Sent when a report's answer comes, or when quitting has waited LAST_WAIT seconds for it.
signal settled

## This game's id on the server, the same as its store's.
var game: String = ProjectSettings.get_setting("slowsunday/store_game", "")
## The server's address, ending in a slash.
var base_url := url()
var cache_path := "user://play.cfg"
## Sends one report and answers done(status), with status 0 when the server cannot be reached; the tests swap in a fake.
var send: Callable = _post
## Whether a report may be sent and a milestone kept: the player's setting, and never where active_here() forbids reports.
var allowed := func() -> bool: return bool(Profile.setting("play_stats"))
## A signal sent once `seconds` have passed, which quitting waits on; the tests swap in their own.
var wait := func(seconds: float) -> Signal: return get_tree().create_timer(seconds, true, false, true).timeout
## Ends the game once the last report is answered or has waited long enough; the tests swap in their own.
var leave := func() -> void: get_tree().quit()
## When the chieftain comes in a run, in seconds.
var chieftain_at := float(JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json")).chieftain_at)

var _seconds := 0.0
var _focused := 0.0
var _last_tick := Time.get_ticks_usec()
var _has_focus := true
var _start_pending := true
var _sending := false
var _pending: Array[String] = []
## The milestones the server has accepted, read from play.cfg once and kept beside it.
var _sent_list: Array[String] = []
var _sent_read := false


func _ready() -> void:
	# A look or a test hands out achievements and wins freely, so none of it may be counted as a player's.
	if not active_here() or Profile.disabled:
		allowed = func() -> bool: return false
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var timer := Timer.new()
	timer.wait_time = EVERY
	timer.timeout.connect(report)
	add_child(timer)
	timer.start()
	FullGame.changed.connect(_note_store)
	# Closing the window and the updater's restart both quit through quit(), so the last report has time to arrive.
	get_tree().set_auto_accept_quit(false)
	get_tree().root.close_requested.connect(quit)
	Updater.quit_game = quit
	note_save(Profile.data)
	_note_store()
	report()


## Whether this copy reports: never on a phone or the web, and from the editor or a debug build only with --play-stats-url.
static func active_here() -> bool:
	return active_for(func(feature: String) -> bool: return OS.has_feature(feature), override_url())


## The rule of active_here() for a build that has the features `has` answers true for, given --play-stats-url's address or "".
static func active_for(has: Callable, override: String) -> bool:
	if has.call("android") or has.call("ios") or has.call("web"):
		return false
	if has.call("editor") or has.call("debug"):
		return override != ""
	return true


static func override_url() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--play-stats-url="):
			return arg.trim_prefix("--play-stats-url=")
	return ""


## The server's address: --play-stats-url=<address>, else the store's, which --store-url=<address> sets.
static func url() -> String:
	var found := override_url()
	if found == "":
		return WebStore.store_url()
	return found if found.ends_with("/") else found + "/"


## Where this copy came from: itch, the website, the Steam demo or Steam.
func channel() -> String:
	return channel_for(func(feature: String) -> bool: return OS.has_feature(feature), func() -> bool: return itch_marker(), cache_path)


## The channel of a build that has the features `has` answers true for. itch.io sells the website's own files, so a copy with
## the web_store feature is itch's when `marked` finds the itch marker beside it, or once play.cfg at `cfg_path` says so; the
## marker is written there when seen, since an update replaces the files and the marker with them.
static func channel_for(has: Callable, marked: Callable, cfg_path: String) -> String:
	if has.call("web_store"):
		var cfg := ConfigFile.new()
		cfg.load(cfg_path)
		if str(cfg.get_value("play", "channel", "")) == "itch":
			return "itch"
		if not marked.call():
			return "website"
		cfg.set_value("play", "channel", "itch")
		cfg.save(cfg_path)
		return "itch"
	if has.call("demo"):
		return "steam_demo"
	return "steam"


## Whether the itch marker lies beside this copy's executable, or on a Mac beside the .app that holds it.
static func itch_marker() -> bool:
	return marked_itch(OS.get_executable_path(), OS.has_feature("macos"))


## Whether ITCH_MARKER lies beside `executable`, or with `mac` in the folder holding its .app, three folders above the executable's own.
static func marked_itch(executable: String, mac: bool) -> bool:
	var folder := executable.get_base_dir()
	if FileAccess.file_exists(folder.path_join(ITCH_MARKER)):
		return true
	return mac and FileAccess.file_exists(folder.get_base_dir().get_base_dir().get_base_dir().path_join(ITCH_MARKER))


## The milestone of an achievement: its id in lower case with anything but letters, figures, _ and - turned into _.
static func achievement(id: String) -> String:
	var out := "ach:"
	for ch in id.to_lower():
		out += ch if ID_LETTERS.contains(ch) else "_"
	return out.left(60)


## The stages a run `seconds` long has reached, when the chieftain comes at `chieftain_seconds`.
static func run_stages(seconds: float, chieftain_seconds: float) -> Array[String]:
	var out: Array[String] = [FIRST_MARCH]
	if seconds >= 300.0:
		out.append(FIVE_MINUTES)
	if seconds >= chieftain_seconds:
		out.append(CHIEFTAIN)
	return out


## Every milestone a save shows reached: its achievements, the stages of its longest run, and each province it has won.
static func milestones_of(data: Dictionary, chieftain_seconds: float) -> Array[String]:
	var out: Array[String] = []
	for id in data.get("achievements", []):
		out.append(achievement(str(id)))
	var records: Dictionary = data.get("records", {})
	var longest := 0.0
	for p in records:
		longest = maxf(longest, float(records[p].get("longest", 0.0)))
	if int(data.get("totals", {}).get("runs", 0)) > 0:
		out.append_array(run_stages(longest, chieftain_seconds))
	for p in PROVINCES_WON:
		if bool(records.get(p, {}).get("won", false)):
			out.append(PROVINCES_WON[p])
	return out


## This copy's player code: the SHA-256 of "play|" and a key of 32 random bytes made once and kept in play.cfg.
func player() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var key := str(cfg.get_value("play", "key", ""))
	if key.length() != 64 or not key.is_valid_hex_number():
		key = OS.get_entropy(32).hex_encode()
		cfg.set_value("play", "key", key)
		cfg.save(cache_path)
	return ("play|" + key).sha256_text()


## Keeps a milestone for the next report, unless the server has it already or the player has turned the stats off.
func reach(milestone: String) -> void:
	if not allowed.call() or milestone in _pending or milestone in _sent():
		return
	_pending.append(milestone)


## Keeps every milestone a save shows reached, for the game opened at start, a game loaded and a run banked.
func note_save(data: Dictionary) -> void:
	for milestone in milestones_of(data, chieftain_at):
		reach(milestone)


## Keeps the stages a run under way has reached, `seconds` into it.
func note_run(seconds: float) -> void:
	for milestone in run_stages(seconds, chieftain_at):
		reach(milestone)


func _note_store() -> void:
	if FullGame.website() and FullGame.owned():
		reach(BOUGHT)


## Sends the time played since the last accepted report and the milestones waiting; only an answer of 200 takes them off.
func report() -> void:
	if _sending or not allowed.call():
		return
	var seconds := mini(int(_seconds), MAX_SECONDS)
	var focused := mini(int(_focused), seconds)
	var milestones := _pending.slice(0, MAX_MILESTONES)
	var body := {
		"game": game, "channel": channel(), "player": player(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"start": _start_pending, "seconds": seconds, "focused": focused, "milestones": milestones,
	}
	_sending = true
	send.call(body, func(code: int) -> void:
		_sending = false
		if code == 200:
			_start_pending = false
			_seconds = maxf(_seconds - seconds, 0.0)
			_focused = maxf(_focused - focused, 0.0)
			_mark_sent(milestones)
		settled.emit())


## Sends the last report and returns once it is answered, or after LAST_WAIT seconds, waiting for the report already on its way
## if there is one; at once when the stats are off or not sent from here.
func last_report() -> void:
	if not allowed.call():
		return
	report()
	if not _sending:
		return
	wait.call(LAST_WAIT).connect(func() -> void: settled.emit(), CONNECT_ONE_SHOT)
	await settled


## Ends the game after the last report, so quitting never waits more than LAST_WAIT seconds for the server.
func quit() -> void:
	await last_report()
	leave.call()


func _process(_delta: float) -> void:
	tick(Time.get_ticks_usec())


## Counts the time since the last tick at `now` microseconds, and the focused part of it, leaving out a computer's sleep;
## with the stats turned off it counts nothing and drops everything waiting.
func tick(now: int) -> void:
	var gap := now - _last_tick
	_last_tick = now
	if not allowed.call():
		_pending.clear()
		_seconds = 0.0
		_focused = 0.0
		return
	if gap <= 0 or gap > MAX_GAP_USEC:
		return
	_seconds = minf(_seconds + gap / 1e6, MAX_SECONDS)
	if _has_focus:
		_focused = minf(_focused + gap / 1e6, MAX_SECONDS)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_has_focus = true
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_has_focus = false


func _sent() -> Array[String]:
	if not _sent_read:
		_sent_read = true
		var cfg := ConfigFile.new()
		cfg.load(cache_path)
		for milestone in cfg.get_value("play", "sent", PackedStringArray()):
			_sent_list.append(str(milestone))
	return _sent_list


func _mark_sent(milestones: Array) -> void:
	var sent := _sent()
	for milestone in milestones:
		_pending.erase(milestone)
		if not milestone in sent:
			sent.append(milestone)
	var cfg := ConfigFile.new()
	# The file also keeps the key behind the player code, which must outlive every change to the list.
	cfg.load(cache_path)
	cfg.set_value("play", "sent", PackedStringArray(sent))
	cfg.save(cache_path)


func _post(body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _data: PackedByteArray) -> void:
		http.queue_free()
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0))
	if http.request(base_url + "play.php", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		done.call(0)
