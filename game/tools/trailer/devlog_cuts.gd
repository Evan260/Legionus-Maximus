extends Node
## The edit of a dev log cut from many shots and graphics, which devlog.gd hands an episode with `cuts` over to.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
const FPS := 30.0
const SIZE := Vector2(1080, 1920)
const PIXEL := 3
const MUSIC := "res://assets/audio/music/battle_laments_of_the_war.ogg"
## The short opens on the music already under way, as it is when the short loops back to its start.
const MUSIC_FROM := 24.0
const MUSIC_DB := -20.0
const VOICE_DB := 0.0
const SHOT_DB := -20.0
const POP_DB := -16.0
const TICK_DB := -18.0
## How much further a cut zooms in as it lands, and how fast.
const PUNCH := 0.05
const PUNCH_TIME := 0.15
## A card pops in from this size over this long.
const POP_FROM := 1.35
const POP_TIME := 0.12
## The editor still starts whole across the frame and is pushed in until its scene dock and menus can be read.
const EDITOR_FROM := 0.45
const EDITOR_TO := 0.9
const EDITOR_FOCUS := Vector2(620, 700)
## Where pictures shown on the grain are centred, above the bottom of the frame that YouTube covers.
const MIDDLE := Vector2(540, 900)
## The code frame's top left, its height, and how fast it scrolls once it has been held still for a moment.
const CODE_AT := Vector2(40, 300)
const CODE_HEIGHT := 1180.0
const CODE_SCROLL := 300.0
const CODE_HOLD := 0.35
## The eight directions' grid: a cell's size and how many screen pixels each of the sprite's pixels takes.
const CELL := 300.0
const SPRITE_SCALE := 6
const GRID := {"north": Vector2(0, -1), "north-east": Vector2(1, -1), "east": Vector2(1, 0), "south-east": Vector2(1, 1),
	"south": Vector2(0, 1), "south-west": Vector2(-1, 1), "west": Vector2(-1, 0), "north-west": Vector2(-1, -1)}
const POP_ORDER := ["south", "south-west", "west", "north-west", "north", "north-east", "east", "south-east"]
## How near the map zooms to Germania, in screen pixels to the map's.
const MAP_NEAR := 6.0
const COUNTER_TO := 1100
const COUNTER_RED := Color(1.0, 0.16, 0.14)
const TICK_EVERY := 0.09
const FLASH_TIME := 0.35
const SHAKE_TIME := 0.4
const SHAKE_PIXELS := 14.0

const GRAIN_SHADER := """
shader_type canvas_item;
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * vec2(1.0, 1.78);
	float d = distance(p, vec2(0.5, 0.83));
	vec3 c = vec3(0.075, 0.052, 0.04) + vec3(0.055, 0.032, 0.018) * (1.0 - smoothstep(0.0, 0.85, d));
	c *= mix(0.45, 1.0, smoothstep(1.15, 0.4, d));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 2.0) + vec2(seed * 17.13, seed * 91.7), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c + (n - 0.5) * 0.07, 1.0);
}
"""
const VIEW_SHADER := """
shader_type canvas_item;
uniform float blur = 0.0;
void fragment() {
	if (blur <= 0.0) {
		COLOR = texture(TEXTURE, UV);
	} else {
		vec2 step = TEXTURE_PIXEL_SIZE * 4.0 * blur;
		vec4 sum = vec4(0.0);
		float weight = 0.0;
		for (int x = -5; x <= 5; x++) {
			for (int y = -5; y <= 5; y++) {
				float k = exp(-float(x * x + y * y) / 14.0);
				sum += texture(TEXTURE, UV + vec2(float(x), float(y)) * step) * k;
				weight += k;
			}
		}
		COLOR = vec4((sum / weight).rgb * mix(1.0, 0.7, blur), 1.0);
	}
}
"""

var _plan: DevlogPlan
var _ep: Dictionary
var _shots_dir := ""
var _work := ""
var _music_on := true
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _shot_sound := {}
var _sound_shot := ""
var _cuts: Array = []
var _cards: Array = []
var _layers := {}
var _counts: Array = []
var _rng := RandomNumberGenerator.new()

var _stage: SubViewport
var _grain: ColorRect
var _shot: TextureRect
var _shot_texture: ImageTexture
var _editor: TextureRect
var _code: Control
var _code_bar: TextureRect
var _code_body: TextureRect
var _grid: Control
var _cells: Dictionary = {}
var _centre: TextureRect
var _sketch: Image
var _sketch_order: Array[Vector2i] = []
var _sketch_texture: ImageTexture
var _walk: Array = []
var _map: TextureRect
var _germania := Vector2.ZERO
var _view: TextureRect
var _overlay: Control
var _counter_label: TextureRect
var _counter: TextureRect
var _count_textures := {}
var _flash: ColorRect
var _played := {}


func _init(plan: DevlogPlan, shots_dir: String, work: String, music_on: bool) -> void:
	_plan = plan
	_ep = plan.ep
	_shots_dir = shots_dir
	_work = work
	_music_on = music_on


func _ready() -> void:
	_rng.seed = 11
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_work.path_join("cards/cards.json")))
	_layers = manifest.layers
	_counts = manifest.counts
	_build_stage()
	_build_overlay()
	for c in _ep["cuts"]:
		_cuts.append({"cut": c, "at": _plan.cue(String(c["at"]))})
	for i in _cuts.size():
		_cuts[i]["end"] = _cuts[i + 1]["at"] if i + 1 < _cuts.size() else _plan.total + 1.0
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(_work.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	for shot in _ep["shots"]:
		var wav := _shots_dir.path_join(shot).path_join("f.wav")
		if FileAccess.file_exists(wav):
			var p := AudioStreamPlayer.new()
			p.stream = AudioStreamWAV.load_from_file(wav)
			p.volume_db = SHOT_DB
			add_child(p)
			_shot_sound[shot] = p
	if _music_on:
		var music := AudioStreamPlayer.new()
		music.stream = load(MUSIC)
		music.volume_db = MUSIC_DB
		add_child(music)
		music.play(MUSIC_FROM)


static func _picture(path: String, mipmaps := false) -> ImageTexture:
	var img := Image.load_from_file(path)
	if mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _rect(parent: Node, texture: Texture2D, smooth := true) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


# Building --------------------------------------------------------------------

## The picture is drawn into its own view, so each cut's punch-in zooms the whole of it, smoothly, under the cards.
func _build_stage() -> void:
	_stage = SubViewport.new()
	_stage.size = Vector2i(SIZE)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_stage)
	_grain = ColorRect.new()
	_grain.size = SIZE
	var grain := ShaderMaterial.new()
	grain.shader = Shader.new()
	grain.shader.code = GRAIN_SHADER
	_grain.material = grain
	_stage.add_child(_grain)
	_shot_texture = ImageTexture.create_from_image(Image.create(int(SIZE.x) / PIXEL, int(SIZE.y) / PIXEL, false, Image.FORMAT_RGB8))
	_shot = _rect(_stage, _shot_texture, false)
	_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shot.stretch_mode = TextureRect.STRETCH_SCALE
	_shot.size = SIZE
	_editor = _rect(_stage, _picture(_work.path_join("editor.png"), true))
	_code = Control.new()
	_code.position = CODE_AT
	_stage.add_child(_code)
	_code_bar = _rect(_code, null)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(0, 64)
	clip.size = Vector2(1000, CODE_HEIGHT - 64)
	_code.add_child(clip)
	_code_body = _rect(clip, null)
	_build_grid()
	_map = _rect(_stage, load("res://assets/map.png"), false)
	var place: Vector2 = MapScreen.PLACES["germania"]
	_germania = Vector2((place.x - MapScreen.WEST) * MapScreen.LON_SCALE, MapScreen.NORTH - place.y) * MapScreen.PX_PER_DEG + MapScreen.MARGIN
	_view = _rect(self, _stage.get_texture())
	_view.size = SIZE
	_view.pivot_offset = SIZE / 2.0
	var view := ShaderMaterial.new()
	view.shader = Shader.new()
	view.shader.code = VIEW_SHADER
	_view.material = view


## The legionary's eight directions popping in round a grid, with one drawn pixel by pixel walking in the middle.
func _build_grid() -> void:
	_grid = Control.new()
	_stage.add_child(_grid)
	var atlas: Texture2D = load("res://assets/atlas.png")
	var units: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas.json")).units
	var legionary: Dictionary = units["legionary"]
	_grid.draw.connect(func() -> void:
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				var r := Rect2(MIDDLE + Vector2(x, y) * CELL - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL)).grow(-8)
				_grid.draw_rect(r, Color(1.0, 0.93, 0.85, 0.06))
				_grid.draw_rect(r, Color(1.0, 0.93, 0.85, 0.22), false, 3.0))
	for dir in GRID:
		var f: Array = legionary.idle[dir].frames[0]
		var region := AtlasTexture.new()
		region.atlas = atlas
		region.region = Rect2(f[0], f[1], f[2], f[3])
		var r := _rect(_grid, region, false)
		r.scale = Vector2.ONE * SPRITE_SCALE
		r.pivot_offset = Vector2(f[2], f[3]) / 2.0
		r.position = MIDDLE + GRID[dir] * CELL - Vector2(f[2], f[3]) / 2.0
		_cells[dir] = r
	var south: Array = legionary.idle["south"].frames[0]
	var sheet := atlas.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	_sketch = sheet.get_region(Rect2i(south[0], south[1], south[2], south[3]))
	_sketch.convert(Image.FORMAT_RGBA8)
	for y in _sketch.get_height():
		for x in _sketch.get_width():
			if _sketch.get_pixel(x, y).a > 0.0:
				_sketch_order.append(Vector2i(x, y))
	_sketch_texture = ImageTexture.create_from_image(Image.create(south[2], south[3], false, Image.FORMAT_RGBA8))
	_centre = _rect(_grid, _sketch_texture, false)
	_centre.scale = Vector2.ONE * SPRITE_SCALE
	_centre.position = MIDDLE - Vector2(south[2], south[3]) / 2.0
	_centre.pivot_offset = Vector2(south[2], south[3]) / 2.0
	for f in legionary.move["south"].frames:
		var region := AtlasTexture.new()
		region.atlas = atlas
		region.region = Rect2(f[0], f[1], f[2], f[3])
		_walk.append(region)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.size = SIZE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	for c in _ep["cards"]:
		var r := _layer(String(c["layer"]))
		var until := String(c["until"])
		_cards.append({"node": r, "at": _plan.cue(String(c["at"])) + float(c.get("after", 0.0)),
			"until": _plan.total + 1.0 if until == "end" else _plan.cue(until), "popped": false})
	_counter_label = _layer("counter_label")
	_counter = _rect(_overlay, null)
	for value in _counts:
		_count_textures[int(value)] = _picture(_work.path_join("cards/count_%d.png" % int(value)))
	_flash = ColorRect.new()
	_flash.size = SIZE
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func _layer(name: String) -> TextureRect:
	var r := _rect(_overlay, _picture(_work.path_join("cards/%s.png" % name)))
	var at: Array = _layers[name]
	r.position = Vector2(at[0], at[1])
	r.pivot_offset = r.texture.get_size() / 2.0
	r.visible = false
	return r


# Each frame ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var t := float(_frame) / FPS
	if t >= _plan.total:
		get_tree().quit()
		return
	for i in _takes.size():
		var at := _plan.take_start[i]
		if t >= at and t - 1.0 / FPS < at:
			_takes[i].play()
	var i := 0
	while i + 1 < _cuts.size() and t >= float(_cuts[i + 1]["at"]):
		i += 1
	_draw_cut(_cuts[i], t)
	_draw_cards(t)
	_draw_counter(t)
	_draw_sting(t)
	for s in _ep.get("sounds", []):
		if t >= _plan.cue(String(s["at"])) and _once("sound:%s:%s" % [s["at"], s["name"]]):
			_effect(String(s["name"]), float(s["db"]))
	(_grain.material as ShaderMaterial).set_shader_parameter("seed", float(_frame % 97))
	_frame += 1


func _once(key: String) -> bool:
	if _played.has(key):
		return false
	_played[key] = true
	return true


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


func _draw_cut(entry: Dictionary, t: float) -> void:
	var cut: Dictionary = entry["cut"]
	var start := float(entry["at"])
	var end := float(entry["end"])
	var kind := String(cut["kind"])
	_shot.visible = kind == "shot"
	_editor.visible = kind == "editor"
	_code.visible = kind == "code"
	_grid.visible = kind == "sprites"
	_map.visible = kind == "map"
	var zoom := 1.0 + PUNCH * _ease((t - start) / PUNCH_TIME)
	for p in cut.get("punches", []):
		zoom += PUNCH * _ease((t - _plan.cue(String(p))) / PUNCH_TIME)
	_view.scale = Vector2.ONE * zoom
	(_view.material as ShaderMaterial).set_shader_parameter("blur", float(cut.get("blur", 0.0)))
	var shot := String(cut.get("shot", ""))
	if shot != _sound_shot:
		for s in _shot_sound:
			_shot_sound[s].stop()
		if _shot_sound.has(shot):
			_shot_sound[shot].play(DevlogPlan.FROM + t - _plan.shot_start(shot))
		_sound_shot = shot
	match kind:
		"shot":
			_draw_shot(shot, t)
		"editor":
			var u := _ease((t - start) / (end - start))
			var scale := lerpf(EDITOR_FROM, EDITOR_TO, u)
			var focus := (_editor.texture.get_size() / 2.0).lerp(EDITOR_FOCUS, u)
			_editor.scale = Vector2.ONE * scale
			_editor.position = (MIDDLE - focus * scale).round()
		"code":
			var name := String(cut["code"])
			if _code_bar.texture == null or _code_bar.texture.resource_name != name:
				_code_bar.texture = _picture(_work.path_join("cards/%s_bar.png" % name))
				_code_bar.texture.resource_name = name
				_code_body.texture = _picture(_work.path_join("cards/%s.png" % name))
			var room := _code_body.texture.get_height() - (CODE_HEIGHT - 64.0)
			_code_body.position.y = -roundf(clampf((t - start - CODE_HOLD) * CODE_SCROLL, 0.0, maxf(room, 0.0)))
		"sprites":
			_draw_sprites(cut, t)
		"map":
			var zoom_at: Array = cut["zoom"]
			var u := clampf((t - _plan.cue(String(zoom_at[0]))) / (_plan.cue(String(zoom_at[1])) - _plan.cue(String(zoom_at[0]))), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			var size := _map.texture.get_size()
			var far := SIZE.x / size.x
			# An even zoom: each frame moves the same share closer, rather than the same number of pixels.
			var scale := far * pow(MAP_NEAR / far, u)
			var focus := (size / 2.0).lerp(_germania, u)
			_map.scale = Vector2.ONE * scale
			_map.position = (MIDDLE - focus * scale).round()


func _draw_shot(shot: String, t: float) -> void:
	var dir := _shots_dir.path_join(shot)
	var index := int(round((DevlogPlan.FROM + t - _plan.shot_start(shot)) * FPS))
	# A shot shorter than the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(dir.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(dir.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_shot_texture.update(img)


func _draw_sprites(cut: Dictionary, t: float) -> void:
	var draw: Array = cut["draw"]
	var pops: Array = cut["pops"]
	var from := _plan.cue(String(draw[0]))
	var drawn := clampf((t - from) / (_plan.cue(String(draw[1])) - from), 0.0, 1.0)
	var first := _plan.cue(String(pops[0]))
	var last := _plan.cue(String(pops[1]))
	if drawn < 1.0:
		var img := Image.create(_sketch.get_width(), _sketch.get_height(), false, Image.FORMAT_RGBA8)
		for k in int(_sketch_order.size() * drawn):
			img.set_pixelv(_sketch_order[k], _sketch.get_pixelv(_sketch_order[k]))
		_sketch_texture.update(img)
		_centre.texture = _sketch_texture
	elif t >= last:
		_centre.texture = _walk[int((t - last) * 10.0) % _walk.size()]
	else:
		_sketch_texture.update(_sketch)
		_centre.texture = _sketch_texture
	for k in POP_ORDER.size():
		var r: TextureRect = _cells[POP_ORDER[k]]
		var at := lerpf(first, last, float(k) / (POP_ORDER.size() - 1))
		r.visible = t >= at
		if r.visible:
			r.scale = Vector2.ONE * SPRITE_SCALE * lerpf(1.4, 1.0, _ease((t - at) / POP_TIME))
			if _once("cell:%d" % k):
				_effect("click_%d" % (1 + k % 3), POP_DB)


func _draw_cards(t: float) -> void:
	for k in _cards.size():
		var c: Dictionary = _cards[k]
		var r: TextureRect = c["node"]
		r.visible = t >= float(c["at"]) and t < float(c["until"])
		if not r.visible:
			continue
		var local := t - float(c["at"])
		r.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, _ease(local / POP_TIME))
		r.modulate.a = clampf(local / 0.05, 0.0, 1.0)
		if not c["popped"]:
			c["popped"] = true
			_effect("click_%d" % (1 + k % 3), POP_DB)


## The barbarians counted up as the narrator brings them in, ticking like the time bomb, red from the moment he names them.
func _draw_counter(t: float) -> void:
	var c: Dictionary = _ep.get("counter", {})
	if c.is_empty():
		return
	var at := _plan.cue(String(c["at"]))
	var shown := t >= at and t < _plan.cue(String(c["until"]))
	_counter_label.visible = shown
	_counter.visible = shown
	if not shown:
		return
	var from := _plan.cue(String(c["from"]))
	var u := clampf((t - from) / (_plan.cue(String(c["to"])) - from), 0.0, 1.0)
	var value := int(COUNTER_TO * u * u * (3.0 - 2.0 * u))
	var pick := 0
	for v in _counts:
		if int(v) <= value:
			pick = int(v)
	_counter.texture = _count_textures[pick]
	var spot: Array = _layers["count_%d" % pick]
	var red := clampf((t - _plan.cue(String(c["red"]))) / 0.3, 0.0, 1.0)
	_counter.modulate = Color.WHITE.lerp(COUNTER_RED, red)
	var jitter := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 4.0 * red
	_counter.position = Vector2(spot[0], spot[1]) + jitter.round()
	var pop := _ease((t - at) / POP_TIME)
	_counter_label.pivot_offset = _counter_label.texture.get_size() / 2.0
	_counter_label.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, pop)
	_counter.pivot_offset = _counter.texture.get_size() / 2.0
	_counter.scale = Vector2.ONE * lerpf(POP_FROM, 1.0, pop)
	if u > 0.0 and u < 1.0 and _once("tick:%d" % int((t - from) / TICK_EVERY)):
		_effect("click_2", TICK_DB, 1.0 + 0.6 * u)


## The white flash and shake of the sting.
func _draw_sting(t: float) -> void:
	if not _ep.has("flash"):
		return
	var since := t - _plan.cue(String(_ep["flash"]))
	_flash.color.a = 0.55 * (1.0 - clampf(since / FLASH_TIME, 0.0, 1.0)) if since >= 0.0 else 0.0
	var shake := 1.0 - clampf(since / SHAKE_TIME, 0.0, 1.0) if since >= 0.0 else 0.0
	_view.position = (Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * SHAKE_PIXELS * shake).round()


func _effect(name: String, db: float, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/sfx/%s.ogg" % name)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
