class_name SettingsScreen
extends RefCounted
## The settings: volumes, full screen, screen shake, damage numbers, blood, text size, language, the key and button bindings, and
## on a computer whether anonymous play stats are sent.
## Every change applies and is saved at once, so closing the window on this screen keeps it.

const VOLUMES := ["master", "music", "effects"]
const VOLUME_NAMES := {"master": "Master volume", "music": "Music volume", "effects": "Effects volume"}
const BUSES := {"master": "Master", "music": "Music", "effects": "Effects"}
const TOGGLES := [["fullscreen", "Full screen"], ["shake", "Screen shake"], ["numbers", "Damage numbers"], ["blood", "Blood"]]

## The game's Google Play page, in the Play Store app or else in the browser.
const PLAY_APP := "market://details?id=%s"
const PLAY_WEB := "https://play.google.com/store/apps/details?id=%s"

## A volume bar's width, wider on a phone so a finger can set it.
const BAR_W := 80.0
const PHONE_BAR_W := 120.0

## Whether this copy came from Google Play, so the settings offer to rate the game there.
static var rates := MoreGames.store() == "google_play"

var main: Node
var page := "main"
## Each volume bar drawn this frame, by its setting.
var _bars := {}
# The slot being rebound as {"action", "kind", "slot"}, empty when none is.
var waiting := {}
## The website build's Restore purchase while its page is open.
var restore_box: RestoreBox = null
## The website build's Redeem a code while its page is open.
var redeem_box: RedeemBox = null
## The Stream page's channel box while its page is open.
var channel_box: ChannelBox = null
## The leaderboard name's box while its page is open.
var name_box: NameBox = null
## Whether the name's page was opened by itself from the summary, which it goes back to.
var _name_alone := false
## Opens a web page or another app's link, true when something opened it; the tests replace it so no browser starts.
var open_url := func(url: String) -> bool: return OS.shell_open(url) == OK


func _init(owner_node: Node) -> void:
	main = owner_node


## The switches offered: a phone always fills its screen, so it has no full screen switch.
static func toggles() -> Array:
	return TOGGLES.filter(func(t: Array) -> bool: return not (Touch.phone and t[0] == "fullscreen"))


## The rows of the main page, top to bottom; a phone keeps no music folder the player can reach, has no keys to bind and
## sends no play stats, offers to rate the game when it came from Google Play, and to restore a purchase until it has the full
## game, and the website's build a giveaway code too.
static func rows() -> Array:
	var out: Array = VOLUMES.duplicate()
	if not Touch.phone:
		out.append("music_folder")
	out.append_array(toggles().map(func(t: Array) -> String: return t[0]))
	# A phone always draws large text, so only a tablet or a computer chooses the size.
	if not (Touch.phone and Touch.wants_large):
		out.append("text_size")
	out.append("language")
	if not Touch.phone:
		out.append("controls")
		out.append("play_stats")
	if Chat.available():
		out.append("stream")
	if rates:
		out.append("rate")
	# Google Play and the App Store ask for the privacy policy to be reachable from inside the game.
	if Touch.phone:
		out.append("privacy")
	if FullGame.locked():
		out.append("restore")
	if FullGame.locked() and FullGame.website():
		out.append("redeem")
	out.append("back")
	return out


## The leaderboard rows the Stream page has below the chat's, on a copy that has leaderboards.
static func board_rows() -> Array:
	return ["board_name", "boards"] if Boards.available() else []


func enter() -> void:
	page = "main"
	waiting = {}
	restore_box = null
	redeem_box = null
	channel_box = null
	name_box = null
	_name_alone = false


## Makes the audio buses a later sound plays through and sets each one's volume from the 0 to 1 settings.
static func apply_audio(cfg: Dictionary) -> void:
	for key in VOLUMES:
		var idx := AudioServer.get_bus_index(BUSES[key])
		if idx < 0:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, BUSES[key])
		var v := float(cfg[key])
		AudioServer.set_bus_mute(idx, v <= 0.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))


func _put(key: String, value: Variant) -> void:
	Profile.settings[key] = value
	main.apply_settings()
	Profile.save_settings()


## Left or right on a volume row changes it by a tenth; returns true when the row used the key.
func adjust(id: String, dir: int) -> bool:
	if page != "main" or not VOLUMES.has(id):
		return false
	_put(id, clampf(snappedf(float(Profile.setting(id)) + 0.1 * dir, 0.1), 0.0, 1.0))
	return true


## Leaves the controls page for the main one; false when the screen itself should close.
func back() -> bool:
	if not waiting.is_empty():
		waiting = {}
		return true
	if page == "channel":
		page = "stream"
		channel_box = null
		main.ui.focus = "channel"
		return true
	if page == "board_name":
		name_box = null
		page = "stream"
		main.ui.focus = "board_name"
		return not _name_alone
	if page != "main":
		main.ui.focus = page if rows().has(page) else ""
		page = "main"
		return true
	return false


func activate(id: String) -> void:
	if VOLUMES.has(id):
		var next := float(Profile.setting(id)) + 0.1
		_put(id, 0.0 if next > 1.0001 else snappedf(next, 0.1))
	elif id == "music_folder":
		Audio.open_music_folder()
	elif id == "text_size":
		_put("text_size", 2 if int(Profile.setting("text_size")) == 1 else 1)
	elif id == "language":
		page = "language"
		main.ui.focus = ""
	elif id.begins_with("lang:"):
		_put("language", id.trim_prefix("lang:"))
		Lang.apply(id.trim_prefix("lang:"))
	elif id == "controls":
		page = "controls"
		main.ui.focus = ""
	elif id == "stream":
		page = "stream"
		main.ui.focus = ""
	elif id == "channel":
		page = "channel"
		channel_box = ChannelBox.new(str(Profile.setting("twitch_channel")), set_channel, back)
		main.ui.focus = ""
	elif id.begins_with("channel_") and channel_box != null:
		channel_box.activate(id)
	elif id == "chat_join" or id == "chat_votes" or id == "boards":
		_put(id, not bool(Profile.setting(id)))
	elif id == "board_name":
		open_name(false)
	elif id.begins_with("name_") and name_box != null:
		name_box.activate(id)
	elif id == "play_stats":
		_put("play_stats", not bool(Profile.setting("play_stats")))
	elif id == "privacy":
		open_url.call(String(main.balance.privacy_policy))
	elif id == "rate":
		var package := str(ProjectSettings.get_setting("slowsunday/package_name", ""))
		if not open_url.call(PLAY_APP % package):
			open_url.call(PLAY_WEB % package)
	elif id == "restore":
		_restore()
	elif id.begins_with("restore_") and restore_box != null:
		restore_box.activate(id)
	elif id == "redeem":
		page = "redeem"
		redeem_box = RedeemBox.new(close_redeem)
		main.ui.focus = ""
	elif id.begins_with("redeem_") and redeem_box != null:
		redeem_box.activate(id)
	elif id == "back":
		if not back():
			main.close_settings()
	elif id == "reset":
		Profile.settings.bindings = {}
		Controls.install({})
		Profile.save_settings()
	elif id.begins_with("bind:"):
		var parts := id.split(":")
		waiting = {"action": parts[1], "kind": parts[2], "slot": int(parts[3])}
	else:
		for t in TOGGLES:
			if t[0] == id:
				_put(id, not bool(Profile.setting(id)))


## A new phone or a reinstall asks the store; the website has no accounts, so its buyer proves it by an emailed code.
func _restore() -> void:
	if FullGame.website():
		page = "restore"
		restore_box = RestoreBox.new(close_restore)
		main.ui.focus = ""
	else:
		FullGame.restore()


## Leaves Restore purchase for the main page, when it is the page open.
func close_restore() -> void:
	if page == "restore":
		back()


## Keeps the channel typed in the box, joins its chat and returns to the Stream page.
func set_channel(name: String) -> void:
	var clean := Chat.clean_channel(name)
	_put("twitch_channel", clean)
	Chat.connect_to(clean)
	back()


## Opens the leaderboard name's page; `alone` when the summary opened it, so leaving goes straight back there.
func open_name(alone: bool) -> void:
	page = "board_name"
	_name_alone = alone
	name_box = NameBox.new(str(Profile.setting("board_name")), set_board_name, _leave_name, Boards.take_refusal())
	main.ui.focus = ""


## Keeps the name typed in the box, which posts the last run under it when that waited for a name.
func set_board_name(typed: String) -> void:
	Boards.keep_name(typed)
	_leave_name()


func _leave_name() -> void:
	if not back():
		main.close_settings()


## Leaves Redeem a code for the main page, when it is the page open.
func close_redeem() -> void:
	if page == "redeem":
		back()


## Takes the next key or pad button for the slot being rebound, or the keys typed into Restore purchase or Redeem a code; true when the event was used.
func capture(event: InputEvent) -> bool:
	if page == "restore" and restore_box != null:
		return restore_box.capture(event)
	if page == "redeem" and redeem_box != null:
		return redeem_box.capture(event)
	if page == "channel" and channel_box != null:
		return channel_box.capture(event)
	if page == "board_name" and name_box != null:
		return name_box.capture(event)
	if waiting.is_empty():
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			waiting = {}
		elif waiting.kind == "keys":
			_bind(int(event.physical_keycode))
		return true
	if event is InputEventJoypadButton and event.pressed:
		# A key slot cannot take a pad button, so any button cancels it and a player with only a pad is never stuck.
		if waiting.kind == "pads":
			_bind(int(event.button_index))
		else:
			waiting = {}
		return true
	if event is InputEventMouseButton and event.pressed:
		waiting = {}
		return true
	return false


func _bind(code: int) -> void:
	var saved: Dictionary = Profile.settings.get("bindings", {})
	if not Controls.rebind(saved, waiting.action, waiting.kind, waiting.slot, code):
		Audio.play("back")
	Profile.settings.bindings = saved
	Profile.save_settings()
	waiting = {}


func draw(c: CanvasItem, ui: Ui) -> void:
	if page == "controls":
		_draw_controls(c, ui)
	elif page == "language":
		_draw_language(c, ui)
	elif page == "stream":
		_draw_stream(c, ui)
	elif page == "channel" and channel_box != null:
		channel_box.draw(c, ui)
	elif page == "board_name" and name_box != null:
		name_box.draw(c, ui)
	elif page == "restore" and restore_box != null:
		restore_box.draw(c, ui)
	elif page == "redeem" and redeem_box != null:
		redeem_box.draw(c, ui)
	else:
		_draw_main(c, ui)


func _draw_main(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Settings").to_upper(), Controls.hint("volume"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var step := h + 1.0 if Ui.scale > 1 else h + 3.0
	var w := 440.0
	var x := (Ui.W - w) / 2.0
	var y := r.position.y + Ui.below_title() + 4.0
	var list := rows()
	# The line under the play stats switch is drawn at the smallest size, so the rows keep their room at large text.
	var note := tr("Sends how long you play and how far you get, nothing about who you are.")
	var note_w := r.size.x - 24.0
	var note_size := Ui.small_px()
	var note_h := Ui.lead_for(note_size) if list.has("play_stats") else 0.0
	# Every row fits inside the frame, and on a phone the rows grow into the room a computer's own rows take.
	var fit := floorf((r.end.y - 6.0 - y - note_h) / list.size())
	if fit < step:
		h -= step - fit
		step = fit
	elif Touch.phone:
		step = minf(fit, h + 6.0)
		h = step - 2.0
	_bars.clear()
	for key in list:
		var rect := Rect2(x, y, w, h)
		y += step
		if key in VOLUMES:
			var v := float(Profile.setting(key))
			var pct := "%d%%" % roundi(v * 100.0)
			var bar_w := PHONE_BAR_W if Touch.phone else BAR_W
			var bx := rect.end.x - 12.0 - ui.width_of("100%") - bar_w
			_bars[key] = Rect2(bx, rect.position.y, bar_w, h)
			ui.button(c, rect, key, tr(VOLUME_NAMES[key]), pct, true, null, false, Ui.RED, rect.end.x - bx - ui.width_of(pct) - 6.0)
			c.draw_rect(Rect2(bx - 1, rect.position.y + h / 2 - 3, bar_w + 2, 7), Ui.INK)
			c.draw_rect(Rect2(bx, rect.position.y + h / 2 - 2, bar_w, 5), Ui.PARCH_DARK)
			c.draw_rect(Rect2(bx, rect.position.y + h / 2 - 2, bar_w * v, 5), Ui.GOLD)
			continue
		match key:
			"music_folder":
				ui.button(c, rect, "music_folder", tr("Your own music"), tr("Open folder"))
			"text_size":
				ui.button(c, rect, "text_size", tr("Text size"), tr("Large") if int(Profile.setting("text_size")) == 2 else tr("Normal"))
			"language":
				var lang := tr("Automatic") if Profile.setting("language") == "" else str(Lang.NATIVE_NAMES.get(Profile.setting("language"), ""))
				Ui.draw_in("" if Profile.setting("language") == "" else str(Profile.setting("language")))
				ui.button(c, rect, "language", "", lang)
				Ui.draw_in("")
				ui.text(c, tr("Language"), Vector2(x + 6.0, Ui.middle(rect.position.y, h, tr("Language"))), Ui.INK)
			"controls":
				ui.button(c, rect, "controls", tr("Keys and buttons"), "")
			"stream":
				ui.button(c, rect, "stream", tr("Stream"), "")
			"play_stats":
				ui.button(c, rect, "play_stats", tr("Share anonymous play stats"), tr("On") if bool(Profile.setting("play_stats")) else tr("Off"))
				var at := Vector2((Ui.W - note_w) / 2.0, Ui.middle(y, note_h, note, note_size))
				ui.fit_text(c, note, note_w, at, Ui.BROWN, HORIZONTAL_ALIGNMENT_CENTER, note_w, false, note_size)
				y += note_h
			"rate":
				ui.button(c, rect, "rate", tr("Rate the game"), "")
			"privacy":
				ui.button(c, rect, "privacy", tr("Privacy policy"), "")
			"restore":
				_ask(c, ui, rect, "restore", tr("Already bought the full game?"), tr("Restore purchase"))
			"redeem":
				_ask(c, ui, rect, "redeem", tr("Have a code for the full game?"), tr("Redeem a code"))
			"back":
				ui.button(c, rect, "back", tr("Back").to_upper(), "", true, null, true)
			_:
				for t in TOGGLES:
					if t[0] == key:
						ui.button(c, rect, key, tr(t[1]), tr("On") if bool(Profile.setting(key)) else tr("Off"))


## What the Stream page says of the chat's connection, "" while it is off.
static func chat_line(status: String, channel: String) -> String:
	match status:
		"connected":
			return TranslationServer.translate("Connected to #%s") % channel
		"connecting":
			return TranslationServer.translate("Connecting…")
		"retrying":
			return TranslationServer.translate("Not connected: retrying…")
		"refused":
			return TranslationServer.translate("Not connected: check the channel name")
	return ""


## The Stream page: the channel, what its chat may do and whether it is connected.
func _draw_stream(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Stream").to_upper(), Controls.hint("pick"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var w := minf(440.0, r.size.x - 24.0)
	var x := roundf((Ui.W - w) / 2.0)
	var y := r.position.y + Ui.below_title() + 4.0
	var channel := str(Profile.setting("twitch_channel"))
	ui.button(c, Rect2(x, y, w, h), "channel", tr("Twitch channel"), "#" + channel if channel != "" else tr("Not set"))
	y += h + 3.0
	ui.button(c, Rect2(x, y, w, h), "chat_join", tr("Chat joins the legion"), tr("On") if bool(Profile.setting("chat_join")) else tr("Off"))
	y += h + 3.0
	ui.button(c, Rect2(x, y, w, h), "chat_votes", tr("Chat votes"), tr("On") if bool(Profile.setting("chat_votes")) else tr("Off"))
	y += h + 3.0
	var line := chat_line(Chat.status, Chat.channel)
	if line != "":
		y = ui.wrap(c, line, Vector2(x, y + Ui.px + 2.0), w, Ui.BROWN) - Ui.px + 6.0
	y = ui.wrap(c, tr("Viewers type !join to enlist. Votes: 1, 2, 3. !elite sends an elite."), Vector2(x, y + Ui.px), w, Ui.BROWN) - Ui.px + 6.0
	for key in board_rows():
		if key == "board_name":
			# A usable Steam name is the one posted, so the typed name waits until Steam has none.
			var shown := Boards.player_name()
			ui.button(c, Rect2(x, y, w, h), "board_name", tr("Leaderboard name"), shown if shown != "" else tr("Not set"), Boards.steam_name() == "")
		else:
			ui.button(c, Rect2(x, y, w, h), "boards", tr("Post scores to leaderboards"), tr("On") if bool(Profile.setting("boards")) else tr("Off"))
		y += h + 3.0
	ui.button(c, Rect2(x, r.end.y - 6.0 - h, w, h), "back", tr("Back").to_upper(), "", true, null, true)


## A row that does `act`, with the question `ask` beside it only where it has room at the text size.
func _ask(c: CanvasItem, ui: Ui, rect: Rect2, id: String, ask: String, act: String) -> void:
	if Ui.width_at(ask, Ui.px) <= Ui.label_room(rect, act, false):
		ui.button(c, rect, id, ask, act)
	else:
		ui.button(c, rect, id, act, "")


## The window mode to switch to for the full screen setting, or -1 to leave it; a maximized window is already a window.
static func window_change(fullscreen: bool, current: int) -> int:
	var full := current == DisplayServer.WINDOW_MODE_FULLSCREEN or current == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen == full:
		return -1
	return DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED


## The volume at a point across a bar, in tenths, held to the bar's ends.
static func value_at(bar: Rect2, x: float) -> float:
	return clampf(snappedf((x - bar.position.x) / bar.size.x, 0.1), 0.0, 1.0)


## A tap or click on a volume's bar sets the volume where it lands; true when it was used.
func tap_at(id: String, at: Vector2) -> bool:
	if page != "main" or not _bars.has(id):
		return false
	var bar: Rect2 = _bars[id]
	if at.x < bar.position.x - 8.0 or at.x > bar.end.x + 8.0:
		return false
	slide(id, at)
	return true


## Moves a volume that is being dragged to the pointer, wherever the pointer has gone.
func slide(id: String, at: Vector2) -> void:
	if page != "main" or not _bars.has(id):
		return
	var v := value_at(_bars[id], at.x)
	if not is_equal_approx(v, float(Profile.setting(id))):
		_put(id, v)


## The height of each row on the key page and the step between rows, so every action and the buttons below fit the room.
static func controls_rows(room: float) -> Dictionary:
	var step := minf(25.0 if Ui.scale > 1 else 21.0, floorf((room - 4.0) / (Controls.ACTIONS.size() + 1)))
	return {"step": step, "h": step - 2.0}


## The width of the action names column, wide enough for the longest name in the language, and of each of the three buttons beside it.
static func controls_metrics(frame_w: float) -> Dictionary:
	var widest := 0.0
	for a in Controls.ACTIONS:
		widest = maxf(widest, Ui.width_at(TranslationServer.translate(a[1]), Ui.px))
	var name_w := maxf(150.0 if Ui.scale > 1 else 110.0, widest + 12.0)
	return {"name_w": name_w, "bw": (frame_w - 24.0 - name_w - 3 * 4.0) / 3.0}


func _draw_controls(c: CanvasItem, ui: Ui) -> void:
	var hint := Controls.hint("keys" if waiting.is_empty() else ("press_key" if waiting.kind == "keys" else "press"))
	var r := ui.frame(c, tr("Keys and buttons").to_upper(), hint)
	var saved: Dictionary = Profile.settings.get("bindings", {})
	var metrics := controls_metrics(r.size.x)
	var name_w: float = metrics.name_w
	var bw: float = metrics.bw
	var y := r.position.y + Ui.below_title()
	var rows := controls_rows(r.end.y - 4.0 - y)
	var h: float = rows.h
	var step: float = rows.step
	var slots := [["keys", 0], ["keys", 1], ["pads", 0]]
	for a in Controls.ACTIONS:
		ui.text(c, tr(a[1]), Vector2(r.position.x + 12, Ui.middle(y, h, tr(a[1]))), Ui.INK)
		for k in slots.size():
			var is_waiting: bool = waiting.get("action", "") == a[0] and waiting.kind == slots[k][0] and waiting.slot == slots[k][1]
			var label := tr("Press...") if is_waiting else Controls.slot_text(saved, a[0], slots[k][0], slots[k][1])
			var rect := Rect2(r.position.x + 12 + name_w + k * (bw + 4.0), y, bw, h)
			ui.button(c, rect, "bind:%s:%s:%d" % [a[0], slots[k][0], slots[k][1]], label, "", true, null, true)
		y += step
	y += 4.0
	var half := (r.size.x - 24.0 - 8.0) / 2.0
	ui.button(c, Rect2(r.position.x + 12, y, half, h), "reset", tr("Use defaults").to_upper(), "", true, null, true)
	ui.button(c, Rect2(r.position.x + 20 + half, y, half, h), "back", tr("Back").to_upper(), "", true, null, true)


## Every language named in its own words and letters, with the computer's own language first.
func _draw_language(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Language").to_upper(), Controls.hint("pick"))
	var choices: Array = [""]
	choices.append_array(Lang.languages())
	var h := 24.0 if Ui.scale > 1 else 21.0
	var step := h + 3.0
	var w := (r.size.x - 24.0 - 8.0) / 2.0
	var rows := int(ceil(choices.size() / 2.0))
	var current: String = Profile.setting("language")
	for i in choices.size():
		var loc: String = choices[i]
		var rect := Rect2(r.position.x + 12.0 + (i / rows) * (w + 8.0), r.position.y + Ui.below_title() + (i % rows) * step, w, h)
		var mark := "[x] " if loc == current else "[ ] "
		if loc == "":
			ui.button(c, rect, "lang:", mark + tr("Automatic"))
		else:
			Ui.draw_in(loc)
			ui.button(c, rect, "lang:" + loc, mark + str(Lang.NATIVE_NAMES[loc]))
			Ui.draw_in("")
	# Back takes the place after the last language, the free foot of the second column.
	var at := choices.size()
	var back := Rect2(r.position.x + 12.0 + (at / rows) * (w + 8.0), r.position.y + Ui.below_title() + (at % rows) * step, w, h)
	ui.button(c, back, "back", tr("Back").to_upper(), "", true, null, true)
