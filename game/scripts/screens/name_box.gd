class_name NameBox
extends RefCounted
## The leaderboard name, a page of the settings: 3 to 16 letters, digits or underscores, and Done.

## The name typed so far.
var typed := ""
## Whether the server refused the last name, which the page says above the box.
var refused := false
## Called with the name when Enter or Done keeps it.
var _keep: Callable
## Called to leave the page without keeping it.
var _cancel: Callable


func _init(start: String, keep: Callable, cancel: Callable, was_refused := false) -> void:
	typed = start
	_keep = keep
	_cancel = cancel
	refused = was_refused


func can_keep() -> bool:
	return typed.length() >= Boards.NAME_MIN


func keep() -> void:
	if can_keep():
		_keep.call(typed)


func activate(id: String) -> void:
	if id == "name_done":
		keep()


## Takes every key while the page is open so letters never move the menu; true when the event was used.
func capture(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed:
		return false
	match event.keycode:
		KEY_ESCAPE:
			if not event.echo:
				Audio.play("back")
				_cancel.call()
		KEY_BACKSPACE:
			typed = typed.left(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				keep()
		_:
			if event.keycode == KEY_V and event.is_command_or_control_pressed():
				add(DisplayServer.clipboard_get())
			elif event.unicode >= 32:
				add(char(event.unicode))
	return true


## Adds typed or pasted text, keeping only what a name can hold.
func add(text: String) -> void:
	for ch in text:
		typed = (typed + Boards.name_char(ch)).left(Boards.NAME_MAX)


func draw(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Leaderboard name").to_upper(), Controls.hint("restore"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var w := minf(440.0, r.size.x - 24.0)
	var x := roundf((Ui.W - w) / 2.0)
	var bw := maxf(110.0, ui.width_of(tr("Done").to_upper()) + 24.0)
	var y := r.position.y + Ui.below_title() + 2.0
	if refused:
		y = ui.wrap(c, tr("That name is not allowed"), Vector2(x, y + Ui.px), w, Ui.RED) - Ui.px + 4.0
	y = ui.wrap(c, tr("3 to 16 letters, digits or underscores."), Vector2(x, y + Ui.px), w) - Ui.px + 6.0
	var field := Rect2(x, y, w - bw - 8.0, h)
	ui.register(field, "name_field")
	c.draw_rect(field.grow(3), Ui.GOLD)
	ui.field(c, field, typed, tr("Not set"))
	ui.button(c, Rect2(x + w - bw, y, bw, h), "name_done", tr("Done").to_upper(), "", can_keep(), null, true)
	ui.button(c, Rect2(x, r.end.y - 6.0 - h, w, h), "back", tr("Back").to_upper(), "", true, null, true)
