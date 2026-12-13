extends RefCounted
## Boarding disabled ships on foot (v0.47).
##
## A cargo ship you disable in space (an interdicted hauler, mining team or
## bandit runner, a convoy trader) can now be boarded, not only cracked open.
## Fly alongside it, slow, with no hostiles close, and the comms card asks:
##
##  * Board (comms_yes): your ship docks at its airlock and you go aboard on
##    foot (the derelict scene in ship mode, src/stations/derelict.gd). The
##    interior is sized by the hull: a gunship is three compartments in a
##    row, a corvette two decks, a frigate or destroyer three, a cruiser and
##    up four compartments across three decks. The crew fights you room by
##    room; the hold carries the ship's real load as cargo stacks for your
##    loader robots, and the captain holds the bridge. Beat the captain down
##    and they surrender: an outlaw captain can go in your prisoner cell for
##    the bounty (killed, half of it), a lawful one is left aboard.
##  * Crack the hold (comms_no): the quick v0.43 route. The hold breaks open
##    and its load floats free as crates for your loader drones, and the hull
##    is stripped and scuttled (pilot.loot).
##
## Crimestat: boarding a lawful ship is piracy (once per ship, whichever
## route), and killing a lawful captain who has surrendered is murder.
## Bandit runners and Rustbanner ships are fair game.
##
## Leave by the airlock and the ship keeps what you didn't take: its
## remaining load, the crew still standing and the captain. Board again, or
## crack what's left. Raid contracts count it too: a heist counts the units
## your robots stow, and a runner's captain is worth a bounty on top.

var g
var store_key := "boarding"

const DOCK_R := 90.0             # fly this close to the disabled hull
const MAX_SPEED := 120.0         # and this slow
## Interior grid (compartments across, decks) by combat class. Fighters and
## interceptors are too small to walk: crack those.
const LAYOUT := {"gunship": [3, 1], "corvette": [3, 2], "frigate": [3, 3], "destroyer": [3, 3],
	"cruiser": [4, 3], "battleship": [4, 3], "carrier": [4, 3], "dreadnought": [4, 3]}
const TIER := {"gunship": 1, "corvette": 2, "frigate": 3, "destroyer": 3, "cruiser": 4, "battleship": 4, "carrier": 4, "dreadnought": 4}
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
	if not LAYOUT.has(str(o.cls)) or g.get("haul") == null:
		return false
	# a bounty target with your prisoner cell aboard is taken by flying over it
	if int(o.get("bounty", -1)) >= 0:
		return false
	return not g.haul.ship_items(o).is_empty()

## True for a ship whose crew answers to the law: robbing it is piracy.
func lawful(o: Dictionary) -> bool:
	return not (o.get("outlaw", false) or str(o.fac) == "rust" or (g.get("combat") != null and g.combat.hostile(str(o.fac), "you")))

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
	var nm := str(c.get("name", "ship"))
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
	out.body = "Dock at its airlock and fight through on foot: loot the hold with your loader robots and take the captain. %s Or crack the hold and let the cargo float free.%s" % [who, crime]
	return out

func answer(yes: bool) -> bool:
	var o := target()
	if o.is_empty() or held_reason() != "":
		return false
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
	var cls := str(o.cls)
	var outlaw := not lawful(o)
	# lawful crews hire security; bandit runners are bandits; a Rustbanner
	# convoy is crewed by the clan
	var foe := "guard"
	if outlaw:
		foe = "rust" if str(o.fac) == "rust" and int(o.get("raid", -1)) < 0 else "bandit"
	if not o.has("captain"):
		o.captain = CAPTAINS[(int(o.id) * 7 + wi) % CAPTAINS.size()]
	var lay: Array = LAYOUT[cls]
	return {"ship": true, "type": "ship", "id": "", "foe": foe, "tier": int(TIER.get(cls, 2)), "seed": int(o.id) * 7919 + wi * 31 + 5,
		"illegal": lawful(o), "outlaw": outlaw, "name": "Boarding the %s" % ship_name(o), "site": ship_name(o), "wi": wi, "reward": 0,
		"cls": cls, "grid": lay, "items": g.haul.ship_items(o), "captain": str(o.captain), "captain_state": str(o.get("captain_state", "")),
		"crew_left": int(o.get("crew_left", -1)), "crates": o.get("board_crates", {}), "job": int(o.get("job", -1)), "ship_id": int(o.id)}

## Dock and go aboard. Robbing a lawful ship is piracy.
func board(o: Dictionary) -> bool:
	if not boardable(o) or g.get("scenes") == null or g.get("ground") == null:
		return false
	var m := mission_for(o)
	if lawful(o) and not o.get("pirated", false) and g.get("law") != null:
		o.pirated = true
		g.law.report("piracy", int(g.S.current), o.p, {"victim": str(o.fac)})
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
	if cap != was and bool(m.get("outlaw", false)):
		if cap == "captured":
			pay = captain_bounty(m, true)
			st().captured = int(st().captured) + 1
			g.merc.st().captured = int(g.merc.st().get("captured", 0)) + 1
			g.notify("%s is in your prisoner cell: +%s CR bounty" % [str(m.captain), g.fmt(pay)], Color("#8fe07a"))
		elif cap == "dead":
			pay = captain_bounty(m, false)
			g.notify("%s is dead: +%s CR (half the bounty)" % [str(m.captain), g.fmt(pay)], Color("#ffd27a"))
	if cap == "dead" and cap != was:
		st().captains_killed = int(st().captains_killed) + 1
	if pay > 0.0:
		g.earn(pay)
	if o.is_empty():
		return pay
	_take(o, took)
	o.crew_left = int(r.get("crew_left", 0))
	o.captain_state = cap
	o.board_crates = r.get("crates", {})
	g.bus.emit_event("contract", {"id": "board:%d" % int(o.id), "kind": "boarding", "state": "done", "wi": int(m.wi), "units": units})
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

## dev (-- --board [gunship|corvette|frigate|cruiser] [lawful] [--board-stay]):
## a disabled cargo ship beside you, then aboard it, for renders.
func dev_board(cls := "corvette", lawful_ship := false):
	var wi := int(g.S.current)
	g.S.player = Vector2(1600, 0)
	var o: Dictionary = g.combat.spawn(wi, "concord" if lawful_ship else "rust", cls, g.S.player + Vector2(40, 0))
	o.trader = true
	o.call = "KX-%d" % (100 + int(o.id) % 900)
	if not lawful_ship:
		o.outlaw = true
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
