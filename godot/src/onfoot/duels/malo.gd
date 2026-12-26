extends "res://src/onfoot/duels/fighter.gd"
## Rask "Two-Coat" Malo (onfoot/duel.gd): a bull in plate with two armies'
## coats sewn up the back, and Turncoat, a saw gun he throws the blades out of.
## They come back. The coat he wears is how he fights, and it is the warning:
## in red he charges, so let him find something that won't move; in blue he
## keeps away and throws; at the end he changes after every order, and between
## coats all of him is bare. By then the yard's own saws have come loose.
## Fought in the open. Models: art/voxel/pipeline/boss_malo.py.

const HP := 8000.0
const HARD := 1.2
const WIDE := 16.0
const BODY := 10.0
const SPEED := 66.0
const CRACKED := "reel"

const SPEC := {"n": "vx_rm_", "hip": 2.8, "thigh": 8.8, "shin": 8.8, "ankle": 1.6, "waist": 2.2, "shoulder": Vector3(0, 7.6, 11.6), "arm": 7.8, "fore": 9.6,
	"neck": Vector3(1.6, 0, 13.0), "sock": 5.4, "pad": Vector3(0, -0.6, 4.8), "fork": -5.0,
	"thick": {"arm": 5.0, "fore": 5.0, "thigh": 5.5, "shin": 5.5}, "long": {"arm": 7.8, "fore": 8.6, "thigh": 8.8, "shin": 8.8}}
const TIP := 20.0

const POSES := {
	"rest": {"z": 17.2, "lean": 0.14, "nod": 0.06, "rh": Vector3(7, 11, 18), "hd": Vector3(0.75, 0.05, -0.55), "lh": Vector3(6, -12, 17), "gd": Vector3(0.6, 0.2, -0.7), "wide": 6.0, "step": 1.5},
	"stalk": {"z": 15.8, "lean": 0.28, "nod": 0.02, "rh": Vector3(9, 11, 18), "hd": Vector3(0.92, 0.05, -0.18), "lh": Vector3(9, -12, 17), "gd": Vector3(0.7, 0.2, -0.6), "wide": 6.6, "step": 4.0},
	"paw": {"z": 14.6, "fwd": -3.0, "lean": 0.62, "nod": 0.42, "rh": Vector3(-5, 13, 17), "hd": Vector3(-0.3, 0.7, -0.5), "lh": Vector3(9, -11, 9), "gd": Vector3(0.4, 0.2, -0.9), "wide": 7.0, "step": 7.0},
	"gore": {"z": 13.4, "fwd": 4.0, "lean": 0.92, "nod": 0.40, "rh": Vector3(-8, 12, 17), "hd": Vector3(-0.8, 0.4, -0.1), "lh": Vector3(-6, -13, 17), "gd": Vector3(-0.7, -0.4, -0.3), "wide": 5.4, "step": 10.0},
	"toss": {"z": 17.4, "fwd": 4.0, "lean": -0.10, "nod": -0.45, "rh": Vector3(-4, 14, 20), "hd": Vector3(-0.6, 0.6, 0.1), "lh": Vector3(-2, -14, 21), "gd": Vector3(-0.4, -0.6, 0.2), "wide": 6.8, "step": 7.0},
	"stuck": {"z": 11.6, "fwd": 2.0, "lean": 0.92, "nod": 0.30, "rh": Vector3(11, 12, 9), "hd": Vector3(0.6, 0.5, -0.6), "lh": Vector3(12, -10, 11), "gd": Vector3(0.7, 0.2, -0.5), "wide": 8.0, "step": 5.0, "open": 1.0},
	"rip_back": {"z": 15.0, "lean": 0.20, "turn": 0.75, "rh": Vector3(-6, 14, 22), "hd": Vector3(-0.1, 0.95, 0.2), "lh": Vector3(11, -9, 20), "gd": Vector3(0.8, 0.2, 0.0), "wide": 6.8, "step": 5.0},
	"rip_hit": {"z": 14.2, "fwd": 4.0, "lean": 0.40, "turn": -0.15, "rh": Vector3(15, 4, 19), "hd": Vector3(0.98, 0.0, -0.1), "lh": Vector3(-4, -13, 20), "gd": Vector3(-0.4, -0.7, 0.1), "wide": 7.0, "step": 8.0},
	"rip_thru": {"z": 14.8, "fwd": 3.0, "lean": 0.34, "turn": -0.90, "rh": Vector3(8, -7, 18), "hd": Vector3(0.1, -0.98, 0.0), "lh": Vector3(-7, -12, 22), "gd": Vector3(-0.5, -0.6, 0.2), "wide": 7.0, "step": 6.0},
	"back_back": {"z": 14.6, "lean": 0.16, "turn": -1.10, "rh": Vector3(3, -10, 20), "hd": Vector3(-0.3, -0.92, 0.1), "lh": Vector3(-7, -11, 22), "gd": Vector3(-0.5, -0.6, 0.2), "wide": 7.0, "step": -5.0},
	"back_hit": {"z": 14.2, "fwd": 4.0, "lean": 0.32, "turn": 0.10, "rh": Vector3(15, 6, 20), "hd": Vector3(0.96, 0.2, 0.0), "lh": Vector3(3, -13, 18), "gd": Vector3(0.3, -0.7, -0.2), "wide": 7.0, "step": -8.0},
	"back_thru": {"z": 15.0, "fwd": 2.0, "lean": 0.20, "turn": 0.95, "rh": Vector3(2, 16, 22), "hd": Vector3(-0.1, 0.98, 0.1), "lh": Vector3(11, -8, 20), "gd": Vector3(0.8, 0.1, 0.0), "wide": 7.0, "step": -5.0},
	"high": {"z": 17.0, "fwd": -1.0, "lean": -0.08, "nod": 0.14, "rh": Vector3(3, 7, 44), "hd": Vector3(0.0, 0.05, 0.98), "lh": Vector3(3, -7, 41), "gd": Vector3(0.0, 0.4, 0.9), "wide": 6.8, "step": 5.0},
	"high_top": {"z": 17.8, "fwd": -4.0, "lean": -0.26, "nod": 0.16, "rh": Vector3(-4, 7, 45), "hd": Vector3(-0.6, 0.05, 0.75), "lh": Vector3(-4, -7, 42), "gd": Vector3(-0.3, 0.4, 0.8), "wide": 6.8, "step": 7.0},
	"chop": {"z": 11.0, "fwd": 7.0, "lean": 0.74, "rh": Vector3(18, 3, 11), "hd": Vector3(0.80, 0, -0.58), "lh": Vector3(16, -4, 13), "gd": Vector3(0.7, 0.3, -0.6), "wide": 7.8, "step": 10.0},
	"wedged": {"z": 11.8, "fwd": 5.0, "lean": 0.60, "nod": 0.05, "rh": Vector3(17, 3, 12), "hd": Vector3(0.78, 0, -0.62), "lh": Vector3(15, -4, 13), "gd": Vector3(0.7, 0.3, -0.6), "wide": 8.0, "step": 8.0},
	"hoof_up": {"z": 18.0, "fwd": -1.0, "lean": -0.12, "side": -0.12, "rh": Vector3(4, 16, 27), "hd": Vector3(0.2, 0.8, 0.4), "lh": Vector3(4, -16, 28), "gd": Vector3(0.2, -0.8, 0.4), "wide": 6.6, "step": 6.0},
	"hoof": {"z": 12.0, "fwd": 2.0, "lean": 0.46, "rh": Vector3(8, 15, 12), "hd": Vector3(0.6, 0.5, -0.5), "lh": Vector3(8, -15, 12), "gd": Vector3(0.6, -0.4, -0.6), "wide": 8.6, "step": 5.0},
	"aim": {"z": 14.6, "lean": 0.18, "turn": 0.45, "look": -0.35, "rh": Vector3(11, 9, 26), "hd": Vector3(1, -0.02, 0.0), "lh": Vector3(9, -7, 24), "gd": Vector3(0.8, 0.5, 0.0), "wide": 7.4, "step": -5.0},
	"kicked": {"z": 14.4, "fwd": -3.0, "lean": 0.02, "turn": 0.65, "look": -0.45, "rh": Vector3(6, 11, 28), "hd": Vector3(0.95, 0.0, 0.25), "lh": Vector3(6, -8, 24), "gd": Vector3(0.8, 0.5, 0.0), "wide": 7.6, "step": -6.0},
	"catch": {"z": 15.2, "fwd": -1.0, "lean": 0.06, "turn": 0.3, "rh": Vector3(12, 10, 27), "hd": Vector3(0.9, 0.1, 0.35), "lh": Vector3(-2, -14, 20), "gd": Vector3(0.0, -0.8, 0.0), "wide": 7.6, "step": -6.0},
	"reload": {"z": 14.0, "lean": 0.42, "nod": 0.35, "rh": Vector3(11, 4, 19), "hd": Vector3(0.8, -0.4, -0.25), "lh": Vector3(12, -3, 18), "gd": Vector3(0.4, 0.8, -0.2), "wide": 7.0, "step": 3.0, "open": 1.0},
	"winded": {"z": 12.8, "lean": 0.62, "nod": -0.05, "rh": Vector3(12, 8, 11), "hd": Vector3(0.4, 0.2, -0.9), "lh": Vector3(9, -10, 11), "gd": Vector3(0.3, 0.2, -0.9), "wide": 7.6, "step": 3.0, "open": 1.0},
	"reel": {"z": 10.0, "lean": 0.24, "side": 0.34, "nod": 0.35, "rh": Vector3(8, 15, 9), "hd": Vector3(0.5, 0.7, -0.5), "lh": Vector3(9, -10, 22), "gd": Vector3(0.3, 0.6, 0.6), "wide": 7.8, "step": 6.0, "open": 1.0},
	"stun": {"z": 10.0, "lean": 0.24, "side": 0.34, "nod": 0.35, "rh": Vector3(8, 15, 9), "hd": Vector3(0.5, 0.7, -0.5), "lh": Vector3(9, -10, 22), "gd": Vector3(0.3, 0.6, 0.6), "wide": 7.8, "step": 6.0, "open": 1.0},
	"rage": {"z": 17.4, "lean": -0.24, "nod": -0.35, "rh": Vector3(3, 17, 31), "hd": Vector3(0.1, 0.7, 0.7), "lh": Vector3(3, -17, 31), "gd": Vector3(0.1, -0.7, 0.7), "wide": 7.6, "step": 0.0},
	"knees": {"z": 7.8, "lean": 0.40, "nod": 0.45, "rh": Vector3(10, 11, 8), "hd": Vector3(0.6, 0.3, -0.7), "lh": Vector3(9, -11, 8), "gd": Vector3(0.5, -0.3, -0.8), "wide": 6.6, "step": 5.0, "open": 1.0},
	"dead": {"z": 4.6, "fwd": -6.0, "lean": 1.40, "nod": 0.1, "side": -0.10, "rh": Vector3(19, 13, 4), "hd": Vector3(0.8, 0.6, 0), "lh": Vector3(17, -14, 4), "gd": Vector3(0.8, -0.5, 0), "wide": 6.2, "step": 3.0},
}

const MOVES := {
	# quick: the blade across you
	"rip": {"t": 1.45, "link": 1.12, "cue": "malo_rev", "track": 0.56, "rate": 5.0, "go": [0.66, 0.86, 70.0],
		"keys": [[0.48, "rip_back", "out"], [0.77, "rip_back", ""], [0.87, "rip_hit", "in"], [0.99, "rip_thru", "out"], [1.14, "rip_thru", ""], [1.45, "stalk", ""]],
		"hits": [{"at": 0.82, "to": 0.94, "k": "arc", "r": 72.0, "a": [-1.3, 1.3], "dmg": 34.0, "push": 80.0}], "do": [[0.78, "whoosh"]]},
	# steady: and back again, the same way it came
	"turn": {"t": 1.65, "link": 1.34, "cue": "malo_snort", "track": 0.70, "rate": 4.0, "go": [0.80, 1.00, 80.0],
		"keys": [[0.48, "back_back", "out"], [0.90, "back_back", ""], [1.01, "back_hit", "in"], [1.15, "back_thru", "out"], [1.35, "back_thru", ""], [1.65, "stalk", ""]],
		"hits": [{"at": 0.96, "to": 1.08, "k": "arc", "r": 74.0, "a": [-1.4, 1.4], "dmg": 38.0, "push": 90.0}], "do": [[0.91, "whoosh"]]},
	# held: over his head, and he waits for you to flinch
	"chop": {"held": 1, "t": 1.95, "cue": "malo_grunt", "track": 1.05, "rate": 3.0, "go": [1.14, 1.34, 74.0],
		"keys": [[0.42, "high", "out"], [0.90, "high_top", ""], [1.24, "high_top", ""], [1.36, "chop", "in"], [1.62, "chop", ""], [1.95, "wedged", ""]],
		"hits": [{"at": 1.30, "to": 1.43, "k": "disc", "d": 40.0, "r": 38.0, "dmg": 54.0, "push": 120.0}], "do": [[1.24, "whoosh"], [1.36, "split"]]},
	# he paws the ground, and then he comes. Be behind something, or beside it
	"gore": {"t": 1.60, "link": 1.30, "cue": "malo_hoof", "track": 0.70, "rate": 4.6,
		"keys": [[0.30, "paw", "out"], [0.90, "paw", ""], [1.00, "gore", "in"], [1.06, "gore", ""], [1.20, "toss", "out"], [1.60, "stalk", ""]],
		"hits": [], "do": [[0.46, "paw"], [0.96, "charge"]]},
	# both hoofs on the ground
	"hoof": {"t": 1.85, "link": 1.50, "cue": "malo_snort", "track": 0.60, "rate": 3.5,
		"keys": [[0.46, "hoof_up", "out"], [0.96, "hoof_up", ""], [1.05, "hoof", "in"], [1.40, "hoof", ""], [1.85, "stalk", ""]],
		"hits": [{"at": 1.01, "to": 1.11, "k": "disc", "r": 46.0, "dmg": 34.0, "push": 90.0}], "do": [[1.05, "stamp"]]},
	# one blade, out and home
	"saw": {"t": 3.50, "cue": "malo_rev", "track": 0.74, "rate": 4.5,
		"keys": [[0.38, "aim", "out"], [0.98, "aim", ""], [1.04, "kicked", "out"], [1.40, "catch", ""], [3.10, "catch", ""], [3.50, "reload", ""]],
		"hits": [], "do": [[0.76, "whine"], [1.00, "throw"]]},
	# three of them, and none comes home when the last did
	"fan": {"t": 4.00, "cue": "malo_rev", "track": 0.84, "rate": 4.0,
		"keys": [[0.42, "aim", "out"], [1.08, "aim", ""], [1.14, "kicked", "out"], [1.50, "catch", ""], [3.60, "catch", ""], [4.00, "reload", ""]],
		"hits": [], "do": [[0.86, "whine"], [1.10, "throws"]]},
	# one coat off, the other on. Nothing over his plates meanwhile
	"swap": {"t": 1.90, "link": 1.80, "cue": "malo_tear", "track": 0.40, "rate": 3.0,
		"keys": [[0.40, "paw", "out"], [0.80, "rage", "out"], [1.35, "rage", ""], [1.90, "stalk", ""]],
		"hits": [], "do": [[0.60, "off"], [1.40, "on"]]},
}

const SEQS := [
	[
		{"k": "rip", "moves": ["rip", "turn"], "end": "winded", "far": 130.0},
		{"k": "late", "moves": ["rip", "chop"], "end": "wedged", "far": 130.0},
		{"k": "gore", "moves": ["gore"], "end": "winded", "near": 80.0, "reach": true},
		{"k": "run", "moves": ["gore", "rip"], "end": "winded", "near": 60.0},
		{"k": "hoof", "moves": ["hoof", "turn"], "end": "winded", "far": 120.0},
	],
	[
		{"k": "saw", "moves": ["saw"], "end": "reload", "near": 70.0, "reach": true},
		{"k": "fan", "moves": ["fan"], "end": "reload", "near": 60.0},
		{"k": "hoof", "moves": ["hoof", "saw"], "end": "reload"},
		{"k": "turn", "moves": ["turn", "hoof"], "end": "winded", "far": 120.0},
		{"k": "off", "moves": ["turn", "saw"], "end": "reload", "far": 130.0},
	],
	[
		{"k": "gore", "coat": "blue", "moves": ["swap", "gore", "chop"], "end": "wedged", "reach": true},
		{"k": "rip", "coat": "blue", "moves": ["swap", "rip", "turn", "chop"], "end": "wedged", "far": 150.0},
		{"k": "run", "coat": "blue", "moves": ["swap", "gore", "rip"], "end": "winded"},
		{"k": "fan", "coat": "red", "moves": ["swap", "fan"], "end": "reload"},
		{"k": "saw", "coat": "red", "moves": ["swap", "saw"], "end": "reload", "reach": true},
		{"k": "hoof", "coat": "red", "moves": ["swap", "hoof", "saw"], "end": "reload", "far": 150.0},
	],
]

const OPENS := {
	"stuck": {"t": 4.0, "spot": "any", "pose": "stuck"},      # horns first into something that didn't move
	"wedged": {"t": 3.5, "spot": "any", "pose": "wedged"},    # the saw is in the ground
	"winded": {"t": 3.5, "spot": "front", "pose": "winded"},  # the plates over his chest hang open
	"reload": {"t": 3.5, "spot": "front", "pose": "reload"},  # another blade for Turncoat
	"reel": {"t": 3.6, "spot": "any", "pose": "reel"},
	"stagger": {"t": 5.0, "spot": "any", "pose": "reel"},
}
const GLOWS := {"motor": ["motor"], "plates": ["plates"], "stagger": ["torso", "plates"]}      # which of his parts each target is (duel.gd glows())
const ALL := ["stuck", "wedged", "winded", "reload", "reel"]
const TARGETS := [
	[{"k": "motor", "hp": 0.08, "in": {"rip": [0.2, 9.0], "gore": [0.2, 9.0], "chop": [0.3, 9.0]}, "open": ALL, "size": 15.0}],
	[{"k": "plates", "hp": 0.08, "side": "front", "in": {"saw": [0.4, 9.0], "fan": [0.4, 9.0]}, "open": ALL, "size": 15.0}],
	[{"k": "motor", "hp": 0.05, "in": {"swap": [0.1, 9.0], "gore": [0.2, 9.0]}, "open": ALL, "size": 15.0}, {"k": "plates", "hp": 0.05, "in": {"swap": [0.1, 9.0], "saw": [0.4, 9.0]}, "open": ALL, "size": 15.0}],
]
const AGAIN := ["Which side were you on again? Doesn't matter.", "Back in one piece. I can fix that."]
const HINTS := ["Red coat: he charges. Have a scrap heap behind you, and not behind you for long", "Blue coat: he keeps away and throws. The blades come home, so mind your back", "He changes coats now. Between the two, nothing covers him"]
const SAY := ["Red's for running. Blue's for doing it slowly.", "Whose side? BOTH of them. LET THEM LOOSE!"]
const EMBER := Color(1.0, 0.56, 0.20)
const STEEL := Color(1.0, 0.80, 0.50)
const RUSH := 350.0              # units/s, horns first
const RUSH_FAR := 460.0
const RUSH_DMG := 48.0
const SAW_V := 280.0             # a roll is quicker
const SAW_BACK := 250.0
const SAW_FAR := 300.0
const SAW_R := 15.0
const SAW_DMG := 30.0
const LOOSE_V := 120.0           # the two that go round the yard by themselves
const LOOSE_IN := 26.0           # how far off the wall they run

var REACH := 84.0                # how near he wants you: the coat says (duel.gd walks him in)
var coat := "red"                # red, blue, or "" between them
var next_ := "blue"
var hinted := -1
var hum := 0.0
var saws: Array = []             # {o, a, x, far, w: s it waits out there, st: out|wait|back, t, hit, p}
var loose: Array = []            # {u: how far round the yard, v}
var loose_cd := 0.0
var fires: Array = []            # {p, on}

func _init(duel):
	super(duel)
	gate = "vx_rm_gate"
	col = Color("#ffb27a")
	glow_ = STEEL
	lamp = 0.8
	stride = 0.24
	hop = 6.0
	for y in [4.6, 1.6]:
		hang("hips", Vector3(-3.4, y, 1.6), Vector3(-1, y * 0.05, 0), 7.0, ["tail_r", "tail_r_end"])
	for y in [-1.6, -4.6]:
		hang("hips", Vector3(-3.4, y, 1.6), Vector3(-1, y * 0.05, 0), 7.0, ["tail_l", "tail_l_end"])
	for y in [5.4, -5.4]:                # and down each side of him, in front
		var k := "tail_r" if y > 0.0 else "tail_l"
		hang("hips", Vector3(2.2, y, 2.4), Vector3(0.25, signf(y), 0), 6.4, [k, k + "_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	for f in [Vector2(-0.22, -0.14), Vector2(0.22, -0.18), Vector2(-0.26, 0.24), Vector2(0.24, 0.22), Vector2(0.0, 0.02), Vector2(-0.40, 0.02), Vector2(0.40, 0.04)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-12, 12), rnd(-8, 8))
		if room_for(p, 70.0):
			block(p, Vector2(46, 24), "vx_rm_heap", "vx_rm_heap_x", PI * (blocks.size() % 2))
	var seat := Vector2(c.x, r.position.y + 30.0)
	stand.append(["vx_rm_seat", seat, PI * 0.5])
	s.solids.append(Rect2(seat - Vector2(18, 12), Vector2(36, 20)))
	stand.append(["vx_rm_pole_r", seat + Vector2(46, -8), 0.0])
	stand.append(["vx_rm_pole_l", seat + Vector2(-46, -8), 0.0])
	for f in [Vector2(-0.43, -0.36), Vector2(0.43, -0.36), Vector2(-0.43, 0.38), Vector2(0.43, 0.38)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 30.0):
			fires.append({"p": p, "on": true})
	d.yaw = PI * 0.5
	return seat + Vector2(0, 34)

func start_at() -> Vector2:
	return (d.box as Rect2).get_center() + Vector2(0, -s.T * 3.0)

func torso() -> String:
	if gone >= 0.0:
		return "torso_2"
	return "torso_0" if d.ph in ["wait", "intro"] else str({"red": "torso_1", "blue": "torso_3"}.get(coat, "torso_2"))

func sleeves() -> String:
	return "" if gone >= 0.0 or coat == "" or d.ph in ["wait", "intro"] else "_" + coat

func _wear(c: String):
	coat = c
	next_ = "blue" if c == "red" else "red"
	REACH = 84.0 if c == "red" else 210.0

## Every order at the end begins with the coat he hasn't got on.
func may(q_: Dictionary) -> bool:
	return not q_.has("coat") or str(q_.coat) == coat

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return super(k)
	return (o.ha_r as Vector3) + (o.hd as Vector3) * 2.0 * VOX + Vector3(0, 0, 10.0) if k == "motor" else Body.on_chest(o, Vector3(6.0, 0, 9.6))

func broke(k: String):
	super(k)
	sound("malo_hurt", 0.0)
	sound("malo_crash", -2.0, 1.2)
	if k == "motor":
		saws = []

func dust_col() -> Color:
	return Color(0.78, 0.66, 0.52)

func dusk() -> float:
	return [0.8, 0.72, 0.66][d.phase] if gone < 0.0 else 0.85

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("malo_roar", 0.0)
		s.shake = maxf(s.shake, 0.4)

func halt():
	super()
	saws = []
	if coat == "":
		_wear(next_)

func reset():
	super()
	halt()
	loose = []
	_wear("red")

func turned(n: int):
	super(n)
	sound("malo_tear", 1.0)
	_wear("blue")
	sound("malo_roar", 0.0, 0.92)
	for i in range(8):
		bit("vx_rm_tail_%s_end" % ("r" if n == 1 else "l"), Vector3(d.at.x, d.at.y, rnd(20.0, 48.0)), rnd(40.0, 110.0))
	if n == 2:
		sound("malo_rev", 2.0, 0.8)
		loose = [{"u": 0.12, "v": 1.0}, {"u": 0.62, "v": 1.0}]
		loose_cd = 1.2

func over():
	super()
	loose = []
	saws = []
	sound("malo_roar", 0.0, 0.7)

func fallen():
	sound("malo_slam", 0.0, 0.8)

func opening(k: String):
	super(k)
	if coat == "":
		_wear(next_)
	if k == "stuck":
		sound("malo_crash", 2.0)
		kick({"lean": 1.8, "z": -16.0, "nod": 1.6})
		s.shake = maxf(s.shake, 0.9)
	elif k == "reload":
		sound("malo_load", -1.0)
	elif k == "winded":
		sound("malo_pant", -2.0)
	elif k == "reel":
		sound("malo_hurt", 0.0)

func closed(k: String):
	super(k)
	if k in ["stuck", "wedged"]:
		sound("malo_grunt", -2.0)
		kick({"lean": -1.8, "z": 24.0})

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(5.0, 0, 9.0))]

func gun_empty() -> bool:
	return not saws.is_empty() or str(d.opened.get("k", "")) == "reload"

# ------------------------------------------------------------------ his blows

func event(n: String):
	match n:
		"whoosh":
			sound("malo_rip", 0.0)
			_burn_front()
		"split":
			sound("malo_slam", 1.0)
			s.shake = maxf(s.shake, 0.8)
			var c: Vector2 = d.at + fwd() * 42.0
			dust(c, 26.0, 12)
			smash_near(c, 22.0)
			ring(c, 190.0, 190.0 + 60.0 * d.phase, 26.0)
		"stamp":
			sound("malo_slam", 0.0, 1.15)
			s.shake = maxf(s.shake, 0.6)
			dust(d.at, 30.0, 14)
			ring(d.at, 210.0, 300.0, 28.0)
		"paw":
			sound("malo_hoof", -2.0, 1.15)
			dust(d.at - fwd() * 14.0, 8.0, 5)
		"charge":
			sound("malo_charge", 1.0)
			run = {"a": d.yaw, "left": RUSH_FAR, "hit": false}
		"whine":                      # the blade spins up, and he settles behind it
			sound("malo_rev", 2.0, 1.6)
			for i in range(6):
				s.acts.chips(d.at + fwd() * 26.0, Vector2.from_angle(d.yaw + rnd(-1.4, 1.4)), 2, 30.0, "vx_act_spark", 1.1)
		"off":
			sound("malo_tear", 2.0)
			for i in range(5):
				bit("vx_rm_tail_%s_end" % ("r" if coat == "red" else "l"), Vector3(d.at.x, d.at.y, rnd(20.0, 48.0)), rnd(40.0, 90.0))
			next_ = "blue" if coat == "red" else "red"
			coat = ""
		"on":
			sound("malo_snort", 1.0)
			_wear(next_)
		"throw":
			_throw(0.0, 0.10)
		"throws":
			for k in range(3):
				_throw((k - 1) * 0.42, [0.62, 0.10, 0.34][k])

func _burn_front():
	for bl in blocks:
		var y: Vector2 = (bl.p as Vector2) - d.at
		if bl.up and y.length() < 74.0 and absf(angle_difference(d.yaw, y.angle())) < 1.2:
			_wreck(bl)

func _wreck(bl: Dictionary):
	smash(bl)
	if d.phase >= 1:             # there was fuel in that one
		for k in range(4):
			pool((bl.p as Vector2) + Vector2.from_angle(TAU * k / 4.0 + 0.4) * 17.0, 17.0, 5.5, 9.0)

func _throw(da: float, wait: float):
	sound("malo_throw", 0.0, 1.0 + da * 0.1)
	var a: float = d.yaw + da
	saws.append({"o": d.at, "a": a, "x": 24.0, "far": maxf(40.0, reach_of(d.at, a, SAW_FAR, true)), "w": wait, "st": "out", "t": 0.0, "hit": false, "p": d.at + Vector2.from_angle(a) * 24.0})

func tick(n: String, mt: float, dt: float) -> bool:
	if n == "gore" and not run.is_empty():
		_rush(dt)
		if d.mv == "gore":
			d.mt = minf(mt, 1.04) if not run.is_empty() else 1.05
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
		if not run.hit and s.player.p.distance_to(d.at + f * 8.0) < 24.0:
			run.hit = true
			d.strike(RUSH_DMG, 160.0)
			sound("malo_slam", -3.0, 1.3)
		for a in s.allies:
			if not a.down and (a.p as Vector2).distance_to(d.at) < 20.0:
				s.hurt_ally(a, d.bite(RUSH_DMG) * dt * 10.0, d.at)
		if d.at.distance_to(was) < st * 0.4:
			var bl := struck(was, float(run.a), 34.0)
			if not bl.is_empty():
				_wreck(bl)
			run = {}
			dust(was + f * 16.0, 20.0, 10)
			d.open_up("stuck")
			return
	if fmod(float(s.t), 0.05) < dt:
		s.acts.smoke(d.at, 6.0, 0.8, true)
	if float(run.left) <= 0.0:
		run = {}
		sound("malo_hoof", 0.0)
		dust(d.at, 16.0, 8)

func round_at(u: float) -> Vector2:
	var r: Rect2 = (d.box as Rect2).grow(-LOOSE_IN)
	var x := fposmod(u, 1.0) * 2.0 * (r.size.x + r.size.y)
	if x < r.size.x:
		return r.position + Vector2(x, 0)
	x -= r.size.x
	if x < r.size.y:
		return Vector2(r.end.x, r.position.y + x)
	x -= r.size.y
	if x < r.size.x:
		return Vector2(r.end.x - x, r.end.y)
	return Vector2(r.position.x, r.end.y - (x - r.size.x))

func step(dt: float):
	super(dt)
	if d.ph == "fight" and hinted < d.phase and d.pt > 1.0:
		hinted = d.phase
		d.g.notify(HINTS[d.phase], Color("#8fe07a"))
	hum -= dt
	if hum <= 0.0 and saws.any(func(x): return str(x.st) == "back"):      # you hear it come home
		hum = 0.30
		var near_ := INF
		for x in saws:
			if str(x.st) == "back":
				near_ = minf(near_, s.player.p.distance_to(x.p))
		sound("malo_rip", clampf(2.0 - near_ * 0.06, -16.0, 2.0), 1.3)
	for x in saws:
		x.t = float(x.t) + dt
		var f := Vector2.from_angle(float(x.a))
		if str(x.st) == "out":
			x.x = float(x.x) + SAW_V * dt
			x.p = (x.o as Vector2) + f * float(x.x)
			for bl in blocks:
				if bl.up and Rect2(bl.r).grow(4.0).has_point(x.p):
					_wreck(bl)
			if float(x.x) >= float(x.far):
				x.st = "wait"
				x.t = 0.0
				x.hit = false
		elif str(x.st) == "wait":
			if float(x.t) >= float(x.w):
				x.st = "back"
				x.hit = false
				sound("malo_rip", -4.0, 1.3)
		else:
			var y: Vector2 = d.at - (x.p as Vector2)
			if y.length() < 22.0:
				x.st = "home"
				sound("malo_catch", -2.0)
				kick({"turn": -1.0, "lean": -0.8})
			else:
				x.p = (x.p as Vector2) + y.normalized() * minf(SAW_BACK * dt, y.length())
		if fmod(float(s.t), 0.06) < dt:
			s.acts.chips(x.p, -f, 1, 3.0, "vx_act_spark", 0.9)
		if d.ph == "fight" and not x.hit and s.player.p.distance_to(x.p) < SAW_R + 5.0:
			x.hit = true
			d.strike(SAW_DMG, 40.0, x.p)
	saws = saws.filter(func(x): return str(x.st) != "home")
	loose_cd = maxf(0.0, loose_cd - dt)
	var per := 2.0 * ((d.box as Rect2).size.x + (d.box as Rect2).size.y - 4.0 * LOOSE_IN)
	for x in loose:
		if d.ph == "fight":
			x.u = float(x.u) + float(x.v) * LOOSE_V * dt / per
			if loose_cd <= 0.0 and s.player.p.distance_to(round_at(float(x.u))) < SAW_R + 4.0:
				loose_cd = 0.8
				d.strike(24.0, 80.0, round_at(float(x.u)))
		if fmod(float(s.t), 0.08) < dt:
			s.acts.chips(round_at(float(x.u)), Vector2.UP, 1, 4.0, "vx_act_spark", 0.8)

func due(p: Vector2) -> float:
	var t := super(p)
	if not run.is_empty() and in_line(p, d.at, float(run.a), float(run.left), 24.0):
		t = minf(t, maxf(0.0, p.distance_to(d.at) - 24.0) / RUSH)
	for x in saws:
		var y: Vector2 = p - (x.p as Vector2)
		var to: Vector2 = Vector2.from_angle(float(x.a)) if str(x.st) == "out" else (d.at - (x.p as Vector2)).normalized()
		var v: float = SAW_V if str(x.st) == "out" else SAW_BACK
		var along := y.dot(to)
		if along > -12.0 and absf(y.dot(to.orthogonal())) < SAW_R + 8.0:
			var late := maxf(0.0, float(x.w) - float(x.t)) if str(x.st) == "wait" else 0.0
			t = minf(t, late + maxf(0.0, along - SAW_R) / v)
	return t

func _hot(p: Vector2) -> bool:
	if super(p):
		return true
	for x in loose:
		for k in range(3):
			if round_at(float(x.u) + 0.03 * k).distance_to(p) < SAW_R + 14.0:
				return true
	return false

func work(_dt: float):
	d.yaw = PI * 0.5
	show_("winded" if fmod(float(s.t), 9.0) > 7.6 else "rest")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 260.0:
		sound("malo_step", -12.0)

func posed(dt: float):
	if d.mv in ["rip", "turn", "chop"] and dt > 0.0 and d.mt > 0.72:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	var up := (o.way as Basis).x if absf(hd.z) > 0.75 else Vector3(0, 0, 1)
	var out: Array = [["vx_rm_gun_%d" % int(gun_empty()), hr, Limbs.aim(hd, up), Vector3(0, 0, 5.0), 0.5, hr + hd * 8.0 * VOX]]
	out.append(["vx_rm_motor", hr + Limbs.aim(hd, up) * Vector3(-1.0, 0, 5.6) * VOX, Limbs.aim(hd, up), Vector3.ZERO, 0.9, hr + hd * 3.0 * VOX])
	if coat != "red" and not d.ph in ["wait", "intro"] or gone >= 0.0:
		out.append(["vx_rm_plates", o.waist, o.chest, Vector3.ZERO, 0.5, Body.on_chest(o, Vector3(5.0, 0, 9.0))])
	var still: bool = not d.aim_of("motor").is_empty() and float(d.aim_of("motor").left) <= 0.0
	if d.mv != "" and not gun_empty() and not still:       # the blade turns
		var way := Limbs.aim(hd, up)
		out.append(["vx_rm_saw", hr + way * Vector3(13.4, 0, 4.0) * VOX, way * Basis(Vector3(1, 0, 0), PI * 0.5) * Basis(Vector3(0, 0, 1), float(s.t) * 22.0), Vector3(0, 0, 1.0), 0.6, hr + hd * 14.0 * VOX])
	return out

func _cloth_parts() -> Array:
	if gone >= 0.0 or coat == "":
		return []
	var all := super()
	if not d.ph in ["wait", "intro"]:
		for x in all:                    # one coat, both sides of him
			x[0] = str(x[0]).replace("tail_l" if coat == "red" else "tail_r", "tail_r" if coat == "red" else "tail_l")
	return all

func _saw(v, p: Vector2, h: float, tilt := 0.0, way := 0.0):
	var b := Basis(Vector3(0, 0, 1), way) * Basis(Vector3(1, 0, 0), tilt) * Basis(Vector3(0, 0, 1), float(s.t) * 26.0)
	v.put_limb("vx_rm_saw", Vector3(p.x, p.y, h), b, Vector3(0, 0, 1.0), 1.5, 0.0, p.y + 4.0, 0.0)
	v.add_light(p, h, 54.0, STEEL, 1.0)

func draw_more(v):
	var tt := float(s.t)
	for i in range(fires.size()):
		var p: Vector2 = fires[i].p
		v.put("vx_rm_drum_1", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		Blasts.flame(v, p, tt + i * 0.37, 0.8, 0.0, 26.0, p.y + 1.0)
		v.add_light(p + Vector2(0, 8), 44.0, 170.0, EMBER, (1.5 if d.phase < 2 else 1.9) + 0.2 * sin(tt * 9.0 + i * 2.0))
	for x in pools:
		var k := pool_k(x)
		Blasts.flame(v, x.p, tt + (x.p as Vector2).x * 0.1, 0.35 + 0.75 * k, 0.0, 0.0, (x.p as Vector2).y)
		v.add_light(x.p, 12.0, 70.0, EMBER, 1.3 * k)
	for x in saws:
		_saw(v, x.p, 16.0)
		if str(x.st) != "wait":
			var b2: Vector2 = (x.p as Vector2) - (Vector2.from_angle(float(x.a)) if str(x.st) == "out" else (d.at - (x.p as Vector2)).normalized()) * 30.0
			Energy.beam(v, b2, x.p, v.energy(STEEL, -0.2), tt, 3.0, 16.0, "beam", (x.p as Vector2).y)
	if gone < 0.0:
		for x in loose:
			var p := round_at(float(x.u))
			var q2 := round_at(float(x.u) + 0.004)
			_saw(v, p, 13.0, PI * 0.5, (q2 - p).angle())
	if d.mv in ["saw", "fan"] and saws.is_empty() and d.mt > 0.76 and d.mt < 1.1:      # sparks off the spinning blade
		v.add_light(d.at + fwd() * 26.0, 30.0, 90.0, STEEL, 2.2)
	if not run.is_empty():
		v.add_light(d.at + fwd() * 20.0, 30.0, 80.0, EMBER, 1.2)

## The rut the loose ones run in: worn into the yard, there from the start.
func draw_marks(ci: CanvasItem, _tan_v: float):
	if d.phase >= 2:
		ci.draw_rect((d.box as Rect2).grow(-LOOSE_IN), Color(0.0, 0.0, 0.0, 0.22), false, 5.0)
