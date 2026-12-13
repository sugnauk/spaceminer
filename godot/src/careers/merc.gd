extends RefCounted
## Mercenary and pirate careers (rework milestone 9).
##
## Mercenary (legal):
##  * Escort contracts: a freighter leaves the station for one of the
##    planet's orbital sites; Rustbanner raiders come for it on the way. It
##    must arrive with some hull left.
##  * Bounty contracts: a named outlaw ace waits at a planet in the cluster.
##    Your scanner picks the ace up at TRACK_RANGE times the hull's scan
##    stat (a Hound, scan 1.5, tracks from half as far again). A disabled
##    ace taken aboard a ship with a prisoner cell ("cells" in HULLS: the
##    Hound) is captured alive for CAPTURE_MULT times the bounty.
##  * Conflict zones: the Concord and the Vharr fight over a planet now and
##    then. Every Vharr ship you finish off there pays a combat bond.
##  * Wingmen: hire up to two pilots who fly with you, fight what you fight
##    and follow you between planets, for a wage every minute.
## Pirate (a crime in lawful space):
##  * Traders cross lawful systems. Interdict one (key 9, close by) to pull it
##    out of its run, then disable it with weapons free and fly over to board:
##    its freight lands in your hold. Piracy is reported like any crime.
##  * Rustbanner supply convoys carry drugs; raiding them is legal.
##
## Every ship here is an ordinary warship from combat.gd with extra flags:
## scripted (moved by this module), prey (who raiders go for), trader,
## convoy, cz (conflict zone side), wing (a hired wingman).
## State: S.merc (store). Ships live in the world like any warship.

var g
var store_key := "merc"

const OFFERS := 3
## Contract minutes (payscale.gd prices them by the rank of the ship you fly)
const ESCORT_MIN := 4.0
const BOUNTY_MIN := 5.0
const TRACK_RANGE := 1400.0      # times the hull's scan stat
const CAPTURE_MULT := 1.6        # bounty paid for a live capture
## Combat bonds before the found-goods scale (payscale.found_mult)
const BOND := {"small": 300.0, "light": 600.0, "medium": 1100.0, "heavy": 2200.0, "capital": 5000.0}
const CZ_EVERY := Vector2(420.0, 720.0)
const CZ_TIME := 600.0
const TRADER_EVERY := Vector2(90.0, 160.0)
const INTERDICT_RANGE := 600.0
const WING_MAX := 2
const WING_HIRE := 2500.0
const WING_WAGE := 60.0          # per minute each
const NAMES := ["Vess Kord", "Hale Rusk", "Mara Thane", "Ox Belden", "Juno Krell", "Silas Vey", "Rook Dannet", "Iva Sorn"]

var rng := RandomNumberGenerator.new()
var tick := 0.0

func _init(game):
	g = game
	rng.seed = 11235

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.location_entered.connect(_on_enter)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"offers": {}, "jobs": [], "next_id": 1, "cz": {}, "cz_t": 300.0, "trader_t": 60.0, "wing": [], "bonds": 0.0,
		"escorts": 0, "bounties": 0, "boarded": 0, "raids": 0, "captured": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func _w(wi: int) -> Dictionary:
	return g.S.worlds[wi]

# ---------------------------------------------------------------- contracts

func offers(wi: int) -> Array:
	var o: Dictionary = st().offers
	if not o.has(str(wi)) or (o[str(wi)] as Array).is_empty():
		var list: Array = []
		for i in range(OFFERS):
			var id := int(st().next_id)
			st().next_id = id + 1
			var esc := rng.randf() < 0.5
			if esc:
				var sites: Array = g.universe.sites(wi)
				var s: Dictionary = sites[rng.randi() % sites.size()]
				list.append({"id": id, "kind": "escort", "wi": wi, "to": s.p, "to_name": str(s.name), "pay": g.pay.job_pay(g.pay.flying_rank(), ESCORT_MIN * (1.0 + 0.04 * minf(10.0, g.db.rank(wi))))})
			else:
				var targets: Array = []
				for w2 in range(g.db.home_planets):
					if g.progress.planet_open(w2) and w2 != wi:
						targets.append(w2)
				var tw: int = targets[rng.randi() % targets.size()] if not targets.is_empty() else wi
				var rg: Dictionary = g.rocks.ring(tw)
				var p: Vector2 = (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + 500.0)).round()
				list.append({"id": id, "kind": "bounty", "wi": tw, "p": p, "name": NAMES[rng.randi() % NAMES.size()],
					"pay": g.pay.job_pay(g.pay.flying_rank(), BOUNTY_MIN * (1.0 + 0.05 * minf(10.0, g.db.rank(tw))))})
		o[str(wi)] = list
	return o[str(wi)]

func job(id: int) -> Dictionary:
	for j in st().jobs:
		if int(j.id) == id:
			return j
	return {}

func accept(id: int) -> bool:
	var wi := int(g.S.current)
	for o in offers(wi):
		if int(o.id) != id:
			continue
		offers(wi).erase(o)
		var j: Dictionary = o.duplicate()
		st().jobs.append(j)
		if str(j.kind) == "escort":
			start_escort(j)
		g.bus.emit_event("contract", {"id": "merc:%d" % id, "kind": str(j.kind), "state": "accepted"})
		g.notify("Contract accepted: %s" % describe(j), Color("#8fe07a"))
		return true
	return false

func describe(j: Dictionary) -> String:
	if str(j.kind) == "escort":
		return "escort a freighter to %s (%s CR)" % [str(j.to_name), g.fmt(float(j.pay))]
	return "bounty on %s at %s (%s CR)" % [str(j.name), str(g.db.planets[int(j.wi)].name), g.fmt(float(j.pay))]

func finish(j: Dictionary, ok: bool, why := ""):
	st().jobs.erase(j)
	g.bus.emit_event("contract", {"id": "merc:%d" % int(j.id), "kind": str(j.kind), "state": "done" if ok else "failed"})
	if ok:
		g.earn(float(j.pay))
		st()["escorts" if str(j.kind) == "escort" else "bounties"] = int(st()["escorts" if str(j.kind) == "escort" else "bounties"]) + 1
		g.notify("Contract complete: +%s CR" % g.fmt(float(j.pay)), Color("#8fe07a"))
	else:
		g.notify("Contract failed: %s" % why, Color("#ff8a4a"))

# ------------------------------------------------------------------- escort

func start_escort(j: Dictionary):
	var wi := int(j.wi)
	var f: Dictionary = g.combat.spawn(wi, "concord", "frigate", Vector2(0, 160))
	f.scripted = true
	f.convoy = true
	f.job = int(j.id)
	f.dest = j.to
	j.ship = int(f.id)
	j.raided = false

func step_escort(j: Dictionary, dt: float):
	var wi := int(j.wi)
	if wi != int(g.S.current):
		return
	var w := _w(wi)
	var f: Dictionary = g.combat.find(w, int(j.get("ship", -1)))
	if f.is_empty():
		finish(j, false, "the freighter was destroyed")
		return
	var to: Vector2 = j.to
	var d: float = f.p.distance_to(to)
	# the freighter waits for you to stay close
	if (g.S.player as Vector2).distance_to(f.p) < 700.0:
		g.combat.fly(f, to, dt, 0.35)
	if not j.raided and d < f.p.distance_to(Vector2.ZERO) + 50.0:
		j.raided = true
		for i in range(2 + int(g.db.rank(wi) > 3)):
			var r: Dictionary = g.combat.spawn(wi, "rust", ["fighter", "gunship", "corvette"][i % 3], f.p + Vector2.from_angle(rng.randf() * TAU) * 600.0)
			r.aggro = true
			r.prey = int(f.id)
		g.combat.alert("Raiders closing on your convoy", Color("#ff6a5a"))
	if d < 60.0:
		w.warships.erase(f)
		finish(j, true)

# ------------------------------------------------------------------- bounty

## How far your scanner picks up a bounty target: the hull's scan stat.
func track_range() -> float:
	return TRACK_RANGE * float(g.db.hull(int(g.S.hull_id)).get("scan", 1.0))

## Prisoner cells on the current hull.
func cells() -> int:
	return int(g.db.hull(int(g.S.hull_id)).get("cells", 0))

## The live bounty target of a job on this planet, or {}.
func bounty_ship(j: Dictionary) -> Dictionary:
	for o in _w(int(g.S.current)).get("warships", []):
		if int(o.get("bounty", -1)) == int(j.id):
			return o
	return {}

## Taking a disabled bounty target aboard (pilot.loot asks first). Needs a
## prisoner cell; pays the bounty times CAPTURE_MULT.
func capture(wi: int, o: Dictionary) -> bool:
	var id := int(o.get("bounty", -1))
	if id < 0 or cells() <= 0 or not o.get("disabled", false):
		return false
	var j := job(id)
	if j.is_empty():
		return false
	_w(wi).warships.erase(o)
	j.pay = roundf(float(j.pay) * CAPTURE_MULT)
	st().captured = int(st().get("captured", 0)) + 1
	g.combat.alert("%s is in your prisoner cell" % str(j.name), Color("#8fe07a"), false)
	finish(j, true)
	return true

func step_bounty(j: Dictionary):
	var wi := int(j.wi)
	if wi != int(g.S.current):
		return
	var w := _w(wi)
	if not j.get("spawned", false):
		if (g.S.player as Vector2).distance_to(j.p) < track_range():
			j.spawned = true
			var a: Dictionary = g.combat.spawn(wi, "rust", "cruiser" if g.db.rank(wi) > 4 else "corvette", j.p)
			a.aggro = true
			a.bounty = int(j.id)
			a.home = j.p
			a.hp = float(a.hp) * 1.5
			for i in range(2):
				var e: Dictionary = g.combat.spawn(wi, "rust", "fighter", j.p + Vector2(60 * (i * 2 - 1), 40))
				e.aggro = true
				e.home = j.p
			g.combat.alert("%s spotted. Take them down" % str(j.name), Color("#ff6a5a"))
		return
	var alive := false
	for o in w.get("warships", []):
		if int(o.get("bounty", -1)) == int(j.id):
			alive = true
	if not alive:
		finish(j, true)

# ----------------------------------------------------------- conflict zones

func cz_here() -> bool:
	return int(st().cz.get("wi", -1)) == int(g.S.current) and float(st().cz.get("until", 0.0)) > float(g.S.play_time)

func start_cz(wi: int):
	var rg: Dictionary = g.rocks.ring(wi)
	var p: Vector2 = (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + 700.0)).round()
	st().cz = {"wi": wi, "p": p, "until": float(g.S.play_time) + CZ_TIME}
	if wi == int(g.S.current):
		spawn_cz()
	g.combat.alert("Conflict zone at %s: the Concord pays combat bonds for Vharr kills" % str(g.db.planets[wi].name), Color("#ffd27a"))

func spawn_cz():
	var cz: Dictionary = st().cz
	var wi := int(cz.wi)
	if cz.get("spawned", false):
		return
	cz.spawned = true
	for i in range(4):
		var c: Dictionary = g.combat.spawn(wi, "concord", ["interceptor", "frigate", "interceptor", "cruiser"][i], cz.p + Vector2(-220, -60 + 40 * i))
		c.cz = "concord"
		c.home = cz.p
		var v: Dictionary = g.combat.spawn(wi, "vharr", ["fighter", "corvette", "fighter", "destroyer"][i], cz.p + Vector2(220, -60 + 40 * i))
		v.cz = "vharr"
		v.home = cz.p

# ------------------------------------------------------------------ pirates

func spawn_trader(wi: int):
	var rg: Dictionary = g.rocks.ring(wi)
	var a := rng.randf() * TAU
	var from: Vector2 = rg.c + Vector2.from_angle(a) * (float(rg.out) + 1100.0)
	var to: Vector2 = rg.c + Vector2.from_angle(a + PI) * (float(rg.out) + 1100.0)
	var t: Dictionary = g.combat.spawn(wi, "concord", "corvette", from)
	t.scripted = true
	t.trader = true
	t.dest = to
	var keys: Array = g.merchant.ORDER
	t.goods = {keys[rng.randi() % keys.size()]: rng.randi_range(8, 20)}
	if g.universe.security_of_planet(wi) != "core" and rng.randf() < 0.3:
		# a Rustbanner supply runner: drugs, and fair game
		t.fac = "rust"
		t.convoy_rust = true
		t.outlaw = true
		t.goods = {}
		t.drugs = {["starsalt", "driftmoss", "burnrush"][rng.randi() % 3]: rng.randi_range(6, 12)}
		for i in range(2):
			var e: Dictionary = g.combat.spawn(wi, "rust", "fighter", from + Vector2(30 * (i * 2 - 1), 30))
			e.escort_of = int(t.id)
			e.home = from
			e.outlaw = true
			e.scripted = true

## Pull the nearest trader out of its run (piracy in lawful space).
func interdict() -> bool:
	var wi := int(g.S.current)
	var best: Dictionary = {}
	var bd := INTERDICT_RANGE
	for o in _w(wi).get("warships", []):
		if (o.get("trader", false)) and o.get("scripted", false):
			var d: float = o.p.distance_to(g.S.player)
			if d < bd:
				bd = d
				best = o
	if best.is_empty():
		g.notify("No trader in interdiction range", Color("#ffd27a"))
		return false
	best.scripted = false
	best.interdicted = true
	best.tid = -1
	if str(best.fac) != "rust":
		g.law.report("piracy", wi, g.S.player, {"victim": "concord"})
	g.combat.alert("Interdicted a %s. Disable it and fly over to board" % ("Rustbanner runner" if str(best.fac) == "rust" else "trader"), Color("#ffb347"))
	return true

## Boarding a disabled trader (pilot.loot calls this first).
func board(o: Dictionary) -> bool:
	if not o.has("goods") and not o.has("drugs"):
		return false
	var got := 0
	for k in o.get("goods", {}):
		var n: int = mini(int(o.goods[k]), g.merchant.room())
		g.merchant.st().hold[k] = int(g.merchant.st().hold.get(k, 0)) + n
		got += n
	for k in o.get("drugs", {}):
		got += g.contraband.add(k, int(o.drugs[k]))
	st()["raids" if str(o.fac) == "rust" else "boarded"] = int(st()["raids" if str(o.fac) == "rust" else "boarded"]) + 1
	if str(o.fac) != "rust":
		g.law.report("piracy", int(g.S.current), o.p, {"victim": str(o.fac)})
	g.notify("Boarded: %d units taken" % got, Color("#ffb347"))
	return true

# ------------------------------------------------------------------ wingmen

func hire_wingman() -> bool:
	if st().wing.size() >= WING_MAX or float(g.S.credits) < WING_HIRE:
		return false
	g.S.credits = float(g.S.credits) - WING_HIRE
	var name: String = NAMES[rng.randi() % NAMES.size()]
	st().wing.append({"name": name, "cls": "interceptor"})
	_spawn_wing(int(g.S.current))
	g.notify("%s signs on as your wingman" % name, Color("#8fe07a"))
	return true

func dismiss_wingmen():
	st().wing = []
	for w in [_w(int(g.S.current))]:
		for o in w.get("warships", []).duplicate():
			if o.get("wing", false):
				w.warships.erase(o)

func _spawn_wing(wi: int):
	var w := _w(wi)
	var have := 0
	for o in w.get("warships", []):
		if o.get("wing", false):
			have += 1
	for i in range(have, st().wing.size()):
		var s: Dictionary = g.combat.spawn(wi, "you", str(st().wing[i].cls), (g.S.player as Vector2) + Vector2(-40, 30 * (i * 2 - 1)))
		s.wing = true
		s.wing_name = str(st().wing[i].name)
		s.scripted = true

## Wingmen fly with you and shoot what threatens you.
func step_wing(w: Dictionary, dt: float):
	var i := 0
	for o in w.get("warships", []):
		if not o.get("wing", false):
			continue
		var t: Dictionary = g.combat.find(w, int(o.tid))
		if t.is_empty() or t.get("disabled", false) or randf() < dt * 0.5:
			t = {}
			var bd := 700.0
			for e in w.warships:
				if g.combat.foe_of_player(e) and not e.get("disabled", false):
					var d: float = e.p.distance_to(g.S.player)
					if d < bd:
						bd = d
						t = e
			o.tid = int(t.get("id", -1))
		if not t.is_empty():
			if o.p.distance_to(t.p) > g.combat.reach(o) * 0.8:
				g.combat.fly(o, t.p, dt, 1.2)
		else:
			var slot: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(float(g.S.facing) + PI + (0.6 if i == 0 else -0.6)) * 60.0
			g.combat.fly(o, slot, dt, 1.6)
		i += 1

# --------------------------------------------------------------- bus hooks

func _on_destroyed(info: Dictionary):
	var cz: Dictionary = st().cz
	if str(info.get("by", "")) == "you" and str(info.get("who", "")) == "vharr" and int(cz.get("wi", -1)) == int(info.get("wi", -2)) and float(cz.get("until", 0.0)) > float(g.S.play_time):
		var size := str(g.combat.SIZE.get(str(info.get("cls", "")), "small"))
		var pay: float = roundf(float(BOND.get(size, 300.0)) * g.pay.found_mult())
		st().bonds = float(st().bonds) + pay
		g.earn(pay)
		g.notify("Combat bond: +%s CR" % g.fmt(pay), Color("#ffd27a"))

func _on_enter(info: Dictionary):
	if str(info.get("how", "")) in ["lightspeed", "jump"]:
		# wingmen jump with you
		for wi in range(g.S.worlds.size()):
			if wi == int(info.get("wi", -1)):
				continue
			var w := _w(wi)
			if w.get("stub", false) or not w.has("warships"):
				continue
			for o in w.warships.duplicate():
				if o.get("wing", false):
					w.warships.erase(o)

# --------------------------------------------------------------------- step

func step(dt: float):
	var wi := int(g.S.current)
	var w := _w(wi)
	var s := st()
	step_wing(w, dt)
	# scripted traders run their lane
	for o in w.get("warships", []).duplicate():
		if o.get("trader", false) and o.get("scripted", false):
			if g.combat.fly(o, o.dest, dt, 0.5):
				w.warships.erase(o)
				for e in w.warships.duplicate():
					if int(e.get("escort_of", -1)) == int(o.id):
						w.warships.erase(e)
		elif int(o.get("escort_of", -1)) >= 0:
			var lead: Dictionary = g.combat.find(w, int(o.escort_of))
			if not lead.is_empty() and not lead.get("interdicted", false):
				g.combat.fly(o, lead.p + Vector2(30, 30), dt, 0.6)
			else:
				o.erase("escort_of")
				o.aggro = true
				o.scripted = false
	for j in s.jobs.duplicate():
		if str(j.kind) == "escort":
			step_escort(j, dt)
		else:
			step_bounty(j)
	tick += dt
	if tick < 1.0:
		return
	var dt1 := tick
	tick = 0.0
	if not s.wing.is_empty():
		_spawn_wing(wi)
		var wage: float = WING_WAGE * float(s.wing.size()) * dt1 / 60.0
		g.S.credits = float(g.S.credits) - wage
	# conflict zones come and go across the home cluster
	s.cz_t = float(s.cz_t) - dt1
	if float(s.cz_t) <= 0.0:
		s.cz_t = rng.randf_range(CZ_EVERY.x, CZ_EVERY.y)
		var open: Array = []
		for w2 in range(g.db.home_planets):
			if g.progress.planet_open(w2) and not g.S.worlds[w2].get("stub", false):
				open.append(w2)
		if not open.is_empty():
			start_cz(open[rng.randi() % open.size()])
	if cz_here():
		spawn_cz()
	# traders in lawful space (and Clan runners off the core)
	s.trader_t = float(s.trader_t) - dt1
	if float(s.trader_t) <= 0.0:
		s.trader_t = rng.randf_range(TRADER_EVERY.x, TRADER_EVERY.y)
		var traders := 0
		for o in w.get("warships", []):
			if o.get("trader", false):
				traders += 1
		if traders < 2 and not g.law.in_prison():
			spawn_trader(wi)

## HUD: the bounty you are hunting here, tracked or not.
func hud_text() -> String:
	for j in st().jobs:
		if str(j.kind) != "bounty" or int(j.wi) != int(g.S.current):
			continue
		var at: Vector2 = j.p
		var ace := bounty_ship(j)
		if not ace.is_empty():
			at = ace.p
		var d: float = (g.S.player as Vector2).distance_to(at)
		if d <= track_range():
			return "BOUNTY %s TRACKED %d m%s" % [str(j.name).to_upper(), int(d / 10.0), "  DISABLED" if ace.get("disabled", false) else ""]
		return "BOUNTY %s: search near the marked area" % str(j.name).to_upper()
	return ""

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Mercenary and pirate", "Escorts %d  //  bounties %d (%d taken alive)  //  combat bonds %s CR  //  ships boarded %d  //  convoys raided %d" % [int(s.escorts), int(s.bounties), int(s.get("captured", 0)), g.fmt(float(s.bonds)), int(s.boarded), int(s.raids)]]
	for j in s.jobs:
		out.append("Contract: " + describe(j))
	for wm in s.wing:
		out.append("Wingman: %s (%s CR a minute)" % [str(wm.name), g.fmt(WING_WAGE)])
	if cz_here():
		out.append("Conflict zone here: Vharr kills pay combat bonds")
	return out
