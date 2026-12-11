extends RefCounted
## Job board: field jobs on top of the contract system in economy.gd.
##
## Contracts already cover delivering stock, clearing sectors, recovering
## rare ore and building structures. The job board adds work you fly:
##   haul    pick a sealed crate up at your station and drop it at a site
##           (the crate takes hold space; lose your drone and the crate is lost)
##   bounty  hunt a wanted Vharr raider (with escorts on harder jobs)
##   salvage hold position over a wreck while your drone strips it
## Every job has a tier (Standard, Priority, Elite) that scales its pay and
## danger. Higher tiers unlock with the poster's reputation: division rep for
## your own divisions, standing for the Rustbanner Clans and the Concord.
## Sites sit on charted planets of the current system, inside the flight area.
## Job state lives on the contract dict in S.contracts, so saves need nothing new.

var g
var nag := 0.0

const FIELD_KINDS := ["haul", "bounty", "salvage"]
const MAX_ACTIVE := 5
const SITE_R := 110.0          # deliver a crate this close to the drop site
const PICKUP_R := 160.0        # load a crate this close to your station
const SALVAGE_R := 95.0        # hold within this range to strip a wreck
const TIER_NAMES := ["Standard", "Priority", "Elite"]
const TIER_MULT := [1.0, 1.8, 3.0]
const TIER_COL := ["#9fd3ff", "#ffd27a", "#ff8a5c"]
const BOUNTY_CLASS := ["fighter", "corvette", "destroyer"]
const BOUNTY_ESCORTS := [0, 1, 2]
const SALVAGE_TIME := [12.0, 18.0, 25.0]
const KIND_NAMES := {"deliver": "Supply", "rare": "Mining", "clear": "Clearance", "build": "Construction",
	"haul": "Hauling", "bounty": "Bounty", "salvage": "Salvage"}
const FILTERS := [["all", "All"], ["mining", "Mining"], ["haul", "Hauling"], ["bounty", "Bounty"], ["salvage", "Salvage"], ["build", "Build"]]
const RAIDER_NAMES := ["Kesh-Talon", "Vor Nightcoil", "Ixa the Hollow", "Grex-Nine", "Sable Maw", "Thrask", "Ul-Venna", "Coil Seventeen", "Morrow Fang", "Zhet Ashwing"]
const SITE_NAMES := ["Clan depot", "Concord relay", "Prospector camp", "Survey buoy", "Ice hauler", "Relay mast", "Ore barge", "Beacon platform"]

func _init(game):
	g = game

# ---------------------------------------------------------------- tiers

## Highest job tier (0-2) the poster will hand you.
func tier_unlocked(fac: String) -> int:
	if g.factions.is_ai(fac):
		var st: float = g.factions.standing(fac)
		return 2 if st >= 50.0 else (1 if st >= 15.0 else 0)
	var r := float(g.S.rep.get(fac, 0.0))
	return 2 if r >= 300.0 else (1 if r >= 100.0 else 0)

## What the poster needs before it offers a tier, for locked offers.
func tier_need(fac: String, tier: int) -> String:
	if tier <= 0:
		return ""
	if g.factions.is_ai(fac):
		return "Needs %s standing" % ("Allied" if tier >= 2 else "Friendly")
	return "Needs %d rep" % (300 if tier >= 2 else 100)

func locked(o: Dictionary) -> bool:
	return int(o.get("tier", 0)) > tier_unlocked(str(o.faction))

func roll_tier() -> int:
	var r := randf()
	return 2 if r < 0.14 else (1 if r < 0.44 else 0)

func category(o: Dictionary) -> String:
	match str(o.kind):
		"deliver", "rare", "clear":
			return "mining"
	return str(o.kind)

# ---------------------------------------------------------------- generation

## Charted planets of the current system that can hold a job site.
func site_worlds() -> Array:
	var cur := int(g.S.current)
	var si: int = g.db.system_of(cur)
	var out: Array = []
	for i in range(mini(g.S.worlds.size(), g.db.planets.size())):
		if g.db.system_of(i) == si and (i == cur or g.progress.planet_open(i)) and not g.S.worlds[i].get("stub", false):
			out.append(i)
	if out.is_empty():
		out.append(cur)
	return out

## A random spot round a world's ring or in the open space beyond it, clear
## of the station's own arc and inside the flight border.
func site_pos(wi: int, outer_bias := 0.4) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var out := float(rg.out)
	var ang: float = g.rocks.base_angle() + randf_range(0.5, TAU - 0.5)
	var r: float
	if randf() < outer_bias:
		r = randf_range(out + 200.0, out + g.ship.BORDER_MARGIN - 300.0)
	else:
		r = randf_range(float(rg["in"]) + 40.0, out - 40.0)
	return (rg.c + Vector2.from_angle(ang) * r).round()

## Crafting ores for a reward: discovered, non-money, no rarer than the tier allows.
func craft_reward(tier: int, top: int) -> Dictionary:
	var pool: Array = []
	for i in g.economy.available_resources():
		var t := int(i)
		if not g.db.is_money(t) and g.db.rarity(t) <= tier + 2:
			pool.append(t)
	if pool.is_empty():
		return {}
	var t := int(pool[randi() % pool.size()])
	var n := roundi((6.0 + 5.0 * tier) * (1.0 + top * 0.15) / maxf(1.0, g.db.rarity(t)))
	return {str(t): maxi(2, n)}

func merge_items(a: Dictionary, b: Dictionary) -> Dictionary:
	for k in b:
		a[k] = int(a.get(k, 0)) + int(b[k])
	return a

## Fills a field job into the offer `o` (economy.make_contract). Returns false
## when the job can't be posted right now.
func make(o: Dictionary, reward: Dictionary, top: int) -> bool:
	var tier := int(o.tier)
	var tm: float = TIER_MULT[tier]
	var worlds := site_worlds()
	var wi := int(worlds[randi() % worlds.size()])
	var rk: float = g.db.rank(wi)
	o.planet = wi
	match str(o.kind):
		"haul":
			var from := int(g.S.current)
			o.from = from
			o.site = site_pos(wi, 0.5)
			o.stage = "pickup"
			o.where = SITE_NAMES[randi() % SITE_NAMES.size()]
			var cap := float(g.ship.st.get("cap", 40))
			o.n = maxi(4, roundi(cap * [0.25, 0.4, 0.6][tier]))
			var dist: float = o.site.length() + (1800.0 if wi != from else 0.0)
			reward.credits = round((180.0 + dist * 0.15) * pow(rk + 1.0, 1.2) * (1.0 + float(o.n) / 30.0) * tm)
			reward.rp = round(4.0 * (rk + 1.0) * tm)
			var dest: String = str(o.where) + (" at " + g.db.planets[wi].name if wi != from else "")
			o.text = "Haul %d crates to the %s" % [int(o.n), dest]
		"bounty":
			var cls: String = BOUNTY_CLASS[tier]
			o.cls = cls
			o.escorts = BOUNTY_ESCORTS[tier]
			o.site = site_pos(wi, 0.6)
			o.target = RAIDER_NAMES[randi() % RAIDER_NAMES.size()]
			o.ship_id = -1
			var cost := float(g.combat.cls(cls).cost) + float(o.escorts) * float(g.combat.cls("fighter").cost)
			reward.credits = round(cost * (1.0 + 0.2 * rk) * (1.0 + 0.25 * tier))
			reward.rp = round(10.0 * (rk + 1.0) * tm)
			o.text = "Bounty: Vharr raider %s (%s%s)" % [o.target, g.combat.cls(cls).name, (" + %d escort%s" % [int(o.escorts), "" if int(o.escorts) == 1 else "s"]) if int(o.escorts) > 0 else ""]
			if wi != int(g.S.current):
				o.text += " at " + g.db.planets[wi].name
		"salvage":
			o.site = site_pos(wi, 0.45)
			o.t = 0.0
			o.time = SALVAGE_TIME[tier]
			o.hull = ["survey skiff", "ore barge", "freighter", "patrol cutter", "mining tender"][randi() % 5]
			reward.credits = round((350.0 + 110.0 * rk) * tm)
			reward.rp = round(8.0 * (rk + 1.0) * tm)
			# salvage strips refined parts as well as raw materials
			var comp := [32, 34, 33, 36, 37, 38]
			var part := int(comp[mini(comp.size() - 1, top / 3 + tier)])
			reward.items = merge_items(reward.items, {str(part): 2 + tier * 2 + top / 2})
			o.text = "Salvage a wrecked %s" % o.hull + (" at " + g.db.planets[wi].name if wi != int(g.S.current) else "")
	reward.items = merge_items(reward.items, craft_reward(tier, top))
	return true

## Blueprint rewards (crafting system): Elite jobs always, Priority sometimes.
func maybe_blueprint(o: Dictionary, reward: Dictionary):
	var gl = g.get("goals")
	if gl == null or not gl.has_method("blueprint_pool"):
		return
	var tier := int(o.get("tier", 0))
	if tier == 2 or (tier == 1 and randf() < 0.3):
		var pool = gl.blueprint_pool(tier)
		if typeof(pool) == TYPE_ARRAY and not pool.is_empty():
			reward.blueprint = str(pool[randi() % pool.size()])

# ---------------------------------------------------------------- state

func is_field(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in FIELD_KINDS

## Hold space taken by crates you are carrying.
func reserved() -> int:
	var n := 0
	for o in g.S.contracts.active:
		if str(o.kind) == "haul" and str(o.get("stage", "")) == "carry":
			n += int(o.n)
	return n

func progress_of(o: Dictionary) -> float:
	match str(o.kind):
		"haul":
			return 0.5 if str(o.get("stage", "")) == "carry" else 0.0
		"salvage":
			return clampf(float(o.get("t", 0.0)) / maxf(1.0, float(o.get("time", 1.0))), 0.0, 1.0)
		"bounty":
			return 0.5 if int(o.get("ship_id", -1)) >= 0 else 0.0
	return 0.0

## Where the job wants you next: {planet, p, label}, or {} if nowhere.
func target(o: Dictionary) -> Dictionary:
	match str(o.kind):
		"haul":
			if str(o.get("stage", "")) == "pickup":
				return {"planet": int(o.from), "p": Vector2.ZERO, "label": "CRATE PICKUP"}
			return {"planet": int(o.planet), "p": o.site, "label": "DROP: " + str(o.where).to_upper()}
		"salvage":
			return {"planet": int(o.planet), "p": o.site, "label": "SALVAGE"}
		"bounty":
			var s := bounty_ship(o)
			if not s.is_empty():
				return {"planet": int(o.planet), "p": s.p, "label": "WANTED: " + str(o.target).to_upper()}
			return {"planet": int(o.planet), "p": o.site, "label": "LAST SEEN: " + str(o.target).to_upper()}
	return {}

## Short "where" text for the tracker and the board.
func where_text(o: Dictionary) -> String:
	var t := target(o)
	if t.is_empty():
		return ""
	if int(t.planet) != int(g.S.current):
		return "at " + str(g.db.planets[int(t.planet)].name)
	var d: float = g.S.player.distance_to(t.p)
	return ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else "%d m" % int(d)

func bounty_ship(o: Dictionary) -> Dictionary:
	var id := int(o.get("ship_id", -1))
	var wi := int(o.get("planet", -1))
	if id < 0 or wi < 0 or wi >= g.S.worlds.size():
		return {}
	return g.combat.find(g.S.worlds[wi], id)

# ---------------------------------------------------------------- actions

func on_accept(o: Dictionary):
	if not is_field(o):
		return
	if str(o.kind) == "bounty" and int(o.planet) == int(g.S.current):
		spawn_bounty(o)
	track(o)

## Point the waypoint at the job's next stop when it is on this planet.
func track(o: Dictionary) -> bool:
	var t := target(o)
	if t.is_empty() or int(t.planet) != int(g.S.current):
		return false
	g.set_waypoint(t.p)
	return true

func on_abandon(o: Dictionary):
	if str(o.get("kind", "")) == "bounty":
		var s := bounty_ship(o)
		if not s.is_empty():
			g.S.worlds[int(o.planet)].warships.erase(s)

func spawn_bounty(o: Dictionary):
	var wi := int(o.planet)
	var site: Vector2 = o.site
	var s: Dictionary = g.combat.spawn(wi, "vharr", str(o.cls), site)
	s.home = site
	s.bounty = int(o.id)
	s.wanted = str(o.target)
	o.ship_id = int(s.id)
	for k in range(int(o.get("escorts", 0))):
		var e: Dictionary = g.combat.spawn(wi, "vharr", "fighter", site + Vector2.from_angle(TAU * k / 2.0) * 60.0)
		e.home = site
	if wi == int(g.S.current) and not g.smoke:
		g.notify("Bounty target %s sighted. Hunt it down." % str(o.target), Color("#ff8a5c"))

## combat.destroy calls this for every warship that dies.
func on_kill(s: Dictionary):
	if not s.has("bounty"):
		return
	for o in g.S.contracts.active.duplicate():
		if int(o.id) == int(s.bounty):
			g.economy.complete(o)
			return

## combat.hit_player calls this when your drone is destroyed: crates are lost.
func on_drone_lost():
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) == "haul" and str(o.get("stage", "")) == "carry":
			fail(o, "Cargo lost with your drone")

func fail(o: Dictionary, why: String):
	g.S.contracts.active.erase(o)
	var fac := str(o.faction)
	if g.factions.is_ai(fac):
		g.factions.change(fac, -2.0, "job failed")
	else:
		g.S.rep[fac] = maxf(0.0, float(g.S.rep.get(fac, 0.0)) - 5.0)
	g.S.contracts.failed = int(g.S.contracts.get("failed", 0)) + 1
	g.notify("Job failed for %s: %s" % [g.economy.faction_name(fac), why], Color("#ff6b4a"))

## Every frame on the current planet, with the player's position.
func step(wi: int, pos: Vector2, dt: float):
	nag = maxf(0.0, nag - dt)
	if g.combat.flag_down():
		return
	for o in g.S.contracts.active.duplicate():
		match str(o.kind):
			"haul":
				if str(o.stage) == "pickup" and int(o.from) == wi and pos.length() < PICKUP_R:
					var room: int = int(g.ship.st.get("cap", 0)) - g.total(g.S.cargo) - reserved()
					if room >= int(o.n):
						o.stage = "carry"
						g.notify("Loaded %d crates for the %s" % [int(o.n), str(o.where)], Color("#9fd3ff"))
						if not g.smoke:
							g.audio.play("tick", Vector2.ZERO)
						track(o)
					elif nag <= 0.0:
						nag = 8.0
						g.notify("Clear %d units of hold for the crates (unload your ore first)" % int(o.n), Color("#ffd27a"))
				elif str(o.stage) == "carry" and int(o.planet) == wi and pos.distance_to(o.site) < SITE_R:
					g.economy.complete(o)
			"salvage":
				if int(o.planet) == wi and pos.distance_to(o.site) < SALVAGE_R:
					o.t = float(o.get("t", 0.0)) + dt
					if not g.smoke and randf() < dt * 12.0:
						g.fx_spark(o.site + Vector2(randf_range(-14, 14), randf_range(-10, 10)), Color("#ffd27a"), 0.6)
						g.add_beam(pos, o.site, Color("#ffd27a"), 1.5, "unit")
					if float(o.t) >= float(o.time):
						g.economy.complete(o)
			"bounty":
				if int(o.planet) == wi and bounty_ship(o).is_empty():
					spawn_bounty(o)

# ---------------------------------------------------------------- drawing

## World view: job sites on this planet (drop sites, wrecks, wanted tags).
func draw(d, wi: int):
	var ci = d.ci
	var k := 1.0 / maxf(0.3, g.zoom)
	for o in g.S.contracts.active:
		if not is_field(o):
			continue
		var t := target(o)
		if t.is_empty() or int(t.planet) != wi:
			continue
		var p: Vector2 = t.p
		var col := Color(TIER_COL[int(o.get("tier", 0))])
		if not d.visible(p, 120):
			continue
		match str(o.kind):
			"salvage":
				var voxel: bool = g.vworld != null and g.vworld.layer.has_sprite(g.combat_view.salvage_model(o))
				# classic mode: a broken hull, scattered plates round a dim core
				var rng := RandomNumberGenerator.new()
				rng.seed = int(o.id) * 977
				for i in range(0 if voxel else 9):
					var a := rng.randf() * TAU
					var r := rng.randf_range(4.0, 22.0)
					var q: Vector2 = p + Vector2.from_angle(a) * r
					var l := rng.randf_range(5.0, 12.0)
					ci.draw_line(q, q + Vector2.from_angle(a + rng.randf_range(-1, 1)) * l, Color(0.5, 0.48, 0.44), 3.0)
				ci.draw_circle(p, 4.0, Color(1.0, 0.6, 0.3, 0.4 + 0.3 * sin(g.time * 5.0)))
				var f := progress_of(o)
				if f > 0.0:
					ci.draw_arc(p, SALVAGE_R * 0.5, -PI / 2, -PI / 2 + TAU * f, 40, col, 3.0 * k)
				ci.draw_arc(p, SALVAGE_R, 0, TAU, 48, Color(col, 0.25), 1.5 * k)
			"bounty":
				var s := bounty_ship(o)
				if not s.is_empty():
					var r2 := 26.0 * k + 26.0
					ci.draw_arc(p, r2, 0, TAU, 24, Color("#ff5a4a"), 2.0 * k)
					for j in range(4):
						var a2: float = j * PI / 2 + g.time
						ci.draw_line(p + Vector2.from_angle(a2) * (r2 - 6 * k), p + Vector2.from_angle(a2) * (r2 + 6 * k), Color("#ff5a4a"), 2.0 * k)
					d.label(p + Vector2(0, -r2 - 10 * k), str(t.label), Color("#ff8a5c"), 12)
					continue
			"haul":
				ci.draw_arc(p, (SITE_R if str(o.stage) == "carry" else PICKUP_R) * 0.6, 0, TAU, 40, Color(col, 0.35), 1.5 * k)
		# beacon: a square marker sized in screen pixels
		var s2 := (11.0 + sin(g.time * 3.0 + float(o.id)) * 2.0) * k
		ci.draw_rect(Rect2(p - Vector2(s2, s2), Vector2(s2, s2) * 2.0), col, false, 2.0 * k)
		ci.draw_circle(p, 2.5 * k, col)
		d.label(p + Vector2(0, -s2 - 9.0 * k), str(t.label), col, 12)

## Minimap pips for job sites on this planet.
func map_sites(wi: int) -> Array:
	var out: Array = []
	for o in g.S.contracts.active:
		if not is_field(o):
			continue
		var t := target(o)
		if not t.is_empty() and int(t.planet) == wi:
			out.append({"p": t.p, "col": Color("#ff5a4a") if str(o.kind) == "bounty" else Color(TIER_COL[int(o.get("tier", 0))])})
	return out

# ---------------------------------------------------------------- dev

## Dev flag --jobs: fills the board and takes one job of each field kind,
## parking the ship by the salvage wreck (with the bounty nearby) for renders.
func dev_demo():
	g.S.rep[str(g.db.data.FACTIONS[0].key)] = 140.0
	var made := {}
	for i in range(60):
		var o: Dictionary = g.economy.make_contract()
		if o.is_empty():
			continue
		if is_field(o) and not made.has(str(o.kind)) and not locked(o):
			made[str(o.kind)] = o
		elif g.S.contracts.offers.size() < 8:
			g.S.contracts.offers.append(o)
	for k in ["salvage", "bounty", "haul"]:
		if made.has(k):
			var o: Dictionary = made[k]
			g.S.contracts.offers.append(o)
			g.economy.accept(int(o.id))
	if made.has("salvage") and made.has("bounty"):
		var sal: Dictionary = made.salvage
		var s := bounty_ship(made.bounty)
		if not s.is_empty():
			s.p = sal.site + Vector2(330, -150)
			s.home = s.p
		g.S.player = sal.site + Vector2(150, 90)
		g.combat.cls(str(made.bounty.cls))     # (warm the class table)
		if not s.is_empty():
			s.tid = -1
			s.cool = 999.0
		g.camera.position = g.S.player
		g.waypoint = null
		g.ship.autopilot = false
