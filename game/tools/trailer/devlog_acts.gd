extends Node2D
## The dev logs' staging: whatever the narrator says he added arrives on his word. shots.gd adds this to the field for a
## dev_ shot, which make_devlog.py records with the episode and its narration, so it reads the same timeline as the edit.
## The pieces it adds are drawn here from the game's own atlas, over the field and sorted by depth among themselves.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
const FPS := 30.0
## The grey an empty Godot project shows.
const EMPTY := Color(0.3, 0.3, 0.3)
## How long something takes to drop into place and how far above its place it starts, and how long a piece takes to pop up.
const DROP := 0.3
const FALL := 260.0
const POP := 0.25
## Day 1: the half width of the fort's yard, the trees round the commander as [kind, offset], where the barbarian
## stands and where he is put down outside the wall, and how long the fort takes to go up.
const FORT_HALF := 70.0
## How far past the wall the ground is cleared of trees, since a camp stood in open ground.
const CLEARING := 30.0
const TREES := [["oak", Vector2(-55, -40)], ["pine", Vector2(45, -62)], ["birch", Vector2(-88, 38)], ["fir", Vector2(88, -8)],
	["oak", Vector2(-35, -118)], ["pine", Vector2(40, -128)]]
const BARBARIAN := Vector2(30, 46)
const OUTSIDE := Vector2(4, 98)
const BUILD := 1.3
## The testudo: how fast the legion marches up the field, how far ahead the archers stand and how far apart, how far the
## view is set above the legion's start, how often each archer shoots and how long his arrows fly.
const MARCH_PACE := 0.26
const ARCHERS_AHEAD := 212.0
const ARCHERS_X := [-72.0, -46.0, 46.0, 72.0]
const MARCH_VIEW := 110.0
const VOLLEY_EVERY := 0.8
const ARROW_FLIGHT := 0.9
## How fast the chariot drives on the ground and across the shields, and how high the shields lift it.
const DRIVE_SPEED := 110.0
const ON_TOP_SPEED := 50.0
const SHIELD_TOP := 24.0
## The war elephant's walk and run, in game pixels a second, and how far in front of the legion he and the pig stop.
const WALK := 80.0
const RUN := 170.0
const ELEPHANT_STOP := 140.0
const PIG_STOP := 30.0
## Socks: how slowly the cold legion trudges through the rain, how far right of the middle it starts, and how fast it
## marches off once its socks are on.
const TRUDGE := 0.17
const TRUDGE_FROM := 50.0
const WARM_PACE := 0.9
## The pig: how fast the legion advances on the elephant, and how fast it charges after him once he runs.
const ADVANCE := 0.16
const CHARGE := 1.0
## Seashells: how fast the legion sweeps round the beach gathering the shells.
const SWEEP := 0.7
## How far from its start the legion is moved for the pig's episode, onto open sand away from the ruined wall.
const PIG_GROUND := Vector2(0, 300)
## The seashells' episode: how many coins lie on the sand and what each is worth.
const COINS := 16
const COIN_VALUE := 9
## The AAA short's horde cap, poured in just beyond the view but no further than a barbarian chases.
const HORDE_CAP := 1100
const POUR_BEYOND := 260.0
const POUR_REACH := 580.0
## The legion's calm march before the horde, and the lone legionary's march through the forest, as shares of full pace.
const CALM_PACE := Vector2(0.3, -0.25)
const RIDGE_PACE := 0.8
## The lone legionary's stroll on the empty grass, in game pixels and radians a second, so he shows several of his sides.
const STROLL := 52.0
const STROLL_TURN := 0.9
const LOOK_AROUND := ["south", "south-west", "west", "south", "east", "south-east"]

var main: Node
var sim: Sim
var plan: DevlogPlan
var shot := ""
var _atlas: Atlas
var _actors: Array = []
var _dust: Array = []
var _done := {}
var _rng := RandomNumberGenerator.new()
## The camera: the field is drawn `_zoom` times larger with the point `_focus` at `_screen` in the view.
var _zoom := 1.0
var _focus := Vector2.ZERO
var _screen := Vector2(180, 320)
var _shadows := {}
var _home := Vector2.ZERO
var _layers: Array = []
var _trees: Array = []
var _roman: Dictionary
var _barbarian: Dictionary
var _pieces: Array = []
var _cleared: Array = []
var _shove_at := INF
var _chariot: Dictionary
var _archers: Array = []
var _arrows: Array = []
var _block := Rect2()
var _cart: Dictionary
var _socks: Array = []
var _warm := {}
var _drops := PackedVector2Array()
var _elephant: Dictionary
var _pig: Dictionary
var _coins := PackedVector2Array()
var _released := false
var _elephant_stop := 0.0


func _init(game: Node, name: String) -> void:
	main = game
	shot = name


func _ready() -> void:
	# This runs after main.gd and shots.gd each frame, so it has the last word on the field before it is drawn.
	process_priority = 20
	sim = main.sim
	plan = DevlogPlan.new(str(main.args.get("episode", "")), str(main.args.get("voice", "")))
	_atlas = main.world.atlas
	_rng.seed = 26
	_home = sim.commander.pos
	sim.horde.next_band = 1e9
	sim.horde.spawn_acc = -1e9
	main.look_march = Vector2.ZERO
	# The dev log writes its own labels over the picture, so the game's banners would say them twice.
	main.hud.visible = false
	call("_setup_" + shot.trim_prefix("dev_"))
	_process(0.0)


func _process(dt: float) -> void:
	# The movie writer draws one frame per process step, so the frame count is the recording's own clock.
	var t := Engine.get_frames_drawn() / FPS - DevlogPlan.FROM + plan.shot_start(shot)
	call("_step_" + shot.trim_prefix("dev_"), t)
	for d in _dust.duplicate():
		d.life -= dt
		d.pos += d.vel * dt
		d.vel *= 0.9
		if d.life <= 0.0:
			_dust.erase(d)
	var world: Node2D = main.world
	world.scale = Vector2(_zoom, _zoom)
	world.position = (_screen - _focus * _zoom).round()
	if sim.shake > 0.0:
		world.position += Vector2(_rng.randi_range(-3, 3), _rng.randi_range(-3, 3))
	queue_redraw()


# Helpers ---------------------------------------------------------------------

## Seconds since one of the episode's acts, negative before it.
func _since(t: float, act: String) -> float:
	return t - plan.act(act)


func _once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true


## Rises past 1 and settles back, for things that pop into place.
static func _pop(u: float) -> float:
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	var v := u - 1.0
	return 1.0 + 2.70158 * v * v * v + 1.70158 * v * v


func _sound(name: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/sfx/%s.ogg" % name)
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Effects"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _actor(kind: String, name: String, at: Vector2, extra := {}) -> Dictionary:
	var a := {"kind": kind, "name": name, "pos": at, "dir": "south", "anim": "idle", "clock": 0.0, "scale": 1.0,
		"squash": 1.0, "lift": 0.0, "alpha": 1.0, "shown": false, "shadow": 0}
	a.merge(extra, true)
	_actors.append(a)
	return a


func _puff(at: Vector2, n: int, spread := 14.0) -> void:
	for i in n:
		var v := Vector2.from_angle(_rng.randf_range(PI, TAU)) * _rng.randf_range(10.0, 30.0)
		_dust.append({"pos": at + Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-2.0, 2.0)), "vel": v,
			"life": _rng.randf_range(0.3, 0.55), "max": 0.55, "size": _rng.randf_range(2.0, 4.0)})


## Turns the legion to face this way, every man in his place.
func _face(angle: float) -> void:
	sim.facing_angle = angle
	sim.commander.facing = Vector2.from_angle(angle)
	sim.legion.place_all(angle)


## Where the legion stands: the middle of its men, and the box round them.
func _legion_box() -> Rect2:
	var box := Rect2(sim.commander.pos, Vector2.ZERO)
	for s in sim.soldiers:
		box = box.expand(s.pos)
	return box


## A picture kept beside the scripts that make it, outside the game's own files.
static func _outside(name: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path("res://").path_join("../tools/trailer/devlog_icons/" + name))


func _shadow(w: int) -> Texture2D:
	if not _shadows.has(w):
		_shadows[w] = ImageTexture.create_from_image(main.world.shadow_image(w))
	return _shadows[w]


func _draw() -> void:
	var tex := _atlas.texture
	var order := _actors.filter(func(a: Dictionary) -> bool: return a.shown)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.y < b.pos.y)
	for a in order:
		if a.shadow > 0 and a.lift < 6.0 and a.scale > 0.3:
			var sh := _shadow(a.shadow)
			var size: Vector2 = Vector2(sh.get_size()) * float(a.scale)
			draw_texture_rect(sh, Rect2((a.pos - size / 2.0).round(), size), false, Color(1, 1, 1, a.alpha))
		if a.kind == "image":
			var img: Texture2D = a.tex
			var s: Vector2 = Vector2(img.get_size()) * float(a.scale)
			draw_texture_rect(img, Rect2((a.pos - Vector2(s.x / 2.0, s.y) - Vector2(0, a.lift)).round(), s), false, Color(1, 1, 1, a.alpha))
			continue
		var f: Array = _atlas.unit_frame(a.name, a.anim, a.dir, a.clock * 11.0) if a.kind == "unit" else _atlas.prop_frame(a.name)
		var rect: Rect2 = f[0]
		var anchor: Vector2 = f[1]
		var k := Vector2(a.scale, a.scale * a.squash)
		var dest: Vector2 = a.pos - anchor * k - Vector2(0, a.lift)
		draw_texture_rect_region(tex, Rect2(dest.round(), rect.size * k), rect, Color(1, 1, 1, a.alpha))
	for d in _dust:
		var k: float = clampf(d.life / d.max, 0.0, 1.0)
		draw_circle(d.pos.round(), d.size * (1.5 - k * 0.5), Color(0.86, 0.79, 0.64, 0.7 * k))
	if not _drops.is_empty():
		for p in _drops:
			draw_line(p, p + Vector2(-1.5, 5.0), Color(0.8, 0.86, 0.95, 0.55), 1.0)
	for b in _breaths():
		draw_circle(b[0], b[1], Color(0.96, 0.98, 1.0, b[2]))


# Day 1: a fort every night -----------------------------------------------------

func _setup_day1() -> void:
	RenderingServer.set_default_clear_color(EMPTY)
	# The field's own sprites are left out; only its ground shows, once the grass is added.
	main.world.self_modulate.a = 0.0
	for c in main.world.get_children():
		if c != self and c is CanvasItem:
			_layers.append(c)
			c.visible = false
	_zoom = 2.0
	_focus = _home
	_screen = Vector2(180, 400)
	for tr in TREES:
		var near: bool = absf(tr[1].x) < FORT_HALF + CLEARING and absf(tr[1].y) < FORT_HALF + CLEARING
		var a := _actor("prop", tr[0], _home + tr[1])
		_trees.append(a)
		if near:
			_cleared.append(a)
	_roman = _actor("unit", "commander", _home, {"dir": "south-east", "shadow": 16})
	_barbarian = _actor("unit", "barbarian_club", _home + BARBARIAN, {"dir": "north-west", "shadow": 16})
	var pictures: Array = sim.objectives._fort_pictures(_home, FORT_HALF, sim.b.fort)
	pictures = pictures.filter(func(p: Array) -> bool: return p[0] != "" and not String(p[0]).contains("tent"))
	pictures.append(["fort_gate", _home + Vector2(0, FORT_HALF), 0.0])
	pictures.append_array([["tent", _home + Vector2(-40, -26), 0.0], ["tent", _home + Vector2(40, -26), 0.0],
		["command_tent", _home + Vector2(0, -40), 0.0]])
	pictures.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)
	for i in pictures.size():
		var a := _actor("prop", pictures[i][0], pictures[i][1], {"at": BUILD * i / pictures.size()})
		_pieces.append(a)
		# The barbarian is put out over the front wall as it goes up.
		if pictures[i][1].y > _home.y + FORT_HALF - 10.0 and _shove_at == INF:
			_shove_at = a.at


func _step_day1(t: float) -> void:
	var grass := _since(t, "grass")
	for c in _layers:
		c.visible = grass >= 0.0
		c.modulate.a = clampf(grass / 0.35, 0.0, 1.0)
	if grass >= 0.0 and _once("grass"):
		_sound("level_1", -8.0)
	var trees := _since(t, "trees")
	for i in _trees.size():
		var u: float = (trees - i * 0.08) / POP
		_trees[i].shown = u > 0.0
		_trees[i].scale = _pop(u)
		if u > 0.0 and _once("tree%d" % i):
			_sound("thump_%d" % (1 + i % 3), -12.0, 1.3)
	_drop(_roman, _since(t, "roman"), "roman")
	_drop(_barbarian, _since(t, "barbarian"), "barbarian")
	var build := _since(t, "build")
	# The camera draws back to take in the whole fort as the narrator turns to it.
	var back := clampf((t - plan.cue("1:So")) / 0.7, 0.0, 1.0)
	back = back * back * (3.0 - 2.0 * back)
	_zoom = lerpf(2.0, 1.0, back)
	_screen = Vector2(180, lerpf(400.0, 365.0, back))
	# The trees on and around the yard are felled first, as the soldiers cleared the ground before they dug.
	for a in _cleared:
		if build >= -0.2 and a.name != "stump":
			a.name = "stump"
			a.scale = 0.0
			_puff(a.pos, 6)
			if _once("felled"):
				_sound("tree_1", -14.0)
		if a.name == "stump":
			a.scale = _pop((build + 0.2) / POP)
	var landed := 0
	for i in _pieces.size():
		var a: Dictionary = _pieces[i]
		var u: float = (build - a.at) / 0.18
		a.shown = u > 0.0
		a.scale = _pop(u)
		if u >= 1.0:
			landed += 1
			if _once("piece%d" % i):
				_puff(a.pos, 3, 10.0)
				if i % 3 == 0:
					_sound("stake_%d" % (1 + i / 3 % 3), -9.0, _rng.randf_range(0.9, 1.15))
	if landed == _pieces.size() and _once("built"):
		_sound("fort_1", -5.0)
	_shove(build - _shove_at)


## Drops a man from above onto his place, squashing a little as he lands.
func _drop(a: Dictionary, d: float, key: String) -> void:
	a.shown = d > 0.0
	var u := clampf(d / DROP, 0.0, 1.0)
	a.lift = FALL * (1.0 - u * u)
	a.squash = 1.0 - 0.2 * clampf(1.0 - (d - DROP) / 0.12, 0.0, 1.0) if d >= DROP else 1.0
	if d >= DROP and _once(key):
		_puff(a.pos, 8)
		_sound("thump_2", -6.0)


## Lifts the barbarian over the front wall as it rises and sets him down outside, facing the gate.
func _shove(d: float) -> void:
	if d < 0.0:
		return
	var u := clampf(d / 0.4, 0.0, 1.0)
	_barbarian.pos = _home + BARBARIAN.lerp(OUTSIDE, u)
	_barbarian.lift = 4.0 * 34.0 * u * (1.0 - u)
	_barbarian.dir = "south" if u < 1.0 else "north"
	_barbarian.squash = 1.0 - 0.2 * clampf(1.0 - (d - 0.4) / 0.12, 0.0, 1.0) if u >= 1.0 else 1.0
	if u >= 1.0 and _once("outside"):
		_puff(_barbarian.pos, 8)
		_sound("thump_3", -7.0, 0.85)


# Day 9: the testudo ------------------------------------------------------------

func _setup_testudo() -> void:
	_face(-PI / 2.0)
	_block = _legion_box()
	_zoom = 2.0
	var start := _block.get_center()
	# The view holds still, so the legion is seen to march up the screen towards the archers.
	_focus = start + Vector2(0, -MARCH_VIEW)
	_screen = Vector2(180, 410)
	# Two archers each side, clear of the badge that names the testudo between them.
	for x in ARCHERS_X:
		_archers.append(_actor("unit", "gaul_archer", Vector2(start.x + x, start.y - ARCHERS_AHEAD),
			{"dir": "south", "shadow": 14, "shown": true}))
	_chariot = _actor("unit", "chariot", Vector2(start.x - 150.0, start.y + 2.0), {"dir": "east", "anim": "move", "shadow": 30})


func _step_testudo(t: float) -> void:
	var up := _since(t, "raise") >= 0.0
	if up:
		sim.testudo_left = 99.0
		if _once("raise"):
			sim.event("testudo", sim.commander.pos)
			sim.shake = maxf(sim.shake, 0.15)
	var halt := _since(t, "halt")
	main.look_march = Vector2(0, -MARCH_PACE) if t >= 0.0 and halt < 0.0 else Vector2.ZERO
	if halt >= 0.0 and _once("halt"):
		_block = _legion_box()
		_chariot.pos = Vector2(_chariot.pos.x, _block.get_center().y + 2.0)
	_step_volleys(t, up, halt < 0.0)
	var d := _since(t, "drive") - 0.3
	_chariot.shown = d >= 0.0 and _chariot.pos.x < _focus.x + 150.0
	if d < 0.0:
		return
	if _once("drive"):
		_sound("charge_1", -4.0)
	# It slows to a careful walk while it is up on the shields.
	var x: float = _chariot.pos.x if d > 0.0 else _focus.x - 150.0
	var over := x > _block.position.x - 6.0 and x < _block.end.x + 6.0
	x += (ON_TOP_SPEED if over else DRIVE_SPEED) / FPS
	_chariot.pos = Vector2(x, _chariot.pos.y)
	_chariot.clock = d
	# The wheels ride up onto the shields at the edge of the block, rattle across them and drop off the far side.
	var on := clampf(minf(x - (_block.position.x - 14.0), _block.end.x + 14.0 - x) / 12.0, 0.0, 1.0)
	on = on * on * (3.0 - 2.0 * on)
	_chariot.lift = SHIELD_TOP * on + (roundf(sin(x * 0.55)) if on >= 1.0 else 0.0)
	if on > 0.5:
		var beat := int(d / 0.15)
		if _once("rattle%d" % beat):
			_sound("thump_%d" % (1 + beat % 3), -13.0, 1.35)


## The archers take turns to loose a volley at the marching legion; before the shields lock the arrows strike men, after
## it they glance off the shields with a clang.
func _step_volleys(t: float, up: bool, shooting: bool) -> void:
	var shoot := _since(t, "shoot")
	for i in _archers.size():
		var a: Dictionary = _archers[i]
		var since := shoot - i * VOLLEY_EVERY / _archers.size()
		var n := int(since / VOLLEY_EVERY) if since >= 0.0 else -1
		a.anim = "attack" if since >= 0.0 and fposmod(since, VOLLEY_EVERY) < 0.5 and shooting else "idle"
		a.clock = fposmod(since, VOLLEY_EVERY) if a.anim == "attack" else t
		if shooting and n >= 0 and _once("volley%d_%d" % [i, n]):
			var box := _legion_box()
			# Aimed at the front ranks, a little ahead of where they are, since the legion marches on while the arrows fly.
			var to := Vector2(_rng.randf_range(box.position.x + 6.0, box.end.x - 6.0), _rng.randf_range(box.position.y - 14.0, box.get_center().y - 14.0))
			sim.horde.foe_lobs.append({"from": a.pos, "to": to, "t": 0.0, "dur": ARROW_FLIGHT, "radius": 12.0, "dmg": 0.0, "volley": true})
			_arrows.append({"at": t + ARROW_FLIGHT, "to": to})
			_sound("arrow_%d" % (1 + n % 2), -10.0, 0.9 + 0.05 * i)
	for r in _arrows.duplicate():
		if t < r.at:
			continue
		_arrows.erase(r)
		if up:
			sim.event("shield", r.to)
			_puff(r.to, 3, 6.0)
	if up:
		for u in sim.units:
			u.flash = 0.0


# Day 17: socks -----------------------------------------------------------------

func _setup_socks() -> void:
	_face(PI)
	_block = _legion_box()
	_zoom = 2.0
	# The view holds still with the legion to the right, so it is seen to trudge left through the rain.
	_focus = _block.get_center() + Vector2(-TRUDGE_FROM, 0)
	_screen = Vector2(180, 410)
	_cart = _actor("prop", "supply_cart", Vector2(_block.position.x - 34.0, _focus.y + 10.0))
	var tex := ImageTexture.create_from_image(_outside("sock_small.png"))
	var men: Array = [sim.commander] + sim.soldiers
	for i in men.size():
		_socks.append(_actor("image", "sock", _cart.pos, {"tex": tex, "man": i}))
	_socks.shuffle()


func _step_socks(t: float) -> void:
	var rain := _since(t, "rain")
	var cold := _since(t, "cold")
	var men: Array = [sim.commander] + sim.soldiers
	# A cold man is drawn in the pale blue of a frightened one, until his socks reach him.
	for i in men.size():
		men[i].afraid = 1.0 if cold >= 0.0 and not _warm.has(i) else 0.0
		men[i].fear = 0.0
	var cart := _since(t, "cart")
	var cheer := _since(t, "cheer")
	if cheer >= 1.2:
		main.look_march = Vector2(0, -WARM_PACE)
	elif cold >= 0.0 and cart < 0.0 and fposmod(cold, 1.0) < 0.5:
		# The game marches a legion no slower than this, so short halts make the cold trudge slower still.
		main.look_march = Vector2(-TRUDGE, 0)
	else:
		main.look_march = Vector2.ZERO
	_cart.shown = cart >= 0.0
	_cart.scale = _pop(cart / POP)
	if cart >= 0.0 and _once("cart_at"):
		_block = _legion_box()
		_cart.pos = Vector2(_block.position.x - 34.0, _block.get_center().y + 10.0)
	if cart >= 0.0 and _once("cart"):
		_sound("thump_2", -6.0, 0.8)
		_puff(_cart.pos, 8)
	var socks := _since(t, "socks")
	for i in _socks.size():
		var a: Dictionary = _socks[i]
		var u := (socks - i * 0.05) / 0.45
		a.shown = u > 0.0 and u < 1.0
		if u <= 0.0:
			continue
		var to: Vector2 = men[a.man].pos + Vector2(0, -2)
		var from: Vector2 = _cart.pos + Vector2(0, -26)
		var k := clampf(u, 0.0, 1.0)
		a.pos = from.lerp(to, k)
		a.lift = 40.0 * k * (1.0 - k) + 26.0 * k
		if u >= 1.0 and _once("sock%d" % i):
			_warm[a.man] = true
			if i % 3 == 0:
				_sound("coin_1", -15.0, 1.4)
	if cheer >= 0.0 and cheer < 1.2:
		if _once("cheer"):
			_sound("roar_1", -5.0)
		# Every man turns to the front and hops, each a little out of step with his neighbours, then they march off warm.
		for i in sim.soldiers.size():
			var s: Dictionary = sim.soldiers[i]
			s.pos = s.target + Vector2(0, -roundf(absf(sin(cheer * 7.0 + i * 0.9)) * 3.0))
			s.facing = Vector2.DOWN
			s.moving = false
		sim.commander.facing = Vector2.DOWN
	_step_drops(rain)


func _setup_drops() -> void:
	for i in 90:
		_drops.append(_focus + Vector2(_rng.randf_range(-100, 100), _rng.randf_range(-170, 170)))


## Britannia's drizzle, falling across the whole view and wrapping round it.
func _step_drops(rain: float) -> void:
	if rain < 0.0:
		_drops.clear()
		return
	if _drops.is_empty():
		_setup_drops()
	var box := Rect2(_focus - Vector2(100, 170), Vector2(200, 340))
	for i in _drops.size():
		var p := _drops[i] + Vector2(-12.0, 150.0) / FPS
		p.x = box.position.x + fposmod(p.x - box.position.x, box.size.x)
		p.y = box.position.y + fposmod(p.y - box.position.y, box.size.y)
		_drops[i] = p


## A puff of breath at each cold man's mouth, each in his own time: [where, how big, how clear].
func _breaths() -> Array:
	var out: Array = []
	if shot != "dev_socks":
		return out
	var t := Engine.get_frames_drawn() / FPS - DevlogPlan.FROM
	var cold := _since(t, "cold")
	if cold < 0.0:
		return out
	var men: Array = [sim.commander] + sim.soldiers
	for i in men.size():
		if _warm.has(i):
			continue
		var k := fposmod(cold + i * 0.37, 1.4) / 0.8
		if k < 1.0:
			var u: Dictionary = men[i]
			out.append([(u.pos + Vector2(3, -24 - 5.0 * k)).round(), 1.0 + 1.5 * k, 0.6 * (1.0 - k)])
	return out


# Day 26: a pig for the elephant ------------------------------------------------

func _setup_pig() -> void:
	sim.commander.pos += PIG_GROUND
	_face(0.0)
	_block = _legion_box()
	_zoom = 1.0
	_focus = _block.get_center()
	_screen = Vector2(118, 440)
	var y := _focus.y + 2.0
	_elephant_stop = _block.end.x + ELEPHANT_STOP
	_elephant = _actor("unit", "war_elephant", Vector2(_elephant_stop + 200.0, y), {"dir": "west", "anim": "move", "shadow": 64})
	_pig = _actor("unit", "boar", Vector2(_block.end.x + PIG_STOP, y + 4.0), {"dir": "east", "shadow": 20})


func _step_pig(t: float) -> void:
	var stop := _elephant_stop
	var walk := _since(t, "elephant")
	var flee := _since(t, "flee") - 0.25
	# The legion advances to meet the elephant, halts when the pig goes down, and charges after him once he runs.
	if flee >= 1.0:
		main.look_march = Vector2(CHARGE, 0)
	elif walk >= 0.0 and _since(t, "pig") < 0.0:
		main.look_march = Vector2(ADVANCE, 0)
	else:
		main.look_march = Vector2.ZERO
	if _since(t, "pig") >= 0.0 and _once("pig_at"):
		_block = _legion_box()
		_pig.pos = Vector2(_block.end.x + PIG_STOP, _pig.pos.y)
	_elephant.shown = walk >= 0.0
	if walk >= 0.0 and flee < 0.0:
		_elephant.pos = Vector2(maxf(stop, stop + 200.0 - WALK * walk), _elephant.pos.y)
		var walking: bool = _elephant.pos.x > stop
		_elephant.anim = "move" if walking else "idle"
		_elephant.clock = walk * 0.8
		var step := int(walk / 0.5)
		if walking and _once("step%d" % step):
			_sound("thump_1", -7.0, 0.55)
	elif flee >= 0.0:
		# He rears back from the pig, turns and runs.
		if _once("rear"):
			_sound("horn_1", -8.0, 1.6)
		_elephant.dir = "east"
		_elephant.anim = "move"
		_elephant.lift = 8.0 * clampf(1.0 - absf(flee - 0.15) / 0.15, 0.0, 1.0)
		_elephant.pos = Vector2(stop + RUN * maxf(0.0, flee - 0.3), _elephant.pos.y)
		_elephant.clock = flee * 1.6
		var step := int(flee / 0.25)
		if flee > 0.3 and _once("run%d" % step) and _elephant.pos.x < _focus.x + 400.0:
			_sound("thump_1", -9.0, 0.65)
	var pig := _since(t, "pig")
	_drop(_pig, pig, "pig")
	# It squeals, with two little hops, then trots a few steps after him.
	var squeal := _since(t, "flee")
	if squeal >= 0.0:
		if _once("squeal"):
			_sound("hurt_1", -4.0, 1.9)
		_pig.lift = 5.0 * absf(sin(clampf(squeal, 0.0, 0.5) * TAU))
		var trot := clampf((squeal - 0.7) / 0.5, 0.0, 1.0)
		_pig.anim = "move" if trot > 0.0 and trot < 1.0 else "idle"
		_pig.clock = squeal
		_pig.pos = Vector2(_block.end.x + PIG_STOP + 24.0 * trot + maxf(0.0, (squeal - 1.2) * 60.0), _pig.pos.y)


# Day 34: seashells -------------------------------------------------------------

func _setup_seashells() -> void:
	_block = _legion_box()
	_zoom = 2.0
	_focus = _block.get_center()
	_screen = Vector2(180, 420)
	for i in COINS:
		var a := TAU * i / COINS + _rng.randf_range(-0.15, 0.15)
		var r := _rng.randf_range(58.0, 82.0)
		var p := _focus + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.7 - 10.0)
		_coins.append(p)
		sim.drop_coin(p, COIN_VALUE)


func _step_seashells(t: float) -> void:
	if _since(t, "neptune") >= 0.0 and _once("neptune"):
		main._look_at_god("neptune")
	if _since(t, "line_up") >= 0.0 and _once("line_up"):
		_sound("horn_1", -9.0)
	# Once the loot is seashells the legion sweeps round the beach for them.
	if _since(t, "shells") >= 0.35:
		var off: Vector2 = sim.commander.pos - _focus
		var r := off.length()
		var out := off.normalized() if r > 1.0 else Vector2.RIGHT
		# Out to the ring of shells first, then round it.
		var along: Vector2 = Vector2(-out.y, out.x) * (1.0 if r > 45.0 else 0.2) + out * clampf((65.0 - r) / 25.0, -1.0, 1.0)
		main.look_march = along.normalized() * SWEEP
	else:
		main.look_march = Vector2.ZERO
	var shells := _since(t, "shells")
	if shells >= 0.0 and _once("shells"):
		_sound("godready_1", -5.0)
		_to_shells()
	_released = shells >= 0.35
	if not _released:
		# The loot lies where it fell until it is seashells, out of reach of the men round it.
		for i in mini(_coins.size(), sim.c_pos.size()):
			sim.c_pos[i] = _coins[i]
			sim.c_pull[i] = 0
	elif _once("release"):
		# Seashells buy nothing, so gathering them must not level the legion up and bring in new men.
		sim.c_val.fill(0)
		sim.c_pull.fill(1)


## Paints a seashell over the coin's two pictures in the atlas, so every coin on the field is drawn as one.
func _to_shells() -> void:
	var img := _atlas.texture.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for pair in [["coin_rimmed", "shell_coin_rimmed.png"], ["coin", "shell_coin.png"]]:
		var rect: Rect2 = _atlas.prop_frame(pair[0])[0]
		var shell := _outside(pair[1])
		shell.convert(Image.FORMAT_RGBA8)
		img.fill_rect(Rect2i(rect), Color(0, 0, 0, 0))
		img.blit_rect(shell, Rect2i(Vector2i.ZERO, shell.get_size()), Vector2i(rect.position))
	_atlas.texture = ImageTexture.create_from_image(img)


# The AAA short --------------------------------------------------------------

## The legion marches calmly through the forest until the narrator brings in the horde.
func _setup_aaa_horde() -> void:
	_screen = Vector2(180, 320)
	main.look_march = CALM_PACE


func _step_aaa_horde(t: float) -> void:
	_focus = sim.commander.pos
	if _since(t, "horde") >= 0.0 and _once("horde"):
		main.look_march = Vector2.ZERO
		_pour()
	if _since(t, "jupiter") >= 0.0 and _once("jupiter"):
		main._look_at_god("jupiter")


## Fills the field to the horde's cap at once, all just beyond the view's edges, so it pours in from every side.
func _pour() -> void:
	var half := _screen / _zoom
	var kinds: Array = sim.horde.ordinary
	for i in HORDE_CAP - sim.horde.e_pos.size():
		var at := Vector2.ZERO
		while absf(at.x) <= half.x and absf(at.y) <= half.y or at.length() > POUR_REACH:
			at = Vector2(_rng.randf_range(-1.0, 1.0) * (half.x + POUR_BEYOND), _rng.randf_range(-1.0, 1.0) * (half.y + POUR_BEYOND))
		sim.horde.spawn(kinds[i % kinds.size()], sim.commander.pos + at)


## Only the ground is drawn, round the camera rather than the commander, with one legionary of the dev log's own on it.
func _setup_aaa_grass() -> void:
	main.world.self_modulate.a = 0.0
	main.world.eye_sim = sim
	_zoom = 2.0
	_focus = _home
	_screen = Vector2(180, 330)
	_roman = _actor("unit", "legionary", _home, {"dir": "south-east", "shadow": 16})


func _step_aaa_grass(t: float) -> void:
	_drop(_roman, _since(t, "soldier"), "soldier")
	var march := _since(t, "march")
	var look := _since(t, "look")
	if march >= 0.0 and look < 0.0:
		var way := Vector2.from_angle(-0.35 - STROLL_TURN * march)
		_roman.pos += way * STROLL / FPS
		_roman.dir = Sim.dir_name(way)
		_roman.anim = "move"
		_roman.clock = march
	elif look >= 0.0:
		# He stops and looks round the empty field as the camera draws back to show how empty it is.
		_roman.anim = "idle"
		_roman.dir = LOOK_AROUND[int(look / 0.45) % LOOK_AROUND.size()]
		var back := clampf(look / 0.6, 0.0, 1.0)
		_zoom = lerpf(2.0, 1.0, back * back * (3.0 - 2.0 * back))
	_focus = _roman.pos
	main.world.eye_at = _focus


## The commander, drawn as a plain legionary with no men or health bar, marches alone through the forest's widest gap.
func _setup_aaa_ridge() -> void:
	sim.commander.type = "legionary"
	sim.soldiers.clear()
	main.world.eye_sim = sim
	var way := _open_way()
	main.look_march = way * RIDGE_PACE
	_screen = Vector2(180, 320) - way * 70.0


func _step_aaa_ridge(t: float) -> void:
	_zoom = 2.0 if _since(t, "close") >= 0.0 else 1.0
	_focus = sim.commander.pos
	main.world.eye_at = _focus


## The way from the commander with the fewest solid trees and rocks in a lane ahead, leaning north so he marches up the view.
func _open_way() -> Vector2:
	var c: Vector2 = sim.commander.pos
	var props: Array = sim.terrain.props_in(Rect2(c - Vector2(520, 520), Vector2(1040, 1040)))
	var best := Vector2.UP
	var fewest := INF
	for k in 16:
		var way := Vector2.from_angle(-PI / 2.0 + TAU * k / 16.0)
		var score := absf(angle_difference(-PI / 2.0, way.angle()))
		for p in props:
			var off: Vector2 = p[1] - c
			if p[2] > 0.0 and off.dot(way) > 0.0 and off.dot(way) < 500.0 and absf(off.dot(way.orthogonal())) < 24.0:
				score += 10.0
		if score < fewest:
			fewest = score
			best = way
	return best


## The full legion of a hundred holds against the horde, for a glimpse under the closing ideas.
func _setup_aaa_legion() -> void:
	_screen = Vector2(180, 320)


func _step_aaa_legion(_t: float) -> void:
	_focus = sim.commander.pos
