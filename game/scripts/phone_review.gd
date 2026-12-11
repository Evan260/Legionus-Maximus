class_name PhoneReview
extends RefCounted
## Asks Google Play to show its rating card, through the SlowSundayPhone plugin, at the happy moments a game names. Each
## moment asks once per player, so nobody is asked twice for the same thing, and Play itself decides whether the card
## shows and limits how often. A computer, an iPhone or a build without the plugin asks nothing. The same script is in
## all four games.

const PLAY := "SlowSundayPhone"

## The plugin, or a stand-in the tests put in; null where there is no plugin.
static var phone: Object = Engine.get_singleton(PLAY) if Engine.has_singleton(PLAY) else null
## The file that keeps the moments already asked at; the tests point it at a file of their own.
static var path := "user://review.cfg"


## Asks for a rating at `moment` unless this player was asked there before; true when Play was asked.
static func ask(moment: String) -> bool:
	if phone == null:
		return false
	var asked := ConfigFile.new()
	asked.load(path)
	if asked.get_value("asked", moment, false):
		return false
	asked.set_value("asked", moment, true)
	asked.save(path)
	phone.call("ask_for_review")
	return true
