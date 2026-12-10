class_name RestoreBox
extends RefCounted
## The website build's Restore purchase, a page of the settings: the email address the full game was bought with, Send
## code, the code the server emails to it, and Unlock. What comes of it opens as the store's answer, and the page closes
## once the full game is open.

const CODE_LENGTH := 6
const EMAIL_LONGEST := 254

var email := ""
var code := ""
## The field the keys go into: "email" or "code".
var typing := "email"
## Whether the server has been asked and has not answered yet.
var asking := false
## Whether the server has taken the email for a code, which the page then says is on its way.
var sent := false
## Called to close the page once the full game is open.
var _close: Callable


func _init(close: Callable) -> void:
	_close = close
	FullGame.finished.connect(_on_finished)


func email_ok() -> bool:
	var at := email.find("@")
	return at > 0 and email.find(".", at) > at + 1 and not email.ends_with(".") and not email.contains(" ")


func code_ok() -> bool:
	return code.length() == CODE_LENGTH and code.is_valid_int()


func can_send() -> bool:
	return not asking and email_ok()


func can_unlock() -> bool:
	return not asking and email_ok() and code_ok()


func activate(id: String) -> void:
	match id:
		"restore_email":
			typing = "email"
		"restore_code":
			typing = "code"
		"restore_send":
			send_code()
		"restore_unlock":
			unlock()


func send_code() -> void:
	if can_send():
		asking = true
		FullGame.send_code(email)


func unlock() -> void:
	if can_unlock():
		asking = true
		FullGame.restore_with_code(email, code)


## Takes every key pressed while the page is open, so letters go into a field and never move the menu; true when the event was used.
func capture(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed:
		return false
	match event.keycode:
		KEY_ESCAPE:
			if not event.echo:
				Audio.play("back")
				_close.call()
		KEY_TAB, KEY_UP, KEY_DOWN:
			typing = "code" if typing == "email" else "email"
		KEY_BACKSPACE:
			if typing == "email":
				email = email.left(-1)
			else:
				code = code.left(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if event.echo:
				pass
			elif typing == "email":
				send_code()
			else:
				unlock()
		_:
			if event.keycode == KEY_V and event.is_command_or_control_pressed():
				add(DisplayServer.clipboard_get())
			elif event.unicode >= 32:
				add(char(event.unicode))
	return true


## Adds typed or pasted text to the field the keys go into: no spaces in an email address, and only digits in the code.
func add(text: String) -> void:
	for ch in text:
		if typing == "email" and ch.strip_edges() != "" and email.length() < EMAIL_LONGEST:
			email += ch
		elif typing == "code" and ch.is_valid_int() and code.length() < CODE_LENGTH:
			code += ch


func _on_finished(result: String) -> void:
	asking = false
	if result == "code_sent":
		sent = true
		typing = "code"
	if not FullGame.locked():
		_close.call()


func draw(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Restore purchase").to_upper(), Controls.hint("restore"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var w := minf(440.0, r.size.x - 24.0)
	var x := roundf((Ui.W - w) / 2.0)
	var bw := maxf(110.0, maxf(ui.width_of(tr("Send code").to_upper()), ui.width_of(tr("Unlock").to_upper())) + 24.0)
	var y := r.position.y + Ui.below_title() + 2.0
	y = ui.wrap(c, tr("Type the email address you bought the full game with, and we will send a code to it."), Vector2(x, y + Ui.px), w) - Ui.px + 6.0
	_field(c, ui, Rect2(x, y, w - bw - 8.0, h), "email", email, tr("Email address"))
	ui.button(c, Rect2(x + w - bw, y, bw, h), "restore_send", tr("Send code").to_upper(), "", can_send(), null, true)
	y += h + 6.0
	var note := tr("If that address bought the full game, a code is on its way to it. It works for 15 minutes.")
	var after := y + Ui.lines_of(note, w).size() * Ui.leading() + 6.0
	if sent:
		ui.wrap(c, note, Vector2(x, y + Ui.px), w, Ui.BROWN)
	y = after
	_field(c, ui, Rect2(x, y, w - bw - 8.0, h), "code", code, tr("6-digit code"))
	ui.button(c, Rect2(x + w - bw, y, bw, h), "restore_unlock", tr("Unlock").to_upper(), "", can_unlock(), null, true)
	ui.button(c, Rect2(x, r.end.y - 6.0 - h, w, h), "back", tr("Back").to_upper(), "", true, null, true)


func _field(c: CanvasItem, ui: Ui, rect: Rect2, which: String, typed: String, hint: String) -> void:
	var id := "restore_" + which
	ui.register(rect, id)
	if typing == which:
		c.draw_rect(rect.grow(3), Ui.GOLD)
	ui.field(c, rect, typed, hint, typing == which)
