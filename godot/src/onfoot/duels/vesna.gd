extends "res://src/onfoot/duels/fighter.gd"
## Vesna Kroll (onfoot/duel.gd): a scout who sold three armies, in a Kestrel
## suit whose wings still open. The quickest of them. Her Caromel's rounds turn
## on walls and on the blocks in her yard, and she shows you the way they will
## go, once. When she leaves the ground, look at the ground. She shoots her own
## lamps out as it goes on.
## Fought in the open. Models: art/voxel/pipeline/boss_vesna.py.

const HP := 5200.0
const HARD := 1.4
const WIDE := 13.0
const BODY := 8.0
const REACH := 78.0
const SPEED := 104.0
const CRACKED := "spun"

const SPEC := {"n": "vx_vk_", "hip": 2.4, "thigh": 8.0, "shin": 8.0, "ankle": 1.5, "waist": 2.2, "shoulder": Vector3(0, 5.8, 10.8), "arm": 6.8, "fore": 9.0,
	"neck": Vector3(0.3, 0, 12.8), "sock": 5.0, "pad": Vector3(0, -0.6, 4.6), "fork": 9.0,
	"thick": {"arm": 3.5, "fore": 4.5, "thigh": 4.0, "shin": 4.5}, "long": {"arm": 6.8, "fore": 7.8, "thigh": 8.0, "shin": 8.0}}
const TIP := 17.0                # of the talon, from her left hand
const MUZZLE := 16.0

## wing: how far they are open, 0..1, in a table of its own: poses are joints.
const WINGS := {"stoop": 1.0, "rise": 1.0, "dive": 0.35, "glide": 1.0, "rage": 1.0, "land": 0.7, "flip": 0.8, "flit": 0.6, "stuck": 0.45, "spun": 0.8, "stun": 0.8, "perch": 0.15, "crouch": 0.3, "dead": 0.9, "knees": 0.5}

const POSES := {
	"rest": {"z": 15.0, "lean": 0.04, "side": 0.05, "rh": Vector3(5, 9, 15), "hd": Vector3(0.5, 0.1, -0.85), "lh": Vector3(3, -9, 15), "gd": Vector3(0.4, -0.2, -0.9), "wide": 3.6, "step": 1.5},
	"stalk": {"z": 13.6, "lean": 0.18, "turn": -0.20, "look": 0.15, "rh": Vector3(10, 6, 20), "hd": Vector3(0.95, 0.0, 0.05), "lh": Vector3(6, -10, 18), "gd": Vector3(0.7, 0.1, 0.35), "wide": 4.8, "step": 4.0},
	"perch": {"z": 8.4, "fwd": -4.0, "lean": 0.30, "nod": 0.05, "rh": Vector3(9, 5, 13), "hd": Vector3(0.6, -0.2, 0.75), "lh": Vector3(6, -8, 10), "gd": Vector3(0.6, 0.2, -0.75), "wide": 5.0, "step": 3.0},
	"snap_back": {"z": 12.6, "lean": 0.22, "turn": -0.75, "rh": Vector3(9, 8, 17), "hd": Vector3(0.7, 0.3, -0.4), "lh": Vector3(-7, -10, 21), "gd": Vector3(-0.5, -0.8, 0.2), "wide": 5.2, "step": -5.0},
	"snap_hit": {"z": 11.8, "fwd": 4.0, "lean": 0.40, "turn": 0.20, "rh": Vector3(-5, 11, 17), "hd": Vector3(-0.3, 0.7, -0.3), "lh": Vector3(14, -2, 17), "gd": Vector3(0.98, 0.1, 0.0), "wide": 5.6, "step": -8.0},
	"snap_thru": {"z": 12.2, "fwd": 3.0, "lean": 0.32, "turn": 0.85, "rh": Vector3(-7, 9, 18), "hd": Vector3(-0.5, 0.6, -0.2), "lh": Vector3(8, 7, 16), "gd": Vector3(0.1, 0.98, -0.1), "wide": 5.6, "step": -6.0},
	"cross_back": {"z": 12.4, "lean": 0.16, "turn": 1.05, "rh": Vector3(-7, 9, 18), "hd": Vector3(-0.5, 0.6, -0.2), "lh": Vector3(4, 8, 22), "gd": Vector3(-0.3, 0.9, 0.3), "wide": 5.6, "step": 5.0},
	"cross_hit": {"z": 11.8, "fwd": 4.0, "lean": 0.34, "turn": -0.05, "rh": Vector3(2, 11, 16), "hd": Vector3(0.3, 0.7, -0.4), "lh": Vector3(14, -5, 19), "gd": Vector3(0.98, -0.1, 0.05), "wide": 5.8, "step": 8.0},
	"cross_thru": {"z": 12.6, "fwd": 2.0, "lean": 0.18, "turn": -0.90, "rh": Vector3(9, 8, 16), "hd": Vector3(0.7, 0.4, -0.4), "lh": Vector3(-3, -13, 22), "gd": Vector3(-0.2, -0.97, 0.2), "wide": 5.6, "step": 5.0},
	"aim": {"z": 12.6, "lean": 0.12, "turn": -0.50, "look": 0.40, "rh": Vector3(14, 2, 24), "hd": Vector3(1, 0.0, 0.0), "lh": Vector3(3, -9, 20), "gd": Vector3(0.3, -0.5, 0.7), "wide": 5.4, "step": -4.0},
	"kick_up": {"z": 12.4, "fwd": -2.0, "lean": 0.0, "turn": -0.60, "look": 0.45, "rh": Vector3(11, 3, 28), "hd": Vector3(0.9, 0.0, 0.42), "lh": Vector3(2, -10, 20), "gd": Vector3(0.3, -0.6, 0.6), "wide": 5.6, "step": -5.0},
	"hip": {"z": 12.0, "lean": 0.20, "turn": 0.10, "rh": Vector3(11, 5, 17), "hd": Vector3(1, -0.05, 0.0), "lh": Vector3(-2, -12, 20), "gd": Vector3(-0.2, -0.8, 0.4), "wide": 6.0, "step": 5.0},
	"crouch": {"z": 7.6, "fwd": -1.0, "lean": 0.52, "nod": -0.35, "rh": Vector3(7, 9, 8), "hd": Vector3(0.7, 0.4, -0.5), "lh": Vector3(6, -9, 6), "gd": Vector3(0.6, -0.3, -0.7), "wide": 6.0, "step": 4.0},
	"rise": {"z": 16.0, "lean": -0.10, "nod": -0.30, "rh": Vector3(0, 12, 14), "hd": Vector3(0.0, 0.5, -0.85), "lh": Vector3(0, -12, 14), "gd": Vector3(0.0, -0.5, -0.85), "wide": 2.8, "step": 2.0},
	"dive": {"z": 13.0, "fwd": 2.0, "lean": 0.95, "nod": 0.1, "rh": Vector3(-4, 9, 22), "hd": Vector3(-0.5, 0.4, 0.4), "lh": Vector3(10, -3, 6), "gd": Vector3(0.35, 0, -0.95), "wide": 3.4, "step": 5.0},
	"land": {"z": 7.0, "fwd": 2.0, "lean": 0.66, "nod": -0.15, "rh": Vector3(-6, 11, 17), "hd": Vector3(-0.4, 0.7, 0.2), "lh": Vector3(11, -3, 8), "gd": Vector3(0.4, 0, -0.92), "wide": 6.4, "step": 5.0},
	"stuck": {"z": 9.6, "fwd": 1.0, "lean": 0.52, "nod": 0.0, "rh": Vector3(9, 5, 12), "hd": Vector3(0.5, -0.5, -0.6), "lh": Vector3(11, -3, 10), "gd": Vector3(0.45, 0, -0.9), "wide": 6.6, "step": -5.0, "open": 1.0},
	"glide": {"z": 11.0, "lean": 1.15, "nod": -0.65, "rh": Vector3(12, 5, 9), "hd": Vector3(0.7, 0, -0.7), "lh": Vector3(8, -8, 11), "gd": Vector3(0.8, -0.2, -0.4), "wide": 2.6, "step": 1.0},
	"flit": {"z": 9.6, "fwd": 2.0, "lean": 0.60, "side": 0.25, "nod": -0.25, "rh": Vector3(-6, 9, 14), "hd": Vector3(-0.8, 0.4, 0.0), "lh": Vector3(-6, -9, 14), "gd": Vector3(-0.8, -0.4, 0.0), "wide": 4.4, "step": 9.0},
	"kick_back": {"z": 11.4, "lean": 0.05, "turn": -0.5, "rh": Vector3(4, 10, 20), "hd": Vector3(0.5, 0.5, 0.3), "lh": Vector3(-4, -10, 20), "gd": Vector3(-0.5, -0.5, 0.3), "wide": 4.6, "step": -7.0},
	"flip": {"z": 14.0, "fwd": -2.0, "lean": -0.85, "nod": -0.2, "rh": Vector3(-3, 12, 24), "hd": Vector3(-0.3, 0.8, 0.3), "lh": Vector3(-3, -12, 24), "gd": Vector3(-0.3, -0.8, 0.3), "wide": 2.6, "step": 11.0},
	"toss": {"z": 13.4, "lean": 0.05, "turn": 0.75, "rh": Vector3(-4, 10, 18), "hd": Vector3(-0.2, 0.7, -0.4), "lh": Vector3(11, 4, 26), "gd": Vector3(0.7, 0.5, 0.5), "wide": 5.4, "step": -4.0},
	"winded": {"z": 10.8, "lean": 0.55, "nod": 0.05, "rh": Vector3(9, 7, 11), "hd": Vector3(0.4, 0.2, -0.88), "lh": Vector3(9, -6, 11), "gd": Vector3(0.3, 0.3, -0.9), "wide": 5.6, "step": 3.0, "open": 1.0},
	"reload": {"z": 10.0, "lean": 0.34, "nod": 0.42, "turn": 0.15, "rh": Vector3(9, 4, 16), "hd": Vector3(0.5, -0.55, 0.6), "lh": Vector3(9, -2, 13), "gd": Vector3(0.2, 0.8, 0.4), "wide": 5.6, "step": -4.0, "open": 1.0},
	"spun": {"z": 8.0, "lean": 0.18, "side": -0.36, "nod": 0.35, "rh": Vector3(6, 12, 7), "hd": Vector3(0.4, 0.7, -0.5), "lh": Vector3(7, -9, 19), "gd": Vector3(0.3, 0.5, 0.7), "wide": 6.0, "step": 5.0, "open": 1.0},
	"stun": {"z": 8.0, "lean": 0.18, "side": -0.36, "nod": 0.35, "rh": Vector3(6, 12, 7), "hd": Vector3(0.4, 0.7, -0.5), "lh": Vector3(7, -9, 19), "gd": Vector3(0.3, 0.5, 0.7), "wide": 6.0, "step": 5.0, "open": 1.0},
	"rage": {"z": 14.6, "lean": -0.16, "nod": -0.25, "rh": Vector3(3, 13, 26), "hd": Vector3(0.1, 0.5, 0.85), "lh": Vector3(3, -14, 24), "gd": Vector3(0.2, -0.75, 0.6), "wide": 5.0, "step": 0.0},
	"knees": {"z": 6.8, "lean": 0.34, "nod": 0.45, "rh": Vector3(8, 9, 6), "hd": Vector3(0.5, 0.3, -0.8), "lh": Vector3(9, -5, 13), "gd": Vector3(0.3, 0.2, -0.9), "wide": 5.0, "step": 4.0, "open": 1.0},
	"dead": {"z": 3.6, "fwd": -4.0, "lean": 1.42, "nod": 0.1, "side": 0.1, "rh": Vector3(15, 11, 3), "hd": Vector3(0.8, 0.6, 0), "lh": Vector3(14, -12, 3), "gd": Vector3(0.8, -0.6, 0), "wide": 5.0, "step": 3.0},
}

const MOVES := {
	# quick: the talon, before you have finished looking
	"snap": {"t": 0.92, "link": 0.62, "cue": "ves_swish", "db": -6.0, "track": 0.32, "rate": 6.5, "go": [0.26, 0.44, 88.0],
		"keys": [[0.22, "snap_back", "out"], [0.35, "snap_back", ""], [0.44, "snap_hit", "in"], [0.54, "snap_thru", "out"], [0.68, "snap_thru", ""], [0.92, "stalk", ""]],
		"hits": [{"at": 0.40, "to": 0.51, "k": "arc", "r": 58.0, "a": [-1.25, 1.25], "dmg": 34.0, "push": 60.0}], "do": [[0.36, "slash"]]},
	# steady: back across, a breath later than you'd like
	"cross": {"t": 1.15, "link": 0.90, "cue": "ves_breath", "track": 0.44, "rate": 5.5, "go": [0.46, 0.62, 80.0],
		"keys": [[0.24, "cross_back", "out"], [0.52, "cross_back", ""], [0.61, "cross_hit", "in"], [0.72, "cross_thru", "out"], [0.90, "cross_thru", ""], [1.15, "stalk", ""]],
		"hits": [{"at": 0.57, "to": 0.68, "k": "arc", "r": 62.0, "a": [-1.3, 1.3], "dmg": 38.0, "push": 80.0}], "do": [[0.53, "slash"]]},
	# off to one side in a blink, and in from there
	"flit": {"t": 1.10, "link": 0.86, "cue": "ves_dash", "track": 0.60, "rate": 14.0, "go": [0.50, 0.66, 74.0],
		"keys": [[0.08, "flit", "out"], [0.30, "flit", ""], [0.40, "snap_back", "out"], [0.56, "snap_back", ""], [0.65, "snap_hit", "in"], [0.75, "snap_thru", "out"], [0.90, "snap_thru", ""], [1.10, "stalk", ""]],
		"hits": [{"at": 0.61, "to": 0.72, "k": "arc", "r": 60.0, "a": [-1.25, 1.25], "dmg": 36.0, "push": 60.0}], "do": [[0.05, "blink"], [0.57, "slash"]]},
	# both feet, and over backwards out of your reach
	"kick": {"t": 1.20, "link": 0.95, "cue": "ves_breath", "track": 0.36, "rate": 6.0, "go": [0.34, 0.46, 50.0],
		"keys": [[0.28, "kick_back", "out"], [0.38, "kick_back", ""], [0.48, "flip", "in"], [0.80, "flip", ""], [0.92, "crouch", "out"], [1.20, "stalk", ""]],
		"hits": [{"at": 0.44, "to": 0.55, "k": "arc", "r": 50.0, "a": [-0.9, 0.9], "dmg": 34.0, "push": 170.0}], "do": [[0.40, "slash"], [0.54, "back"]]},
	# steady: one round, and every wall it will meet
	"carom": {"t": 2.10, "link": 1.60, "cue": "ves_sight", "track": 0.20, "rate": 7.0,
		"keys": [[0.24, "aim", "out"], [0.90, "aim", ""], [0.95, "kick_up", "out"], [1.20, "aim", ""], [2.10, "reload", ""]],
		"hits": [], "do": [[0.24, "line"]]},
	# from the hip: three, then all of them. They don't leave together
	"spray": {"t": 2.70, "link": 2.20, "cue": "ves_sight", "track": 0.24, "rate": 6.0,
		"keys": [[0.26, "hip", "out"], [1.72, "hip", ""], [2.20, "stalk", ""], [2.70, "reload", ""]],
		"hits": [], "do": [[0.28, "lines"]]},
	# held: up, out of sight, and down where you are
	"stoop": {"t": 2.75, "link": 2.35, "cue": "ves_crouch", "track": 0.40, "rate": 4.0,
		"keys": [[0.28, "crouch", "out"], [0.44, "crouch", ""], [0.58, "rise", "out"], [1.55, "rise", ""], [1.62, "dive", ""], [1.86, "dive", ""], [1.92, "land", "in"], [2.35, "land", ""], [2.75, "stuck", ""]],
		"hits": [], "do": [[0.44, "up"], [0.90, "over"], [1.88, "down"]]},
	# a handful of them, and they count at different speeds
	"seed": {"t": 1.35, "link": 1.05, "cue": "ves_pack", "track": 0.40, "rate": 5.0,
		"keys": [[0.26, "cross_back", "out"], [0.44, "cross_back", ""], [0.54, "toss", "in"], [0.90, "toss", ""], [1.35, "stalk", ""]],
		"hits": [], "do": [[0.50, "mines"]]},
	# last phase: from wall to wall, three times, a yard off the ground
	"strafe": {"t": 5.00, "cue": "ves_cry", "track": 0.0,
		"keys": [[0.28, "crouch", "out"], [0.42, "crouch", ""], [0.56, "rise", "out"], [0.90, "glide", ""], [4.10, "glide", ""], [4.30, "land", "in"], [4.70, "land", ""], [5.00, "stuck", ""]],
		"hits": [], "do": [[0.42, "up"], [0.80, "pass"], [1.75, "pass"], [2.60, "pass"], [3.70, "home"], [4.26, "down"]]},
}

const SEQS := [
	[
		{"k": "talon", "moves": ["snap", "cross"], "end": "winded", "far": 130.0},
		{"k": "feint", "moves": ["snap", "kick", "carom"], "end": "reload", "far": 130.0},
		{"k": "carom", "moves": ["carom"], "end": "reload", "near": 60.0},
		{"k": "stoop", "moves": ["stoop"], "end": "stuck"},
		{"k": "flit", "moves": ["flit", "cross"], "end": "winded", "far": 220.0},
	],
	[
		{"k": "spray", "moves": ["spray"], "end": "reload", "near": 60.0},
		{"k": "seed", "moves": ["seed", "carom"], "end": "reload"},
		{"k": "talon", "moves": ["snap", "cross", "flit"], "end": "winded", "far": 130.0},
		{"k": "stoop", "moves": ["flit", "stoop"], "end": "stuck"},
		{"k": "feint", "moves": ["snap", "kick", "spray"], "end": "reload", "far": 130.0},
	],
	[
		{"k": "strafe", "moves": ["strafe"], "end": "stuck"},
		{"k": "talon", "moves": ["snap", "flit", "cross", "stoop"], "end": "stuck", "far": 140.0},
		{"k": "spray", "moves": ["seed", "spray"], "end": "reload"},
		{"k": "feint", "moves": ["snap", "kick", "carom", "stoop"], "end": "stuck", "far": 130.0},
		{"k": "carom", "moves": ["flit", "kick", "spray"], "end": "reload"},
	],
]

const OPENS := {
	"winded": {"t": 1.5, "spot": "front", "pose": "winded"},
	"reload": {"t": 1.9, "spot": "any", "pose": "reload"},    # the Caromel's drum is out
	"stuck": {"t": 2.0, "spot": "any", "pose": "stuck"},      # her talon is in the ground to the wrist
	"spun": {"t": 2.6, "spot": "any", "pose": "spun"},
}
const NAP := "winded"            # how she is when you found her asleep
const SAY := ["Too bright out here. Let me get that.", "Three armies looked for me in the dark. Come on, then."]
const TEAL := Color(0.30, 0.95, 0.86)
const HOT := Color(1.0, 0.72, 0.30)
const LAMP := Color(1.0, 0.92, 0.74)
const ROUND_V := 620.0           # units/s
const ROUND_R := 9.0
const ROUND_DMG := 40.0
const SPRAY_DMG := 28.0
const LONG := 1500.0             # how far one goes before it's spent
const DIVE_R := 46.0
const DIVE_DMG := 56.0
const MINE_R := 40.0
const MINE_DMG := 36.0
const PASS_T := 0.72             # s the lane lies there before she is in it
const PASS_W := 26.0
const PASS_DMG := 46.0

var rounds: Array = []           # {path: [[p, a, far]], len, x, wait, dmg, hit, t}
var flashes: Array = []          # {p, t}: where one turned
var pass_ := {}                  # {a, b, t}: she is going through it
var high := false                # out of sight
var aim_at := Vector2.ZERO
var masts: Array = []            # {p, on, t}
var wing := 0.0
var passes := 0

func _init(duel):
	super(duel)
	gate = "vx_vk_gate"
	col = Color("#8ff0e0")
	glow_ = TEAL
	lamp = 0.75
	stride = 0.13
	hop = 7.0
	hang("hips", Vector3(-2.6, 2.6, 3.0), Vector3(-1, 0.2, 0), 5.0, ["sash", "sash_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	var k := 0
	for f in [Vector2(-0.24, -0.16), Vector2(0.23, -0.18), Vector2(-0.20, 0.24), Vector2(0.25, 0.22), Vector2(0.0, 0.05), Vector2(-0.42, 0.04), Vector2(0.42, 0.02)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-10, 10), rnd(-8, 8))
		var flat: bool = k in [0, 3, 4]
		if room_for(p, 64.0):
			block(p, Vector2(50, 14) if flat else Vector2(14, 50), "vx_vk_slab_%d" % (k % 2), "vx_vk_slab_x", 0.0 if flat else PI * 0.5)
		k += 1
	for f in [Vector2(-0.44, -0.40), Vector2(0.44, -0.40), Vector2(-0.44, 0.40), Vector2(0.44, 0.40)]:
		var p: Vector2 = c + r.size * f
		masts.append({"p": p, "on": true, "t": 9.0})
		s.solids.append(Rect2(p - Vector2(7, 6), Vector2(14, 12)))
	for f in [Vector2(-0.14, -0.44), Vector2(0.10, -0.44), Vector2(0.24, -0.44)]:
		stand.append(["vx_vk_post", c + r.size * f, 0.0])
	d.yaw = PI * 0.5
	return c + Vector2(0, -r.size.y * 0.30)

func light(lc: Array, _p: Vector2) -> Array:
	return lc if lc.is_empty() or gone >= 0.0 else [Color(0.62, 0.78, 1.0), float(lc[1]) * [0.6, 0.5, 0.45][d.phase], lc[2]]

func dusk() -> float:
	return [0.72, 0.55, 0.42][d.phase] if gone < 0.0 else 0.7

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("ves_cry", 0.0)

func halt():
	super()
	pass_ = {}
	high = false
	rounds = []

func reset():
	super()
	halt()
	for i in range(masts.size()):
		masts[i].on = true
	s.relight()

func turned(n: int):
	super(n)
	sound("ves_cry", 0.0, 0.9)
	var put := 0
	for m in masts:                          # a lamp for each of them
		if m.on and put < 2:
			put += 1
			m.on = false
			m.t = 0.0
			flashes.append({"p": m.p, "h": 80.0, "t": 0.0})
			s.acts.chips(m.p, Vector2.DOWN, 6, 60.0, "vx_act_spark", 1.4)
	sound("ves_lamp", 1.0)
	s.relight()

func over():
	super()
	sound("ves_hurt", 0.0, 0.8)
	s.relight()

func fallen():
	sound("ves_land", -3.0, 0.8)

func opening(k: String):
	super(k)
	high = false
	pass_ = {}
	if k == "reload":
		sound("ves_pack", 0.0)
	elif k == "winded":
		sound("ves_breath", 0.0, 0.8)
	elif k == "stuck":
		sound("ves_stick", -3.0)
	elif k == "spun":
		sound("ves_hurt", 0.0)

func closed(k: String):
	super(k)
	if k == "stuck":
		sound("ves_swish", -2.0, 0.8)
		kick({"lean": -1.8, "z": 24.0})

func away() -> bool:
	return high

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(3.6, 0, 9.6))]

# ------------------------------------------------------------------ her blows

func event(n: String):
	match n:
		"slash":
			sound("ves_swish", 0.0)
		"blink":
			var y: Vector2 = d.to_you()
			var side := 1.0 if rnd(0, 1) < 0.5 else -1.0
			for t in [side, -side]:
				var to: Vector2 = s.player.p - y.normalized().rotated(t * 1.25) * 84.0
				if s.floor_at(to) and clear(to).distance_to(to) < 6.0:
					for k in range(4):
						s.acts.smoke(d.at.lerp(to, k / 4.0), 5.0, 0.6)
					leap(to, 0.24, 5.0)
					break
		"back":
			var to := d.at as Vector2
			for k in range(12):
				var p: Vector2 = d.at - fwd() * 9.0 * (k + 1)
				if not s.floor_at(p) or clear(p).distance_to(p) > 4.0:
					break
				to = p
			var keep: float = d.yaw
			leap(to, 0.36, 26.0)
			d.yaw = keep
		"line":
			aim_at = lead(0.12)
			d.yaw = (aim_at - d.at).angle()
			_round(d.yaw, 0.70, ROUND_DMG, 4 + d.phase)
			if d.phase >= 2:
				_round(d.yaw, 1.02, ROUND_DMG, 6)
		"lines":
			var n2 := 3 if d.phase < 2 else 5
			d.yaw = (lead(0.1) - d.at).angle()
			for k in range(n2):
				_round(d.yaw + (k - (n2 - 1) * 0.5) * 0.34, 0.70 + 0.24 * [1, 3, 0, 4, 2][k], SPRAY_DMG, 3)
		"up":
			sound("ves_beat", 1.0)
			dust(d.at, 22.0, 12, false)
			leap(d.at, 3.0, 420.0)
		"over":
			high = true
			jump_ = {}
			sound("ves_whistle", 0.0)
			mark(lead(0.4), DIVE_R, 0.99, DIVE_DMG, "dive", 130.0)
			marks[-1].seek = 0.55              # it follows you until she folds her wings
		"down":
			_touch_down()
		"mines":
			sound("ves_pack", -2.0, 1.3)
			var near: Vector2 = s.player.p
			for k in range(4 + 2 * d.phase):
				var p: Vector2 = clear((near + Vector2.from_angle(TAU * k / (4.0 + 2.0 * d.phase) + rnd(-0.3, 0.3)) * rnd(26.0, 104.0)).clamp((d.box as Rect2).position + Vector2(24, 24), (d.box as Rect2).end - Vector2(24, 24)))
				mark(p, MINE_R, 0.9 + 0.26 * k, MINE_DMG, "mine", 90.0)
				marks[-1].from = d.at
		"pass":
			_pass()
		"home":
			high = true
			pass_ = {}
			mark(clear(lead(0.2)), DIVE_R, 0.58, DIVE_DMG, "dive", 130.0)

func _touch_down():
	high = false
	pass_ = {}
	jump_ = {}

func begin(n: String):
	super(n)
	passes = 0

## The way a round goes from p: [[from, angle, how far]]. Walls and blocks turn it.
func path(p: Vector2, a: float, turns: int) -> Array:
	var out: Array = []
	var left := LONG
	for n in range(turns + 1):
		var f := Vector2.from_angle(a)
		var x := 0.0
		while x < left and not _shut(p + f * (x + 3.0)):
			x += 3.0
		out.append([p, a, x])
		left -= x
		if left <= 0.0:
			break
		p += f * x
		var side: bool = _shut(p + Vector2(f.x * 4.0, 0))
		var up_: bool = _shut(p + Vector2(0, f.y * 4.0))
		if not side and not up_:
			side = true
			up_ = true
		a = Vector2(-f.x if side else f.x, -f.y if up_ else f.y).angle()
	return out

func _shut(p: Vector2) -> bool:
	if not (d.box as Rect2).grow(-5.0).has_point(p):
		return true
	return blocks.any(func(bl): return bl.up and Rect2(bl.r).grow(2.0).has_point(p))

func _round(a: float, wait: float, dmg: float, turns: int):
	var all := path(d.at + Vector2.from_angle(a) * 12.0, a, turns)
	var l := 0.0
	for g in all:
		l += float(g[2])
	rounds.append({"path": all, "len": l, "x": 0.0, "wait": wait, "w0": wait, "dmg": dmg, "hit": false, "t": 0.0, "i": 0})
	sound("ves_line", -6.0, 1.0 + 0.08 * rounds.size())

## Where it is, x along its way: [where, angle, which leg].
static func along(all: Array, x: float) -> Array:
	for i in range(all.size()):
		if x <= float(all[i][2]) or i == all.size() - 1:
			return [(all[i][0] as Vector2) + Vector2.from_angle(float(all[i][1])) * minf(x, float(all[i][2])), float(all[i][1]), i]
		x -= float(all[i][2])
	return [Vector2.ZERO, 0.0, 0]

func _pass():
	passes += 1
	var r: Rect2 = (d.box as Rect2).grow(-8.0)
	var to := lead(0.25)
	var a: float = [0.0, PI * 0.5, 0.0][passes % 3] + rnd(-0.30, 0.30) if passes < 3 else (to - r.get_center()).angle()
	if rnd(0, 1) < 0.5:
		a += PI
	var f := Vector2.from_angle(a)
	var p := to
	while r.has_point(p - f * 6.0):
		p -= f * 6.0
	var far := 0.0
	while r.has_point(p + f * (far + 6.0)):
		far += 6.0
	bar(p, a, far, PASS_W, PASS_T - 0.08 * maxf(0.0, passes - 1), PASS_DMG, "pass", 90.0)
	high = true
	sound("ves_whistle", -3.0, 1.3)

func barred(x: Dictionary):
	if str(x.k) != "pass":
		return
	var f := Vector2.from_angle(float(x.a))
	pass_ = {"a": x.p, "b": (x.p as Vector2) + f * float(x.far), "t": 0.0, "yaw": float(x.a)}
	high = false
	sound("ves_pass", 1.0)
	s.shake = maxf(s.shake, 0.5)
	for k in range(6):
		var p: Vector2 = (x.p as Vector2) + f * float(x.far) * (k + 0.5) / 6.0
		s.acts.smoke(p, 4.0, 0.9, true)
		for bl in blocks:
			if bl.up and Rect2(bl.r).grow(12.0).has_point(p):
				smash(bl, -4.0)

func landed_on(m: Dictionary):
	match str(m.k):
		"dive":
			d.at = clear(m.p)
			feet = []
			_touch_down()
			sound("ves_land", 2.0)
			s.shake = maxf(s.shake, 0.9)
			dust(m.p, 34.0, 16)
			smash_near(m.p, 20.0)
			kick({"z": -30.0})
			ring(m.p, 200.0, 170.0 + 50.0 * d.phase, 28.0)
			d.mt = maxf(d.mt, 4.26 if d.mv == "strafe" else 1.90)
		"mine":
			sound("ves_boom", -2.0, rnd(0.9, 1.15))
			s.shake = maxf(s.shake, 0.3)
			flashes.append({"p": m.p, "h": 4.0, "t": 0.0, "big": true})

func tick(_n: String, _mt: float, dt: float) -> bool:
	if not pass_.is_empty():
		pass_.t = float(pass_.t) + dt
		var u := clampf(float(pass_.t) / 0.34, 0.0, 1.0)
		d.at = (pass_.a as Vector2).lerp(pass_.b, u)
		d.yaw = float(pass_.yaw)
		feet = []
		if u >= 1.0:
			pass_ = {}
			high = true
	return false

func step(dt: float):
	super(dt)
	for m in marks:
		if m.has("seek") and float(m.t) < float(m.seek):
			m.p = (m.p as Vector2).lerp(lead(0.3), 1.0 - exp(-dt * 7.0))
	for x in rounds:
		x.t = float(x.t) + dt
		if float(x.wait) > 0.0:
			x.wait = float(x.wait) - dt
			if float(x.wait) <= 0.0:
				sound("ves_shot", 0.0)
				kick({"turn": -0.8, "lean": -0.5})
			continue
		var far := ROUND_V * dt
		while far > 0.0:
			var st := minf(8.0, far)
			far -= st
			x.x = float(x.x) + st
			var at := along(x.path, float(x.x))
			if int(at[2]) != int(x.i):
				x.i = at[2]
				sound("ves_bounce", -3.0, 0.9 + 0.12 * int(at[2]))
				flashes.append({"p": x.path[int(at[2])][0], "h": 16.0, "t": 0.0})
				s.acts.chips(x.path[int(at[2])][0], Vector2.from_angle(float(at[1])), 3, 14.0, "vx_act_spark", 1.0)
			if d.ph == "fight" and not x.hit and s.player.p.distance_to(at[0]) < ROUND_R + 4.0:
				x.hit = true
				d.strike(float(x.dmg), 50.0, at[0])
	rounds = rounds.filter(func(x): return float(x.x) < float(x.len))
	for x in flashes:
		x.t = float(x.t) + dt
	flashes = flashes.filter(func(x): return float(x.t) < 0.5)
	for m in masts:
		m.t = float(m.t) + dt

func due(p: Vector2) -> float:
	var t := super(p)
	for x in rounds:
		var l := 0.0
		for g in x.path:
			var y: Vector2 = p - (g[0] as Vector2)
			var f := Vector2.from_angle(float(g[1]))
			var u := y.dot(f)
			if u > -8.0 and u < float(g[2]) + 8.0 and absf(y.dot(f.orthogonal())) < ROUND_R + 7.0 and l + u > float(x.x) - 6.0:
				t = minf(t, maxf(0.0, float(x.wait)) + maxf(0.0, l + u - float(x.x)) / ROUND_V)
			l += float(g[2])
	return t

func work(_dt: float):
	d.yaw = PI * 0.5
	show_("perch")

func shape(qq: Dictionary):
	if not pass_.is_empty():
		qq.air = 14.0
	elif d.mv == "stoop" and d.mt > 1.5 and d.mt < 1.92 and not high:
		qq.air = 0.0

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 200.0:
		sound("ves_step", -14.0)

func posed(dt: float):
	var want := float(WINGS.get(shown, 0.0))
	if d.mv != "":
		for k in book.MOVES[d.mv].keys:
			if d.mt < float(k[0]):
				want = float(WINGS.get(str(k[1]), 0.0))
				break
	if gone > 1.3:
		want = 0.9
	wing = lerpf(wing, want, 1.0 - exp(-dt * 14.0))
	if d.mv in ["snap", "cross", "flit", "kick"] and dt > 0.0 and d.mt > 0.34:
		trail.append([(o.ha_l as Vector3) + (o.gd as Vector3) * TIP * VOX, 0.16])

## One length of a wing: along x, its blades to -y.
static func _blade(x: Vector3, down: Vector3) -> Basis:
	x = x.normalized()
	var y := -(down - x * down.dot(x)).normalized()
	return Basis(x, y, x.cross(y))

func parts() -> Array:
	var hd: Vector3 = o.hd
	var gd_: Vector3 = o.gd
	var front: Vector3 = (o.way as Basis).x
	var up := Vector3(0, 0, 1)
	var out: Array = [["vx_vk_gun", o.ha_r, Limbs.aim(hd, front if absf(hd.z) > 0.8 else up), Vector3(0, 0, 3.2), 0.6, (o.ha_r as Vector3) + hd * 8.0 * VOX],
		["vx_vk_talon", o.ha_l, Limbs.aim(gd_, front if absf(gd_.z) > 0.8 else up), Vector3(0, 0, 2.4), 0.6, (o.ha_l as Vector3) + gd_ * 9.0 * VOX]]
	var beat := sin(float(s.t) * 17.0) * (0.35 if d.mv in ["stoop", "strafe"] and wing > 0.5 and pass_.is_empty() else 0.05) * wing
	var ch: Basis = o.chest
	for sd in [-1.0, 1.0]:
		var root := Body.on_chest(o, Vector3(-3.4, 2.6 * sd, 10.4))
		var a := ch * (Vector3(-0.55, sd * 0.42, 0.72).lerp(Vector3(-0.25, sd * 0.90, 0.42 + beat), wing)).normalized()
		var b := ch * (Vector3(-0.25, sd * 0.10, -0.96).lerp(Vector3(-0.35, sd * 0.93, -0.05 + beat * 1.6), wing)).normalized()
		var hang_a := ch * (Vector3(-0.9, 0.0, -0.5).lerp(Vector3(-0.75, 0.0, -0.66), wing))
		var hang_b := ch * (Vector3(-1.0, sd * 0.1, -0.1).lerp(Vector3(-0.80, 0.0, -0.60), wing))
		var elb := root + a * 11.0 * VOX
		out.append(["vx_vk_wing_a", root, _blade(a, hang_a), Vector3(-11.0, 0, 2.0), -0.4, root.lerp(elb, 0.5)])
		out.append(["vx_vk_wing_b", elb, _blade(b, hang_b), Vector3(-15.0, 0, 2.0), -0.5, elb + b * 6.0 * VOX])
	return out

func draw_more(v):
	var tt := float(s.t)
	for i in range(masts.size()):
		var m: Dictionary = masts[i]
		var p: Vector2 = m.p
		v.put("vx_vk_mast_1" if m.on else "vx_vk_mast_x", p, 0.0 if p.y < (d.box as Rect2).get_center().y else PI, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		var c: Vector2 = p.lerp((d.box as Rect2).get_center(), 0.42)
		if m.on:
			v.add_light(p + Vector2(0, 10), 78.0, 70.0, LAMP, 1.6)
			v.add_light(c, 90.0, 230.0, LAMP, 1.7)
		elif float(m.t) < 6.0 and fmod(tt * 7.0 + i, 1.0) < 0.3:
			s.acts.chips(p, Vector2.DOWN, 1, 70.0, "vx_act_spark", 0.9)
			v.add_light(p, 70.0, 80.0, HOT, 1.6)
	if d.phase > 0 and gone < 0.0:                      # enough to see your feet by
		v.add_light((d.box as Rect2).get_center(), 110.0, 420.0, Color(0.52, 0.70, 1.0), 0.75 if d.phase == 1 else 0.95)
	for x in rounds:
		if float(x.wait) > 0.0:
			continue
		var at := along(x.path, float(x.x))
		var p: Vector2 = at[0]
		var f := Vector2.from_angle(float(at[1]))
		v.put_limb("vx_vk_round", Vector3(p.x, p.y, 17.0), Limbs.aim(Vector3(f.x, f.y, 0)), Vector3(0, 0, 2.0), 1.6, 0.0, p.y + 3.0, 0.0)
		Energy.beam(v, p - f * minf(46.0, float(x.x)), p, v.energy(HOT, -0.05), tt, 4.5, 17.0, "beam", p.y + 2.0)
		v.add_light(p, 18.0, 84.0, HOT, 2.0)
	for x in flashes:
		var u: float = float(x.t) / 0.5
		if x.has("big"):
			Blasts.fire(v, x.p, u, MINE_R * 0.8)
			v.add_light(x.p, 20.0, 120.0, HOT, 3.0 * (1.0 - u))
		else:
			v.add_light(x.p, float(x.h), 90.0, HOT, 2.6 * (1.0 - u))
	for m in marks:
		if str(m.k) == "mine":
			var u := clampf(float(m.t) / 0.32, 0.0, 1.0)
			var p: Vector2 = (m.get("from", m.p) as Vector2).lerp(m.p, u)
			v.put_limb("vx_vk_mine", Vector3(p.x, p.y, 40.0 * sin(u * PI)), Basis(Vector3(0, 0, 1), u * 6.0), Vector3.ZERO, 1.6, 0.0, p.y, 0.0)
			if fmod(float(m.t) * (3.0 + 5.0 * float(m.t) / float(m.T)), 1.0) < 0.5:
				v.add_light(p, 12.0, 46.0, HOT, 1.8)
	if o.is_empty() or high:
		return
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(7, 0, 5) * VOX
	if gone < 1.6:
		v.add_light(Vector2(face.x, face.y), face.z, 34.0, TEAL, 0.9)
	for k in ["l", "r"]:                       # the jets in her calves
		if d.mv in ["stoop", "strafe", "flit"] and (not jump_.is_empty() or not pass_.is_empty()):
			var an: Vector3 = o["an_" + k]
			Energy.exhaust(v, Vector2(an.x, an.y), d.yaw + PI, 0.5, tt, v.energy(TEAL, 0.0), an.z, d.at.y - 2.0)

func draw_marks(ci: CanvasItem, _tan_v: float):
	for x in rounds:
		var u := clampf(1.0 - maxf(0.0, float(x.wait)) / float(x.w0), 0.0, 1.0)
		var l := 0.0
		for i in range(x.path.size()):
			var g: Array = x.path[i]
			var from_ := clampf(float(x.x) - l, 0.0, float(g[2]))
			l += float(g[2])
			if from_ >= float(g[2]):
				continue
			var f := Vector2.from_angle(float(g[1]))
			var a: Vector2 = (g[0] as Vector2) + f * from_
			var b: Vector2 = (g[0] as Vector2) + f * float(g[2])
			ci.draw_line(a, b, Color(1.0, 0.45, 0.15, 0.10 + 0.14 * u), ROUND_R * 2.0)
			ci.draw_line(a, b, Color(1.0, 0.72, 0.35, 0.35 + 0.45 * u), 1.6)
			if i > 0:
				ci.draw_circle(g[0], 4.0, Color(1.0, 0.8, 0.45, 0.35 + 0.5 * u))
	if high:
		var p: Vector2 = Vector2.INF
		for m in marks:
			if str(m.k) == "dive":
				p = m.p
				# her shadow, wings and all, getting smaller and harder
				var u := clampf(float(m.t) / float(m.T), 0.0, 1.0)
				var w := lerpf(74.0, 40.0, u)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -w * 0.30), p + Vector2(w, -w * 0.10), p + Vector2(w * 0.4, w * 0.12), p + Vector2(0, w * 0.40), p + Vector2(-w * 0.4, w * 0.12), p + Vector2(-w, -w * 0.10)]), Color(0, 0, 0.02, 0.25 + 0.35 * u))
