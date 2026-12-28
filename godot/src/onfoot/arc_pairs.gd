extends RefCounted
## The energy blade and shield that wake up when you wear all of a set of
## Relic armour (helmet, body and legs), for any place you fight on foot
## (scene.pair). PAIRS says which sets have one: Angus wants them only on the
## top tier, on sets no shop sells: a named boss's (bosses.gd), or made on your
## own bench from a giant beast's parts (`made` in suits.gd).
## Models are vx_ap_<set>_* from art/voxel/pipeline/arc_pairs.py; the light is
## a hologram (put_limb() with an energy() tint).
##
## Your guns stay what they were, and the two sides feed each other: rounds
## that hit charge the shield (fed()), cuts that hit load the gun (_load()).
##
##   melee    draw the pair (and call a planted shield back); again: put away
##   fire     cut: three in a row, the last one the heavy one
##   aim      hold the shield up: nothing from the front gets through while it
##            has charge. Out of charge it breaks, and comes back at BACK
##   fire, shield up     what `rush` says: charge into them, a long lunge,
##                       or a cut all the way round you
##   reload   what `special` says:
##     plant    stand the shield on the floor and take your gun: it stops
##              their rounds and lets yours through until its charge is gone
##     plates   every PLATE_AT of damage blocked lights a plate; loose them
##              all at whoever is near your aim. The shield has a hole for
##              each one until it grows back
##     throw    send the shield: it goes from one to the next, three at most,
##              and comes back
##     split    the blade comes apart into two that swing out wide and back
##     hurl     the spear: through everyone in a line, and back to your hand
##              through them again. The shield stays on your arm
##     dome, burrow, arms, leap, erupt, roots    the giants' (giant_arts.gd)
##   `turns`: a shield raised in the last TIMED seconds sends rounds back
##   a gun key, or the next gun   back to the gun
##
## The scene asks: guard() in hurt_player(), stops() for each enemy round,
## pose() for how you stand, pace(), held() (is the aim button ours?).

const Limbs := preload("res://src/art/limbs.gd")
const HitShape := preload("res://src/core/hit_shape.gd")
const Body := preload("res://src/onfoot/duels/body.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Arts := preload("res://src/onfoot/giant_arts.gd")

## cuts: [[dmg, s, reach, half arc, push, breaks guards]]. arc: how far round
## the front the shield covers; cost: charge a point of damage takes off it.
const PAIRS := {
	"dread": {"col": "#ff2410", "rush": "ram", "special": "plant", "arc": 1.15, "cost": 0.75, "slow": 0.5, "grip": 12.0,
		"cuts": [[44.0, 0.46, 36.0, 1.2, 10.0, false], [44.0, 0.46, 36.0, 1.2, 10.0, false], [84.0, 0.74, 40.0, 1.5, 26.0, true]],
		"does": "Charge through a whole group, or stand the shield up as cover and shoot from behind it."},
	"mirage": {"col": "#1fa4ff", "rush": "ram", "special": "throw", "arc": 1.05, "cost": 0.85, "slow": 0.6, "grip": 13.0,
		"cuts": [[34.0, 0.36, 38.0, 1.1, 6.0, false], [34.0, 0.36, 38.0, 1.1, 6.0, false], [66.0, 0.56, 42.0, 1.4, 16.0, true]],
		"does": "Throw the shield: it jumps between three of them and comes back to your arm."},
	"shade": {"col": "#a24dff", "rush": "spin", "special": "split", "turns": true, "arc": 0.8, "cost": 1.15, "slow": 0.75, "grip": 12.5,
		"cuts": [[25.0, 0.27, 38.0, 1.1, 3.0, false], [25.0, 0.27, 38.0, 1.1, 3.0, false], [48.0, 0.42, 42.0, 1.6, 8.0, false]],
		"does": "Raise the shield just in time and their shots go back to them. The blade splits in two when you throw it."},
	"mantis": {"col": "#7dff2e", "rush": "lunge", "special": "plates", "arc": 0.95, "cost": 0.95, "slow": 0.62, "grip": 12.0,
		"cuts": [[27.0, 0.30, 38.0, 1.0, 4.0, false], [27.0, 0.30, 38.0, 1.0, 4.0, false], [52.0, 0.46, 52.0, 0.4, 8.0, false]],
		"does": "What the shield blocks lights its plates. Loose them at whoever is near your aim."},
	# spear: it thrusts, its last cut goes round; hilt: where it is held, in world voxels
	"strategos": {"col": "#ff7a1a", "rush": "ram", "special": "hurl", "spear": true, "arc": 1.1, "cost": 0.8, "slow": 0.55, "grip": 27.0, "hilt": 0.0,
		"cuts": [[33.0, 0.37, 54.0, 0.45, 5.0, false], [33.0, 0.37, 54.0, 0.45, 5.0, false], [66.0, 0.62, 50.0, 1.4, 20.0, true]],
		"does": "Throw the spear through a whole line of them. It comes back to your hand, and hits them again on the way."},
	# the giants' own, made on your bench (giant_arts.gd)
	"greatworm": {"col": "#ff9d1c", "rush": "ram", "special": "burrow", "arc": 1.05, "cost": 0.85, "slow": 0.6, "grip": 12.5,
		"cuts": [[36.0, 0.40, 38.0, 1.1, 6.0, false], [36.0, 0.40, 38.0, 1.1, 6.0, false], [68.0, 0.58, 42.0, 1.4, 16.0, true]],
		"does": "Burrow with it in your hands: under the floor nothing can see or hurt you, and you burst up beneath your enemies."},
	"hillback": {"col": "#b2ee34", "rush": "ram", "special": "dome", "arc": 1.3, "cost": 0.6, "slow": 0.45, "grip": 12.5,
		"cuts": [[47.0, 0.50, 36.0, 1.2, 12.0, false], [47.0, 0.50, 36.0, 1.2, 12.0, false], [90.0, 0.80, 42.0, 1.5, 30.0, true]],
		"does": "Plant the shield and it grows into a dome all round you: their shots stop on it, yours go through."},
	"kraken": {"col": "#17e6cc", "rush": "spin", "special": "arms", "arc": 1.0, "cost": 0.95, "slow": 0.68, "grip": 12.5,
		"cuts": [[28.0, 0.31, 42.0, 1.2, 3.0, false], [28.0, 0.31, 42.0, 1.2, 3.0, false], [54.0, 0.46, 50.0, 1.5, 8.0, false]],
		"does": "Arms burst out of the floor and hold up to four enemies where they stand."},
	"stormray": {"col": "#8cc2ff", "rush": "lunge", "special": "leap", "arc": 0.85, "cost": 1.1, "slow": 0.78, "grip": 12.5,
		"cuts": [[26.0, 0.28, 38.0, 1.1, 3.0, false], [26.0, 0.28, 38.0, 1.1, 3.0, false], [50.0, 0.43, 50.0, 0.4, 8.0, false]],
		"does": "Leap over the whole fight. Lightning strikes where you land and jumps on to whoever stands near."},
	"stoneray": {"col": "#b9e6f2", "rush": "lunge", "special": "leap", "arc": 0.85, "cost": 1.1, "slow": 0.78, "grip": 12.5,
		"cuts": [[26.0, 0.28, 38.0, 1.1, 3.0, false], [26.0, 0.28, 38.0, 1.1, 3.0, false], [50.0, 0.43, 50.0, 0.4, 8.0, false]],
		"does": "Leap over the whole fight. Lightning strikes where you land and jumps on to whoever stands near."},
	"eagleray": {"col": "#5cc8f0", "rush": "lunge", "special": "leap", "arc": 0.85, "cost": 1.1, "slow": 0.78, "grip": 12.5,
		"cuts": [[26.0, 0.28, 38.0, 1.1, 3.0, false], [26.0, 0.28, 38.0, 1.1, 3.0, false], [50.0, 0.43, 50.0, 0.4, 8.0, false]],
		"does": "Leap over the whole fight. Lightning strikes where you land and jumps on to whoever stands near."},
	"crab": {"col": "#ff5512", "rush": "ram", "special": "erupt", "arc": 1.15, "cost": 0.75, "slow": 0.5, "grip": 12.5,
		"cuts": [[41.0, 0.43, 36.0, 1.2, 9.0, false], [41.0, 0.43, 36.0, 1.2, 9.0, false], [80.0, 0.70, 42.0, 1.5, 24.0, true]],
		"does": "Erupt: lava bombs fly all round you and burn where they land."},
	"stilt": {"col": "#ff8412", "rush": "lunge", "special": "roots", "arc": 0.95, "cost": 0.95, "slow": 0.65, "grip": 12.5,
		"cuts": [[30.0, 0.33, 44.0, 1.0, 4.0, false], [30.0, 0.33, 44.0, 1.0, 4.0, false], [58.0, 0.50, 56.0, 0.4, 8.0, false]],
		"does": "Send roots along the floor: they run through a whole line of enemies and pin them there."},
}
const FULL := 100.0
const BACK := 30.0               # a broken shield is up again at this much
const REGROW := 3.5              # charge a second, shield down
const FEED := 0.32               # charge for a point of damage your gun does
const LOAD := 0.10               # of a magazine for each one a cut hits
const AIR := 0.5                 # of a blast still gets round it
const RAM := {"t": 0.34, "v": 420.0, "dmg": 46.0, "r": 30.0, "push": 52.0, "stun": 0.9, "stam": 22.0, "cd": 1.5}
const LUNGE := {"t": 0.22, "v": 460.0, "dmg": 74.0, "r": 26.0, "push": 6.0, "stun": 0.3, "stam": 18.0, "cd": 1.3}
const SPIN := {"t": 0.38, "v": 90.0, "dmg": 52.0, "r": 42.0, "push": 14.0, "stun": 0.3, "stam": 18.0, "cd": 1.4}
const RUSHES := {"ram": RAM, "lunge": LUNGE, "spin": SPIN}
const TIMED := 0.28              # s after it goes up that a shield turns shots
const REST_T := 0.5             # and it must have been down this long before
const TURNED := [30.0, 2.0]      # a round sent back does this much, or this many times its own
const THROW := {"dmg": 36.0, "v": 470.0, "stun": 0.7, "jump": 150.0, "far": 230.0, "n": 3, "cd": 1.6}
const SPLIT := {"dmg": 20.0, "t": 0.95, "far": 150.0, "wide": 46.0, "r": 17.0, "cd": 1.8}
const HURL := {"dmg": 48.0, "back": 28.0, "v": 640.0, "far": 270.0, "rest": 0.18, "r": 10.0, "stun": 0.4, "cd": 1.7}
const PLATES := 6
const PLATE_AT := 11.0           # damage blocked that lights one
const PLATE_T := 2.6             # s to grow one back
const DART := {"dmg": 34.0, "v": 430.0, "turn": 7.0, "life": 1.1, "arc": 1.0, "far": 420.0}
const WIDE := 17.0               # half a planted shield
const PLANT_AT := 34.0
const LEASH := 300.0             # further than this it comes back by itself
const LONG := 1.25              # a blade, times its model
const PX := 0.75                 # a fine voxel in world units
const ARM := 4.2                 # shoulder to elbow and elbow to hand, world voxels
const FORE := 4.4
const SHOULDER := Vector3(0, 6.2, 23.5)

## Hands (forward, right, up, in fine voxels), which way the blade points and
## its edge faces, which way the shield faces.
const REST := {"rh": Vector3(6, 10, 14), "bd": Vector3(0.75, 0.3, -0.35), "be": Vector3(0, 0, -1), "lh": Vector3(8, -8, 17), "sd": Vector3(1, -0.45, 0)}
const UP := {"rh": Vector3(-1, 12, 15), "bd": Vector3(0.35, 0.95, 0.1), "be": Vector3(1, 0, 0.5), "lh": Vector3(12, -1, 19), "sd": Vector3(1, 0, 0.06)}
## The same for a spear: stood beside you, and laid level by the shield.
const SPEAR_REST := {"rh": Vector3(4, 13, 15), "bd": Vector3(0.05, 0.1, 1), "be": Vector3(1, 0, 0), "lh": Vector3(8, -8, 17), "sd": Vector3(1, -0.45, 0)}
const SPEAR_UP := {"rh": Vector3(-2, 10, 20), "bd": Vector3(1, -0.08, 0.04), "be": Vector3(0, 0, -1), "lh": Vector3(12, -3, 18), "sd": Vector3(1, 0, 0.06)}
const RUSH := {"rh": Vector3(-6, 10, 19), "bd": Vector3(-0.8, 0.45, 0.3), "be": Vector3(0, 0, -1), "lh": Vector3(14, 0, 19), "sd": Vector3(1, 0, 0.1)}
const THRUST0 := {"rh": Vector3(-2, 9, 19), "bd": Vector3(1, 0, 0.05), "be": Vector3(0, 0, -1), "lh": Vector3(8, -8, 18), "sd": Vector3(0.8, -0.6, 0)}
const THRUST1 := {"rh": Vector3(16, 2, 20), "bd": Vector3(1, 0, 0), "be": Vector3(0, 0, -1), "lh": Vector3(0, -11, 17), "sd": Vector3(0.3, -1, 0)}

## Over the fight, blade high, and coming down on it.
const OVER := {"rh": Vector3(-2, 7, 30), "bd": Vector3(-0.3, 0.1, 1), "be": Vector3(1, 0, 0.2), "lh": Vector3(6, -10, 22), "sd": Vector3(0.7, -0.6, -0.2)}
const DOWN := {"rh": Vector3(12, 3, 12), "bd": Vector3(0.7, 0, -0.7), "be": Vector3(0.7, 0, 0.7), "lh": Vector3(2, -12, 20), "sd": Vector3(0.4, -0.9, 0)}

var s                            # the scene
var g
var key := ""                    # the set you have all of, "" for none
var out := false                 # in your hands
var block := false
var up_t := 0.0                  # s the shield has been up
var down_t := 9.0                # or down
var timed := false               # it was down long enough to turn shots
var charge := FULL
var broken := false
var cut := {}                    # {n, t, dur, hit}
var next := 0
var next_t := 0.0                # s left to carry a run of cuts on
var rush := {}                   # {t, dir, hits, k}
var rush_cd := 0.0
var planted := {}                # {p, a, t, hit}
var plates: Array = []           # each 0 dark, 1 lit, below 0: s until it is back
var blocked := 0.0
var flying: Array = []           # what you threw: {p, t, side, far, dir, hits, to, n}
var throw_cd := 0.0
var wake := 0.0                  # 0 to 1: the light coming on
var open := 0.0                  # and the shield spreading as you raise it
var hit := 0.0                   # it was just struck
var darts: Array = []            # {p, v, t, e, a}
var sound_t := -9.0
var now := REST.duplicate()      # the pose, eased
var arcs: Array = []             # {t, n, flip, a, r}
var back := false                # it comes out again when you come up
var arts = null                  # what a giant's set does (giant_arts.gd)

func _init(scene):
	s = scene
	plates.resize(PLATES)
	plates.fill(0.0)

## The set whose blade and shield this look wakes, or "".
static func of(lk: Dictionary) -> String:
	var k := str(lk.get("torso", ""))
	return k if PAIRS.has(k) and str(lk.get("helmet", "")) == k and str(lk.get("legs", "")) == k else ""

## For a shop card or the wardrobe: what all of this set gives you.
static func text(k: String) -> String:
	return "" if not PAIRS.has(k) else "Whole set: %s. %s" % [title(k).replace("energy", "an energy"), str(PAIRS[k].does)]

static func title(k: String) -> String:
	return "energy %s and shield" % arm(k)

## What it holds in its right hand: "blade" or "spear".
static func arm(k: String) -> String:
	return "spear" if PAIRS.get(k, {}).get("spear", false) else "blade"

func kit() -> Dictionary:
	return PAIRS.get(key, {})

func col() -> Color:
	return Color(str(kit().get("col", "#ffffff")))

func _snd(n: String, db: float):
	if s.t - sound_t > 0.05:
		sound_t = s.t
		g.audio.play(n, Vector2.ZERO, db)

# ------------------------------------------------------------ what you press

## The melee key. True when it was ours to answer.
func toggle() -> bool:
	if key == "" or s.dead or float(s.player.roll) > 0.0 or s.might.busy():
		return false                 # (under the floor the key brings you up: powers.gd)
	if flying_high():
		return true
	if out:
		away()
		s.player.cool = 0.2
	else:
		out = true
		wake = 0.0
		planted = {}
		next = 0
		cut = {}
		s.player.reload = 0.0
		s.player.burst_left = 0
		s.tricks.swapped()
	g.audio.play("equip", Vector2.ZERO, -6.0)
	return true

func away():
	out = false
	block = false
	cut = {}
	rush = {}

## Aim is held or not: while the pair is out that is the shield. Returns
## whether you are aiming a gun.
func held(aiming: bool) -> bool:
	if not out:
		return aiming
	block = aiming and not broken and not _gone("throw") and not flying_high() and float(s.player.roll) <= 0.0
	return false

func attack() -> bool:
	if s.dead or float(s.player.roll) > 0.0 or not rush.is_empty() or not cut.is_empty():
		return false
	if _gone("split") or _gone("hurl") or flying_high():
		return false
	if block:
		return _rush()
	var c: Array = kit().cuts[next]
	cut = {"n": next, "t": 0.0, "dur": float(c[1]), "hit": false}
	s.player.last_shot = s.t
	_snd("foot_whizz", -3.0)
	return true

func _rush() -> bool:
	var k: Dictionary = RUSHES[str(kit().rush)]
	if rush_cd > 0.0:
		return false
	if s.player.has("stam"):
		if float(s.player.stam) < float(k.stam):
			return false
		s.player.stam = float(s.player.stam) - float(k.stam)
		s.player.stam_t = s.t
	rush = {"t": 0.0, "dir": s.aim, "hits": [], "k": k}
	rush_cd = float(k.cd)
	s.player.last_shot = s.t
	g.audio.play("gun_thump", Vector2.ZERO, -6.0)
	return true

## The reload key, with the pair out.
func special():
	if not cut.is_empty() or not rush.is_empty() or float(s.player.roll) > 0.0:
		return
	match str(kit().special):
		"plant": _plant()
		"dome":
			_plant()
			if not planted.is_empty():
				planted.p = s.player.p + s.aim * 14.0 if s.floor_at(s.player.p + s.aim * 14.0) else s.player.p
				arts.grow()
		"burrow":
			if s.might.can(float(s.might.kit.COST)):
				away()
				back = true
			s.might.press()
		"arms", "leap", "erupt", "roots": arts.use(str(kit().special))
		"plates": _loose()
		"hurl": _hurl()
		_: _throw()

## In the middle of a Storm ray's leap?
func flying_high() -> bool:
	return arts != null and arts.busy()

## Is the thrown half of the pair still in the air?
func _gone(what: String) -> bool:
	return not flying.is_empty() and str(kit().special) == what

func _throw():
	var split := str(kit().special) == "split"
	if throw_cd > 0.0 or not flying.is_empty() or (broken and not split):
		_snd("clamp", -14.0)
		return
	var k: Dictionary = SPLIT if split else THROW
	throw_cd = float(k.cd)
	var far := 20.0
	while far < float(k.far) and s.los(s.player.p, s.player.p + s.aim * (far + 10.0)):
		far += 10.0
	for sd in ([1.0, -1.0] if split else [0.0]):
		flying.append({"p": s.player.p + s.aim * 10.0, "t": 0.0, "side": sd, "far": far, "dir": s.aim, "hits": [], "to": null, "n": 0})
	if not split:
		block = false
		flying[0].to = _next_for(flying[0], float(k.far))
	s.player.last_shot = s.t
	g.audio.play("foot_whizz", Vector2.ZERO, 0.0)

## The spear goes where you point, as far as the room lets it.
func _hurl():
	if throw_cd > 0.0 or not flying.is_empty():
		_snd("clamp", -14.0)
		return
	throw_cd = float(HURL.cd)
	flying.append({"p": s.player.p + s.aim * 10.0, "t": 0.0, "side": 0.0, "far": float(HURL.far), "dir": s.aim, "hits": [], "to": null, "n": 0})
	s.player.last_shot = s.t
	g.audio.play("foot_whizz", Vector2.ZERO, 0.0)

## Out until it has gone far enough or meets a wall, a moment there, then home:
## whoever it passes is hit once each way.
func _step_spear(f: Dictionary, dt: float):
	var was: Vector2 = f.p
	if int(f.n) == 1:                      # stuck fast; f.t runs from when it struck
		if float(f.t) >= float(HURL.rest):
			f.n = 2
			f.hits = []
		return
	var home := int(f.n) == 2
	if home:
		f.p = was.move_toward(s.player.p, float(HURL.v) * dt)
		if (f.p as Vector2).distance_to(s.player.p) > 1.0:
			f.dir = (f.p - s.player.p).normalized()      # it comes butt first
	else:
		var np: Vector2 = was + (f.dir as Vector2) * float(HURL.v) * dt
		if s.los(was, np):
			f.p = np
		f.far = float(f.far) - float(HURL.v) * dt
		if f.p != np or float(f.far) <= 0.0:
			f.n = 1
			f.t = 0.0
			if f.p != np:
				s.sparks.append({"p": f.p, "t": 0.25, "col": col()})
				_snd("clamp", -6.0)
	for i in range(s.enemies.size()):
		var e: Dictionary = s.enemies[i]
		if e.dead or e.get("surrendered", false) or f.hits.has(i):
			continue
		var at := Geometry2D.get_closest_point_to_segment(e.p, was, f.p)
		if (e.p as Vector2).distance_to(at) < float(HURL.r) + float(e.get("r", 10.0)) * 0.5 and s.los(at, e.p):
			f.hits.append(i)
			_thrown_hit(e, float(HURL.back if home else HURL.dmg), at - (f.dir as Vector2) * (-10.0 if home else 10.0), 0.0 if home else float(HURL.stun))
	if home and (f.p as Vector2).distance_to(s.player.p) < 8.0:
		f.n = -1
		_snd("equip", -8.0)

## Who the thrown shield goes for next: the first by your aim, then the nearest.
func _next_for(f: Dictionary, far: float):
	var best = null
	var score := INF
	for i in range(s.enemies.size()):
		var e: Dictionary = s.enemies[i]
		var d: Vector2 = e.p - f.p
		if e.dead or e.get("surrendered", false) or f.hits.has(i) or d.length() > far or not s.los(f.p, e.p):
			continue
		var off := absf(angle_difference((f.dir as Vector2).angle(), d.angle()))
		if int(f.n) == 0 and off > 0.6:
			continue
		var w := d.length() * (1.0 + off * 3.0 if int(f.n) == 0 else 1.0)
		if w < score:
			score = w
			best = i
	return best

func _plant():
	if broken:
		return
	var at: Vector2 = s.player.p + s.aim * PLANT_AT
	if not s.floor_at(at) or not s.los(s.player.p, at):
		at = s.player.p + s.aim * 12.0
	planted = {"p": at, "a": s.aim.angle(), "t": 0.0, "hit": 0.0}
	away()
	s.player.cool = 0.15
	s.acts.smoke(at, 2.0, 0.6, true)
	g.audio.play("clamp", Vector2.ZERO, 0.0)

func lit() -> int:
	return plates.filter(func(q): return float(q) > 0.0).size()

func _loose():
	var n := lit()
	if n == 0:
		_snd("clamp", -14.0)
		return
	var near: Array = []
	for e in s.enemies:
		var d: Vector2 = e.p - s.player.p
		if not e.dead and not e.get("surrendered", false) and d.length() < float(DART.far) and absf(angle_difference(s.aim.angle(), d.angle())) < float(DART.arc) and s.los(s.player.p, e.p):
			near.append(e)
	near.sort_custom(func(a, b): return absf(angle_difference(s.aim.angle(), (a.p - s.player.p).angle())) < absf(angle_difference(s.aim.angle(), (b.p - s.player.p).angle())))
	near = near.slice(0, 3)
	var j := 0
	for i in range(PLATES):
		if float(plates[i]) <= 0.0:
			continue
		var fan: float = (j - (n - 1) * 0.5) * 0.22
		darts.append({"p": s.player.p + s.aim.rotated(fan) * 14.0, "v": s.aim.rotated(fan) * float(DART.v), "t": 0.0, "e": near[j % near.size()] if not near.is_empty() else null})
		plates[i] = -PLATE_T - 0.35 * j
		j += 1
	s.player.last_shot = s.t
	s.alert_near(s.player.p, s.hear_r() * 0.6)
	g.audio.play("gun_plasma", Vector2.ZERO, -3.0)

# ------------------------------------------------------------ what it stops

## The share of the shield that isn't there: a hole for each plate gone.
func holes() -> float:
	return plates.filter(func(q): return float(q) < 0.0).size() / float(PLATES + 1) if str(kit().get("special", "")) == "plates" else 0.0

## Damage on its way to you: what is left of it behind the shield.
func guard(dmg: float, from: Vector2, air := false) -> float:
	if flying_high():
		return 0.0
	if arts != null and arts.inside(s.player.p) and not arts.inside(from):
		planted.hit = 1.0
		var held_off := minf(dmg * (AIR if air else 1.0), charge / float(kit().cost))
		_take(held_off * float(kit().cost))
		return dmg - held_off
	if not out or broken or not (block or not rush.is_empty()):
		return dmg
	var a: float = (from - s.player.p).angle()
	if absf(angle_difference(s.aim.angle(), a)) > float(kit().arc):
		return dmg
	hit = 1.0
	if kit().has("turns") and not air and up_t < TIMED and (timed if up_t > 0.0 else down_t >= REST_T):
		_turn(dmg, from)
		return 0.0
	var stop: float = dmg * (1.0 - holes()) * (AIR if air else 1.0)
	stop = minf(stop, charge / float(kit().cost))
	_take(stop * float(kit().cost))
	if str(kit().special) == "plates":
		blocked += stop
		while blocked >= PLATE_AT:
			blocked -= PLATE_AT
			var i := plates.find(0.0)
			if i >= 0:
				plates[i] = 1.0
	s.sparks.append({"p": s.player.p + Vector2.from_angle(a) * 14.0, "t": 0.2, "col": col()})
	_snd("clamp", -7.0)
	s.shake = maxf(s.shake, 0.12)
	return dmg - stop

## Raised just in time: it costs nothing, and a shot goes back where it came from.
func _turn(dmg: float, from: Vector2):
	var to: Vector2 = from - s.player.p
	s.sparks.append({"p": s.player.p + to.normalized() * 14.0, "t": 0.35, "col": Color.WHITE})
	g.audio.play("clamp", Vector2.ZERO, -1.0)
	s.shake = maxf(s.shake, 0.2)
	if to.length() > 45.0:
		s.bullets.append({"p": s.player.p + to.normalized() * 14.0, "v": to.normalized() * 620.0, "dmg": maxf(TURNED[0], dmg * TURNED[1]), "player": true, "life": 1.0, "col": col(), "shot": "tracer"})

func _take(n: float):
	charge = maxf(0.0, charge - n)
	if charge > 0.01:
		return
	charge = 0.0
	broken = true
	block = false
	var at: Vector2 = planted.p if not planted.is_empty() else s.player.p + s.aim * 12.0
	planted = {}
	s.acts.chips(at, -s.aim, 14, 14.0, "vx_act_spark")
	g.audio.play("break", Vector2.ZERO, 0.0)
	g.notify("Your shield is out: hit people with your gun to charge it", Color("#ffb347"))

## Does the shield you stood on the floor stop this round?
func stops(b: Dictionary, np: Vector2) -> bool:
	if planted.is_empty():
		return false
	var side := Vector2.from_angle(float(planted.a) + PI * 0.5) * WIDE
	var x = arts.meets(b.p, np) if str(kit().special) == "dome" else Geometry2D.segment_intersects_segment(b.p, np, planted.p - side, planted.p + side)
	if x == null:
		return false
	planted.hit = 1.0
	s.sparks.append({"p": x, "t": 0.2, "col": col()})
	_snd("clamp", -9.0)
	_take(float(b.dmg) * float(kit().cost))
	return true

## A round of yours hit someone for this much.
func fed(dmg: float):
	if key == "":
		return
	charge = minf(FULL, charge + dmg * FEED)

## A cut landed: some of a magazine back in the gun you carry.
func _load(hits: int):
	if hits <= 0 or g.personal.st().guns.is_empty():
		return
	var mag := int(s.stats().mag)
	s.player.ammo = mini(maxi(mag, int(s.player.ammo)), int(s.player.ammo) + maxi(1, int(roundf(mag * LOAD))) * hits)

## Your feet off the floor.
func lift() -> float:
	return 0.0 if arts == null else arts.lift()

func pace() -> float:
	if flying_high():
		return 0.0
	if not out:
		return 1.0
	return float(kit().slow) if block else (0.75 if not cut.is_empty() else 1.0)

# ------------------------------------------------------------------- step

func step(dt: float):
	g = s.g
	if g == null or dt <= 0.0:
		return
	var was := key
	key = "" if s.dead or not s.player_look().is_empty() else of(g.personal.look())
	if key != was:
		away()
		planted = {}
		darts.clear()
		flying.clear()
		plates.fill(0.0)
		back = false
		if arts != null:
			arts.off()
		arts = Arts.new(self) if Arts.NAMES.has(str(kit().get("special", ""))) else null
	if key == "":
		return
	if was == "" and s.t < 5.0 and not g.smoke and not s.enemies.is_empty():
		g.notify("Whole %s set on: %s draws its %s and shield" % [str(g.personal.Suits.SETS[key].name), g.controls.label("melee"), arm(key)], col())
	rush_cd = maxf(0.0, rush_cd - dt)
	throw_cd = maxf(0.0, throw_cd - dt)
	hit = maxf(0.0, hit - dt * 5.0)
	wake = minf(1.0, wake + dt * 5.0) if out else 0.0
	open = move_toward(open, 1.0 if block or not rush.is_empty() else 0.0, dt * 9.0)
	if block:
		if up_t <= 0.0:
			timed = down_t >= REST_T
		up_t += dt
		down_t = 0.0
	else:
		up_t = 0.0
		down_t += dt
	if not block and planted.is_empty():
		charge = minf(FULL, charge + REGROW * dt)
	if broken and charge >= BACK:
		broken = false
		_snd("equip", -8.0)
	for i in range(PLATES):
		if float(plates[i]) < 0.0:
			plates[i] = minf(0.0, float(plates[i]) + dt)
	if not planted.is_empty():
		planted.t = float(planted.t) + dt
		planted.hit = maxf(0.0, float(planted.hit) - dt * 5.0)
		if (planted.p as Vector2).distance_to(s.player.p) > LEASH:
			planted = {}
	if float(s.player.roll) > 0.0:
		cut = {}
		rush = {}
		block = false
	_step_cut(dt)
	_step_rush(dt)
	_step_darts(dt)
	_step_flying(dt)
	if arts != null:
		arts.step(dt)
	if back and not s.might.busy():      # up out of the floor, blade in hand
		back = false
		out = true
		wake = 0.0
	for q in arcs:
		q.t = float(q.t) + dt
	arcs = arcs.filter(func(q): return float(q.t) < 0.2)
	_ease(dt)

func _step_cut(dt: float):
	if cut.is_empty():
		next_t -= dt
		if next_t <= 0.0:
			next = 0
		return
	cut.t = float(cut.t) + dt
	var u := float(cut.t) / float(cut.dur)
	if not cut.hit and u >= 0.35:
		cut.hit = true
		var c: Array = kit().cuts[int(cut.n)]
		if not _thrust(int(cut.n)):
			arcs.append({"t": 0.0, "flip": int(cut.n) != 1, "a": s.aim.angle(), "r": float(c[2]) + 4.0})
		var hits := _strike(float(c[0]), float(c[2]), float(c[3]), float(c[4]), bool(c[5]), [])
		_load(hits)
	if u >= 1.0:
		next = (int(cut.n) + 1) % 3
		next_t = 0.6
		cut = {}

## The last of a Mantis's three is a thrust; a spear's first two are.
func _thrust(n: int) -> bool:
	return n < 2 if kit().get("spear", false) else n == 2 and str(kit().rush) == "lunge"

## Everyone within reach in front of you, except those in `not_` (places in
## the scene's enemies), who are added. wild: animals too. tint: of the sparks, when it isn't a blade (powers.gd).
func _strike(dmg: float, reach: float, arc: float, push: float, breaks: bool, not_: Array, wild := true, tint = null) -> int:
	var n := 0
	dmg *= g.personal.dmg_mult()
	for i in range(s.enemies.size()):
		var e: Dictionary = s.enemies[i]
		if e.dead or e.get("surrendered", false) or not_.has(i):
			continue
		var d: Vector2 = e.p - s.player.p
		if d.length() > reach + maxf(0.0, HitShape.girth(e, s.player.p) - 2.0) or (d.length() > 12.0 and absf(angle_difference(s.aim.angle(), d.angle())) > arc) or not s.los(s.player.p, e.p):
			continue
		n += 1
		not_.append(i)
		var boss: bool = s.duel.owns(e)
		if breaks and not boss:
			e.stagger = s.STAGGER
			e.shield_down = s.SHIELD_DOWN
		if not boss and d.length() > 0.1:
			e.p = s.move(e.p, d.normalized() * push, 6.0) if not s.flies(e) else s.fly(e.p, d.normalized() * push)
		s.hurt_enemy(e, dmg, s.player.p, breaks and not boss)
		s.sparks.append({"p": e.p, "t": 0.25, "col": col() if tint == null else tint})
	if wild and s.wild_melee(reach, arc, dmg):
		n += 1
		not_.append(-1)
	if n > 0:
		s.shake = maxf(s.shake, 0.3)
		g.audio.play("break", Vector2.ZERO, -5.0)
	return n

func _step_rush(dt: float):
	if rush.is_empty():
		return
	var k: Dictionary = rush.k
	rush.t = float(rush.t) + dt
	s.player.p = s.move(s.player.p, rush.dir * float(k.v) * dt, 7.0)
	var ram: bool = str(kit().rush) == "ram"
	if str(kit().rush) == "spin" and int(float(rush.t) / 0.1) != int((float(rush.t) - dt) / 0.1):
		arcs.append({"t": 0.0, "flip": false, "a": s.aim.angle() + float(rush.t) / float(k.t) * TAU, "r": float(k.r) + 4.0})
	var had: int = rush.hits.size()
	_load(_strike(float(k.dmg), float(k.r), {"ram": 1.2, "lunge": 0.6, "spin": PI}[str(kit().rush)], float(k.push), ram, rush.hits, not rush.hits.has(-1)))
	if ram:
		for i in range(had, rush.hits.size()):
			if int(rush.hits[i]) >= 0 and not s.duel.owns(s.enemies[rush.hits[i]]):
				s.enemies[rush.hits[i]].stagger = float(k.stun)
	if float(rush.t) >= float(k.t):
		rush = {}

func _step_flying(dt: float):
	var split := str(kit().special) == "split"
	for f in flying:
		f.t = float(f.t) + dt
		if str(kit().special) == "hurl":
			_step_spear(f, dt)
			continue
		if split:
			var u := minf(1.0, float(f.t) / float(SPLIT.t))
			f.p = s.player.p + (f.dir as Vector2) * sin(PI * u) * float(f.far) + (f.dir as Vector2).orthogonal() * float(f.side) * sin(TAU * u) * float(SPLIT.wide)
			for i in range(s.enemies.size()):
				var tag := i * 2 + int(u > 0.5)          # once on the way out, once on the way back
				var e: Dictionary = s.enemies[i]
				if not e.dead and not e.get("surrendered", false) and not f.hits.has(tag) and (e.p as Vector2).distance_to(f.p) < float(SPLIT.r) + float(e.get("r", 10.0)) * 0.5 and s.los(s.player.p, e.p):
					f.hits.append(tag)
					_thrown_hit(e, float(SPLIT.dmg), f.p, 0.0)
			if u >= 1.0:
				f.n = -1
			continue
		var goal: Vector2 = s.player.p
		if f.to != null and s.enemies.size() > int(f.to) and not s.enemies[f.to].dead:
			goal = s.enemies[f.to].p
		elif int(f.n) == 0 and f.to == null and (f.p as Vector2).distance_to(s.player.p) < float(f.far) - 15.0 and float(f.t) < 0.7:
			goal = f.p + (f.dir as Vector2) * 100.0        # nobody there: out and back
		else:
			f.to = null
			f.n = maxi(1, int(f.n))
		f.p = (f.p as Vector2).move_toward(goal, float(THROW.v) * dt)
		if (f.p as Vector2).distance_to(goal) > 10.0:
			continue
		if f.to == null:
			f.n = -1                                   # back on your arm
			_snd("equip", -8.0)
			continue
		f.hits.append(f.to)
		f.n = int(f.n) + 1
		_thrown_hit(s.enemies[f.to], float(THROW.dmg), f.p - (goal - s.player.p).normalized() * 10.0, float(THROW.stun))
		f.to = _next_for(f, float(THROW.jump)) if int(f.n) < int(THROW.n) else null
	flying = flying.filter(func(f): return int(f.n) >= 0)

func _thrown_hit(e: Dictionary, dmg: float, from: Vector2, stun: float):
	s.hurt_enemy(e, dmg * g.personal.dmg_mult(), from)
	if stun > 0.0 and not s.duel.owns(e):
		e.stagger = stun
	s.sparks.append({"p": e.p, "t": 0.25, "col": col()})
	_snd("break", -8.0)

func _step_darts(dt: float):
	for d in darts:
		d.t = float(d.t) + dt
		var v: Vector2 = d.v
		if d.e != null and not d.e.dead and float(d.t) > 0.08:
			var to: float = (d.e.p - d.p).angle()
			v = Vector2.from_angle(rotate_toward(v.angle(), to, float(DART.turn) * dt)) * v.length()
			d.v = v
		var np: Vector2 = d.p + v * dt
		if not s.los(d.p, np):
			s.acts.splash(d.p, v.angle(), 14.0)
			d.t = 99.0
			continue
		for e in s.enemies:
			if not e.dead and not e.get("surrendered", false) and HitShape.on_line(HitShape.foe(e), d.p, np, 2.0):
				s.hurt_enemy(e, float(DART.dmg) * g.personal.dmg_mult(), d.p - v.normalized() * 20.0)
				s.sparks.append({"p": e.p, "t": 0.2, "col": col()})
				d.t = 99.0
				break
		d.p = np
	darts = darts.filter(func(d): return float(d.t) < float(DART.life))

# ------------------------------------------------------------------- looks

## How you stand with it, "" when it isn't in your hands (acts.gd's own words).
func pose() -> String:
	if not out or float(s.player.roll) > 0.0:
		return ""
	if not rush.is_empty() and str(kit().rush) != "spin":
		# the lunge is one long stride, the charge a hard run
		var far := float(rush.t) * float(rush.k.v)
		return "act:pair:" + ("walk0" if str(kit().rush) == "lunge" else Gait.pose(far * 0.5, true))
	return "act:pair:" + (Gait.pose(float(s.player.walk), true) if s.player.moving else "idle")

func _want() -> Dictionary:
	if flying_high():
		return OVER if float(arts.leap.t) < float(Arts.LEAP.t) * 0.7 else DOWN
	if not rush.is_empty():
		if str(kit().rush) == "spin":
			var q := float(rush.t) / float(rush.k.t) * TAU
			return {"rh": Vector3(cos(q) * 12.0, sin(q) * 12.0, 18.0), "bd": Vector3(cos(q), sin(q), 0.05), "be": Vector3(-sin(q), cos(q), 0), "lh": Vector3(5, -9, 17), "sd": Vector3(0.6, -0.8, 0)}
		return RUSH if str(kit().rush) == "ram" else THRUST1
	if not cut.is_empty():
		var u := float(cut.t) / float(cut.dur)
		if _thrust(int(cut.n)):
			return THRUST0 if u < 0.25 else THRUST1
		var far := 2.1 if int(cut.n) != 1 else -1.5
		var to := -1.4 if int(cut.n) != 1 else 1.7
		var a := lerpf(far, to, smoothstep(0.2, 0.6, u))
		var turn := -1.0 if to < far else 1.0
		return {"rh": Vector3(cos(a) * 11.0 + 2.0, 3.0 + sin(a) * 9.0, 18.0), "bd": Vector3(cos(a), sin(a), 0.08), "be": Vector3(-sin(a), cos(a), 0) * turn, "lh": Vector3(3, -10, 17), "sd": Vector3(0.6, -0.8, 0)}
	if kit().get("spear", false):
		return SPEAR_UP if block else SPEAR_REST
	return UP if block else REST

func _ease(dt: float):
	var w := _want()
	var k := 1.0 - exp(-dt * (45.0 if not cut.is_empty() else 20.0))
	for q in w:
		now[q] = (now[q] as Vector3).lerp(w[q], k)

static func _axes(x: Vector3, y: Vector3) -> Basis:
	x = x.normalized()
	var z := x.cross(y)
	z = z.normalized() if z.length() > 0.01 else x.cross(Vector3(0.3, 1, 0.2)).normalized()
	return Basis(x, z.cross(x), z)

## A piece of the light, its middle (plus `at`, along itself) at c. big: 1 is
## its own size.
func _light(v, part: String, c: Vector3, w: Basis, order: float, big := 1.0, melt := 0.0, at := 0.0, upto := INF):
	var n := "vx_ap_%s_%s" % [key, part]
	var sp = v.sprite(n)
	if sp == null:
		return
	v.put_limb(n, c, w, Vector3(at, 0, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 0.5 * big, melt, order, -INF, upto, v.energy(col(), 0.35 * hit).r)

## The whole spear in the air, held as w at c.
func _spear(v, c: Vector3, w: Basis, order: float):
	v.put_limb("vx_ap_%s_hilt" % key, c, w, Vector3(float(kit().hilt), 0, 1.5), 1.0, 0.0, order + 0.001)
	_light(v, "blade", c, w, order, LONG, 0.0, -float(kit().grip))

func _shield(v, c: Vector3, sd: Vector3, order: float, big := 1.0, melt := 0.0):
	var x := sd.normalized()
	var y := Vector3(0, 0, 1).cross(x).normalized()
	var w := Basis(x, y, x.cross(y))
	_light(v, "shield", c + x * (2.0 if str(kit().special) == "plates" else 0.0), w, order + 0.0008, big, melt)
	if key == "stilt":              # what grows on it is no hologram
		v.put_limb("vx_ap_stilt_leaves", c + x * 0.4, w, Vector3(0, 0, 10.5), big, melt, order + 0.001)
	if str(kit().special) != "plates":
		return
	for i in range(PLATES):
		if float(plates[i]) < -0.4:
			continue                # gone; it grows back at the end
		var a := TAU * i / PLATES + PI / 6.0
		var grow := 1.0 + minf(0.0, float(plates[i])) * 1.5
		_light(v, "plate_%d" % (1 if float(plates[i]) > 0.0 else 0), c + w * Vector3(sin(s.t * 3.0 + i) * 0.4, cos(a) * 7.6 * big, sin(a) * 7.6 * big), w, order + 0.0001 * i, big * grow, melt)

func draw(v):
	if key == "" or s.dead:
		return
	if arts != null:
		arts.draw(v)
	if not planted.is_empty():
		var p: Vector2 = planted.p
		var z: float = s.ground_lift(p)
		var w := Basis(Vector3(0, 0, 1), float(planted.a))
		v.put_limb("vx_ap_%s_foot" % key, Vector3(p.x, p.y, z), w, Vector3(1, 0, 0), 1.0, 0.0, p.y + 0.1)
		if arts == null:
			_light(v, "wall", Vector3(p.x, p.y, z + 16.5), w, p.y + 0.2, 1.0, maxf(0.0, 1.0 - float(planted.t) * 5.0), 3.0)
		v.add_light(p, z + 14.0, 90.0, col(), 1.0 + float(planted.hit))
	for d in darts:
		var p: Vector2 = d.p
		var a := (d.v as Vector2).angle()
		_light(v, "plate_1", Vector3(p.x, p.y, s.ground_lift(p) + 15.0), Basis(Vector3(0, 0, 1), a) * Basis(Vector3(0, 1, 0), PI * 0.5) * Basis(Vector3(1, 0, 0), float(d.t) * 16.0), p.y + 8.0)
		v.add_light(p, s.ground_lift(p) + 14.0, 40.0, col(), 0.9)
	for f in flying:
		var p: Vector2 = f.p
		var at3 := Vector3(p.x, p.y, s.ground_lift(p) + 14.0)
		if str(kit().special) == "hurl":
			_spear(v, at3, Basis(Vector3(0, 0, 1), (f.dir as Vector2).angle()), p.y + 8.0)
			for i in range(1, 4 if int(f.n) != 1 else 1):         # and the light it drags behind it
				_light(v, "blade", at3 - Vector3((f.dir as Vector2).x, (f.dir as Vector2).y, 0) * 9.0 * i * (-1.0 if int(f.n) == 2 else 1.0), Basis(Vector3(0, 0, 1), (f.dir as Vector2).angle()), p.y + 7.9, LONG, 0.3 + 0.2 * i, -float(kit().grip))
		elif str(kit().special) == "split":
			_light(v, "half", at3, Basis(Vector3(0, 0, 1), float(f.t) * 22.0 * float(f.side)) * Basis(Vector3(1, 0, 0), 0.0 if float(f.side) > 0.0 else PI), p.y + 8.0, 1.5)
		else:
			_light(v, "shield", at3, Basis(Vector3(0, 0, 1), float(f.t) * 14.0) * Basis(Vector3(0, 1, 0), -PI * 0.42), p.y + 8.0, 0.95)
		v.add_light(p, at3.z, 55.0, col(), 1.0)
	if pose() == "" or not s.acts.pose() == "":
		return
	var at: Vector2 = s.player.p
	var lift: float = s.ground_lift(at) + s.player_bob(pose())
	var w := Basis(Vector3(0, 0, 1), s.acts.face(float(s.player.face)))
	var o := Vector3(at.x, at.y, lift)
	var mid: float = v.near(o + Vector3(0, 0, 15.0))
	var order := func(q: Vector3) -> float:
		var d: float = v.near(q) - mid
		return at.y + 0.1 + (0.02 if d >= 0.0 else -0.02) + clampf(d * 0.001, -0.015, 0.015)
	for sd in [1.0, -1.0]:
		var sh := o + w * (SHOULDER * Vector3(1, sd, 1)) * PX
		var b := Body.bend(sh, o + w * (now.rh if sd > 0.0 else now.lh) * PX, ARM * 1.5, FORE * 1.5, w * Vector3(-0.4, sd * 0.8, -0.7))
		var el: Vector3 = b[0]
		var ha: Vector3 = b[1]
		v.put_limb("vx_ap_%s_arm" % key, sh, Limbs.aim(el - sh, Vector3(0, 0, 1)), Vector3(-ARM * 0.5, 0, 3), 1.0, 0.0, order.call(sh.lerp(el, 0.5)))
		v.put_limb("vx_ap_%s_fore" % key, el, Limbs.aim(ha - el, Vector3(0, 0, 1)), Vector3(-FORE * 0.5, 0, 3), 1.0, 0.0, order.call(el.lerp(ha, 0.6)) + 0.001)
		if sd > 0.0:
			if _gone("hurl"):
				continue
			var bd: Vector3 = w * now.bd
			var held_as := _axes(bd, w * now.be)
			var near: float = order.call(ha + bd.normalized() * 6.0) + 0.002
			v.put_limb("vx_ap_%s_hilt" % key, ha, held_as, Vector3(float(kit().get("hilt", -1.0 if key == "stilt" else 1.0)), 0, 1.5), 1.0, 0.0, near + 0.001)
			if _gone("split"):
				continue
			var long: float = kit().grip
			_light(v, "blade", ha, held_as, near, LONG, 0.0, -long, INF if wake >= 1.0 else -long + 2.0 * long * wake)
			var tip := ha + bd.normalized() * 9.0
			v.add_light(Vector2(tip.x, tip.y), tip.z, 38.0, col(), 0.6 * wake)
		else:
			var sd3: Vector3 = (w * now.sd).normalized()
			var c: Vector3 = ha + sd3 * 3.0
			var near: float = order.call(c) + 0.003
			v.put_limb("vx_ap_%s_cast" % key, ha + sd3 * 1.5, _axes(sd3, Vector3(0, 0, 1).cross(sd3)), Vector3(0, 0, 2), 1.0, 0.0, near - 0.0005)
			if broken or _gone("throw"):
				continue
			_shield(v, c, w * now.sd, near, lerpf(0.6, 1.0, smoothstep(0.0, 1.0, open)), 1.0 - wake)
			v.add_light(Vector2(c.x, c.y), c.z, 52.0, col(), 0.4 + 0.5 * open + hit * 0.6)
	for q in arcs:
		var a := Basis(Vector3(0, 0, 1), float(q.a))
		if q.flip:
			a = Basis(a.x, -a.y, a.z)
		v.put_limb("vx_ap_arc_%d" % mini(2, int(float(q.t) / 0.067)), o + Vector3(0, 0, 13.0), a, Vector3(0, 0, 1), float(q.r) / 31.5, clampf(float(q.t) * 4.0, 0.0, 0.8), at.y + 7.0, -INF, INF, v.energy(col(), -0.12).r)

# --------------------------------------------------------------------- hud

func ammo_text() -> String:
	return "SHIELD %s" % ("OUT" if broken else "%d%%" % int(ceilf(charge)))

func hints() -> Array:
	var c = g.controls
	return [[c.label("ads"), "Block"], [c.label("reload"), {"plant": "Plant shield", "plates": "Loose plates", "throw": "Throw shield", "split": "Throw blade", "hurl": "Throw spear"}.get(str(kit().special), Arts.DOES.get(str(kit().special), ""))]]

## Its tiles beside the grenade and the roll, in place of the plain strike.
func tiles() -> Array:
	var c = g.controls
	var me := col()
	var list: Array = [{"icon": "melee", "name": arm(key).capitalize(), "col": me, "key": c.label("melee"), "hot": out},
		{"icon": "armour", "name": "Shield", "col": me, "key": c.label("ads") if out else "", "count": "%d%%" % int(ceilf(charge)), "dim": broken or _gone("throw"), "hot": block or not planted.is_empty()}]
	if out and str(kit().special) == "plates":
		list.append({"icon": "armour", "name": "Plates", "col": me, "key": c.label("reload"), "count": str(lit()), "dim": lit() == 0})
	if out and str(kit().special) in ["throw", "split", "hurl"]:
		list.append({"icon": "armour" if str(kit().special) == "throw" else "melee", "name": "Throw", "col": me, "key": c.label("reload"), "dim": throw_cd > 0.0})
	if out and arts != null:
		var w := str(kit().special)
		var short: bool = not s.might.can(float(s.might.kit.COST)) if w == "burrow" else broken if w == "dome" else broken or throw_cd > 0.0 or charge < Arts.COST
		var wait: float = clampf(1.0 - s.might.charge / float(s.might.kit.COST), 0.0, 1.0) if w == "burrow" else 0.0 if w == "dome" else throw_cd / Arts.CD
		list.append({"icon": "armour" if w == "dome" else "melee", "name": Arts.NAMES[w], "col": me, "key": c.label("reload"), "dim": short, "cd": snappedf(wait, 0.05)})
	return list
