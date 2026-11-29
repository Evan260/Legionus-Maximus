class_name MoreGames
extends RefCounted
## The other Slow Sunday games and where to find them, for the More games panel on the title screen. The list is
## data/more_games.json, the same file in all four games; a game leaves out itself and any game not yet on this store.
## The same script is in all four games.

const PATH := "res://data/more_games.json"


## The store this copy came from: "app_store" on an iPhone or iPad, "google_play" on Android and in the --phone preview,
## and "steam" on a computer.
static func store() -> String:
	if OS.has_feature("ios"):
		return "app_store"
	if OS.has_feature("android") or "--phone" in OS.get_cmdline_user_args():
		return "google_play"
	return "steam"


## Every game in the list, as dictionaries straight from the file.
static func load_games(path := PATH) -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed.get("games", []) if parsed is Dictionary else []


## The other games on `on`, each with its page added as "url"; `self_id` is this game's own id in the list.
static func others(self_id: String, on := store(), games := load_games()) -> Array:
	var out := []
	for game in games:
		var url := url_for(game, on)
		if str(game.get("id", "")) != self_id and url != "":
			var entry: Dictionary = game.duplicate()
			entry["url"] = url
			out.append(entry)
	return out


## A game's page on `on`, or "" while it is not on that store.
static func url_for(game: Dictionary, on: String) -> String:
	match on:
		"google_play":
			var package := str(game.get("google_play", ""))
			return "" if package == "" else "https://play.google.com/store/apps/details?id=" + package
		"app_store":
			var apple_id := str(game.get("app_store", ""))
			return "" if apple_id == "" else "https://apps.apple.com/app/id" + apple_id
		"steam":
			var app := int(game.get("steam", 0))
			return "" if app == 0 else "https://store.steampowered.com/app/%d/" % app
	return ""


## The Steam client's own link to a game's page, which opens it inside Steam rather than in the browser.
static func steam_client_url(game: Dictionary) -> String:
	return "steam://store/%d" % int(game.get("steam", 0))
