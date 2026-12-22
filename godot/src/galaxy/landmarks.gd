extends RefCounted
## System showcases in play (galaxy redesign 5.2-5.6). Reached as g.landmarks.
##
## Each showcased system (galaxy.showcase(si), data in
## tools/content_showcase.py) gets:
##   * its landmark (named by identity.landmark) drawn in orbit round the
##     station planet, on a bearing clear of the orbital sites and the jump
##     gates. Flying up to it the first time logs it (store `seen`);
##   * its signature contracts: one at a time is posted on the system's
##     boards, taking turns (store `turn`). A haul is an extra run on the
##     station's cargo board (merchant.offers), an escort or a bounty turns
##     one of the mercenary board's own offers into the signature job
##     (merc.offers), so neither board's dice move.
## The rest of a showcase (named worlds, station name, capital city and maker)
## is read where it is used: atlas.gd, universe.station_name(), capitals.gd.

const RANGE := 520.0            # how close counts as visiting the landmark
const OUT := 1500.0             # distance past the ring's outer edge
const SLOTS := 24

var store_key := "showcase"
var g
var _cache := {}                # si -> landmark dict ({} for none)
var _cache_src = null

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"seen": {}, "turn": {}}

func st() -> Dictionary:
	return g.stores.section(self)

# ---------------------------------------------------------------- landmark

## The system's landmark in space: {si, wi, name, line, model, scale, p}, or {}.
func of_system(si: int) -> Dictionary:
	if not is_same(_cache_src, g.db.systems) or g.db.galaxy_seed != int(_cache.get(-1, -1)):
		_cache = {-1: g.db.galaxy_seed}
		_cache_src = g.db.systems
	if _cache.has(si):
		return _cache[si]
	var sc: Dictionary = g.galaxy.showcase(si)
	var lm: Array = g.galaxy.identity(si).get("landmark", [])
	if not sc.has("landmark") or lm.size() < 2:
		_cache[si] = {}
		return {}
	var wi: int = g.universe.station_planet(si)
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	# take the slot furthest from every orbital site and gate
	var taken: Array = []
	for s in g.universe.sites(wi):
		taken.append((Vector2(s.p) - c).angle())
	for gt in g.gates.of_system(si):
		taken.append(float(gt.a))
	# Gallows Rock's own rock hangs there too (universe.outlaw_pos)
	if si == g.universe.outlaw_si():
		taken.append((g.universe.outlaw_pos(wi) - c).angle())
	var best := 0.0
	var bd := -1.0
	for i in range(SLOTS):
		var a := TAU * i / SLOTS + 0.13
		var d := PI
		for t in taken:
			d = minf(d, absf(angle_difference(a, float(t))))
		if d > bd + 0.001:
			bd = d
			best = a
	var out := {"si": si, "wi": wi, "name": str(lm[0]), "line": str(lm[1]), "model": str(sc.landmark[0]),
		"scale": float(sc.landmark[1]), "a": best, "p": (c + Vector2.from_angle(best) * (float(rg.out) + OUT)).round()}
	_cache[si] = out
	return out

## The landmark in the space you are flying, or {} (only round the station planet).
func here() -> Dictionary:
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	var lm := of_system(si)
	if lm.is_empty() or int(lm.wi) != wi:
		return {}
	return lm

func seen(si: int) -> bool:
	return bool(st().seen.get(str(si), false))

## Called every sim step from universe.step (one distance check).
func step(_dt: float):
	var lm := here()
	if lm.is_empty() or seen(int(lm.si)):
		return
	if (g.S.player as Vector2).distance_to(lm.p) < RANGE:
		st().seen[str(lm.si)] = true
		g.notify("Landmark: %s. %s" % [str(lm.name), str(lm.line)], Color("#ffe08a"))
		if g.bus:
			g.bus.emit_event("landmark_seen", {"si": int(lm.si), "name": str(lm.name)})

func draw_voxel(v, _wi: int):
	var lm := here()
	if lm.is_empty() or not g.drawer.visible(lm.p, 700):
		return
	if v.has_sprite(str(lm.model)):
		v.put(str(lm.model), lm.p, float(lm.a) + PI * 0.5, float(lm.scale))

func draw(dr, _wi: int):
	var lm := here()
	if lm.is_empty() or not dr.visible(lm.p, 900):
		return
	var col := Color("#ffe08a")
	if g.zoom < 0.55 or (g.S.player as Vector2).distance_to(lm.p) < 1800.0:
		dr.label(lm.p + Vector2(0, -300), str(lm.name).to_upper(), col, 9 if g.zoom >= 0.55 else int(clampf(9.0 / g.zoom, 9, 64)))

# ------------------------------------------------------- signature contracts

## The system's signature contracts of these kinds (data order).
func signatures(si: int, kinds: Array) -> Array:
	return (g.galaxy.showcase(si).get("contracts", []) as Array).filter(func(c): return str(c.kind) in kinds)

## Next in turn of a list of signature contracts, by a turn counter per
## system and board; ok(c) skips ones that can't be posted now.
func _next(si: int, board: String, list: Array, ok: Callable) -> Dictionary:
	if list.is_empty():
		return {}
	var key := "%d:%s" % [si, board]
	var n := int(st().turn.get(key, 0))
	for k in range(list.size()):
		var c: Dictionary = list[(n + k) % list.size()]
		if ok.call(c):
			st().turn[key] = n + k + 1
			return c
	return {}

## A signature cargo run out of system si for its station's board, or {}.
## Priced like merchant.make_offer() for the same goods, drop and twist, then
## by the contract's own pay factor; no dice.
func sig_haul(si: int) -> Dictionary:
	var m = g.merchant
	var local: Dictionary = g.galaxy.local(si)
	var c := _next(si, "haul", signatures(si, ["haul"]), func(c):
		var to: int = g.db.system_by_key(str(c.to))
		return local.has(to) and to != si and g.progress.system_open(to) and g.galaxy.reachable(to, si) and _haul_needed(si, to, str(c.goods)))
	if c.is_empty():
		return {}
	var to: int = g.db.system_by_key(str(c.to))
	var tw := str(c.twist)
	var k := str(c.goods)
	var n := clampi(int(m.hold_cap() * 0.5), 8, 40)
	# task 8.5: when this station makes the goods and the drop buys them,
	# the run is real freight and waits for the drop to need it; otherwise
	# it is a named client's consignment, posted in turn as before
	var mk = g.get("market")
	var econ: bool = mk != null and mk.role(si, k) == "sell" and mk.role(to, k) == "buy"
	if econ:
		n = mini(n, int(minf(mk.need(to, k), mk.spare(si, k))))
		if n < int(m.NEED_LOAD_MIN):
			return {}
	var hops: int = maxi(1, g.jobs.jumps(g.universe.station_planet(si), g.universe.station_planet(to)))
	var outer := 1 if g.universe.security(to) == "outer" else 0
	var band: Vector2i = g.universe.mission_band(to)
	var run: float = g.pay.rate(g.pay.flying_rank()) * (m.HAUL_MIN + m.HAUL_HOP * hops)
	var pay: float = g.pay.tidy((run + n * float(m.GOODS[k].price) * 0.35) * float(m.TWIST_PAY[tw]) * float(c.pay))
	var id := int(m.st().next_id)
	m.st().next_id = id + 1
	var tier := clampi(m.Tiers.clamp_idx(int(m.TWIST_TIER[tw]) + outer), band.x, band.y)
	var o := {"id": id, "from": si, "to": to, "res": k, "n": n, "pay": pay, "twist": tw, "hops": hops, "tier": tier,
		"sig": {"title": str(c.title), "text": str(c.text)}}
	if econ:
		o.econ = true
	return o

## Task 8.5: a signature run of real freight (this station makes the
## goods, the drop buys them) is posted only while the drop needs a load.
func _haul_needed(si: int, to: int, k: String) -> bool:
	var mk = g.get("market")
	if mk == null or mk.role(si, k) != "sell" or mk.role(to, k) != "buy":
		return true
	return minf(mk.need(to, k), mk.spare(si, k)) >= float(g.merchant.NEED_LOAD_MIN)

## Turn one of a fresh mercenary board's offers at a station planet into
## the system's signature escort or bounty (its title, text and pay factor).
func sig_merc(wi: int, list: Array):
	var si: int = g.db.system_of(wi)
	if g.universe.station_planet(si) != wi:
		return
	var c := _next(si, "merc", signatures(si, ["escort", "bounty"]), func(c):
		return list.any(func(o): return str(o.kind) == str(c.kind) and not o.has("sig")))
	if c.is_empty():
		return
	for o in list:
		if str(o.kind) == str(c.kind) and not o.has("sig"):
			o.sig = {"title": str(c.title), "text": str(c.text)}
			o.pay = g.pay.tidy(float(o.pay) * float(c.pay))
			return
