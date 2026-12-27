extends RefCounted
## Role loops for the v0.24 ships: what the Harrow and the Lifeline are for.
## (The Scrapjaw's salvage rating lives in salvage.gd, the Ghostrunner's
## hidden hold in contraband.gd, stealth signature in pilot.gd and the
## Hound's tracking and prisoner cell in merc.gd.)
##
## Dropship crew (Harrow, ticket #81):
##  * Hire up to the hull's "crew" seats (the Harrow has 4) at a station, for
##    SQUAD_FEE each per mission. Fly to an on-foot contract site and they
##    board with you as AI allies (src/stations/derelict.gd): they follow
##    you, take cover and shoot.
##  * Crew who go down can be revived on the spot (E next to them). Anyone
##    still down when you leave is patched up for DOWN_BILL each, free if
##    you're flying a ship with a med bay.
##  * The crew's contract ends when the mission is done (or you go down);
##    leave early and they stay on for the next try.
##
## Rescue (Lifeline, ticket #84):
##  * Rescue calls at a station: stranded pilots or escape pods drifting off
##    a planet in the cluster. Fly over them to take them aboard and dock at
##    any station to deliver. Calls pay LIFELINE_BONUS more when the rescue
##    is flown in a ship with a med bay ("medbay" in HULLS) from pickup to
##    delivery. If your ship is destroyed with them aboard, the call fails.
##  * Med bay: your on-foot injuries (health you lost in a derelict) carry
##    over until you dock at a station, or heal at once while you're aboard
##    a ship with a med bay. No ship is a respawn point.
##
## State: S.roles (store).

var g
var store_key := "roles"

const SQUAD_FEE := 450.0          # per crew member, per mission, at MID (squad_fee())
const SQUAD_HP := 80.0
const DOWN_BILL := 200.0          # per crew member left down, no med bay, at MID
const MID := 2                    # the rank these were set for (payscale.gd)
const SQUAD_NAMES := ["Brannock", "Ayo", "Teller", "Quill", "Marisol", "Dutch", "Kovac", "Renny", "Sato", "Grieve"]
const RESCUE_OFFERS := 2
## Rescue minutes, priced by payscale.gd at the rank of the ship you fly
const RESCUE_MIN := 2.5
const RESCUE_PER := 0.75          # extra minutes per survivor
const LIFELINE_BONUS := 1.5
const PICKUP_R := 80.0
const PICKUP_SPEED := 220.0
## v0.60 difficulty tiers (tiers.gd, 0 Easy .. 4 Elite): harder calls drift
## further out, carry more survivors and have raiders circling them, and pay
## at the tier's rate. Locked by the ship you fly.
const Tiers := preload("res://src/careers/tiers.gd")
const RESCUE_FAR := [Vector2(350, 600), Vector2(450, 800), Vector2(600, 1000), Vector2(800, 1300), Vector2(1000, 1600)]
const RESCUE_N := [Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(2, 4), Vector2i(3, 5)]
const RESCUE_GUARD := [[], ["fighter"], ["fighter", "gunship"], ["gunship", "corvette", "fighter"], ["corvette", "frigate", "gunship", "fighter"]]
const GUARD_R := 1200.0

var rng := RandomNumberGenerator.new()
var tick := 0.0

func _init(game):
	g = game
	rng.seed = 60606

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"squad": [], "missions": 0, "revives": 0, "offers": {}, "rescues": [], "next_id": 1, "rescued": 0,
		"rescue_pay": 0.0, "injury": 0.0, "healed": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func hull() -> Dictionary:
	return g.db.hull(int(g.S.hull_id))

## Crew seats on the current hull.
func seats() -> int:
	return int(hull().get("crew", 0))

func has_medbay() -> bool:
	return bool(hull().get("medbay", false))

# ------------------------------------------------------------- dropship crew

func squad() -> Array:
	return st().squad

## What one of them asks for a mission, at your rank.
func squad_fee() -> float:
	return g.pay.grown(SQUAD_FEE, MID)

## Why you can't hire crew right now ("" when you can).
func hire_lock() -> String:
	if seats() <= 0:
		return "This ship has no crew bay (fly a Harrow)"
	if not g.fuel.at_station():
		return "Dock at a station to hire crew"
	if squad().size() >= seats():
		return "Every seat is taken"
	if float(g.S.credits) < squad_fee():
		return "Not enough credits"
	return ""

## Hire one crew member for the next mission.
func hire() -> bool:
	if hire_lock() != "":
		return false
	var fee := squad_fee()
	g.S.credits = float(g.S.credits) - fee
	var taken := {}
	for c in squad():
		taken[str(c.name)] = true
	var name: String = SQUAD_NAMES[rng.randi() % SQUAD_NAMES.size()]
	for i in range(SQUAD_NAMES.size()):
		if not taken.has(name):
			break
		name = SQUAD_NAMES[(SQUAD_NAMES.find(name) + 1) % SQUAD_NAMES.size()]
	squad().append({"name": name})
	g.notify("%s signs on for your next mission (₢%s)" % [name, g.fmt(fee)], Color("#8fe07a"))
	return true

## Crew who board with you: only as many as this hull has seats.
func boarding() -> Array:
	if seats() <= 0:
		return []
	return squad().slice(0, seats())

## The derelict scene reports back as you leave. `done`: the contract is
## finished (or you went down), so the crew's contract ends.
func squad_back(down: int, done: bool):
	if boarding().is_empty():
		return
	if down > 0:
		if has_medbay():
			g.notify("Your med bay patches up %d crew" % down, Color("#8fe07a"))
		else:
			var bill: float = g.pay.grown(DOWN_BILL, MID) * down
			g.S.credits = float(g.S.credits) - bill
			g.notify("Medical bill for %d downed crew: -₢%s" % [down, g.fmt(bill)], Color("#ffb347"))
	if done:
		st().missions = int(st().missions) + 1
		st().squad = []
		g.notify("Your crew's contract is done", Color("#8fd8ff"))

# ------------------------------------------------------------------ injury

func injury() -> float:
	return float(st().get("injury", 0.0))

func set_injury(v: float):
	st().injury = maxf(0.0, v)

# ------------------------------------------------------------------ rescue

func offers(wi: int) -> Array:
	var o: Dictionary = st().offers
	g.jobs.keep_local(o.get(str(wi), []), wi)
	if not o.has(str(wi)) or (o[str(wi)] as Array).is_empty():
		var list: Array = []
		var targets: Array = []
		var local: Dictionary = g.galaxy.local(g.db.system_of(wi))
		for w2 in range(g.db.home_planets):
			if local.has(g.db.system_of(w2)) and g.galaxy.reach_open(w2):
				targets.append(w2)
		if targets.is_empty():
			targets.append(wi)
		for i in range(RESCUE_OFFERS):
			var id := int(st().next_id)
			st().next_id = id + 1
			var tier: int = Tiers.roll(g.pay.flying_rank(), rng.randf())
			# v0.60: the call comes from where its tier's danger lives
			# (universe.mission_band): a charted planet in a system of that
			# band, else the station of an uncharted one you can jump to
			var fits: Array = []
			for w2 in range(mini(g.S.worlds.size(), g.db.planets.size())):
				if local.has(g.db.system_of(w2)) and g.galaxy.reach_open(w2) and g.universe.fit_tier(tier, g.db.system_of(w2)) == tier:
					fits.append(w2)
			if fits.is_empty():
				fits = g.jobs.uncharted_sites(tier)
			var pool: Array = fits if not fits.is_empty() else targets
			var tw: int = pool[rng.randi() % pool.size()]
			tier = g.universe.fit_tier(tier, g.db.system_of(tw))
			var rg: Dictionary = g.rocks.ring(tw)
			var far: Vector2 = RESCUE_FAR[tier]
			var p: Vector2 = g.mothers.clear_spot(tw, (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + rng.randf_range(far.x, far.y))).round())
			var nn: Vector2i = RESCUE_N[tier]
			var n := rng.randi_range(nn.x, nn.y)
			var pod := rng.randf() < 0.5
			list.append({"id": id, "wi": tw, "p": p, "n": n, "pod": pod, "aboard": false, "med": false, "tier": tier,
				"pay": rescue_pay(tw, n, tier)})
		o[str(wi)] = list
	return o[str(wi)]

func rescues() -> Array:
	return st().rescues

## What a rescue call pays for `n` survivors off planet `wi` at a tier
## (-1: the rank of the ship you fly).
func rescue_pay(wi: int, n: int, tier := -1) -> float:
	var pr: int = g.pay.flying_rank() if tier < 0 else int(Tiers.PAY_RANK[Tiers.clamp_idx(tier)])
	var extra := 1.0 if tier < 0 else 1.0 + 0.1 * tier
	return g.pay.job_pay(pr, (RESCUE_MIN + RESCUE_PER * n) * extra * (1.0 + 0.04 * minf(10.0, g.db.rank(wi))))

## A call's tier, 0-4 (old saves and beacons: Easy).
func tier_of(r: Dictionary) -> int:
	return Tiers.clamp_idx(int(r.get("tier", 0)))

## Why you can't take this call yet ("" when you can).
func lock_text(r: Dictionary) -> String:
	return Tiers.ship_lock(tier_of(r), g.pay.flying_rank())

## Raiders circling a call, spawned when you come close.
func spawn_guard(r: Dictionary):
	r.guarded = true
	var cls: Array = RESCUE_GUARD[tier_of(r)]
	for i in range(cls.size()):
		var p: Vector2 = (r.p as Vector2) + Vector2.from_angle(TAU * i / float(cls.size())) * 160.0
		var o: Dictionary = g.combat.spawn_pirate(int(r.wi), str(cls[i]), p)
		o.aggro = true
		o.home = r.p
	if not cls.is_empty():
		g.combat.alert("Raiders are circling the %s" % ("escape pod" if r.pod else "survivors"), Color("#ff6a5a"))

## A rescue taken straight from a distress beacon (travel_events.gd): it is
## yours at once, picked up and paid like a call from the station board.
func add_call(wi: int, p: Vector2, n: int, pod: bool) -> Dictionary:
	var id := int(st().next_id)
	st().next_id = id + 1
	var r := {"id": id, "wi": wi, "p": p, "n": n, "pod": pod, "aboard": false, "med": false, "pay": rescue_pay(wi, n)}
	rescues().append(r)
	g.bus.emit_event("contract", {"id": "rescue:%d" % id, "kind": "rescue", "state": "accepted"})
	return r

func rescue(id: int) -> Dictionary:
	for r in rescues():
		if int(r.id) == id:
			return r
	return {}

func describe(r: Dictionary) -> String:
	var who := ("escape pod with %d aboard" % int(r.n)) if r.pod else ("%d stranded pilot%s" % [int(r.n), "" if int(r.n) == 1 else "s"])
	return "%s off %s (₢%s, %s with a med bay)" % [who, str(g.db.planets[int(r.wi)].name), g.fmt(float(r.pay)), g.fmt(float(r.pay) * LIFELINE_BONUS)]

func accept(id: int) -> bool:
	var wi := int(g.S.current)
	for o in offers(wi):
		if int(o.id) != id:
			continue
		var why := lock_text(o)
		if why != "":
			g.notify(why, Color("#ff8a4a"))
			return false
		offers(wi).erase(o)
		rescues().append(o.duplicate())
		g.bus.emit_event("contract", {"id": "rescue:%d" % id, "kind": "rescue", "state": "accepted"})
		g.notify("Rescue call taken: %s" % describe(o), Color("#8fe07a"))
		return true
	return false

## What a rescue pays on delivery now.
func payout(r: Dictionary) -> float:
	return roundf(float(r.pay) * (LIFELINE_BONUS if r.get("med", false) and has_medbay() else 1.0))

func step_rescues(docked: bool):
	for r in rescues().duplicate():
		if not r.aboard:
			if int(r.wi) == int(g.S.current) and tier_of(r) > 0 and not r.get("guarded", false) and (g.S.player as Vector2).distance_to(r.p) < GUARD_R:
				spawn_guard(r)
			if int(r.wi) == int(g.S.current) and not g.combat.flag_down() and (g.S.player as Vector2).distance_to(r.p) < PICKUP_R and (g.S.velocity as Vector2).length() < PICKUP_SPEED:
				r.aboard = true
				g.ffx.taken("vx_sf_pod_on" if r.pod else "vx_sf_pilot_on", r.p, g.ffx.pod_angle(r))
				r.med = has_medbay()
				g.notify("%s aboard: dock at any station to deliver them" % ("Escape pod" if r.pod else "Survivors"), Color("#8fe07a"))
		elif docked:
			var pay := payout(r)
			rescues().erase(r)
			g.earn(pay)
			st().rescued = int(st().rescued) + int(r.n)
			st().rescue_pay = float(st().rescue_pay) + pay
			g.bus.emit_event("contract", {"id": "rescue:%d" % int(r.id), "kind": "rescue", "state": "done", "pay": pay, "grade": tier_of(r)})
			g.notify("Survivors delivered: +₢%s%s" % [g.fmt(pay), " (med bay bonus)" if pay > float(r.pay) else ""], Color("#8fe07a"))

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) != "player":
		return
	for r in rescues().duplicate():
		if r.aboard:
			rescues().erase(r)
			g.bus.emit_event("contract", {"id": "rescue:%d" % int(r.id), "kind": "rescue", "state": "failed"})
			g.notify("The survivors were lost with your ship", Color("#ff8a4a"))

# -------------------------------------------------------------------- step

func step(dt: float, docked: bool):
	var on_foot: bool = g.get("scenes") != null and g.scenes.in_mode()
	var doc: Dictionary = g.crew.at("medic")
	if not on_foot and injury() > 0.0 and (docked or has_medbay() or not doc.is_empty()):
		var bay: bool = docked or has_medbay()
		set_injury(0.0)
		st().healed = int(st().healed) + 1
		g.notify("The med bay patched you up: full health" if bay else "%s patched you up: full health" % str(doc.name), Color("#8fe07a"))
	tick += dt
	if tick < 0.25:
		return
	tick = 0.0
	step_rescues(docked)

func draw(dr, wi: int):
	for r in rescues():
		if r.aboard or int(r.wi) != wi or not dr.visible(r.p, 60):
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 4.0)
		if not g.ffx.near():
			dr.ci.draw_rect(Rect2(r.p - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 1.0, 1.0, 0.9))
		dr.ci.draw_arc(r.p, PICKUP_R, 0, TAU, 32, Color(1.0, 0.35, 0.3, 0.15 + 0.25 * pulse), 1.5 / maxf(0.25, g.zoom))
		dr.label(r.p + Vector2(0, 40 if g.ffx.near() else 24), "ESCAPE POD" if r.pod else "STRANDED PILOT", Color("#ff8a7a"), 8)

func hud_text() -> String:
	var aboard := 0
	var out := 0
	for r in rescues():
		if r.aboard:
			aboard += int(r.n)
		else:
			out += 1
	var parts: Array = []
	if aboard > 0:
		parts.append("RESCUED %d ABOARD" % aboard)
	if out > 0:
		parts.append("RESCUE CALLS %d" % out)
	return "  ".join(parts)

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Rescue and crew", "Survivors rescued %d (₢%s)  //  crewed missions %d  //  crew revived %d" % [int(s.rescued), g.fmt(float(s.rescue_pay)), int(s.missions), int(s.revives)]]
	for r in rescues():
		out.append(("Aboard: " if r.aboard else "Rescue call: ") + describe(r))
	if not squad().is_empty():
		var names: Array = []
		for c in squad():
			names.append(str(c.name))
		out.append("Crew for your next mission: %s" % ", ".join(names))
	if injury() > 0.0:
		out.append("Injured: -%d health on foot until a med bay patches you up" % int(injury()))
	return out
