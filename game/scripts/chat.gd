extends Node
## A streamer's Twitch chat, read without logging in: it joins the channel's chat as an anonymous viewer over Twitch's IRC
## websocket and turns what viewers type into signals. A phone and the demo never connect, and nothing connects until a
## channel is set. It is an autoload named Chat.

## A viewer's !join, once per viewer per run, named as the game shows them.
signal joined(name: String)
## Every chat message from a person, by their login name.
signal said(user: String, text: String)

const URL := "wss://irc-ws.chat.twitch.tv:443"
const RECONNECT_SECONDS := 15.0
## How long a JOIN may go unanswered before the channel counts as not there.
const JOIN_SECONDS := 10.0
const MAX_LINES := 200
const NAME_LENGTH := 14
const CHANNEL_LENGTH := 25
## Chat bots, whose messages are ignored.
const BOTS := ["nightbot", "streamelements", "streamlabs", "moobot", "fossabot", "soundalerts", "wizebot", "botrixoficial"]

## "off", "connecting", "connected" or "failed".
var status := "off"
## Makes the connection to Twitch, which has WebSocketPeer's methods; the tests swap in a fake that touches no network.
var transport := func() -> Object: return WebSocketPeer.new()
var channel := ""

var _peer: Object = null
var _opened := false
var _retry := 0.0
var _waited := 0.0
## Whether Twitch refused the channel, which is not retried since asking again gets the same answer.
var _refused := false
var _enlisted := {}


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


## Lets everyone who has joined join again, as at the start of a run.
func reset_run() -> void:
	_enlisted.clear()


func _open() -> void:
	status = "connecting"
	_opened = false
	_refused = false
	_retry = 0.0
	_waited = 0.0
	_peer = transport.call()
	_peer.connect_to_url(URL)


func _process(dt: float) -> void:
	_poll(dt)


func _poll(dt: float) -> void:
	if _peer == null or _refused:
		return
	_peer.poll()
	match _peer.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _opened:
				_opened = true
				_greet()
			_read()
			if status == "connecting" and not _refused:
				_waited += dt
				if _waited >= JOIN_SECONDS:
					_refuse()
		WebSocketPeer.STATE_CLOSED:
			if status != "failed":
				status = "connecting" if _opened else "failed"
			# Twitch drops a quiet connection now and then, so it is made again after a pause.
			_retry += dt
			if _retry >= RECONNECT_SECONDS:
				_open()


## Gives up on a channel Twitch will not let chat join, and leaves it.
func _refuse() -> void:
	_refused = true
	status = "failed"
	_peer.close()


func _greet() -> void:
	_peer.send_text("CAP REQ :twitch.tv/tags")
	_peer.send_text("PASS SCHMOOPIIE")
	_peer.send_text("NICK justinfan%05d" % randi_range(10000, 99999))
	_peer.send_text("JOIN #" + channel)


## Reads what has arrived, at most MAX_LINES lines a frame so a busy chat cannot stall one.
func _read() -> void:
	var lines := 0
	while lines < MAX_LINES and _peer.get_available_packet_count() > 0:
		for line in _peer.get_packet().get_string_from_utf8().split("\n", false):
			handle_line(line)
			lines += 1


## Acts on one line from the server.
func handle_line(line: String) -> void:
	var got := parse_line(line)
	if got.is_empty():
		return
	if got.command == "PING":
		_peer.send_text("PONG :" + str(got.text))
		return
	if got.command == "ROOMSTATE" or got.command == "NOTICE":
		if got.channel == "#" + channel and status == "connecting":
			if got.command == "ROOMSTATE":
				status = "connected"
			else:
				_refuse()
		return
	var login := str(got.user).to_lower()
	if login in BOTS:
		return
	said.emit(login, str(got.text))
	var first := str(got.text).strip_edges().get_slice(" ", 0).to_lower()
	if first == "!join" and bool(Profile.setting("chat_join")) and not _enlisted.has(login):
		_enlisted[login] = true
		joined.emit(clean_name(str(got.display), login))


## A line from Twitch as {"command", "user", "display", "text"} for a message, {"command": "PING", "text"} for a ping, and {} for anything else.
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
	var plain := RegEx.create_from_string("^[A-Za-z0-9_]+$")
	var out := display if plain.search(display) != null else login
	return out.left(NAME_LENGTH)


## A channel as Twitch writes it: lower case letters, digits and underscores, from a name, a #name or a pasted address.
static func clean_channel(text: String) -> String:
	var typed := text.strip_edges().get_slice("?", 0).trim_suffix("/")
	var out := ""
	for ch in typed.substr(typed.rfind("/") + 1).to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out.left(CHANNEL_LENGTH)
