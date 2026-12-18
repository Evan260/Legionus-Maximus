class_name RedeemBox
extends RefCounted
## The website build's Redeem a code, a page of the settings beside Restore purchase: a creator's giveaway code and Redeem.

## The shape a code is written in, shown in the empty field.
const SHAPE := "XXXX-XXXX-XXXX"
const CODE_LENGTH := 12

## The code's letters and digits typed so far, in upper case and without its dashes.
var code := ""
## Whether the server has been asked and has not answered yet.
var asking := false
## Called to close the page once the full game is open.
var _close: Callable


func _init(close: Callable) -> void:
	_close = close
	FullGame.finished.connect(_on_finished)


func can_redeem() -> bool:
	return not asking and code.length() == CODE_LENGTH


## The code as it is shown, in its groups of four.
func shown() -> String:
	var groups: Array[String] = []
	for at in range(0, code.length(), 4):
		groups.append(code.substr(at, 4))
	return "-".join(groups)


func activate(id: String) -> void:
	if id == "redeem_send":
		redeem()


func redeem() -> void:
	if can_redeem():
		asking = true
		FullGame.redeem_code(code)


## Takes every key pressed while the page is open, so letters go into the code and never move the menu; true when the event was used.
func capture(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed:
		return false
	match event.keycode:
		KEY_ESCAPE:
			if not event.echo:
				Audio.play("back")
				_close.call()
		KEY_BACKSPACE:
			code = code.left(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				redeem()
		_:
			if event.keycode == KEY_V and event.is_command_or_control_pressed():
				add(DisplayServer.clipboard_get())
			elif event.unicode >= 32:
				add(char(event.unicode))
	return true


## Adds typed or pasted text to the code: its letters and digits in upper case, twelve at most; which make a real code is the server's to say.
func add(text: String) -> void:
	for ch in text.to_upper():
		if ((ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")) and code.length() < CODE_LENGTH:
			code += ch


func _on_finished(_result: String) -> void:
	asking = false
	if not FullGame.locked():
		_close.call()


func draw(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Redeem a code").to_upper(), Controls.hint("restore"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var w := minf(440.0, r.size.x - 24.0)
	var x := roundf((Ui.W - w) / 2.0)
	var bw := maxf(110.0, ui.width_of(tr("Redeem").to_upper()) + 24.0)
	var y := r.position.y + Ui.below_title() + 2.0
	y = ui.wrap(c, tr("Type the code you were given, and the full game unlocks on this computer."), Vector2(x, y + Ui.px), w) - Ui.px + 6.0
	var field := Rect2(x, y, w - bw - 8.0, h)
	ui.register(field, "redeem_code")
	c.draw_rect(field.grow(3), Ui.GOLD)
	ui.field(c, field, shown(), SHAPE)
	ui.button(c, Rect2(x + w - bw, y, bw, h), "redeem_send", tr("Redeem").to_upper(), "", can_redeem(), null, true)
	ui.button(c, Rect2(x, r.end.y - 6.0 - h, w, h), "back", tr("Back").to_upper(), "", true, null, true)
