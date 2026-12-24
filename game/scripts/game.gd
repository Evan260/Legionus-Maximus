class_name Game
extends RefCounted
## What the build is: the free demo or the full game, and the limits the demo puts on the map, the commanders and the run.


## Set by the tests to play as the demo without a command-line flag.
static var demo_forced := false

## The commanders the demo lists, which the demo hands out as unlocked; filled by commanders().
static var demo_open: Array = []

## Written into the demo's own export by tools/demo_stage.py, so the demo stays the demo whatever its feature tags say.
const DEMO_MARK := "res://data/demo_build.json"
static var _marked := FileAccess.file_exists(DEMO_MARK)

## Whether this is a phone that has not bought the full game, kept equal to FullGame.locked() so the demo check reads a bool.
static var store_locked := false


## How many steps a frame of `dt` seconds is played in, so that no step is longer than a sixtieth of a second
## and the crowd presses on the legion as it does at 60 frames a second, however slow the computer.
static func steps_for(dt: float) -> int:
	return maxi(1, ceili(dt * 60.0 - 0.001))


## The most frames a second (0 for no limit): a phone keeps to 60, since every frame also plays a step of the battle and a 120 Hz screen would double the work.
static func frame_cap(mobile: bool) -> int:
	return 60 if mobile else 0


## Whether this is the demo: its own export, the "demo" feature, --as-demo, or a phone that has not bought the full game.
static func is_demo() -> bool:
	return demo_forced or _marked or store_locked or OS.has_feature("demo") or "--as-demo" in OS.get_cmdline_user_args()


## Keeps store_locked equal to FullGame.locked() from now on.
static func follow_store() -> void:
	store_locked = FullGame.locked()
	FullGame.changed.connect(func() -> void: store_locked = FullGame.locked())


## The commanders this build lists: every one whose art is drawn, and in the demo only the first few of them.
static func commanders(content: Content, balance: Dictionary) -> Array:
	var ids: Array = []
	for id in content.commanders:
		var province := str(content.commanders[id].get("unlock", {}).get("province", ""))
		# A commander unlocked by winning in a province that is not playable yet is left out.
		if content.ready("commanders", id) and (province == "" or content.ready("provinces", province)):
			ids.append(id)
	if is_demo():
		ids = ids.slice(0, int(balance.demo.commanders))
		demo_open = ids
	return ids


## Whether this build can play the province.
static func province_allowed(id: String, balance: Dictionary) -> bool:
	return not is_demo() or id == str(balance.demo.province)


## The first province after `from` on the road that is drawn, open and allowed in this build, or "" when there is none.
static func next_province(content: Content, balance: Dictionary, from: String) -> String:
	var ids: Array = content.provinces.keys()
	for k in range(ids.find(from) + 1, ids.size()):
		var id: String = ids[k]
		if content.ready("provinces", id) and Profile.province_unlocked(id) and province_allowed(id, balance):
			return id
	return ""


## The daily march of a day (YYYY-MM-DD in UTC), the same for every player: its field seed, a drawn province and commander, a
## difficulty and a sworn vow, drawn from the date and the game's data alone, never from the player's save.
static func daily_setup(date: String, content: Content, balance: Dictionary) -> Dictionary:
	var seed_value := hash(date)
	# A seed of 0 asks the run for one from the clock.
	if seed_value == 0:
		seed_value = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var provinces: Array = content.provinces.keys().filter(func(id: String) -> bool: return content.ready("provinces", id))
	var commanders: Array = content.commanders.keys().filter(func(id: String) -> bool: return content.ready("commanders", id))
	var vows: Array = balance.vows.list.keys().filter(func(id: String) -> bool: return content.vows.has(id))
	var province: String = provinces[rng.randi_range(0, provinces.size() - 1)]
	var commander: String = commanders[rng.randi_range(0, commanders.size() - 1)]
	var difficulty: String = Sim.DIFFICULTIES[rng.randi_range(0, Sim.DIFFICULTIES.size() - 1)]
	var vow: String = vows[rng.randi_range(0, vows.size() - 1)]
	return {"date": date, "seed": seed_value, "province": province, "commander": commander, "difficulty": difficulty, "vow": vow,
		"endless": true, "decimatio": false}


## Asks Google Play for a rating once the player is back on a calm screen after a win: at the first province won, and from the
## fourth on at the campaign's later stretch. Each moment asks once per player, and never before a win; true when Play was asked.
static func review_after_win(provinces_won: int) -> bool:
	if provinces_won < 1:
		return false
	return PhoneReview.ask("fourth_province" if provinces_won >= 4 else "first_province")


## The run's length limit in seconds, or 0 for none.
static func run_cap(balance: Dictionary) -> float:
	return float(balance.demo.seconds) if is_demo() else 0.0


## Whether a confirm press counts. Space is also the testudo key, so a tap just as a choice or the summary opens must not take it.
static func confirm_allowed(state: String, opened_at: float, now: float, balance: Dictionary) -> bool:
	# A vow lasts the whole run, so its choice waits longer than the others.
	var delay := float(balance.vow_confirm_delay if state == "vow" else balance.confirm_delay)
	return not (choosing(state) or state == "over") or now - opened_at >= delay


## Whether chat votes on the choice open in `state`: the gods' choice, and every fifth level-up, counted by the level the choice is for, so a cart's free level-up is not one.
static func chat_votes_on(state: String, level: int, pending: int) -> bool:
	if state == "pray":
		return true
	return state == "choose" and pending > 0 and (level - pending + 1) % 5 == 0


## Whether a choice of rows is open over the run: a level-up, the gods, a supply cart or an altar of vows.
static func choosing(state: String) -> bool:
	return state in ["choose", "pray", "supply", "vow"]


## The title's goal line: the minutes to survive, and the fort in the full game; the demo ends at its time limit and has no chieftain.
static func goal_text(balance: Dictionary) -> String:
	if is_demo():
		return TranslationServer.translate("Survive %d minutes.") % int(float(balance.demo.seconds) / 60.0)
	return TranslationServer.translate("Survive %d minutes, kill the chieftain, then hold the fort.") % int(float(balance.chieftain_at) / 60.0)


## Whether the run counts as under way: on the field, at a choice, paused, or in the settings opened from the pause.
static func in_run(state: String, settings_from: String) -> bool:
	return state in ["play", "choose", "pray", "supply", "vow", "pause", "offer"] or (state == "settings" and settings_from == "pause")


## Whether a chatter who joins now is enlisted: only while a run is on, before it ends, with the setting on.
static func enlists(state: String, settings_from: String, over: bool, setting_on: bool) -> bool:
	return setting_on and not over and in_run(state, settings_from)


## Losing the window's focus while playing pauses the run, but not an autoplay left to run for a look.
static func pauses_on_focus_loss(state: String, autoplay: bool) -> bool:
	return state == "play" and not autoplay
