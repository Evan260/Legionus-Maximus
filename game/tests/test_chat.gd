extends RefCounted
## The Twitch chat, all through a fake connection that opens no socket; run_tests.gd runs these and counts their checks.

const CHAT := preload("res://scripts/chat.gd")

## The file of tests that runs these, for its checks.
var t: Object


func _init(runner: Object) -> void:
	t = runner


func check(ok: bool, what: String) -> void:
	t.check(ok, what)


## A chat whose connections are fakes, collected in `made`.
func _chat(made: Array) -> Node:
	var chat: Node = CHAT.new()
	chat.transport = func() -> Object:
		var peer := FakePeer.new()
		made.append(peer)
		return peer
	return chat


func _said(user: String, text: String, display := "") -> String:
	return "@badge-info=;display-name=%s;id=1 :%s!%s@%s.tmi.twitch.tv PRIVMSG #chan :%s" % [display, user, user, user, text]


func test_chat_reads_messages_and_pings(_balance: Dictionary) -> void:
	var got := CHAT.parse_line(_said("ann", "hello there", "Ann_9"))
	check(got.command == "PRIVMSG" and got.user == "ann" and got.display == "Ann_9" and got.text == "hello there", "a message with tags is read (%s)" % [got])
	var ping := CHAT.parse_line("PING :tmi.twitch.tv\r\n")
	check(ping.command == "PING" and ping.text == "tmi.twitch.tv", "a ping is read (%s)" % [ping])
	check(CHAT.parse_line(":tmi.twitch.tv 001 justinfan1 :Welcome").is_empty(), "other lines are left out")


func test_chat_names_viewers_plainly(_balance: Dictionary) -> void:
	check(CHAT.clean_name("Ann_9", "ann") == "Ann_9", "a plain display name is kept")
	check(CHAT.clean_name("😀Ann", "ann") == "ann", "an emoji display name falls back to the login")
	check(CHAT.clean_name("A".repeat(25), "ann") == "A".repeat(14), "a long name is cut to 14")
	check(CHAT.clean_name("", "bob") == "bob", "no display name uses the login")
	check(CHAT.clean_channel("#Some_Channel") == "some_channel" and CHAT.clean_channel("https://www.twitch.tv/SomeOne/") == "someone", "a channel is written as Twitch does")


func test_chat_ignores_bots_and_joins_once(_balance: Dictionary) -> void:
	var chat := _chat([])
	var joins: Array = []
	var says: Array = []
	chat.joined.connect(func(name: String) -> void: joins.append(name))
	chat.said.connect(func(user: String, text: String) -> void: says.append([user, text]))
	chat.handle_line(_said("nightbot", "!join", "Nightbot"))
	check(joins.is_empty() and says.is_empty(), "a bot's message is ignored")
	chat.handle_line(_said("ann", "!join", "Ann_9"))
	chat.handle_line(_said("ann", "!JOIN please", "Ann_9"))
	check(joins == ["Ann_9"], "!join twice from one viewer joins once (%s)" % [joins])
	check(says.size() == 2 and says[0] == ["ann", "!join"], "every message is said")
	chat.reset_run()
	chat.handle_line(_said("ann", "!join", "Ann_9"))
	check(joins.size() == 2, "a new run lets the viewer join again")
	var was := bool(Profile.setting("chat_join"))
	Profile.settings.chat_join = false
	chat.handle_line(_said("bob", "!join", "Bob"))
	Profile.settings.chat_join = was
	check(joins.size() == 2, "nobody joins while the setting is off")
	chat.free()


func test_chat_connects_greets_and_answers_pings(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("#Some_Channel")
	check(chat.status == "connecting" and made.size() == 1 and made[0].host == "irc.chat.twitch.tv" and made[0].port == 6697, "it starts connecting to Twitch")
	made[0].state = IrcPeer.STATE_OPEN
	made[0].incoming.append("PING :tmi.twitch.tv\r\n")
	chat._poll(0.1)
	check(chat.status == "connecting", "an open socket is not yet a joined room")
	made[0].incoming.append(":tmi.twitch.tv ROOMSTATE #some_channel")
	chat._poll(0.1)
	check(chat.status == "connected" and made[0].sent.has("JOIN #some_channel") and made[0].sent.has("PASS SCHMOOPIIE") and made[0].sent.has("CAP REQ :twitch.tv/tags twitch.tv/commands"), "it joins the lower case channel (%s)" % [made[0].sent])
	check(made[0].sent.has("PONG :tmi.twitch.tv"), "it answers the ping")
	chat.stop()
	check(chat.status == "off" and made[0].closed, "stopping leaves the chat")
	chat.free()


func test_chat_fails_when_the_room_does_not_answer_or_refuses(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("typo")
	made[0].state = IrcPeer.STATE_OPEN
	chat._poll(9.0)
	check(chat.status == "connecting", "it waits for the room")
	chat._poll(1.5)
	check(chat.status == "refused" and made[0].closed, "no ROOMSTATE in 10 seconds for a channel never joined refuses it and closes")
	chat._poll(CHAT.RECONNECT_SECONDS + 1.0)
	check(made.size() == 1 and chat.status == "refused", "a channel that refuses is not retried")
	chat.connect_to("other")
	check(made.size() == 2 and chat.status == "connecting", "a new channel starts over")
	made[1].state = IrcPeer.STATE_OPEN
	chat._poll(0.1)
	made[1].incoming.append("@msg-id=msg_channel_suspended :tmi.twitch.tv NOTICE #other :This channel has been suspended.")
	chat._poll(0.1)
	check(chat.status == "refused" and made[1].closed, "a NOTICE for the channel refuses it")
	var got := CHAT.parse_line(":tmi.twitch.tv ROOMSTATE #other")
	check(got.command == "ROOMSTATE" and got.channel == "#other", "ROOMSTATE is read with its channel (%s)" % [got])
	chat.free()


func test_chat_fails_a_handshake_that_hangs_and_tries_again(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("someone")
	chat._poll(10.5)
	check(chat.status == "retrying" and made[0].closed, "a socket that never opens is closed after 10 seconds to retry")
	chat._poll(15.5)
	check(made.size() == 2 and chat.status == "connecting", "and is tried again after 15 more")
	chat.free()


func test_chat_does_not_connect_without_a_channel_or_where_it_has_none(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("")
	check(made.is_empty() and chat.status == "off", "no channel, no connection")
	Game.demo_forced = true
	chat.connect_to("someone")
	Game.demo_forced = false
	check(made.is_empty() and chat.status == "off", "the demo never connects")
	chat.free()


func test_chat_reads_at_most_200_lines_a_frame(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	var says: Array = []
	chat.said.connect(func(user: String, _text: String) -> void: says.append(user))
	chat.connect_to("someone")
	made[0].state = IrcPeer.STATE_OPEN
	for i in 250:
		made[0].incoming.append(_said("viewer", "hi"))
	chat._poll(0.1)
	check(says.size() == 200, "a frame reads 200 lines (%d)" % says.size())
	chat._poll(0.1)
	check(says.size() == 250, "the next frame reads the rest")
	chat.free()


func test_chat_reconnects_fifteen_seconds_after_a_close(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("someone")
	made[0].state = IrcPeer.STATE_OPEN
	chat._poll(0.1)
	made[0].state = IrcPeer.STATE_CLOSED
	chat._poll(14.0)
	check(made.size() == 1, "it waits before connecting again")
	chat._poll(1.5)
	check(made.size() == 2 and chat.status == "connecting", "after 15 seconds it connects again")
	made[1].state = IrcPeer.STATE_CLOSED
	chat._poll(0.1)
	check(chat.status == "retrying", "a connection that never opens is retried")
	chat.free()


func test_chat_reconnects_a_connection_gone_silent(balance: Dictionary) -> void:
	var silent := float(balance.chat.silent_seconds)
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("someone")
	made[0].state = IrcPeer.STATE_OPEN
	made[0].incoming.append(":tmi.twitch.tv ROOMSTATE #someone")
	chat._poll(0.1)
	check(chat.status == "connected", "it joins")
	chat._poll(silent - 1.0)
	check(chat.status == "connected" and not made[0].closed, "a quiet stretch shorter than %d seconds keeps the connection" % int(silent))
	made[0].incoming.append("PING :tmi.twitch.tv")
	chat._poll(0.1)
	chat._poll(silent - 1.0)
	check(chat.status == "connected" and not made[0].closed, "a ping starts the quiet over")
	chat._poll(2.0)
	check(made[0].closed, "%d seconds with nothing arriving closes the connection" % int(silent))
	chat._poll(0.1)
	check(chat.status == "retrying", "and says it is retrying")
	chat._poll(CHAT.RECONNECT_SECONDS)
	check(made.size() == 2 and chat.status == "connecting", "it connects again after the usual pause")
	chat.free()


func test_chat_retries_a_joined_channel_whose_rejoin_goes_unanswered(_balance: Dictionary) -> void:
	var made: Array = []
	var chat := _chat(made)
	chat.connect_to("someone")
	made[0].state = IrcPeer.STATE_OPEN
	made[0].incoming.append(":tmi.twitch.tv ROOMSTATE #someone")
	chat._poll(0.1)
	made[0].state = IrcPeer.STATE_CLOSED
	chat._poll(CHAT.RECONNECT_SECONDS + 0.5)
	check(made.size() == 2, "a dropped connection is made again")
	made[1].state = IrcPeer.STATE_OPEN
	chat._poll(0.1)
	chat._poll(CHAT.JOIN_SECONDS + 0.5)
	check(chat.status == "retrying" and made[1].closed, "a slow rejoin of a channel joined before is a dropped connection, not a refusal")
	chat._poll(CHAT.RECONNECT_SECONDS + 0.5)
	check(made.size() == 3 and chat.status == "connecting", "and it is tried again")
	made[2].state = IrcPeer.STATE_OPEN
	chat._poll(0.1)
	made[2].incoming.append("@msg-id=msg_channel_suspended :tmi.twitch.tv NOTICE #someone :This channel has been suspended.")
	chat._poll(0.1)
	chat._poll(CHAT.RECONNECT_SECONDS + 0.5)
	check(chat.status == "refused" and made.size() == 3, "a NOTICE still refuses it for good")
	chat.connect_to("other")
	made[3].state = IrcPeer.STATE_OPEN
	chat._poll(0.1)
	chat._poll(CHAT.JOIN_SECONDS + 0.5)
	check(chat.status == "refused", "a newly set channel that never answers is refused")
	chat.free()


func test_chat_lines_are_kept_whole_across_reads(_balance: Dictionary) -> void:
	var peer := IrcPeer.new()
	peer.receive("PING :tmi.twi".to_utf8_buffer())
	check(peer.get_available_line_count() == 0, "half a line is held back")
	var zoe := "@display-name=Zoë :zoe!zoe@zoe.tmi.twitch.tv PRIVMSG #chan :hi\r\n".to_utf8_buffer()
	var split := zoe.find(0xc3) + 1
	peer.receive(("tch.tv\r\n").to_utf8_buffer() + zoe.slice(0, split))
	peer.receive(zoe.slice(split) + ":a!a@a PRIVMSG #chan :one\r\n\r\n:b!b@b PRIVMSG #chan :two\r".to_utf8_buffer())
	check(peer.get_available_line_count() == 3 and peer.get_line() == "PING :tmi.twitch.tv", "a line split over reads comes whole without its CRLF")
	check(CHAT.parse_line(peer.get_line()).display == "Zoë", "a letter split over reads is kept")
	check(peer.get_line() == ":a!a@a PRIVMSG #chan :one" and peer.get_available_line_count() == 0, "an empty line is dropped and an unended one waits")
	peer.receive("\n".to_utf8_buffer())
	check(peer.get_line() == ":b!b@b PRIVMSG #chan :two", "a CR and LF in separate reads end one line")
	check(peer.send_line("JOIN #chan") != OK and peer.get_state() == IrcPeer.STATE_CLOSED, "nothing is sent before it opens")


func test_chat_settings_are_saved_and_checked(_balance: Dictionary) -> void:
	var d := Profile.settings_of({})
	check(d.twitch_channel == "" and d.chat_join == true and d.chat_votes == false and d.board_name == "" and d.boards == true, "the stream settings start as planned")
	var kept := Profile.settings_of(Profile.merge_settings({"twitch_channel": 5, "chat_join": "yes", "boards": false, "board_name": "Ann"}))
	check(kept.twitch_channel == "" and kept.chat_join == true and kept.boards == false and kept.board_name == "Ann", "a wrong kind of value is dropped and a right one kept")


func test_chat_stream_page_is_for_computers_only(_balance: Dictionary) -> void:
	check(SettingsScreen.rows().has("stream"), "a computer's settings have the Stream page")
	Game.demo_forced = true
	check(not SettingsScreen.rows().has("stream"), "the demo's do not")
	Game.demo_forced = false
	var phone := Touch.phone
	Touch.phone = true
	check(not SettingsScreen.rows().has("stream"), "a phone's do not")
	Touch.phone = phone


func test_settings_stream_line_tells_a_wrong_channel_from_a_lost_connection(_balance: Dictionary) -> void:
	check(SettingsScreen.chat_line("refused", "typo") == "Not connected: check the channel name", "a refused channel asks for the name to be checked")
	check(SettingsScreen.chat_line("retrying", "someone") == "Not connected: retrying…", "a connection that would not open or dropped says it is retrying")
	check(SettingsScreen.chat_line("connected", "someone") == "Connected to #someone" and SettingsScreen.chat_line("connecting", "someone") == "Connecting…", "the other states say so")
	check(SettingsScreen.chat_line("off", "") == "", "chat that is off says nothing")


func test_chat_vote_keeps_one_vote_per_viewer(_balance: Dictionary) -> void:
	var chat := _chat([])
	chat.handle_line(_said("ann", "1"))
	check(not chat.voting() and chat.votes().is_empty(), "a number typed with no vote open does nothing")
	chat.open_vote(3, 20.0)
	chat.handle_line(_said("ann", "1"))
	chat.handle_line(_said("ann", "2"))
	check(chat.votes() == PackedInt32Array([0, 1, 0]), "a viewer's last vote is the one counted (%s)" % [chat.votes()])
	chat.handle_line(_said("bob", "!3"))
	chat.handle_line(_said("cat", "3 please"))
	chat.handle_line(_said("dan", "4"))
	chat.handle_line(_said("eve", "02"))
	chat.handle_line(_said("fay", "hello 1"))
	chat.handle_line(_said("nightbot", "1"))
	check(chat.votes() == PackedInt32Array([0, 1, 2]), "!3 and a 3 leading a message count, a row past the last, a padded number, a later word and a bot do not (%s)" % [chat.votes()])
	check(CHAT.leader(PackedInt32Array([2, 2, 1])) == 0 and CHAT.leader(PackedInt32Array([0, 1, 1])) == 1, "a tie goes to the lowest row")
	check(CHAT.leader(PackedInt32Array([0, 0, 0])) == -1, "no votes, no leader")
	chat.open_vote(3, 20.0)
	check(chat.votes() == PackedInt32Array([0, 0, 0]), "a vote opened again starts with a fresh tally")
	chat.close_vote()
	chat.handle_line(_said("ann", "1"))
	check(not chat.voting() and chat.votes().is_empty(), "a closed vote counts nothing")
	chat.free()


func test_chat_vote_ends_with_the_leader(_balance: Dictionary) -> void:
	var chat := _chat([])
	chat.open_vote(3, 20.0)
	chat.handle_line(_said("ann", "3"))
	chat.handle_line(_said("bob", "3"))
	chat.handle_line(_said("cat", "1"))
	check(chat.count_down(19.0) == -1 and chat.voting(), "the vote runs for its time")
	check(chat.count_down(1.5) == 2 and not chat.voting(), "and then closes on the row with the most votes")
	chat.open_vote(2, 20.0)
	check(chat.count_down(21.0) == -1 and not chat.voting(), "a vote nobody joined closes choosing nothing")
	chat.free()


func test_chat_elite_needs_enough_viewers_then_waits(balance: Dictionary) -> void:
	var rules: Dictionary = balance.chat
	var was := bool(Profile.setting("chat_votes"))
	var joining := bool(Profile.setting("chat_join"))
	Profile.settings.chat_votes = true
	Profile.settings.chat_join = true
	var chat := _chat([])
	chat.elites_open = true
	var calls: Array = []
	chat.elite_called.connect(func() -> void: calls.append(chat.clock))
	var least := int(rules.elite_min)
	for k in least - 1:
		chat.handle_line(_said("viewer%d" % k, "!elite"))
		chat.handle_line(_said("viewer%d" % k, "!ELITE now"))
	check(calls.is_empty(), "%d viewers asking, however often, are too few" % (least - 1))
	chat.clock = float(rules.elite_window) + 1.0
	chat.handle_line(_said("late", "!elite"))
	check(calls.is_empty(), "asks older than the window are forgotten")
	for k in least - 1:
		chat.handle_line(_said("viewer%d" % k, "!elite"))
	check(calls.size() == 1, "%d different viewers within the window call an elite" % least)
	chat.elite_sent()
	chat.clock += float(rules.elite_cooldown) - 1.0
	for k in least:
		chat.handle_line(_said("again%d" % k, "!elite"))
	check(calls.size() == 1, "and then chat waits before it can call another")
	chat.clock += 2.0
	for k in least:
		chat.handle_line(_said("again%d" % k, "!elite"))
	check(calls.size() == 2, "after the wait chat can call again")
	chat.reset_run()
	for k in 30:
		chat.handle_line(_said("member%d" % k, "!join"))
	var need := maxi(least, ceili(float(rules.elite_share) * 30.0))
	check(chat.elite_need() == need and need > least, "with 30 viewers joined it takes %d (%d)" % [need, chat.elite_need()])
	for k in need - 1:
		chat.handle_line(_said("member%d" % k, "!elite"))
	check(calls.size() == 2, "one short of the share calls nothing")
	chat.handle_line(_said("member29", "!elite"))
	check(calls.size() == 3, "the share calls one")
	chat.reset_run()
	chat.elites_open = false
	for k in least - 1:
		chat.handle_line(_said("paused%d" % k, "!elite"))
	chat.elites_open = true
	chat.handle_line(_said("playing", "!elite"))
	check(calls.size() == 3, "asks while the game is not being played are dropped, not kept for later")
	Profile.settings.chat_votes = was
	Profile.settings.chat_join = joining
	chat.free()


## A connection that opens no socket: it says what it was sent and hands over what the test queues.
class FakePeer:
	var state := IrcPeer.STATE_CONNECTING
	var host := ""
	var port := 0
	var sent: Array[String] = []
	var incoming: Array[String] = []
	var closed := false

	func open(address: String, at: int) -> int:
		host = address
		port = at
		return OK

	func poll() -> void:
		pass

	func get_state() -> int:
		return state

	func send_line(text: String) -> int:
		sent.append(text)
		return OK

	func get_available_line_count() -> int:
		return incoming.size()

	func get_line() -> String:
		return incoming.pop_front()

	func close() -> void:
		closed = true
		state = IrcPeer.STATE_CLOSED
