extends RefCounted
## The leaderboards, all through a fake server that opens no connection; run_tests.gd runs these and counts their checks.

const BOARDS := preload("res://scripts/boards.gd")
const FIELDS := ["board", "channel", "game", "kills", "name", "player", "score", "seconds", "version", "vows"]
const PLAYER := "ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12ab12"

## The file of tests that runs these, for its checks.
var t: Object


func _init(runner: Object) -> void:
	t = runner


func check(ok: bool, what: String) -> void:
	t.check(ok, what)


## Leaderboards that hand every request to `server` and know the player by PLAYER, with no Steam name unless `persona` is given.
func _boards(server: FakeServer, persona := "") -> Node:
	var b: Node = BOARDS.new()
	b.send = server.answer
	b.player = func() -> String: return PLAYER
	b.channel = func() -> String: return "steam"
	b.persona = func() -> String: return persona
	return b


func _sim(balance: Dictionary, options: Dictionary) -> Sim:
	return Sim.new(balance, t.content, options)


## Runs `test` with the leaderboard settings set to `name` and `on`, putting the player's own back afterwards.
func _with_settings(name: String, on: bool, test: Callable) -> void:
	var was_name := str(Profile.setting("board_name"))
	var was_on := bool(Profile.setting("boards"))
	var was_refused := str(Profile.setting("board_refused"))
	Profile.settings.board_name = name
	Profile.settings.boards = on
	Profile.settings.board_refused = ""
	test.call()
	Profile.settings.board_name = was_name
	Profile.settings.boards = was_on
	Profile.settings.board_refused = was_refused


func test_boards_ids_name_the_province_mode_difficulty_or_day(balance: Dictionary) -> void:
	check(BOARDS.board_id("gaul", "endless", "hard") == "gaul:endless:hard", "a province's board is province:mode:difficulty")
	check(BOARDS.board_id("gaul", "endless", "hard", "2026-12-22") == "daily:2026-12-22", "a daily run's board is its day")
	check(BOARDS.board_of(_sim(balance, {"province": "gaul", "difficulty": "hard"})) == "", "a campaign run has no board")
	check(BOARDS.board_of(_sim(balance, {"province": "gaul", "difficulty": "easy", "endless": true})) == "gaul:endless:easy", "an Endless run posts to its board")
	check(BOARDS.board_of(_sim(balance, {"decimatio": true})) == "germania:decimatio:medium", "a Decimatio run posts to its board")
	check(BOARDS.board_of(_sim(balance, {"endless": true, "decimatio": true})) == "germania:endless:medium", "Endless with Decimatio goes on the Endless board")
	check(BOARDS.board_of(_sim(balance, {"endless": true, "daily_date": "2026-12-22"})) == "daily:2026-12-22", "a daily run posts to the day's board")


func test_boards_post_sends_the_run_and_reads_the_rank(balance: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply = [200, {"ok": true, "rank": 12, "of": 340, "best": 500}]
	var b := _boards(server)
	var heard: Array = []
	b.posted.connect(func(result: Dictionary) -> void: heard.append(result))
	var sim := _sim(balance, {"province": "gaul", "difficulty": "hard", "endless": true})
	sim.kills = 412
	sim.time = 754.3
	sim.swear("iron")
	sim.swear("haste")
	_with_settings("Ann_9", true, func() -> void: b.post(sim))
	check(server.calls.size() == 1, "one request is sent")
	var body: Dictionary = server.calls[0].body
	var keys := body.keys()
	keys.sort()
	check(keys == FIELDS, "the body has the server's fields (%s)" % [keys])
	check(server.calls[0].query == "", "a post has no query")
	check(body.game == "legionus" and body.player == PLAYER and body.name == "Ann_9" and body.board == "gaul:endless:hard" and body.channel == "steam", "it names the game, player, board and channel (%s)" % [body])
	check(body.score == sim.score() and body.score > body.kills and body.kills == 412 and body.seconds == 755, "the vowed score, the kills and the seconds rounded up (%s)" % [body])
	check(body.vows == ["iron", "haste"] and body.version == str(ProjectSettings.get_setting("application/config/version")), "the vows and the version (%s)" % [body])
	check(heard == [{"rank": 12, "of": 340}] and b.result == {"rank": 12, "of": 340} and not b.posting, "the answer is the rank (%s)" % [heard])
	b.free()


func test_boards_daily_run_posts_to_the_days_board(balance: Dictionary) -> void:
	var m: Node = load("res://scripts/main.gd").new()
	m.balance = balance
	m.content = t.content
	m.run_setup.daily = "2026-12-22"
	var sim := _sim(balance, m._run_options())
	m.free()
	sim.kills = 120
	sim.time = 300.0
	var server := FakeServer.new()
	server.reply = [200, {"ok": true, "rank": 1, "of": 1, "best": 1}]
	var b := _boards(server)
	_with_settings("Ann_9", true, func() -> void: b.post(sim))
	var day := Game.daily_setup("2026-12-22", t.content, balance)
	check(server.calls.size() == 1 and server.calls[0].body.board == "daily:2026-12-22", "a daily run posts to the day's board (%s)" % [server.calls])
	check(server.calls[0].body.vows == [day.vow] and server.calls[0].body.score == sim.score() and sim.score() > sim.kills, "with the day's vow in its score")
	b.free()


func test_boards_offline_or_refused_shape_is_unavailable(balance: Dictionary) -> void:
	for reply in [[0, {}], [429, {"error": "RATE_LIMITED"}], [400, {"error": "BAD_REQUEST"}], [200, {}]]:
		var server := FakeServer.new()
		server.reply = reply
		var b := _boards(server)
		_with_settings("Ann_9", true, func() -> void: b.post(_sim(balance, {"endless": true})))
		check(b.result == {"error": "offline"}, "an answer of %s is the leaderboard unavailable (%s)" % [reply, b.result])
		b.free()


func test_boards_name_refused_clears_it_and_a_new_name_posts_again(balance: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply = [400, {"error": "NAME_REFUSED", "message": "Choose another name."}]
	var b := _boards(server)
	var after := {}
	_with_settings("Rude_Name", true, func() -> void:
		b.post(_sim(balance, {"endless": true}))
		after.result = b.result
		after.name = str(Profile.setting("board_name"))
		server.reply = [200, {"ok": true, "rank": 3, "of": 9, "best": 1}]
		b.keep_name("Kind Name")
		after.saved = str(Profile.setting("board_name")))
	check(after.result == {"error": "refused"} and after.name == "", "a refused name is cleared (%s)" % [after])
	check(after.saved == "Kind_Name" and server.calls.size() == 2 and server.calls[1].body.name == "Kind_Name", "the new name is kept and the run is posted with it")
	check(b.result == {"rank": 3, "of": 9}, "and the board answers with the rank")
	_with_settings("", true, func() -> void: b.keep_name("Other"))
	check(server.calls.size() == 2, "a later name does not post the run again")
	b.free()


func test_boards_name_page_says_a_refusal_once(balance: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply = [400, {"error": "NAME_REFUSED"}]
	var b := _boards(server)
	var seen := {}
	_with_settings("Rude_Name", true, func() -> void:
		b.post(_sim(balance, {"endless": true}))
		seen.first = b.take_refusal()
		seen.again = b.take_refusal()
		b.post(_sim(balance, {"endless": true}))
		server.reply = [200, {"ok": true, "rank": 3, "of": 9, "best": 1}]
		Profile.settings.board_name = "Kind_Name"
		b.post(_sim(balance, {"endless": true}))
		seen.after_good_post = b.take_refusal()
		server.reply = [400, {"error": "NAME_REFUSED"}]
		Profile.settings.board_name = "Rude_Name"
		b.post(_sim(balance, {"endless": true}))
		server.reply = [200, {"ok": true, "rank": 3, "of": 9, "best": 1}]
		b.keep_name("Kind Name")
		seen.after_new_name = b.take_refusal())
	check(seen.first and not seen.again, "the name page opened after a refused post says so, and only once (%s)" % [seen])
	check(not seen.after_good_post, "a later post that goes through leaves nothing to say")
	check(not seen.after_new_name, "a new name clears it")
	b.free()


func test_boards_refused_steam_name_falls_back_to_the_typed_one(balance: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply = [400, {"error": "NAME_REFUSED"}]
	var b := _boards(server, "Rude Name")
	_with_settings("", true, func() -> void:
		b.post(_sim(balance, {"endless": true}))
		check(server.calls[0].body.name == "Rude_Name" and b.player_name() == "", "the Steam name, once refused, is not used again")
		check(Profile.setting("board_refused") == "Rude_Name", "the refusal is kept in the settings, so a new launch does not try it again")
		var later := _boards(server, "Rude Name")
		check(later.player_name() == "", "a fresh start still leaves the refused Steam name out")
		Profile.settings.board_name = "Typed"
		check(later.player_name() == "Typed", "and the typed name takes its place")
		later.persona = func() -> String: return "New Name"
		check(later.player_name() == "New_Name", "a changed Steam name is tried again")
		later.free())
	b.free()
	check(Profile.settings_of(Profile.merge_settings({"board_refused": 3})).board_refused == "", "a saved refusal that is not text is dropped")


func test_boards_post_nothing_on_the_demo_a_phone_with_it_off_or_without_a_name(balance: Dictionary) -> void:
	var server := FakeServer.new()
	var b := _boards(server)
	var heard: Array = []
	b.posted.connect(func(result: Dictionary) -> void: heard.append(result))
	var endless := _sim(balance, {"endless": true})
	_with_settings("Ann_9", true, func() -> void:
		Game.demo_forced = true
		b.post(endless)
		Game.demo_forced = false
		var phone := Touch.phone
		Touch.phone = true
		b.post(endless)
		Touch.phone = phone
		b.post(_sim(balance, {})))
	check(server.calls.is_empty() and heard.is_empty() and b.result.is_empty(), "the demo, a phone and a campaign run post nothing and say nothing")
	_with_settings("Ann_9", false, func() -> void: b.post(endless))
	check(server.calls.is_empty() and b.result.is_empty(), "nothing is posted with the setting off")
	_with_settings("", true, func() -> void: b.post(endless))
	check(server.calls.is_empty() and heard == [{"error": "name"}] and b.result == {"error": "name"}, "with no name nothing is sent and the summary asks for one")
	b.free()


func test_boards_clean_steam_names_and_typed_names(_balance: Dictionary) -> void:
	check(BOARDS.clean_name("Marcus Aurelius 🦅") == "Marcus_Aurelius_", "spaces become underscores and an emoji is dropped (%s)" % BOARDS.clean_name("Marcus Aurelius 🦅"))
	check(BOARDS.clean_name("  Ann  ") == "Ann", "spaces round a name are dropped")
	check(BOARDS.clean_name("Žofie Dvořáková") == "ofie_Dvokov", "letters with marks are dropped (%s)" % BOARDS.clean_name("Žofie Dvořáková"))
	check(BOARDS.clean_name("Zoë") == "" and BOARDS.clean_name("李小龍") == "", "fewer than 3 letters left is no name")
	check(BOARDS.clean_name("A".repeat(30)) == "A".repeat(16), "a long name is cut to 16")
	var plain := RegEx.create_from_string("^[A-Za-z0-9_]{3,16}$")
	for persona in ["Marcus Aurelius 🦅", "xX__Legion__Xx!!", "Gaius Julius Caesar Augustus", "M. A. R."]:
		var clean := BOARDS.clean_name(persona)
		check(clean == "" or plain.search(clean) != null, "%s cleans to a name the server takes (%s)" % [persona, clean])
	var server := FakeServer.new()
	var b := _boards(server, "李")
	_with_settings("Typed_1", true, func() -> void: check(b.player_name() == "Typed_1", "a Steam name with too few plain letters falls back to the typed one"))
	b.persona = func() -> String: return "Gaius Julius"
	_with_settings("Typed_1", true, func() -> void: check(b.player_name() == "Gaius_Julius", "a usable Steam name comes first"))
	b.free()


func test_boards_clamp_seconds_and_keep_kills_within_the_seconds(balance: Dictionary) -> void:
	var sim := _sim(balance, {"endless": true})
	sim.time = 30000.0
	check(BOARDS.body_of(sim, "x").seconds == BOARDS.MAX_SECONDS, "a run past six hours posts the server's limit")
	sim.time = 0.4
	sim.kills = 1
	var early := BOARDS.body_of(sim, "x")
	check(early.seconds == 1 and early.kills <= 40 * early.seconds, "a kill in the first second still keeps 40 kills a second (%s)" % [early])


func test_boards_score_never_passes_four_a_kill(balance: Dictionary) -> void:
	var sim := _sim(balance, {"endless": true})
	for id in balance.vows.list:
		sim.swear(id)
	sim.kills = 1000
	check(sim.vows.size() == balance.vows.list.size(), "every vow is sworn")
	check(sim.score() <= 4 * sim.kills, "every vow sworn scores %d for 1000 kills, within the server's 4 a kill" % sim.score())


func test_boards_fetch_asks_for_the_board_and_reads_it(_balance: Dictionary) -> void:
	var server := FakeServer.new()
	var answer := {"top": [{"rank": 1, "name": "Ann", "score": 900, "kills": 800, "seconds": 1200}], "you": null, "of": 1}
	server.reply = [200, answer]
	var b := _boards(server)
	var heard: Array = []
	b.fetched.connect(func(board: String, data: Dictionary) -> void: heard.append([board, data]))
	b.fetch("daily:2026-12-22")
	check(server.calls.size() == 1 and server.calls[0].body.is_empty(), "a fetch sends no body")
	check(server.calls[0].query == "game=legionus&board=daily%3A2026-12-22&player=" + PLAYER, "it asks for the game, the board and the player (%s)" % server.calls[0].query)
	check(heard.size() == 1 and heard[0][0] == "daily:2026-12-22" and heard[0][1] == answer, "the board comes back as the server sent it")
	server.reply = [0, {}]
	b.fetch("gaul:endless:hard")
	check(heard[1] == ["gaul:endless:hard", {"error": "offline"}], "no answer is the leaderboard unavailable")
	b.free()


func test_board_screen_message_says_what_stands_in_for_the_rows(_balance: Dictionary) -> void:
	check(BoardScreen.message({}) == "Loading…", "a board on its way is loading")
	check(BoardScreen.message({"error": "offline"}) == "Leaderboard unavailable", "no answer is unavailable")
	check(BoardScreen.message({"top": [], "you": null, "of": 0}) == "No scores yet", "an empty board says so")
	check(BoardScreen.message({"top": [_row(1, "Ann", 900)], "you": null, "of": 1}) == "", "a board with rows shows them")


func test_board_screen_marks_the_players_own_row_even_on_a_tie(_balance: Dictionary) -> void:
	var tied := {"top": [_row(1, "Ann", 900), _row(2, "Bob", 500), _row(2, "Me_1", 500), _row(4, "Cat", 400)], "you": {"rank": 2, "score": 500}, "of": 4}
	check(not BoardScreen.is_mine(tied.top[1], tied.you, "Me_1") and BoardScreen.is_mine(tied.top[2], tied.you, "Me_1"), "a tie inside the top 10 marks only the row with the player's name")
	check(BoardScreen.own_row(tied, "Me_1").is_empty(), "and adds no row below")
	var top: Array = []
	for k in 9:
		top.append(_row(k + 1, "P%d" % k, 1000 - k))
	top.append(_row(10, "Edge", 500))
	var cut := {"top": top, "you": {"rank": 10, "score": 500}, "of": 30}
	check(not BoardScreen.is_mine(top[9], cut.you, "Me_1"), "a tie at 10th place does not mark the other player's row")
	check(BoardScreen.own_row(cut, "Me_1") == cut.you, "and puts the player's own below the top 10")
	var below := {"top": top, "you": {"rank": 25, "score": 120}, "of": 30}
	check(BoardScreen.own_row(below, "Me_1") == below.you, "a player outside the top 10 is shown below it")
	check(BoardScreen.own_row({"top": top, "you": null, "of": 30}, "Me_1").is_empty(), "a player not on the board gets no row")


func _row(rank: int, name: String, score: int) -> Dictionary:
	return {"rank": rank, "name": name, "score": score, "kills": score, "seconds": 600}


func test_boards_summary_line_follows_the_post(_balance: Dictionary) -> void:
	check(SummaryScreen.board_words(false, {}) == PackedStringArray(["", ""]), "a run that posted nothing shows nothing")
	check(SummaryScreen.board_words(true, {}) == PackedStringArray(["Loading…", ""]), "a post on its way says so")
	check(SummaryScreen.board_words(false, {"rank": 12, "of": 340}) == PackedStringArray(["Rank 12 of 340", ""]), "a rank is shown")
	check(SummaryScreen.board_words(false, {"error": "offline"}) == PackedStringArray(["Leaderboard unavailable", ""]), "no answer is said")
	check(SummaryScreen.board_words(false, {"error": "name"}) == PackedStringArray(["", "Set a name to join the leaderboard"]), "no name offers to set one")
	check(SummaryScreen.board_words(false, {"error": "refused"}) == PackedStringArray(["That name is not allowed", "Set a name to join the leaderboard"]), "a refused name says so and offers another")


func test_boards_name_box_takes_only_what_a_name_holds(_balance: Dictionary) -> void:
	var box := NameBox.new("", func(_n: String) -> void: pass, func() -> void: pass)
	box.add("Bob Smith!é")
	check(box.typed == "Bob_Smith", "letters, digits and underscores are kept and a space is an underscore (%s)" % box.typed)
	box.add("_and_more_letters")
	check(box.typed.length() == 16, "at most 16 are kept")
	box.typed = "Bo"
	check(not box.can_keep(), "2 letters are too few")
	box.add("b")
	check(box.can_keep(), "3 are enough")


func test_boards_settings_rows_are_on_the_stream_page_for_computers_only(_balance: Dictionary) -> void:
	check(SettingsScreen.board_rows() == ["board_name", "boards"], "a computer's Stream page has the leaderboard name and switch")
	check(not SettingsScreen.rows().has("board_name") and not SettingsScreen.rows().has("boards"), "the main page keeps its rows")
	Game.demo_forced = true
	check(SettingsScreen.board_rows().is_empty(), "the demo's do not")
	Game.demo_forced = false
	var phone := Touch.phone
	Touch.phone = true
	check(SettingsScreen.board_rows().is_empty(), "a phone's do not")
	Touch.phone = phone


## A server that answers every request at once with `reply`, [status, answer], and keeps each request as {query, body}.
class FakeServer:
	var reply: Array = [0, {}]
	var calls: Array = []

	func answer(query: String, body: Dictionary, done: Callable) -> void:
		calls.append({"query": query, "body": body.duplicate(true)})
		done.call(reply[0], reply[1])
