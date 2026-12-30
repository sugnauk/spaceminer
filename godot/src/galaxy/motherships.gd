extends RefCounted
## Motherships and war bases: the giants of the faction wars you can dock at.
## Reached as g.mothers. One of each per war faction, never for sale.
##
##  * A mothership is a capital ship twice a titan's length. It waits by the
##    station planet of its faction's most threatened system and jumps when the
##    front moves (strategy(), called from galaxy_sim).
##  * A war base is an asteroid fortress on a border system. It never moves, and
##    holds out there even when the system falls.
##  * Both have a harbour: ports() gives exchange_dock.gd a dock, so the lane,
##    the approach, the hangar and the launch are the station's own, in the
##    faction's style. A faction hostile to you refuses, and its guns fire if
##    you stay close (_guns()).
##
##  * In a full siege they are in the battle (mother_siege.gd), and the loser is
##    destroyed for good: lose() leaves the wreck and starts the faction on the
##    next one, _build() finishes it. Until then it is not in all(), and
##    war_k() makes the faction weaker.
##
## Save (stores "motherships"): {ship: {fleet: {si, at}}, base: {fleet: si},
## n: systems in the galaxy they were placed in, lost: {id: {t, k: 0..1 built,
## half: said so, by, si}}, mark: {id: how many it has lost}, wrecks: [{model, wi,
## p: [x, y], t}]}.
## Models: art/voxel/pipeline/motherships.py and warbases.py, eight pieces each,
## with a json that says where the harbour, engines, lights and solid parts are.

const Portrait := preload("res://src/ui/portrait.gd")
const FStyle := preload("res://src/factions/faction_style.gd")

const FLEETS := ["concord", "vharr", "rust"]
## Working names.
const NAMES := {"ship:concord": "Steadfast Accord", "ship:vharr": "Broodcrown", "ship:rust": "Old Thunder",
	"base:concord": "Aurel Bastion", "base:vharr": "The Hollow Brood", "base:rust": "Chainrock"}
const SUBS := {"ship:concord": "Concord siege carrier", "ship:vharr": "Vharr war beast", "ship:rust": "Rustbanner hulk",
	"base:concord": "Concord war base", "base:vharr": "Vharr war base", "base:rust": "Rustbanner war base"}
## What a faction calls the next ship, once one is lost (then round again, as II).
const HEIRS := {"ship:concord": ["Resolute Charter", "Unbroken Oath"], "ship:vharr": ["Griefmother", "The Red Hunger"], "ship:rust": ["Second Wind", "Loud Argument"]}
const HAILS := {"concord": "You are cleared for our harbour, pilot. Keep to the lane.",
	"vharr": "Outsider. The maw is open to you. Touch nothing.",
	"rust": "Well, look at this. Dock's on the side, mind the cranes!"}
const WARNS := {"concord": "You are not welcome here. Turn away or we open fire.",
	"vharr": "Prey. Leave, or be eaten.",
	"rust": "Wrong neighbourhood, friend. Shove off before the guns warm up."}

const OFF := 1350.0            # its middle, past the belt's outer edge
const REACH := 1700.0          # nothing of it is further from its middle
const SIDE := 720.0            # and this far off its flanks is open space
const HAIL_R := 3400.0         # they call you from here
const GUN_R := 2300.0          # a hostile one fires on you inside this
const GRACE := 7.0             # seconds from the warning to the first shell
const SHELL_GAP := 1.9
const SHELL_V := 330.0
const SHELL_BLAST := 40.0
const SHELL_HIT := 0.09        # of your hull and shields
const BUILD_T := 5400.0        # s of play to build a new one, for a faction that holds BUILD_AT systems
const BUILD_AT := 4.0
const WEAK := {"ship": 0.85, "base": 0.92}      # its fleets and shipyards, while one is lost
const WRECK_T := 3600.0        # a wreck drifts this long
const STAY := 1500.0           # s a mothership stays put before it follows the front
const MOVE_EDGE := 12.0        # how much worse off the next system must be
const ORDER := -1.2e6          # under every ship, over the stations' floors

var store_key := "motherships"
var g
var maps := {}                 # model -> its layout file
var spots := {}                # "wi|kind" -> position
var spots_for: Array = []      # the galaxy they were worked out for
var near: Array = []           # here()'s last answer (asked many times a frame), for:
var near_wi := -1
var near_st := {}
var hailed := {}               # id -> you are in range and have been hailed
var warm := 0.0                # seconds you have been too close to a hostile one
var shell_t := 0.0
var shots: Array = []          # {a, b, t, dur, fac}
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 5119

func store_default() -> Dictionary:
	return {"ship": {}, "base": {}, "n": 0, "lost": {}, "mark": {}, "wrecks": []}

func clear():
	rng.seed = 5119
	near_wi = -1
	hailed.clear()
	shots.clear()
	warm = 0.0

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	# not placed yet, or saved for a galaxy of another size (dev galaxies)
	if int(s.n) != g.db.systems.size():
		s.n = g.db.systems.size()
		s.base = {}
		s.ship = {}
		s.lost = {}
		s.mark = {}
		s.wrecks = []
		near_wi = -1
		_place(s)
	return s

## A new galaxy: each war base on its faction's most exposed system that is
## not its capital, each mothership at the capital.
func _place(s: Dictionary):
	for f in FLEETS:
		var best := -1
		var most := -1
		var cap := -1
		for si in range(g.db.systems.size()):
			var sy: Dictionary = g.db.systems[si]
			if str(sy.get("faction", "")) != f or g.db.is_home(si):
				continue
			if bool(sy.get("capital", false)):
				cap = si
				continue
			var open := 0
			for j in sy.lanes:
				if str(g.db.systems[int(j)].get("faction", "")) != f:
					open += 1
			if open > most:
				most = open
				best = si
		if best < 0:
			best = cap
		if best < 0:
			continue              # a seeded dev galaxy without this faction
		s.base[f] = best
		s.ship[f] = {"si": cap if cap >= 0 else best, "at": 0.0}

# ---------------------------------------------------------------- where

## Everything there is: [{id, kind: "ship"|"base", fac, si, wi, name, sub}].
func all() -> Array:
	var s := st()
	var out: Array = []
	for f in FLEETS:
		if s.ship.has(f) and not s.lost.has("ship:" + f):
			out.append(_one("ship", f, int(s.ship[f].si)))
		if s.base.has(f) and not s.lost.has("base:" + f):
			out.append(_one("base", f, int(s.base[f])))
	return out

func _one(kind: String, f: String, si: int) -> Dictionary:
	var id := kind + ":" + f
	return {"id": id, "kind": kind, "fac": f, "si": si, "wi": int(g.universe.station_planet(si)),
		"name": name_of(id), "sub": str(SUBS[id]), "model": model_of(id)}

func model_of(id: String) -> String:
	return ("vx_mother_" if id.begins_with("ship") else "vx_warbase_") + id.get_slice(":", 1)

## What it is called now: a war base keeps its name, a new ship gets its own.
func name_of(id: String) -> String:
	var n := int(st().mark.get(id, 0))
	if n == 0 or not HEIRS.has(id):
		return str(NAMES[id])
	var names: Array = [NAMES[id]] + HEIRS[id]
	var again := n / names.size()
	return str(names[n % names.size()]) + ("" if again == 0 else " " + "I".repeat(again + 1) if again < 3 else " %d" % (again + 1))

## The ones the maps may name: not one you are searching for (war_jobs.gd).
func known_in(si: int) -> Array:
	return in_system(si).filter(func(m): return not g.wjobs.hidden(str(m.id)))

func in_system(si: int) -> Array:
	return all().filter(func(m): return int(m.si) == si)

## The ones in a planet's space, with their position (p).
func here(wi: int) -> Array:
	var s := st()
	if wi == near_wi and is_same(s, near_st):
		return near
	near_wi = wi
	near_st = s
	near = _here(wi)
	return near

func _here(wi: int) -> Array:
	if wi < 0 or wi != int(g.universe.station_planet(g.db.system_of(wi))):
		return []
	var out := in_system(g.db.system_of(wi))
	for m in out:
		var f: Array = g.msiege.fight(str(m.id))
		m["war"] = not f.is_empty() and int(f[0].wi) == wi
		m["p"] = g.msiege.place(f[0], f[1]) if m.war else pos(wi, str(m.kind))
	return out

func by_id(id: String) -> Dictionary:
	if id == g.fermata.ID:
		return g.fermata.as_host()
	for m in all():
		if str(m.id) == id:
			return m
	return {}

func layout(model: String) -> Dictionary:
	if not maps.has(model):
		maps[model] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % model))
	return maps[model]

## Past the belt, over the planet (motherships) or under it (war bases), at the
## place with the most room round it. Its bow points along +x.
func pos(wi: int, kind: String) -> Vector2:
	var key := "%d|%s" % [wi, kind]
	if not is_same(spots_for, g.db.systems):
		spots = {}
		spots_for = g.db.systems
	if spots.has(key):
		return spots[key]
	var si: int = g.db.system_of(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var taken: Array = []
	for s in g.universe.sites(wi):
		taken.append(s.p)
	for gt in g.gates.of_system(si):
		if gt.has("p"):
			taken.append(gt.p)
	var lm: Dictionary = g.landmarks.of_system(si)
	if not lm.is_empty() and int(lm.wi) == wi:
		taken.append(lm.p)
	if wi == int(g.universe.outlaw_wi()):
		taken.append(g.universe.outlaw_pos(wi))
	var best := c
	var bd := -1.0
	for i in range(25):
		var a := (-1.0 if kind == "ship" else 1.0) * (PI * 0.5 + (i - 12) * 0.055)
		var p := c + Vector2.from_angle(a) * (float(rg.out) + OFF)
		var d := INF
		for q in taken:
			# it is five times as long as it is wide, and its lane runs on from the bow
			var r: Vector2 = q - p
			d = minf(d, Vector2(maxf(0.0, absf(r.x - 300.0) - 1700.0), maxf(0.0, absf(r.y) - 450.0)).length())
		d = minf(d, 1500.0) - absf(i - 12) * 4.0
		if d > bd:
			bd = d
			best = p
	spots[key] = best.round()
	return spots[key]

## A place for something else in a planet's space (a wreck, a target, a
## signal), moved off the two berths where a mothership or a war base may
## stand. A mothership can come to any station planet outside the home cluster.
func clear_spot(wi: int, p: Vector2) -> Vector2:
	return g.casino.space.clear_spot(wi, g.yards.clear_spot(wi, g.fermata.clear_spot(wi, g.dens.clear_spot(wi, _clear(wi, p)))))

func _clear(wi: int, p: Vector2) -> Vector2:
	var si: int = g.db.system_of(wi)
	if g.db.is_home(si) or wi != int(g.universe.station_planet(si)):
		return p
	for kind in ["ship", "base"]:
		var c := pos(wi, kind)
		var r := p - c
		if absf(r.x - 250.0) < 1800.0 and absf(r.y) < SIDE:
			return Vector2(p.x, c.y + (SIDE if r.y > 0.0 else -SIDE))
	return p

# ---------------------------------------------------------------- docking

## Why it won't take you ("" when it will).
func refusal(m: Dictionary) -> String:
	if m.is_empty():
		return "It is gone"
	var f: Array = g.msiege.fight(str(m.id))
	if not f.is_empty():
		if g.msiege.failing(f[0], f[1]):
			return "%s is breaking up" % str(m.name)
		if bool(f[0].joined) and str(f[0].foe) == str(f[1]):
			return "You are fighting %s" % str(m.name)
		if bool(f[0].joined):
			return ""          # its captain has no time for old grudges
	if g.story.guest(str(m.id)):
		return ""              # someone aboard has given their word for you
	if g.wjobs.spying(str(m.id)):
		return "%s has seen you" % str(m.name)
	if g.reputation.hostile(str(m.fac)):
		return "%s won't let you aboard (Hostile)" % g.reputation.name_of(str(m.fac))
	return ""

## Its harbour as a dock of exchange_dock.gd.
func port(m: Dictionary) -> Dictionary:
	var h: Dictionary = layout(str(m.model)).harbour
	var door: Vector2 = m.p + Vector2(h.mouth[0], h.mouth[1])
	var bay: Vector2 = m.p + Vector2(h.berth[0], h.berth[1])
	return {"k": 1.0, "kind": "mother", "mother": str(m.id), "c": m.p, "door": door, "entry": door + Vector2(g.exchange.LANE, 0.0), "face": PI,
		"dir": Vector2.RIGHT, "hw": float(h.half) * 0.8, "bay": bay, "piece": bay, "a": 0.0, "cls": ["S", "M", "L", "XL", "X"], "model": "mother", "i": -2}

func ports(wi: int) -> Array:
	return here(wi).map(func(m): return port(m))

## The interior's options: its name and its faction's own hangar and halls.
func dock_opts(id: String) -> Dictionary:
	var m := by_id(id)
	var rk: String = FStyle.STATION_OWNER[str(m.fac)]
	var o := {"mother": id, "label": str(m.name).to_upper(), "sub": str(m.sub), "region": rk}
	if rk == "concord":
		o["style"] = "white"
	return o

func bodies(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		if m.war:
			continue           # the battle is fought over its decks
		for q in layout(str(m.model)).solid:
			out.append([(m.p as Vector2) + Vector2(q[0], q[1]), float(q[2])])
	return out

# ---------------------------------------------------------------- the front

## How much a faction wants its mothership at a system.
func need(f: String, si: int) -> float:
	var s: Dictionary = g.gsim.gs()
	var n: float = g.gsim.threat(si)
	if s.contested.has(str(si)):
		n += 60.0
	return n + g.galaxy.value(si) * 0.01

## One strategic step (galaxy_sim.gd): follow the front.
func strategy(offline := false):
	var s := st()
	var now: float = g.news.now()
	_build()
	for f in FLEETS:
		if not s.ship.has(f) or s.lost.has("ship:" + f) or not g.msiege.fight("ship:" + f).is_empty() or g.wjobs.hunted("ship:" + f) or g.wfinale.keeps("ship:" + f):
			continue
		var cur := int(s.ship[f].si)
		var mine: Array = g.gsim.systems_of(f)
		if mine.is_empty():
			continue
		var lost: bool = not mine.has(cur)
		if not lost and now - float(s.ship[f].at) < STAY:
			continue
		# never out from under you: not while you share its sky or walk its decks
		if int(g.S.current) == int(g.universe.station_planet(cur)):
			continue
		var best := -1
		var bn := -INF
		for si in mine:
			var n := need(f, si)
			if n > bn:
				bn = n
				best = si
		if best == cur or (not lost and bn < need(f, cur) + MOVE_EDGE):
			continue
		move(f, best, offline)

func move(f: String, to: int, offline := false):
	var s := st()
	var from := int(s.ship[f].si)
	s.ship[f] = {"si": to, "at": g.news.now()}
	near_wi = -1
	hailed.erase("ship:" + f)
	var line := "The %s mothership %s has jumped from %s to %s" % [g.factions.def(f).short, name_of("ship:" + f), g.db.systems[from].name, g.db.systems[to].name]
	g.news.report("territory", line, [to, from], {"fac": f})
	if not offline and to == g.db.system_of(int(g.S.current)):
		g.notify("%s has jumped into this system" % name_of("ship:" + f), g.factions.color(f))

## It takes its place at a system without a word in the news (a siege).
func station(f: String, si: int):
	st().ship[f] = {"si": si, "at": g.news.now()}
	near_wi = -1

# ------------------------------------------------------ destroyed and rebuilt

func clock() -> float:
	return float(g.S.get("play_time", 0.0))

func lost(id: String) -> bool:
	return st().lost.has(id)

## How far a lost one's successor is, 0..1.
func built(id: String) -> float:
	return float(st().lost.get(id, {}).get("k", 1.0))

## Destroyed at p in planet wi's space (mother_siege.gd).
func lose(id: String, by: String, wi: int, p: Vector2):
	var s := st()
	if s.lost.has(id):
		return
	s.wrecks.append({"model": model_of(id), "wi": wi, "p": [p.x, p.y], "t": clock()})
	s.mark[id] = int(s.mark.get(id, 0)) + 1
	s.lost[id] = {"t": clock(), "k": 0.0, "half": false, "by": by, "si": g.db.system_of(wi)}
	hailed.erase(id)
	near_wi = -1

## A story wants her at system si, and there she stays until it is done with her
## (war_finale.gd keeps()). One that is lost comes when the next is built.
func bring(id: String, si: int):
	if not lost(id) and g.msiege.fight(id).is_empty() and int(by_id(id).get("si", -1)) != si:
		station(id.get_slice(":", 1), si)

## Back at once (a story that needs it).
func restore(id: String):
	st().lost.erase(id)
	near_wi = -1

## A faction's fleets and shipyards while it is without one (1: it has both).
func war_k(f: String) -> float:
	if not f in FLEETS:
		return 1.0
	var k := 1.0
	for kind in WEAK:
		if st().lost.has(kind + ":" + f):
			k *= float(WEAK[kind])
	if g.wjobs.quiet("base:" + f):
		k *= g.wjobs.QUIET_K
	return k

## The shipyards at work: slower for a faction with little left.
func _build():
	var s := st()
	s.wrecks = (s.wrecks as Array).filter(func(w): return int(w.wi) == int(g.S.current) or clock() - float(w.t) < WRECK_T)
	for id in s.lost.keys():
		var r: Dictionary = s.lost[id]
		var f := str(id).get_slice(":", 1)
		var mine: Array = g.gsim.systems_of(f)
		r.k = float(r.k) + maxf(0.0, clock() - float(r.t)) / BUILD_T * clampf(mine.size() / BUILD_AT, 0.25, 1.0)
		r.t = clock()
		var ship := str(id).begins_with("ship")
		if float(r.k) >= 0.5 and not bool(r.half):
			r.half = true
			g.news.report("territory", "The %s are halfway through building %s" % [g.factions.def(f).short, ("a new mothership, " + name_of(id)) if ship else name_of(id) + " again"], [], {"fac": f})
		if float(r.k) < 1.0 or mine.is_empty():
			continue
		var si := int(s.base.get(f, -1))
		if ship:
			# it leaves the slip at their capital, or the best they still hold
			si = int(mine[0])
			for x in mine:
				if bool(g.db.systems[int(x)].get("capital", false)):
					si = int(x)
		elif not mine.has(si) and not mine.has(float(si)):
			continue           # they must hold the system to rebuild there
		var wi := int(g.universe.station_planet(si))
		if wi == int(g.S.current):
			continue           # not out of thin air in front of you
		s.lost.erase(id)
		s.wrecks = (s.wrecks as Array).filter(func(w): return int(w.wi) != wi)
		if ship:
			station(f, si)
		near_wi = -1
		g.news.report("territory", "%s of the %s %s at %s" % [name_of(id), g.factions.def(f).short, "has left the shipyard" if ship else "stands again", g.db.systems[si].name], [si], {"fac": f, "hist": true})

# ---------------------------------------------------------------- live

## Every sim step in space (universe.step).
func step(dt: float):
	_step_shots(dt)
	var wi := int(g.S.current)
	var pl: Vector2 = g.S.player
	var close := false
	for m in here(wi):
		var id := str(m.id)
		var d := pl.distance_to(m.p)
		if d > HAIL_R * 1.25:
			hailed.erase(id)
			continue
		var foe := refusal(m) != ""
		if d < HAIL_R and not hailed.has(id):
			hailed[id] = true
			# in the last battle everyone knows whose side you are on
			if not (m.war and g.battle.cur.has("last")):
				g.comms.say(str(m.name), str(m.sub).to_upper(), str((WARNS if foe else HAILS)[m.fac]), g.factions.color(str(m.fac)), foe, false, "", Portrait.officer(str(m.fac), str(m.name)))
		if foe and d < GUN_R and not m.war and not g.wjobs.quiet(id) and not g.wjobs.blind(m, pl):
			close = true
			warm += dt
			if warm > GRACE:
				_guns(m, dt)
	if not close:
		warm = maxf(0.0, warm - dt)

## A hostile one shells you: slow rounds at where you are heading, so a ship
## that keeps turning lives.
func _guns(m: Dictionary, dt: float):
	shell_t -= dt
	if shell_t > 0.0 or g.combat.flag_down() or (g.get("abilities") != null and g.abilities.cloaked()):
		return
	shell_t = SHELL_GAP
	var me: Vector2 = g.S.player
	var bl: Array = layout(str(m.model)).blink
	var q: Array = bl[rng.randi() % bl.size()]
	var a: Vector2 = m.p + Vector2(q[0], q[1])
	var b: Vector2 = me + (g.S.velocity as Vector2) * minf(a.distance_to(me) / SHELL_V, 2.0) * 0.75
	shots.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.9, a.distance_to(b) / SHELL_V), "fac": str(m.fac)})
	if not g.smoke:
		g.audio.play("sw_capital", a, -3.0)

## Its guns fire at ship `id`, for `hit` of its hull and shields (war_jobs.gd).
func shell(m: Dictionary, at: Vector2, id: int, hit: float):
	var bl: Array = layout(str(m.model)).blink
	var q: Array = bl[rng.randi() % bl.size()]
	var a: Vector2 = m.p + Vector2(q[0], q[1])
	shots.append({"a": a, "b": at, "t": 0.0, "dur": clampf(a.distance_to(at) / (SHELL_V * 2.2), 0.4, 1.6), "fac": str(m.fac), "ship": id, "hit": hit})
	if not g.smoke:
		g.audio.play("sw_capital", a, -6.0)

func _step_shots(dt: float):
	var keep: Array = []
	for m in shots:
		m.t = float(m.t) + dt
		if float(m.t) < float(m.dur):
			keep.append(m)
			continue
		if not g.smoke:
			g.blasts.add(m.b, SHELL_BLAST, 0.0, 6.0)
			g.audio.play("explode", m.b, -8.0)
		if m.has("ship"):
			var wi := int(g.S.current)
			var s: Dictionary = g.combat.find(g.S.worlds[wi], int(m.ship))
			if not s.is_empty() and g.combat.hit(wi, s, (g.combat.hp_cap(s) + g.combat.sh_cap(s)) * float(m.hit)):
				g.combat.destroy(wi, s)
			continue
		if not g.combat.flag_down() and (g.S.player as Vector2).distance_to(m.b) < SHELL_BLAST + 12.0:
			g.pilot.take_hit((g.combat.flag_max() + g.pilot.shield_max()) * SHELL_HIT, m.a, str(m.fac))
	shots = keep

# ---------------------------------------------------------------- drawing

## Models to have ready before the ship gets near (core/loader.gd).
func sprite_names(wi: int) -> Array:
	var out: Array = []
	for m in here(wi):
		for k in range(int(layout(str(m.model)).pieces)):
			out.append("%s_%d" % [m.model, k])
	for w in st().wrecks:
		if int(w.wi) == wi:
			for k in range(int(layout(str(w.model)).pieces)):
				out.append("%s_%s%d" % [w.model, "brk_" if k in g.msiege.BREAKS else "", k])
	return out

func draw_voxel(v, wi: int):
	for m in here(wi):
		var at: Vector2 = m.p
		if m.war:
			at.x += g.msiege.slide(m)
		if g.drawer.visible(at, REACH):
			_draw(v, m, at)
			if m.war:
				g.msiege.draw_giant(v, m, at)
	for m in g.msiege.leaving:
		if not (m.m as Dictionary).is_empty():
			_draw(v, m.m, (m.p as Vector2) + Vector2(9000.0 * pow(float(m.t) / g.msiege.JUMP_T, 4.0), 0.0))
	for w in st().wrecks:
		if int(w.wi) == wi:
			g.msiege.draw_wreck(v, w)
	for s in shots:
		var f := float(s.t) / float(s.dur)
		var p: Vector2 = (s.a as Vector2).lerp(s.b, f)
		if g.drawer.visible(p, 60.0):
			var up := sin(f * PI) * 60.0 + 8.0
			v.put("vx_tpart_shell_" + str(s.fac), p, ((s.b as Vector2) - (s.a as Vector2)).angle(), 1.4, Color(0, 0, 0, 1), up, p.y + 200.0)
			g.vworld._defer_fx("halo", [p - Vector2(0, up * v.view_tan), 44.0, g.combat_view.glow(str(s.fac)), 0.45])

func _draw(v, m: Dictionary, c: Vector2):
	var l := layout(str(m.model))
	var h: Dictionary = l.harbour
	var t := float(g.time)
	var deck := float(h.deck)          # the harbour floor is level with your ship
	var n := int(l.pieces)
	var glow: Color = g.combat_view.glow(str(m.fac))
	for k in range(n):
		var p := c + Vector2((k - (n - 1) * 0.5) * float(l.piece), 0.0)
		if g.drawer.visible(p, 720.0):
			v.put("%s_%d" % [m.model, k], p, 0.0, 1.0, Color(0, 0, 0, 1), -deck, ORDER + k)
	# lamps along the harbour, and its own ships berthed on one side of it
	var mouth := c + Vector2(h.mouth[0], h.mouth[1])
	var berth := c + Vector2(h.berth[0], h.berth[1])
	var half := float(h.half)
	var fs: Dictionary = FStyle.SHIPS[str(m.fac)]
	if g.drawer.visible(mouth.lerp(berth, 0.5), 600.0):
		var lamp := Color(str(FStyle.station(FStyle.STATION_OWNER[str(m.fac)]).lamp))
		for i in range(3):
			v.add_light(mouth.lerp(berth, i * 0.5) + Vector2(0, -half * 0.7), 60.0, 260.0, lamp, 0.7)
		for i in range(4):
			var q := mouth.lerp(berth, 0.1 + i * 0.27) + Vector2(0, -half * 0.62)
			var nm := str(fs.interceptor if i == 1 else fs.fighter)
			v.put(nm, q, PI if i % 2 == 0 else 0.0, 1.0, Color(0, 0, 0, 1), 4.0, ORDER + 100.0 + i)
	# a patrol goes round and round
	for i in range(4):
		var w := t * 0.045 + (i / 2) * PI + (i % 2) * 0.035
		var q := c + Vector2(cos(w) * 1950.0, sin(w) * (820.0 + (i % 2) * 60.0))
		if g.drawer.visible(q, 80.0):
			var a := Vector2(-sin(w) * 1950.0, cos(w) * 820.0).angle()
			v.put(str(fs.fighter), q, a, 1.0, Color(0, 0, 0, 1), 0.0, q.y)
			g.vworld._defer_fx("plume", [q - Vector2.from_angle(a) * 12.0, -Vector2.from_angle(a), 0.6, glow, 0.7])
	# engines idling (a ship's; a war base's few only glow)
	for q in l.engines:
		var p := c + Vector2(-float(l.length) * 0.5 + 96.0, float(q[0])) + Vector2(0, (deck - float(q[1])) * v.view_tan)
		if str(m.kind) == "ship" and g.drawer.visible(p, 260.0):
			g.vworld._defer_fx("plume", [p, Vector2.LEFT, 0.5 + 0.08 * sin(t * 5.0 + float(q[0])), glow, float(q[2]) * 0.3])
	# warning lights on its highest points
	for i in range(l.blink.size()):
		var f := fmod(t + i * 0.43, 2.4)
		var b: Array = l.blink[i]
		var p := c + Vector2(b[0], b[1]) - Vector2(0, (float(b[2]) - deck) * v.view_tan)
		if f < 0.5 and g.drawer.visible(p, 40.0):
			g.vworld._defer_fx("halo", [p, 22.0, Color(1.0, 0.36, 0.26), 0.85 * sin(f / 0.5 * PI)])

func draw(dr, wi: int):
	for m in here(wi):
		if not dr.visible(m.p, REACH):
			continue
		if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(m.p) < 2600.0:
			var px := 11 if g.zoom >= 0.55 else int(clampf(10.0 / g.zoom, 10, 64))
			dr.label(m.p + Vector2(0, -760), str(m.name).to_upper(), g.factions.color(str(m.fac)), px)
