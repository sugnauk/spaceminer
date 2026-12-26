extends "res://src/onfoot/duels/fighter.gd"
## Forgemistress Ada Kell, in the foundry of Old Thunder (stations/dock_raid.gd
## puts the fight there; onfoot/duel.gd runs it). She has no quarrel with you:
## behind her is a wall with four hundred names on it, and she wants them found.
## Four tons of loader suit: a press hammer on the right, a claw on the left.
## She pulls the drop hammers down on their plates; then the ladle runs down
## its rail and pours; last, the furnace doors go up and she comes at you head
## down. Her suit runs hot: get her to run into one of the water towers and
## the whole of it seizes. Beaten, the suit kneels, and she climbs out.
## Models: art/voxel/pipeline/boss_kell.py.

const HP := 9500.0
const HARD := 1.5
const WIDE := 17.0
const BODY := 11.0
const REACH := 78.0
const SPEED := 60.0
const CRACKED := "quenched"

const SPEC := {"n": "vx_kell_", "hip": 4.4, "thigh": 11.0, "shin": 11.0, "ankle": 2.2, "waist": 3.4, "shoulder": Vector3(-0.5, 12.0, 13.6), "arm": 10.5, "fore": 13.0,
	"neck": Vector3(3.6, 0, 9.6), "sock": 7.0, "pad": Vector3(0, -2.4, 6.0), "fork": -5.0,
	"thick": {"arm": 4.4, "fore": 5.4, "thigh": 4.8, "shin": 5.4}, "long": {"arm": 10.5, "fore": 11.5, "thigh": 11.0, "shin": 11.0}}

const POSES := {
	"rest": {"z": 21.6, "lean": 0.04, "rh": Vector3(9, 17, 24), "hd": Vector3(0.8, 0.1, -0.58), "lh": Vector3(9, -16, 20), "gd": Vector3(0.8, 0.2, -0.6), "wide": 7.4, "step": 1.0},
	"stalk": {"z": 19.4, "lean": 0.14, "turn": -0.12, "rh": Vector3(8, 16, 24), "hd": Vector3(0.6, 0.1, 0.8), "lh": Vector3(14, -12, 26), "gd": Vector3(1, 0.15, 0.0), "wide": 8.0, "step": -4.0},
	# the hammer, flat, right to left
	"swing_back": {"z": 18.6, "lean": 0.10, "turn": 1.0, "side": 0.1, "rh": Vector3(-9, 20, 29), "hd": Vector3(-0.6, 0.75, 0.25), "lh": Vector3(14, -8, 26), "gd": Vector3(0.9, 0.3, 0.2), "wide": 8.4, "step": 7.0},
	"swing_hit": {"z": 16.4, "fwd": 4.0, "lean": 0.34, "turn": -0.15, "rh": Vector3(20, 6, 19), "hd": Vector3(1, 0, -0.06), "lh": Vector3(-4, -17, 25), "gd": Vector3(0.2, -0.8, 0.4), "wide": 8.4, "step": 9.0},
	"swing_thru": {"z": 17.4, "fwd": 3.0, "lean": 0.24, "turn": -1.05, "rh": Vector3(10, -12, 19), "hd": Vector3(0.0, -1, 0.05), "lh": Vector3(-8, -16, 26), "gd": Vector3(-0.2, -0.8, 0.5), "wide": 8.4, "step": 7.0},
	# over her head, and she lets you wait for it
	"slam_up": {"z": 21.8, "lean": -0.20, "nod": 0.12, "turn": 0.2, "rh": Vector3(-1, 10, 48), "hd": Vector3(-0.5, -0.05, 0.85), "lh": Vector3(12, -12, 32), "gd": Vector3(0.7, 0.1, 0.7), "wide": 8.0, "step": 4.0},
	"slam": {"z": 13.4, "fwd": 6.0, "lean": 0.62, "turn": -0.2, "nod": -0.2, "rh": Vector3(22, 5, 11), "hd": Vector3(0.93, 0, -0.36), "lh": Vector3(6, -17, 18), "gd": Vector3(0.6, -0.5, -0.6), "wide": 9.0, "step": 9.0},
	# the claw: short, and quicker than it looks
	"claw_back": {"z": 18.4, "lean": 0.08, "turn": -0.85, "rh": Vector3(12, 12, 25), "hd": Vector3(0.5, 0.1, 0.85), "lh": Vector3(-8, -17, 28), "gd": Vector3(0.95, 0.1, 0.1), "wide": 8.2, "step": -6.0, "open": 1.0},
	"claw_out": {"z": 16.6, "fwd": 5.0, "lean": 0.34, "turn": 0.6, "rh": Vector3(-6, 18, 24), "hd": Vector3(0.0, 0.7, 0.7), "lh": Vector3(25, -2, 24), "gd": Vector3(1, 0, -0.05), "wide": 8.2, "step": -9.0},
	# an ingot out of the mould, and over the top
	"scoop": {"z": 14.4, "fwd": 2.0, "lean": 0.48, "turn": 0.3, "rh": Vector3(-2, 18, 24), "hd": Vector3(0.2, 0.5, 0.85), "lh": Vector3(18, -8, 9), "gd": Vector3(0.5, 0, -0.9), "wide": 9.0, "step": -4.0, "open": 1.0},
	"wind": {"z": 20.4, "lean": -0.22, "turn": -0.7, "rh": Vector3(12, 14, 24), "hd": Vector3(0.7, 0.1, 0.7), "lh": Vector3(-8, -13, 45), "gd": Vector3(-0.4, -0.1, 0.9), "wide": 8.4, "step": -7.0},
	"lob": {"z": 17.4, "fwd": 4.0, "lean": 0.36, "turn": 0.45, "rh": Vector3(-6, 17, 25), "hd": Vector3(0.1, 0.6, 0.8), "lh": Vector3(22, -7, 33), "gd": Vector3(0.95, 0, 0.1), "wide": 8.4, "step": -9.0, "open": 1.0},
	# the chain that lets the drop hammers go
	"reach": {"z": 21.8, "lean": -0.10, "turn": -0.1, "nod": -0.15, "rh": Vector3(8, 17, 20), "hd": Vector3(0.55, 0.2, -0.7), "lh": Vector3(9, -10, 51), "gd": Vector3(0.1, 0, 1), "wide": 8.0, "step": 0.0, "open": 1.0},
	"pull": {"z": 16.4, "lean": 0.26, "turn": 0.2, "rh": Vector3(6, 18, 18), "hd": Vector3(0.55, 0.2, -0.7), "lh": Vector3(15, -10, 26), "gd": Vector3(0.1, 0, 1), "wide": 9.0, "step": 0.0},
	# "Pour!": the hammer says where
	"call": {"z": 20.6, "lean": -0.08, "turn": 0.4, "rh": Vector3(9, 13, 44), "hd": Vector3(0.35, 0.1, 0.92), "lh": Vector3(13, -14, 25), "gd": Vector3(1, 0, 0), "wide": 8.4, "step": 3.0},
	"point": {"z": 18.4, "fwd": 2.0, "lean": 0.20, "turn": -0.4, "rh": Vector3(21, 7, 31), "hd": Vector3(1, 0, 0.08), "lh": Vector3(4, -17, 24), "gd": Vector3(0.7, -0.4, 0.2), "wide": 8.6, "step": 6.0},
	# head down, the yoke first
	"lower": {"z": 16.4, "fwd": -4.0, "lean": 0.42, "nod": -0.25, "rh": Vector3(-6, 18, 21), "hd": Vector3(-0.6, 0.4, 0.6), "lh": Vector3(12, -14, 19), "gd": Vector3(0.95, 0.2, 0.1), "wide": 8.4, "step": -9.0},
	"barge": {"z": 16.0, "fwd": 6.0, "lean": 0.66, "nod": -0.35, "rh": Vector3(-8, 18, 26), "hd": Vector3(-0.8, 0.3, 0.45), "lh": Vector3(18, -9, 24), "gd": Vector3(1, 0.2, 0.0), "wide": 7.2, "step": 7.0},
	"skid": {"z": 14.6, "fwd": -3.0, "lean": -0.12, "side": 0.12, "rh": Vector3(8, 19, 17), "hd": Vector3(0.6, 0.4, -0.7), "lh": Vector3(12, -17, 16), "gd": Vector3(0.7, -0.3, -0.7), "wide": 9.6, "step": 6.0},
	# what it costs her
	"vent": {"z": 15.4, "lean": 0.44, "nod": -0.1, "rh": Vector3(12, 16, 13), "hd": Vector3(0.6, 0.1, -0.8), "lh": Vector3(13, -15, 14), "gd": Vector3(0.6, 0, -0.8), "wide": 9.0, "step": 3.0},
	"stuck": {"z": 13.6, "fwd": 5.0, "lean": 0.62, "nod": -0.15, "rh": Vector3(21, 5, 11), "hd": Vector3(0.93, 0, -0.36), "lh": Vector3(17, -7, 16), "gd": Vector3(0.8, 0.5, -0.3), "wide": 9.0, "step": 8.0},
	"stun": {"z": 14.0, "lean": -0.18, "side": -0.24, "nod": 0.25, "rh": Vector3(2, 20, 13), "hd": Vector3(0.4, 0.6, -0.7), "lh": Vector3(8, -17, 18), "gd": Vector3(0.5, -0.4, -0.7), "wide": 9.4, "step": 5.0},
	"rage": {"z": 21.8, "lean": -0.22, "nod": 0.05, "rh": Vector3(2, 19, 43), "hd": Vector3(0.1, 0.3, 1), "lh": Vector3(6, -19, 40), "gd": Vector3(0.3, -0.4, 0.9), "wide": 9.0, "step": 0.0, "open": 1.0},
	"kneel": {"z": 9.6, "lean": 0.30, "rh": Vector3(14, 14, 7), "hd": Vector3(0.75, 0.3, -0.3), "lh": Vector3(14, -14, 6), "gd": Vector3(0.8, -0.1, -0.5), "wide": 7.6, "step": 7.0, "open": 1.0},
	"knees": {"z": 9.6, "lean": 0.30, "rh": Vector3(14, 14, 7), "hd": Vector3(0.75, 0.3, -0.3), "lh": Vector3(14, -14, 6), "gd": Vector3(0.8, -0.1, -0.5), "wide": 7.6, "step": 7.0},
	"dead": {"z": 9.6, "lean": 0.30, "rh": Vector3(14, 14, 7), "hd": Vector3(0.75, 0.3, -0.3), "lh": Vector3(14, -14, 6), "gd": Vector3(0.8, -0.1, -0.5), "wide": 7.6, "step": 7.0},
}

const MOVES := {
	"swing": {"t": 1.87, "link": 1.42, "cue": "kell_servo", "track": 0.78, "rate": 3.6, "go": [0.83, 1.07, 60.0],
		"keys": [[0.70, "swing_back", "out"], [0.99, "swing_back", ""], [1.11, "swing_hit", "in"], [1.25, "swing_thru", "out"], [1.49, "swing_thru", ""], [1.87, "stalk", ""]],
		"hits": [{"at": 1.05, "to": 1.17, "k": "arc", "r": 80.0, "a": [-1.4, 1.4], "dmg": 40.0, "push": 110.0}], "do": [[0.99, "whoosh"]]},
	# the claw, on the way back from it: no time to stand there
	"claw": {"t": 1.45, "link": 1.20, "cue": "kell_claw", "track": 0.59, "rate": 5.0, "go": [0.68, 0.88, 70.0],
		"keys": [[0.61, "claw_back", "out"], [0.80, "claw_back", ""], [0.92, "claw_out", "in"], [1.10, "claw_out", ""], [1.45, "stalk", ""]],
		"hits": [{"at": 0.86, "to": 0.98, "k": "arc", "r": 80.0, "a": [-0.42, 0.42], "dmg": 32.0, "push": 90.0}], "do": [[0.90, "snap"]]},
	# held far too long
	"slam": {"held": 1, "t": 2.36, "cue": "kell_servo", "track": 1.28, "rate": 2.8, "go": [1.37, 1.57, 66.0],
		"keys": [[0.61, "slam_up", "out"], [1.44, "slam_up", ""], [1.60, "slam", "in"], [2.06, "slam", ""], [2.36, "stuck", ""]],
		"hits": [{"at": 1.55, "to": 1.68, "k": "disc", "d": 50.0, "r": 40.0, "dmg": 54.0, "push": 130.0}], "do": [[1.46, "whoosh"], [1.60, "hit"]]},
	"toss": {"t": 2.70, "link": 2.35, "cue": "kell_claw", "track": 2.0, "rate": 3.0,
		"keys": [[0.30, "scoop", "out"], [0.58, "wind", ""], [0.72, "lob", "in"], [0.96, "scoop", ""], [1.22, "wind", ""], [1.36, "lob", "in"], [1.60, "scoop", ""], [1.86, "wind", ""], [2.00, "lob", "in"], [2.70, "vent", ""]],
		"hits": [], "do": [[0.70, "throw"], [1.34, "throw"], [1.98, "throw"]]},
	# she lets the drop hammers go, one plate after another
	"stamps": {"t": 2.70, "link": 2.20, "cue": "kell_chain", "track": 0.40, "rate": 3.0,
		"keys": [[0.40, "reach", "out"], [0.62, "reach", ""], [0.76, "pull", "in"], [1.80, "pull", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.70, "drop"]]},
	# second phase: the ladle runs down its rail and pours a line across the shop
	"pour": {"t": 3.40, "link": 2.70, "cue": "kell_horn", "track": 0.50, "rate": 3.0,
		"keys": [[0.40, "call", "out"], [0.90, "call", ""], [1.04, "point", "in"], [2.40, "point", ""], [3.40, "vent", ""]],
		"hits": [], "do": [[0.40, "ladle"]]},
	# last: every furnace door up
	"doors": {"t": 3.10, "link": 2.50, "cue": "kell_horn", "track": 0.50, "rate": 3.0,
		"keys": [[0.40, "reach", "out"], [0.66, "reach", ""], [0.80, "pull", "in"], [1.10, "call", "out"], [2.30, "call", ""], [3.10, "stalk", ""]],
		"hits": [], "do": [[0.74, "mouths"]]},
	# and the whole four tons of it, in a straight line
	"barge": {"t": 2.09, "link": 1.79, "cue": "kell_steam", "track": 0.98, "rate": 3.4,
		"keys": [[0.48, "lower", "out"], [1.19, "lower", ""], [1.29, "barge", "in"], [1.41, "barge", ""], [1.65, "skid", "out"], [2.09, "stalk", ""]],
		"hits": [], "do": [[0.60, "rev"], [1.25, "charge"]]},
}

const SEQS := [
	[
		{"k": "swing", "moves": ["swing", "claw"], "end": "vent", "far": 150.0},
		{"k": "slam", "moves": ["swing", "slam"], "end": "stuck", "far": 160.0},
		{"k": "late", "moves": ["claw", "slam"], "end": "stuck", "far": 150.0},
		{"k": "toss", "moves": ["toss"], "end": "vent", "near": 80.0},
		{"k": "stamps", "moves": ["stamps", "swing"], "end": "vent"},
		{"k": "barge", "moves": ["barge"], "end": "vent", "near": 90.0, "reach": true},
	],
	[
		{"k": "pour", "moves": ["pour", "swing"], "end": "vent"},
		{"k": "swing", "moves": ["swing", "claw", "slam"], "end": "stuck", "far": 150.0},
		{"k": "late", "moves": ["swing", "stamps"], "end": "vent", "far": 150.0},
		{"k": "barge", "moves": ["barge"], "end": "vent", "near": 90.0, "reach": true},
		{"k": "stamps", "moves": ["stamps", "slam"], "end": "stuck"},
		{"k": "toss", "moves": ["toss", "claw"], "end": "vent", "near": 80.0},
	],
	[
		{"k": "barge", "moves": ["barge", "barge"], "end": "vent", "near": 70.0, "reach": true},
		{"k": "doors", "moves": ["doors", "slam"], "end": "stuck"},
		{"k": "swing", "moves": ["claw", "swing", "slam"], "end": "stuck", "far": 150.0},
		{"k": "pour", "moves": ["pour", "barge"], "end": "vent"},
		{"k": "stamps", "moves": ["stamps", "claw", "swing"], "end": "vent"},
	],
]

const OPENS := {
	"vent": {"t": 3.5, "spot": "any", "pose": "vent"},          # the furnace on her back blows off steam
	"stuck": {"t": 3.5, "spot": "any", "pose": "stuck"},        # the hammer is in the floor
	"dent": {"t": 5.0, "spot": "any", "pose": "stun"},          # four tons, and something that didn't move
	"quenched": {"t": 5.0, "spot": "any", "pose": "stun"},      # cold water on hot iron: nothing in the suit will turn
	"skid": {"t": 3.5, "spot": "back", "pose": "skid"},         # past you, her back to you, and she has to turn it all round
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"claw": ["claw"], "yoke": ["hammer"], "vent_l": ["vent_l"], "vent_r": ["vent_r"], "stagger": ["torso"]}      # which of its parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "claw", "hp": 0.05, "in": CLAW_IN, "open": OPEN_ALL}, {"k": "yoke", "hp": 0.05, "in": YOKE_IN, "open": OPEN_ALL}],
	[{"k": "vent_l", "size": 10.0, "hp": 0.05, "in": BACK_IN, "open": OPEN_ALL}, {"k": "vent_r", "size": 10.0, "hp": 0.05, "in": BACK_IN, "open": OPEN_ALL}],
	[{"k": "yoke", "hp": 0.04, "in": YOKE_IN, "open": OPEN_ALL}, {"k": "vent_l", "size": 10.0, "hp": 0.04, "in": BACK_IN, "open": OPEN_ALL}, {"k": "vent_r", "size": 10.0, "hp": 0.04, "in": BACK_IN, "open": OPEN_ALL}],
]
const OPEN_ALL := ["vent", "stuck", "dent", "quenched", "skid"]
const CLAW_IN := {"claw": [0.3, 9.0], "toss": [0.2, 9.0]}
const YOKE_IN := {"swing": [0.35, 9.0], "slam": [0.35, 9.0], "pour": [0.4, 9.0]}
const BACK_IN := {"stamps": [0.3, 9.0], "pour": [0.3, 9.0], "doors": [0.3, 9.0], "toss": [0.3, 9.0], "swing": [0.35, 9.0], "slam": [0.35, 9.0]}
const FALLS := ["stamp", "ingot"]
const AGAIN := ["You're back. Good. Nothing's any use after one heat.", "Third time in the fire. Now we see what you're made of."]
const SAY := ["", ""]             # the chapter's own lines (turned())
const EMBER := Color(1.0, 0.56, 0.20)
const STEAM := Color(0.86, 0.94, 1.0)
const RUSH := 330.0
const RUSH_FAR := 470.0
const RUSH_DMG := 50.0
const STAMP_R := 34.0
const STAMP_T := 1.0
const STAMP_GAP := 0.26
const STAMP_DMG := 50.0
const POUR_W := 24.0
const POUR_T := 1.05
const JET_W := 25.0
const JET_T := 1.05
const JET_ON := 0.9              # s a furnace goes on burning down its lane
const THROW_T := 0.85

# of the arena: where things stand
const BEDS := [Vector2(0.20, 0.56), Vector2(0.38, 0.32), Vector2(0.50, 0.74), Vector2(0.64, 0.34), Vector2(0.80, 0.60)]
const TOWERS := [Vector2(0.06, 0.32), Vector2(0.10, 0.88), Vector2(0.94, 0.16), Vector2(0.92, 0.90)]
const MOULDS := [Vector2(0.33, 0.62), Vector2(0.50, 0.44), Vector2(0.67, 0.68)]
const MOUTHS := [0.17, 0.335, 0.665, 0.83]        # the furnaces, along the back wall

var beds: Array = []             # {p, t: s since it came down}
var mouths: Array = []           # {p, open: 0..1, on: s it burns yet}
var thrown: Array = []           # {a, b, t, T}
var ladle := {}                  # {x, to, t, k: 0 runs, 1 pours}
var jet_cd := 0.0
var steam := 0.0                 # s of cloud left where a tower went
var steam_at := Vector2.ZERO
var after := ""                  # once it is over: "kneel" in it, "out" of it

func _init(duel):
	super(duel)
	gate = "vx_kell_gate"
	col = Color("#ffb27a")
	glow_ = Color(1.0, 0.62, 0.26)
	lamp = 0.5
	stride = 0.30
	hop = 8.0

func at_(f: Vector2) -> Vector2:
	return (d.box as Rect2).position + (d.box as Rect2).size * f

func setup() -> Vector2:
	decals.append(["vx_kell_floor", at_(Vector2(0.5, 0.56)), 0.0])
	for f in BEDS:
		beds.append({"p": at_(f), "t": 9.0})
		decals.append(["vx_kell_stamp_bed", at_(f), 0.0])
	for x in MOUTHS:
		mouths.append({"p": at_(Vector2(x, 0.0)) + Vector2(0, 10), "open": 0.0, "on": 0.0})
	var wall := at_(Vector2(0.5, 0.0)) + Vector2(0, 8)
	stand.append(["vx_kell_names", wall, PI])
	s.solids.append(Rect2(wall - Vector2(60, 12), Vector2(120, 20)))
	for m in mouths:
		s.solids.append(Rect2((m.p as Vector2) - Vector2(42, 18), Vector2(84, 26)))
	for f in MOULDS:
		block(at_(f), Vector2(58, 20), "vx_kell_mould", "vx_kell_mould_x", PI * 0.5)
		blocks[-1].k = "mould"
	for f in TOWERS:
		block(at_(f), Vector2(34, 30), "vx_kell_quench", "vx_kell_quench_x")
		blocks[-1].k = "tower"
	d.yaw = -PI * 0.5
	return start_at()

## At the wall of names, her back to the door.
func start_at() -> Vector2:
	return at_(Vector2(0.5, 0.24))

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or after != "":
		return lc
	return [Color(1.0, 0.74, 0.46).lerp(Color(1.0, 0.50, 0.24), 0.5 * d.phase), float(lc[1]) * [0.9, 0.8, 0.7][d.phase], lc[2]]

func torso() -> String:
	return "torso_%d" % (1 if d.phase == 2 and gone < 0.0 and after == "" or str(d.opened.get("k", "")) == "vent" else 0)

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("kell_steam", 0.0)
		s.shake = maxf(s.shake, 0.4)

func halt():
	super()
	thrown = []
	ladle = {}
	for m in mouths:
		m.on = 0.0

func reset():
	super()
	halt()
	after = ""
	steam = 0.0
	for b in beds:
		b.t = 9.0
	s.relight()

func turned(n: int):
	halt()
	show_("rage")
	kick({"z": 40.0, "lean": -2.0})
	s.shake = 0.8
	d.shove(d.at, 130.0 if d.to_you().length() < 110.0 else 0.0)
	s.say("stage%d" % (n + 1))
	sound("kell_horn", 0.0, 1.0 if n == 1 else 1.15)
	sound("kell_steam", -2.0, 0.85)
	for bl in blocks:                # they fill the towers again for her: it is a working shop
		if n == 2 and not bl.up and str(bl.k) == "tower" and not Rect2(bl.r).grow(10.0).has_point(s.player.p) and not Rect2(bl.r).grow(16.0).has_point(d.at):
			bl.up = true
			bl.t = 0.0
			s.solids.append(bl.r)
	s.relight()

## Beaten: the suit goes down on its knees, and she lives.
func over():
	halt()
	after = "kneel"
	show_("kneel")
	kick({"z": -30.0, "lean": 1.4})
	sound("kell_down", 0.0)
	sound("kell_steam", 0.0, 0.7)
	s.shake = 0.9
	dust(d.at, 34.0, 14, false)
	s.relight()

func opening(k: String):
	super(k)
	match k:
		"quenched":
			kick({"lean": -2.4, "side": -1.8, "z": 24.0})
			s.shake = maxf(s.shake, 0.8)
		"dent":
			sound("kell_down", -4.0, 1.3)
			kick({"lean": 1.8, "z": -16.0})
			s.shake = maxf(s.shake, 0.7)
		"vent":
			sound("kell_steam", -4.0, 1.1)

func closed(k: String):
	super(k)
	sound("kell_servo", -4.0, 1.1)
	if k == "stuck":
		kick({"lean": -1.4, "z": 20.0})

## The furnace on her back while it blows off, the cab when it can't move.
func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(6.0, 0.0, 13.0))]

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return Vector3(d.at.x, d.at.y, 34.0)
	match k:
		"claw":
			return (o.ha_l as Vector3) + (o.gd as Vector3) * 5.0 * VOX
		"yoke":
			return (o.ha_r as Vector3) + (o.hd as Vector3) * 7.0 * VOX
	return Body.on_chest(o, Vector3(-11.0, 10.0 if k == "vent_r" else -10.0, 22.0))

func broke(k: String):
	super(k)
	sound("kell_steam", 0.0, 1.3)
	sound("kell_down", -6.0, 1.5)
	var w := spot_of(k)
	for i in range(5):
		s.acts.smoke(Vector2(w.x, w.y) + Vector2(rnd(-8, 8), rnd(-8, 8)), w.z, 1.2)

func dust_col() -> Color:
	return Color(0.80, 0.68, 0.56)

func sign_():
	super()
	sound("kell_servo", 0.0, 1.6)

func edge_at() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * 21.0 * VOX

# ------------------------------------------------------------------ her blows

func event(n: String):
	match n:
		"whoosh":
			sound("kell_swing", 0.0)
		"snap":
			sound("kell_claw", 0.0, 1.25)
			smash_near(d.at + fwd() * 50.0, 8.0)
		"hit":
			sound("kell_hammer", 1.0)
			s.shake = maxf(s.shake, 0.85)
			var c: Vector2 = d.at + fwd() * 50.0
			dust(c, 30.0, 14)
			smash_near(c, 24.0)
			ring(c, 190.0, 190.0 + 50.0 * d.phase, 26.0)
			if d.phase >= 1:                     # the head is running hot by now
				for k in range(3):
					pool(c + Vector2.from_angle(d.yaw + (k - 1) * 1.5) * 26.0, 17.0, 5.0, 10.0)
		"throw":
			_throw()
		"drop":
			_drop()
		"ladle":
			_ladle()
		"mouths":
			_mouths()
		"rev":
			sound("kell_servo", 0.0, 0.8)
			dust(d.at - fwd() * 14.0, 10.0, 6)
		"charge":
			sound("kell_horn", -2.0, 1.3)
			run = {"a": d.yaw, "left": RUSH_FAR, "hit": false}

func _throw():
	var to := clear(lead(0.45) + Vector2(rnd(-14, 14), rnd(-14, 14)))
	thrown.append({"a": d.at + fwd() * 30.0, "b": to, "t": 0.0, "T": THROW_T})
	mark(to, 26.0, THROW_T, 34.0, "ingot", 70.0)
	sound("kell_swing", -4.0, 1.3)

## The plates, the one you stand nearest first: four of the five.
func _drop():
	sound("kell_chain", 0.0)
	var all := beds.duplicate()
	all.sort_custom(func(a, b): return (a.p as Vector2).distance_to(s.player.p) < (b.p as Vector2).distance_to(s.player.p))
	for i in range(3 + (1 if d.phase > 0 else 0)):
		mark(all[i].p, STAMP_R, STAMP_T + STAMP_GAP * i, STAMP_DMG, "stamp", 110.0)
		marks[-1].bed = all[i]

func _ladle():
	sound("kell_ladle", 0.0)
	var x := clampf(lead(0.5).x, d.box.position.x + 40.0, d.box.end.x - 40.0)
	ladle = {"x": x + (150.0 if x < d.box.get_center().x else -150.0), "to": x, "t": 0.0, "next": 0}

func _mouths():
	sound("kell_door", 0.0)
	var pick: Array = mouths.duplicate()
	pick.sort_custom(func(a, b): return absf((a.p as Vector2).x - s.player.p.x) < absf((b.p as Vector2).x - s.player.p.x))
	for i in range(3):               # one lane is always left cold
		var p: Vector2 = (pick[i].p as Vector2) + Vector2(0, 16)
		bar(p, PI * 0.5, d.box.end.y - p.y - 4.0, JET_W, JET_T + 0.45 * i, 42.0, "jet", 60.0)
		bars[-1].m = pick[i]

func barred(x: Dictionary):
	match str(x.k):
		"jet":
			x.m.on = JET_ON
			sound("kell_jet", -1.0, rnd(0.9, 1.1))
			s.shake = maxf(s.shake, 0.4)
		"pour":
			sound("kell_pour", -1.0)
			s.shake = maxf(s.shake, 0.3)
			var n := int(float(x.far) / 26.0)
			for i in range(n + 1):
				pool((x.p as Vector2) + Vector2(0, 26.0 * i), 19.0, 5.6 if d.phase < 2 else 6.6, 10.0, 40)

func landed_on(m: Dictionary):
	match str(m.k):
		"stamp":
			m.bed.t = 0.0
			sound("kell_stamp", 0.0, rnd(0.94, 1.06))
			s.shake = maxf(s.shake, 0.6)
			dust(m.p, 30.0, 10)
			smash_near(m.p, 20.0)
			if d.at.distance_to(m.p) < STAMP_R * 0.7 and d.ph == "fight" and d.opened.is_empty():      # her own hammer, on her own head
				d.open_up("dent")
		"ingot":
			sound("kell_ingot", -1.0, rnd(0.9, 1.1))
			s.shake = maxf(s.shake, 0.35)
			dust(m.p, 16.0, 8)
			smash_near(m.p, 8.0)
			pool(m.p, 19.0, 4.6 + d.phase, 9.0, 40)

func smash(bl: Dictionary, db := 0.0):
	var was: bool = bl.up
	super(bl, db)
	if was and str(bl.get("k", "")) == "tower":
		sound("kell_burst", 0.0)
		steam = 3.0
		steam_at = bl.p
		pools = pools.filter(func(x): return (x.p as Vector2).distance_to(bl.p) > 110.0)      # it puts the floor out, too

func tick(n: String, mt: float, dt: float) -> bool:
	if n == "barge" and not run.is_empty():
		_rush(dt)
		if d.mv == "barge":
			d.mt = minf(mt, 1.40) if not run.is_empty() else 1.41
			return not run.is_empty()
		return true
	return false

func _rush(dt: float):
	var f := Vector2.from_angle(float(run.a))
	var far := minf(float(run.left), RUSH * dt)
	while far > 0.0:
		var st := minf(6.0, far)
		far -= st
		run.left = float(run.left) - st
		var was: Vector2 = d.at
		d.walk(f * st)
		if not run.hit and s.player.p.distance_to(d.at + f * 8.0) < 27.0:
			run.hit = true
			d.strike(RUSH_DMG, 180.0)
			sound("kell_hammer", -4.0, 1.3)
		for a in s.allies:
			if not a.down and (a.p as Vector2).distance_to(d.at) < 24.0:
				s.hurt_ally(a, d.bite(RUSH_DMG) * dt * 10.0, d.at)
		if d.at.distance_to(was) < st * 0.4:
			var bl := _in_way(was, f)
			run = {}
			dust(was + f * 18.0, 22.0, 12)
			if not bl.is_empty():
				smash(bl)
				if str(bl.k) == "tower":
					d.open_up("quenched")
					return
			d.open_up("dent")
			return
	if fmod(float(s.t), 0.05) < dt:
		s.acts.smoke(d.at, 8.0, 1.0, true)
	if float(run.left) <= 0.0:
		run = {}
		sound("kell_servo", 0.0, 0.7)
		dust(d.at, 20.0, 10)
		if d.ph == "fight" and d.si + 1 >= d.seq.size():
			d.open_up("skid")

## What she has just run into, wide as she is.
func _in_way(p: Vector2, f: Vector2) -> Dictionary:
	var best := {}
	for bl in blocks:
		if bl.up and Rect2(bl.r).grow(BODY + 10.0).has_point(p + f * 8.0):
			if best.is_empty() or str(bl.k) == "tower":
				best = bl
	return best

func step(dt: float):
	super(dt)
	steam = maxf(0.0, steam - dt)
	if steam > 0.0 and fmod(float(s.t), 0.07) < dt:
		s.acts.smoke(steam_at + Vector2(rnd(-34, 34), rnd(-24, 24)), rnd(4, 30), 1.5, true)
	for b in beds:
		b.t = float(b.t) + dt
	for x in thrown:
		x.t = float(x.t) + dt
	thrown = thrown.filter(func(x): return float(x.t) < float(x.T))
	var held := bars.filter(func(x): return str(x.k) == "jet").map(func(x): return x.m)
	jet_cd = maxf(0.0, jet_cd - dt)
	for m in mouths:
		var up_: bool = float(m.on) > 0.0 or held.has(m)
		m.open = move_toward(float(m.open), 1.0 if up_ else 0.0, dt * 2.4)
		if float(m.on) > 0.0:
			m.on = float(m.on) - dt
			var p: Vector2 = (m.p as Vector2) + Vector2(0, 16)
			if jet_cd <= 0.0 and line_hit(p, PI * 0.5, d.box.end.y - p.y - 4.0, JET_W - 5.0, 24.0, 30.0):
				jet_cd = 0.5
	if not ladle.is_empty():
		ladle.t = float(ladle.t) + dt
		ladle.x = lerpf(float(ladle.x), float(ladle.to), 1.0 - exp(-dt * 6.0))
		if float(ladle.t) > 0.55 and int(ladle.next) == 0:
			ladle.next = 1
			var p := Vector2(float(ladle.to), d.box.position.y + 34.0)
			bar(p, PI * 0.5, d.box.end.y - p.y - 16.0, POUR_W, POUR_T, 38.0, "pour", 50.0)
		if float(ladle.t) > 4.0:
			ladle = {}
	if after != "":
		show_("kneel")

func due(p: Vector2) -> float:
	var t := super(p)
	if not run.is_empty() and in_line(p, d.at, float(run.a), float(run.left), 26.0):
		t = minf(t, maxf(0.0, p.distance_to(d.at) - 26.0) / RUSH)
	if d.mv == "barge" and run.is_empty() and d.mt < 1.25 and in_line(p, d.at, d.yaw, RUSH_FAR, 26.0):
		t = minf(t, 1.25 - d.mt + maxf(0.0, p.distance_to(d.at) - 26.0) / RUSH)
	for m in mouths:
		if float(m.on) > 0.0 and absf(p.x - (m.p as Vector2).x) < JET_W + 2.0:
			t = minf(t, jet_cd)
	return t

func _hot(p: Vector2) -> bool:
	return super(p) or mouths.any(func(m): return float(m.on) > 0.0 and absf(p.x - (m.p as Vector2).x) < JET_W + 8.0)

## Before you: she stands reading them.
func work(dt: float):
	d.yaw = lerp_angle(d.yaw, -PI * 0.5, minf(1.0, dt * 3.0))
	show_("rest")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 300.0:
		sound("kell_step", -9.0, rnd(0.94, 1.06))
		s.shake = maxf(s.shake, 0.10)

func posed(dt: float):
	if d.mv in ["swing", "slam"] and dt > 0.0 and d.mt > 0.4:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * 21.0 * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var gd_: Vector3 = o.gd
	var front: Vector3 = (o.way as Basis).x
	var up := front if absf(hd.z) > 0.75 else Vector3(0, 0, 1)
	var up2 := front if absf(gd_.z) > 0.75 else Vector3(0, 0, 1)
	var hot := 1 if d.phase >= 1 and after == "" else 0
	var out: Array = [["vx_kell_hammer_%d" % hot, o.ha_r, Limbs.aim(hd, up), Vector3(0, 0, 10.0), 0.5, (o.ha_r as Vector3) + hd * 14.0 * VOX],
		["vx_kell_claw_%d" % int(float(o.q.open) > 0.4), o.ha_l, Limbs.aim(gd_, up2), Vector3(-2.0, 0, 13.0), 0.5, (o.ha_l as Vector3) + gd_ * 8.0 * VOX]]
	for sd in [-1.0, 1.0]:                     # the steam vents on her back, till they burst
		var k := "vent_r" if sd > 0.0 else "vent_l"
		var a: Dictionary = d.aim_of(k)
		if a.is_empty() or float(a.left) > 0.0:
			var at_ := Body.on_chest(o, Vector3(-11.0, 10.0 * sd, 14.0))
			out.append(["vx_kell_" + k, at_, o.chest, Vector3.ZERO, 0.8, Body.on_chest(o, Vector3(-11.0, 10.0 * sd, 20.0))])
	if d.mv == "toss" and float(o.q.open) < 0.4:
		out.append(["vx_kell_ingot", (o.ha_l as Vector3) + gd_ * 15.0 * VOX, Limbs.aim(gd_, up2), Vector3(0, 0, 3.0), 0.4, (o.ha_l as Vector3) + gd_ * 15.0 * VOX])
	return out

## The cab is empty once she has climbed out of it.
func head() -> String:
	return "head_1" if after == "out" else "head_0"

func draw_more(v):
	var tt := float(s.t)
	for i in range(mouths.size()):
		var m: Dictionary = mouths[i]
		var p: Vector2 = m.p
		v.put("vx_kell_furnace_%d" % int(float(m.open) > 0.5), p, PI, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		v.add_light(p + Vector2(0, 22), 24.0, 110.0 + 60.0 * float(m.open), EMBER, 0.8 + 1.2 * float(m.open) + 0.1 * sin(tt * 7.0 + i))
		if float(m.on) > 0.0:
			var u := clampf(float(m.on) / 0.25, 0.0, 1.0) * clampf((JET_ON - float(m.on)) / 0.10, 0.0, 1.0)
			var y := p.y + 22.0
			var k := 0
			while y < d.box.end.y - 10.0:
				Blasts.flame(v, Vector2(p.x + sin(tt * 13.0 + k * 1.7) * 7.0, y), tt * 1.5 + k * 0.23, (1.5 - 0.02 * k) * u, 0.0, 4.0, y)
				if k % 3 == 0:
					v.add_light(Vector2(p.x, y), 20.0, 110.0, EMBER, 1.5 * u)
				y += 22.0
				k += 1
	for b in beds:
		var q2: Vector2 = b.p
		var bt := float(b.t)
		var h := 0.0
		var due_ := INF
		for x in marks:
			if str(x.k) == "stamp" and is_same(x.bed, b):
				due_ = float(x.T) - float(x.t)
		if due_ < 0.22:
			h = due_ * 900.0
		elif bt < 0.5:
			h = 0.0
		elif bt < 1.7:
			h = (bt - 0.5) * 190.0
		else:
			continue
		v.put("vx_kell_stamp", q2, 0.0, 1.0, Color(0, 0, 0, 1), h, q2.y + 16.0)
	for i in range(2):
		var wl := Vector2(d.box.get_center().x + (float(i) - 0.5) * 90.0, d.box.position.y + 22.0)
		v.add_light(wl, 60.0, 190.0, Color(1.0, 0.72, 0.42), 1.5)
	for x in thrown:
		var u := float(x.t) / float(x.T)
		var p: Vector2 = (x.a as Vector2).lerp(x.b, u)
		var h := lerpf(50.0, 4.0, u) + 74.0 * sin(u * PI)
		v.put_limb("vx_kell_ingot", Vector3(p.x, p.y, h), Basis(Vector3(0, 0, 1), u * 5.0) * Basis(Vector3(0, 1, 0), u * 9.0), Vector3(0, 0, 3.0), 1.5, 0.0, p.y + 4.0, 0.0)
		v.add_light(p, h, 70.0, EMBER, 1.3)
	for x in pools:
		var k := pool_k(x)
		var p: Vector2 = x.p
		v.put("vx_kell_puddle_%d" % int(float(x.T) - float(x.t) < 1.2), p, p.x * 0.7, float(x.r) / 26.0 * (0.4 + 0.6 * k), Color(0, 0, 0, 1), 0.0, -8000.0 + p.y)
		v.add_light(p, 10.0, 60.0, EMBER, 1.0 * k)
	if not ladle.is_empty():
		var lp := Vector2(float(ladle.x), d.box.position.y + 40.0)
		var pouring: bool = bars.any(func(x): return str(x.k) == "pour" and float(x.T) - float(x.t) < 0.3) or (float(ladle.t) > 1.5 and float(ladle.t) < 2.5)
		v.put("vx_kell_ladle_%d" % int(pouring), lp, PI * 0.5, 1.0, Color(0, 0, 0, 1), 62.0, lp.y + 40.0)
		v.add_light(lp + Vector2(0, 16), 60.0, 130.0, EMBER, 1.4)
		if pouring:
			for i in range(6):
				Blasts.flame(v, lp + Vector2(sin(tt * 20.0 + i) * 3.0, 24.0), tt + i * 0.2, 0.6, 0.0, 10.0 + i * 10.0, lp.y + 42.0)
	if not o.is_empty() and after == "":
		var back: Vector3 = Body.on_chest(o, Vector3(-15.0, 0, 9.0))
		v.add_light(Vector2(back.x, back.y), back.z, 70.0, EMBER, 0.7 + 0.5 * d.phase)
		var cab: Vector2 = d.at + fwd() * 26.0
		v.add_light(cab, 50.0, 70.0, Color(1.0, 0.95, 0.85), 0.8)
	if str(d.opened.get("k", "")) == "vent" and fmod(tt, 0.10) < dt_ and not o.is_empty():
		for y in [-4.6, 4.6]:
			var c: Vector3 = Body.on_chest(o, Vector3(-12.5, y, 30.0))
			s.acts.smoke(Vector2(c.x, c.y), c.z, 1.2, true)
