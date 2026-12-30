extends RefCounted
## Discoveries, rare cores and unique blueprints, ship mastery,
## achievements, worked-out belts and which systems you have charted. (The opening
## tutorial is the guided start: src/progression/guided_start.gd.)

var g
var tick := 0.0
var banner := {}     # current discovery banner for the HUD {text, sub, color, time}

func _init(game):
	g = game

## First-time discoveries pay a cataloguing bounty (150 CR and up: it keeps the
## first minutes quick now that levels no longer pay); rare+ finds get a banner.
func discover(i: int, pos: Vector2):
	var r: int = g.db.rarity(i)
	if not g.S.discovered.get(str(i), false):
		g.S.discovered[str(i)] = true
		var bounty := 150.0 * pow(r + 1, 2)
		g.earn(bounty)
		if r >= 2:
			show_banner("NEW DISCOVERY: " + g.db.res(i).name.to_upper(), g.db.rarity_name(i).to_upper() + " mineral  +₢" + g.fmt(bounty), g.db.rarity_color(r), r)
		else:
			g.notify("New resource catalogued: " + g.db.res(i).name + " (+₢" + g.fmt(bounty) + ")", g.db.rarity_color(r))
		var ach := ["", "", "rare", "epic", "legendary", "mythic"]
		if ach[r] != "":
			unlock_achievement(ach[r])

## Called whenever ore enters the player's hold.
func collected(i: int, n: int, pos: Vector2):
	var r: int = g.db.rarity(i)
	discover(i, pos)
	if r >= 3:
		show_banner(g.db.rarity_name(i).to_upper() + " FIND", str(n) + " " + g.db.res(i).name, g.db.rarity_color(r), r)
	mastery_xp(n * (1.0 + r))

func show_banner(text: String, sub: String, col: Color, r: int):
	banner = {"text": text, "sub": sub, "color": col, "time": 4.0, "r": r}
	g.audio.play("discover_big" if r >= 4 else "discover", g.S.player)
	if r >= 3:
		g.flash(col, 0.35)
		g.shake(4.0)

## A rare core: credits and a chance at a unique blueprint.
func rare_core(w: Dictionary, r: Dictionary, vis: bool):
	g.earn(250.0 * g.pay.found_mult())
	var luck: float = (1.0 + float(g.ship.st.get("rare", 0.0)) if int(w.planet) == int(g.S.current) else 1.0) * g.galaxy.relic_luck(int(w.planet))
	if randf() < 0.18 * luck:
		var t := 13 if randf() < 0.05 * luck else 12
		g.rocks.spawn_ore(w, r.p, t, 1, Vector2.ZERO)
	var pi := int(w.planet)
	for u in g.db.data.UNIQUE:
		if g.S.uniques.get(u.key, false) or g.db.rank(pi) < float(u.min_planet):
			continue
		if randf() < 0.12 * luck:
			g.S.uniques[u.key] = true
			show_banner("UNIQUE BLUEPRINT", u.name, Color("#ffb340"), 4)
			g.plans.found_unique(str(u.key))
			break
	if vis:
		g.notify("Rare core recovered: +₢250", Color("#ffce69"))

# ---------------------------------------------------------------- mastery

## Every ship keeps its own mastery and earns it from whatever you fly it for.
## Mining counts ore, rocks and sales (mastery_xp); everything else counts the
## minutes the work takes (flew), at the pace a full hold of ore comes in, so
## no career is faster than another. Bigger ships need more and earn more.
const PACE := 50.0               # xp a minute, before the ship's size
const KILL_MIN := {"fighter": 0.3, "interceptor": 0.3, "gunship": 0.5, "corvette": 0.6, "frigate": 1.0, "destroyer": 1.2,
	"cruiser": 2.0, "battleship": 4.0, "carrier": 4.0, "dreadnought": 8.0, "pdturret": 0.4}
const JOB_MIN := {"haul": 4.0, "convoy": 5.0, "escort": 4.0, "bounty": 5.0, "prize": 5.0, "runner": 4.0, "heist": 5.0,
	"outlaw": 9.0, "rescue": 3.0, "site": 4.0, "plot": 4.0, "boarding": 3.0}      # bus contracts; on-foot ones count for no ship
const ROAD_MIN := 2.0            # raiders met on the way (travel_events.gd)
const BOARD_MIN := Vector2(1.0, 10.0)      # a board mission: its pay in minutes, within this
const TRADE_MIN := 4.0           # a full hold of goods sold at a profit
const CHART_MIN := 3.0           # a system charted
const SIGNAL_MIN := 0.6          # a contact picked up by a scanner ping
const PLOT_MIN := 0.5            # a mining plot surveyed
const LANDMARK_MIN := 2.0
const PASSAGE_MIN := 3.0         # a hidden passage found by flying (not bought)
const SALVAGE_MIN := 0.7         # a part cut loose from a wreck

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.contract.connect(_on_contract)
	g.bus.cargo_sold.connect(_on_sold)
	g.bus.scanned.connect(_on_scanned)
	g.bus.landmark_seen.connect(func(_i): flew(LANDMARK_MIN))
	g.bus.route_discovered.connect(func(i): flew(PASSAGE_MIN if str(i.get("src", "")) == "found" else 0.0))

## Minutes of work done with the ship you fly.
func flew(minutes: float):
	if minutes > 0.0 and not g.S.is_empty():
		mastery_xp(minutes * PACE * size_k())

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) in ["player", "you"]:
		return
	var m := float(KILL_MIN.get(str(info.get("cls", "")), 0.3))
	if str(info.get("by", "")) == "you":
		flew(m)
	elif bool(info.get("assist", false)):
		flew(m * 0.5)

func _on_contract(info: Dictionary):
	if str(info.get("state", "")) != "done":
		return
	if str(info.get("id", "")).begins_with("tev:"):
		flew(ROAD_MIN)
		return
	flew(float(info.get("minutes", JOB_MIN.get(str(info.get("kind", "")), 0.0))) * (1.0 + 0.1 * int(info.get("grade", 0))))

## Freight you bought and sold on: only what you made on it counts, so selling
## goods back where they came from earns nothing. (Ore is counted by the unit.)
func _on_sold(info: Dictionary):
	var gain := float(info.get("profit", 0.0))
	if gain > 0.0:
		flew(minf(gain / g.pay.rate(g.pay.flying_rank()), TRADE_MIN * float(info.get("amount", 0)) / maxf(1.0, float(g.ship.st.get("cap", 40)))))

func _on_scanned(info: Dictionary):
	if str(info.get("by", "")) != "you":
		return
	if info.has("charted"):
		flew(CHART_MIN)
	elif info.has("plot"):
		flew(PLOT_MIN)
	else:
		flew(SIGNAL_MIN * int(info.get("signals", 0)))

## A mission off the board (economy.complete).
func board_job(credits: float):
	flew(clampf(credits / g.pay.rate(g.pay.flying_rank()), BOARD_MIN.x, BOARD_MIN.y))

## The paths this ship can take: the ones its yard built it for (`paths` in
## tools/content.py), plus one you chose before ships had their own lists.
func paths() -> Array:
	var m := mastery()
	var own: Array = g.db.hull(int(g.S.hull_id)).get("paths", [])
	return g.db.data.MASTERY.filter(func(p): return p.key in own or p.key in [str(m.spec), str(m.get("kept", ""))])

func mastery() -> Dictionary:
	var key := str(int(g.S.hull_id))
	if not g.S.mastery.has(key):
		g.S.mastery[key] = {"xp": 0.0, "spec": ""}
	return g.S.mastery[key]

func size_k() -> float:
	return 0.6 + 0.4 * int(g.db.hull(int(g.S.hull_id)).tier)

func thresholds() -> Array:
	var base := [150.0, 600.0, 1800.0, 4500.0, 10000.0]
	var out: Array = []
	for b in base:
		out.append(b * size_k())
	return out

func mastery_level() -> int:
	var xp := float(mastery().xp)
	var lvl := 0
	for th in thresholds():
		if xp >= th:
			lvl += 1
	return lvl

func mastery_xp(n: float):
	var m := mastery()
	var before := mastery_level()
	m.xp = float(m.xp) + n
	var after := mastery_level()
	if after > before:
		g.notify(g.db.hull(int(g.S.hull_id)).name + " mastery " + str(after) + (": choose a specialisation in the Shipyard" if str(m.spec) == "" else ""), Color("#9ff7ff"))
		g.audio.play("upgrade", g.S.player)
		g.ship.compute()
		if after >= 5:
			unlock_achievement("mastery")

func choose_spec(key: String):
	var m := mastery()
	if mastery_level() >= 1 and paths().any(func(p): return p.key == key):
		if str(m.spec) != "" and not str(m.spec) in g.db.hull(int(g.S.hull_id)).get("paths", []):
			m.kept = str(m.spec)      # an older choice stays on the list
		m.spec = key
		g.ship.compute()

# ----------------------------------------------------------- achievements

func unlock_achievement(key: String):
	if g.S.achievements.get(key, false):
		return
	g.S.achievements[key] = true
	for a in g.db.data.ACHIEVEMENTS:
		if a.key == key:
			var tier: String = str(a.get("tier", "")).capitalize()
			g.notify("Achievement: " + a.name + (" (" + tier + ")" if tier != "" else ""), Color("#ffb340"))
			if g.goals:
				g.goals.toast("achievement", "Achievement: " + str(a.name), str(a.desc), Color("#ffb340"))
			g.audio.play("achievement", Vector2.ZERO)

func units_total() -> int:
	var n := 0
	for w in g.S.worlds:
		n += w.units.size()
	return n

func check_achievements():
	var n := units_total()
	if n >= 1: unlock_achievement("first_drone")
	if n >= 25: unlock_achievement("fleet25")
	if n >= 100: unlock_achievement("fleet100")
	if int(g.S.stats.get("rocks", 0)) >= 1: unlock_achievement("first_rock")
	if int(g.S.stats.get("sold", 0)) + int(g.S.stats.get("delivered", 0)) >= 1: unlock_achievement("first_sale")
	if int(g.S.stats.get("refined", 0)) >= 1: unlock_achievement("refine")
	if int(g.S.stats.get("manufactured", 0)) >= 1: unlock_achievement("component")
	if float(g.S.earned) >= 1e6: unlock_achievement("million")
	if float(g.S.earned) >= 1e9: unlock_achievement("billion")
	for h in g.S.hull_owned:
		if int(g.db.hull(int(h)).tier) >= 5:
			unlock_achievement("tier5")
	if g.db.system_of(int(g.S.current)) >= 1:
		unlock_achievement("system2")

# ------------------------------------------------------- charted systems

## A system you have charted (been to, or opened from the start). Charting is
## a record of where you have been, not a gate: there are no jump permits, and
## any system on a known lane can be jumped to (universe.travel_lock).
func system_open(si: int) -> bool:
	return si == 0 or g.S.open_systems.get(str(si), false)

func open_system(si: int):
	g.S.open_systems[str(si)] = true

## Every planet of a charted system is open (and so is the whole home cluster
## from the start).
func planet_open(pi: int) -> bool:
	return system_open(g.db.system_of(pi))

## Clearance that charts the next planet. Rings are large and take a long
## time to clear completely, so the campaign opens up well before that.
const UNLOCK_AT := 0.4
const CLEARED_LEFT := 0.05   # share of the original ore left when a ring counts as cleared

func check_planets():
	var home_n: int = g.db.home_planets
	for i in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[i]
		# the rework opens the whole home cluster from the start: rings are
		# generated when first visited, and clearing one no longer gates the
		# next planet (and since v0.79 it pays nothing)
		if w.get("stub", false) or not planet_open(i):
			continue
		# belts grow back slowly, so a ring counts as cleared once only the
		# last few percent remain rather than at the very last pebble
		if w.done or w.get("no_belt", false) or g.rocks.more_than(w, float(w.get("initial", 0)) * CLEARED_LEFT):
			continue
		if i == int(g.S.current) and g.total(g.S.cargo) > 0:
			continue
		var busy := false
		for u in w.units:
			if g.total(u.cargo) > 0:
				busy = true
		if busy:
			continue
		# v0.79: a worked-out belt is only marked (its ring art and the
		# contract board read it); it no longer pays a reward or royalties
		w.done = true

func check_contracts():
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) in ["clear", "build"]:
			g.economy.try_complete(o)

func step(dt: float):
	tick += dt
	if banner.has("time"):
		banner.time = float(banner.time) - dt
		if float(banner.time) <= 0:
			banner = {}
	if tick >= 1.0:
		tick = 0.0
		check_achievements()
		check_planets()
		check_contracts()
