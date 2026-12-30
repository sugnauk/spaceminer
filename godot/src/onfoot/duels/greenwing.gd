extends "res://src/onfoot/duels/fighter.gd"
## Greenwing (onfoot/duel.gd): a mantis that can't leave a light alone. She
## stands very still and then doesn't. Two hooks folded along her forearms, a
## needle gun on her hip that shoots by itself, and wings. Shoot a dark lamp and
## it lights, and she dives at it and sticks. Later she smashes the lamps, so
## choose the one you want her at; and when they are all gone it is your own
## suit light she comes for: she lands where you point it.
## Models: art/voxel/pipeline/boss_green.py.

const HP := 9000.0
const HARD := 1.35
const WIDE := 12.0
const BODY := 9.0
const REACH := 66.0
const SPEED := 90.0
const CRACKED := "fallen"

const SPEC := {"n": "vx_green_", "hip": 2.2, "thigh": 9.6, "shin": 9.6, "ankle": 1.8, "waist": 2.0, "shoulder": Vector3(0.4, 4.8, 12.4), "arm": 7.6, "fore": 10.2,
	"neck": Vector3(0.9, 0, 17.2), "sock": 4.8, "pad": Vector3(0, -0.6, 4.8), "fork": 6.0,
	"thick": {"arm": 3.5, "fore": 4.5, "thigh": 4.0, "shin": 4.0}, "long": {"arm": 7.6, "fore": 9.0, "thigh": 9.6, "shin": 9.6}}
const TIP := 20.0
const HINGE := Vector3(-3.6, 2.2, 13.4)  # where a wing case hangs from, in the chest's own voxels

## A hook lies back along her forearm when hd (right) or gd (left) points at
## the elbow, and is out when it points away. open: how far her wings are.
const POSES := {
	"rest": {"z": 17.4, "lean": 0.10, "rh": Vector3(8, 4, 23), "hd": Vector3(-0.5, 0.3, -0.8), "lh": Vector3(8, -4, 23), "gd": Vector3(-0.5, -0.3, -0.8), "wide": 4.6, "step": 3.0},
	"stalk": {"z": 15.4, "lean": 0.32, "nod": -0.15, "rh": Vector3(8, 5, 22), "hd": Vector3(-0.4, 0.4, -0.8), "lh": Vector3(9, -4, 24), "gd": Vector3(-0.4, -0.4, -0.8), "wide": 5.4, "step": 6.0},
	"sway": {"z": 15.4, "lean": 0.24, "side": 0.16, "nod": -0.1, "look": 0.3, "rh": Vector3(8, 5, 23), "hd": Vector3(-0.4, 0.4, -0.8), "lh": Vector3(9, -4, 25), "gd": Vector3(-0.4, -0.4, -0.8), "wide": 5.4, "step": 5.0},
	"snip_back": {"z": 14.6, "lean": 0.14, "turn": 0.8, "rh": Vector3(-5, 10, 27), "hd": Vector3(-0.3, 0.7, 0.65), "lh": Vector3(9, -4, 23), "gd": Vector3(-0.3, -0.4, -0.8), "wide": 5.4, "step": 6.0},
	"snip_hit": {"z": 13.4, "fwd": 4.0, "lean": 0.48, "turn": -0.3, "rh": Vector3(13, 0, 17), "hd": Vector3(0.90, -0.35, -0.25), "lh": Vector3(3, -8, 23), "gd": Vector3(-0.5, -0.6, -0.5), "wide": 5.0, "step": 9.0},
	"snip_thru": {"z": 13.8, "fwd": 3.0, "lean": 0.4, "turn": -0.95, "rh": Vector3(6, -8, 14), "hd": Vector3(-0.1, -0.96, -0.2), "lh": Vector3(-4, -9, 25), "gd": Vector3(-0.4, -0.6, 0.7), "wide": 5.0, "step": 7.0},
	"snap_back": {"z": 14.6, "lean": 0.14, "turn": -0.8, "lh": Vector3(-5, -10, 27), "gd": Vector3(-0.3, -0.7, 0.65), "rh": Vector3(9, 4, 23), "hd": Vector3(-0.3, 0.4, -0.8), "wide": 5.4, "step": -5.0},
	"snap_hit": {"z": 13.4, "fwd": 4.0, "lean": 0.48, "turn": 0.3, "lh": Vector3(13, 0, 17), "gd": Vector3(0.90, 0.35, -0.25), "rh": Vector3(3, 8, 23), "hd": Vector3(-0.5, 0.6, -0.5), "wide": 5.0, "step": -8.0},
	"snap_thru": {"z": 13.8, "fwd": 3.0, "lean": 0.4, "turn": 0.95, "lh": Vector3(6, 8, 14), "gd": Vector3(-0.1, 0.96, -0.2), "rh": Vector3(-4, 9, 25), "hd": Vector3(-0.4, 0.6, 0.7), "wide": 5.0, "step": -5.0},
	"pray": {"z": 17.4, "fwd": -2.0, "lean": -0.06, "nod": 0.2, "rh": Vector3(6, 3, 34), "hd": Vector3(-0.25, 0.15, 0.95), "lh": Vector3(6, -3, 34), "gd": Vector3(-0.25, -0.15, 0.95), "wide": 4.6, "step": 5.0},
	"pray_top": {"z": 18.0, "fwd": -3.0, "lean": -0.22, "nod": 0.2, "side": 0.08, "rh": Vector3(2, 6, 37), "hd": Vector3(-0.6, 0.3, 0.74), "lh": Vector3(2, -6, 37), "gd": Vector3(-0.6, -0.3, 0.74), "wide": 4.6, "step": 6.0},
	"pray_hit": {"z": 11.4, "fwd": 6.0, "lean": 0.80, "rh": Vector3(15, 3, 13), "hd": Vector3(0.62, -0.25, -0.74), "lh": Vector3(15, -3, 13), "gd": Vector3(0.62, 0.25, -0.74), "wide": 5.6, "step": 10.0},
	"stuck": {"z": 12.0, "fwd": 3.0, "lean": 0.72, "nod": 0.1, "rh": Vector3(14, 4, 13), "hd": Vector3(0.55, -0.2, -0.80), "lh": Vector3(14, -4, 13), "gd": Vector3(0.55, 0.2, -0.80), "wide": 5.8, "step": 8.0, "open": 0.25},
	"crouch": {"z": 8.4, "fwd": -2.0, "lean": 0.66, "nod": -0.35, "rh": Vector3(6, 7, 12), "hd": Vector3(-0.5, 0.6, -0.4), "lh": Vector3(6, -7, 12), "gd": Vector3(-0.5, -0.6, -0.4), "wide": 6.6, "step": 4.0, "open": 0.8},
	"leap": {"z": 17.0, "lean": 0.25, "nod": -0.1, "rh": Vector3(4, 9, 31), "hd": Vector3(0.1, 0.45, 0.88), "lh": Vector3(4, -9, 31), "gd": Vector3(0.1, -0.45, 0.88), "wide": 5.0, "step": 8.0, "air": 30.0, "open": 1.0},
	"dive": {"z": 15.0, "lean": 0.85, "nod": -0.4, "rh": Vector3(12, 7, 20), "hd": Vector3(0.75, 0.1, -0.65), "lh": Vector3(12, -7, 20), "gd": Vector3(0.75, -0.1, -0.65), "wide": 4.6, "step": 9.0, "air": 16.0, "open": 0.8},
	"land": {"z": 9.4, "fwd": 1.0, "lean": 0.66, "rh": Vector3(13, 7, 9), "hd": Vector3(0.6, 0.35, -0.7), "lh": Vector3(13, -7, 9), "gd": Vector3(0.6, -0.35, -0.7), "wide": 7.0, "step": 3.0, "open": 0.9},
	"hip": {"z": 15.0, "lean": 0.14, "turn": -0.7, "look": 0.5, "rh": Vector3(2, 8, 25), "hd": Vector3(-0.3, 0.5, -0.8), "lh": Vector3(-2, -10, 24), "gd": Vector3(-0.5, -0.5, -0.6), "wide": 5.4, "step": -4.0},
	"hip_kick": {"z": 14.8, "fwd": -1.0, "lean": 0.08, "turn": -0.8, "look": 0.55, "rh": Vector3(1, 9, 26), "hd": Vector3(-0.3, 0.5, -0.8), "lh": Vector3(-3, -10, 25), "gd": Vector3(-0.5, -0.5, -0.6), "wide": 5.4, "step": -4.0},
	"hover": {"z": 16.0, "lean": 0.42, "nod": -0.15, "rh": Vector3(9, 6, 21), "hd": Vector3(-0.2, 0.5, -0.8), "lh": Vector3(9, -6, 21), "gd": Vector3(-0.2, -0.5, -0.8), "wide": 3.6, "step": 7.0, "air": 24.0, "open": 1.0},
	"sow": {"z": 16.0, "lean": 0.02, "nod": -0.2, "rh": Vector3(8, 13, 26), "hd": Vector3(0.5, 0.7, 0.4), "lh": Vector3(8, -13, 26), "gd": Vector3(0.5, -0.7, 0.4), "wide": 5.0, "step": 3.0, "open": 0.7},
	"wings": {"z": 12.4, "lean": 0.50, "nod": 0.1, "rh": Vector3(10, 6, 13), "hd": Vector3(0.3, 0.2, -0.9), "lh": Vector3(10, -6, 13), "gd": Vector3(0.3, -0.2, -0.9), "wide": 6.0, "step": 4.0, "open": 0.85},
	"tangled": {"z": 14.0, "fwd": 4.0, "lean": 0.62, "nod": -0.25, "rh": Vector3(15, 5, 26), "hd": Vector3(0.7, -0.5, 0.5), "lh": Vector3(15, -5, 27), "gd": Vector3(0.7, 0.5, 0.5), "wide": 6.4, "step": 7.0, "open": 1.0},
	"stun": {"z": 7.4, "lean": 0.46, "side": 0.34, "nod": 0.3, "rh": Vector3(9, 10, 5), "hd": Vector3(0.5, 0.6, -0.4), "lh": Vector3(5, -9, 9), "gd": Vector3(0.2, -0.7, -0.6), "wide": 6.4, "step": 6.0, "open": 0.6},
	"rage": {"z": 18.0, "lean": -0.24, "nod": -0.3, "rh": Vector3(2, 13, 31), "hd": Vector3(0.1, 0.6, 0.8), "lh": Vector3(2, -13, 31), "gd": Vector3(0.1, -0.6, 0.8), "wide": 5.6, "step": 0.0, "open": 1.0},
	"knees": {"z": 7.4, "lean": 0.50, "nod": 0.5, "rh": Vector3(11, 7, 8), "hd": Vector3(0.5, 0.4, -0.7), "lh": Vector3(11, -7, 8), "gd": Vector3(0.5, -0.4, -0.7), "wide": 5.6, "step": 5.0, "open": 0.5},
	"dead": {"z": 3.4, "fwd": -5.0, "lean": 1.45, "nod": 0.1, "side": 0.1, "rh": Vector3(18, 11, 3), "hd": Vector3(0.5, 0.8, 0), "lh": Vector3(18, -10, 3), "gd": Vector3(0.5, -0.8, 0), "wide": 5.0, "step": 3.0, "open": 0.8},
}

const MOVES := {
	# quick: she was folded, and then she isn't
	"snip": {"t": 1.25, "link": 0.92, "cue": "green_click", "track": 0.54, "rate": 6.5, "go": [0.62, 0.85, 86.0],
		"keys": [[0.30, "snip_back", "out"], [0.76, "snip_back", ""], [0.84, "snip_hit", "in"], [0.93, "snip_thru", "out"], [1.04, "snip_thru", ""], [1.25, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.90, "k": "arc", "r": 66.0, "a": [-1.2, 1.1], "dmg": 36.0, "push": 50.0}], "do": [[0.77, "whoosh"]]},
	"snap": {"t": 1.25, "link": 0.92, "cue": "green_click", "track": 0.54, "rate": 6.5, "go": [0.62, 0.85, 86.0],
		"keys": [[0.30, "snap_back", "out"], [0.76, "snap_back", ""], [0.84, "snap_hit", "in"], [0.93, "snap_thru", "out"], [1.04, "snap_thru", ""], [1.25, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.90, "k": "arc", "r": 66.0, "a": [-1.1, 1.2], "dmg": 36.0, "push": 50.0}], "do": [[0.77, "whoosh"]]},
	# held: hands together. She sways, and you hear nothing
	"pray": {"t": 1.95, "held": 1.48, "cue": "green_hiss", "track": 1.20, "rate": 3.6, "go": [1.32, 1.52, 110.0],
		"keys": [[0.36, "pray", "out"], [0.86, "pray_top", ""], [1.44, "pray_top", ""], [1.53, "pray_hit", "in"], [1.95, "stuck", ""]],
		"hits": [{"at": 1.48, "to": 1.60, "k": "disc", "d": 44.0, "r": 40.0, "dmg": 62.0, "push": 110.0}], "do": [[1.40, "whoosh"], [1.52, "hooked"]]},
	# steady: down, wings out, and up. Her shadow is where she's coming down
	"pounce": {"t": 1.75, "link": 1.45, "cue": "green_crouch", "track": 0.44, "rate": 6.0,
		"keys": [[0.36, "crouch", "out"], [0.50, "crouch", ""], [0.72, "leap", "out"], [0.94, "leap", ""], [1.12, "dive", ""], [1.20, "land", "in"], [1.42, "land", ""], [1.75, "stalk", ""]],
		"hits": [], "do": [[0.48, "spring"]]},
	# at a light: the lamp you lit
	"lamp": {"t": 1.75, "cue": "green_crouch", "track": 0.44, "rate": 6.0,
		"keys": [[0.36, "crouch", "out"], [0.50, "crouch", ""], [0.72, "leap", "out"], [0.94, "leap", ""], [1.12, "dive", ""], [1.20, "tangled", "in"], [1.75, "tangled", ""]],
		"hits": [], "do": [[0.48, "tolamp"], [1.30, "caught"]]},
	# ... and one you didn't, so you can't
	"cull": {"t": 1.75, "link": 1.55, "cue": "green_crouch", "track": 0.44, "rate": 6.0,
		"keys": [[0.36, "crouch", "out"], [0.50, "crouch", ""], [0.72, "leap", "out"], [0.94, "leap", ""], [1.12, "dive", ""], [1.20, "land", "in"], [1.42, "land", ""], [1.75, "stalk", ""]],
		"hits": [], "do": [[0.48, "tocull"]]},
	# from the hip, while she looks at you: slow, few, and there is room between them
	"needles": {"t": 2.30, "link": 1.95, "cue": "green_gun", "track": 1.4, "rate": 4.0,
		"keys": [[0.36, "hip", "out"], [0.82, "hip", ""], [0.87, "hip_kick", "out"], [1.10, "hip", ""], [1.56, "hip", ""], [1.61, "hip_kick", "out"], [1.90, "hip", ""], [2.30, "stalk", ""]],
		"hits": [], "do": [[0.84, "fan"], [1.58, "fan"]]},
	# up on her wings, round you, and what she drops goes off behind her
	"hover": {"t": 3.60, "link": 3.30, "cue": "green_wings", "track": 0.3, "rate": 4.0,
		"keys": [[0.30, "crouch", ""], [0.60, "hover", "out"], [2.90, "hover", ""], [3.05, "dive", ""], [3.16, "land", "in"], [3.60, "stalk", ""]],
		"hits": [], "do": [[0.56, "lift"], [2.95, "drop"]]},
	# gone up into the dark. Three passes, each along a line, and then she's down on you
	"passes": {"t": 1.75, "link": 1.45, "cue": "green_wings", "track": 0.2, "rate": 3.0,
		"keys": [[0.26, "crouch", "out"], [0.50, "leap", "out"], [0.90, "leap", ""], [1.12, "dive", ""], [1.20, "land", "in"], [1.42, "land", ""], [1.75, "stalk", ""]],
		"hits": [], "do": [[0.50, "up"]]},
	# last phase: lights, everywhere, and one of them is under you
	"sow": {"t": 2.70, "link": 2.35, "cue": "green_lure", "track": 1.6, "rate": 2.5,
		"keys": [[0.30, "crouch", ""], [0.52, "sow", "out"], [1.00, "sow", ""], [1.30, "sway", ""], [1.55, "sow", "out"], [2.10, "sow", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.50, "seeds"], [1.52, "seeds"]]},
}

const SEQS := [
	[
		{"k": "hooks", "moves": ["snip", "snap"], "end": "stuck", "far": 145.0},
		{"k": "feint", "moves": ["snip", "pray"], "end": "stuck", "far": 145.0},
		{"k": "leap", "moves": ["pounce"], "end": "wings", "near": 60.0, "reach": true},
		{"k": "pair", "moves": ["pounce", "snap"], "end": "wings", "near": 60.0},
		{"k": "needles", "moves": ["needles", "pounce"], "end": "wings", "near": 80.0},
		{"k": "light_a", "moves": ["lamp"], "end": "tangled", "lamp": true},
		{"k": "light_b", "moves": ["lamp"], "end": "tangled", "lamp": true},
	],
	[
		{"k": "air", "moves": ["hover"], "end": "wings"},
		{"k": "dark", "moves": ["passes"], "end": "wings"},
		{"k": "hooks", "moves": ["snip", "snap", "pray"], "end": "stuck", "far": 145.0},
		{"k": "leap", "moves": ["cull", "pounce"], "end": "wings", "near": 60.0, "reach": true},
		{"k": "needles", "moves": ["needles", "snap", "pray"], "end": "stuck", "near": 70.0},
		{"k": "light_a", "moves": ["lamp"], "end": "tangled", "lamp": true},
		{"k": "light_b", "moves": ["lamp"], "end": "tangled", "lamp": true},
	],
	[
		{"k": "sow", "moves": ["sow"], "end": "wings"},
		{"k": "crop", "moves": ["sow", "pounce"], "end": "wings"},
		{"k": "leap", "moves": ["pounce", "pounce"], "end": "wings", "near": 50.0, "reach": true},
		{"k": "dark", "moves": ["passes", "snip", "snap"], "end": "stuck"},
		{"k": "air", "moves": ["hover", "pounce"], "end": "wings"},
		{"k": "hooks", "moves": ["snip", "snap", "pounce", "pray"], "end": "stuck", "far": 145.0},
	],
]

const OPENS := {
	"stuck": {"t": 4.0, "spot": "any", "pose": "stuck"},      # both hooks in the rock
	"wings": {"t": 3.6, "spot": "back", "pose": "wings"},     # they won't fold: get behind her
	"tangled": {"t": 4.8, "spot": "any", "pose": "tangled"},  # hooked on a lamp, and she won't let go
	"fallen": {"t": 4.4, "spot": "any", "pose": "stun"},      # shot out of the air
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"wing_l": ["case_l", "wing_l"], "wing_r": ["case_r", "wing_r"], "gun": ["gun", "hips"], "eyes": ["head"], "stagger": ["torso"]}      # which of her parts each target is (duel.gd glows())
const ALL_OPEN := ["stuck", "wings", "tangled", "fallen"]
const TARGETS := [
	[{"k": "wing_l", "hp": 0.05, "own": true}, {"k": "wing_r", "hp": 0.05, "own": true}],
	[{"k": "gun", "hp": 0.09, "in": {"needles": [0.30, 9.0]}, "open": ALL_OPEN}],
	[{"k": "eyes", "hp": 0.09, "own": true}],
]
const FALLS := ["pounce", "egg"]
const HOW := ["Shoot a dark lamp to light it. She can't leave a light alone", "She smashes lamps now. Light the one you want her at", "Your suit light is the last one. She lands where you point it, and it shows her eyes"]
const AGAIN := ["There you are. I left a light on.", "Brighter. Come in brighter."]
const SAY := ["You're brighter than the others. Come up here.", "Every light in here is mine."]
const ACID := Color(0.72, 1.0, 0.30)
const AMBER := Color(1.0, 0.70, 0.26)
const PINK := Color(1.0, 0.34, 0.64)
const POUNCE_R := 46.0
const POUNCE_DMG := 50.0
const FLY_T := 0.68              # s from the spring to the floor
const FAN := 4                   # needles a burst
const MOTE_V := 170.0
const MOTE_TURN := 0.9           # rad/s
const MOTE_DMG := 13.0
const DROP_R := 32.0
const DROP_DMG := 32.0
const HANG_R := 118.0            # how far off she circles
const HANG_W := 1.75             # rad/s
const PASS_W := 22.0
const PASS_T := 1.0
const PASS_DMG := 44.0
const SEED_R := 40.0
const SEED_DMG := 44.0
const FALL := 0.03               # of her health, while she hangs there

const LAMP_HP := 55.0            # a shot or three, and it catches
const LAMP_T := 14.0             # s it burns
const GROW_T := 12.0             # s with none left until one grows back
const BEAM := 0.42               # rad either side of your aim that your suit light reaches
const BEAM_FAR := 250.0
const STARE := 0.5               # s of it on her before her eyes show

var fly := {}                    # {a, b, t, T}: a leap she is in
var hang_ := {}                  # {a, s, t, drop, took}: up on her wings
var up_ := {}                    # {t, n, a, b}: somewhere over the lights, or crossing
var motes: Array = []            # {p, a, t}
var lures: Array = []            # {p, up, on: s it still burns, hp}
var want := {}                   # the lamp she is on her way to
var bare_t := 0.0                # s without a lamp standing
var stare := 0.0                 # s your light has been on her
var fan_ := 0.0                  # how far open her wings are, 0..1
var beat := 0.0

func _init(duel):
	super(duel)
	gate = "vx_green_gate"
	col = Color("#c8ff7a")
	glow_ = ACID
	lamp = 0.4
	stride = 0.15
	hang("hips", Vector3(-2.2, 0, 5.4), Vector3(-1, 0, 0), 6.0, ["belly", "belly", "belly_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	var k := 0
	for f in [Vector2(-0.30, -0.14), Vector2(0.30, -0.14), Vector2(-0.18, 0.22), Vector2(0.18, 0.22), Vector2(-0.41, 0.20), Vector2(0.41, 0.20)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-12, 12), rnd(-8, 8))
		if room_for(p, 60.0):
			block(p, Vector2(24, 20), "vx_green_trunk_%d" % (k % 3), "vx_green_trunk_x", 0.0)
		k += 1
	for f in [Vector2(-0.13, -0.40), Vector2(0.15, -0.42), Vector2(-0.36, -0.40), Vector2(0.38, -0.38)]:
		stand.append(["vx_green_cocoon", c + r.size * f, rnd(0.9, 2.2)])
	for i in range(7):
		var p: Vector2 = c + r.size * Vector2(rnd(-0.42, 0.42), rnd(-0.34, 0.40))
		decals.append(["vx_green_bones", p, rnd(0, TAU)])
	for f in [Vector2(0.0, -0.30), Vector2(-0.24, -0.32), Vector2(0.24, -0.32), Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(-0.30, 0.42), Vector2(0.30, 0.42)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 26.0):
			lures.append({"p": p, "up": true, "on": 0.0, "hp": LAMP_HP})
	d.yaw = PI * 0.5
	return c + Vector2(0, -r.size.y * 0.16)

func lit(i: int) -> bool:
	return bool(lures[i].up) and (gone >= 0.0 or float(lures[i].on) > 0.0)

func _burning() -> Dictionary:
	for x in lures:
		if x.up and float(x.on) > 0.0:
			return x
	return {}

func _lamps(up_: bool):
	for x in lures:
		x.up = up_
		x.on = 0.0
		x.hp = LAMP_HP
	want = {}
	bare_t = 0.0

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0 or d.phase == 0:
		return lc
	return [Color(0.55, 0.95, 0.5), float(lc[1]) * [1.0, 0.6, 0.18][d.phase], lc[2]]

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("green_scream", -2.0)

func halt():
	super()
	fly = {}
	hang_ = {}
	up_ = {}
	want = {}

func reset():
	super()
	halt()
	motes = []
	_lamps(true)
	s.relight()

func turned(n: int):
	super(n)
	motes = []
	for x in lures if n == 2 else []:
		if x.up:
			_smash_lamp(x)
	_lamps(n < 2)
	sound("green_scream", 0.0)
	s.relight()

func over():
	super()
	motes = []
	sound("green_scream", 0.0, 0.7)
	s.relight()

func fallen():
	sound("green_land", -3.0)

func opening(k: String):
	super(k)
	fly = {}
	hang_ = {}
	up_ = {}
	match k:
		"fallen":
			sound("green_scream", -1.0, 1.25)
			sound("green_land", 0.0)
			s.shake = maxf(s.shake, 0.6)
			dust(d.at, 22.0, 12)
			marks = []
		"wings":
			sound("green_rattle", -1.0)

func closed(k: String):
	super(k)
	if not want.is_empty():                # she lets go of it, and it goes out; later it goes to pieces
		want.on = 0.0
		if d.phase == 1:
			_smash_lamp(want)
		want = {}
	if k == "stuck":
		sound("green_click", -2.0)
		kick({"lean": -1.6, "z": 24.0})

# lamps, and the light on your own suit

func may(q_: Dictionary) -> bool:
	return bool(q_.get("lamp", false)) != _burning().is_empty()

func touched(b: Dictionary, np: Vector2) -> bool:
	for x in lures:
		if x.up and float(x.on) <= 0.0 and Geometry2D.get_closest_point_to_segment(x.p, b.p, np).distance_to(x.p) < 15.0:
			_feed(x, float(b.dmg))
			return true
	return false

func blown(p: Vector2, r: float, dmg: float):
	for x in lures:
		if x.up and float(x.on) <= 0.0 and (x.p as Vector2).distance_to(p) < r + 8.0:
			_feed(x, dmg)

func _feed(x: Dictionary, dmg: float):
	x.hp = float(x.hp) - dmg
	s.acts.glitter(x.p, "spark", 3, 26.0)
	sound("green_click", -8.0, 1.6)
	if float(x.hp) > 0.0:
		return
	for y in lures:                       # one at a time: she'd not know where to look
		y.on = 0.0
	x.on = LAMP_T
	x.hp = LAMP_HP
	d.pick = {}
	sound("green_lure", 0.0)

func _smash_lamp(x: Dictionary):
	x.up = false
	x.on = 0.0
	x.hp = LAMP_HP
	sound("green_pop", -2.0, 0.8)
	s.acts.glitter(x.p, "spark", 8, 26.0)
	dust(x.p, 10.0, 6, false)

## The lamp nearest you that isn't the last but one.
func _next_cull() -> Dictionary:
	var up_: Array = lures.filter(func(x): return x.up and float(x.on) <= 0.0)
	if up_.size() < 3:
		return {}
	up_.sort_custom(func(a, b): return (a.p as Vector2).distance_to(s.player.p) < (b.p as Vector2).distance_to(s.player.p))
	return up_[0]

## Where she comes down to take hold of one: on your side of it, so it shows.
func _beside(x: Dictionary) -> Vector2:
	return (x.p as Vector2) + (s.player.p - (x.p as Vector2)).normalized() * 28.0

## Is your light on her?
func shone() -> bool:
	var y: Vector2 = d.at - s.player.p
	return bool(s.dark.get("on", true)) and y.length() < BEAM_FAR and absf((s.aim as Vector2).angle_to(y)) < BEAM

func bared(k: String) -> bool:
	if away():
		return false
	if k == "eyes":
		return stare > STARE
	return not d.opened.is_empty()

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return super(k)
	if k == "eyes":
		return (o.neck as Vector3) + (o.hdway as Basis) * Vector3(3, 0, 6) * VOX
	if k == "gun":
		return (o.hip as Vector3) + (o.hway as Basis) * Vector3(1.0, 4.6, 2.0) * VOX
	var sd := 1.0 if k == "wing_r" else -1.0
	return Body.on_chest(o, HINGE * Vector3(1, sd, 1) + Vector3(-3, 5.0 * sd * fan_, -5))

func broke(k: String):
	super(k)
	sound("green_scream", -3.0, 1.2)
	if k.begins_with("wing"):
		bit("vx_green_case", spot_of(k), 60.0)
	elif k == "gun":
		motes = []

func dust_col() -> Color:
	return Color(0.62, 0.66, 0.48)

func away() -> bool:
	return not up_.is_empty() and up_.get("a") == null

func showing() -> String:
	return "any" if not hang_.is_empty() else ""

func spots() -> Array:
	if o.is_empty():
		return []
	if str(d.opened.get("k", "")) == "wings" or not hang_.is_empty():
		return [Body.on_chest(o, Vector3(-4.0, 0, 8.0))]
	return [Body.on_chest(o, Vector3(2.0, 0, 9.0))]

func took(dmg: float):
	if hang_.is_empty():
		return
	hang_.took = float(hang_.took) + dmg
	if float(hang_.took) > float(d.e.max_hp) * FALL:
		hang_ = {}
		d.open_up("fallen")

func event(n: String):
	match n:
		"whoosh":
			sound("green_swish", -1.0)
		"hooked":
			sound("green_hook", 0.0)
			s.shake = maxf(s.shake, 0.55)
			var c: Vector2 = d.at + fwd() * 44.0
			dust(c, 20.0, 10)
			smash_near(c, 16.0)
		"spring":
			if d.phase == 2:                  # at your light, a few steps along it
				var to: Vector2 = s.player.p + (s.aim as Vector2) * 74.0
				_spring(to.clamp(d.box.position + Vector2(20, 24), d.box.end - Vector2(20, 14)))
			else:
				_spring(lead(0.42))
		"tolamp":
			want = _burning()
			_spring(_beside(want) if not want.is_empty() else lead(0.42))
		"caught":
			if want.is_empty():
				return
			sound("green_hook", 0.0)
			d.yaw = ((want.p as Vector2) - d.at).angle() if (want.p as Vector2).distance_to(d.at) > 3.0 else d.yaw
		"tocull":
			want = _next_cull()
			_spring(_beside(want) if not want.is_empty() else lead(0.42))
		"fan":
			_fan()
		"lift":
			sound("green_buzz", -2.0)
			dust(d.at, 18.0, 10, false)
			var y: Vector2 = d.at - s.player.p
			hang_ = {"a": y.angle(), "s": 1.0 if rnd(0, 1) < 0.5 else -1.0, "t": 0.0, "drop": 0.30, "took": 0.0}
		"drop":
			hang_ = {}
			_spring(lead(0.3), 0.42)
		"up":
			sound("green_buzz", -2.0)
			dust(d.at, 18.0, 10, false)
			up_ = {"t": 0.0, "n": 0, "a": null}
		"seeds":
			_seeds()

## Into the air, and down on the mark at the end of it.
func _spring(to: Vector2, T := FLY_T):
	sound("green_leap", 0.0)
	dust(d.at, 14.0, 8, false)
	to = s.clear_spot(to)
	d.yaw = (to - d.at).angle() if to.distance_to(d.at) > 6.0 else d.yaw
	fly = {"a": d.at, "b": to, "t": 0.0, "T": T}
	mark(to, POUNCE_R, T, POUNCE_DMG, "pounce", 120.0)

func _fan():
	sound("green_gun", 0.0)
	kick({"lean": -0.5})
	var a0: float = d.to_you().angle()
	for i in range(FAN):
		motes.append({"p": d.at + Vector2.from_angle(a0) * 16.0, "a": a0 + (i - (FAN - 1) * 0.5) * 0.44, "t": 0.0})

func _seeds():
	sound("green_lure", -2.0, 1.15)
	var c: Vector2 = lead(0.35)
	var a0: float = rnd(0.0, TAU)
	for i in range(6):
		var p := c if i == 0 else c + Vector2.from_angle(a0 + i * 2.4) * rnd(70.0, 170.0)
		if (d.box as Rect2).grow(-12.0).has_point(p):
			mark(p, SEED_R, [0.90, 1.15, 1.02, 1.40, 1.28, 1.55][i], SEED_DMG, "seed", 80.0)
			marks[-1].from = d.at

func landed_on(m: Dictionary):
	match str(m.k):
		"pounce":
			sound("green_land", 0.0)
			s.shake = maxf(s.shake, 0.6)
			dust(m.p, 26.0, 14)
			smash_near(m.p, 18.0)
			if d.mv == "cull" and not want.is_empty():
				_smash_lamp(want)
				want = {}
		"egg":
			sound("green_pop", -5.0)
			dust(m.p, 12.0, 6, false)
			s.acts.glitter(m.p, "spark", 5, 12.0)
			smash_near(m.p, 6.0)
			pops.append({"p": m.p, "t": 0.0, "c": ACID})
		"seed":
			sound("green_pop", -1.0, 0.8)
			s.shake = maxf(s.shake, 0.4)
			dust(m.p, 18.0, 8)
			smash_near(m.p, 12.0)
			pops.append({"p": m.p, "t": 0.0, "c": AMBER})

var pops: Array = []

func barred(x: Dictionary):
	if str(x.k) != "pass":
		return
	sound("green_pass", 0.0)
	s.shake = maxf(s.shake, 0.4)
	var f := Vector2.from_angle(float(x.a))
	for bl in blocks:
		if bl.up and in_line(bl.p, x.p, float(x.a), float(x.far), PASS_W + 4.0):
			smash(bl, -4.0)
	for i in range(8):
		s.acts.smoke((x.p as Vector2) + f * float(x.far) * i / 8.0, 5.0, 0.8, true)

func tick(n: String, _mt: float, dt: float) -> bool:
	if not fly.is_empty():
		fly.t = float(fly.t) + dt
		var u := clampf(float(fly.t) / float(fly.T), 0.0, 1.0)
		d.at = (fly.a as Vector2).lerp(fly.b, u * u * (3.0 - 2.0 * u))
		feet = []
		if u >= 1.0:
			fly = {}
	if n == "hover" and not hang_.is_empty():
		_hang(dt)
	if n == "passes" and not up_.is_empty():
		_over(dt)
		if not up_.is_empty():
			d.mt = 0.51                  # the clock waits till she comes down
		return true
	return false

func _hang(dt: float):
	hang_.t = float(hang_.t) + dt
	hang_.a = float(hang_.a) + float(hang_.s) * HANG_W * dt
	var to: Vector2 = s.player.p + Vector2.from_angle(float(hang_.a)) * HANG_R
	var in_ := to.clamp(d.box.position + Vector2(24, 34), d.box.end - Vector2(24, 20))
	if in_.distance_to(to) > 60.0:
		hang_.s = -float(hang_.s)          # a wall: back the other way
		hang_.a = float(hang_.a) + float(hang_.s) * 0.2
	d.at = (d.at as Vector2).move_toward(in_, 300.0 * dt)
	d.turn_to(d.to_you().angle(), 6.0, dt)
	feet = []
	hang_.drop = float(hang_.drop) - dt
	if float(hang_.drop) <= 0.0:
		hang_.drop = 0.72
		mark(lead(0.42), DROP_R, 0.85, DROP_DMG, "egg", 50.0)
		marks[-1].from = d.at
		sound("green_click", -7.0, 1.4)

## Three lines across the cave, and she comes along each. Then down.
func _over(dt: float):
	up_.t = float(up_.t) + dt
	feet = []
	if up_.a == null:
		if float(up_.t) < 0.40:
			return
		if int(up_.n) >= 3:
			up_ = {}
			var y: Vector2 = lead(0.3)
			d.at = s.clear_spot(y + Vector2(rnd(-40, 40), -60.0))
			_spring(y)
			return
		var a: float = rnd(-0.5, 0.5) + (0.0 if int(up_.n) % 2 == 0 else PI * 0.5) + (PI if rnd(0, 1) < 0.5 else 0.0)
		var c: Vector2 = lead(0.35)
		var f := Vector2.from_angle(a)
		var p := c
		while (d.box as Rect2).has_point(p - f * 8.0):
			p -= f * 8.0
		var q_ := c
		while (d.box as Rect2).has_point(q_ + f * 8.0):
			q_ += f * 8.0
		bar(p, a, p.distance_to(q_), PASS_W, PASS_T, PASS_DMG, "pass", 90.0)
		sound("green_buzz", -5.0, 1.0 + 0.12 * int(up_.n))
		up_ = {"t": 0.0, "n": int(up_.n) + 1, "a": p, "b": q_, "yaw": a}
		d.yaw = a
		d.at = p
	else:
		var u := (float(up_.t) - PASS_T + 0.16) / 0.32          # she is half way as the line strikes
		d.at = (up_.a as Vector2).lerp(up_.b, clampf(u, 0.0, 1.0))
		d.yaw = float(up_.yaw)
		if u >= 1.0:
			up_.t = 0.18 if int(up_.n) < 3 else 0.0
			up_.a = null

func shape(qq: Dictionary):
	if up_.get("a") != null:
		var dv := _named("dive")
		for k in dv:
			qq[k] = dv[k]
	if not fly.is_empty():
		var u := clampf(float(fly.t) / float(fly.T), 0.0, 1.0)
		qq.air = maxf(0.0, 46.0 * sin(u * PI))
	if not hang_.is_empty():
		qq.air = float(qq.air) + 3.0 * sin(float(s.t) * 5.0)
	fan_ = move_toward(fan_, clampf(float(qq.open), 0.0, 1.0), dt_ * 7.0)

func flying() -> bool:
	return not fly.is_empty() or not hang_.is_empty() or up_.get("a") != null

func due(p: Vector2) -> float:
	var t := super(p)
	for m in motes:
		var y: Vector2 = p - (m.p as Vector2)
		if y.length() < 70.0 and absf(angle_difference(float(m.a), y.angle())) < 0.5:
			t = minf(t, maxf(0.0, y.length() - 10.0) / MOTE_V)
	return t

func work(_dt: float):
	# still as a post, by the light. Only the head follows you
	show_("sway" if fmod(float(s.t), 7.0) < 1.2 else "rest")

func step(dt: float):
	super(dt)
	beat += dt
	for x in lures:
		if d.ph == "fight" and want.is_empty():
			x.on = maxf(0.0, float(x.on) - dt)
	if d.ph == "fight" and d.phase < 2 and not lures.is_empty() and not lures.any(func(x): return x.up):
		bare_t += dt
		if bare_t > GROW_T:                  # one grows back
			bare_t = 0.0
			lures[int(rnd(0, lures.size() - 0.01))].up = true
			sound("green_lure", -4.0, 0.8)
	stare = stare + dt if d.phase == 2 and d.ph == "fight" and shone() else maxf(0.0, stare - dt * 2.0)
	for x in pops:
		x.t = float(x.t) + dt
	pops = pops.filter(func(x): return float(x.t) < 0.45)
	for m in motes:
		m.t = float(m.t) + dt
		var y: Vector2 = s.player.p - (m.p as Vector2)
		m.a = rotate_toward(float(m.a), y.angle(), MOTE_TURN * dt)
		m.p = (m.p as Vector2) + Vector2.from_angle(float(m.a)) * MOTE_V * dt
		if d.ph != "fight" or not s.floor_at(m.p) or blocks.any(func(bl): return bl.up and Rect2(bl.r).has_point(m.p)):
			m.t = 99.0
		elif y.length() < 10.0:
			m.t = 99.0
			d.strike(MOTE_DMG, 12.0, m.p)
		else:
			for a in s.allies:
				if not a.down and (a.p as Vector2).distance_to(m.p) < 9.0:
					m.t = 99.0
					s.hurt_ally(a, d.bite(MOTE_DMG), m.p)
					break
	motes = motes.filter(func(m): return float(m.t) < 2.6)

func posed(dt: float):
	if d.mv in ["snip", "snap", "pray"] and dt > 0.0 and d.mt > 0.3:
		var left: bool = d.mv == "snap"
		trail.append([(o.ha_l if left else o.ha_r) + (o.gd if left else o.hd) * TIP * VOX, 0.16])

func parts() -> Array:
	var out: Array = []
	for k in ["r", "l"]:
		var h: Vector3 = o["ha_" + k]
		var dr: Vector3 = o.hd if k == "r" else o.gd
		out.append(["vx_green_blade", h, Limbs.aim(dr, (o.way as Basis).x * (1.0 if dr.z > 0.4 else -0.4) + Vector3(0, 0, 0.8 if absf(dr.z) < 0.8 else 0.0)), Vector3(-4.0, 0, 7.4), 0.5, h + dr * 9.0 * VOX])
	var ch: Basis = o.chest
	var open_ := fan_
	for sd in [-1.0, 1.0]:
		var at: Vector3 = Body.on_chest(o, HINGE * Vector3(1, sd, 1))
		# shut: down her back. Open: up and out to the side
		var dn := ch * Vector3(-0.22, sd * 0.10, -0.97)
		var ot := ch * Vector3(-0.45, sd * 0.80, 0.42)
		var dr: Vector3 = dn.slerp(ot, open_).normalized()
		var w := Limbs.aim(dr, ch * Vector3(-1, 0, 0.3))
		var of := "_r" if sd > 0.0 else "_l"
		out.append(["vx_green_case", at, Basis(w.x, w.y * sd, w.z), Vector3(-11.0, 0, 1.0), 0.0, at + dr * 10.0 * VOX, of])
		if open_ > 0.15:
			var flap := sin(beat * 46.0) * (0.55 if flying() else 0.05)
			for j in range(2):
				var wd := (ch * Vector3(-0.55 - 0.25 * j, sd * (0.85 - 0.15 * j), 0.10 - 0.45 * j + flap)).normalized()
				wd = dn.slerp(wd, open_).normalized()
				out.append(["vx_green_wing", at + ch * Vector3(-0.6, 0, -1.5 - 2.0 * j), Limbs.aim(wd, ch * Vector3(-0.3, 0, 1)), Vector3(-16.5, 0, 1), -0.3, at + wd * 12.0 * VOX, of])
	for sd in [-1.0, 1.0]:
		var hw: Basis = o.hdway
		var root: Vector3 = (o.neck as Vector3) + hw * Vector3(0.8, sd * 1.4, 10.0) * VOX
		var fd := (hw * Vector3(-0.35 + 0.1 * sin(float(s.t) * 3.0 + sd), sd * 0.45, 0.85)).normalized()
		out.append(["vx_green_feeler", root, Limbs.aim(fd, hw * Vector3(1, 0, 0)), Vector3(-10.0, 0, 1.4), 0.0, root + fd * 8.0 * VOX])
	var hip: Vector3 = (o.hip as Vector3) + (o.hway as Basis) * Vector3(1.0, 4.6, 2.0) * VOX
	var gd_: Vector3 = (o.way as Basis).x if not d.mv == "needles" else (Vector3(d.to_you().x, d.to_you().y, 0).normalized())
	out.append(["vx_green_gun", hip, Limbs.aim((gd_ + Vector3(0, 0, -0.12)).normalized()), Vector3(0, 0, 4.4), 0.3, hip + gd_ * 4.0 * VOX])
	return out

func draw_more(v):
	var tt := float(s.t)
	for i in range(lures.size()):
		var p: Vector2 = lures[i].p
		var on := lit(i)
		if not lures[i].up:                    # what is left of it
			v.put_limb("vx_green_lure_0", Vector3(p.x, p.y, 3.0), Basis(Vector3(0, 0, 1), i * 1.7) * Basis(Vector3(0, 1, 0), 1.45), Vector3.ZERO, 0.8, 0.0, p.y - 8.0, 0.0)
			continue
		v.put("vx_green_lure_1" if on else "vx_green_lure_0", p, 0.4 * sin(i * 2.0), 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if on:
			v.add_light(p + Vector2(6, 10), 32.0, 190.0, AMBER, 2.4 + 0.25 * sin(tt * 3.0 + i * 2.0))
			Energy.orb(v, p + Vector2(6, 0), 3.4 + 0.5 * sin(tt * 5.0), v.energy(AMBER, 0.1), tt, 34.0, p.y + 6.0)
		elif d.ph == "fight" and float(lures[i].hp) < LAMP_HP:
			v.add_light(p + Vector2(6, 10), 32.0, 60.0, AMBER, 0.8)
	if d.phase == 2 and bool(s.dark.get("on", true)) and d.ph in ["fight", "turn"] and gone < 0.0:      # all the light there is comes from you
		for x in [[34.0, 60.0, 1.2], [84.0, 90.0, 1.5], [150.0, 120.0, 1.3], [215.0, 130.0, 0.8]]:
			v.add_light(s.player.p + (s.aim as Vector2) * float(x[0]), 26.0, float(x[1]), Color(0.95, 0.98, 1.0), float(x[2]))
	for f in [Vector2(-0.30, -0.14), Vector2(0.0, -0.06), Vector2(0.30, -0.14), Vector2(-0.30, 0.30), Vector2(0.0, 0.32), Vector2(0.30, 0.30)]:
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * (f as Vector2), 90.0, 240.0, Color(0.94, 0.96, 0.72) if d.phase == 0 or gone >= 0.0 else Color(0.66, 1.0, 0.68), [0.85, 0.65, 0.22][d.phase] if gone < 0.0 else 0.8)
	for bl in blocks:
		if bl.up:
			v.add_light((bl.p as Vector2) + Vector2(0, 16), 34.0, 60.0, Color(0.5, 1.0, 0.85), 0.6)
	for m in marks:
		if str(m.k) == "egg":
			var u := float(m.t) / float(m.T)
			var fr: Vector2 = m.get("from", m.p)
			v.put_limb("vx_green_mote", Vector3(lerpf(fr.x, m.p.x, u), lerpf(fr.y, m.p.y, u), 46.0 * (1.0 - u * u) + 2.0), Basis(Vector3(0, 1, 0), 0.6 + u), Vector3(0, 0, 2), 1.7, 0.0, (m.p as Vector2).y)
			v.add_light(m.p, 8.0, 40.0, ACID, u)
		elif str(m.k) == "seed":
			var u := clampf(float(m.t) / 0.40, 0.0, 1.0)
			var p: Vector2 = (m.get("from", m.p) as Vector2).lerp(m.p, u)
			if u < 1.0:
				Energy.orb(v, p, 5.0, v.energy(AMBER, -0.1), tt, 10.0 + 60.0 * sin(u * PI), p.y)
			else:
				var k := (float(m.t) - 0.40) / maxf(0.05, float(m.T) - 0.40)
				v.put("vx_green_lure_2" if k > 0.55 and fmod(tt * 14.0, 1.0) < 0.6 else "vx_green_lure_1", p - Vector2(6, 0) * k, 0.0, 0.35 + 0.65 * minf(1.0, k * 2.0), Color(0, 0, 0, 1), 0.0, p.y)
				v.add_light(p, 26.0, 90.0, AMBER.lerp(PINK, k), 0.8 + 1.6 * k)
	for x in pops:
		var u: float = float(x.t) / 0.45
		Blasts.burn(v, "ball", x.p, u, 24.0 if x.c == ACID else 34.0, 0.0, 4.0, null, v.energy(x.c, -0.1))
		v.add_light(x.p, 18.0, 120.0, x.c, 3.4 * (1.0 - u))
	for m in motes:
		v.put_limb("vx_green_mote", Vector3(m.p.x, m.p.y, 24.0), Basis(Vector3(0, 0, 1), float(m.a)), Vector3(0, 0, 2), 1.5, 0.0, (m.p as Vector2).y + 3.0)
		v.add_light(m.p, 22.0, 40.0, AMBER, 1.0)
	if o.is_empty() or away():
		return
	var hd: Vector3 = o.neck
	if gone < 1.8:
		v.add_light(Vector2(hd.x, hd.y) + fwd() * 8.0, hd.z + 10.0, 30.0, PINK, 0.8)
	if up_.get("a") != null and float(up_.t) < PASS_T:      # two eyes, where she'll come out of the dark
		var u := clampf(float(up_.t) / PASS_T, 0.0, 1.0)
		var f := Vector2.from_angle(float(up_.yaw))
		for sd in [-1.0, 1.0]:
			var w: Vector2 = (up_.a as Vector2) + f * 10.0 + f.orthogonal() * 5.0 * sd
			Energy.orb(v, w, 2.0 + 4.0 * u, v.energy(PINK, 0.1), tt, 44.0, w.y + 30.0)
		v.add_light((up_.a as Vector2) + f * 16.0, 40.0, 60.0 + 60.0 * u, PINK, 0.8 + 2.4 * u)
	if fan_ > 0.3:
		v.add_light(d.at - fwd() * 12.0, 46.0, 70.0, Color(0.5, 1.0, 0.85), 1.0 * fan_)
