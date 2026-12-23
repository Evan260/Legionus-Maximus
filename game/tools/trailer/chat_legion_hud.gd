extends "res://tools/trailer/trailer_hud.gd"
## The trailer's interface with the chat names over the soldiers who carry them, for the chat legion short. The names are
## kept out of the top of the view, where the short's text sits, and the bottom and right, where a phone's video app lays its
## caption and buttons.

const TEXT_BOTTOM := 200.0
const APP_BAR := 110.0
const APP_SIDE := 36.0
## How much higher a name sits for each time larger the field is drawn, in screen pixels, to clear a larger soldier's head.
const LIFT := 12.0


func _scene() -> void:
	super._scene()
	var sim: Sim = main.sim
	if sim == null or main.screens.has(main.state):
		return
	# A window taller than the screen is shrunk to fit, which widens the view; only its middle, the shot's own size, is recorded.
	var shot := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	var edge := ((Ui.view - shot) / 2.0).max(Vector2.ZERO)
	_drawn_names(sim, [Rect2(0, 0, Ui.view.x, edge.y + TEXT_BOTTOM), Rect2(0, Ui.view.y - edge.y - APP_BAR, Ui.view.x, edge.y + APP_BAR),
		Rect2(0, 0, edge.x, Ui.view.y), Rect2(Ui.view.x - edge.x - APP_SIDE, 0, edge.x + APP_SIDE, Ui.view.y)])


## Hud._name_labels for a field that shots.gd's --zoom may draw larger: each name sits over its soldier where he is drawn,
## raised with his larger head, and the newest names are placed first, so the gold ones are the names joining now.
func _drawn_names(sim: Sim, avoid: Array) -> void:
	if Ui.px != _name_px or Ui.font() != _name_font:
		_name_w.clear()
		_name_px = Ui.px
		_name_font = Ui.font()
	var field: Transform2D = main.world.transform
	var lift := Vector2(0.0, LIFT * (main.world.scale.y - 1.0))
	var fresh := float(sim.b.chat.fresh_seconds)
	var n := 0
	for k in range(sim.soldiers.size() - 1, -1, -1):
		var u: Dictionary = sim.soldiers[k]
		if u.name != "":
			n = _name_entry(n, u.name, field * u.pos - lift, sim.time - float(u.named_at) < fresh, false)
	_names.resize(n)
	if n == 0:
		return
	# The first names join beside the commander, so unlike in a run they may cover him.
	for e in name_spots(_names, Ui.view, floori(sim.time / float(sim.b.chat.name_turn_seconds)), avoid):
		_plate(e.rect)
		text(e.name, Vector2(e.rect.position.x + 2.0, plate_baseline(e.name, e.rect.position.y + Ui.px + 1.0, Ui.px)), GOLD_LIGHT if e.fresh else CREAM)
