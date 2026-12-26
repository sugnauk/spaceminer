extends RefCounted
## The big rocks worth a detour (g.odd): three that fight back and three with
## something inside. They are broken like any big rock (flight/fracture.gd g.crack),
## each with one thing of its own to mind:
##   gas      full of gas: keep the charge low until it is out, or it catches
##   storm    it flares, then strikes: be off the trigger when it does
##   molten   breaks into a burst a few seconds later: grab and get clear
##   geode    whole crystals inside, for a clean break
##   heart    a star heart: only a clean break saves it
##   wreck    a ship the rock grew over: the cleaner the cut, the more is left
##
## A rock's kind comes from its id, so belts of old saves have them too. `odd`
## on a rock says it outright (contracts; "" for an ordinary one). What drops out
## is a find (loadout.gd LOOT) that drifts until your ship is near, and rides in
## the valuables locker to be sold or put on show (decor.gd cat "find").
## Models: art/voxel/pipeline/asteroids_rare.py; finds in loot_finds.py.

const E := preload("res://src/art/energy.gd")

## odds: how many of a thousand big rocks. vol: its rock volume. tier: for its
## glow (Rarity). gives: find and how many for a clean break, a rough one, a blowout.
const KINDS := {
	"gas": {"name": "Gas rock", "odds": 40, "vol": 13, "tier": 1, "col": Color("#8cff7a"), "gives": {"amber": [2, 1, 0]},
		"tip": "Keep it low until the gas is out"},
	"storm": {"name": "Storm rock", "odds": 32, "vol": 14, "tier": 1, "col": Color("#5cc8ff"), "gives": {"stormglass": [2, 1, 0]},
		"tip": "Let go when it flares: it strikes"},
	"molten": {"name": "Molten rock", "odds": 16, "vol": 15, "tier": 2, "col": Color("#ff7a3a"), "gives": {"pearl": [2, 1, 0]},
		"tip": "It bursts after it breaks: get clear"},
	"geode": {"name": "Geode", "odds": 18, "vol": 10, "tier": 2, "col": Color("#c78bff"), "gives": {"geode": [2, 1, 0]},
		"tip": "Break it clean for whole crystals"},
	"wreck": {"name": "Swallowed ship", "odds": 11, "vol": 12, "tier": 2, "col": Color("#7fe8d8"), "gives": {"parts": [3, 1, 0], "codes": [1, 0, 0]},
		"tip": "Cut her out clean to save the cargo"},
	"heart": {"name": "Star heart", "odds": 4, "vol": 11, "tier": 3, "col": Color("#ffcf6a"), "gives": {"star": [1, 0, 0]},
		"tip": "Only a clean break saves the heart"},
}

const GAS_T := 3.5              # seconds of low charge that let all the gas out
const GAS_BAND := Vector2(0.2, 0.42)
const STRIKE_EVERY := 4.5       # seconds between a storm rock's strikes
const STRIKE_WARN := 0.9        # it flares this long first
const STRIKE_LEN := 0.9
const STRIKE_HURT := 0.05       # share of the hull a bolt is worth
const BURST_T := 3.5            # seconds from a molten rock breaking to its burst
const BURST_R := 230.0
const BURST_HURT := 0.22
const PULL := 190.0             # a find this near comes to you
const GONE := 240.0             # seconds one drifts
const PIRATES := 0.35           # odds that breaking one is heard, where there is no law

var g
var strike := STRIKE_EVERY      # until the next bolt; below 0 it is striking
var bolt_t := 0.0
var bolts: Array = []           # {a, b, t}
var bursts: Array = []          # {p, r, t}
var loose: Array = []           # {k, p, v, t, wi}
var heard := {}                 # rocks pirates have had their chance at
var full_t := -99.0

func _init(game):
	g = game

func clear():
	bolts.clear()
	bursts.clear()
	loose.clear()
	heard.clear()

static func kind(r: Dictionary) -> String:
	if r.is_empty() or r.has("frag") or r.has("layers") or float(r.size) < 38.0:
		return ""
	if r.has("odd"):
		return str(r.odd)
	if r.has("prize"):
		return ""
	var h := absi(hash(int(r.id) * 7919 + int(r.type) * 131)) % 1000
	for k in KINDS:
		h -= int(KINDS[k].odds)
		if h < 0:
			return k
	return ""

static func info(r: Dictionary) -> Dictionary:
	return KINDS.get(kind(r), {})

# ---------------------------------------------------------- while you work it

## Gas still in rock r, 1 to 0.
static func gas(r: Dictionary) -> float:
	return float(r.get("gas", 1.0)) if kind(r) == "gas" else 0.0

## A new rock in the laser: a storm rock begins its count.
func began(r: Dictionary):
	strike = STRIKE_EVERY
	var k := kind(r)
	if k != "" and not heard.has(int(r.id)):
		heard[int(r.id)] = true
		_listen()

func striking() -> bool:
	return kind(g.crack.rock()) == "storm" and strike <= 0.0

func flaring() -> bool:
	return kind(g.crack.rock()) == "storm" and strike <= STRIKE_WARN

## Each frame a rock has a charge (fracture.gd). pushing: the trigger is held.
func work(dt: float, r: Dictionary, pushing: bool):
	match kind(r):
		"gas":
			if gas(r) > 0.0 and g.crack.zone() == "green":
				r["gas"] = maxf(0.0, gas(r) - dt / GAS_T)
				if g.mfx != null and g.vworld != null and randf() < dt * 14.0:
					g.strikes.add("puff", r.p + Vector2.from_angle(randf() * TAU) * float(r.size) * 0.4, randf_range(9.0, 16.0), randf() * TAU, KINDS.gas.col, Vector2(randf_range(-20, 20), -35.0), 30.0, 1.1)
				if gas(r) <= 0.0:
					g.float_text(r.p + Vector2(0, -float(r.size) - 14.0), "THE GAS IS OUT", KINDS.gas.col)
					g.audio.play("ab_ready", r.p, -6.0)
		"storm":
			var was := strike
			strike -= dt
			if was > STRIKE_WARN and strike <= STRIKE_WARN:
				g.audio.play("rock_creak", r.p, 0.0, 1.5)
			if strike <= 0.0:
				bolt_t -= dt
				if bolt_t <= 0.0:
					bolt_t = 0.3
					_bolt(r, pushing)
			if strike <= -STRIKE_LEN:
				strike = STRIKE_EVERY * randf_range(0.8, 1.2)

## A storm rock strikes: along your beam if there is one, else round itself.
func _bolt(r: Dictionary, pushing: bool):
	var a: Vector2 = r.p + Vector2.from_angle(randf() * TAU) * float(r.size) * 0.5
	var b: Vector2 = g.S.player if pushing else r.p + Vector2.from_angle(randf() * TAU) * float(r.size) * 1.2
	bolts.append({"a": a, "b": b, "t": 0.28, "s": randi() % 9999})
	g.audio.play("ab_arc", r.p, -4.0)
	if pushing:
		g.shake(4.0)
		g.combat.hit_player(g.combat.flag_max() * STRIKE_HURT, "", r.p)
		g.damage.spread.slips.add("strike", 1.0)

# ------------------------------------------------------------ when it breaks

## Rock r is done: how is clean, rough or blown (fracture.gd, rocks.gd shatter).
func broke(r: Dictionary, how: String):
	var k := kind(r)
	if k == "":
		return
	var n: int = ["clean", "rough", "blown"].find(how)
	var wi := int(g.S.current)
	var row: Dictionary = KINDS[k]
	var got := 0
	for f in row.gives:
		for i in range(int(row.gives[f][n])):
			got += 1
			var a := randf() * TAU
			loose.append({"k": f, "p": r.p + Vector2.from_angle(a) * float(r.size) * 0.4, "v": Vector2.from_angle(a) * randf_range(35.0, 80.0), "t": GONE, "wi": wi})
	if k == "molten" and how != "blown":
		bursts.append({"p": r.p, "r": float(r.size), "t": BURST_T})
		g.float_text(r.p + Vector2(0, -float(r.size) - 30.0), "GET CLEAR", row.col)
	if k == "wreck" and how != "blown":
		var cr: float = g.pay.tidy(g.pay.rate(g.pay.flying_rank()) * (1.6 if how == "clean" else 0.6))
		g.earn(cr)
		g.notify("Out of the old ship's safe: +%s CR" % g.fmt(cr), row.col)
	if got == 0:
		g.notify("Nothing of the %s was left whole. A clean break saves it." % str(row.name).to_lower(), Color("#ff5468"))
	g.S.stats["odd_" + k] = int(g.S.stats.get("odd_" + k, 0)) + 1

## Pirates listen for this kind of work where nobody keeps the law.
func _listen():
	var wi := int(g.S.current)
	if g.guided.active() or not lawless(wi) or g.travel_events.busy() or g.travel_events.on_job(wi) or randf() > PIRATES:
		return
	var at: Vector2 = g.S.player
	g.travel_events.spawn_pirates(wi, at, 900.0, g.universe.security_of_planet(wi))
	g.notify("Somebody heard your laser: pirates coming in for the rock", Color("#ff5468"))
	g.audio.play("alert", Vector2.ZERO)

func lawless(wi: int) -> bool:
	return not g.universe.lawful(g.db.system_of(wi))

func step(dt: float):
	for i in range(bolts.size() - 1, -1, -1):
		bolts[i].t = float(bolts[i].t) - dt
		if float(bolts[i].t) <= 0.0:
			bolts.remove_at(i)
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		var was := ceili(float(b.t) * 2.0)
		b.t = float(b.t) - dt
		if ceili(float(b.t) * 2.0) != was:
			g.audio.play("rock_alarm", b.p, -4.0, 1.4 - 0.12 * float(b.t))
		if float(b.t) <= 0.0:
			bursts.remove_at(i)
			_burst(b)
	var wi := int(g.S.current)
	for i in range(loose.size() - 1, -1, -1):
		var o: Dictionary = loose[i]
		o.t = float(o.t) - dt
		if float(o.t) <= 0.0 or int(o.wi) != wi:
			loose.remove_at(i)
			continue
		o.p += o.v * dt
		o.v *= exp(-1.1 * dt)
		var to: Vector2 = g.S.player - o.p
		if to.length() < PULL and float(o.t) < GONE - 0.8:
			if g.loadout.locker_used() >= g.loadout.locker_cap() and g.loadout.room_for(str(o.k)) <= 0:
				if float(g.time) - full_t > 15.0:
					full_t = float(g.time)
					g.notify("No room for the %s: your lockers and pack are full" % g.loadout.item_name(str(o.k)), Color("#ffd27a"))
				continue
			o.v = (o.v + to.normalized() * 900.0 * dt).limit_length(420.0) + Vector2(g.S.velocity) * minf(1.0, dt * 3.0)
			if to.length() < 26.0:
				loose.remove_at(i)
				take(str(o.k))

func _burst(b: Dictionary):
	g.mfx.blowout(b.p, float(b.r), KINDS.molten.col)
	var gap: float = g.S.player.distance_to(b.p)
	if gap < BURST_R:
		var near := clampf(1.3 - gap / BURST_R, 0.0, 1.0)
		g.combat.hit_player(g.combat.flag_max() * BURST_HURT * near, "", b.p)
		g.damage.spread.slips.add("burst", 1.0)

## A find comes aboard: the valuables locker, or your pack when that is full.
func take(k: String) -> bool:
	var lo = g.loadout
	if lo.locker_used() < lo.locker_cap():
		lo.locker()[k] = int(lo.locker().get(k, 0)) + 1
	elif lo.pack_add(k, 1) <= 0:
		return false
	g.float_text(g.S.player + Vector2(0, -34), "+1 " + lo.item_name(k), lo.item_col(k))
	g.audio.play("loot_%d" % clampi(lo.tier_of(k), 0, 3), Vector2.ZERO)
	return true

# ------------------------------------------------------------------ on show

const SHOWN := ["amber", "stormglass", "pearl", "geode", "star", "chainpearl"]

## The decor rows of the finds you can stand in your base or ship (decor.gd).
static func rows() -> Dictionary:
	var out := {}
	for e in [["amber", "Gas amber", Color(0.5, 1.0, 0.45), "It was gas until it met your laser. Something green still moves in it."],
			["stormglass", "Storm glass", Color(0.4, 0.8, 1.0), "The bolt is still in there."],
			["pearl", "Ember pearl", Color(1.0, 0.5, 0.2), "Warm to the hand, a year out of the rock."],
			["geode", "Whole geode crystal", Color(0.75, 0.5, 1.0), "One in a hundred comes out in one piece."],
			["star", "Star heart", Color(1.0, 0.8, 0.4), "Nobody can say what it is. It keeps the room warm."],
			["chainpearl", "Chain pearl", Color(0.85, 0.6, 1.0), "It brightens when somebody lies still beside it."]]:
		out["find_" + str(e[0])] = {"name": e[1], "model": "vx_find_" + str(e[0]), "price": 0, "cat": "find", "layer": "main", "size": [1, 1], "sway": false,
			"glow": e[2], "desc": e[3]}
	return out

static func showable(k: String) -> bool:
	return k in SHOWN

## Put a find you carry on show: it leaves your pack for the decor you own.
func show_off(k: String, from_locker := false) -> bool:
	if not showable(k) or not g.loadout.at_ship():
		return false
	if from_locker:
		var l: Dictionary = g.loadout.locker()
		if int(l.get(k, 0)) <= 0:
			return false
		l[k] = int(l[k]) - 1
		if int(l[k]) <= 0:
			l.erase(k)
	elif g.loadout.pack_take(k, 1) <= 0:
		return false
	g.decor.grant("find_" + k)
	g.notify("%s is with your decor: place it in your base or aboard your ship" % g.loadout.item_name(k), g.loadout.item_col(k))
	return true

# ------------------------------------------------------------------ drawing

## What moves over the rocks (voxel_world.gd): glow, vents, bolts, finds.
func draw_rock(v, r: Dictionary):
	var k := kind(r)
	if k == "":
		return
	var row: Dictionary = KINDS[k]
	var t := float(g.time)
	var size := float(r.size)
	v.add_halo(r.p, 0.0, size * 1.9, row.col.darkened(0.55), t + int(r.id))
	if k in ["geode", "molten"]:
		v.add_light(r.p, size * 0.9, size * 1.2, row.col, 0.3 + 0.08 * sin(t * 2.0 + int(r.id)))
	if g.settings.get("motion", false):
		return
	match k:
		"gas":
			if gas(r) > 0.0:
				for i in range(3):
					var u := fposmod(t * 0.35 + i / 3.0 + int(r.id) * 0.37, 1.0)
					var at: Vector2 = r.p + (Vector2.from_angle(i * 2.1) * size * 0.32).rotated(float(r.spin))
					E.puff(v, at + Vector2(u * 14.0, 0), u, size / 80.0, v.energy(row.col), size * (0.55 + 0.5 * u))
		"storm":
			var hot: bool = int(r.id) == g.crack.rid and flaring()
			var sd := int(t * (14.0 if hot else 5.0))
			for i in range(4 if hot else 1):
				var a := float(hash(sd * 13 + i * 7 + int(r.id)) % 628) / 100.0
				if hot or sd % 5 < 2:
					E.bolt(v, r.p + Vector2.from_angle(a) * size * 0.6, r.p + Vector2.from_angle(a + 1.6) * size * 0.6, v.energy(row.col), sd + i, 0.5, size * 0.4, size * 0.35, r.p.y + size)
			if hot:
				v.add_light(r.p, size, size * 3.0, row.col, 2.0)

func draw_voxel(v):
	var t := float(g.time)
	for b in bolts:
		E.bolt(v, b.a, b.b, v.energy(KINDS.storm.col), int(b.s) + int(t * 20.0), 0.8, 14.0, 10.0, float(b.b.y) + 400.0)
		v.add_light(b.b, 10.0, 120.0, KINDS.storm.col, 2.0)
	for b in bursts:
		var u := 1.0 - float(b.t) / BURST_T
		E.orb(v, b.p, float(b.r) * (0.22 + 0.2 * u + 0.05 * sin(t * 24.0)), v.energy(KINDS.molten.col), t, 10.0)
		v.add_light(b.p, 14.0, 160.0 + 120.0 * u, KINDS.molten.col, 1.0 + 2.0 * u)
	for o in loose:
		if int(o.wi) != int(g.S.current):
			continue
		var c: Color = g.loadout.item_col(str(o.k))
		v.put("vx_find_" + str(o.k), o.p, t * 0.8 + hash(o.k), 1.5, Color(0, 0, 0, 1), 8.0 + 3.0 * sin(t * 2.0))
		v.add_halo(o.p, 10.0, 42.0, c, t)

## How far the burst of a molten rock will reach, on the plane.
func draw_marks(ci: CanvasItem):
	for b in bursts:
		var u := 1.0 - float(b.t) / BURST_T
		ci.draw_arc(b.p, BURST_R, 0, TAU, 72, Color(KINDS.molten.col, 0.35 + 0.5 * u), 2.5)
		ci.draw_arc(b.p, BURST_R * u, 0, TAU, 72, Color(KINDS.molten.col, 0.25), 1.5)
