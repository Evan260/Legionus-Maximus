extends Node
## A narrated dev log short: one staged field shot under captions that light up word by word, pictures that pop up as
## the narrator names things, and the end card. The episodes and their timing are in devlog_plan.gd, the staging that
## acts on the words in devlog_acts.gd. tools/trailer/make_devlog.py renders it in movie mode, so this runs once a frame.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")

const FPS := 30.0
const SIZE := Vector2(1080, 1920)
## Screen pixels to each pixel of the shot, the captions, the pictures and the end card, as the game draws its view.
const PIXEL := 3
const INK := Color(0.16, 0.1, 0.08)
const CREAM := Color(0.99, 0.95, 0.86)
const GOLD := Color(1.0, 0.86, 0.5)
const STAMP_RED := Color(0.78, 0.16, 0.12)
const PARCHMENT := Color(0.96, 0.89, 0.72)
const WOOD := Color(0.72, 0.53, 0.33)
const MUSIC := "res://assets/audio/music/battle_laments_of_the_war.ogg"
const MUSIC_DB := -19.0
const VOICE_DB := 0.0
## The shot's own sounds: the field, and the staging's thuds and cheers.
const SOUND_DB := -3.0
const POP_DB := -9.0
## Where things sit, in the shot's pixels from the top: the day, the middle of the pictures, the top of the captions,
## and the end card's logo and scroll.
const TITLE_Y := 64.0
const POP_Y := 162.0
const CAPTION_Y := 226.0
const LOGO_Y := 100.0
const SCROLL_Y := 215.0
## Where the scroll's line of text sits, from the top of its picture, so it is centred on the sheet between the rolls.
const SCROLL_TEXT_TOP := 2
const SCROLL_TEXT_HEIGHT := 51
## Under the scroll, so viewers who never open the description still see where to get the game.
const WEB_INTRO := "Free to try at"
const WEB_ADDRESS := "slowsundaygames.com"
## The web plate's height, and its border and diamonds in the scroll's own faded ink and gold.
const PLATE_HEIGHT := 35.0
const PLATE_EDGE := Color(0.67, 0.47, 0.3)
const DIAMOND_LIGHT := Color(0.89, 0.63, 0.24)
const DIAMOND_DARK := Color(0.59, 0.36, 0.17)
## The field after dark, and how long it takes to get there.
const NIGHT := Color(0.5, 0.56, 0.86)
const DUSK := 0.6

var _plan: DevlogPlan
var _ep: Dictionary
var _shots_dir := ""
var _music_on := true
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _chunks: Array = []
var _pops: Array = []
var _from := DevlogPlan.FROM

var _picture: TextureRect
var _texture: ImageTexture
var _overlay: SubViewport
var _shade: ColorRect
var _title: Label
var _caption: RichTextLabel
var _logo: TextureRect
var _scroll: TextureRect
var _line: Label
var _web: Control
var _music: AudioStreamPlayer
var _sound: AudioStreamPlayer
## An episode cut from several shots: each scene's start in seconds, and each shot's own sound.
var _scenes: Array = []
var _scene_sounds := {}
var _scene_on := -1
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _atlas: Texture2D
var _units := {}


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	for bus in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) >= 0:
			AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var voice_dir := ""
	var episode := "day_1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--voice="):
			voice_dir = arg.trim_prefix("--voice=")
		elif arg.begins_with("--episode="):
			episode = arg.trim_prefix("--episode=")
		elif arg == "--no-music":
			_music_on = false
	_rng.seed = 3
	_plan = DevlogPlan.new(episode, voice_dir)
	_ep = _plan.ep
	if _ep.has("cuts"):
		add_child(load("res://tools/trailer/devlog_cuts.gd").new(_plan, _shots_dir, voice_dir, _music_on))
		set_process(false)
		return
	_atlas = load("res://assets/atlas.png")
	_units = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas.json")).units
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(voice_dir.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	_build()
	_lay_out()
	_music = AudioStreamPlayer.new()
	_music.stream = load(MUSIC)
	_music.volume_db = MUSIC_DB
	add_child(_music)
	if _music_on:
		_music.play()
	_sound = AudioStreamPlayer.new()
	var wav := _shots_dir.path_join(String(_ep.get("shot", ""))).path_join("f.wav")
	if _ep.has("shot") and FileAccess.file_exists(wav):
		_sound.stream = AudioStreamWAV.load_from_file(wav)
	add_child(_sound)
	for scene in _ep.get("scenes", []):
		var s: Dictionary = scene.duplicate()
		s["time"] = _plan.cue(String(scene["at"]))
		_scenes.append(s)
		var shot := String(scene["shot"])
		var own := _shots_dir.path_join(shot).path_join("f.wav")
		if not _scene_sounds.has(shot) and FileAccess.file_exists(own):
			var p := AudioStreamPlayer.new()
			p.stream = AudioStreamWAV.load_from_file(own)
			add_child(p)
			_scene_sounds[shot] = p


## A picture kept beside the scripts that make it, outside the game's own files.
static func _outside(name: String) -> Texture2D:
	var path := ProjectSettings.globalize_path("res://").path_join("../tools/trailer/" + name)
	return ImageTexture.create_from_image(Image.load_from_file(path))


## A game icon, or one drawn for the dev logs alone.
static func _icon(name: String) -> Texture2D:
	var own := "res://assets/icons/%s.png" % name
	return load(own) if ResourceLoader.exists(own) else _outside("devlog_icons/%s.png" % name)


## Turns the cues into times and the words into caption lines of a few words each.
func _lay_out() -> void:
	for pop in _ep["pops"]:
		var p: Dictionary = pop.duplicate()
		p["time"] = _plan.cue(String(pop["at"]))
		p["end"] = _plan.cue(String(pop["until"]))
		p["node"] = _pop_node(p)
		p["played"] = false
		if p.has("swap"):
			p["swap_time"] = _plan.cue(String(p["swap"]["at"]))
		_pops.append(p)
	for take in _plan.words.size():
		var chunk: Array = []
		for w in _plan.words[take]:
			chunk.append({"text": String(w["text"]), "start": _plan.take_start[take] + float(w["start"]),
				"end": _plan.take_start[take] + float(w["end"])})
			var text := String(w["text"])
			var length := 0
			for c in chunk:
				length += String(c["text"]).length() + 1
			if text.ends_with(".") or text.ends_with(",") or text.ends_with(":") or chunk.size() == 3 or length >= 14:
				_chunks.append(chunk)
				chunk = []
		if not chunk.is_empty():
			_chunks.append(chunk)
	# A line stays up until the next begins, through the narrator's pauses.
	for k in _chunks.size():
		var until := float(_chunks[k][-1]["end"]) + 0.5
		if k + 1 < _chunks.size():
			until = float(_chunks[k + 1][0]["start"])
		_chunks[k] = {"words": _chunks[k], "start": float(_chunks[k][0]["start"]), "end": until}


# Building --------------------------------------------------------------------

func _build() -> void:
	var area := SIZE / PIXEL
	_texture = ImageTexture.create_from_image(Image.create(int(area.x), int(area.y), false, Image.FORMAT_RGB8))
	_picture = TextureRect.new()
	_picture.texture = _texture
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.size = SIZE
	add_child(_picture)
	_overlay = SubViewport.new()
	_overlay.size = Vector2i(area)
	_overlay.transparent_bg = true
	_overlay.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_overlay.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_overlay)
	var shown := TextureRect.new()
	shown.texture = _overlay.get_texture()
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.size = SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shown)
	_shade = ColorRect.new()
	_shade.color = Color(0.05, 0.04, 0.03, 0.0)
	_shade.size = area
	_overlay.add_child(_shade)
	_title = _label("DAY %d" % int(_ep["day"]) if _ep.has("day") else "", 32, Vector2(0, TITLE_Y), area.x)
	_caption = RichTextLabel.new()
	_caption.bbcode_enabled = true
	_caption.fit_content = true
	_caption.scroll_active = false
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override("normal_font", Ui.font())
	_caption.add_theme_font_size_override("normal_font_size", int(_ep.get("caption_size", 24)))
	_caption.add_theme_color_override("default_color", CREAM)
	_caption.add_theme_color_override("font_outline_color", INK)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_color_override("font_shadow_color", Color(INK, 0.8))
	_caption.add_theme_constant_override("shadow_offset_x", 0)
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.add_theme_constant_override("line_separation", 4)
	_caption.position = Vector2(12, CAPTION_Y)
	_caption.size = Vector2(area.x - 24, 80)
	_overlay.add_child(_caption)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/logo.png")
	_logo.position = Vector2(roundf((area.x - _logo.texture.get_width()) / 2.0), LOGO_Y)
	_overlay.add_child(_logo)
	_scroll = TextureRect.new()
	_scroll.texture = _outside("scroll.png")
	_scroll.position = Vector2(roundf((area.x - _scroll.texture.get_width()) / 2.0), SCROLL_Y)
	_overlay.add_child(_scroll)
	_line = Label.new()
	_line.add_theme_font_override("font", Ui.font())
	_line.add_theme_font_size_override("font_size", 16)
	_line.add_theme_color_override("font_color", Color(0.29, 0.18, 0.14))
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.position = _scroll.position + Vector2(0, SCROLL_TEXT_TOP)
	_line.size = Vector2(_scroll.texture.get_width(), SCROLL_TEXT_HEIGHT)
	_line.text = String(_ep["follow"])
	_overlay.add_child(_line)
	_web = _web_plate(area)


## A dark plate keeps the address readable over any shot, and is edged like the scroll so it reads as part of the card.
func _web_plate(area: Vector2) -> Control:
	var plate := Control.new()
	var width := Ui.font().get_string_size(WEB_ADDRESS, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 32.0
	plate.size = Vector2(roundf(width / 2.0) * 2.0, PLATE_HEIGHT)
	plate.position = Vector2(roundf((area.x - plate.size.x) / 2.0), SCROLL_Y + _scroll.texture.get_height() + 4.0)
	_inked(_label(WEB_INTRO, 8, Vector2(0, -1), plate.size.x, plate), CREAM)
	var address := _inked(_label(WEB_ADDRESS, 16, Vector2(0, 9), plate.size.x, plate), CREAM)
	var mid := int(address.position.y + address.size.y / 2.0)
	plate.draw.connect(func() -> void:
		var w := plate.size.x
		var h := plate.size.y
		plate.draw_rect(Rect2(0, h, w, 1), Color(INK, 0.35))
		plate.draw_rect(Rect2(0, h + 1, w, 1), Color(INK, 0.16))
		plate.draw_rect(Rect2(0, 0, w, h), INK)
		plate.draw_rect(Rect2(2, 2, w - 4, h - 4), PLATE_EDGE)
		plate.draw_rect(Rect2(3, 3, w - 6, h - 6), INK)
		for cx in [9, int(w) - 10]:
			for dy in range(-2, 3):
				for dx in range(-2 + absi(dy), 3 - absi(dy)):
					var c := DIAMOND_LIGHT if absi(dx) + absi(dy) < 2 else DIAMOND_DARK
					plate.draw_rect(Rect2(cx + dx, mid + dy, 1, 1), c))
	_overlay.add_child(plate)
	return plate


func _label(text: String, size: int, at: Vector2, width: float, parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Ui.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6 if size >= 16 else 4)
	l.add_theme_color_override("font_shadow_color", Color(INK, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2 if size >= 16 else 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = at
	l.size = Vector2(width, size + 8)
	(parent if parent != null else _overlay).add_child(l)
	return l


## Dark letters straight on a card, with no outline.
func _inked(l: Label, colour := INK) -> Label:
	l.add_theme_color_override("font_color", colour)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	return l


## The picture each pop shows, built hidden in the middle of the field between the day and the captions.
func _pop_node(p: Dictionary) -> Control:
	var middle := Vector2(_overlay.size.x / 2.0 + float(p.get("x", 0.0)), POP_Y)
	var node := Control.new()
	match String(p["kind"]):
		"icon", "counter":
			var tex := TextureRect.new()
			tex.texture = _icon(String(p["icon"]))
			tex.scale = Vector2(2, 2)
			node.add_child(tex)
			if p["kind"] == "counter":
				node.size = Vector2(170, 64)
				_label("", 32, Vector2(72, 12), 98, node).name = "Value"
				node.get_node("Value").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			else:
				var width := 124.0 if p.get("small", false) else 240.0
				node.size = Vector2(width, 86)
				tex.position.x = (width - 64.0) / 2.0
				var l := _label(String(p.get("label", "")), 16, Vector2(0, 66), width, node)
				l.name = "Label"
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				if p.get("plate", false):
					# A thin picture such as a spear is lost against the field, so it sits on a square of parchment.
					node.draw.connect(func() -> void:
						var r := Rect2(tex.position - Vector2(4, 4), Vector2(72, 70))
						node.draw_rect(r.grow(1), INK)
						node.draw_rect(r, PARCHMENT)
						node.draw_rect(r.grow(-3), PARCHMENT.darkened(0.25), false, 1.0))
		"sprite":
			var unit: Dictionary = _units[String(p["unit"])]["idle"]["east"]
			var f: Array = unit.frames[0]
			var tex := TextureRect.new()
			var region := AtlasTexture.new()
			region.atlas = _atlas
			region.region = Rect2(f[0], f[1], f[2], f[3])
			tex.texture = region
			tex.scale = Vector2(2, 2)
			node.size = Vector2(200, f[3] * 2.0 + 20.0)
			tex.position.x = (200.0 - f[2] * 2.0) / 2.0
			node.add_child(tex)
			_label(String(p["label"]), 16, Vector2(0, f[3] * 2.0 - 2.0), 200, node)
		"card":
			var title := String(p["title"])
			var sub := String(p["sub"])
			var font := Ui.font()
			var width := maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x,
				font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 28.0
			node.size = Vector2(roundf(width / 2.0) * 2.0, 52)
			var wood: bool = p.get("wood", false)
			node.draw.connect(func() -> void:
				var r := Rect2(Vector2.ZERO, node.size)
				node.draw_rect(r.grow(1), INK)
				node.draw_rect(r, WOOD if wood else PARCHMENT)
				if wood:
					# The grain of a thin leaf of wood, like the tablets the letters were written on.
					for y in [8, 18, 35, 45]:
						node.draw_line(Vector2(3, y), Vector2(node.size.x - 3, y + 1), WOOD.darkened(0.18), 1.0)
				node.draw_rect(Rect2(Vector2(3, 3), node.size - Vector2(6, 6)), (WOOD if wood else PARCHMENT).darkened(0.25), false, 1.0))
			_inked(_label(title, 16, Vector2(0, 3), node.size.x, node))
			_inked(_label(sub, 16, Vector2(0, 25), node.size.x, node), INK if wood else INK.lightened(0.4))
		"stamp":
			var text := String(p["text"])
			var w := Ui.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 24.0
			node.size = Vector2(roundf(w), 38)
			node.draw.connect(func() -> void:
				node.draw_rect(Rect2(Vector2(1, 1), node.size - Vector2(2, 2)), STAMP_RED, false, 3.0))
			var l := _label(text, 24, Vector2(0, 3), node.size.x, node)
			l.add_theme_color_override("font_color", STAMP_RED)
			l.add_theme_color_override("font_outline_color", CREAM)
			l.add_theme_constant_override("outline_size", 4)
			l.add_theme_constant_override("shadow_offset_y", 0)
			node.rotation = -0.18
		"word":
			node.size = Vector2(_overlay.size.x, 40)
			_label(String(p["text"]), 24, Vector2(0, 4), node.size.x, node).add_theme_color_override("font_color", GOLD)
	node.pivot_offset = node.size / 2.0
	node.position = (middle - node.size / 2.0).round()
	node.visible = false
	_overlay.add_child(node)
	return node


# Each frame ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var t := float(_frame) / FPS
	if t >= _plan.total:
		get_tree().quit()
		return
	if _frame == 0 and _sound.stream:
		_sound.play(_from)
	for i in _takes.size():
		var at := _plan.take_start[i]
		if t >= at and t - 1.0 / FPS < at:
			_takes[i].play()
	_draw_shot(t)
	_draw_overlay(t)
	_mix(t)
	_frame += 1


func _draw_shot(t: float) -> void:
	var shot := String(_ep.get("shot", ""))
	var since := _from + t
	if not _scenes.is_empty():
		var k := 0
		while k + 1 < _scenes.size() and t >= float(_scenes[k + 1]["time"]):
			k += 1
		shot = String(_scenes[k]["shot"])
		since = float(_scenes[k]["from"]) + t - float(_scenes[k]["time"])
		if k != _scene_on:
			_scene_on = k
			for s in _scene_sounds:
				_scene_sounds[s].stop()
			if _scene_sounds.has(shot):
				_scene_sounds[shot].play(since)
	var dir := _shots_dir.path_join(shot)
	var index := int(round(since * FPS))
	# A shot shorter than the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(dir.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(dir.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_texture.update(img)
	var at := Vector2.ZERO
	if _shake > 0.0:
		at += Vector2(_rng.randi_range(-2, 2), _rng.randi_range(-2, 2)) * PIXEL
		_shake -= 1.0 / FPS
	_picture.position = at
	var dark := 0.0
	if _ep.has("night"):
		dark = clampf((t - _plan.cue(String(_ep["night"][0]))) / DUSK, 0.0, 1.0)
	_picture.modulate = Color.WHITE.lerp(NIGHT, dark)


func _draw_overlay(t: float) -> void:
	var end_at := _plan.cue(String(_ep["end"]))
	var ending := t >= end_at
	_title.visible = not ending and _title.text != ""
	var chunk := {}
	for c in _chunks:
		if t >= float(c["start"]) and t < float(c["end"]):
			chunk = c
	_caption.visible = not ending and not chunk.is_empty()
	if _caption.visible:
		var parts: Array[String] = []
		var lit := -1
		for i in chunk["words"].size():
			if t >= float(chunk["words"][i]["start"]):
				lit = i
		for i in chunk["words"].size():
			var text := String(chunk["words"][i]["text"]).to_upper()
			if not text.ends_with("..."):
				text = text.rstrip(".,:")
			parts.append("[color=#%s]%s[/color]" % [(GOLD if i == lit else CREAM).to_html(false), text])
		_caption.text = "[center]%s[/center]" % " ".join(parts)
		var since := t - float(chunk["start"])
		_caption.pivot_offset = _caption.size / 2.0
		_caption.scale = Vector2.ONE * (1.0 + 0.12 * clampf(1.0 - since / 0.1, 0.0, 1.0))
		var moved: Dictionary = _ep.get("caption_y", {})
		_caption.position.y = float(moved["y"]) if not moved.is_empty() and t >= _plan.cue(String(moved["at"])) else CAPTION_Y
	for p in _pops:
		_draw_pop(p, t, ending)
	_logo.visible = ending
	_scroll.visible = ending
	_line.visible = ending
	_web.visible = ending and _ep.get("plate", true)
	_shade.color.a = 0.0
	if ending:
		var local := t - end_at
		_shade.color.a = 0.35 * clampf(local / 0.3, 0.0, 1.0)
		_logo.modulate.a = clampf(local / 0.6, 0.0, 1.0)
		_logo.position.y = LOGO_Y + roundf(4.0 * (1.0 - _logo.modulate.a))
		var s := clampf((local - 0.5) / 0.5, 0.0, 1.0)
		_scroll.modulate.a = s
		_line.modulate.a = s
		_web.modulate.a = s


func _draw_pop(p: Dictionary, t: float, ending: bool) -> void:
	var node: Control = p["node"]
	var start := float(p["time"])
	var stop := float(p["end"])
	node.visible = not ending and t >= start and t < stop
	if not node.visible:
		return
	var local := t - start
	var kind := String(p["kind"])
	if not p["played"]:
		p["played"] = true
		match kind:
			"stamp":
				_play_effect("slam_1", POP_DB + 1.0, 1.0)
				_shake = 0.2
			"counter":
				_play_effect("coin_1", POP_DB, 1.0)
			"word":
				_play_effect("level_1", POP_DB, 1.0)
			_:
				_play_effect("click_%d" % (1 + p["node"].get_index() % 3), POP_DB, 1.0)
	if kind == "stamp":
		# The stamp slams down from over twice its size.
		var land := clampf(local / 0.1, 0.0, 1.0)
		node.scale = Vector2.ONE * lerpf(2.4, 1.0, land)
		node.modulate.a = land
	else:
		# Everything else pops up past its size and settles.
		var grow := clampf(local / 0.16, 0.0, 1.0)
		var settle := clampf((local - 0.16) / 0.1, 0.0, 1.0)
		node.scale = Vector2.ONE * (lerpf(0.0, 1.15, grow) if grow < 1.0 else lerpf(1.15, 1.0, settle))
		node.modulate.a = 1.0
	node.modulate.a *= clampf((stop - t) / 0.15, 0.0, 1.0)
	if p.has("swap") and t >= float(p["swap_time"]):
		var l: Label = node.get_node("Label")
		if l.text != String(p["swap"]["label"]):
			l.text = String(p["swap"]["label"])
			_play_effect("click_3", POP_DB, 1.1)
		# The new words land a little larger and settle.
		var k := clampf((t - float(p["swap_time"])) / 0.12, 0.0, 1.0)
		l.pivot_offset = l.size / 2.0
		l.scale = Vector2.ONE * lerpf(1.3, 1.0, k)
	if kind == "counter":
		var value: Label = node.get_node("Value")
		var count := clampf((local - 0.2) / 1.2, 0.0, 1.0)
		value.text = "+%d" % int(lerpf(0.0, float(p["to_value"]), count))
		if count >= 1.0 and not p.get("rang", false):
			p["rang"] = true
			_play_effect("coin_2", POP_DB, 1.0)


func _play_effect(name: String, db: float, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/sfx/%s.ogg" % name)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


## The music and the field's sounds fade out together over the end card.
func _mix(t: float) -> void:
	var fade_out := clampf((_plan.total - t) / 2.5, 0.0001, 1.0)
	_music.volume_db = MUSIC_DB + linear_to_db(fade_out)
	var fade_in := clampf(t / 0.08, 0.0001, 1.0)
	_sound.volume_db = SOUND_DB + linear_to_db(fade_in * fade_out)
	for s in _scene_sounds:
		_scene_sounds[s].volume_db = float(_ep.get("sound_db", SOUND_DB)) + linear_to_db(fade_out)
