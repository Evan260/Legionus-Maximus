class_name PhoneAchievements
extends RefCounted
## Sends achievements to the phone's own achievement service: Google Play Games through the SlowSundayPhone plugin on
## Android, and Game Center through the SlowSundayGameCenter plugin on an iPhone. A computer, or a build without either
## plugin, sends nothing. The same script is in all four games.

const PLAY_GAMES := "SlowSundayPhone"
const GAME_CENTER := "SlowSundayGameCenter"


## Signs the player in at every start; each plugin asks a player who has turned it down only once.
static func start(services := found()) -> void:
	for service in services.values():
		service.call("sign_in")


## Unlocks the game's achievement `id`. Game Center knows it by the same id as Steam does, after the app's bundle id,
## which its plugin adds; Play Games knows it by its own id in `play_ids`, where a blank one is skipped until the Play
## Console has given it.
static func unlock(id: String, play_ids: Dictionary, services := found()) -> void:
	if services.has(PLAY_GAMES):
		var play_id := str(play_ids.get(id, ""))
		if play_id != "":
			services[PLAY_GAMES].call("unlock_achievement", play_id)
	if services.has(GAME_CENTER):
		services[GAME_CENTER].call("unlock_achievement", id)


## The phone services this build can reach, by singleton name.
static func found() -> Dictionary:
	var out := {}
	for service_name in [PLAY_GAMES, GAME_CENTER]:
		if Engine.has_singleton(service_name):
			out[service_name] = Engine.get_singleton(service_name)
	return out
