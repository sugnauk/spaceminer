extends "res://src/onfoot/duels/fighter.gd"
## The Crownless King (onfoot/duel.gd), the last and the worst of them: black
## iron half as big again as a man, a blade cut from a keel, and where his left
## hand was, the Voidcaster, which pulls. He is slow until he isn't. His horns
## leave him and come in by themselves, and at the end he puts the lights out
## and the only safe place in the hall is beside him.
## Models: art/voxel/pipeline/boss_king.py.

const HP := 12500.0
const HARD := 1.95
const WIDE := 17.0
const BODY := 11.0
const REACH := 88.0
const SPEED := 58.0
const CRACKED := "burst"

const SPEC := {"n": "vx_king_", "hip": 3.0, "thigh": 9.4, "shin": 9.4, "ankle": 1.7, "waist": 2.4, "shoulder": Vector3(0, 8.6, 14.0), "arm": 9.0, "fore": 11.0,
	"neck": Vector3(0.6, 0, 16.6), "sock": 6.2, "pad": Vector3(0, -0.6, 5.0), "fork": -5.0,
	"thick": {"arm": 5.0, "fore": 5.5, "thigh": 5.5, "shin": 6.0}, "long": {"arm": 9.0, "fore": 9.8, "thigh": 9.4, "shin": 9.4}}
const TIP := 34.0
const MOUTH := 6.4               # from his wrist to the hole in the maw

const POSES := {
	"rest": {"z": 19.0, "lean": 0.02, "rh": Vector3(9, 12, 21), "hd": Vector3(0.35, 0.10, -0.55), "lh": Vector3(6, -13, 19), "gd": Vector3(0.5, -0.2, -0.8), "wide": 6.0, "step": 1.5},
	"stalk": {"z": 17.6, "lean": 0.14, "nod": 0.08, "rh": Vector3(2, 14, 18), "hd": Vector3(-0.6, 0.45, -0.18), "lh": Vector3(11, -11, 23), "gd": Vector3(0.95, 0.1, 0.0), "wide": 6.6, "step": 4.0},
	"throne": {"z": 12.4, "fwd": -13.0, "lean": 0.05, "nod": 0.26, "side": 0.08, "rh": Vector3(4, 13, 22), "hd": Vector3(0.28, 0.12, -0.95), "lh": Vector3(3, -14, 21), "gd": Vector3(0.9, -0.1, -0.3), "wide": 6.4, "step": 1.0},
	"throne_look": {"z": 12.4, "fwd": -13.0, "lean": 0.14, "nod": -0.05, "rh": Vector3(5, 13, 22), "hd": Vector3(0.26, 0.10, -0.95), "lh": Vector3(3, -14, 21), "gd": Vector3(0.9, -0.1, -0.3), "wide": 6.4, "step": 1.0},
	"cleave_back": {"z": 16.6, "lean": 0.02, "turn": 0.85, "rh": Vector3(-10, 14, 36), "hd": Vector3(-0.65, 0.5, 0.58), "lh": Vector3(13, -8, 24), "gd": Vector3(0.9, 0.2, 0.1), "wide": 6.8, "step": 5.0},
	"cleave_hit": {"z": 14.8, "fwd": 4.0, "lean": 0.42, "turn": -0.2, "rh": Vector3(17, 3, 18), "hd": Vector3(0.97, 0.0, -0.22), "lh": Vector3(-2, -14, 24), "gd": Vector3(-0.3, -0.7, 0.3), "wide": 7.0, "step": 9.0},
	"cleave_thru": {"z": 15.4, "fwd": 3.0, "lean": 0.32, "turn": -0.95, "rh": Vector3(6, -9, 17), "hd": Vector3(-0.05, -0.98, -0.12), "lh": Vector3(-6, -13, 27), "gd": Vector3(-0.4, -0.6, 0.5), "wide": 7.0, "step": 7.0},
	"reap_back": {"z": 15.6, "lean": 0.10, "turn": -1.15, "rh": Vector3(2, -11, 24), "hd": Vector3(-0.6, -0.75, 0.2), "lh": Vector3(-6, -13, 27), "gd": Vector3(-0.4, -0.6, 0.5), "wide": 7.0, "step": -5.0},
	"reap_hit": {"z": 14.8, "fwd": 4.0, "lean": 0.38, "turn": 0.15, "rh": Vector3(18, 4, 18), "hd": Vector3(0.98, 0.0, -0.18), "lh": Vector3(2, -14, 22), "gd": Vector3(0.2, -0.8, 0.0), "wide": 7.0, "step": -9.0},
	"reap_thru": {"z": 15.6, "fwd": 2.0, "lean": 0.22, "turn": 0.95, "rh": Vector3(4, 18, 22), "hd": Vector3(0.05, 0.98, 0.18), "lh": Vector3(12, -8, 23), "gd": Vector3(0.9, 0.0, 0.1), "wide": 7.0, "step": -6.0},
	"high": {"z": 18.4, "fwd": -2.0, "lean": -0.10, "nod": 0.2, "rh": Vector3(4, 7, 48), "hd": Vector3(-0.25, 0.05, 0.96), "lh": Vector3(2, -8, 44), "gd": Vector3(0.0, 0.3, 0.9), "wide": 6.6, "step": 5.0},
	"high_top": {"z": 19.4, "fwd": -4.0, "lean": -0.26, "nod": 0.2, "side": 0.06, "rh": Vector3(-3, 7, 50), "hd": Vector3(-0.75, 0.05, 0.62), "lh": Vector3(-3, -8, 45), "gd": Vector3(-0.2, 0.4, 0.8), "wide": 6.6, "step": 7.0},
	"fall_hit": {"z": 11.6, "fwd": 7.0, "lean": 0.74, "rh": Vector3(21, 3, 13), "hd": Vector3(0.95, 0, -0.30), "lh": Vector3(10, -14, 12), "gd": Vector3(0.6, -0.4, -0.6), "wide": 7.6, "step": 11.0},
	"stuck": {"z": 12.4, "fwd": 4.0, "lean": 0.62, "nod": 0.06, "rh": Vector3(19, 4, 15), "hd": Vector3(0.90, 0, -0.42), "lh": Vector3(13, -9, 12), "gd": Vector3(0.6, 0.2, -0.75), "wide": 7.8, "step": 8.0},
	"skewer_back": {"z": 14.4, "fwd": -4.0, "lean": 0.20, "turn": 0.8, "rh": Vector3(-11, 10, 24), "hd": Vector3(1, -0.08, 0), "lh": Vector3(15, -4, 27), "gd": Vector3(0.95, 0.1, 0.1), "wide": 6.4, "step": 9.0},
	"skewer_run": {"z": 13.6, "fwd": 6.0, "lean": 0.62, "turn": -0.3, "nod": -0.3, "rh": Vector3(19, 5, 21), "hd": Vector3(1, 0, -0.04), "lh": Vector3(-9, -12, 24), "gd": Vector3(-0.7, -0.5, 0.2), "wide": 5.6, "step": 12.0},
	"crouch": {"z": 10.4, "fwd": -2.0, "lean": 0.55, "nod": -0.3, "rh": Vector3(-2, 16, 16), "hd": Vector3(-0.7, 0.6, 0.1), "lh": Vector3(11, -13, 11), "gd": Vector3(0.6, -0.3, -0.7), "wide": 8.4, "step": 5.0},
	"leap": {"z": 19.0, "lean": 0.12, "nod": 0.2, "rh": Vector3(2, 8, 49), "hd": Vector3(-0.5, 0.05, 0.85), "lh": Vector3(4, -14, 38), "gd": Vector3(0.3, -0.5, 0.7), "wide": 6.0, "step": 7.0, "air": 30.0},
	"land": {"z": 10.4, "fwd": 4.0, "lean": 0.76, "rh": Vector3(18, 4, 12), "hd": Vector3(0.75, 0, -0.62), "lh": Vector3(11, -14, 9), "gd": Vector3(0.5, -0.3, -0.8), "wide": 8.6, "step": 7.0},
	"maw_up": {"z": 16.4, "lean": 0.06, "turn": -0.5, "look": 0.35, "rh": Vector3(-4, 16, 19), "hd": Vector3(-0.4, 0.7, -0.35), "lh": Vector3(14, -5, 33), "gd": Vector3(0.95, 0.1, 0.15), "wide": 7.4, "step": -5.0},
	"maw_pull": {"z": 15.2, "fwd": -3.0, "lean": -0.10, "turn": -0.4, "look": 0.3, "nod": 0.1, "rh": Vector3(-6, 16, 20), "hd": Vector3(-0.4, 0.7, -0.35), "lh": Vector3(12, -5, 32), "gd": Vector3(0.98, 0.1, 0.05), "wide": 8.0, "step": -7.0},
	"maw_blow": {"z": 12.2, "fwd": 2.0, "lean": 0.56, "rh": Vector3(-4, 17, 22), "hd": Vector3(-0.6, 0.6, 0.3), "lh": Vector3(12, -4, 11), "gd": Vector3(0.25, 0.05, -0.97), "wide": 8.4, "step": 3.0},
	"spent": {"z": 14.0, "lean": 0.30, "nod": 0.35, "rh": Vector3(12, 12, 20), "hd": Vector3(0.35, 0.1, -0.93), "lh": Vector3(7, -13, 10), "gd": Vector3(0.3, -0.1, -0.95), "wide": 7.6, "step": 4.0, "open": 1.0},
	"crown": {"z": 18.4, "lean": -0.14, "nod": -0.15, "rh": Vector3(8, 15, 22), "hd": Vector3(0.3, 0.3, -0.7), "lh": Vector3(6, -11, 45), "gd": Vector3(0.1, 0.1, 0.98), "wide": 6.8, "step": 0.0},
	"plant": {"z": 18.6, "lean": -0.06, "rh": Vector3(12, 5, 41), "hd": Vector3(0.02, 0, -1), "lh": Vector3(11, -6, 38), "gd": Vector3(0.4, 0.6, 0.6), "wide": 7.0, "step": 0.0},
	"planted": {"z": 13.0, "fwd": 1.0, "lean": 0.42, "nod": 0.2, "rh": Vector3(14, 4, 32), "hd": Vector3(0.0, 0, -1), "lh": Vector3(13, -5, 28), "gd": Vector3(0.3, 0.7, 0.4), "wide": 8.0, "step": 4.0},
	"burst": {"z": 8.8, "lean": 0.30, "side": -0.30, "nod": 0.35, "rh": Vector3(12, 13, 13), "hd": Vector3(0.6, 0.7, -0.4), "lh": Vector3(6, -15, 6), "gd": Vector3(0.2, -0.5, -0.8), "wide": 8.0, "step": 7.0, "open": 1.0},
	"stun": {"z": 8.8, "lean": 0.30, "side": -0.30, "nod": 0.35, "rh": Vector3(12, 13, 13), "hd": Vector3(0.6, 0.7, -0.4), "lh": Vector3(6, -15, 6), "gd": Vector3(0.2, -0.5, -0.8), "wide": 8.0, "step": 7.0, "open": 1.0},
	"rage": {"z": 18.8, "lean": -0.26, "nod": -0.3, "rh": Vector3(3, 18, 36), "hd": Vector3(0.1, 0.5, 0.85), "lh": Vector3(3, -18, 34), "gd": Vector3(0.2, -0.6, 0.75), "wide": 7.4, "step": 0.0},
	"knees": {"z": 8.0, "lean": 0.40, "nod": 0.5, "rh": Vector3(14, 6, 24), "hd": Vector3(0.05, 0, -1), "lh": Vector3(10, -12, 9), "gd": Vector3(0.5, -0.4, -0.7), "wide": 6.4, "step": 5.0, "open": 1.0},
	"dead": {"z": 4.6, "fwd": -6.0, "lean": 1.42, "nod": 0.1, "side": 0.08, "rh": Vector3(22, 14, 5), "hd": Vector3(0.7, 0.7, 0), "lh": Vector3(20, -14, 5), "gd": Vector3(0.8, -0.5, 0), "wide": 6.0, "step": 3.0},
}

const MOVES := {
	# steady: right to left, all the way through
	"cleave": {"t": 1.73, "link": 1.38, "cue": "king_heave", "track": 0.73, "rate": 4.0, "go": [0.82, 1.02, 96.0],
		"keys": [[0.70, "cleave_back", "out"], [0.94, "cleave_back", ""], [1.06, "cleave_hit", "in"], [1.18, "cleave_thru", "out"], [1.40, "cleave_thru", ""], [1.73, "stalk", ""]],
		"hits": [{"at": 1.00, "to": 1.13, "k": "arc", "r": 88.0, "a": [-1.35, 1.35], "dmg": 48.0, "push": 90.0}], "do": [[0.96, "whoosh"], [1.06, "burn"]]},
	# quick, and back: he hasn't finished
	"reap": {"t": 1.59, "link": 1.24, "cue": "king_grunt", "track": 0.59, "rate": 4.5, "go": [0.68, 0.88, 84.0],
		"keys": [[0.59, "reap_back", "out"], [0.80, "reap_back", ""], [0.92, "reap_hit", "in"], [1.04, "reap_thru", "out"], [1.24, "reap_thru", ""], [1.59, "stalk", ""]],
		"hits": [{"at": 0.86, "to": 0.99, "k": "arc", "r": 88.0, "a": [-1.35, 1.35], "dmg": 44.0, "push": 90.0}], "do": [[0.82, "whoosh"], [0.92, "burn"]]},
	# held, over his head, as long as he likes. Then the floor opens in front of it
	"fall": {"held": 1, "t": 2.23, "cue": "king_heave", "track": 1.33, "rate": 2.6, "go": [1.42, 1.62, 70.0],
		"keys": [[0.55, "high", "out"], [1.10, "high_top", ""], [1.55, "high_top", ""], [1.65, "fall_hit", "in"], [1.89, "fall_hit", ""], [2.23, "stuck", ""]],
		"hits": [{"at": 1.60, "to": 1.73, "k": "disc", "d": 50.0, "r": 44.0, "dmg": 70.0, "push": 140.0}], "do": [[1.53, "whoosh"], [1.65, "split"]]},
	# steady: the point of it, and him behind it, right across the hall
	"skewer": {"t": 2.13, "link": 1.83, "cue": "king_step", "track": 0.85, "rate": 4.2, "go": [1.06, 1.38, 290.0],
		"keys": [[0.61, "skewer_back", "out"], [1.08, "skewer_back", ""], [1.20, "skewer_run", "in"], [1.52, "skewer_run", ""], [2.13, "stalk", ""]],
		"hits": [{"at": 1.12, "to": 1.44, "k": "arc", "r": 80.0, "a": [-0.38, 0.38], "dmg": 56.0, "push": 150.0}], "do": [[1.04, "whoosh"], [1.08, "charge"]]},
	# up. You wouldn't think so. The mark first, then the ring that runs out of it
	"leap": {"t": 2.05, "link": 1.75, "cue": "king_crouch", "track": 0.54, "rate": 4.0,
		"keys": [[0.44, "crouch", "out"], [0.60, "crouch", ""], [0.84, "leap", "out"], [1.16, "leap", ""], [1.32, "land", "in"], [1.66, "land", ""], [2.05, "stalk", ""]],
		"hits": [], "do": [[0.56, "spring"]]},
	# the Voidcaster: it takes hold of you, and then it goes off. Shoot into it
	"pull": {"t": 2.45, "cue": "king_void", "track": 1.60, "rate": 2.4,
		"keys": [[0.36, "maw_up", "out"], [0.60, "maw_pull", ""], [1.62, "maw_pull", ""], [1.78, "maw_blow", "in"], [2.05, "maw_blow", ""], [2.45, "spent", ""]],
		"hits": [{"at": 1.76, "to": 1.88, "k": "disc", "r": 92.0, "dmg": 64.0, "push": 170.0}], "do": [[0.42, "hold"], [1.78, "blow"]]},
	# they come off his head and wait behind him. Then one, one, two, and the rest
	"horns": {"t": 2.70, "link": 2.40, "cue": "king_horns", "track": 2.2, "rate": 2.2,
		"keys": [[0.40, "crown", "out"], [2.10, "crown", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.40, "loose"]]},
	# the keel into the deck, three times, and everyone kneels
	"kneel": {"t": 3.00, "link": 2.70, "cue": "king_heave", "track": 0.40, "rate": 3.0,
		"keys": [[0.40, "plant", "out"], [0.66, "plant", ""], [0.74, "planted", "in"], [1.00, "plant", "out"], [1.18, "plant", ""], [1.26, "planted", "in"], [1.52, "plant", "out"], [2.06, "plant", ""], [2.14, "planted", "in"], [2.55, "planted", ""], [3.00, "stuck", ""]],
		"hits": [], "do": [[0.74, "ring"], [1.26, "ring"], [2.14, "ring"]]},
	# last phase: no light at all, but for a little round him
	"eclipse": {"t": 3.30, "cue": "king_eclipse", "track": 0.3, "rate": 2.0,
		"keys": [[0.50, "crown", "out"], [1.90, "crown", ""], [2.20, "plant", ""], [2.34, "planted", "in"], [2.80, "planted", ""], [3.30, "spent", ""]],
		"hits": [{"at": 2.34, "to": 2.44, "k": "ring", "r": 900.0, "safe": 78.0, "dmg": 72.0, "push": 60.0, "hide": true}], "do": [[0.40, "dark"], [2.34, "night"]]},
}

const SEQS := [
	[
		{"k": "sweep", "moves": ["cleave", "reap"], "end": "stuck", "far": 170.0},
		{"k": "late", "moves": ["cleave", "fall"], "end": "stuck", "far": 170.0},
		{"k": "lance", "moves": ["skewer"], "end": "spent", "near": 70.0, "reach": true},
		{"k": "pull", "moves": ["pull"], "end": "spent"},
		{"k": "leap", "moves": ["leap", "reap"], "end": "stuck", "near": 80.0, "reach": true},
	],
	[
		{"k": "horns", "moves": ["horns"], "end": "spent"},
		{"k": "court", "moves": ["kneel"], "end": "stuck"},
		{"k": "sweep", "moves": ["cleave", "reap", "fall"], "end": "stuck", "far": 170.0},
		{"k": "lance", "moves": ["skewer", "reap", "leap"], "end": "spent", "near": 60.0, "reach": true},
		{"k": "pull", "moves": ["pull"], "end": "spent"},
	],
	[
		{"k": "eclipse", "moves": ["eclipse"], "end": "spent"},
		{"k": "crown", "moves": ["horns", "skewer"], "end": "stuck"},
		{"k": "sweep", "moves": ["reap", "cleave", "reap", "fall"], "end": "stuck", "far": 170.0},
		{"k": "court", "moves": ["leap", "kneel"], "end": "stuck", "reach": true},
		{"k": "pull", "moves": ["skewer", "pull"], "end": "spent", "near": 50.0, "reach": true},
	],
]

const OPENS := {
	"stuck": {"t": 3.5, "spot": "any", "pose": "stuck"},      # the keel is in the deck
	"spent": {"t": 3.5, "spot": "front", "pose": "spent"},    # his chest stands open while it cools
	"burst": {"t": 3.5, "spot": "any", "pose": "burst"},      # shot in the maw: it went off in his arm
	"stagger": {"t": 5.0, "spot": "any", "pose": "burst"},
}
const GLOWS := {"blade": ["sword"], "maw": ["maw", "fore_l", "fist_l"], "crown": ["head"], "front": ["maw", "fore_l", "fist_l"], "stagger": ["torso"]}      # which of its parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "blade", "hp": 0.09, "in": BLADE_IN, "open": OPEN_ALL}],
	[{"k": "maw", "hp": 0.045, "in": {"pull": [0.42, 1.78]}, "open": OPEN_ALL}, {"k": "crown", "hp": 0.045, "in": CROWN_IN, "open": OPEN_ALL}],
	[{"k": "blade", "hp": 0.045, "in": BLADE_IN, "open": OPEN_ALL}, {"k": "crown", "hp": 0.045, "in": CROWN_IN, "open": OPEN_ALL}],
]
const OPEN_ALL := ["stuck", "spent", "burst"]
const BLADE_IN := {"cleave": [0.35, 9.0], "reap": [0.35, 9.0], "fall": [0.4, 9.0], "skewer": [0.4, 9.0]}
const CROWN_IN := {"horns": [0.3, 9.0], "kneel": [0.4, 9.0], "eclipse": [0.4, 9.0], "leap": [1.35, 9.0]}
const FALLS := ["leap"]
const AGAIN := ["You stand up a great deal, for something that will kneel.", "Up again. They all stood up, at first."]
const SAY := ["They knelt. All of them. So will you.", "Then see what a king is for."]
const FIRE := Color(1.0, 0.36, 0.12)
const VOID := Color(0.60, 0.36, 1.0)
const LEAP_R := 58.0
const LEAP_DMG := 62.0
const RING_V := [165.0, 205.0, 150.0]    # how fast each of them runs, so counting won't do
const RING_DMG := 40.0
const CRACK_L := 230.0
const CRACK_DMG := 46.0
const GRIP := 128.0              # units/s it drags you. A walk just about loses to it
const HORN_W := 7.0
const HORN_T := 0.62
const HORN_DMG := 34.0
const HORN_AT := [0.70, 1.02, 1.46, 1.46, 1.98, 1.98]    # s into the move each one goes
const BURST := 0.032             # of his health, into the maw
const HOT_T := 3.2               # s the floor burns
const HOT_R := 18.0

var fly := {}                    # {a, b, t}
var hold_ := {}                  # {t, took}: the maw is pulling
var horns_: Array = []           # {t, p: Vector3, a, on: s until it goes, gone: bool, b}
var hot: Array = []              # {p, t}
var hot_cd := 0.0
var night := 0.0                 # how dark it is, 0..1
var flash_ := {}                 # {p, t, c, r}
var throne := Vector2.ZERO
var fires: Array = []
var beat := 0

func _init(duel):
	super(duel)
	gate = "vx_king_gate"
	col = Color("#ff7a5a")
	glow_ = FIRE
	lamp = 0.9
	stride = 0.27
	hop = 7.0
	for y in [-5.4, 0.0, 5.4]:
		hang("chest", Vector3(-4.8, y, 14.6), Vector3(-1, y * 0.05, 0), 8.0, ["cape", "cape", "cape_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	throne = Vector2(c.x, r.position.y + s.T * 1.6)
	s.solids.append(Rect2(throne - Vector2(30, 20), Vector2(60, 30)))
	for i in range(5):
		decals.append(["vx_king_runner", throne + Vector2(0, 64 + 58 * i), 0.0])
	var k := 0
	for f in [Vector2(-0.22, -0.16), Vector2(0.22, -0.16), Vector2(-0.22, 0.24), Vector2(0.22, 0.24), Vector2(-0.40, 0.04), Vector2(0.40, 0.04)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 60.0):
			block(p, Vector2(26, 26), "vx_king_pillar_%d" % (1 if k < 2 else 0), "vx_king_pillar_x")
		k += 1
	for f in [Vector2(-0.12, -0.38), Vector2(0.12, -0.38), Vector2(-0.44, -0.30), Vector2(0.44, -0.30), Vector2(-0.44, 0.36), Vector2(0.44, 0.36)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 28.0):
			fires.append(p)
	k = 0
	for f in [Vector2(-0.10, 0.06), Vector2(0.10, 0.02), Vector2(-0.11, 0.22), Vector2(0.10, 0.19), Vector2(-0.33, 0.30), Vector2(0.33, 0.32), Vector2(-0.32, -0.30), Vector2(0.33, -0.28)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 34.0):
			stand.append(["vx_king_husk_%d" % [0, 1, 1, 0, 2, 0, 1, 2][k], p, (throne - p).angle()])
		k += 1
	d.yaw = PI * 0.5
	return throne + Vector2(0, 22)

func start_at() -> Vector2:
	return throne + Vector2(0, 70)

func lit(i: int) -> bool:
	return gone >= 0.0 or d.phase == 0 or (d.phase == 1 and i % 2 == 0)

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0:
		return lc
	return [Color(1.0, 0.62, 0.48) if d.phase < 2 else Color(0.86, 0.42, 0.50), float(lc[1]) * [0.85, 0.6, 0.4][d.phase] * (1.0 - 0.9 * night), lc[2]]

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("king_roar", 0.0)
		s.shake = maxf(s.shake, 0.5)

func halt():
	super()
	fly = {}
	hold_ = {}
	horns_ = []
	hot = []
	if night > 0.0:
		night = 0.0
		s.relight()

func reset():
	super()
	halt()
	s.relight()

func turned(n: int):
	super(n)
	sound("king_roar", 1.0)
	s.relight()
	for i in range(stand.size()):            # they fall over where they knelt
		if n == 2 and str(stand[i][0]).begins_with("vx_king_husk"):
			stand[i][0] = "vx_king_husk_2"

func over():
	super()
	sound("king_roar", 0.0, 0.7)
	flash_ = {"p": d.at, "t": 0.0, "c": FIRE, "r": 110.0}
	s.relight()

func fallen():
	sound("king_slam", 0.0, 0.8)

func opening(k: String):
	super(k)
	hold_ = {}
	if k == "burst":
		sound("king_burst", 2.0)
		sound("king_roar", -4.0, 1.25)
		flash_ = {"p": d.at + fwd() * 22.0, "t": 0.0, "c": VOID, "r": 70.0}
		kick({"lean": -2.6, "side": -1.8, "z": 24.0})
		s.shake = maxf(s.shake, 0.8)
	elif k == "spent":
		sound("king_vent", -2.0)

func closed(k: String):
	super(k)
	if k == "stuck":
		sound("king_grunt", -2.0)
		kick({"lean": -1.8, "z": 26.0})

func torso() -> String:
	return "torso_1" if float((o.get("q", q) as Dictionary).get("open", 0.0)) > 0.4 else "torso_0"

func showing() -> String:
	return "front" if not hold_.is_empty() and d.phase != 1 else ""

func spots() -> Array:
	if o.is_empty():
		return []
	if not hold_.is_empty():
		return [_mouth()]
	return [Body.on_chest(o, Vector3(5.0, 0, 11.6))]

func _mouth() -> Vector3:
	return (o.ha_l as Vector3) + (o.gd as Vector3) * MOUTH * VOX

func took(dmg: float):
	if hold_.is_empty() or d.phase == 1:      # then it is one of his targets
		return
	hold_.took = float(hold_.took) + dmg
	if float(hold_.took) > float(d.e.max_hp) * BURST:
		hold_ = {}
		d.open_up("burst")

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return Vector3(d.at.x, d.at.y, 40.0)
	match k:
		"blade":
			return (o.ha_r as Vector3) + (o.hd as Vector3) * TIP * 0.5 * VOX
		"maw":
			return _mouth()
	return (o.neck as Vector3) + (o.hdway as Basis) * Vector3(1, 0, 10) * VOX

func broke(k: String):
	super(k)
	sound("king_burst", -2.0, 1.3)
	if k == "crown":                 # what is still up there drops
		for x in horns_:
			if not x.gone:
				bit("vx_king_horn", x.p, 40.0)
		horns_ = horns_.filter(func(x): return x.gone)
		bars = bars.filter(func(x): return str(x.k) != "horn")
	elif k == "maw" and not hold_.is_empty() and d.left() > 0:
		d.open_up("burst")

func dust_col() -> Color:
	return Color(0.80, 0.66, 0.60)

func edge_at() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * TIP * VOX

# ------------------------------------------------------------------ his blows

func event(n: String):
	match n:
		"whoosh":
			sound("king_swing", 0.0)
		"burn":
			if d.phase >= 2:
				for i in range(4):
					_burn(d.at + Vector2.from_angle(d.yaw - 0.9 + 0.6 * i) * 66.0)
			_break_front(70.0)
		"split":
			sound("king_slam", 1.0)
			s.shake = maxf(s.shake, 0.9)
			var c: Vector2 = d.at + fwd() * 50.0
			dust(c, 30.0, 14)
			smash_near(c, 26.0)
			for a_ in ([0.0] if d.phase == 0 else [-0.5, 0.0, 0.5]):
				var a: float = d.yaw + float(a_)
				bar(c, a, reach_of(c, a, CRACK_L, true), 12.0, 0.34, CRACK_DMG, "crack", 80.0)
			if d.phase >= 2:
				for i in range(5):
					_burn(c + Vector2.from_angle(TAU * i / 5.0) * 26.0)
		"charge":
			sound("king_step", 0.0)
			s.shake = maxf(s.shake, 0.4)
		"spring":
			var to: Vector2 = s.clear_spot(lead(0.5))
			sound("king_slam", -7.0, 1.3)
			dust(d.at, 20.0, 10)
			if to.distance_to(d.at) > 6.0:
				d.yaw = (to - d.at).angle()
			fly = {"a": d.at, "b": to, "t": 0.0}
			mark(to, LEAP_R, 0.76, LEAP_DMG, "leap", 150.0)
		"hold":
			sound("king_pull", 0.0)
			hold_ = {"t": 0.0, "took": 0.0}
		"blow":
			hold_ = {}
			sound("king_burst", 1.0)
			s.shake = maxf(s.shake, 1.0)
			flash_ = {"p": d.at + fwd() * 14.0, "t": 0.0, "c": VOID, "r": 96.0}
			dust(d.at, 60.0, 18)
			for bl in blocks:
				if bl.up and (bl.p as Vector2).distance_to(d.at) < 84.0:
					smash(bl)
		"loose":
			sound("king_horns", 0.0, 1.2)
			for i in range(6):
				horns_.append({"i": i, "p": o.neck, "a": d.yaw, "gone": false, "t": 0.0, "aim": false, "b": Vector2.ZERO})
		"ring":
			var c: Vector2 = d.at + fwd() * 20.0
			sound("king_slam", 0.0, [1.0, 1.1, 0.88][beat % 3])
			s.shake = maxf(s.shake, 0.7)
			dust(c, 18.0, 10)
			ring(c, RING_V[beat % 3], 330.0, RING_DMG)
			beat += 1
		"dark":
			sound("king_eclipse", 0.0, 0.8)
		"night":
			sound("king_burst", 2.0, 0.7)
			s.shake = maxf(s.shake, 1.0)
			flash_ = {"p": d.at, "t": 0.0, "c": VOID, "r": 150.0}

func begin(n: String):
	super(n)
	beat = 0
	horns_ = horns_.filter(func(x): return x.gone and float(x.t) < 0.5)

func _break_front(r: float):
	for bl in blocks:
		var y: Vector2 = (bl.p as Vector2) - d.at
		if bl.up and y.length() < r + 14.0 and absf(angle_difference(d.yaw, y.angle())) < 1.2:
			smash(bl)

func _burn(p: Vector2):
	if s.floor_at(p):
		hot.append({"p": p + Vector2(rnd(-6, 6), rnd(-6, 6)), "t": 0.0})

func _hot(p: Vector2) -> bool:
	return hot.any(func(x): return float(x.t) > 0.25 and (x.p as Vector2).distance_to(p) < HOT_R)

func landed_on(m: Dictionary):
	if str(m.k) != "leap":
		return
	sound("king_slam", 2.0)
	s.shake = maxf(s.shake, 1.0)
	dust(m.p, 34.0, 16)
	smash_near(m.p, 30.0)
	ring(m.p, 190.0, 230.0 if d.phase == 0 else 330.0, RING_DMG)
	if d.phase >= 2:
		for i in range(6):
			_burn((m.p as Vector2) + Vector2.from_angle(TAU * i / 6.0) * 36.0)

func barred(x: Dictionary):
	var f := Vector2.from_angle(float(x.a))
	if str(x.k) == "crack":
		sound("king_slam", -6.0, 1.3)
		for i in range(7):
			var p: Vector2 = (x.p as Vector2) + f * float(x.far) * (i + 0.5) / 7.0
			s.acts.chips(p, f, 2, 10.0, "vx_act_stone", 1.4)
			hot.append({"p": p, "t": 0.0 if d.phase >= 2 else HOT_T - 0.7})
			for bl in blocks:
				if bl.up and Rect2(bl.r).grow(8.0).has_point(p):
					smash(bl)
	elif str(x.k) == "horn":
		sound("king_horn", -2.0)
		s.shake = maxf(s.shake, 0.3)
		s.acts.chips((x.p as Vector2) + f * float(x.far), -f, 3, 16.0, "vx_act_spark", 1.2)

func tick(n: String, mt: float, dt: float) -> bool:
	if not fly.is_empty():
		fly.t = float(fly.t) + dt
		var u := clampf(float(fly.t) / 0.76, 0.0, 1.0)
		d.at = (fly.a as Vector2).lerp(fly.b, u * u * (3.0 - 2.0 * u))
		feet = []
		if u >= 1.0:
			fly = {}
	if n == "skewer" and mt > 1.04 and mt < 1.44:
		_break_front(56.0)
	if not hold_.is_empty():
		hold_.t = float(hold_.t) + dt
		var y: Vector2 = d.to_you()
		if y.length() > float(WIDE) + 26.0 and float(s.player.roll) <= 0.0:
			s.player.p = s.move(s.player.p, -y.normalized() * GRIP * clampf(float(hold_.t) / 0.3, 0.0, 1.0) * dt, 7.0)
	if n == "horns":
		_crown(mt, dt)
	if n == "eclipse":
		var was := night
		night = clampf((mt - 0.4) / 0.7, 0.0, 1.0) if mt < 2.34 else clampf(1.0 - (mt - 2.44) / 0.5, 0.0, 1.0)
		if int(was * 6.0) != int(night * 6.0):
			s.relight()
	return false

## Six of them in a fan over his shoulders, each with its own line to you.
func _crown(mt: float, dt: float):
	for x in horns_:
		x.t = float(x.t) + dt
		if x.gone:
			continue
		var i := int(x.i)
		var a: float = d.yaw + PI + (i - 2.5) * 0.52
		var to := Vector3(d.at.x + cos(a) * 34.0, d.at.y + sin(a) * 34.0, 78.0 + 10.0 * sin(float(s.t) * 3.0 + i))
		x.p = (x.p as Vector3).lerp(to, 1.0 - exp(-dt * 9.0))
		var when := float(HORN_AT[i]) - (0.12 if d.phase >= 2 else 0.0)
		var p2 := Vector2(x.p.x, x.p.y)
		if not x.aim:
			x.a = (s.player.p - p2).angle()
			if mt >= when:
				x.aim = true
				var y: Vector2 = lead(0.25 if i % 2 == 0 else 0.0)
				x.a = (y - p2).angle()
				bar(p2, float(x.a), maxf(60.0, reach_of(p2, float(x.a), 640.0, true)), HORN_W, HORN_T, HORN_DMG, "horn", 70.0)
				sound("king_horns", -8.0, 1.5 + 0.1 * i)
		elif mt >= when + HORN_T:
			x.gone = true
			x.t = 0.0
			x.b = p2 + Vector2.from_angle(float(x.a)) * reach_of(p2, float(x.a), 640.0, true)

func work(_dt: float):
	d.yaw = PI * 0.5
	show_("throne_look" if s.player.p.distance_to(d.at) < 330.0 and (d.box as Rect2).has_point(s.player.p) else "throne")

func step(dt: float):
	super(dt)
	if not flash_.is_empty():
		flash_.t = float(flash_.t) + dt
		if float(flash_.t) > 0.6:
			flash_ = {}
	hot_cd = maxf(0.0, hot_cd - dt)
	for x in hot:
		x.t = float(x.t) + dt
	hot = hot.filter(func(x): return float(x.t) < HOT_T)
	if hot.size() > 26:
		hot = hot.slice(-26)
	if d.ph == "fight" and hot_cd <= 0.0 and _hot(s.player.p) and float(s.player.roll) <= 0.0:
		hot_cd = 0.4
		d.strike(9.0, 0.0, s.player.p)
	if d.mv != "horns":
		for x in horns_:
			x.t = float(x.t) + dt

func shape(qq: Dictionary):
	if not fly.is_empty():
		var u := clampf(float(fly.t) / 0.76, 0.0, 1.0)
		qq.air = maxf(0.0, 44.0 * sin(u * PI))
	if d.ph == "intro" and d.pt < 0.6 and d.falls == 0:       # up out of the seat
		qq.fwd = lerpf(-13.0, float(qq.fwd), smoothstep(0.0, 0.6, d.pt))

func stepped(i: int):
	super(i)
	kick({"z": -6.0})
	if s.player.p.distance_to(d.at) < 300.0:
		sound("king_step", -10.0)
		s.shake = maxf(s.shake, 0.12)

func posed(dt: float):
	if d.mv in ["cleave", "reap", "fall", "skewer"] and dt > 0.0 and d.mt > 0.38:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	var gd_: Vector3 = o.gd
	var on: bool = d.phase >= 2 and gone < 0.6 or d.mv in ["cleave", "reap", "fall", "skewer"] and d.mt > 0.3
	var up := (o.way as Basis).x if absf(hd.z) > 0.75 else Vector3(0, 0, 1)
	return [["vx_king_sword_%d" % int(on), hr, Limbs.aim(hd, up), Vector3(0, 0, 6.0), 0.4, hr + hd * 14.0 * VOX],
		["vx_king_maw_%d" % int(not hold_.is_empty()), o.ha_l, Limbs.aim(gd_, (o.way as Basis).x if absf(gd_.z) > 0.8 else Vector3(0, 0, 1)), Vector3(-1.0, 0, 6.4), 0.5, (o.ha_l as Vector3) + gd_ * 5.0 * VOX]]

func draw_more(v):
	var tt := float(s.t)
	v.put("vx_king_throne", throne, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, throne.y - 2.0)
	v.add_light(throne + Vector2(0, 14), 70.0, 110.0, FIRE, 1.2 * (1.0 - night))
	for i in range(fires.size()):
		var on := lit(i)
		v.put("vx_king_brazier_%d" % int(on), fires[i], 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (fires[i] as Vector2).y)
		if on:
			v.add_light((fires[i] as Vector2) + Vector2(0, 8), 44.0, 170.0, Color(1.0, 0.56, 0.24), (1.7 + 0.25 * sin(tt * 9.0 + i * 2.0)) * (1.0 - 0.9 * night))
	for f in [Vector2(-0.32, -0.16), Vector2(0.0, -0.10), Vector2(0.32, -0.16), Vector2(-0.32, 0.30), Vector2(0.0, 0.30), Vector2(0.32, 0.30)]:
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * (f as Vector2), 90.0, 250.0, Color(1.0, 0.80, 0.66) if d.phase == 0 or gone >= 0.0 else Color(1.0, 0.56, 0.48), [0.85, 0.7, 0.6][d.phase] * (1.0 - 0.95 * night))
	if d.mv == "eclipse" and d.mt < 2.4:
		v.add_light(d.at, 40.0, 116.0, Color(0.55, 0.72, 1.0), 5.0 * clampf(d.mt / 0.8, 0.0, 1.0))
	for x in hot:
		var u: float = float(x.t) / HOT_T
		var k := clampf(float(x.t) / 0.15, 0.0, 1.0) * (1.0 - u)
		Energy.puff(v, x.p, fposmod(tt * 1.6 + (x.p as Vector2).x * 0.13, 1.0), 0.55 * k + 0.15, v.energy(FIRE, 0.1), 5.0, (x.p as Vector2).y)
		v.add_light(x.p, 10.0, 56.0, FIRE, 1.6 * k)
	if not flash_.is_empty():
		var u: float = float(flash_.t) / 0.6
		Blasts.burn(v, "ball", flash_.p, u, float(flash_.r) * 0.75, 0.0, 8.0, null, v.energy(flash_.c, -0.1))
		v.add_light(flash_.p, 40.0, float(flash_.r) * 3.0, flash_.c, 5.0 * (1.0 - u))
	for x in horns_:
		if not x.gone:
			v.put_limb("vx_king_horn", x.p, Limbs.aim(Vector3(cos(float(x.a)), sin(float(x.a)), -0.12)), Vector3(0, 0, 5.0), 1.3, 0.0, d.at.y + (4.0 if sin(float(x.a) + PI) > 0.0 else -4.0), 0.0)
			v.add_light(Vector2(x.p.x, x.p.y), x.p.z, 40.0, FIRE, 1.4)
		elif float(x.t) < 0.5:
			var a := Vector2(x.p.x, x.p.y)
			var u := clampf(float(x.t) / 0.07, 0.0, 1.0)
			var p: Vector2 = a.lerp(x.b, u)
			v.put_limb("vx_king_horn", Vector3(p.x, p.y, lerpf(x.p.z, 14.0, u)), Limbs.aim(Vector3(cos(float(x.a)), sin(float(x.a)), -0.2)), Vector3(0, 0, 5.0), 1.3, 0.0, p.y, 0.0)
			if float(x.t) < 0.18:
				Energy.beam(v, a, x.b, v.energy(FIRE, -0.1), tt, 5.0 * (1.0 - float(x.t) / 0.18), 24.0, "beam", maxf(a.y, (x.b as Vector2).y) + 2.0)
			v.add_light(p, 18.0, 80.0, FIRE, 2.2 * (1.0 - float(x.t) * 2.0))
	if o.is_empty():
		return
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(9, 0, 5) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 30.0, FIRE, 0.9)
	if torso() == "torso_1":
		var c: Vector3 = Body.on_chest(o, Vector3(8, 0, 11.6))
		v.add_light(Vector2(c.x, c.y), c.z, 90.0, FIRE, 2.2 if gone < 0.0 else maxf(0.0, 2.2 - gone))
	if not hold_.is_empty():
		var m := _mouth()
		var m2 := Vector2(m.x, m.y)
		var u := clampf(float(hold_.t) / 1.3, 0.0, 1.0)
		var c: Color = v.energy(VOID, -0.15)
		Energy.orb(v, m2, 4.0 + 9.0 * u, c, tt, m.z, d.at.y + 6.0)
		v.add_light(m2, m.z, 90.0 + 80.0 * u, VOID, 1.6 + 2.0 * u)
		if d.to_you().length() < 420.0:
			Energy.chain(v, m2, s.player.p, c, 18.0, 6.0)
		for i in range(10):              # everything loose goes to it
			var k := fposmod(tt * 0.9 + i * 0.1, 1.0)
			var p := m2 + Vector2.from_angle(i * 2.4 + tt * 0.6) * (150.0 * (1.0 - k) + 6.0)
			Energy.orb(v, p, 1.6 + 1.2 * k, c, tt + i, lerpf(4.0, m.z, k), p.y)
