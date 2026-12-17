extends RefCounted
## The anonymous play stats: where a copy says it came from and whether it reports at all, the player code, each report's
## fields and caps, the start flag, the setting that turns them off, milestones kept until a report of them is accepted,
## a computer's sleep left out of the time, quitting after the last report, and the milestones a save and a run reach.
## run_tests.gd runs these with its own, and counts their checks.

const PLAY := preload("res://scripts/play_stats.gd")
const ProfileScript := preload("res://scripts/profile.gd")
const CACHE := "user://test_play.cfg"
const FIELDS := ["channel", "focused", "game", "milestones", "player", "seconds", "start", "version"]

## The file of tests that runs these, for its checks.
var t: Object
## The play stats setting as the copies these tests make read it.
var _on := true
## How many times a copy has ended the game, and the waits it asked for, in seconds.
var _left := 0
var _waits: Array = []
## The timer quitting waits on, which a test runs out by hand.
var _clock := FakeTimer.new()


func _init(runner: Object) -> void:
	t = runner


func check(ok: bool, what: String) -> void:
	t.check(ok, what)


## A copy of the play stats keeping its file at CACHE and sending to `server`, with the setting on, that ends no game.
func _stats(server: FakeServer) -> Node:
	_forget()
	_on = true
	_left = 0
	_waits = []
	_clock = FakeTimer.new()
	var p: Node = PLAY.new()
	p.cache_path = CACHE
	p.send = server.answer
	p.allowed = func() -> bool: return _on
	p.leave = func() -> void: _left += 1
	p.wait = func(seconds: float) -> Signal:
		_waits.append(seconds)
		return _clock.timeout
	p._last_tick = 0
	return p


func _forget() -> void:
	if FileAccess.file_exists(CACHE):
		DirAccess.remove_absolute(CACHE)


func _done(p: Node) -> void:
	p.free()
	_forget()


## A test of features: true for the ones listed.
func _features(list: Array) -> Callable:
	return func(feature: String) -> bool: return feature in list


func _sent_in(path: String) -> PackedStringArray:
	var cfg := ConfigFile.new()
	cfg.load(path)
	return cfg.get_value("play", "sent", PackedStringArray())


func test_a_copy_says_where_it_came_from(_b: Dictionary) -> void:
	_forget()
	var marked := func() -> bool: return true
	var unmarked := func() -> bool: return false
	check(PLAY.channel_for(_features(["web_store"]), unmarked, CACHE) == "website", "the website's copy says website")
	check(not FileAccess.file_exists(CACHE), "and writes nothing down")
	check(PLAY.channel_for(_features(["web_store"]), marked, CACHE) == "itch", "the same files with the itch marker beside them say itch")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(cfg.get_value("play", "channel", "") == "itch", "and play.cfg keeps it")
	check(PLAY.channel_for(_features(["web_store"]), unmarked, CACHE) == "itch", "so the copy stays itch's once an update has replaced the files and the marker")
	check(PLAY.channel_for(_features(["demo"]), marked, CACHE) == "steam_demo", "the Steam demo says steam_demo, whatever play.cfg or a marker says")
	check(PLAY.channel_for(_features([]), marked, CACHE) == "steam", "and a copy with neither feature is Steam's")
	_forget()
	var p: Node = PLAY.new()
	p.cache_path = CACHE
	check(p.channel() == "steam", "as the editor running the tests is (%s)" % p.channel())
	_done(p)


func test_the_itch_marker_is_found_beside_the_game_or_its_mac_app(_b: Dictionary) -> void:
	var root := ProjectSettings.globalize_path("user://test_itch")
	var macos := root.path_join("Legionus Maximus.app/Contents/MacOS")
	DirAccess.make_dir_recursive_absolute(macos)
	var exe := root.path_join("Legionus Maximus.exe")
	var mac_exe := macos.path_join("Legionus Maximus")
	check(not PLAY.marked_itch(exe, false) and not PLAY.marked_itch(mac_exe, true), "with no marker, no copy is itch's")
	FileAccess.open(root.path_join(PLAY.ITCH_MARKER), FileAccess.WRITE).store_string("")
	check(PLAY.marked_itch(exe, false), "the marker beside a Windows or Linux executable is found")
	check(PLAY.marked_itch(mac_exe, true), "and on a Mac beside the .app, three folders above the executable's own")
	check(not PLAY.marked_itch(mac_exe, false), "which only a Mac looks at")
	DirAccess.remove_absolute(root.path_join(PLAY.ITCH_MARKER))
	for dir in [macos, macos.get_base_dir(), macos.get_base_dir().get_base_dir(), root]:
		DirAccess.remove_absolute(dir)


func test_only_a_computers_exported_copy_reports(_b: Dictionary) -> void:
	for place in ["android", "ios", "web"]:
		check(not PLAY.active_for(_features([place, "template"]), "http://127.0.0.1:8000/"), "a copy on %s never reports, even with --play-stats-url" % place)
	check(PLAY.active_for(_features(["windows", "template", "release"]), ""), "an exported copy on a computer reports")
	check(not PLAY.active_for(_features(["windows", "editor", "debug"]), ""), "the editor does not")
	check(PLAY.active_for(_features(["windows", "editor", "debug"]), "http://127.0.0.1:8000/"), "unless --play-stats-url names a server")
	check(not PLAY.active_here() and not PlayStats.allowed.call(), "so the game's own play stats keep and send nothing while the tests run")
	check(PLAY.url() == "https://slowsundaygames.com/api/slowsunday/", "and report to slowsundaygames.com unless the command line says otherwise (%s)" % PLAY.url())


func test_the_player_code_is_a_hash_of_a_key_kept_between_runs(_b: Dictionary) -> void:
	var p := _stats(FakeServer.new())
	var code: String = p.player()
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	var key := str(cfg.get_value("play", "key", ""))
	check(key.length() == 64 and key.is_valid_hex_number(), "the key in play.cfg is 64 hex characters (%s)" % key)
	check(code == ("play|" + key).sha256_text() and code.length() == 64 and code == code.to_lower(), "the player code is the SHA-256 of play| and the key, in lower-case hex")
	check(code != key, "so the key itself is never sent")
	var later: Node = PLAY.new()
	later.cache_path = CACHE
	check(later.player() == code, "a later run reads the same key and sends the same code")
	later.free()
	_done(p)


func test_a_report_holds_the_contracts_fields_within_their_caps(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	# 500 ticks of 9 seconds are an hour and a quarter, more than one report carries.
	for i in 500:
		p.tick((i + 1) * 9_000_000)
	for i in 60:
		p.reach("ach:test_%02d" % i)
	p.report()
	var body: Dictionary = server.bodies[0]
	var keys := body.keys()
	keys.sort()
	check(keys == FIELDS, "a report holds exactly the contract's fields (%s)" % [keys])
	check(body.game == "legionus" and body.channel == "steam", "the game is legionus, from the store's id, and the channel this copy's")
	check(body.player == p.player(), "the player is this copy's code")
	var version: String = body.version
	check(version == str(ProjectSettings.get_setting("application/config/version")) and RegEx.create_from_string("^[0-9A-Za-z.+-]{1,20}$").search(version) != null,
		"the version is the game's own, as the server accepts it (%s)" % version)
	check(body.start is bool and body.start, "the first report says the game has started")
	check(body.seconds is int and body.seconds == PLAY.MAX_SECONDS, "the time is whole seconds, capped at an hour (%s)" % body.seconds)
	check(body.focused is int and body.focused <= body.seconds, "and the focused time is never more (%s)" % body.focused)
	var sent: Array = body.milestones
	var shape := RegEx.create_from_string("^[a-z0-9][a-z0-9:_-]{0,59}$")
	check(sent.size() == PLAY.MAX_MILESTONES and sent[0] == "ach:test_00" and sent[-1] == "ach:test_49", "at most 50 milestones go, the first reached first (%d)" % sent.size())
	check(sent.all(func(m: String) -> bool: return shape.search(m) != null), "each in the form the server accepts")
	p.report()
	var next: Dictionary = server.bodies[1]
	check(not next.start and next.seconds == 0 and next.focused == 0, "once accepted, the next report starts its time again")
	check(next.milestones.size() == 10 and next.milestones[0] == "ach:test_50", "and carries the milestones that did not fit (%s)" % [next.milestones])
	_done(p)


func test_start_holds_until_a_report_is_accepted(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	for code in [0, 429, 200, 200]:
		server.code = code
		p.report()
	var starts := server.bodies.map(func(body: Dictionary) -> bool: return body.start)
	check(starts == [true, true, true, false], "start stays true through an unreachable server and a refusal, until a report is accepted (%s)" % [starts])
	_done(p)


func test_milestones_count_as_sent_only_after_a_200(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	p.reach("stage:01-first-march")
	p.reach("ach:win_germania")
	p.reach("stage:01-first-march")
	for code in [0, 400, 429]:
		server.code = code
		p.report()
	check(server.bodies.all(func(body: Dictionary) -> bool: return body.milestones == ["stage:01-first-march", "ach:win_germania"]),
		"a milestone reached twice goes once, and goes again after each report that was not accepted")
	check(_sent_in(CACHE).is_empty(), "none counts as sent until the server says 200")
	server.code = 200
	p.report()
	check(_sent_in(CACHE) == PackedStringArray(["stage:01-first-march", "ach:win_germania"]), "then both are kept in play.cfg as sent (%s)" % [_sent_in(CACHE)])
	p.reach("ach:win_germania")
	p.report()
	check(server.bodies[-1].milestones.is_empty(), "and one already sent is not kept again")
	var later: Node = PLAY.new()
	later.cache_path = CACHE
	later.allowed = func() -> bool: return true
	later.reach("ach:win_germania")
	later.reach("ach:win_gaul")
	check(later._pending == ["ach:win_gaul"], "nor in a later run, which reads play.cfg (%s)" % [later._pending])
	later.free()
	_done(p)


func test_a_computers_sleep_is_not_counted_as_play(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	p.tick(2_000_000)
	p.tick(13_000_000)
	p.tick(17_000_000)
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	p.tick(20_000_000)
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	p.tick(21_000_000)
	p.report()
	var body: Dictionary = server.bodies[0]
	check(body.seconds == 10, "a gap of 11 seconds between two frames is sleep and is left out (%d)" % body.seconds)
	check(body.focused == 7, "and the 3 seconds without the focus count as played but not as focused (%d)" % body.focused)
	_done(p)


func test_with_the_setting_off_nothing_is_sent_or_kept(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	p.tick(5_000_000)
	p.reach("ach:win_germania")
	_on = false
	p.tick(6_000_000)
	p.reach("stage:01-first-march")
	p.report()
	p.quit()
	check(server.bodies.is_empty() and _left == 1 and _waits.is_empty(), "turned off, nothing is sent, and quitting does not wait for a last report")
	_on = true
	p.tick(7_000_000)
	p.report()
	var body: Dictionary = server.bodies[0]
	check(body.seconds == 1 and body.milestones.is_empty(), "turned on again, what was waiting is gone and nothing was kept meanwhile (%s)" % [body])
	_done(p)


func test_quitting_waits_for_the_last_report_at_most_two_seconds(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var p := _stats(server)
	p.quit()
	check(server.bodies.size() == 1 and _left == 1 and _waits.is_empty(), "the last report goes as the game quits, and an answer that comes lets it quit at once")
	_done(p)
	server = FakeServer.new()
	server.hold = true
	p = _stats(server)
	p.quit()
	check(_left == 0 and _waits == [PLAY.LAST_WAIT], "with no answer yet, quitting waits, for at most %s seconds (%s)" % [PLAY.LAST_WAIT, _waits])
	_clock.timeout.emit()
	check(_left == 1, "and the game quits once they have passed with still no answer")
	server.waiting[0].call(200)
	check(_left == 1, "an answer coming after that changes nothing")
	_done(p)
	server = FakeServer.new()
	server.hold = true
	p = _stats(server)
	p.report()
	p.quit()
	check(server.bodies.size() == 1 and _left == 0 and _waits == [PLAY.LAST_WAIT], "a report already on its way is waited for, as long, rather than sent again")
	server.waiting[0].call(200)
	check(_left == 1, "and its answer lets the game quit at once")
	_done(p)


func test_the_setting_is_on_by_default_and_on_a_computers_settings(_b: Dictionary) -> void:
	check(Profile.SETTING_DEFAULTS.play_stats == true, "play stats are shared unless the player turns them off")
	check(not Profile.merge_settings({"play_stats": "no"}).has("play_stats") and Profile.merge_settings({"play_stats": false}).play_stats == false,
		"a saved setting is kept only when it is on or off")
	var kept: Dictionary = Profile.settings.duplicate(true)
	var p: Node = PLAY.new()
	check(p.allowed.call(), "the play stats follow the setting, on by default")
	var phone := Touch.phone
	Touch.phone = false
	var rows := SettingsScreen.rows()
	check(rows.find("play_stats") == rows.find("controls") + 1, "a computer's settings offer it after the keys (%s)" % [rows])
	var m := FakeMain.new()
	SettingsScreen.new(m).activate("play_stats")
	check(Profile.settings.get("play_stats") == false and not p.allowed.call() and m.applied == 1, "pressing it turns the play stats off")
	Touch.phone = true
	check(not SettingsScreen.rows().has("play_stats"), "a phone, which sends none, does not offer it")
	Touch.phone = phone
	Profile.settings = kept
	m.free()
	p.free()


func test_a_save_and_a_run_reach_the_stages_in_order(b: Dictionary) -> void:
	var stages: Array = [PLAY.FIRST_MARCH, PLAY.FIVE_MINUTES, PLAY.CHIEFTAIN]
	stages.append_array(PLAY.PROVINCES_WON.values())
	var numbers := stages.map(func(s: String) -> String: return s.substr(6, 2))
	check(stages.size() >= 5 and stages.size() <= 12 and numbers == range(1, stages.size() + 1).map(func(n: int) -> String: return "%02d" % n),
		"5 to 12 stages, numbered in order (%s)" % [stages])
	check(PLAY.PROVINCES_WON.keys() == t.content.provinces.keys(), "a province's win for each province, in the road's order")
	var chief := float(b.chieftain_at)
	check(PLAY.run_stages(10.0, chief) == [PLAY.FIRST_MARCH], "a run just begun has marched")
	check(PLAY.run_stages(300.0, chief) == [PLAY.FIRST_MARCH, PLAY.FIVE_MINUTES], "one five minutes long has gone five minutes")
	check(PLAY.run_stages(chief, chief) == [PLAY.FIRST_MARCH, PLAY.FIVE_MINUTES, PLAY.CHIEFTAIN], "and one that lasted until the chieftain came has seen him")
	check(PLAY.milestones_of(ProfileScript.defaults(), chief).is_empty(), "a new game has reached nothing")
	var save := ProfileScript.merge_saved({"achievements": ["win_germania", "Kills 1000!"], "totals": {"runs": 4},
		"records": {"germania": {"won": true, "longest": chief + 60.0}, "gaul": {"won": false, "longest": 200.0}}})
	var reached := PLAY.milestones_of(save, chief)
	check(reached == ["ach:win_germania", "ach:kills_1000_", PLAY.FIRST_MARCH, PLAY.FIVE_MINUTES, PLAY.CHIEFTAIN, PLAY.PROVINCES_WON.germania],
		"a save that won Germania has its achievements, its longest run's stages and the win (%s)" % [reached])
	var server := FakeServer.new()
	var p := _stats(server)
	p.note_save(save)
	p.note_run(400.0)
	p.report()
	check(server.bodies[0].milestones == reached, "every one of them goes with the first report, once (%s)" % [server.bodies[0].milestones])
	_done(p)


## Answers every report with `code`, keeping the bodies it was sent, or with `hold` keeps each report's answer for the test to give.
class FakeServer:
	var code := 200
	var hold := false
	var bodies: Array[Dictionary] = []
	var waiting: Array[Callable] = []

	func answer(body: Dictionary, done: Callable) -> void:
		bodies.append(body.duplicate(true))
		if hold:
			waiting.append(done)
		else:
			done.call(code)


## A timer that runs out only when the test says so.
class FakeTimer:
	signal timeout


## The parts of the game's main node the settings screen touches when a switch is pressed.
class FakeMain:
	extends Node
	var ui := Ui.new()
	var applied := 0

	func apply_settings() -> void:
		applied += 1
