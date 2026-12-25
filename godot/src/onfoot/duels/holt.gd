extends "res://src/onfoot/duels/fighter.gd"
## Fleet Admiral Holt, in the vault of her own ship (stations/vault_raid.gd puts
## the fight there; onfoot/duel.gd runs it). She is sixty and she isn't fast, but
## the ship does what she says. First her cutlass and the wall guns she calls
## in; then the blast doors: they come up out of the deck, they stop a broadside,
## and a broadside brings them down. Last, the Light itself: she turns the dial,
## and two beams go round like a lighthouse's. Only a door will stop one.
## What to shoot: her sword arm; then her wall guns, two at a time, and what is
## broken stays quiet; then the dial.
## She does not die of it: beaten, she kneels.
## Models: art/voxel/pipeline/boss_holt.py.

const HP := 9000.0
const HARD := 1.5
const WIDE := 12.0
const BODY := 9.0
const REACH := 62.0
const SPEED := 74.0
const CRACKED := "dazzled"

const SPEC := {"n": "vx_holt_", "hip": 2.4, "thigh": 8.0, "shin": 8.0, "ankle": 1.5, "waist": 2.2, "shoulder": Vector3(0, 5.9, 10.8), "arm": 6.8, "fore": 9.0,
	"neck": Vector3(0.3, 0, 12.8), "sock": 5.0, "pad": Vector3(0, -0.6, 4.6), "fork": -2.6,
	"thick": {"arm": 3.5, "fore": 4.5, "thigh": 4.0, "shin": 4.5}, "long": {"arm": 6.8, "fore": 7.8, "thigh": 8.0, "shin": 8.0}}

const POSES := {
	# both hands on the pommel, the point on the deck
	"rest": {"z": 16.6, "lean": -0.05, "rh": Vector3(9, 1, 19), "hd": Vector3(0.04, 0, -1), "both": 1.0, "wide": 3.6, "step": 0.5},
	"stalk": {"z": 15.0, "lean": 0.10, "turn": -0.2, "rh": Vector3(7, 7, 18), "hd": Vector3(0.75, -0.1, 0.62), "lh": Vector3(5, -7, 17), "gd": Vector3(0.7, 0.2, 0.6), "wide": 4.0, "step": -4.0},
	"cut_back": {"z": 14.4, "lean": 0.06, "turn": 0.95, "rh": Vector3(-5, 10, 25), "hd": Vector3(-0.5, 0.6, 0.65), "lh": Vector3(7, -6, 17), "gd": Vector3(0.7, 0, 0.7), "wide": 4.2, "step": 5.0},
	"cut_hit": {"z": 13.2, "fwd": 3.0, "lean": 0.36, "turn": -0.2, "rh": Vector3(12, 2, 15), "hd": Vector3(0.98, 0, -0.18), "lh": Vector3(-3, -9, 17), "gd": Vector3(0.2, -0.6, 0.7), "step": 7.0},
	"cut_thru": {"z": 13.8, "fwd": 2.0, "lean": 0.22, "turn": -0.95, "rh": Vector3(6, -8, 14), "hd": Vector3(0.05, -0.98, -0.1), "lh": Vector3(-5, -9, 18), "gd": Vector3(-0.1, -0.6, 0.8), "step": 5.0},
	"rip_back": {"z": 14.4, "lean": 0.08, "turn": -1.05, "rh": Vector3(2, -7, 19), "hd": Vector3(-0.4, -0.8, 0.4), "lh": Vector3(-5, -9, 18), "gd": Vector3(-0.1, -0.6, 0.8), "wide": 4.2, "step": -4.0},
	"rip_hit": {"z": 13.2, "fwd": 3.0, "lean": 0.32, "turn": 0.15, "rh": Vector3(12, 2, 17), "hd": Vector3(0.98, 0, -0.1), "lh": Vector3(-2, -9, 18), "gd": Vector3(0.3, -0.6, 0.7), "step": -6.0},
	"rip_thru": {"z": 14.2, "lean": 0.12, "turn": 0.95, "rh": Vector3(3, 12, 22), "hd": Vector3(0.05, 0.9, 0.42), "lh": Vector3(6, -6, 18), "gd": Vector3(0.7, 0, 0.7), "step": -3.0},
	"point_back": {"z": 13.2, "fwd": -4.0, "lean": 0.12, "turn": 0.8, "rh": Vector3(-6, 7, 19), "hd": Vector3(1, -0.04, 0), "lh": Vector3(9, -3, 20), "gd": Vector3(0.6, 0.3, 0.7), "wide": 4.0, "step": -9.0},
	"point_hit": {"z": 11.6, "fwd": 7.0, "lean": 0.52, "turn": -0.5, "nod": -0.3, "rh": Vector3(16, 1, 17), "hd": Vector3(1, 0, -0.03), "lh": Vector3(-6, -9, 20), "gd": Vector3(-0.6, -0.5, 0.6), "wide": 3.6, "step": 12.0},
	# the slate up, and the blade says where
	"order": {"z": 15.6, "lean": -0.02, "turn": 0.35, "nod": 0.1, "rh": Vector3(4, 10, 14), "hd": Vector3(0.5, 0.3, -0.8), "lh": Vector3(9, -2, 23), "gd": Vector3(0.3, 0.1, 0.95), "wide": 4.2, "step": 3.0},
	"mark": {"z": 14.4, "fwd": 2.0, "lean": 0.18, "turn": -0.35, "rh": Vector3(12, 5, 25), "hd": Vector3(0.96, 0, 0.26), "lh": Vector3(6, -6, 20), "gd": Vector3(0.4, 0, 0.9), "wide": 4.6, "step": 6.0},
	"heave": {"z": 16.8, "lean": -0.12, "nod": -0.1, "rh": Vector3(5, 9, 32), "hd": Vector3(0.1, 0.1, 1), "lh": Vector3(9, -2, 23), "gd": Vector3(0.3, 0.1, 0.95), "wide": 4.6, "step": 3.0},
	"drop": {"z": 13.0, "fwd": 2.0, "lean": 0.36, "turn": -0.2, "rh": Vector3(12, 4, 12), "hd": Vector3(0.6, 0.1, -0.8), "lh": Vector3(7, -5, 18), "gd": Vector3(0.5, 0, 0.85), "wide": 5.0, "step": 6.0},
	"spin": {"z": 13.0, "fwd": 2.0, "lean": 0.28, "turn": -0.7, "rh": Vector3(12, 8, 15), "hd": Vector3(0.9, 0.4, -0.05), "lh": Vector3(-6, -9, 18), "gd": Vector3(-0.6, -0.6, 0.5), "wide": 5.6, "step": -5.0},
	"dial": {"z": 14.0, "lean": 0.30, "nod": 0.2, "rh": Vector3(9, 3, 18), "hd": Vector3(0.15, 0.2, 1), "lh": Vector3(10, -3, 17), "gd": Vector3(0.6, 0.2, 0.7), "wide": 5.4, "step": 3.0},
	"reload": {"z": 13.6, "lean": 0.30, "nod": 0.42, "turn": 0.1, "rh": Vector3(6, 8, 12), "hd": Vector3(0.5, 0.2, -0.85), "lh": Vector3(9, -1, 17), "gd": Vector3(0.3, 0.3, 0.9), "wide": 4.4, "step": 3.0},
	"stuck": {"z": 12.4, "fwd": 2.0, "lean": 0.54, "nod": 0.05, "rh": Vector3(12, 3, 15), "hd": Vector3(0.35, 0, -0.95), "both": 1.0, "wide": 5.2, "step": 6.0},
	"stun": {"z": 12.4, "lean": -0.12, "side": -0.30, "nod": 0.2, "rh": Vector3(2, 13, 10), "hd": Vector3(0.5, 0.7, -0.5), "lh": Vector3(6, -2, 27), "gd": Vector3(0, 0.6, 0.7), "wide": 5.6, "step": 5.0},
	"rage": {"z": 16.8, "lean": -0.16, "nod": -0.25, "rh": Vector3(4, 10, 31), "hd": Vector3(0.1, 0.1, 1), "lh": Vector3(6, -10, 20), "gd": Vector3(0.4, -0.4, 0.8), "wide": 5.0, "step": 0.0},
	"knees": {"z": 7.4, "lean": 0.22, "nod": 0.35, "rh": Vector3(10, 2, 15), "hd": Vector3(0.1, 0, -1), "both": 1.0, "wide": 4.2, "step": 5.0},
	"kneel": {"z": 7.4, "lean": 0.22, "nod": 0.35, "rh": Vector3(10, 2, 15), "hd": Vector3(0.1, 0, -1), "both": 1.0, "wide": 4.2, "step": 5.0},
	# afterwards: the cutlass away, and a sheet of paper in her hands
	"read": {"z": 16.2, "lean": 0.06, "nod": 0.42, "rh": Vector3(8, 4, 21), "hd": Vector3(0.5, -0.1, 0.85), "lh": Vector3(8, -4, 21), "gd": Vector3(0.5, 0.1, 0.85), "wide": 3.4, "step": 1.0},
	"stand": {"z": 16.6, "lean": -0.04, "rh": Vector3(1, 8, 13), "hd": Vector3(0.1, 0.1, -1), "lh": Vector3(1, -8, 13), "gd": Vector3(0.2, -0.1, -0.9), "wide": 3.4, "step": 0.5},
	"dead": {"z": 7.4, "lean": 0.22, "nod": 0.35, "rh": Vector3(10, 2, 15), "hd": Vector3(0.1, 0, -1), "both": 1.0, "wide": 4.2, "step": 5.0},
}

const MOVES := {
	# quick, by the book: out, and back
	"cut": {"t": 1.43, "link": 1.08, "cue": "holt_draw", "track": 0.57, "rate": 5.5, "go": [0.64, 0.86, 74.0],
		"keys": [[0.59, "cut_back", "out"], [0.80, "cut_back", ""], [0.90, "cut_hit", "in"], [1.00, "cut_thru", "out"], [1.16, "cut_thru", ""], [1.43, "stalk", ""]],
		"hits": [{"at": 0.84, "to": 0.95, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 36.0, "push": 60.0}], "do": [[0.81, "whoosh"]]},
	"back": {"t": 1.41, "link": 1.06, "cue": "holt_draw", "track": 0.53, "rate": 5.5, "go": [0.60, 0.82, 74.0],
		"keys": [[0.55, "rip_back", "out"], [0.76, "rip_back", ""], [0.86, "rip_hit", "in"], [0.96, "rip_thru", "out"], [1.10, "rip_thru", ""], [1.41, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.91, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 36.0, "push": 60.0}], "do": [[0.77, "whoosh"]]},
	# steady: the point, and all of her behind it
	"point": {"t": 1.70, "link": 1.40, "cue": "holt_step", "track": 0.78, "rate": 4.6, "go": [0.87, 1.07, 165.0],
		"keys": [[0.52, "point_back", "out"], [1.01, "point_back", ""], [1.13, "point_hit", "in"], [1.39, "point_hit", ""], [1.70, "stalk", ""]],
		"hits": [{"at": 1.05, "to": 1.21, "k": "arc", "r": 80.0, "a": [-0.3, 0.3], "dmg": 46.0, "push": 100.0}], "do": [[0.99, "whoosh"]]},
	# held far too long, then all the way round
	"about": {"held": 1, "t": 2.11, "cue": "holt_order", "track": 1.25, "rate": 3.0, "go": [1.34, 1.54, 80.0],
		"keys": [[0.38, "heave", "out"], [1.38, "heave", ""], [1.58, "spin", "in"], [1.78, "spin", ""], [2.11, "stuck", ""]],
		"hits": [{"at": 1.52, "to": 1.66, "k": "disc", "r": 86.0, "dmg": 54.0, "push": 130.0}], "do": [[1.44, "whoosh"], [1.56, "ring"]]},
	# the wall guns: one after another, each along its line
	"guns": {"t": 2.35, "link": 2.05, "cue": "holt_order", "track": 0.40, "rate": 4.0,
		"keys": [[0.30, "order", "out"], [0.56, "order", ""], [0.68, "mark", "out"], [1.60, "mark", ""], [2.35, "stalk", ""]],
		"hits": [], "do": [[0.56, "line"], [0.90, "line"], [1.24, "line"]]},
	# shells, where you are and where you are going
	"shells": {"t": 2.10, "link": 1.80, "cue": "holt_order", "track": 0.40, "rate": 4.0,
		"keys": [[0.30, "order", "out"], [0.50, "order", ""], [0.62, "heave", "out"], [1.00, "heave", ""], [1.12, "drop", "in"], [1.60, "drop", ""], [2.10, "stalk", ""]],
		"hits": [], "do": [[0.50, "shell"], [0.72, "shell"], [0.94, "shell"], [1.16, "shell"]]},
	# second phase: the blast doors
	"doors": {"t": 1.55, "link": 1.35, "cue": "holt_klaxon", "track": 0.30, "rate": 3.0,
		"keys": [[0.30, "order", "out"], [0.60, "heave", "out"], [1.10, "heave", ""], [1.55, "stalk", ""]],
		"hits": [], "do": [[0.34, "raise"]]},
	# ... and everything the ship has on that side
	"broadside": {"t": 3.70, "cue": "holt_klaxon", "track": 0.50, "rate": 3.0,
		"keys": [[0.34, "heave", "out"], [0.80, "heave", ""], [0.92, "drop", "in"], [1.50, "mark", ""], [3.20, "mark", ""], [3.70, "reload", ""]],
		"hits": [], "do": [[0.40, "side"]]},
	# last phase: the dial
	"beam": {"t": 6.40, "cue": "holt_light", "track": 0.0,
		"keys": [[0.70, "dial", "out"], [5.80, "dial", ""], [6.40, "stuck", ""]],
		"hits": [], "do": [[0.02, "walk"], [1.10, "open"], [5.70, "shut"]]},
	"flare": {"t": 2.30, "link": 2.05, "cue": "holt_light", "track": 0.40, "rate": 3.0,
		"keys": [[0.40, "heave", "out"], [0.84, "heave", ""], [0.96, "drop", "in"], [1.70, "drop", ""], [2.30, "stalk", ""]],
		"hits": [], "do": [[0.94, "burst"], [1.44, "burst"]]},
}

const SEQS := [
	[
		{"k": "drill", "moves": ["cut", "back"], "end": "reload", "far": 135.0},
		{"k": "point", "moves": ["point"], "end": "stuck", "near": 55.0, "reach": true},
		{"k": "guns", "moves": ["guns"], "end": "reload", "near": 70.0},
		{"k": "shells", "moves": ["shells", "point"], "end": "stuck", "near": 60.0},
		{"k": "feint", "moves": ["cut", "about"], "end": "stuck", "far": 135.0},
	],
	[
		{"k": "side", "moves": ["doors", "broadside"], "end": "reload"},
		{"k": "drill", "moves": ["cut", "back", "point"], "end": "stuck", "far": 140.0},
		{"k": "guns", "moves": ["guns", "point"], "end": "stuck", "near": 60.0},
		{"k": "shut", "moves": ["doors", "shells", "about"], "end": "stuck"},
		{"k": "cross", "moves": ["point", "back"], "end": "stuck", "near": 60.0, "reach": true},
	],
	[
		{"k": "light", "moves": ["doors", "beam"], "end": "stuck"},
		{"k": "flare", "moves": ["flare", "point"], "end": "stuck", "near": 50.0},
		{"k": "cross", "moves": ["point", "about"], "end": "stuck", "near": 60.0, "reach": true},
		{"k": "side", "moves": ["doors", "broadside"], "end": "reload"},
		{"k": "drill", "moves": ["cut", "back", "about"], "end": "stuck", "far": 140.0},
		{"k": "guns", "moves": ["guns", "flare"], "end": "reload", "near": 60.0},
	],
]

const OPENS := {
	"reload": {"t": 3.5, "spot": "front", "pose": "reload"},    # reading the slate while the guns load
	"stuck": {"t": 3.5, "spot": "any", "pose": "stuck"},        # the point is in the deck, and she is sixty
	"dazzled": {"t": 3.5, "spot": "any", "pose": "stun"},       # shot with her hands on the dial
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"arm": ["fore_r", "fist_r", "cutlass"], "stagger": ["torso"]}      # which of its parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "arm", "hp": 0.09, "in": BLADE_IN, "open": ["reload", "stuck", "dazzled"]}],
	[{"k": "gun_a", "hp": 0.05, "own": true, "world": true, "r": 18.0}, {"k": "gun_b", "hp": 0.05, "own": true, "world": true, "r": 18.0}],
	[{"k": "dial", "hp": 0.07, "own": true, "world": true, "r": 26.0, "size": 16.0}],
]
const BLADE_IN := {"cut": [0.3, 9.0], "back": [0.3, 9.0], "point": [0.3, 9.0], "about": [0.35, 9.0]}
const FALLS := ["shell"]
const AGAIN := ["On your feet. We'll take it from the first command.", "Again, then. The ship has all day."]
const SAY := ["", ""]             # the chapter's own lines (turned())
const AMBER := Color(1.0, 0.80, 0.42)
const BLUE := Color(0.44, 0.82, 1.0)
const FAR := 760.0
const LINE_T := 0.80             # s a gun's line lies on the deck first
const LINE_W := 8.0
const LINE_DMG := 34.0
const SHELL_T := 0.95
const SHELL_R := 34.0
const SHELL_DMG := 38.0
const LANES := 8                 # a broadside comes down in this many, one after another
const LANE_T := 0.95
const LANE_GAP := 0.20
const LANE_DMG := 44.0
const SIDE_OF := [2, 4, 6, 0, 7]  # the lane each wall gun covers in a broadside
const DOORS := 4                 # up at once, at most
const RISE := 0.65
const BEAMS := 2
const BEAM_W := 0.66             # rad/s
const BEAM_DMG := 38.0
const FLARE_V := 250.0

var centre := Vector2.ZERO       # where the case stands
var guns: Array = []             # {p, a, hot}: the turrets on the walls
var shots: Array = []            # {a, b, t}
var bangs: Array = []            # {p, t}
var lamp_ := {}                  # the Light, turning: {t, a, s, took, cd}
var next := 0
var dead: Array = []             # which of the wall guns you have shot to pieces
var pair: Array = []             # the two to go for just now
var after := ""                  # what she is doing once it is over: kneel, read, stand

func _init(duel):
	super(duel)
	gate = "vx_holt_gate"
	col = Color("#ffd98a")
	glow_ = Color(0.62, 0.84, 1.0)
	lamp = 0.2
	for y in [-2.8, 0.0, 2.8]:
		hang("hips", Vector3(-3.2, y, 2.0), Vector3(-1, y * 0.05, 0), 6.5, ["tail", "tail_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	centre = r.position + r.size * Vector2(0.20, 0.46)
	decals.append(["vx_holt_floor", centre, 0.0])
	for f in [[Vector2(0.44, 0.30), true], [Vector2(0.66, 0.32), true], [Vector2(0.55, 0.62), true], [Vector2(0.82, 0.60), false], [Vector2(0.36, 0.74), false], [Vector2(0.80, 0.84), true]]:
		var p: Vector2 = r.position + r.size * (f[0] as Vector2)
		block(p, Vector2(60, 9) if f[1] else Vector2(9, 60), "vx_holt_door", "vx_holt_slot", PI * 0.5 if f[1] else 0.0)
	_doors_down()
	for x in [0.30, 0.54, 0.78]:
		guns.append({"p": r.position + Vector2(r.size.x * x, 4.0), "a": PI * 0.5, "hot": 0.0})
	for y in [0.16, 0.84]:
		guns.append({"p": r.position + Vector2(10.0, r.size.y * y), "a": 0.0, "hot": 0.0})
	for f in [Vector2(0.42, 0.02), Vector2(0.66, 0.02), Vector2(0.90, 0.02), Vector2(0.10, 0.02)]:
		stand.append(["vx_holt_flag", r.position + r.size * (f as Vector2), 0.0])
	d.yaw = 0.0
	return start_at()

func start_at() -> Vector2:
	return centre + Vector2(66.0, 6.0)

func _doors_down():
	for bl in blocks:
		if bl.up:
			s.solids.erase(bl.r)
		bl.up = false
		bl.t = 9.0
		bl.mx = "vx_holt_slot"

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or after != "" or d.phase == 0:
		return lc
	return [Color(1.0, 0.42, 0.34) if d.phase == 1 else AMBER, float(lc[1]) * (0.85 if d.phase == 1 else 0.5), lc[2]]

func met(first: bool):
	show_("rest" if first else "stalk")
	if first:
		sound("holt_draw", -2.0)

func halt():
	super()
	lamp_ = {}
	next = 0

func reset():
	super()
	halt()
	shots = []
	bangs = []
	after = ""
	dead = []
	_doors_down()
	s.relight()

func turned(n: int):
	halt()
	show_("rage")
	kick({"z": 40.0, "lean": -2.0})
	s.shake = 0.7
	d.shove(d.at, 120.0 if d.to_you().length() < 100.0 else 0.0)
	s.say("stage%d" % (n + 1))
	sound("holt_klaxon" if n == 1 else "light_on", 0.0)
	s.relight()

## Beaten: she goes down on one knee, and stays alive.
func over():
	halt()
	after = "kneel"
	show_("kneel")
	kick({"z": -20.0, "lean": 1.2})
	sound("holt_ring", 0.0, 0.8)
	s.shake = 0.6
	_doors_down()
	s.relight()

func opening(k: String):
	super(k)
	match k:
		"dazzled":
			sound("light_on", 0.0, 1.3)
			kick({"lean": -2.4, "side": -1.6, "z": 20.0})
			s.shake = maxf(s.shake, 0.6)
		"reload":
			sound("holt_order", -6.0, 0.8)

func closed(k: String):
	super(k)
	if k == "stuck":
		sound("holt_ring", -5.0)
		kick({"lean": -1.2, "z": 16.0})

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(3.4, 0.0, 8.4))]

func aim_set(n: int) -> Array:
	if n == 1:
		pair = range(guns.size()).filter(func(i): return not dead.has(i)).slice(0, 2)
		if pair.size() < 2:                       # she has hardly a gun left to call: back to her arm
			return TARGETS[0]
	return TARGETS[n]

func dial_at() -> Vector2:
	return centre + Vector2(18.0, 26.0)

func spot_of(k: String) -> Vector3:
	if k == "dial":
		return Vector3(dial_at().x, dial_at().y, 18.0)
	if k.begins_with("gun"):
		var u: Dictionary = guns[pair[int(k == "gun_b")]]
		var p: Vector2 = (u.p as Vector2) + (Vector2(0, 14) if int(pair[int(k == "gun_b")]) < 3 else Vector2(12, 0))
		return Vector3(p.x, p.y, 18.0)
	return Vector3(d.at.x, d.at.y, 30.0) if o.is_empty() else (o.el_r as Vector3).lerp(o.ha_r, 0.6)

func bared(k: String) -> bool:
	if k == "dial":
		return not lamp_.is_empty() or d.mv == "flare"
	return d.mv in ["guns", "shells", "doors", "broadside"] or not d.opened.is_empty()

func broke(k: String):
	super(k)
	if k == "dial":
		lamp_ = {}
		sound("light_on", 0.0, 1.3)
	elif k.begins_with("gun"):
		var i: int = pair[int(k == "gun_b")]
		dead.append(i)
		bangs.append({"p": (guns[i].p as Vector2) + Vector2(0, 8), "t": 0.0})
		sound("holt_gun", 0.0, 0.7)
		bars = bars.filter(func(x): return int(x.get("gun", -1)) != i)
	else:
		sound("holt_ring", 0.0, 0.8)

func may(x: Dictionary) -> bool:
	return dead.size() < guns.size() or not (x.moves as Array).has("guns")

func dust_col() -> Color:
	return Color(0.82, 0.86, 0.92)

func edge_at() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * 17.0 * VOX

# ------------------------------------------------------------------ her blows

func event(n: String):
	match n:
		"whoosh":
			sound("holt_swish", -1.0)
		"ring":
			s.shake = maxf(s.shake, 0.4)
			dust(d.at, 50.0, 14, false)
			sound("holt_ring", -2.0)
			smash_near(d.at, 52.0)
		"line":
			_line()
		"shell":
			mark(lead([0.0, 0.5, 0.9, 0.2][next % 4]) + Vector2(rnd(-12, 12), rnd(-12, 12)), SHELL_R, SHELL_T, SHELL_DMG, "shell", 70.0)
			next += 1
			sound("holt_whistle", -8.0, rnd(0.9, 1.15))
		"raise":
			_raise()
		"side":
			_broadside()
		"open":
			sound("light_on", 0.0)
			lamp_ = {"t": 0.0, "a": (s.player.p - centre).angle() + PI * 0.5, "s": 1.0 if rnd(0, 1) < 0.5 else -1.0, "cd": 0.0}
		"shut":
			lamp_ = {}
		"burst":
			sound("light_on", -3.0, 1.4)
			s.shake = maxf(s.shake, 0.3)
			ring(centre, FLARE_V, 640.0, 34.0)

## One wall gun, always in the same order round the room, along the line to where you'll be.
func _line():
	var able: Array = range(guns.size()).filter(func(i): return not dead.has(i))
	if able.is_empty():
		return
	var n: int = able[next % able.size()]
	next += 1
	var u: Dictionary = guns[n]
	var to := lead(0.30)
	u.a = (to - (u.p as Vector2)).angle()
	u.hot = LINE_T + 0.3
	sound("holt_lock", -6.0)
	bar(u.p, u.a, reach_of(u.p, u.a, FAR), LINE_W, LINE_T, LINE_DMG, "gun", 80.0)
	bars[-1].gun = n

func _raise():
	var all: Array = blocks.filter(func(bl): return not bl.up)
	var n: int = DOORS - (blocks.size() - all.size())
	all.sort_custom(func(a, b): return (a.p as Vector2).distance_to(s.player.p) < (b.p as Vector2).distance_to(s.player.p))
	for i in range(clampi(n, 0, all.size())):
		var bl: Dictionary = all[i]
		bl.mx = "vx_holt_slot"
		mark(bl.p, 30.0, RISE + 0.08 * i, 24.0, "door", 110.0)
		marks[-1].bl = bl
	sound("holt_door", -4.0)

## Lanes down the vault from the wall guns, from her end towards yours or back.
func _broadside():
	sound("holt_klaxon", -2.0)
	var r: Rect2 = d.box
	var w := r.size.x / LANES
	var flip := rnd(0, 1) < 0.5
	for i in range(LANES):
		var k: int = LANES - 1 - i if flip else i
		if dead.any(func(x): return int(SIDE_OF[x]) == k):      # nothing left there to fire
			continue
		var p := Vector2(r.position.x + w * (k + 0.5), r.position.y + 6.0)
		bar(p, PI * 0.5, reach_of(p, PI * 0.5, FAR), w * 0.5 - 5.0, LANE_T + LANE_GAP * i, LANE_DMG, "side", 60.0)

func barred(x: Dictionary):
	var f := Vector2.from_angle(float(x.a))
	var b: Vector2 = (x.p as Vector2) + f * float(x.far)
	var side: bool = str(x.k) == "side"
	shots.append({"a": (x.p as Vector2) + f * 20.0, "b": b, "t": 0.0, "w": 10.0 if side else 6.0})
	bangs.append({"p": b, "t": 0.0})
	sound("holt_gun", -4.0 if side else -1.0, 0.85 if side else 1.0)
	s.shake = maxf(s.shake, 0.4)
	s.acts.chips(b, -f, 4, 20.0, "vx_act_spark", 1.2)
	var bl := struck(x.p, float(x.a), float(x.far) + 14.0)
	if not bl.is_empty():
		smash(bl, -4.0)

func smash(bl: Dictionary, db := 0.0):
	if bl.up:
		bl.mx = "vx_holt_door_x"
	super(bl, db)

func landed_on(m: Dictionary):
	if str(m.k) == "door":
		var bl: Dictionary = m.bl
		if not bl.up:
			bl.up = true
			bl.t = 0.0
			s.solids.append(bl.r)
			for a in s.allies:
				if Rect2(bl.r).grow(7.0).has_point(a.p):
					a.p = s.clear_spot(a.p)
			if Rect2(bl.r).grow(7.0).has_point(s.player.p):
				var n := Vector2.from_angle(float(bl.a))
				var out := n * (18.0 if (s.player.p - (bl.p as Vector2)).dot(n) >= 0.0 else -18.0)
				s.player.p = s.clear_spot((bl.p as Vector2) + out)
			d._ways()
		sound("holt_slam", -6.0)
		s.shake = maxf(s.shake, 0.35)
		dust(bl.p, 26.0, 8, false)
		return
	bangs.append({"p": m.p, "t": 0.0})
	sound("holt_gun", -3.0, 0.7)
	s.shake = maxf(s.shake, 0.45)
	dust(m.p, 24.0, 8)
	smash_near(m.p, 14.0)

func tick(n: String, mt: float, dt: float) -> bool:
	if n == "beam":
		var at_: Vector2 = centre + Vector2(48.0, 4.0)      # to the dial, wherever she was
		if mt < 1.1 and d.at.distance_to(at_) > 3.0:
			d.at = s.move(d.at, (at_ - d.at).limit_length(460.0 * dt), 6.0)
			if mt > 0.9:
				d.at = d.at.lerp(at_, minf(1.0, dt * 14.0))
		d.yaw = lerp_angle(d.yaw, PI if mt < 5.7 else 0.0, minf(1.0, dt * 6.0))
		if not lamp_.is_empty():
			_turn(dt)
	return false

func _turn(dt: float):
	lamp_.t = float(lamp_.t) + dt
	lamp_.cd = maxf(0.0, float(lamp_.cd) - dt)
	var u := clampf(float(lamp_.t) / 4.4, 0.0, 1.0)
	lamp_.a = float(lamp_.a) + float(lamp_.s) * _spin(u) * clampf(float(lamp_.t) / 0.6, 0.0, 1.0) * dt
	if float(lamp_.t) < 0.55 or float(lamp_.cd) > 0.0:
		return
	for i in range(BEAMS):
		var a: float = float(lamp_.a) + TAU * i / BEAMS
		if line_hit(centre, a, reach_of(centre, a, FAR), 8.0, BEAM_DMG, 40.0):
			lamp_.cd = 0.6
			return

static func _spin(u: float) -> float:
	return BEAM_W * (1.0 + 1.1 * u)

func due(p: Vector2) -> float:
	var t := super(p)
	if float(lamp_.get("t", 0.0)) > 0.3:
		var y := p - centre
		var w: float = _spin(clampf(float(lamp_.t) / 4.4, 0.0, 1.0))
		if reach_of(centre, y.angle(), y.length()) >= y.length() - 10.0:
			for i in range(BEAMS):
				var g := fposmod((y.angle() - float(lamp_.a) - TAU * i / BEAMS) * float(lamp_.s) + 0.06, TAU)
				t = minf(t, maxf(0.0, g - 0.06 - 14.0 / maxf(20.0, y.length())) / w)
	return t

func step(dt: float):
	super(dt)
	for u in guns:
		u.hot = maxf(0.0, float(u.hot) - dt)
	for x in shots:
		x.t = float(x.t) + dt
	shots = shots.filter(func(x): return float(x.t) < 0.34)
	for x in bangs:
		x.t = float(x.t) + dt
	bangs = bangs.filter(func(x): return float(x.t) < 0.6)
	if after != "":
		show_(after)

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, 0.0, minf(1.0, dt * 3.0))
	show_("rest")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 260.0:
		sound("holt_step", -16.0)

func posed(dt: float):
	if dt <= 0.0 or d.mt < 0.3 or not d.mv in ["cut", "back", "about", "point"]:
		return
	trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * 17.0 * VOX, 0.16])

func parts() -> Array:
	var out: Array = []
	var hd: Vector3 = o.hd
	if after in ["read", "stand"]:                       # the cutlass is back at her side
		var hp_: Vector3 = (o.hip as Vector3) + (o.hway as Basis) * Vector3(1.4, -4.6, 2.0) * VOX
		out.append(["vx_holt_cutlass", hp_, Limbs.aim((o.hway as Basis) * Vector3(-0.7, -0.15, -0.7).normalized()), Vector3(0, 0, 3.4), 0.0, hp_])
	else:
		out.append(["vx_holt_cutlass", o.ha_r, Limbs.aim(hd, (o.way as Basis).x if absf(hd.z) > 0.8 else Vector3(0, 0, 1)), Vector3(0, 0, 3.4), 0.4, (o.ha_r as Vector3) + hd * 8.0 * VOX])
	var gd_: Vector3 = o.gd
	if float(o.q.both) < 0.5 and after != "stand":
		out.append(["vx_holt_slate_1" if d.mv in ["guns", "shells", "doors", "broadside", "flare"] else "vx_holt_slate_0", o.ha_l, Limbs.aim(gd_, -(o.way as Basis).x), Vector3(0, 0, 3.4), 0.4, (o.ha_l as Vector3) + gd_ * 4.0 * VOX])
	return out

func draw_more(v):
	var tt := float(s.t)
	var none := Color(0, 0, 0, 1)
	for x in bars:                             # the port a broadside is about to come out of glows
		if str(x.k) == "side":
			var u := clampf(1.0 - (float(x.T) - float(x.t)) / 0.8, 0.0, 1.0)
			v.put("vx_holt_turret_1" if u > 0.0 else "vx_holt_turret_0", x.p, float(x.a), 1.1, none, 6.0, (x.p as Vector2).y + 5.0)
			v.add_light((x.p as Vector2) + Vector2(0, 18), 24.0, 50.0 + 50.0 * u, Color(1.0, 0.4, 0.25), 2.4 * u)
	for i in range(guns.size()):
		var u: Dictionary = guns[i]
		if dead.has(i):                          # a stump, and its smoke
			v.put("vx_holt_turret_0", u.p, float(u.a) + 0.7, 0.8, none, 0.0, (u.p as Vector2).y + 4.0)
			if fmod(tt + i * 0.13, 0.5) < dt_:
				s.acts.smoke((u.p as Vector2) + Vector2(0, 6), 16.0, 0.9)
			continue
		var hot: bool = float(u.hot) > 0.0
		var kg := 0.0 if not pair.has(i) or d.phase != 1 else float(d.glow("gun_a" if pair[0] == i else "gun_b"))
		v.put("vx_holt_turret_1" if hot else "vx_holt_turret_0", u.p, float(u.a), 1.0, v.gold(kg), 6.0, (u.p as Vector2).y + 4.0)
		if hot:
			v.add_light((u.p as Vector2) + Vector2.from_angle(float(u.a)) * 24.0, 24.0, 70.0, Color(1.0, 0.4, 0.25), 1.6)
	if d.ph != "wait":                       # the dial that turns the Light, on its stand by the case
		v.put("vx_holt_dial", dial_at(), PI * 0.40, 1.0, v.gold(d.glow("dial")), 0.0, dial_at().y + 4.0)
	for bl in blocks:
		if bl.up and float(bl.t) < 0.2:
			var up := clampf(float(bl.t) / 0.2, 0.0, 1.0)
			v.add_light(bl.p, 14.0, 90.0, Color(1.0, 0.7, 0.3), 1.6 * (1.0 - up))
	for x in marks:
		if str(x.k) == "shell":
			var u := clampf(float(x.t) / float(x.T), 0.0, 1.0)
			v.add_light(x.p, 6.0, 40.0 + 50.0 * u, Color(1.0, 0.45, 0.25), 1.4 * u)
			if u > 0.55:                       # it comes down out of the dark
				Energy.orb(v, x.p, 5.0, v.energy(Color(1.0, 0.72, 0.4)), tt, 260.0 * (1.0 - (u - 0.55) / 0.45) + 6.0, (x.p as Vector2).y + 200.0)
	for x in bangs:
		Blasts.fire(v, x.p, float(x.t) / 0.6, 24.0, 1.0, 4.0, (x.p as Vector2).y + 8.0)
		v.add_light(x.p, 20.0, 150.0, Color(1.0, 0.7, 0.35), 2.6 * (1.0 - float(x.t) / 0.6))
	for x in shots:
		var u: float = float(x.t) / 0.34
		var tone := BLUE if float(x.w) >= 10.0 else Color(1.0, 0.86, 0.6)      # not to be taken for the Light
		var c: Color = v.energy(tone)
		if u < 0.5:
			Energy.beam(v, x.a, x.b, c, tt, float(x.w) * (1.0 - u) * 0.7, 26.0, "beam", maxf((x.a as Vector2).y, (x.b as Vector2).y) + 2.0)
		Energy.flash(v, x.a, ((x.b as Vector2) - (x.a as Vector2)).angle(), u, 1.1, c, 26.0)
		for i in range(4):
			v.add_light((x.a as Vector2).lerp(x.b, (i + 0.5) / 4.0), 26.0, 100.0, tone, 2.4 * (1.0 - u))
	if not lamp_.is_empty():
		var w := clampf(float(lamp_.t) / 0.55, 0.0, 1.0)
		var c: Color = v.energy(AMBER)
		for i in range(BEAMS):
			var a: float = float(lamp_.a) + TAU * i / BEAMS
			var far := reach_of(centre, a, FAR)
			var e_ := centre + Vector2.from_angle(a) * far
			Energy.beam(v, centre + Vector2.from_angle(a) * 22.0, e_, c, tt + i, (2.0 + 6.0 * w) + sin(tt * 30.0) * 0.6, 24.0, "beam", maxf(centre.y, e_.y) + 2.0)
			for j in range(5):
				v.add_light(centre.lerp(e_, (j + 0.6) / 5.2), 24.0, 110.0, AMBER, 2.0 * w)
	if not o.is_empty() and after == "":
		v.add_light(d.at + Vector2(20, 30), 60.0, 110.0, Color(1.0, 0.95, 0.88), 0.35)
