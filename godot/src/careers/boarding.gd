extends RefCounted
## Boarding disabled ships on foot (v0.48).
##
## A cargo ship you disable in space (an interdicted hauler, mining team or
## bandit runner, a convoy trader) can now be boarded, not only cracked open.
## Fly alongside it, slow, with no hostiles close, and the comms card asks:
##
##  * Board (comms_yes): your ship docks at its airlock and you go aboard on
##    foot (the derelict scene in ship mode, src/stations/derelict.gd). The
##    interior is that hull's own walkable floorplan (v0.58,
##    src/stations/ship_layout.gd), the same deck you walk on your own ship
##    of that model: bridge, quarters, hold, and on capitals the shuttle bay
##    and engine room. You come in by the stern hatch. v0.172 (missions play
##    item 6, src/stations/site_breach.gd): the deck follows the hull's own
##    outline, and the crew seal every bulkhead with a pressure door, so you
##    take the ship deck by deck: cut through, or vent the section beyond to
##    space. The hold carries the ship's real load as cargo stacks for your
##    loader robots, and the captain holds the bridge. Beat the captain down
##    and they surrender: an outlaw captain can go in your prisoner cell for
##    the bounty (killed, half of it), a lawful one is left aboard. Some
##    outlaw captains arm the self-destruct instead: undock with it counting
##    and the ship is lost.
##  * Crack the hold (comms_no): the quick v0.43 route. The hold breaks open
##    and its load floats free as crates for your loader drones, and the hull
##    is stripped and scuttled (pilot.loot).
##
## Crimestat: boarding a lawful ship is piracy (once per ship, whichever
## route), and killing a lawful captain who has surrendered is murder.
## Pirates and bandit runners are fair game; a Clan ship only when it is
## out for you.
##
## Leave by the airlock and the ship keeps what you didn't take: its
## remaining load, the crew still standing and the captain. Board again, or
## crack what's left. Raid contracts count it too: a heist counts the units
## your robots stow, and a runner's captain is worth a bounty on top.

var g
var store_key := "boarding"

const DOCK_R := 90.0             # fly this close to the disabled hull
const MAX_SPEED := 120.0         # and this slow
const ShipLayout := preload("res://src/stations/ship_layout.gd")
## v0.58: the interior is the hull's own floorplan (ship_layout.gd). A deck
## shorter than this is a cockpit and a hatch: crack those instead.
const MIN_DECK := 9
## The hull a combat ship flies when it carries no traffic model of its own.
const CLASS_MODEL := {"fighter": "vx_ship_kestrel", "interceptor": "vx_ship_talon", "gunship": "vx_ship_halberd", "corvette": "vx_ship_packhorse",
	"frigate": "vx_ship_tender", "destroyer": "vx_ship_harrow", "cruiser": "vx_ship_leviathan", "battleship": "vx_ship_paragon",
	"carrier": "vx_ship_monarch", "dreadnought": "vx_ship_worldbreaker"}
## Faction traffic models (not player hulls): their size class and role.
const CREW_STYLE := preload("res://src/factions/faction_style.gd")
const FACTION_CLS := {"hauler": "M", "raider": "M", "fighter": "S", "interceptor": "S",
	"outrider": "S", "exciseman": "S", "gaff": "S", "flenser": "S", "grapnel": "M", "marlinspike": "M",
	"bailiff": "M", "truncheon": "M", "headsman": "M", "magistrate": "L", "undertow": "L", "gallowglass": "M",
	"sliver": "S", "shrike": "M", "mantle": "M", "cradle": "L"}
const FACTION_ROLE := {"hauler": "Bulk hauler", "raider": "Raider", "fighter": "Fighter", "interceptor": "Interceptor",
	"outrider": "Police interceptor", "exciseman": "Customs inspector", "gaff": "Pirate raider", "flenser": "Pirate cutter",
	"grapnel": "Pirate boarder", "marlinspike": "Pirate gunship",
	"undertow": "Pirate raider", "gallowglass": "Pirate flagship", "headsman": "Bounty hunter",
	"bailiff": "Police cutter", "truncheon": "Police gunship", "magistrate": "Police cruiser",
	"sliver": "Fighter", "shrike": "Vharr hunter", "mantle": "Vharr stealth ship", "cradle": "Vharr carrier"}
const TIER := {"S": 1, "M": 2, "L": 3, "XL": 4, "X": 4}
const CAPTAIN_MIN := 2.5         # payscale minutes for a live outlaw captain
const CAPTAINS := ["Mara Vell", "Osk Tenner", "Juno Raike", "Bram Kessick", "Ilse Dorn", "Teo Vasque", "Petra Lunn", "Cass Orrin",
	"Hollis Grade", "Nadia Sorrel", "Rook Amsel", "Wen Takada"]

var aboard := {}                 # the ship you are on: {"id", "wi"}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"boarded": 0, "captured": 0, "captains_killed": 0, "units": 0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ rules

## A disabled ship you can walk aboard: a hull big enough, still carrying
## a load (once it's empty the old fly-over strip takes over).
func boardable(o: Dictionary) -> bool:
	if o.is_empty() or not o.get("disabled", false) or o.get("looted", false) or str(o.fac) == "you":
		return false
	if g.get("haul") == null or not walkable(o):
		return false
	# a bounty target with your prisoner cell aboard is taken by flying over it
	if o.get("boardjob", false) or o.has("ghost"):
		return true
	if int(o.get("bounty", -1)) >= 0:
		return false
	return not g.haul.ship_items(o).is_empty()

## The model a ship flies, for its floorplan.
func model_of(o: Dictionary) -> String:
	var m := str(o.get("model", ""))
	if m != "" and ResourceLoader.exists("res://assets/voxel/" + m + ".json"):
		return m
	var cs: Array = CREW_STYLE.crew_ship(g.combat_view.crew(o), str(o.get("cls", "")), int(o.get("id", 0)))
	if not cs.is_empty():
		return str(cs[0])       # police, pirates and hunters: their own ship
	var yard: String = g.combat_view.bought(o)
	if yard != "":
		return yard
	return str(CLASS_MODEL.get(str(o.get("cls", "")), "vx_ship_packhorse"))

## Its hull entry: the player hull of that model (content.json HULLS), or
## a stand-in for a faction model (size class and role from its name).
func hull_of(m: String) -> Dictionary:
	if m.begins_with("vx_ship_"):
		var k := m.trim_prefix("vx_ship_")
		for h in g.db.data.HULLS:
			if str(h.key) == k:
				return h
	var kind := m.get_slice("_", m.get_slice_count("_") - 1)
	return {"key": m, "cls": str(FACTION_CLS.get(kind, "M")), "role": str(FACTION_ROLE.get(kind, "Hauler"))}

## The floorplan spec for a ship: {model, hull, dims, size (cols, deck rows)}.
func layout_spec(o: Dictionary) -> Dictionary:
	var m := model_of(o)
	var h := hull_of(m)
	var dims: Vector2 = ShipLayout.shuttle_dims(m)
	return {"model": m, "hull": h, "dims": dims, "size": ShipLayout.size_for(dims, str(h.get("cls", "M")), h)}

## Big enough to walk: more than a cockpit and a hatch, and not a fighter.
func walkable(o: Dictionary) -> bool:
	var sp := layout_spec(o)
	return (sp.size as Vector2i).y >= MIN_DECK and ShipLayout.plan_for(sp.hull) != "fighter"

## True for a ship whose crew answers to the law: robbing it is piracy.
func lawful(o: Dictionary) -> bool:
	if o.has("ghost"):
		return false             # a dead ship (flight/calls.gd): nobody left to rob
	if o.get("outlaw", false) or g.combat.independent(o) or o.has("band") or (str(o.fac) == "rust" and o.get("aggro", false)):
		return false
	return not (g.get("combat") != null and g.combat.hostile(str(o.fac), "you"))

## The boardable ship you are alongside, or {}.
func target() -> Dictionary:
	if g.S.is_empty() or (g.get("scenes") != null and (g.scenes.in_mode() or g.scenes.busy())):
		return {}
	var best := {}
	var bd := DOCK_R
	for o in g.S.worlds[int(g.S.current)].get("warships", []):
		if not boardable(o):
			continue
		var d: float = (o.p as Vector2).distance_to(g.S.player)
		if d < bd:
			bd = d
			best = o
	return best

## Why you can't dock right now ("" = you can).
func held_reason() -> String:
	if g.get("pilot") != null and g.pilot.engaged():
		return "Hostiles close by: clear them before you dock"
	if (g.S.velocity as Vector2).length() > MAX_SPEED:
		return "Slow down to match its drift and dock"
	return ""

func ship_name(o: Dictionary) -> String:
	var c: Dictionary = g.combat.cls(str(o.cls))
	var nm := str(hull_of(model_of(o)).get("name", c.get("name", "ship")))
	var crewed: String = g.combat_view.crew_ship_name(o) if not o.has("model") else ""
	if crewed != "":
		nm = crewed
	if o.has("call") and str(o.call) != "":
		return "%s %s" % [nm, str(o.call)]
	return nm

# ------------------------------------------------------------------ comms card

## The comms card (ui/event_prompt.gd) while you're alongside a disabled
## cargo ship: {} when there's nothing to ask.
func prompt() -> Dictionary:
	var o := target()
	if o.is_empty():
		return {}
	var why := held_reason()
	var crime := " Boarding a lawful ship is piracy." if lawful(o) and not o.get("pirated", false) else ""
	var crew := int(o.get("crew_left", -1))
	var who := "Its crew is armed and waiting." if crew != 0 else "Nobody left standing aboard."
	var out := {"title": "DISABLED %s" % ship_name(o).to_upper(), "col": Color("#ffb347") if lawful(o) else Color("#ff6a5a"),
		"yes": "Board", "no": "Crack the hold", "left": -1.0, "src": "boarding", "pad_yes": true}
	if why != "":
		out.body = why
		return out
	out.left = 1.0
	if o.has("ghost"):
		out.title = "NOBODY ANSWERS: %s" % str(o.call).to_upper()
		out.col = g.travel_events.calls.DEAD_COL
		out.no = "Strip it"
		out.body = "The hatch is open and the lights are out. The hull will hold for a few minutes: go aboard and find out what happened, or strip it from out here."
		return out
	if o.get("boardjob", false):
		out.no = "Hold off"
		out.body = "%s is aboard. Dock at the airlock, fight through on foot and take the bridge. %s" % [str(o.captain), who]
		return out
	out.body = "Dock at its airlock and fight through on foot: loot the hold with your loader robots and take the captain. %s Or crack the hold and let the cargo float free.%s" % [who, crime]
	return out

func answer(yes: bool) -> bool:
	var o := target()
	if o.is_empty() or held_reason() != "":
		return false
	if not yes and o.get("boardjob", false):
		return false         # the job is aboard: there is no quick route
	return board(o) if yes else crack(o)

## The quick route: the hold breaks open (crates for your drones) and the
## hull is stripped and scuttled.
func crack(o: Dictionary) -> bool:
	g.pilot.loot(int(g.S.current), o)
	return true

# ------------------------------------------------------------------ boarding

## The mission the on-foot scene plays: the ship, its load, crew and captain.
func mission_for(o: Dictionary) -> Dictionary:
	var wi := int(g.S.current)
	var sp := layout_spec(o)
	var hc := str(sp.hull.get("cls", "M"))
	var outlaw := not lawful(o)
	# lawful crews hire security; pirates are bandits; a hostile Clan ship is
	# crewed by the clan
	var foe := "guard"
	if str(o.get("crew", "")) == "police":
		outlaw = false           # a story's police ship: officers, and nobody pays for their captain
	elif outlaw:
		foe = "rust" if str(o.fac) == "rust" and not g.combat.independent(o) else "bandit"
	if not o.has("captain"):
		o.captain = CAPTAINS[(int(o.id) * 7 + wi) % CAPTAINS.size()]
	var m := {"ship": true, "type": "ship", "id": "", "foe": foe, "tier": int(TIER.get(hc, 2)), "seed": int(o.id) * 7919 + wi * 31 + 5,
		"illegal": lawful(o) or str(o.get("crew", "")) == "police", "outlaw": outlaw, "name": "Boarding the %s" % ship_name(o), "site": ship_name(o), "wi": wi, "reward": 0,
		"cls": str(o.cls), "model": str(sp.model), "hull": sp.hull, "dims": [sp.dims.x, sp.dims.y], "fac": str(o.fac), "items": g.haul.ship_items(o), "captain": str(o.captain), "captain_state": str(o.get("captain_state", "")),
		"crew_left": int(o.get("crew_left", -1)), "crates": o.get("board_crates", {}), "job": int(o.get("job", -1)), "ship_id": int(o.id),
		"breach": o.get("board_breach", {})}
	if o.has("ghost"):
		g.travel_events.calls.fill(m, o)
	if o.has("boss_key"):            # a named boss's ship, one of their captains aboard (flight/ambush.gd)
		m.tier = maxi(int(m.tier), int(g.bosses.TABLE[str(o.boss_key)].tier))
	return m

## Dock and go aboard. Robbing a lawful ship is piracy.
func board(o: Dictionary) -> bool:
	if not boardable(o) or g.get("scenes") == null or g.get("ground") == null:
		return false
	if g.exchange.run.aboard(o, ship_name(o), func(): return _go_aboard(o)):
		return true                # alongside her first, seen from behind your ship
	return _go_aboard(o)

func _go_aboard(o: Dictionary) -> bool:
	if not boardable(o):
		return false
	var m := mission_for(o)
	if (lawful(o) or str(o.get("crew", "")) == "police") and not o.get("pirated", false) and g.get("law") != null:
		o.pirated = true
		g.law.report("piracy", int(g.S.current), o.p, {"victim": str(o.fac)})
	if o.get("boardjob", false):
		m.merge(g.bonds.ship_of(int(o.get("bounty", -1))), true)
	g.ground.ensure_mode()
	if not g.scenes.enter("derelict", {"label": "BOARDING", "sub": ship_name(o), "mission": m}):
		return false
	aboard = {"id": int(o.id), "wi": int(g.S.current)}
	g.S.velocity = Vector2.ZERO
	if not o.get("boarded", false):
		o.boarded = true
		st().boarded = int(st().boarded) + 1
	g.bus.emit_event("contract", {"id": "board:%d" % int(o.id), "kind": "boarding", "state": "accepted", "wi": int(g.S.current)})
	return true

## The combat ship you boarded, or {}.
func ship(id: int, wi: int) -> Dictionary:
	if wi < 0 or wi >= g.S.worlds.size():
		return {}
	for o in g.S.worlds[wi].get("warships", []):
		if int(o.get("id", -1)) == id:
			return o
	return {}

## A live outlaw captain's bounty (killed: half).
func captain_bounty(m: Dictionary, alive: bool) -> float:
	var base: float = g.pay.job_pay(g.pay.flying_rank(), CAPTAIN_MIN * (1.0 + 0.25 * (int(m.get("tier", 1)) - 1)))
	return roundf(base * (g.merc.CAPTURE_MULT if alive else 0.5))

## The scene calls this as you leave (or go down): the ship keeps what you
## didn't take. r: {"took": {item: units}, "crew_left", "captain" (state),
## "crates", "died"}. Returns the CR paid out.
func on_leave(m: Dictionary, r: Dictionary) -> float:
	aboard = {}
	var o := ship(int(m.get("ship_id", -1)), int(m.get("wi", -1)))
	var pay := 0.0
	var took: Dictionary = r.get("took", {})
	var units := 0
	for k in took:
		units += int(took[k])
	st().units = int(st().units) + units
	var cap := str(r.get("captain", ""))
	var was := str(m.get("captain_state", ""))
	# v0.172 the captain's self-destruct (site_breach.gd): still counting as
	# you undock, or gone off with you aboard, the ship and whoever is left
	# on it are lost
	var br: Dictionary = r.get("breach", {})
	var boom := str(br.get("sd", "")) in ["armed", "blown"]
	if boom and cap != "captured":
		cap = "dead"
	if cap != was and bool(m.get("outlaw", false)):
		if cap == "captured":
			pay = captain_bounty(m, true)
			st().captured = int(st().captured) + 1
			g.merc.st().captured = int(g.merc.st().get("captured", 0)) + 1
			g.notify("%s is in your prisoner cell: +₢%s bounty" % [str(m.captain), g.fmt(pay)], Color("#8fe07a"))
		elif cap == "dead":
			pay = captain_bounty(m, false)
			g.notify("%s is dead: +₢%s (half the bounty)" % [str(m.captain), g.fmt(pay)], Color("#ffd27a"))
	if cap == "dead" and cap != was:
		st().captains_killed = int(st().captains_killed) + 1
	if pay > 0.0:
		g.earn(pay)
	if o.is_empty():
		return pay
	_take(o, took)
	_take(o, br.get("lost", {}))         # cargo blown out of a vented hold
	if m.has("dead"):
		g.travel_events.calls.searched(m, bool(r.get("died", false)))
		return pay
	o.crew_left = int(r.get("crew_left", 0))
	o.captain_state = cap
	o.board_crates = r.get("crates", {})
	if not br.is_empty():
		var keep := br.duplicate()
		keep.erase("lost")
		o.board_breach = keep
	g.bus.emit_event("contract", {"id": "board:%d" % int(o.id), "kind": "boarding", "state": "done", "wi": int(m.wi), "units": units})
	if g.get("story") != null and not bool(r.get("died", false)):
		g.story.on_boarded(o, cap)
	if boom:
		if not bool(r.get("died", false)):
			g.notify("The %s blew apart behind you" % ship_name(o), Color("#ff6b4a"))
		g.combat.destroy(int(m.wi), o)
	return pay

## Take hauled units off the ship's load (items, goods and drugs).
func _take(o: Dictionary, took: Dictionary):
	for k in took:
		var id := str(k)
		var n := int(took[k])
		var bag := "items"
		var key := id
		if id.begins_with("goods:"):
			bag = "goods"
			key = id.substr(6)
		elif id.begins_with("illicit:"):
			bag = "drugs"
			key = id.substr(8)
		var d: Dictionary = o.get(bag, {})
		if not d.has(key):
			continue
		d[key] = int(d[key]) - n
		if int(d[key]) <= 0:
			d.erase(key)

func career_line() -> String:
	var s := st()
	return "Ships boarded on foot %d  //  captains taken %d  //  units hauled off %d" % [int(s.boarded), int(s.captured), int(s.units)]

## dev (-- --board [gunship|corvette|frigate|cruiser|<model>] [lawful] [--board-stay]):
## a disabled cargo ship beside you, then aboard it, for renders.
func dev_board(cls := "corvette", lawful_ship := false):
	var wi := int(g.S.current)
	g.S.player = Vector2(1600, 0)
	var model := ""
	if cls.begins_with("vx_"):
		model = cls
		cls = "corvette"
	var o: Dictionary = g.combat.spawn(wi, "concord" if lawful_ship else "rust", cls, g.S.player + Vector2(40, 0))
	if model != "":
		o.model = model
	o.trader = true
	o.call = "KX-%d" % (100 + int(o.id) % 900)
	if not lawful_ship:
		o.outlaw = true
		o.crew = "pirate"
		o.drugs = {"starsalt": 10}
		o.goods = {"parts": 12}
	else:
		o.items = {"ore:3": 30, "ore:5": 18}
		o.goods = {"meds": 8}
	o.disabled = true
	o.hp = 1.0
	g.camera.position = g.S.player
	# --board-stay: stay in the cockpit to see the docking card
	if not "--board-stay" in OS.get_cmdline_user_args():
		board(o)
