extends "res://src/onfoot/duels/fighter.gd"
## Ivy Sorrow (onfoot/duel.gd): quick, light, and never where you left her. A
## spade ground to an edge, a Leech that gives her back what it takes from you,
## and a floor full of graves she can go down into and come up out of. The
## first of these bosses most people meet, so she forgives the most.
## Models: art/voxel/pipeline/boss_ivy.py.

const HP := 2500.0
const HARD := 0.75               # how much harder than most their blows land
const WIDE := 12.0
const BODY := 9.0
const REACH := 58.0
const SPEED := 84.0
const CRACKED := "spill"

const SPEC := {"n": "vx_ivy_", "hip": 2.4, "thigh": 8.4, "shin": 8.4, "tall": 2.6, "ankle": 1.4, "waist": 1.8, "shoulder": Vector3(0, 5.0, 9.6), "arm": 6.2, "fore": 8.4,
	"neck": Vector3(0.3, 0, 11.4), "sock": 4.6, "pad": Vector3(0, -0.8, 5.6), "fork": 9.0,
	"thick": {"arm": 4.0, "fore": 4.0, "thigh": 4.5, "shin": 4.0}, "long": {"arm": 6.2, "fore": 7.0, "thigh": 8.4, "shin": 8.4}}
const GRIP := Vector3(-4, 0, 3)          # her hand on the shaft
const TIP := 20.0                        # from there to the blade
const DRUM := Vector3(-5.4, 0, 0.4)

const POSES := {
	"rest": {"z": 14.0, "lean": 0.12, "rh": Vector3(5, 9, 15), "hd": Vector3(0.25, 0.35, 0.9), "lh": Vector3(8, -6, 16), "gd": Vector3(1, 0.1, -0.15), "wide": 4.4, "step": 2.0},
	"stalk": {"z": 12.4, "lean": 0.38, "turn": 0.25, "nod": -0.1, "rh": Vector3(-3, 10, 13), "hd": Vector3(-0.72, 0.5, -0.30), "lh": Vector3(9, -5, 15), "step": 4.0},
	"work_up": {"z": 12.6, "lean": 0.35, "turn": 0.75, "rh": Vector3(2, 9, 19), "hd": Vector3(0.45, 0.8, 0.35), "both": 0.0, "lh": Vector3(6, -2, 14), "step": 4.0},
	"work_down": {"z": 11.6, "lean": 0.72, "rh": Vector3(9, 3, 11), "hd": Vector3(0.62, 0, -0.78), "lh": Vector3(8, -3, 14), "step": 4.0},
	"sweep_back": {"z": 12.8, "lean": 0.16, "turn": 1.0, "rh": Vector3(-6, 10, 17), "hd": Vector3(-0.6, 0.78, 0.1), "lh": Vector3(9, -2, 17), "step": 4.0},
	"sweep_hit": {"z": 11.8, "fwd": 3.0, "lean": 0.46, "turn": -0.25, "rh": Vector3(11, 2, 11), "hd": Vector3(0.97, 0.05, -0.15), "lh": Vector3(1, -10, 15), "gd": Vector3(0.4, -0.9, 0), "step": 6.0},
	"sweep_thru": {"z": 12.4, "fwd": 2.0, "lean": 0.32, "turn": -1.0, "rh": Vector3(6, -8, 12), "hd": Vector3(0.05, -0.98, 0.05), "lh": Vector3(-5, -9, 15), "gd": Vector3(0.1, -0.9, -0.2), "step": 4.0},
	"ret_wind": {"z": 12.6, "lean": 0.18, "side": -0.15, "turn": -1.2, "rh": Vector3(1, -9, 17), "hd": Vector3(-0.5, -0.82, 0.2), "lh": Vector3(-6, -8, 15), "gd": Vector3(-0.1, -0.9, -0.3), "step": -4.0},
	"ret_hit": {"z": 11.8, "fwd": 3.0, "lean": 0.44, "turn": 0.15, "rh": Vector3(11, 2, 11), "hd": Vector3(0.97, 0.0, -0.15), "lh": Vector3(2, -10, 15), "gd": Vector3(0.4, -0.9, 0), "step": -5.0},
	"ret_thru": {"z": 12.6, "lean": 0.26, "turn": 0.95, "rh": Vector3(4, 11, 13), "hd": Vector3(0.1, 0.98, 0.05), "lh": Vector3(8, -6, 17), "step": -3.0},
	"stab_back": {"z": 11.4, "fwd": -4.0, "lean": 0.14, "turn": 0.85, "rh": Vector3(-7, 8, 16), "hd": Vector3(1, -0.08, 0), "lh": Vector3(11, -4, 17), "step": 6.0},
	"stab_hit": {"z": 10.4, "fwd": 6.0, "lean": 0.60, "turn": -0.6, "nod": -0.3, "rh": Vector3(17, 1, 14), "hd": Vector3(1, 0, -0.04), "lh": Vector3(-6, -9, 15), "gd": Vector3(-0.6, -0.7, 0.1), "step": 9.0},
	"dig_up": {"z": 15.0, "fwd": -2.0, "lean": -0.28, "nod": -0.1, "rh": Vector3(0, 4, 33), "hd": Vector3(-0.45, 0, 0.88), "lh": Vector3(6, -8, 24), "gd": Vector3(0.7, -0.3, 0.6), "step": 4.0},
	"dig_top": {"z": 15.3, "fwd": -3.0, "lean": -0.36, "nod": -0.15, "rh": Vector3(-1, 4, 34), "hd": Vector3(-0.7, 0, 0.7), "lh": Vector3(6, -8, 26), "gd": Vector3(0.7, -0.3, 0.7), "step": 5.0},
	"dig_hit": {"z": 10.0, "fwd": 4.0, "lean": 0.82, "rh": Vector3(13, 3, 13), "hd": Vector3(0.70, 0, -0.71), "lh": Vector3(2, -10, 12), "gd": Vector3(0.4, -0.8, -0.3), "step": 7.0},
	"stuck": {"z": 10.8, "fwd": 1.0, "lean": 0.66, "nod": 0.15, "rh": Vector3(12, 3, 13), "hd": Vector3(0.66, 0, -0.75), "lh": Vector3(8, -4, 12), "gd": Vector3(0.7, 0.4, -0.5), "step": 6.0},
	"flick_low": {"z": 11.0, "lean": 0.62, "turn": 0.5, "rh": Vector3(4, 9, 10), "hd": Vector3(0.7, 0.35, -0.6), "lh": Vector3(4, -8, 13), "step": 5.0},
	"flick_up": {"z": 14.4, "lean": -0.05, "turn": -0.45, "rh": Vector3(10, 0, 24), "hd": Vector3(0.62, -0.2, 0.76), "lh": Vector3(-1, -10, 16), "gd": Vector3(0.3, -0.9, 0), "step": 5.0},
	"leech_aim": {"z": 12.4, "lean": 0.06, "turn": -0.45, "rh": Vector3(-6, 10, 13), "hd": Vector3(-0.4, 0.6, -0.68), "lh": Vector3(14, -3, 21), "gd": Vector3(1, 0, -0.08), "step": 6.0},
	"drink": {"z": 12.8, "fwd": -2.0, "lean": -0.16, "turn": -0.5, "nod": -0.2, "rh": Vector3(-6, 11, 14), "hd": Vector3(-0.3, 0.7, -0.65), "lh": Vector3(12, -5, 22), "gd": Vector3(1, 0, -0.05), "step": 6.0},
	"coil": {"z": 7.4, "lean": 0.75, "nod": 0.2, "rh": Vector3(7, 3, 13), "hd": Vector3(0.1, 0, -1), "lh": Vector3(7, -4, 12), "gd": Vector3(0.2, 0, -1), "wide": 5.2},
	"sunk": {"z": 8.0, "lean": 0.6, "nod": 0.3, "rh": Vector3(4, 3, 20), "hd": Vector3(0, 0, -1), "lh": Vector3(4, -4, 18), "gd": Vector3(0.2, 0, -1), "wide": 3.0, "air": -36.0},
	"leap": {"z": 15.0, "lean": -0.34, "nod": -0.3, "rh": Vector3(2, 6, 36), "hd": Vector3(0.15, 0.1, 0.98), "lh": Vector3(1, -9, 32), "gd": Vector3(0.2, -0.3, 0.9), "wide": 3.4, "step": 4.0, "air": 9.0},
	"land": {"z": 9.6, "lean": 0.5, "rh": Vector3(3, 13, 12), "hd": Vector3(-0.2, 0.95, -0.2), "lh": Vector3(6, -9, 10), "gd": Vector3(0.7, -0.4, -0.5), "wide": 6.0, "step": 3.0},
	"winded": {"z": 10.6, "lean": 0.42, "nod": 0.25, "rh": Vector3(9, 7, 17), "hd": Vector3(0.05, 0.05, -1), "lh": Vector3(7, -6, 12), "gd": Vector3(0.4, 0.3, -0.85), "step": 3.0},
	"gorged": {"z": 8.0, "lean": 0.5, "nod": 0.5, "rh": Vector3(10, 6, 18), "hd": Vector3(0.05, 0.05, -1), "lh": Vector3(6, -8, 7), "gd": Vector3(0.6, -0.5, -0.6), "wide": 5.0, "step": 5.0},
	"stun": {"z": 10.6, "lean": -0.12, "side": 0.32, "nod": 0.3, "rh": Vector3(2, 13, 9), "hd": Vector3(0.3, 0.8, -0.5), "lh": Vector3(6, -3, 26), "gd": Vector3(0, 0.4, 0.9), "wide": 5.6, "step": 4.0},
	"rage": {"z": 15.0, "lean": -0.32, "nod": -0.35, "rh": Vector3(0, 12, 30), "hd": Vector3(0.1, 0.45, 0.88), "lh": Vector3(0, -12, 27), "gd": Vector3(0.2, -0.5, 0.85), "wide": 5.6, "step": 0.0},
	"knees": {"z": 6.4, "lean": 0.42, "nod": 0.6, "rh": Vector3(8, 9, 8), "hd": Vector3(0.6, 0.75, -0.2), "lh": Vector3(7, -8, 7), "gd": Vector3(0.6, -0.6, -0.4), "wide": 4.6, "step": 4.0},
	"dead": {"z": 3.6, "fwd": -4.0, "lean": 1.45, "nod": 0.1, "side": 0.15, "rh": Vector3(16, 12, 3), "hd": Vector3(0.6, 0.8, 0), "lh": Vector3(13, -10, 3), "gd": Vector3(0.8, -0.6, 0), "wide": 4.6, "step": 3.0},
}

const MOVES := {
	# quick: the spade goes back past her shoulder and comes round. Roll in
	"sweep": {"t": 1.0, "link": 0.68, "cue": "ivy_rasp", "track": 0.32, "rate": 6.0, "go": [0.26, 0.50, 74.0],
		"keys": [[0.26, "sweep_back", "out"], [0.40, "sweep_back", ""], [0.50, "sweep_hit", "in"], [0.60, "sweep_thru", "out"], [0.74, "sweep_thru", ""], [1.0, "stalk", ""]],
		"hits": [{"at": 0.44, "to": 0.55, "k": "arc", "r": 60.0, "a": [-1.3, 1.2], "dmg": 36.0, "push": 60.0}], "do": [[0.42, "whoosh"]]},
	"back": {"t": 0.95, "link": 0.66, "cue": "ivy_rasp", "track": 0.28, "rate": 6.0, "go": [0.22, 0.46, 74.0],
		"keys": [[0.22, "ret_wind", "out"], [0.36, "ret_wind", ""], [0.46, "ret_hit", "in"], [0.56, "ret_thru", "out"], [0.70, "ret_thru", ""], [0.95, "stalk", ""]],
		"hits": [{"at": 0.40, "to": 0.51, "k": "arc", "r": 60.0, "a": [-1.2, 1.3], "dmg": 36.0, "push": 60.0}], "do": [[0.38, "whoosh"]]},
	# steady: she sinks back on one leg, then all of her goes forward
	"stab": {"t": 1.25, "link": 0.98, "cue": "ivy_breath", "track": 0.52, "rate": 5.0, "go": [0.58, 0.74, 118.0],
		"keys": [[0.34, "stab_back", "out"], [0.60, "stab_back", ""], [0.70, "stab_hit", "in"], [0.94, "stab_hit", ""], [1.25, "stalk", ""]],
		"hits": [{"at": 0.64, "to": 0.78, "k": "arc", "r": 66.0, "a": [-0.34, 0.34], "dmg": 44.0, "push": 90.0}], "do": [[0.60, "whoosh"]]},
	# held: up, and up, and she waits for you to flinch
	"dig": {"t": 1.35, "cue": "ivy_laugh", "track": 0.94, "rate": 3.2, "go": [0.90, 1.10, 86.0],
		"keys": [[0.36, "dig_up", "out"], [1.00, "dig_top", ""], [1.11, "dig_hit", "in"], [1.35, "stuck", ""]],
		"hits": [{"at": 1.07, "to": 1.17, "k": "disc", "d": 44.0, "r": 32.0, "dmg": 56.0, "push": 90.0}], "do": [[1.0, "whoosh"], [1.10, "dug"]]},
	# a spadeful of somebody's grave in your face
	"dirt": {"t": 1.0, "link": 0.80, "cue": "ivy_shovel", "track": 0.44, "rate": 5.0,
		"keys": [[0.24, "flick_low", ""], [0.46, "flick_low", ""], [0.58, "flick_up", "out"], [0.74, "flick_up", ""], [1.0, "stalk", ""]],
		"hits": [{"at": 0.56, "to": 0.70, "k": "arc", "r": 112.0, "a": [-0.55, 0.55], "dmg": 22.0, "push": 40.0}], "do": [[0.54, "flung"]]},
	# it hums, it lights up, it takes hold. Roll, or put a stone between you
	"leech": {"t": 3.3, "cue": "ivy_hum", "track": 0.80, "rate": 4.5,
		"keys": [[0.30, "leech_aim", "out"], [0.88, "leech_aim", ""], [1.0, "drink", "out"], [3.0, "drink", ""], [3.3, "stalk", ""]],
		"hits": [], "do": [[0.90, "latch"], [3.0, "sated"]]},
	# down into the ground, and up again under your feet
	"under": {"t": 1.35, "link": 1.05, "cue": "ivy_shovel", "track": 0.2, "rate": 3.0,
		"keys": [[0.30, "coil", ""], [0.56, "sunk", "in"], [0.62, "sunk", ""], [0.78, "leap", "out"], [0.96, "land", "in"], [1.1, "land", ""], [1.35, "stalk", ""]],
		"hits": [], "do": [[0.36, "going"], [0.58, "gone"]]},
	# she knocks, and they answer: five graves, each where you are standing
	"wake": {"t": 2.9, "cue": "ivy_laugh", "track": 0.3, "rate": 3.0,
		"keys": [[0.40, "dig_top", "out"], [0.56, "dig_top", ""], [0.66, "stuck", "in"], [2.55, "stuck", ""], [2.9, "stalk", ""]],
		"hits": [], "do": [[0.64, "knock"], [0.70, "grave"], [1.08, "grave"], [1.46, "grave"], [1.84, "grave"], [2.22, "grave"]]},
}

const SEQS := [
	[
		{"k": "spade", "moves": ["sweep", "back"], "end": "winded", "far": 130.0},
		{"k": "feint", "moves": ["sweep", "dig"], "end": "stuck", "far": 130.0},
		{"k": "lunge", "moves": ["stab"], "end": "winded", "near": 50.0, "far": 190.0},
		{"k": "blind", "moves": ["dirt", "stab"], "end": "winded", "near": 40.0, "far": 200.0},
		{"k": "thirst", "moves": ["leech"], "end": "gorged", "near": 90.0},
	],
	[
		{"k": "below", "moves": ["under", "sweep"], "end": "winded"},
		{"k": "depth", "moves": ["under", "dig"], "end": "stuck"},
		{"k": "spade", "moves": ["sweep", "back", "stab"], "end": "winded", "far": 130.0},
		{"k": "feint", "moves": ["sweep", "back", "dig"], "end": "stuck", "far": 130.0},
		{"k": "thirst", "moves": ["dirt", "leech"], "end": "gorged", "near": 60.0},
	],
	[
		{"k": "wake", "moves": ["wake"], "end": "stuck"},
		{"k": "twice", "moves": ["under", "under", "back"], "end": "winded"},
		{"k": "spade", "moves": ["sweep", "back", "sweep", "dig"], "end": "stuck", "far": 130.0},
		{"k": "rush", "moves": ["stab", "stab", "back"], "end": "winded", "near": 50.0},
		{"k": "thirst", "moves": ["stab", "leech"], "end": "gorged", "near": 60.0},
	],
]

const OPENS := {
	"stuck": {"t": 2.1, "spot": "any", "pose": "stuck"},        # the spade is in to the shoulder
	"winded": {"t": 1.7, "spot": "front", "pose": "winded"},    # leaning on it, her mask up
	"gorged": {"t": 2.3, "spot": "any", "pose": "gorged"},      # the drum is full and she is drunk on it
	"spill": {"t": 2.8, "spot": "any", "pose": "stun"},         # shot while she drank: it all comes out
}
const SAY := ["Plenty of room down there. Let me show you.", "You hear them? They want company."]
const BLOOD := Color(1.0, 0.22, 0.30)
const LAMP := Color(1.0, 0.68, 0.34)
const GLOOM := [Vector2(-0.32, -0.16), Vector2(0.0, -0.10), Vector2(0.32, -0.16), Vector2(-0.30, 0.32), Vector2(0.0, 0.34), Vector2(0.30, 0.32)]
const PULL := 262.0              # how far the Leech holds on
const SIP := 0.25                # s between mouthfuls
const SIP_DMG := 6.0
const SIP_HP := 0.008            # of her health back, each
const SPILL := 0.045             # of her health shot out of her while she drinks
const CHASE := 158.0             # how fast the ground moves
const CHASE_T := 1.15
const RISE_T := 0.55
const RISE_R := 40.0
const RISE_DMG := 46.0
const GRAVE_R := 27.0
const GRAVE_DMG := 38.0

var drain := {}                  # {t, tick, took}: the Leech has hold of you
var dig := {}                    # {t, up}: she is under the floor
var fill := 0.0                  # how full the drum is, 0..1
var lamps: Array = []            # lantern foots, put out as it goes
var graves: Array = []           # boxes shoved up out of the floor: {p, t, a}
var work_p := Vector2.ZERO
var wet := 0.0

func _init(duel):
	super(duel)
	gate = "vx_ivy_gate"
	col = Color("#ff7a86")
	glow_ = BLOOD
	hang("hips", Vector3(-2.6, -2.6, 5.6), Vector3(-1, -0.25, 0), 5.4, ["tail", "tail", "tail_end"])
	hang("hips", Vector3(-2.6, 2.6, 5.6), Vector3(-1, 0.25, 0), 5.4, ["tail", "tail", "tail_end"])
	hang("head", Vector3(-3.4, 0, 6.4), Vector3(-1, 0, 0), 6.0, ["hair", "hair_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	var T: float = s.T
	var spots := [Vector2(-0.30, -0.18), Vector2(0.30, -0.18), Vector2(-0.18, 0.20), Vector2(0.18, 0.20), Vector2(-0.38, 0.22), Vector2(0.38, 0.22), Vector2(0.0, -0.02)]
	var k := 0
	for f in spots:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-10, 10), rnd(-6, 6))
		if room_for(p):
			block(p, Vector2(26, 13), "vx_ivy_stone_%d" % (k % 3), "vx_ivy_stone_x")
			decals.append(["vx_ivy_pit", p + Vector2(0, 40), rnd(-0.12, 0.12)])
		k += 1
	work_p = c + Vector2(0, -r.size.y * 0.5 + T * 2.2)
	decals.append(["vx_ivy_pit", work_p + Vector2(0, 10), PI * 0.5])
	for f in [Vector2(-0.12, -0.40), Vector2(0.13, -0.41), Vector2(-0.42, -0.08)]:
		stand.append(["vx_ivy_box", c + r.size * f, rnd(-0.5, 0.5)])
	for f in [Vector2(-0.24, -0.36), Vector2(0.26, -0.36), Vector2(-0.44, 0.38), Vector2(0.44, 0.38), Vector2(0.0, 0.30)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 26.0):
			lamps.append(p)
			s.lamps.append(p + Vector2(6, 6))
	d.yaw = -PI * 0.5
	return work_p + Vector2(0, 40)

func lit(i: int) -> bool:
	return gone >= 0.0 or d.phase == 0 or (d.phase == 1 and i % 2 == 0)

func light(lc: Array, p: Vector2) -> Array:
	for i in range(lamps.size()):
		if (lamps[i] as Vector2).distance_to(p) < 14.0 and not lit(i):
			return []
	return [lc[0], float(lc[1]) * [1.0, 0.75, 0.55][d.phase], lc[2]] if not lc.is_empty() else lc

func halt():
	super()
	drain = {}
	dig = {}

func reset():
	super()
	halt()
	graves = []
	fill = 0.0
	s.relight()

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("ivy_laugh", 0.0)

func turned(n: int):
	super(n)
	fill = 0.0
	sound("ivy_scream", 0.0)
	s.relight()                   # the lanterns go, one by one
	for p in lamps:
		s.acts.smoke(p, 34.0, 0.6)
	for bl in blocks:
		if bl.up and rnd(0, 1) < 0.3:
			smash(bl, -6.0)

func over():
	super()
	sound("ivy_scream", 0.0)

func fallen():
	sound("ivy_dig", -2.0)

func opening(k: String):
	super(k)
	if k == "spill":
		fill = 0.0
		sound("ivy_spill", 0.0)
		kick({"lean": -2.0, "side": 1.5})
	elif k == "winded":
		sound("ivy_breath", -4.0)

func closed(k: String):
	super(k)
	if k == "gorged":
		fill = 0.0
	if k == "stuck":
		sound("ivy_rasp", -5.0)
		kick({"lean": -1.4, "z": 20.0})

func away() -> bool:
	return d.mv == "under" and not dig.is_empty()

func showing() -> String:
	return "any" if not drain.is_empty() else ""

func spots() -> Array:
	if o.is_empty():
		return []
	var drum := Body.on_chest(o, DRUM + Vector3(-1, 0, 7))
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(3, 0, 4) * VOX
	return [face] if str(d.opened.get("k", "")) == "winded" else ([drum] if not drain.is_empty() or str(d.opened.get("k", "")) == "gorged" else [face, drum])

func took(dmg: float):
	if drain.is_empty():
		return
	drain.took = float(drain.took) + dmg
	if float(drain.took) > float(d.e.max_hp) * SPILL:
		drain = {}
		var p := Body.on_chest(o, DRUM + Vector3(0, 0, 8))
		for i in range(8):
			s.acts.chips(Vector2(p.x, p.y), Vector2.from_angle(TAU * i / 8.0), 2, p.z, "vx_act_spark", 1.2)
		d.open_up("spill")

func event(n: String):
	match n:
		"whoosh":
			sound("ivy_swish", -1.0)
		"dug":
			sound("ivy_dig", 0.0)
			s.shake = maxf(s.shake, 0.5)
			var c: Vector2 = d.at + fwd() * 44.0
			dust(c, 16.0)
			_clods(c, 5)
			smash_near(c, 14.0)
		"flung":
			sound("ivy_dig", -4.0)
			for i in range(9):
				var a: float = d.yaw + lerpf(-0.5, 0.5, i / 8.0)
				bits.append({"m": "vx_ivy_clod", "p": Vector3(d.at.x, d.at.y, 22.0) + Vector3(cos(a), sin(a), 0) * 24.0, "v": Vector3(cos(a), sin(a), 0) * rnd(150, 250) + Vector3(0, 0, rnd(40, 90)),
					"a": Vector3(a, 0, 0), "w": Vector3(rnd(-6, 6), rnd(-6, 6), 0), "t": 0.0})
			for i in range(5):
				s.acts.smoke(d.at + Vector2.from_angle(d.yaw + rnd(-0.4, 0.4)) * rnd(40, 100), 14.0, 1.0, true)
		"latch":
			var y: Vector2 = d.to_you()
			if y.length() < PULL and s.los(d.at, s.player.p) and absf(angle_difference(d.yaw, y.angle())) < 0.5:
				if float(s.player.roll) > 0.0:
					d.dodged()
				else:
					drain = {"t": 0.0, "tick": 0.0, "took": 0.0}
					sound("ivy_latch", 0.0)
			if drain.is_empty():
				d.mt = 2.75
		"sated":
			drain = {}
		"going":
			sound("ivy_dig", -2.0)
			dust(d.at, 14.0, 8)
		"gone":
			dig = {"t": 0.0, "up": false}
			_clods(d.at, 6)
		"knock":
			sound("ivy_dig", 0.0)
			s.shake = maxf(s.shake, 0.6)
			dust(d.at + fwd() * 24.0, 14.0)
		"grave":
			sound("ivy_knock", -2.0)
			mark(lead(0.32), GRAVE_R, 0.62, GRAVE_DMG, "grave", 70.0)

func _clods(c: Vector2, n: int):
	for i in range(n):
		bit("vx_ivy_clod", Vector3(c.x, c.y, 6.0), rnd(30.0, 80.0))

func landed_on(m: Dictionary):
	match str(m.k):
		"grave":
			graves.append({"p": m.p, "t": 0.0, "a": rnd(-0.4, 0.4)})
			sound("ivy_dig", -3.0)
			s.shake = maxf(s.shake, 0.35)
			dust(m.p, 14.0, 8)
			_clods(m.p, 4)
			smash_near(m.p, 8.0)
		"rise":
			sound("ivy_dig", 1.0)
			sound("ivy_laugh", -4.0)
			s.shake = maxf(s.shake, 0.6)
			dust(m.p, 20.0, 12)
			_clods(m.p, 9)
			smash_near(m.p, 14.0)
			dig = {}
			feet = []

func tick(n: String, _mt: float, dt: float) -> bool:
	if n == "leech" and not drain.is_empty():
		_sip(dt)
	if n == "under" and not dig.is_empty():
		_burrow(dt)
		d.mt = 0.60                  # the clock waits for her to come up
		return true
	return false

func _sip(dt: float):
	drain.t = float(drain.t) + dt
	d.turn_to(d.to_you().angle(), 3.0, dt)
	if float(s.player.roll) > 0.0 or d.to_you().length() > PULL + 24.0 or not s.los(d.at, s.player.p):
		if float(s.player.roll) > 0.0:
			d.dodged()
		drain = {}
		sound("ivy_snap", 0.0)
		kick({"lean": -1.2, "turn": 1.0})
		d.mt = 3.0
		return
	drain.tick = float(drain.tick) - dt
	if float(drain.tick) <= 0.0:
		drain.tick = SIP
		s.hurt_player(d.bite(SIP_DMG), d.at, true)
		fill = minf(1.0, fill + 0.13)
		var top: float = float(d.e.max_hp) * (1.0 if d.phase == 0 else float(d.CUTS[d.phase - 1]))
		d.e.hp = minf(top, float(d.e.hp) + float(d.e.max_hp) * SIP_HP)

func _burrow(dt: float):
	dig.t = float(dig.t) + dt
	if not dig.up:
		var y: Vector2 = lead(0.18) - d.at
		var far := minf(y.length(), CHASE * (1.0 + 0.12 * d.phase) * minf(1.0, float(dig.t) * 4.0) * dt)
		d.at = (d.at + y.normalized() * far).clamp(d.box.position + Vector2(18, 20), d.box.end - Vector2(18, 14))
		d.yaw = lerp_angle(d.yaw, y.angle(), minf(1.0, dt * 8.0))
		if fmod(float(dig.t), 0.09) < dt:
			s.acts.smoke(d.at, 4.0, 0.5, true)
			sound("ivy_shovel", -12.0)
		if float(dig.t) > CHASE_T or (y.length() < 6.0 and float(dig.t) > 0.5):
			dig.up = true
			mark(d.at, RISE_R, RISE_T, RISE_DMG, "rise", 120.0)
			sound("ivy_hum", -5.0)

func due(p: Vector2) -> float:
	var t := super(p)
	if d.mv == "leech":
		if drain.is_empty() and d.mt < 0.9 and d.to_you().length() < PULL and s.los(d.at, p):
			t = minf(t, 0.92 - d.mt)
		elif float(drain.get("t", 0.0)) > 0.35:
			t = 0.0
	return t

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, (work_p - d.at).angle(), minf(1.0, dt * 4.0))
	var u := fmod(float(s.t), 1.9) / 1.9
	show_("work_down" if u < 0.42 else "work_up")
	if u < 0.42 and wet <= 0.0:
		wet = 1.0
		if s.player.p.distance_to(d.at) < 420.0:
			sound("ivy_shovel", -10.0 - s.player.p.distance_to(d.at) * 0.02)
	elif u > 0.6 and wet > 0.0:
		wet = 0.0
		var a: float = d.yaw + 1.2
		bits.append({"m": "vx_ivy_clod", "p": Vector3(d.at.x, d.at.y, 24.0), "v": Vector3(cos(a) * 80.0, sin(a) * 80.0, 60.0), "a": Vector3.ZERO, "w": Vector3(3, 4, 0), "t": 0.0})
		if bits.size() > 40:
			bits = bits.slice(-30)

func step(dt: float):
	super(dt)
	for x in graves:
		x.t = float(x.t) + dt
	graves = graves.filter(func(x): return float(x.t) < 1.5)
	if bits.size() > 70:
		bits = bits.slice(-60)

func posed(dt: float):
	if d.mv in ["sweep", "back", "stab", "dig", "under"] and dt > 0.0 and not away() and d.mt > 0.3:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var out: Array = []
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	out.append(["vx_ivy_spade", hr, Limbs.aim(hd, (o.way as Basis).x if absf(hd.z) > 0.7 else Vector3(0, 0, 1)), GRIP, 0.0, hr + hd * 8.0 * VOX])
	out.append(["vx_ivy_gun", o.ha_l, Limbs.aim(o.gd), Vector3(-0.2, 0, 1.6), 0.3, (o.ha_l as Vector3) + (o.gd as Vector3) * 4.0 * VOX])
	var ch: Basis = o.chest
	var k := 2 if fill > 0.6 else (1 if fill > 0.15 or not drain.is_empty() else 0)
	out.append(["vx_ivy_tank_%d" % k, (o.waist as Vector3) + ch * DRUM * VOX, ch, Vector3.ZERO, 0.0, Body.on_chest(o, DRUM + Vector3(0, 0, 7))])
	return out

func draw_more(v):
	var tt := float(s.t)
	for i in range(lamps.size()):
		var p: Vector2 = lamps[i]
		var on := lit(i)
		v.put("vx_ivy_lantern" if on else "vx_ivy_lantern_x", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if on:
			v.add_light(p + Vector2(5, 10), 34.0, 130.0, LAMP, 1.2 + 0.12 * sin(tt * 9.0 + i * 2.0))
	for f in GLOOM:                              # a little light from high up, so the floor reads
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * f, 90.0, 230.0, Color(1.0, 0.84, 0.62), [0.95, 0.75, 0.55][d.phase])
	for x in graves:                          # a box stands up out of the ground, and goes back
		var u: float = x.t
		var up := 34.0 * (clampf(u / 0.12, 0.0, 1.0) if u < 0.8 else 1.0 - clampf((u - 0.8) / 0.6, 0.0, 1.0))
		var way := Basis(Vector3(0, 0, 1), PI * 0.5 + float(x.a)) * Basis(Vector3(0, 1, 0), 0.12) * Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(1, 0, 0), PI * 0.5)
		v.put_limb("vx_ivy_box", Vector3(x.p.x, x.p.y, up - 24.0), way, Vector3(0, 0, 5), 1.0, 0.0, (x.p as Vector2).y, 0.0)
		v.add_light(x.p, 14.0, 70.0, BLOOD, 1.2 * (1.0 - u / 1.5))
	if away():
		v.put("vx_ivy_mound", d.at, d.yaw, 1.0 if not dig.up else 1.0 + 0.25 * sin(tt * 40.0) * 0.3, Color(0, 0, 0, 1), 0.0, d.at.y)
		v.add_light(d.at, 10.0, 70.0, BLOOD, 0.9)
		return
	if o.is_empty():
		return
	var tank := Body.on_chest(o, DRUM + Vector3(0, 0, 7))
	v.add_light(Vector2(tank.x, tank.y + 8.0), tank.z, 36.0 + 40.0 * fill, BLOOD, 0.3 + 0.7 * fill)
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(8, 0, 5) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 26.0, BLOOD, 0.45 + 0.15 * d.phase)
	if d.mv == "leech":
		var m: Vector3 = (o.ha_l as Vector3) + (o.gd as Vector3) * 10.0 * VOX
		var k := clampf(d.mt / 0.88, 0.0, 1.0)
		v.add_light(Vector2(m.x, m.y), m.z, 30.0 + 50.0 * k, BLOOD, 1.5 * k)
		if not drain.is_empty():
			var col_: Color = v.energy(BLOOD, -0.1)
			Energy.bolt(v, Vector2(m.x, m.y), s.player.p, col_, int(tt * 16.0), 0.9, m.z, 6.0, s.player.p.y + 3.0, 18.0)
			Energy.bolt(v, Vector2(m.x, m.y), s.player.p, col_, int(tt * 16.0) + 50, 0.5, m.z, -4.0, s.player.p.y + 3.0, 14.0)
			for i in range(4):                       # what it takes goes up the line
				var u := fmod(tt * 1.7 + i * 0.25, 1.0)
				var p: Vector2 = (s.player.p as Vector2).lerp(Vector2(m.x, m.y), u)
				Energy.orb(v, p, 4.0, col_, tt + i, lerpf(16.0, m.z, u), p.y + 6.0)
				v.add_light(p, 18.0, 46.0, BLOOD, 1.0)

func draw_marks(ci: CanvasItem, _tan_v: float):
	if d.mv == "leech" and d.mt < 0.9:
		var far := minf(PULL, reach_of(d.at, d.yaw, PULL))
		lane(ci, d.at, d.yaw, far, 10.0, d.mt / 0.9)
