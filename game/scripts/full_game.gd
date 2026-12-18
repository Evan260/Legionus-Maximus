extends Node
## The one purchase that opens the whole game on a phone or in the website's build, where the game is free and plays
## like the Steam demo until it is bought. The store is the phone's native plugin (SlowSundayPhone's Google Play Billing
## on Android; an Apple one later, with the same methods and signals), or WebStore in a build with the "web_store"
## feature, so a Steam build has none and nothing there is for sale or locked. Owning the full game is written to
## user://store.cfg, so a copy without a connection keeps it. --store tries a pretend store on a computer, and
## --store=owned one where the full game is already bought; --web-store tries the website's store (with --store-url=
## for a local server, and --no-browser to open no checkout page). Google Play's reviewers, who cannot buy, open the
## full game with a code typed on the title (redeem()), which no answer from the store takes back.

## Whether the full game is owned or opened by a reviewer's code, or its price, changed.
signal changed
## How a purchase or restore ended: purchased, pending, cancelled, error, unavailable, busy, restored or not_found, and
## on the website code_sent, wrong_code, not_bought, redeemed or refused.
signal finished(result: String)

## The product's id on Google Play, where each game creates it in the Play Console.
const PRODUCT := "full_game"
const PLUGINS := ["SlowSundayPhone", "SlowSundayStore"]
## The key in the cache that says a reviewer's code opened the full game on this phone.
const REVIEW := "review_code"
## How many taps on the title's hidden spot, all within REVIEW_SECONDS, open the box for a reviewer's code.
const REVIEW_TAPS := 5
const REVIEW_SECONDS := 3.0

var store: Object = null
## The product's id in the store this build talks to: PRODUCT on Google Play, apple_product() on the App Store.
var product := PRODUCT
## Where owning the full game is written down; empty keeps nothing, as for the pretend store.
var cache_path := "user://store.cfg"
## The reviewer's code is never in the game, only the SHA-256 of "<package name>:<the code as normalize() leaves it>".
var review_hash: String = ProjectSettings.get_setting("slowsunday/review_code_sha256", "")
var package_name: String = ProjectSettings.get_setting("slowsunday/package_name", "")
## The server's own words for the last giveaway code it turned down.
var refusal := ""
var _owned := false
var _redeemed := false
var _price := ""
var _restoring := false
var _pending := false
var _buying := false
## When the title's hidden spot was tapped lately, in seconds.
var _taps := []


func _ready() -> void:
	var preview := ""
	for arg in OS.get_cmdline_user_args():
		if arg == "--store" or arg.begins_with("--store="):
			preview = arg
	# A copy sold on the website must not open itself with a dev option.
	if preview != "" and not OS.has_feature("web_store"):
		cache_path = ""
		use_store(PreviewStore.new(preview == "--store=owned"))
		return
	if OS.has_feature("web_store") or "--web-store" in OS.get_cmdline_user_args():
		var web := WebStore.new()
		if "--no-browser" in OS.get_cmdline_user_args():
			web.open_url = func(_url: String) -> void: pass
		add_child(web)
		use_store(web, web.game)
		return
	for plugin in PLUGINS:
		if Engine.has_singleton(plugin):
			use_store(Engine.get_singleton(plugin), apple_product(package_name) if plugin == "SlowSundayStore" else PRODUCT)
			return


## The product's id on the App Store, which wants every id unique across all of a developer's apps.
static func apple_product(package: String) -> String:
	return package + "." + PRODUCT


## Hands the purchase to a store that sells it as `product_id`, or to none; the tests give it a fake one.
func use_store(new_store: Object, product_id := PRODUCT) -> void:
	product = product_id
	if store != null:
		for link in _links():
			if store.is_connected(link[0], link[1]):
				store.disconnect(link[0], link[1])
		if store is Node and store.get_parent() == self and store != new_store:
			store.queue_free()
	store = new_store
	_price = ""
	_restoring = false
	_pending = false
	_owned = store != null and _cached(PRODUCT)
	_redeemed = store != null and product == PRODUCT and _cached(REVIEW)
	_taps.clear()
	changed.emit()
	if store == null:
		return
	for link in _links():
		store.connect(link[0], link[1])
	store.call("billing_start")


func _links() -> Array:
	var links := [["billing_connected", _on_connected], ["billing_unavailable", _on_unavailable], ["price_found", _on_price],
		["purchase_finished", _on_purchase], ["owned_found", _on_owned], ["code_sent", _on_code_sent],
		["restore_failed", _on_restore_failed], ["redeemed", _on_redeemed], ["redeem_failed", _on_redeem_failed]]
	return links.filter(func(link: Array) -> bool: return store.has_signal(link[0]))


## Whether this build sells the full game at all.
func sold_here() -> bool:
	return store != null


## Whether the full game is sold through slowsundaygames.com, which takes payment in the browser and restores a purchase
## by a code emailed to the buyer.
func website() -> bool:
	return store is WebStore


func owned() -> bool:
	return _owned


## True on a phone or the website's build that has not bought the full game, which then plays by the demo's limits.
func locked() -> bool:
	return store != null and not _owned and not _redeemed


## The store's own price text, such as CA$7.99 in the player's currency, or "" until the store has said it.
func price() -> String:
	return _price


## Whether a purchase is under way, from the tap on the unlock button until the store says how it ended. The App Store
## closes its purchase screen a moment before it confirms the payment, so the button says so in between.
func buying() -> bool:
	return _buying


func buy() -> void:
	if not locked():
		return
	if not _buying:
		_buying = true
		changed.emit()
		store.call("buy", product)
	elif website():
		store.call("reopen_checkout")


## Asks the store again what the player owns, for a new phone or the game installed again.
func restore() -> void:
	if store != null:
		_restoring = true
		store.call("query_owned")


## On the website, emails a code to the address the full game was bought with, for restore_with_code().
func send_code(email: String) -> void:
	if website():
		_restoring = true
		store.call("send_code", email.strip_edges())


## On the website, opens the full game on this computer with the code sent to `email`.
func restore_with_code(email: String, code: String) -> void:
	if website():
		_restoring = true
		store.call("restore_with_code", email.strip_edges(), code.strip_edges())


## On the website, opens the full game on this computer with a code a creator gave away.
func redeem_code(code: String) -> void:
	if website():
		store.call("redeem_code", normalize(code))


## A code as it is hashed or sent: upper case, without the spaces and dashes a player may type between its groups.
static func normalize(code: String) -> String:
	return code.strip_edges().to_upper().replace(" ", "").replace("-", "")


## Opens the full game on this phone for one of Google Play's reviewers, who cannot buy it; false for a wrong code.
func redeem(code: String) -> bool:
	if product != PRODUCT or review_hash == "" or (package_name + ":" + normalize(code)).sha256_text() != review_hash:
		return false
	if not _redeemed:
		_redeemed = true
		_write()
		changed.emit()
	return true


## A tap at `now` seconds on the title's hidden spot; true for the REVIEW_TAPS-th within REVIEW_SECONDS while locked.
func review_tap(now: float) -> bool:
	# Only Google Play's reviewers need a way in without buying: Apple's buy in the sandbox, and the website has none.
	if not locked() or product != PRODUCT:
		return false
	_taps = _taps.filter(func(t: float) -> bool: return now - t <= REVIEW_SECONDS)
	_taps.append(now)
	if _taps.size() < REVIEW_TAPS:
		return false
	_taps.clear()
	return true


func _on_connected() -> void:
	store.call("query_price", product)


func _on_unavailable(_message: String) -> void:
	if _restoring:
		_restoring = false
		finished.emit("unavailable")


func _on_code_sent() -> void:
	if _restoring:
		_restoring = false
		finished.emit("code_sent")


func _on_restore_failed(reason: String) -> void:
	if _restoring:
		_restoring = false
		finished.emit(reason)


## A giveaway code opens the full game just as a restored purchase does.
func _on_redeemed() -> void:
	_set_owned(true)
	finished.emit("redeemed")


func _on_redeem_failed(message: String) -> void:
	refusal = message
	finished.emit("refused" if message != "" else "unavailable")


func _on_price(product_id: String, text: String) -> void:
	if product_id == product and text != _price:
		_price = text
		changed.emit()


func _on_purchase(product_id: String, status: String) -> void:
	if product_id != product:
		return
	var was_buying := _buying
	_buying = false
	if status == "purchased":
		_pending = false
		_set_owned(true)
	elif status == "pending":
		_pending = true
	if was_buying:
		changed.emit()
	finished.emit(status)


## The store's list is the truth whenever it answers: a refunded purchase drops off it and locks the game again.
func _on_owned(product_ids: Variant) -> void:
	var has: bool = product in product_ids
	var was := _owned
	_set_owned(has)
	if _restoring:
		_restoring = false
		finished.emit("restored" if has else "not_found")
	elif has and not was and _pending:
		_pending = false
		finished.emit("purchased")


func _set_owned(value: bool) -> void:
	if value == _owned:
		return
	_owned = value
	_write()
	changed.emit()


func _write() -> void:
	if cache_path == "":
		return
	var cfg := ConfigFile.new()
	# The file also keeps the website's install id, which must outlive every change of what is owned.
	cfg.load(cache_path)
	cfg.set_value("store", PRODUCT, _owned)
	if _redeemed:
		cfg.set_value("store", REVIEW, true)
	cfg.save(cache_path)


func _cached(key: String) -> bool:
	var cfg := ConfigFile.new()
	return cache_path != "" and cfg.load(cache_path) == OK and bool(cfg.get_value("store", key, false))


## A store that answers at once, for trying the purchase and the unlock on a computer.
class PreviewStore:
	signal billing_connected
	signal billing_unavailable(message: String)
	signal price_found(product_id: String, price: String)
	signal purchase_finished(product_id: String, status: String)
	signal owned_found(product_ids: PackedStringArray)

	var owned := PackedStringArray()

	func _init(bought: bool) -> void:
		if bought:
			owned.append(PRODUCT)

	func billing_start() -> void:
		(func() -> void:
			billing_connected.emit()
			owned_found.emit(owned)).call_deferred()

	func billing_ready() -> bool:
		return true

	func query_price(product_id: String) -> void:
		price_found.emit(product_id, "CA$7.99")

	func buy(product_id: String) -> void:
		owned.append(product_id)
		purchase_finished.emit(product_id, "purchased")

	func query_owned() -> void:
		owned_found.emit(owned)
