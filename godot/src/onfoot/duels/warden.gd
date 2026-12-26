extends "res://src/onfoot/duels/fighter.gd"
## The Brood Warden (onfoot/duel.gd): a Vharr grown to nurse, in the cradle
## behind the hatchery. A claw as long as a man on one arm, and on the other
## Lullaby, the maw that hums the brood to sleep. Let the eggs sleep: whatever
## hits one, its arm or your gun, lets out what is in it. Later it sings another
## song that wakes them one by one, and a shot down its throat stops it. In the
## end only the young that got out are with it, and it won't swing near an egg
## that still sleeps.
## Fought in the war base. Models: art/voxel/pipeline/boss_warden.py.

const HP := 11500.0
const HARD := 1.45
const WIDE := 17.0
const BODY := 11.0
const REACH := 86.0
const SPEED := 60.0
const CRACKED := "reel"

const SPEC := {"n": "vx_hw_", "hip": 3.2, "thigh": 9.6, "shin": 9.6, "ankle": 1.7, "waist": 2.4, "shoulder": Vector3(0, 7.8, 13.0), "arm": 9.0, "fore": 11.6,
	"neck": Vector3(2.4, 0, 15.2), "sock": 5.6, "pad": Vector3(0, -0.8, 5.4), "fork": -5.0,
	"thick": {"arm": 5.0, "fore": 5.5, "thigh": 5.5, "shin": 5.5}, "long": {"arm": 9.0, "fore": 9.8, "thigh": 9.6, "shin": 9.6}}
const TIP := 21.0
const THROAT := 15.0             # from its wrist to the back of the maw

const POSES := {
	"rest": {"z": 18.4, "lean": 0.18, "nod": 0.12, "rh": Vector3(13, 9, 21), "hd": Vector3(0.75, -0.35, -0.55), "lh": Vector3(9, -12, 17), "gd": Vector3(0.6, 0.2, -0.75), "wide": 6.0, "step": 2.0},
	"stalk": {"z": 16.8, "lean": 0.32, "nod": -0.02, "rh": Vector3(12, 12, 21), "hd": Vector3(0.95, -0.05, -0.12), "lh": Vector3(11, -13, 20), "gd": Vector3(0.85, 0.15, -0.35), "wide": 6.8, "step": 4.5},
	"tend": {"z": 16.0, "lean": 0.46, "nod": 0.30, "rh": Vector3(14, 8, 18), "hd": Vector3(0.6, -0.4, -0.65), "lh": Vector3(15, -7, 17), "gd": Vector3(0.7, 0.3, -0.6), "wide": 6.0, "step": 3.0},
	"swat_back": {"z": 16.2, "lean": 0.16, "turn": -0.90, "rh": Vector3(11, 10, 21), "hd": Vector3(0.8, 0.2, -0.3), "lh": Vector3(-9, -14, 31), "gd": Vector3(-0.4, -0.7, 0.55), "wide": 7.0, "step": -5.0},
	"swat_hit": {"z": 14.6, "fwd": 4.0, "lean": 0.46, "turn": 0.15, "rh": Vector3(-4, 14, 22), "hd": Vector3(-0.2, 0.9, -0.2), "lh": Vector3(18, -3, 19), "gd": Vector3(0.97, 0.1, -0.2), "wide": 7.2, "step": -9.0},
	"swat_thru": {"z": 15.0, "fwd": 3.0, "lean": 0.38, "turn": 0.90, "rh": Vector3(-7, 12, 24), "hd": Vector3(-0.5, 0.8, 0.0), "lh": Vector3(9, 9, 17), "gd": Vector3(0.0, 0.97, -0.2), "wide": 7.2, "step": -7.0},
	"haul_back": {"z": 15.4, "lean": 0.12, "turn": 1.05, "rh": Vector3(-7, 12, 24), "hd": Vector3(-0.5, 0.8, 0.0), "lh": Vector3(4, 9, 27), "gd": Vector3(-0.3, 0.9, 0.35), "wide": 7.2, "step": 5.0},
	"haul_hit": {"z": 14.4, "fwd": 4.0, "lean": 0.42, "turn": -0.05, "rh": Vector3(4, 15, 20), "hd": Vector3(0.3, 0.9, -0.2), "lh": Vector3(18, -6, 20), "gd": Vector3(0.97, -0.15, -0.1), "wide": 7.4, "step": 9.0},
	"haul_thru": {"z": 15.2, "fwd": 2.0, "lean": 0.24, "turn": -0.95, "rh": Vector3(11, 9, 20), "hd": Vector3(0.8, 0.2, -0.3), "lh": Vector3(-4, -17, 24), "gd": Vector3(-0.3, -0.92, 0.15), "wide": 7.2, "step": 6.0},
	"high": {"z": 18.6, "fwd": -1.0, "lean": -0.10, "nod": 0.10, "rh": Vector3(4, 10, 45), "hd": Vector3(0.1, 0.1, 0.98), "lh": Vector3(4, -10, 46), "gd": Vector3(0.1, -0.1, 0.98), "wide": 7.0, "step": 5.0},
	"high_top": {"z": 19.4, "fwd": -4.0, "lean": -0.28, "nod": 0.12, "rh": Vector3(-4, 10, 46), "hd": Vector3(-0.5, 0.1, 0.85), "lh": Vector3(-4, -10, 47), "gd": Vector3(-0.5, -0.1, 0.85), "wide": 7.0, "step": 7.0},
	"crush": {"z": 11.8, "fwd": 7.0, "lean": 0.78, "rh": Vector3(18, 7, 11), "hd": Vector3(0.65, 0, -0.75), "lh": Vector3(19, -7, 10), "gd": Vector3(0.75, 0, -0.65), "wide": 8.0, "step": 10.0},
	"stuck": {"z": 12.4, "fwd": 5.0, "lean": 0.62, "nod": -0.05, "rh": Vector3(12, 12, 16), "hd": Vector3(0.7, 0.3, -0.5), "lh": Vector3(18, -6, 11), "gd": Vector3(0.7, 0, -0.7), "wide": 8.2, "step": 8.0, "open": 1.0},
	"sing": {"z": 17.4, "lean": 0.02, "nod": -0.15, "rh": Vector3(14, 4, 31), "hd": Vector3(0.85, -0.1, 0.45), "lh": Vector3(12, -7, 27), "gd": Vector3(0.3, 0.85, 0.3), "wide": 7.4, "step": 2.0},
	"beat": {"z": 14.8, "fwd": 1.0, "lean": 0.26, "nod": 0.10, "rh": Vector3(15, 4, 25), "hd": Vector3(0.93, -0.05, -0.1), "lh": Vector3(12, -9, 22), "gd": Vector3(0.4, 0.8, 0.0), "wide": 7.8, "step": 3.0},
	"bite_back": {"z": 14.6, "fwd": -4.0, "lean": 0.18, "turn": 0.85, "rh": Vector3(-7, 13, 24), "hd": Vector3(0.95, -0.15, 0.05), "lh": Vector3(15, -7, 25), "gd": Vector3(0.95, 0.0, 0.1), "wide": 6.6, "step": -8.0},
	"bite": {"z": 13.2, "fwd": 7.0, "lean": 0.64, "turn": -0.45, "nod": -0.25, "rh": Vector3(21, 4, 21), "hd": Vector3(1, 0, -0.06), "lh": Vector3(-8, -14, 24), "gd": Vector3(-0.7, -0.5, 0.2), "wide": 6.2, "step": -12.0},
	"spit": {"z": 15.8, "lean": 0.04, "turn": -0.35, "look": 0.3, "rh": Vector3(13, 6, 33), "hd": Vector3(0.7, 0, 0.7), "lh": Vector3(3, -13, 21), "gd": Vector3(0.2, -0.6, -0.4), "wide": 7.4, "step": -5.0},
	"spit_kick": {"z": 14.8, "fwd": -3.0, "lean": -0.10, "turn": -0.45, "look": 0.35, "rh": Vector3(8, 7, 35), "hd": Vector3(0.6, 0, 0.8), "lh": Vector3(3, -13, 21), "gd": Vector3(0.2, -0.6, -0.4), "wide": 7.6, "step": -6.0},
	"wake": {"z": 19.0, "lean": -0.20, "nod": -0.35, "rh": Vector3(6, 16, 36), "hd": Vector3(0.3, 0.5, 0.8), "lh": Vector3(6, -16, 36), "gd": Vector3(0.3, -0.5, 0.8), "wide": 7.6, "step": 0.0},
	"shriek": {"z": 14.8, "fwd": 3.0, "lean": 0.50, "nod": -0.40, "rh": Vector3(-5, 16, 25), "hd": Vector3(-0.3, 0.8, 0.3), "lh": Vector3(-5, -17, 25), "gd": Vector3(-0.3, -0.8, 0.3), "wide": 8.0, "step": 4.0},
	"winded": {"z": 13.8, "lean": 0.60, "nod": 0.10, "rh": Vector3(13, 9, 10), "hd": Vector3(0.5, 0.1, -0.85), "lh": Vector3(13, -9, 10), "gd": Vector3(0.4, 0.1, -0.9), "wide": 7.8, "step": 4.0, "open": 1.0},
	"gag": {"z": 13.0, "lean": 0.46, "nod": 0.35, "turn": -0.2, "rh": Vector3(12, 6, 12), "hd": Vector3(0.45, -0.1, -0.88), "lh": Vector3(12, -1, 18), "gd": Vector3(0.2, 0.9, -0.2), "wide": 7.6, "step": -4.0, "open": 1.0},
	"reel": {"z": 9.6, "lean": 0.26, "side": 0.32, "nod": 0.35, "rh": Vector3(11, 14, 8), "hd": Vector3(0.6, 0.5, -0.6), "lh": Vector3(8, -10, 25), "gd": Vector3(0.2, 0.7, 0.6), "wide": 8.0, "step": 6.0, "open": 1.0},
	"stun": {"z": 9.6, "lean": 0.26, "side": 0.32, "nod": 0.35, "rh": Vector3(11, 14, 8), "hd": Vector3(0.6, 0.5, -0.6), "lh": Vector3(8, -10, 25), "gd": Vector3(0.2, 0.7, 0.6), "wide": 8.0, "step": 6.0, "open": 1.0},
	"rage": {"z": 18.8, "lean": -0.22, "nod": -0.40, "rh": Vector3(4, 17, 34), "hd": Vector3(0.2, 0.6, 0.75), "lh": Vector3(4, -18, 34), "gd": Vector3(0.2, -0.65, 0.7), "wide": 7.6, "step": 0.0},
	"knees": {"z": 8.2, "lean": 0.42, "nod": 0.45, "rh": Vector3(12, 10, 9), "hd": Vector3(0.6, 0, -0.75), "lh": Vector3(11, -10, 8), "gd": Vector3(0.6, -0.2, -0.75), "wide": 6.6, "step": 5.0, "open": 1.0},
	"dead": {"z": 4.6, "fwd": -6.0, "lean": 1.40, "nod": 0.1, "side": 0.1, "rh": Vector3(19, 13, 5), "hd": Vector3(0.8, 0.5, 0), "lh": Vector3(19, -13, 4), "gd": Vector3(0.8, -0.5, 0), "wide": 6.2, "step": 3.0},
}

const MOVES := {
	# steady: the long arm, across
	"swat": {"t": 1.60, "link": 1.25, "cue": "ward_grunt", "track": 0.62, "rate": 4.0, "go": [0.74, 0.94, 90.0],
		"keys": [[0.42, "swat_back", "out"], [0.82, "swat_back", ""], [0.94, "swat_hit", "in"], [1.06, "swat_thru", "out"], [1.28, "swat_thru", ""], [1.60, "stalk", ""]],
		"hits": [{"at": 0.88, "to": 1.00, "k": "arc", "r": 84.0, "a": [-1.35, 1.35], "dmg": 46.0, "push": 90.0}], "do": [[0.84, "swing"]]},
	# and back
	"haul": {"t": 1.45, "link": 1.10, "cue": "ward_click", "track": 0.54, "rate": 4.6, "go": [0.66, 0.86, 80.0],
		"keys": [[0.34, "haul_back", "out"], [0.74, "haul_back", ""], [0.86, "haul_hit", "in"], [0.98, "haul_thru", "out"], [1.16, "haul_thru", ""], [1.45, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.92, "k": "arc", "r": 84.0, "a": [-1.35, 1.35], "dmg": 42.0, "push": 90.0}], "do": [[0.76, "swing"]]},
	# held, both arms, for as long as it takes you to breathe out
	"crush": {"t": 2.10, "held": 1.43, "cue": "ward_heave", "track": 1.26, "rate": 2.8, "go": [1.26, 1.46, 74.0],
		"keys": [[0.48, "high", "out"], [0.98, "high_top", ""], [1.38, "high_top", ""], [1.48, "crush", "in"], [1.74, "crush", ""], [2.10, "stuck", ""]],
		"hits": [{"at": 1.43, "to": 1.56, "k": "disc", "d": 44.0, "r": 44.0, "dmg": 68.0, "push": 140.0}], "do": [[1.36, "swing"], [1.48, "slam"]]},
	# the lullaby. Four beats; the last one waits. Shoot into its throat
	"lull": {"t": 3.75, "link": 3.40, "cue": "ward_hum", "track": 3.0, "rate": 1.4,
		"keys": [[0.44, "sing", "out"], [0.68, "sing", ""], [0.76, "beat", "in"], [1.10, "sing", "out"], [1.18, "sing", ""], [1.26, "beat", "in"], [1.60, "sing", "out"], [1.68, "sing", ""], [1.76, "beat", "in"], [2.10, "sing", "out"], [2.64, "sing", ""], [2.74, "beat", "in"], [3.20, "beat", ""], [3.75, "winded", ""]],
		"hits": [], "do": [[0.40, "open"], [0.76, "beat"], [1.26, "beat"], [1.76, "beat"], [2.74, "beat"], [2.80, "shut"]]},
	# steady: the maw, first
	"bite": {"t": 1.85, "link": 1.55, "cue": "ward_rattle", "track": 0.68, "rate": 4.4, "go": [0.90, 1.18, 240.0],
		"keys": [[0.44, "bite_back", "out"], [0.92, "bite_back", ""], [1.04, "bite", "in"], [1.40, "bite", ""], [1.85, "stalk", ""]],
		"hits": [{"at": 0.96, "to": 1.20, "k": "arc", "r": 80.0, "a": [-0.40, 0.40], "dmg": 54.0, "push": 130.0}], "do": [[0.88, "swing"], [1.16, "snap"]]},
	# sacs, one after another. What lands stays
	"spit": {"t": 2.45, "link": 2.05, "cue": "ward_fill", "track": 1.5, "rate": 3.0,
		"keys": [[0.38, "spit", "out"], [0.50, "spit", ""], [0.55, "spit_kick", "out"], [0.80, "spit", ""], [0.86, "spit_kick", "out"], [1.10, "spit", ""], [1.16, "spit_kick", "out"], [1.52, "spit", ""], [1.58, "spit_kick", "out"], [2.05, "stalk", ""], [2.45, "gag", ""]],
		"hits": [], "do": [[0.51, "sac"], [0.82, "sac"], [1.12, "sac"], [1.54, "sac"]]},
	# the other song: the eggs stir, and get up one at a time. Shoot into its throat
	"wake": {"t": 5.60, "link": 5.20, "cue": "ward_hum", "track": 4.4, "rate": 1.6,
		"keys": [[0.46, "sing", "out"], [1.40, "sing", ""], [1.60, "wake", ""], [2.50, "sing", ""], [2.70, "wake", ""], [3.60, "sing", ""], [3.80, "wake", ""], [4.70, "sing", ""], [5.20, "stalk", ""], [5.60, "stalk", ""]],
		"hits": [], "do": [[0.40, "open"], [0.50, "call"], [1.70, "wake"], [2.80, "wake"], [3.90, "wake"], [4.80, "shut"]]},
	# it rears back and its whole throat swells, and then all of it at once, for
	# longer than you can roll. Not in front of it
	"shriek": {"t": 2.70, "cue": "ward_breath", "track": 1.00, "rate": 2.4,
		"keys": [[0.50, "high", "out"], [1.36, "high_top", ""], [1.50, "shriek", "in"], [2.30, "shriek", ""], [2.70, "winded", ""]],
		"hits": [{"at": 1.50, "to": 2.25, "k": "arc", "r": 210.0, "a": [-0.62, 0.62], "dmg": 58.0, "push": 200.0}], "do": [[0.50, "draw"], [1.48, "scream"]]},
}

const SEQS := [
	[
		{"k": "claw", "moves": ["swat", "haul"], "end": "winded", "far": 165.0},
		{"k": "late", "moves": ["swat", "crush"], "end": "stuck", "far": 165.0},
		{"k": "bite", "moves": ["bite"], "end": "gag", "near": 60.0, "reach": true},
		{"k": "lull", "moves": ["lull"], "end": "winded"},
		{"k": "spit", "moves": ["spit"], "end": "gag", "near": 80.0},
	],
	[
		{"k": "wake", "moves": ["wake", "bite"], "end": "gag"},
		{"k": "claw", "moves": ["swat", "haul", "crush"], "end": "stuck", "far": 165.0},
		{"k": "shriek", "moves": ["shriek"], "end": "winded", "far": 220.0},
		{"k": "lull", "moves": ["lull", "haul"], "end": "winded"},
		{"k": "spit", "moves": ["spit", "bite"], "end": "gag", "near": 60.0, "reach": true},
	],
	[
		{"k": "lull", "moves": ["lull", "crush"], "end": "stuck"},
		{"k": "wake", "moves": ["wake", "bite"], "end": "gag"},
		{"k": "spit", "moves": ["spit", "bite"], "end": "gag", "near": 60.0, "reach": true},
		{"k": "claw", "moves": ["haul", "swat", "haul", "crush"], "end": "stuck", "far": 165.0},
		{"k": "bite", "moves": ["bite", "haul", "shriek"], "end": "winded", "near": 50.0},
		{"k": "shriek", "moves": ["swat", "shriek"], "end": "winded", "far": 165.0},
	],
]

const OPENS := {
	"winded": {"t": 3.6, "spot": "front", "pose": "winded"},
	"stuck": {"t": 4.0, "spot": "any", "pose": "stuck"},      # its claw is in the floor
	"gag": {"t": 3.8, "spot": "any", "pose": "gag"},          # Lullaby has bitten off more than it can swallow
	"reel": {"t": 4.6, "spot": "any", "pose": "reel"},        # shot in the throat, mid song
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"sacs": ["sac"], "throat": ["maw"], "jaw": ["head"], "front": ["maw"], "stagger": ["torso"]}      # which of its parts each target is (duel.gd glows())
const ALL_OPEN := ["winded", "stuck", "gag", "reel"]
const SINGS := {"lull": [0.42, 2.8], "wake": [0.42, 4.8], "spit": [0.40, 9.0], "shriek": [0.50, 9.0]}
const TARGETS := [
	[{"k": "sacs", "hp": 0.09, "in": {"swat": [0.30, 9.0], "haul": [0.30, 9.0], "spit": [0.30, 9.0], "crush": [0.40, 9.0], "lull": [0.42, 9.0]}, "open": ALL_OPEN}],
	[{"k": "throat", "hp": 0.08, "in": SINGS, "open": ["gag", "reel"]}],
	[{"k": "throat", "hp": 0.05, "in": SINGS, "open": ALL_OPEN}, {"k": "jaw", "hp": 0.05, "in": {"shriek": [0.50, 9.0], "crush": [0.40, 9.0], "bite": [0.40, 9.0]}, "open": ALL_OPEN}],
]
const FALLS := ["sac"]
const HOW := ["Any egg that gets hit hatches. Fight it out on the open floor", "It is singing them awake. Shoot down its throat to stop it", "It won't swing near an egg that still sleeps. Shoot its throat and its jaw"]
const AGAIN := ["Shh. They've only just gone down again.", "You smell of the last time."]
const SAY := ["Hush, hush... no. Look what you did. They're awake.", "Then no one sleeps. Sing with me."]
const RED := Color(1.0, 0.22, 0.20)
const HUM := Color(0.70, 0.42, 1.0)      # what is down its throat
const MILK := Color(1.0, 0.55, 0.42)
const BEAT_V := [185.0, 185.0, 185.0, 250.0]    # how fast each beat runs
const BEAT_DMG := 40.0
const GULP := 0.03              # of its health, down its throat, and it stops singing
const SAC_T := 0.92
const SAC_R := 34.0
const SAC_DMG := 38.0
const YOUNG_V := 150.0
const YOUNG_T := 3.4
const YOUNG_DMG := 17.0
const YOUNG_R := 13.0
const EGG_HP := 75.0             # a few careless shots
const SPARE := 92.0              # this near a sleeping egg you are safe from its arms, at the end
const MINDS := ["swat", "haul", "crush", "shriek"]      # what it won't do there

var song := {}                   # {took}: its throat is open
var beat := 0
var sacs: Array = []             # {a: Vector3, b, t}
var young: Array = []            # {p, a, t, hit, w}: what got out
var breath := 0.0                # s left of the scream
var nest := Vector2.ZERO
var combs: Array = []
var hatched := 0                 # how many got out
var stir := {}                   # the egg that is waking

func _init(duel):
	super(duel)
	gate = "vx_hw_gate"
	col = Color("#ff9a90")
	glow_ = RED
	lamp = 0.85
	stride = 0.26
	hop = 7.0
	hang("chest", Vector3(-4.8, 0, 12.8), Vector3(-1, 0, 0), 9.0, ["sac", "sac_end"])
	for y in [-5.0, 5.0]:
		hang("chest", Vector3(-4.4, y, 14.0), Vector3(-0.8, y * 0.09, 0), 11.0, ["veil", "veil_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	nest = Vector2(c.x, r.position.y + 40.0)
	s.solids.append(Rect2(nest - Vector2(36, 24), Vector2(72, 40)))
	for f in [Vector2(-0.23, -0.12), Vector2(0.23, -0.14), Vector2(-0.24, 0.26), Vector2(0.24, 0.25), Vector2(-0.42, 0.06), Vector2(0.42, 0.05)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-12, 12), rnd(-8, 8))
		if room_for(p, 66.0):
			block(p, Vector2(36, 26), "vx_hw_egg_0", "vx_hw_egg_x", PI * (blocks.size() % 2))
	for f in [Vector2(-0.30, -0.30), Vector2(0.30, -0.32), Vector2(0.04, 0.12), Vector2(-0.10, 0.36), Vector2(0.36, 0.38), Vector2(-0.38, 0.38), Vector2(0.12, -0.12)]:
		decals.append(["vx_hw_root", c + r.size * f, rnd(0.0, TAU)])
	for x in [-0.46, -0.30, 0.30, 0.46]:
		combs.append(["vx_hw_comb_%d" % (combs.size() % 2), Vector2(c.x + r.size.x * x, r.position.y + 7.0)])
	d.yaw = PI * 0.5
	return nest + Vector2(0, 44)

func start_at() -> Vector2:
	return nest + Vector2(0, 74)

func light(lc: Array, _p: Vector2) -> Array:
	return lc if lc.is_empty() or gone >= 0.0 else [[Color(1.0, 0.62, 0.52), Color(1.0, 0.50, 0.42), Color(1.0, 0.36, 0.32)][d.phase], float(lc[1]) * [0.9, 0.8, 0.7][d.phase], lc[2]]

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("ward_scream", -1.0)
		s.shake = maxf(s.shake, 0.4)

func halt():
	super()
	song = {}
	sacs = []
	young = []
	breath = 0.0
	stir = {}

func reset():
	super()
	halt()
	hatched = 0
	for bl in blocks:
		bl.m = "vx_hw_egg_0"
		bl.hp = EGG_HP
	s.relight()

func turned(n: int):
	super(n)
	sound("ward_scream", 1.0)
	for bl in blocks if n == 1 else []:       # the floor is laid full once more. What sleeps through that stays asleep
		bl.hp = EGG_HP
		if not bl.up and Rect2(bl.r).grow(16.0).has_point(s.player.p) == false and not Rect2(bl.r).grow(18.0).has_point(d.at):
			bl.up = true
			s.solids.append(bl.r)
	if n == 2 and hatched > 0:                # those that got out are with it to the end
		_loose(nest + Vector2(0, 40), mini(8, 1 + hatched))
	d._ways()
	s.relight()

func over():
	super()
	sound("ward_scream", 0.0, 0.72)
	for bl in blocks:
		bl.m = "vx_hw_egg_0"
	s.relight()

func fallen():
	sound("ward_slam", 0.0, 0.8)

func opening(k: String):
	super(k)
	song = {}
	_settle()
	breath = 0.0
	if k == "reel":
		sound("ward_gag", 2.0)
		sound("ward_scream", -5.0, 1.3)
		kick({"lean": -2.4, "side": 1.6, "z": 22.0})
		s.shake = maxf(s.shake, 0.7)
	elif k == "gag":
		sound("ward_gag", 0.0)
	elif k == "winded":
		sound("ward_breath", -2.0, 0.85)

func closed(k: String):
	super(k)
	if k == "stuck":
		sound("ward_grunt", -2.0)
		kick({"lean": -1.8, "z": 26.0})

func showing() -> String:
	return "front" if not song.is_empty() else ""

func spots() -> Array:
	if o.is_empty():
		return []
	return [_throat()] if not song.is_empty() or str(d.opened.get("k", "")) == "gag" else [Body.on_chest(o, Vector3(5.0, 0, 10.2))]

## It holds back where an egg still sleeps.
func may(q_: Dictionary) -> bool:
	if d.phase < 2 or not _by_egg(s.player.p):
		return true
	return not (q_.moves as Array).any(func(m): return MINDS.has(str(m)))

func _by_egg(p: Vector2) -> bool:
	return blocks.any(func(bl): return bl.up and (bl.p as Vector2).distance_to(p) < SPARE)

func spot_of(k: String) -> Vector3:
	if o.is_empty():
		return super(k)
	match k:
		"throat":
			return _throat()
		"jaw":
			return (o.neck as Vector3) + (o.hdway as Basis) * Vector3(5, 0, 3) * VOX
	return Body.on_chest(o, Vector3(-9.0, 0, 6.0))

func broke(k: String):
	super(k)
	song = {}
	rings = []
	_settle()
	sound("ward_gag" if k == "throat" else "ward_splat", 1.0)
	sound("ward_scream", -5.0, 1.25)

func dust_col() -> Color:
	return Color(0.74, 0.58, 0.52)

## Whatever was stirring lies down again.
func _settle():
	stir = {}
	for bl in blocks:
		bl.m = "vx_hw_egg_0"

## Your shot, in an egg. It hatches too.
func touched(b: Dictionary, np: Vector2) -> bool:
	if b.get("nade", false):
		return false
	var bl := cover_on(b.p, np)
	if bl.is_empty():
		return false
	_crackle(bl, float(b.dmg))
	return true

func blown(p: Vector2, r: float, dmg: float):
	for bl in blocks:
		if bl.up and Rect2(bl.r).grow(r).has_point(p):
			_crackle(bl, dmg)

func _crackle(bl: Dictionary, dmg: float):
	bl.hp = float(bl.get("hp", EGG_HP)) - dmg
	sound("ward_splat", -9.0, 1.5)
	s.acts.chips(bl.p, Vector2.DOWN, 2, 18.0, "vx_act_stone", 1.0)
	if float(bl.hp) <= 0.0:
		_hatch(bl)

## For the test player, at the end: beside an egg.
func post() -> Vector2:
	if d.phase < 2:
		return Vector2.INF
	var best := Vector2.INF
	for bl in blocks:
		var p: Vector2 = (bl.p as Vector2) + ((d.box as Rect2).get_center() - (bl.p as Vector2)).normalized() * 52.0
		if bl.up and p.distance_to(s.player.p) < best.distance_to(s.player.p):
			best = p
	return best

func _throat() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * THROAT * VOX

func took(dmg: float):
	if song.is_empty():
		return
	song.took = float(song.took) + dmg
	if float(song.took) > float(d.e.max_hp) * GULP:
		song = {}
		rings = []
		_settle()
		d.open_up("reel")

# ------------------------------------------------------------------ its blows

func event(n: String):
	match n:
		"swing":
			sound("ward_swing", 0.0)
			_break_front(74.0)
		"slam":
			sound("ward_slam", 1.0)
			s.shake = maxf(s.shake, 0.9)
			var c: Vector2 = d.at + fwd() * 44.0
			dust(c, 30.0, 14)
			for bl in blocks:
				if bl.up and Rect2(bl.r).grow(24.0).has_point(c):
					_hatch(bl)
			ring(c, 180.0, 220.0 + 60.0 * d.phase, 34.0)
		"open":
			song = {"took": 0.0}
		"beat":
			var c: Vector2 = d.at + fwd() * 12.0
			sound("ward_beat", 1.0, [1.0, 1.12, 1.25, 0.84][beat % 4])
			s.shake = maxf(s.shake, 0.35)
			var v: float = BEAT_V[beat % 4]
			ring(c, v, 420.0, BEAT_DMG)
			if d.phase >= 2 and beat % 4 == 3:      # and one more, off the beat
				ring(c, v * 0.62, 420.0, BEAT_DMG)
			beat += 1
		"shut":
			song = {}
			_settle()
		"snap":
			sound("ward_bite", 1.0)
			_break_front(80.0)
		"sac":
			sound("ward_spit", 0.0)
			for k in range(1 if d.phase == 0 else 2):
				var r: Rect2 = (d.box as Rect2).grow(-24.0)
				var to: Vector2 = (lead(0.6) if k == 0 else s.player.p + Vector2.from_angle(rnd(0, TAU)) * rnd(56.0, 96.0)).clamp(r.position, r.end)
				mark(to, SAC_R, SAC_T + 0.12 * k, SAC_DMG, "sac", 60.0)
				sacs.append({"a": _throat(), "b": to, "t": 0.0, "T": SAC_T + 0.12 * k})
		"call":
			_stir()
		"wake":
			if not stir.is_empty() and stir.up:
				_hatch(stir)
			elif stir.is_empty():              # nothing left to wake in here: some come out of the nest
				_loose(nest + Vector2(0, 40), 2)
			_settle()
			if d.mt < 3.0:
				_stir()
		"draw":
			sound("ward_hum", -2.0, 1.5)
		"scream":
			sound("ward_scream", 3.0, 1.12)
			breath = 0.80
			s.shake = maxf(s.shake, 0.9)
			for bl in blocks:
				var y: Vector2 = (bl.p as Vector2) - d.at
				if bl.up and y.length() < 200.0 and absf(angle_difference(d.yaw, y.angle())) < 0.66:
					_hatch(bl)

func begin(n: String):
	super(n)
	beat = 0
	song = {}

## The next one it is singing to: the egg nearest you.
func _stir():
	var up_: Array = blocks.filter(func(bl): return bl.up)
	if up_.is_empty():
		return
	up_.sort_custom(func(a, b): return (a.p as Vector2).distance_to(s.player.p) < (b.p as Vector2).distance_to(s.player.p))
	stir = up_[0]
	stir.m = "vx_hw_egg_1"
	sound("ward_hatch", -8.0, 1.5)

func _break_front(r: float):
	for bl in blocks:
		var y: Vector2 = (bl.p as Vector2) - d.at
		if bl.up and y.length() < r + 10.0 and absf(angle_difference(d.yaw, y.angle())) < 1.1:
			_hatch(bl)

func _hatch(bl: Dictionary):
	smash(bl, -5.0)
	sound("ward_hatch", 0.0, rnd(0.92, 1.1))
	bl.m = "vx_hw_egg_0"
	pool(bl.p, 24.0, 4.0, 9.0)
	if d.ph == "fight":
		hatched += 1
		_loose(bl.p, 3)

## What was in it, all legs, straight at you and out the other side.
func _loose(p: Vector2, n: int):
	for k in range(n):
		if young.size() < 12:
			young.append({"p": p + Vector2.from_angle(TAU * k / n) * 12.0, "a": TAU * k / n, "t": 0.0, "hit": false, "w": 0.25 + 0.16 * k})

func landed_on(m: Dictionary):
	match str(m.k):
		"sac":
			sound("ward_splat", 0.0, rnd(0.9, 1.1))
			pool(m.p, 25.0, 5.5, 9.0, 10)
			for bl in blocks:
				if bl.up and Rect2(bl.r).grow(float(m.r) * 0.6).has_point(m.p):
					_hatch(bl)

func step(dt: float):
	super(dt)
	breath = maxf(0.0, breath - dt)
	for x in sacs:
		x.t = float(x.t) + dt
	sacs = sacs.filter(func(x): return float(x.t) < float(x.T))
	for x in young:
		x.t = float(x.t) + dt
		if float(x.t) < float(x.w):
			x.p = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * 40.0 * dt
			continue
		var y: Vector2 = s.player.p - (x.p as Vector2)
		if not x.hit:
			x.a = float(x.a) + clampf(angle_difference(float(x.a), y.angle()), -3.2 * dt, 3.2 * dt)
		var to: Vector2 = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * YOUNG_V * dt
		if s.floor_at(to) and (d.box as Rect2).has_point(to):
			x.p = to
		else:
			x.a = float(x.a) + PI * 0.7
		if d.ph == "fight" and not x.hit and y.length() < YOUNG_R:
			x.hit = true
			x.t = maxf(float(x.t), YOUNG_T - 0.7)
			sound("ward_click", -3.0, 1.4)
			d.strike(YOUNG_DMG, 20.0, x.p)
			for o in young:                       # one bite, and the rest shy off a moment
				if not o.hit and (o.p as Vector2).distance_to(x.p) < 110.0:
					o.a = ((o.p as Vector2) - s.player.p).angle()
					o.w = float(o.t) + 0.55
	young = young.filter(func(x): return float(x.t) < YOUNG_T)

func _hot(p: Vector2) -> bool:
	return super(p) or young.any(func(x): return not x.hit and float(x.t) > float(x.w) and (x.p as Vector2).distance_to(p) < YOUNG_R + 10.0)

func due(p: Vector2) -> float:
	var t := super(p)
	for x in young:
		if not x.hit and float(x.t) > float(x.w):
			var l: float = (x.p as Vector2).distance_to(p)
			if l < 60.0:
				t = minf(t, maxf(0.0, l - YOUNG_R) / YOUNG_V)
	return t

func work(_dt: float):
	d.yaw = -PI * 0.5 if s.player.p.distance_to(d.at) > 260.0 else PI * 0.5
	show_("tend")

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 280.0:
		sound("ward_step", -10.0)
		s.shake = maxf(s.shake, 0.08)

func posed(dt: float):
	if d.mv in ["swat", "haul", "crush"] and dt > 0.0 and d.mt > 0.34:
		trail.append([(o.ha_l as Vector3) + (o.gd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var gd_: Vector3 = o.gd
	var front: Vector3 = (o.way as Basis).x
	var up := Vector3(0, 0, 1)
	var wide_: bool = not song.is_empty() or str(d.opened.get("k", "")) in ["gag", "reel"] or d.mv in ["spit", "shriek"] or d.mv == "bite" and d.mt < 1.10
	return [["vx_hw_maw_%d" % int(wide_ and gone < 1.0), o.ha_r, Limbs.aim(hd, front if absf(hd.z) > 0.8 else up), Vector3(0, 0, 10.5), 0.6, (o.ha_r as Vector3) + hd * 9.0 * VOX],
		["vx_hw_claw", o.ha_l, Limbs.aim(gd_, front if absf(gd_.z) > 0.8 else up), Vector3(0, 0, 5.0), 0.7, (o.ha_l as Vector3) + gd_ * 10.0 * VOX]]

func draw_more(v):
	var tt := float(s.t)
	var r: Rect2 = d.box
	var throb := 0.5 + 0.5 * sin(tt * [2.2, 3.4, 5.0][d.phase])
	v.put("vx_hw_nest", nest, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, nest.y)
	v.add_light(nest + Vector2(0, 22), 40.0, 150.0, MILK, 1.1 + 0.6 * throb)
	for x in combs:
		v.put(x[0], x[1], 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (x[1] as Vector2).y)
	for f in [Vector2(-0.32, -0.12), Vector2(0.32, -0.12), Vector2(0.0, 0.10), Vector2(-0.32, 0.32), Vector2(0.32, 0.32)]:
		v.add_light(r.get_center() + r.size * (f as Vector2), 92.0, 240.0, [Color(1.0, 0.80, 0.70), Color(1.0, 0.66, 0.56), Color(1.0, 0.48, 0.42)][d.phase], [0.95, 0.9, 0.85][d.phase])
	for bl in blocks:
		if bl.up:
			v.add_light(bl.p, 26.0, 74.0, RED if is_same(bl, stir) else MILK, (1.8 + 1.2 * sin(tt * 16.0)) if is_same(bl, stir) else 0.5 + 0.4 * throb)
	for x in pools:
		var k := pool_k(x)
		v.put_limb("vx_hw_gum", Vector3((x.p as Vector2).x, (x.p as Vector2).y, 0.4), Basis(Vector3(0, 0, 1), (x.p as Vector2).x), Vector3.ZERO, maxf(0.2, k * float(x.r) / 24.0), 0.0, -8000.0 + (x.p as Vector2).y, 0.0)
		v.add_light(x.p, 8.0, 56.0, MILK, 1.0 * k)
	for x in sacs:
		var u := clampf(float(x.t) / float(x.T), 0.0, 1.0)
		var a: Vector3 = x.a
		var b: Vector2 = x.b
		var p := a.lerp(Vector3(b.x, b.y, 5.0), u) + Vector3(0, 0, 96.0 * sin(u * PI))
		v.put_limb("vx_hw_spit", p, Limbs.aim(Vector3(b.x - a.x, b.y - a.y, 170.0 * cos(u * PI))), Vector3(0, 0, 4.6), 1.7, 0.0, p.y + 2.0, 0.0)
		v.add_light(Vector2(p.x, p.y), p.z, 60.0, MILK, 1.5)
	for x in young:
		var p: Vector2 = x.p
		v.put("vx_vh_broodling_w%d" % (int(float(x.t) * 14.0) % 4), p, float(x.a), 1.0, Color(0, 0, 0, 1), 0.0, p.y)
	if d.mv == "shriek" and d.mt > 0.5 and d.mt < 1.5 and not o.is_empty():      # its throat fills
		var n := (o.neck as Vector3) + (o.hdway as Basis) * Vector3(4, 0, -1) * VOX
		var u := clampf((d.mt - 0.5) / 0.95, 0.0, 1.0)
		Energy.orb(v, Vector2(n.x, n.y), 3.0 + 13.0 * u * u, v.energy(RED, 0.0), tt, n.z, d.at.y + 8.0)
		v.add_light(Vector2(n.x, n.y), n.z, 60.0 + 110.0 * u, RED, 1.0 + 3.0 * u)
	if breath > 0.0:                           # the air in front of it
		v.add_light(d.at + fwd() * 70.0, 40.0, 220.0, RED, 4.0 * minf(1.0, breath * 2.0))
	if o.is_empty():
		return
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(8, 0, 4) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 30.0, RED, 0.9)
		var back := Body.on_chest(o, Vector3(-9.0, 0, 6.0))
		v.add_light(Vector2(back.x, back.y), back.z, 48.0, MILK, 0.8 + 0.4 * throb)
	if not song.is_empty() or str(d.opened.get("k", "")) == "gag":
		var m := _throat()
		var m2 := Vector2(m.x, m.y)
		var pulse := maxf(0.0, 1.0 - absf(fposmod(d.mt - 0.76, 0.5) - 0.0) * 3.0) if d.mv == "lull" else 0.4
		v.add_light(m2, m.z, 90.0 + 50.0 * pulse, HUM, 1.8 + 1.8 * pulse)
		if not song.is_empty():
			Energy.orb(v, m2, 4.0 + 4.0 * pulse, v.energy(HUM, -0.1), tt, m.z, d.at.y + 8.0)

## The scream, as rings of air going out ahead of it.
func draw_marks(ci: CanvasItem, _tan_v: float):
	if breath <= 0.0:
		return
	var u := 1.0 - breath / 0.80
	for k in range(6):
		var l := 210.0 * fposmod(u * 3.0 + k / 6.0, 1.0)
		var pts := PackedVector2Array()
		for i in range(17):
			pts.append(d.at + Vector2.from_angle(d.yaw - 0.62 + 1.24 * i / 16.0) * l)
		ci.draw_polyline(pts, Color(1.0, 0.74, 0.66, 0.75 * (1.0 - l / 230.0)), 5.0)
		ci.draw_polyline(pts, Color(1.0, 0.95, 0.9, 0.8 * (1.0 - l / 230.0)), 1.5)
