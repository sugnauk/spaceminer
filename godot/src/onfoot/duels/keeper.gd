extends "res://src/onfoot/duels/fighter.gd"
## The Gravekeeper (onfoot/duel.gd): slow, very tall, and never out of reach.
## In one hand a chain with an iron-bound coffin on the end, in the other Last
## Rites, a lever rifle. The coffin goes round, over and along the floor; near
## him you are inside its circle, and then he uses the stock. Steal his bell:
## pull its rope between his swings and his own ghosts turn on him; then he
## guards it, and you lead him off before you ring it; at the end he tears it
## down and swings that instead, and it can be cracked.
## Models: art/voxel/pipeline/boss_keeper.py.

const HP := 9000.0
const HARD := 1.3
const WIDE := 13.0
const BODY := 9.0
const REACH := 92.0
const SPEED := 54.0
const CRACKED := "kneel"

const SPEC := {"n": "vx_keep_", "hip": 2.6, "thigh": 8.6, "shin": 8.6, "ankle": 1.6, "waist": 2.0, "shoulder": Vector3(-0.2, 7.0, 13.4), "arm": 8.6, "fore": 10.8,
	"neck": Vector3(0.8, 0, 15.2), "sock": 5.0, "pad": Vector3(0, 0, 3.5), "fork": 8.0,
	"thick": {"arm": 4.0, "fore": 5.0, "thigh": 4.5, "shin": 4.5}, "long": {"arm": 8.6, "fore": 9.6, "thigh": 8.6, "shin": 8.6}}

const POSES := {
	"rest": {"z": 17.4, "lean": 0.14, "nod": 0.1, "rh": Vector3(1, 10, 18), "hd": Vector3(-0.2, 0.1, -1), "lh": Vector3(7, -9, 18), "gd": Vector3(0.5, -0.2, -0.85), "wide": 4.2, "step": 1.5},
	"bowed": {"z": 17.0, "lean": 0.3, "nod": 0.45, "rh": Vector3(1, 10, 18), "hd": Vector3(-0.2, 0.1, -1), "lh": Vector3(8, -6, 19), "gd": Vector3(0.3, 0.1, -0.95), "wide": 4.0, "step": 1.0},
	"stalk": {"z": 16.4, "lean": 0.3, "turn": 0.15, "nod": -0.05, "rh": Vector3(-5, 11, 18), "hd": Vector3(-0.85, 0.2, -0.45), "lh": Vector3(9, -8, 21), "gd": Vector3(0.95, 0.0, -0.3), "step": 5.0},
	"sw_back": {"z": 15.2, "lean": 0.06, "lh": Vector3(9, -7, 24), "gd": Vector3(0.9, -0.2, 0.2), "wide": 5.6, "step": 5.0},
	"sw_mid": {"z": 13.6, "fwd": 2.0, "lean": 0.34, "lh": Vector3(-2, -12, 21), "gd": Vector3(0.2, -0.9, -0.2), "wide": 6.2, "step": 5.0},
	"sw_end": {"z": 15.0, "lean": 0.18, "lh": Vector3(2, -12, 22), "gd": Vector3(0.6, -0.7, -0.2), "wide": 5.6, "step": 4.0},
	"heave": {"z": 17.0, "lean": -0.18, "nod": -0.15, "rh": Vector3(-2, 7, 42), "hd": Vector3(-0.1, 0, 1), "lh": Vector3(6, -10, 26), "gd": Vector3(0.8, -0.3, 0.3), "wide": 5.2, "step": 5.0},
	"heave_top": {"z": 17.8, "fwd": -2.0, "lean": -0.30, "nod": -0.2, "rh": Vector3(-4, 6, 44), "hd": Vector3(-0.3, 0, 1), "lh": Vector3(8, -11, 28), "gd": Vector3(0.8, -0.4, 0.4), "wide": 5.2, "step": 6.0},
	"cast": {"z": 12.6, "fwd": 5.0, "lean": 0.66, "rh": Vector3(17, 3, 20), "hd": Vector3(0.8, 0, -0.6), "lh": Vector3(-3, -12, 18), "gd": Vector3(-0.2, -0.8, -0.4), "step": 9.0},
	"strain": {"z": 13.0, "fwd": -4.0, "lean": 0.22, "nod": 0.2, "turn": 0.2, "rh": Vector3(11, 5, 19), "hd": Vector3(0.95, 0, -0.35), "lh": Vector3(6, -8, 18), "gd": Vector3(0.5, 0.2, -0.8), "wide": 5.4, "step": 8.0},
	"butt_back": {"z": 16.0, "lean": 0.08, "turn": -0.8, "lh": Vector3(-3, -12, 27), "gd": Vector3(0.6, -0.5, 0.6), "rh": Vector3(3, 10, 19), "hd": Vector3(-0.3, 0.2, -0.9), "step": -4.0},
	"butt_hit": {"z": 14.6, "fwd": 3.0, "lean": 0.42, "turn": 0.6, "lh": Vector3(15, 0, 24), "gd": Vector3(-0.85, -0.3, 0.45), "rh": Vector3(-4, 11, 18), "hd": Vector3(-0.6, 0.2, -0.75), "step": -7.0},
	"aim": {"z": 16.2, "lean": 0.10, "turn": 0.55, "lh": Vector3(9, -4, 31), "gd": Vector3(1, 0, -0.03), "rh": Vector3(-5, 11, 19), "hd": Vector3(-0.6, 0.2, -0.8), "step": -4.0, "wide": 5.0},
	"kick": {"z": 16.4, "fwd": -1.5, "lean": -0.04, "turn": 0.65, "lh": Vector3(6, -5, 34), "gd": Vector3(0.92, 0, 0.4), "rh": Vector3(-5, 11, 19), "hd": Vector3(-0.6, 0.2, -0.8), "step": -4.0, "wide": 5.0},
	"lever": {"z": 16.4, "lean": 0.06, "turn": 0.5, "lh": Vector3(8, -8, 29), "gd": Vector3(0.45, -0.1, 0.9), "rh": Vector3(-5, 11, 19), "hd": Vector3(-0.6, 0.2, -0.8), "step": -4.0, "wide": 5.0},
	"bowl_back": {"z": 13.8, "lean": 0.44, "turn": 0.95, "nod": -0.2, "rh": Vector3(-9, 9, 13), "hd": Vector3(-0.8, 0.2, -0.4), "lh": Vector3(11, -4, 22), "gd": Vector3(0.9, 0, 0), "step": 7.0},
	"bowl_cast": {"z": 11.8, "fwd": 5.0, "lean": 0.78, "turn": -0.4, "nod": -0.3, "rh": Vector3(18, 1, 11), "hd": Vector3(1, 0, -0.1), "lh": Vector3(-5, -11, 18), "gd": Vector3(-0.4, -0.8, 0), "step": 10.0},
	"bowl_pull": {"z": 14.2, "fwd": -5.0, "lean": -0.18, "turn": 0.6, "rh": Vector3(3, 9, 22), "hd": Vector3(0.95, 0, -0.15), "lh": Vector3(9, -3, 22), "gd": Vector3(0.8, 0.2, -0.4), "step": 8.0},
	"toll_up": {"z": 17.8, "lean": -0.18, "nod": -0.3, "lh": Vector3(1, -10, 44), "gd": Vector3(-0.1, 0, 1), "rh": Vector3(2, 12, 20), "hd": Vector3(-0.2, 0.3, -1), "wide": 5.0},
	"toll_down": {"z": 16.0, "lean": 0.22, "nod": 0.1, "lh": Vector3(12, -8, 27), "gd": Vector3(0.9, -0.1, -0.2), "rh": Vector3(2, 12, 18), "hd": Vector3(-0.2, 0.3, -1), "wide": 5.2},
	"call": {"z": 17.6, "lean": -0.14, "nod": -0.25, "rh": Vector3(6, 14, 32), "hd": Vector3(0.3, 0.5, 0.7), "lh": Vector3(6, -14, 32), "gd": Vector3(0.3, -0.5, 0.7), "wide": 5.0},
	"cough": {"z": 12.6, "lean": 0.52, "nod": -0.15, "rh": Vector3(6, 11, 11), "hd": Vector3(0.1, 0.1, -1), "lh": Vector3(9, -9, 13), "gd": Vector3(0.6, -0.3, -0.7), "wide": 5.4, "step": 5.0},
	"kneel": {"z": 8.0, "lean": 0.40, "nod": 0.35, "rh": Vector3(8, 10, 12), "hd": Vector3(0.1, 0.1, -1), "lh": Vector3(9, -7, 19), "gd": Vector3(0.1, 0, -1), "wide": 4.6, "step": 7.0},
	"stun": {"z": 9.0, "lean": 0.2, "side": 0.25, "nod": 0.3, "rh": Vector3(8, 11, 12), "hd": Vector3(0.1, 0.2, -1), "lh": Vector3(8, -8, 18), "gd": Vector3(0.1, 0, -1), "wide": 5.0, "step": 7.0},
	"rage": {"z": 18.0, "lean": -0.26, "nod": -0.35, "rh": Vector3(2, 14, 34), "hd": Vector3(0.1, 0.4, 0.9), "lh": Vector3(2, -14, 34), "gd": Vector3(0.1, -0.4, 0.9), "wide": 5.4, "step": 0.0},
	"knees": {"z": 7.6, "lean": 0.36, "nod": 0.6, "rh": Vector3(9, 10, 9), "hd": Vector3(0.6, 0.6, -0.4), "lh": Vector3(8, -9, 9), "gd": Vector3(0.7, -0.5, -0.4), "step": 5.0},
	"dead": {"z": 3.8, "fwd": -6.0, "lean": 1.45, "nod": 0.05, "side": 0.1, "rh": Vector3(19, 13, 3), "hd": Vector3(0.7, 0.6, 0), "lh": Vector3(17, -11, 3), "gd": Vector3(0.8, -0.6, 0), "step": 3.0},
}

const MOVES := {
	# the coffin comes round behind him, out wide. Roll through it, or be near him
	"swing": {"t": 1.95, "link": 1.58, "cue": "keep_chain", "track": 0.74, "rate": 4.0,
		"keys": [[0.48, "sw_back", "out"], [1.00, "sw_back", ""], [1.20, "sw_mid", "in"], [1.44, "sw_end", "out"], [1.95, "stalk", ""]],
		"hits": [], "do": [[0.98, "whoosh"]]},
	# and back again, quicker
	"back": {"t": 1.80, "link": 1.45, "cue": "keep_creak", "track": 0.60, "rate": 4.0,
		"keys": [[0.40, "sw_back", "out"], [0.86, "sw_back", ""], [1.04, "sw_mid", "in"], [1.28, "sw_end", "out"], [1.80, "stalk", ""]],
		"hits": [], "do": [[0.84, "whoosh"]]},
	# he throws it past you, it bites into the floor, and he comes in along the chain
	"haul": {"t": 2.70, "link": 2.40, "cue": "keep_chain", "track": 0.64, "rate": 4.0,
		"keys": [[0.40, "bowl_back", "out"], [0.88, "bowl_back", ""], [0.98, "bowl_cast", "in"], [1.45, "bowl_cast", ""], [1.62, "strain", "out"], [2.20, "strain", ""], [2.70, "stalk", ""]],
		"hits": [], "do": [[0.92, "hook"], [1.66, "reel"]]},
	# last phase: twice round, and further out each time
	"whirl": {"t": 3.35, "link": 3.10, "cue": "keep_groan", "track": 0.85, "rate": 3.0,
		"keys": [[0.50, "sw_back", "out"], [1.10, "sw_back", ""], [1.34, "sw_mid", ""], [2.74, "sw_mid", ""], [2.96, "sw_end", "out"], [3.35, "stalk", ""]],
		"hits": [], "do": [[1.08, "whoosh"], [1.88, "whoosh"]]},
	# held: over his head, and he keeps it there
	"drop": {"held": 1.36, "t": 1.95, "cue": "keep_groan", "track": 1.05, "rate": 3.4,
		"keys": [[0.42, "heave", "out"], [1.12, "heave_top", ""], [1.32, "cast", "in"], [1.56, "cast", ""], [1.95, "strain", ""]],
		"hits": [], "do": [[0.16, "lift"], [0.96, "fall"]]},
	# quick: the stock, for anyone who thinks it is safe up close
	"butt": {"t": 1.36, "link": 1.05, "cue": "keep_grunt", "track": 0.57, "rate": 6.0,
		"keys": [[0.46, "butt_back", "out"], [0.78, "butt_back", ""], [0.87, "butt_hit", "in"], [1.06, "butt_hit", ""], [1.36, "stalk", ""]],
		"hits": [{"at": 0.84, "to": 0.94, "k": "arc", "r": 50.0, "a": [-1.2, 1.2], "dmg": 34.0, "push": 150.0}], "do": [[0.80, "whiff"]]},
	# three rounds, and the last one he makes you wait for
	"rites": {"t": 3.20, "link": 2.95, "cue": "keep_lever", "track": 0.0, "rate": 4.5,
		"keys": [[0.38, "aim", "out"], [0.90, "aim", ""], [0.96, "kick", "out"], [1.16, "lever", ""], [1.34, "aim", ""], [1.70, "aim", ""], [1.76, "kick", "out"], [1.98, "lever", ""], [2.26, "aim", ""], [2.70, "aim", ""],
			[2.76, "kick", "out"], [3.20, "stalk", ""]],
		"hits": [], "do": [[0.90, "shot"], [1.18, "rack"], [1.70, "shot"], [2.00, "rack"], [2.70, "last"]]},
	# along the floor to the end of its chain, and home again
	"bowl": {"t": 2.45, "link": 2.25, "cue": "keep_rumble", "track": 0.70, "rate": 4.0,
		"keys": [[0.44, "bowl_back", "out"], [0.93, "bowl_back", ""], [1.03, "bowl_cast", "in"], [1.52, "bowl_cast", ""], [1.72, "bowl_pull", "out"], [2.18, "bowl_pull", ""], [2.45, "stalk", ""]],
		"hits": [], "do": [[BOWLED, "bowled"], [YANKED, "yank"]]},
	# the bell: three rings of it, not evenly
	"toll": {"t": 3.4, "link": 3.00, "cue": "keep_sigh", "track": 0.5, "rate": 2.0,
		"keys": [[0.42, "toll_up", "out"], [0.80, "toll_up", ""], [0.90, "toll_down", "in"], [1.22, "toll_up", ""], [1.56, "toll_up", ""], [1.66, "toll_down", "in"], [2.00, "toll_up", ""], [2.50, "toll_up", ""], [2.60, "toll_down", "in"], [3.4, "stalk", ""]],
		"hits": [], "do": [[0.88, "toll"], [1.64, "toll"], [2.58, "toll"]]},
	# he takes the lid off. They come looking for you; they can be shot
	"souls": {"t": 1.8, "link": 1.5, "cue": "keep_sigh", "track": 1.2, "rate": 2.0,
		"keys": [[0.40, "call", "out"], [1.30, "call", ""], [1.8, "stalk", ""]],
		"hits": [], "do": [[0.50, "loose"], [0.72, "loose"], [0.94, "loose"], [1.16, "loose"]]},
	# last phase: three rows of them, out of the dark overhead. Stand in a gap
	"burial": {"t": 3.7, "link": 3.4, "cue": "keep_bell", "track": 0.4, "rate": 2.0,
		"keys": [[0.40, "call", "out"], [0.66, "call", ""], [0.80, "toll_down", "in"], [3.0, "call", ""], [3.7, "stalk", ""]],
		"hits": [], "do": [[0.55, "row"], [1.35, "row"], [2.15, "row"]]},
}

const SEQS := [
	[
		{"k": "round", "moves": ["swing", "back"], "end": "cough", "far": 150.0},
		{"k": "haul", "moves": ["haul"], "end": "lid", "near": 110.0, "reach": true},
		{"k": "over", "moves": ["swing", "drop"], "end": "lid", "far": 150.0},
		{"k": "near", "moves": ["butt", "swing"], "end": "cough", "far": 62.0},
		{"k": "stock", "moves": ["butt", "drop"], "end": "lid", "far": 62.0},
		{"k": "rites", "moves": ["rites"], "end": "cough", "near": 90.0},
		{"k": "bowl", "moves": ["bowl", "back"], "end": "cough", "near": 80.0},
	],
	[
		{"k": "toll", "moves": ["toll"], "end": "cough"},
		{"k": "knell", "moves": ["toll", "bowl"], "end": "lid", "near": 80.0},
		{"k": "souls", "moves": ["souls", "swing", "back"], "end": "cough"},
		{"k": "haul", "moves": ["haul", "butt"], "end": "cough", "near": 110.0, "reach": true},
		{"k": "near", "moves": ["butt", "back", "drop"], "end": "lid", "far": 62.0},
		{"k": "round", "moves": ["swing", "back", "drop"], "end": "lid", "far": 150.0},
		{"k": "rites", "moves": ["rites", "bowl"], "end": "cough", "near": 90.0},
	],
	[
		{"k": "whirl", "moves": ["whirl", "drop"], "end": "lid", "far": 160.0},
		{"k": "burial", "moves": ["burial"], "end": "cough"},
		{"k": "service", "moves": ["souls", "rites"], "end": "cough", "near": 80.0},
		{"k": "haul", "moves": ["haul", "drop"], "end": "lid", "near": 110.0, "reach": true},
		{"k": "near", "moves": ["butt", "whirl"], "end": "cough", "far": 62.0},
		{"k": "bowl", "moves": ["bowl", "swing", "back", "drop"], "end": "lid", "near": 80.0},
	],
]

const OPENS := {
	"lid": {"t": 3.6, "spot": "any", "pose": "strain"},        # it won't come up out of the deck
	"cough": {"t": 3.5, "spot": "front", "pose": "cough"},     # his ribs stand open while he gets his breath
	"kneel": {"t": 4.0, "spot": "any", "pose": "kneel"},      # his own ghosts are in him
	"stagger": {"t": 5.0, "spot": "any", "pose": "kneel"},
}
const GLOWS := {"stagger": ["torso"]}        # what else glows isn't on him: his chain, his rope, his bell
const TARGETS := [
	[{"k": "chain", "hp": 0.07, "own": true, "world": true, "r": 17.0, "size": 17.0}],
	[{"k": "rope", "hp": 0.05, "own": true, "world": true, "lure": true, "r": 10.0}],
	[{"k": "bell", "hp": 0.09, "own": true, "world": true, "r": 26.0, "size": 22.0}],
]
const FALLS := ["coffin", "row"]
const AGAIN := ["I hadn't filled it in yet.", "Lie down this time. Lie down."]
const HINTS := ["Pull the rope of his bell. The ghosts he keeps will turn on him", "He won't let you at the rope now. Lead him well away from it, then ring it", "He swings the bell itself. Shoot it where it glows"]
const BOWLED := 0.99
const YANKED := 1.60
const SHOTS := [0.90, 1.70, 2.70]
const HOOK_R := 32.0
const HOOK_T := 0.42
const HOOK_DMG := 38.0
const REEL_V := 560.0
const REEL_DMG := 44.0
const PULL_R := 26.0             # stand this near the rope
const PULL_T := 1.0              # ... for so long, and it rings
const KEEP := 185.0              # he won't leave it alone nearer than this
const REST_T := 13.0             # s before it can be rung again
const SAY := ["Hear that? It rings for you.", "I dug them all with my own hands. Come and see."]
const SOUL := Color(0.52, 1.0, 0.62)
const GLOOM := [Vector2(-0.32, -0.16), Vector2(0.0, -0.10), Vector2(0.32, -0.16), Vector2(-0.30, 0.32), Vector2(0.0, 0.34), Vector2(0.30, 0.32)]
const LONG := 20.0               # half the coffin
const SLACK := 34.0              # chain he lets out when he walks
const NEAR_R := 48.0             # inside this it goes over your head
const FAR_R := 122.0
const ROUND := {"swing": [1.00, 1.38, -2.5, 1.8, 48.0], "back": [0.86, 1.20, 2.3, -2.0, 44.0], "whirl": [1.10, 2.70, -2.6, 10.6, 44.0]}      # from s, to s, from rad, to rad, dmg
const DROP_R := 42.0
const DROP_DMG := 62.0
const SHOT_DMG := 36.0
const BOWL_V := 640.0
const BOWL_FAR := 270.0
const BOWL_DMG := 46.0
const RING_V := 235.0
const RING_DMG := 34.0
const WISP_V := 84.0
const WISP_DMG := 20.0
const ROW_T := 1.0
const ROW_R := 25.0
const ROW_GAP := 74.0
const ROW_DMG := 42.0

var cof := {"st": "drag", "p": Vector3.ZERO, "x": Vector3(1, 0, 0), "t": 0.0}
var orbit := 0.0                 # where the coffin is round him, rad
var orbit_r := 90.0
var circling := false
var cd := 0.0
var wisps: Array = []            # {p, v, t}
var shots: Array = []
var bell := Vector2.ZERO
var rung := 9.0
var candles: Array = []
var hum := 0.0
var pull := 0.0                  # 0..1: you have hold of the rope
var pull_cd := 0.0
var rope_up := 0.0               # 0 down, 1 drawn up out of reach
var cracked := false
var hinted := -1

func _init(duel):
	super(duel)
	gate = "vx_keep_gate"
	col = Color("#a8f0b8")
	glow_ = SOUL
	stride = 0.30
	hop = 5.0
	for y in [-3.4, 0.0, 3.4]:
		hang("hips", Vector3(-2.8, y, 6.0), Vector3(-1, y * 0.08, 0), 6.6, ["tail", "tail_end"])
	hang("hips", Vector3(1.8, -4.2, 5.6), Vector3(0.15, -1, 0), 6.6, ["tail", "tail_end"])
	hang("hips", Vector3(1.8, 4.2, 5.6), Vector3(0.15, 1, 0), 6.6, ["tail", "tail_end"])
	hang("chest", Vector3(-3.6, 0, 13.6), Vector3(-1, 0, 0), 6.6, ["tail", "tail_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	for f in [Vector2(-0.30, -0.10), Vector2(0.30, -0.10), Vector2(-0.17, 0.22), Vector2(0.17, 0.22), Vector2(-0.40, 0.20), Vector2(0.40, 0.20)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-8, 8), rnd(-6, 6))
		if room_for(p, 60.0):
			block(p, Vector2(26, 50), "vx_keep_rack", "vx_keep_rack_x")
	bell = Vector2(c.x, r.position.y + 16.0)
	stand.append(["vx_keep_bell", bell, 0.0])
	s.solids.append(Rect2(bell - Vector2(38, 9), Vector2(76, 16)))
	for x in range(-2, 3):
		for y in [-0.24, 0.06, 0.36]:
			var p: Vector2 = c + Vector2(r.size.x * 0.085 * x, r.size.y * y)
			if absf(x) != 1:
				decals.append(["vx_keep_slab", p, 0.0])
	for f in [Vector2(-0.13, -0.40), Vector2(0.13, -0.40), Vector2(-0.45, -0.34), Vector2(0.45, -0.34), Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(-0.30, 0.42), Vector2(0.30, 0.42)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 20.0):
			candles.append(p)
	d.yaw = -PI * 0.5
	return bell + Vector2(0, 52)

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0 or d.phase == 0:
		return lc
	return [Color(0.55, 0.9, 0.62), float(lc[1]) * [1.0, 0.7, 0.45][d.phase], lc[2]]

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		_ring_bell(-2.0)

func _ring_bell(db: float):
	sound("keep_bell", db)
	rung = 0.0

func halt():
	super()
	circling = false
	if str(cof.st) != "drag":
		cof.st = "drag"
	cof.t = 0.0

func reset():
	super()
	halt()
	cof.p = Vector3.ZERO
	wisps = []
	shots = []
	pull = 0.0
	pull_cd = 0.0
	cracked = false
	_hung(true)
	s.relight()

func turned(n: int):
	super(n)
	_ring_bell(2.0)
	s.relight()
	wisps = []
	pull = 0.0
	pull_cd = 2.0
	if n == 2:                        # down it comes, and the coffin stays where it lies
		_hung(false)
		cof.p = Vector3(bell.x, bell.y + 26.0, 30.0)
		sound("break_big", 0.0)
		dust(bell + Vector2(0, 12), 30.0, 12)

func _hung(on: bool):
	for x in stand:
		if str(x[0]) in ["vx_keep_bell", "vx_keep_frame"]:
			x[0] = "vx_keep_bell" if on else "vx_keep_frame"

# ---------------------------------------------------------- the bell, and you

func rope_at() -> Vector2:
	return bell + Vector2(52, 14)

func bared(k: String) -> bool:
	match k:
		"chain":                      # while it has all his weight on it
			return ROUND.has(d.mv) and d.mt > 0.30 and circling or d.mv == "drop" and d.mt > 0.3 and d.mt < 1.3 or str(d.opened.get("k", "")) == "lid"
		"rope":
			return pull_cd <= 0.0 and rope_up < 0.2
		"bell":
			return str(cof.st) in ["up", "stuck"] or circling and d.mt < float(ROUND[d.mv][0])
	return false

func spot_of(k: String) -> Vector3:
	match k:
		"rope":
			return Vector3(rope_at().x, rope_at().y, 22.0)
		"bell":
			return (cof.p as Vector3) + Vector3(0, 0, 14.0)
	return super(k) if o.is_empty() else ((o.ha_r as Vector3) + ring_end()) * 0.5

func broke(k: String):
	super(k)
	if k == "chain":
		sound("keep_chain", 2.0, 0.7)
		for i in range(5):
			bit("vx_keep_link", spot_of(k), rnd(60, 130))
	elif k == "bell":
		cracked = true
		_ring_bell(2.0)
		sound("break_big", 0.0, 0.8)

func post() -> Vector2:
	return rope_at() + Vector2(0, 8) if d.phase < 2 and pull_cd <= 0.0 and rope_up < 0.2 and d.at.distance_to(rope_at()) > 120.0 else Vector2.INF

## You have the rope. It takes a moment to get that much iron moving.
func _pull(dt: float):
	pull_cd = maxf(0.0, pull_cd - dt)
	rope_up = move_toward(rope_up, 1.0 if d.phase == 1 and d.at.distance_to(bell) < KEEP or pull_cd > 0.0 else 0.0, dt * 1.6)
	if d.ph != "fight" or d.phase > 1 or pull_cd > 0.0 or rope_up > 0.2 or s.player.p.distance_to(rope_at()) > PULL_R or str(d.opened.get("k", "")) == "stagger":
		pull = maxf(0.0, pull - dt * 1.5)
		return
	var was := pull
	pull += dt / PULL_T
	if int(was * 3.0) != int(pull * 3.0):
		sound("keep_creak", -5.0, 1.2)
	if pull >= 1.0:
		_rung()

func _rung():
	pull = 0.0
	pull_cd = REST_T
	_ring_bell(3.0)
	s.shake = maxf(s.shake, 0.5)
	sound("keep_soul", 0.0)
	for i in range(5):
		wisps.append({"p": Vector2(cof.p.x, cof.p.y), "v": Vector2.from_angle(TAU * i / 5.0) * 150.0, "t": 0.0})
	for w in wisps:
		w.his = true
	if d.phase == 1:
		d.snap(d.aim_of("rope"))

func dust_col() -> Color:
	return Color(0.66, 0.68, 0.60)

func over():
	super()
	wisps = []
	sound("keep_fall", 0.0)
	s.relight()

func fallen():
	sound("keep_slam", -5.0)
	for i in range(5):                # what he kept goes home
		wisps.append({"p": d.at + Vector2(rnd(-12, 12), rnd(-8, 8)), "v": Vector2(rnd(-20, 20), 0), "t": -0.1 * i, "free": true})

func opening(k: String):
	super(k)
	circling = false
	if k == "cough" or k == "kneel":
		sound("keep_cough", 0.0)
		kick({"lean": 1.6})
		if str(cof.st) != "drag":
			cof.st = "drag"
	else:
		cof.st = "stuck"
		sound("keep_chain", -2.0)

func closed(k: String):
	super(k)
	if k == "lid":
		sound("keep_creak", -3.0)
		kick({"lean": -1.6, "z": 16.0})
	cof.st = "drag"

func begin(n: String):
	super(n)
	cd = 0.0
	if str(cof.st) in ["stuck", "fly"]:
		cof.st = "drag"

func torso() -> String:
	return "torso_1" if str(d.opened.get("k", "")) in ["cough", "kneel", "stagger"] or gone >= 0.0 else "torso_0"

func spots() -> Array:
	return [] if o.is_empty() else [Body.on_chest(o, Vector3(3, 0, 7.6))]

# ------------------------------------------------------------------ his blows

func event(n: String):
	match n:
		"whoosh":
			sound("keep_swing", 0.0)
		"whiff":
			sound("keep_swing", -6.0, 1.4)
		"lift":
			cof.st = "up"
			cof.t = 0.0
			cof.from = cof.p
			sound("keep_chain", -3.0)
		"fall":
			var y: Vector2 = lead(0.22) - d.at
			var to: Vector2 = d.at + y.limit_length(FAR_R + 24.0)
			d.yaw = y.angle()
			mark(to, DROP_R, 0.40, DROP_DMG, "coffin", 120.0)
			cof.st = "drop"
			cof.t = 0.0
			cof.from = cof.p
			cof.to = to
		"shot", "last":
			_shoot(n == "last")
		"rack":
			sound("keep_lever", -4.0)
		"bowled":
			sound("keep_swing", 0.0, 0.85)
			sound("keep_rumble", -2.0)
			cof.st = "fly"
			run = {"a": d.yaw, "x": 24.0, "back": false, "hit": false, "far": BOWL_FAR}
		"hook":
			sound("keep_swing", 0.0, 0.85)
			var y: Vector2 = lead(0.3) - d.at
			var to: Vector2 = clear(d.at + y.normalized() * clampf(y.length() + 10.0, 60.0, 460.0))
			mark(to, HOOK_R, HOOK_T, HOOK_DMG, "coffin", 90.0)
			cof.st = "drop"
			cof.t = 0.0
			cof.from = cof.p
			cof.to = to
		"reel":
			sound("keep_chain", 2.0)
			sound("keep_groan", -2.0, 1.2)
			var c := Vector2(cof.p.x, cof.p.y)
			var y: Vector2 = c - d.at
			var to: Vector2 = clear(c - y.normalized() * minf(36.0, y.length()))
			var T := clampf(d.at.distance_to(to) / REEL_V, 0.25, 0.75)
			leap(to, T, 4.0)
			mark(to, 46.0, T, REEL_DMG, "reel", 130.0)
			d.mt = minf(d.mt, 2.45 - T)
		"yank":
			sound("keep_chain", 0.0)
			if run.has("x"):
				run.back = true
				run.hit = false
		"toll":
			_ring_bell(0.0)
			s.shake = maxf(s.shake, 0.4)
			ring(bell + Vector2(0, 10), RING_V, 460.0, RING_DMG)
			kick({"lean": 0.8, "z": -10.0})
		"loose":
			sound("keep_soul", -4.0)
			var a: float = d.yaw + PI + rnd(-1.4, 1.4)
			wisps.append({"p": Vector2(cof.p.x, cof.p.y), "v": Vector2.from_angle(a) * 120.0, "t": 0.0})
			if d.phase >= 2:
				wisps.append({"p": Vector2(cof.p.x, cof.p.y), "v": Vector2.from_angle(a + 0.9) * 120.0, "t": 0.0})
		"row":
			sound("keep_creak", -2.0)
			var mid: Vector2 = lead(0.35)
			var way: Vector2 = Vector2.from_angle(d.yaw + PI * 0.5 + rnd(-0.35, 0.35))
			var shift: float = rnd(-0.18, 0.18) * ROW_GAP
			for i in range(-3, 4):
				var p: Vector2 = mid + way * (ROW_GAP * i + shift)
				if (d.box as Rect2).grow(-14.0).has_point(p):
					mark(p, ROW_R, ROW_T, ROW_DMG, "row", 70.0)
					marks[-1].a = way.angle() + PI * 0.5

func _shoot(last: bool):
	sound("keep_shot", 0.0)
	kick({"lean": -1.2})
	s.shake = maxf(s.shake, 0.3)
	var l := reach_of(d.at, d.yaw, 640.0)
	var bl := struck(d.at, d.yaw, 640.0)
	shots.append({"a": d.at + fwd() * 46.0, "b": d.at + fwd() * maxf(50.0, l), "t": 0.0})
	line_hit(d.at, d.yaw, l, 7.0, SHOT_DMG, 70.0)
	s.acts.chips(d.at + fwd() * l, -fwd(), 4, 20.0, "vx_act_stone", 1.2)
	if last and not bl.is_empty():
		smash(bl)

func landed_on(m: Dictionary):
	match str(m.k):
		"coffin":
			sound("keep_slam", 0.0)
			s.shake = maxf(s.shake, 0.9)
			dust(m.p, 24.0, 14)
			dust(m.p, 40.0, 10, false)
			smash_near(m.p, 26.0)
			cof.st = "stuck"
			if d.phase == 2:                   # it is still a bell
				_ring_bell(0.0)
				if not cracked:
					ring(m.p, RING_V, 230.0, RING_DMG * 0.75)
		"reel":
			sound("keep_slam", -4.0, 1.2)
			s.shake = maxf(s.shake, 0.5)
			dust(m.p, 30.0, 12)
			kick({"z": -24.0})
		"row":
			sound("keep_slam", -8.0, 1.25)
			s.shake = maxf(s.shake, 0.4)
			dust(m.p, 14.0, 6)
			for i in range(3):
				bit("vx_act_stone", Vector3(m.p.x, m.p.y, 6.0), rnd(40, 90))
			smash_near(m.p, 10.0)

func tick(n: String, mt: float, dt: float) -> bool:
	cd = maxf(0.0, cd - dt)
	if ROUND.has(n):
		_circle(n, mt, dt)
	elif n == "rites":
		var hold_: bool = mt > float(SHOTS[2]) - 0.25 or SHOTS.any(func(k): return mt > float(k) - 0.25 and mt < float(k) + 0.08)
		if not hold_:
			d.turn_to(d.to_you().angle(), 4.5, dt)
	elif n == "bowl" and run.has("x"):
		_bowl(dt)
	return false

func _circle(n: String, mt: float, dt: float):
	var R: Array = ROUND[n]
	var out := lerpf(74.0, 96.0, clampf((mt - float(R[0])) / (float(R[1]) - float(R[0])), 0.0, 1.0)) if n == "whirl" else 88.0
	orbit_r = move_toward(orbit_r, out, dt * 260.0)
	if mt < float(R[0]):                       # it leaves the floor behind him
		if not circling and mt > 0.14:
			circling = true
			cof.st = "swing"
			cof.t = 0.0
			cof.from = cof.p
			orbit_r = 60.0
		orbit = d.yaw + float(R[2])
		return
	if run.is_empty():
		run = {"a": d.yaw}
	if mt > float(R[1]):
		if circling:
			circling = false
			cof.st = "drag"
			sound("keep_slam", -9.0, 1.2)
			dust(Vector2(cof.p.x, cof.p.y), 14.0, 6)
			s.shake = maxf(s.shake, 0.3)
		return
	var was := orbit
	orbit = float(run.a) + lerpf(float(R[2]), float(R[3]), (mt - float(R[0])) / (float(R[1]) - float(R[0])))
	var turn := orbit - was
	for bl in blocks:
		var y: Vector2 = (bl.p as Vector2) - d.at
		if bl.up and y.length() < orbit_r + 26.0 and y.length() > NEAR_R and _between(was, turn, y.angle()):
			smash(bl, -4.0)
	if fmod(float(s.t), 0.05) < dt:
		s.acts.smoke(d.at + Vector2.from_angle(orbit) * orbit_r, 6.0, 0.6, true)
	if cd <= 0.0 and d.ph == "fight":
		var y: Vector2 = d.to_you()
		if y.length() > NEAR_R and y.length() < _far_r() and _between(was, turn, y.angle()):
			cd = 0.4
			d.strike(float(R[4]), 90.0, d.at)
		for a in s.allies:
			var z: Vector2 = (a.p as Vector2) - d.at
			if not a.down and z.length() > NEAR_R and z.length() < _far_r() and _between(was, turn, z.angle()):
				s.hurt_ally(a, d.bite(float(R[4])), d.at)

func _far_r() -> float:
	return orbit_r + 32.0

## Did it pass angle x on its way from a by turn?
static func _between(a: float, turn: float, x: float) -> bool:
	var g := angle_difference(a, x)
	return (g >= -0.12 and g <= turn + 0.12) if turn >= 0.0 else (g <= 0.12 and g >= turn - 0.12)

func _bowl(dt: float):
	var f := Vector2.from_angle(float(run.a))
	if not run.back:
		var left := minf(BOWL_V * dt, float(run.far) - float(run.x))
		while left > 0.0:
			var c: Vector2 = d.at + f * (float(run.x) + LONG)
			if not s.floor_at(c + f * 8.0):
				run.far = run.x
				sound("keep_slam", -4.0)
				s.shake = maxf(s.shake, 0.5)
				dust(c, 14.0)
				break
			var bl := {}
			for q_ in blocks:
				if q_.up and Rect2(q_.r).grow(5.0).has_point(c):
					bl = q_
			if not bl.is_empty():
				smash(bl)
				run.far = run.x
				break
			run.x = float(run.x) + minf(8.0, left)
			left -= 8.0
			_run_over(f)
	else:
		run.x = float(run.x) - BOWL_V * 1.1 * dt
		_run_over(f)
		if float(run.x) < 22.0:
			run = {}
			cof.st = "drag"
			return
	if absf(float(run.x) - float(run.far)) > 6.0 and fmod(float(s.t), 0.04) < dt:
		s.acts.smoke(d.at + f * float(run.x), 4.0, 0.7, true)
	cof.p = Vector3(d.at.x + f.x * float(run.x), d.at.y + f.y * float(run.x), 0.0)
	cof.x = Vector3(f.x, f.y, 0)

func _run_over(f: Vector2):
	if run.hit:
		return
	var y: Vector2 = s.player.p - (d.at + f * float(run.x))
	if absf(y.dot(f)) < LONG + 4.0 and absf(y.dot(f.orthogonal())) < 15.0:
		run.hit = true
		d.strike(BOWL_DMG, 80.0, d.at + f * float(run.x))

func due(p: Vector2) -> float:
	var t := super(p)
	var y: Vector2 = p - d.at
	if ROUND.has(d.mv):
		var R: Array = ROUND[d.mv]
		if d.mt < float(R[1]) and cd <= 0.0 and y.length() > NEAR_R and y.length() < 126.0:
			var w := (float(R[3]) - float(R[2])) / (float(R[1]) - float(R[0]))
			var a: float = (orbit if d.mt >= float(R[0]) else d.yaw + float(R[2]))
			var g := fposmod((y.angle() - a) * signf(w), TAU)
			var at := maxf(0.0, float(R[0]) - d.mt) + maxf(0.0, g - 0.12) / absf(w)
			if d.mt + at < float(R[1]):
				t = minf(t, at)
	elif d.mv == "rites":
		for k in SHOTS:
			if d.mt < k and k - d.mt < 0.5 and in_line(p, d.at, d.yaw, reach_of(d.at, d.yaw, 640.0), 10.0):
				t = minf(t, k - d.mt)
	elif d.mv == "bowl" and d.mt < 2.16:
		var a: float = float(run.get("a", d.yaw))
		if in_line(p, d.at, a, BOWL_FAR + LONG, 15.0):
			if d.mt < BOWLED:
				t = minf(t, BOWLED - d.mt + maxf(0.0, y.length() - 48.0) / BOWL_V)
			elif run.has("x") and not run.hit:
				var gap := maxf(0.0, absf(y.length() - float(run.x)) - LONG)
				t = minf(t, gap / BOWL_V + (0.0 if run.back or y.length() > float(run.x) else maxf(0.0, YANKED - d.mt)))
	for w in wisps:
		if not w.has("free") and not w.has("his") and p.distance_to(w.p) < 60.0:
			t = minf(t, maxf(0.0, p.distance_to(w.p) - 12.0) / WISP_V)
	return t

# --------------------------------------------------------------- every frame

func step(dt: float):
	super(dt)
	rung += dt
	_pull(dt)
	if d.ph == "fight" and hinted < d.phase and d.pt > 1.0:
		hinted = d.phase
		d.g.notify(HINTS[d.phase], Color("#8fe07a"))
	for x in shots:
		x.t = float(x.t) + dt
	shots = shots.filter(func(x): return float(x.t) < 0.3)
	for w in wisps:
		w.t = float(w.t) + dt
		if w.has("free"):
			w.p = (w.p as Vector2) + (w.v as Vector2) * maxf(0.0, dt)
			continue
		if w.has("his"):                 # home, and not gently
			var h: Vector2 = d.at - (w.p as Vector2)
			w.v = (w.v as Vector2).lerp(h.normalized() * 260.0, minf(1.0, dt * (1.5 + 3.0 * float(w.t))))
			w.p = (w.p as Vector2) + (w.v as Vector2) * dt
			if h.length() < 16.0 and float(w.t) > 0.2 or float(w.t) > 3.0:
				w.t = 99.0
				s.acts.glitter(w.p, "spark", 7, 24.0)
				sound("keep_soul", -4.0, 0.8)
				if d.ph == "fight" and not str(d.opened.get("k", "")) in ["kneel", "stagger"]:
					d.open_up("kneel")
			continue
		var y: Vector2 = s.player.p - (w.p as Vector2)
		var k := clampf(float(w.t) / 0.7, 0.0, 1.0)
		var v: Vector2 = w.v
		var want: Vector2 = y.normalized().rotated(0.5 * sin(float(w.t) * 3.0 + (w.v as Vector2).x * 0.01)) * WISP_V * (1.0 + 0.1 * d.phase)
		w.v = v.lerp(want, minf(1.0, dt * (0.4 + 2.6 * k)))
		w.p = (w.p as Vector2) + (w.v as Vector2) * dt
		if d.ph != "fight":
			w.t = 99.0
		elif k >= 1.0 and y.length() < 11.0:
			w.t = 99.0
			d.strike(WISP_DMG, 20.0, w.p)
			s.acts.glitter(w.p, "spark", 5, 14.0)
		else:
			for b in s.bullets:
				if b.player and Geometry2D.get_closest_point_to_segment(w.p, b.p, (b.p as Vector2) + (b.v as Vector2) * dt).distance_to(w.p) < 12.0:
					w.t = 99.0
					b.life = -1.0
					sound("keep_soul", -8.0, 1.5)
					s.acts.glitter(w.p, "spark", 7, 14.0)
					break
	wisps = wisps.filter(func(w): return float(w.t) < (2.4 if w.has("free") else 7.0))

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, -PI * 0.5, minf(1.0, dt * 3.0))
	show_("bowed")
	hum -= dt
	if hum <= 0.0:
		hum = 6.5
		var far: float = s.player.p.distance_to(d.at)
		if far < 520.0:
			_ring_bell(-9.0 - far * 0.025)

## His hand goes where the weight on the chain pulls it.
func shape(qq: Dictionary):
	if not circling:
		return
	var a := orbit - float(d.yaw)
	var k := clampf(d.mt / 0.4, 0.0, 1.0)
	var way := Vector3(cos(a), sin(a), 0)
	qq.rh = (qq.rh as Vector3).lerp(Vector3(way.x * 12.0, way.y * 12.0 + 3.0, 25.0), k)
	qq.hd = (way + Vector3(0, 0, -0.12)).normalized()
	qq.turn = wrapf(a, -PI, PI) * (1.0 if d.mv == "whirl" else 0.55) * k
	qq.side = float(qq.side) + 0.12 * sin(a)

func ring_end() -> Vector3:
	return (cof.p as Vector3) - (cof.x as Vector3) * (LONG if d.phase < 2 else 20.0) + Vector3(0, 0, 7.0 if d.phase < 2 else 14.0)

func posed(dt: float):
	var hand: Vector3 = o.ha_r
	cof.t = float(cof.t) + dt
	if (cof.p as Vector3) == Vector3.ZERO or (cof.p as Vector3).distance_to(Vector3(d.at.x, d.at.y, 0)) > 420.0:
		var b: Vector2 = d.at - fwd() * 44.0 + fwd().orthogonal() * 14.0
		cof.p = Vector3(b.x, b.y, 0)
		cof.x = Vector3(-fwd().x, -fwd().y, 0)
	match str(cof.st):
		"swing":
			var f := Vector2.from_angle(orbit)
			var to := Vector3(d.at.x + f.x * orbit_r, d.at.y + f.y * orbit_r, 15.0)
			var k := clampf(float(cof.t) / 0.32, 0.0, 1.0)
			cof.p = (cof.from as Vector3).lerp(to, k * k * (3.0 - 2.0 * k))
			cof.x = ((cof.x as Vector3).lerp(Vector3(f.x, f.y, -0.16), k)).normalized()
		"up":
			var k := clampf(float(cof.t) / 0.42, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			var to := Vector3(d.at.x, d.at.y, 78.0 + 2.0 * sin(float(s.t) * 5.0)) - Vector3(fwd().x, fwd().y, 0) * 8.0
			cof.p = (cof.from as Vector3).lerp(to, k)
			cof.x = ((cof.x as Vector3).lerp(Vector3(-fwd().x, -fwd().y, 0.25), k)).normalized()
		"drop":
			var k := clampf(float(cof.t) / (0.40 if d.mv != "haul" else HOOK_T), 0.0, 1.0)
			var to := Vector3(cof.to.x, cof.to.y, 0)
			cof.p = (cof.from as Vector3).lerp(to, k) + Vector3(0, 0, sin(k * PI) * 26.0)
			cof.x = ((cof.x as Vector3).lerp(Vector3(fwd().x, fwd().y, -0.5), k)).normalized()
		"stuck":
			var f := Vector2(cof.x.x, cof.x.y).normalized()
			cof.x = Vector3(f.x, f.y, -0.20).normalized()
			cof.p.z = 5.0 + (1.2 * absf(sin(float(s.t) * 9.0)) if str(d.opened.get("k", "")) == "lid" else 0.0)
		"drag":
			var h := Vector2(hand.x, hand.y)
			var c := Vector2(cof.p.x, cof.p.y)
			var f := Vector2(cof.x.x, cof.x.y)
			f = f.normalized() if f.length() > 0.1 else -fwd()
			var r := c - f * LONG
			var y := r - h
			if y.length() > SLACK:
				r = r.move_toward(h + y.normalized() * SLACK, 560.0 * maxf(dt, 0.001))
			var g := (c - r).normalized() if c.distance_to(r) > 1.0 else f
			c = r + g * LONG
			var off_ := c - (d.at as Vector2)                 # not under his own feet
			if off_.length() < 26.0:
				c = d.at + (off_.normalized() if off_.length() > 1.0 else -fwd()) * 26.0
			cof.x = Vector3(g.x, g.y, 0)
			cof.p = Vector3(c.x, c.y, maxf(0.0, float(cof.p.z) - 190.0 * dt))

func parts() -> Array:
	return [["vx_keep_gun", o.ha_l, Limbs.aim(o.gd, (o.way as Basis).x if absf((o.gd as Vector3).z) > 0.8 else Vector3(0, 0, 1)), Vector3(0, 0, 4.0), 0.4, (o.ha_l as Vector3) + (o.gd as Vector3) * 6.0 * VOX]]

func draw_more(v):
	var tt := float(s.t)
	var c: Color = v.energy(SOUL, -0.1)
	for i in range(candles.size()):
		var p: Vector2 = candles[i]
		v.put("vx_keep_candles_1", p, i * 1.3, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		v.add_light(p, 24.0, 120.0, SOUL if d.phase > 0 and gone < 0.0 else Color(1.0, 0.78, 0.5), (1.25 if d.phase < 2 else 0.9) + 0.12 * sin(tt * 8.0 + i * 1.9))
	for f in GLOOM:                              # a little light from high up, so the floor reads
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * f, 90.0, 230.0, Color(1.0, 0.86, 0.66) if d.phase == 0 or gone >= 0.0 else Color(0.56, 0.95, 0.68), 0.85 if d.phase < 2 else 0.6)
	if d.phase < 2:                              # the rope, and whether you can have it
		var rp := rope_at()
		var k: float = d.glow("rope") if d.phase == 1 else (0.0 if pull_cd > 0.0 or d.ph != "fight" else 0.30 + 0.10 * sin(tt * 4.0))
		v.put_limb("vx_keep_rope", Vector3(rp.x, rp.y, 52.0 * rope_up - 10.0 * pull), Basis(Vector3(0, 0, 1), 0.0), Vector3.ZERO, 1.0, 0.0, rp.y + 1.0, -INF, INF, 0.0, [], [], k)
		if k > 0.0:
			v.add_light(rp, 24.0, 60.0, d.GOLD, 0.9 * k)
	if rung < 1.6:
		v.add_light(bell + Vector2(0, 14), 40.0, 210.0, SOUL, 2.6 * (1.0 - rung / 1.6))
	for m in marks:
		if str(m.k) == "row":
			var u := float(m.t) / float(m.T)
			var way := Basis(Vector3(0, 0, 1), float(m.get("a", 0.0))) * Basis(Vector3(0, 1, 0), 0.25 * (1.0 - u))
			if u > 0.45:
				v.put_limb("vx_keep_coffin", Vector3(m.p.x, m.p.y, 210.0 * (1.0 - pow((u - 0.45) / 0.55, 2.0))), way, Vector3.ZERO, 0.85, 0.0, (m.p as Vector2).y + 1.0)
			v.add_light(m.p, 10.0, 50.0, SOUL, 0.9 * u)
	for x in shots:
		var u: float = float(x.t) / 0.3
		Energy.beam(v, x.a, x.b, c, tt, 3.4 * (1.0 - u), 40.0, "beam", maxf((x.a as Vector2).y, (x.b as Vector2).y) + 2.0)
		Energy.impact(v, x.b, 12.0, 0.0, u, c, 26.0)
		v.add_light(x.a, 44.0, 120.0, SOUL, 3.4 * (1.0 - u))
	for w in wisps:
		if float(w.t) < 0.0:
			continue
		var up := 16.0 + 3.0 * sin(tt * 5.0 + (w.p as Vector2).x * 0.05) + (50.0 * float(w.t) if w.has("free") else 0.0)
		var a: float = (w.v as Vector2).angle() if not w.has("free") else PI * 0.5
		v.put_limb("vx_keep_soul", Vector3(w.p.x, w.p.y, up), Basis(Vector3(0, 0, 1), a), Vector3(0, 0, 4), 1.0, 0.0, (w.p as Vector2).y)
		v.add_light(w.p, up, 56.0, SOUL, 1.4)
	if o.is_empty():
		return
	if d.mv == "rites":                          # the round in the chamber, just before it goes
		for k in SHOTS:
			if d.mt < float(k) and float(k) - d.mt < 0.24:
				var m: Vector3 = (o.ha_l as Vector3) + (o.gd as Vector3) * 24.0 * VOX
				Energy.orb(v, Vector2(m.x, m.y), 1.5 + 11.0 * (0.24 - (float(k) - d.mt)), c, tt, m.z + 4.0, d.at.y + 8.0)
				v.add_light(Vector2(m.x, m.y), m.z, 100.0, SOUL, 2.6)
	# the coffin, and the chain to it
	var cp: Vector3 = cof.p
	var open_: bool = str(d.opened.get("k", "")) == "lid" or d.mv == "souls" and d.mt > 0.4
	var way := Limbs.aim(cof.x)
	if str(cof.st) == "swing":
		way = way * Basis(Vector3(1, 0, 0), 0.35 * sin(tt * 6.0))
	var near := cp.y + (3.0 if cp.y > d.at.y else -3.0)
	if d.phase == 2:                             # ... or the bell, its crown to his hand
		open_ = false
		v.put_limb("vx_keep_bob_%d" % int(cracked), cp + Vector3(0, 0, 14.0), way * Basis(Vector3(0, 1, 0), -PI * 0.5), Vector3(0, 0, 13.0), 1.0, 0.0, near, 0.0, INF, 0.0, [], [], d.glow("bell"))
	else:
		v.put_limb("vx_keep_coffin_open" if open_ else "vx_keep_coffin", cp, way, Vector3(0, 0, 0), 1.0, 0.0, near, 0.0)
	if open_:
		var sd := Vector3(-(cof.x as Vector3).y, (cof.x as Vector3).x, 0)
		var lp := Vector3(cp.x, cp.y, 0) + sd * 17.0
		v.put_limb("vx_keep_lid", lp, Limbs.aim(Vector3(cof.x.x, cof.x.y, 0).normalized()) * Basis(Vector3(1, 0, 0), 0.5), Vector3.ZERO, 1.0, 0.0, lp.y - 2.0, 0.0)
		v.add_light(Vector2(cp.x, cp.y), 24.0, 100.0, SOUL, 1.9 + 0.3 * sin(tt * 11.0))
	else:
		v.add_light(Vector2(cp.x, cp.y), cp.z + 12.0, 44.0, SOUL, 0.6)
	var a: Vector3 = o.ha_r
	var b := ring_end()
	var n := clampi(int(a.distance_to(b) / 8.0), 3, 16)
	var sag := 0.0 if str(cof.st) in ["swing", "fly", "drop"] or str(d.opened.get("k", "")) == "lid" or d.mv == "haul" else clampf((SLACK + 26.0 - a.distance_to(b)) * 0.4, 2.0, 16.0)
	var was := a
	var lit: float = d.glow("chain")
	if d.phase == 0 and str(d.opened.get("k", "")) == "stagger":      # it lies in pieces
		n = 0
	for i in range(1, n + 1):
		var u := float(i) / n
		var p := a.lerp(b, u) - Vector3(0, 0, sag * sin(u * PI))
		p.z = maxf(p.z, 1.5)
		if p.distance_to(was) > 0.5:
			v.put_limb("vx_keep_link", (p + was) * 0.5, Limbs.aim((p - was).normalized()) * Basis(Vector3(1, 0, 0), PI * 0.5 * (i % 2)), Vector3(0, 0, 2.0), 1.35, 0.0, lerpf(d.at.y + 1.0, near, u), 0.0, INF, 0.0, [], [], lit)
		was = p
	var ribs := Body.on_chest(o, Vector3(2, 0, 7.4))
	var bare_: bool = torso() == "torso_1"
	if gone < 2.0:
		v.add_light(Vector2(ribs.x, ribs.y), ribs.z, 70.0 if bare_ else 36.0, SOUL, 2.0 if bare_ else 0.7)

## How far the rope has come.
func draw_marks(ci: CanvasItem, _tan_v: float):
	if pull > 0.02:
		var pts := PackedVector2Array()
		for i in range(int(32.0 * pull) + 2):
			pts.append(rope_at() + Vector2.from_angle(-PI * 0.5 + TAU * i / 32.0) * 22.0)
		ci.draw_polyline(pts, Color(0.86, 0.95, 1.0, 0.8), 2.4)
