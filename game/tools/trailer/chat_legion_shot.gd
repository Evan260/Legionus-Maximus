extends Node
## The chat legion short's shot. tools/trailer/make_chat_legion.py runs this scene in place of the game's own, with the
## shot's look flags after --, so the game starts as any look does and shots.gd stages it as a trailer shot. On top of
## that the commander stands alone, a hundred made-up chat names join the legion one by one through Sim.enlist, each
## bringing a soldier, and then the great horde closes in from every side. The names are drawn over the soldiers by
## chat_legion_hud.gd.

const DISPLAY := "res://scenes/display.tscn"
## When the first and the last name join, in seconds of the recording; the gaps shrink as chat piles in.
const FIRST_JOIN := 4.0
const LAST_JOIN := 11.4
const JOIN_CURVE := 2.0
## A just-joined name shows in gold for this long.
const FRESH := 2.0
## How far outside the legion a new soldier comes in from, in game pixels, so he runs in under his name.
const ARRIVE := 30.0
## When the horde is laid round the legion, the gap between its barbarians, the open ground left round the commander
## and how far it reaches past the edges of the view, in game pixels, and how many walk in each frame to replace the fallen.
const HORDE_AT := 11.85
const HORDE_STEP := 26.0
const HORDE_CLEAR := 135.0
const HORDE_BEYOND := Vector2(60.0, 50.0)
const HORDE_INFLOW := 8
## Every name is made up for the short; none is a real streamer's.
const NAMES := [
	"CaesarSalad42", "TogaTuesday", "PilumPete", "GladiusGus", "AqueductAndy", "SPQR_Steve", "ColosseumCat",
	"VeniVidiVibe", "ScutumSam", "CenturionCarl", "OptioOllie", "LurkingLegate", "MarsBarMarcus", "JupiterJen",
	"VestaVibes", "AugustusAl", "TribuneTom", "HadrianWall_7", "ForumFrank", "PraetorPaul", "LatinLarry",
	"BathhouseBob", "OliveOilOtto", "SandalSeason", "GarumGourmet", "CohortCody", "ManipleMax", "TestudoTina",
	"BallistaBen", "OnagerOlivia", "AquilaAmy", "LegionLurker", "SenatorSnack", "DacianDan", "GaulGal",
	"ChariotChuck", "PompeiiPam", "VesuviusVal", "RubiconRick", "IdesOfMarco", "EtTuBrute99", "SesterceSue",
	"DenariusDave", "TriumphTim", "LaurelLiam", "ConsulConnor", "AmphoraAnn", "MosaicMolly", "ViaAppiaVic",
	"TiberTess", "RomulusRay", "RemusRhett", "SabineSally", "FalxFred", "DracoDina", "LegateLena", "SagittaSid",
	"HastaHank", "PalisadePat", "FossaFiona", "CastraCasey", "SignumSandy", "CornicenCole", "VexillumVera",
	"MiliaMiles", "QuaestorQuinn", "AedileAdam", "LictorLeo", "FascesFinn", "TogaTom_TV", "xX_Pilum_Xx",
	"lurk_maximus", "SirMarchALot", "OneMoreMarch", "JustOneRun", "GGLegion", "chat_centurion", "HoldTheLine99",
	"ShieldsUpPls", "RaiseTestudo", "BringElitesNow", "NotABarbarian", "SecretlyAGaul", "BritanniaBea",
	"HispaniaHal", "ParthiaPhil", "SarmatiaSol", "GermaniaGreg", "AegyptusAva", "NileNate", "SphinxSpencer",
	"ObeliskOwen", "PapyrusPip", "PalmTreePaz", "KurganKai", "WheatFieldWes", "BerserkBert", "LegioLuna",
	"ArcherArlo", "MedicusMia",
]
const MIX := ["legionary", "legionary", "archer"]

var main: Node
var _clock := 0.0
var _joined := 0
var _horde_size := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Runs after main.gd and shots.gd each frame, so a soldier added here is placed and drawn in the same frame.
	process_priority = 20
	_rng.seed = 7
	var display: Node = load(DISPLAY).instantiate()
	add_child(display)
	main = display.get_node("Game/Main")
	var hud: Node2D = main.hud
	hud.set_script(load("res://tools/trailer/chat_legion_hud.gd"))
	hud.main = main
	hud.ui = main.ui
	var sim: Sim = main.sim
	sim.b.chat.fresh_seconds = FRESH
	# Only the staged horde fights, so the commander stands alone until chat joins.
	sim.horde.next_band = 1e9
	sim.horde.spawn_acc = -1e9
	sim.terrain.clear()
	# The run's own first soldiers are sent away, so every man in the legion is one chat brought.
	sim.soldiers.clear()


func _process(dt: float) -> void:
	_clock += dt
	var sim: Sim = main.sim
	if sim == null:
		return
	while _joined < NAMES.size() and _clock >= _join_time(_joined):
		sim.enlist(NAMES[_joined])
		sim.add_soldier(MIX[_joined % MIX.size()])
		_arrive(sim, sim.soldiers[-1])
		_joined += 1
	if _horde_size == 0 and _clock >= HORDE_AT:
		_horde(sim)
	elif _horde_size > 0:
		_top_up(sim)


## Stands a new soldier just outside the legion, on a side of his own, to run in to his place.
func _arrive(sim: Sim, u: Dictionary) -> void:
	var c: Vector2 = sim.commander.pos
	var reach := 0.0
	for s in sim.soldiers:
		reach = maxf(reach, (s.target - c).length())
	u.pos = c + Vector2.from_angle(_rng.randf() * TAU) * (reach + ARRIVE)


## The second the nth name joins: slow at first, so the first names can be read, then faster as the chat piles in.
func _join_time(n: int) -> float:
	return FIRST_JOIN + (LAST_JOIN - FIRST_JOIN) * pow(float(n) / (NAMES.size() - 1), 1.0 / JOIN_CURVE)


## Fills the field round the legion with barbarians a pace apart, out to just past the edges of the view.
func _horde(sim: Sim) -> void:
	var c := _middle(sim)
	var reach := _reach()
	var x := -reach.x
	while x <= reach.x:
		var y := -reach.y
		while y <= reach.y:
			var at := Vector2(x, y) + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * HORDE_STEP
			if (c + at).distance_to(sim.commander.pos) > HORDE_CLEAR and _rng.randf() > 0.12:
				_spawn(sim, c + at)
			y += HORDE_STEP
		x += HORDE_STEP
	_horde_size = sim.horde.e_pos.size()


## Brings fresh barbarians in from just beyond the edges of the view as others fall, so the horde never thins out.
func _top_up(sim: Sim) -> void:
	var c := _middle(sim)
	for k in mini(HORDE_INFLOW, _horde_size - sim.horde.e_pos.size()):
		var edge := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		edge = edge / maxf(absf(edge.x), absf(edge.y))
		_spawn(sim, c + edge * _reach())


## The middle of the view on the field: the commander, moved by --aim as shots.gd moves the view.
func _middle(sim: Sim) -> Vector2:
	var aim := str(main.args.get("aim", "0,0")).split(",")
	return sim.commander.pos + Vector2(float(aim[0]), float(aim[1]))


## How far the horde reaches from the middle of the view: just past its edges, on a field --zoom may draw larger.
func _reach() -> Vector2:
	return get_viewport().get_visible_rect().size / 2.0 / float(main.args.get("zoom", "1")) + HORDE_BEYOND


func _spawn(sim: Sim, at: Vector2) -> void:
	var kinds: Array = sim.horde.ordinary
	sim.horde.spawn(kinds[_rng.randi() % kinds.size()], at)
