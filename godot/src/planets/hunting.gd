extends RefCounted
## Hunting: what turns the wild animals of wildlife.gd into game. They can be
## shot, struck and blown up; the shy ones bolt, the stout ones turn and
## charge when hurt, and hunters (stalkers in packs, lone ravagers) come for
## you: they stalk in, crouch as a warning, spring, bite and circle off. Roll
## or step aside while they crouch.
##
## A dead animal lies where it fell and is searched like any body (sc.drops).
## A clean kill (a few shots, no explosives) keeps the hide whole and may give
## a prime one. Alphas are bigger and rarer and always carry a trophy.
## Materials are pack items (loadout.gd LOOT); recipes: tools/content.py
## CRAFT_HIDES.
##
## Hunters live on wild sites only, well away from your ship, and stay away
## while you work any contract but a hunt. The hunt contract (ground.gd
## SURFACE_TYPES.hunt) keeps its terms in m.hunt: see terms().

const Biomes := preload("res://src/planets/biomes.gd")
const T := 24.0

## name, health, temper, damage a hit, and the body: [item, least, most, chance]
const GAME := {
	"antler": ["Antler", 60.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["horn", 1, 1, 0.55], ["meat", 1, 2, 0.9]]],
	"loper": ["Loper", 50.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["meat", 1, 2, 0.9]]],
	"woolback": ["Woolback", 170.0, "stout", 20.0, [["pelt", 1, 2, 1.0], ["horn", 1, 2, 0.8], ["meat", 2, 3, 1.0]]],
	"tapir": ["Tapir", 85.0, "stout", 12.0, [["hide", 1, 2, 1.0], ["meat", 1, 3, 0.9]]],
	"hopper": ["Hopper", 16.0, "shy", 0.0, [["pelt", 1, 1, 0.6], ["meat", 1, 1, 0.8]]],
	"lizard": ["Sand lizard", 16.0, "shy", 0.0, [["hide", 1, 1, 0.6], ["gland", 1, 1, 0.25]]],
	"crab": ["Shore crab", 28.0, "stout", 7.0, [["chitin", 1, 1, 0.8], ["meat", 1, 1, 0.6]]],
	"beetle": ["Ironback beetle", 60.0, "stout", 9.0, [["chitin", 1, 2, 1.0], ["gland", 1, 1, 0.35]]],
	"snail": ["Shellback snail", 40.0, "shy", 0.0, [["chitin", 1, 1, 0.8], ["gland", 1, 1, 0.5], ["lumen", 1, 1, 0.12]]],
	"frog": ["Bog frog", 14.0, "shy", 0.0, [["gland", 1, 1, 0.55]]],
	"waddler": ["Waddler", 20.0, "shy", 0.0, [["pelt", 1, 1, 0.7], ["meat", 1, 1, 0.5]]],
	"stalker": ["Stalker", 80.0, "hunter", 15.0, [["pelt", 1, 2, 1.0], ["horn", 1, 2, 0.7], ["gland", 1, 1, 0.3]]],
	"ravager": ["Ravager", 260.0, "hunter", 24.0, [["chitin", 2, 3, 1.0], ["horn", 2, 3, 1.0], ["gland", 1, 2, 0.8], ["lumen", 1, 1, 0.15]]]}
const ON_BACK := ["crab", "beetle", "snail"]      # these die on their backs; the rest on either side
const HIDES := ["hide", "pelt", "chitin"]
## The hunter of each biome: [animal, skin] (none on the beach). Alphas wear
## their own skin.
const HUNTERS := {
	"meadow": ["stalker", ""], "woodland": ["stalker", ""], "savanna": ["stalker", ""], "marsh": ["stalker", ""], "jungle": ["stalker", ""], "oasis": ["stalker", ""],
	"snowfield": ["stalker", "_v2"], "taiga": ["stalker", "_v2"], "tundra": ["stalker", "_v2"],
	"desert": ["ravager", ""], "badlands": ["ravager", ""], "ironwood": ["ravager", ""], "ashland": ["ravager", ""], "emberwood": ["ravager", ""], "fungal": ["ravager", ""],
	"mire": ["ravager", ""], "crystal": ["ravager", ""], "glowwild": ["ravager", ""], "barrens": ["ravager", ""], "hollows": ["ravager", ""]}
const ALPHA_SKIN := {"stalker": "_v3", "ravager": "_v2"}
const NAMES := ["Old Grist", "Split Ear", "The Widow", "Longtooth", "Ash Mother", "Gravel", "Pale Tom", "The Tithe", "Red Marrow", "Hush"]

const ROAM_ODDS := 0.5           # a wild site has hunters about
const ALPHA_ODDS := 0.12         # ... and one is an alpha; also a herd's bull
const NOTICE := 235.0            # a hunter spots you this near (weather and dark shorten it)
const GIVE_UP := 540.0
const REACH := {"stalker": 78.0, "ravager": 92.0}
const WIND := 0.5                # s it crouches before it springs: your warning
const LEAP_T := 0.32
const LEAP_V := 300.0
const MAD_T := 7.0               # s a stout animal keeps after you once hurt
const CLEAN := 4                 # shots or fewer for a clean kill (more for the big ones)
const MAX_BODIES := 16
const DRIVEN := 0.4              # health at which a "drive" hunt's quarry gives up and runs

var sc
var fauna
var rng := RandomNumberGenerator.new()
var terms := {}                  # the running hunt's m.hunt, or {}
var warned := false

func _init(f):
	fauna = f
	sc = f.sc
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x6a11 ^ (int(sc.g.sites.st().visits.get(str(sc.site.get("key", "")), 0)) * 7919)
	for a in fauna.beasts:
		arm(a)
	if str(sc.contract.get("type", "")) == "hunt":
		terms = sc.contract.hunt
		_stock()
	elif int(sc.contract.get("beasts", 0)) > 0:
		_pack(int(sc.contract.beasts))       # a story's landing (story.gd land_contract)
	elif sc.contract.is_empty() and bool(sc.site.get("wild", false)):
		if rng.randf() < ROAM_ODDS:
			_pack(3 if _hunter()[0] == "stalker" else 1, rng.randf() < ALPHA_ODDS)
		var big: Array = fauna.beasts.filter(func(a): return a.has("hp") and float(a.max) >= 50.0 and a.temper != "hunter")
		if not big.is_empty() and rng.randf() < ALPHA_ODDS * 2.0:
			crown(big[rng.randi() % big.size()])

## Give a beast its health and temper (birds and cats are left alone).
func arm(a: Dictionary):
	if not GAME.has(a.kind):
		return
	var gm: Array = GAME[a.kind]
	var k: float = 1.0 + 0.22 * float(sc.tier_n() - 1)
	a.merge({"hp": gm[1] * k, "max": gm[1] * k, "temper": gm[2], "dmg": gm[3] * (1.0 + 0.12 * float(sc.tier_n() - 1)), "name": gm[0], "st": "calm", "t": 0.0, "cd": 0.0, "mad": 0.0,
		"hits": 0, "blast": false, "alpha": false, "flash": 0.0, "dash": Vector2.ZERO, "bit": false}, true)

## The pack's alpha, or a herd's old bull.
func crown(a: Dictionary, nm := ""):
	a.alpha = true
	a.k *= 1.3
	a.hp *= 2.0
	a.max = a.hp
	a.dmg *= 1.35
	if a.temper == "shy":
		a.temper = "stout"
		a.dmg = 14.0
	if ALPHA_SKIN.has(a.kind):
		a.nm = "vx_an_" + a.kind + ALPHA_SKIN[a.kind]
		a.last = a.nm
	a.name = nm if nm != "" else "Alpha " + str(a.name).to_lower()

func _hunter() -> Array:
	return HUNTERS.get(Biomes.key_of(sc.site), ["", ""])

## Hunters at a den well away from your ship.
func _pack(n: int, alpha := false, nm := "") -> Array:
	var h := _hunter()
	return _herd(h[0], h[1], n, 560.0, alpha, nm) if h[0] != "" else []

func _herd(kind: String, skin: String, n: int, clear: float, alpha := false, nm := "") -> Array:
	var home: Vector2 = fauna._spot(clear)
	if home == Vector2.ZERO:
		home = fauna._spot(clear * 0.5)
	if home == Vector2.ZERO:
		home = sc.clear_spot(sc.map.focus)
	var out: Array = []
	for i in range(n):
		fauna._add(kind, skin, home, 50.0)
		var a: Dictionary = fauna.beasts[-1]
		arm(a)
		if alpha and i == 0:
			crown(a, nm)
		out.append(a)
	return out

# ---------------------------------------------------------------- contracts

## The terms of a hunt at a site: {mode, kind, ...}. "alpha": kill the named
## one. "drive": hurt it until it runs for good (story.gd). "cull": kill n of the pack. "hides": carry n of an item back.
static func terms_for(site: Dictionary, tier: int, r: RandomNumberGenerator) -> Dictionary:
	var h: Array = HUNTERS.get(Biomes.key_of(site), ["", ""])
	var modes: Array = ["alpha", "cull", "hides"] if h[0] != "" else ["hides"]
	match str(modes[r.randi() % modes.size()]):
		"alpha":
			return {"mode": "alpha", "kind": h[0], "name": NAMES[r.randi() % NAMES.size()]}
		"cull":
			return {"mode": "cull", "kind": h[0], "n": (3 + tier) if h[0] == "stalker" else (2 + tier / 2), "got": 0}
	var herds: Array = Biomes.of(site).herds.filter(func(e): return float(GAME[str(e[0]).trim_suffix("_v2")][4][0][3]) >= 0.6 and GAME[str(e[0]).trim_suffix("_v2")][4][0][0] in HIDES)
	if herds.is_empty():
		return {"mode": "alpha", "kind": h[0], "name": NAMES[r.randi() % NAMES.size()]} if h[0] != "" else {}
	var kind := str(herds[r.randi() % herds.size()][0])
	return {"mode": "hides", "kind": kind, "item": GAME[kind.trim_suffix("_v2")][4][0][0], "n": 3 + mini(tier, 4)}

static func title(kind: String) -> String:
	return str(GAME[kind.trim_suffix("_v2")][0]).to_lower()

static func brief(h: Dictionary, place: String, body: String, item: String) -> String:
	match str(h.mode):
		"alpha":
			return "%s, a %s, has driven everyone off %s on %s. Track it down and kill it" % [h.name, title(h.kind), place, body]
		"cull":
			return "%s have taken over %s on %s. Kill %d so people can go back to work" % [title(h.kind).capitalize() + "s", place, body, int(h.n)]
	return "An outfitter wants %d x %s from the %ss at %s on %s. Use few shots and no explosives: they spoil the hide" % [int(h.n), item.to_lower(), title(h.kind), place, body]

func _stock():
	var pre: Array = fauna.beasts.filter(func(a): return a.kind == str(terms.kind).trim_suffix("_v2"))
	match str(terms.mode):
		"alpha", "drive":
			if not bool(terms.get("done", false)):
				var q: Array
				if str(terms.kind) == _hunter()[0]:
					q = _pack(1 + (sc.tier_n() if terms.kind == "stalker" else 0), true, str(terms.name))
				else:
					q = _herd(str(terms.kind), "", 1, 560.0, true, str(terms.name))      # a stranger to this country
				var big: Dictionary = q[0]
				big.max *= float(terms.get("weak", 1.0))      # poisoned bait: a story's choice
				big.hp = big.max
				if int(terms.get("pack", 0)) > 0:
					_pack(int(terms.pack))
		"cull":
			var left := int(terms.n) - int(terms.got)
			while left > 0:
				left -= maxi(1, _pack(mini(left, 3 if terms.kind == "stalker" else 1)).size())
		"hides":
			var short := int(terms.n) + 3 - pre.size()
			while short > 0:
				var kind := str(terms.kind)
				short -= maxi(1, _herd(kind.trim_suffix("_v2"), "_v2" if kind.ends_with("_v2") else "", mini(short, 4), 240.0).size())

func quarry() -> Array:
	return fauna.beasts.filter(func(a): return a.has("hp") and a.kind == str(terms.kind).trim_suffix("_v2") and (not terms.mode in ["alpha", "drive"] or a.alpha))

## Done yet? Also keeps the objective marker on the nearest of them.
func check() -> bool:
	match str(terms.mode):
		"alpha", "drive":
			if bool(terms.get("done", false)):
				return true
		"cull":
			if int(terms.got) >= int(terms.n):
				return true
		"hides":
			if sc.g.loadout.pack_count(str(terms.item)) >= int(terms.n):
				return true
	var best := INF
	for a in quarry():
		var d: float = a.p.distance_to(sc.player.p)
		if d < best:
			best = d
			sc.objective.p = a.p
	return false

func text() -> String:
	var d: Vector2 = sc.objective.p - sc.player.p
	var way := "%d m %s" % [int(d.length() / 10.0), ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4)), 8)]]
	match str(terms.mode):
		"alpha":
			return "Hunt %s: %s" % [terms.name, way]
		"drive":
			var q := quarry()
			var hp: float = float(q[0].hp) / float(q[0].max) if not q.is_empty() else 1.0
			return "Drive %s off, don't kill it: %s%s" % [terms.name, way, "  (%d%% of its nerve left)" % int(100.0 * clampf((hp - DRIVEN) / (1.0 - DRIVEN), 0.0, 1.0)) if hp < 1.0 else ""]
		"cull":
			return "%ss killed: %d of %d. Nearest: %s" % [title(terms.kind).capitalize(), int(terms.got), int(terms.n), way]
	return "%s in your pack: %d of %d. Nearest %s: %s" % [sc.g.loadout.item_name(str(terms.item)), sc.g.loadout.pack_count(str(terms.item)), int(terms.n), title(terms.kind), way]

## The outfitter's hides leave your pack as you lift off. False if you are
## short after all.
func hand_over() -> bool:
	if str(terms.get("mode", "")) != "hides":
		return true
	if sc.g.loadout.pack_count(str(terms.item)) < int(terms.n):
		return false
	sc.g.loadout.pack_take(str(terms.item), int(terms.n))
	return true

# ------------------------------------------------------------------ hitting

func reach(a: Dictionary) -> float:
	return float(fauna.SPEC[a.kind][6]) * a.k + 6.0

func on_line(p: Vector2, q: Vector2) -> Dictionary:
	var best := INF
	var out := {}
	for a in fauna.beasts:
		if a.has("hp") and a.p.distance_squared_to(p) < best and Geometry2D.get_closest_point_to_segment(a.p, p, q).distance_to(a.p) < reach(a):
			best = a.p.distance_squared_to(p)
			out = a
	return out

## A shot of yours crossing from p to q this frame.
func shot(b: Dictionary, q: Vector2):
	var a := on_line(b.p, q)
	if a.is_empty() or (b.get("wild", []) as Array).any(func(o): return is_same(o, a)):
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	sc.acts.splash(a.p - dir * 6.0, dir.angle(), sc.GUN_H)
	if float(b.get("knock", 0.0)) > 0.0 and float(a.max) < 120.0:
		a.p = sc.move(a.p, dir * float(b.knock), float(fauna.SPEC[a.kind][6]))
	hurt(a, float(b.dmg), b.get("from", sc.player.p))
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [a]
	else:
		b.life = -1.0

func swing(r: float, arc: float, dmg: float) -> bool:
	var hit := false
	for a in fauna.beasts.duplicate():
		if not a.has("hp"):
			continue
		var d: Vector2 = a.p - sc.player.p
		if d.length() < r + reach(a) and absf(angle_difference(sc.aim.angle(), d.angle())) < arc:
			hit = true
			hurt(a, dmg, sc.player.p)
	return hit

func blast(p: Vector2, r: float, dmg: float):
	for a in fauna.beasts.duplicate():
		if a.has("hp") and a.p.distance_to(p) < r and sc.los(p, a.p):
			a.blast = true
			hurt(a, dmg * (1.0 - 0.6 * a.p.distance_to(p) / r), p)

func hurt(a: Dictionary, dmg: float, from: Vector2):
	a.hits += 1
	a.hp -= dmg
	a.flash = 1.0
	sc.acts.chips(a.p, (a.p - from).normalized(), 2, 10.0, "vx_act_spark", 0.5)
	if a.st == "leave":
		a.hp = maxf(1.0, a.hp)
		return
	if a.alpha and str(terms.get("mode", "")) == "drive" and a.hp < a.max * DRIVEN:
		a.hp = maxf(1.0, a.hp)
		terms.done = true
		_leave(a)
		sc.g.notify("%s has had enough. It's running for the high ground" % str(a.name), Color("#8fe07a"))
		return
	if a.hp <= 0.0:
		_die(a, from)
		return
	sc.g.audio.play("beast_hurt" if a.temper != "hunter" else "beast_growl", Vector2.ZERO, -6.0)
	match a.temper:
		"hunter":
			for b in fauna.beasts:                  # the pack hears it
				if b.has("hp") and b.temper == "hunter" and b.st == "calm" and b.p.distance_to(a.p) < 420.0:
					_rouse(b)
		"stout":
			a.mad = MAD_T
			if a.st == "calm":
				a.st = "hunt"
				a.cd = 0.4

## It runs from you and is gone once out of sight.
func _leave(a: Dictionary, wait := 0.0):
	a.st = "leave"
	a.t = 14.0
	a.look = wait
	a.z = 0.0
	sc.g.audio.play("beast_roar", Vector2.ZERO, -3.0)

## A named hunter shows itself, looks you over and goes.
func visit(nm: String):
	var p: Vector2 = sc.player.p
	var at := Vector2.ZERO
	for k in range(24):
		var q: Vector2 = p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(190.0, 250.0)
		if fauna._ok(q, 14.0):
			at = q
			break
	if at == Vector2.ZERO:
		return
	fauna._add("ravager", "", at, 1.0)
	var a: Dictionary = fauna.beasts[-1]
	arm(a)
	crown(a, nm)
	a.face = (p - (a.p as Vector2)).angle()
	_leave(a, 3.2)
	sc.g.notify("%s is watching you" % nm, Color("#ff8a4a"))

func _rouse(a: Dictionary):
	a.st = "hunt"
	a.fled = false
	a.cd = rng.randf_range(0.1, 0.9)
	sc.g.audio.play("beast_growl", Vector2.ZERO, -4.0)
	if not warned:
		warned = true
		sc.g.notify("Something is hunting you. Roll aside when it crouches", Color("#ff8a4a"))

func _die(a: Dictionary, from: Vector2):
	fauna.beasts = fauna.beasts.filter(func(o): return not is_same(o, a))
	sc.g.audio.play("beast_hurt", Vector2.ZERO)
	sc.acts.smoke(a.p, 4.0, 0.7, true)
	var clean := is_clean(a)
	sc.drops.append({"p": a.p, "items": body(a), "kind": "body", "name": a.name, "hint": ("A clean kill: the hide is whole." if clean else "The blast tore the hide up." if a.blast else "Too many holes for a good hide.") if a.kind not in ["frog"] else "Not much of it.",
		"who": a.name if a.alpha and not str(a.name).begins_with("Alpha") else "the " + str(a.name).to_lower(),
		"an": {"nm": a.nm + ("_d2" if cos(a.face) < 0.0 and not a.kind in ON_BACK else "_d"), "live": a.nm, "face": a.face, "k": a.k, "t0": sc.t, "alpha": a.alpha}})
	var spent: Array = sc.drops.filter(func(d): return d.has("an") and (d.items as Array).is_empty())
	if spent.size() > MAX_BODIES:
		sc.drops.erase(spent[0])
	var stats: Dictionary = sc.g.S.stats
	stats["hunted"] = int(stats.get("hunted", 0)) + 1
	if a.alpha:
		stats["alphas"] = int(stats.get("alphas", 0)) + 1
		sc.g.notify("%s is dead. Take its trophy" % str(a.name), Color("#ffcf4a"))
	if terms.is_empty() or a.kind != str(terms.kind).trim_suffix("_v2"):
		return
	if terms.mode == "cull":
		terms.got = int(terms.got) + 1
	elif terms.mode == "alpha" and a.alpha:
		terms.done = true

func is_clean(a: Dictionary) -> bool:
	return not a.blast and int(a.hits) <= CLEAN + int(float(a.max) / 60.0)

## What the body gives.
func body(a: Dictionary) -> Array:
	var its: Array = []
	var clean := is_clean(a)
	var whole := 0
	for e in GAME[a.kind][4]:
		if rng.randf() >= float(e[3]):
			continue
		var n := rng.randi_range(int(e[1]), int(e[2])) + (1 if a.alpha else 0)
		if e[0] in HIDES:
			n = maxi(1, n / 2) if a.blast else n + (1 if clean and n > 1 else 0)
			whole = n
		its.append({"k": e[0], "n": n})
	if a.alpha:
		its.append({"k": "trophy", "n": 1})
		its.append({"k": "prime", "n": 2 if clean else 1})
	elif whole > 0 and not a.blast and rng.randf() < (0.1 + 0.02 * sc.tier_n() if clean else 0.02) * (2.0 if a.temper == "hunter" else 1.0):
		its.append({"k": "prime", "n": 1})
	return its

# ----------------------------------------------------------------- fighting

## Moves a beast that is after you. False leaves it to wildlife.gd.
func step(a: Dictionary, dt: float) -> bool:
	if not a.has("hp"):
		return false
	a.flash = maxf(0.0, a.flash - dt * 6.0)
	a.cd -= dt
	if a.temper == "shy":
		return false
	var off: bool = sc.dead or sc.pfly != null or sc.leaving
	var d: Vector2 = sc.player.p - a.p
	var far := d.length()
	if a.st == "calm":
		if a.temper == "hunter" and not off and far < NOTICE * sc.see_mult() and sc.los(a.p, sc.player.p):
			_rouse(a)
		return false
	a.head = false
	a.going = false
	match a.st:
		"leave":
			if a.look > 0.0:
				a.look -= dt
				a.head = true
				a.face = rotate_toward(a.face, d.angle(), dt * 5.0)
				return true
			a.t -= dt
			_go(a, -d.normalized(), float(fauna.SPEC[a.kind][1]) * 1.3, dt)
			if a.t <= 0.0 or (far > 200.0 and not sc.visible_at(a.p, 60.0)):
				fauna.beasts = fauna.beasts.filter(func(o): return not is_same(o, a))
		"hunt":
			a.mad -= dt
			if off or (a.temper == "stout" and a.mad <= 0.0) or (a.temper == "hunter" and far > GIVE_UP):
				_calm(a)
				return true
			if not a.alpha and a.hp < a.max * 0.25 and not a.get("fled", false):
				a.fled = true
				a.st = "flee"
				a.t = 4.0
				return true
			var to := d.normalized()
			if far < float(REACH.get(a.kind, 52.0)) and a.cd <= 0.0 and sc.los(a.p, sc.player.p):
				a.st = "wind"
				a.t = WIND
				return true
			if a.cd > 0.0 and far < 150.0:           # circles while it gets its breath back
				to = to.rotated(a.turn * 1.45) if far > 80.0 else to.rotated(a.turn * 2.2)
			_go(a, to, float(fauna.SPEC[a.kind][1]) * (0.9 if a.cd <= 0.0 else 0.6), dt)
		"wind":
			a.head = true
			a.t -= dt
			a.face = rotate_toward(a.face, d.angle(), dt * 9.0)
			if a.t <= 0.0:
				a.st = "leap"
				a.t = LEAP_T
				a.dash = d.normalized()
				a.bit = false
				a.head = false
				sc.g.audio.play("beast_roar", Vector2.ZERO, -5.0)
		"leap":
			a.t -= dt
			a.z = maxf(0.0, sin(PI * clampf(a.t / LEAP_T, 0.0, 1.0))) * 9.0
			_go(a, a.dash, LEAP_V, dt)
			if not a.bit and sc.player.p.distance_to(a.p) < reach(a) + 9.0:
				a.bit = true
				if float(sc.player.roll) <= 0.0:
					sc.g.audio.play("beast_bite", Vector2.ZERO)
					sc.hurt_player(float(a.dmg), a.p, true)
			if a.t <= 0.0:
				a.z = 0.0
				a.st = "hunt"
				a.cd = rng.randf_range(1.2, 2.0)
				a.turn = -a.turn
		"flee":
			a.t -= dt
			_go(a, -d.normalized(), float(fauna.SPEC[a.kind][1]), dt)
			if a.t <= 0.0:
				_calm(a)
	return true

func _calm(a: Dictionary):
	a.st = "calm"
	a.z = 0.0
	a.home = a.p
	a.to = a.p
	a.wait = rng.randf_range(1.0, 3.0)

## One step that way, or round whatever is there.
func _go(a: Dictionary, dir: Vector2, pace: float, dt: float):
	for turn in [0.0, 0.8, 1.6]:
		var np: Vector2 = sc._move(a.p, dir.rotated(turn * a.turn) * pace * dt, float(fauna.SPEC[a.kind][6]))
		var went := np.distance_to(a.p)
		if went > pace * dt * 0.4:
			a.going = true
			a.walk += went / float(fauna.SPEC[a.kind][3])
			a.face = rotate_toward(a.face, (np - a.p).angle() + (PI / 2 if a.kind == "crab" else 0.0), dt * 9.0)
			a.p = np
			return
	a.turn = -a.turn

# ------------------------------------------------------------------ drawing

static func draw_body(s, v, d: Dictionary, lit: bool):
	var an: Dictionary = d.an
	var gz: float = s.ground_lift(d.p)
	var fresh: float = clampf((s.t - an.t0) / 0.16, 0.0, 1.0)
	v.put(an.nm if fresh >= 1.0 else an.live, d.p, an.face, an.k, Color(0, 0, 0.1 if lit else 0.0, 1), gz + sin(fresh * PI) * 5.0, d.p.y - 2.0)
	if not (d.items as Array).is_empty():
		v.add_light(d.p, gz + 12.0, 46.0 if an.alpha else 34.0, Color(1.0, 0.75, 0.3), 0.7 if an.alpha else 0.4)

## Health over the ones you have hurt, a name over alphas near you.
func bars(ci: CanvasItem, vt: float):
	for a in fauna.beasts:
		if a.has("hp") and (a.hp < a.max or (a.alpha and a.st != "calm")) and sc.visible_at(a.p, 20.0):
			var w := 20.0 * clampf(a.k * float(fauna.SPEC[a.kind][6]) / 8.0, 0.7, 2.0)
			var top: Vector2 = a.p + Vector2(-w * 0.5, -(30.0 * a.k + 10.0 + sc.ground_lift(a.p)) * vt - 6.0)
			ci.draw_rect(Rect2(top, Vector2(w, 2.5)), Color(0, 0, 0, 0.6))
			ci.draw_rect(Rect2(top, Vector2(w * a.hp / a.max, 2.5)), Color(1.0, 0.72, 0.25) if a.alpha else Color(1.0, 0.45, 0.2))
