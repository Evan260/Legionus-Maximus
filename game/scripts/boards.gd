extends Node
## The leaderboards on slowsundaygames.com: an Endless, Decimatio or daily run posts its score once it ends, and the board screen
## reads a board's top 10 and the player's own place. A board is "<province>:<endless|decimatio>:<difficulty>", or
## "daily:<YYYY-MM-DD>" for a daily run. The player is known by PlayStats' player code and named by their Steam name, or else the
## name typed in the settings. Nothing is posted on a phone, in the demo, with the boards setting off, or in a look or a test.
## It is an autoload named Boards.

## Sent once a post is answered: {rank, of}, or {error} with "offline", "name" (no name to post under) or "refused" (a rude name).
signal posted(result: Dictionary)
## Sent once a board is read: the server's {top, you, of}, or {error: "offline"}.
signal fetched(board: String, data: Dictionary)

const NAME_MIN := 3
const NAME_MAX := 16
## The longest run the server takes, in seconds.
const MAX_SECONDS := 21600
const REQUEST_SECONDS := 10.0
const ENDPOINT := "scores.php"

## The server's address, ending in a slash.
var base_url := PlayStats.url()
## Sends one request and answers done(status, answer), status 0 when the server cannot be reached: a GET of `query` when `body`
## is empty, else a POST of it; the tests and the looks swap in a fake.
var send: Callable = _request
var player := func() -> String: return PlayStats.player()
var channel := func() -> String: return PlayStats.channel()
## The player's Steam name as Steam gives it, "" without Steam.
var persona := func() -> String: return Steamworks.persona_name()
## What the last finished run's post came to, as `posted` sends it, or {} when it posted nothing.
var result := {}
## Whether that post waits for its answer.
var posting := false
## Whether a refused name is still to be told on the name page, which says it once.
var refusal_unseen := false
## The last run's post waiting for a name, sent once one is set.
var _unnamed := {}


func _ready() -> void:
	# A look or a test plays runs and reads boards freely, so none of it reaches the server or the player's code.
	if Profile.disabled:
		send = func(_query: String, _body: Dictionary, done: Callable) -> void: done.call(0, {})
		player = func() -> String: return "0".repeat(64)


## This game's id on the server, the same as its store's.
static func game_id() -> String:
	return str(ProjectSettings.get_setting("slowsunday/store_game", ""))


## Whether this copy has leaderboards at all: not on a phone and not in the demo.
static func available() -> bool:
	return not Touch.phone and not Game.is_demo()


static func board_id(province: String, mode: String, difficulty: String, daily_date := "") -> String:
	if daily_date != "":
		return "daily:" + daily_date
	return "%s:%s:%s" % [province, mode, difficulty]


## The board a run posts to, or "" for a campaign run, which posts nothing. Endless with Decimatio is the harder Endless.
static func board_of(sim: Sim) -> String:
	if sim.daily_date != "":
		return board_id("", "", "", sim.daily_date)
	if sim.endless:
		return board_id(sim.province, "endless", sim.difficulty)
	if sim.decimatio:
		return board_id(sim.province, "decimatio", sim.difficulty)
	return ""


## Today's daily board, by the date in UTC, so every player shares it.
static func today() -> String:
	return board_id("", "", "", Time.get_date_string_from_system(true))


## A name as the boards take it: letters, digits and underscores, each space an underscore, at most NAME_MAX; "" when fewer than NAME_MIN are left.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		out += name_char(ch)
	out = out.left(NAME_MAX)
	return out if out.length() >= NAME_MIN else ""


## A letter as a name keeps it: a plain letter, digit or underscore as it is, a space as an underscore, anything else not at all.
static func name_char(ch: String) -> String:
	if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_":
		return ch
	return "_" if ch == " " else ""


## The player's Steam name made fit for the boards, or "" without Steam, when too little of it is left or once it was refused.
func steam_name() -> String:
	var clean := clean_name(str(persona.call()))
	return "" if clean == str(Profile.setting("board_refused")) else clean


## The name the player posts under: their Steam name, else the one typed in the settings, else "".
func player_name() -> String:
	var steam := steam_name()
	return steam if steam != "" else clean_name(str(Profile.setting("board_name")))


## What a post of the run to `board` holds, all but the name; the seconds are rounded up, so kills in the first second keep the server's limit per second.
static func body_of(sim: Sim, board: String) -> Dictionary:
	return {"game": game_id(), "board": board, "score": sim.score(), "kills": sim.kills,
		"seconds": mini(ceili(sim.time), MAX_SECONDS), "vows": sim.vows.duplicate(),
		"version": str(ProjectSettings.get_setting("application/config/version", ""))}


## Posts a finished run's score to its board, once, unless the run or this copy has none; a run with no name to post under waits for one.
func post(sim: Sim) -> void:
	result = {}
	posting = false
	refusal_unseen = false
	_unnamed = {}
	var board := board_of(sim)
	if board == "" or not available() or not bool(Profile.setting("boards")):
		return
	var body := body_of(sim, board)
	body["player"] = player.call()
	body["channel"] = channel.call()
	if player_name() == "":
		_unnamed = body
		_answered({"error": "name"})
		return
	_send(body, player_name())


## Keeps the name typed in the settings, and posts the last run under it when that waited for a name.
func keep_name(typed: String) -> void:
	Profile.settings.board_name = clean_name(typed)
	Profile.save_settings()
	refusal_unseen = false
	if not _unnamed.is_empty() and player_name() != "":
		var body := _unnamed
		_unnamed = {}
		_send(body, player_name())


func _send(body: Dictionary, who: String) -> void:
	body["name"] = who
	posting = true
	send.call("", body, func(code: int, answer: Dictionary) -> void:
		posting = false
		var got := post_result(code, answer)
		if got.get("error", "") == "refused":
			refusal_unseen = true
			_refuse(who, body)
		_answered(got))


## Whether the name page should say the last name was refused, which it says only once.
func take_refusal() -> bool:
	var unseen := refusal_unseen
	refusal_unseen = false
	return unseen


## A post's answer as `posted` sends it.
static func post_result(code: int, answer: Dictionary) -> Dictionary:
	if code == 200 and answer.has("rank") and answer.has("of"):
		return {"rank": int(answer.rank), "of": int(answer.of)}
	if code == 400 and str(answer.get("error", "")) == "NAME_REFUSED":
		return {"error": "refused"}
	return {"error": "offline"}


## Drops a refused name, a typed one cleared and a Steam one noted in the settings for good, and keeps the run to post under the next.
func _refuse(who: String, body: Dictionary) -> void:
	if who == steam_name():
		Profile.settings.board_refused = who
	else:
		Profile.settings.board_name = ""
	Profile.save_settings()
	body.erase("name")
	_unnamed = body


func _answered(got: Dictionary) -> void:
	result = got
	posted.emit(got)


## Reads a board's top 10 and the player's place on it, answered through `fetched`.
func fetch(board: String) -> void:
	var query := "game=%s&board=%s&player=%s" % [game_id(), board.uri_encode(), player.call()]
	send.call(query, {}, func(code: int, answer: Dictionary) -> void:
		fetched.emit(board, answer if code == 200 and answer.get("top") is Array else {"error": "offline"}))


func _request(query: String, body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	http.request_completed.connect(func(result_code: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
		http.queue_free()
		var answer: Variant = JSON.parse_string(data.get_string_from_utf8())
		done.call(code if result_code == HTTPRequest.RESULT_SUCCESS else 0, answer if answer is Dictionary else {}))
	var url := base_url + ENDPOINT + ("?" + query if query != "" else "")
	var method := HTTPClient.METHOD_GET if body.is_empty() else HTTPClient.METHOD_POST
	if http.request(url, ["Content-Type: application/json"], method, "" if body.is_empty() else JSON.stringify(body)) != OK:
		http.queue_free()
		done.call(0, {})
