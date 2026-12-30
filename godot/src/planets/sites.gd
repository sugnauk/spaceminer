extends RefCounted
## Planet landing sites, the surface side (v0.29, issue #110). Reached as
## g.sites. The site list is content.json SITES (tools/content.py): five
## phase-1 sites on Terra and its moon Selka. This module owns:
##
##  * the "surface" scene mode (src/planets/surface.gd) and g.surface_enter,
##    which the landing module (src/planets/landing.gd, g.landing) calls once
##    the descent has set you down;
##  * the hand-mining backpack you carry on foot and stow in your ship's hold;
##  * crash sites you have stripped (they fill up again after a while).
##  * crates you have opened there without a contract (opened(): the same).
##
## Store "surface": {backpack: {res index (String): units}, stripped:
## {site key: time stripped}, visits: {site key: count}, mined, stowed,
## salvaged, rover, tool}. rover (the mech) and tool belong to the ground kit
## (src/planets/ground_kit.gd, v0.84).

const RESTOCK := 2400.0          # a stripped crash site has new salvage after this (s of play)
## Hand mining (proposal 10): a full backpack is about TRIP_MIN minutes of
## work, worth PACK_SHARE of your rank's pay rate for that time.
const TRIP_MIN := 2.0
const PACK_SHARE := 0.8
const DRILL_S := 70.0            # seconds of drilling to fill the backpack
const PACK_MIN := 12
const PACK_MAX := 600

const Capitals := preload("res://src/planets/capitals.gd")
const GroundKit := preload("res://src/planets/ground_kit.gd")

var g
var store_key := "surface"
var capitals                     # Capitals: capital planets and their cities (v0.48)
var kit                          # GroundKit: your mech and hand mining tool

func _init(game):
	g = game
	capitals = Capitals.new(game)
	kit = GroundKit.new(game)

func store_default() -> Dictionary:
	return {"backpack": {}, "stripped": {}, "visits": {}, "hunted": {}, "mined": 0, "stowed": 0, "salvaged": 0, "back": {},
		"rover": {"owned": false, "hp": 1.0, "wrecked": false, "hopper": {}}, "tool": 0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ sites

## Hand-placed sites (content.json SITES), then the capital cities built
## from the galaxy (capitals.gd, v0.48).
func all() -> Array:
	var gen: Array = capitals.sites()
	var content: Array = g.db.data.get("SITES", [])
	var op = g.get("outposts")
	var orev: int = int(op.rev) if op != null else 0
	var ost = g.S.get("outposts") if not g.S.is_empty() else null
	if not is_same(_all_src, gen) or not is_same(_all_content, content) or orev != _all_rev or not is_same(ost, _all_ost):
		_all = content.duplicate()
		_all.append_array(gen)
		# v0.83: your land claims are landing sites too (outposts.gd)
		if op != null and ost != null:
			_all.append_array(op.sites())
		_all_src = gen
		_all_content = content
		_all_rev = orev
		_all_ost = ost
	return _all

var _all: Array = []
var _all_src = null
var _all_content = null
var _all_rev := -1
var _all_ost = null

func site(key: String) -> Dictionary:
	for s in all():
		if str(s.key) == key:
			return s
	return {}

func sites_on(body: String) -> Array:
	return all().filter(func(s): return str(s.body) == body)

## Planet index (g.db.planets) whose space a site is reached from: its body,
## or the planet a moon orbits.
func planet_of(s: Dictionary) -> int:
	var want := str(s.get("planet", s.get("body", ""))).to_lower()
	var pk := "%d:%d" % [g.db.planets.size(), int(g.db.galaxy_seed)]
	if _pidx_n != pk:
		_pidx = {}
		for i in range(g.db.planets.size()):
			var nm := str(g.db.planets[i].name).to_lower()
			if not _pidx.has(nm):
				_pidx[nm] = i
			if not _pidx.has(nm.replace(" ", "_")):
				_pidx[nm.replace(" ", "_")] = i
		_pidx_n = pk
	return int(_pidx.get(want, 0))

var _pidx := {}                  # planet name or key -> index (rebuilt when the galaxy grows)
var _pidx_n := ""

## Sites you can reach from this star system (for surface contracts).
func sites_in_system(si: int) -> Array:
	return all().filter(func(s): return g.db.system_of(planet_of(s)) == si)

func body_name(s: Dictionary) -> String:
	return str(s.get("body", "")).capitalize()

# ------------------------------------------------------------------ scene

func ensure_mode():
	var sc = g.get("scenes")
	if sc != null and not sc.modes.has("surface"):
		sc.register_mode("surface", {"scene": "res://src/planets/surface.gd", "sequence": "fade", "exit_sequence": "fade", "keep_sim": true})

## Put the player on the surface of a site, beside their ship on pad `pad`
## (1-based, as the tower calls it; 0 picks a pad that fits the ship).
func enter(key: String, pad := 0, extra := {}) -> bool:
	var s := site(key)
	if s.is_empty():
		return false
	ensure_mode()
	var v: Dictionary = st().visits
	v[key] = int(v.get(key, 0)) + 1
	var o := {"label": str(s.name).to_upper(), "sub": body_name(s), "site_key": key, "pad": pad}
	o.merge(extra)
	if g.scenes.mode == g.landing.MODE:        # straight out of the flight down
		return g.scenes.switch("surface", o)
	return g.scenes.enter("surface", o)

## The surface scene, while one is up (else null).
func scene():
	var sc = g.get("scenes")
	if sc != null and sc.mode == "surface":
		return sc.mode_node
	return null

# --------------------------------------------------------------- backpack

func backpack() -> Dictionary:
	return st().backpack

func pack_units() -> int:
	var n := 0
	for k in backpack():
		n += int(backpack()[k])
	return n

## How many ore units the backpack holds for resource `res`: sized so a
## full pack is worth about PACK_SHARE x TRIP_MIN minutes of your rank's pay.
func pack_cap(res: int) -> int:
	var value: float = maxf(1.0, float(g.db.res(res).value))
	var want: float = g.pay.rate(g.pay.rank()) * TRIP_MIN * PACK_SHARE
	return clampi(int(round(want / value)), PACK_MIN, PACK_MAX)

func pack_room(res: int) -> int:
	return maxi(0, pack_cap(res) - pack_units())

## Drilling speed in units a second for an ore (a full pack in DRILL_S).
func drill_rate(res: int) -> float:
	return float(pack_cap(res)) / DRILL_S

## Put ore in the backpack; returns how much fitted.
func pack_add(res: int, n: int) -> int:
	var k := mini(n, pack_room(res))
	if k <= 0:
		return 0
	var b := backpack()
	b[str(res)] = int(b.get(str(res), 0)) + k
	st().mined = int(st().mined) + k
	return k

func hold_room() -> int:
	return maxi(0, int(g.ship.st.cap) - g.total(g.S.cargo))

## Empty the backpack into the ship's hold (as far as there's room).
## Returns units stowed; whatever doesn't fit stays in the pack.
func stow() -> int:
	var moved := 0
	var b := backpack()
	for k in b.keys():
		var n: int = mini(int(b[k]), hold_room())
		if n <= 0:
			continue
		g.S.cargo[int(k)] = int(g.S.cargo[int(k)]) + n
		b[k] = int(b[k]) - n
		moved += n
		if int(b[k]) <= 0:
			b.erase(k)
	st().stowed = int(st().stowed) + moved
	return moved

## Sell the backpack at a surface buyer (economy prices at this planet).
func sell_pack(wi: int) -> float:
	var v := 0.0
	var b := backpack()
	for k in b.keys():
		v += g.economy.price(int(k), wi, true) * int(b[k])
	b.clear()
	if v > 0.0:
		g.earn(v)
	return v

func pack_text() -> String:
	var parts: Array = []
	for k in backpack():
		parts.append("%d %s" % [int(backpack()[k]), str(g.db.res(int(k)).name)])
	return ", ".join(parts)

# ---------------------------------------------------------------- salvage

func stripped(key: String) -> bool:
	var t = st().stripped.get(key, null)
	return t != null and float(g.S.get("play_time", 0.0)) - float(t) < RESTOCK

func mark_stripped(key: String):
	st().stripped[key] = float(g.S.get("play_time", 0.0))

## Crates you have opened at a site on your own account, with what you left in
## them: {crate number: items}. New ones stand there after RESTOCK.
func opened(key: String) -> Dictionary:
	var now := float(g.S.get("play_time", 0.0))
	if not st().has("opened"):
		st()["opened"] = {}
	var all_: Dictionary = st().opened
	for k in all_.keys():
		if now - float(all_[k].t) >= RESTOCK or (k != key and (all_[k].crates as Dictionary).is_empty()):
			all_.erase(k)
	if not all_.has(key):
		all_[key] = {"t": now, "crates": {}}
	return all_[key].crates
