extends RefCounted
## The full game sold on slowsundaygames.com: WebStore against a fake server that answers as the real one's contract
## says, the unlock button while the payment is finished in the browser, Restore purchase by an emailed code, Redeem a
## code for a creator's giveaway code, the demo's limits until it is bought, and the Steam build, which has no web_store
## feature and stays open. run_tests.gd runs these with its own, and counts their checks.

const RUNNER := preload("res://tests/run_tests.gd")
const CACHE := "user://test_web_store.cfg"
const PRICE := "CA$12.99"
const CHECKOUT := "https://checkout.stripe.com/c/pay/cs_test_example"
const EMAIL := "buyer@example.com"

## The file of tests that runs these, for its checks and its helpers.
var t: Object
var _clock := 1000.0
var _opened: Array[String] = []
var _heard: Array[String] = []


func _init(runner: Object) -> void:
	t = runner


func check(ok: bool, what: String) -> void:
	t.check(ok, what)


## FullGame selling through a WebStore whose calls go to `server`, with a cache of its own.
func _shop(server: FakeServer) -> WebStore:
	_forget()
	_opened.clear()
	_heard.clear()
	var web := WebStore.new()
	web.cache_path = CACHE
	web.send = server.answer
	web.open_url = func(url: String) -> void: _opened.append(url)
	web.clock = func() -> float: return _clock
	FullGame.cache_path = CACHE
	FullGame.use_store(web, web.game)
	if not FullGame.finished.is_connected(_on_finished):
		FullGame.finished.connect(_on_finished)
	return web


func _on_finished(result: String) -> void:
	_heard.append(result)


func _forget() -> void:
	if FileAccess.file_exists(CACHE):
		DirAccess.remove_absolute(CACHE)


func _done(web: WebStore) -> void:
	if FullGame.finished.is_connected(_on_finished):
		FullGame.finished.disconnect(_on_finished)
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	FullGame.review_hash = str(ProjectSettings.get_setting("slowsunday/review_code_sha256", ""))
	web.free()
	_forget()


## The title's button with the id, as [id, label, enabled], or [] when the title does not offer it.
func _offers(b: Dictionary, id: String) -> Array:
	for button in TitleScreen.buttons(b):
		if button[0] == id:
			return button
	return []


func test_the_game_is_sold_under_its_own_id_from_the_project_settings(_b: Dictionary) -> void:
	var web := WebStore.new()
	check(web.game == "legionus", "the server knows this game as legionus (%s)" % web.game)
	check(WebStore.store_url() == "https://slowsundaygames.com/api/slowsunday/", "and is reached at slowsundaygames.com unless --store-url says otherwise (%s)" % WebStore.store_url())
	web.free()


func test_a_steam_build_has_no_website_store(_b: Dictionary) -> void:
	check(not OS.has_feature("web_store") and not FullGame.website(), "a build without the web_store feature has no website store")
	check(not FullGame.sold_here() and not FullGame.locked() and not Game.is_demo(), "so the Steam build plays the whole game, as before")
	FullGame.cache_path = CACHE
	var phone := FakePhoneStore.new()
	FullGame.use_store(phone)
	FullGame.buy()
	check(not FullGame.website() and Ui.unlock_waits() and Ui.unlock_label() == TranslationServer.translate("Buying..."), "and a phone's unlock still waits for its store, which a press cannot hurry")
	# The pretend purchase is closed, so the tests after this one do not start with a purchase under way.
	phone.purchase_finished.emit(FullGame.product, "cancelled")
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	_forget()


func test_the_install_id_is_made_once_and_kept(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	var id := web.install_id()
	check(id.length() == 64 and id == id.to_lower() and id.is_valid_hex_number(), "the install id is 64 lower-case hex characters (%s)" % id)
	check(server.calls[0] == ["status", {"game": "legionus", "install": id}], "and goes with the status asked at start (%s)" % str(server.calls[0]))
	server.reply("status", 200, {"owned": true})
	FullGame.use_store(web, web.game)
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(FullGame.owned() and web.install_id() == id and str(cfg.get_value("store", "install", "")) == id, "it stays the same, and in store.cfg, once the full game is owned")
	_done(web)


func test_the_price_comes_from_the_server_and_takes_the_wishlists_place(b: Dictionary) -> void:
	var kept: Dictionary = t._borrow_profile()
	var shop := b.duplicate(true)
	shop.demo.store_app_id = 123
	var server := FakeServer.new()
	server.reply("price", 200, {"price": PRICE})
	var web := _shop(server)
	check(server.calls.has(["price", {"game": "legionus"}]), "once the server answers, the price is asked for")
	check(_offers(shop, "unlock") == ["unlock", str(TranslationServer.translate("Unlock the full game: %s")) % PRICE, true], "and shown on the title's unlock (%s)" % str(_offers(shop, "unlock")))
	check(_offers(shop, "wishlist").is_empty() and TitleScreen.buttons(shop)[-1][0] == "unlock", "which takes the wishlist's place as the last button")
	_done(web)
	t._return_profile(kept)


func test_buying_opens_the_checkout_and_unlocks_once_it_is_paid(b: Dictionary) -> void:
	var kept: Dictionary = t._borrow_profile()
	var server := FakeServer.new()
	server.reply("price", 200, {"price": PRICE})
	server.reply("checkout", 200, {"url": CHECKOUT})
	var web := _shop(server)
	check(FullGame.locked() and Game.is_demo(), "a copy that has not bought the full game plays as the demo")
	var m: Node = RUNNER.FakeMenuMain.new()
	TitleScreen.new(m).activate("unlock")
	check(server.calls.has(["checkout", {"game": "legionus", "install": web.install_id()}]), "the unlock asks the server for a checkout")
	check(_opened == [CHECKOUT], "and opens its page in the browser (%s)" % str(_opened))
	var waiting := _offers(b, "unlock")
	check(FullGame.buying() and waiting == ["unlock", str(TranslationServer.translate("Finishing the payment in your browser...")), true],
		"the button says the payment is being finished in the browser, and still takes a press (%s)" % str(waiting))
	TitleScreen.new(m).activate("unlock")
	check(_opened == [CHECKOUT, CHECKOUT] and server.count("checkout") == 1, "a press on it opens the same page again")
	web.poll()
	web.poll()
	check(FullGame.locked() and FullGame.buying(), "the game stays locked while the server says it is not paid yet")
	server.reply("status", 200, {"owned": true})
	_clock += 6.0
	web.poll()
	check(FullGame.owned() and not FullGame.locked() and not Game.is_demo(), "once paid, the game opens at once")
	check(_heard == ["purchased"] and not Hud.store_lines("purchased").is_empty(), "with the thank-you (%s)" % str(_heard))
	check(_offers(b, "unlock").is_empty(), "and the title offers the unlock no more")
	var asked := server.count("status")
	web.poll()
	check(server.count("status") == asked and not web.waiting(), "nor is the server asked again")
	m.free()
	_done(web)
	t._return_profile(kept)


func test_a_checkout_left_unpaid_for_30_minutes_is_given_up(b: Dictionary) -> void:
	var kept: Dictionary = t._borrow_profile()
	var server := FakeServer.new()
	server.reply("checkout", 200, {"url": CHECKOUT})
	var web := _shop(server)
	FullGame.buy()
	_clock += 29.0 * 60.0
	web.poll()
	check(FullGame.buying() and _heard.is_empty(), "a checkout is still waited for after 29 minutes")
	_clock += 60.0
	web.poll()
	check(not FullGame.buying() and FullGame.locked() and _heard == ["cancelled"], "after 30 the purchase counts as cancelled (%s)" % str(_heard))
	var said: Array = Hud.store_lines("cancelled").map(func(s: Variant) -> String: return str(s))
	check(said == [tr("The payment wasn't finished, so the full game is still locked. If you did pay, it unlocks the next time you start the game.")], "which says the game is still locked (%s)" % str(said))
	check(_offers(b, "unlock") == ["unlock", str(TranslationServer.translate("Unlock the full game")), true], "and the button is back (%s)" % str(_offers(b, "unlock")))
	var asked := server.count("status")
	web.poll()
	check(server.count("status") == asked, "with nothing more asked of the server")
	_done(web)
	t._return_profile(kept)


func test_a_checkout_that_cannot_start_says_so(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	for answer in [[0, {}, "unavailable"], [503, {"error": "STORE_UNAVAILABLE"}, "unavailable"], [429, {"error": "RATE_LIMITED"}, "busy"], [400, {"error": "UNKNOWN_GAME"}, "error"]]:
		_heard.clear()
		server.reply("checkout", answer[0], answer[1])
		FullGame.buy()
		check(_heard == [answer[2]] and not FullGame.buying() and _opened.is_empty(), "a checkout answered %d ends %s with no page opened (%s)" % [answer[0], answer[2], str(_heard)])
		check(not Hud.store_lines(answer[2]).is_empty(), "and %s is told on the store's answer" % answer[2])
	_done(web)


func test_a_refund_locks_a_cached_copy_again(_b: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply("status", 200, {"owned": true})
	var web := _shop(server)
	check(FullGame.owned() and not FullGame.locked(), "a copy the server says is owned opens the full game")
	var later := WebStore.new()
	later.cache_path = CACHE
	var refunded := FakeServer.new()
	later.send = refunded.answer
	FullGame.use_store(later, later.game)
	check(FullGame.locked() and Game.is_demo(), "at the next start, after a refund, the server says not owned and it locks again")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(not bool(cfg.get_value("store", "full_game", true)), "and store.cfg says so")
	later.free()
	_done(web)


func test_an_offline_start_keeps_the_cache(_b: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply("status", 200, {"owned": true})
	var web := _shop(server)
	var offline := WebStore.new()
	offline.cache_path = CACHE
	var nobody := FakeServer.new()
	nobody.reply("status", 0, {})
	offline.send = nobody.answer
	FullGame.use_store(offline, offline.game)
	check(FullGame.owned() and not FullGame.locked() and not Game.is_demo(), "a start without a connection keeps the full game store.cfg remembers")
	check(nobody.count("price") == 0, "and asks no price of a server it cannot reach")
	offline.free()
	_done(web)


func test_the_reviewer_code_opens_nothing_on_the_website(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	FullGame.review_hash = (FullGame.package_name + ":QX7P29HDMM4F").sha256_text()
	var opened := false
	for i in 5:
		opened = FullGame.review_tap(10.0 + i * 0.1) or opened
	check(not opened, "five quick taps on the logo open no code box")
	check(not FullGame.redeem("QX7P-29HD-MM4F") and FullGame.locked(), "and Google Play's reviewer code opens nothing")
	var cfg := ConfigFile.new()
	cfg.set_value("store", FullGame.REVIEW, true)
	cfg.save(CACHE)
	FullGame.use_store(web, web.game)
	check(FullGame.locked(), "nor does a reviewer's code written in store.cfg")
	_done(web)


func test_the_website_build_plays_as_the_demo_until_it_is_bought(b: Dictionary) -> void:
	var kept: Dictionary = t._borrow_profile()
	Profile.new_game()
	var server := FakeServer.new()
	var web := _shop(server)
	check(Game.province_allowed("germania", b) and not Game.province_allowed("gaul", b), "a copy that has not bought it marches in Germania only")
	check(Game.run_cap(b) == float(b.demo.seconds) and Game.commanders(t.content, b).size() == int(b.demo.commanders), "to the demo's time limit, with the demo's commanders")
	var m: Node = t._bare_main(b)
	m.screens = {"offer": OfferScreen.new(m), "over": SummaryScreen.new(m)}
	m._load_run_setup()
	m.sim = Sim.new(b, t.content, m._run_options())
	m.sim.time = float(b.demo.seconds)
	m.state = "play"
	m._after_steps()
	check(m.state == "offer" and not m.sim.over, "the run waits at the demo's limit with the offer, as on a phone")
	server.reply("checkout", 200, {"url": CHECKOUT})
	m.screens.offer.activate("unlock")
	check(FullGame.buying() and _opened == [CHECKOUT], "whose unlock opens the checkout")
	server.reply("status", 200, {"owned": true})
	_clock += 3.0
	web.poll()
	m._store_changed()
	check(not FullGame.locked() and m.state == "play" and m.sim.demo_seconds == 0.0 and not m.sim.waiting_to_unlock(), "once it is bought the same run marches on")
	check(Game.province_allowed("gaul", b) and Game.run_cap(b) == 0.0, "and the road past Germania opens")
	t._free_main(m)
	_done(web)
	t._return_profile(kept)


func test_restoring_by_an_emailed_code(_b: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply("restore-code", 200, {"sent": true})
	server.reply("restore", 200, {"owned": true})
	var web := _shop(server)
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	check(SettingsScreen.rows().has("restore"), "the settings offer Restore purchase while the full game is locked")
	settings.activate("restore")
	var box := settings.restore_box
	check(settings.page == "restore" and box != null and server.count("status") == 1, "which opens its page instead of asking the server again")
	check(not box.can_send() and not box.can_unlock(), "nothing can be sent until an email address is typed")
	_type(settings, "buyer@example")
	check(not box.can_send(), "an address with no dot after the @ is not yet an address")
	_type(settings, ".com")
	check(box.email == EMAIL and box.can_send() and not box.can_unlock(), "a whole address lets the code be sent")
	check(settings.capture(_key(KEY_ENTER, 0)), "Enter in the email field sends it")
	check(server.calls.has(["restore-code", {"email": EMAIL}]), "which asks the server to email the code (%s)" % str(server.calls))
	check(box.sent and box.typing == "code" and _heard == ["code_sent"], "and the page says it is on its way, with the keys going to the code (%s)" % str(_heard))
	check(Hud.store_lines("code_sent").is_empty(), "with no answer over it")
	_type(settings, "12a345")
	check(box.code == "12345" and not box.can_unlock(), "only digits go into the code, and five are not a code")
	_type(settings, "67")
	check(box.code == "123456" and box.can_unlock(), "and it holds six at most")
	settings.activate("restore_unlock")
	check(server.calls.has(["restore", {"email": EMAIL, "code": "123456", "game": "legionus", "install": web.install_id()}]), "Unlock sends the email, code, game and install")
	check(not FullGame.locked() and not Game.is_demo(), "and the right code opens the full game")
	check(_heard.back() == "restored" and settings.page == "main" and not SettingsScreen.rows().has("restore"), "with the page closed and the welcome back (%s)" % str(_heard))
	m.free()
	_done(web)


func test_a_wrong_code_or_an_email_that_never_bought_it_says_so(b: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply("restore-code", 200, {"sent": true})
	var web := _shop(server)
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	settings.activate("restore")
	var box := settings.restore_box
	box.email = EMAIL
	box.code = "654321"
	var said := {
		"WRONG_CODE": [400, "wrong_code", "That code isn't right, or it has run out. Please check it, or send a new one."],
		"NOT_OWNED": [404, "not_bought", "That email address hasn't bought the full game. Please use the address you paid with."],
		"RATE_LIMITED": [429, "busy", "That was a lot of tries in a short time. Please wait a few minutes and try again."],
		"STORE_UNAVAILABLE": [503, "unavailable", "The store cannot be reached right now. Please try again later."],
	}
	var main: Node = t._bare_main(b)
	for error in said:
		_heard.clear()
		server.reply("restore", said[error][0], {"error": error, "message": "test"})
		settings.activate("restore_unlock")
		check(_heard == [said[error][1]], "%s ends the restore as %s (%s)" % [error, said[error][1], str(_heard)])
		main._store_said(_heard[0] if not _heard.is_empty() else "")
		check(main.store_answer == said[error][1] and Hud.store_lines(said[error][1]) == [TranslationServer.translate(said[error][2])], "and opens its own line as the store's answer")
		check(FullGame.locked() and settings.page == "restore" and box.can_unlock(), "leaving the page open to try again (%s)" % error)
		main.store_answer = ""
	_heard.clear()
	server.reply("restore-code", 0, {})
	settings.activate("restore_send")
	check(_heard == ["unavailable"] and not box.sent, "and a code that cannot be sent says the store cannot be reached (%s)" % str(_heard))
	t._free_main(main)
	m.free()
	_done(web)


func test_the_restore_page_takes_the_keys_until_it_is_closed(_b: Dictionary) -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	settings.activate("restore")
	var box := settings.restore_box
	_type(settings, "a b@c.de")
	check(box.email == "ab@c.de", "spaces never go into the address (%s)" % box.email)
	check(settings.capture(_key(KEY_TAB, 0)) and box.typing == "code", "Tab moves the keys to the code")
	_type(settings, "9")
	check(settings.capture(_key(KEY_UP, 0)) and box.typing == "email" and box.code == "9", "and the arrows back to the address, which the menu does not take")
	settings.capture(_key(KEY_BACKSPACE, 0))
	check(box.email == "ab@c.d", "Backspace takes back a letter of the field the keys go into")
	settings.activate("restore_code")
	check(box.typing == "code", "a click on a field sends the keys there")
	check(settings.capture(_key(KEY_ESCAPE, 0)) and settings.page == "main", "Escape closes the page")
	check(not settings.capture(_key(KEY_A, KEY_A)), "and keys go back to the menu")
	settings.activate("restore")
	check(settings.restore_box.email == "" and settings.back() and settings.page == "main", "a page opened again starts empty, and Back closes it")
	m.free()
	_done(web)


func test_a_giveaway_code_is_read_in_any_case_with_or_without_dashes(_b: Dictionary) -> void:
	for typed in ["ABCD-EFGH-JKLM", "abcd-efgh-jklm", " Abcd efgh JKLM ", "abcdefghjklm", "ABCD - EFGH - JKLM"]:
		var box := RedeemBox.new(func() -> void: pass)
		box.add(typed)
		check(box.code == "ABCDEFGHJKLM" and box.can_redeem() and FullGame.normalize(typed) == box.code, "'%s' is the code ABCDEFGHJKLM (%s)" % [typed, box.code])
	for typed in ["", "ABCD-EFGH-JKL", "ABCD.EFGH.JKL"]:
		var box := RedeemBox.new(func() -> void: pass)
		box.add(typed)
		check(not box.can_redeem(), "'%s' is not a code (%s)" % [typed, box.code])


func test_redeeming_a_giveaway_code(_b: Dictionary) -> void:
	var server := FakeServer.new()
	server.reply("redeem", 200, {"owned": true})
	var web := _shop(server)
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	var rows := SettingsScreen.rows()
	check(rows.has("redeem") and rows.find("redeem") == rows.find("restore") + 1, "the settings offer Redeem a code beside Restore purchase while the full game is locked (%s)" % str(rows))
	settings.activate("redeem")
	var box := settings.redeem_box
	check(settings.page == "redeem" and box != null and server.count("status") == 1, "which opens its page, asking the server nothing")
	check(not box.can_redeem(), "nothing can be redeemed until a code is typed")
	_type(settings, "abcd-efgh-jkl")
	check(box.code == "ABCDEFGHJKL" and box.shown() == "ABCD-EFGH-JKL" and not box.can_redeem(), "letters go in as capitals shown in groups of four, and eleven are not a code (%s)" % box.shown())
	_type(settings, "m0n")
	check(box.code == "ABCDEFGHJKLM" and box.can_redeem(), "the twelfth makes a code, and nothing goes in past it (%s)" % box.code)
	check(settings.capture(_key(KEY_ENTER, 0)), "Enter redeems it")
	check(server.calls.has(["redeem", {"game": "legionus", "code": "ABCDEFGHJKLM", "install": web.install_id()}]), "sending the game, the code as twelve capitals and the install (%s)" % str(server.calls.back()))
	check(not FullGame.locked() and not Game.is_demo() and _heard == ["redeemed"], "and the server's yes opens the full game (%s)" % str(_heard))
	check(settings.page == "main" and not SettingsScreen.rows().has("redeem"), "with the page closed")
	check(Hud.store_lines("redeemed") == [TranslationServer.translate("Your code worked, and the full game is unlocked. Enjoy!")] and "redeemed" in Hud.UNLOCKED, "and a line saying so, under the laurel")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(bool(cfg.get_value("store", "full_game", false)), "store.cfg keeps it, as after a restore")
	var stats: Node = preload("res://scripts/play_stats.gd").new()
	stats.cache_path = "user://test_web_store_play.cfg"
	stats.allowed = func() -> bool: return true
	stats._note_store()
	check("bought" in stats._pending, "and the play stats count it as bought")
	stats.free()
	m.free()
	_done(web)


func test_a_giveaway_code_the_server_turns_down_shows_its_words(b: Dictionary) -> void:
	var server := FakeServer.new()
	var web := _shop(server)
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	settings.activate("redeem")
	var box := settings.redeem_box
	box.add("ABCD-EFGH-JKLM")
	var said := {
		"WRONG_CODE": [400, "That code isn't right, or it has been used on 3 computers already."],
		"OTHER_GAME": [400, "That code is for Farmus Maximus."],
		"BAD_REQUEST": [400, "That isn't a code."],
		"RATE_LIMITED": [429, "Too many tries. Please wait a few minutes."],
		"STORE_UNAVAILABLE": [503, "The store is resting. Please try again later."],
	}
	var main: Node = t._bare_main(b)
	for error in said:
		_heard.clear()
		server.reply("redeem", said[error][0], {"error": error, "message": said[error][1]})
		settings.activate("redeem_send")
		check(_heard == ["refused"], "%s ends the code as refused (%s)" % [error, str(_heard)])
		main._store_said(_heard[0] if not _heard.is_empty() else "")
		check(main.store_answer == "refused" and Hud.store_lines("refused") == [said[error][1]], "and opens the server's own words as the store's answer (%s)" % error)
		check(FullGame.locked() and settings.page == "redeem" and box.can_redeem(), "leaving the page open to try again (%s)" % error)
		main.store_answer = ""
	_heard.clear()
	server.reply("redeem", 0, {})
	settings.activate("redeem_send")
	check(_heard == ["unavailable"] and FullGame.locked(), "and without a connection it says the store cannot be reached (%s)" % str(_heard))
	t._free_main(main)
	m.free()
	_done(web)


func test_only_the_website_offers_a_giveaway_code(_b: Dictionary) -> void:
	var web := _shop(FakeServer.new())
	check(SettingsScreen.rows().has("restore") and SettingsScreen.rows().has("redeem"), "the website's build offers both while it is locked")
	_done(web)
	FullGame.cache_path = CACHE
	FullGame.use_store(FakePhoneStore.new())
	check(FullGame.locked() and SettingsScreen.rows().has("restore") and not SettingsScreen.rows().has("redeem"), "a phone's store offers Restore purchase alone")
	FullGame.use_store(null)
	FullGame.cache_path = "user://store.cfg"
	_forget()
	check(not SettingsScreen.rows().has("restore") and not SettingsScreen.rows().has("redeem"), "and the Steam build, which sells nothing, offers neither")


func test_the_redeem_page_takes_the_keys_until_it_is_closed(_b: Dictionary) -> void:
	var web := _shop(FakeServer.new())
	var m: Node = RUNNER.FakeMenuMain.new()
	var settings := SettingsScreen.new(m)
	settings.activate("redeem")
	var box := settings.redeem_box
	_type(settings, "ab cd")
	check(box.code == "ABCD", "spaces and dashes never go into the code (%s)" % box.code)
	check(settings.capture(_key(KEY_DOWN, 0)) and settings.capture(_key(KEY_A, KEY_A)) and box.code == "ABCDA", "and the arrows and letters stay with the page, not the menu")
	settings.capture(_key(KEY_BACKSPACE, 0))
	check(box.code == "ABCD", "Backspace takes back a letter")
	check(settings.capture(_key(KEY_ESCAPE, 0)) and settings.page == "main", "Escape closes the page")
	check(not settings.capture(_key(KEY_A, KEY_A)), "and keys go back to the menu")
	settings.activate("redeem")
	check(settings.redeem_box.code == "" and settings.back() and settings.page == "main", "a page opened again starts empty, and Back closes it")
	m.free()
	_done(web)


func _type(settings: SettingsScreen, text: String) -> void:
	for ch in text:
		settings.capture(_key(KEY_NONE, ch.unicode_at(0)))


func _key(code: Key, unicode: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.unicode = unicode
	e.pressed = true
	return e


## The store's server as the contract describes it, answering each call at once; a call it has no answer for finds no
## server, as without a connection, except status, which says not owned.
class FakeServer:
	var calls: Array = []
	var replies := {"status": [200, {"owned": false}]}

	func reply(endpoint: String, code: int, answer: Dictionary) -> void:
		replies[endpoint] = [code, answer]

	func count(endpoint: String) -> int:
		return calls.filter(func(c: Array) -> bool: return c[0] == endpoint).size()

	func answer(endpoint: String, body: Dictionary, done: Callable) -> void:
		calls.append([endpoint, body])
		var r: Array = replies.get(endpoint, [0, {}])
		done.call(r[0], r[1])


## A phone's store that answers nothing, to tell the website's store from it.
class FakePhoneStore:
	signal billing_connected
	signal billing_unavailable(message: String)
	signal price_found(product_id: String, price: String)
	signal purchase_finished(product_id: String, status: String)
	signal owned_found(product_ids: PackedStringArray)

	func billing_start() -> void:
		pass

	func buy(_product_id: String) -> void:
		pass
