extends RefCounted
## Corporate stock, delivery and selling, orbital structures, power grids,
## processing chains, research labs and megastructure construction.

var g
var needed := {}        # resource index -> true while something consumes it
var needed_t := 0.0
var flow := {}          # wi -> {mined, delivered, processed} rolling rates for the overlay

const HUB_STORAGE := 400
const HUB_POWER := 8
const RING_SLOTS := 18

func _init(game):
	g = game

func storage_cap() -> int:
	var n := HUB_STORAGE
	for w in g.S.worlds:
		for b in w.structures:
			n += int(g.db.struct_by_key.get(b.key, {}).get("storage", 0))
	return n

func stock_total() -> int:
	return g.total(g.S.stock)

func is_made(i: int) -> bool:
	return str(g.db.res(i).source) == "made"

func refresh_needed():
	needed = {}
	for w in g.S.worlds:
		for b in w.structures:
			var rec := recipe_of(b)
			if not rec.is_empty():
				for k in rec.inp:
					needed[int(k)] = true
			elif b.key in ["refinery", "factory"]:
				for r2 in available_recipes(b.key):
					for k in r2.inp:
						needed[int(k)] = true
	for key in g.S.mega:
		var m: Dictionary = g.S.mega[key]
		var def: Dictionary = g.db.mega_by_key[key]
		if int(m.stage) < def.stages.size():
			for k in def.stages[int(m.stage)].mats:
				needed[int(k)] = true
	for c in g.S.contracts.active:
		if int(c.get("res", -1)) >= 0:
			needed[int(c.res)] = true

## Policy decision for delivered resources.
func keep(i: int) -> bool:
	var pol := str(g.S.policy[i])
	if pol == "sell":
		return false
	if pol == "keep":
		return true
	var have := int(g.S.stock[i])
	if is_made(i):
		return have < 200
	return needed.has(i) and have < 500

## Deliver a hold: keep what industry needs, sell the rest. Empties `hold`.
func deliver(wi: int, hold: Array, pos: Vector2, vis: bool, bonus := 0.0, player := false) -> float:
	var n = g.total(hold)
	if n == 0:
		return 0.0
	var revenue := 0.0
	var room := storage_cap() - stock_total()
	var kept := 0
	for i in range(hold.size()):
		var k := int(hold[i])
		if k <= 0:
			continue
		g.progress.discover(i, pos)
		if keep(i) and room > 0:
			var s := mini(k, room)
			g.S.stock[i] = int(g.S.stock[i]) + s
			room -= s
			kept += s
			k -= s
		if k > 0:
			revenue += g.economy.sell(i, k, wi, player)
		hold[i] = 0
	for b in g.S.worlds[wi].structures:
		if b.key == "refinery":
			bonus += 0.06
	revenue = round(revenue * (1.0 + bonus))
	g.earn(revenue)
	g.S.stats.sold = int(g.S.stats.get("sold", 0)) + n
	var f: Dictionary = flow_of(wi)
	f.delivered = float(f.delivered) + n
	if vis:
		if revenue > 0:
			g.float_text(pos + Vector2(0, -30), "+" + g.fmt(revenue) + " CR", Color("#ffe08a"))
		if kept > 0:
			g.float_text(pos + Vector2(0, -48), "+" + str(kept) + " to stock", Color("#9fe8ff"))
		g.audio.play("deliver", pos)
	return revenue

func flow_of(wi: int) -> Dictionary:
	if not flow.has(wi):
		flow[wi] = {"mined": 0.0, "delivered": 0.0, "processed": 0.0, "r_mined": 0.0, "r_delivered": 0.0, "r_processed": 0.0}
	return flow[wi]

## Spend credits and stock materials atomically.
func can_pay(credits: float, mats: Dictionary) -> bool:
	if float(g.S.credits) < credits:
		return false
	for k in mats:
		if int(g.S.stock[int(k)]) < int(mats[k]):
			return false
	return true

func pay(credits: float, mats: Dictionary) -> bool:
	if not can_pay(credits, mats):
		return false
	g.S.credits = float(g.S.credits) - credits
	for k in mats:
		g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(mats[k])
	return true

func missing_text(credits: float, mats: Dictionary) -> String:
	var parts: Array = []
	if float(g.S.credits) < credits:
		parts.append(g.fmt(credits - float(g.S.credits)) + " CR")
	for k in mats:
		var have := int(g.S.stock[int(k)])
		if have < int(mats[k]):
			parts.append(str(int(mats[k]) - have) + " " + g.db.res(int(k)).name)
	return "Need " + ", ".join(parts) if not parts.is_empty() else ""

# ------------------------------------------------------------- structures

func can_build(key: String) -> bool:
	var b: Dictionary = g.db.struct_by_key[key]
	return not b.has("research") or g.has_tech(b.research)

func build(key: String, wi: int) -> bool:
	var b: Dictionary = g.db.struct_by_key[key]
	var w: Dictionary = g.S.worlds[wi]
	if w.structures.size() >= 26 or not can_build(key):
		return false
	if not pay(float(b.cost), {}):
		return false
	var pos := place(w, b, wi)
	w.structures.append({"key": key, "p": pos, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": g.time})
	g.notify(b.name + " constructed", Color(b.color))
	g.audio.play("build", pos)
	g.fx_explosion(pos, 26.0, -1)
	refresh_needed()
	g.progress.check_contracts()
	return true

## Field drop-offs go out in the belt near the player; station modules attach
## to the hub ring so the station visibly grows.
func place(w: Dictionary, b: Dictionary, wi: int) -> Vector2:
	var radius := float(g.db.planets[wi].radius)
	if b.has("field"):
		var sec: int = g.sector_of(g.S.player) if wi == int(g.S.current) else w.structures.size() % 8
		var n := 0
		for o in w.structures:
			if g.db.struct_by_key[o.key].has("field") and g.sector_of(o.p) == sec:
				n += 1
		var ang := (sec + 0.5) * TAU / 8.0 + (n % 3 - 1) * 0.09
		return Vector2.from_angle(ang) * radius * (0.6 + 0.07 * (n / 3))
	var slot := 0
	for o in w.structures:
		if not g.db.struct_by_key[o.key].has("field"):
			slot += 1
	var ring := 0 if slot < 6 else 1
	var k := slot if slot < 6 else slot - 6
	var count := 6 if ring == 0 else 12
	return Vector2.from_angle(k * TAU / count + ring * 0.26) * (150.0 + ring * 95.0)

func available_recipes(building: String) -> Array:
	var out: Array = []
	for r in g.db.data.RECIPES:
		if r.building == building and (not r.has("research") or g.has_tech(r.research)):
			out.append(r)
	return out

func recipe_of(b: Dictionary) -> Dictionary:
	var key := str(b.get("recipe", "auto"))
	if key == "auto" or key == "":
		return {}
	for r in g.db.data.RECIPES:
		if r.key == key:
			return r
	return {}

func has_inputs(r: Dictionary) -> bool:
	for k in r.inp:
		if int(g.S.stock[int(k)]) < int(r.inp[k]):
			return false
	return true

## Auto mode: run the most valuable recipe whose inputs are in stock.
func auto_recipe(building: String) -> Dictionary:
	var best: Dictionary = {}
	var bv := -1.0
	for r in available_recipes(building):
		if not has_inputs(r):
			continue
		var v := 0.0
		for k in r.out:
			v += float(g.db.res(int(k)).value) * int(r.out[k])
		if v > bv:
			bv = v
			best = r
	return best

func power(wi: int) -> Vector2:
	var supply := float(HUB_POWER)
	var demand := 0.0
	for b in g.S.worlds[wi].structures:
		var p := float(g.db.struct_by_key[b.key].get("power", 0))
		if p < 0:
			supply -= p
		else:
			demand += p
	return Vector2(supply, demand)

func power_ratio(wi: int) -> float:
	var p := power(wi)
	return 1.0 if p.y <= 0 else clampf(p.x / p.y, 0.0, 1.0)

func step(dt: float):
	needed_t -= dt
	if needed_t <= 0:
		needed_t = 1.0
		refresh_needed()
	var complex := 2.0 if g.mega_done("refinery_complex") else 1.0
	g.S.rp = float(g.S.rp) + 0.1 * dt
	for wi in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[wi]
		if w.structures.is_empty():
			continue
		var ratio := power_ratio(wi)
		for b in w.structures:
			match b.key:
				"lab":
					g.S.rp = float(g.S.rp) + 1.2 * ratio * dt
					b.status = "researching" if ratio > 0 else "no power"
				"refinery", "factory":
					process(b, wi, dt * ratio * complex, ratio)
	for wi in flow:
		var f: Dictionary = flow[wi]
		for k in ["mined", "delivered", "processed"]:
			f["r_" + k] = lerpf(float(f["r_" + k]), float(f[k]) / maxf(dt, 0.001), minf(1.0, dt * 0.5))
			f[k] = 0.0

## One production line. Inputs are consumed when a cycle starts and outputs
## are added when it finishes, so no material can be duplicated.
func process(b: Dictionary, wi: int, dt: float, ratio: float):
	if str(b.get("busy", "")) == "":
		var r := recipe_of(b)
		if r.is_empty():
			r = auto_recipe(b.key)
		if r.is_empty() or not has_inputs(r):
			b.status = "starved" if not available_recipes(b.key).is_empty() else "no recipes"
			if not r.is_empty():
				b.status = "starved: " + g.db.mats_text(r.inp)
			return
		for k in r.inp:
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(r.inp[k])
		b.busy = r.key
		b.prog = 0.0
	if ratio <= 0:
		b.status = "no power"
		return
	var rec: Dictionary = {}
	for r2 in g.db.data.RECIPES:
		if r2.key == b.busy:
			rec = r2
	if rec.is_empty():
		b.busy = ""
		return
	b.status = "working"
	b.prog = float(b.prog) + dt / float(rec.time)
	if float(b.prog) >= 1.0:
		b.prog = 0.0
		b.busy = ""
		var room := storage_cap() - stock_total()
		for k in rec.out:
			var n := int(rec.out[k])
			var s := mini(n, maxi(0, room))
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) + s
			room -= s
			if n - s > 0:
				g.earn(g.economy.sell(int(k), n - s, wi, false))
			if b.key == "refinery":
				g.S.stats.refined = int(g.S.stats.get("refined", 0)) + n
			else:
				g.S.stats.manufactured = int(g.S.stats.get("manufactured", 0)) + n
			if int(k) == 42:
				g.progress.unlock_achievement("quantum")
			g.progress.discover(int(k), b.p)
		var f: Dictionary = flow_of(wi)
		f.processed = float(f.processed) + 1.0
		if wi == int(g.S.current):
			g.fx_spark(b.p, Color("#ffd27a"), 400.0)

# ---------------------------------------------------------- megastructures

func mega_state(key: String) -> Dictionary:
	return g.S.mega.get(key, {})

func mega_start(key: String, wi: int) -> bool:
	var def: Dictionary = g.db.mega_by_key[key]
	if g.S.mega.has(key) or not g.has_tech(def.research):
		return false
	g.S.mega[key] = {"planet": wi, "stage": 0, "progress": 0.0, "funded": false}
	g.notify("Megastructure site surveyed: " + def.name, Color("#ffd27a"))
	refresh_needed()
	return true

func mega_fund(key: String) -> bool:
	var m: Dictionary = g.S.mega.get(key, {})
	if m.is_empty() or m.funded:
		return false
	var def: Dictionary = g.db.mega_by_key[key]
	if int(m.stage) >= def.stages.size():
		return false
	var s: Dictionary = def.stages[int(m.stage)]
	if not pay(float(s.credits), s.mats):
		return false
	m.funded = true
	m.progress = 0.0
	g.audio.play("build", Vector2.ZERO)
	return true

func mega_step(dt: float):
	for key in g.S.mega:
		var m: Dictionary = g.S.mega[key]
		var def: Dictionary = g.db.mega_by_key[key]
		if not m.funded or int(m.stage) >= def.stages.size():
			continue
		var s: Dictionary = def.stages[int(m.stage)]
		m.progress = float(m.progress) + dt / float(s.time)
		if float(m.progress) >= 1.0:
			m.funded = false
			m.progress = 0.0
			m.stage = int(m.stage) + 1
			g.progress.unlock_achievement("mega_stage")
			if int(m.stage) >= def.stages.size():
				g.notify(def.name + " complete!", Color("#ffd27a"))
				g.progress.unlock_achievement("mega")
				g.audio.play("clear", Vector2.ZERO)
			else:
				g.notify(def.name + ": " + s.name + " finished", Color("#ffd27a"))
			g.ship.compute()
