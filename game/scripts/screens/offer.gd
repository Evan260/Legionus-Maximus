class_name OfferScreen
extends RefCounted
## The demo's time limit on a phone or the website's build that sells the full game: buy it and march on with the same legion, or end the run.

var main: Node


func _init(owner_node: Node) -> void:
	main = owner_node


func activate(id: String) -> void:
	match id:
		"unlock":
			FullGame.buy()
		"not_now":
			main.sim.end_demo()
			main._finish_run()


## The buttons' width: the pause screen's, or wider when the price makes the unlock label longer.
func button_width() -> float:
	var label := Ui.width_at(Ui.unlock_label().to_upper(), Ui.px) + (32.0 if Ui.scale > 1 else 20.0)
	return minf(maxf(PauseScreen.button_width(), label), Ui.W - 16.0)


func draw(c: CanvasItem, ui: Ui) -> void:
	Ui.veil(c, 0.45)
	var h := 32.0 if Ui.scale > 1 else 22.0
	var w := button_width()
	# The block starts at the middle of the screen, below the achievement cards that slide in at the top right.
	var top := Ui.H / 2
	var minutes := int(float(main.balance.demo.seconds) / 60.0)
	ui.fit_text(c, (tr("The full game continues past %d minutes") % minutes).to_upper(), Ui.W - 16.0, Vector2(0, top - 8), Ui.CREAM, HORIZONTAL_ALIGNMENT_CENTER, Ui.W, true)
	ui.button(c, Rect2(Ui.W / 2 - w / 2, top, w, h), "unlock", Ui.unlock_label().to_upper(), "", not Ui.unlock_waits(), null, true)
	ui.button(c, Rect2(Ui.W / 2 - w / 2, top + h + 8, w, h), "not_now", tr("not now").to_upper(), "", true, null, true)
	ui.fit_text(c, Hud.run_line(main.sim), Ui.W - 16.0, Vector2(0, top + 2 * (h + 8) + 8), Ui.CREAM, HORIZONTAL_ALIGNMENT_CENTER, Ui.W, true)
