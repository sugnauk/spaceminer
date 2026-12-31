extends RefCounted
## Crafting (v0.26, issue #63): blueprints you own and the bench that turns
## materials into small ship mods, unique on-foot weapons, special munitions
## and galley meals.
##
##  * Blueprints are owned unlocks (content CRAFTING.bps). A few come with a
##    new pilot; the rest drop from vaults, bosses, derelict hulks, warship
##    wrecks and Priority/Elite missions, and the Mk I mods, missiles,
##    armour-piercing rounds and meal recipes are sold at station fabricators.
##  * Crafting takes materials from your stock (crafting ores and refined
##    goods, plus parts stripped from hulks and wrecks), then from the ore in
##    your base's cargo bay (industry.gd have(), use()), and bench time. The
##    queue runs on play time, wherever you are, and delivers when done.
##  * Ship mods: one stat, +5/8/12% for Mk I/II/III, built for the hull you
##    fly (bigger hulls take more material). A hull has 2-4 craft slots by
##    class and one mod per stat; an old bought refit mod and a crafted one
##    on the same stat don't stack (the better counts, refit.gd). Nobody
##    sells mods. A Mk II is built onto the Mk I that is fitted, a Mk III
##    onto the Mk II; a blueprint also teaches the marks below it.
##  * Finish: every mod takes one more metal of your choice (refit.gd
##    FINISHES), which adds +2/3/4% to a second stat: titanium hull, cobalt
##    agility, crystal shield recharge. A fitted mod can be finished again
##    in another metal for the metal alone.
##  * The home bench grows: Mk I to start with, two paid upgrades (BENCH_UP),
##    an arm each, open Mk II and Mk III. Station fabricators stop at Mk II,
##    a ship's bench at Mk I.
##  * Taking things apart (spare guns and armour, fitted mods) gives part of
##    the materials back: teardown.gd, reached as g.crafting.apart.
##  * Munitions: missile pairs for your racks, EMP and cluster missiles
##    (fired instead of a standard missile while selected), and
##    armour-piercing or incendiary rounds (seconds of gunfire while loaded).
##  * Meals are cooked at a galley from food packs (garden greens and
##    takeaways): longer, stronger buffs than stall food (personal.gd FOODS).
##  * Hides: armour, a pack and medpens from what you hunt
##    (src/planets/hunting.gd). Animal parts are pack items and come from
##    your pack and the ship's lockers. Everyone knows these recipes (and the
##    two game-meat meals): the rare parts are the gate.
##  * Balance: materials at base value plus bench time (time_value CR a
##    second) cost 60-90% of the shop price where one exists; for mods, of
##    what the grade is worth (content.py MOD_REF, without the finish).
##
##  * Ship parts: gear made from stock (content CRAFT) goes through
##    the same queue; goals.gd still owns its recipes and locks.
##
## Where: the home base workshop's bench (everything but cooking), the home
## garden's galley and a ship's galley (cooking), the bench aboard your ship
## and station fabricators in the Ordnance Depot (everything but cooking).
## UI: src/ui/win_crafting.gd; the bench in your workshop, which shows the
## piece being built: src/stations/craft_bench.gd.
##
## State: S.crafting (store).

const Refit := preload("res://src/core/refit.gd")

var g
var store_key := "crafting"

const Teardown := preload("res://src/careers/teardown.gd")

const Suits := preload("res://src/onfoot/suits.gd")
const TABS := ["mods", "parts", "weapons", "munitions", "hides", "apart", "cooking"]
const TAB_NAMES := {"mods": "Ship mods", "parts": "Ship parts", "weapons": "Guns & attachments", "munitions": "Missiles & rounds", "hides": "Hunter's gear", "apart": "Take apart", "cooking": "Cooking"}
const KIND_TAB := {"mod": "mods", "alien": "mods", "part": "parts", "weapon": "weapons", "gunmod": "weapons", "munition": "munitions", "hide": "hides", "meal": "cooking"}
## What each crafting spot can make.
const CTX_TABS := {
	"workshop": ["mods", "parts", "weapons", "munitions", "hides", "apart"],
	"station": ["mods", "parts", "weapons", "munitions", "hides", "apart"],
	"ship": ["mods", "parts", "weapons", "munitions", "hides", "apart"],
	"galley": ["cooking"],
}
const CTX_NAMES := {"workshop": "Home workshop", "station": "Station fabricator", "ship": "Ship's bench", "galley": "Galley"}
const MAX_QUEUE := 3
## The best mod grade a spot can make; your own bench is bench_level().
const MK_CAP := {"station": 2, "ship": 1}
const MK := ["", "Mk I", "Mk II", "Mk III"]
const BENCH_MAX := 3
## What the bench's second and third arm cost.
const BENCH_UP := [
	{"cost": 20000.0, "mats": {"Steel": 20, "Machinery": 4, "Electronics": 4}},
	{"cost": 75000.0, "mats": {"Titanium alloy": 20, "Machinery": 8, "Superconductor": 2}},
]
const REFINISH_TIME := 0.4       # finishing a fitted mod again, as a share of its build time
## The model each mod, shell and hide shows, on the screen and on the bench.
const MOD_MODEL := {"rate": "laser", "speed": "engine", "turn": "aux", "regen": "cooling", "cargo": "cargo", "mining": "cutter", "hull": "refine"}
const PART_MODEL := {"weapon": "laser", "tractor": "tractor", "scanner": "range", "cargo": "cargo", "engine": "engine", "reactor": "reactor", "cooling": "cooling", "aux": "aux", "bay": "droneTech"}
const TRAY_MAX := 2              # finished pieces left on the tray to see
## Chance that a source gives a blueprint.
const DROP := {"vault": 0.75, "boss": 0.6, "derelict": 0.25, "wreck": 0.05, "mission": 1.0}
const SPECIAL_MISSILES := ["emp", "cluster"]
const ROUNDS := ["ap", "incendiary"]
const MISSILE_KIND := {"emp": 1, "cluster": 2}
const SPECIAL_CAP := 6           # special missiles of each kind carried
const ROUNDS_CAP := 300.0        # seconds of special rounds of each kind
const EMP_DMG := 40.0
const CLUSTER_HIT := 90.0
const CLUSTER_DMG := 60.0
const CLUSTER_R := 180.0
const AP_MULT := 1.25
const BURN_DPS := 12.0
const BURN_T := 4.0
const OLD_MOD_PRICE := {"S": 3000.0, "M": 8000.0, "L": 20000.0, "XL": 45000.0, "X": 90000.0}      # what a bought refit mod cost

## Parts stripped from derelict hulks and wrecks go to your stock.
const SALVAGE_PARTS := [["Electronics", 1], ["Machinery", 1], ["Hull plating", 1], ["Copper wire", 3], ["Steel", 2], ["Fuel cells", 1]]

var rng := RandomNumberGenerator.new()
var _bp := {}
var _res := {}
var apart                        # teardown.gd

func _init(game):
	g = game
	rng.seed = 2611
	apart = Teardown.new(game, self)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	var bps := {}
	for k in data().get("starter", []):
		bps[str(k)] = true
	return {"bps": bps, "fitted": {}, "finish": {}, "fin": "titanium", "bench": 1, "queue": [], "mun": {}, "sel_missile": "", "sel_ammo": "", "made": 0, "found": 0, "bought": 0, "cooked": 0}

## A mod from before finishes keeps its grade, and the bench that made it
## still makes that grade: no metal beside a fitted mod marks an old one.
func store_migrate(s: Dictionary, _from_version: int):
	var c: Dictionary = s[store_key]
	for hid in c.fitted:
		for stat in c.fitted[hid]:
			if str(c.finish.get(hid, {}).get(stat, "")) == "":
				c.bench = clampi(maxi(int(c.bench), int(c.fitted[hid][stat])), 1, BENCH_MAX)
	_refund_mining(s, c)

## Only mining ships have mining lasers now: a mining mod on any other ship
## comes off with all its materials, an old bought one with its price
## (upgrades.gd tells the player).
func _refund_mining(s: Dictionary, c: Dictionary):
	for hid in c.fitted:
		if g.db.mines(int(hid)):
			continue
		for mk in range(1, int(c.fitted[hid].get("mining", 0)) + 1):
			var need := grade_mats(bp("mod_mining_%d" % mk), mat_scale(int(hid)))
			var f := str(c.finish.get(hid, {}).get("mining", ""))
			if f != "" and mk == int(c.fitted[hid].mining):
				var r := res_index(str(Refit.FINISHES[f].res))
				need[r] = int(need.get(r, 0)) + finish_n(f, mk, int(hid))
			for r in need:
				s.stock[int(r)] = int(s.stock[int(r)]) + int(need[r])
		if c.fitted[hid].has("mining") and s.has(g.ups.store_key):
			s[g.ups.store_key].mine_back = true
		c.fitted[hid].erase("mining")
		c.finish.get(hid, {}).erase("mining")
	var mods = s.get("mods", {})
	for hid in (mods if mods is Dictionary else {}):
		if mods[hid] is Array and mods[hid].has("focus") and not g.db.mines(int(hid)):
			s.mods[hid].erase("focus")
			var back := float(OLD_MOD_PRICE.get(cls_of(int(hid)), 3000.0))
			s.credits = float(s.credits) + back
			if s.has(g.ups.store_key):
				s[g.ups.store_key].mine_back = true
				s[g.ups.store_key].mine_refund = float(s[g.ups.store_key].get("mine_refund", 0.0)) + back

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------- data

func data() -> Dictionary:
	return g.db.data.get("CRAFTING", {})

func bps() -> Array:
	return data().get("bps", [])

func bp(key: String) -> Dictionary:
	if _bp.is_empty():
		for b in bps() + parts() + g.ftech.bps():
			_bp[str(b.key)] = b
	return _bp.get(key, {})

## The ones worth listing: a blueprint nothing drops or sells any more (the
## guns named bosses carry, onfoot/bosses.gd) shows only once it's yours.
func listed() -> Array:
	return bps().filter(func(b): return has(str(b.key)) or b.get("known", false) or not (b.sources as Array).is_empty())

func of_kind(kind: String) -> Array:
	if kind == "part":
		return parts().filter(func(b): return g.goals.craft_known(g.goals.craft_by_key(str(b.key))))
	if kind == "alien":
		return g.ftech.bps()
	return listed().filter(func(b): return str(b.kind) == kind)

## Ship gear made from stock (content CRAFT, goals.gd craft_list) as bench
## blueprints. They unlock through salvage.gd, some also need a plan.
var _parts: Array = []
func parts() -> Array:
	if _parts.is_empty():
		for c in g.goals.craft_list():
			if not c.has("eq"):
				continue
			var tier: int = g.goals.craft_tier(c)
			var e: Dictionary = g.db.eq(str(c.eq[0]), int(c.eq[1]))
			_parts.append({"key": str(c.key), "kind": "part", "name": str(e.name), "desc": str(e.desc), "tier": tier, "slot": str(c.eq[0]), "eq": int(c.eq[1]),
				"mats": g.goals.craft_mats(c), "time": 30.0 + 15.0 * tier, "price": 0, "sources": ["derelict"]})
	return _parts

## The model of a blueprint's item ("" when it is worn: suit_of()).
func model(b: Dictionary) -> String:
	match str(b.get("kind", "")):
		"mod":
			return "vx_sh_part_" + str(MOD_MODEL.get(str(b.stat), "aux"))
		"alien":
			return str(b.model)
		"part":
			return "vx_sh_part_" + str(PART_MODEL.get(str(b.slot), "aux"))
		"weapon":
			return "vx_int_gun_" + str(b.gun)
		"gunmod":
			return "vx_gmod_" + str(b.mod)
		"munition":
			return "vx_sh_mag_box" if ROUNDS.has(str(b.mun)) else "vx_sh_missiles"
		"meal":
			return "vx_int_food_" + str(b.food)
		"hide":
			if str(b.item) == "medpen":
				return "vx_wb_medpens"
	return ""

## The armour a hide blueprint makes, as {slot: set} ({} for anything else).
func suit_of(b: Dictionary) -> Dictionary:
	var it := str(b.get("item", "")).split(":")
	return {it[1]: it[2]} if it.size() > 2 and it[0] == "suit" else {}

## Resource index by name (-1 if unknown).
func res_index(name: String) -> int:
	if _res.is_empty():
		for i in range(g.db.data.RES.size()):
			_res[str(g.db.data.RES[i].name)] = i
	return int(_res.get(name, -1))

func cls_of(hid: int) -> String:
	return str(g.db.hull(hid).get("cls", "S"))

## How much more a mod is worth on a hull class than on class S.
func class_factor(hid: int) -> float:
	var ref: Dictionary = data().get("mod_ref", {})
	return float(ref.get(cls_of(hid), 3000.0)) / maxf(1.0, float(ref.get("S", 3000.0)))

# ------------------------------------------------------------- blueprints

func has(key: String) -> bool:
	if str(bp(key).get("kind", "")) == "part":
		return g.salvage.has_bp(key)
	if st().bps.has(key) or bool(bp(key).get("known", false)):
		return true
	if str(bp(key).get("kind", "")) == "mod":      # a better grade's blueprint teaches the ones it is built on
		for mk in range(int(bp(key).mk) + 1, MK.size()):
			if st().bps.has("mod_%s_%d" % [str(bp(key).stat), mk]):
				return true
	return false

func owned_count() -> int:
	return bps().filter(func(b): return has(str(b.key))).size()

## Unlock a blueprint. Returns false if unknown or already owned.
func unlock(key: String, why := "") -> bool:
	var b := bp(key)
	if b.is_empty() or has(key):
		return false
	st().bps[key] = true
	st().found = int(st().found) + 1
	g.notify("Blueprint found: %s%s · craft it at a crafting bench" % [str(b.name), (" (" + why + ")") if why != "" else ""], Color("#56d8ff"))
	if g.get("audio") != null and not g.smoke:
		g.audio.play("discover", Vector2.ZERO)
	return true

## Blueprints a source can still give at this tier (keys).
func pool(source: String, tier: int) -> Array:
	var src := "derelict" if source == "wreck" else source
	var out: Array = []
	for b in bps():
		if not has(str(b.key)) and (b.sources as Array).has(src) and int(b.tier) <= tier:
			out.append(str(b.key))
	return out

## Roll a source's blueprint drop. chance < 0 uses DROP. Returns the key or "".
func roll(source: String, tier: int, chance := -1.0) -> String:
	var c: float = float(DROP.get(source, 0.0)) if chance < 0.0 else chance
	if rng.randf() >= c:
		return ""
	var p := pool(source, tier)
	if p.is_empty():
		return ""
	var k: String = p[rng.randi() % p.size()]
	var why := {"vault": "vault", "boss": "boss", "derelict": "derelict", "wreck": "wreck", "mission": "mission"}
	unlock(k, str(why.get(source, source)))
	return k

func buy_lock(key: String, ctx: String) -> String:
	var b := bp(key)
	if b.is_empty() or int(b.get("price", 0)) <= 0:
		return "Not sold: found in the field"
	if has(key):
		return "Owned"
	if ctx != "station":
		return "Sold at station fabricators"
	if float(g.S.credits) < float(b.price):
		return "Not enough credits"
	return ""

func buy(key: String, ctx := "station") -> bool:
	if buy_lock(key, ctx) != "":
		return false
	var b := bp(key)
	g.S.credits = float(g.S.credits) - float(b.price)
	st().bps[key] = true
	st().bought = int(st().bought) + 1
	g.notify("Blueprint bought: %s" % str(b.name), Color("#8fe07a"))
	return true

## Where a blueprint can be found, for the list.
func source_text(b: Dictionary) -> String:
	var names := {"shop": "station fabricators", "derelict": "derelicts and wrecks", "mission": "high-tier missions", "vault": "vaults", "boss": "bosses"}
	var parts: Array = []
	for s in b.get("sources", []):
		parts.append(str(names.get(str(s), s)))
	return ", ".join(parts)

# -------------------------------------------------------------- materials

## Materials a blueprint takes ({res index: n}). Mods scale with the hull and
## take the metal picked for their finish; a grade that is fitted already
## takes that metal alone.
func mats_for(b: Dictionary, hid := -1) -> Dictionary:
	if hid < 0:
		hid = int(g.S.hull_id)
	if str(b.kind) != "mod":
		return grade_mats(b, 1.0)
	var out := {} if refinish(b, hid) else grade_mats(b, mat_scale(hid))
	var r := res_index(str(Refit.FINISHES[fin()].res))
	out[r] = int(out.get(r, 0)) + finish_n(fin(), int(b.mk), hid)
	return out

func grade_mats(b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for r in b.get("mats", {}):
		out[int(r)] = int(ceil(float(b.mats[r]) * k - 0.0001))
	return out

func mat_scale(hid: int) -> float:
	return float(data().get("mat_scale", {}).get(cls_of(hid), 1.0))

## How much metal a finish takes.
func finish_n(f: String, mk: int, hid: int) -> int:
	return int(ceil(int(Refit.FINISHES[f].n) * mk * mat_scale(hid) - 0.0001))

## The metal picked for the next mod.
func fin() -> String:
	var f := str(st().get("fin", ""))
	return f if Refit.FINISHES.has(f) else "titanium"

func pick_fin(f: String):
	if Refit.FINISHES.has(f):
		st()["fin"] = f

## Building this now would only change the finish of a fitted mod.
func refinish(b: Dictionary, hid: int) -> bool:
	return str(b.kind) == "mod" and mod_mk(hid, str(b.stat)) == int(b.mk)

## Bench seconds.
func craft_time(b: Dictionary, hid := -1) -> float:
	if hid < 0:
		hid = int(g.S.hull_id)
	var t := float(b.get("time", 30.0))
	if str(b.kind) == "mod":
		t *= sqrt(class_factor(hid)) * (REFINISH_TIME if refinish(b, hid) else 1.0)
	return t

## What it costs to make: materials at base value plus bench time.
func craft_cost(b: Dictionary, hid := -1) -> float:
	var v := 0.0
	var m := mats_for(b, hid)
	for r in m:
		v += float(g.db.res(int(r)).value) * int(m[r])
	return v + loot_cost(b) + craft_time(b, hid) * float(data().get("time_value", 8.0))

## One economy, stage 3: what it costs to make here, with materials priced
## from this system's station stores (industry.local_cost) plus bench time.
## {cr, local, off}: off names the materials no store here sells. Balance
## (60-90% of the shop price) stays checked on craft_cost's base values.
func local_cost(b: Dictionary, hid := -1) -> Dictionary:
	var c: Dictionary = g.industry.local_cost(mats_for(b, hid))
	c.cr = float(c.cr) + loot_cost(b) + craft_time(b, hid) * float(data().get("time_value", 8.0))
	return c

## The shop price of the same thing (0 when it is craft-only).
func shop_price(b: Dictionary) -> float:
	match str(b.kind):
		"munition", "gunmod":
			return float(b.get("ref", 0))
		"hide":
			var it := str(b.item).split(":")
			if it[0] == "suit":
				if Suits.SETS.get(it[2], {}).get("made", false):
					return 0.0       # never sold
				return float(g.personal.catalogue(it[1]).get(it[2], {}).get("price", 0.0))
			return float(g.personal.MEDPEN_PRICE) * int(b.n)
	return 0.0

func cost_ratio(b: Dictionary, hid := -1) -> float:
	var sp := shop_price(b)
	return craft_cost(b, hid) / sp if sp > 0.0 else 0.0

func have(r: int) -> int:
	return g.industry.have(r) if r >= 0 and r < g.S.stock.size() else 0

## "2 Steel, 1 Electronics" still missing ("" when everything is in stock).
func short_text(m: Dictionary) -> String:
	var parts: Array = []
	for r in m:
		var miss: int = int(m[r]) - have(int(r))
		if miss > 0:
			parts.append("%d %s" % [miss, str(g.db.res(int(r)).name)])
	return ", ".join(parts)

# ----------------------------------------------------------- animal parts

## An animal part in your pack, the ship's lockers and your base's safe.
func loot_have(k: String) -> int:
	return g.loadout.pack_count(k) + int(g.loadout.locker().get(k, 0)) + int(g.losses.safe().get(k, 0))

func take_loot(k: String, n: int):
	n -= g.loadout.pack_take(k, n)
	for lk in [g.loadout.locker(), g.losses.safe()]:
		var m := mini(maxi(n, 0), int(lk.get(k, 0)))
		if m > 0:
			g.gear._add(lk, k, -m)
			n -= m

func loot_cost(b: Dictionary) -> float:
	var v := 0.0
	var need: Dictionary = b.get("loot", {})
	for k in need:
		v += float(g.loadout.LOOT[k].value) * int(need[k])
	return v

func loot_short(b: Dictionary) -> String:
	var parts: Array = []
	var need: Dictionary = b.get("loot", {})
	for k in need:
		var miss: int = int(need[k]) - loot_have(str(k))
		if miss > 0:
			parts.append("%d %s" % [miss, g.loadout.item_name(str(k))])
	return ", ".join(parts)

# ------------------------------------------------------------- food packs

func food_have(k: String) -> int:
	var gs: Dictionary = g.gear.st()
	return int(gs.pouch.get(k, 0)) + int(gs.fridge.get(k, 0))

func take_food(k: String, n: int):
	var gs: Dictionary = g.gear.st()
	var a: int = mini(n, int(gs.pouch.get(k, 0)))
	g.gear._add(gs.pouch, k, -a)
	g.gear._add(gs.fridge, k, -(n - a))

func food_name(k: String) -> String:
	return str(g.personal.FOODS.get(k, {}).get("name", k))

func ing_short(b: Dictionary) -> String:
	var parts: Array = []
	var ing: Dictionary = b.get("ing", {})
	for k in ing:
		var miss: int = int(ing[k]) - food_have(str(k))
		if miss > 0:
			parts.append("%d %s" % [miss, food_name(str(k))])
	var more := loot_short(b)
	if more != "":
		parts.append(more)
	return ", ".join(parts)

# ------------------------------------------------------------------ mods

func slots(hid := -1) -> int:
	if hid < 0:
		hid = int(g.S.hull_id)
	return int(data().get("slots", {}).get(cls_of(hid), 2))

func fitted(hid := -1) -> Dictionary:
	if hid < 0:
		hid = int(g.S.hull_id)
	var f: Dictionary = st().fitted
	return f.get(str(hid), {})

## Craft slots in use: mods and a foreign part (factions/ftech.gd).
func used_slots(hid: int) -> int:
	return fitted(hid).size() + (1 if g.ftech.on(hid) != "" else 0)

## Crafted mod grade on a stat (0 = none).
func mod_mk(hid: int, stat: String) -> int:
	return int(fitted(hid).get(stat, 0))

## The metal a fitted mod was finished with ("" for an old one).
func mod_fin(hid: int, stat: String) -> String:
	return str(st().finish.get(str(hid), {}).get(stat, ""))

func queued_for(hid: int, kind: String) -> Array:
	var out: Array = []
	for j in st().queue:
		var b := bp(str(j.key))
		if str(b.get("kind", "")) == kind and (kind != "mod" or int(j.get("hull", -1)) == hid):
			out.append(b)
	return out

## Why a fitted mod can't come off now ("" when it can).
func remove_lock(hid: int, stat: String) -> String:
	if mod_mk(hid, stat) <= 0:
		return "Not fitted"
	if queued_for(hid, "mod").any(func(q): return str(q.stat) == stat):
		return "The bench is working on it"
	return ""

## Take a fitted mod off and apart: its slot is free again and part of its
## materials come back (teardown.gd).
func remove_mod(hid: int, stat: String) -> bool:
	if remove_lock(hid, stat) != "":
		return false
	var back: Dictionary = apart.mod_yield(hid, stat)
	apart.pay_out(back)
	g.notify("Taken apart: %s" % apart.text(back), Color("#8fe07a"))
	st().fitted[str(hid)].erase(stat)
	if st().finish.has(str(hid)):
		st().finish[str(hid)].erase(stat)
	if hid == int(g.S.hull_id):
		g.ship.compute()
	return true

# ------------------------------------------------------- bench upgrades

## Your workshop's bench: 1 to 3, an arm and a mod grade each.
func bench_level() -> int:
	return clampi(int(st().get("bench", 1)), 1, BENCH_MAX)

## The best mod grade that can be made at a crafting spot.
func mk_cap(ctx: String) -> int:
	return bench_level() if ctx == "workshop" else int(MK_CAP.get(ctx, 0))

## The next arm: {cost, mats: {res index: n}} ({} when the bench has all).
func bench_next() -> Dictionary:
	if bench_level() >= BENCH_MAX:
		return {}
	var u: Dictionary = BENCH_UP[bench_level() - 1]
	var m := {}
	for k in u.mats:
		m[res_index(str(k))] = int(u.mats[k])
	return {"cost": float(u.cost), "mats": m}

func bench_lock() -> String:
	var u := bench_next()
	if u.is_empty():
		return "The bench has all its arms"
	var short := short_text(u.mats)
	if short != "":
		return "Short of " + short
	return "Not enough credits" if float(g.S.credits) < float(u.cost) else ""

func bench_upgrade() -> bool:
	if bench_lock() != "":
		return false
	var u := bench_next()
	g.S.credits = float(g.S.credits) - float(u.cost)
	for r in u.mats:
		g.industry.use(int(r), int(u.mats[r]))
	st()["bench"] = bench_level() + 1
	g.notify("Your bench has a new arm: it now builds %s mods" % MK[bench_level()], Color("#8fe07a"))
	if g.get("audio") != null and not g.smoke:
		g.audio.play("upgrade", Vector2.ZERO)
	return true

# -------------------------------------------------------------- crafting

func tabs_for(ctx: String) -> Array:
	return CTX_TABS.get(ctx, [])

## Why a blueprint can't be crafted here and now ("" = it can).
func lock(key: String, ctx: String, hid := -1) -> String:
	if hid < 0:
		hid = int(g.S.hull_id)
	var b := bp(key)
	if b.is_empty():
		return "Unknown blueprint"
	if not has(key):
		return "Blueprint needed: " + source_text(b)
	var tab: String = KIND_TAB.get(str(b.kind), "")
	if not tabs_for(ctx).has(tab):
		return "Cook at a galley (home garden or a ship's galley)" if tab == "cooking" else "Needs a workshop, a station fabricator or your ship's bench"
	if st().queue.size() >= MAX_QUEUE:
		return "The bench queue is full (%d jobs)" % MAX_QUEUE
	match str(b.kind):
		"mod":
			if not g.S.hull_owned.has(hid):
				return "You don't own this ship"
			if g.purchases.refit.rented(hid):
				return "Rented ships can't be modded"
			var stat := str(b.stat)
			if stat == "mining" and not g.db.mines(hid):
				return "The %s can't mine" % g.db.hull(hid).name
			var best := mod_mk(hid, stat)
			var used := used_slots(hid)
			var pending := {}
			for q in queued_for(hid, "mod"):
				best = maxi(best, int(q.mk) if str(q.stat) == stat else best)
				pending[str(q.stat)] = true
			if refinish(b, hid):
				if pending.has(stat):
					return "It is on the bench already"
				if mod_fin(hid, stat) == fin():
					return "%s is already fitted with this finish" % MK[int(b.mk)]
			elif best >= int(b.mk):
				return "%s is already %s" % [MK[best], "on the bench" if pending.has(stat) else "fitted"]
			if int(b.mk) > mk_cap(ctx):
				return {"workshop": "Your bench builds up to %s: fit it another arm" % MK[mk_cap(ctx)],
					"station": "Station fabricators stop at Mk II: use your home bench"}.get(ctx, "A ship's bench only makes Mk I")
			if best < int(b.mk) - 1:
				return "Built onto a %s: make that first" % MK[int(b.mk) - 1]
			for s2 in pending:
				if not fitted(hid).has(s2):
					used += 1
			if not fitted(hid).has(stat) and not pending.has(stat) and used >= slots(hid):
				return "All %d craft slots are full: take a mod apart first" % slots(hid)
		"alien":
			if ctx != "workshop":
				return "Only your own workshop's bench builds foreign parts"
			if g.ftech.short(key) != "":
				return "Needs %s" % g.ftech.short(key)
		"part":
			var why: String = g.goals.craft_lock(g.goals.craft_by_key(key))
			if why != "":
				return why
		"weapon":
			if owns_gun(str(b.gun)) or not queued_for(hid, "weapon").filter(func(q): return str(q.gun) == str(b.gun)).is_empty():
				return "You already own one"
		"munition":
			var mu := str(b.mun)
			var q := 0
			for qb in queued_for(hid, "munition"):
				if str(qb.mun) == mu:
					q += int(qb.n)
			if mu == "missile":
				if int(g.pilot.st().missiles) + q + int(b.n) > g.pilot.missiles_max():
					return "Missile racks full"
			elif SPECIAL_MISSILES.has(mu):
				if mun(mu) + q + int(b.n) > SPECIAL_CAP:
					return "Racks full (%d max)" % SPECIAL_CAP
			elif mun(mu) + q + int(b.n) > ROUNDS_CAP:
				return "Magazine full (%d s max)" % int(ROUNDS_CAP)
		"meal":
			var miss := ing_short(b)
			if miss != "":
				return "Needs " + miss
		"hide":
			var it := str(b.item).split(":")
			if it[0] == "suit" and (g.personal.owns(it[1], it[2]) or not queued_for(hid, "hide").filter(func(q): return str(q.item) == str(b.item)).is_empty()):
				return "You already own one"
			if it[0] == "medpen" and not g.gear.medpen_room():
				return "Your belt and the med station are full"
	var parts_short := loot_short(b)
	if parts_short != "":
		return "Needs " + parts_short
	var short := short_text(mats_for(b, hid))
	if short != "":
		return "Short of " + short
	return ""

func can_craft(key: String, ctx: String) -> bool:
	return lock(key, ctx) == ""

## Start a job: materials (or food packs) are used now, the item arrives
## when the bench time has run.
func craft(key: String, ctx: String) -> bool:
	if lock(key, ctx) != "":
		return false
	var b := bp(key)
	var hid := int(g.S.hull_id)
	var m := mats_for(b, hid)
	var worth := craft_cost(b, hid)
	for r in m:
		g.industry.use(int(r), int(m[r]))
	var ing: Dictionary = b.get("ing", {})
	for k in ing:
		take_food(str(k), int(ing[k]))
	var parts: Dictionary = b.get("loot", {})
	for k in parts:
		take_loot(str(k), int(parts[k]))
	if str(b.kind) == "alien":
		g.ftech.add_goods(str(b.fac), -g.ftech.need(key))
	var t := craft_time(b, hid)
	if pinned() == key:
		st().pin = ""
	var job := {"key": key, "hull": hid, "left": t, "total": t}
	if str(b.kind) == "mod":
		job["fin"] = fin()
		job["worth"] = worth
	st().queue.append(job)
	g.notify("%s: %s started (%s)" % ["Cooking" if str(b.kind) == "meal" else "Crafting", str(b.name), time_text(t)], Color("#ffd27a"))
	if g.get("audio") != null and not g.smoke:
		g.audio.play("build", Vector2.ZERO)
	return true

func time_text(t: float) -> String:
	var s := int(ceil(t))
	return "%d:%02d" % [s / 60, s % 60] if s >= 60 else "%ds" % s

## The job at the bench: {name, frac, left} ({} when idle).
func current_job() -> Dictionary:
	if st().queue.is_empty():
		return {}
	var j: Dictionary = st().queue[0]
	return {"name": str(bp(str(j.key)).get("name", j.key)), "frac": 1.0 - float(j.left) / maxf(0.01, float(j.total)), "left": float(j.left), "n": st().queue.size()}

func step(dt: float):
	var q: Array = st().queue
	var left := dt
	while not q.is_empty() and left > 0.0:
		var j: Dictionary = q[0]
		j.left = float(j.left) - left
		if float(j.left) > 0.0:
			break
		left = -float(j.left)
		q.pop_front()
		finish(j)
	step_burn(dt)

## A job is done: the item goes where it belongs.
func finish(j: Dictionary):
	var b := bp(str(j.key))
	if b.is_empty():
		return
	var msg := ""
	match str(b.kind):
		"mod":
			var hid := int(j.get("hull", g.S.hull_id))
			if not g.S.hull_owned.has(hid):
				g.notify("%s finished, but that ship is gone: scrapped" % str(b.name), Color("#ff8a4a"))
				return
			var f: Dictionary = st().fitted
			if not f.has(str(hid)):
				f[str(hid)] = {}
			var had := int(f[str(hid)].get(str(b.stat), 0))
			f[str(hid)][str(b.stat)] = maxi(int(b.mk), had)
			if int(b.mk) >= had and str(j.get("fin", "")) != "":
				if not st().finish.has(str(hid)):
					st().finish[str(hid)] = {}
				st().finish[str(hid)][str(b.stat)] = str(j.fin)
			if hid == int(g.S.hull_id):
				g.ship.compute()
			msg = "%s fitted to your %s" % [str(b.name), str(g.db.hull(hid).name)]
		"alien":
			var to := int(j.get("hull", g.S.hull_id))
			g.ftech.add_part(str(b.key))
			if g.ftech.on(to) == "" and g.ftech.fit(str(b.key), to):
				msg = "%s fitted to your %s" % [str(b.name), str(g.db.hull(to).name)]
			else:
				msg = "%s is ready: fit it at any bench" % str(b.name)
		"part":
			if not g.goals.gear_made(g.goals.craft_by_key(str(b.key))):
				# finished another way meanwhile (a goal): the materials come back
				for r in b.mats:
					g.S.stock[int(r)] = int(g.S.stock[int(r)]) + int(b.mats[r])
				return
			msg = "%s is ready to fit in the ship editor" % str(b.name)
		"weapon":
			var key := str(b.gun)
			g.logbook.how = "made"
			var where: String = g.personal.add_gun(key, 0)
			if where == "ship":
				msg = "%s hangs on your ship's weapon wall" % str(b.name)
			elif where == "stowed":
				msg = "%s is stowed in your inventory" % str(b.name)
			else:
				msg = "%s is in your loadout" % str(b.name)
		"gunmod":
			g.gmods.add(str(b.mod))
			msg = "%s is ready: fit it from your inventory" % str(b.name)
		"hide":
			var it := str(b.item).split(":")
			if it[0] == "suit":
				g.personal.grant(it[1], it[2])
				msg = "%s is in your wardrobe" % str(b.name)
			else:
				var ps: Dictionary = g.personal.st()
				var belt: int = clampi(int(g.personal.MEDPEN_MAX) - int(ps.medpens), 0, int(b.n))
				ps.medpens = int(ps.medpens) + belt
				g.gear.st().medcab = mini(maxi(int(g.gear.st().medcab), int(g.gear.capacity().meds)), int(g.gear.st().medcab) + int(b.n) - belt)
				msg = "%s ready" % str(b.name)
		"munition":
			var mu := str(b.mun)
			if mu == "missile":
				g.pilot.st().missiles = mini(g.pilot.missiles_max(), int(g.pilot.st().missiles) + int(b.n))
			else:
				st().mun[mu] = mun(mu) + int(b.n)
			msg = "%s ready" % str(b.name)
		"meal":
			var food := str(b.food)
			var gs: Dictionary = g.gear.st()
			if g.gear.count(gs.pouch) < int(g.gear.POUCH_MAX):
				g.gear._add(gs.pouch, food, 1)
				msg = "%s is in your pouch" % str(b.name)
			elif g.gear.count(gs.fridge) < int(g.gear.capacity().get("food", 0)):
				g.gear._add(gs.fridge, food, 1)
				msg = "%s is in the ship's fridge" % str(b.name)
			else:
				g.personal.apply_food(food)
				msg = "%s: no room to store it, so you ate it" % str(b.name)
			st()["cooked"] = int(st().get("cooked", 0)) + 1    # v0.27 achievements
	st().made = int(st().made) + 1
	var tr: Array = tray()
	tr.push_front(str(j.key))
	st()["tray"] = tr.slice(0, TRAY_MAX)
	g.notify("Crafted: " + msg, Color("#8fe07a"))

## The last things made, newest first (blueprint keys).
func tray() -> Array:
	return (st().get("tray", []) as Array).duplicate()

## Is this blueprint waiting on the bench?
func queued(key: String) -> bool:
	return st().queue.any(func(j): return str(j.key) == key)

## Follow one blueprint's materials on the tracker ("" for none).
func pin(key: String):
	st()["pin"] = "" if str(st().get("pin", "")) == key else key

func pinned() -> String:
	return str(st().get("pin", ""))

## The pinned blueprint as a tracker line ({} for none).
func pin_line() -> Dictionary:
	var b := bp(pinned())
	if b.is_empty():
		return {}
	var m := mats_for(b)
	var need := 0
	var got := 0
	for r in m:
		need += int(m[r])
		got += mini(have(int(r)), int(m[r]))
	for k in b.get("loot", {}):
		need += int(b.loot[k])
		got += mini(loot_have(str(k)), int(b.loot[k]))
	for k in b.get("ing", {}):
		need += int(b.ing[k])
		got += mini(food_have(str(k)), int(b.ing[k]))
	if str(b.kind) == "alien":
		need += g.ftech.need(str(b.key))
		got += mini(g.ftech.goods_of(str(b.fac)), g.ftech.need(str(b.key)))
	var f := float(got) / maxf(1.0, need)
	return {"text": "Craft: " + str(b.name), "progress": f, "value_text": "READY" if got >= need else "%d / %d" % [got, need], "color": Color("#7be07b") if got >= need else Color("#7fe6ff")}

func owns_gun(key: String) -> bool:
	for gd in g.gear.body_guns() + g.gear.rack() + (g.loadout.stowed() if g.get("loadout") != null else []):
		if str(gd.get("key", "")) == key:
			return true
	if g.get("home") != null and g.home.has_method("guns"):
		for gd in g.home.guns():
			if gd is Dictionary and str(gd.get("key", "")) == key:
				return true
	return false

# ------------------------------------------------------------- munitions

func mun(k: String) -> int:
	return int(st().mun.get(k, 0))

func select_missile(k: String):
	st().sel_missile = k if SPECIAL_MISSILES.has(k) else ""

func select_ammo(k: String):
	st().sel_ammo = k if ROUNDS.has(k) else ""

## Cycle standard -> EMP -> cluster missiles (hotkey).
func cycle_missile() -> String:
	var order: Array = [""] + SPECIAL_MISSILES
	var i := order.find(str(st().sel_missile))
	for n in range(1, order.size() + 1):
		var k: String = order[(i + n) % order.size()]
		if k == "" or mun(k) > 0:
			select_missile(k)
			break
	var nm := "Standard missiles" if str(st().sel_missile) == "" else str(bp("mun_" + str(st().sel_missile)).get("name", ""))
	g.notify("Missiles: " + nm, Color("#ffd27a"))
	return str(st().sel_missile)

## The special missile that fires next (0 = a standard one).
func missile_kind_ready() -> int:
	var k := str(st().sel_missile)
	return int(MISSILE_KIND.get(k, 0)) if k != "" and mun(k) > 0 else 0

func use_missile(kind: int):
	for k in MISSILE_KIND:
		if int(MISSILE_KIND[k]) == kind:
			st().mun[k] = maxi(0, mun(k) - 1)
			if mun(k) <= 0 and str(st().sel_missile) == k:
				st().sel_missile = ""

## A special missile hits a warship.
func missile_hit(wi: int, t: Dictionary, kind: int):
	match kind:
		1:
			t.sh = 0.0
			t.calm = 0.0
			g.combat.player_damage(wi, t, EMP_DMG)
			if not g.smoke:
				g.fx_spark(t.p, Color("#7fe6ff"), 1600.0)
		2:
			var p: Vector2 = t.p
			g.combat.player_damage(wi, t, CLUSTER_HIT)
			for o in (g.S.worlds[wi].get("warships", []) as Array).duplicate():
				if o != t and (o.p as Vector2).distance_to(p) < CLUSTER_R and g.pilot.targetable(o):
					g.combat.player_damage(wi, o, CLUSTER_DMG)
			if not g.smoke:
				for k in range(4):
					g.fx_explosion(p + Vector2.from_angle(k * TAU / 4.0) * 40.0, 10.0, -1)

## Player gunfire with special rounds loaded: uses seconds, changes damage.
func round_damage(_wi: int, t: Dictionary, dmg: float, dt: float) -> float:
	var k := str(st().sel_ammo)
	if k == "" or mun(k) <= 0:
		return dmg
	var left := float(st().mun[k]) - dt
	st().mun[k] = maxf(0.0, left)
	if left <= 0.0:
		st().mun.erase(k)
		st().sel_ammo = ""
		g.notify("%s spent: back to standard rounds" % str(bp("mun_" + k).get("name", k)), Color("#ffd27a"))
	match k:
		"ap":
			if float(t.get("sh", 0.0)) <= 0.0:
				dmg *= AP_MULT
		"incendiary":
			t.burn = BURN_T
	return dmg

func step_burn(dt: float):
	if g.S.worlds.is_empty():
		return
	var wi := int(g.S.current)
	for s in (g.S.worlds[wi].get("warships", []) as Array).duplicate():
		if float(s.get("burn", 0.0)) > 0.0:
			s.burn = float(s.burn) - dt
			g.combat.player_damage(wi, s, BURN_DPS * dt)

## Short HUD tag for loaded specials ("" when none).
func hud_text() -> String:
	var parts: Array = []
	if str(st().sel_missile) != "":
		parts.append("%s %d" % [str(st().sel_missile).to_upper(), mun(str(st().sel_missile))])
	if str(st().sel_ammo) != "":
		parts.append("%s %ds" % ["AP" if str(st().sel_ammo) == "ap" else "INC", mun(str(st().sel_ammo))])
	return "  ".join(parts)

# ------------------------------------------------------------- drops

## Parts pulled out of a hulk or a wreck: into your stock. Returns the text.
func salvage_parts(rolls: int, chance: float) -> String:
	var got: Array = []
	for i in range(rolls):
		if rng.randf() >= chance:
			continue
		var p: Array = SALVAGE_PARTS[rng.randi() % SALVAGE_PARTS.size()]
		var r := res_index(str(p[0]))
		if r < 0:
			continue
		g.S.stock[r] = int(g.S.stock[r]) + int(p[1])
		got.append("%d %s" % [int(p[1]), str(p[0])])
	if not got.is_empty():
		g.notify("Salvaged parts: " + ", ".join(got) + " (in your stock for crafting)", Color("#ffd27a"))
	return ", ".join(got)

## Mission-board blueprint pool (goals.blueprint_pool calls this).
func mission_pool(tier: int) -> Array:
	return pool("mission", tier + 1)

func career_lines() -> Array:
	var s := st()
	return ["Crafting", "Blueprints %d of %d  //  items crafted %d" % [owned_count(), bps().size(), int(s.made)]]
