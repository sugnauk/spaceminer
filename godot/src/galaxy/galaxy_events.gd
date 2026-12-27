extends RefCounted
## Galaxy events (v0.80): the galaxy sim's battles as timed events you can
## join, like a Vharr incursion or a Clan offensive.
##
## When the sim (galaxy_sim.gd) starts a battle for a system you know within
## MAX_JUMPS of you, it becomes an event: an alert, a banner and an entry in
## the Contracts app with a timer. While an event runs, the battle is slowed
## to PACE, so it lasts minutes instead of seconds and can still be swung.
## When the galaxy goes quiet for QUIET seconds, a faction launches an
## incursion of its own on a system near you (still a sim battle, so it can
## really change hands).
##
## Joining: both sides post a Join offer (Contracts app and boards), from the
## moment a fleet is on its way (the battle call: pledge(), kept in S.gevents
## .calls until the fleet arrives), or fly in and hail a side. A battle you
## have joined waits for you at HOLD_PACE. At the battle line off the station
## it is fought out by g.battle (fleet_battle.gd) and its result goes back to
## the sim. Every enemy you finish off pays EVENT_MULT times a normal combat
## bond. If your side wins, you get a victory bonus and standing with the
## side you helped.
## State: S.gevents (store).

const Tiers := preload("res://src/careers/tiers.gd")

var g
var store_key := "gevents"
var rng := RandomNumberGenerator.new()
var tick := 0.0

const MAX_JUMPS := 4
const MAX_LIVE := 2
const EVENT_TIME := 540.0         # seconds an event runs at most
const PACE := 0.1                 # battle speed while an event runs
const QUIET := 720.0              # seconds without an event before an incursion
const CALL_T := 240.0             # seconds from an incursion's battle call to its arrival
const INCURSION_EDGE := 1.15      # incursion strength over the defenders
const EVENT_MULT := 1.75          # combat bonds in an event
const ASSIST_SHARE := 0.4         # of a bond, for a ship your line finished
const HOLD_PACE := 0.02            # and while a side waits for you to arrive
const HOLD_T := 900.0             # seconds a joined battle waits
const KIND := {"vharr": "Vharr incursion", "rust": "Clan offensive", "concord": "Concord offensive"}
const COL := Color("#ffb35a")

func _init(game):
	g = game
	rng.seed = 4242

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"list": [], "next_id": 1, "quiet": QUIET * 0.5, "seen": {}, "calls": {}, "joined": 0, "kills": 0, "bonds": 0.0, "wins": 0, "bonus": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func gs() -> Dictionary:
	return g.galaxy.state()

func live() -> Array:
	return (st().list as Array).filter(func(e): return not e.get("done", false))

func get_event(id: int) -> Dictionary:
	for e in st().list:
		if int(e.id) == id:
			return e
	return {}

func event_at(wi: int) -> Dictionary:
	for e in live():
		if int(e.wi) == wi:
			return e
	return {}

func name_of(e: Dictionary) -> String:
	if e.has("last"):
		return g.wfinale.title(e)
	if e.has("story"):
		return g.finale.title(e)
	return "%s at %s" % [str(KIND.get(str(e.att), "Battle")), str(g.db.systems[int(e.si)].name)]

func fac_short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

## A battle's side in words: a story's renegade fleet isn't its old faction's.
func side_name(e: Dictionary, f: String) -> String:
	if e.has("story") and f == str(e.foe):
		var nm: String = g.finale.foe_name(str(e.story))
		if nm != "":
			return nm
	return fac_short(f)

func left(e: Dictionary) -> float:
	return maxf(0.0, float(e.until) - now())

func clock(e: Dictionary) -> String:
	var s := int(left(e))
	return "%d:%02d" % [s / 60, s % 60]

# --------------------------------------------------------------- detection

func player_si() -> int:
	return g.db.system_of(int(g.S.current))

func near(si: int) -> bool:
	var here := player_si()
	if si == here:
		return true
	var r = g.galaxy.route(here, si, false)
	return typeof(r) == TYPE_ARRAY and r.size() > 1 and r.size() - 1 <= MAX_JUMPS

## Which side you fight: the Vharr if they're in it, else the side you
## stand worse with (the attacker on a tie).
func foe_side(att: String, def: String) -> String:
	if att == "vharr" or def == "vharr":
		return "vharr"
	return def if g.factions.standing(def) < g.factions.standing(att) else att

## The planet the battle is fought over: the system's station planet.
func battle_planet(si: int) -> int:
	var wi: int = g.universe.station_planet(si)
	if wi < 0:
		var ps: Array = g.galaxy.planets_of(si)
		wi = int(ps[0]) if not ps.is_empty() else -1
	return wi if wi < g.S.worlds.size() else -1

## Would this faction have you in its line?
func can_join(side: String) -> bool:
	return g.cjobs.poster_ok(side)

func pace(e: Dictionary) -> float:
	return HOLD_PACE if e.joined and not e.get("out", false) else PACE

## Turn a sim battle into an event.
func open(si: int) -> Dictionary:
	var c: Dictionary = gs().contested.get(str(si), {})
	if c.is_empty():
		return {}
	var wi := battle_planet(si)
	if wi < 0:
		return {}
	var att := str(c.att)
	var def := str(c.def)
	var foe := foe_side(att, def)
	var p: Vector2 = g.battle.field_pos(wi)
	var id := int(st().next_id)
	st().next_id = id + 1
	var tier: int = g.universe.fit_tier(clampi(Tiers.for_rank(g.pay.flying_rank()) + 1, 1, Tiers.COUNT - 1), si)
	var e := {"id": id, "si": si, "wi": wi, "p": p, "att": att, "def": def, "foe": foe, "ally": def if foe == att else att,
		"tier": tier, "until": now() + EVENT_TIME, "start": now(), "kills": 0, "bonds": 0.0, "joined": false}
	g.bfields.give(e)
	c.pace = PACE
	c.ev = id
	st().list.append(e)
	st().quiet = QUIET
	alert(e)
	# you answered this one's battle call
	var cid := str(int(c.get("cid", -1)))
	if calls().has(cid):
		join(id, str(calls()[cid]))
		calls().erase(cid)
	return e

## The war arc (factions/endgame.gd): a Vharr wave against one of your own
## planets as a fleet battle, the Concord line beside you. No siege in the
## sim stands behind it, so it waits for you and its strengths live on it.
## A story's finale (story_finale.gd) opens the same way, with its own sides.
func open_arc(wi: int, str_v: float, str_c: float, att := "vharr", def := "concord") -> Dictionary:
	var id := int(st().next_id)
	st().next_id = id + 1
	var si: int = g.db.system_of(wi)
	var e := {"id": id, "si": si, "wi": wi, "p": Vector2.ZERO, "att": att, "def": def, "foe": att, "ally": def,
		"tier": clampi(Tiers.for_rank(g.pay.flying_rank()) + 1, 1, Tiers.COUNT - 1), "until": now() + EVENT_TIME, "start": now(), "kills": 0, "bonds": 0.0,
		"joined": true, "arc": {att: str_v, def: str_c}}
	g.bfields.give(e)
	e.p = e.spot
	st().list.append(e)
	return e

func calls() -> Dictionary:
	if not st().get("calls") is Dictionary:
		st().calls = {}
	return st().calls

## Answer a battle call before the fleet arrives: `side` is who you will
## fight for ("" takes it back).
func pledge(cid: int, side: String):
	if side == "":
		calls().erase(str(cid))
		return
	calls()[str(cid)] = side
	var e: Dictionary = g.conflicts.get_event(cid)
	if not e.is_empty():
		g.notify("You will fight for the %s at %s. The fleet arrives in %s" % [fac_short(side), g.conflicts.sname(int(e.si)), g.conflicts.clock(maxf(0.0, float(e.at) - g.conflicts.now()))], COL)

## Sieges on their way that you could take part in.
func coming() -> Array:
	return g.conflicts.active().filter(func(e): return str(e.kind) in ["siege", "liberation"] and str(e.phase) == "warn" \
		and battle_planet(int(e.si)) >= 0 and (calls().has(str(int(e.id))) or g.conflicts.relevant(e)))

func alert(e: Dictionary):
	var t := "%s: %s vs %s. Combat bonds pay %sx" % [name_of(e), side_name(e, str(e.att)), side_name(e, str(e.def)), str(EVENT_MULT)]
	g.notify("⚠ Galaxy event: " + t, COL)
	if g.get("progress") != null and not g.smoke:
		g.progress.show_banner(name_of(e).to_upper(), "Galaxy event · %s left" % clock(e), COL, 5)

func _seen_key(k: String, c: Dictionary) -> String:
	return "%s:%s:%s:%s" % [k, str(c.get("from", -1)), str(c.att), str(int(c.get("cid", -1)))]

## Pick up new sim battles near you.
func scan():
	var s := st()
	# a battle you answered the call for always comes up
	for k in gs().contested.keys():
		var pc: Dictionary = gs().contested[k]
		if not pc.has("ev") and calls().has(str(int(pc.get("cid", -1)))):
			s.seen[_seen_key(k, pc)] = true
			open(int(k))
	for cid in calls().keys():
		var ce: Dictionary = g.conflicts.get_event(int(cid))
		if ce.is_empty() or str(ce.phase) == "over":
			calls().erase(cid)
	if live().filter(func(e): return not e.has("arc")).size() >= MAX_LIVE:
		return
	for k in gs().contested.keys():
		var c: Dictionary = gs().contested[k]
		if c.has("ev") or s.seen.has(_seen_key(k, c)):
			continue
		var si := int(k)
		if g.galaxy.known(si) < 1 or not near(si):
			continue
		s.seen[_seen_key(k, c)] = true
		if not open(si).is_empty() and live().size() >= MAX_LIVE:
			return

## The galaxy has been quiet: a faction launches an incursion near you.
## A real fleet in the sim, CALL_T away, so it comes with a battle call; at
## a protected home it is a border clash (conflicts.gd _track_fleets).
func incursion() -> Dictionary:
	var s := gs()
	var here := player_si()
	var picks: Array = []
	for k in s.owner:
		var si := int(k)
		var o := str(s.owner[k])
		if o == "" or o == "player" or s.contested.has(k) or g.db.is_home(si) or s.fleets.any(func(f): return int(f.to) == si):
			continue
		if g.galaxy.known(si) < 1 or not near(si):
			continue
		# the Vharr raid anyone; the Concord and the Clans only go for the Vharr
		var att := "vharr"
		if o == "vharr":
			att = "rust" if rng.randf() < 0.4 else "concord"
		# 9.3: only sides at war (or rivals) attack each other
		if not (g.gsim.at_war(att, o) or g.gsim.rivals(att, o)):
			continue
		picks.append([si, att, o, absi(si - here)])
	if picks.is_empty():
		# nobody here is at war: pirates out of Gallows Rock fill the quiet
		if g.get("conflicts") != null and not g.conflicts._has(g.conflicts.PIRATES, "raid"):
			g.conflicts.plan_pirates(rng)
		return {}
	var pk: Array = picks[rng.randi() % picks.size()]
	var si: int = pk[0]
	var def_s := maxf(10.0, float(s.strength.get(str(si), 0.0)))
	s.strength[str(si)] = def_s
	var fl := {"fac": str(pk[1]), "from": si, "to": si, "strength": def_s * INCURSION_EDGE, "eta": CALL_T, "total": CALL_T, "call": true}
	s.fleets.append(fl)
	return fl

# ------------------------------------------------------------------ joining

## Take a side (the default is the one foe_side() leaves you with). You can
## change your mind until you have a kill.
func join(id: int, side := "") -> bool:
	var e := get_event(id)
	if e.is_empty() or e.get("done", false):
		return false
	if side == "" or not side in [str(e.att), str(e.def)]:
		side = str(e.ally)
	if e.joined and (side == str(e.ally) or int(e.kills) > 0):
		return false
	if not e.joined:
		st().joined = int(st().joined) + 1
	e.joined = true
	e.ally = side
	e.foe = str(e.def) if side == str(e.att) else str(e.att)
	hold(e)
	g.battle.flag(e)
	if g.get("marks") != null:
		g.marks.track("event:%d" % id)
	g.notify("Joined: %s, for the %s. Fly to %s and fight the %s" % [name_of(e), fac_short(side), str(g.db.planets[int(e.wi)].name), side_name(e, str(e.foe))], COL)
	return true

func leave(id: int):
	var e := get_event(id)
	if not e.is_empty():
		e.joined = false
		hold(e)
		g.battle.flag(e)

## A battle you joined goes slowly until you get there.
func hold(e: Dictionary):
	if e.has("arc"):
		return
	if e.joined:
		e.until = maxf(float(e.until), now() + HOLD_T)
	if not g.battle.live(e):
		g.battle.freeze(e, false)

func clear_ships(e: Dictionary):
	var wi := int(e.wi)
	if wi >= g.S.worlds.size():
		return
	for s in g.S.worlds[wi].get("warships", []).duplicate():
		if int(s.get("ev", -1)) == int(e.id):
			g.S.worlds[wi].warships.erase(s)

## The event ends: the battle resolved (`win`: the side that won it on the
## field), or time ran out.
func close(e: Dictionary, win := ""):
	var share: float = g.battle.bonus_share(e)
	g.battle.pause(e)
	g.msiege.on_close(e, win)
	e.done = true
	if e.has("bt") and not e.has("arc"):
		g.bfields.moved_on(int(e.si))
	var k := str(e.si)
	var c: Dictionary = gs().contested.get(k, {})
	if not c.is_empty() and int(c.get("ev", -1)) == int(e.id):
		c.erase("pace")
		c.erase("ev")
	clear_ships(e)
	var owner := str(gs().owner.get(k, ""))
	var held: bool
	if str(e.foe) == str(e.att):
		held = owner != str(e.att) and (c.is_empty() or float(c.get("s", 0.0)) < float(gs().strength.get(k, 0.0)))
	else:
		held = owner == str(e.ally) or (not c.is_empty() and float(c.get("s", 0.0)) > float(gs().strength.get(k, 0.0)))
	if win != "":
		held = win == str(e.ally)
	e.won = held
	var helped := int(e.kills) + int(e.get("assists", 0)) + int(e.get("goals", 0))
	if helped <= 0:
		if e.joined:
			g.notify("%s is over" % name_of(e), COL)
		return
	g.legacy.on_battle(e, win)
	if win != "":
		g.audio.score.sting("victory" if held else "defeat")
	if held:
		var bonus: float = roundf(g.merc.tier_pay(int(e.tier), minf(8.0, 3.0 + 0.5 * float(e.kills) + 0.2 * float(e.get("assists", 0)))) * share * g.wranks.bonus_mult(str(e.ally)))
		if bonus > 0.0:
			g.earn(bonus)
		st().wins = int(st().wins) + 1
		st().bonus = float(st().bonus) + bonus
		e.bonus = bonus
		g.factions.change(str(e.ally), 4.0, "helped in " + name_of(e))
		if win != "" and e.has("story") and g.finale.foe_name(str(e.story)) != "":
			if g.get("influence") != null:
				g.influence.push(str(e.ally), "", int(e.si), int(e.tier), "Fleet battle")     # renegades: no faction to hurt
		elif win != "":
			g.factions.change(str(e.foe), -3.0, "fought them in " + name_of(e))
			# a battle counts for more than one job, under the same taper
			if g.get("influence") != null:
				for i in range(2 if int(e.kills) >= 4 else 1):
					g.influence.push(str(e.ally), str(e.foe), int(e.si), int(e.tier), "Fleet battle")
		var cut := "" if share >= 1.0 else (" (%d%%, for the ships you lost)" % int(round(share * 100.0)))
		g.notify("%s: your side won. " % name_of(e) + (("Victory bonus +₢%s%s" % [g.fmt(bonus), cut]) if bonus > 0.0 else "You were out before the end: no victory bonus, but your ₢%s stays banked" % g.fmt(float(e.bonds))), Color("#8fe07a"))
	else:
		g.notify("%s: your side lost. You keep your combat bonds" % name_of(e), Color("#ff8a4a"))
	if win != "":
		g.wranks.on_battle(str(e.ally), held)
	var flag := str(e.get("flag", ""))
	if win != "" and (int(e.kills) >= 4 or flag != "") and g.get("news") != null:
		var did := "" if flag == "" else (" and bombed the reactor of their titan" if flag == "titan" else " and helped destroy %s" % str(e.get("giant", "their mothership")) if flag == "giant" else " and struck the blow that finished their flagship" if flag == "blow" else " and helped bring down their flagship")
		g.news.report("you", "Battle of %s: the %s beat the %s. You brought down %d ship%s for the %s%s" % [g.battle.place(e), side_name(e, win), side_name(e, g.battle.other(e, win)), int(e.kills), "" if int(e.kills) == 1 else "s", fac_short(str(e.ally)), did],
			[int(e.si)], {"hist": true, "mine": true})

# ------------------------------------------------------------- bus hooks

func _on_destroyed(info: Dictionary):
	var id := int(info.get("ev", -1))
	if id < 0:
		return
	var e := get_event(id)
	if e.is_empty() or e.get("done", false):
		return
	var side := str(info.get("side", info.get("who", "")))
	var goal := str(info.get("goal", ""))
	var yours: bool = str(info.get("by", "")) == "you"
	if goal in g.titans.PARTS:
		if g.battle.live(e):
			g.titans.on_down(e, side, goal, yours, bool(info.get("assist", false)), info.p)
		return
	if goal in g.msiege.PARTS:
		if g.battle.live(e):
			g.msiege.on_down(e, side, goal, yours, bool(info.get("assist", false)), info.p)
		return
	if goal != "":
		g.bgoals.on_down(e, side, goal, yours, bool(info.get("assist", false)))
		if goal == "pylon":
			return             # a generator, not a ship of the line
	if info.get("cmdr", false) and g.battle.live(e):
		g.bgoals.on_flagship(e, side, yours, bool(info.get("assist", false)))
	if g.battle.live(e):
		g.battle.on_down(e, side, str(info.get("cls", "")), bool(info.get("cmdr", false)))
	if yours:
		credit(e, side, str(info.get("cls", "")))
	elif info.get("assist", false):
		assist(e, side, str(info.get("cls", "")))

func bond(cls: String) -> float:
	return roundf(float(g.merc.BOND.get(str(g.combat.SIZE.get(cls, "small")), 300.0)) * g.pay.found_mult() * EVENT_MULT)

## Pay for an objective (battle_goals.gd): yours at once, like a bond.
func bank(e: Dictionary, pay: float, text: String):
	g.earn(pay)
	e.bonds = float(e.bonds) + pay
	st().bonds = float(st().bonds) + pay
	g.notify("%s: +₢%s" % [text, g.fmt(pay)], COL)

## A ship of `side` you hurt badly and your line finished: part of its bond.
func assist(e: Dictionary, side: String, cls: String):
	if not e.joined or side != str(e.foe):
		return
	var pay := roundf(bond(cls) * ASSIST_SHARE * g.wranks.pay_mult(str(e.ally)))
	g.wranks.add(str(e.ally), g.battle.weight(cls) * g.wranks.ASSIST_K)
	g.earn(pay)
	e.assists = int(e.get("assists", 0)) + 1
	e.bonds = float(e.bonds) + pay
	st().bonds = float(st().bonds) + pay
	g.notify("Assist: +₢%s" % g.fmt(pay), COL)

## A ship of `side` you finished off: your bond, and a side if you had none.
func credit(e: Dictionary, side: String, cls: String):
	if not e.joined:
		join(int(e.id), g.battle.other(e, side))
	if side != str(e.foe):
		return
	var pay := roundf(bond(cls) * g.wranks.pay_mult(str(e.ally)))
	g.wranks.add(str(e.ally), g.battle.weight(cls))
	g.earn(pay)
	e.kills = int(e.kills) + 1
	e.bonds = float(e.bonds) + pay
	st().kills = int(st().kills) + 1
	st().bonds = float(st().bonds) + pay
	g.notify("Event bond: +₢%s" % g.fmt(pay), COL)
	# towards who wins the system (plan step 5)
	if g.get("influence") != null:
		g.influence.touch(int(e.si), str(e.ally), "" if e.has("story") and g.finale.foe_name(str(e.story)) != "" else str(e.foe), "kills in " + name_of(e))

# --------------------------------------------------------------------- step

func step(dt: float):
	var wi := int(g.S.current)
	var here := event_at(wi)
	if not here.is_empty():
		g.battle.step(here, dt)
	g.bfields.step(here, dt)
	tick += dt
	if tick < 1.0:
		return
	var d1 := tick
	tick = 0.0
	var s := st()
	for e in live():
		if int(e.wi) != wi:
			g.battle.pause(e)       # you left it to the sim
		if e.has("arc") or g.battle.live(e):
			e.until = now() + EVENT_TIME
			if e.has("arc"):
				if e.get("boarded", false) and e.has("last") and int(e.wi) != wi:
					g.wfinale.wrap_up(e)          # won, and you flew off before the end
					close(e, str(e.ally))
				continue
		var c: Dictionary = gs().contested.get(str(e.si), {})
		if c.is_empty() or int(c.get("ev", -1)) != int(e.id) or left(e) <= 0.0:
			close(e)
	# finished events drop off the list after a while
	s.list = (s.list as Array).filter(func(e): return not e.get("done", false) or now() - float(e.until) < 120.0)
	if (s.seen as Dictionary).size() > 64:
		s.seen = {}
	scan()
	if live().is_empty() and calls().is_empty() and coming().is_empty():
		s.quiet = float(s.quiet) - d1
		if float(s.quiet) <= 0.0:
			s.quiet = QUIET
			if g.pay.flying_rank() >= 1:
				incursion()

# ---------------------------------------------------------------------- UI

func hud_text() -> String:
	if not g.battle.front().is_empty():
		return ""            # the front bar says it all
	var here := event_at(int(g.S.current))
	if not here.is_empty():
		return "EVENT %s  %s left  ·  %d kills  ·  ₢%s in bonds" % [str(KIND.get(str(here.att), "BATTLE")).to_upper(), clock(here), int(here.kills), g.fmt(float(here.bonds))]
	for e in live():
		if e.joined:
			return "EVENT %s: %s left" % [name_of(e).to_upper(), clock(e)]
	return ""

func entries(app) -> Array:
	var out: Array = []
	for c in coming():
		var ce: Dictionary = c
		var cid := int(ce.id)
		var mine := str(calls().get(str(cid), ""))
		var wi := battle_planet(int(ce.si))
		for side in ([mine] if mine != "" else [str(ce.vs), str(ce.by)]):
			var sd := str(side)
			if mine == "" and not can_join(sd):
				continue
			var foe := str(ce.by) if sd == str(ce.vs) else str(ce.vs)
			var en: Dictionary = app._e("call:%d:%s" % [cid, sd], "combat", "Join the battle of %s for the %s" % [g.conflicts.sname(int(ce.si)), fac_short(sd)],
				"%sx bonds + victory bonus" % str(EVENT_MULT), "Battle call · fleet arrives in %s" % g.conflicts.clock(maxf(0.0, float(ce.at) - g.conflicts.now())), mine != "")
			_battle_entry(en, wi, sd, foe)
			en.desc = "%s Fight in the %s line. Every ship you finish off pays %sx a combat bond, and the side that wins the battle wins the system." % [str(ce.why), fac_short(sd), str(EVENT_MULT)]
			en.route = func(): app._route(wi, g.battle.field_pos(wi))
			if mine != "":
				en.abandon = func(): pledge(cid, "")
			else:
				en.accept = func(): pledge(cid, sd)
			out.append(en)
	for e in live():
		var ee: Dictionary = e
		var id := int(ee.id)
		for side in ([str(ee.ally)] if ee.joined else [str(ee.ally), str(ee.foe)]):
			var sd := str(side)
			if not ee.joined and sd != str(ee.ally) and not can_join(sd):
				continue
			var foe: String = g.battle.other(ee, sd)
			var en: Dictionary = app._e(("event:%d" % id) if ee.joined else "event:%d:%s" % [id, sd], "combat",
				name_of(ee) if ee.joined else "%s: join the %s" % [name_of(ee), side_name(ee, sd)], "%sx bonds + victory bonus" % str(EVENT_MULT),
				"Fleet battle · %s" % ("waiting for you" if ee.has("arc") else clock(ee) + " left"), bool(ee.joined))
			en.tier = int(ee.tier)
			_battle_entry(en, int(ee.wi), sd, foe, ee)
			en.desc = "The %s are attacking the %s at %s, fleet against fleet. You fight in the %s line. Every ship you finish off pays %sx a combat bond and weakens the %s; break them for a victory bonus and standing with the %s. %d kills so far." % [
				side_name(ee, str(ee.att)), side_name(ee, str(ee.def)), g.battle.place(ee), side_name(ee, sd), str(EVENT_MULT), side_name(ee, foe), side_name(ee, sd), int(ee.kills)] + g.msiege.note(ee)
			var w := int(ee.wi)
			en.route = func(): app._route(w, ee.p)
			if ee.joined:
				if not ee.has("arc"):
					en.abandon = func(): leave(id)
			else:
				en.accept = func(): join(id, sd)
			out.append(en)
	return out

func _battle_entry(en: Dictionary, wi: int, side: String, foe: String, e := {}):
	en.log = "event"
	en.where = "%s, at the battle line out in %s" % [g.jobs.place(wi), g.bfields.title(e) if e.has("land") else g.bfields.title_at(wi, e.has("story"))]
	en.fac = side
	en.jumps = g.jobs.jumps(int(g.S.current), wi)
	en.sway = "Helps %s · Hurts %s" % [fac_short(side), fac_short(foe)]
	if g.wranks.rank(side) > 0:
		en.sway += "  ·  You are %s: +%d%% pay" % [g.wranks.name_of(side), int(round((g.wranks.pay_mult(side) - 1.0) * 100.0))]

func marks() -> Array:
	var out: Array = []
	for e in live():
		if e.joined:
			out.append(["event:%d" % int(e.id), name_of(e), COL, int(e.wi), e.p, str(KIND.get(str(e.att), "BATTLE")).to_upper()])
	for c in coming():
		if calls().has(str(int(c.id))):
			var wi := battle_planet(int(c.si))
			out.append(["call:%d:%s" % [int(c.id), str(calls()[str(int(c.id))])], "Battle of " + g.conflicts.sname(int(c.si)), COL, wi, g.battle.field_pos(wi), "BATTLE LINE"])
	return out

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Galaxy events", "Events joined %d  //  kills %d  //  bonds ₢%s  //  held %d (bonuses ₢%s)" % [int(s.joined), int(s.kills), g.fmt(float(s.bonds)), int(s.wins), g.fmt(float(s.bonus))]]
	for e in live():
		out.append("%s: %s left%s" % [name_of(e), clock(e), " (joined)" if e.joined else ""])
	return out
