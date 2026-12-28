extends "res://src/onfoot/duels/fighter.gd"
## Theron Doukas (onfoot/duel.gd): a general who kept his army's war chest and
## the only road to it. Strategos armour, a spear with a point of fire, a round
## shield, and a chariot behind two dark woolbacks. Three fights in two places
## (planets/canyon_gen.gd: `arena` on the cliff top, `platform` out over the drop):
##
##   0  he drives round you and throws. Break both wheels, or cut the reins; or
##      let him charge something that doesn't give way. The woolbacks run off
##   1  on foot, behind his shield: it opens when he strikes. Each time he goes
##      down he gives ground towards the walkway
##   2  he falls back over it to the platform and throws the shield away. Slow
##      blows he holds back, leaps, spears of light in between. The one he throws
##      stands in the stone and flies home through whatever is in the way: shoot
##      it down first
##
## Models: art/voxel/pipeline/boss_doukas.py.

const Voxel := preload("res://src/art/voxel.gd")
const HP := 9400.0
const HARD := 1.35
const BODY := 8.0
const REACH := 74.0
const CRACKED := "reined"

const SPEC := {"n": "vx_dk_", "hip": 2.7, "thigh": 8.4, "shin": 8.4, "ankle": 1.6, "waist": 2.0, "shoulder": Vector3(0, 7.4, 11.8), "arm": 7.2, "fore": 9.4,
	"neck": Vector3(0.4, 0, 13.4), "sock": 8.4, "pad": Vector3(0, -0.8, 5.4), "fork": 9.0, "tall": 1.2,
	"thick": {"arm": 4.0, "fore": 5.0, "thigh": 5.0, "shin": 5.5}, "long": {"arm": 7.2, "fore": 8.2, "thigh": 8.4, "shin": 8.4}}
const TIP := 32.0                # of the spear, from his right hand
const FLOOR := 12.0              # of the car, over the ground, in voxels

## hd: which way the spear points. gd: which way the shield faces.
const POSES := {
	"rest": {"z": 15.0, "lean": 0.02, "rh": Vector3(4, 10, 17), "hd": Vector3(0.12, 0.08, 1.0), "lh": Vector3(5, -10, 15), "gd": Vector3(0.5, -0.85, 0.0), "wide": 4.4, "step": 1.5},
	"stalk": {"z": 13.8, "lean": 0.14, "turn": 0.28, "look": -0.2, "rh": Vector3(3, 11, 20), "hd": Vector3(0.96, -0.1, 0.05), "lh": Vector3(11, -4, 20), "gd": Vector3(1.0, -0.1, 0.05), "wide": 5.2, "step": 4.0},
	"drive": {"z": 14.0, "lean": 0.10, "rh": Vector3(4, 11, 20), "hd": Vector3(0.75, 0.1, 0.62), "lh": Vector3(9, -7, 18), "gd": Vector3(0.7, -0.7, 0.1), "wide": 4.4, "step": 2.0},
	"draw": {"z": 13.6, "lean": -0.16, "turn": 0.85, "look": -0.5, "rh": Vector3(-7, 11, 28), "hd": Vector3(0.97, -0.12, 0.06), "lh": Vector3(12, -5, 24), "gd": Vector3(0.8, -0.5, 0.2), "wide": 5.0, "step": 4.0},
	"cast": {"z": 13.0, "fwd": 3.0, "lean": 0.42, "turn": -0.62, "look": 0.4, "rh": Vector3(15, 3, 20), "hd": Vector3(0.98, 0.0, -0.18), "lh": Vector3(-3, -12, 16), "gd": Vector3(0.1, -0.95, 0.0), "wide": 5.6, "step": -5.0},
	"rake_back": {"z": 13.0, "lean": 0.10, "turn": 1.0, "rh": Vector3(-6, 14, 19), "hd": Vector3(-0.35, 0.94, 0.0), "lh": Vector3(9, 0, 20), "gd": Vector3(0.8, -0.2, 0.2), "wide": 5.4, "step": 3.0},
	"rake_hit": {"z": 12.4, "fwd": 2.0, "lean": 0.34, "turn": -0.3, "rh": Vector3(13, 5, 15), "hd": Vector3(0.95, -0.1, -0.22), "lh": Vector3(-2, -12, 18), "gd": Vector3(0.0, -1.0, 0.0), "wide": 5.8, "step": -5.0},
	"rake_thru": {"z": 12.8, "lean": 0.22, "turn": -1.1, "rh": Vector3(8, -8, 16), "hd": Vector3(-0.1, -0.98, -0.1), "lh": Vector3(-6, -12, 18), "gd": Vector3(-0.3, -0.9, 0.0), "wide": 5.6, "step": -5.0},
	"thrust_back": {"z": 12.4, "fwd": -2.0, "lean": 0.12, "turn": 0.95, "look": -0.6, "rh": Vector3(-9, 9, 19), "hd": Vector3(0.99, -0.1, 0.0), "lh": Vector3(10, -4, 20), "gd": Vector3(0.9, -0.4, 0.0), "wide": 5.6, "step": 5.0},
	"thrust_hit": {"z": 11.6, "fwd": 5.0, "lean": 0.46, "turn": -0.55, "look": 0.35, "rh": Vector3(17, 3, 18), "hd": Vector3(1, 0, -0.04), "lh": Vector3(-2, -12, 17), "gd": Vector3(0.1, -0.98, 0.0), "wide": 5.8, "step": -9.0},
	"bash_back": {"z": 10.8, "lean": 0.36, "turn": -0.55, "look": 0.4, "rh": Vector3(-4, 12, 14), "hd": Vector3(0.8, 0.3, -0.3), "lh": Vector3(6, -8, 18), "gd": Vector3(0.9, -0.4, 0.0), "wide": 6.2, "step": 5.0},
	"bash_hit": {"z": 11.6, "fwd": 4.0, "lean": 0.52, "turn": 0.5, "rh": Vector3(-6, 12, 15), "hd": Vector3(0.5, 0.6, -0.4), "lh": Vector3(15, -1, 19), "gd": Vector3(1.0, 0.0, 0.1), "wide": 6.0, "step": 9.0},
	"high": {"z": 15.4, "lean": -0.28, "turn": 0.35, "nod": -0.1, "rh": Vector3(-3, 7, 33), "hd": Vector3(-0.35, 0.0, 0.94), "lh": Vector3(3, -6, 31), "gd": Vector3(0.3, -0.7, 0.6), "both": 0.0, "wide": 5.4, "step": 4.0},
	"slam": {"z": 9.4, "fwd": 4.0, "lean": 0.92, "nod": -0.2, "rh": Vector3(15, 2, 9), "hd": Vector3(0.88, 0, -0.42), "lh": Vector3(9, -8, 12), "gd": Vector3(0.3, -0.9, 0.0), "wide": 6.8, "step": 7.0},
	"crouch": {"z": 8.0, "lean": 0.56, "nod": -0.35, "rh": Vector3(-3, 11, 12), "hd": Vector3(0.9, 0.2, 0.2), "lh": Vector3(8, -8, 9), "gd": Vector3(0.6, -0.7, 0.1), "wide": 6.2, "step": 4.0},
	"air": {"z": 15.0, "lean": 0.30, "nod": -0.2, "turn": 0.4, "rh": Vector3(-2, 9, 32), "hd": Vector3(0.6, 0.0, -0.8), "lh": Vector3(8, -10, 22), "gd": Vector3(0.6, -0.7, 0.2), "wide": 3.4, "step": 6.0},
	"call": {"z": 14.6, "lean": -0.18, "nod": -0.25, "rh": Vector3(3, 11, 31), "hd": Vector3(0.05, 0.1, 1.0), "lh": Vector3(7, -11, 25), "gd": Vector3(0.4, -0.6, 0.6), "wide": 5.2, "step": 2.0},
	"reach": {"z": 13.4, "lean": 0.05, "turn": -0.2, "rh": Vector3(14, 6, 24), "hd": Vector3(1.0, 0.0, 0.1), "lh": Vector3(-1, -11, 17), "gd": Vector3(0.1, -0.9, 0.0), "wide": 5.6, "step": -4.0},
	"reined": {"z": 12.6, "lean": -0.24, "nod": 0.15, "rh": Vector3(7, 8, 15), "hd": Vector3(0.3, 0.5, 0.8), "lh": Vector3(8, -6, 16), "gd": Vector3(0.3, -0.9, 0.0), "wide": 5.6, "step": 5.0, "open": 1.0},
	"winded": {"z": 10.6, "lean": 0.56, "nod": 0.1, "rh": Vector3(12, 7, 14), "hd": Vector3(0.05, 0.05, -1.0), "lh": Vector3(6, -11, 10), "gd": Vector3(0.0, -1.0, -0.2), "wide": 5.8, "step": 3.0, "open": 1.0},
	"stuck": {"z": 9.6, "fwd": 2.0, "lean": 0.74, "nod": 0.0, "rh": Vector3(14, 3, 10), "hd": Vector3(0.85, 0, -0.5), "lh": Vector3(12, -3, 12), "gd": Vector3(0.2, -0.95, 0.0), "wide": 6.8, "step": 6.0, "open": 1.0},
	"stun": {"z": 7.0, "lean": 0.42, "side": -0.22, "nod": 0.4, "rh": Vector3(9, 9, 9), "hd": Vector3(0.6, 0.6, -0.4), "lh": Vector3(9, -9, 8), "gd": Vector3(0.1, -0.9, 0.4), "wide": 6.2, "step": 6.0, "open": 1.0},
	"rage": {"z": 15.2, "lean": -0.22, "nod": -0.3, "rh": Vector3(3, 13, 28), "hd": Vector3(0.1, 0.35, 0.92), "lh": Vector3(4, -13, 24), "gd": Vector3(0.5, -0.8, 0.2), "wide": 5.4, "step": 1.0},
	"knees": {"z": 6.6, "lean": 0.30, "nod": 0.45, "rh": Vector3(9, 8, 16), "hd": Vector3(0.0, 0.0, 1.0), "lh": Vector3(8, -8, 7), "gd": Vector3(0.2, -0.9, 0.0), "wide": 5.0, "step": 4.0, "open": 1.0},
	"dead": {"z": 3.6, "fwd": -4.0, "lean": 1.42, "nod": 0.1, "side": 0.1, "rh": Vector3(15, 11, 3), "hd": Vector3(0.8, 0.6, 0), "lh": Vector3(14, -12, 3), "gd": Vector3(0.0, -0.2, 1.0), "wide": 5.0, "step": 3.0},
}

const MOVES := {
	# from the car: two spears, the second a breath later than you'd like
	"cast": {"t": 1.70, "link": 1.36, "held": 0.98, "cue": "foot_whizz", "db": -8.0, "track": 0.94, "rate": 6.0,
		"keys": [[0.50, "draw", "out"], [0.92, "draw", ""], [1.02, "cast", "in"], [1.36, "cast", ""], [1.70, "drive", ""]],
		"hits": [], "do": [[0.98, "throw"]]},
	"late": {"t": 2.10, "link": 1.80, "held": 1.42, "cue": "foot_whizz", "db": -8.0, "track": 1.38, "rate": 6.0,
		"keys": [[0.50, "draw", "out"], [1.36, "draw", ""], [1.46, "cast", "in"], [1.80, "cast", ""], [2.10, "drive", ""]],
		"hits": [], "do": [[1.42, "throw"]]},
	# he brings it past you and leans out
	"rake": {"t": 2.30, "link": 2.00, "cue": "foot_whizz", "db": -4.0, "track": 1.20, "rate": 7.0,
		"keys": [[0.70, "rake_back", "out"], [1.24, "rake_back", ""], [1.36, "rake_hit", "in"], [1.50, "rake_thru", "out"], [1.80, "rake_thru", ""], [2.30, "drive", ""]],
		"hits": [{"at": 1.30, "to": 1.48, "k": "arc", "r": 92.0, "a": [-1.5, 1.5], "dmg": 40.0, "push": 110.0}], "do": []},
	# straight at you, and through whatever stands between
	"charge": {"t": 4.20, "link": 4.00, "held": 1.15, "cue": "foot_whizz", "db": -2.0, "track": 9.0, "rate": 5.0,
		"keys": [[0.60, "call", "out"], [1.05, "call", ""], [1.20, "drive", "in"], [4.20, "drive", ""]],
		"hits": [], "do": [[0.10, "wheel_round"], [1.15, "go"]]},
	# on foot: quick, and then quick again
	"thrust": {"t": 1.50, "link": 1.10, "cue": "foot_whizz", "db": -8.0, "track": 0.74, "rate": 5.5, "go": [0.78, 0.92, 74.0],
		"keys": [[0.46, "thrust_back", "out"], [0.80, "thrust_back", ""], [0.90, "thrust_hit", "in"], [1.08, "thrust_hit", ""], [1.50, "stalk", ""]],
		"hits": [{"at": 0.86, "to": 0.98, "k": "arc", "r": 82.0, "a": [-0.36, 0.36], "dmg": 38.0, "push": 70.0}], "do": [[0.82, "swish"]]},
	"sweep": {"t": 1.80, "link": 1.42, "cue": "foot_whizz", "db": -6.0, "track": 0.90, "rate": 4.5, "go": [0.96, 1.12, 50.0],
		"keys": [[0.56, "rake_back", "out"], [0.98, "rake_back", ""], [1.09, "rake_hit", "in"], [1.20, "rake_thru", "out"], [1.42, "rake_thru", ""], [1.80, "stalk", ""]],
		"hits": [{"at": 1.05, "to": 1.18, "k": "arc", "r": 78.0, "a": [-1.45, 1.45], "dmg": 40.0, "push": 90.0}], "do": [[1.00, "swish"]]},
	# held: low behind the shield, and then all of him
	"bash": {"t": 2.10, "link": 1.80, "held": 1.24, "cue": "foot_whizz", "db": -4.0, "track": 1.14, "rate": 4.5, "go": [1.16, 1.48, 210.0],
		"keys": [[0.50, "bash_back", "out"], [1.14, "bash_back", ""], [1.26, "bash_hit", "in"], [1.60, "bash_hit", ""], [2.10, "stalk", ""]],
		"hits": [{"at": 1.24, "to": 1.50, "k": "arc", "r": 44.0, "a": [-1.2, 1.2], "dmg": 46.0, "push": 210.0}], "do": [[1.16, "swish"]]},
	# he throws the real one, and it comes back to his hand
	"hurl": {"t": 2.60, "link": 2.30, "held": 1.02, "cue": "foot_whizz", "db": -6.0, "track": 0.98, "rate": 6.0,
		"keys": [[0.52, "draw", "out"], [0.96, "draw", ""], [1.06, "cast", "in"], [1.40, "cast", ""], [1.60, "reach", "out"], [2.20, "reach", ""], [2.60, "stalk", ""]],
		"hits": [], "do": [[1.02, "hurl"], [1.62, "home"]]},
	"vault": {"t": 2.30, "link": 1.95, "held": 1.45, "cue": "foot_whizz", "db": -4.0, "track": 0.62, "rate": 6.0,
		"keys": [[0.44, "crouch", "out"], [0.66, "crouch", ""], [0.84, "air", "out"], [1.34, "air", ""], [1.46, "slam", "in"], [1.90, "slam", ""], [2.30, "stalk", ""]],
		"hits": [], "do": [[0.66, "up"]]},
	# the last stand. Up, and up, and still up: roll when it falls, not when it rises
	"heavy": {"t": 2.50, "link": 2.10, "held": 1.52, "cue": "foot_whizz", "db": -2.0, "track": 1.40, "rate": 3.6, "go": [1.44, 1.56, 66.0],
		"keys": [[0.56, "high", "out"], [1.42, "high", ""], [1.54, "slam", "in"], [2.00, "slam", ""], [2.50, "stalk", ""]],
		"hits": [{"at": 1.52, "to": 1.64, "k": "arc", "r": 88.0, "a": [-0.55, 0.55], "dmg": 58.0, "push": 130.0}], "do": [[1.47, "swish"], [1.55, "crack"]]},
	"plunge": {"t": 2.70, "link": 2.30, "held": 1.58, "cue": "foot_whizz", "db": -2.0, "track": 0.56, "rate": 6.0,
		"keys": [[0.40, "crouch", "out"], [0.58, "crouch", ""], [0.80, "air", "out"], [1.48, "air", ""], [1.59, "slam", "in"], [2.20, "slam", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.58, "leap"]]},
	# spears of light, hung in the air over him: they don't leave together
	"volley": {"t": 2.70, "link": 2.30, "held": 1.05, "cue": "foot_whizz", "db": -4.0, "track": 2.20, "rate": 5.0,
		"keys": [[0.46, "call", "out"], [0.95, "call", ""], [1.10, "reach", "in"], [2.30, "reach", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.30, "hang"]]},
	# ... and the real one, which stays where it lands a while
	"plant": {"t": 3.10, "link": 2.90, "held": 1.02, "cue": "foot_whizz", "db": -4.0, "track": 0.98, "rate": 6.0,
		"keys": [[0.52, "draw", "out"], [0.96, "draw", ""], [1.06, "cast", "in"], [1.40, "cast", ""], [1.70, "reach", "out"], [2.90, "reach", ""], [3.10, "stalk", ""]],
		"hits": [], "do": [[1.02, "plant"], [2.72, "home"]]},
}

const SEQS := [
	[
		{"k": "cast", "moves": ["cast", "late"], "end": "reined", "reach": true},
		{"k": "rake", "moves": ["rake", "cast"], "end": "reined"},
		{"k": "charge", "moves": ["charge"], "end": "reined", "reach": true},
		{"k": "pair", "moves": ["cast", "rake"], "end": "reined"},
	],
	[
		{"k": "thrust", "moves": ["thrust", "thrust", "sweep"], "end": "winded", "far": 130.0},
		{"k": "bash", "moves": ["bash", "thrust"], "end": "winded", "far": 240.0},
		{"k": "hurl", "moves": ["hurl"], "end": "winded", "near": 90.0, "reach": true},
		{"k": "vault", "moves": ["vault", "sweep"], "end": "stuck", "near": 60.0, "reach": true},
		{"k": "wall", "moves": ["sweep", "bash"], "end": "winded", "far": 130.0},
	],
	[
		{"k": "heavy", "moves": ["thrust", "heavy"], "end": "stuck", "far": 140.0},
		{"k": "storm", "moves": ["volley", "plunge"], "end": "stuck", "reach": true},
		{"k": "string", "moves": ["thrust", "thrust", "sweep", "heavy"], "end": "stuck", "far": 140.0},
		{"k": "plant", "moves": ["plant"], "end": "winded", "near": 70.0},
		{"k": "plunge", "moves": ["plunge", "sweep"], "end": "winded", "near": 80.0, "reach": true},
	],
]

const OPENS := {
	"reined": {"t": 3.5, "spot": "any", "pose": "reined"},      # he has to rest his animals
	"wedged": {"t": 4.4, "spot": "any", "pose": "stun"},        # the car is up on something
	"winded": {"t": 3.5, "spot": "any", "pose": "winded"},
	"stuck": {"t": 3.6, "spot": "any", "pose": "stuck"},        # his spear is in the ground
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"wheel_l": ["wheel_l"], "wheel_r": ["wheel_r"], "reins": ["reins"], "shield": ["shield"], "arm": ["fore_r", "fist_r", "arm_r"], "crest": ["head"], "stagger": ["torso", "head"]}
const TARGETS := [
	[{"k": "wheel_l", "hp": 0.07, "own": true, "size": 20.0}, {"k": "wheel_r", "hp": 0.07, "own": true, "size": 20.0}, {"k": "reins", "hp": 0.09, "own": true, "size": 14.0}],
	[{"k": "arm", "hp": 0.05, "in": {"thrust": [0.3, 9.0], "sweep": [0.3, 9.0], "hurl": [0.3, 9.0], "vault": [0.8, 9.0]}, "open": ["winded", "stuck"], "size": 15.0},
		{"k": "shield", "hp": 0.05, "in": {"bash": [0.2, 9.0]}, "open": ["winded", "stuck"], "size": 18.0}],
	[{"k": "spear", "hp": 0.035, "own": true, "world": true, "r": 15.0},
		{"k": "crest", "hp": 0.06, "in": {"heavy": [0.4, 9.0], "plunge": [0.0, 9.0], "volley": [0.2, 9.0]}, "open": ["stuck", "winded"], "size": 15.0}],
]
const AGAIN := ["Again? Good. My last army needed telling twice as well.", "Stand up straight. You're being buried by a general."]
const HOW := ["Shoot the wheels off, or cut the reins. Put a rock between you when he charges", "His shield drops when he strikes. Shoot the arm that glows", "Wait for the blow to fall. When his spear stands in the stone, shoot it before he calls it back"]
const SAY := ["Go, go, both of you! ... Fine. I walked to every war I ever won.", "You've earned the view. Come and die where I can see the river."]
const NAP := "reined"
const FALLS := ["fall"]
const FIRE := Color(1.0, 0.56, 0.20)
const PALE := Color(1.0, 0.80, 0.48)
const FAST := 172.0              # units/s, on his rounds
const STROLL := 58.0             # ... and before he has seen you
const RUSH := 390.0
const BOLT_V := 330.0
const BOLT_DMG := 34.0
const HOME_V := 470.0
const TRAMPLE := 52.0
const NOSE := 128.0              # how far ahead of him the horns are
const CROSS_V := 230.0

var WIDE := 26.0                 # what a shot meets: him and the car, later only him
var SPEED := 0.0
var home_box := Rect2()          # the cliff top
var out_box := Rect2()           # the platform
var out_r := 0.0                 # ... which is round
var car := {}                    # {p, a, v, spin, want, up, wreck, tip}
var rams: Array = []             # {p, a, walk, free}
var broken := {}                 # wheels gone, reins cut
var bolts: Array = []            # {p, a, wait, x, far, hit, h}: spears of light
var lance := {}                  # the real one out of his hand: {p, to, a, st: out | in | back, t}
var bare_ := false               # no shield any more
var path: Array = []             # the way to the platform
var gate2: Array = []            # what shuts the walkway: Rect2
var walked := 0.0
var hulk := Rect2()              # the car on its side: something to stand behind

func _init(duel):
	super(duel)
	gate = "vx_dk_gate"
	col = Color("#ffb067")
	glow_ = FIRE
	lamp = 0.45
	stride = 0.17
	for sd in [-1.0, 1.0]:
		hang("chest", Vector3(-4.4, 3.4 * sd, 12.6), Vector3(-1, 0.10 * sd, 0), 8.0, ["cape_0", "cape_1", "cape_2"])
	chains.pop_back()
	chains[0].at = Vector3(-4.6, 0, 12.8)

func setup() -> Vector2:
	home_box = d.box
	var pl: Dictionary = s.map.get("platform", {})
	out_box = pl.get("box", home_box)
	out_r = float(pl.get("r", 0.0))
	var c := home_box.get_center()
	var k := 0
	for f in [Vector2(-0.17, -0.14), Vector2(0.18, -0.12), Vector2(0.02, 0.18)]:
		block(c + home_box.size * f, Vector2(66, 38), "vx_dk_heap_%d" % (k % 2), "vx_dk_heap_x", 0.0)
		k += 1
	for i in range(4 if out_r > 0.0 else 0):
		block(out_box.get_center() + Vector2.from_angle([0.62, 2.45, 3.80, 5.62][i]) * out_r * 0.70, Vector2(28, 24), "vx_kt_col_%d" % i, "vx_kt_col_x", 0.0)
	for t in pl.get("gate", []):
		gate2.append(Rect2(Vector2(t) * s.T, Vector2(s.T, s.T)))
	_bar(true)
	_harness()
	return start_at()

func start_at() -> Vector2:
	return (home_box if home_box.size.x > 0.0 else d.box as Rect2).get_center() + Vector2(home_box.size.x * 0.26, -home_box.size.y * 0.30)

func _harness():
	car = {"p": start_at(), "a": PI, "v": 0.0, "spin": 0.0, "want": "round", "up": 0.0, "wreck": false, "tip": 0.0, "off": Vector2.ZERO}
	rams = [{"p": Vector2.ZERO, "a": PI, "walk": 0.0, "free": false}, {"p": Vector2.ZERO, "a": PI, "walk": 9.0, "free": false}]
	broken = {}
	s.solids.erase(hulk)
	WIDE = 26.0
	SPEED = 0.0
	d.e.r = WIDE
	_hitch(0.0)

func riding() -> bool:
	return not car.is_empty() and not car.wreck and gone < 0.0

## What bars the walkway, until he has crossed it.
func _bar(on: bool):
	for r in gate2:
		s.solids.erase(r)
		if on:
			s.solids.append(r)

func reset():
	d.box = home_box
	super()
	bolts = []
	lance = {}
	bare_ = false
	path = []
	_bar(true)
	_harness()
	d.at = car.p

func halt():
	super()
	bolts = []
	if not lance.is_empty():
		lance = {}

func met(first: bool):
	show_("rage" if first else "drive")
	if first:
		sound("animal_bellow" if d.g.audio.streams.has("animal_bellow") else "break_big", -4.0)

func work(_dt: float):
	show_("drive" if riding() else "rest")

func dust_col() -> Color:
	return Color(0.82, 0.62, 0.48)

# --------------------------------------------------------------- the stages

func turned(n: int):
	super(n)
	if n >= 1 and riding():
		_crash()
	if n == 1:
		_afoot()
	else:
		_afoot()
		bare_ = true
		var h: Vector3 = o.get("ha_l", Vector3(d.at.x, d.at.y, 24.0))
		bit("vx_dk_shield", h, 90.0)
		path = _way_out()
		d.box = home_box.merge(out_box)        # until he is over there
		_bar(false)
		walked = 0.0

func _afoot():
	WIDE = 13.0
	SPEED = 78.0
	d.e.r = WIDE

## Over the walkway to the middle of the platform.
func _way_out() -> Array:
	if gate2.is_empty():
		return []
	var mid := Vector2.ZERO
	for r in gate2:
		mid += (r as Rect2).get_center() / gate2.size()
	var c := out_box.get_center()
	return [mid + Vector2(40, 0), mid - Vector2(40, 0), c + Vector2(-out_r * 0.42, 0)]

## duel.gd waits for this before a new stage starts: he is out there, and so are you.
func ready() -> bool:
	if d.phase < 2 or gate2.is_empty():
		return true
	if not path.is_empty() or s.player.p.distance_to(out_box.get_center()) > out_r - 14.0:
		return false
	_bar(true)
	d.box = out_box
	sound("hangar_door", -4.0)
	return true

## Out there already (tools/duel_shot.gd).
func arrive():
	jump_ = {}
	path = []
	d.box = out_box
	d.at = out_box.get_center() + Vector2(-30, -60)
	_bar(true)

func _crossing(dt: float):
	walked += dt
	if walked < 0.9 or path.is_empty():
		return
	show_("stalk")
	var to: Vector2 = path[0]
	d.yaw = rotate_toward(d.yaw, (to - d.at).angle(), dt * 9.0)
	d.at = (d.at as Vector2).move_toward(to, CROSS_V * dt)
	d.e.moving = true
	if (d.at as Vector2).distance_to(to) < 3.0:
		path.pop_front()
		if path.is_empty():
			show_("rage")
			d.yaw = d.to_you().angle()

# -------------------------------------------------------------- the chariot

## His round of the cliff top, and what he turns aside for.
func _drive(dt: float):
	if dt <= 0.0:
		return
	var c := home_box.get_center()
	var half := home_box.size * 0.5 - Vector2(74, 62)
	var p: Vector2 = car.p
	var fast := FAST
	var turn := 2.3
	var head := float(car.a)
	match str(car.want):
		"round":
			var q := (p - c) / half
			var a := q.angle()
			var on := c + Vector2.from_angle(a + 0.62) * half      # a little further along
			head = (on - p).angle()
			fast = 0.0 if not d.opened.is_empty() else (FAST if d.ph == "fight" else (STROLL if d.ph == "wait" else 0.0))
		"wheel":                                   # he stops, and brings their heads round to you
			head = d.to_you().angle()
			fast = 26.0
			turn = 3.6
		"rush":
			fast = RUSH
			turn = 0.0 if float(car.t) > 0.35 else 1.1
			head = d.to_you().angle()
			car.t = float(car.t) + dt
		"pass":                                    # past your shoulder, by the time the spear comes round
			var left := maxf(0.06, 1.38 - d.mt)
			var y: Vector2 = s.player.p - p
			var side: Vector2 = y.normalized().orthogonal() * (58.0 if y.cross(Vector2.from_angle(car.a)) < 0.0 else -58.0)
			head = (y + side).angle()
			fast = clampf((y + side).length() / left, FAST, RUSH)
			turn = 4.2
			if d.mt > 1.40:
				car.want = "round"
	car.v = move_toward(float(car.v), fast, dt * (520.0 if fast < float(car.v) else 380.0))
	var was := float(car.a)
	car.a = rotate_toward(was, head, turn * dt * clampf(0.35 + float(car.v) / FAST, 0.0, 1.0))
	car.tip = lerpf(float(car.tip), clampf(angle_difference(was, float(car.a)) / dt * float(car.v) / 900.0, -0.22, 0.22), 1.0 - exp(-dt * 7.0))
	var f := Vector2.from_angle(car.a)
	var go := p + f * float(car.v) * dt
	var nose := go + f * NOSE
	if str(car.want) == "rush":
		_run_over(go, f)
		var bl := _ahead(go, f)
		if not bl.is_empty():
			smash(bl)
			_wedge()
			return
		if not home_box.grow(-20.0).has_point(nose) and float(car.t) > 0.2:
			car.want = "round"
			car.v = 60.0
			s.shake = maxf(s.shake, 0.4)
			dust(p, 26.0, 10)
			done()
			return
	else:
		for bl in blocks:                          # he knows where the rocks are
			var y: Vector2 = go - (bl.p as Vector2)
			if bl.up and y.length() < 62.0:
				go += y.normalized() * (62.0 - y.length()) * minf(1.0, dt * 8.0)
	var room := home_box.grow(-30.0)
	car.p = go.clamp(room.position, room.end)
	car.spin = float(car.spin) + float(car.v) * dt / 19.0
	d.at = car.p
	_hitch(dt)
	walked += float(car.v) * dt
	if walked > 34.0:                              # dust off both wheels
		walked = 0.0
		for sd in [-1.0, 1.0]:
			s.acts.smoke(car.p + f.orthogonal() * 28.0 * sd - f * 10.0, 3.0, 0.8, true)

func _ahead(p: Vector2, f: Vector2) -> Dictionary:
	for bl in blocks:
		if bl.up and (Rect2(bl.r).grow(10.0).has_point(p + f * 70.0) or Rect2(bl.r).grow(10.0).has_point(p + f * (NOSE - 10.0))):
			return bl
	return {}

## Whoever is under the hooves, or the wheels.
func _run_over(p: Vector2, f: Vector2):
	if d.ph != "fight" or car.get("hit", false):
		return
	if in_line(s.player.p, p - f * 20.0, f.angle(), NOSE + 26.0, 26.0):
		car.hit = float(s.player.roll) <= 0.0
		d.strike(TRAMPLE, 220.0, p + f * 30.0 + f.orthogonal() * signf((s.player.p - p).dot(f)) * 4.0)

func _wedge():
	car.v = 0.0
	car.want = "round"
	s.shake = maxf(s.shake, 1.0)
	kick({"lean": 3.0, "z": 30.0})
	done()
	d.open_up("wedged")

## The two of them, side by side at the end of the pole.
func _hitch(dt: float):
	var f := Vector2.from_angle(car.a)
	for i in range(rams.size()):
		var r: Dictionary = rams[i]
		if r.free:
			continue
		r.p = (car.p as Vector2) + f * 96.0 + f.orthogonal() * (17.0 if i == 0 else -17.0)
		r.a = car.a
		r.walk = float(r.walk) + float(car.v) * dt

## The car goes over, he comes off it on his feet, and they run for it.
func _crash():
	car.wreck = true
	car.v = 0.0
	sound("break_big", 2.0)
	s.shake = maxf(s.shake, 1.2)
	dust(car.p, 40.0, 16)
	var f := Vector2.from_angle(car.a)
	for i in range(rams.size()):
		rams[i].free = true
		rams[i].to = (home_box.end.x + 260.0) * Vector2.RIGHT + Vector2(0, home_box.get_center().y + (40.0 if i == 0 else -30.0))
	for i in range(5):
		s.acts.chips(car.p, Vector2.from_angle(TAU * i / 5.0), 3, 18.0, "vx_act_stone", 1.3)
	hulk = Rect2((car.p as Vector2) - Vector2(26, 16), Vector2(52, 32))
	s.solids.append(hulk)
	if hulk.grow(8.0).has_point(s.player.p):
		s.player.p = s.clear_spot(s.player.p)
	d._ways()
	var to := clear(home_box.grow(-60.0).get_center().lerp(car.p - f * 60.0, 0.8))
	jump_ = {}
	leap(to, 0.5, 26.0)
	_afoot()

func _stampede(dt: float):
	for r in rams:
		if not r.free or r.get("away", false):
			continue
		var to: Vector2 = r.to
		r.a = rotate_toward(float(r.a), (to - (r.p as Vector2)).angle(), dt * 3.4)
		r.p = (r.p as Vector2) + Vector2.from_angle(r.a) * 190.0 * dt
		r.walk = float(r.walk) + 190.0 * dt
		if (r.p as Vector2).distance_to(to) < 40.0:
			r.away = true

# ----------------------------------------------------------------- targets

func bared(k: String) -> bool:
	if k == "spear":
		return not lance.is_empty() and str(lance.st) == "in"
	return riding() and not broken.has(k)

func spot_of(k: String) -> Vector3:
	var f := Vector2.from_angle(float(car.get("a", 0.0)))
	match k:
		"wheel_l", "wheel_r":
			var w: Vector2 = (car.p as Vector2) + f.orthogonal() * (26.0 if k == "wheel_r" else -26.0)
			return Vector3(w.x, w.y, 19.0)
		"reins":
			var w: Vector2 = (car.p as Vector2) + f * 52.0
			return Vector3(w.x, w.y, 36.0)
		"spear":
			return Vector3(lance.p.x, lance.p.y, 20.0) if not lance.is_empty() else Vector3(d.at.x, d.at.y, 30.0)
	if o.is_empty():
		return super(k)
	if k == "arm":
		return (o.ha_r as Vector3).lerp(o.el_r, 0.5)
	if k == "shield":
		return o.ha_l
	return (o.neck as Vector3) + Vector3(0, 0, 12.0)

func broke(k: String):
	super(k)
	sound("break_big", -2.0)
	broken[k] = true
	match k:
		"reins":
			for x in d.aims:                       # nothing left to steer with
				x.left = 0.0
				x.gone = true
		"wheel_l", "wheel_r":
			var w := spot_of(k)
			bit("vx_dk_wheel", w, 90.0)
			if broken.has("wheel_l") and broken.has("wheel_r"):
				var r: Dictionary = d.aim_of("reins")
				r.left = 0.0
				r.gone = true
		"spear":
			lance = {"p": lance.p, "a": lance.a, "st": "down", "t": 0.0}
	if riding() and d.left() == 0:
		_crash()

func opening(k: String):
	super(k)
	if k == "reined" and not riding():
		show_("winded")
	if k == "stuck":
		sound("break_big", -8.0)
	if k == "stagger":
		bolts = []

func closed(k: String):
	super(k)
	if d.phase == 0 and not riding():              # his chariot is gone: that is the end of this stage
		d.e.hp = float(d.e.hp) - d.take(float(d.e.hp) - float(d.e.max_hp) * float(d.CUTS[0]) + 1.0)
		return
	if not lance.is_empty() and str(lance.st) == "down":
		lance = {}
	if k == "stagger" and d.phase == 1:            # he gives ground
		var w := home_box.position.x + 90.0
		if d.at.x > w + 60.0:
			var keep: float = d.yaw
			leap(clear(Vector2(maxf(w, d.at.x - 190.0), lerpf(d.at.y, home_box.get_center().y, 0.6))), 0.55, 24.0)
			d.yaw = keep
	if riding():
		show_("drive")

## He can't leap about on a chariot, nor throw what isn't in his hand.
func may(_q: Dictionary) -> bool:
	return true

func post() -> Vector2:
	if d.phase != 0 or d.mv != "charge":
		return Vector2.INF
	for bl in blocks:                              # a rock between you and them
		if bl.up and home_box.has_point(bl.p):
			return clear((bl.p as Vector2) + ((bl.p as Vector2) - (car.p as Vector2)).normalized() * 52.0)
	return Vector2.INF

# --------------------------------------------------------------- his blows

func begin(n: String):
	super(n)
	if riding():
		car.hit = false
		car.want = "pass" if n == "rake" else "round"

func event(n: String):
	match n:
		"swish":
			sound("foot_whizz", 0.0, 0.8)
		"throw":
			_bolt(hand(), (lead(0.30) - hand()).angle(), 0.0)
			kick({"turn": -1.2, "lean": 0.8})
			sound("foot_whizz", 2.0, 0.7)
		"wheel_round":
			car.want = "wheel"
		"go":
			car.want = "rush"
			car.t = 0.0
			sound("foot_whizz", 2.0, 0.5)
		"hurl", "plant":
			var a: float = (lead(0.25) - hand()).angle()
			var far := reach_of(hand(), a, 420.0 if n == "hurl" else minf(420.0, d.to_you().length() + 40.0), true)
			far = maxf(40.0, far - 14.0)
			lance = {"p": hand(), "from": hand(), "a": a, "far": far, "x": 0.0, "st": "out", "t": 0.0, "hit": false}
			kick({"turn": -1.4, "lean": 1.0})
			sound("foot_whizz", 3.0, 0.6)
		"home":
			if not lance.is_empty() and str(lance.st) in ["in", "out"]:
				lance.st = "back"
				lance.hit = false
				sound("foot_whizz", 2.0, 1.3)
		"up", "leap":
			var to := clear(lead(0.5))
			if out_r > 0.0 and d.phase == 2:
				to = _round_in(to, 30.0)
			var T: float = float(MOVES[d.mv].held) - d.mt
			mark(to, 46.0 if n == "up" else 58.0, T, 46.0 if n == "up" else 56.0, "fall", 130.0)
			leap(to, T, 46.0 if n == "up" else 84.0)
			sound("foot_whizz", 0.0, 0.6)
		"crack":
			var p: Vector2 = d.at + fwd() * 60.0
			s.shake = maxf(s.shake, 0.9)
			sound("break_big", 0.0)
			bar(p, d.yaw, 190.0, 13.0, 0.10, 34.0, "crack")
		"hang":
			sound("foot_whizz", -2.0, 1.4)
			for k in range(3):
				var sd: float = [0.0, 1.0, -1.0][k]
				bolts.append({"p": d.at + fwd().orthogonal() * 26.0 * sd, "a": d.yaw, "wait": 0.75 + 0.76 * k, "x": 0.0, "far": 520.0, "hit": false, "h": 62.0 + (8.0 if k == 0 else 0.0), "own": sd})

func hand() -> Vector2:
	if o.is_empty():
		return d.at
	return Vector2(o.ha_r.x, o.ha_r.y)

func _bolt(p: Vector2, a: float, wait: float):
	bolts.append({"p": p, "a": a, "wait": wait, "x": 0.0, "far": 620.0, "hit": false, "h": 26.0})

func landed_on(m: Dictionary):
	if str(m.k) != "fall":
		return
	feet = []
	jump_ = {}
	d.at = m.p
	s.shake = maxf(s.shake, 1.0)
	sound("break_big", 1.0)
	dust(m.p, 36.0, 14)
	smash_near(m.p, 22.0)
	kick({"z": -34.0})
	if d.phase == 2:
		ring(m.p, 190.0, 190.0, 28.0)

func _round_in(p: Vector2, edge: float) -> Vector2:
	var c := out_box.get_center()
	return c + (p - c).limit_length(out_r - edge)

func step(dt: float):
	if riding():
		_drive(dt)
	elif d.ph == "turn" and d.phase == 2:
		_crossing(dt)
	super(dt)
	if riding():
		d.at = car.p
	elif d.ph == "fight" and d.phase == 2 and out_r > 0.0:
		d.at = _round_in(d.at, 14.0)
	_stampede(dt)
	_fly(dt)

func _fly(dt: float):
	for x in bolts:
		if float(x.wait) > 0.0:
			x.wait = float(x.wait) - dt
			if x.has("own"):                       # over his shoulders, turning to you until it goes
				x.p = d.at + fwd().orthogonal() * 26.0 * float(x.own)
				x.a = (lead(0.3) - (x.p as Vector2)).angle()
			if float(x.wait) <= 0.0:
				sound("foot_whizz", 0.0, 1.1)
			continue
		var far := BOLT_V * dt
		while far > 0.0 and float(x.x) < float(x.far):
			var st := minf(8.0, far)
			far -= st
			x.x = float(x.x) + st
			x.p = (x.p as Vector2) + Vector2.from_angle(x.a) * st
			x.h = move_toward(float(x.h), 20.0, st * 0.35)
			for bl in blocks:
				if bl.up and Rect2(bl.r).grow(2.0).has_point(x.p):
					x.x = x.far
					s.acts.chips(x.p, Vector2.from_angle(float(x.a) + PI), 5, 18.0, "vx_act_spark", 1.2)
					sound("foot_ricochet", -2.0)
			if float(x.x) >= float(x.far):
				break
			if d.ph == "fight" and not x.hit and s.player.p.distance_to(x.p) < 13.0:
				x.hit = true
				d.strike(BOLT_DMG, 60.0, x.p)
	bolts = bolts.filter(func(x): return float(x.x) < float(x.far))
	if lance.is_empty():
		return
	lance.t = float(lance.t) + dt
	match str(lance.st):
		"out":
			lance.x = minf(float(lance.far), float(lance.x) + HOME_V * dt)
			var was: Vector2 = lance.p
			lance.p = (lance.from as Vector2) + Vector2.from_angle(lance.a) * float(lance.x)
			_skewer(was, lance.p)
			if float(lance.x) >= float(lance.far):
				lance.st = "in"
				sound("break_big", -6.0)
				s.shake = maxf(s.shake, 0.4)
				dust(lance.p, 14.0, 8)
		"back":
			var h := hand()
			var was: Vector2 = lance.p
			lance.p = was.move_toward(h, HOME_V * dt)
			_skewer(was, lance.p)
			if (lance.p as Vector2).distance_to(h) < 10.0:
				lance = {}
				kick({"turn": 0.9, "lean": -0.8})
				sound("foot_ricochet", -4.0)

func _skewer(a: Vector2, b: Vector2):
	if d.ph == "fight" and not lance.hit and Geometry2D.get_closest_point_to_segment(s.player.p, a, b).distance_to(s.player.p) < 13.0:
		lance.hit = true
		d.strike(40.0, 80.0, a)

func due(p: Vector2) -> float:
	var t := super(p)
	for x in bolts:
		var y: Vector2 = p - (x.p as Vector2)
		var f := Vector2.from_angle(x.a)
		if y.dot(f) > -6.0 and absf(y.dot(f.orthogonal())) < 20.0:
			t = minf(t, maxf(0.0, float(x.wait)) + maxf(0.0, y.dot(f)) / BOLT_V)
	if not lance.is_empty() and str(lance.st) in ["out", "back"]:
		var to: Vector2 = hand() if str(lance.st) == "back" else (lance.from as Vector2) + Vector2.from_angle(lance.a) * float(lance.far)
		if Geometry2D.get_closest_point_to_segment(p, lance.p, to).distance_to(p) < 20.0:
			t = minf(t, p.distance_to(lance.p) / HOME_V)
	if riding() and str(car.want) == "rush" and in_line(p, car.p, float(car.a), 460.0, 30.0):
		t = minf(t, maxf(0.0, p.distance_to(car.p) - NOSE) / RUSH)
	return t

func shape(qq: Dictionary):
	if riding():
		qq.air = FLOOR + 0.35 * sin(walked * 0.35) * minf(1.0, float(car.v) / 90.0)
		qq.wide = minf(float(qq.wide), 5.0)
		qq.step = clampf(float(qq.step), -4.0, 4.0)
		qq.fwd = clampf(float(qq.fwd), -2.0, 2.0)
		qq.side = float(qq.side) + float(car.tip)

func posed(_dt: float):
	if d.mv in ["thrust", "sweep", "rake", "heavy"] and lance.is_empty() and _dt > 0.0 and d.mt > 0.75:
		trail.append([edge_at(), 0.16])

func over():
	if riding():
		_crash()
	super()
	lance = {}
	bolts = []
	_bar(false)
	sound("break_big", 0.0)

# -------------------------------------------------------------------- draw

func parts() -> Array:
	var up := Vector3(0, 0, 1)
	var hd: Vector3 = o.hd
	var out: Array = []
	if lance.is_empty():
		out.append(["vx_dk_spear", o.ha_r, Limbs.aim(hd, up if absf(hd.z) < 0.8 else (o.way as Basis).x), Vector3(-2.0, 0, 3.0), 0.6, (o.ha_r as Vector3) + hd * 6.0 * VOX])
	if not bare_:
		var g: Vector3 = o.gd
		out.append(["vx_dk_shield", (o.ha_l as Vector3) + g * 2.0 * VOX, Limbs.aim(g, up if absf(g.z) < 0.8 else (o.way as Basis).x), Vector3(0, 0, 14.0), 1.2, (o.ha_l as Vector3) + g * 5.0 * VOX])
	return out

func draw_more(v):
	var none := Color(0, 0, 0, 1)
	if not car.is_empty():
		_draw_car(v)
	for r in rams:
		if not r.get("away", false) and s.visible_at(r.p, 90.0):
			var on: bool = r.free or float(car.v) > 12.0
			v.put("vx_dk_ram_%d" % posmod(int(float(r.walk) / 11.0), 4) if on else "vx_dk_ram", r.p, float(r.a), 1.0, none, 0.0, (r.p as Vector2).y)
	for x in bolts:
		var p: Vector2 = x.p
		var f := Vector2.from_angle(x.a)
		var born: float = 1.0 if float(x.wait) <= 0.0 else clampf((1.6 - float(x.wait)) * 3.0, 0.2, 1.0)
		var dip: float = -0.45 if x.has("own") and float(x.x) < 120.0 else 0.0
		v.put_limb("vx_dk_bolt", Vector3(p.x, p.y, float(x.h)), Limbs.aim(Vector3(f.x, f.y, dip)), Vector3(-2.0, 0, 3.0), born, 0.2, p.y + 4.0, 0.0)
		v.add_light(p, float(x.h), 90.0, FIRE, 1.8 * born)
		if float(x.wait) <= 0.0:
			Energy.beam(v, p - f * minf(64.0, float(x.x)), p - f * 20.0, v.energy(FIRE, -0.05), float(s.t), 3.0, float(x.h), "beam", p.y + 2.0)
	if not lance.is_empty():
		var p: Vector2 = lance.p
		var f := Vector2.from_angle(lance.a)
		var way := Vector3(f.x, f.y, 0.0)
		var z := 26.0
		match str(lance.st):
			"in":
				way = Vector3(f.x * 0.45, f.y * 0.45, -1.0)
				z = 38.0 + sin(float(lance.t) * 40.0) * maxf(0.0, 1.0 - float(lance.t) * 2.5)
			"back":
				var y: Vector2 = hand() - p
				way = Vector3(-y.x, -y.y, 0.0).normalized() if y.length() > 1.0 else way
			"down":
				z = 3.0
		v.put_limb("vx_dk_spear", Vector3(p.x, p.y, z), Limbs.aim(way, Vector3(0, 0, 1) if absf(way.normalized().z) < 0.8 else Vector3(f.x, f.y, 0)), Vector3(-2.0, 0, 3.0), 1.0, 0.0, p.y + 2.0, 0.0, INF, 0.0, [], [], _gold("spear"))
		v.add_light(p, z, 80.0, FIRE, 1.4)
	var k := 1.0 if d.phase < 2 or d.ph == "fight" else 0.0
	for r in gate2 if gone < 0.0 and k > 0.0 else []:
		var p: Vector2 = (r as Rect2).get_center()
		v.put("vx_dk_gate", p, PI * 0.5, 1.0, none, 0.0, p.y)
	if o.is_empty():
		return
	var ch := Body.on_chest(o, Vector3(7, 0, 9))
	v.add_light(Vector2(ch.x, ch.y), ch.z, 52.0, FIRE, 0.8 if gone < 0.0 else maxf(0.0, 0.8 - gone * 0.5))
	if lance.is_empty():
		var w := edge_at()
		v.add_light(Vector2(w.x, w.y), w.z, 70.0, FIRE, 1.2)

func shade_more():
	for r in rams:
		if not r.get("away", false):
			s._shadow(r.p, 25.0, 0.8)
	if not car.is_empty():
		s._shadow(car.p, 38.0, 0.9)

func _gold(k: String) -> float:
	return d.glow(k) if d.ph == "fight" else 0.0

func _draw_car(v):
	var p: Vector2 = car.p
	if not s.visible_at(p, 160.0):
		return
	var f := Vector2.from_angle(car.a)
	var w := Basis(Vector3(0, 0, 1), float(car.a))
	var lie: bool = car.wreck
	var b := w * Basis(Vector3(1, 0, 0), 1.05 if lie else float(car.tip) * 0.5)
	var root := Vector3(p.x, p.y, 14.0 if lie else 0.0)
	var back := p.y - 3.0                          # he stands inside it: the car's far side, then him, then the near one
	v.put_limb("vx_dk_car", root, b, Vector3.ZERO, 1.0, 0.0, back + (6.0 if f.y > -0.35 or lie else 0.0), 0.0)
	for sd in [-1.0, 1.0]:
		var k := "wheel_r" if sd > 0.0 else "wheel_l"
		if broken.has(k) or lie and sd > 0.0:
			continue
		var hub := root + b * Vector3(-2.6, 18.5 * sd, 12.8) * VOX
		var spin := Basis(Vector3(0, 1, 0), float(car.spin))
		var wb := b * spin * (Basis.IDENTITY if sd > 0.0 else Basis(Vector3(0, 0, 1), PI))
		v.put_limb("vx_dk_wheel", hub, wb, Vector3(0, 0, 14.0), 1.0, 0.0, p.y + (10.0 if f.orthogonal().y * sd > 0.0 else -10.0), 0.0, INF, 0.0, [], [], _gold(k))
	if lie:
		return
	v.put_limb("vx_dk_pole", root + w * Vector3(8.0, 0, 8.0) * VOX, w * Basis(Vector3(0, 1, 0), -0.10), Vector3(-27.0, 0, 3.0), 1.0, 0.0, p.y + f.y * 60.0 - 2.0, 0.0)
	var g := _gold("reins")
	for i in range(rams.size()):
		if rams[i].free:
			continue
		var a: Vector3 = root + w * Vector3(13.0, 4.0 if i == 0 else -4.0, 28.0) * VOX
		var z: Vector2 = (rams[i].p as Vector2) + f * 20.0
		var c := Vector3(z.x, z.y, 34.0)
		for q in range(4):                            # the reins, in four lengths that sag
			var u := func(t: float) -> Vector3: return a.lerp(c, t) - Vector3(0, 0, 5.0 * sin(t * PI))
			var e0: Vector3 = u.call(q / 4.0)
			var e1: Vector3 = u.call((q + 1) / 4.0)
			v.put_limb("vx_dk_rein", e0, Limbs.aim(e1 - e0), Vector3(-9.0, 0, 1.5), e0.distance_to(e1) / 27.0, 0.0, maxf(e0.y, e1.y) + 1.0, 0.0, INF, 0.0, [], [], g)
