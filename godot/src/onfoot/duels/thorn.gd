extends "res://src/onfoot/duels/fighter.gd"
## Thornmother (onfoot/duel.gd): she hunts from inside a hedge of her own
## growing, bent low, with claws on one hand and Bitterroot in the other. She
## goes into the thorns and comes out of them; watch for the eyes. When she
## whistles, the pack runs the ground in lanes. Each time you hurt her the
## hedge comes further in.
## Fought in the open. Models: art/voxel/pipeline/boss_thorn.py.

const HP := 9500.0
const HARD := 1.4
const WIDE := 14.0
const BODY := 8.0
const REACH := 76.0
const SPEED := 86.0
const CRACKED := "yelp"

const SPEC := {"n": "vx_tt_", "hip": 2.5, "thigh": 8.4, "shin": 8.4, "ankle": 1.5, "waist": 2.0, "shoulder": Vector3(0, 5.8, 9.6), "arm": 6.2, "fore": 8.2,
	"neck": Vector3(1.4, 0, 11.4), "sock": 5.2, "pad": Vector3(0, -0.4, 4.6), "fork": 6.0,
	"thick": {"arm": 4.0, "fore": 4.0, "thigh": 4.5, "shin": 4.0}, "long": {"arm": 6.2, "fore": 7.0, "thigh": 8.4, "shin": 8.4}}
const TIP := 14.0

const POSES := {
	"rest": {"z": 11.6, "lean": 0.46, "nod": -0.10, "rh": Vector3(9, 8, 12), "hd": Vector3(0.7, 0.1, -0.6), "lh": Vector3(8, -8, 11), "gd": Vector3(0.6, 0.1, -0.7), "wide": 5.0, "step": 3.0},
	"stalk": {"z": 10.4, "lean": 0.58, "nod": -0.18, "rh": Vector3(11, 8, 14), "hd": Vector3(0.9, 0.0, 0.0), "lh": Vector3(11, -9, 13), "gd": Vector3(0.85, 0.1, -0.3), "wide": 6.0, "step": 5.0},
	"feed": {"z": 7.4, "fwd": -1.0, "lean": 0.86, "nod": 0.30, "rh": Vector3(9, 6, 7), "hd": Vector3(0.6, -0.4, -0.5), "lh": Vector3(11, -4, 5), "gd": Vector3(0.7, 0.3, -0.6), "wide": 5.6, "step": 3.0},
	"rake_back": {"z": 10.6, "lean": 0.34, "turn": -0.80, "rh": Vector3(9, 8, 14), "hd": Vector3(0.8, 0.2, -0.3), "lh": Vector3(-6, -11, 22), "gd": Vector3(-0.3, -0.7, 0.6), "wide": 6.0, "step": -5.0},
	"rake_hit": {"z": 9.6, "fwd": 4.0, "lean": 0.66, "turn": 0.15, "rh": Vector3(-4, 11, 14), "hd": Vector3(-0.2, 0.8, -0.3), "lh": Vector3(15, -1, 12), "gd": Vector3(0.95, 0.15, -0.25), "wide": 6.2, "step": -8.0},
	"rake_thru": {"z": 9.8, "fwd": 3.0, "lean": 0.62, "turn": 0.80, "rh": Vector3(-6, 9, 15), "hd": Vector3(-0.4, 0.7, -0.2), "lh": Vector3(8, 8, 9), "gd": Vector3(0.1, 0.95, -0.3), "wide": 6.2, "step": -6.0},
	"rend_back": {"z": 11.4, "lean": 0.20, "turn": 0.85, "rh": Vector3(-6, 9, 16), "hd": Vector3(-0.4, 0.7, 0.0), "lh": Vector3(3, 6, 27), "gd": Vector3(-0.2, 0.7, 0.7), "wide": 6.2, "step": 5.0},
	"rend_hit": {"z": 9.4, "fwd": 5.0, "lean": 0.76, "turn": -0.10, "rh": Vector3(4, 11, 11), "hd": Vector3(0.5, 0.6, -0.4), "lh": Vector3(15, -5, 13), "gd": Vector3(0.95, -0.2, -0.2), "wide": 6.4, "step": 9.0},
	"rend_thru": {"z": 9.8, "fwd": 3.0, "lean": 0.64, "turn": -0.80, "rh": Vector3(9, 8, 12), "hd": Vector3(0.8, 0.2, -0.3), "lh": Vector3(0, -13, 10), "gd": Vector3(-0.1, -0.9, -0.4), "wide": 6.4, "step": 6.0},
	"coil": {"z": 6.2, "fwd": -4.0, "lean": 0.80, "nod": -0.45, "rh": Vector3(8, 9, 5), "hd": Vector3(0.7, 0.3, -0.5), "lh": Vector3(8, -9, 5), "gd": Vector3(0.7, -0.2, -0.6), "wide": 7.0, "step": 4.0},
	"pounce": {"z": 12.0, "fwd": 2.0, "lean": 0.95, "nod": -0.35, "rh": Vector3(12, 9, 22), "hd": Vector3(0.8, 0.3, 0.2), "lh": Vector3(15, -8, 21), "gd": Vector3(0.9, -0.1, 0.1), "wide": 4.0, "step": -6.0},
	"land": {"z": 6.4, "fwd": 3.0, "lean": 0.96, "nod": -0.10, "rh": Vector3(11, 9, 4), "hd": Vector3(0.7, 0.4, -0.5), "lh": Vector3(14, -5, 4), "gd": Vector3(0.75, 0, -0.65), "wide": 7.0, "step": 5.0},
	"snagged": {"z": 8.2, "fwd": 1.0, "lean": 0.74, "nod": 0.10, "rh": Vector3(6, 9, 13), "hd": Vector3(0.4, 0.5, 0.3), "lh": Vector3(14, -4, 5), "gd": Vector3(0.7, 0, -0.7), "wide": 7.2, "step": -5.0, "open": 1.0},
	"aim": {"z": 10.8, "lean": 0.34, "turn": -0.35, "look": 0.30, "rh": Vector3(13, 4, 20), "hd": Vector3(0.98, 0.0, 0.10), "lh": Vector3(-1, -11, 17), "gd": Vector3(0.0, -0.7, 0.3), "wide": 6.0, "step": -4.0},
	"lob": {"z": 11.4, "lean": 0.16, "turn": -0.45, "look": 0.35, "rh": Vector3(10, 4, 27), "hd": Vector3(0.65, 0.0, 0.75), "lh": Vector3(-1, -11, 17), "gd": Vector3(0.0, -0.7, 0.3), "wide": 6.2, "step": -5.0},
	"whistle": {"z": 13.6, "lean": 0.02, "nod": -0.45, "rh": Vector3(7, 9, 14), "hd": Vector3(0.6, 0.3, -0.6), "lh": Vector3(9, -2, 27), "gd": Vector3(0.0, 0.7, 0.7), "wide": 5.2, "step": 2.0},
	"plant_up": {"z": 12.6, "lean": 0.05, "nod": -0.10, "rh": Vector3(4, 11, 26), "hd": Vector3(0.2, 0.4, 0.85), "lh": Vector3(4, -9, 29), "gd": Vector3(0.1, -0.2, 0.95), "wide": 5.8, "step": 3.0},
	"plant": {"z": 6.6, "fwd": 2.0, "lean": 0.94, "nod": -0.20, "rh": Vector3(12, 5, 4), "hd": Vector3(0.6, 0.1, -0.75), "lh": Vector3(13, -4, 3), "gd": Vector3(0.6, 0, -0.8), "wide": 7.0, "step": 4.0},
	"slink": {"z": 8.4, "lean": 1.00, "nod": -0.45, "rh": Vector3(10, 7, 6), "hd": Vector3(0.8, 0.1, -0.5), "lh": Vector3(10, -7, 6), "gd": Vector3(0.8, 0, -0.5), "wide": 4.4, "step": 7.0},
	"panting": {"z": 9.0, "lean": 0.70, "nod": 0.05, "rh": Vector3(9, 7, 7), "hd": Vector3(0.5, 0.1, -0.8), "lh": Vector3(10, -7, 6), "gd": Vector3(0.5, 0.1, -0.8), "wide": 6.6, "step": 3.0, "open": 1.0},
	"retch": {"z": 8.8, "lean": 0.60, "nod": 0.35, "turn": 0.2, "rh": Vector3(11, 5, 13), "hd": Vector3(0.4, -0.3, -0.8), "lh": Vector3(10, -2, 13), "gd": Vector3(0.2, 0.8, -0.3), "wide": 6.2, "step": -4.0, "open": 1.0},
	"yelp": {"z": 6.8, "lean": 0.20, "side": 0.38, "nod": 0.30, "rh": Vector3(6, 13, 5), "hd": Vector3(0.4, 0.7, -0.5), "lh": Vector3(7, -8, 18), "gd": Vector3(0.3, 0.5, 0.7), "wide": 6.6, "step": 5.0, "open": 1.0},
	"stun": {"z": 6.8, "lean": 0.20, "side": 0.38, "nod": 0.30, "rh": Vector3(6, 13, 5), "hd": Vector3(0.4, 0.7, -0.5), "lh": Vector3(7, -8, 18), "gd": Vector3(0.3, 0.5, 0.7), "wide": 6.6, "step": 5.0, "open": 1.0},
	"rage": {"z": 12.6, "lean": -0.06, "nod": -0.45, "rh": Vector3(3, 14, 21), "hd": Vector3(0.1, 0.7, 0.5), "lh": Vector3(3, -14, 22), "gd": Vector3(0.1, -0.7, 0.6), "wide": 6.6, "step": 0.0},
	"knees": {"z": 6.6, "lean": 0.50, "nod": 0.35, "rh": Vector3(9, 8, 5), "hd": Vector3(0.6, 0.3, -0.7), "lh": Vector3(9, -7, 5), "gd": Vector3(0.6, -0.2, -0.7), "wide": 5.6, "step": 4.0, "open": 1.0},
	"dead": {"z": 3.8, "fwd": -4.0, "lean": 1.44, "nod": 0.1, "side": -0.1, "rh": Vector3(14, 11, 3), "hd": Vector3(0.8, 0.6, 0), "lh": Vector3(15, -10, 3), "gd": Vector3(0.9, -0.4, 0), "wide": 5.4, "step": 3.0},
}

const MOVES := {
	# quick, up from under
	"rake": {"t": 1.39, "link": 1.07, "cue": "thorn_growl", "db": -5.0, "track": 0.55, "rate": 6.0, "go": [0.63, 0.84, 84.0],
		"keys": [[0.53, "rake_back", "out"], [0.77, "rake_back", ""], [0.86, "rake_hit", "in"], [0.97, "rake_thru", "out"], [1.13, "rake_thru", ""], [1.39, "stalk", ""]],
		"hits": [{"at": 0.82, "to": 0.93, "k": "arc", "r": 56.0, "a": [-1.25, 1.25], "dmg": 34.0, "push": 60.0}], "do": [[0.78, "swipe"]]},
	# steady, down across you
	"rend": {"t": 1.62, "link": 1.35, "cue": "thorn_hiss", "track": 0.73, "rate": 4.6, "go": [0.82, 1.02, 80.0],
		"keys": [[0.52, "rend_back", "out"], [0.95, "rend_back", ""], [1.05, "rend_hit", "in"], [1.17, "rend_thru", "out"], [1.35, "rend_thru", ""], [1.62, "stalk", ""]],
		"hits": [{"at": 1.00, "to": 1.12, "k": "arc", "r": 60.0, "a": [-1.35, 1.35], "dmg": 40.0, "push": 90.0}], "do": [[0.95, "swipe"]]},
	# held: she winds up like a spring, and waits, and then she's on you
	"pounce": {"held": 1.16, "t": 2.10, "link": 1.80, "cue": "thorn_crouch", "track": 1.10, "rate": 4.0,
		"keys": [[0.34, "coil", "out"], [1.16, "coil", ""], [1.26, "pounce", "out"], [1.52, "pounce", ""], [1.60, "land", "in"], [1.80, "land", ""], [2.10, "stalk", ""]],
		"hits": [], "do": [[1.16, "spring"]]},
	# Bitterroot: three, one after another, where you are and where you'll be
	"spit": {"t": 2.20, "link": 1.80, "cue": "thorn_gulp", "track": 1.30, "rate": 4.0,
		"keys": [[0.30, "lob", "out"], [0.44, "aim", ""], [0.50, "lob", "out"], [0.80, "aim", ""], [0.86, "lob", "out"], [1.24, "aim", ""], [1.30, "lob", "out"], [1.80, "stalk", ""], [2.20, "retch", ""]],
		"hits": [], "do": [[0.46, "glob"], [0.82, "glob"], [1.26, "glob"]]},
	# two fingers and a mask. They come through the hedge
	"whistle": {"t": 3.10, "link": 2.60, "cue": "thorn_whistle", "track": 2.4, "rate": 2.0,
		"keys": [[0.30, "whistle", "out"], [1.00, "whistle", ""], [1.40, "stalk", ""], [3.10, "stalk", ""]],
		"hits": [], "do": [[0.40, "hound"], [0.90, "hound"], [1.60, "hound"]]},
	# both hands in the ground: it comes up along a line, and again to either side
	"snare": {"t": 2.30, "link": 1.95, "cue": "thorn_creak", "track": 0.50, "rate": 4.0,
		"keys": [[0.34, "plant_up", "out"], [0.56, "plant_up", ""], [0.66, "plant", "in"], [1.80, "plant", ""], [2.30, "snagged", ""]],
		"hits": [], "do": [[0.66, "root"], [1.10, "roots"]]},
	# into the hedge. Eyes, and then all of her along that lane
	"lurk": {"t": 4.20, "cue": "thorn_rustle", "track": 0.0,
		"keys": [[0.20, "coil", "out"], [0.30, "pounce", "out"], [0.62, "slink", ""], [3.40, "slink", ""], [3.70, "land", ""], [4.20, "snagged", ""]],
		"hits": [], "do": [[0.22, "hide"], [1.05, "eyes"], [2.45, "eyes"]]},
}

const SEQS := [
	[
		{"k": "rake", "moves": ["rake", "rend"], "end": "panting", "far": 130.0},
		{"k": "late", "moves": ["rake", "pounce"], "end": "snagged", "far": 130.0},
		{"k": "spit", "moves": ["spit"], "end": "retch", "near": 60.0},
		{"k": "pounce", "moves": ["pounce", "rake"], "end": "panting", "near": 60.0, "reach": true},
		{"k": "snare", "moves": ["snare"], "end": "snagged"},
	],
	[
		{"k": "pack", "moves": ["whistle", "pounce"], "end": "snagged"},
		{"k": "lurk", "moves": ["lurk"], "end": "snagged"},
		{"k": "rake", "moves": ["rake", "rend", "rake"], "end": "panting", "far": 130.0},
		{"k": "spit", "moves": ["spit", "pounce"], "end": "snagged", "near": 50.0},
		{"k": "snare", "moves": ["snare", "spit"], "end": "retch"},
		{"k": "pounce", "moves": ["pounce", "rend"], "end": "panting", "near": 60.0, "reach": true},
	],
	[
		{"k": "pack", "moves": ["whistle", "lurk"], "end": "snagged"},
		{"k": "rake", "moves": ["rake", "rend", "rake", "pounce"], "end": "snagged", "far": 130.0},
		{"k": "snare", "moves": ["snare", "whistle"], "end": "panting"},
		{"k": "spit", "moves": ["pounce", "spit"], "end": "retch", "reach": true},
		{"k": "lurk", "moves": ["lurk", "rend"], "end": "panting"},
	],
]

const OPENS := {
	"panting": {"t": 3.5, "spot": "front", "pose": "panting"},
	"snagged": {"t": 3.5, "spot": "any", "pose": "snagged"},  # her own thorns have her by the arm
	"retch": {"t": 3.5, "spot": "any", "pose": "retch"},      # Bitterroot wants feeding
	"yelp": {"t": 3.5, "spot": "any", "pose": "yelp"},           # she leapt, and you went under her
	"stagger": {"t": 5.0, "spot": "any", "pose": "yelp"},
}
const GLOWS := {"gun": ["gun"], "hand": ["claws", "fist_l"], "back": ["tank"], "stagger": ["torso"]}      # which of its parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "gun", "hp": 0.09, "in": GUN_IN, "open": OPEN_ALL}],
	[{"k": "gun", "hp": 0.05, "in": GUN_IN, "open": OPEN_ALL}, {"k": "hand", "hp": 0.05, "in": HAND_IN, "open": OPEN_ALL}],
	[{"k": "back", "hp": 0.09, "in": BACK_IN, "open": OPEN_ALL, "size": 15.0}],
]
const OPEN_ALL := ["panting", "snagged", "retch", "yelp"]
const GUN_IN := {"spit": [0.2, 9.0], "rake": [0.3, 9.0], "pounce": [0.3, 1.2]}
const HAND_IN := {"whistle": [0.2, 9.0], "snare": [0.3, 9.0], "rend": [0.3, 9.0]}
const BACK_IN := {"pounce": [1.5, 9.0], "lurk": [2.9, 9.0], "snare": [0.5, 9.0], "rend": [1.0, 9.0], "rake": [0.8, 9.0]}
const FALLS := ["glob", "pounce"]
const AGAIN := ["You got up! Oh, they'll be pleased.", "Still warm. Still walking. Come here."]
const SAY := ["Good! You bleed me and you stay. They'll like you.", "Come in close, all of you. Supper."]
const ACID := Color(0.55, 1.0, 0.25)
const EYES := Color(1.0, 0.62, 0.16)
const POUNCE_T := 0.42
const POUNCE_R := 44.0
const POUNCE_DMG := 50.0
const GLOB_T := 0.86
const GLOB_R := 34.0
const GLOB_DMG := 34.0
const HOUND_T := 0.86            # s you hear it before it's through
const HOUND_W := 19.0
const HOUND_DMG := 36.0
const HOUND_V := 620.0
const ROOT_T := 0.62
const ROOT_FAR := 300.0
const ROOT_W := 13.0
const ROOT_DMG := 38.0
const EYES_T := 0.98
const RUSH_W := 24.0
const RUSH_DMG := 48.0
const RUSH_V := 900.0
const HEDGE := [0.0, 34.0, 62.0]    # how far in from the walls it has grown, a phase
const PRICK := 12.0
const ACID_DMG := 4.0            # every 0.45 s in the acid that lies in her wood

var globs: Array = []            # {a, b, t, k}
var hounds: Array = []           # {p, a, far, x}
var spikes: Array = []           # {p, t, k, a}
var hidden := false
var rush := {}                   # {a: from, b: to, t, T}
var grown := 0.0
var prick_cd := 0.0
var trees: Array = []

func _init(duel):
	super(duel)
	gate = "vx_tt_gate"
	col = Color("#c8f08a")
	glow_ = Color(0.85, 1.0, 0.55)
	lamp = 2.0
	pale = 0.13
	stride = 0.16
	hop = 6.0
	for y in [-2.4, 2.4]:
		hang("chest", Vector3(-3.6, y, 11.0), Vector3(-1, y * 0.08, 0), 6.6, ["mane", "mane", "mane_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	for f in [Vector2(-0.20, -0.12), Vector2(0.22, -0.16), Vector2(-0.24, 0.22), Vector2(0.20, 0.22), Vector2(0.0, 0.04)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 70.0):
			block(p, Vector2(42, 24), "vx_tt_briar", "vx_tt_briar_x", PI * (blocks.size() % 2))
	for f in [Vector2(-0.34, -0.47), Vector2(0.30, -0.47)]:
		trees.append(c + r.size * f)
		s.solids.append(Rect2(c + r.size * f - Vector2(14, 8), Vector2(28, 16)))
	for f in [Vector2(-0.12, -0.43), Vector2(0.10, -0.44), Vector2(-0.46, -0.10), Vector2(0.46, 0.06), Vector2(0.46, -0.30)]:
		stand.append(["vx_tt_trophy", c + r.size * f, rnd(-0.4, 0.4)])
	d.yaw = PI * 0.5
	return c + Vector2(0, -r.size.y * 0.30)

func light(lc: Array, _p: Vector2) -> Array:
	return lc if lc.is_empty() or gone >= 0.0 else [Color(0.72, 1.0, 0.66), float(lc[1]) * [1.0, 0.85, 0.7][d.phase], lc[2]]

func dusk() -> float:
	return [0.70, 0.52, 0.38][d.phase] if gone < 0.0 else 0.75

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("thorn_howl", 0.0)

func halt():
	super()
	globs = []
	hounds = []
	hidden = false
	rush = {}

func reset():
	super()
	halt()
	spikes = []

func turned(n: int):
	super(n)
	sound("thorn_howl", 0.0, 0.94)
	sound("thorn_creak", 1.0, 0.8)
	s.relight()

func over():
	super()
	sound("thorn_howl", -2.0, 0.7)
	s.relight()

func fallen():
	sound("thorn_land", -3.0, 0.8)

func opening(k: String):
	super(k)
	hidden = false
	rush = {}
	if k == "panting":
		sound("thorn_pant", 0.0)
	elif k == "retch":
		sound("thorn_gulp", 0.0, 0.8)
	elif k == "snagged":
		sound("thorn_creak", -2.0, 1.2)
	elif k == "yelp":
		sound("thorn_hurt", 0.0)

func closed(k: String):
	super(k)
	if k == "snagged":
		sound("thorn_burst", -5.0, 1.3)
		kick({"lean": -2.0, "z": 20.0})

func away() -> bool:
	return hidden

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(3.6, 0, 7.6))]

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return Vector3(d.at.x, d.at.y, 24.0)
	match k:
		"gun":
			return (o.ha_r as Vector3) + (o.hd as Vector3) * 5.0 * VOX
		"hand":
			return o.ha_l
	return Body.on_chest(o, Vector3(-6.0, 0.0, 8.0))

func broke(k: String):
	super(k)
	sound("thorn_hurt", 0.0)
	if k == "gun":
		sound("thorn_burst", 0.0, 1.2)

## Under her as she comes down: she lands on nothing, and badly.
func slipped():
	if d.mv == "pounce":
		d.open_up("yelp")

func dust_col() -> Color:
	return Color(0.72, 0.70, 0.50)

func edge_at() -> Vector3:
	return (o.neck as Vector3) + (o.hdway as Basis) * Vector3(8, 0, 5) * VOX

# ------------------------------------------------------------------ her blows

func event(n: String):
	match n:
		"swipe":
			sound("thorn_rake", 0.0)
			_cut_front()
		"spring":
			var to: Vector2 = clear(lead(0.22))
			sound("thorn_leap", 0.0)
			dust(d.at, 14.0, 7)
			leap(to, POUNCE_T, 34.0)
			mark(to, POUNCE_R, POUNCE_T, POUNCE_DMG, "pounce", 110.0)
		"glob":
			sound("thorn_spit", 0.0)
			kick({"lean": -0.8, "turn": -0.6})
			for k in range([1, 2, 3][d.phase]):
				var to: Vector2 = _in_box(lead(0.55 if k == 0 else 0.1) + (Vector2.ZERO if k == 0 else Vector2.from_angle(rnd(0, TAU)) * rnd(50.0, 90.0)))
				mark(to, GLOB_R, GLOB_T, GLOB_DMG, "glob", 40.0)
				globs.append({"a": o.ha_r, "b": to, "t": 0.0, "k": globs.size() % 2})
		"hound":
			for k in range(1 if d.phase < 2 else 2):
				_hound(k)
		"root":
			sound("thorn_creak", 0.0)
			_roots([0.0])
		"roots":
			_roots([-0.42, 0.42] if d.phase < 2 else [-0.62, -0.30, 0.30, 0.62])
		"hide":
			sound("thorn_leap", -2.0)
			leap(_edge(d.at), 0.36, 26.0)
		"eyes":
			hidden = true
			jump_ = {}
			_eyes()

func _cut_front():
	for bl in blocks:
		var y: Vector2 = (bl.p as Vector2) - d.at
		if bl.up and y.length() < 62.0 and absf(angle_difference(d.yaw, y.angle())) < 1.1:
			smash(bl, -3.0)

func _in_box(p: Vector2) -> Vector2:
	var r: Rect2 = (d.box as Rect2).grow(-26.0 - float(HEDGE[d.phase]) * 0.5)
	return p.clamp(r.position, r.end)

## The nearest of the hedge to p.
func _edge(p: Vector2) -> Vector2:
	var r: Rect2 = (d.box as Rect2).grow(-14.0)
	var gap := [p.x - r.position.x, r.end.x - p.x, p.y - r.position.y, r.end.y - p.y]
	var i := gap.find(gap.min())
	return [Vector2(r.position.x, p.y), Vector2(r.end.x, p.y), Vector2(p.x, r.position.y), Vector2(p.x, r.end.y)][i]

## A lane through you, from wall to wall: [from, angle, how far].
func _through(a: float) -> Array:
	var r: Rect2 = (d.box as Rect2).grow(-8.0)
	var f := Vector2.from_angle(a)
	var p := lead(0.35).clamp(r.position + Vector2(4, 4), r.end - Vector2(4, 4))
	while r.has_point(p - f * 6.0):
		p -= f * 6.0
	var far := 0.0
	while r.has_point(p + f * (far + 6.0)):
		far += 6.0
	return [p, a, far]

func _hound(k: int):
	sound("thorn_hound", -1.0, rnd(0.9, 1.15))
	var a: float = [0.0, PI][int(rnd(0, 1.99))] + rnd(-0.42, 0.42) + (PI * 0.5 if k == 1 else 0.0)
	var g := _through(a)
	bar(g[0], g[1], g[2], HOUND_W, HOUND_T, HOUND_DMG, "hound", 90.0)

func _roots(angles: Array):
	var c: Vector2 = d.at + fwd() * 12.0
	for da in angles:
		var a: float = d.yaw + float(da)
		bar(c, a, reach_of(c, a, ROOT_FAR, true), ROOT_W, ROOT_T, ROOT_DMG, "root", 70.0)

func _eyes():
	var a := rnd(0, TAU)
	if d.mt < 2.0:                             # the first from where she went in
		a = (s.player.p - d.at).angle()
	var g := _through(a)
	bar(g[0], g[1], g[2], RUSH_W, EYES_T, RUSH_DMG, "rush", 120.0)
	d.at = g[0]
	d.yaw = g[1]
	feet = []
	sound("thorn_growl", 1.0, 0.8)

func barred(x: Dictionary):
	var f := Vector2.from_angle(float(x.a))
	match str(x.k):
		"hound":
			hounds.append({"p": x.p, "a": x.a, "far": x.far, "x": 0.0})
			sound("thorn_rake", -4.0, 1.3)
			for bl in blocks:
				if bl.up and in_line(bl.p, x.p, float(x.a), float(x.far), HOUND_W):
					smash(bl, -6.0)
		"root":
			sound("thorn_burst", 0.0, rnd(0.92, 1.1))
			s.shake = maxf(s.shake, 0.4)
			for i in range(int(float(x.far) / 26.0)):
				spikes.append({"p": (x.p as Vector2) + f * (18.0 + 26.0 * i) + f.orthogonal() * rnd(-5, 5), "t": -0.012 * i, "k": i % 2, "a": rnd(0, TAU)})
				if i % 2 == 0:
					s.acts.chips((x.p as Vector2) + f * (18.0 + 26.0 * i), f, 1, 6.0, "vx_act_stone", 1.1)
		"rush":
			sound("thorn_leap", 1.0, 0.85)
			sound("thorn_burst", -4.0)
			hidden = false
			rush = {"a": x.p, "b": (x.p as Vector2) + f * maxf(0.0, float(x.far) - 10.0), "t": 0.0, "T": maxf(0.16, float(x.far) / RUSH_V)}
			dust(x.p, 14.0, 8)
			for bl in blocks:
				if bl.up and in_line(bl.p, x.p, float(x.a), float(x.far), RUSH_W):
					smash(bl)

func landed_on(m: Dictionary):
	match str(m.k):
		"pounce":
			sound("thorn_land", 1.0)
			s.shake = maxf(s.shake, 0.6)
			dust(m.p, 26.0, 12)
			smash_near(m.p, 14.0)
		"glob":
			sound("thorn_splash", 0.0, rnd(0.9, 1.1))
			s.acts.chips(m.p, Vector2.UP, 4, 8.0, "vx_act_stone", 1.0)
			pool(m.p, 26.0, 6.0 + 2.0 * d.phase, 9.0, 8)

func tick(n: String, _mt: float, dt: float) -> bool:
	if not rush.is_empty():
		rush.t = float(rush.t) + dt
		var u := clampf(float(rush.t) / float(rush.T), 0.0, 1.0)
		d.at = (rush.a as Vector2).lerp(rush.b, u)
		feet = [] if u < 1.0 else feet
		if u >= 1.0:
			rush = {}
			hidden = d.mt < 2.45 and n == "lurk"
			if not hidden:
				d.at = clear(_in_box(d.at))
				feet = []
				kick({"lean": 1.6, "z": -20.0})
				s.shake = maxf(s.shake, 0.4)
	return false

func step(dt: float):
	super(dt)
	grown = move_toward(grown, float(HEDGE[d.phase]) if gone < 0.0 else 0.0, dt * 26.0)
	prick_cd = maxf(0.0, prick_cd - dt)
	if d.ph == "fight" and prick_cd <= 0.0 and in_hedge(s.player.p) and float(s.player.roll) <= 0.0:
		prick_cd = 0.6
		sound("thorn_rake", -8.0, 1.5)
		d.strike(PRICK, 0.0, s.player.p)
	if d.ph == "fight" and pool_cd <= 0.0 and d.place != null and float(s.player.roll) <= 0.0 and d.place.water(s.player.p):
		pool_cd = 0.45                   # the acid along the edges is acid
		d.strike(ACID_DMG, 0.0, s.player.p)
	for x in globs:
		x.t = float(x.t) + dt
	globs = globs.filter(func(x): return float(x.t) < GLOB_T)
	for x in hounds:
		x.x = float(x.x) + HOUND_V * dt
		if fmod(float(s.t), 0.04) < dt:
			s.acts.smoke((x.p as Vector2) + Vector2.from_angle(float(x.a)) * float(x.x), 3.0, 0.7, true)
	hounds = hounds.filter(func(x): return float(x.x) < float(x.far) + 20.0)
	for x in spikes:
		x.t = float(x.t) + dt
	spikes = spikes.filter(func(x): return float(x.t) < 1.1)

func in_hedge(p: Vector2, more := 0.0) -> bool:
	return grown > 4.0 and not (d.box as Rect2).grow(-(grown * 0.82 + more)).has_point(p)

func _hot(p: Vector2) -> bool:
	return super(p) or in_hedge(p, 8.0)

func work(_dt: float):
	d.yaw = PI * 0.5
	show_("feed")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 200.0:
		sound("thorn_step", -14.0)

func posed(dt: float):
	if d.mv in ["rake", "rend"] and dt > 0.0 and d.mt > 0.35:
		trail.append([(o.ha_l as Vector3) + (o.gd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var gd_: Vector3 = o.gd
	var front: Vector3 = (o.way as Basis).x
	var up := Vector3(0, 0, 1)
	var out: Array = [["vx_tt_gun", o.ha_r, Limbs.aim(hd, front if absf(hd.z) > 0.8 else up), Vector3(0, 0, 3.4), 0.6, (o.ha_r as Vector3) + hd * 5.0 * VOX],
		["vx_tt_claws", o.ha_l, Limbs.aim(gd_, front if absf(gd_.z) > 0.8 else up), Vector3(0, 0, 3.4), 0.7, (o.ha_l as Vector3) + gd_ * 7.0 * VOX]]
	var a: Dictionary = d.aim_of("back")
	if a.is_empty() or float(a.left) > 0.0:    # what her gun drinks from
		out.append(["vx_tt_tank", Body.on_chest(o, Vector3(-6.0, 0.0, 2.0)), o.chest, Vector3.ZERO, 0.0, Body.on_chest(o, Vector3(-6.0, 0.0, 8.0))])
	return out

func draw_more(v):
	var tt := float(s.t)
	var r: Rect2 = d.box
	for p in trees:
		v.put("vx_tt_tree", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (p as Vector2).y)
		v.add_light((p as Vector2) + Vector2(0, 12), 32.0, 44.0, EYES, 0.8 + 0.3 * sin(tt * 1.7 + (p as Vector2).x))
	for f in [Vector2(-0.30, -0.22), Vector2(0.30, -0.22), Vector2(-0.30, 0.28), Vector2(0.30, 0.28), Vector2(0, 0.02)]:
		v.add_light(r.get_center() + r.size * (f as Vector2), 90.0, 220.0, Color(0.86, 1.0, 0.78), [0.8, 0.7, 0.6][d.phase])
	if grown > 2.0:                            # what has come in from the walls
		for row in range(1 + int(grown > 40.0)):
			var h := grown - 24.0 * row - 12.0
			var up_ := clampf((grown - 24.0 * row) / 22.0, 0.0, 1.0)
			var n := int(r.size.x / 46.0)
			for i in range(n):
				var x := r.position.x + (i + 0.5 + 0.25 * (row % 2)) * r.size.x / n
				for y in [r.position.y + h, r.end.y - h]:
					if s.visible_at(Vector2(x, y), 40.0) and not _way(Vector2(x, y)):
						v.put_limb("vx_tt_hedge", Vector3(x, y, -18.0 * (1.0 - up_)), Basis(Vector3(0, 0, 1), PI * (i % 2)), Vector3.ZERO, 1.0, 0.0, y, 0.0)
			n = int(r.size.y / 46.0)
			for i in range(n):
				var y := r.position.y + (i + 0.5) * r.size.y / n
				for x in [r.position.x + h, r.end.x - h]:
					if s.visible_at(Vector2(x, y), 40.0):
						v.put_limb("vx_tt_hedge", Vector3(x, y, -18.0 * (1.0 - up_)), Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO, 1.0, 0.0, y, 0.0)
	for x in pools:
		var k := pool_k(x)
		var p: Vector2 = x.p
		Energy.puff(v, p + Vector2(sin(p.x) * 8.0, 0), fposmod(tt * 0.9 + p.x * 0.13, 1.0), 0.5 * k + 0.1, v.energy(ACID, 0.0), 4.0, p.y)
		v.add_light(p, 10.0, 62.0, ACID, 1.3 * k)
	for x in globs:
		var u := clampf(float(x.t) / GLOB_T, 0.0, 1.0)
		var a: Vector3 = x.a
		var b: Vector2 = x.b
		var p := a.lerp(Vector3(b.x, b.y, 4.0), u) + Vector3(0, 0, 90.0 * sin(u * PI))
		v.put_limb("vx_tt_glob_%d" % int(x.k), p, Limbs.aim(Vector3(b.x - a.x, b.y - a.y, 160.0 * cos(u * PI))), Vector3(0, 0, 4.0), 1.5, 0.0, p.y + 2.0, 0.0)
		v.add_light(Vector2(p.x, p.y), p.z, 60.0, ACID, 1.6)
	for x in hounds:
		var p: Vector2 = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * float(x.x)
		v.put("vx_tt_hound_%d" % (int(float(x.x) / 26.0) % 4), p, float(x.a), 1.25, Color(0, 0, 0, 1), 0.0, p.y)
		v.add_light(p, 20.0, 50.0, EYES, 1.0)
	for x in spikes:
		var t := float(x.t)
		if t < 0.0:
			continue
		var up_ := clampf(t / 0.07, 0.0, 1.0) * clampf((1.1 - t) / 0.35, 0.0, 1.0)
		v.put_limb("vx_tt_spine_%d" % int(x.k), Vector3((x.p as Vector2).x, (x.p as Vector2).y, -46.0 * (1.0 - up_)), Basis(Vector3(0, 0, 1), float(x.a)), Vector3.ZERO, 1.0, 0.0, (x.p as Vector2).y, 0.0)
	for x in bars:                             # two eyes in the hedge, where it will come from
		if str(x.k) in ["hound", "rush"]:
			var u := clampf(float(x.t) / float(x.T), 0.0, 1.0)
			var c: Color = v.energy(EYES if str(x.k) == "hound" else ACID, -0.2)
			var f := Vector2.from_angle(float(x.a))
			var big := 1.0 if str(x.k) == "hound" else 1.7
			for sd in [-1.0, 1.0]:
				Energy.orb(v, (x.p as Vector2) + f * 8.0 + f.orthogonal() * sd * 5.0 * big, (1.4 + 1.2 * u) * big, c, tt, 22.0, (x.p as Vector2).y + 30.0)
			v.add_light(x.p, 24.0, 70.0, EYES if str(x.k) == "hound" else ACID, 1.0 + 1.4 * u)
	if o.is_empty() or hidden:
		return
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(8, 0, 5) * VOX
	if gone < 1.6:
		v.add_light(Vector2(face.x, face.y), face.z, 28.0, EYES, 0.9)

func _way(p: Vector2) -> bool:
	return p.y > (d.box as Rect2).get_center().y and gone >= 0.0 and absf(p.x - (d.box as Rect2).get_center().x) < 60.0

## Acid lies on the ground; it is drawn flat, under everyone.
func draw_marks(ci: CanvasItem, _tan_v: float):
	for x in pools:
		var k := pool_k(x)
		var pts := PackedVector2Array()
		for i in range(20):
			var a := TAU * i / 20.0
			pts.append((x.p as Vector2) + Vector2.from_angle(a) * float(x.r) * k * (0.88 + 0.12 * sin(a * 3.0 + (x.p as Vector2).x + float(s.t) * 1.5)))
		if k > 0.05:
			ci.draw_colored_polygon(pts, Color(0.36, 0.85, 0.12, 0.34))
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(0.75, 1.0, 0.35, 0.6), 1.6)
