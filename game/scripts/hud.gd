class_name Hud
extends Node2D
## Everything drawn over the field: the top bar, the vows sworn, the testudo charge, the favour of the gods, the chieftain's health and the level-up, god, supply and vow choices.
## The title, pause, summary, settings and camp are screens drawn through the shared Ui.

const LAUREL := preload("res://assets/icons/laurel.png")
const W := 640.0
const H := 360.0
const INK := Color(0.16, 0.1, 0.08)
const CREAM := Color(1.0, 0.95, 0.82)
const PARCH := Color(0.96, 0.9, 0.76)
const PARCH_DARK := Color(0.82, 0.7, 0.52)
const GOLD := Color(0.91, 0.69, 0.25)
const GOLD_LIGHT := Color(1.0, 0.89, 0.59)
const RED := Color(0.72, 0.18, 0.14)
## The colour of a choice's rarity tier, from common (none) to imperial, none of them the gold of the selection.
const TIER_COLOURS := [Color(0, 0, 0, 0), Color(0.45, 0.75, 1.0), Color(0.95, 0.55, 0.15), Color(0.8, 0.35, 1.0)]
const BROWN_TEXT := Color(0.5, 0.36, 0.22)
const MUTED := Color(0.7, 0.66, 0.6)

const EDGE := 26.0
## How wide the run's line at the top left may be, so it ends before the chieftain's name and health bar in the middle.
const RUN_LINE_ROOM := 200.0
## How far above its foot an objective's name is written when it is on screen, clear of its sprite.
const LABEL_RISE := {"camp": 56.0, "column": 50.0, "grove": 40.0, "fort": 76.0, "altar": 62.0}
## The build panel on the left of the level-up and pause screens: its left edge, its top and foot between the top bar and the testudo, its width at each text size, its inner margin, and the icon sides it tries, largest first, until everything fits.
const BUILD_X := 8.0
const BUILD_TOP := 30.0
const BUILD_FOOT := 316.0
const BUILD_W := 144.0
const BUILD_W_BIG := 172.0
const BUILD_PAD := 4.0
const BUILD_ICONS := [24.0, 22.0, 20.0, 18.0, 16.0]
const PIP_DARK := Color(0.32, 0.26, 0.2)
## The choice panel on the right of the level-up: the icon sides and the room between its lines it tries, roomiest first, its buttons' height and the gap between them, the room for the arrow between a number now and next, and the colour of its history.
const PANEL_ROOMS := [[48.0, 2.0], [40.0, 1.0], [32.0, 0.0]]
const PANEL_BUTTON_H := 16.0
const PANEL_BUTTON_GAP := 3.0
const ARROW_W := 9.0
const HISTORY := Color(0.84, 0.78, 0.66)
## The level-up's rows at the normal text size: their width, the gap between them, the top of the first, and the height of each when there are three or four.
const ROW_W := 320.0
const ROW_GAP := 5.0
const ROW_TOP := 72.0
const ROW_H3 := 62.0
const ROW_H4 := 56.0
const ROW_ICON := 32.0
## Large text: the rows run across the screen's safe area between the top bar and the corners, each with its icon, name, level and description. Their widest and tallest, the gap between them, the room inside them, the icon sides they try, largest first, and the share of the text size a capital stands above its line.
const BIG_ROW_W := 760.0
const BIG_ROW_H := 88.0
const BIG_ROW_GAP := 4.0
const BIG_ROW_PAD := 3.0
const BIG_ICONS := [64.0, 48.0, 32.0]
const BIG_GLYPH := 0.75
## A phone's buttons under the large rows: their widest, and the narrowest that still sits between the testudo and the favour before the row moves up above them.
const BIG_BUTTON_W := 210.0
const BIG_BUTTON_LOW := 80.0
## The icon of each supply cart reward.
const SUPPLY_ICONS := {"free_choice": "glory", "heal": "medicus", "magnet": "magnet"}
## The icon of an altar's row for walking away, the legion's eagle marching on.
const REFUSE_ICON := "eagle"
## The dark red each sworn vow's icon stands on under the top bar.
const VOW_RED := Color(0.42, 0.09, 0.07, 0.9)
## The most lines the store's answer gives its first line and the line under it.
const STORE_HEAD_LINES := 3
const STORE_BODY_LINES := 4
## The store's answers that open the full game, which the panel crowns with a laurel.
const UNLOCKED := ["purchased", "restored", "redeemed"]
## The dim plate under a label, which lets the field show through.
const PLATE := Color(0.08, 0.05, 0.04, 0.55)
## How far text keeps from a phone's round buttons.
const BUTTON_CLEAR := 4.0
## The most lines a notice takes at the text size before it steps down to the smallest size.
const NOTICE_LINES := 4
## How far down the view the god's name, and the chieftain's fall and the victory, are written, as a share of its height.
const GOD_Y := 0.24
const BANNER_Y := 0.3
## The most chat names written over the legion at once.
const NAME_LABELS := 12
## How far above a soldier's feet his name is written, clear of his helmet.
const NAME_RISE := 30.0
## The commander's sprite round his feet, which the names keep off.
const COMMANDER_KEEP := Rect2(-19, -44, 38, 46)
## The colour of a fallen soldier's name, over his body and in the fall feed.
const FALLEN_NAME := Color(1.0, 0.6, 0.5)
## The most lines the fall feed shows.
const FEED_LINES := 4

var main: Node
var ui: Ui
var icons := {}
var choice_rects: Array = []
## The build panel's icons as last drawn, as [rect, id], so a tap on one can open its details.
var build_cells: Array = []
## The buttons under a choice on a phone, which stand in for its keys, as {id: rect}.
var touch_buttons := {}
## The dim plates under this frame's labels, in view pixels, which the world reads to keep its damage numbers out from under them.
var plates: Array[Rect2] = []
# Where the drawing in progress has its origin, so a plate drawn inside a phone's insets is listed where it shows.
var _drawn_at := Vector2.ZERO
## The achievement cards, drawn above the phone's touch buttons, which are drawn over the rest of the HUD.
var _cards: Node2D
# The chat names that could be written this frame, as {name, rect, fresh, fell}, kept from frame to frame so a big legion builds none anew.
var _names: Array = []
# Each chat name's width at the text size and font it was measured in.
var _name_w := {}
var _name_px := 0
var _name_font: Font


func _ready() -> void:
	_cards = Node2D.new()
	_cards.name = "Cards"
	_cards.z_index = 1
	_cards.draw.connect(_draw_cards)
	add_child(_cards)


## The level-up icon of an id, loaded the first time it is drawn.
func icon_of(id: String) -> Texture2D:
	if not icons.has(id):
		var path := "res://assets/icons/%s.png" % main.sim.content.icon_key(id)
		icons[id] = load(path) if ResourceLoader.exists(path) else null
	return icons[id]


## A supply cart reward's icon, loaded the first time it is drawn.
func supply_icon(id: String) -> Texture2D:
	var key := "supply:" + id
	if not icons.has(key):
		icons[key] = load("res://assets/icons/%s.png" % SUPPLY_ICONS[id])
	return icons[key]


## A vow's icon from its art in content.json, or the walk-away row's, loaded the first time it is drawn.
func vow_icon(id: String) -> Texture2D:
	var key := "vow:" + id
	if not icons.has(key):
		var name := REFUSE_ICON
		if id != "refuse":
			for art in main.sim.content.vows[id].get("art", []):
				if str(art).begins_with("icon:"):
					name = str(art).trim_prefix("icon:")
		var path := "res://assets/icons/%s.png" % name
		icons[key] = load(path) if ResourceLoader.exists(path) else null
	return icons[key]


func _process(_dt: float) -> void:
	queue_redraw()
	if _cards:
		_cards.queue_redraw()


func text(s: String, pos: Vector2, col: Color = CREAM, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, shade := true, size := 0) -> void:
	var sz := size if size > 0 else Ui.px
	if shade:
		draw_string(Ui.font(), pos + Vector2(Ui.scale, Ui.scale), s, align, width, sz, INK)
	draw_string(Ui.font(), pos, s, align, width, sz, col)


## A text on a dim plate, for the corner labels that sit over snow, sand and dark trees alike.
func plated_text(s: String, pos: Vector2, col: Color = CREAM, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, size := 0) -> void:
	var sz := size if size > 0 else Ui.px
	_plate(plate_rect(s, pos, align, width, sz))
	text(s, Vector2(pos.x, plate_baseline(s, pos.y, sz)), col, align, width, true, sz)


## The baseline a plated text written at `y` is drawn at, its letters in the middle of a line's height.
static func plate_baseline(s: String, y: float, size: int) -> float:
	return Ui.middle(y - size - 1.0, Ui.lead_for(size) + 1.0, s, size)


## The plate under a text written at `pos` with its baseline there, as `plated_text` draws it.
static func plate_rect(s: String, pos: Vector2, align: HorizontalAlignment, width: float, size: int) -> Rect2:
	var w := Ui.width_at(s, size)
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x = pos.x + width - w
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x = pos.x + (width - w) / 2.0
	return holding(Rect2(x - 3.0, pos.y - size - 1.0, w + 6.0, Ui.lead_for(size) + 1.0), s, plate_baseline(s, pos.y, size), size)


## A plate grown to hold every letter of a text drawn on it with its baseline at `y`, since a tall accent can reach past a line's height.
static func holding(r: Rect2, s: String, y: float, size: int) -> Rect2:
	var rows := Ui.ink_rows(s, size)
	if rows.x >= rows.y:
		return r
	return r.merge(Rect2(r.position.x, y + rows.x, r.size.x, rows.y - rows.x))


## A dim plate under a label, listed in `plates` in view pixels so the battle's numbers keep out from under it.
func _plate(r: Rect2) -> void:
	draw_rect(r, PLATE)
	plates.append(Rect2(r.position + _drawn_at, r.size))


func wrap_text(s: String, pos: Vector2, width: float, col: Color) -> void:
	var y := pos.y
	for line in Ui.lines_of(s, width):
		text(line, Vector2(pos.x, y), col, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		y += Ui.leading()


func panel(r: Rect2, fill: Color = PARCH) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, fill)
	draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), PARCH_DARK, false, 1.0)


func _draw() -> void:
	if main == null:
		return
	Ui.fit_view(get_viewport_rect().size)
	plates.clear()
	_scene()
	if main.store_answer != "":
		_store_answer()


func _draw_cards() -> void:
	if main == null:
		return
	_card(_cards)


## Where the cards that slide in at the top right start, below a phone's pause button.
func _card_top() -> float:
	var top := 44.0 if Ui.scale == 1 else 68.0
	if main.sim != null:
		top += score_room(main.sim)
	var pause: Dictionary = touch_layout().get("pause", {})
	if not pause.is_empty():
		top = maxf(top, pause.centre.y + pause.radius + 6.0)
	return top


## Where the achievement card stands once slid in, or an empty rect while none shows.
func card_rect() -> Rect2:
	if not Steamworks.card_visible(main.state):
		return Rect2()
	var big := Ui.scale > 1
	var w := 190.0 if not big else 280.0
	# A long name takes a second line, and the card grows to hold it.
	var name_lines := mini(Ui.block(str(Steamworks.card.name).to_upper(), w - 40.0, 2).lines, 2)
	var h := 16.0 + (1.0 + name_lines) * Ui.leading() + (4.0 if big else 0.0)
	return Rect2(Ui.view.x - 6.0 - Touch.inset_br.x - w, _card_top(), w, h)


## An achievement card sliding in at the top right, a parchment panel with a laurel, over whatever is on screen.
func _card(c: CanvasItem) -> void:
	var card: Dictionary = Steamworks.card
	if not Steamworks.card_visible(main.state):
		return
	var r := card_rect()
	var h := r.size.y
	var room := r.size.x - 40.0
	r.position.x = lerpf(Ui.view.x + 2.0, r.position.x, Steamworks.card_slide())
	ui.panel(c, r)
	var wreath: Texture2D = LAUREL
	c.draw_texture(wreath, (r.position + Vector2(18.0, h / 2.0) - wreath.get_size() / 2.0).round())
	var tx := r.position.x + 34.0
	ui.fit_text(c, tr("Achievement").to_upper(), room, Vector2(tx, r.position.y + 6.0 + Ui.px * 3 / 4), BROWN_TEXT)
	ui.wrap_fit(c, str(card.name).to_upper(), Vector2(tx, r.position.y + 6.0 + Ui.px * 3 / 4 + Ui.leading()), room, INK, 2)


## What the panel says for each answer of the store, and for an update that could not be installed; nothing for a purchase the player closed on a phone.
static func store_lines(result: String) -> Array:
	match result:
		"update_failed":
			return [TranslationServer.translate("The update will try again when you close the game")]
		"purchased":
			return [TranslationServer.translate("Thank you for buying the full game!"),
				TranslationServer.translate("The whole campaign is open to you now, and your legion marches on just as you left it.")]
		"restored":
			return [TranslationServer.translate("The full game is unlocked again. Welcome back!")]
		"pending":
			return [TranslationServer.translate("Your purchase is waiting for its payment. The full game opens as soon as it goes through.")]
		"error":
			return [TranslationServer.translate("The purchase did not go through. Please try again later.")]
		"unavailable":
			return [TranslationServer.translate("The store cannot be reached right now. Please try again later.")]
		"not_found":
			return [TranslationServer.translate("No purchase of the full game was found for this account.")]
		"busy":
			return [TranslationServer.translate("That was a lot of tries in a short time. Please wait a few minutes and try again.")]
		"cancelled":
			# On a phone this means the player backed out, which needs no message; on the website the wait ran out.
			if FullGame.website():
				return [TranslationServer.translate("The payment wasn't finished, so the full game is still locked. If you did pay, it unlocks the next time you start the game.")]
		"wrong_code":
			return [TranslationServer.translate("That code isn't right, or it has run out. Please check it, or send a new one.")]
		"not_bought":
			return [TranslationServer.translate("That email address hasn't bought the full game. Please use the address you paid with.")]
		"redeemed":
			return [TranslationServer.translate("Your code worked, and the full game is unlocked. Enjoy!")]
		"refused":
			return [FullGame.refusal]
	return []


static func store_card_width() -> float:
	return 240.0 if Ui.scale == 1 else 360.0


static func store_answer_button_width() -> float:
	return minf(PauseScreen.button_width(), store_card_width() - 16.0)


## Where the store's answer goes: its panel in the middle of the screen, the room for its words, and the button that closes it.
static func store_answer_rects(result: String) -> Dictionary:
	var lines := store_lines(result)
	var w := store_card_width()
	var room := w - (42.0 if result in UNLOCKED else 16.0)
	var head: Dictionary = Ui.block(str(lines[0]), room, STORE_HEAD_LINES)
	var words := 12.0 + mini(head.lines, STORE_HEAD_LINES) * Ui.lead_for(head.size)
	if lines.size() > 1:
		var body: Dictionary = Ui.block(str(lines[1]), room, STORE_BODY_LINES)
		words += 3.0 + mini(body.lines, STORE_BODY_LINES) * Ui.lead_for(body.size)
	var bh := 32.0 if Ui.scale > 1 else 22.0
	var size := Vector2(w, words + bh + 8.0)
	var panel := Rect2(((Vector2(Ui.W, Ui.H) - size) / 2.0).floor(), size)
	var bw := store_answer_button_width()
	return {"panel": panel, "words": words, "room": room,
		"button": Rect2(floorf(panel.get_center().x - bw / 2.0), panel.position.y + words, bw, bh)}


## The store's answer in the middle of the screen over whatever is open, and its button is the only one that takes a press until it is closed.
func _store_answer() -> void:
	var result: String = main.store_answer
	var lines := store_lines(result)
	var r := store_answer_rects(result)
	draw_set_transform(Ui.offset)
	Ui.veil(self, 0.45)
	ui.panel(self, r.panel)
	var laurel := result in UNLOCKED
	if laurel:
		draw_texture(LAUREL, (r.panel.position + Vector2(18.0, r.words / 2.0) - LAUREL.get_size() / 2.0).round())
	var tx: float = r.panel.position.x + (34.0 if laurel else 8.0)
	var y := ui.wrap_fit(self, str(lines[0]), Vector2(tx, r.panel.position.y + 6.0 + Ui.px * 3 / 4), r.room, BROWN_TEXT if lines.size() > 1 else INK, STORE_HEAD_LINES)
	if lines.size() > 1:
		ui.wrap_fit(self, str(lines[1]), Vector2(tx, y + 3.0), r.room, INK, STORE_BODY_LINES)
	ui.begin()
	ui.button(self, r.button, "store_ok", tr("Continue").to_upper(), "", true, null, true)
	ui.end()
	draw_set_transform(Vector2.ZERO)


## A small wreath of gold leaves around a dot.
func _laurel(c: Vector2) -> void:
	for side in [-1.0, 1.0]:
		for i in 6:
			var a := deg_to_rad(120.0 + 20.0 * i)
			var p := c + Vector2(cos(a) * side, -sin(a)) * 8.0
			draw_rect(Rect2(floorf(p.x) - 1.0, floorf(p.y) - 1.0, 3, 3), GOLD if i % 2 == 0 else GOLD_LIGHT)
			draw_rect(Rect2(floorf(p.x) - 1.0, floorf(p.y) + 2.0, 3, 1), INK)
	draw_rect(Rect2(c.x - 2.0, c.y - 2.0, 4, 4), RED)


func _scene() -> void:
	var sim: Sim = main.sim
	if main.screens.has(main.state):
		# The summary's frame covers the middle of the top bar but not its ends, so only the pause screen and the offer keep it.
		if main.state in ["pause", "offer"]:
			_top_bar(sim)
		ui.begin()
		draw_set_transform(Ui.offset)
		main.screens[main.state].draw(self, ui)
		main.update_card.draw(self, ui)
		ui.end()
		return
	var white := sim.flash()
	if white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Ui.view), Color(1, 1, 1, white * float(sim.b.chief_death.flash)))
	_top_bar(sim)
	var choosing := Game.choosing(main.state)
	# The boss names and objective badges would sit on the choice's heading and cards, so they wait until it is made.
	if not choosing:
		var bosses := boss_names(sim)
		for b in bosses:
			text(b.name, Vector2(b.rect.position.x, b.rect.position.y + Ui.px), GOLD_LIGHT)
		if sim.triumph_left <= 0.0:
			# The names' shading and the badges' glow reach past their rects, so the names keep a margin.
			var avoid: Array = bosses.map(func(b: Dictionary) -> Rect2: return b.rect.grow(4.0))
			var chief := chieftain_rect(sim)
			if chief.has_area():
				avoid.append(chief)
			for banner in [god_banner_rect(sim), chief_banner_rect(sim)]:
				if banner.has_area():
					avoid.append(banner)
			for line in _fall_feed(sim, _right_edge(Ui.view.x - Touch.inset_tl.x - Touch.inset_br.x)):
				avoid.append(Rect2(line.rect.position + Touch.inset_tl, line.rect.size).grow(2.0))
			_name_labels(sim, avoid + _objective_arrows(sim, avoid))
	_god_banner(sim)
	_chief_banner(sim)
	_victory_banner(sim)
	if choosing:
		_choices(sim)


## The top bar and the corners, drawn inside the part of the screen clear of a phone's rounded corners and camera.
func _top_bar(sim: Sim) -> void:
	var safe := Ui.view - Touch.inset_tl - Touch.inset_br
	draw_set_transform(Touch.inset_tl)
	_drawn_at = Touch.inset_tl
	_top_bar_in(sim, safe.x, safe.y)
	draw_set_transform(Vector2.ZERO)
	_drawn_at = Vector2.ZERO


## The touch buttons laid out this frame, or none off a phone.
func touch_layout() -> Dictionary:
	return main.touch_pad.layout if main.touch_pad != null else {}


## The touch buttons on screen, which the run's warnings keep clear of; they are drawn only while the battle goes on.
func _buttons() -> Dictionary:
	return touch_layout() if main.state == "play" else {}


## Where the right-hand words of the top bar end, left of a phone's pause button.
func _right_edge(W: float) -> float:
	var pause: Dictionary = touch_layout().get("pause", {})
	if pause.is_empty() or main.state != "play":
		return W - 10.0
	return minf(W - 10.0, pause.centre.x - pause.radius - 6.0 - Touch.inset_tl.x)


## The province and difficulty of the run, as the top bar writes them under the level.
static func run_line(sim: Sim) -> String:
	return ("%s, %s" % [sim.content.provinces[sim.province].name, TranslationServer.translate(sim.difficulty.capitalize())]).to_upper()


func _top_bar_in(sim: Sim, W: float, H: float) -> void:
	var big := Ui.scale > 1
	draw_rect(Rect2(8, 6, W - 16, 7), INK)
	var fill := (W - 18) * clampf(float(sim.xp) / sim.xp_next, 0.0, 1.0)
	draw_rect(Rect2(9, 7, fill, 5), GOLD)
	draw_rect(Rect2(9, 7, fill, 1), GOLD_LIGHT)
	var secs := int(sim.time)
	var y1 := 16.0 + 8.0 * Ui.scale
	var y2 := y1 + (11.0 if not big else 20.0)
	# A choice on screen keeps only the level and the legion up here; its cards and heading take the rest.
	var choosing := Game.choosing(main.state)
	plated_text((tr("Level %d") % sim.level).to_upper(), Vector2(10, y1))
	if not (choosing and big):
		plated_text("%02d:%02d" % [secs / 60, secs % 60], Vector2(0, y1), CREAM, HORIZONTAL_ALIGNMENT_CENTER, W)
	var right := _right_edge(W)
	plated_text((tr("Legion %d") % (sim.soldiers.size() + 1)).to_upper(), Vector2(0, y1), CREAM, HORIZONTAL_ALIGNMENT_RIGHT, right)
	if not choosing:
		plated_text((tr("Kills %d") % sim.kills).to_upper(), Vector2(0, y2), CREAM, HORIZONTAL_ALIGNMENT_RIGHT, right)
		if not sim.vows.is_empty():
			plated_text((tr("Score %d") % sim.score()).to_upper(), Vector2(0, y2 + y2 - y1), CREAM, HORIZONTAL_ALIGNMENT_RIGHT, right)
		if not main.screens.has(main.state):
			var line := run_line(sim)
			var size := Ui.fit_size(line, RUN_LINE_ROOM)
			plated_text(Ui.clip(line, RUN_LINE_ROOM, size), Vector2(10, y2), MUTED, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
			_vow_strip(sim)
			for fell in _fall_feed(sim, right):
				plated_text(fell.text, fell.at, FALLEN_NAME)
	# The pause and summary screens write their key hints along the bottom, so the bottom row is left to them.
	if main.screens.has(main.state):
		_chieftain_line(sim, W, y1, big)
		return
	# A large choice keeps only the testudo's and the favour's pictures down here, so its buttons and hints fit between them.
	var bare := choosing and big
	# A phone's testudo and gods buttons carry their own charge rings, so the bottom corners keep only the timber.
	if not Touch.phone:
		_testudo_charge(sim, H, bare)
		_favour(sim, W, H, bare)
	if not bare:
		_timber(sim, W, H)
	_timber_keys(sim, W, H)
	if choosing:
		return
	_health(sim, Vector2(W, H))
	_chieftain_line(sim, W, y1, big)


## The sworn vows under the run line at the top left, in the safe area's coordinates: each icon's square, where the score's multiplier is written, and the plate round them all; empty with no vow sworn.
static func vow_strip_layout(sim: Sim) -> Dictionary:
	if sim.vows.is_empty():
		return {}
	var big := Ui.scale > 1
	var y2 := 16.0 + 8.0 * Ui.scale + (11.0 if not big else 20.0)
	var mult := vow_mult_text(sim)
	var w := Ui.width_at(mult, Ui.px)
	var side := 16.0 * Ui.scale
	var gap := 2.0 * Ui.scale
	# Many vows at large text take the small icons, so the strip ends where the run line may, clear of the chieftain's bar.
	if sim.vows.size() * (side + gap) + 4.0 * Ui.scale + w > RUN_LINE_ROOM:
		side = 16.0
		gap = 2.0
	var top := y2 + 3.0 + Ui.scale * 2.0
	var squares: Array = []
	for k in sim.vows.size():
		squares.append(Rect2(10.0 + k * (side + gap), top, side, side))
	var x: float = squares[-1].end.x + 4.0 * Ui.scale
	return {"squares": squares, "mult": mult, "mult_at": Vector2(x, plate_baseline(mult, top + side / 2.0 + Ui.px / 2.0, Ui.px)),
		"plate": Rect2(8.0, top - 2.0, x + w + 2.0 - 8.0, side + 4.0)}


## The vows' multiplier on the run's score as the strip writes it, such as "x1.65".
static func vow_mult_text(sim: Sim) -> String:
	return "x" + ("%.2f" % sim.vow_score_mult()).rstrip("0").rstrip(".")


## The sworn vows' icons on dark red under the run line, with the multiplier they put on the score, so a viewer sees what the run has sworn.
func _vow_strip(sim: Sim) -> void:
	var lay := vow_strip_layout(sim)
	if lay.is_empty():
		return
	_plate(lay.plate)
	for k in sim.vows.size():
		var r: Rect2 = lay.squares[k]
		draw_rect(r.grow(1.0), INK)
		draw_rect(r, VOW_RED)
		var icon := vow_icon(sim.vows[k])
		if icon != null:
			draw_texture_rect(icon, r, false)
	text(lay.mult, lay.mult_at, GOLD_LIGHT)


## The baseline of the chieftain's line: under the clock, or with large text on a row of its own under the run line.
static func chieftain_y(y1: float, big: bool) -> float:
	return y1 + (11.0 if not big else 20.0 + Ui.leading())


## Whether the chieftain's line shows anything: his health, the time won in endless mode or the warning that he is coming.
static func chieftain_line_shown(sim: Sim) -> bool:
	return sim.horde.chieftain_index() >= 0 or (sim.endless and sim.endless_since >= 0.0) or (sim.time > float(sim.b.chieftain_at) - 30.0 and sim.horde.chieftain_id == -1)


## How far down the edge badges keep, clear of the top bar and the chieftain's line.
static func badges_top(sim: Sim) -> float:
	var y1 := 16.0 + 8.0 * Ui.scale
	if chieftain_line_shown(sim):
		var below := chieftain_y(y1, Ui.scale > 1) + 12.0
		return maxf(below, y1 + score_room(sim)) + Touch.inset_tl.y
	return y1 + (22.0 if Ui.scale > 1 else 11.0) + score_room(sim) + Touch.inset_tl.y


## The height the score's line adds under the kills once a vow is sworn.
static func score_room(sim: Sim) -> float:
	if sim.vows.is_empty():
		return 0.0
	return 20.0 if Ui.scale > 1 else 11.0


## The chieftain's health under the clock, the time won in endless mode, or the warning that he is coming.
func _chieftain_line(sim: Sim, W: float, y1: float, big: bool) -> void:
	var ci := sim.horde.chieftain_index()
	var y3 := chieftain_y(y1, big)
	var line := chieftain_line_text(sim)
	if line == "":
		return
	var lay := chieftain_line_layout(line, Ui.view, _buttons())
	text(lay.text, Vector2(0, y3), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, W, true, lay.size)
	if ci >= 0:
		draw_rect(Rect2(W / 2 - 101, y3 + 4, 202, 6), INK)
		draw_rect(Rect2(W / 2 - 100, y3 + 5, 200 * clampf(sim.horde.e_hp[ci] / sim.horde.e_max[ci], 0, 1), 4), RED)


## The words under the clock: the chieftain's name while he lives, the time won in endless mode, his coming, or "" for none.
static func chieftain_line_text(sim: Sim) -> String:
	if sim.horde.chieftain_index() >= 0:
		return chief_name(sim).to_upper()
	if sim.endless and sim.endless_since >= 0.0:
		var extra := int(sim.endless_seconds())
		return (TranslationServer.translate("Endless  +%d:%02d") % [extra / 60, extra % 60]).to_upper()
	if sim.time > float(sim.b.chieftain_at) - 30.0 and sim.horde.chieftain_id == -1:
		return (TranslationServer.translate("The %s is coming") % chief_name(sim)).to_upper()
	return ""


## How the chieftain's line is written, as `fitted_line` gives it, centred in the safe area under the top bar.
static func chieftain_line_layout(line: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	var safe := view - Touch.inset_tl - Touch.inset_br
	return fitted_line(line, Touch.inset_tl.x + safe.x / 2.0, Touch.inset_tl.y + chieftain_y(16.0 + 8.0 * Ui.scale, Ui.scale > 1), view, buttons)


## The testudo's charge at the bottom left, gold when it is ready, with its name beside it.
func _testudo_charge(sim: Sim, H: float, bare: bool) -> void:
	var ready := sim.testudo_charge >= 1.0 and sim.testudo_left <= 0.0
	var shield := icon_of("testudo")
	if shield != null:
		draw_texture(shield, Vector2(8, H - 42), Color.WHITE if ready or sim.testudo_left > 0.0 else Color(0.5, 0.5, 0.5))
	if sim.testudo_forsworn():
		forsworn_slash(self, Rect2(8, H - 42, 32, 32))
		if not bare:
			plated_text(tr("Forsworn").to_upper(), Vector2(46, H - 6), MUTED)
		return
	draw_rect(Rect2(8, H - 9, 34, 4), INK)
	var charge := 1.0 if sim.testudo_left > 0.0 else sim.testudo_charge
	draw_rect(Rect2(9, H - 8, 32 * charge, 2), GOLD if ready or sim.testudo_left > 0.0 else PARCH_DARK)
	if not bare:
		plated_text((tr("Testudo") if sim.testudo_left <= 0.0 else tr("Hold!")).to_upper(), Vector2(46, H - 6), GOLD_LIGHT if ready or sim.testudo_left > 0.0 else Color(0.7, 0.66, 0.6))


## A red stroke across a picture of the testudo, which a vow has sworn the legion off.
static func forsworn_slash(c: CanvasItem, r: Rect2) -> void:
	var a := r.position + Vector2(r.size.x * 0.15, r.size.y * 0.85)
	var z := r.position + Vector2(r.size.x * 0.85, r.size.y * 0.15)
	var w := maxf(2.0, roundf(r.size.x / 10.0))
	c.draw_line(a, z, INK, w + 2.0)
	c.draw_line(a, z, RED, w)


## Where the timber's logs go and the baseline of its count: above the testudo's name, or in the bottom-left corner on a phone.
static func timber_spot(H: float) -> Vector2:
	return Vector2(8, H - 6.0) if Touch.phone else Vector2(46, H - 8.0 - Ui.leading() - 4.0)


## The logs of timber the legion carries, gold once there are enough for a palisade, and the notice when there are not.
func _timber(sim: Sim, W: float, H: float) -> void:
	var atlas: Atlas = main.world.atlas
	var cost := int(sim.b.palisade.cost)
	var enough := sim.timber >= cost
	var at := timber_spot(H)
	var y := at.y
	if atlas != null and atlas.props.has("timber"):
		var f := atlas.prop_frame("timber")
		var r: Rect2 = f[0]
		draw_texture_rect_region(atlas.texture, Rect2(Vector2(at.x, y - r.size.y + 2.0), r.size), r, Color.WHITE if enough else Color(0.75, 0.72, 0.68))
	text(str(sim.timber), Vector2(at.x + 20.0, y), GOLD_LIGHT if enough else CREAM)
	var bridge_cost := int(sim.b.bridge.cost)
	if sim.ravine_near:
		_bridge_cost(Vector2(at.x + 20.0 + Ui.width_at(str(sim.timber), Ui.px) + 6.0, y), bridge_cost, sim.timber >= bridge_cost)
	var line := ""
	var refused: Dictionary = sim.bridge_refused
	if not refused.is_empty() and sim.time - float(refused.at) < float(sim.b.bridge.notice_seconds) and float(refused.at) >= sim.palisade_refused_at:
		line = tr("No ravine ahead to bridge") if refused.why == "ravine" else tr("Not enough timber: %d needed") % int(sim.b.bridge.cost)
	elif sim.wall_refused_at > sim.palisade_refused_at and sim.time - sim.wall_refused_at < float(sim.b.wall.notice_seconds):
		line = tr("Not enough timber: %d needed") % int(sim.b.wall.cost)
	elif sim.palisade_refused_at >= 0.0 and sim.time - sim.palisade_refused_at < float(sim.b.palisade.notice_seconds):
		line = tr("Not enough timber: %d needed") % cost
	if line != "":
		var said := notice_layout(line.to_upper(), Ui.view, _buttons())
		_notice(said, -Touch.inset_tl)
	if sim.bridge_here and main.state == "play":
		var hint := bridge_hint(sim.timber, bridge_cost)
		var lay := bridge_hint_layout(str(hint.text).to_upper(), Ui.view, _buttons())
		var r: Rect2 = lay.rect
		r.position -= Touch.inset_tl
		_plate(r)
		text(lay.text, Vector2(0, lay.y - Touch.inset_tl.y), GOLD_LIGHT if hint.enough else MUTED, HORIZONTAL_ALIGNMENT_CENTER, W, true, lay.size)


## The hint at a ravine's lip: the key and the cost, or with too little timber the cost and what the legion has.
static func bridge_hint(timber: int, cost: int) -> Dictionary:
	if timber >= cost:
		return {"text": Controls.hint("bridge") + "  " + TranslationServer.translate("(%d timber)") % cost, "enough": true}
	return {"text": Controls.hint("bridge") + ": " + TranslationServer.translate("%d timber, you have %d") % [cost, timber], "enough": false}


## A small plank bridge and the timber a bridge costs, beside the legion's timber while a ravine is on screen.
func _bridge_cost(at: Vector2, cost: int, enough: bool) -> void:
	var wood := Color(0.62, 0.42, 0.24) if enough else Color(0.5, 0.45, 0.4)
	var k := float(Ui.scale)
	var top := at.y - Ui.px * 0.5 - 3.5 * k
	draw_rect(Rect2(at.x - 1, top - 1, 12 * k + 2, 7 * k + 2), INK)
	for n in 4:
		draw_rect(Rect2(at.x + n * 3.0 * k, top, 2 * k, 7 * k), wood)
	draw_rect(Rect2(at.x, top + k, 12 * k, k), wood.lightened(0.3))
	draw_rect(Rect2(at.x, top + 5 * k, 12 * k, k), wood.darkened(0.3))
	text(str(cost), Vector2(at.x + 12 * k + 4.0, at.y), GOLD_LIGHT if enough else CREAM)


## The keys that spend timber, listed at the bottom right above the favour, each lit once the legion has its cost.
func _timber_keys(sim: Sim, W: float, H: float) -> void:
	# A phone's buttons show what each work costs and whether there is timber enough.
	if main.state != "play" or Touch.phone:
		return
	for spot in timber_key_spots(sim, W, H):
		var line: Dictionary = spot[0]
		plated_text(str(line.text).to_upper(), Vector2(0, spot[1].position.y + Ui.px + 1.0), GOLD_LIGHT if line.enough else MUTED, HORIZONTAL_ALIGNMENT_RIGHT, W - 8.0)


## Where the palisade, wall and bridge keys are written at the bottom right, from the bottom up, as [line, plate rect].
static func timber_key_spots(sim: Sim, W: float, H: float) -> Array:
	var out: Array = []
	var y := H - 46.0
	var lines := timber_keys(sim.b, sim.timber)
	lines.reverse()
	for line in lines:
		var w := Ui.width_at(str(line.text).to_upper(), Ui.px)
		out.append([line, Rect2(W - 8.0 - w - 3.0, y - Ui.px - 1.0, w + 6.0, Ui.leading() + 1.0)])
		y -= Ui.leading() + 2.0
	return out


## The palisade, wall and bridge keys with the timber each costs, and whether the legion has that much.
static func timber_keys(balance: Dictionary, timber: int) -> Array:
	var out: Array = []
	for row in [["build", "palisade", balance.palisade], ["wall", "wall", balance.wall], ["bridge", "bridge", balance.bridge]]:
		var cost := int(row[2].cost)
		out.append({"text": Controls.part(Controls.shown(row[0]), row[1]) + "  (%d)" % cost, "enough": timber >= cost})
	return out


## The favour of the gods at the bottom right: a wreath over a bar that fills with kills, glowing with the key to call them once full.
func _favour(sim: Sim, W: float, H: float, bare := false) -> void:
	var gods := sim.gods
	var ready := gods.full(sim.b)
	var share := clampf(float(gods.favour) / maxf(1.0, gods.need(sim.b)), 0.0, 1.0)
	var c := Vector2(W - 25.0, H - 24.0)
	if ready:
		var pulse := 0.5 + 0.5 * sin(sim.time * 6.0)
		draw_circle(c, 14.0 + 3.0 * pulse, Color(1.0, 0.85, 0.4, 0.18 + 0.2 * pulse))
		draw_circle(c, 9.0, Color(1.0, 0.95, 0.7, 0.35 + 0.3 * pulse))
	_laurel(c)
	draw_rect(Rect2(W - 42, H - 9, 34, 4), INK)
	draw_rect(Rect2(W - 41, H - 8, 32 * share, 2), GOLD_LIGHT if ready else GOLD)
	if bare:
		return
	plated_text(tr("Favour").to_upper(), Vector2(0, H - 6), GOLD_LIGHT if ready else Color(0.7, 0.66, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, W - 46)
	if ready and main.state == "play":
		plated_text(Controls.hint("pray").to_upper(), Vector2(0, H - 6 - Ui.leading() - 2.0), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, W - 46)


## Where each thing along the bottom of the screen stands, with the commander's health bar between them all.
static func bottom_layout(view: Vector2) -> Dictionary:
	var W := view.x
	var H := view.y
	var px := float(Ui.px)
	var lead := Ui.leading()
	var testudo_w := maxf(Ui.width_at(TranslationServer.translate("Testudo").to_upper(), Ui.px), Ui.width_at(TranslationServer.translate("Hold!").to_upper(), Ui.px))
	var testudo := Rect2(8, H - 42, 38 + testudo_w, 42)
	var timber_at := timber_spot(H)
	var timber := Rect2(timber_at.x, timber_at.y - 14.0, 30 + 12 * Ui.scale + Ui.width_at("999", Ui.px) + Ui.width_at("99", Ui.px), 16)
	var favour_w := Ui.width_at(TranslationServer.translate("Favour").to_upper(), Ui.px)
	var favour := Rect2(W - 46 - favour_w, H - 42, 38 + favour_w, 42)
	var pray_w := Ui.width_at(Controls.hint("pray").to_upper(), Ui.px)
	var pray := Rect2(W - 46 - pray_w, H - 6 - lead - px, pray_w, px + 2)
	var notice := Rect2(0, H * 0.7 - px, W, lead)
	var left_end := maxf(testudo.end.x, timber.end.x)
	var room := minf(W / 2.0 - left_end, favour.position.x - W / 2.0) - 10.0
	var half := minf(110.0 if Ui.scale == 1 else 150.0, room)
	var bar_h := px + 2.0
	var health := Rect2(W / 2.0 - half, H - 3.0 - bar_h, half * 2.0, bar_h)
	var bridge := Rect2(0, pray.position.y - lead - 2.0, W, px + 2)
	return {"health": health, "testudo": testudo, "timber": timber, "favour": favour, "pray": pray, "notice": notice, "bridge": bridge}


## The colour of the health bar: a flash of bright red just after a blow, red below a quarter of his health, green otherwise.
static func health_colour(share: float, since_hit: float) -> Color:
	if since_hit < 0.2:
		return Color(1.0, 0.42, 0.36)
	if share < 0.25:
		return RED
	return Color(0.42, 0.66, 0.28)


var _last_hp := -1.0
var _hit_at := -1e9


## The commander's health in a big bar along the bottom of the screen, with the numbers on it.
func _health(sim: Sim, safe: Vector2) -> void:
	var c: Dictionary = sim.commander
	# A clock behind the last blow is a new run's, so the last run's blow does not flash the bar.
	if sim.time < _hit_at:
		_hit_at = -1e9
	elif c.hp < _last_hp:
		_hit_at = sim.time
	_last_hp = c.hp
	var since := sim.time - _hit_at
	var share := clampf(c.hp / maxf(1.0, c.max_hp), 0.0, 1.0)
	var r: Rect2 = bottom_layout(safe).health
	var low := share < 0.25
	var flashing := since < 0.2
	draw_rect(r.grow(1), RED if flashing or (low and fmod(sim.time, 0.8) < 0.4) else INK)
	draw_rect(r, Color(0.2, 0.08, 0.06))
	var fill := health_colour(share, since)
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * share), r.size.y)), fill)
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * share), 1)), fill.lightened(0.35))
	var label := "%d / %d" % [ceili(c.hp), ceili(c.max_hp)]
	text(label, Vector2(r.position.x, health_label_y(r, label)), CREAM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## The baseline of the numbers on the commander's health bar, their drawn letters in its middle at every text size.
static func health_label_y(r: Rect2, label: String) -> float:
	return Ui.middle(r.position.y, r.size.y, label)


## The name of this province's last enemy (the war chief, a king, the shah or the queen), as the HUD calls him.
## The places the edge badges point to: the objectives and the fort, and the chieftain while he lives, as
## [kind, position, name, unit], the last two set only for the chieftain.
static func targets_of(sim: Sim) -> Array:
	var out: Array = sim.objectives.targets()
	# The desert's grove is a sacred well, named and pictured as one on its badge.
	if sim.objectives.well():
		for k in out.size():
			if out[k][0] == "grove":
				out[k] = ["grove", out[k][1], TranslationServer.translate(objective_name("grove", sim)).to_upper(), "", "well"]
	var ci := sim.chieftain_index()
	if ci >= 0:
		out.append(["chieftain", sim.horde.e_pos[ci], chief_name(sim).to_upper(), sim.horde.kind_ids[sim.horde.e_kind[ci]]])
	for altar in sim.horde.altars:
		if not altar.open:
			out.append(["altar", altar.pos, TranslationServer.translate("Altar of vows").to_upper(), "", "vow_shrine"])
	return out


static func chief_name(sim: Sim) -> String:
	var kind: String = sim.horde.chief_kind if sim.horde.chief_kind != "" else "chieftain"
	return str(sim.content.enemies[kind].name)


## The chieftain's sprite on screen in screen pixels, so the objective badges stand clear of him; empty when he is not alive.
func chieftain_rect(sim: Sim) -> Rect2:
	var h: Horde = sim.horde
	var ci := h.chieftain_index()
	if ci < 0:
		return Rect2()
	var atlas: Atlas = main.world.atlas
	var type: String = h.kind_ids[h.e_kind[ci]]
	var size := Vector2(112, 112)
	if atlas != null and atlas.units.has(type):
		var f: Array = atlas.units[type].idle.south.frames[0]
		size = Vector2(f[2], f[3])
	var p: Vector2 = h.e_pos[ci] - sim.commander.pos + Ui.view / 2.0
	return Rect2(p - Vector2(size.x / 2.0, size.y), size).intersection(Rect2(Vector2.ZERO, Ui.view))


## Each elite's name over his head, as {name, rect} in screen pixels, drawn here so it follows the text size.
func boss_names(sim: Sim) -> Array:
	var out: Array = []
	var h: Horde = sim.horde
	var atlas: Atlas = main.world.atlas
	var screen := Rect2(Vector2.ZERO, Ui.view)
	for id in h.elite_ids:
		var i := h.e_id.find(id)
		if i < 0 or h.e_tag[i] == Horde.CHIEF:
			continue
		var type: String = h.kind_ids[h.e_kind[i]]
		var tall: float = (atlas.units[type].idle.south.frames[0][3] if atlas != null and atlas.units.has(type) else 40.0) * float(sim.content.enemies[type].get("scale", 1.0))
		var p: Vector2 = h.e_pos[i] - sim.commander.pos + Ui.view / 2.0
		var name := str(sim.content.enemies[type].name).to_upper()
		var w := Ui.width_at(name, Ui.px)
		var r := Rect2((p + Vector2(-w / 2.0, -tall - 6.0 - Ui.px)).round(), Vector2(w, Ui.leading()))
		if screen.intersects(r):
			out.append({"name": name, "rect": r})
	return out


## Whether the name of the god just called is on screen.
func _god_banner_shown(sim: Sim) -> bool:
	var last: Dictionary = sim.gods.last
	return not last.is_empty() and main.state == "play" and sim.time - float(last.at) <= float(sim.b.gods.banner_seconds) and sim.content.gods.has(last.id)


## The screen rect the god's name covers while it shows, so the objective badges stand clear of it; empty otherwise.
func god_banner_rect(sim: Sim) -> Rect2:
	if not _god_banner_shown(sim):
		return Rect2()
	var lay := god_banner_layout(str(sim.content.gods[sim.gods.last.id].name).to_upper(), Ui.view, _buttons())
	var r: Rect2 = lay.rect
	return Rect2(r.position, Vector2(r.size.x + 3.0, lay.size * 1.2 + 3.0)).grow(4.0)


## How the god's name is written, as `banner_layout` gives it: three times the text size, smaller for a long name.
static func god_banner_layout(name: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	return banner_layout(name, Ui.px * 3, Ui.px, view.y * GOD_Y, view, buttons)


## The name of the god just called, written large across the screen as his power lands.
func _god_banner(sim: Sim) -> void:
	if not _god_banner_shown(sim):
		return
	var last: Dictionary = sim.gods.last
	var age := sim.time - float(last.at)
	var secs := float(sim.b.gods.banner_seconds)
	var a := clampf(minf(age * 4.0, (secs - age) * 2.0), 0.0, 1.0)
	var name := str(sim.content.gods[last.id].name).to_upper()
	var size: int = god_banner_layout(name, Ui.view, _buttons()).size
	var y := Ui.view.y * GOD_Y
	draw_string(Ui.font(), Vector2(3, y + 3), name, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(INK, a))
	draw_string(Ui.font(), Vector2(0, y), name, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(GOLD_LIGHT, a))


## The great VICTORY across the field while the legion holds its triumph, between two laurel wreaths, with the province's name below.
func _victory_banner(sim: Sim) -> void:
	if sim.triumph_left <= 0.0 or main.state != "play":
		return
	var a := clampf(sim.triumph_t * 3.0, 0.0, 1.0)
	var grow := 1.0 + 0.25 * (1.0 - clampf(sim.triumph_t * 2.5, 0.0, 1.0))
	var word := tr("Victory").to_upper()
	var wreath := LAUREL.get_size() * Ui.scale
	var gap := 6.0 * Ui.scale
	var settled: int = victory_layout(word, Ui.view, _buttons()).size
	var size := int(settled * grow)
	var y := Ui.view.y * BANNER_Y
	var w := Ui.font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var won := won_line_layout((tr("%s is won") % str(sim.content.provinces[sim.province].name)).to_upper(), Ui.view, _buttons())
	var won_y := y + Ui.leading() + Ui.px * 0.6
	# The band is set round the word and the line under it as one block, so the two sit in its middle.
	var rows := Ui.letter_rows(word, size)
	var block := Vector2(y + rows.x, won_y + Ui.letter_rows(won.text, won.size).y)
	var band := size * 1.6 + Ui.leading()
	draw_rect(Rect2(0, roundf((block.x + block.y - band) / 2.0), Ui.view.x, band), Color(INK, 0.45 * a))
	draw_string(Ui.font(), Vector2(4, y + 4), word, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(INK, a))
	draw_string(Ui.font(), Vector2(0, y), word, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(GOLD_LIGHT, a))
	for side in [-1.0, 1.0]:
		var at := Vector2(Ui.view.x / 2.0 + side * (w / 2.0 + gap + wreath.x / 2.0), y + (rows.x + rows.y) / 2.0)
		draw_texture_rect(LAUREL, Rect2((at - wreath / 2.0).round(), wreath), false, Color(1, 1, 1, a))
	draw_string(Ui.font(), Vector2(0, won_y), won.text, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, won.size, Color(CREAM, a))


## How the victory's word is written, as `banner_layout` gives it: five times the text size, smaller when it and a wreath either side would not fit.
static func victory_layout(word: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	return banner_layout(word, Ui.px * 5, Ui.px * 2, view.y * BANNER_Y, view, buttons, (LAUREL.get_size().x + 6.0) * Ui.scale)


## How the line under the victory naming the province won is written, as `fitted_line` gives it.
static func won_line_layout(line: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	return fitted_line(line, view.x / 2.0, view.y * BANNER_Y + Ui.leading() + Ui.px * 0.6, view, buttons)


## Whether the chieftain's fall is written across the screen.
static func chief_banner_shown(sim: Sim) -> bool:
	return sim.chief_fallen_at >= 0.0 and sim.triumph_left <= 0.0 and sim.time - sim.chief_fallen_at < float(sim.b.chief_death.banner_seconds)


static func chief_banner_line(sim: Sim) -> String:
	return TranslationServer.translate("The %s has fallen") % chief_name(sim)


## How the chieftain's banner is written, as `banner_layout` gives it: as large as a god's name, smaller for a long name.
static func chief_banner_layout(line: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	return banner_layout(line, Ui.px * 3, Ui.px, view.y * BANNER_Y, view, buttons)


## The dark band the chieftain's banner lies on, so the objective badges stand clear of it; empty when it is not shown.
func chief_banner_rect(sim: Sim) -> Rect2:
	if not chief_banner_shown(sim):
		return Rect2()
	var line := chief_banner_line(sim).to_upper()
	var size: int = chief_banner_layout(line, Ui.view, _buttons()).size
	var rows := Ui.letter_rows(line, size)
	return Rect2(0, roundf(Ui.view.y * BANNER_Y + (rows.x + rows.y - size * 1.7) / 2.0), Ui.view.x, size * 1.7)


## The chieftain's fall written large across the field over a dark band.
func _chief_banner(sim: Sim) -> void:
	if not chief_banner_shown(sim) or main.state != "play":
		return
	var age := sim.time - sim.chief_fallen_at
	var secs := float(sim.b.chief_death.banner_seconds)
	var a := clampf(minf(age * 6.0, (secs - age) * 2.0), 0.0, 1.0)
	var line := chief_banner_line(sim).to_upper()
	var size: int = chief_banner_layout(line, Ui.view, _buttons()).size
	var y := Ui.view.y * BANNER_Y
	draw_rect(chief_banner_rect(sim), Color(INK, 0.5 * a))
	draw_string(Ui.font(), Vector2(3, y + 3), line, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(INK, a))
	draw_string(Ui.font(), Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, Ui.view.x, size, Color(GOLD_LIGHT, a))


func _notice_text(kind: String, sim: Sim) -> String:
	return notice_line(kind, sim)


## The widest span centred on `mid` (the view's middle when left out) that the rows from `top` to `bottom` have inside the screen's edges and clear of any of a phone's round buttons standing in those rows.
static func room_across(view: Vector2, buttons: Dictionary, top: float, bottom: float, mid := -1.0) -> float:
	var c := view.x / 2.0 if mid < 0.0 else mid
	var half := minf(c - maxf(12.0, Touch.inset_tl.x + 4.0), view.x - c - maxf(12.0, Touch.inset_br.x + 4.0))
	for id in buttons:
		var at: Vector2 = buttons[id].centre
		var reach: float = buttons[id].radius + BUTTON_CLEAR
		if at.y + reach > top and at.y - reach < bottom:
			half = minf(half, absf(at.x - c) - reach)
	return maxf(0.0, half * 2.0)


## How a notice under the legion is written, as {lines, size, rect} in view pixels, wrapped to the room its rows have.
static func notice_layout(s: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	var size := Ui.px
	var lines := Ui.lines_of(s, room_across(view, {}, 0.0, 0.0), size)
	var rect := _notice_rect(lines, size, view)
	# A narrower notice takes more lines and rises into rows where other buttons stand, so it is fitted again until it clears them.
	for k in 6:
		var room := room_across(view, buttons, rect.position.y, rect.end.y)
		if rect.size.x <= room:
			break
		size = Ui.block(s, room, NOTICE_LINES).size
		lines = Ui.lines_of(s, room, size)
		rect = _notice_rect(lines, size, view)
	return {"lines": lines, "size": size, "rect": rect}


## The rect a notice's lines cover: from under the legion down to just above the bottom row, rising when it is too tall to fit.
static func _notice_rect(lines: Array, size: int, view: Vector2) -> Rect2:
	var w := 0.0
	for line in lines:
		w = maxf(w, Ui.width_at(line, size))
	var h := Ui.lead_for(size) * lines.size()
	var safe := view - Touch.inset_tl - Touch.inset_br
	var low := Touch.inset_tl.y + safe.y - bottom_band(safe)
	return Rect2((view.x - w) / 2.0, minf(view.y * 0.7 - size, low - h - 2.0), w, h)


## Writes a notice laid out by `notice_layout`, moved by `shift` when drawn inside the insets.
func _notice(lay: Dictionary, shift := Vector2.ZERO) -> void:
	var r: Rect2 = lay.rect
	var size: int = lay.size
	for k in lay.lines.size():
		text(lay.lines[k], Vector2(r.position.x, r.position.y + size + Ui.lead_for(size) * k) + shift, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true, size)


## A line centred on `mid` with its baseline at `y`, in view pixels, as {text, size, rect}: at the text size, or at the smallest size and then cut with dots when it does not fit its room.
static func fitted_line(s: String, mid: float, y: float, view: Vector2, buttons: Dictionary, pad := 0.0) -> Dictionary:
	var room := room_across(view, buttons, y - Ui.px, y - Ui.px + Ui.leading(), mid) - 2.0 * pad
	var size := Ui.fit_size(s, room)
	var shown := Ui.clip(s, room, size)
	var w := Ui.width_at(shown, size)
	return {"text": shown, "size": size, "rect": Rect2(mid - w / 2.0 - pad, y - Ui.px, w + 2.0 * pad, Ui.leading())}


## How the hint at a ravine's lip is written, as `fitted_line` gives it, with its plate as the rect and its baseline as `y`.
static func bridge_hint_layout(said: String, view: Vector2, buttons: Dictionary) -> Dictionary:
	var safe := view - Touch.inset_tl - Touch.inset_br
	var row: Rect2 = bottom_layout(safe).bridge
	var lay := fitted_line(said, Touch.inset_tl.x + safe.x / 2.0, Touch.inset_tl.y + row.position.y + Ui.px, view, buttons, 4.0)
	var plate := Rect2(lay.rect.position.x, Touch.inset_tl.y + row.position.y - 1.0, lay.rect.size.x, row.size.y + 2.0)
	lay.y = Ui.middle(plate.position.y, plate.size.y, lay.text, lay.size)
	lay.rect = holding(plate, lay.text, lay.y, lay.size)
	return lay


## How a banner across the view with its baseline at `y` is written, as {size, rect}: at `most` when it fits, smaller down to `least` until it and `beside` px either side fit the room its rows have.
static func banner_layout(line: String, most: int, least: int, y: float, view: Vector2, buttons: Dictionary, beside := 0.0) -> Dictionary:
	var size := most
	while size > least and Ui.width_at(line, size) + 2.0 * beside > room_across(view, buttons, y - size, y - size + Ui.lead_for(size)):
		size -= 1
	var w := Ui.width_at(line, size) + 2.0 * beside
	return {"size": size, "rect": Rect2((view.x - w) / 2.0, y - size, w, Ui.lead_for(size))}


## The words of a notice, translated; the desert's sacred well is seized where an altar is burnt.
static func notice_line(kind: String, sim: Sim) -> String:
	var well := sim.objectives.well()
	match kind:
		"camp":
			return TranslationServer.translate("The eagle is ours again")
		"column":
			return TranslationServer.translate("The column joins the legion")
		"grove":
			if well:
				return TranslationServer.translate("The sacred well is ours: fewer barbarians for a minute")
			return TranslationServer.translate("The sacred grove burns: fewer barbarians for a minute")
		"cart_tip":
			return TranslationServer.translate("A supply cart: march into it to choose a free level-up, healing or every coin pulled in")
		"altar_tip":
			return TranslationServer.translate("An altar of vows: march into it to swear a harder battle for a higher score")
		"grove_tip":
			if well:
				return TranslationServer.translate("Stand at the sacred well to seize it: a free level-up and fewer barbarians for a minute")
			return TranslationServer.translate("Stand at the grove's altar to burn it: a free level-up and fewer barbarians for a minute")
		"chieftain":
			return TranslationServer.translate("The %s falls: now hold the fort") % chief_name(sim)
		"roar":
			return TranslationServer.translate("The %s roars in fury") % chief_name(sim)
		"testudo":
			return TranslationServer.translate("Raise the testudo!")
		"vow_sworn":
			var id: String = sim.vows.back()
			return TranslationServer.translate("%s sworn: %s") % [sim.content.vows[id].name, vow_hardship(sim, id)]
		"chat_elite":
			return TranslationServer.translate("Chat sent an elite!")
		"ambush":
			return TranslationServer.translate("Ambush: war bands close in on both flanks")
		"feint":
			return TranslationServer.translate("The %s turns and runs: beware a trick") % chief_name(sim)
		"feint_turn":
			return TranslationServer.translate("A feint: his warriors turn and rush back")
		"volleys":
			return TranslationServer.translate("The %s raises his hand: step out of the marked rings") % chief_name(sim)
		"javelins":
			return TranslationServer.translate("Hidden men hurl javelins: step out of the marked rings")
		"sluice":
			return TranslationServer.translate("The %s opens the sluices: the marked ground floods") % chief_name(sim)
		"lancers":
			return TranslationServer.translate("The %s sends his lancers: get out of the marked lane") % chief_name(sim)
		"steppe_fire":
			return TranslationServer.translate("The %s sets the steppe alight: get out of the marked ground") % chief_name(sim)
		"canal":
			return TranslationServer.translate("Cross the canals by their bridges, or fell palms for timber to bridge them")
		"ravine":
			return TranslationServer.translate("Fell trees for timber, then bridge the ravine at its edge")
		"fort_barred":
			return TranslationServer.translate("The fort is yours once the %s falls") % chief_name(sim)
	if sim.chieftain_index() >= 0:
		return TranslationServer.translate("A Roman fort is in sight: slay the %s, then hold it") % chief_name(sim)
	return TranslationServer.translate("A Roman fort is in sight: hold it")

## The sprite drawn inside each target's badge.
const BADGE_ICON := {"camp": "eagle_standard", "grove": "altar", "column": "supply_cart", "fort": "fort_gate"}


## The radius of the dark disc an edge arrow carries its target's picture on.
static func badge_radius() -> float:
	var r := 14.0 if Ui.scale == 1 else 17.0
	# A phone's badges stand without words beside them, so the picture is what has to be read.
	return roundf(r * 1.25) if Touch.phone else r


## The strip along the bottom of the screen that the arrows keep out of, for the testudo, timber, favour and health bar.
static func bottom_band(view: Vector2) -> float:
	var parts := bottom_layout(view)
	return view.y - minf(parts.bridge.position.y, minf(parts.testudo.position.y, parts.favour.position.y)) + 2.0


## How far an edge arrow's point stands out from its disc.
static func tip_length() -> float:
	var t := 10.0 if Ui.scale == 1 else 12.0
	return roundf(t * 1.25) if Touch.phone else t


## The room a badge's centre may stand in so its disc and its pulsing point both stay inside `area`.
static func badge_room(area: Rect2, dir: Vector2) -> Rect2:
	var radius := badge_radius()
	var reach := (radius + tip_length() * 1.15 + 3.0) * dir
	var lo := Vector2(maxf(radius, -reach.x), maxf(radius, -reach.y)) + Vector2.ONE * 3.0
	var hi := Vector2(maxf(radius, reach.x), maxf(radius, reach.y)) + Vector2.ONE * 3.0
	return Rect2(area.position + lo, area.size - lo - hi)


## The middle of the screen, where the legion stands, which the arrows' labels keep out of.
static func centre_keep_out(view: Vector2) -> Rect2:
	return Rect2(view / 2.0 - Vector2(60, 45), Vector2(120, 90))


## Where each target's edge badge and label go, or just its name over it when on screen, every one clear of the others,
## of the middle of the screen and of the `avoid` rects (the bosses' names).
static func arrow_layout(targets: Array, cpos: Vector2, view: Vector2, top: float, metre := 16.0, avoid: Array = [], low := -1.0) -> Array:
	var radius := badge_radius()
	if low < 0.0:
		low = bottom_band(view)
	var out: Array = []
	var placed: Array = avoid.duplicate()
	placed.append(centre_keep_out(view))
	# The badges go down first, so the labels written after them step round every badge.
	for t in targets:
		var off: Vector2 = t[1] - cpos
		var extra := {"title": str(t[2]) if t.size() > 2 else "", "unit": str(t[3]) if t.size() > 3 else "", "icon": str(t[4]) if t.size() > 4 else ""}
		if Rect2(Vector2.ZERO, view).grow(-EDGE).has_point(view / 2.0 + off):
			# The chieftain on screen needs no label, since his health bar under the clock names him.
			if t[0] != "chieftain":
				out.append({"kind": t[0], "off": off, "on_screen": true, "badge": Rect2(), "foot": view / 2.0 + off - Vector2(0, LABEL_RISE.get(t[0], 50.0))}.merged(extra))
			continue
		# The badge and its point stay below the top bar and above the bridge hint and the rest of the bottom row.
		var room := badge_room(Rect2(Touch.inset_tl.x, top, view.x - Touch.inset_tl.x - Touch.inset_br.x, view.y - top - low), off.normalized())
		var c := _on_room_edge(room, view / 2.0, off)
		var box := Rect2(c - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		# A badge that would cover another moves to the nearest clear spot, a step in from the edge of the screen or along it.
		c = _clear_spot(room, c, radius, placed)
		box.position = c - Vector2.ONE * radius
		var to_side := minf(absf(c.x - room.position.x), absf(c.x - room.end.x))
		var to_floor := minf(absf(c.y - room.position.y), absf(c.y - room.end.y))
		var along := Vector2(0, 1) if to_side <= to_floor else Vector2(1, 0)
		c = box.get_center()
		placed.append(box)
		var dir := off.normalized()
		var tip_at := c + dir * (radius + tip_length() * 0.7)
		placed.append(Rect2(tip_at, Vector2.ZERO).grow(radius * 0.5))
		out.append({"kind": t[0], "off": off, "on_screen": false, "centre": c, "dir": dir, "badge": box, "along": along}.merged(extra))
	for l in out:
		var name: String = l.title if l.title != "" else TranslationServer.translate(_name_key(l.kind)).to_upper()
		var dist := "" if l.on_screen else TranslationServer.translate("%d m") % int(l.off.length() / metre)
		if l.on_screen:
			var nw := Ui.width_at(name, Ui.px)
			l.label = _free_spot(Rect2(l.foot.x - nw / 2.0, l.foot.y - Ui.px, nw, Ui.leading()), placed, view, top, low, 2)
		elif Touch.phone:
			# On a phone's small screen a name and distance beside each edge badge would crowd the middle, where the legion fights.
			l.label = Rect2()
		else:
			var nw := Ui.width_at(name, Ui.px)
			var spot := _beside_badge(l, maxf(nw, Ui.width_at(dist, Ui.px)), 2, placed, view, top, low)
			if spot.is_empty():
				# With no room for two lines beside the badge the name goes alone, as close to the badge as it fits.
				dist = ""
				spot = _beside_badge(l, nw, 1, placed, view, top, low)
			if spot.is_empty():
				var b: Rect2 = l.badge
				l.label = _free_spot(Rect2(b.get_center() - Vector2(nw / 2.0, b.size.y / 2.0 + Ui.leading() + 2.0), Vector2(nw, Ui.leading())), placed, view, top, low, 12, true)
			else:
				placed.append(spot.rect)
				l.label = spot.rect
		l.name = name
		l.dist = dist
	return out


## The spot nearest `c` where a badge of `radius` covers nothing already placed: a little in from the edge of `room`, or
## further along that edge, or `c` itself when there is none.
static func _clear_spot(room: Rect2, c: Vector2, radius: float, placed: Array) -> Vector2:
	var spots: Array = [c]
	# A badge that only grazes something steps in from the edge instead of leaping along it past the whole thing.
	var inward := (room.get_center() - c).normalized()
	for k in range(1, int(radius) + 1):
		spots.append(c + inward * k)
	var edge := 2.0 * (room.size.x + room.size.y)
	var d := 0.0
	while d < edge:
		var x := room.position.x + clampf(d, 0.0, room.size.x) - clampf(d - room.size.x - room.size.y, 0.0, room.size.x)
		var y := room.position.y + clampf(d - room.size.x, 0.0, room.size.y) - clampf(d - 2.0 * room.size.x - room.size.y, 0.0, room.size.y)
		spots.append(Vector2(x, y))
		d += 6.0
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(c) < b.distance_squared_to(c))
	for p in spots:
		var box := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		var clash := false
		for r in placed:
			clash = clash or r.grow(2.0).intersects(box)
		if not clash:
			return p
	return c


## A spot of `lines` lines right beside an edge badge, along the edge it stands on and on the side its point does not face
## first; empty when no side of the badge is clear.
static func _beside_badge(l: Dictionary, w: float, lines: int, placed: Array, view: Vector2, top: float, low: float) -> Dictionary:
	var b: Rect2 = l.badge
	var c := b.get_center()
	var dir: Vector2 = l.dir
	var h := Ui.leading() * lines
	var gap := 9.0
	var right := Rect2(b.end.x + gap, c.y - h / 2.0, w, h)
	var left := Rect2(b.position.x - gap - w, c.y - h / 2.0, w, h)
	var below := Rect2(c.x - w / 2.0, b.end.y + gap, w, h)
	var above := Rect2(c.x - w / 2.0, b.position.y - gap - h, w, h)
	var tries: Array
	if l.along == Vector2(1, 0):
		tries = [left, right] if dir.x > 0.0 else [right, left]
		tries.append_array([below, above] if dir.y < 0.0 else [above, below])
	else:
		tries = [above, below] if dir.y > 0.0 else [below, above]
		tries.append_array([left, right] if dir.x > 0.0 else [right, left])
	# When every side is taken, the label slides along each side towards a corner of the badge.
	for shift in [0.5, 1.0]:
		for r in tries.slice(0, 4):
			var slide := Vector2(0, (b.size.y / 2.0 + h / 2.0) * shift) if r == left or r == right else Vector2((b.size.x / 2.0 + w / 2.0) * shift, 0)
			tries.append_array([Rect2(r.position + slide, r.size), Rect2(r.position - slide, r.size)])
	for r in tries:
		r.position.x = clampf(r.position.x, 4.0, view.x - r.size.x - 4.0)
		if r.position.y < top or r.end.y > view.y - low:
			continue
		var clash := false
		for p in placed:
			clash = clash or p.intersects(r)
		if not clash:
			return {"rect": r}
	return {}


## Where the line from the middle of the screen towards `off` meets the edge of `room`.
static func _on_room_edge(room: Rect2, centre: Vector2, off: Vector2) -> Vector2:
	var t := INF
	if off.x > 0.0:
		t = (room.end.x - centre.x) / off.x
	elif off.x < 0.0:
		t = (room.position.x - centre.x) / off.x
	if off.y > 0.0:
		t = minf(t, (room.end.y - centre.y) / off.y)
	elif off.y < 0.0:
		t = minf(t, (room.position.y - centre.y) / off.y)
	return (centre + off * t).clamp(room.position, room.end)


## The English name of an objective or the fort, translated where it is drawn.
## The English name of an objective as the HUD shows it, the desert's grove being its sacred well.
static func objective_name(kind: String, sim: Sim) -> String:
	return "Sacred well" if kind == "grove" and sim.objectives.well() else _name_key(kind)


static func _name_key(kind: String) -> String:
	match kind:
		"altar":
			return "Altar of vows"
		"camp":
			return "Barbarian camp"
		"column":
			return "Stranded column"
		"grove":
			return "Sacred grove"
	return "Roman fort"


## What the edge badges keep off besides the bosses' names: a phone's corners and buttons, or a computer's timber keys.
static func badge_avoid(sim: Sim, view: Vector2, state: String, buttons: Dictionary) -> Array:
	var out: Array = []
	if not Touch.phone and state == "play":
		for spot in timber_key_spots(sim, view.x, view.y):
			out.append(spot[1].grow(2.0))
	var strip := vow_strip_layout(sim)
	if not strip.is_empty() and not Touch.phone:
		out.append(Rect2(strip.plate.position + Touch.inset_tl, strip.plate.size).grow(3.0))
	if Touch.phone:
		out = top_bar_rects(sim, view, buttons)
		var parts := bottom_layout(view - Touch.inset_tl - Touch.inset_br)
		for r in [parts.health, parts.timber]:
			out.append(Rect2(r.position + Touch.inset_tl, r.size).grow(3.0))
		var stick := Touch.fingertip * Touch.STICK_RADIUS
		if stick > 0.0:
			out.append(Rect2(Touch.stick_home(view, Touch.inset_tl, Touch.inset_br, stick) - Vector2.ONE * stick, Vector2.ONE * stick * 2.0).grow(3.0))
		for id in buttons:
			out.append(Rect2(buttons[id].centre - Vector2.ONE * buttons[id].radius, Vector2.ONE * buttons[id].radius * 2.0).grow(3.0))
	return out


## The top bar's words on screen: the level, province and vows at the left, the clock and the chieftain's line in the middle, the legion and kills at the right.
static func top_bar_rects(sim: Sim, view: Vector2, buttons: Dictionary) -> Array:
	var W := view.x - Touch.inset_tl.x - Touch.inset_br.x
	var big := Ui.scale > 1
	var y1 := 16.0 + 8.0 * Ui.scale
	var y2 := y1 + (11.0 if not big else 20.0)
	var level := Ui.width_at((TranslationServer.translate("Level %d") % sim.level).to_upper(), Ui.px)
	var run := minf(Ui.width_at(run_line(sim), Ui.px), RUN_LINE_ROOM)
	var right := W - 10.0
	if buttons.has("pause"):
		right = minf(right, buttons.pause.centre.x - buttons.pause.radius - 6.0 - Touch.inset_tl.x)
	var legion := maxf(Ui.width_at((TranslationServer.translate("Legion %d") % (sim.soldiers.size() + 1)).to_upper(), Ui.px), Ui.width_at((TranslationServer.translate("Kills %d") % sim.kills).to_upper(), Ui.px))
	if not sim.vows.is_empty():
		legion = maxf(legion, Ui.width_at((TranslationServer.translate("Score %d") % sim.score()).to_upper(), Ui.px))
	var clock := Ui.width_at("88:88", Ui.px)
	var out: Array = [
		Rect2(6.0, 14.0, maxf(level, run) + 8.0, y2 - 10.0),
		Rect2(right - legion - 4.0, 14.0, legion + 8.0, y2 - 10.0 + score_room(sim)),
		Rect2(W / 2.0 - clock / 2.0 - 4.0, 14.0, clock + 8.0, y1 - 10.0),
	]
	var line := chieftain_line_text(sim)
	if line != "":
		var lay := chieftain_line_layout(line, view, buttons)
		var w := maxf(Ui.width_at(lay.text, lay.size), 204.0)
		out.append(Rect2(W / 2.0 - w / 2.0 - 4.0, 14.0, w + 8.0, chieftain_y(y1, big) - 2.0))
	var strip := vow_strip_layout(sim)
	if not strip.is_empty():
		out.append(strip.plate)
	return out.map(func(r: Rect2) -> Rect2: return Rect2(r.position + Touch.inset_tl, r.size).grow(3.0))


## Where the edge badges may stand, as {top, low (the strip kept free along the bottom), avoid}: on a computer between the top bar and the bottom row, on a phone out to the edges of the screen, stepping round the words, the stick and the buttons there.
static func badge_frame(sim: Sim, view: Vector2, state: String, buttons: Dictionary) -> Dictionary:
	var avoid := badge_avoid(sim, view, state, buttons)
	if Touch.phone:
		return {"top": Touch.inset_tl.y + 16.0, "low": Touch.inset_br.y + 3.0, "avoid": avoid}
	return {"top": badges_top(sim), "low": bottom_band(view), "avoid": avoid}


## Badges at the screen's edge pointing to each objective not yet done and to the fort, and a notice when one is done; returns the rects they cover.
func _objective_arrows(sim: Sim, avoid: Array) -> Array:
	var view := Ui.view
	var frame := badge_frame(sim, view, main.state, touch_layout())
	var top: float = frame.top
	avoid = avoid + frame.avoid
	var note: Dictionary = sim.objectives.notice
	var said := {}
	if not note.is_empty() and sim.time >= float(note.at) and sim.time - float(note.at) < float(note.get("seconds", sim.b.objectives.notice_seconds)):
		said = notice_layout(_notice_text(note.kind, sim).to_upper(), view, _buttons())
		# The notice keeps its place under the legion and the badges and labels step round it.
		avoid = avoid + [said.rect]
	var laid := arrow_layout(targets_of(sim), sim.commander.pos, view, top, float(sim.b.objectives.metre_px), avoid, frame.low)
	var atlas: Atlas = main.world.atlas
	var radius := badge_radius()
	# The point pulses so it catches the eye at the edge of a busy screen.
	var reach := tip_length() * (1.0 + 0.15 * sin(sim.time * 5.0))
	var covered: Array = []
	for l in laid:
		if not l.on_screen:
			_badge(l, atlas, radius, reach, sim.time)
			covered.append(l.badge.grow(tip_length() * 1.15 + 2.0))
	if not said.is_empty():
		_notice(said)
		covered.append(said.rect.grow(2.0))
	for l in laid:
		var r: Rect2 = l.label
		if r.size.x > 0.0:
			covered.append(r.grow(2.0))
		if l.on_screen:
			text(l.name, Vector2(r.position.x, r.position.y + Ui.px), GOLD_LIGHT)
			continue
		if r.size.x == 0.0:
			continue
		var plate := r.grow(2.0)
		_plate(plate)
		# The name and the distance under it are set as one block in the middle of the plate.
		var y := Ui.middle(plate.position.y, plate.size.y - Ui.leading() * (roundf(r.size.y / Ui.leading()) - 1.0), l.name)
		text(l.name, Vector2(r.position.x, y), GOLD_LIGHT if l.kind != "fort" and l.kind != "chieftain" else CREAM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		text(l.dist, Vector2(r.position.x, y + Ui.leading()), CREAM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	return covered


## The fall feed at the right under the top bar, newest first: the last FEED_LINES named soldiers to fall within `chat.feed_seconds`,
## each as {text, at (where plated_text writes it), rect (its plate)} in the safe area's coordinates, ending at `right` and starting below `below`.
static func fall_feed(sim: Sim, right: float, below := 0.0) -> Array:
	var out: Array = []
	var secs := float(sim.b.chat.feed_seconds)
	var y := maxf(badges_top(sim) - Touch.inset_tl.y, below) + Ui.px + 4.0
	var k := sim.falls.size() - 1
	while k >= 0 and out.size() < FEED_LINES and sim.time - float(sim.falls[k].at) < secs:
		var line: String = (TranslationServer.translate("%s has fallen") % sim.falls[k].name).to_upper()
		var at := Vector2(right - Ui.width_at(line, Ui.px), y)
		out.append({"text": line, "at": at, "rect": plate_rect(line, at, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Ui.px)})
		y += Ui.leading() + 3.0
		k -= 1
	return out


## The fall feed as drawn this frame, moved down under an achievement card while one shows, since the card covers that corner.
func _fall_feed(sim: Sim, right: float) -> Array:
	return fall_feed(sim, right, card_rect().end.y - Touch.inset_tl.y)


## Which chat names to write over the legion, each entry {name, rect, fresh}: those just joined or fallen first, then the rest
## by turns, `turn` counting each chat.name_turn_seconds, each kept only when it lies on screen clear of the others and of `avoid`, at most NAME_LABELS.
static func name_spots(entries: Array, view: Vector2, turn: int, avoid: Array = []) -> Array:
	var out: Array = []
	var screen := Rect2(Vector2.ZERO, view)
	for e in entries:
		if out.size() < NAME_LABELS and e.fresh and _name_clear(e.rect, out, screen, avoid):
			out.append(e)
	var n := entries.size()
	if n == 0:
		return out
	var start := posmod(turn * NAME_LABELS, n)
	for k in n:
		if out.size() >= NAME_LABELS:
			break
		var e: Dictionary = entries[(start + k) % n]
		if not e.fresh and _name_clear(e.rect, out, screen, avoid):
			out.append(e)
	return out


static func _name_clear(r: Rect2, placed: Array, screen: Rect2, avoid: Array) -> bool:
	if not screen.encloses(r):
		return false
	for a in avoid:
		if a.intersects(r):
			return false
	# Labels keep a few pixels apart, so names on neighbouring rows read as separate labels and not as a list.
	for p in placed:
		if p.rect.grow_individual(2.0, 3.0, 2.0, 3.0).intersects(r):
			return false
	return true


## The chat names over the soldiers who carry them and over those just fallen, clear of the commander, the screen's edges and `avoid`.
func _name_labels(sim: Sim, avoid: Array) -> void:
	if Ui.px != _name_px or Ui.font() != _name_font:
		_name_w.clear()
		_name_px = Ui.px
		_name_font = Ui.font()
	var shift: Vector2 = main.world.position
	var fresh := float(sim.b.chat.fresh_seconds)
	var n := 0
	for u in sim.soldiers:
		if u.name != "":
			n = _name_entry(n, u.name, u.pos + shift, sim.time - float(u.named_at) < fresh, false)
	var k := sim.falls.size() - 1
	while k >= 0 and sim.time - float(sim.falls[k].at) < fresh:
		n = _name_entry(n, sim.falls[k].name, sim.falls[k].pos + shift, true, true)
		k -= 1
	_names.resize(n)
	if n == 0:
		return
	var frame := badge_frame(sim, Ui.view, main.state, touch_layout())
	var keep: Array = avoid + frame.avoid
	keep.append(Rect2(0, 0, Ui.view.x, frame.top))
	keep.append(Rect2(0, Ui.view.y - frame.low, Ui.view.x, frame.low))
	keep.append(Rect2(COMMANDER_KEEP.position + sim.commander.pos + shift, COMMANDER_KEEP.size))
	for e in name_spots(_names, Ui.view, floori(sim.time / float(sim.b.chat.name_turn_seconds)), keep):
		_plate(e.rect)
		text(e.name, Vector2(e.rect.position.x + 2.0, plate_baseline(e.name, e.rect.position.y + Ui.px + 1.0, Ui.px)), FALLEN_NAME if e.fell else (GOLD_LIGHT if e.fresh else CREAM))


## Fills the `n`th entry of `_names` for a name whose bearer's feet stand at `feet` on screen, and returns the count after it.
func _name_entry(n: int, name: String, feet: Vector2, fresh: bool, fell: bool) -> int:
	if n == _names.size():
		_names.append({})
	var w: Variant = _name_w.get(name)
	if w == null:
		w = Ui.width_at(name, Ui.px)
		_name_w[name] = w
	var e: Dictionary = _names[n]
	e.name = name
	e.fresh = fresh
	e.fell = fell
	e.rect = Rect2(roundf(feet.x - w / 2.0) - 2.0, roundf(feet.y - NAME_RISE) - Ui.px - 1.0, w + 4.0, Ui.leading() + 1.0)
	return n + 1


## One edge badge: a thick outlined arrow head pointing at the target, and a bright ringed disc carrying its picture.
func _badge(l: Dictionary, atlas: Atlas, radius: float, reach: float, now: float) -> void:
	var c: Vector2 = l.centre
	var dir: Vector2 = l.dir
	var fort: bool = l.kind == "fort" or l.kind == "chieftain"
	var rim := Color(0.86, 0.22, 0.16) if fort else GOLD
	var bright := Color(1.0, 0.55, 0.42) if fort else Color(1.0, 0.95, 0.62)
	var side := dir.orthogonal()
	var tip := c + dir * (radius + reach)
	var base := c + dir * (radius * 0.55)
	var half := radius * 0.7
	var head := PackedVector2Array([tip, base + side * half, base - side * half])
	# A dark shadow under the whole badge lifts it off the grass.
	draw_colored_polygon(PackedVector2Array([tip + Vector2(2, 2), base + side * half + Vector2(2, 2), base - side * half + Vector2(2, 2)]), Color(0, 0, 0, 0.35))
	draw_circle(c + Vector2(2, 2), radius + 1.0, Color(0, 0, 0, 0.35))
	var outline := PackedVector2Array([tip + dir * 2.5, base + side * (half + 2.5) - dir * 1.5, base - side * (half + 2.5) - dir * 1.5])
	draw_colored_polygon(outline, INK)
	draw_colored_polygon(head, rim)
	draw_colored_polygon(PackedVector2Array([tip - dir * 3.0, base + side * half * 0.45 + dir * 2.0, base + dir * 2.0]), bright)
	var glow := 0.5 + 0.5 * sin(now * 5.0)
	draw_circle(c, radius + 2.5, Color(rim, 0.2 + 0.2 * glow))
	draw_circle(c, radius + 1.0, INK)
	draw_circle(c, radius, rim)
	draw_arc(c, radius - 0.5, PI * 1.05, PI * 1.7, 10, bright, 1.0)
	draw_circle(c, radius - 2.0, INK)
	draw_circle(c, radius - 3.0, Color(0.2, 0.14, 0.1))
	draw_circle(c, radius - 7.0, Color(0.26, 0.19, 0.13))
	var unit: String = l.get("unit", "")
	if atlas != null and unit != "" and atlas.units.has(unit):
		# The chieftain's badge carries the man himself, facing out of the disc.
		var uf: Rect2 = atlas.unit_frame(unit, "idle" if atlas.units[unit].has("idle") else "move", "south", 0.0)[0]
		var room := (radius - 3.0) * 2.0
		var uk := minf(room / uf.size.x, room / uf.size.y)
		var usize := (uf.size * uk).round()
		draw_texture_rect_region(atlas.texture, Rect2((c - usize / 2.0).round(), usize), uf)
		return
	var key: String = l.icon if l.get("icon", "") != "" else BADGE_ICON.get(l.kind, "")
	if atlas != null and atlas.props.has(key):
		var f: Rect2 = atlas.prop_frame(key)[0]
		var inner := (radius - 4.0) * 2.0
		var k := minf(inner / f.size.x, inner / f.size.y)
		var size := (f.size * k).round()
		draw_texture_rect_region(atlas.texture, Rect2((c - size / 2.0).round(), size), f)


## Moves a label to the nearest free spot within `reach` steps; with none free it stays put, or with `or_none` becomes an empty rect.
static func _free_spot(r: Rect2, placed: Array, view: Vector2, top: float, low := 4.0, reach := 6, or_none := false) -> Rect2:
	r.position.x = clampf(r.position.x, 4.0, view.x - r.size.x - 4.0)
	r.position.y = clampf(r.position.y, top, view.y - r.size.y - low)
	var tries: Array = []
	var step := Vector2(r.size.x / 2.0 + 4.0, r.size.y + 2.0)
	for dx in range(-mini(reach, 4), mini(reach, 4) + 1):
		for dy in range(-reach, reach + 1):
			tries.append(Vector2(dx, dy))
	tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a * step).length_squared() < (b * step).length_squared())
	for d in tries:
		var tried := r
		tried.position += d * step
		if tried.position.x < 4.0 or tried.end.x > view.x - 4.0 or tried.position.y < top or tried.end.y > view.y - low:
			continue
		var clash := false
		for p in placed:
			clash = clash or p.intersects(tried)
		if not clash:
			placed.append(tried)
			return tried
	if or_none:
		return Rect2()
	placed.append(r)
	return r


## The choices as rows stacked down the middle of the screen, as their rects.
static func choice_rows(n: int, big: bool) -> Array:
	if big:
		return big_layout(n, Ui.view, Touch.inset_tl, Touch.inset_br, Touch.phone, Touch.fingertip).rows
	var out: Array = []
	for i in n:
		out.append(Rect2((W - ROW_W) / 2.0, ROW_TOP + i * ((ROW_H3 if n <= 3 else ROW_H4) + ROW_GAP), ROW_W, ROW_H3 if n <= 3 else ROW_H4))
	return out


## Large text on a screen of `view` with insets `tl` and `br`, in the centred box's coordinates: the rows, their icon side and lines of description, the testudo's and favour's corners they keep clear of, and a phone's buttons (one of three, centred, as `buttons`) or a computer's key hint line (`hint_y`). A phone's buttons sit between the corners when three fit there, and above them otherwise.
static func big_layout(n: int, view: Vector2, tl: Vector2, br: Vector2, phone: bool, tip: float, vowing := false) -> Dictionary:
	var safe := Rect2(tl - ((view - Vector2(W, H)) / 2.0).floor(), view - tl - br)
	var top := safe.position.y + 16.0 + 8.0 * Ui.scale - Ui.px + Ui.leading() + 4.0
	# The altar's choice has a subtitle under its heading, and no buttons under its rows.
	if vowing:
		top += Ui.leading()
	var left := Rect2(safe.position.x + 8.0, safe.end.y - 42.0, 34.0, 42.0)
	var right := Rect2(safe.end.x - 42.0, safe.end.y - 42.0, 34.0, 42.0)
	var corner_top := left.position.y
	var out := {"corners": [left, right]}
	var cx := safe.get_center().x
	var foot: float
	if phone:
		var h := clampf(tip, 30.0, 38.0)
		var half := minf(cx - left.end.x, right.position.x - cx) - 8.0
		var w := minf(BIG_BUTTON_W, floorf((2.0 * half - 16.0) / 3.0))
		var y := safe.end.y - 4.0 - h
		if w < BIG_BUTTON_LOW:
			w = minf(BIG_BUTTON_W, floorf((safe.size.x - 32.0) / 3.0))
			y = corner_top - 4.0 - h
		out.buttons = Rect2(cx - w / 2.0, y, w, h)
		foot = corner_top - 4.0 if vowing else minf(corner_top, y) - 4.0
	else:
		out.hint_y = safe.end.y - 10.0 if vowing else corner_top - 6.0
		foot = out.hint_y - Ui.px - 6.0
		# The mouse's reroll and banish buttons sit low between the corners, under the key hint.
		var bh := 24.0
		var room := minf(cx - left.end.x, right.position.x - cx) - 8.0
		var bw := minf(BIG_BUTTON_W, floorf(room - 4.0))
		out.buttons = Rect2(cx - bw / 2.0, safe.end.y - 4.0 - bh, bw, bh)
	var room := foot - top
	var rh := minf(BIG_ROW_H, floorf((room - (n - 1) * BIG_ROW_GAP) / n))
	var rw := minf(BIG_ROW_W, safe.size.x - 16.0)
	var x := safe.position.x + floorf((safe.size.x - rw) / 2.0)
	var y0 := top + floorf((room - n * rh - (n - 1) * BIG_ROW_GAP) / 2.0)
	var rows: Array = []
	for i in n:
		rows.append(Rect2(x, y0 + i * (rh + BIG_ROW_GAP), rw, rh))
	out.rows = rows
	out.icon = big_icon(rh)
	out.lines = row_lines(rows[0], true) if n > 0 else 0
	return out


## The largest icon a large row of height `h` holds with room around it.
static func big_icon(h: float) -> float:
	for side in BIG_ICONS:
		if side + 12.0 <= h:
			return side
	return BIG_ICONS[-1]


## The height of a capital above its line at the text size.
static func big_glyph() -> float:
	return roundf(Ui.px * BIG_GLYPH)


## Where a row's name, level and description are written: right of its icon, inside its margin.
static func row_text(r: Rect2, big: bool) -> Rect2:
	var left := 8.0 + big_icon(r.size.y) + 10.0 if big else 8.0 + ROW_ICON + 8.0
	return Rect2(r.position.x + left, r.position.y, r.size.x - left - 8.0, r.size.y)


## The baseline of a normal row's name and level, and of the first line of its description under them.
static func row_name_y(r: Rect2) -> float:
	return r.position.y + 4.0 + Ui.px


static func row_text_y(r: Rect2) -> float:
	return row_name_y(r) + Ui.leading() + 2.0


## How many lines of description a row holds under its name, the last one clear of its foot.
static func row_lines(r: Rect2, big := false) -> int:
	if big:
		return floori((r.size.y - 2.0 * BIG_ROW_PAD - big_glyph()) / Ui.leading())
	return floori((r.end.y - 4.0 - row_text_y(r)) / Ui.leading()) + 1


## The build panel's room, taller than the level-up's rows; large text shows it only on the pause screen, where it is wider and starts below the larger top bar.
static func build_rect() -> Rect2:
	# On a phone the top bar keeps in from the camera and the corners, so the panel starts lower to stay clear of the level.
	var top := maxf(BUILD_TOP + (10.0 if Ui.scale > 1 else 0.0), 16.0 + 8.0 * Ui.scale + Touch.inset_tl.y + 4.0 - Ui.offset.y)
	return Rect2(BUILD_X, top, BUILD_W_BIG if Ui.scale > 1 else BUILD_W, BUILD_FOOT - top)


## The build panel on the pause screen: on a phone it fills all the room left of the buttons, out to the screen's edge, so its icons can be large.
static func pause_build_rect(button_w: float) -> Rect2:
	var r := build_rect()
	if not Touch.phone:
		return r
	var left := Touch.inset_tl.x + 8.0 - Ui.offset.x
	var right := W / 2.0 - button_w / 2.0 - 12.0
	var foot := Ui.view.y - Touch.inset_br.y - Ui.offset.y - Ui.leading() - 12.0
	return Rect2(left, r.position.y, right - left, foot - r.position.y)


## The build panel sits beside a level-up's rows at the normal text size; large text needs the whole width, and the gods' and the supply cart's choices are not about the build.
static func shows_build(other: bool, big: bool) -> bool:
	return not other and not big


## The legion's build as [part, [[id, count or rank, most ranks], ...]]: every kind of soldier, then every arm with the forged ones after, then every drill, with none for one not yet taken (left out on a phone).
static func build_sections(sim: Sim) -> Array:
	var parts := {"soldiers": [], "arms": [], "drills": []}
	for kind in ["recruits", "arms", "forged", "drills"]:
		var group: Dictionary = sim.content.get(kind)
		for id in group:
			if not group[id].get("implemented", false) or not sim.content.ready(kind, id):
				continue
			var have := sim.count(id) if kind == "recruits" else sim.rank(id)
			# A phone lists only what the legion has, so the few icons can be large enough to see on a small screen.
			if Touch.phone and have == 0:
				continue
			if kind == "recruits":
				parts.soldiers.append([id, have, 0])
			else:
				parts["drills" if kind == "drills" else "arms"].append([id, have, int(group[id].max)])
	return [["soldiers", parts.soldiers], ["arms", parts.arms], ["drills", parts.drills]].filter(func(part: Array) -> bool: return not part[1].is_empty())


## Where each piece of the build panel goes inside `r`, as [kind, rect, id, number, most, icon side]: a soldier's icon with his count under it, an arm or drill's icon with its rank in pips under it, and a line between the parts; the icons are as large as lets everything fit.
static func build_items(sim: Sim, r: Rect2) -> Array:
	var items: Array = []
	for side in build_icon_sides():
		items = _build_items_at(sim, r, side)
		if items.is_empty() or items[-1][1].end.y <= r.end.y - BUILD_PAD:
			break
	return items


## The icon sides the build panel tries, largest first; a phone's small screen needs far larger ones to be seen at all.
static func build_icon_sides() -> Array:
	return [48.0, 44.0, 40.0, 36.0, 32.0, 28.0] + BUILD_ICONS if Touch.phone else BUILD_ICONS


## The side of one rank pip under a build icon, growing with the icon so the ranks stay readable beside it.
static func pip_size(side: float) -> float:
	return maxf(2.0, roundf(side / 12.0))


static func _build_items_at(sim: Sim, r: Rect2, side: float) -> Array:
	var items: Array = []
	var inner := r.size.x - 2.0 * BUILD_PAD
	var y := r.position.y + BUILD_PAD
	for sec in build_sections(sim):
		if not items.is_empty():
			items.append(["line", Rect2(r.position.x + BUILD_PAD, y + 1.0, inner, 1.0), "", 0, 0, 0])
			y += 4.0
		var soldiers: bool = sec[0] == "soldiers"
		var cell := Vector2(maxf(side, Ui.width_at("100", Ui.px)) + 2.0, side + Ui.px + 3.0) if soldiers else Vector2(side + 2.0, side + pip_size(side) + 2.0)
		var per_row := maxi(1, floori((inner + 2.0) / cell.x))
		var list: Array = sec[1]
		# Each part's grid is centred across the panel, so a short last row does not leave the panel lopsided.
		var x0 := r.position.x + BUILD_PAD + floorf((inner - (mini(per_row, list.size()) * cell.x - 2.0)) / 2.0)
		for k in list.size():
			var e: Array = list[k]
			var at := Vector2(x0 + (k % per_row) * cell.x, y + (k / per_row) * cell.y)
			items.append(["soldier" if soldiers else "rank", Rect2(at, cell - Vector2(2.0, 1.0)), e[0], e[1], e[2], side])
		y += ceili(float(list.size()) / per_row) * cell.y
	return items


## The legion's soldiers, arms and drills on a dark plate, so a choice can be made knowing what the legion already has.
func draw_build(sim: Sim, r: Rect2, picked := "") -> void:
	draw_rect(r, Color(0.08, 0.05, 0.04, 0.92 if Touch.phone else 0.7))
	draw_rect(r, Color(GOLD, 0.6), false, 1.0)
	build_cells.clear()
	for it in build_items(sim, r):
		var at: Vector2 = it[1].position
		if it[0] == "line":
			draw_rect(it[1], Color(GOLD, 0.45))
			continue
		build_cells.append([it[1], it[2]])
		if it[2] == picked:
			draw_rect(it[1].grow(2.0), GOLD, false, 2.0)
		# What the legion has none of yet is shown faded, so the whole set reads at a glance.
		var none: bool = int(it[3]) == 0
		var side := float(it[5])
		var cell: Rect2 = it[1]
		var icon := icon_of(it[2])
		if icon != null:
			draw_texture_rect(icon, Rect2(Vector2(at.x + floorf((cell.size.x - side) / 2.0), at.y), Vector2(side, side)), false, Color(1, 1, 1, 0.35) if none else Color.WHITE)
		if it[0] == "soldier":
			text(str(it[3]), Vector2(at.x, at.y + side + Ui.px), MUTED if none else CREAM, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)
			continue
		var pips := int(it[4])
		var pip := pip_size(side)
		var px0 := at.x + floorf((cell.size.x - (pips * (pip + 1.0) - 1.0)) / 2.0)
		for k in pips:
			draw_rect(Rect2(px0 + k * (pip + 1.0), at.y + side + 1.0, pip, pip), GOLD if k < int(it[3]) else PIP_DARK)


func _choices(sim: Sim) -> void:
	if main.choices.is_empty():
		return
	var big := Ui.scale > 1
	draw_set_transform(Ui.offset)
	Ui.veil(self, 0.5)
	var praying: bool = main.state == "pray"
	var supply: bool = main.state == "supply"
	var vowing: bool = main.state == "vow"
	var n: int = main.choices.size()
	var lay := big_layout(n, Ui.view, Touch.inset_tl, Touch.inset_br, Touch.phone, Touch.fingertip, vowing) if big else {}
	var rows: Array = lay.rows if big else choice_rows(n, false)
	if shows_build(praying or supply or vowing, big):
		draw_build(sim, build_rect())
	var side_panel := shows_choice_panel(praying or supply or vowing, big)
	if side_panel:
		draw_choice_panel(sim, main.choices[clampi(main.selected, 0, n - 1)])
	var picks := int(sim.supplies[0].picks) if supply and not sim.supplies.is_empty() else 1
	# With large text the heading takes the clock's place in the top bar, which already says the level.
	var head_y := Touch.inset_tl.y + 16.0 + 8.0 * Ui.scale - Ui.offset.y if big else ROW_TOP - 22.0
	if praying:
		ui.fit_text(self, tr("The gods hear you").to_upper(), 300.0 if big else W - 16.0, Vector2(0, head_y), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, W, true)
	elif vowing:
		ui.fit_text(self, tr("Swear a vow").to_upper(), 300.0 if big else W - 16.0, Vector2(0, head_y), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, W, true)
		var sub_y := head_y + Ui.leading() if big else ROW_TOP - 10.0
		ui.fit_text(self, tr("A harder battle, for a higher score and more denarii").to_upper(), W - 16.0, Vector2(0, sub_y), CREAM, HORIZONTAL_ALIGNMENT_CENTER, W, true)
	elif supply or not big or sim.pending_levels == 0:
		var heading := tr("Level %d") % sim.level if sim.pending_levels > 0 and not supply else tr("Supplies")
		# Large text has no room for the hint line, so a cart with two picks says so in its heading.
		if big and supply and picks >= 2:
			heading = choose_hint(false, picks)
		ui.fit_text(self, heading.to_upper(), 300.0 if big else W - 16.0, Vector2(0, head_y), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, W, true)
	if not (big or vowing):
		text(choose_hint(praying, picks), Vector2(0, ROW_TOP - 10.0), CREAM, HORIZONTAL_ALIGNMENT_CENTER, W)
	choice_rects.clear()
	var tally := Chat.votes()
	var lead := Chat.leader(tally)
	var banishing: bool = main.banishing
	var build_shown: bool = Touch.phone and main.state == "choose" and main.showing_build
	if build_shown:
		var area := Rect2(rows[0].position, rows[-1].end - rows[0].position)
		var pick: String = main.build_pick
		if pick == "":
			draw_build(sim, area)
		else:
			var split := floorf(area.size.x * 0.55)
			draw_build(sim, Rect2(area.position, Vector2(split - 4.0, area.size.y)), pick)
			draw_upgrade_panel(sim, pick, Rect2(area.position.x + split + 4.0, area.position.y, area.size.x - split - 4.0, area.size.y))
	for i in (0 if build_shown else n):
		var id: String = main.choices[i]
		var r: Rect2 = rows[i]
		choice_rects.append(r)
		var marked: bool = supply and main.supply_marked.has(i)
		# A phone has no keys moving a highlight, so on a cart or an altar only the rows tapped stand out, and none looks chosen before it is.
		var picked: bool = marked if ((supply or vowing) and Touch.phone) else (i == main.selected or marked)
		var tier := 0 if (praying or supply or vowing) else Upgrades.tier_of(sim, id)
		var refuse := vowing and id == "refuse"
		if picked:
			draw_rect(r.grow(5 if tier > 0 else 3), RED if banishing else GOLD)
		if tier > 0:
			draw_rect(r.grow(3), TIER_COLOURS[tier])
		panel(r, (CREAM if picked else PARCH).lerp(TIER_COLOURS[tier], 0.22) if tier > 0 else (CREAM if picked else PARCH).lerp(PARCH_DARK, 0.45 if refuse else 0.0))
		if tier > 0:
			draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), TIER_COLOURS[tier], false, 1.0)
		var info: Dictionary = sim.content.gods[id] if praying else (supply_row(sim, id) if supply else (vow_row(sim, id) if vowing else sim.content.upgrade(id)))
		var icon := supply_icon(id) if supply else (vow_icon(id) if vowing else icon_of(id))
		var side: float = lay.icon if big else ROW_ICON
		if tier >= 2:
			_icon_glow(Vector2(r.position.x + 8.0 + side / 2.0, r.get_center().y), side, TIER_COLOURS[tier], tier)
		# A vow's icon stands on the dark red the sworn vows wear under the top bar.
		if vowing and not refuse:
			var square := Rect2(r.position.x + 8.0, roundf(r.get_center().y - side / 2.0), side, side)
			draw_rect(square.grow(1.0), INK)
			draw_rect(square, VOW_RED)
		if icon != null:
			draw_texture_rect(icon, Rect2(r.position.x + 8.0, roundf(r.get_center().y - side / 2.0), side, side), false)
		var area := row_text(r, big)
		var words := _description(sim, id, praying)
		var right := tr("God").to_upper() if praying else ((tr("Chosen").to_upper() if marked else "") if supply else (str(info.get("score", "")).to_upper() if vowing else Upgrades.level_text(sim, id)))
		# A vow's score goes beside its name, or leads its description where a long name leaves no room.
		if vowing and right != "" and Ui.width_at(str(info.name).to_upper(), Ui.px) + Ui.width_at(right, Ui.px) + 8.0 > area.size.x:
			words = "%s. %s" % [info.score, words]
			right = ""
		# A readied banish marks every row with the word, so the click that follows plainly banishes.
		if banishing:
			right = tr("banish").to_upper()
			draw_rect(r, Color(RED, 0.12))
		var name_y: float
		if big:
			var fit := Ui.block(words, area.size.x, lay.lines)
			var used := mini(int(fit.lines), int(lay.lines))
			# The name and description sit as one block in the middle of the row beside the icon.
			var tall := big_glyph() + Ui.leading() + (used - 1) * Ui.lead_for(fit.size)
			name_y = r.position.y + floorf((r.size.y - tall) / 2.0) + big_glyph()
			ui.wrap_fit(self, words, Vector2(area.position.x, name_y + Ui.leading()), area.size.x, INK, lay.lines)
		else:
			# A short description leaves lines empty, so the name and text sit in the middle of the row beside the icon.
			var spare := roundf(maxf(0.0, (row_lines(r) - Ui.lines_of(words, area.size.x).size()) * Ui.leading() / 2.0))
			name_y = row_name_y(r) + spare
			wrap_text(words, Vector2(area.position.x, row_text_y(r) + spare), area.size.x, INK)
		# Chat's number to type and votes end the name line, so the level and the tier badge move left of them.
		var plate := vote_plate(area, name_y) if tally.size() == n else {}
		var room: float = area.size.x - (area.end.x - plate.key.position.x + 6.0 if not plate.is_empty() else 0.0)
		text(str(info.name).to_upper(), Vector2(area.position.x, name_y), INK, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		text(right, Vector2(area.position.x, name_y), BROWN_TEXT if praying else RED, HORIZONTAL_ALIGNMENT_RIGHT, room, false)
		if tier > 0 and not banishing:
			_tier_badge(tier, Vector2(area.position.x + Ui.width_at(str(info.name).to_upper(), Ui.px) + 8.0, name_y), area.position.x + room - Ui.width_at(right, Ui.px) - 6.0)
		if not plate.is_empty():
			_vote_plate(plate, i, tally[i], i == lead)
	touch_buttons.clear()
	if Touch.phone:
		if big:
			_touch_choice_buttons(sim, praying, lay.buttons)
		else:
			var w := touch_button_width(3)
			_touch_choice_buttons(sim, praying, Rect2((W - w) / 2.0, rows[-1].end.y + 8.0, w, 24.0))
		return
	var hint_y: float = lay.hint_y if big else rows[-1].end.y + 16.0
	var vote := vote_hint(n, Chat.vote_left) if tally.size() == n else ""
	# At the normal text size a level-up's hint runs between the build panel and the choice panel.
	var hint_room := W - 16.0 if big or praying else ROW_W + 16.0
	if praying:
		_centred_hint(hint_with_vote(Controls.hint("gods"), vote, hint_room), hint_y, CREAM)
		return
	var level := hint_with_vote(Controls.hint("level"), vote, hint_room)
	var extras: Array = []
	if big and not (supply or vowing):
		_big_choice_buttons(sim)
	elif not (side_panel or supply or vowing):
		if sim.rerolls > 0:
			extras.append(Controls.hint("reroll", sim.rerolls))
		if sim.banishes > 0:
			extras.append(Controls.hint("banish", sim.banishes))
	# Large text has room for one line of hints above the corners, so the rerolls and banishes follow the level's hint on it.
	if big and not extras.is_empty():
		_centred_hint("     ".join([level] + extras), hint_y, CREAM)
		return
	_centred_hint(level, hint_y, CREAM)
	if not extras.is_empty():
		_centred_hint("     ".join(extras), hint_y + 13.0, GOLD_LIGHT)


## Where a row shows chat's vote, at the end of the name line whose baseline is `name_y` and as tall as a tier badge: the number to type on a dark key, then the votes, as {key, votes}.
static func vote_plate(area: Rect2, name_y: float) -> Dictionary:
	var top := name_y - Ui.px - 2.0
	var h := Ui.px + 5.0
	var vw := Ui.width_at(vote_count(888).to_upper(), Ui.px) + 6.0
	var kw := Ui.width_at("8", Ui.px) + 6.0
	var votes := Rect2(area.end.x - vw, top, vw, h)
	return {"key": Rect2(votes.position.x - 3.0 - kw, top, kw, h), "votes": votes}


## A row's votes as the plate writes them.
static func vote_count(votes: int) -> String:
	return TranslationServer.translate("Votes: %d") % votes


## The line telling chat how to vote and how long is left.
static func vote_hint(rows: int, left: float) -> String:
	return TranslationServer.translate("Chat: type 1-%d   %ds") % [rows, ceili(maxf(left, 0.0))]


## The key hint with chat's vote line after it, or the vote line alone when both do not fit in `room` at the text size.
static func hint_with_vote(keys: String, vote: String, room: float) -> String:
	if vote == "":
		return keys
	var both := "     ".join([keys, vote])
	return both if Ui.width_at(both, Ui.px) <= room else vote


## Row `row`'s number to type on its dark key, and its votes beside it, gold on the row chat would take, along a bar of the vote's time left.
func _vote_plate(plate: Dictionary, row: int, count: int, leading: bool) -> void:
	var key: Rect2 = plate.key
	draw_rect(key.grow(1.0), GOLD)
	draw_rect(key, INK)
	text(str(row + 1), Vector2(key.position.x, key.position.y + Ui.px + 2.0), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, key.size.x, false)
	var votes: Rect2 = plate.votes
	draw_rect(votes.grow(1.0), INK)
	draw_rect(votes, GOLD if leading else PARCH_DARK)
	text(vote_count(count).to_upper(), Vector2(votes.position.x, votes.position.y + Ui.px + 2.0), INK, HORIZONTAL_ALIGNMENT_CENTER, votes.size.x, false)
	var bar := Rect2(votes.position.x, votes.end.y - 2.0, votes.size.x, 2.0)
	draw_rect(bar, Color(INK, 0.35))
	var left := clampf(Chat.vote_left / maxf(Chat.vote_seconds, 0.001), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * left), bar.size.y)), RED)


## A soft halo behind a gilded or imperial choice's icon, with a twinkle that comes and goes.
func _icon_glow(c: Vector2, side: float, col: Color, tier: int) -> void:
	draw_circle(c, side * 0.78, Color(col, 0.16))
	draw_circle(c, side * 0.58, Color(col, 0.26))
	var beat := sin(main.clock * (3.0 if tier == 2 else 5.0))
	if beat > 0.0:
		var tip := c + Vector2(side * 0.42, -side * 0.42)
		var arm := roundf(2.0 + 2.0 * beat)
		var light := Color(1, 1, 1, 0.5 + 0.5 * beat)
		draw_rect(Rect2(tip - Vector2(arm, 0.5), Vector2(arm * 2.0, 1.0)), light)
		draw_rect(Rect2(tip - Vector2(0.5, arm), Vector2(1.0, arm * 2.0)), light)


## The tier's plate on a choice's name line: its name and multiplier on the tier's colour from `at`, the multiplier alone when the name does not fit before `limit`, and nothing when neither does.
func _tier_badge(tier: int, at: Vector2, limit: float) -> void:
	var mult := Upgrades.multiplier_text(tier)
	var label := "%s %s" % [Upgrades.tier_name(tier).to_upper(), mult]
	if at.x + Ui.width_at(label, Ui.px) + 6.0 > limit:
		label = mult
	var w := Ui.width_at(label, Ui.px) + 6.0
	if at.x + w > limit:
		return
	var plate := Rect2(at.x, at.y - Ui.px - 2.0, w, Ui.px + 5.0)
	draw_rect(plate.grow(1), INK)
	draw_rect(plate, TIER_COLOURS[tier])
	text(label, Vector2(at.x + 3.0, at.y), INK, HORIZONTAL_ALIGNMENT_LEFT, -1, false)


## A row of buttons under a phone's choice: not now for the gods, or the legion, reroll and banish for a level-up, each the size of `one` and the row centred where it is.
func _touch_choice_buttons(sim: Sim, praying: bool, one: Rect2) -> void:
	var ids: Array = [["not_now", tr("not now")]] if praying else []
	var levelling: bool = main.state == "choose"
	# Large text leaves no room for the build panel beside the rows, so a button swaps it in for them.
	if levelling and not shows_build(false, Ui.scale > 1):
		ids.append(["legion", tr("Back") if main.showing_build else tr("Legion")])
	if levelling and sim.rerolls > 0 and not main.showing_build:
		ids.append(["reroll", "%s (%d)" % [tr("reroll"), sim.rerolls]])
	if levelling and sim.banishes > 0 and not main.showing_build:
		ids.append(["banish", "%s (%d)" % [tr("banish"), sim.banishes]])
	var w := one.size.x
	var row := button_row(ids.map(func(pair: Array) -> String: return pair[0]), one)
	for k in ids.size():
		var r: Rect2 = row[ids[k][0]]
		touch_buttons[ids[k][0]] = r
		panel(r, PARCH)
		var label := str(ids[k][1]).to_upper()
		var size := Ui.fit_size(label, w - 12.0)
		ui.fit_text(self, label, w - 12.0, Vector2(r.position.x, Ui.label_y(r, label, size)), INK, HORIZONTAL_ALIGNMENT_CENTER, w, false, size)


## A row of buttons, one for each id, each the size of `one` and the row centred where `one` is, as {id: rect}.
static func button_row(ids: Array, one: Rect2) -> Dictionary:
	var gap := 8.0
	var x0 := roundf(one.get_center().x - (ids.size() * one.size.x + (ids.size() - 1) * gap) / 2.0)
	var out := {}
	for k in ids.size():
		out[ids[k]] = Rect2(x0 + k * (one.size.x + gap), one.position.y, one.size.x, one.size.y)
	return out


## The reroll and banish buttons under large rows on a computer, for the ones with a use left, as {id: rect}.
static func big_choice_buttons(sim: Sim) -> Dictionary:
	var ids: Array = []
	if sim.rerolls > 0:
		ids.append("reroll")
	if sim.banishes > 0:
		ids.append("banish")
	return button_row(ids, big_layout(3, Ui.view, Touch.inset_tl, Touch.inset_br, false, 0.0).buttons)


## The reroll and banish buttons under large rows on a computer, labelled with their keys as the choice panel's are.
func _big_choice_buttons(sim: Sim) -> void:
	var buttons := big_choice_buttons(sim)
	var over := get_local_mouse_position() - Ui.offset
	for id in buttons:
		var r: Rect2 = buttons[id]
		var armed: bool = id == "banish" and main.banishing
		if armed or r.has_point(over):
			draw_rect(r.grow(2), RED if armed else GOLD)
		panel(r, CREAM if armed else PARCH)
		var label := choice_button_label(sim, id)
		var size := Ui.fit_size(label, r.size.x - 12.0)
		ui.fit_text(self, label, r.size.x - 12.0, Vector2(r.position.x, Ui.label_y(r, label, size)), INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, false, size)


## The width of each of `n` buttons in the row under a phone's choice at the normal text size.
static func touch_button_width(n: int) -> float:
	return minf(130.0, (W - 32.0 - (n - 1) * 8.0) / n)


## The phone button under a choice at a point, or "".
func touch_button_at(p: Vector2) -> String:
	for id in touch_buttons:
		if touch_buttons[id].has_point(p):
			return id
	return ""


## A supply cart's row for the reward `id`, read from the run as it stands.
static func supply_row(sim: Sim, id: String) -> Dictionary:
	return supply_text(id, sim.legion_health(), sim.c_pos.size())


## A supply cart's row as {name, line}: what the reward is, and a line that tells the state it answers.
static func supply_text(id: String, health: Dictionary, coins: int) -> Dictionary:
	match id:
		"heal":
			return {"name": TranslationServer.translate("Heal the legion"),
				"line": TranslationServer.translate("%d wounded, legion at %d%% health, commander at %d%%") % [health.wounded, health.share, health.commander]}
		"magnet":
			return {"name": TranslationServer.translate("Every coin pulled in"),
				"line": TranslationServer.translate("%d coins lie on the field") % coins}
	return {"name": TranslationServer.translate("A free level-up"), "line": TranslationServer.translate("One more choice of arms, drills or recruits")}


## An altar's row for the vow `id` as {name, line, score}: the vow, how it makes the battle harder with its numbers from balance.json and the denarii and luck it pays, and what it adds to the score; or the row that walks away.
static func vow_row(sim: Sim, id: String) -> Dictionary:
	if id == "refuse":
		return {"name": TranslationServer.translate("Walk away"), "line": TranslationServer.translate("Leave the altar and swear nothing. It will not come back."), "score": ""}
	var info: Dictionary = sim.content.vows[id]
	var cfg: Dictionary = sim.b.vows.list[id]
	var harder := vow_hardship(sim, id)
	var pays := TranslationServer.translate("Denarii +%d%%, rare choices +%d%%.") % [roundi(float(cfg.get("denarii", 0.0)) * 100.0), roundi(float(cfg.get("luck", 0.0)) * 100.0)]
	return {"name": str(info.name), "line": "%s %s" % [harder, pays], "score": TranslationServer.translate("Score +%d%%") % roundi(float(cfg.get("score", 0.0)) * 100.0)}


## How the vow `id` makes the battle harder, with its numbers from balance.json.
static func vow_hardship(sim: Sim, id: String) -> String:
	var info: Dictionary = sim.content.vows[id]
	var figures: Array = []
	for fig in info.get("figures", []):
		figures.append(roundi(float(sim.b.vows.list[id].get(fig[0], 0.0)) * float(fig[1])))
	return str(info.text) % figures if not figures.is_empty() else str(info.text)


func _description(sim: Sim, id: String, praying: bool) -> String:
	if main.state == "supply":
		return supply_row(sim, id).line
	if main.state == "vow":
		return vow_row(sim, id).line
	return str(sim.content.gods[id].text) if praying else Upgrades.describe(sim, id)


func _centred_hint(s: String, y: float, col: Color) -> void:
	ui.fit_text(self, s, W - 16.0, Vector2(0, y), col, HORIZONTAL_ALIGNMENT_CENTER, W, true)


func choice_at(p: Vector2) -> int:
	for i in choice_rects.size():
		if choice_rects[i].has_point(p):
			return i
	return -1


## The id of the build panel's icon under `p`, or "" for none.
func build_item_at(p: Vector2) -> String:
	for cell in build_cells:
		if cell[0].grow(2.0).has_point(p):
			return cell[1]
	return ""



## The panel on the right of a level-up that tells of the choice picked out: the build panel mirrored across the middle of the screen.
static func choice_panel_rect() -> Rect2:
	var left := build_rect()
	return Rect2(W - left.end.x, left.position.y, left.size.x, left.size.y)


## The line under a choice's heading: the gods are called, and a supply cart with two picks left asks for two.
static func choose_hint(praying: bool, picks: int) -> String:
	if praying:
		return TranslationServer.translate("Call one")
	return TranslationServer.translate("Choose two") if picks >= 2 else TranslationServer.translate("Choose one")


## The choice panel shows where the build panel does, except on a phone, whose buttons under the rows do its work.
static func shows_choice_panel(other: bool, big: bool) -> bool:
	return shows_build(other, big) and not Touch.phone


## The reroll and banish buttons at the foot of the choice panel, as {id: rect}, the lower one level with the foot of the build panel.
static func choice_panel_buttons() -> Dictionary:
	var r := choice_panel_rect()
	var w := r.size.x - 2.0 * BUILD_PAD
	var foot := r.end.y - BUILD_PAD
	return {"reroll": Rect2(r.position.x + BUILD_PAD, foot - 2.0 * PANEL_BUTTON_H - PANEL_BUTTON_GAP, w, PANEL_BUTTON_H),
		"banish": Rect2(r.position.x + BUILD_PAD, foot - PANEL_BUTTON_H, w, PANEL_BUTTON_H)}


## A button's words: its key or pad button, what it does and how many are left, as the key hints write them.
static func choice_button_label(sim: Sim, id: String) -> String:
	return Controls.hint(id, sim.rerolls if id == "reroll" else sim.banishes).to_upper()


## The choice panel's button at a point that has a use left, or "".
static func choice_button_at(sim: Sim, p: Vector2) -> String:
	var buttons := choice_panel_buttons()
	for id in buttons:
		if buttons[id].has_point(p) and (sim.rerolls if id == "reroll" else sim.banishes) > 0:
			return id
	return ""


## Where each piece of the choice panel goes inside `r` for the choice `id`, as [kind, rect, ...]: its icon, its name and group, a line, what it does now and next as a name and its numbers, how it forges, another line and its history. Text lines carry their words and look, and numbers their now and next.
static func choice_panel_items(sim: Sim, id: String, r: Rect2, foot := -1.0) -> Array:
	var room: float = foot if foot >= 0.0 else choice_panel_buttons().reroll.position.y - PANEL_BUTTON_GAP
	var items: Array = []
	for each in PANEL_ROOMS:
		items = _choice_panel_at(sim, id, r, each[0], each[1])
		if items[-1][1].end.y <= room:
			break
	return items


static func _choice_panel_at(sim: Sim, id: String, r: Rect2, side: float, gap: float) -> Array:
	var items: Array = []
	var lead := Ui.leading()
	var x := r.position.x + BUILD_PAD + 2.0
	var inner := r.size.x - 2.0 * BUILD_PAD - 4.0
	var y := r.position.y + BUILD_PAD + 2.0
	var info: Dictionary = sim.content.upgrade(id)
	var name := str(info.name).to_upper()
	var group := TranslationServer.translate(sim.content.group_of(id)).to_upper()
	# The name stands beside the icon when it fits in two lines there, and under it, across the panel, when it does not.
	var beside := inner - side - 6.0
	var lines := Ui.lines_of(name, beside)
	var fits := lines.size() <= 2 and Ui.width_at(group, Ui.px) <= beside
	for line in lines:
		fits = fits and Ui.width_at(line, Ui.px) <= beside
	if fits:
		var block := (lines.size() + 1) * lead
		var h := maxf(side, block)
		items.append(["icon", Rect2(x, y + floorf((h - side) / 2.0), side, side), id])
		var ty := y + floorf((h - block) / 2.0)
		for line in lines:
			items.append(["text", Rect2(x + side + 6.0, ty, beside, lead), line, "name"])
			ty += lead
		items.append(["text", Rect2(x + side + 6.0, ty, beside, lead), group, "group"])
		y += h + 3.0 + gap
	else:
		items.append(["icon", Rect2(x + floorf((inner - side) / 2.0), y, side, side), id])
		y += side + 3.0
		for line in Ui.lines_of(name, inner):
			items.append(["text", Rect2(x, y, inner, lead), line, "name"])
			y += lead
		items.append(["text", Rect2(x, y, inner, lead), group, "group"])
		y += lead + 3.0 + gap
	items.append(["line", Rect2(x, y, inner, 1.0)])
	y += 4.0 + gap
	for s in Upgrades.stat_lines(sim, id):
		var vw: float = value_width(s[1], s[2])
		var lw: float = Ui.width_at(s[0], Ui.px)
		# A long name puts its numbers on the line under it, written from the right.
		var two := lw + 6.0 + vw > inner
		items.append(["text", Rect2(x, y, minf(lw, inner) if not two else inner, lead), s[0], "label"])
		if two:
			y += lead
		items.append(["value", Rect2(x + inner - vw, y, vw, lead), s[1], s[2]])
		y += lead + gap / 2.0
	# Closing punctuation in Chinese and Japanese may run one glyph past the width it wraps at, so they wrap that much narrower.
	var wrap: float = inner - (Ui.px if Lang.is_han() else 0.0)
	var forge := Upgrades.forge_lines(sim, id)
	if not forge.is_empty():
		y += 2.0 + gap
		for f in forge:
			for line in Ui.lines_of(f, wrap):
				items.append(["text", Rect2(x, y, inner, lead), line, "forge"])
				y += lead
	var history := str(info.get("history", ""))
	if history != "":
		y += 1.0 + gap
		items.append(["line", Rect2(x, y, inner, 1.0)])
		y += 4.0 + gap
		for line in Ui.lines_of(history, wrap):
			items.append(["text", Rect2(x, y, inner, lead), line, "history"])
			y += lead
	return items


## How wide a stat's numbers are written: now, an arrow and next, or only one of them.
static func value_width(now: String, next: String) -> float:
	if now == "" or next == "":
		return Ui.width_at(now + next, Ui.px)
	return Ui.width_at(now, Ui.px) + ARROW_W + Ui.width_at(next, Ui.px)


## The choice picked out on a dark plate on the right, with the reroll and banish buttons at its foot.
func draw_choice_panel(sim: Sim, id: String) -> void:
	var r := choice_panel_rect()
	_upgrade_plate(r, choice_panel_items(sim, id, r))
	var buttons := choice_panel_buttons()
	var over := get_local_mouse_position() - Ui.offset
	for b in buttons:
		var br: Rect2 = buttons[b]
		var live := choice_button_at(sim, br.get_center()) != ""
		var armed: bool = b == "banish" and main.banishing
		if armed or (live and br.has_point(over)):
			draw_rect(br.grow(2), RED if armed else GOLD)
		panel(br, CREAM if armed else (PARCH if live else Color(PARCH_DARK, 0.45)))
		text(choice_button_label(sim, b), Vector2(br.position.x, br.position.y + floorf((br.size.y + Ui.px) / 2.0) - 1.0), INK if live else Color(INK, 0.5), HORIZONTAL_ALIGNMENT_CENTER, br.size.x, false)


## An upgrade the legion has, as the choice panel tells of it, in `r` beside a phone's build; a soldier's or rank's details fill the panel to its foot.
func draw_upgrade_panel(sim: Sim, id: String, r: Rect2) -> void:
	_upgrade_plate(r, choice_panel_items(sim, id, r, r.end.y - BUILD_PAD))


## The choice panel's dark plate and its pieces: the icon, the name and group, the lines, and each stat's numbers now and next.
func _upgrade_plate(r: Rect2, items: Array) -> void:
	draw_rect(r, Color(0.08, 0.05, 0.04, 0.92 if Touch.phone else 0.7))
	draw_rect(r, Color(GOLD, 0.6), false, 1.0)
	var colours := {"name": GOLD_LIGHT, "group": MUTED, "label": MUTED, "forge": GOLD, "history": HISTORY}
	for it in items:
		var at: Rect2 = it[1]
		var base := at.position.y + Ui.px
		match it[0]:
			"icon":
				var icon := icon_of(it[2])
				if icon != null:
					draw_texture_rect(icon, at, false)
			"line":
				draw_rect(at, Color(GOLD, 0.45))
			"text":
				text(it[2], Vector2(at.position.x, base), colours[it[3]], HORIZONTAL_ALIGNMENT_LEFT, -1, it[3] == "name")
			"value":
				var now: String = it[2]
				var next: String = it[3]
				if next == "":
					text(now, Vector2(at.position.x, base), CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
					continue
				var vx := at.position.x
				if now != "":
					text(now, Vector2(vx, base), CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
					vx += Ui.width_at(now, Ui.px)
					_arrow(Vector2(vx + ARROW_W / 2.0, at.position.y + floorf(Ui.leading() / 2.0)))
					vx += ARROW_W
				text(next, Vector2(vx, base), GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, -1, false)


## A small gold arrow pointing right from a stat's number now to its next.
func _arrow(c: Vector2) -> void:
	for k in 3:
		draw_rect(Rect2(floorf(c.x) - 1.0 + k, floorf(c.y) - 2.0 + k, 1.0, 5.0 - 2.0 * k), GOLD)
