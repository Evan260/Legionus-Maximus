extends Node
## A streamer's Twitch chat read as an anonymous viewer, as signals; it never connects on a phone, in the demo or with no channel set.

## A viewer's !join, once per viewer per run, named as the game shows them.
signal joined(name: String)
## Every chat message from a person, by their login name.
signal said(user: String, text: String)
## Enough viewers typed !elite together; the game answers with elite_sent() when an elite came.
signal elite_called

## Twitch chat as plain IRC over TLS.
const HOST := "irc.chat.twitch.tv"
const PORT := 6697
const RECONNECT_SECONDS := 15.0
## How long a JOIN may go unanswered before the channel counts as not there.
const JOIN_SECONDS := 10.0
const MAX_LINES := 200
const NAME_LENGTH := 14
const CHANNEL_LENGTH := 25
## Chat bots, whose messages are ignored.
const BOTS := ["nightbot", "streamelements", "streamlabs", "moobot", "fossabot", "soundalerts", "wizebot", "botrixoficial"]

## "off", "connecting", "connected", "retrying" (the connection would not open or dropped, and is made again after a pause) or "refused" (Twitch has no such channel, so it is not tried again).
var status := "off"
## Makes the connection to Twitch, which has IrcPeer's methods; the tests swap in a fake that touches no network.
var transport := func() -> Object: return IrcPeer.new()
var channel := ""

var _peer: Object = null
var _opened := false
## Whether the channel has been joined since it was set, so a later join that goes unanswered is a dropped connection and not a wrong name.
var _joined := false
var _retry := 0.0
var _waited := 0.0
## Seconds since anything last arrived on the open connection.
var _quiet := 0.0
var _enlisted := {}

## The numbers of chat votes and !elite, from the chat block in balance.json.
var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json")).chat
## Seconds on the real clock since the chat started, which !elite's window and wait are counted in.
var clock := 0.0
## The open vote's time left and full time; with no vote open it has no rows.
var vote_left := 0.0
var vote_seconds := 0.0
var _vote_rows := 0
## Each voter's row, from 0, by login.
var _ballots := {}
## When each viewer last typed !elite, by login.
var _elite_asks := {}
## The clock reading before which !elite calls nothing.
var _elite_after := 0.0
## Whether !elite is heard at all: set by the game only while a run is being played with chat votes on.
var elites_open := false


func _ready() -> void:
	set_process(false)
	var saved := clean_channel(str(Profile.setting("twitch_channel")))
	if saved != "" and not Profile.disabled:
		connect_to(saved)


## Whether this copy has chat at all: not on a phone and not in the demo.
static func available() -> bool:
	return not Touch.phone and not Game.is_demo()


## Joins `name`'s chat, leaving any other; an empty name only leaves.
func connect_to(name: String) -> void:
	stop()
	_joined = false
	channel = clean_channel(name)
	if channel == "" or not available():
		channel = ""
		return
	_open()
	set_process(true)


## Leaves the chat and stops reconnecting.
func stop() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	channel = ""
	status = "off"
	set_process(false)


## Lets everyone who has joined join again, as at the start of a run, and forgets the votes and !elite asks of the last one.
func reset_run() -> void:
	_enlisted.clear()
	close_vote()
	_elite_asks.clear()
	_elite_after = 0.0


## Opens a vote over `rows` rows for `seconds`, with a fresh tally.
func open_vote(rows: int, seconds: float) -> void:
	_vote_rows = rows
	_ballots.clear()
	vote_seconds = seconds
	vote_left = seconds


func close_vote() -> void:
	_vote_rows = 0
	_ballots.clear()
	vote_left = 0.0


func voting() -> bool:
	return _vote_rows > 0


## The votes for each row of the open vote, empty with none open.
func votes() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(_vote_rows)
	out.fill(0)
	for user in _ballots:
		out[_ballots[user]] += 1
	return out


## The row with the most votes, the lowest of a tie, or -1 with none.
static func leader(counts: PackedInt32Array) -> int:
	var best := -1
	for k in counts.size():
		if counts[k] > 0 and (best < 0 or counts[k] > counts[best]):
			best = k
	return best


## Counts `word` as `user`'s vote while a vote is open: 1 to the number of rows, with or without a ! before it; a later vote takes the place of an earlier one.
func cast_vote(user: String, word: String) -> void:
	var digits := word.trim_prefix("!")
	if _vote_rows == 0 or not digits.is_valid_int() or str(digits.to_int()) != digits:
		return
	var row := digits.to_int()
	if row >= 1 and row <= _vote_rows:
		_ballots[user] = row - 1


## Runs the open vote's time down by `dt`; when it runs out the vote closes and the row chat chose comes back, or -1 when nobody voted, as it does while the vote runs.
func count_down(dt: float) -> int:
	if _vote_rows == 0:
		return -1
	vote_left -= dt
	if vote_left > 0.0:
		return -1
	var row := leader(votes())
	close_vote()
	return row


## How many different viewers must type !elite within the window: elite_min, or elite_share of the viewers who joined this run when that is more.
func elite_need() -> int:
	return maxi(int(rules.elite_min), ceili(float(rules.elite_share) * _enlisted.size()))


## Notes a viewer's !elite and calls an elite once enough different viewers have asked within the window, unless chat is still waiting after the last; asks while the game is not being played are dropped.
func _ask_elite(user: String) -> void:
	if not elites_open or clock < _elite_after:
		return
	_elite_asks[user] = clock
	for asked in _elite_asks.keys():
		if clock - float(_elite_asks[asked]) > float(rules.elite_window):
			_elite_asks.erase(asked)
	if _elite_asks.size() >= elite_need():
		elite_called.emit()


## Starts the wait before chat can call another elite, since one has come, and forgets the asks that called it.
func elite_sent() -> void:
	_elite_asks.clear()
	_elite_after = clock + float(rules.elite_cooldown)


func _open() -> void:
	status = "connecting"
	_opened = false
	_retry = 0.0
	_waited = 0.0
	_quiet = 0.0
	_peer = transport.call()
	_peer.open(HOST, PORT)


func _process(dt: float) -> void:
	clock += dt
	_poll(dt)


func _poll(dt: float) -> void:
	if _peer == null or status == "refused":
		return
	_peer.poll()
	match _peer.get_state():
		IrcPeer.STATE_OPEN:
			if not _opened:
				_opened = true
				_greet()
			_quiet += dt
			_read()
			# Twitch pings about every five minutes, so a longer silence is a connection that died without closing.
			if _quiet >= float(rules.silent_seconds):
				_peer.close()
		IrcPeer.STATE_CLOSED:
			status = "retrying"
			# Twitch drops a quiet connection now and then, so it is made again after a pause.
			_retry += dt
			if _retry >= RECONNECT_SECONDS:
				_open()
				return
	if status == "connecting" and _peer.get_state() != IrcPeer.STATE_CLOSED:
		_waited += dt
		if _waited >= JOIN_SECONDS:
			_give_up(false)


## Closes a join that failed; a NOTICE, or a channel that never answered since it was set, is refused for good, since asking again gets the same answer.
func _give_up(notice: bool) -> void:
	status = "refused" if notice or (_opened and not _joined) else "retrying"
	_peer.close()


## Commands are asked for as well as tags, since without them Twitch sends no ROOMSTATE or NOTICE for the join.
func _greet() -> void:
	_peer.send_line("CAP REQ :twitch.tv/tags twitch.tv/commands")
	_peer.send_line("PASS SCHMOOPIIE")
	_peer.send_line("NICK justinfan%05d" % randi_range(10000, 99999))
	_peer.send_line("JOIN #" + channel)


## Reads what has arrived, at most MAX_LINES lines a frame so a busy chat cannot stall one.
func _read() -> void:
	var lines := 0
	while lines < MAX_LINES and _peer != null and _peer.get_available_line_count() > 0:
		_quiet = 0.0
		handle_line(_peer.get_line())
		lines += 1


## Acts on one line from the server.
func handle_line(line: String) -> void:
	var got := parse_line(line)
	if got.is_empty():
		return
	if got.command == "PING":
		_peer.send_line("PONG :" + str(got.text))
		return
	if got.command == "ROOMSTATE" or got.command == "NOTICE":
		if got.channel == "#" + channel and status == "connecting":
			if got.command == "ROOMSTATE":
				status = "connected"
				_joined = true
			else:
				_give_up(true)
		return
	var login := str(got.user).to_lower()
	if login in BOTS:
		return
	said.emit(login, str(got.text))
	var first := str(got.text).strip_edges().get_slice(" ", 0).to_lower()
	cast_vote(login, first)
	if first == "!elite":
		_ask_elite(login)
	if first == "!join" and bool(Profile.setting("chat_join")) and not _enlisted.has(login):
		_enlisted[login] = true
		joined.emit(clean_name(str(got.display), login))


## A line from Twitch as a dictionary for a message, a ping, a ROOMSTATE or a NOTICE, and {} for anything else.
static func parse_line(line: String) -> Dictionary:
	line = line.strip_edges()
	if line.begins_with("PING"):
		return {"command": "PING", "text": line.substr(4).strip_edges().trim_prefix(":")}
	var tags := {}
	if line.begins_with("@"):
		var space := line.find(" ")
		if space < 0:
			return {}
		for pair in line.substr(1, space - 1).split(";"):
			var eq := pair.find("=")
			if eq > 0:
				tags[pair.left(eq)] = pair.substr(eq + 1)
		line = line.substr(space + 1)
	if not line.begins_with(":"):
		return {}
	var words := line.split(" ", true, 3)
	if words.size() >= 3 and words[1] in ["ROOMSTATE", "NOTICE"]:
		return {"command": words[1], "channel": words[2], "text": words[3].trim_prefix(":") if words.size() > 3 else ""}
	# The sender, the command, the channel and then the message.
	var parts := line.split(" ", true, 3)
	if parts.size() < 4 or parts[1] != "PRIVMSG":
		return {}
	return {"command": "PRIVMSG", "user": parts[0].substr(1).get_slice("!", 0), "display": str(tags.get("display-name", "")), "text": parts[3].trim_prefix(":")}


## The name a viewer is shown by: their display name when it is plain letters, digits and underscores, else their login, cut short.
static func clean_name(display: String, login: String) -> String:
	var plain := display != ""
	for ch in display:
		if not ((ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_"):
			plain = false
			break
	var out := display if plain else login
	return out.left(NAME_LENGTH)


## A channel as Twitch writes it: lower case letters, digits and underscores, from a name, a #name or a pasted address.
static func clean_channel(text: String) -> String:
	var typed := text.strip_edges().get_slice("?", 0).trim_suffix("/")
	var out := ""
	for ch in typed.substr(typed.rfind("/") + 1).to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out.left(CHANNEL_LENGTH)
