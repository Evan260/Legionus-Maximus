class_name WebStore
extends Node
## The full game sold on slowsundaygames.com, for the website's Windows and Mac builds (the "web_store" feature). It has
## the phones' store methods and signals, so FullGame and its buttons work unchanged, and answers them from the store's
## server: every call is a JSON POST to <store url><name>.php. Buying opens Stripe's checkout page in the browser and
## asks the server every POLL_SECONDS whether it was paid. A purchase found again on another computer is restored with
## a code emailed to the address it was paid with, and a code a creator gave away opens it too. The install id, made once
## and kept in store.cfg, stands for this copy.

signal billing_connected
signal billing_unavailable(message: String)
signal price_found(product_id: String, price: String)
signal purchase_finished(product_id: String, status: String)
signal owned_found(product_ids: PackedStringArray)
## The server took an email for a restore code, which it sends only if that email bought something.
signal code_sent
## A restore that ended without the full game: wrong_code, not_bought, busy or unavailable.
signal restore_failed(reason: String)
## The server tied this copy to a giveaway code.
signal redeemed
## A giveaway code the server turned down, with its reason in plain English, or "" when the server cannot be reached.
signal redeem_failed(message: String)

const DEFAULT_URL := "https://slowsundaygames.com/api/slowsunday/"
const POLL_SECONDS := 3.0
## How long a checkout is waited for before the purchase counts as given up.
const WAIT_SECONDS := 30.0 * 60.0
const REQUEST_SECONDS := 20.0

## The server's address, ending in a slash.
var base_url := store_url()
## This game's id on the server, such as mosaicus.
var game: String = ProjectSettings.get_setting("slowsunday/store_game", "")
## Where the install id is kept, beside FullGame's note of what is owned.
var cache_path := "user://store.cfg"
## Sends one call to the server and answers done(status, answer), with status 0 when the server cannot be reached; the
## tests swap in a fake server.
var send: Callable = _post
## Opens the checkout page; the tests replace it so no browser starts.
var open_url := func(url: String) -> void: OS.shell_open(url)
## Seconds from some fixed moment; the tests move it on to see a checkout run out of time.
var clock := func() -> float: return Time.get_ticks_msec() / 1000.0

var _checkout_url := ""
## When the open checkout started, or -1 while none is waited for.
var _since := -1.0
var _asking := false
var _timer := Timer.new()


func _init() -> void:
	_timer.wait_time = POLL_SECONDS
	_timer.timeout.connect(poll)
	add_child(_timer)


## The server's address: --store-url=<address> on the command line, else the project's slowsunday/store_url.
static func store_url() -> String:
	var url := str(ProjectSettings.get_setting("slowsunday/store_url", DEFAULT_URL))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--store-url="):
			url = arg.trim_prefix("--store-url=")
	return url if url.ends_with("/") else url + "/"


## This copy's install id, 64 hex characters made once from 32 random bytes and kept in store.cfg.
func install_id() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var id := str(cfg.get_value("store", "install", ""))
	if id.length() != 64 or not id.is_valid_hex_number():
		id = Crypto.new().generate_random_bytes(32).hex_encode()
		cfg.set_value("store", "install", id)
		cfg.save(cache_path)
	return id


## Whether a checkout is open in the browser and being waited for.
func waiting() -> bool:
	return _since >= 0.0


## Asks the server once whether this copy owns the game; without an answer FullGame keeps what store.cfg says.
func billing_start() -> void:
	send.call("status", {"game": game, "install": install_id()}, func(code: int, answer: Dictionary) -> void:
		if code != 200:
			billing_unavailable.emit(str(answer.get("message", "HTTP %d" % code)))
			return
		owned_found.emit(_owned(answer))
		billing_connected.emit())


func billing_ready() -> bool:
	return true


func query_price(product_id: String) -> void:
	send.call("price", {"game": game}, func(code: int, answer: Dictionary) -> void:
		if code == 200 and str(answer.get("price", "")) != "":
			price_found.emit(product_id, str(answer["price"])))


func query_owned() -> void:
	billing_start()


## Asks the server for a checkout page, opens it in the browser, and waits for its payment.
func buy(product_id: String) -> void:
	send.call("checkout", {"game": game, "install": install_id()}, func(code: int, answer: Dictionary) -> void:
		var url := str(answer.get("url", ""))
		if code != 200 or not (url.begins_with("https://") or url.begins_with("http://")):
			purchase_finished.emit(product_id, _purchase_failure(code, answer))
			return
		_checkout_url = url
		_since = clock.call()
		_asking = false
		open_url.call(url)
		if _timer.is_inside_tree():
			_timer.start())


## Opens the checkout being waited for again, for a player who closed its tab.
func reopen_checkout() -> void:
	if waiting() and _checkout_url != "":
		open_url.call(_checkout_url)


## Asks the server whether the open checkout was paid, and gives up once it has waited WAIT_SECONDS.
func poll() -> void:
	if not waiting():
		return
	if clock.call() - _since >= WAIT_SECONDS:
		_stop()
		purchase_finished.emit(game, "cancelled")
		return
	if _asking:
		return
	_asking = true
	send.call("status", {"game": game, "install": install_id()}, func(code: int, answer: Dictionary) -> void:
		_asking = false
		if waiting() and code == 200 and bool(answer.get("owned", false)):
			_stop()
			purchase_finished.emit(game, "purchased"))


## Asks the server to email a restore code to the address the game was paid with.
func send_code(email: String) -> void:
	send.call("restore-code", {"email": email}, func(code: int, answer: Dictionary) -> void:
		if code == 200:
			code_sent.emit()
		else:
			restore_failed.emit(_restore_failure(answer)))


## Ties this copy to the purchase made with `email`, proved by the code emailed to it.
func restore_with_code(email: String, typed: String) -> void:
	var body := {"email": email, "code": typed, "game": game, "install": install_id()}
	send.call("restore", body, func(code: int, answer: Dictionary) -> void:
		if code == 200 and bool(answer.get("owned", false)):
			owned_found.emit(PackedStringArray([game]))
		else:
			restore_failed.emit(_restore_failure(answer)))


## Ties this copy to a code a creator gave away, sent as its 12 upper-case letters and digits.
func redeem_code(typed: String) -> void:
	send.call("redeem", {"game": game, "code": typed, "install": install_id()}, func(code: int, answer: Dictionary) -> void:
		if code == 200 and bool(answer.get("owned", false)):
			redeemed.emit()
		else:
			redeem_failed.emit(str(answer.get("message", "")).strip_edges()))


func _stop() -> void:
	_since = -1.0
	_checkout_url = ""
	_asking = false
	_timer.stop()


func _owned(answer: Dictionary) -> PackedStringArray:
	return PackedStringArray([game]) if bool(answer.get("owned", false)) else PackedStringArray()


static func _purchase_failure(code: int, answer: Dictionary) -> String:
	match str(answer.get("error", "")):
		"RATE_LIMITED":
			return "busy"
		"STORE_UNAVAILABLE":
			return "unavailable"
	return "unavailable" if code == 0 else "error"


static func _restore_failure(answer: Dictionary) -> String:
	match str(answer.get("error", "")):
		"WRONG_CODE":
			return "wrong_code"
		"NOT_OWNED":
			return "not_bought"
		"RATE_LIMITED":
			return "busy"
	return "unavailable"


func _post(endpoint: String, body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
		http.queue_free()
		var answer: Variant = JSON.parse_string(data.get_string_from_utf8())
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, answer if answer is Dictionary else {}))
	if http.request(base_url + endpoint + ".php", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		done.call(0, {})
