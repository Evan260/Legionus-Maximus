class_name MoreGamesScreen
extends RefCounted
## The other Slow Sunday games, opened from the title: a card for each with its icon, name and pitch, which opens the game's page
## on the store this copy came from.

## This game's id in data/more_games.json, which the list leaves out.
const SELF := "legionus"
## The icon's sides, whole fractions of its 256 px picture so its pixels stay even: the biggest the card has the height for.
const ICON_SIDES := [128.0, 64.0]
## The widest a card grows when there are few of them, the gap between cards and the room inside a card's edge.
const MOST_WIDE := 200.0
const GAP := 12.0
const PAD := 8.0
## The studio's news signup, tagged with where the player came from.
const NEWS := "https://slowsundaygames.com/news/?from=legionus-game"
## The news button's height, as the title's buttons are, and its gap under the cards, both kept small as a phone's large text has little height to spare.
const NEWS_HIGH := 24.0
const NEWS_GAP := 6.0

var main: Node
# Each icon's picture by its path, loaded the first time the panel draws it.
var _icons := {}
# The other games on this copy's store, read once, since the store a copy came from never changes while it runs.
static var _listed: Variant = null


func _init(owner_node: Node) -> void:
	main = owner_node


## The other Slow Sunday games on this copy's store, each with its page as "url".
static func listed() -> Array:
	if _listed == null:
		_listed = MoreGames.others(SELF)
	return _listed


func activate(id: String) -> void:
	if id == "news":
		OS.shell_open(NEWS)
		return
	for game: Dictionary in listed():
		if id == card_id(game):
			OS.shell_open(page_of(game, MoreGames.store(), Steamworks.running()))


static func card_id(game: Dictionary) -> String:
	return "game:" + str(game.get("id", ""))


## The page a card opens: on Steam, inside the Steam client while it is running; otherwise the store's page, which a phone hands to its
## store app.
static func page_of(game: Dictionary, on: String, steam_running: bool) -> String:
	if on == "steam" and steam_running:
		return MoreGames.steam_client_url(game)
	return str(game.get("url", ""))


## The words of the news signup's button under the cards.
static func news_label() -> String:
	return TranslationServer.translate("Get an email when a new game comes out").to_upper()


## Where the cards go in the frame `r`, side by side in its middle with the news signup's button under them: each card's rect, the
## icon's side, the size the pitches are drawn at, each game's name and pitch as their lines, and the button's rect.
static func layout(r: Rect2, games: Array) -> Dictionary:
	var n := maxi(1, games.size())
	var w := floorf(minf(MOST_WIDE, (r.size.x - 24.0 - (n - 1) * GAP) / n))
	var text_w := w - PAD * 2.0
	var top := r.position.y + Ui.below_title()
	var room := r.end.y - PAD - top - NEWS_GAP - NEWS_HIGH
	var names: Array = games.map(func(g: Dictionary) -> Array: return Ui.lines_of(str(g.get("name", "")).to_upper(), text_w))
	var name_rows: int = names.reduce(func(most: int, lines: Array) -> int: return maxi(most, lines.size()), 1)
	var size := Ui.px
	var icon: float = ICON_SIDES[-1]
	var pitches: Array = []
	# The pitches step down to the smaller size only when the cards cannot hold them at the text size even with the smaller icon.
	for s in [Ui.px, Ui.small_px()]:
		size = s
		pitches = games.map(func(g: Dictionary) -> Array: return Ui.lines_of(TranslationServer.translate(str(g.get("pitch", ""))), text_w, size))
		var fitting := ICON_SIDES.filter(func(side: float) -> bool: return _height(side, name_rows, pitches, size) <= room)
		if not fitting.is_empty():
			icon = fitting[0]
			break
	var h := _height(icon, name_rows, pitches, size)
	var x := roundf(r.get_center().x - (n * w + (n - 1) * GAP) / 2.0)
	var y := top + floorf(maxf(0.0, room - h) / 2.0)
	var cards: Array = []
	for i in games.size():
		cards.append(Rect2(x + i * (w + GAP), y, w, h))
	var news_w := minf(r.size.x - 24.0, maxf(n * w + (n - 1) * GAP, Ui.width_at(news_label(), Ui.px) + 24.0))
	var news := Rect2(roundf(r.get_center().x - news_w / 2.0), y + h + NEWS_GAP, news_w, NEWS_HIGH)
	return {"cards": cards, "icon": icon, "size": size, "names": names, "pitches": pitches, "name_rows": name_rows, "news": news}


## A card's height for an icon of `icon` px, the name's rows and the longest pitch at `size`.
static func _height(icon: float, name_rows: int, pitches: Array, size: int) -> float:
	var rows: int = pitches.reduce(func(most: int, lines: Array) -> int: return maxi(most, lines.size()), 0)
	return PAD + icon + 6.0 + name_rows * Ui.leading() + 3.0 + rows * Ui.lead_for(size) + PAD


func draw(c: CanvasItem, ui: Ui) -> void:
	var r := ui.frame(c, tr("More from Slow Sunday Games").to_upper(), Controls.hint("pick"))
	var games := listed()
	var l := layout(r, games)
	var icon: float = l.icon
	for i in games.size():
		var game: Dictionary = games[i]
		var card: Rect2 = l.cards[i]
		ui.button(c, card, card_id(game), "")
		var at := Vector2(roundf(card.get_center().x - icon / 2.0), card.position.y + PAD)
		var picture := _icon(str(game.get("icon", "")))
		if picture != null:
			c.draw_texture_rect(picture, Rect2(at, Vector2(icon, icon)), false)
		# A name on fewer lines than the longest sits in the middle of their room, so every pitch starts on one line across the cards.
		var spare: float = (int(l.name_rows) - l.names[i].size()) * Ui.leading()
		var y := at.y + icon + 6.0 + Ui.px + roundf(spare / 2.0)
		for line: String in l.names[i]:
			ui.text(c, line, Vector2(card.position.x, y), Ui.BROWN, HORIZONTAL_ALIGNMENT_CENTER, card.size.x)
			y += Ui.leading()
		y += spare - roundf(spare / 2.0) + 3.0
		var size: int = l.size
		for line: String in l.pitches[i]:
			ui.text(c, line, Vector2(card.position.x, y - Ui.px + size), Ui.INK, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, false, size)
			y += Ui.lead_for(size)
	ui.button(c, l.news, "news", news_label(), "", true, null, true)


func _icon(path: String) -> Texture2D:
	if not _icons.has(path):
		_icons[path] = load(path) if ResourceLoader.exists(path) else null
	return _icons[path]
