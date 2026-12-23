class_name TouchPad
extends Node2D
## The run's touch controls, drawn over the HUD: a stick that stays in the bottom-left corner and round buttons under the right thumb.

const TESTUDO_ICON := preload("res://assets/icons/testudo.png")
const LAUREL_ICON := preload("res://assets/icons/laurel.png")
const FACE := Color(0.96, 0.9, 0.76, 0.92)
const FACE_DIM := Color(0.7, 0.62, 0.5, 0.8)
const FACE_HELD := Color(1.0, 0.95, 0.82, 1.0)
const TRACK := Color(0.32, 0.26, 0.2)
const WOOD := Color(0.62, 0.42, 0.24)

var main: Node
## Each button as {id: {centre, radius}}, laid out afresh every frame for the view and the text size.
var layout := {}
## The finger steering, or -1, with the stick's fixed centre and where the finger is.
var _stick := -1
var _base := Vector2.ZERO
var _finger := Vector2.ZERO
## The button under each finger, by touch index.
var _held := {}
## Buttons pressed since the game last looked, which it takes once each.
var _pressed := {}
## Every finger on the screen by touch index, and whether they make a gesture of the phone's own, such as a screenshot
## swipe, which steers nothing and presses nothing until every finger has lifted.
var _down := {}
var _phone_gesture := false


## The march the stick asks for, as a gamepad's left stick would.
func move() -> Vector2:
	return Touch.stick_vector(_finger - _base, radius()) if _stick >= 0 else Vector2.ZERO


func radius() -> float:
	return Touch.fingertip * Touch.STICK_RADIUS


## Whether the button was pressed since the last look, which uses the press up.
## Whether the run takes the fingers: the battle is on and no answer from the store is open over it.
func _live() -> bool:
	return main != null and main.state == "play" and main.store_answer == ""


func take(id: String) -> bool:
	return _pressed.erase(id)


## The buttons' layout for the view this frame, below the experience strip and above the favour.
func lay_out() -> void:
	var view := get_viewport_rect().size
	var safe := view - Touch.inset_tl - Touch.inset_br
	var favour: Rect2 = Hud.bottom_layout(safe).favour
	layout = Touch.button_layout(view, Touch.inset_tl, Touch.inset_br, Touch.fingertip, Touch.inset_tl.y + favour.position.y, Touch.inset_tl.y + 14.0)
	_base = Touch.stick_home(view, Touch.inset_tl, Touch.inset_br, radius())


func _process(_dt: float) -> void:
	# Turning a phone over moves its camera to the other side without changing the window's size.
	if Engine.get_process_frames() % 60 == 0:
		Touch.fit(get_tree().root.size, Vector2i(get_viewport_rect().size))
	lay_out()
	# A finger still down when a choice opens steers nothing once the run goes on, until it touches again.
	if not _live():
		_stick = -1
		_held.clear()
	_pressed.clear()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_down[event.index] = true
		else:
			_down.erase(event.index)
		if Touch.phone_gesture(event, _down.size()):
			# The fingers already down let go as if lifted, and a button they pressed this frame is not taken.
			_phone_gesture = true
			_stick = -1
			_held.clear()
			_pressed.clear()
		var quiet := _phone_gesture
		if _down.is_empty():
			_phone_gesture = false
		if quiet:
			return
	elif _phone_gesture:
		return
	if not _live():
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			var id := Touch.button_at(layout, p)
			if id != "":
				_held[event.index] = id
				_pressed[id] = true
			elif _stick < 0 and Touch.in_stick_zone(p, get_viewport_rect().size):
				_stick = event.index
				_finger = p
		else:
			_held.erase(event.index)
			if event.index == _stick:
				_stick = -1
	elif event is InputEventScreenDrag and event.index == _stick:
		_finger = event.position


func _draw() -> void:
	if not _live() or main.sim == null or layout.is_empty():
		return
	var sim: Sim = main.sim
	_draw_stick()
	var held := _held.values()
	for id in layout:
		var c: Vector2 = layout[id].centre
		var r: float = layout[id].radius
		match id:
			"testudo":
				var up := sim.testudo_left > 0.0
				var ready := sim.testudo_charge >= 1.0 and not up
				if ready or up:
					_glow(c, r, sim.time)
				disc(self, c, r, ready or up, held.has(id))
				_ring(c, r, 1.0 if up else sim.testudo_charge, ready or up)
				_icon(TESTUDO_ICON, c, r * 1.3, ready or up)
				if sim.testudo_forsworn():
					Hud.forsworn_slash(self, Rect2(c - Vector2.ONE * r * 0.65, Vector2.ONE * r * 1.3))
			"pray":
				var full: bool = sim.gods.full(sim.b)
				var share := clampf(float(sim.gods.favour) / maxf(1.0, sim.gods.need(sim.b)), 0.0, 1.0)
				if full:
					_glow(c, r, sim.time)
				disc(self, c, r, full, held.has(id))
				_ring(c, r, share, full)
				_icon(LAUREL_ICON, c + Vector2(0, -1), r * 1.45, full)
			"build", "wall", "bridge":
				var cost := int(sim.b[{"build": "palisade", "wall": "wall", "bridge": "bridge"}[id]].cost)
				var enough := sim.timber >= cost
				disc(self, c, r, enough, held.has(id))
				var label := str(cost)
				var lay := cost_layout(id, c, r, label)
				picture(self, id, lay.at, r, enough, lay.k)
				var w := Ui.width_at(label, lay.size)
				draw_string(Ui.font(), Vector2(roundf(c.x - w / 2.0), lay.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lay.size, Ui.INK)
			"pause":
				disc(self, c, r, true, held.has(id))
				picture(self, id, c, r, true)


## The stick in its corner, a little fainter while no thumb is on it.
func _draw_stick() -> void:
	var r := radius()
	var a := 1.0 if _stick >= 0 else 0.75
	draw_circle(_base, r, Color(0.08, 0.05, 0.04, 0.3 * a))
	draw_arc(_base, r, 0.0, TAU, 48, Color(Ui.CREAM, 0.6 * a), 2.0)
	var off := (_finger - _base).limit_length(r) if _stick >= 0 else Vector2.ZERO
	draw_circle(_base + off, r * 0.42 + 1.0, Color(Ui.INK, 0.5 * a))
	draw_circle(_base + off, r * 0.42, Color(Ui.PARCH, 0.75 * a))


## A button's parchment face in an ink rim, faded while it cannot be used and brighter while a finger is on it.
static func disc(ci: CanvasItem, c: Vector2, r: float, lit: bool, pressed: bool) -> void:
	ci.draw_circle(c + Vector2(1, 2), r + 1.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, r + 1.0, Ui.INK)
	ci.draw_circle(c, r, FACE_HELD if pressed else (FACE if lit else FACE_DIM))
	ci.draw_arc(c, r - 2.5, 0.0, TAU, 40, Ui.PARCH_DARK, 1.0)


## A charge filling clockwise round the rim from the top, over a dark track, gold once full.
func _ring(c: Vector2, r: float, share: float, full: bool) -> void:
	draw_arc(c, r - 1.5, 0.0, TAU, 40, TRACK, 3.0)
	if share > 0.0:
		draw_arc(c, r - 1.5, -PI / 2.0, -PI / 2.0 + TAU * clampf(share, 0.0, 1.0), 40, Ui.GOLD_LIGHT if full else Ui.GOLD, 3.0)


## A pulsing light round a button that is ready, so it catches the eye at the edge of a busy screen.
func _glow(c: Vector2, r: float, now: float) -> void:
	var pulse := 0.5 + 0.5 * sin(now * 6.0)
	draw_circle(c, r + 3.0 + 3.0 * pulse, Color(1.0, 0.85, 0.4, 0.2 + 0.2 * pulse))


func _icon(tex: Texture2D, c: Vector2, side: float, lit: bool) -> void:
	var s := Vector2.ONE * roundf(side)
	draw_texture_rect(tex, Rect2((c - s / 2.0).round(), s), false, Color.WHITE if lit else Color(0.6, 0.58, 0.55))


## A drawn sign for each timber work: a few pointed stakes for the palisade, a railed row of them for the wall, planks for the bridge; and the pause's two bars.
static func picture(ci: CanvasItem, id: String, c: Vector2, r: float, lit: bool, k := 0.0) -> void:
	var wood := WOOD if lit else WOOD.darkened(0.3)
	if k <= 0.0:
		k = maxf(1.0, roundf(r / 10.0))
	match id:
		"build", "wall":
			var n := 3 if id == "build" else 5
			var w := (3.0 if id == "build" else 2.0) * k
			var step := w + k
			var x0 := roundf(c.x - (n * step - k) / 2.0)
			var foot := roundf(c.y + 4.0 * k)
			if id == "wall":
				ci.draw_rect(Rect2(x0 - 2.0, foot - 4.0 * k - 1.0, n * step - k + 4.0, k + 2.0), Ui.INK)
			for i in n:
				var tall := (9.0 if i == 1 else 7.5) * k if id == "build" else 7.0 * k
				_stake(ci, Vector2(x0 + i * step, foot - tall), w, tall, wood)
			if id == "wall":
				ci.draw_rect(Rect2(x0 - 1.0, foot - 4.0 * k, n * step - k + 2.0, k), wood.darkened(0.25))
		"bridge":
			var w := 12.0 * k
			var top := roundf(c.y - 3.5 * k)
			var x := roundf(c.x - w / 2.0)
			ci.draw_rect(Rect2(x - 1.0, top - 1.0, w + 2.0, 7.0 * k + 2.0), Ui.INK)
			for n in 4:
				ci.draw_rect(Rect2(x + n * 3.0 * k, top, 2.0 * k, 7.0 * k), wood)
			ci.draw_rect(Rect2(x, top + k, w, k), wood.lightened(0.3))
			ci.draw_rect(Rect2(x, top + 5.0 * k, w, k), wood.darkened(0.3))
		"pause":
			var bar := Vector2(maxf(2.0, roundf(r * 0.22)), roundf(r * 0.8))
			for side in [-1.0, 1.0]:
				ci.draw_rect(Rect2((c + Vector2(side * bar.x * 1.1 - bar.x / 2.0, -bar.y / 2.0)).round(), bar), Ui.INK)


## A timber button's picture and the timber its work costs, set one over the other in the middle of the face inside its rim, as {at (the picture's centre), k (its scale), size, y (the cost's baseline)}.
static func cost_layout(id: String, c: Vector2, r: float, label: String) -> Dictionary:
	var face := Vector2(c.y - r + 3.0, c.y + r - 3.0)
	var home := roundf(c.y)
	var out := {}
	# The picture keeps its size before the figures do, and both step down until the palisade, the tallest, leaves a row clear above and below, so the three buttons match.
	for k in range(maxi(1, roundi(r / 10.0)), 0, -1):
		var pic := picture_rows(id, Vector2(c.x, home), float(k)) - Vector2.ONE * home
		var tallest := picture_rows("build", Vector2(c.x, home), float(k))
		for size in [Ui.px, Ui.small_px()]:
			var figures := Ui.letter_rows(label, size)
			var tall := pic.y - pic.x + 1.0 + figures.y - figures.x
			# On the smallest buttons the stakes' points, rather than the figures, run into the rim.
			var top := floorf(face.x + (face.y - face.x - tall) / 2.0) if tall <= face.y - face.x else floorf(face.y - tall)
			out = {"at": Vector2(c.x, top - pic.x), "k": float(k), "size": size, "y": top + pic.y - pic.x + 1.0 - figures.x}
			if tallest.y - tallest.x + 1.0 + figures.y - figures.x + 2.0 <= face.y - face.x:
				return out
	return out


## The rows a picture drawn by `picture` at `c` with scale `k` covers, outline included, as (first, the first under it).
static func picture_rows(id: String, c: Vector2, k: float) -> Vector2:
	if id == "bridge":
		var top := roundf(c.y - 3.5 * k)
		return Vector2(top - 1.0, top + 7.0 * k + 1.0)
	var foot := roundf(c.y + 4.0 * k)
	return Vector2(foot - (9.0 if id == "build" else 7.0) * k - 1.0, foot + 1.0)


## One sharpened stake standing at `at`, its top left corner, in an ink outline with a lit left edge.
static func _stake(ci: CanvasItem, at: Vector2, w: float, tall: float, wood: Color) -> void:
	var tip := ceilf(w / 2.0)
	var shape := PackedVector2Array([at + Vector2(0, tip), at + Vector2(w / 2.0, 0), at + Vector2(w, tip), at + Vector2(w, tall), at + Vector2(0, tall)])
	var outline := PackedVector2Array([at + Vector2(-1, tip), at + Vector2(w / 2.0, -1.5), at + Vector2(w + 1, tip), at + Vector2(w + 1, tall + 1), at + Vector2(-1, tall + 1)])
	ci.draw_colored_polygon(outline, Ui.INK)
	ci.draw_colored_polygon(shape, wood)
	ci.draw_rect(Rect2(at + Vector2(0, tip), Vector2(maxf(1.0, w / 3.0), tall - tip)), wood.lightened(0.3))
