extends "res://src/onfoot/duels/fighter.gd"
## The Glass Marshal (onfoot/duel.gd): patient, exact, and she saw you an hour
## ago. Clear Day shoots in straight lines, but her house is full of mirrors and
## a line turns on every one of them. Break every mirror: the plain ones with
## your own gun, or keep them; the caged ones only her own light can break, so
## stand behind one while she aims. At the end she opens the great lens in the
## floor, and the mirrors you kept are what you shelter behind to crack it.
## Models: art/voxel/pipeline/boss_marshal.py.

const HP := 10500.0
const HARD := 1.8
const WIDE := 12.0
const BODY := 9.0
const REACH := 62.0
const SPEED := 84.0
const CRACKED := "shatter"

const SPEC := {"n": "vx_marsh_", "hip": 2.4, "thigh": 8.0, "shin": 8.0, "ankle": 1.5, "waist": 2.2, "shoulder": Vector3(0, 5.8, 10.8), "arm": 6.8, "fore": 9.0,
	"neck": Vector3(0.3, 0, 12.8), "sock": 5.0, "pad": Vector3(0, -0.6, 4.6), "fork": 9.0,
	"thick": {"arm": 3.5, "fore": 4.5, "thigh": 4.0, "shin": 4.5}, "long": {"arm": 6.8, "fore": 7.8, "thigh": 8.0, "shin": 8.0}}
const MUZZLE := 25.0

const POSES := {
	"rest": {"z": 16.4, "lean": -0.04, "rh": Vector3(3, 9, 15), "hd": Vector3(0.1, 0.05, 1), "lh": Vector3(-2, -7, 14), "gd": Vector3(-0.3, -0.5, -0.8), "wide": 3.4, "step": 1.0},
	"stalk": {"z": 14.8, "lean": 0.14, "turn": 0.2, "rh": Vector3(2, 9, 17), "hd": Vector3(0.85, 0.1, 0.45), "lh": Vector3(6, -7, 17), "gd": Vector3(0.7, -0.3, 0.6), "wide": 4.2, "step": 5.0},
	"watch": {"z": 16.2, "lean": 0.04, "look": -0.25, "rh": Vector3(3, 9, 15), "hd": Vector3(0.1, 0.05, 1), "lh": Vector3(-2, -7, 14), "gd": Vector3(-0.3, -0.5, -0.8), "wide": 3.4, "step": 1.0},
	"cut_back": {"z": 14.0, "lean": 0.08, "turn": -0.9, "lh": Vector3(-5, -10, 24), "gd": Vector3(-0.5, -0.6, 0.65), "rh": Vector3(7, 7, 17), "hd": Vector3(0.7, 0.3, 0.6), "wide": 4.2, "step": -5.0},
	"cut_hit": {"z": 13.0, "fwd": 3.0, "lean": 0.38, "turn": 0.2, "lh": Vector3(12, -2, 15), "gd": Vector3(0.98, 0, -0.18), "rh": Vector3(-4, 10, 18), "hd": Vector3(0.2, 0.6, 0.7), "step": -7.0},
	"cut_thru": {"z": 13.6, "fwd": 2.0, "lean": 0.24, "turn": 0.95, "lh": Vector3(6, 8, 14), "gd": Vector3(0.05, 0.98, -0.1), "rh": Vector3(-6, 9, 18), "hd": Vector3(-0.1, 0.6, 0.8), "step": -5.0},
	"rip_back": {"z": 14.0, "lean": 0.10, "turn": 1.05, "lh": Vector3(2, 7, 19), "gd": Vector3(-0.4, 0.8, 0.4), "rh": Vector3(-6, 9, 18), "hd": Vector3(-0.1, 0.6, 0.8), "step": 4.0},
	"rip_hit": {"z": 13.0, "fwd": 3.0, "lean": 0.36, "turn": -0.15, "lh": Vector3(12, -2, 17), "gd": Vector3(0.98, 0, -0.1), "rh": Vector3(-2, 10, 18), "hd": Vector3(0.3, 0.6, 0.7), "step": 6.0},
	"rip_thru": {"z": 14.0, "lean": 0.14, "turn": -0.95, "lh": Vector3(3, -12, 22), "gd": Vector3(0.05, -0.9, 0.42), "rh": Vector3(7, 7, 18), "hd": Vector3(0.7, 0.3, 0.6), "step": 3.0},
	"lance_back": {"z": 12.4, "fwd": -4.0, "lean": 0.16, "turn": 0.75, "rh": Vector3(-7, 7, 17), "hd": Vector3(1, -0.04, 0), "lh": Vector3(8, 0, 18), "gd": Vector3(0.3, -0.6, 0.7), "both": 0.7, "wide": 4.0, "step": 9.0},
	"lance_hit": {"z": 11.2, "fwd": 7.0, "lean": 0.58, "turn": -0.45, "nod": -0.3, "rh": Vector3(14, 3, 15), "hd": Vector3(1, 0, -0.03), "lh": Vector3(-6, -9, 18), "gd": Vector3(-0.7, -0.5, 0.5), "wide": 3.6, "step": 12.0},
	"aim": {"z": 13.2, "lean": 0.06, "turn": -0.4, "nod": 0.02, "rh": Vector3(2, 6, 22), "hd": Vector3(1, 0, -0.02), "both": 1.0, "wide": 4.4, "step": 8.0},
	"fired": {"z": 13.0, "fwd": -4.0, "lean": -0.16, "turn": -0.3, "rh": Vector3(-2, 7, 24), "hd": Vector3(0.95, 0, 0.30), "both": 1.0, "wide": 4.4, "step": 8.0},
	"low": {"z": 14.0, "lean": 0.16, "turn": 0.3, "rh": Vector3(3, 8, 16), "hd": Vector3(1, 0, 0.02), "both": 1.0, "wide": 4.4, "step": 6.0},
	"low_kick": {"z": 14.0, "fwd": -2.0, "lean": 0.02, "turn": 0.35, "rh": Vector3(0, 8, 18), "hd": Vector3(0.96, 0, 0.22), "both": 1.0, "wide": 4.4, "step": 6.0},
	"fan_back": {"z": 13.8, "lean": 0.12, "turn": -1.05, "lh": Vector3(-4, -9, 22), "gd": Vector3(-0.6, -0.5, 0.6), "rh": Vector3(6, 8, 17), "hd": Vector3(0.6, 0.3, 0.7), "wide": 4.6, "step": -4.0},
	"fan_out": {"z": 13.4, "fwd": 3.0, "lean": 0.34, "turn": 0.6, "lh": Vector3(14, -3, 20), "gd": Vector3(0.9, 0.3, 0.1), "rh": Vector3(-5, 9, 18), "hd": Vector3(0, 0.6, 0.8), "wide": 4.6, "step": -7.0},
	"fan_call": {"z": 14.6, "lean": -0.08, "turn": -0.5, "lh": Vector3(6, -9, 30), "gd": Vector3(0.2, -0.3, 0.9), "rh": Vector3(4, 9, 17), "hd": Vector3(0.5, 0.3, 0.8), "wide": 4.6, "step": 3.0},
	"stamp_up": {"z": 16.4, "lean": -0.14, "nod": -0.1, "rh": Vector3(8, 6, 30), "hd": Vector3(0.1, 0, -1), "lh": Vector3(8, -4, 34), "gd": Vector3(0.4, -0.6, 0.6), "wide": 4.4, "step": 3.0},
	"stamp": {"z": 11.8, "fwd": 2.0, "lean": 0.56, "nod": -0.1, "rh": Vector3(11, 4, 21), "hd": Vector3(0.25, 0, -0.97), "lh": Vector3(10, -4, 24), "gd": Vector3(0.6, -0.6, 0.4), "wide": 5.4, "step": 5.0},
	"salute": {"z": 16.6, "lean": -0.08, "rh": Vector3(-4, 10, 17), "hd": Vector3(0.0, 0.3, 0.95), "lh": Vector3(8, -2, 24), "gd": Vector3(0.05, 0, 1), "wide": 3.4, "step": 1.0},
	"salute_top": {"z": 17.0, "fwd": -2.0, "lean": -0.18, "turn": -1.3, "rh": Vector3(-5, 10, 18), "hd": Vector3(-0.2, 0.5, 0.85), "lh": Vector3(-4, -9, 30), "gd": Vector3(-0.7, -0.3, 0.6), "wide": 3.8, "step": 5.0},
	"spin": {"z": 12.4, "fwd": 2.0, "lean": 0.30, "turn": 0.7, "lh": Vector3(12, -8, 15), "gd": Vector3(0.9, -0.4, -0.05), "rh": Vector3(-8, 10, 17), "hd": Vector3(-0.8, 0.5, 0), "wide": 6.0, "step": 5.0},
	"kindle": {"z": 14.0, "lean": 0.30, "nod": 0.25, "rh": Vector3(8, 3, 27), "hd": Vector3(0.02, 0, -1), "lh": Vector3(8, -4, 30), "gd": Vector3(0.2, -0.5, 0.8), "wide": 5.6, "step": 0.0},
	"rack": {"z": 13.0, "lean": 0.34, "nod": 0.35, "turn": 0.2, "rh": Vector3(6, 7, 15), "hd": Vector3(0.6, -0.4, -0.7), "lh": Vector3(10, 1, 15), "gd": Vector3(0.2, 0.7, 0.5), "wide": 4.4, "step": 4.0},
	"stuck": {"z": 11.6, "fwd": 2.0, "lean": 0.58, "nod": 0.05, "rh": Vector3(11, 4, 19), "hd": Vector3(0.25, 0, -0.97), "lh": Vector3(9, -2, 20), "gd": Vector3(0.4, -0.6, 0.5), "wide": 5.4, "step": 6.0},
	"stun": {"z": 12.0, "lean": -0.12, "side": 0.32, "nod": 0.2, "rh": Vector3(2, 13, 10), "hd": Vector3(0.5, 0.7, -0.5), "lh": Vector3(7, -2, 27), "gd": Vector3(0, 0.6, 0.7), "wide": 5.6, "step": 5.0},
	"rage": {"z": 16.8, "lean": -0.20, "nod": -0.3, "rh": Vector3(2, 12, 24), "hd": Vector3(0.2, 0.4, 0.9), "lh": Vector3(2, -13, 26), "gd": Vector3(0.2, -0.6, 0.75), "wide": 5.0, "step": 0.0},
	"knees": {"z": 7.0, "lean": 0.32, "nod": 0.55, "rh": Vector3(8, 9, 9), "hd": Vector3(0.7, 0.6, 0.2), "lh": Vector3(8, -8, 8), "gd": Vector3(0.6, -0.6, -0.4), "wide": 4.2, "step": 4.0},
	"dead": {"z": 3.6, "fwd": -4.0, "lean": 1.45, "nod": 0.1, "side": -0.1, "rh": Vector3(16, 12, 3), "hd": Vector3(0.7, 0.7, 0), "lh": Vector3(14, -11, 3), "gd": Vector3(0.8, -0.6, 0), "wide": 4.2, "step": 3.0},
}

const MOVES := {
	# quick: the sabre, out and back
	"cut": {"t": 1.30, "link": 0.95, "cue": "marsh_ring", "track": 0.54, "rate": 6.0, "go": [0.62, 0.86, 78.0],
		"keys": [[0.34, "cut_back", "out"], [0.76, "cut_back", ""], [0.86, "cut_hit", "in"], [0.95, "cut_thru", "out"], [1.08, "cut_thru", ""], [1.30, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.91, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.77, "whoosh"]]},
	"riposte": {"t": 1.30, "link": 0.95, "cue": "marsh_ring", "track": 0.54, "rate": 6.0, "go": [0.62, 0.86, 78.0],
		"keys": [[0.34, "rip_back", "out"], [0.76, "rip_back", ""], [0.86, "rip_hit", "in"], [0.95, "rip_thru", "out"], [1.08, "rip_thru", ""], [1.30, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.91, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.77, "whoosh"]]},
	# steady: the bayonet, with all of her behind it
	"lance": {"t": 1.55, "link": 1.20, "cue": "marsh_step", "track": 0.66, "rate": 5.0, "go": [0.90, 1.06, 170.0],
		"keys": [[0.36, "lance_back", "out"], [0.90, "lance_back", ""], [1.00, "lance_hit", "in"], [1.26, "lance_hit", ""], [1.55, "stalk", ""]],
		"hits": [{"at": 0.94, "to": 1.08, "k": "arc", "r": 80.0, "a": [-0.28, 0.28], "dmg": 48.0, "push": 100.0}], "do": [[0.88, "whoosh"]]},
	# one shot, and it turns on every mirror it meets. She looks at each of them first
	"bank": {"t": 2.10, "link": 1.85, "cue": "marsh_charge", "track": 0.30, "rate": 5.0,
		"keys": [[0.28, "aim", "out"], [1.50, "aim", ""], [1.56, "fired", "out"], [1.80, "fired", ""], [2.10, "stalk", ""]],
		"hits": [], "do": [[0.32, "sight"]]},
	# three quick ones, unevenly
	"volley": {"t": 2.45, "link": 2.15, "cue": "marsh_charge", "track": 0.24, "rate": 6.0,
		"keys": [[0.24, "low", "out"], [0.78, "low", ""], [0.83, "low_kick", "out"], [1.02, "low", ""], [1.18, "low", ""], [1.23, "low_kick", "out"], [1.44, "low", ""], [1.92, "low", ""], [1.97, "low_kick", "out"], [2.45, "stalk", ""]],
		"hits": [], "do": [[0.24, "quick"], [0.64, "quick"], [1.38, "quick"]]},
	# a fan of glass, and it all comes home again
	"shards": {"t": 2.60, "link": 2.30, "cue": "marsh_chime", "track": 0.60, "rate": 5.0,
		"keys": [[0.36, "fan_back", "out"], [0.80, "fan_back", ""], [0.90, "fan_out", "in"], [1.24, "fan_out", ""], [1.56, "fan_call", "out"], [2.24, "fan_call", ""], [2.60, "stalk", ""]],
		"hits": [], "do": [[0.84, "throw"], [1.56, "call"]]},
	# the butt of the rifle on the floor, and it comes up out of it, row by row
	"rise": {"t": 2.10, "link": 1.90, "cue": "marsh_salute", "track": 0.60, "rate": 4.0,
		"keys": [[0.34, "stamp_up", "out"], [0.62, "stamp_up", ""], [0.72, "stamp", "in"], [1.60, "stamp", ""], [2.10, "stalk", ""]],
		"hits": [], "do": [[0.70, "row"]]},
	# held: a salute, all of it, by the book. Then all the way round
	"salute": {"t": 2.10, "held": 1.48, "cue": "marsh_salute", "track": 1.20, "rate": 3.0, "go": [1.32, 1.52, 90.0],
		"keys": [[0.34, "salute", "out"], [0.86, "salute", ""], [1.18, "salute_top", ""], [1.42, "salute_top", ""], [1.54, "spin", "in"], [1.74, "spin", ""], [2.10, "stuck", ""]],
		"hits": [{"at": 1.48, "to": 1.62, "k": "disc", "r": 86.0, "dmg": 58.0, "push": 130.0}], "do": [[1.40, "whoosh"], [1.52, "ring"]]},
	# last phase: she goes to the lens and puts the light into it
	"prism": {"t": 6.40, "cue": "marsh_charge", "track": 0.0,
		"keys": [[0.40, "stamp_up", "out"], [0.70, "kindle", "in"], [5.95, "kindle", ""], [6.40, "stuck", ""]],
		"hits": [], "do": [[0.02, "walk"], [0.94, "open"], [5.90, "shut"]]},
}

const SEQS := [
	[
		{"k": "sabre", "moves": ["cut", "riposte"], "end": "rack", "far": 135.0},
		{"k": "feint", "moves": ["cut", "salute"], "end": "stuck", "far": 135.0},
		{"k": "lance", "moves": ["lance"], "end": "rack", "near": 55.0, "far": 240.0, "reach": true},
		{"k": "bank", "moves": ["bank"], "end": "rack", "near": 80.0},
		{"k": "shards", "moves": ["shards", "lance"], "end": "stuck", "near": 60.0},
	],
	[
		{"k": "volley", "moves": ["volley"], "end": "rack", "near": 70.0},
		{"k": "glass", "moves": ["rise", "bank"], "end": "rack"},
		{"k": "crop", "moves": ["rise", "lance", "riposte"], "end": "stuck", "near": 50.0, "reach": true},
		{"k": "sabre", "moves": ["cut", "riposte", "salute"], "end": "stuck", "far": 135.0},
		{"k": "shards", "moves": ["shards", "bank"], "end": "rack", "near": 60.0},
	],
	[
		{"k": "prism", "moves": ["prism"], "end": "stuck"},
		{"k": "volley", "moves": ["shards", "volley"], "end": "rack", "near": 60.0},
		{"k": "glass", "moves": ["rise", "rise", "bank"], "end": "rack"},
		{"k": "sabre", "moves": ["cut", "riposte", "lance", "salute"], "end": "stuck", "far": 135.0},
		{"k": "light", "moves": ["lance", "prism"], "end": "stuck", "near": 50.0, "reach": true},
	],
]

const OPENS := {
	"rack": {"t": 3.5, "spot": "front", "pose": "rack"},      # a new cell for Clear Day: the star is uncovered
	"stuck": {"t": 4.0, "spot": "any", "pose": "stuck"},      # the bayonet is in the floor
	"shatter": {"t": 4.6, "spot": "any", "pose": "stun"},     # shot while she fed the lens
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"pad_l": ["pad_l"], "pad_r": ["pad_r"], "stagger": ["torso"]}      # which of her parts each target is (duel.gd glows()); the mirrors and the lens glow by themselves
const PADS := {"bank": [0.30, 9.0], "lance": [0.30, 9.0], "rise": [0.30, 9.0], "shards": [0.30, 9.0]}
const TARGETS := [
	[{"k": "pad_l", "hp": 0.05, "in": PADS, "open": ["rack", "stuck", "shatter"]}, {"k": "pad_r", "hp": 0.05, "in": PADS, "open": ["rack", "stuck", "shatter"]}],
	[{"k": "pane_a", "hp": 0.05, "own": true, "world": true, "lure": true, "r": 24.0}, {"k": "pane_b", "hp": 0.05, "own": true, "world": true, "lure": true, "r": 24.0}],
	[{"k": "lens", "hp": 0.09, "own": true, "world": true, "r": 34.0}],
]
const HOW := ["Her shots turn on the mirrors. Yours can break them, or keep a few for later", "Bullets won't break the two gold mirrors. Hers will: stand behind one while she aims", "Hide behind a mirror from the light in the floor, and shoot the lens"]
const AGAIN := ["Back in line. From the beginning.", "You flinched. I saw it from here."]
const SAY := ["Good. Stand in the light, please.", "I kept the badge. I kept everything."]
const GLASS := Color(0.48, 0.86, 1.0)
const WHITE := Color(0.86, 0.98, 1.0)
const FAR := 720.0
const RAIL_W := 8.0
const RAIL_T := 1.20             # s she aims, once she has picked her line
const RAIL_DMG := 50.0
const QUICK_T := 0.56
const QUICK_DMG := 32.0
const TURNS := [2, 1]            # mirrors a careful shot and a quick one take
const PANE_HITS := 3             # shots a mirror turns before it goes
const CAGE_HITS := 2             # ... a caged one. Her careful shot counts for two
const PANE_HP := 260.0           # what it takes of yours
const PANE_BURN := 2.6           # s of the lens's light a mirror stands
const LENS_T := 6.0              # s the lens stays hot once it shuts
const FAN := 7
const SHARD_V := 430.0
const SHARD_FAR := 210.0
const SHARD_DMG := 24.0
const ROW_N := 7
const ROW_GAP := 40.0
const ROW_R := 25.0
const ROW_DMG := 40.0
const BEAMS := 3
const BEAM_W := 0.62             # rad/s, and quicker towards the end
const BEAM_DMG := 40.0
const SHATTER := 0.045           # of her health, while she feeds it

var shots: Array = []            # {a, b, t, w}
var glass: Array = []            # shards: {p, a, x, far, st: out|stood|home, t, hit}
var prism := {}                  # {t, a, s, took, cd}
var spikes: Array = []           # {p, t, a}
var worn := {}                   # shots each mirror has turned
var cages: Array = [{}, {}]      # the two only she can break (blocks)
var hot := 0.0                   # s the lens still glows
var tick_ := 0.0
var heat := 0.0
var centre := Vector2.ZERO

func _init(duel):
	super(duel)
	gate = "vx_marsh_gate"
	col = Color("#a8ecff")
	glow_ = GLASS
	lamp = 0.12
	for y in [-2.6, 2.6]:
		hang("chest", Vector3(-3.4, y, 12.4), Vector3(-1, y * 0.06, 0), 7.0, ["plume", "plume", "plume_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	centre = r.get_center() + Vector2(0, 6)
	decals.append(["vx_marsh_lens_0", centre, 0.0])
	var k := 0
	var odd := 1 if rnd(0, 1) < 0.5 else 2
	for f in [Vector2(-0.24, -0.16), Vector2(0.24, -0.16), Vector2(-0.25, 0.26), Vector2(0.25, 0.26), Vector2(-0.41, 0.06), Vector2(0.41, 0.06)]:
		var p: Vector2 = r.get_center() + r.size * f + Vector2(rnd(-10, 10), rnd(-6, 6))
		var flat: bool = k == 0 or k == 3 or k == odd      # half of them each way
		if room_for(p, 60.0):
			block(p, Vector2(44, 9) if flat else Vector2(9, 44), "vx_marsh_pane_%d" % (k % 2), "vx_marsh_pane_x", PI * 0.5 if flat else 0.0)
		k += 1
	for f in [Vector2(-0.16, -0.43), Vector2(0.16, -0.43), Vector2(-0.38, -0.43), Vector2(0.38, -0.43)]:
		stand.append(["vx_marsh_flag", r.get_center() + r.size * f, 0.0])
	d.yaw = PI * 0.5
	return r.get_center() + Vector2(0, -r.size.y * 0.30)

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0 or d.phase == 0:
		return lc
	return [Color(0.60, 0.84, 1.0), float(lc[1]) * [1.0, 0.55, 0.3][d.phase], lc[2]]

func met(first: bool):
	show_("salute" if first else "stalk")
	if first:
		sound("marsh_salute", -1.0)

func halt():
	super()
	prism = {}

func reset():
	super()
	halt()
	hot = 0.0
	_uncage()
	for bl in blocks:
		bl.hp = PANE_HP
		bl.burn = 0.0
	shots = []
	glass = []
	spikes = []
	worn = {}
	heat = 0.0
	s.relight()

func turned(n: int):
	super(n)
	glass = []
	hot = 0.0
	sound("marsh_break", 0.0)
	_uncage()
	_raise(4 if n == 1 else 2)
	if n == 1:
		_cage()
	s.relight()

func over():
	super()
	glass = []
	sound("marsh_break", 0.0, 0.8)
	for i in range(18):
		bit("vx_marsh_shard", Vector3(d.at.x, d.at.y, rnd(20.0, 50.0)), rnd(30.0, 100.0))
	s.relight()

func fallen():
	sound("marsh_chime", -3.0)

func opening(k: String):
	super(k)
	if k == "shatter":
		sound("marsh_break", 1.0)
		kick({"lean": -2.4, "side": 1.6, "z": 20.0})
		for i in range(12):
			bit("vx_marsh_shard", Vector3(centre.x, centre.y, 8.0), rnd(50.0, 130.0))
		s.shake = maxf(s.shake, 0.7)
	elif k == "rack":
		sound("marsh_rack", -1.0)

func closed(k: String):
	super(k)
	heat = 0.0
	if k == "stagger" and d.phase == 1:      # two more of them, out of the floor
		_uncage()
		_raise(4)
		_cage()
	if k == "stuck":
		sound("marsh_ring", -4.0)
		kick({"lean": -1.4, "z": 20.0})

func showing() -> String:
	return "any" if float(prism.get("t", -1.0)) >= 0.0 else ""

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(3.4, 2.4, 9.0))]

# the mirrors

## At least n of them standing: the broken ones come up again, new.
func _raise(n: int):
	var up_ := blocks.filter(func(bl): return bl.up).size()
	for bl in blocks:
		if up_ >= n:
			break
		if bl.up or Rect2(bl.r).grow(12.0).has_point(s.player.p) or Rect2(bl.r).grow(14.0).has_point(d.at):
			continue
		bl.up = true
		bl.t = 0.0
		bl.hp = PANE_HP
		bl.burn = 0.0
		worn.erase(blocks.find(bl))
		s.solids.append(bl.r)
		dust(bl.p, 16.0, 8)
		up_ += 1
	sound("marsh_rise", -2.0)
	d._ways()

## Two of them get bars: near the lens, and turned so you can see the glass.
func _cage():
	var up_: Array = blocks.filter(func(bl): return bl.up)
	up_.sort_custom(func(a, b): return (a.p as Vector2).distance_to(centre) < (b.p as Vector2).distance_to(centre))
	var wide: Array = up_.filter(func(bl): return Rect2(bl.r).size.x > Rect2(bl.r).size.y)
	up_ = wide + up_.filter(func(bl): return Rect2(bl.r).size.x < Rect2(bl.r).size.y)
	cages = [up_[0] if up_.size() > 0 else {}, up_[1] if up_.size() > 1 else {}]
	for bl in cages:
		if not bl.is_empty():
			bl.was = bl.get("was", bl.m)
			bl.m = "vx_marsh_pane_2"
			worn.erase(blocks.find(bl))

func _uncage():
	for bl in blocks:
		bl.m = bl.get("was", bl.m)
	cages = [{}, {}]

func _caged(bl: Dictionary) -> int:
	for i in range(2):
		if not cages[i].is_empty() and is_same(cages[i], bl):
			return i
	return -1

func bared(k: String) -> bool:
	if k == "lens":
		return float(prism.get("t", -1.0)) >= 0.0 or hot > 0.0
	var bl: Dictionary = cages[int(k == "pane_b")]
	return not bl.is_empty() and bl.up

func spot_of(k: String) -> Vector3:
	if k == "lens":
		return Vector3(centre.x, centre.y, 4.0)
	if k.begins_with("pane"):
		var bl: Dictionary = cages[int(k == "pane_b")]
		return Vector3(bl.p.x, bl.p.y, 24.0) if not bl.is_empty() else Vector3(centre.x, centre.y, 24.0)
	if o.is_empty():
		return super(k)
	return o["sh_" + k.right(1)]

func broke(k: String):
	super(k)
	sound("marsh_break", 0.0, 1.1)
	if k.begins_with("pad"):
		var w := spot_of(k)
		for i in range(8):
			bit("vx_marsh_shard", w, rnd(40.0, 110.0))
	elif k == "lens":
		prism = {}
		hot = 0.0
		for i in range(16):
			bit("vx_marsh_shard", Vector3(centre.x, centre.y, 6.0), rnd(50.0, 140.0))

func block_gold(bl: Dictionary) -> float:
	return 0.48 + 0.12 * sin(float(s.t) * 6.0) if d.ph == "fight" and _caged(bl) >= 0 else 0.0

## Your own gun on a mirror. The caged ones don't notice.
func touched(b: Dictionary, np: Vector2) -> bool:
	if b.get("nade", false):
		return false
	var bl := cover_on(b.p, np)
	if bl.is_empty():
		return false
	s.sparks.append({"p": b.p, "t": 0.15, "col": WHITE})
	_chip(bl, float(b.dmg))
	return true

func blown(p: Vector2, r: float, dmg: float):
	for bl in blocks:
		if bl.up and Rect2(bl.r).grow(r).has_point(p):
			_chip(bl, dmg)

func _chip(bl: Dictionary, dmg: float):
	if _caged(bl) >= 0:
		sound("foot_ricochet", -4.0)
		return
	bl.hp = float(bl.get("hp", PANE_HP)) - dmg
	sound("marsh_chime", -9.0, 1.6)
	if float(bl.hp) <= 0.0:
		smash(bl, -2.0)

## For the test player: behind a gold mirror while she takes aim, and behind
## any of them while the lens is open.
func post() -> Vector2:
	var from_ := Vector2.INF
	var of: Array = []
	if float(prism.get("t", -1.0)) >= 0.0:
		from_ = centre
		of = blocks.filter(func(bl): return bl.up)
	elif d.phase == 1 and d.mv in ["", "bank", "volley"]:
		from_ = d.at
		of = cages.filter(func(bl): return not bl.is_empty() and bl.up)
	var best := Vector2.INF
	for bl in of:
		var p: Vector2 = (bl.p as Vector2) + ((bl.p as Vector2) - from_).normalized() * 34.0
		if s.floor_at(p) and p.distance_to(s.player.p) < best.distance_to(s.player.p):
			best = p
	return best

func dust_col() -> Color:
	return Color(0.76, 0.86, 0.92)

func took(dmg: float):
	if prism.is_empty():
		return
	prism.took = float(prism.took) + dmg
	if float(prism.took) > float(d.e.max_hp) * SHATTER:
		prism = {}
		hot = LENS_T
		d.open_up("shatter")

# ------------------------------------------------------------------ her blows

func event(n: String):
	match n:
		"whoosh":
			sound("marsh_swish", -1.0)
		"ring":
			s.shake = maxf(s.shake, 0.4)
			dust(d.at, 50.0, 14, false)
			for bl in blocks:
				if bl.up and (bl.p as Vector2).distance_to(d.at) < 70.0:
					smash(bl, -4.0)
		"sight":
			_sight(lead(0.12), int(TURNS[0]), RAIL_W, RAIL_T, RAIL_DMG, "rail")
		"quick":
			_sight(lead(0.18), int(TURNS[1]), 6.0, QUICK_T, QUICK_DMG, "snap")
		"throw":
			sound("marsh_chime", 0.0, 1.2)
			for i in range(FAN):
				glass.append({"p": d.at + fwd() * 14.0, "a": d.yaw + (i - (FAN - 1) * 0.5) * 0.26, "x": 0.0, "far": SHARD_FAR, "st": "out", "t": 0.0, "hit": false})
		"call":
			sound("marsh_chime", -1.0, 0.85)
			for x in glass:
				if str(x.st) != "home":
					x.st = "home"
					x.hit = false
		"row":
			_rows()
		"open":
			sound("marsh_prism", 0.0)
			prism = {"t": 0.0, "a": d.to_you().angle() + PI / BEAMS, "s": 1.0 if rnd(0, 1) < 0.5 else -1.0, "took": 0.0, "cd": 0.0}
		"shut":
			prism = {}
			hot = LENS_T

## The line a shot takes to `to` and on: [[from, angle, how far]]. It turns on a
## mirror; a wall ends it.
func path(p: Vector2, a: float, turns: int) -> Array:
	var out: Array = []
	var off_ := {}
	for n in range(turns + 1):
		var f := Vector2.from_angle(a)
		var x := 0.0
		var got := {}
		while x < FAR:
			x += 4.0
			var c := p + f * x
			if not s.floor_at(c):
				break
			for bl in blocks:
				if bl.up and not is_same(bl, off_) and Rect2(bl.r).has_point(c):
					got = bl
			if not got.is_empty():
				break
		out.append([p, a, x, got])
		if got.is_empty():
			break
		p += f * x
		off_ = got
		a = Vector2(f.x, -f.y).angle() if Rect2(got.r).size.x > Rect2(got.r).size.y else Vector2(-f.x, f.y).angle()
	return out

## How far the light of the lens gets along a: a mirror stops it.
func _beam(a: float) -> float:
	return reach_of(centre, a, FAR)

func _sight(to: Vector2, turns: int, w: float, T: float, dmg: float, k: String):
	sound("marsh_sight", -4.0)
	d.yaw = (to - d.at).angle()
	var all := path(d.at, d.yaw, turns)
	for i in range(all.size()):
		var g: Array = all[i]
		bar(g[0], g[1], g[2], w, T, dmg, k, 80.0)
		bars[-1].n = i
		bars[-1].pane = g[3]

func barred(x: Dictionary):
	var f := Vector2.from_angle(float(x.a))
	shots.append({"a": (x.p as Vector2) + (f * 34.0 if int(x.n) == 0 else Vector2.ZERO), "b": (x.p as Vector2) + f * float(x.far), "t": 0.0, "w": x.w})
	s.acts.chips(shots[-1].b, -f, 4, 24.0, "vx_act_spark", 1.2)
	if int(x.n) == 0:
		heat = 1.0
		sound("marsh_rail", 0.0 if str(x.k) == "rail" else -6.0, 1.0 if str(x.k) == "rail" else 1.4)
		s.shake = maxf(s.shake, 0.5 if str(x.k) == "rail" else 0.25)
		kick({"lean": -1.8 if str(x.k) == "rail" else -0.8})
	var pn: Dictionary = x.pane
	if not pn.is_empty() and pn.up:
		var k := blocks.find(pn)
		var cage := _caged(pn)
		worn[k] = int(worn.get(k, 0)) + (2 if cage >= 0 and str(x.k) == "rail" else 1)
		sound("marsh_chime", -5.0, 1.4)
		if int(worn[k]) >= (CAGE_HITS if cage >= 0 else PANE_HITS):
			if cage >= 0:
				var a: Dictionary = d.aim_of(["pane_a", "pane_b"][cage])
				if not a.is_empty():
					d.snap(a)
			worn.erase(k)
			smash(pn, -2.0)

func smash(bl: Dictionary, db := 0.0):
	if bl.up:
		sound("marsh_break", db - 2.0, 1.2)
		for i in range(7):
			bit("vx_marsh_shard", Vector3(bl.p.x, bl.p.y, rnd(8.0, 34.0)), rnd(30.0, 90.0))
	super(bl, db - 6.0)

## Rows of it, from her towards you: one, or a fan of three once she is angry.
func _rows():
	sound("marsh_rise", 0.0)
	s.shake = maxf(s.shake, 0.4)
	var many: Array = [0.0] if d.phase == 0 else [-0.42, 0.0, 0.42]
	d.yaw = (lead(0.45) - d.at).angle()
	for a_ in many:
		for i in range(ROW_N):
			var p: Vector2 = d.at + Vector2.from_angle(d.yaw + float(a_)) * (34.0 + ROW_GAP * i)
			if not (d.box as Rect2).grow(-10.0).has_point(p):
				break
			mark(p, ROW_R, 0.42 + 0.10 * i, ROW_DMG, "spike", 60.0)

func landed_on(m: Dictionary):
	spikes.append({"p": m.p, "t": 0.0, "a": rnd(0, TAU)})
	sound("marsh_rise", -9.0, 1.4)
	s.shake = maxf(s.shake, 0.2)
	dust(m.p, 12.0, 4, false)
	smash_near(m.p, 8.0)

func tick(n: String, mt: float, dt: float) -> bool:
	if n in ["bank", "volley"] and not bars.is_empty() and int(bars[0].get("n", 1)) == 0:
		d.turn_to(float(bars[0].a), 8.0, dt)
	elif n == "prism":
		if mt < 0.7:                          # to the middle of it, wherever she was
			d.at = s.move(d.at, (centre - d.at).limit_length(520.0 * dt), 6.0) if d.at.distance_to(centre) > 3.0 else d.at
			d.yaw = lerp_angle(d.yaw, PI * 0.5, minf(1.0, dt * 6.0))
			if mt > 0.5 and d.at.distance_to(centre) > 8.0:
				d.at = d.at.lerp(centre, minf(1.0, dt * 14.0))
		if not prism.is_empty():
			_turn(dt)
	return false

func _turn(dt: float):
	prism.t = float(prism.t) + dt
	prism.cd = maxf(0.0, float(prism.cd) - dt)
	var u := clampf(float(prism.t) / 5.0, 0.0, 1.0)
	prism.a = float(prism.a) + float(prism.s) * BEAM_W * (1.0 + 0.9 * u) * clampf(float(prism.t) / 0.5, 0.0, 1.0) * dt
	if float(prism.t) < 0.6:
		return
	_scorch(dt)
	if float(prism.cd) > 0.0:
		return
	for i in range(BEAMS):
		var a: float = float(prism.a) + TAU * i / BEAMS
		if line_hit(centre, a, _beam(a), 7.0, BEAM_DMG, 50.0):
			prism.cd = 0.55
			return

## What the beams do to the mirrors that stop them.
func _scorch(dt: float):
	tick_ -= dt
	for i in range(BEAMS):
		var bl := struck(centre, float(prism.a) + TAU * i / BEAMS, FAR)
		if bl.is_empty():
			continue
		bl.burn = float(bl.get("burn", 0.0)) + dt
		if tick_ <= 0.0:
			sound("marsh_chime", -8.0, 1.8)
			s.acts.chips(bl.p, ((bl.p as Vector2) - centre).normalized(), 2, 22.0, "vx_act_spark", 1.0)
		if float(bl.burn) > PANE_BURN:
			smash(bl, -2.0)
	if tick_ <= 0.0:
		tick_ = 0.16

func due(p: Vector2) -> float:
	var t := super(p)
	if float(prism.get("t", 0.0)) > 0.3:
		var y := p - centre
		var w: float = BEAM_W * (1.0 + 0.9 * clampf(float(prism.t) / 5.0, 0.0, 1.0))
		for i in range(BEAMS):
			if _beam(y.angle()) < y.length() - 8.0:      # there is a mirror in between
				break
			var g := fposmod((y.angle() - float(prism.a) - TAU * i / BEAMS) * float(prism.s) + 0.06, TAU)
			t = minf(t, maxf(0.0, g - 0.06 - 14.0 / maxf(20.0, y.length())) / w)
	for x in glass:
		if str(x.st) == "stood" or x.hit:
			continue
		var y: Vector2 = p - (x.p as Vector2)
		var a: float = float(x.a) + (PI if str(x.st) == "home" else 0.0)
		if in_line(p, x.p, a, 130.0, 10.0):
			t = minf(t, maxf(0.0, y.length() - 12.0) / SHARD_V)
	return t

func step(dt: float):
	super(dt)
	heat = maxf(0.0, heat - dt * 0.8)
	hot = maxf(0.0, hot - dt)
	for x in shots:
		x.t = float(x.t) + dt
	shots = shots.filter(func(x): return float(x.t) < 0.42)
	for x in spikes:
		x.t = float(x.t) + dt
	spikes = spikes.filter(func(x): return float(x.t) < 1.3)
	for x in glass.duplicate():
		x.t = float(x.t) + dt
		var f := Vector2.from_angle(float(x.a))
		match str(x.st):
			"out":
				var c: Vector2 = (x.p as Vector2) + f * SHARD_V * dt
				x.x = float(x.x) + SHARD_V * dt
				if float(x.x) >= float(x.far) or not s.floor_at(c + f * 6.0) or blocks.any(func(bl): return bl.up and Rect2(bl.r).has_point(c)):
					x.st = "stood"
				else:
					x.p = c
			"home":
				var y: Vector2 = d.at - (x.p as Vector2)
				x.a = y.angle() + PI
				x.p = (x.p as Vector2) + y.limit_length(SHARD_V * 1.1 * dt)
				if y.length() < 16.0:
					glass.erase(x)
					continue
		if d.ph != "fight" or float(x.t) > 6.0:
			glass.erase(x)
		elif str(x.st) != "stood" and not x.hit and s.player.p.distance_to(x.p) < 13.0:
			x.hit = true
			d.strike(SHARD_DMG, 30.0, x.p)
	if bits.size() > 60:
		bits = bits.slice(-50)

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, PI * 0.5, minf(1.0, dt * 3.0))
	show_("watch" if fmod(float(s.t), 5.0) < 1.6 else "rest")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 260.0:
		sound("marsh_step", -15.0)

func posed(dt: float):
	if dt <= 0.0 or d.mt < 0.3:
		return
	if d.mv in ["cut", "riposte", "salute"]:
		trail.append([(o.ha_l as Vector3) + (o.gd as Vector3) * 15.0 * VOX, 0.16])
	elif d.mv == "lance":
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * 26.0 * VOX, 0.16])

## Which mirror she is looking at: along her line, one after the other.
func _at_pane() -> Dictionary:
	if not d.mv in ["bank", "volley"] or bars.is_empty():
		return {}
	var on: Array = bars.filter(func(x): return not (x.get("pane", {}) as Dictionary).is_empty())
	if on.is_empty():
		return {}
	return on[mini(on.size() - 1, int(float(bars[0].t) / float(bars[0].T) * 1.25 * on.size()))]

func shape(qq: Dictionary):
	var x := _at_pane()
	if d.mv == "bank" and not x.is_empty():
		qq.look = clampf(angle_difference(d.yaw, ((x.pane.p as Vector2) - d.at).angle()), -1.2, 1.2)

func parts() -> Array:
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	var out: Array = [["vx_marsh_gun_1" if heat > 0.3 or d.mv in ["bank", "volley", "prism"] else "vx_marsh_gun_0", hr, Limbs.aim(hd, (o.way as Basis).x if absf(hd.z) > 0.8 else Vector3(0, 0, 1)), Vector3(0, 0, 4.0), 0.4, hr + hd * 8.0 * VOX]]
	var gd_: Vector3 = o.gd
	if float(o.q.both) < 0.5:
		out.append(["vx_marsh_sabre", o.ha_l, Limbs.aim(gd_, (o.way as Basis).x if absf(gd_.z) > 0.8 else Vector3(0, 0, 1)), Vector3(0, 0, 3.4), 0.4, (o.ha_l as Vector3) + gd_ * 7.0 * VOX])
	else:                                   # both hands on the rifle: it hangs at her hip
		var hp_: Vector3 = (o.hip as Vector3) + (o.hway as Basis) * Vector3(1.4, -4.6, 2.0) * VOX
		out.append(["vx_marsh_sabre", hp_, Limbs.aim((o.hway as Basis) * Vector3(-0.7, -0.15, -0.7).normalized()), Vector3(0, 0, 3.4), 0.0, hp_])
	return out

func draw_more(v):
	var tt := float(s.t)
	var c: Color = v.energy(GLASS, -0.1)
	var on: bool = not prism.is_empty()
	if on or d.phase >= 2 and gone < 0.0:
		v.put("vx_marsh_lens_1", centre, 0.0, 1.0, v.gold(d.glow("lens") * 0.75), 0.2, -8999.0 + centre.y)
		v.add_light(centre, 26.0, 190.0 if on else 120.0, GLASS, 2.2 if on else 0.9)
	for f in [Vector2(-0.32, -0.18), Vector2(0.0, -0.22), Vector2(0.32, -0.18), Vector2(-0.32, 0.30), Vector2(0.0, 0.26), Vector2(0.32, 0.30)]:
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * (f as Vector2), 90.0, 240.0, Color(0.92, 0.96, 1.0) if d.phase == 0 or gone >= 0.0 else Color(0.56, 0.80, 1.0), [0.8, 0.6, 0.45][d.phase])
	for bl in blocks:
		if bl.up:
			var cage: float = block_gold(bl)
			v.add_light((bl.p as Vector2) + Vector2(0, 14), 30.0, 60.0, d.GOLD if cage > 0.0 else GLASS, 0.6 + cage)
	var at_ := _at_pane()                   # a glint, where her line will turn
	if not at_.is_empty():
		var w: Vector2 = at_.pane.p
		var u := fposmod(float(bars[0].t) / float(bars[0].T) * 1.25 * bars.size(), 1.0)
		Energy.orb(v, w, 1.0 + 3.0 * sin(u * PI), v.energy(WHITE, 0.2), tt, 32.0, w.y + 20.0)
		v.add_light(w, 32.0, 90.0, WHITE, 2.6 * sin(u * PI))
	for m in marks:                         # the tips of it, on their way up
		var u := float(m.t) / float(m.T)
		if u > 0.35:
			v.put_limb("vx_marsh_spike", Vector3(m.p.x, m.p.y, -38.0 + 8.0 * u), Basis(Vector3(0, 0, 1), float((m.p as Vector2).x)), Vector3.ZERO, 1.0, 0.0, (m.p as Vector2).y, 0.0)
	for x in spikes:
		var u: float = x.t
		var up := (clampf(u / 0.08, 0.0, 1.0) if u < 0.8 else 1.0 - (u - 0.8) / 0.5)
		v.put_limb("vx_marsh_spike", Vector3(x.p.x, x.p.y, -38.0 * (1.0 - up)), Basis(Vector3(0, 0, 1), float(x.a)), Vector3.ZERO, 1.0, 0.0, (x.p as Vector2).y, 0.0)
		v.add_light(x.p, 16.0, 56.0, GLASS, 1.3 * up)
	for x in glass:
		var stood: bool = str(x.st) == "stood"
		var a: float = float(x.a)
		v.put_limb("vx_marsh_shard", Vector3(x.p.x, x.p.y, 9.0 if stood else 22.0), Basis(Vector3(0, 0, 1), a) * Basis(Vector3(0, 1, 0), 0.9 if stood else 0.0) * Basis(Vector3(1, 0, 0), 0.0 if stood else tt * 12.0), Vector3(0, 0, 2), 1.2, 0.0, (x.p as Vector2).y, 0.0)
		v.add_light(x.p, 14.0, 44.0, GLASS, 1.0)
	for x in shots:
		var u: float = float(x.t) / 0.42
		if u < 0.6:
			Energy.beam(v, x.a, x.b, c, tt, float(x.w) * (1.0 - u), 30.0, "beam", maxf((x.a as Vector2).y, (x.b as Vector2).y) + 2.0)
		Energy.flash(v, x.b, ((x.a as Vector2) - (x.b as Vector2)).angle(), u, 0.8, c, 26.0)
		for i in range(4):
			v.add_light((x.a as Vector2).lerp(x.b, (i + 0.5) / 4.0), 26.0, 90.0, WHITE, 2.4 * (1.0 - u))
	if on:
		var w := clampf((float(prism.t) - 0.35) / 0.3, 0.0, 1.0)      # a thread of light first
		for i in range(BEAMS):
			var a: float = float(prism.a) + TAU * i / BEAMS
			var e_ := centre + Vector2.from_angle(a) * _beam(a)
			Energy.beam(v, centre + Vector2.from_angle(a) * 20.0, e_, c, tt + i, (0.7 + 5.8 * w) + sin(tt * 40.0) * 0.6 * w, 14.0, "beam", maxf(centre.y, e_.y) + 2.0)
			for j in range(3):
				v.add_light(centre.lerp(e_, (j + 0.6) / 3.2), 20.0, 80.0, GLASS, 1.6 * w)
	if o.is_empty():
		return
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(7, 0, 5) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 24.0, GLASS, 0.5)
	if d.mv in ["bank", "volley"] and not bars.is_empty():
		var m: Vector3 = (o.ha_r as Vector3) + (o.hd as Vector3) * MUZZLE * VOX
		var k := clampf(float(bars[0].t) / float(bars[0].T), 0.0, 1.0)
		Energy.orb(v, Vector2(m.x, m.y), 1.0 + 4.0 * k * k, c, tt, m.z, d.at.y + 6.0)
		v.add_light(Vector2(m.x, m.y), m.z, 20.0 + 50.0 * k, GLASS, 2.0 * k)
