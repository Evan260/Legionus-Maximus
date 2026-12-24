extends RefCounted
## A dev log episode and its timeline: when each take of the narration starts and when each word is said, so the edit and
## the staging in devlog_acts.gd find the same moment for a cue.

## Seconds of quiet before the first take, between a take and the gap after it, between a gap and the next take, and
## after the last word.
const LEAD_IN := 0.25
const GAP_LEAD := 0.25
const GAP_TAIL := 0.15
const END_HOLD := 1.9
## Seconds a shot is recorded before the part the edit uses, so the field has settled.
const FROM := 1.0
## Seconds after the last word that the cue "done" falls, where an episode with no closing line opens its end card.
const DONE_GAP := 0.3

## One episode's edit. Times are given as cues: "start", "gap:0" for the pause after the first take, or a take and a
## word, such as "0:Roman#2" for the second "Roman" in the first take. `gaps` are the pauses after each take but the
## last; `pops` are the pictures laid over the shot, each shown from `at` until `until`; `night` darkens the field
## between two cues; `caption_y` moves the captions to that height from a cue; `acts` are the moments the staging acts on.
const DAY_1 := {
	"day": 1,
	"follow": "Follow for day 2",
	"gaps": [0.7, 1.1],
	"shot": "dev_day1",
	"night": ["0:night#2", "end"],
	"caption_y": {"at": "1:So", "y": 142},
	"acts": {"grass": "0:grass", "trees": "0:trees", "roman": "0:Roman", "barbarian": "0:barbarian", "build": "1:builds"},
	"pops": [
		{"kind": "icon", "icon": "fortified_camp", "label": "MARCHING CAMP", "at": "0:fort", "until": "0:single"},
		{"kind": "stamp", "text": "EVERY NIGHT", "at": "0:single", "until": "1:So"},
	],
	"end": "2:Follow",
}
const TESTUDO := {
	"day": 2,
	"follow": "Follow for day 3",
	"gaps": [2.4, 0.8],
	"shot": "dev_testudo",
	"caption_y": {"at": "0:So", "y": 170},
	"acts": {"shoot": "0:of", "raise": "0:testudo", "halt": "0:Then", "drive": "0:checked"},
	"pops": [
		{"kind": "icon", "icon": "testudo", "label": "TESTUDO", "swap": {"at": "0:tortoise", "label": "LATIN FOR TORTOISE"},
			"at": "0:testudo", "until": "0:Then"},
		{"kind": "card", "title": "CASSIUS DIO", "sub": "HISTORIAN, AROUND AD 200", "at": "0:historian", "until": "0:So"},
	],
	"end": "2:Follow",
}
const SOCKS := {
	"day": 3,
	"follow": "Follow for day 4",
	"gaps": [0.5, 1.3],
	"shot": "dev_socks",
	"acts": {"rain": "0:Britannia", "cold": "0:cold", "cart": "1:supply", "socks": "1:socks", "cheer": "1:Morale"},
	"pops": [
		{"kind": "card", "title": "BRITANNIA", "sub": "ROMAN BRITAIN", "at": "0:Britannia", "until": "0:Then"},
		{"kind": "card", "title": "VINDOLANDA TABLET", "sub": "A LETTER, AROUND AD 100", "wood": true,
			"at": "0:letter", "until": "0:socks"},
		{"kind": "icon", "icon": "sock", "label": "SOCKS", "small": true, "x": -116, "at": "0:socks", "until": "1:So"},
		{"kind": "icon", "icon": "march", "label": "SANDALS", "small": true, "x": 0, "at": "0:Two", "until": "1:So"},
		{"kind": "icon", "icon": "underpants", "label": "UNDERPANTS", "small": true, "x": 116, "at": "0:underpants",
			"until": "1:So"},
		{"kind": "word", "text": "MORALE: MAXIMUS", "at": "1:Morale", "until": "2:Follow"},
	],
	"end": "2:Follow",
}
const PIG := {
	"day": 4,
	"follow": "Follow for day 5",
	"gaps": [1.4, 0.9],
	"shot": "dev_pig",
	"acts": {"elephant": "0:elephants", "pig": "0:added#2", "flee": "gap:0"},
	"pops": [
		{"kind": "sprite", "unit": "boar", "label": "PIGS", "at": "0:Pigs", "until": "0:writer"},
		{"kind": "card", "title": "PLINY THE ELDER", "sub": "ROMAN WRITER, AD 77", "at": "0:writer", "until": "0:So"},
		{"kind": "stamp", "text": "SQUEAL!", "at": "gap:0", "until": "1:Close"},
	],
	"end": "2:Follow",
}
const SEASHELLS := {
	"day": 5,
	"follow": "Follow for day 6",
	"gaps": [0.5, 1.0],
	"shot": "dev_seashells",
	"acts": {"neptune": "0:Neptune", "line_up": "0:lined", "shells": "1:seashells"},
	"pops": [
		{"kind": "icon", "icon": "god_neptune", "label": "NEPTUNE", "swap": {"at": "0:god", "label": "GOD OF THE SEA"},
			"at": "0:Neptune", "until": "0:Then"},
		{"kind": "card", "title": "CALIGULA", "sub": "EMPEROR, AD 37 TO 41", "at": "0:Caligula", "until": "0:And"},
		{"kind": "icon", "icon": "shell", "label": "SEASHELLS", "swap": {"at": "0:loot", "label": "SPOILS OF THE SEA"},
			"at": "0:seashells", "until": "1:So"},
		{"kind": "counter", "icon": "shell", "at": "1:seashells", "until": "1:afford", "to_value": 144},
		{"kind": "stamp", "text": "WORTHLESS", "at": "1:afford", "until": "2:Follow"},
	],
	"end": "2:Follow",
}
## Cut by devlog_cuts.gd like a solo developer's "Day 1" short; it ends mid-sentence with no hold, so it loops into its start.
const AAA := {
	"lead_in": 0.1,
	"end_hold": 0.1,
	"gaps": [-0.15, -0.15, 0.05, 1.0, -0.15, -0.15, -0.15],
	"shots": {"dev_aaa_horde": "1:the#2", "dev_aaa_grass": "3:Next", "dev_aaa_ridge": "5:just", "dev_aaa_legion": "7:Nevertheless"},
	"acts": {"horde": "1:and", "jupiter": "2:Jupiter", "soldier": "gap:3", "march": "4:and#2", "look": "4:But",
		"close": "5:So#2"},
	"cuts": [
		{"at": "start", "kind": "grain"},
		{"at": "1:To", "kind": "editor"},
		{"at": "1:the#2", "kind": "shot", "shot": "dev_aaa_horde"},
		{"at": "1:and", "kind": "shot", "shot": "dev_aaa_horde", "punches": ["1:moment"]},
		{"at": "2:Either", "kind": "grain"},
		{"at": "2:may", "kind": "shot", "shot": "dev_aaa_horde"},
		{"at": "3:Next", "kind": "shot", "shot": "dev_aaa_grass"},
		{"at": "3:And", "kind": "sprites", "draw": ["3:drawing", "3:pixel#2"], "pops": ["3:PixelLab", "3:directions"],
			"punches": ["3:PixelLab"]},
		{"at": "gap:3", "kind": "shot", "shot": "dev_aaa_grass"},
		{"at": "4:Just", "kind": "grain"},
		{"at": "4:Since", "kind": "code", "code": "code_march"},
		{"at": "4:let", "kind": "code", "code": "code_fight"},
		{"at": "4:and#2", "kind": "shot", "shot": "dev_aaa_grass"},
		{"at": "4:But", "kind": "shot", "shot": "dev_aaa_grass"},
		{"at": "5:So", "kind": "map", "zoom": ["5:and", "5:Germania"]},
		{"at": "5:just", "kind": "shot", "shot": "dev_aaa_ridge"},
		{"at": "5:So#2", "kind": "shot", "shot": "dev_aaa_ridge"},
		{"at": "6:Huh", "kind": "shot", "shot": "dev_aaa_ridge"},
		{"at": "7:Nevertheless", "kind": "shot", "shot": "dev_aaa_legion", "blur": 1.0, "punches": ["7:interesting"]},
		{"at": "7:Follow", "kind": "grain"},
	],
	"cards": [
		{"layer": "this", "at": "0:This", "until": "0:Roman"},
		{"layer": "day1", "at": "0:day", "until": "0:Roman"},
		{"layer": "roman", "at": "0:Roman", "until": "1:To"},
		{"layer": "army", "at": "0:army", "until": "1:To"},
		{"layer": "game", "at": "0:game", "until": "1:To"},
		{"layer": "either", "at": "2:Either", "until": "2:may"},
		{"layer": "way", "at": "2:way", "until": "2:may"},
		{"layer": "just", "at": "4:Just", "until": "4:Since"},
		{"layer": "like", "at": "4:like", "until": "4:Since"},
		{"layer": "a", "at": "4:a", "until": "4:Since"},
		{"layer": "pro", "at": "4:pro", "until": "4:Since"},
		{"layer": "germania_ring", "at": "5:Germania", "until": "5:just"},
		{"layer": "to", "at": "6:to", "until": "7:Nevertheless"},
		{"layer": "make", "at": "6:make", "until": "7:Nevertheless"},
		{"layer": "interesting", "at": "7:interesting", "until": "7:Follow"},
		{"layer": "ideas", "at": "7:ideas", "until": "7:Follow"},
		{"layer": "ideas_arrow_1", "at": "7:ideas", "until": "7:Follow", "after": 0.15},
		{"layer": "ideas_arrow_2", "at": "7:ideas", "until": "7:Follow", "after": 0.35},
		{"layer": "ideas_arrow_3", "at": "7:ideas", "until": "7:Follow", "after": 0.55},
		{"layer": "handle", "at": "7:Follow", "until": "end"},
		{"layer": "handle_red", "at": "7:Follow", "until": "end"},
		{"layer": "follow", "at": "7:see", "until": "end"},
		{"layer": "more", "at": "7:what", "until": "end"},
		{"layer": "follow_arrow", "at": "7:build", "until": "end"},
	],
	"counter": {"at": "1:time", "from": "1:ticking", "to": "1:screen", "red": "1:eleven", "until": "2:Either"},
	"sounds": [{"at": "2:potato", "name": "thunder_1", "db": 0.0}, {"at": "2:potato", "name": "slam_1", "db": -3.0}],
	"flash": "2:potato",
}
## An ad told as a fact about the pilum, cut between a close and a wide shot of hooked pila thrown at a charging band;
## it has no day and no web plate, its captions are larger, and its end card opens just after the last word.
const PILUM := {
	"follow": "slowsundaygames.com",
	"plate": false,
	"caption_size": 32,
	"lead_in": 0.1,
	"end_hold": 2.4,
	"sound_db": -9.0,
	"gaps": [-0.15, -0.15, 0.0, -0.05],
	# Each scene opens just before a volley; the legion raises its testudo from 5 to 9.5 seconds into both recordings.
	"scenes": [
		{"at": "start", "shot": "fact_close", "from": 0.4},
		{"at": "0:It", "shot": "fact_wide", "from": 1.0},
		{"at": "0:but", "shot": "fact_close", "from": 2.3},
		{"at": "1:The", "shot": "fact_wide", "from": 2.8},
		{"at": "1:When", "shot": "fact_close", "from": 10.6},
		{"at": "1:and#2", "shot": "fact_wide", "from": 9.5},
		{"at": "2:Now", "shot": "fact_close", "from": 12.6},
		{"at": "2:And", "shot": "fact_wide", "from": 10.6},
		{"at": "2:So", "shot": "fact_close", "from": 14.6},
		{"at": "3:Julius", "shot": "fact_wide", "from": 12.8},
		{"at": "3:wrote", "shot": "fact_close", "from": 17.6},
		{"at": "4:So", "shot": "fact_wide", "from": 15.0},
		{"at": "4:pins", "shot": "fact_close", "from": 20.6},
	],
	"pops": [
		{"kind": "icon", "icon": "hooked_pila", "label": "PILUM", "plate": true, "swap": {"at": "0:ordinary", "label": "ROMAN THROWING SPEAR"},
			"at": "0:pilum", "until": "0:but"},
		{"kind": "icon", "icon": "hooked_pila", "label": "LONG IRON NECK", "plate": true, "at": "1:neck", "until": "1:When"},
		{"kind": "stamp", "text": "BENDS!", "at": "1:bends", "until": "2:Now"},
		{"kind": "stamp", "text": "NO COVER", "at": "2:no", "until": "3:Julius"},
		{"kind": "card", "title": "JULIUS CAESAR", "sub": "ROMAN GENERAL, 100 TO 44 BC", "at": "3:Julius", "until": "4:So"},
		{"kind": "stamp", "text": "PINNED!", "at": "4:pins", "until": "done"},
	],
	"end": "done",
}
const EPISODES := {"day_1": DAY_1, "testudo": TESTUDO, "socks": SOCKS, "pig": PIG, "seashells": SEASHELLS, "aaa": AAA, "pilum": PILUM}

var ep: Dictionary
## Each take's words, with their times in the take.
var words: Array = []
var take_start: Array[float] = []
var gap_start: Array[float] = []
var total := 0.0
var _cues := {}


func _init(name: String, voice_dir: String) -> void:
	ep = EPISODES[name]
	while FileAccess.file_exists(voice_dir.path_join("take_%d.json" % words.size())):
		words.append(JSON.parse_string(FileAccess.get_file_as_string(voice_dir.path_join("take_%d.json" % words.size()))))
	var at := float(ep.get("lead_in", LEAD_IN))
	for i in words.size():
		take_start.append(at)
		var end := at + float(words[i][-1]["end"])
		if i < words.size() - 1:
			gap_start.append(end + GAP_LEAD)
			at = gap_start[-1] + float(ep["gaps"][i]) + GAP_TAIL
		else:
			total = end + float(ep.get("end_hold", END_HOLD))


## When a cue falls, in seconds into the video.
func cue(c: String) -> float:
	if not _cues.has(c):
		_cues[c] = _find(c)
	return _cues[c]


## When one of the episode's acts falls, in seconds into the video.
func act(name: String) -> float:
	return cue(String(ep["acts"][name]))


## The second of the video a shot's recording starts at, after its FROM seconds of settling.
func shot_start(shot: String) -> float:
	return cue(String(ep["shots"][shot])) if ep.has("shots") else 0.0


func _find(c: String) -> float:
	if c == "start":
		return 0.0
	if c == "end":
		return total + 1.0
	if c == "done":
		return take_start[-1] + float(words[-1][-1]["end"]) + DONE_GAP
	if c.begins_with("gap:"):
		return gap_start[int(c.trim_prefix("gap:"))]
	var take := int(c.get_slice(":", 0))
	var word := c.get_slice(":", 1)
	var nth := int(word.get_slice("#", 1)) if word.contains("#") else 1
	word = word.get_slice("#", 0).to_lower()
	for w in words[take]:
		if bare(String(w["text"])).to_lower() == word:
			nth -= 1
			if nth == 0:
				return take_start[take] + float(w["start"])
	push_error("devlog: no cue %s" % c)
	return 0.0


static func bare(text: String) -> String:
	return text.rstrip(".,!?:")
