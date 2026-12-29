extends RefCounted
## A hunt for one of the giant beasts, at the place it lives (surface.gd,
## map kind "den"): the same seven steps for each of them.
##   signs   read what it left behind: each tells you something you can use
##   bait    choose the ground: set bait in one of three places
##   wake    it comes, and the camera steps back
##   fight   piece by piece, and past the middle it changes (the beast's own)
##   run     hurt, it makes for its lair: follow, reload, patch yourself up
##   last    it turns at bay
##   dead    take its parts, then walk back to your ship
##
## The terms are in the contract's m.hunt and outlast a landing: {mode:
## "giant", kind, name, read: [signs], tries, broken: [parts], gone}. Three
## tries; what you broke stays broken. giants.gd deals the contracts and keeps
## what you have killed. The beast itself is its own file (great_worm.gd); it
## answers to: step, draw, shade, fx, shot, swing, blast, frac, pieces.
## A beast you learn like a boss (learned.gd: it has again()) doesn't send you
## home while you have tries left: you come to at the camp, and go on.
## A contract from Hedda Averill (careers/big_hunts.gd) has her at the camp,
## who can make up better bait (the contract's `mix`). One met in the wild has
## none of that (terms.stray, wild_giant.gd): it is asleep to you until shot.
## The kinds of place (KINDS den): sand with tables of bare rock in it (the
## worm); "plain": grass, trees that get knocked flat, standing rocks you can't
## walk through and that a charge breaks; "ice": a frozen lake (ice_lake.gd)
## with old thick floes in it, whose holes only its breath closes; "rock": bare iron rock
## under a thunderstorm, with storm spires that lightning charges; "wood": a
## clearing among great dead trees, which catch its legs, and which it fells;
## "lava": ash and basalt columns round a lake of lava (lava_lake.gd), which rises;
## "meadow": the great field of flowers (planets/meadow.gd) with a few old trees in it.
## The worm, the kraken and the two cousins of the storm ray have a ground of their own, a built
## picture with its own cover and plants (den_floor.gd `place`): dunes, clear ice, slate, star pools.

const BEASTS := {"worm": preload("res://src/planets/giants/great_worm.gd"), "hill": preload("res://src/planets/giants/hillback.gd"),
	"kraken": preload("res://src/planets/giants/kraken.gd"), "ray": preload("res://src/planets/giants/storm_ray.gd"),
	"stilt": preload("res://src/planets/giants/stiltwalker.gd"), "crab": preload("res://src/planets/giants/volcano_crab.gd"),
	"stag": preload("res://src/planets/giants/stag.gd")}
const LavaLake := preload("res://src/planets/giants/lava_lake.gd")
const IceLake := preload("res://src/planets/giants/ice_lake.gd")
const DenFloor := preload("res://src/planets/giants/den_floor.gd")
const SandBed := preload("res://src/planets/giants/sand_bed.gd")
const Lookouts := preload("res://src/planets/giants/lookouts.gd")
const Scorch := preload("res://src/art/scorch.gd")
## The colour of the dust each throws up, and what the hunters at the camp
## call after you as you go in again: something it does that you can use.
const COUSINS := {"stone": preload("res://src/planets/giants/stone_ray.gd"), "spotted": preload("res://src/planets/giants/spotted_ray.gd")}      # giants.gd FORMS
const DUST := {"worm": Color("#dcb88a"), "hill": Color("#a08a60"), "kraken": Color("#dcecf4"), "ray": Color("#9a94ac"), "crab": Color("#a88a78"), "stilt": Color("#a08c68"), "stag": Color("#8f86b8")}
const AGAIN := {
	"hill": ["Put a rock behind you and let it run. It can't turn", "When it's down, run up a leg. The shell on its spine breaks from up there", "It dips one way before it leans the other. Walk uphill, and jump when it rears"],
	"worm": ["Rock holds. It can't come up through it", "Its body draws back before it falls. Go sideways, not back", "Collar and belly first. Then it has nothing to spit with"],
	"kraken": ["The ice cracks where an arm is coming. Look down", "An arm that lies flat is an arm you can cut", "It lines up before it charges. Put a hole or a ridge in the way"],
	"ray": ["Your hair stands up before the lightning. Move then", "Its shoulders light up first. Put them out and it comes down", "It has to feed. Keep it from the spires"],
	"crab": ["It lifts the claw it hits with. Watch which", "Get a rock between you when it runs", "It opens to breathe out. Save a magazine for that"],
	"stag": ["Stand in front of a great tree and let it come. Then don't be there", "When its lights are out, watch the flowers. Its antlers light just before it runs", "It has one antler left at the end. It can't hit what stands on its other side"],
	"stilt": ["One knee glows: that is the leg that comes down", "It pulls its legs in before it drops. Don't stand there", "Put a dead tree between you and it"],
}
const Wild := preload("res://src/planets/giants/wild_giant.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const CrateLoot := preload("res://src/onfoot/crate_loot.gd")
const Hunts := preload("res://src/careers/big_hunts.gd")
const T := 24.0
const TRIES := 3
const READ_T := 2.2              # s to read a sign
const BAIT_T := 1.6
const NEAR := 46.0
const WAKE_T := 13.0             # s from the bait to the first blow
const PULL_BACK := 0.68          # the camera's zoom once it is awake
const SLAB := Vector2(78.0, 54.0) * 1.5          # a rock table's half size
const SLAB_H := 8.0
const CRAG := Vector2(41.0, 21.0)          # half the foot of a standing rock
const SPIRE := 1.35              # how big a storm spire stands
const RED := Color("#ff8a4a")
const ICE := Color("#a7e2d6")
const DOWN_T := 2.6              # s you lie there, before you come to at the camp
const EARTH := {"ter_dirt": "#1c2348", "ter_dirt2": "#141833"}   # what lies under the flowers
const CROWN := 93.0              # how high the crown of a meadow's old tree begins
const CINDER := {"ter_dirt": "#4b4442", "ter_dirt2": "#2b2626"}   # ... and the ground beside lava
const ASH := {"ter_dirt": "#575158", "ter_dirt2": "#38343c"}      # what high rock is under its dust

var sc
var g
var terms: Dictionary
var info: Dictionary             # giants.gd KINDS
var rng := RandomNumberGenerator.new()
var beast
var after                        # art/scorch.gd: the dust over what a blow reached
var lookouts                     # the small animals round it, which feel its blows coming
var phase := "signs"
var t := 0.0                     # s in this phase
var field: Rect2
var signs: Array = []            # {p, key, label, say, t}
var baits: Array = []            # {p, label, say, t}
var slabs: Array = []            # {p, v, state, shake}
var camp := Vector2.ZERO
var refilled := false
var lair := Vector2.ZERO
var pit := {"p": Vector2.ZERO, "r": 180.0, "d": 0.0, "to": 0.0, "pull": 0.0}
var bed: SandBed                 # the sand or earth where it moves
var cam_k := 0.0
var card := -9.0                 # when its name came up
var bait_at := Vector2.ZERO
var plain := false
var icy := false
var rocky := false
var fiery := false
var own := ""                    # den_floor.gd: whose own ground this is, or ""
var cover: Array = []            # ... and the models of its cover
var woody := false
var flowery := false
var down := 0.0                  # s left lying there
var lake = null                  # the frozen lake (ice_lake.gd), where there is one
var floor_z := 0.0               # the sand is one wide level floor
var trees: Array = []            # {p, r, fell, dir, box}
var wall: Array = []             # [place, model, size]
var falls: Array = []            # rocks off the cliff: {p, a, k}
var work := {}                   # {ref, t, need}: what you are reading or setting
var bars_t := 0.0
var loose = null                 # wild_giant.gd, when nobody sent you
var met := false                 # it has shown itself, to a wild one's finder
var roused := false              # ... who then shot it
var host := Vector2.INF          # where Hedda stands
var pots: Array = []             # the bait she can make: {p, key}
var talked := 0
var homely := false              # its home, where people have put things up (den_home.gd)
var bark := "vx_gb_stag_tree_%d"  # the meadow's great trees
var stores := "the old hunter's"  # whose ammunition stands at the camp

func _init(scene, at: Node):
	sc = scene
	g = sc.g
	terms = sc.contract.hunt
	info = g.giants.row(terms)
	rng.seed = int(sc.contract.get("seed", 1)) ^ 0x91a7
	field = Rect2(Vector2(sc.map.field.position) * T, Vector2(sc.map.field.size) * T)
	plain = str(info.get("den", "")) == "plain"
	icy = str(info.get("den", "")) == "ice"
	rocky = str(info.get("den", "")) == "rock"
	fiery = str(info.get("den", "")) == "lava"
	woody = str(info.get("den", "")) == "wood"
	flowery = str(info.get("den", "")) == "meadow"
	own = str(sc.map.get("den_of", ""))
	cover = DenFloor.COVER.get(own, [])
	_lay()
	if wild(sc.contract):
		signs.clear()
		baits.clear()
		refilled = true
	elif Hunts.hers(sc.contract):
		host = camp + Vector2(66, -10)
		pots = [{"p": camp + Vector2(108, 10), "key": "meat"}, {"p": camp + Vector2(150, 2), "key": "bitter"}]
	if icy:
		lake = IceLake.new(self, at)
	if fiery:
		lake = LavaLake.new(self, at)
	floor_z = sc.site_lift(lair)
	if not icy:
		bed = SandBed.new(self, at, sc.look, ASH if rocky else CINDER if fiery else EARTH if flowery else sc.map.land.get("pal", {}), plain or rocky or woody or fiery or flowery)
	beast = _make_beast()
	lookouts = Lookouts.new(self)
	after = Scorch.new(DUST[str(terms.kind)], func(p): return sc.ground_lift(p) * sc.vox.view_tan)
	after.near = sc.visible_at
	after.thin = flowery                                 # flowers lie flat there: no bare ground to crack
	if wild(sc.contract):
		loose = Wild.new(self)
	if bool(terms.get("gone", false)):
		phase = "gone"
	elif bool(terms.get("done", false)):
		phase = "dead"
	elif (terms.get("read", []) as Array).size() >= signs.size():
		phase = "bait"
	sc.objective.p = _next()

## Is this contract no contract at all, only a giant that was here?
static func wild(m: Dictionary) -> bool:
	return Hunts.stray(m)

func _make_beast():
	return COUSINS.get(str(terms.get("form", "")), BEASTS[str(terms.kind)]).new(self)

func _at(x: float, y: float, off := 0.0) -> Vector2:
	return field.position + field.size * Vector2(x, y) + Vector2(rng.randf_range(-off, off), rng.randf_range(-off, off) * 0.5)

## Where everything is, the same each time you land on this contract.
func _lay():
	var i := 0
	for q in info.get("slabs", [[0.12, 0.3], [0.31, 0.77], [0.41, 0.2], [0.63, 0.79], [0.77, 0.27], [0.91, 0.72]]):
		slabs.append({"p": _at(q[0], q[1], 26.0), "v": i % maxi(2, cover.size()), "state": 0, "shake": 0.0})
		i += 1
	var den: Array = info.get("lair", [0.52, 0.5])
	lair = _at(den[0], den[1])
	camp = _at(0.5, 0.94)
	for s in info.signs:
		signs.append({"p": _at(s.at[0], s.at[1], 20.0), "key": s.key, "label": s.label, "say": s.say, "t": 0.0, "model": "vx_bp_geode_3_c" if own == "spotted" and str(s.model) == "vx_gb_ray_roost" else s.model, "a": s.get("a", 0.0), "k": s.get("k", 1.0)})
	for b in info.baits:
		baits.append({"p": _at(b.at[0], b.at[1], 14.0), "label": b.label, "say": b.say, "key": b.key, "t": 0.0})
	if plain:
		_lay_plain()
	if rocky:
		_lay_rock()
	if fiery:
		_lay_lava()
	if woody:
		_lay_wood()
	if flowery:
		_lay_meadow()

## Basalt columns, and the crater's wall behind the lake.
func _lay_lava():
	for s in slabs:
		s.box = Rect2((s.p as Vector2) - Vector2(48, 27), Vector2(96, 54))
		sc.solids.append(s.box)
	var x := field.position.x + field.size.x * 0.02
	while x < field.position.x + field.size.x * 0.98:
		var q := Vector2(x, field.position.y - 22.0 + rng.randf_range(-12.0, 6.0))
		wall.append([q, rng.randi() % 2, rng.randf_range(0.9, 1.35)])
		sc.solids.append(Rect2(q - Vector2(50, 30), Vector2(100, 48)))
		x += rng.randf_range(66.0, 116.0)

## Storm spires, and the broken rim of the mountain behind them.
func _lay_rock():
	for s in slabs:
		s.charged = 0.0
		var half := CRAG * 1.2 if own == "" else Vector2(58, 32)
		s.box = Rect2((s.p as Vector2) - half + Vector2(0, 4), half * 2.0)
		sc.solids.append(s.box)
	var x := field.position.x + field.size.x * 0.02
	while x < field.position.x + field.size.x * 0.98:
		var q := Vector2(x, field.position.y - 20.0 + rng.randf_range(-9.0, 5.0))
		wall.append([q, rng.randi() % maxi(2, cover.size()), rng.randf_range(1.1, 1.8) if own == "" else rng.randf_range(0.8, 1.25)])
		sc.solids.append(Rect2(q - Vector2(46, 30), Vector2(92, 46)))
		x += rng.randf_range(58.0, 118.0) * (1.0 if own == "" else 1.5)

## The great dead trees, and the living wood round the clearing.
func _lay_wood():
	for s in slabs:
		s.box = Rect2((s.p as Vector2) - Vector2(26, 15), Vector2(52, 30))
		sc.solids.append(s.box)
	var x := field.position.x + field.size.x * 0.02
	while x < field.position.x + field.size.x * 0.98:
		var q := Vector2(x, field.position.y - 14.0 + rng.randf_range(-16.0, 6.0))
		wall.append([q, rng.randi() % 2, rng.randf_range(1.0, 1.35)])
		sc.solids.append(Rect2(q - Vector2(26, 20), Vector2(52, 34)))
		x += rng.randf_range(96.0, 190.0)
	var clear := func(q: Vector2, r: float) -> bool:
		for l in [signs, baits, slabs]:
			for y in l:
				if (y.p as Vector2).distance_to(q) < r:
					return false
		return q.distance_to(camp) > 150.0 and q.distance_to(lair) > 190.0 and not (absf(q.x - camp.x) < 90.0 and q.y > field.end.y - 130.0)
	for i in range(140):
		if trees.size() >= 26:
			break
		var edge := i % 4                              # thick at the back and the sides, a few in the open
		var q := _at(rng.randf_range(0.02, 0.98), rng.randf_range(0.02, 0.12)) if edge < 2 else _at(rng.randf_range(0.01, 0.12) if rng.randf() < 0.5 else rng.randf_range(0.88, 0.99), rng.randf_range(0.1, 0.9)) if edge == 2 else _at(rng.randf_range(0.1, 0.9), rng.randf_range(0.2, 0.9))
		if not clear.call(q, 86.0) or trees.any(func(y): return (y.p as Vector2).distance_to(q) < 74.0):
			continue
		var box := Rect2(q - Vector2(6, 4), Vector2(12, 8))
		trees.append({"p": q, "a": rng.randf_range(-3.0, 3.0), "k": rng.randf_range(0.95, 1.35), "fell": -1.0, "dir": Vector2.RIGHT, "box": box, "v": rng.randi()})
		sc.solids.append(box)

## A few great old trees far apart in the flowers, and more of them at the back.
func _lay_meadow():
	for s in slabs:
		s.box = Rect2((s.p as Vector2) - Vector2(30, 17), Vector2(60, 34))
		sc.solids.append(s.box)
	for x in [0.05, 0.24, 0.43, 0.72, 0.93]:
		var q := Vector2(field.position.x + field.size.x * (x + rng.randf_range(-0.03, 0.03)), field.position.y - rng.randf_range(6.0, 30.0))
		wall.append([q, rng.randi() % 2, rng.randf_range(0.8, 1.1)])
		sc.solids.append(Rect2(q - Vector2(26, 16), Vector2(52, 30)))

## Standing rocks, and trees round the edges of the open ground.
func _lay_plain():
	for s in slabs:
		s.box = Rect2((s.p as Vector2) - CRAG + Vector2(0, 6), CRAG * 2.0)
		sc.solids.append(s.box)
	# a wall of standing stone along the back
	var x := field.position.x + field.size.x * 0.05
	while x < field.position.x + field.size.x * 0.95:
		var q := Vector2(x, field.position.y - 16.0 + rng.randf_range(-7.0, 7.0))
		wall.append([q, rng.randi() % 2, rng.randf_range(1.1, 1.4)])
		sc.solids.append(Rect2(q - Vector2(50, 30), Vector2(100, 50)))
		x += rng.randf_range(76.0, 100.0)
	for i in range(60):
		if trees.size() >= 11:
			break
		var q := _at(rng.randf_range(0.03, 0.97), rng.randf_range(0.03, 0.16) if i % 3 else rng.randf_range(0.8, 0.95))
		var near_it := func(x): return (x.p as Vector2).distance_to(q) < 90.0
		if q.distance_to(camp) < 140.0 or absf(q.x - camp.x) < 90.0 and q.y > field.end.y - 120.0 or signs.any(near_it) or baits.any(near_it) or slabs.any(near_it) or trees.any(near_it):
			continue
		var box := Rect2(q - Vector2(6, 4), Vector2(12, 8))
		trees.append({"p": q, "a": rng.randf_range(-0.4, 0.4), "k": rng.randf_range(0.95, 1.25), "fell": -1.0, "dir": Vector2.RIGHT, "box": box})
		sc.solids.append(box)

## The country's own tree, for the plain and for the beast's back.
func wood() -> String:
	var list: Array = sc.map.land.get("trees", [])
	return str(list[0][0]) if not list.is_empty() else "vx_ter_tree_0"

## One of the country's trees, by number.
func wood_of(i: int) -> String:
	var list: Array = sc.map.land.get("trees", [])
	return str(list[i % list.size()][0]) if not list.is_empty() else "vx_ter_tree_0"

func read(key: String) -> bool:
	return (terms.get("read", []) as Array).has(key)

func tier() -> int:
	return clampi(sc.tier_n(), 3, 5)

## A number for Hard, Veteran and Elite.
func by_tier(a: Array) -> float:
	return float(a[tier() - 3])

func fighting() -> bool:
	return phase in ["fight", "run", "last"]

func awake() -> bool:
	return fighting() or phase == "wake"

func to(p: String):
	phase = p
	t = 0.0

# --------------------------------------------------------------- the ground

## Bare rock under p? Nothing comes up through it, and it hears no steps on it.
func rock(p: Vector2, grow := 0.0) -> Dictionary:
	for s in (slabs if not fiery and not flowery else []):
		if int(s.state) < 2 and ((p - s.p) / (SLAB * 0.96 + Vector2(grow, grow))).length_squared() < 1.0:
			return s
	return {}

## The standing rock at p, if one still stands there.
func crag(p: Vector2, grow := 0.0) -> Dictionary:
	if plain or rocky or woody or fiery or flowery:
		for s in slabs:
			if int(s.state) < 2 and (s.box as Rect2).grow(grow).has_point(p):
				return s
	return {}

## How high up the lightning takes hold of a standing rock.
func tip(s: Dictionary) -> float:
	if own != "":
		return 84.0 if int(s.state) == 0 else 62.0
	return (118.0 if int(s.state) == 0 else 92.0) * SPIRE

## How much of p is up on the cover you can walk on, 0..1: there the ground's own shape is under it.
func table(p: Vector2) -> float:
	if plain or rocky or woody or fiery or flowery:
		return 0.0
	var k := 0.0
	for s in slabs:
		if int(s.state) < 2:
			k = maxf(k, smoothstep(1.0, 0.86, ((p - s.p) / SLAB).length()))
	return k

## Stands something at p that nothing grows through (meadow.gd): cover, the camp, what others left?
func covered(p: Vector2) -> bool:
	if table(p) > 0.0 or not crag(p, 8.0).is_empty() or ((p - camp) / Vector2(190.0, 46.0)).length() < 1.0:
		return true
	if signs.any(func(s): return (s.p as Vector2).distance_to(p) < 34.0) or baits.any(func(b): return (b.p as Vector2).distance_to(p) < 30.0):
		return true
	return sc.den_floor.scenery.any(func(x): return ((x[1] - p) / Vector2(26.0, 18.0)).length() < 1.0)

## Something heavy came down at p: the ground there answers (den_floor.gd), and what grows on it.
func strike(p: Vector2, r: float, hard := 0.9):
	if own == "":
		return
	sc.den_floor.struck(p, r)
	sc.meadow.press(p, p, r, hard)

## A charge ends in standing rock: cracked, then thrown down.
func hit_crag(s: Dictionary, dir: Vector2):
	s.state = int(s.state) + 1
	s.shake = 1.0
	stones_fly(s.p, 16 if int(s.state) < 2 else 30, dir * 130.0)
	if int(s.state) >= 2:
		sc.solids.erase(s.box)
		sound("giant_crack", 0.0)
		if rocky:
			s.charged = 0.0

func stones_fly(p: Vector2, n: int, push := Vector2.ZERO):
	strike(p, 80.0)
	if own == "spotted":                              # splinters of crystal, of every colour
		for i in range(n):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) + push * rng.randf()
			sc.acts.bit("", p + v * 0.12, ground(p) + rng.randf_range(10.0, 80.0), v, rng.randf_range(60.0, 200.0), rng.randf_range(0.9, 1.6), rng.randf_range(1.2, 3.4), "vx_fl_bp_chip_c" + "ctpva"[i % 5])
		for i in range(3):
			dust(p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 10.0, rng.randf_range(1.0, 1.6), 16.0)
		return
	if fiery:
		for i in range(n):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) + push * rng.randf()
			sc.acts.bit("", p + v * 0.15, ground(p) + rng.randf_range(10.0, 60.0), v, rng.randf_range(60.0, 200.0), rng.randf_range(0.9, 1.5), rng.randf_range(0.9, 1.9), "vx_gb_crab_chip_%d" % (i % 4))
		for i in range(4):
			dust(p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 10.0, rng.randf_range(1.0, 1.8), 16.0)
		return
	if flowery:                                       # splinters and blossom
		for i in range(n):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) + push * rng.randf()
			sc.acts.bit("", p + v * 0.1, ground(p) + rng.randf_range(20.0, 120.0), v, rng.randf_range(60.0, 200.0), rng.randf_range(1.0, 1.9), rng.randf_range(0.8, 1.7), "vx_gb_stag_chip_%d" % (i % 4))
		for i in range(3):
			dust(p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 10.0, rng.randf_range(1.0, 1.6), 16.0)
		return
	if woody:                                         # splinters, here
		for i in range(n):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) + push * rng.randf()
			sc.acts.bit("", p + v * 0.1, ground(p) + rng.randf_range(10.0, 80.0), v, rng.randf_range(60.0, 200.0), rng.randf_range(0.9, 1.5), rng.randf_range(0.8, 1.7), "vx_gb_stilt_chip_%d" % (i % 3))
		for i in range(3):
			dust(p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 10.0, rng.randf_range(1.0, 1.6), 16.0)
		return
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) + push * rng.randf()
		sc.acts.bit("", p + v * 0.15, ground(p) + rng.randf_range(10.0, 60.0), v, rng.randf_range(60.0, 200.0), rng.randf_range(0.9, 1.5), rng.randf_range(0.22, 0.5) if i % 2 else rng.randf_range(0.8, 1.6), ("vx_gb_ray_shard_%d" % (i % 4) if rocky else "vx_gb_hill_boulder_1") if i % 2 else "vx_act_chip")
	for i in range(4):
		dust(p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 10.0, rng.randf_range(1.0, 1.8), 16.0)

## It hit the wall, and the wall answers.
func rockfall(at: Vector2):
	stones_fly(Vector2(at.x, field.position.y + 8.0), 26, Vector2(0, 160.0))
	for i in range(3):
		falls.append({"p": Vector2(at.x + rng.randf_range(-90, 90), field.position.y + rng.randf_range(6.0, 30.0)), "a": rng.randf() * TAU, "k": rng.randf_range(0.55, 0.85)})
	if falls.size() > 9:
		falls = falls.slice(falls.size() - 9)

## Grass goes flat where it treads.
func trample(p: Vector2, r: float):
	if sc.meadow != null:
		sc.meadow.press(p, p, r * 1.15, 0.95)
	if _wild(p, r * 1.15):
		sc.flora.trample(p, r, plain or woody)

## Can what flora.gd grows be within r of p? On most fields it only stands round them.
func _wild(p: Vector2, r: float) -> bool:
	return plain or woody or not field.grow(-r).has_point(p)

## Its weight left a mark in the ground (sand_bed.gd leave()): what grew there lies flat, or is
## broken, and a wave through the ground bends what it passes. The stag calls its own.
func trod(kind: int, p: Vector2, half: Vector2, a: float, up: float, grow: float):
	if flowery:
		return
	if kind == SandBed.WAVE:
		if own != "" and up >= 5.0:                   # elsewhere burst_turf() has the wind
			gale(p, maxf(half.x, half.y) * grow, 0.6)
		return
	var r := minf(half.x, half.y) * 1.05
	var d := Vector2.from_angle(a if half.x >= half.y else a + PI * 0.5) * absf(half.x - half.y)
	flatten(p - d, p + d, r, 0.9)

## Trees in its way go down in front of it.
func fell(p: Vector2, r: float, dir: Vector2):
	for x in trees:
		if float(x.fell) < 0.0 and (x.p as Vector2).distance_to(p) < r:
			x.fell = 0.0
			x.dir = dir.rotated(rng.randf_range(-0.4, 0.4))
			sc.solids.erase(x.box)
			sound("hill_tree", -2.0)
			burst_turf(x.p, 6, 0.8)

## Turf and earth thrown up in a ring round p.
func burst_turf(p: Vector2, n: int, force := 1.0):
	var z := ground(p)
	if n >= 12 and not flowery:                       # a landing, a slam: the air goes out from under it (the stag calls its own)
		gale(p, 230.0 * force, 0.7)
		strike(p, 56.0 * force)
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) * force
		sc.acts.bit("", p + v * 0.12, z + 6.0, v, rng.randf_range(80.0, 230.0) * force, rng.randf_range(0.7, 1.4), rng.randf_range(0.5, 1.3) * (0.42 if flowery else 1.0), ("vx_gb_stag_clod_%d" % (i % 2) if i % 3 else "vx_gb_stag_chip_%d" % (2 + i % 2)) if flowery else "vx_gb_hill_turf_%d" % (rng.randi() % 4))
	for i in range(maxi(2, n / 5)):
		dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 46.0) * force, 4.0, rng.randf_range(0.8, 1.5) * force, 22.0 * force)

## What grows here is laid flat along a line, or bends in a wave of wind (planets/pressed.gd).
func flatten(a: Vector2, b: Vector2, r: float, hard: float, way := Vector2.ZERO):
	if sc.meadow != null:
		sc.meadow.press(a, b, r, hard, way)
	if _wild(a, r) or _wild(b, r):
		sc.flora.lay(a, b, r, hard, way)

func gale(p: Vector2, r: float, hard: float):
	if sc.meadow != null:
		sc.meadow.pressed.gust(sc.t, p, r, hard)
	sc.flora.gust(p, r, hard)

## Torn petals, thrown up and along.
func petals_fly(p: Vector2, n: int, force := 1.0, push := Vector2.ZERO):
	if sc.meadow != null:
		sc.meadow.petals_up(p, n, force, push)

## How far the ground at p stands over the site's own: up on rock or a heap
## of sand, down in the pit.
func rise(p: Vector2) -> float:
	return _firm(p) + (bed.height(p) if bed != null else 0.0) + (beast.carry(p) if beast != null and beast.has_method("carry") else 0.0)

func _firm(p: Vector2) -> float:
	var z := 0.0
	for s in ([] if plain or rocky or woody or fiery or flowery else slabs):
		if int(s.state) < 2:
			var q: float = ((p - s.p) / SLAB).length()
			if q < 1.0:
				z = maxf(z, SLAB_H * smoothstep(1.0, 0.86, q))
	if pit.d > 0.5:
		var r: float = p.distance_to(pit.p) / float(pit.r)
		if r < 1.0:
			z -= float(pit.d) * pow(1.0 - r, 1.15)
	if (icy or fiery) and z == 0.0:
		z = lake.rise(p)
	return z

## How much of your pace is left you at p (surface.gd move).
func pace(p: Vector2) -> float:
	return lake.drag(p) if lake != null else 1.0

## The height of the ground itself, for whatever comes up through it: not what
## it has heaped up on its way.
func ground(p: Vector2) -> float:
	return (floor_z if bed != null else sc.site_lift(p)) + _firm(p)

## ... and with that: where a body goes into the sand.
func top(p: Vector2) -> float:
	return ground(p) + (bed.height(p) if bed != null else 0.0)

## The height of the ground there before anything was broken or dug.
func site_z(p: Vector2) -> float:
	return sc.site_lift(p)

func sand_near(p: Vector2, clear := 20.0) -> Vector2:
	if fiery:
		return lake.edge(p) if lake.hole(p) else p
	var s := rock(p, clear)
	if s.is_empty():
		return p
	var d: Vector2 = p - s.p
	d = d if d.length() > 1.0 else Vector2(0, 1)
	var e := d / (SLAB + Vector2(clear, clear))
	return s.p + d / maxf(e.length(), 0.01) * 1.02

func inside(p: Vector2, edge := 60.0) -> Vector2:
	var r := field.grow(-edge)
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))

func open_pit(p: Vector2, r: float, d: float, pull: float):
	if float(pit.d) < 1.0:
		pit.p = p
		pit.r = r
	pit.to = d
	pit.pull = pull

func close_pit():
	pit.to = 0.0
	pit.pull = 0.0

func quake(k: float, at: Vector2, reach := 520.0):
	sc.shake = maxf(sc.shake, k * clampf(1.2 - sc.player.p.distance_to(at) / reach, 0.0, 1.0))

func sound(n: String, db := -2.0, pitch := 0.0):
	g.audio.play(n, Vector2.ZERO, db, pitch)

## Sand thrown up in a ring round p.
func burst(p: Vector2, n: int, force := 1.0, size := 2.0):
	if n >= 8:
		strike(p, 40.0 + 1.6 * n * force)
	if bed != null:
		for i in range(n * 5):
			var v := Vector2.from_angle(bed.rng.randf() * TAU) * bed.rng.randf_range(10.0, 130.0) * force
			bed.grain(v.y > 0.0, p + v * 0.12, 3.0, v, bed.rng.randf_range(60.0, 230.0) * force)
		for i in range(maxi(2, n / 4)):
			var v := Vector2.from_angle(bed.rng.randf() * TAU) * bed.rng.randf_range(10.0, 90.0) * force
			bed.puff(v.y > 0.0, p + v * 0.2, 8.0, 27.0 * size, v, bed.rng.randf_range(10.0, 70.0) * force, 1.3)
		return
	var z := ground(p)
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0) * force
		sc.acts.bit("", p + v * 0.12, z + 6.0, v, rng.randf_range(80.0, 240.0) * force, rng.randf_range(0.7, 1.5), size * rng.randf_range(0.4, 1.1), "vx_an_clod_%d" % (rng.randi() % 4))
	for i in range(maxi(2, n / 5)):
		dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 46.0) * force, 4.0, 0.95 * size * rng.randf_range(0.55, 1.1), 26.0 * force)

## A billow of sand, snow or dirt.
func dust(p: Vector2, up: float, size := 1.0, vz := 8.0):
	if bed != null:
		bed.puff(true, p, up + 4.0, 46.0 * size, Vector2.from_angle(bed.rng.randf() * TAU) * 14.0, vz)
	elif icy:
		sc.acts.seqs.append({"n": "vx_gb_krak_cloud_", "k": 5, "p": p, "z": ground(p) + up, "a": rng.randf() * TAU, "sc": size, "t0": sc.t, "dur": rng.randf_range(0.7, 1.2), "vz": vz, "loop": 0.0, "order": 6.0})
		sc.acts._trim()
	else:
		sc.acts.smoke(p, ground(p) + up, size * 1.5, true)

# ----------------------------------------------------------------- stepping

func step(dt: float):
	if dt <= 0.0:
		return
	t += dt
	if down > 0.0:
		_lying(dt)
	sc.music_heat = {"wake": 1.0, "fight": 3.0 if beast.changed else 2.0, "run": 1.0, "last": 3.0}.get(phase, 0.0)
	if sc.dead or sc.leaving or sc.pfly != null:
		_work(0.0)
		_beast(dt, true)
		return
	if lake != null:
		lake.step(dt)
	pit.d = move_toward(float(pit.d), float(pit.to), dt * (26.0 if pit.to > pit.d else 34.0))
	for s in slabs:
		s.shake = maxf(0.0, float(s.shake) - dt * 1.6)
	for x in trees:
		if float(x.fell) >= 0.0:
			x.fell = minf(1.0, float(x.fell) + dt / 0.7)
	cam_k = move_toward(cam_k, _wide(), dt * 0.45)
	_work(dt)
	match phase:
		"signs":
			if signs.all(func(s): return read(s.key)):
				to("bait")
				_told()
		"wake":
			if t > WAKE_T:
				to("fight")
				if str(terms.get("mix", "")) == "bitter":
					beast.hp = minf(beast.hp, beast.top * Hunts.POISON)
		"gone":
			sc.objective.done = false
	_beast(dt, false)
	if pit.d > 1.0 and float(pit.pull) > 0.0:
		_drag(dt)
	sc.objective.p = _next()

## Does something of its den stand between the camera and you at p?
func hides(_p: Vector2) -> bool:
	return false

## How far back the camera stands, 0..1.
func _wide() -> float:
	if awake() and beast.has_method("close_by"):
		return 1.0 - beast.close_by()
	return 1.0 if awake() or (phase == "dead" and t < 6.0) else (beast.wide() if beast.has_method("wide") else 0.0)

func _beast(dt: float, off: bool):
	if bed != null:
		bed.begin()
	beast.step(dt * (Hunts.FED if fighting() and str(terms.get("mix", "")) == "meat" else 1.0), off)
	lookouts.step(dt)
	after.step(beast.marks() if awake() else [], dt)
	if beast.brain != null:
		beast.brain.tick()
	if loose != null and not off and phase == "bait":
		loose.step(dt)
		met = met or loose.met
	if bed != null:
		bed.step(dt)

## The sand runs in and takes you with it. Rock holds.
func _drag(dt: float):
	for who in [sc.player] + sc.allies:
		var d: Vector2 = pit.p - who.p
		var r: float = d.length()
		if r > float(pit.r) or r < 6.0 or not rock(who.p).is_empty() or (is_same(who, sc.player) and (sc.dead or float(sc.player.roll) > 0.0)):
			continue
		var k: float = float(pit.pull) * clampf(float(pit.d) / 40.0, 0.0, 1.0) * lerpf(1.0, 0.55, r / float(pit.r))
		var dir := d / r
		who.p = sc._move(who.p, (dir + dir.orthogonal() * 0.45) * k * dt, 5.0)

func _work(dt: float):
	if work.is_empty():
		return
	var ref: Dictionary = work.ref
	if dt <= 0.0 or sc.player.p.distance_to(ref.p) > NEAR + 14.0 or bool(sc.player.moving) and work.t > 0.25:
		work = {}
		return
	work.t += dt
	if work.t < float(work.need):
		return
	work = {}
	if ref.has("say") and signs.has(ref):
		if not terms.has("read"):
			terms.read = []
		terms.read.append(ref.key)
		sound("scan_done" if g.audio.streams.has("scan_done") else "collect", -4.0)
		g.notify(str(ref.say), Color("#8fe07a"))
	else:
		_baited(ref)

## All three signs read: now you can say what it is.
func _told():
	var first: bool = not sc.contract.has("story_job") and g.bhunts.learn(str(terms.kind))
	g.notify(("These are the marks of %s. " % _a(str(info.name)) if first else "You know its habits now. ") + "Choose the ground: set bait in one of the marked places", Color("#8fe07a"))
	if host != Vector2.INF:
		g.bhunts.say("%s. I thought so. %s" % [_a(str(info.name)).left(1).to_upper() + _a(str(info.name)).substr(1), str(Hunts.KNOW[str(terms.kind)][0])] if first else str(Hunts.KNOW[str(terms.kind)][1]), "At the camp")

static func _a(n: String) -> String:
	return ("an " if n.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + n

## You shot one that had done nothing to you.
func rouse():
	roused = true
	met = true
	var q: Vector2 = loose.at()
	var b := {"p": inside(sand_near(sc.player.p, 30.0), 80.0), "key": "shot", "label": "", "say": "", "t": 0.0, "set": true}
	bait_at = b.p
	to("wake")
	beast.wake(b)
	if str(terms.kind) in ["worm", "kraken"]:         # it comes from where it was, not from far off
		beast.p = q
	g.notify("You've made %s very angry. It's coming for you" % _a(str(info.name)), RED)

func _baited(b: Dictionary):
	bait_at = b.p
	b.set = true
	terms.bait = b.key
	to("wake")
	beast.wake(b)
	sound("machine_stop" if g.audio.streams.has("machine_stop") else "clamp", -2.0)
	g.notify(str(info.get("bait_say", "The bait is set. Get clear of it")), RED)
	if str(lookouts.info.get("say", "")) != "":
		g.notify(str(lookouts.info.say), ICE)

## Its name, once it shows itself.
func title():
	card = t_all()

func t_all() -> float:
	return sc.t

## You can't move by yourself just now: lying there, or on your way up a beast.
func grips() -> bool:
	return down > 0.0 or beast.has_method("grips") and beast.grips()

func hold() -> bool:
	return down > 0.0 or beast.has_method("holds") and beast.holds()

## You are down (surface.gd die()). True: there is a try left, and this beast
## waits for you, so it isn't the end of the job.
func fall() -> bool:
	if down > 0.0:
		return true
	if not beast.has_method("again") or not fighting() or tries_left() <= 1 or beast.frac() <= 0.0:
		return false
	terms.tries = int(terms.get("tries", 0)) + 1
	terms.broken = beast.broken_parts()
	down = DOWN_T
	sc.player.hp = 1.0
	sc.player.roll = 0.0
	sc.player.moving = false
	sound("foot_kill")
	return true

func _lying(dt: float):
	down -= dt
	if down < 1.0 and sc.player.p.distance_to(camp) > 60.0:
		sc.player.p = sc.clear_spot(camp + Vector2(-10, -54))
		for a in sc.allies:
			a.p = sc.clear_spot(camp + Vector2(rng.randf_range(-60, 60), -30.0))
			if a.down:
				a.down = false
				a.hp = float(a.max_hp) * 0.6
		sc.cam = sc.player.p
		sc.player.hp = g.personal.max_hp()
		sc.player.shield = g.personal.max_shield()
		sc.player.stam = g.personal.stamina_cap()
		sc.player.reload = 0.0
		sc.player.loaded = {}
		sc.nades = []
		_refill()
		after.drop()
		beast.again()
		var say: Array = info.get("hints", AGAIN.get(str(terms.kind), []))
		if not say.is_empty():
			g.notify(str(say[(int(terms.tries) - 1) % say.size()]), Color("#c9d6df"))
	if down <= 0.0:
		down = 0.0
		g.notify("%s left. What you cut stays cut" % ("%d tries" % tries_left() if tries_left() > 1 else "Last try"), Color("#8fe07a"))

## Whether rolls come quickly here, as in a boss fight (surface.gd).
func quick() -> bool:
	return beast.has_method("again") and fighting()

## How hard the storm over this place blows, or -1: the country's own weather.
func rain() -> float:
	return beast.storm if rocky else -1.0

func fled(p: String):
	to(p)

func killed():
	terms.done = true
	to("dead")
	close_pit()
	g.giants.on_kill(sc.contract, terms)
	g.notify("%s is dead" % str(terms.name), Color("#ffcf4a"))

## You went down, or left while it was awake: that was one try.
func lost():
	if not awake() or bool(terms.get("done", false)):
		return
	terms.tries = int(terms.get("tries", 0)) + 1
	terms.broken = beast.broken_parts()
	if int(terms.tries) >= TRIES:
		if terms.has("home"):            # it lives here: it heals, and waits (careers/haunts.gd)
			terms.tries = 0
			terms.broken = []
		else:
			terms.gone = true

func tries_left() -> int:
	return TRIES - int(terms.get("tries", 0))

func _next() -> Vector2:
	var best := INF
	var at: Vector2 = field.get_center()
	var list: Array = []
	match phase:
		"signs":
			list = signs.filter(func(s): return not read(s.key))
		"bait":
			list = baits
		"wake", "fight", "run", "last", "dead":
			return beast.marker()
		"gone":
			return sc.ramp_p
	if loose != null:
		return sc.ramp_p
	for s in list:
		var d: float = sc.player.p.distance_to(s.p)
		if d < best:
			best = d
			at = s.p
	return at

func text() -> String:
	match phase:
		"signs":
			return "Read the signs %s left: %d of %d" % [terms.name, (terms.get("read", []) as Array).size(), signs.size()]
		"bait" when loose != null:
			return "It hasn't noticed you, or doesn't care. Shoot it to wake it, or walk away" if met else ""
		"bait":
			return "Choose your ground: set bait in one of three places" + ("  ·  %d %s left" % [tries_left(), "try" if tries_left() == 1 else "tries"] if int(terms.get("tries", 0)) > 0 else "")
		"wake":
			return ("%s is coming" if baits.is_empty() else "%s is coming. Get clear of the bait") % terms.name
		"gone":
			return "It has gone for good. Collect your gear and lift off" if loose != null else "%s has gone for good. Collect your gear and lift off" % terms.name
		"dead":
			return "Take what you need from %s, then walk back to your ship" % terms.name
	return beast.text()

func check() -> bool:
	return bool(terms.get("done", false))

# --------------------------------------------------------------- your hands

## surface.update_near: true when it has found something.
func near() -> bool:
	var p: Vector2 = sc.player.p
	var key: String = g.controls.prompt("interact")
	if not work.is_empty():
		sc.near = {"kind": "giant", "ref": work.ref, "at": work.ref.p}
		sc.prompt = "%s... %d%%" % [str(work.ref.get("doing", "Reading" if signs.has(work.ref) else "Setting the bait")), int(100.0 * work.t / work.need)]
		return true
	if beast.has_method("near") and beast.near():
		return true
	if phase == "signs":
		for s in signs:
			if not read(s.key) and p.distance_to(s.p) < NEAR:
				sc.near = {"kind": "giant", "ref": s, "at": s.p, "need": READ_T}
				sc.prompt = key + " " + str(s.label)
				return true
	if phase == "bait":
		for b in baits:
			if p.distance_to(b.p) < NEAR:
				sc.near = {"kind": "giant", "ref": b, "at": b.p, "need": BAIT_T}
				sc.prompt = "%s Set %s here. %s" % [key, g.bhunts.bait_name(terms), str(b.label)]
				return true
	if _host_near(p, key):
		return true
	if p.distance_to(camp) < NEAR and not refilled and phase != "gone":
		sc.near = {"kind": "giant", "camp": true, "at": camp}
		sc.prompt = "%s Take %s ammunition and medpens" % [key, stores]
		return true
	if phase == "dead" and not beast.loot_at().is_empty():
		var l: Dictionary = beast.loot_at()
		if p.distance_to(l.p) < 70.0:
			sc.near = {"kind": "giant", "loot": true, "at": l.p}
			sc.prompt = key + " Take your parts from %s" % str(terms.name)
			return true
	return false

## Hedda and her pots, when you stand nearer to them than to the crates.
func _host_near(p: Vector2, key: String) -> bool:
	if host == Vector2.INF or not refilled and p.distance_to(camp) < p.distance_to(host):
		return false
	if phase in ["signs", "bait"]:
		for x in pots:
			if p.distance_to(x.p) < 24.0:
				var b: Dictionary = Hunts.BAITS[x.key]
				var nm: String = str(g.loadout.item_name(str(b.need[0]))).to_lower()
				sc.near = {"kind": "giant", "pot": str(x.key), "at": x.p}
				if str(terms.get("mix", "")) == str(x.key):
					sc.prompt = "%s is made up. %s" % [str(b.name), str(b.gives)]
				elif g.bhunts.can_make(str(x.key)):
					sc.prompt = "%s %s, for %d x %s. %s" % [key, str(b.name), int(b.need[1]), nm, str(b.gives)]
				else:
					sc.prompt = "%s needs %d x %s (you have %d). %s" % [str(b.name), int(b.need[1]), nm, g.loadout.pack_count(str(b.need[0])), str(b.gives)]
				return true
	if p.distance_to(host) < 34.0:
		sc.near = {"kind": "giant", "host": true, "at": host}
		sc.prompt = "%s Talk to Hedda Averill" % key
		return true
	return false

## What she has to say now: the country first, then the beast.
func _host_line() -> String:
	var l: Array = Hunts.CAMP.get("wake" if awake() else phase, Hunts.CAMP.wake)
	if phase in ["signs", "bait"] and g.bhunts.knows(str(terms.kind)):
		l = l + Hunts.KNOW[str(terms.kind)]
	talked += 1
	return str(l[(talked - 1) % l.size()])

## The same once nothing else is in reach.
func near_last() -> bool:
	return false

## A scene round the hunt can have people of its own in it: true when it moves
## this one now.
func drives(_e: Dictionary, _dt: float) -> bool:
	return false

func use(n: Dictionary):
	if n.has("camp"):
		refilled = true
		_refill()
	elif n.has("beast"):
		beast.use(str(n.beast))
	elif n.has("host"):
		g.bhunts.say(_host_line(), "At the camp")
	elif n.has("pot"):
		if g.bhunts.make_bait(terms, str(n.pot)):
			sc.acts.play("search", n.at)
			sound("skin", -4.0)
			g.notify("%s, ready to set" % str(Hunts.BAITS[str(n.pot)].name), Color("#8fe07a"))
	elif n.has("loot"):
		sc.acts.play("search", n.at)
		sound("skin", -2.0)
		sc.acts.then(0.4, func(): open_parts(n.at))
	elif work.is_empty():
		work = {"ref": n.ref, "t": 0.0, "need": float(n.need)}
		sc.acts.play("search" if signs.has(n.ref) else "plant", n.ref.p)

## Its parts, searched like any body. What you leave, found or not, lies there
## for as long as you stay.
func open_parts(at: Vector2):
	if beast.loot_at().is_empty():
		return                          # taken already: the key pressed twice
	var d := {"p": at, "items": CrateLoot.cover(beast.loot()), "kind": "body", "name": str(terms.name), "hint": "Enough for a whole set of armour, on your own bench" if g.once.MAKES.has(g.once.giant(terms)) else "There won't be another. Every part of it is here"}
	sc.drops.append(d)
	sc.open_drop(d)

func _refill():
	for k in ["ammo", "nades", "pens"]:
		match k:
			"ammo":
				sc.player.ammo = int(sc.stats().mag)
				g.loadout.restock(false)
			"nades":
				g.personal.st().grenades = maxi(int(g.personal.st().get("grenades", 0)), 3)
			"pens":
				g.personal.st().medpens = maxi(int(g.personal.st().get("medpens", 0)), 2)
	sound("collect", -2.0)
	g.notify("Full magazines, grenades and medpens", Color("#8fe07a"))

# ----------------------------------------------------------------- hitting

func shot(b: Dictionary, q: Vector2):
	if awake():
		beast.shot(b, q)
	elif loose != null and phase == "bait" and loose.hit(b, q):
		b.life = -1.0
		rouse()
	elif beast.has_method("poke"):                    # it's asleep, for now
		beast.poke(b, q)
		if loose != null and phase == "wake":
			met = true
			roused = true

func on_line(p: Vector2, q: Vector2) -> bool:
	return awake() and beast.on_line(p, q)

func swing(r: float, arc: float, dmg: float) -> bool:
	return awake() and beast.swing(r, arc, dmg)

func blast(p: Vector2, r: float, dmg: float):
	if awake():
		beast.blast(p, r, dmg)
	elif loose != null and phase == "bait" and loose.near_blast(p, r):
		rouse()

## A blow on everybody within r of p. k: share of what it hits for.
func blow(p: Vector2, r: float, dmg: float) -> bool:
	var hit := false
	if not sc.dead and not hold() and sc.player.p.distance_to(p) < r and not sc.rolls.dodged():
		sc.hurt_player(dmg, p, true)
		shove(sc.player, p, 26.0)
		hit = true
	for a in sc.allies:
		if not a.down and a.p.distance_to(p) < r:
			sc.hurt_ally(a, dmg * 0.6, p)
	return hit

func shove(who: Dictionary, from: Vector2, l: float):
	var d: Vector2 = who.p - from
	who.p = sc._move(who.p, (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * l, 6.0)

# ------------------------------------------------------------------ camera

func zoom() -> float:
	return lerpf(1.0, float(info.get("zoom", PULL_BACK)), smoothstep(0.0, 1.0, cam_k))

func focus(home: Vector2) -> Vector2:
	if cam_k <= 0.0:
		return home
	var b: Vector2 = beast.look_at()
	var fall: bool = phase == "dead" or beast.frac() <= 0.0          # its end is worth looking away for
	var up: float = beast.rising() if beast.has_method("rising") else 0.0
	var d: Vector2 = (b - home).limit_length(420.0 if fall else float(info.get("pan", 330.0 + 90.0 * up if plain else 260.0)) + (220.0 * up if woody or fiery else 0.0))
	return home + d * (0.85 if fall else (0.55 if not rocky and not woody and not fiery else 0.66) + 0.14 * up) * smoothstep(0.0, 1.0, cam_k)

# ----------------------------------------------------------------- drawing

func draw(v):
	if plain:
		_draw_plain(v)
	if rocky:
		_draw_rock(v)
	if woody:
		_draw_wood(v)
	if fiery:
		_draw_lava(v)
	if flowery:
		_draw_meadow(v)
	for s in ([] if plain or rocky or woody or fiery or flowery else slabs):
		if sc.visible_at(s.p, 180.0):
			var j: float = float(s.shake)
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.0 * j
			v.put(("vx_bp_" + str(cover[int(s.v)]) + "%s" if own != "" else ("vx_gb_krak_floe_%d" if icy else "vx_gb_worm_slab_%d") % int(s.v) + "%s") % [ ["", "_c", "_r"][int(s.state)]], s.p + off, 0.0, 1.0, Color(0, 0, 0, 1),
				sc.site_lift(s.p) - (1.0 if not icy or int(s.state) < 2 or own != "" else 14.0), s.p.y - SLAB.y - 24.0)
	if icy:
		lake.draw(v)
	var gz := 0.0
	for s in signs:
		if sc.visible_at(s.p, 100.0):
			gz = sc.ground_lift(s.p)
			_sign(v, s, gz)
	if phase in ["bait", "wake"]:
		for b in baits:
			if sc.visible_at(b.p, 60.0) and (phase == "bait" or (b.get("set", false) and not beast.ate())):
				gz = sc.ground_lift(b.p)
				if b.get("set", false):
					v.put(str(info.get("bait", "vx_gb_worm_bait")), b.p, 0.25 + sin(sc.t * 5.0) * 0.03, 1.0, Color(0, 0, 0, 1), gz, b.p.y)
				else:
					v.add_light(b.p, gz + 8.0, 70.0, Color(1.0, 0.6, 0.25), 0.55 + 0.25 * sin(sc.t * 3.0))
					v.put("vx_act_stake" if v.has_sprite("vx_act_stake") else "vx_gb_worm_spine_1", b.p, 0.0, 1.6, Color(0, 0, 0, 1), gz, b.p.y)
	if (plain or icy or rocky or woody or fiery or flowery) and phase != "bait":
		for b in baits:
			if b.get("set", false) and beast.ate() and sc.visible_at(b.p, 60.0) and not (icy and lake.hole(b.p + Vector2(0, 58))):
				if icy:
					v.put("vx_gb_krak_winch_x", b.p + Vector2(0, 58), 0.4, 1.0, Color(0, 0, 0, 1), sc.ground_lift(b.p + Vector2(0, 58)), b.p.y + 20.0)
				else:
					v.put("vx_gb_ray_rod_x" if rocky else "vx_gb_stilt_knock_x" if woody else "vx_gb_crab_chill_x" if fiery else "vx_gb_stag_rattle_x" if flowery else "vx_gb_hill_post_x", b.p, 0.4, 1.0, Color(0, 0, 0, 1), sc.ground_lift(b.p), b.p.y - 20.0)
	if host != Vector2.INF:
		_draw_host(v)
	if loose == null and sc.visible_at(camp, 120.0):
		gz = sc.ground_lift(camp)
		v.put("vx_wd_tent", camp + Vector2(-46, -14), 0.0, 1.0, Color(0, 0, 0, 1), gz, camp.y - 14.0)
		v.put("vx_wd_fire", camp + Vector2(30, 10), 0.0, 1.0, Color(0, 0, 0, 1), gz, camp.y + 10.0)
		if not refilled:
			v.put("vx_dec_crates", camp, 0.4, 1.0, Color(0, 0, 0.2, 1), gz, camp.y)
			v.add_light(camp, gz + 12.0, 60.0, Color(1.0, 0.75, 0.3), 0.6)
	lookouts.draw(v)
	beast.draw(v)

## Hedda by her fire, down behind her crates while it is awake.
func _draw_host(v):
	if sc.visible_at(host, 60.0):
		var z: float = sc.ground_lift(host)
		var near: bool = host.distance_to(sc.player.p) < 90.0
		if awake():
			Cast.draw(v, Hunts.WHO, host, (beast.look_at() - host).angle(), z, host.y, "fold")
		else:
			Cast.meet(v, Hunts.WHO, host, z, host.y, sc.player.p, sc.t)
		if near:
			v.add_light(host + Vector2(0, 26), z + 34.0, 70.0, Color(1.0, 0.8, 0.55), 0.6)
	for x in pots:
		if sc.visible_at(x.p, 60.0):
			var lit: bool = sc.near is Dictionary and str(sc.near.get("pot", "")) == str(x.key)
			if str(x.key) == "bitter":
				v.add_light(x.p, sc.ground_lift(x.p) + 6.0, 60.0, Color(1.0, 0.6, 0.25), 0.8 + 0.12 * sin(sc.t * 9.0))
			v.put("vx_gb_bait_" + str(x.key), x.p, 0.0, 0.72, Color(0, 0, 0.2 if lit else 0.0, 1), sc.ground_lift(x.p), x.p.y)

func _draw_rock(v):
	for s in slabs:
		if sc.visible_at(s.p, 170.0):
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.5 * float(s.shake)
			var live: bool = float(s.charged) > 0.0 and int(s.state) < 2
			v.put(("vx_bp_" + str(cover[int(s.v)]) if own != "" else "vx_gb_ray_spire_%d" % int(s.v)) + ["", "_c", "_r"][int(s.state)] + (("h" if int(s.state) else "_h") if live else ""), s.p + off, 0.0, 1.0 if own != "" else SPIRE, Color(0, 0, 0, 1), sc.site_lift(s.p) - 1.0, s.p.y + (-60.0 if int(s.state) >= 2 else 8.0))
			if live:
				var k := clampf(float(s.charged), 0.0, 1.0) * (0.85 + 0.25 * sin(sc.t * 13.0 + s.p.x))
				v.add_light(s.p + Vector2(0, 30), sc.site_lift(s.p) + 40.0, 190.0, Color(0.45, 0.85, 1.0), 1.3 * k)
	for q in wall:
		if sc.visible_at(q[0], 200.0):
			v.put("vx_bp_" + str(cover[int(q[1])]) if own != "" else "vx_gb_ray_spire_%d%s" % [int(q[1]), "_c" if float(q[2]) < 1.4 else ""], q[0], 0.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 3.0, q[0].y + 12.0)

func _draw_lava(v):
	lake.draw(v)
	var on: Vector2 = sc.player.p                      # dark ground, dark armour: the glow of the place picks you out
	v.add_light(on + Vector2(0, 14), ground(on) + 34.0, 62.0, Color(1.0, 0.80, 0.62), 0.55)
	for s in slabs:
		if sc.visible_at(s.p, 170.0):
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.5 * float(s.shake)
			v.put("vx_gb_crab_col_%d%s" % [int(s.v), ["", "_c", "_r"][int(s.state)]], s.p + off, 0.0, 1.0, Color(0, 0, 0, 1), sc.site_lift(s.p) - 1.0, s.p.y + (-40.0 if int(s.state) >= 2 else 14.0))
	for q in wall:
		if sc.visible_at(q[0], 200.0):
			v.put("vx_gb_crab_col_%d" % int(q[1]), q[0], 0.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 3.0, q[0].y + 12.0)

func _draw_wood(v):
	for s in slabs:
		if int(s.state) < 3 and sc.visible_at(s.p, 170.0):
			var j: float = float(s.shake)
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.5 * j
			v.put("vx_gb_stilt_tree_%d%s" % [int(s.v), ["", "_c", "_r"][int(s.state)]], s.p + off, 0.0, 1.0, Color(0, 0, 0, 1), sc.site_lift(s.p) - 1.0, s.p.y + (-20.0 if int(s.state) >= 2 else 4.0))
	for q in wall:
		if sc.visible_at(q[0], 200.0):
			v.put("vx_gb_stilt_tree_%d" % int(q[1]), q[0], float(q[2]) * 7.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 2.0, q[0].y)
	_draw_trees(v)

func _draw_meadow(v):
	for s in slabs:
		if sc.visible_at(s.p, 210.0):
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.5 * float(s.shake)
			v.put(bark % int(s.v) if int(s.state) == 0 else "vx_gb_stag_tree_%d%s" % [int(s.v), ["", "_c", "_r"][int(s.state)]], s.p + off, 0.0, 1.0, Color(0, 0, 0, 1), sc.site_lift(s.p) - 1.0, s.p.y + (-20.0 if int(s.state) >= 2 else 4.0))
			if int(s.state) < 2:
				v.put("vx_gb_stag_crown_%d" % int(s.v), s.p + off * 1.6, 0.0, 1.0, Color(0, 0, 0, 1), sc.site_lift(s.p) - 1.0 + CROWN, s.p.y + 5.0)
				v.add_light(s.p + Vector2(0, 30), sc.site_lift(s.p) + 90.0, 170.0, Color(0.72, 0.62, 1.0), 0.40 + 0.05 * sin(sc.t * 0.9 + s.p.x))
	for q in wall:
		if sc.visible_at(q[0], 210.0):
			v.put(bark % int(q[1]), q[0], 0.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 2.0, q[0].y)
			v.put("vx_gb_stag_crown_%d" % int(q[1]), q[0], 0.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 2.0 + CROWN * float(q[2]), q[0].y + 1.0)

func _draw_plain(v):
	for s in slabs:
		if sc.visible_at(s.p, 150.0):
			var j: float = float(s.shake)
			var off := Vector2(sin(sc.t * 61.0), cos(sc.t * 53.0)) * 2.5 * j
			var down: bool = int(s.state) >= 2
			v.put("vx_gb_hill_crag_%d%s" % [int(s.v), ["", "_c", "_r"][int(s.state)]], s.p + off, 0.0, 1.0, Color(0, 0, 0, 1), sc.site_lift(s.p) - 2.0, s.p.y + (-40.0 if down else 10.0))
	for q in wall:
		if sc.visible_at(q[0], 170.0):
			v.put("vx_gb_hill_crag_%d" % int(q[1]), q[0], 0.0, float(q[2]), Color(0, 0, 0, 1), sc.site_lift(q[0] + Vector2(0, 30)) - 3.0, q[0].y + 12.0)
	for x in falls:
		if sc.visible_at(x.p, 60.0):
			v.put("vx_gb_hill_boulder_1", x.p, float(x.a), float(x.k), Color(0, 0, 0, 1), sc.site_lift(x.p) - 4.0, x.p.y)
	_draw_trees(v)

func _draw_trees(v):
	for x in trees:
		if sc.visible_at(x.p, 130.0):
			var nm := wood_of(int(x.v)) if x.has("v") else wood()
			var z: float = sc.site_lift(x.p)
			if float(x.fell) < 0.0:
				v.put(nm, x.p, float(x.a), float(x.k), Color(0, 0, 0, 1), z, x.p.y)
			else:
				var d: Vector2 = x.dir
				var lean := Basis(Vector3(-d.y, d.x, 0), 1.42 * ease(float(x.fell), 2.6)) * Basis(Vector3(0, 0, 1), float(x.a))
				v.put_limb(nm, Vector3(x.p.x, x.p.y, z + 3.0), lean, Vector3.ZERO, float(x.k), 0.0, x.p.y - 8.0, z)

func _sign(v, s: Dictionary, gz: float):
	var done := read(s.key)
	var hot := 0.0 if done or phase != "signs" else 0.10 + 0.08 * sin(sc.t * 3.0)
	match str(s.model):
		"dome":
			v.put("vx_gb_krak_dome", s.p, 0.0, 1.0, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 80.0)
		"spines":
			for i in range(5):
				var o := Vector2(-52 + i * 25, sin(i * 2.1) * 13.0)
				v.put("vx_gb_worm_spine_%d" % (i % 2), s.p + o, 2.4 + i * 0.5, 1.5, Color(0, 0, hot, 1), gz - 1.0, s.p.y + o.y)
			v.put("vx_gb_worm_shard_0", s.p + Vector2(8, 14), 0.6, 1.6, Color(0, 0, hot, 1), gz, s.p.y + 14.0)
			v.put("vx_gb_worm_shard_1", s.p + Vector2(-34, 20), 2.0, 1.5, Color(0, 0, hot, 1), gz, s.p.y + 20.0)
		"prints":
			for i in range(8):
				var o := Vector2(-150 + i * 42, (24.0 if i % 2 else -24.0) + i * 5.0)
				v.put("vx_gb_hill_print", s.p + o, 0.12, 1.0, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 60.0)
				if i % 4 == 2:                             # the foot it drags
					v.put("vx_gb_hill_scar", s.p + o + Vector2(-34, -2), 0.12, 0.6, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 60.0)
		"tracks":
			v.put("vx_gb_crab_tracks", s.p, 0.10, 1.0, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 90.0)
		"holes":                                         # two rows of them, and one leg that drags
			for i in range(9):
				var o := Vector2(-168 + i * 42, (34.0 if i % 2 else -34.0) + 6.0 * sin(i * 1.7))
				v.put("vx_gb_stilt_hole", s.p + o, i * 1.3, 0.92, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 70.0)
		"gored":
			v.put("vx_gb_hill_crag_1_c", s.p + Vector2(0, -26), 0.0, 0.8, Color(0, 0, hot, 1), gz - 2.0, s.p.y - 20.0)
			v.put("vx_gb_hill_scar", s.p + Vector2(-26, 22), 0.5, 1.0, Color(0, 0, hot, 1), gz - 1.0, s.p.y - 10.0)
			for i in range(3):
				v.put("vx_gb_hill_chip_%d" % i, s.p + Vector2(-20 + i * 24, 16 + (i % 2) * 14), i * 2.1, 1.4, Color(0, 0, hot, 1), gz, s.p.y + 20.0)
		"rock":
			v.put("vx_gb_worm_shard_1", s.p, 1.1, 1.7, Color(0, 0, hot, 1), gz, s.p.y)
			for i in range(4):
				v.put("vx_gb_worm_stone", s.p + Vector2(-40 + i * 27, 10 - (i % 2) * 24), i * 1.3, 0.9 + 0.2 * (i % 3), Color(0, 0, hot, 1), gz - 3.0, s.p.y + 10 - (i % 2) * 24)
		_:
			v.put(str(s.model), s.p, float(s.a), float(s.k), Color(0, 0, hot, 1), gz, s.p.y + 8.0)
	if not done and phase == "signs":
		v.add_light(s.p, gz + 14.0, 90.0, Color(0.6, 0.9, 1.0), 0.5 + 0.2 * sin(sc.t * 3.0))

func shade():
	if plain:
		for s in slabs:
			sc._shadow(s.p + Vector2(8, 6), 74.0 if int(s.state) < 2 else 60.0, 0.75)
		for x in trees:
			sc._shadow(x.p, 34.0, 0.55)
	if fiery:
		for s in slabs:
			sc._shadow(s.p + Vector2(10, 4), 86.0 if int(s.state) < 2 else 66.0, 0.8)
	if woody:
		for s in slabs:
			sc._shadow(s.p + Vector2(12, 6), 62.0 if int(s.state) < 2 else 44.0, 0.8)
		for x in trees:
			sc._shadow(x.p + Vector2(8, 4), 44.0, 0.6)
	if flowery:
		for s in slabs:
			sc._shadow(s.p + Vector2(12, 6), 70.0 if int(s.state) < 2 else 48.0, 0.8)
	if rocky:
		for s in slabs:
			sc._shadow(s.p + Vector2(10, 4), 98.0 if int(s.state) < 2 else 78.0, 0.8)
	lookouts.shade()
	beast.shade()
	after.draw(sc.shade)

func fx(ci: CanvasItem, vt: float):
	if beast.has_method("fx"):
		beast.fx(ci, vt)

func place_sand(vt: float):
	if lake != null:
		lake.place(vt)
	if bed != null:
		bed.place(sc.view_rect, sc.world.scale, vt, floor_z, pit)

## Its name as it comes, and how it stands: health, and the pieces still on it.
func hud(ci: Control):
	var caps: Font = g.ui.ui_caps if g.ui != null else null
	if caps == null:
		return
	var sz: Vector2 = ci.get_viewport_rect().size
	var w: float = sz.x
	var u: float = sc.t - card
	if u >= 0.0 and u < 5.0:
		var a := smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(4.0, 5.0, u))
		var y: float = sz.y * 0.64
		var nm := str(terms.name).to_upper()
		var nw := caps.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		ci.draw_rect(Rect2(0, y - 56.0, w, 96.0), Color(0.01, 0.02, 0.04, 0.55 * a))
		ci.draw_string(caps, Vector2((w - nw) * 0.5, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(0.93, 0.97, 1.0, a))
		var sub := str(info.name)
		var sw := caps.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		ci.draw_string(caps, Vector2((w - sw) * 0.5, y + 26.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.65, 0.88, 0.95, a))
	if fighting() and not sc.dead:
		var bw := minf(480.0, w * 0.31)
		var o := Vector2((w - bw) * 0.5, 58.0)
		ci.draw_string(caps, o - Vector2(0, 7), str(terms.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.93, 0.97, 1.0, 0.95))
		ci.draw_rect(Rect2(o - Vector2(2, 2), Vector2(bw + 4, 11)), Color(0.02, 0.04, 0.07, 0.75))
		var f: float = clampf(beast.frac(), 0.0, 1.0)
		ci.draw_rect(Rect2(o, Vector2(bw * f, 7)), Color("#e8f6ff") if beast.open() < 0.4 else Color("#ffd27a"))
		for c in info.cuts:
			ci.draw_rect(Rect2(o + Vector2(bw * float(c) - 1, 0), Vector2(2, 7)), Color(0.02, 0.04, 0.07, 0.9))
		var x := o.x
		var gold: Array = beast.brain.left().map(func(k): return str(k)) if fighting() and beast.brain != null else []
		for pc in beast.pieces():
			var tx := str(pc.name)
			var tw := caps.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 26.0
			var gone: bool = pc.gone
			ci.draw_rect(Rect2(x, o.y + 14.0, tw - 6.0, 17.0), Color(0.02, 0.04, 0.07, 0.6))
			if not gone:
				ci.draw_rect(Rect2(x, o.y + 29.0, (tw - 6.0) * float(pc.k), 2.0), Color("#ffd27a") if gold.has(str(pc.get("key", ""))) else Color("#8fd8ea"))
			ci.draw_string(caps, Vector2(x + 7.0, o.y + 27.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.62, 0.4, 0.9) if gone else Color(0.8, 0.92, 0.97, 0.85))
			if gone:
				ci.draw_line(Vector2(x + 4.0, o.y + 22.5), Vector2(x + tw - 10.0, o.y + 22.5), Color(1, 0.62, 0.4, 0.8), 1.5)
			x += tw
	if beast.has_method("hud"):
		beast.hud(ci, caps)
	if down > 0.0:
		var a := smoothstep(0.0, 0.7, DOWN_T - down) * (1.0 - smoothstep(0.35, 0.0, down))
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.01, 0.03, 0.96 * a))
		var tx := "%d of %d tries left" % [tries_left(), TRIES]
		var tw := caps.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		ci.draw_string(caps, Vector2((w - tw) * 0.5, sz.y * 0.5), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.93, 0.97, 1.0, a))
