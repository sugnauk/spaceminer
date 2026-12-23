extends "res://src/onfoot/duels/fighter.gd"
## Dax Hollow (onfoot/duel.gd): fast, exact and never still. The Arc-9 is a
## rail gun with a blade under it, and he is good at both ends of it. He fights
## in a hold full of freight: it stops his rail, once. When he has spent the
## capacitor on his back it has to open and breathe, and that is when to shoot.
## Models: art/voxel/pipeline/boss_dax.py.

const HP := 5000.0
const HARD := 1.25
const WIDE := 12.0
const BODY := 9.0
const REACH := 60.0
const SPEED := 82.0
const CRACKED := "fuse"

const SPEC := {"n": "vx_dax_", "hip": 2.5, "thigh": 7.2, "shin": 7.2, "ankle": 1.5, "waist": 1.8, "shoulder": Vector3(0, 6.2, 10.6), "arm": 6.6, "fore": 8.8,
	"neck": Vector3(0.3, 0, 12.6), "sock": 4.6, "pad": Vector3(0, -0.5, 5.0), "fork": 8.0,
	"thick": {"arm": 4.0, "fore": 4.5, "thigh": 4.5, "shin": 5.0}, "long": {"arm": 6.6, "fore": 7.6, "thigh": 7.2, "shin": 7.2}}
const GRIP := Vector3(0, 0, 4.0)
const MUZZLE := 22.0
const PACK := Vector3(-4.8, 0, 1.6)

const POSES := {
	"rest": {"z": 14.8, "lean": 0.06, "rh": Vector3(5, 6, 17), "hd": Vector3(0.7, -0.6, -0.4), "both": 1.0, "wide": 4.6, "step": 2.0},
	"stalk": {"z": 13.2, "lean": 0.28, "turn": 0.2, "nod": -0.1, "rh": Vector3(3, 7, 18), "hd": Vector3(0.95, -0.2, -0.22), "both": 1.0, "step": 5.0},
	"work_a": {"z": 14.4, "lean": 0.1, "nod": 0.1, "rh": Vector3(3, 9, 14), "hd": Vector3(0.5, 0.3, -0.8), "lh": Vector3(10, -3, 24), "gd": Vector3(1, 0, 0.1)},
	"work_b": {"z": 14.2, "lean": 0.16, "look": -0.2, "rh": Vector3(3, 9, 14), "hd": Vector3(0.5, 0.3, -0.8), "lh": Vector3(11, -5, 20), "gd": Vector3(1, 0, 0.1)},
	"cut_back": {"z": 12.8, "fwd": -1.0, "lean": 0.12, "turn": 0.95, "rh": Vector3(-4, 10, 20), "hd": Vector3(-0.35, 0.9, 0.28), "lh": Vector3(8, -2, 20), "step": 5.0},
	"cut_hit": {"z": 11.8, "fwd": 3.0, "lean": 0.42, "turn": -0.2, "rh": Vector3(10, 3, 14), "hd": Vector3(0.98, 0.0, -0.18), "both": 1.0, "step": 7.0},
	"cut_thru": {"z": 12.4, "fwd": 2.0, "lean": 0.3, "turn": -0.95, "rh": Vector3(6, -6, 15), "hd": Vector3(0.1, -0.98, 0.1), "both": 0.6, "lh": Vector3(3, -13, 15), "step": 4.0},
	"cross_wind": {"z": 12.6, "lean": 0.14, "turn": -1.15, "rh": Vector3(2, -8, 20), "hd": Vector3(-0.4, -0.86, 0.3), "lh": Vector3(-4, -11, 18), "gd": Vector3(0, -0.9, 0), "step": -4.0},
	"cross_hit": {"z": 11.8, "fwd": 3.0, "lean": 0.42, "turn": 0.15, "rh": Vector3(10, 2, 14), "hd": Vector3(0.98, 0.0, -0.18), "both": 1.0, "step": -6.0},
	"cross_thru": {"z": 12.6, "fwd": 1.0, "lean": 0.24, "turn": 0.95, "rh": Vector3(4, 10, 16), "hd": Vector3(0.1, 0.98, 0.08), "lh": Vector3(9, -4, 18), "step": -3.0},
	"aim": {"z": 12.2, "lean": 0.10, "turn": -0.35, "nod": -0.05, "rh": Vector3(3, 5, 22), "hd": Vector3(1, 0, -0.02), "both": 1.0, "wide": 5.0, "step": 7.0, "open": 0.15},
	"fired": {"z": 12.0, "fwd": -4.0, "lean": -0.16, "turn": -0.2, "rh": Vector3(-1, 6, 24), "hd": Vector3(0.94, 0.0, 0.32), "both": 1.0, "wide": 5.0, "step": 7.0, "open": 1.0},
	"hip": {"z": 12.8, "lean": 0.18, "turn": 0.25, "rh": Vector3(4, 7, 16), "hd": Vector3(1, 0, 0.02), "both": 1.0, "step": 5.0},
	"hip_kick": {"z": 12.8, "fwd": -2.0, "lean": 0.02, "turn": 0.3, "rh": Vector3(1, 7, 18), "hd": Vector3(0.97, 0, 0.2), "both": 1.0, "step": 5.0},
	"held_up": {"z": 14.4, "fwd": -2.0, "lean": -0.16, "turn": 0.9, "rh": Vector3(-5, 8, 29), "hd": Vector3(-0.6, 0.55, 0.58), "lh": Vector3(8, -4, 24), "step": 5.0, "open": 0.2},
	"held_top": {"z": 15.0, "fwd": -3.0, "lean": -0.26, "turn": 1.25, "rh": Vector3(-6, 9, 31), "hd": Vector3(-0.8, 0.45, 0.4), "lh": Vector3(10, -2, 25), "step": 6.0, "open": 0.5},
	"held_hit": {"z": 10.4, "fwd": 5.0, "lean": 0.62, "turn": -0.4, "rh": Vector3(12, 1, 12), "hd": Vector3(0.96, -0.15, -0.24), "both": 1.0, "step": 9.0, "open": 0.4},
	"held_thru": {"z": 10.8, "fwd": 4.0, "lean": 0.5, "turn": -1.25, "rh": Vector3(5, -9, 12), "hd": Vector3(-0.2, -0.97, 0.05), "lh": Vector3(-4, -12, 15), "step": 6.0, "open": 0.3},
	"crouch": {"z": 8.6, "fwd": -4.0, "lean": 0.75, "nod": -0.35, "rh": Vector3(-5, 9, 13), "hd": Vector3(-0.85, 0.35, -0.12), "lh": Vector3(9, -6, 6), "gd": Vector3(0.5, -0.2, -0.8), "wide": 5.4, "step": 9.0, "open": 0.45},
	"dash": {"z": 9.6, "fwd": 5.0, "lean": 0.98, "nod": -0.5, "rh": Vector3(9, 8, 15), "hd": Vector3(0.92, 0.38, 0.0), "lh": Vector3(-6, -9, 15), "gd": Vector3(-0.8, -0.5, 0.1), "wide": 3.4, "step": 11.0, "open": 0.7},
	"skid": {"z": 10.4, "fwd": -2.0, "lean": 0.12, "turn": -0.9, "side": -0.12, "rh": Vector3(8, -4, 14), "hd": Vector3(0.4, -0.9, -0.1), "lh": Vector3(-4, -11, 14), "gd": Vector3(-0.3, -0.9, -0.2), "wide": 5.6, "step": 9.0, "open": 0.5},
	"hop": {"z": 13.4, "lean": 0.32, "nod": -0.2, "rh": Vector3(2, 9, 20), "hd": Vector3(0.6, 0.5, -0.5), "lh": Vector3(11, -7, 19), "gd": Vector3(0.7, -0.2, -0.6), "wide": 4.0, "step": 6.0, "air": 9.0},
	"strew": {"z": 11.8, "lean": 0.42, "turn": -0.55, "rh": Vector3(-3, 10, 15), "hd": Vector3(0.1, 0.8, -0.5), "lh": Vector3(12, -9, 16), "gd": Vector3(0.6, -0.6, 0.2), "step": 5.0},
	"brace": {"z": 10.4, "fwd": -1.0, "lean": 0.30, "turn": -0.15, "rh": Vector3(5, 5, 17), "hd": Vector3(1, 0, -0.05), "both": 1.0, "wide": 6.4, "step": 7.0, "open": 1.0},
	"vent": {"z": 7.6, "lean": 0.62, "nod": 0.35, "rh": Vector3(9, 6, 16), "hd": Vector3(0.12, 0.05, -0.99), "lh": Vector3(8, -6, 7), "gd": Vector3(0.6, -0.4, -0.6), "wide": 4.6, "step": 6.0, "open": 1.0},
	"hot": {"z": 12.0, "lean": 0.36, "nod": 0.4, "turn": 0.2, "rh": Vector3(7, 9, 15), "hd": Vector3(0.5, 0.3, -0.8), "lh": Vector3(9, 1, 20), "gd": Vector3(0.2, 0.6, 0.6), "step": 4.0, "open": 0.7},
	"stun": {"z": 11.0, "lean": -0.16, "side": 0.30, "nod": -0.2, "rh": Vector3(3, 13, 9), "hd": Vector3(0.4, 0.75, -0.5), "lh": Vector3(9, -1, 20), "gd": Vector3(0, 0.6, 0.6), "wide": 5.6, "step": 4.0, "open": 1.0},
	"rage": {"z": 15.0, "lean": -0.24, "nod": -0.3, "rh": Vector3(2, 12, 24), "hd": Vector3(0.25, 0.5, 0.83), "lh": Vector3(3, -13, 20), "gd": Vector3(0.4, -0.7, -0.3), "wide": 5.6, "step": 0.0, "open": 1.0},
	"knees": {"z": 6.2, "lean": 0.38, "nod": 0.5, "rh": Vector3(9, 9, 8), "hd": Vector3(0.7, 0.65, -0.1), "lh": Vector3(8, -8, 7), "gd": Vector3(0.6, -0.6, -0.4), "step": 4.0, "open": 1.0},
	"dead": {"z": 3.6, "fwd": -4.0, "lean": 1.45, "nod": 0.1, "side": -0.12, "rh": Vector3(16, 12, 3), "hd": Vector3(0.7, 0.7, 0), "lh": Vector3(13, -11, 3), "gd": Vector3(0.8, -0.6, 0), "step": 3.0, "open": 0.6},
}

const MOVES := {
	# quick: the blade lights up as it goes back
	"cut": {"t": 0.95, "link": 0.64, "cue": "dax_edge", "track": 0.32, "rate": 6.5, "go": [0.26, 0.50, 80.0],
		"keys": [[0.24, "cut_back", "out"], [0.38, "cut_back", ""], [0.48, "cut_hit", "in"], [0.58, "cut_thru", "out"], [0.72, "cut_thru", ""], [0.95, "stalk", ""]],
		"hits": [{"at": 0.42, "to": 0.54, "k": "arc", "r": 62.0, "a": [-1.25, 1.2], "dmg": 40.0, "push": 60.0}], "do": [[0.40, "whoosh"]]},
	"cross": {"t": 0.95, "link": 0.64, "cue": "dax_edge", "track": 0.30, "rate": 6.5, "go": [0.24, 0.48, 80.0],
		"keys": [[0.22, "cross_wind", "out"], [0.36, "cross_wind", ""], [0.46, "cross_hit", "in"], [0.56, "cross_thru", "out"], [0.70, "cross_thru", ""], [0.95, "stalk", ""]],
		"hits": [{"at": 0.41, "to": 0.52, "k": "arc", "r": 62.0, "a": [-1.2, 1.25], "dmg": 40.0, "push": 60.0}], "do": [[0.38, "whoosh"]]},
	# steady: a line on the floor, a note that climbs, and then it is through you
	"rail": {"t": 1.25, "link": 1.05, "cue": "dax_charge", "track": 0.62, "rate": 5.0,
		"keys": [[0.24, "aim", "out"], [0.74, "aim", ""], [0.80, "fired", "out"], [1.0, "fired", ""], [1.25, "stalk", ""]],
		"hits": [], "do": [[0.74, "rail"]]},
	# three pips and a shot from the hip
	"snap": {"t": 0.85, "link": 0.62, "cue": "dax_snap", "track": 0.36, "rate": 7.0,
		"keys": [[0.18, "hip", "out"], [0.46, "hip", ""], [0.51, "hip_kick", "out"], [0.85, "stalk", ""]],
		"hits": [], "do": [[0.46, "snap"]]},
	# held: everything he has, behind his head, and he lets you wait for it
	"held": {"t": 1.75, "link": 1.55, "cue": "dax_hold", "track": 1.18, "rate": 3.4, "go": [1.18, 1.38, 120.0],
		"keys": [[0.34, "held_up", "out"], [1.27, "held_top", ""], [1.37, "held_hit", "in"], [1.48, "held_thru", "out"], [1.75, "held_thru", ""]],
		"hits": [{"at": 1.33, "to": 1.46, "k": "arc", "r": 84.0, "a": [-1.45, 1.45], "dmg": 60.0, "push": 130.0}], "do": [[1.28, "whoosh"], [1.38, "cleave"]]},
	# his feet light, and he is behind you
	"dash": {"t": 1.35, "link": 1.0, "cue": "dax_jet", "track": 0.46, "rate": 7.0,
		"keys": [[0.24, "crouch", "out"], [0.56, "crouch", ""], [0.62, "dash", "in"], [0.80, "dash", ""], [0.92, "skid", "out"], [1.08, "skid", ""], [1.35, "stalk", ""]],
		"hits": [], "do": [[0.58, "dash"]]},
	# he hops back and leaves you something to stand in
	"toll": {"t": 1.35, "link": 1.05, "cue": "dax_beep", "track": 0.9, "rate": 3.0,
		"keys": [[0.18, "crouch", ""], [0.34, "hop", "out"], [0.52, "strew", "in"], [0.80, "strew", ""], [1.35, "stalk", ""]],
		"hits": [], "do": [[0.20, "hop"], [0.40, "strew"]]},
	# last phase: he opens the capacitor and leans on the trigger
	"arc": {"t": 3.35, "cue": "dax_charge", "track": 0.40, "rate": 5.0,
		"keys": [[0.30, "aim", "out"], [0.70, "brace", ""], [2.95, "brace", ""], [3.35, "hot", ""]],
		"hits": [], "do": [[0.76, "arc"], [2.95, "spent"]]},
}

const SEQS := [
	[
		{"k": "blade", "moves": ["cut", "cross"], "end": "hot", "far": 135.0},
		{"k": "feint", "moves": ["cut", "held"], "end": "vent", "far": 135.0},
		{"k": "shot", "moves": ["rail"], "end": "hot", "near": 90.0},
		{"k": "close", "moves": ["dash", "cross"], "end": "vent", "near": 70.0},
		{"k": "pips", "moves": ["snap", "rail"], "end": "vent", "near": 60.0},
	],
	[
		{"k": "dark", "moves": ["dash", "cut", "held"], "end": "vent", "near": 60.0},
		{"k": "again", "moves": ["dash", "dash", "cross"], "end": "hot", "near": 60.0},
		{"k": "toll", "moves": ["toll", "rail"], "end": "vent"},
		{"k": "blade", "moves": ["cut", "cross", "rail"], "end": "hot", "far": 135.0},
		{"k": "pips", "moves": ["snap", "snap", "held"], "end": "vent"},
	],
	[
		{"k": "arc", "moves": ["arc"], "end": "vent", "near": 60.0},
		{"k": "trap", "moves": ["toll", "dash", "cut"], "end": "vent"},
		{"k": "round", "moves": ["dash", "dash", "dash"], "end": "vent", "near": 60.0},
		{"k": "blade", "moves": ["cut", "cross", "cut", "rail"], "end": "hot", "far": 135.0},
		{"k": "last", "moves": ["snap", "snap", "arc"], "end": "vent", "near": 60.0},
	],
]

const OPENS := {
	"hot": {"t": 1.5, "spot": "front", "pose": "hot"},        # the rails glow and he can't hold them
	"vent": {"t": 2.0, "spot": "any", "pose": "vent"},        # the capacitor stands open
	"fuse": {"t": 2.7, "spot": "any", "pose": "stun"},        # shot while it stood open: it goes
}
const SAY := ["Lights cost extra.", "Fine. Take all of it."]
const CYAN := Color(0.31, 0.90, 1.0)
const FLOODS := [Vector2(-0.32, -0.20), Vector2(0.0, -0.24), Vector2(0.32, -0.20), Vector2(-0.32, 0.30), Vector2(0.0, 0.26), Vector2(0.32, 0.30)]
const FAR := 620.0
const RAIL_DMG := 52.0
const SNAP_DMG := 28.0
const DASH := 900.0
const DASH_DMG := 42.0
const TOLL_T := 1.35
const TOLL_R := 34.0
const TOLL_DMG := 40.0
const LINK_DMG := 26.0
const ARC_T := [0.76, 2.95]
const ARC_W := 1.15              # rad either side of where you stood
const ARC_DMG := 36.0
const BURN := 0.55               # s of it a crate stands
const FUSE := 0.045              # of his health, into the open pack

var shots: Array = []            # {a, b, t, w}: light still in the air
var links: Array = []            # {a, b, t, T}: from one mine to the next
var arc := {}                    # {a0, s, t, took, cd}
var heat := 0.0
var breakers: Array = []
var burnt := {}
var beep := 0.0
var toy := 0.0

func _init(duel):
	super(duel)
	gate = "vx_dax_gate"
	col = Color("#8fe9ff")
	glow_ = CYAN
	lamp = 0.12
	stride = 0.17

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	var k := 0
	for f in [Vector2(-0.27, -0.10), Vector2(0.27, -0.10), Vector2(-0.12, 0.22), Vector2(0.14, 0.24), Vector2(-0.38, 0.24), Vector2(0.39, 0.22)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-8, 8), rnd(-6, 6))
		if room_for(p, 60.0):
			block(p, Vector2(46, 26), "vx_dax_crate_%d" % (k % 3), "vx_dax_crate_x")
		k += 1
	for x in [-0.30, -0.10, 0.10, 0.30]:
		breakers.append(Vector2(c.x + r.size.x * x, r.position.y + 5.0))
	var at: Vector2 = (breakers[1] as Vector2) + Vector2(4, 34)
	d.yaw = -PI * 0.5
	return at

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0 or d.phase == 0:
		return lc
	return [Color(0.35, 0.55, 0.9), float(lc[1]) * 0.35, lc[2]] if d.phase == 1 else [Color(1.0, 0.24, 0.18), float(lc[1]) * 0.75, lc[2]]

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("dax_vent", -2.0)

func halt():
	super()
	links = []
	arc = {}

func reset():
	super()
	halt()
	shots = []
	burnt = {}
	heat = 0.0
	s.relight()

func turned(n: int):
	super(n)
	sound("dax_down" if n == 1 else "dax_fuse", 0.0)
	s.relight()                   # one: the lights go. Two: the red ones come on
	for p in breakers:
		for i in range(3):
			s.acts.chips(p + Vector2(0, 6), Vector2.DOWN, 3, 26.0, "vx_act_spark", 1.2)

func over():
	super()
	sound("dax_down", 0.0)
	s.relight()

func fallen():
	sound("dax_step", 0.0, 0.7)

func opening(k: String):
	super(k)
	heat = 1.0
	if k == "fuse":
		sound("dax_fuse", 0.0)
		kick({"lean": -2.4, "side": 1.4, "z": 20.0})
		for i in range(8):
			s.acts.chips(d.at, Vector2.from_angle(TAU * i / 8.0), 2, 30.0, "vx_act_spark", 1.3)
	else:
		sound("dax_vent", -1.0)

func closed(k: String):
	super(k)
	heat = 0.2

func showing() -> String:
	return "any" if not arc.is_empty() else ""

func torso() -> String:
	return "torso_1" if str(d.opened.get("k", "")) == "fuse" or gone >= 0.0 else "torso_0"

func spots() -> Array:
	if o.is_empty():
		return []
	var pack := Body.on_chest(o, PACK + Vector3(-1, 0, 6))
	var core := Body.on_chest(o, Vector3(4, 0, 7.4))
	match str(d.opened.get("k", "")):
		"hot":
			return [core]
		"fuse":
			return [core, pack]
	return [pack]

func took(dmg: float):
	if arc.is_empty():
		return
	arc.took = float(arc.took) + dmg
	if float(arc.took) > float(d.e.max_hp) * FUSE:
		arc = {}
		d.open_up("fuse")

func muzzle() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * MUZZLE * VOX + Vector3(0, 0, 4.0)

func _shoot(far: float, w: float, dmg: float, breaks: bool):
	var a: float = d.yaw
	var l := reach_of(d.at, a, far)
	var bl := struck(d.at, a, far)
	shots.append({"a": d.at + fwd() * 34.0, "b": d.at + fwd() * maxf(40.0, l), "t": 0.0, "w": w})
	line_hit(d.at, a, l, w, dmg, 80.0)
	var end: Vector2 = d.at + fwd() * l
	s.acts.chips(end, -fwd(), 5, 18.0, "vx_act_spark", 1.3)
	s.acts.smoke(end, 18.0, 1.0)
	if breaks and not bl.is_empty():
		smash(bl)

func event(n: String):
	match n:
		"whoosh":
			sound("dax_swish", -1.0)
		"cleave":
			s.shake = maxf(s.shake, 0.4)
			smash_near(d.at + fwd() * 44.0, 26.0)
			dust(d.at + fwd() * 40.0, 24.0, 8, false)
		"rail":
			sound("dax_rail", 0.0)
			heat = 1.0
			s.shake = maxf(s.shake, 0.55)
			kick({"lean": -2.0, "z": -14.0})
			_shoot(FAR, 9.0, RAIL_DMG, true)
			dust(d.at - fwd() * 8.0, 12.0, 6, false)
		"snap":
			sound("dax_rail", -7.0, 1.5)
			heat = maxf(heat, 0.5)
			kick({"lean": -1.0})
			_shoot(FAR, 6.0, SNAP_DMG, false)
		"dash":
			sound("dax_dash", 0.0)
			run = {"a": d.yaw, "left": clampf(d.to_you().length() + 74.0, 150.0, 300.0), "hit": false}
			dust(d.at, 14.0, 8, false)
		"hop":
			sound("dax_dash", -8.0, 1.3)
		"strew":
			_strew()
		"arc":
			sound("dax_arc", 0.0)
			var sd := 1.0 if rnd(0, 1) < 0.5 else -1.0
			arc = {"a0": d.yaw, "s": sd, "t": 0.0, "took": 0.0, "cd": 0.0}
		"spent":
			arc = {}

## A line of them, the middle one under you.
func _strew():
	sound("dax_beep", 0.0)
	var n: int = 3 + d.phase
	var mid: Vector2 = lead(0.35)
	var a: float = d.yaw + PI * 0.5 + rnd(-0.5, 0.5)
	var last := Vector2.INF
	for i in range(n):
		var p := mid + Vector2.from_angle(a) * (i - (n - 1) * 0.5) * 66.0 + Vector2.from_angle(d.yaw) * rnd(-22, 22)
		p = p.clamp(d.box.position + Vector2(20, 24), d.box.end - Vector2(20, 16))
		if last != Vector2.INF and last.distance_to(p) < 40.0:
			continue
		mark(p, TOLL_R, TOLL_T, TOLL_DMG, "toll", 90.0)
		marks[-1].from = d.at + fwd() * 14.0
		if last != Vector2.INF:
			links.append({"a": last, "b": p, "t": 0.0, "T": TOLL_T})
		last = p

func landed_on(m: Dictionary):
	sound("dax_blow", -3.0)
	s.shake = maxf(s.shake, 0.5)
	dust(m.p, 18.0, 8)
	shots.append({"a": m.p, "b": m.p, "t": 0.0, "w": 0.0})
	smash_near(m.p, 12.0)

func tick(n: String, mt: float, dt: float) -> bool:
	if n == "toll" and mt > 0.20 and mt < 0.50:
		d.walk(-fwd() * 330.0 * dt)
	elif n == "dash" and not run.is_empty():
		_rush(dt)
		d.mt = minf(d.mt, 0.72)
		if run.is_empty():
			d.mt = 0.80
		return true
	elif n == "arc" and not arc.is_empty():
		_sweep(dt)
	return false

func _rush(dt: float):
	var f := Vector2.from_angle(float(run.a))
	var far := minf(float(run.left), DASH * dt)
	while far > 0.0:
		var st := minf(8.0, far)
		far -= st
		run.left = float(run.left) - st
		var was: Vector2 = d.at
		d.walk(f * st)
		if d.at.distance_to(was) < st * 0.4:
			var bl := struck(was, float(run.a), 30.0)
			if bl.is_empty():
				run.left = 0.0
				break
			smash(bl, -3.0)
		if not run.hit and s.player.p.distance_to(d.at) < 21.0:
			run.hit = true
			d.strike(DASH_DMG, 90.0)
		for a in s.allies:
			if not a.down and (a.p as Vector2).distance_to(d.at) < 18.0:
				s.hurt_ally(a, d.bite(DASH_DMG) * dt * 10.0, d.at)
	if fmod(float(s.t), 0.05) < dt:
		s.acts.smoke(d.at, 6.0, 0.7)
	if float(run.left) <= 0.0:
		run = {}
		d.yaw = d.yaw + clampf(angle_difference(d.yaw, d.to_you().angle()), -2.2, 2.2)
		dust(d.at, 12.0, 6, false)

func _beam_at(u: float) -> float:
	return float(arc.a0) + float(arc.s) * lerpf(-ARC_W, ARC_W, u)

func _sweep(dt: float):
	arc.t = float(arc.t) + dt
	arc.cd = maxf(0.0, float(arc.cd) - dt)
	var u := clampf(float(arc.t) / (float(ARC_T[1]) - float(ARC_T[0])), 0.0, 1.0)
	d.yaw = lerp_angle(d.yaw, _beam_at(u), minf(1.0, dt * 14.0))
	heat = 1.0
	var l := reach_of(d.at, d.yaw, FAR)
	var bl := struck(d.at, d.yaw, FAR)
	if not bl.is_empty():
		var k := blocks.find(bl)
		burnt[k] = float(burnt.get(k, 0.0)) + dt
		if float(burnt[k]) > BURN:
			burnt.erase(k)
			smash(bl, -3.0)
	if fmod(float(s.t), 0.06) < dt:
		s.acts.chips(d.at + fwd() * l, -fwd(), 2, 14.0, "vx_act_spark", 1.2)
	if float(arc.cd) <= 0.0 and line_hit(d.at, d.yaw, l, 7.0, ARC_DMG, 60.0):
		arc.cd = 0.6

func step(dt: float):
	super(dt)
	heat = maxf(0.0, heat - dt * 0.4)
	for x in shots:
		x.t = float(x.t) + dt
	shots = shots.filter(func(x): return float(x.t) < 0.42)
	beep -= dt
	if not links.is_empty() or not marks.is_empty():
		if beep <= 0.0:
			var left := 9.0
			for m in marks:
				left = minf(left, float(m.T) - float(m.t))
			beep = 0.06 + 0.16 * left
			sound("dax_beep", -9.0)
	for x in links.duplicate():
		x.t = float(x.t) + dt
		if float(x.t) >= float(x.T):
			links.erase(x)
			var y: Vector2 = x.b - x.a
			line_hit(x.a, y.angle(), y.length(), 7.0, LINK_DMG, 40.0)

func due(p: Vector2) -> float:
	var t := super(p)
	var y: Vector2 = p - d.at
	match d.mv:
		"rail", "snap":
			var at := 0.74 if d.mv == "rail" else 0.46
			if d.mt < at and in_line(p, d.at, d.yaw, reach_of(d.at, d.yaw, FAR), 11.0):
				t = minf(t, at - d.mt)
		"dash":
			if d.mt < 0.58 or not run.is_empty():
				if in_line(p, d.at, d.yaw, 300.0, 22.0):
					t = minf(t, maxf(0.0, 0.58 - d.mt) + maxf(0.0, y.length() - 20.0) / DASH)
		"arc":
			if not arc.is_empty():
				var g := angle_difference(d.yaw, y.angle()) * float(arc.s)
				if g > -0.05 and p.distance_to(d.at) < reach_of(d.at, y.angle(), FAR) + 12.0:
					t = minf(t, maxf(0.0, g - 0.08) / (2.0 * ARC_W / 2.19))
	for x in links:
		var z: Vector2 = x.b - x.a
		if in_line(p, x.a, z.angle(), z.length(), 9.0):
			t = minf(t, float(x.T) - float(x.t))
	return t

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, -PI * 0.5, minf(1.0, dt * 4.0))
	show_("work_a" if fmod(float(s.t), 1.4) < 0.8 else "work_b")
	toy -= dt
	if toy <= 0.0:
		toy = rnd(0.5, 1.6)
		s.acts.chips(d.at + Vector2(-8, -22), Vector2.DOWN, 3, 24.0, "vx_act_spark", 1.0)

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 260.0:
		sound("dax_step", -13.0)

func posed(dt: float):
	if d.mv in ["cut", "cross", "held", "dash"] and dt > 0.0 and d.mt > 0.3:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * 20.0 * VOX, 0.16])

func parts() -> Array:
	var out: Array = []
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	out.append(["vx_dax_gun_1" if heat > 0.45 else "vx_dax_gun_0", hr, Limbs.aim(hd, (o.way as Basis).x if absf(hd.z) > 0.8 else Vector3(0, 0, 1)), GRIP, 0.4, hr + hd * 7.0 * VOX])
	var ch: Basis = o.chest
	var open_ := clampf(float(o.q.open), 0.0, 1.0)
	out.append(["vx_dax_pack", Body.on_chest(o, PACK), ch, Vector3.ZERO, 0.0, Body.on_chest(o, PACK + Vector3(0, 0, 6))])
	for sd in [-1.0, 1.0]:
		var w := ch * Basis(Vector3(0, 0, 1), -sd * (0.1 + 2.0 * open_)) * Basis(Vector3(1, 0, 0), -sd * 0.25 * open_)
		var h := Body.on_chest(o, PACK + Vector3(-2.4, sd * 4.0, -0.8))
		out.append(["vx_dax_fin", h, Basis(w.x, w.y * sd, w.z), Vector3(0, 2.0, 0), 0.2, h + w * Vector3(0, -sd * 2.0, 8.0) * VOX])
	return out

func draw_more(v):
	var tt := float(s.t)
	for i in range(breakers.size()):
		var p: Vector2 = breakers[i]
		var bad: bool = d.phase >= 1 and i % 2 == 0 or d.phase >= 2
		v.put("vx_dax_breaker_1" if bad and gone < 0.0 else "vx_dax_breaker_0", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if bad and fmod(tt * 3.1 + i * 1.7, 2.0) < 0.14:
			v.add_light(p + Vector2(0, 14), 26.0, 110.0, CYAN, 2.4)
	for f in FLOODS:                             # the hold's own lights, high up
		var p: Vector2 = (d.box as Rect2).get_center() + (d.box as Rect2).size * f
		if d.phase == 0 or gone >= 0.0:
			v.add_light(p, 90.0, 230.0, Color(0.86, 0.93, 1.0), 0.95)
		elif d.phase == 2:
			v.add_light(p, 90.0, 220.0, Color(1.0, 0.22, 0.16), 1.0 + 0.35 * sin(tt * 3.4 + (f as Vector2).x * 9.0))
	for m in marks:
		var u := clampf(float(m.t) / 0.34, 0.0, 1.0)
		var p: Vector2 = (m.get("from", m.p) as Vector2).lerp(m.p, u)
		v.put("vx_dax_toll", p, tt * 4.0 * (1.0 - u), 1.0, Color(0, 0, 0, 1), 46.0 * sin(u * PI), p.y)
		if u >= 1.0 and fmod(float(m.t) * (3.0 + 9.0 * float(m.t) / float(m.T)), 1.0) < 0.5:
			v.add_light(p, 12.0, 60.0, CYAN, 1.8)
	var c: Color = v.energy(CYAN, -0.1)
	for x in links:
		if float(x.t) > 0.40:
			Energy.bolt(v, x.a, x.b, c, int(tt * 14.0) + int((x.a as Vector2).x), 0.35 + 0.5 * float(x.t) / float(x.T), 7.0)
	for x in shots:
		var u: float = float(x.t) / 0.42
		if float(x.w) <= 0.0:
			Blasts.fire(v, x.a, u, 30.0)
			Energy.impact(v, x.a, 26.0, 0.0, u, c, 6.0)
			v.add_light(x.a, 20.0, 130.0, CYAN, 4.0 * (1.0 - u))
			continue
		if u < 0.6:
			Energy.beam(v, x.a, x.b, c, tt, float(x.w) * (1.0 - u), 30.0, "beam", maxf((x.a as Vector2).y, (x.b as Vector2).y) + 2.0)
		Energy.impact(v, x.b, 16.0, 0.0, u, c, 24.0)
		var n := int((x.a as Vector2).distance_to(x.b) / 70.0) + 1
		for i in range(mini(n, 7)):
			v.add_light((x.a as Vector2).lerp(x.b, (i + 0.5) / n), 26.0, 90.0, CYAN, 2.6 * (1.0 - u))
	if o.is_empty():
		return
	var op := clampf(float(o.q.open), 0.0, 1.0)
	var pk := Body.on_chest(o, PACK + Vector3(-3, 0, 6))
	if gone < 1.8:
		v.add_light(Vector2(pk.x, pk.y), pk.z, 24.0 + 36.0 * op, CYAN, 0.3 + 0.7 * op)
	if str(d.opened.get("k", "")) in ["vent", "hot", "fuse"]:
		for i in range(3):                           # what it breathes out
			var u := fmod(tt * 1.3 + i * 0.33, 1.0)
			Energy.puff(v, Vector2(pk.x, pk.y) - fwd() * 14.0 * u, u, 0.6, v.energy(Color(0.7, 0.9, 1.0), -0.3), pk.z + 16.0 * u, d.at.y - 1.0)
	if d.mv in ["rail", "arc"] and d.mt < 0.76:
		var m := muzzle()
		var k: float = d.mt / 0.76
		v.add_light(Vector2(m.x, m.y), m.z, 20.0 + 60.0 * k, CYAN, 2.0 * k)
		Energy.orb(v, Vector2(m.x, m.y), 1.0 + 4.0 * k * k, c, tt, m.z, d.at.y + 6.0)
	if d.mv == "dash" and (d.mt < 0.56 or not run.is_empty()):
		for k in ["l", "r"]:
			var kn: Vector3 = o["an_" + k]
			Energy.exhaust(v, Vector2(kn.x, kn.y) - fwd() * 6.0, d.yaw + PI, 0.35 if run.is_empty() else 0.8, tt, c, kn.z + 6.0, d.at.y - 2.0)
		v.add_light(d.at - fwd() * 14.0, 10.0, 80.0, CYAN, 1.6)
	if not arc.is_empty():
		var m := muzzle()
		var far := reach_of(d.at, d.yaw, FAR)
		var b: Vector2 = d.at + fwd() * maxf(44.0, far)
		Energy.beam(v, Vector2(m.x, m.y), b, c, tt, 7.0 + sin(tt * 40.0), m.z - 6.0, "beam", maxf(m.y, b.y) + 2.0)
		Energy.impact(v, b, 18.0, 0.0, fmod(tt * 5.0, 1.0), c, 22.0)
		for i in range(6):
			v.add_light(Vector2(m.x, m.y).lerp(b, i / 5.0), 26.0, 84.0, CYAN, 1.8)

func draw_marks(ci: CanvasItem, _tan_v: float):
	if d.mv == "rail" and d.mt < 0.74 or d.mv == "snap" and d.mt < 0.46:
		lane(ci, d.at, d.yaw, reach_of(d.at, d.yaw, FAR), 9.0 if d.mv == "rail" else 5.0, d.mt / (0.74 if d.mv == "rail" else 0.46))
	elif d.mv == "dash" and d.mt < 0.58:
		lane(ci, d.at, d.yaw, minf(reach_of(d.at, d.yaw, 300.0, true), clampf(d.to_you().length() + 74.0, 150.0, 300.0)), 16.0, d.mt / 0.58)
	elif d.mv == "arc":
		if arc.is_empty() and d.mt < float(ARC_T[0]):
			d.fan(ci, d.at, 210.0, d.yaw - ARC_W, d.yaw + ARC_W, d.mt / float(ARC_T[0]))
