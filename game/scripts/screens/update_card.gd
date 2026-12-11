class_name UpdateCard
extends RefCounted
## The card in the window's top left corner that offers a new version of the copy sold on slowsundaygames.com: "Update &
## restart" once Updater has one unpacked and waiting, or a link to the download page when this copy cannot update itself in
## place. It shows on the camp, and on the map while the text is at its normal size (large text's provinces and labels fill
## that corner of the map), screens the game reopens just as they were after the restart. A run is never saved, so the card
## waits for the camp. Closing it leaves a waiting update to install when the game is closed, and a newer update opens it
## again. --update-card shows it with a pretend version 1.0.1 ready, and --update-card=out as a link.

const BUTTON := "update"
const CLOSE := "update_close"
const SCREENS := ["camp", "map"]
## The gap between the card and the window's corner, and between its edge and what is inside it.
const MARGIN := 6.0
const PAD := 6.0

var main: Node
var closed := false
## Set once "Update & restart" is pressed, so the button waits while the files are swapped.
var pressed := false


func _init(owner_node: Node) -> void:
	main = owner_node
	Updater.update_ready.connect(_on_update_ready)


func _on_update_ready(_version: String) -> void:
	closed = false
	pressed = false


## The card's line and its button's label, or [] while there is nothing to offer.
func words() -> Array:
	var ready_version: String = Updater.ready_version
	var out: String = Updater.available_version
	if main.args.has("update-card"):
		if str(main.args["update-card"]) == "out":
			out = "1.0.1"
		else:
			ready_version = "1.0.1"
	if ready_version != "":
		return [tr("Version %s is ready") % ready_version, tr("Update & restart")]
	if out != "":
		return [tr("Version %s is out") % out, tr("Download")]
	return []


## Whether the card is on screen; a phone's back button holds the corner, and a phone never updates itself this way.
func shown() -> bool:
	return not closed and not Touch.phone and main.state in SCREENS and (main.state != "map" or Ui.scale == 1) and not words().is_empty()


## The card's panel in the centred box's pixels, or an empty rect while it is not shown, for screens that keep labels clear of it.
func rect() -> Rect2:
	if not shown():
		return Rect2()
	var said := words()
	return layout(said[0], str(said[1]).to_upper(), space()).panel


static func owns(id: String) -> bool:
	return id == BUTTON or id == CLOSE


## Where the card may go, as its top left corner and the widest it may be: at the window's corner, and on the camp stopping
## short of the camp's name, or below the warning that the last save failed while that shows.
func space() -> Rect2:
	var at := Touch.inset_tl - Ui.offset + Vector2.ONE * MARGIN
	var w := 280.0 if Ui.scale > 1 else 200.0
	if main.state == "camp":
		if Profile.last_save_failed:
			at.y = maxf(at.y, CampScreen.warning_plate().end.y + MARGIN)
		else:
			w = minf(w, CampScreen.title_plate().position.x - 8.0 - at.x)
	return Rect2(at, Vector2(w, 0.0))


## Where the card's parts go for its words in `within`, in the centred box's pixels: its panel, the room and size of its
## line, which takes two lines when one is too narrow, the close button beside the line and the button across the foot.
static func layout(line: String, label: String, within: Rect2) -> Dictionary:
	var big := Ui.scale > 1
	var side := 20.0 if big else 14.0
	var bh := 28.0 if big else 20.0
	var w := maxf(Ui.width_at(line, Ui.px) + side + 2.0 * PAD + 4.0, Ui.width_at(label, Ui.px) + 12.0 + 2.0 * PAD)
	w = minf(w, within.size.x)
	var room := w - side - 2.0 * PAD - 4.0
	var text: Dictionary = Ui.block(line, room, 2)
	var text_h := maxf(mini(int(text.lines), 2) * Ui.lead_for(int(text.size)), side - 2.0)
	var at := within.position
	var panel := Rect2(at, Vector2(w, PAD + text_h + 4.0 + bh + PAD))
	return {"panel": panel, "room": room, "size": text.size, "close": Rect2(panel.end.x - 4.0 - side, at.y + 4.0, side, side),
		"button": Rect2(at.x + PAD, panel.end.y - PAD - bh, w - 2.0 * PAD, bh)}


func draw(c: CanvasItem, ui: Ui) -> void:
	if not shown():
		return
	var said := words()
	var label := str(said[1]).to_upper()
	var lay := layout(said[0], label, space())
	var panel: Rect2 = lay.panel
	ui.panel(c, panel)
	ui.wrap_fit(c, said[0], Vector2(panel.position.x + PAD, panel.position.y + PAD + int(lay.size) * 3 / 4), lay.room, Ui.INK, 2)
	ui.close_button(c, lay.close, CLOSE)
	ui.button(c, lay.button, BUTTON, label, "", not pressed, null, true)
	# Keys step from the card back down to the screen's first button: the camp's march, or the province the map shows.
	var home := "march" if main.state == "camp" else "prov:" + str(main.screens.map.selected)
	ui.link(BUTTON, Vector2.DOWN, home)
	ui.link(BUTTON, Vector2.RIGHT, CLOSE)
	ui.link(CLOSE, Vector2.DOWN, BUTTON)
	ui.link(CLOSE, Vector2.LEFT, BUTTON)


func activate(id: String) -> void:
	if id == CLOSE:
		closed = true
		return
	if Updater.ready_version == "":
		if Updater.available_page != "":
			OS.shell_open(Updater.available_page)
		closed = true
		return
	pressed = true
	if not Updater.install_and_restart():
		closed = true
		main._store_said("update_failed")
