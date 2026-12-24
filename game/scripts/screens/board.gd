class_name BoardScreen
extends RefCounted
## A leaderboard, opened from the map's panel: the top 10 of the province's Endless or Decimatio board at a difficulty, or of
## today's daily board, with the player's own row below when they are not among them. Back goes to the map.

const TABS := ["endless", "decimatio", "daily"]

var main: Node
## The province whose boards are shown.
var province := ""
## The board's tab, one of TABS, and the difficulty of a province's board.
var tab := "endless"
var difficulty := "medium"
## What each board asked for since the screen opened has answered, by board, {} while it is on its way; a tab shown again asks nothing.
var _read := {}


func _init(owner_node: Node) -> void:
	main = owner_node
	Boards.fetched.connect(_fetched)


## Opens on `id`'s boards at the mode and difficulty the player last chose for it, else Endless at the difficulty chosen.
func open(id: String) -> void:
	var setup: Dictionary = main.run_setup
	province = id
	difficulty = setup.difficulty
	tab = "decimatio" if setup.province == id and setup.decimatio and not setup.endless else "endless"
	_read = {}
	main.state = "board"
	main.ui.focus = "tab:" + tab
	_show()


func board() -> String:
	return Boards.today() if tab == "daily" else Boards.board_id(province, tab, difficulty)


func activate(id: String) -> void:
	if id.begins_with("tab:"):
		tab = id.trim_prefix("tab:")
	elif id.begins_with("level:"):
		var k := clampi(Sim.DIFFICULTIES.find(difficulty) + int(id.trim_prefix("level:")), 0, Sim.DIFFICULTIES.size() - 1)
		difficulty = Sim.DIFFICULTIES[k]
	_show()


func _show() -> void:
	var b := board()
	if not _read.has(b):
		_read[b] = {}
		Boards.fetch(b)


func _fetched(b: String, data: Dictionary) -> void:
	if _read.has(b):
		_read[b] = data


static func tab_name(id: String) -> String:
	match id:
		"endless":
			return TranslationServer.translate("Endless")
		"decimatio":
			return TranslationServer.translate("Decimatio")
	return TranslationServer.translate("Daily")


## What the board shows in place of its rows, or "" when it has rows to show.
static func message(data: Dictionary) -> String:
	if data.is_empty():
		return TranslationServer.translate("Loading…")
	if data.has("error"):
		return TranslationServer.translate("Leaderboard unavailable")
	if (data.get("top", []) as Array).is_empty():
		return TranslationServer.translate("No scores yet")
	return ""


## The player's own row when they are on the board, as `name`, but not in its top 10, else {}.
static func own_row(data: Dictionary, name: String) -> Dictionary:
	var you: Variant = data.get("you")
	if not you is Dictionary:
		return {}
	for row in data.get("top", []):
		if is_mine(row, you, name):
			return {}
	return you


## Whether a top 10 row is the player's own; tied scores share a rank, so the name tells them apart.
static func is_mine(row: Dictionary, you: Variant, name: String) -> bool:
	return you is Dictionary and int(row.rank) == int(you.rank) and int(row.score) == int(you.score) and str(row.name) == name


func draw(c: CanvasItem, ui: Ui) -> void:
	var s := Ui.scale
	var title := tr("Leaderboard").to_upper()
	var r := ui.frame(c, title, Controls.hint("pick"))
	var x := r.position.x + 12.0
	var w := r.size.x - 24.0
	var where: String = Boards.today().trim_prefix("daily:") if tab == "daily" else str(main.content.provinces[province].name).to_upper()
	ui.fit_text(c, where, w - ui.width_of(title) - 12.0, Vector2(0, r.position.y + 8 + 8 * s), Ui.INK, HORIZONTAL_ALIGNMENT_RIGHT, r.end.x - 12.0)
	var h := 22.0 if s > 1 else 16.0
	var y := r.position.y + Ui.below_title()
	var at := x
	for id in TABS:
		var label := tab_name(id).to_upper()
		var bw := maxf(70.0 * s, ui.width_of(label) + 16.0)
		_pill(c, ui, Rect2(at, y, bw, h), "tab:" + id, label, tab == id)
		at += bw + 4.0
	if tab != "daily":
		_levels(c, ui, Rect2(at + 8.0, y, r.end.x - 12.0 - at - 8.0, h))
	_table(c, ui, Rect2(x, y + h + 8.0, w, r.end.y - 6.0 - (y + h + 8.0)))


## A button that shows whether it is the one chosen, filled red when it is.
func _pill(c: CanvasItem, ui: Ui, b: Rect2, id: String, label: String, chosen: bool) -> void:
	ui.button(c, b, id, "" if chosen else label, "", true, null, true)
	if chosen:
		c.draw_rect(b.grow(-2.0), Ui.RED)
		ui.fit_text(c, label, b.size.x - 8.0, Vector2(b.position.x, Ui.label_y(b, label)), Ui.CREAM, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


## The difficulty between its arrows, at the right of `row`; an arrow with no difficulty past it is greyed out.
func _levels(c: CanvasItem, ui: Ui, row: Rect2) -> void:
	var widest := 0.0
	for l in MapScreen.LEVELS:
		widest = maxf(widest, ui.width_of(tr(l[1]).to_upper()))
	var arrow := maxf(row.size.y, ui.width_of("<") + 14.0)
	var name_w := minf(widest + 12.0, row.size.x - 2.0 * arrow - 8.0)
	var right := Rect2(row.end.x - arrow, row.position.y, arrow, row.size.y)
	var mid := Rect2(right.position.x - 4.0 - name_w, row.position.y, name_w, row.size.y)
	var left := Rect2(mid.position.x - 4.0 - arrow, row.position.y, arrow, row.size.y)
	var k := Sim.DIFFICULTIES.find(difficulty)
	ui.button(c, left, "level:-1", "<", "", k > 0, null, true)
	ui.button(c, right, "level:1", ">", "", k < Sim.DIFFICULTIES.size() - 1, null, true)
	var name: String = tr(MapScreen.LEVELS[k][1]).to_upper()
	ui.fit_text(c, name, mid.size.x, Vector2(mid.position.x, Ui.label_y(mid, name)), Ui.INK, HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)


## The board's rows in `area`: a heading, the top 10, and the player's own row after a gap when they are further down.
func _table(c: CanvasItem, ui: Ui, area: Rect2) -> void:
	var data: Dictionary = _read.get(board(), {})
	var said := message(data)
	if said != "":
		ui.text(c, said, Vector2(area.position.x, area.position.y + area.size.y * 0.4), Ui.BROWN, HORIZONTAL_ALIGNMENT_CENTER, area.size.x)
		return
	# A heading, ten rows, half a row's gap and the player's own row.
	var step := minf(Ui.leading() + 3.0, floorf(area.size.y / 12.5))
	var heads := [tr("Score"), tr("Kills"), tr("Time")]
	var num_w := ui.width_of("999999") + 16.0
	var cols: Array = []
	for head in heads:
		cols.append(maxf(num_w, ui.width_of(head) + 16.0))
	var rank_w := ui.width_of("9999") + 10.0
	var name_w: float = area.size.x - rank_w - cols[0] - cols[1] - cols[2]
	var y := area.position.y + Ui.px
	var at: float = area.position.x + rank_w + name_w
	for k in heads.size():
		at += cols[k]
		ui.text(c, heads[k], Vector2(0, y), Ui.BROWN, HORIZONTAL_ALIGNMENT_RIGHT, at)
	var you: Variant = data.get("you")
	var name := Boards.player_name()
	for row in data.top:
		y += step
		_row(c, ui, y, step, area, [rank_w, name_w] + cols, [str(int(row.rank)), str(row.name), str(int(row.score)), str(int(row.kills)), MapScreen.clock(float(row.seconds))], is_mine(row, you, name))
	var own := own_row(data, name)
	if not own.is_empty():
		y += step * 1.5
		_row(c, ui, y, step, area, [rank_w, name_w] + cols, [str(int(own.rank)), name if name != "" else "-", str(int(own.score)), "", ""], true)


## One row of the board at baseline `y`: the rank and name on the left, the numbers right-aligned in their columns; the player's own is marked.
func _row(c: CanvasItem, ui: Ui, y: float, step: float, area: Rect2, widths: Array, cells: Array, mine: bool) -> void:
	if mine:
		c.draw_rect(Rect2(area.position.x - 3.0, y - Ui.px - 1.0 - floorf((step - Ui.leading()) / 2.0), area.size.x + 6.0, step), Color(Ui.RED, 0.18))
	var col := Ui.RED if mine else Ui.INK
	ui.text(c, cells[0], Vector2(area.position.x, y), Ui.BROWN)
	ui.text(c, Ui.clip(cells[1], widths[1] - 8.0), Vector2(area.position.x + widths[0], y), col)
	var at: float = area.position.x + widths[0] + widths[1]
	for k in range(2, cells.size()):
		at += widths[k]
		ui.text(c, cells[k], Vector2(0, y), col, HORIZONTAL_ALIGNMENT_RIGHT, at)
