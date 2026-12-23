extends "res://tools/trailer/edit.gd"
## The chat legion short's edit: the shorts' own edit, with its text, end card and music, given this short's cut. The
## commander stands alone, chat's names join the legion one by one, the horde closes in on the track's return, and the
## end card asks chat to type !join.

const CHAT_LEGION := [
	{"shot": "chat_legion", "from": 1.0, "beats": 3, "caption": "YOUR\nTWITCH CHAT"},
	{"shot": "chat_legion", "follows": true, "beats": 2, "caption": "YOUR\nTWITCH CHAT", "sub": "JOINS YOUR\nLEGION"},
	{"shot": "chat_legion", "follows": true, "beats": 14, "caption": "EVERY !JOIN\nIS A SOLDIER", "counter": "{men} JOINED"},
	# The wide shot is the same staging drawn at the field's own size, cut in where the close one leaves off.
	{"shot": "chat_legion_wide", "from": 12.1, "beats": 9, "caption": "NOW PROTECT\nYOUR CHAT"},
	{"end": "endcard", "from": 1.0, "beats": 9, "stack_y": 290.0, "caption": "TYPE !JOIN"},
]


func _init() -> void:
	_cut = {"edit": CHAT_LEGION, "music": [[0, 0], [19, 279], [28, 475]], "stings": [[19, "boom_1", -3.0], [28, "horn_1", -5.0]],
		"line": "slowsundaygames.com", "badges": false, "tall": true}
