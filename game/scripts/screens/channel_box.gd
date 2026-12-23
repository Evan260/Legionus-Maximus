class_name ChannelBox
extends RefCounted
## The Stream page's Twitch channel, a page of the settings beside Redeem a code: the channel's name and Done.

## The name as typed so far, lower case.
var channel := ""
## Called with the channel when Enter or Done keeps it.
var _keep: Callable
## Called to leave the page without keeping it.
var _cancel: Callable


func _init(start: String, keep: Callable, cancel: Callable) -> void:
	channel = start
	_keep = keep
	_cancel = cancel


func activate(id: String) -> void:
	if id == "channel_done":
		_keep.call(channel)


## Takes every key pressed while the page is open, so letters go into the name and never move the menu; true when the event was used.
func capture(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed:
		return false
	match event.keycode:
		KEY_ESCAPE:
			if not event.echo:
				Audio.play("back")
				_cancel.call()
		KEY_BACKSPACE:
			channel = channel.left(-1)
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				_keep.call(channel)
		_:
			if event.keycode == KEY_V and event.is_command_or_control_pressed():
				add(DisplayServer.clipboard_get())
			elif event.unicode >= 32:
				add(char(event.unicode))
	return true


## Adds typed or pasted text: a name, a #name or a twitch.tv address, kept to what a channel name can hold.
func add(text: String) -> void:
	channel = Chat.clean_channel(channel + text)


func draw(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("Twitch channel").to_upper(), Controls.hint("restore"))
	var h := 26.0 if Ui.scale > 1 else 21.0
	var w := minf(440.0, r.size.x - 24.0)
	var x := roundf((Ui.W - w) / 2.0)
	var bw := maxf(110.0, ui.width_of(tr("Done").to_upper()) + 24.0)
	var y := r.position.y + Ui.below_title() + 2.0
	y = ui.wrap(c, tr("Type the name of the channel whose chat plays with you."), Vector2(x, y + Ui.px), w) - Ui.px + 6.0
	var field := Rect2(x, y, w - bw - 8.0, h)
	ui.register(field, "channel_name")
	c.draw_rect(field.grow(3), Ui.GOLD)
	ui.field(c, field, channel, tr("channel name"))
	ui.button(c, Rect2(x + w - bw, y, bw, h), "channel_done", tr("Done").to_upper(), "", true, null, true)
	ui.button(c, Rect2(x, r.end.y - 6.0 - h, w, h), "back", tr("Back").to_upper(), "", true, null, true)
