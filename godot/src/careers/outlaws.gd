extends RefCounted
## Named outlaws (v0.80): a standing wanted list of persistent bounty targets.
##
## Unlike a one-off bounty contract (merc.gd), an outlaw lives in the save.
## Each has a name and alias, a ship, named wingmen and a hideout planet, and
## moves to a new planet every few minutes, roaming the systems whose danger
## band fits their tier. Their bounty grows the longer they stay free.
##
## Hunting one:
##  * Take the warrant in the Contracts app (free). Only warrants pay in full;
##    taking down an outlaw you hold no warrant on pays half.
##  * Intel says where they were last seen and how long ago. Fresh intel
##    comes from tip-offs (bought at any station, or now and then sent in free
##    by an informant) and from your own scanner: in their system it picks up
##    their drive trail and names the planet; with a long-range scanner
##    (scan 1.4+) you hear of them one lane away.
##  * At their planet the ship shows up within your scanner's tracking range
##    (merc.track_range), with the wingmen they have left.
##  * Badly hurt, an outlaw breaks off and runs for the hideout, where they
##    lie low behind point-defence batteries until repaired. A downed wingman's
##    nav log, or a hideout tip, gives the hideout away.
##  * Wingmen killed stay dead (each pays a small bounty); outlaws recruit
##    new ones slowly.
##  * Destroyed or captured alive (a prisoner cell pays merc.CAPTURE_MULT
##    times), the outlaw leaves the list and a new name takes their place.
## State: S.outlaws (store).

const Tiers := preload("res://src/careers/tiers.gd")

var g
var store_key := "outlaws"
var rng := RandomNumberGenerator.new()
var tick := 0.0

const ROSTER := 4                         # outlaws at large at once
const MOVE_EVERY := Vector2(300.0, 540.0) # seconds between moves
const HIDE_TIME := 420.0                  # lying low after fleeing
const NEW_EVERY := Vector2(240.0, 480.0)  # a new name after one is taken
const RECRUIT := 600.0                    # seconds per wingman recruited back
const REPAIR := 0.12                      # hull share repaired per minute
const FLEE_AT := 0.3                      # hull share where an outlaw runs
const BOUNTY_MIN := 9.0                   # contract minutes (payscale)
const GROWTH := 0.04                      # bounty growth per move
const GROWTH_CAP := 2.0                   # times the starting bounty
const WING_SHARE := 0.08                  # bounty per wingman killed
const NO_WARRANT := 0.5                   # pay without a warrant
const TIP_SHARE := 0.04                   # tip-off price, share of the bounty
const HIDE_TIP_SHARE := 0.1               # hideout tip price
const TIP_MIN := 400.0
const FREE_TIP := 0.3                     # chance an informant calls a move in
const LONG_SCAN := 1.4                    # hull scan stat that hears a lane away
const ACE_CLASS := ["gunship", "corvette", "frigate", "destroyer", "cruiser"]
const ACE_HP := [1.4, 1.7, 2.0, 2.4, 2.8]
const WINGS := [1, 2, 2, 3, 4]
const WING_CLS := ["fighter", "fighter", "interceptor", "gunship", "corvette"]
const GUARDS := [1, 1, 2, 2, 3]            # point-defence batteries at a hideout
const FIRST := ["Vess", "Hale", "Mara", "Ox", "Juno", "Silas", "Rook", "Iva", "Corin", "Teal", "Brannoc", "Sable", "Dax", "Wren", "Orla", "Kade", "Nyx", "Garrow"]
const LAST := ["Kord", "Rusk", "Thane", "Belden", "Krell", "Vey", "Dannet", "Sorn", "Marrow", "Quill", "Hask", "Ferrin", "Gale", "Stroud", "Cask", "Morrow"]
const ALIAS := ["the Ashen", "Red Hand", "the Knife", "Blackwake", "Old Iron", "the Widow", "Slagjaw", "Two Suns", "the Ghost", "Coldfire", "Hollow Eye", "the Tithe", "Rimrot", "Saltblood"]
const WING_NAMES := ["Pike", "Moss", "Brask", "Tully", "Fen", "Corr", "Jessup", "Lark", "Vint", "Odo", "Ketch", "Rilla", "Snide", "Gum"]

func _init(game):
	g = game
	rng.seed = 90210

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.location_entered.connect(_on_enter)
	g.bus.scanned.connect(_on_scanned)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"list": [], "next_id": 1, "new_t": 0.0, "taken": [], "caught": 0, "killed": 0, "wingmen": 0, "tips": 0, "earned": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

## The wanted list, filled up to ROSTER the first time it's read.
func roster() -> Array:
	var s := st()
	if (s.list as Array).is_empty():
		for i in range(ROSTER):
			var o := make()
			if o.is_empty():
				break
			s.list.append(o)
	return s.list

func get_outlaw(id: int) -> Dictionary:
	for o in st().list:
		if int(o.id) == id:
			return o
	return {}

func hunted() -> Array:
	return (st().list as Array).filter(func(o): return o.get("hunted", false))

# --------------------------------------------------------------- territory

## Planets an outlaw of this tier can roam: open planets of charted systems
## and the station planet of jumpable uncharted ones, in systems whose
## mission band holds the tier. Falls back to every reachable planet.
func reachable() -> Array:
	var out: Array = []
	var n := mini(g.S.worlds.size(), g.db.planets.size())
	for si in range(g.db.systems.size()):
		if g.progress.system_open(si):
			if not g.galaxy.reachable(si):
				continue
			for wi in g.galaxy.planets_of(si):
				if int(wi) < n and g.progress.planet_open(int(wi)):
					out.append(int(wi))
		elif g.galaxy.jump_lock(si) == "":
			var wi: int = g.universe.station_planet(si)
			if wi >= 0 and wi < n:
				out.append(wi)
	return out

## They keep to systems close to `from`, where you are by default
## (galaxy.LOCAL).
func territory(tier: int, from := -1) -> Array:
	var local: Dictionary = g.galaxy.local(from)
	var all := reachable().filter(func(w): return local.has(g.db.system_of(int(w))))
	var fits: Array = all.filter(func(w): return g.jobs.band_has(int(w), tier))
	return fits if not fits.is_empty() else all

## Next planet for a roaming outlaw: same system or one lane away if the
## territory allows, anywhere in it otherwise.
func next_planet(o: Dictionary) -> int:
	var here: int = g.db.system_of(int(o.wi))
	# round you while you are near enough to hunt them, else round where they are
	var land := territory(int(o.tier), -1 if g.galaxy.local().has(here) else here)
	if land.is_empty():
		return int(o.wi)
	var near: Array = []
	for w in land:
		if int(w) == int(o.wi):
			continue
		var si: int = g.db.system_of(int(w))
		if si == here or g.db.systems[here].lanes.has(si):
			near.append(int(w))
	var pool: Array = near if not near.is_empty() else land
	return int(pool[rng.randi() % pool.size()])

## Open space beyond a planet's ring, where an outlaw parks.
func park_pos(wi: int) -> Vector2:
	# ring() is geometry only: no need to generate the planet's belt (that
	# filled saves with belts of planets the player never visits)
	var rg: Dictionary = g.rocks.ring(wi)
	return g.mothers.clear_spot(wi, (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + 1100.0 + rng.randf() * 600.0)).round())

# ---------------------------------------------------------------- outlaws

## An alias no outlaw on the wanted list already goes by.
func _alias() -> String:
	var used: Array = st().list.map(func(o): return str(o.get("alias", "")))
	var pool: Array = ALIAS.filter(func(x): return not used.has(x))
	if pool.is_empty():
		pool = ALIAS
	return str(pool[rng.randi() % pool.size()])

func make() -> Dictionary:
	var tier := clampi(Tiers.roll(g.pay.flying_rank(), rng.randf()) + 1, 1, Tiers.COUNT - 1)
	# spread the list: at most two outlaws of a tier
	var same := 0
	for o in st().list:
		if int(o.tier) == tier:
			same += 1
	if same >= 2:
		tier = clampi(tier + (1 if rng.randf() < 0.5 else -1), 1, Tiers.COUNT - 1)
	var land := territory(tier)
	if land.is_empty():
		return {}
	var wi := int(land[rng.randi() % land.size()])
	var hide := _hideout(land)
	var id := int(st().next_id)
	st().next_id = id + 1
	var wings: Array = []
	var pool: Array = WING_NAMES.duplicate()
	for i in range(int(WINGS[tier])):
		wings.append(str(pool.pop_at(rng.randi() % pool.size())))
	var base: float = g.merc.tier_pay(tier, BOUNTY_MIN)
	return {"id": id, "name": "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]],
		"alias": _alias(), "tier": tier, "cls": str(ACE_CLASS[tier]),
		"base": base, "bounty": base, "wi": wi, "p": park_pos(wi), "hide": hide, "hide_known": false,
		"wings": wings, "wing_max": wings.size(), "recruit_t": RECRUIT, "state": "roam",
		"move_t": rng.randf_range(MOVE_EVERY.x, MOVE_EVERY.y), "hp": 1.0, "hunted": false,
		"intel": {"wi": wi, "t": now(), "how": "posted"}, "since": now()}

func title(o: Dictionary) -> String:
	return "%s \"%s\"" % [str(o.name), str(o.alias)]

func planet_name(wi: int) -> String:
	return g.jobs.place(wi) if g.get("jobs") != null else str(g.db.planets[wi].name)

func ago(t: float) -> String:
	var m := int((now() - t) / 60.0)
	return "just now" if m < 1 else ("%d min ago" % m)

## What you know of where they are.
func intel_text(o: Dictionary) -> String:
	var it: Dictionary = o.intel
	var fresh := int(it.wi) == int(o.wi)
	var t := "Last seen at %s, %s" % [planet_name(int(it.wi)), ago(float(it.t))]
	if str(it.get("how", "")) != "":
		t += " (%s)" % str(it.how)
	if not fresh:
		t += ". They have moved on since"
	elif o.state == "hide":
		t += ". Lying low at the hideout"
	return t + "."

func hide_text(o: Dictionary) -> String:
	if o.get("hide_known", false):
		return "Hideout: %s, guarded by point-defence batteries." % planet_name(int(o.hide))
	return "Hideout: unknown. A downed wingman's nav log or a hideout tip will give it away."

func wing_text(o: Dictionary) -> String:
	if (o.wings as Array).is_empty():
		return "Flying alone (recruiting)"
	return "Wingmen: " + ", ".join(o.wings)

func tip_cost(o: Dictionary) -> float:
	return roundf(maxf(TIP_MIN, float(o.bounty) * TIP_SHARE))

func hide_tip_cost(o: Dictionary) -> float:
	return roundf(maxf(TIP_MIN * 2.0, float(o.bounty) * HIDE_TIP_SHARE))

# --------------------------------------------------------------- actions

func take_warrant(id: int) -> bool:
	var o := get_outlaw(id)
	if o.is_empty() or o.hunted:
		return false
	var why := lock_text(o)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	o.hunted = true
	g.bus.emit_event("contract", {"id": "outlaw:%d" % id, "kind": "outlaw", "state": "accepted"})
	if g.get("mlog") != null:
		g.mlog.note("outlaw", "taken")
	if g.get("marks") != null:
		g.marks.track("outlaw:%d" % id)
	g.notify("Warrant taken: %s, ₢%s" % [title(o), g.fmt(float(o.bounty))], Color("#8fe07a"))
	return true

func drop_warrant(id: int):
	var o := get_outlaw(id)
	if o.is_empty() or not o.hunted:
		return
	o.hunted = false
	if g.get("mlog") != null:
		g.mlog.note("outlaw", "abandoned")
	g.notify("Warrant dropped: %s" % title(o), Color("#ffd27a"))

func lock_text(o: Dictionary) -> String:
	return Tiers.ship_lock(int(o.tier), g.pay.flying_rank())

## Buy fresh intel at a station. hideout=true buys the hideout instead.
func buy_tip(id: int, hideout := false) -> bool:
	var o := get_outlaw(id)
	if o.is_empty():
		return false
	if not g.fuel.at_station():
		g.notify("Dock at a station to buy tip-offs", Color("#ff8a4a"))
		return false
	if hideout and o.get("hide_known", false):
		return false
	var cost := hide_tip_cost(o) if hideout else tip_cost(o)
	if float(g.S.credits) < cost:
		g.notify("Need ₢%s for that tip" % g.fmt(cost), Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - cost
	st().tips = int(st().tips) + 1
	if hideout:
		o.hide_known = true
		g.notify("Tip-off: %s hides out at %s" % [title(o), planet_name(int(o.hide))], Color("#ffd27a"))
	else:
		seen(o, "tip-off")
		g.notify("Tip-off: %s is at %s" % [title(o), planet_name(int(o.wi))], Color("#ffd27a"))
	return true

## The wanted list is about where you are: an outlaw now far off, whose
## warrant you never took and whose hideout you don't know, is posted again
## somewhere close.
func _come_near():
	var local: Dictionary = g.galaxy.local()
	for o in st().list:
		if o.get("hunted", false) or o.get("hide_known", false) or o.get("out", false) or local.has(g.db.system_of(int(o.wi))):
			continue
		var land := territory(int(o.tier))
		if land.is_empty():
			return
		o.wi = int(land[rng.randi() % land.size()])
		o.p = park_pos(int(o.wi))
		o.hide = _hideout(land)
		o.state = "roam"
		seen(o, "posted")

## A hideout out in lawless space if the territory has any.
func _hideout(land: Array) -> int:
	var lawless: Array = land.filter(func(w): return g.universe.security_of_planet(int(w)) == "outer")
	var pool: Array = lawless if not lawless.is_empty() else land
	return int(pool[rng.randi() % pool.size()])

## Fresh intel: they are where they are now.
func seen(o: Dictionary, how: String):
	o.intel = {"wi": int(o.wi), "t": now(), "how": how}

func move(o: Dictionary):
	var to := int(o.hide) if o.state == "hide" else next_planet(o)
	o.wi = to
	o.p = park_pos(to)
	o.bounty = roundf(minf(float(o.base) * GROWTH_CAP, float(o.bounty) * (1.0 + GROWTH)))
	if o.hunted and rng.randf() < FREE_TIP:
		seen(o, "informant")
		g.notify("Informant: %s was seen at %s" % [title(o), planet_name(to)], Color("#ffd27a"))

# ----------------------------------------------------------- encounters

func ships_of(wi: int, id: int) -> Array:
	var out: Array = []
	for s in g.S.worlds[wi].get("warships", []):
		if int(s.get("outlaw_id", -1)) == id or int(s.get("wing_of", -1)) == id or int(s.get("guard_of", -1)) == id:
			out.append(s)
	return out

func ace_ship(o: Dictionary) -> Dictionary:
	var wi := int(g.S.current)
	for s in g.S.worlds[wi].get("warships", []):
		if int(s.get("outlaw_id", -1)) == int(o.id):
			return s
	return {}

## The warship they stole and never gave back.
func hull(o: Dictionary) -> String:
	return g.casting.ace(int(o.tier), int(o.id))

func track_range() -> float:
	return g.merc.track_range()

func spawn(o: Dictionary):
	var wi := int(o.wi)
	var tier := int(o.tier)
	var at: Vector2 = o.p
	var a: Dictionary = g.combat.spawn_pirate(wi, str(o.cls), at)
	g.casting.dress(a, hull(o))
	a.aggro = true
	a.outlaw = true
	a.outlaw_id = int(o.id)
	a.home = at
	a.hp = float(a.hp) * float(ACE_HP[tier]) * clampf(float(o.hp), 0.2, 1.0)
	a.max_hp = float(g.combat.max_hp("rust", str(o.cls))) * float(ACE_HP[tier])
	var n: int = (o.wings as Array).size()
	for i in range(n):
		var e: Dictionary = g.combat.spawn_pirate(wi, str(WING_CLS[tier]), at + Vector2.from_angle(TAU * i / maxf(1.0, n)) * 80.0)
		e.aggro = true
		e.outlaw = true
		e.home = at
		e.wing_of = int(o.id)
		e.wing_name = str(o.wings[i])
	if o.state == "hide":
		for i in range(int(GUARDS[tier])):
			var t: Dictionary = g.combat.spawn_pirate(wi, "pdturret", at + Vector2.from_angle(TAU * (i + 0.5) / float(GUARDS[tier])) * 160.0)
			t.aggro = true
			t.outlaw = true
			t.home = t.p
			t.guard_of = int(o.id)
	o.out = true
	g.combat.alert("%s spotted%s" % [title(o), " at the hideout" if o.state == "hide" else ""], Color("#ff6a5a"))

## Take their ships off the board (you left, or they jumped out).
func despawn(o: Dictionary):
	var wi := int(o.wi)
	if wi < g.S.worlds.size():
		for s in ships_of(wi, int(o.id)):
			g.S.worlds[wi].warships.erase(s)
	o.erase("out")

## Hurt and not at the hideout: they jump out and run for it.
func flee(o: Dictionary, a: Dictionary):
	o.hp = clampf(float(a.hp) / maxf(1.0, float(a.get("max_hp", a.hp))), 0.05, 1.0)
	g.S.worlds[int(o.wi)].warships.erase(a)
	for s in ships_of(int(o.wi), int(o.id)):
		s.erase("wing_of")      # the wingmen left behind fight on as plain outlaws
	o.erase("out")
	o.state = "hide"
	o.move_t = HIDE_TIME
	o.wi = int(o.hide)
	o.p = park_pos(int(o.hide))
	if o.get("hide_known", false):
		seen(o, "fled to the hideout")
	g.combat.alert("%s broke off and jumped out%s" % [title(o), ", heading for the hideout" if o.get("hide_known", false) else ""], Color("#ffd27a"))

## Taken alive (pilot.loot via merc.capture): needs a prisoner cell.
func capture(wi: int, s: Dictionary) -> bool:
	var o := get_outlaw(int(s.get("outlaw_id", -1)))
	if o.is_empty() or g.merc.cells() <= 0 or not s.get("disabled", false):
		return false
	g.S.worlds[wi].warships.erase(s)
	g.combat.alert("%s is in your prisoner cell" % title(o), Color("#8fe07a"), false)
	taken(o, true)
	return true

func taken(o: Dictionary, alive: bool):
	var pay: float = float(o.bounty) * (g.merc.CAPTURE_MULT if alive else 1.0) * (1.0 if o.hunted else NO_WARRANT)
	pay = roundf(pay)
	g.earn(pay)
	var s := st()
	s.earned = float(s.earned) + pay
	s[("caught" if alive else "killed")] = int(s.get("caught" if alive else "killed", 0)) + 1
	s.taken.append({"name": title(o), "alive": alive, "pay": pay})
	if (s.taken as Array).size() > 8:
		s.taken.pop_front()
	despawn(o)
	s.list.erase(o)
	s.new_t = rng.randf_range(NEW_EVERY.x, NEW_EVERY.y)
	if o.hunted:
		g.bus.emit_event("contract", {"id": "outlaw:%d" % int(o.id), "kind": "outlaw", "state": "done", "grade": int(o.tier)})
		if g.get("mlog") != null:
			g.mlog.note("outlaw", "done")
	g.notify("%s %s: +₢%s%s" % [title(o), "captured" if alive else "destroyed", g.fmt(pay), "" if o.hunted else " (no warrant: half the bounty)"], Color("#8fe07a"))
	if g.get("people") != null:
		g.people.on_outlaw_taken(o)
	g.legacy.on_outlaw(title(o), int(g.S.current))

## A rival hunter (people.gd) brought them in: off the list, nothing paid,
## and a warrant you held fails.
func claimed(o: Dictionary, by: String):
	var s := st()
	s.taken.append({"name": title(o), "alive": true, "pay": 0.0, "by": by})
	if (s.taken as Array).size() > 8:
		s.taken.pop_front()
	despawn(o)
	s.list.erase(o)
	s.new_t = rng.randf_range(NEW_EVERY.x, NEW_EVERY.y)
	if o.hunted:
		g.bus.emit_event("contract", {"id": "outlaw:%d" % int(o.id), "kind": "outlaw", "state": "failed"})
		if g.get("mlog") != null:
			g.mlog.note("outlaw", "failed")
		g.notify("%s brought in %s first: your warrant is void" % [by, title(o)], Color("#ff8a4a"))

# ------------------------------------------------------------- bus hooks

func _on_destroyed(info: Dictionary):
	var wid := int(info.get("wing_of", -1))
	var oid := int(info.get("outlaw", -1))
	if oid >= 0:
		var o := get_outlaw(oid)
		if not o.is_empty():
			if str(info.get("by", "")) == "you" or o.hunted:
				taken(o, false)
			else:
				# someone else's guns: the outlaw limps off to the hideout
				o.erase("out")
				o.state = "hide"
				o.hp = 0.3
				o.wi = int(o.hide)
				o.p = park_pos(int(o.hide))
				o.move_t = HIDE_TIME
	if wid >= 0:
		var o := get_outlaw(wid)
		if o.is_empty():
			return
		var nm := str(info.get("wing_name", ""))
		if (o.wings as Array).has(nm):
			o.wings.erase(nm)
		elif not (o.wings as Array).is_empty():
			o.wings.pop_back()
		if str(info.get("by", "")) != "you":
			return
		var pay := roundf(float(o.bounty) * WING_SHARE)
		g.earn(pay)
		st().earned = float(st().earned) + pay
		st().wingmen = int(st().wingmen) + 1
		g.notify("Wingman %s down: +₢%s" % [nm if nm != "" else "", g.fmt(pay)], Color("#8fe07a"))
		if not o.get("hide_known", false):
			o.hide_known = true
			g.notify("%s's nav log gives up %s's hideout: %s" % [nm if nm != "" else "The wingman", title(o), planet_name(int(o.hide))], Color("#ffd27a"))

func _on_enter(_info: Dictionary):
	for o in st().list:
		if o.get("out", false) and int(o.wi) != int(g.S.current):
			despawn(o)
	_come_near()
	scan_trails(false)

func _on_scanned(info: Dictionary):
	if str(info.get("by", "")) == "you":
		scan_trails(true)

## Your scanner on hunted outlaws: their system names the planet; a
## long-range scanner hears of them one lane away.
func scan_trails(loud: bool):
	var here: int = g.db.system_of(int(g.S.current))
	var scan := float(g.db.hull(int(g.S.hull_id)).get("scan", 1.0))
	for o in hunted():
		var si: int = g.db.system_of(int(o.wi))
		var fresh := int(o.intel.wi) == int(o.wi) and now() - float(o.intel.t) < 30.0
		if fresh:
			continue
		if si == here:
			seen(o, "drive trail")
			g.notify("Scanner: %s's drive trail leads to %s" % [title(o), planet_name(int(o.wi))], Color("#ffd27a"))
		elif (scan >= LONG_SCAN or loud) and g.db.systems[here].lanes.has(si):
			seen(o, "long-range scan")
			g.notify("Long-range scan: %s is one jump away, at %s" % [title(o), planet_name(int(o.wi))], Color("#ffd27a"))

# --------------------------------------------------------------------- step

func step(dt: float):
	var s := st()
	var wi := int(g.S.current)
	for o in roster().duplicate():
		if int(o.wi) != wi:
			continue
		if not o.get("out", false):
			if (g.S.player as Vector2).distance_to(o.p) < track_range():
				spawn(o)
			continue
		var a := ace_ship(o)
		if a.is_empty():
			# gone without a kill event (captured, or cleared by a test)
			if get_outlaw(int(o.id)).is_empty():
				continue
			o.erase("out")
			continue
		if o.state != "hide" and not a.get("disabled", false) and (g.sboss.away(a) if a.has("bf") else float(a.hp) < float(a.get("max_hp", a.hp)) * FLEE_AT):
			flee(o, a)
	tick += dt
	if tick < 1.0:
		return
	var d1 := tick
	tick = 0.0
	for o in s.list:
		o.hp = minf(1.0, float(o.hp) + REPAIR * d1 / 60.0)
		if (o.wings as Array).size() < int(o.wing_max):
			o.recruit_t = float(o.recruit_t) - d1
			if float(o.recruit_t) <= 0.0:
				o.recruit_t = RECRUIT
				var pool: Array = WING_NAMES.filter(func(n): return not (o.wings as Array).has(n))
				o.wings.append(str(pool[rng.randi() % pool.size()]))
		if o.get("out", false):
			continue      # in a fight with you: they stay put
		o.move_t = float(o.move_t) - d1
		if float(o.move_t) <= 0.0:
			if o.state == "hide":
				o.state = "roam"
			o.move_t = rng.randf_range(MOVE_EVERY.x, MOVE_EVERY.y)
			move(o)
			if o.hunted and g.db.system_of(int(o.wi)) == g.db.system_of(wi):
				scan_trails(false)
	if (s.list as Array).size() < ROSTER:
		s.new_t = float(s.new_t) - d1
		if float(s.new_t) <= 0.0:
			s.new_t = rng.randf_range(NEW_EVERY.x, NEW_EVERY.y)
			var o := make()
			if not o.is_empty():
				s.list.append(o)
				g.notify("New on the wanted list: %s, ₢%s" % [title(o), g.fmt(float(o.bounty))], Color("#ffd27a"))

# ---------------------------------------------------------------------- UI

func hud_text() -> String:
	var wi := int(g.S.current)
	for o in hunted():
		if int(o.wi) != wi:
			continue
		var a := ace_ship(o)
		var at: Vector2 = a.p if not a.is_empty() else o.p
		var d: float = (g.S.player as Vector2).distance_to(at)
		if d <= track_range() or not a.is_empty():
			return "WANTED %s TRACKED %d m%s" % [str(o.name).to_upper(), int(d / 10.0), "  DISABLED" if a.get("disabled", false) else ""]
		if int(o.intel.wi) == wi:
			return "WANTED %s: somewhere off the ring, search the rim" % str(o.name).to_upper()
	return ""

## Contracts app entries (app_contracts.gd builds them with its own _e).
func entries(app) -> Array:
	var out: Array = []
	for o in roster():
		var oo: Dictionary = o
		var id := int(oo.id)
		var e: Dictionary = app._e("outlaw:%d" % id, "combat", "Wanted: " + title(oo), "₢" + g.fmt(float(oo.bounty)), "Concord warrant · named outlaw", bool(oo.hunted))
		e.tier = int(oo.tier)
		e.log = "outlaw"
		e.src = oo
		e.desc = "%s flies a %s. %s. %s %s Bounty grows the longer they stay free. Destroy them, or disable them and take them aboard a ship with a prisoner cell for %d%% more. Without a warrant you get half." % [
			title(oo), "stolen " + g.casting.hull_name(hull(oo)), wing_text(oo), intel_text(oo), hide_text(oo), roundi((g.merc.CAPTURE_MULT - 1.0) * 100.0)]
		e.where = intel_text(oo)
		if oo.hunted:
			var iw := int(oo.intel.wi)
			e.route = func(): app._route(iw, oo.p if iw == int(oo.wi) else null)
			e.abandon = func(): drop_warrant(id)
			var dock := "" if g.fuel.at_station() else " (dock at a station)"
			e.extra = [["TIP-OFF  ₢%s" % g.fmt(tip_cost(oo)), func(): buy_tip(id), "Buy where they are right now" + dock]]
			if not oo.get("hide_known", false):
				e.extra.append(["HIDEOUT TIP  ₢%s" % g.fmt(hide_tip_cost(oo)), func(): buy_tip(id, true), "Buy the location of their hideout" + dock])
			elif int(oo.hide) != iw:
				var hw := int(oo.hide)
				e.extra.append(["HIDEOUT", func(): app._route(hw, null), "Route to the hideout"])
		else:
			var why := lock_text(oo)
			if why != "":
				e.lock = why
			else:
				e.accept = func(): take_warrant(id)
		out.append(e)
	return out

## Map marks for hunted outlaws: [key, title, colour, planet, pos, label].
func marks() -> Array:
	var out: Array = []
	for o in hunted():
		var iw := int(o.intel.wi)
		var p = null
		if iw == int(o.wi):
			var a: Dictionary = ace_ship(o) if iw == int(g.S.current) else {}
			p = a.p if not a.is_empty() else o.p
		out.append(["outlaw:%d" % int(o.id), "Wanted: " + title(o), Color("#ff5a3c"), iw, p, "WANTED: " + str(o.name).to_upper()])
	return out

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Wanted list", "Outlaws destroyed %d  //  taken alive %d  //  wingmen downed %d  //  tip-offs bought %d  //  earned ₢%s" % [int(s.killed), int(s.caught), int(s.wingmen), int(s.tips), g.fmt(float(s.earned))]]
	for o in hunted():
		out.append("Warrant: %s, ₢%s. %s" % [title(o), g.fmt(float(o.bounty)), intel_text(o)])
	return out
