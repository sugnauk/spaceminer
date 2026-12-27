extends RefCounted
## Break-ins planned at Lucan Fairweather's table aboard the Last Call
## (galaxy/dens.gd "liner"). Reached as g.heists. Each is an after-hours
## contract (planets/street_lift.gd, planets/after_hours.gd) at a city within a
## couple of jumps, with two things settled before you leave the table:
##
##   way    how you go in. The Set has somebody clear the first rooms on that
##          side; the front door costs a share for a pass that is already yours
##   crew   who helps, for a share each (CREW). One of them until the Evening
##          Set calls you a friend, then two, then three
##
## `bank` is only ever offered here: the night vault on a bank's top floor.
## A job is an ordinary on-foot contract from then on, so you have one at a
## time. It carries m.den, m.plan (the way), m.crew and m.full (its whole pay).
##
## Save (stores "heists"): {done, live}. The slips on the table are not saved.

const DEN := "liner"
const KINDS := ["bank", "works", "home"]
const PAY := {"bank": 1.35, "works": 1.0, "home": 1.0}
const TITLES := {"bank": "The night vault", "works": "Next year's plans", "home": "The owner is out"}
const TEXT := {
	"bank": "The top floor of a bank in %s, where the night vault is. It opens on a clock nobody waits for. Private guards, cameras, and the city police a minute and a half behind the alarm."}
const PASS_CUT := 0.08
const HANDS := [1, 1, 1, 2, 2, 3]     # how many of them he lends you, by standing
const GAIN := 11.0               # standing for one brought home
const WAYS := {
	"roof": {"name": "Skylight", "text": "Down a rope into the middle of the floor. The nearest to everything, guards included."},
	"service": {"name": "Service lift", "text": "Up with the laundry, on the quiet side. A longer walk to what you came for."},
	"front": {"name": "Front door", "text": "With a pass already in your pocket. Keep the gun away and they hold the door for you."}}
const CREW := {
	"wire": {"name": "Tamsin Bly", "job": "Wire", "cut": 0.15, "text": "Cameras see an empty room all night, and the alarm panels are dead.",
		"line": "The cameras are watching last Tuesday. You've got the floor to yourself. Nearly."},
	"driver": {"name": "Old Pelham", "job": "Driver", "cut": 0.15, "text": "If the alarm goes, your way in stays open and the police come late, and fewer.",
		"line": "I'm downstairs with the engine warm. I've never left anybody yet. Don't be slow."},
	"inside": {"name": "Corin Ashe", "job": "Inside man", "cut": 0.12, "text": "Works there. Fewer guards tonight, and the last door is on the latch.",
		"line": "Half the shift's gone home with a stomach. The good door's open. I was never here."},
	"box": {"name": "Nettie Voss", "job": "Box man", "cut": 0.08, "text": "In your ear while you work. Whatever it is opens in half the time.",
		"line": "Call me when your hands are on it. I'll do the thinking."}}

var g
var store_key := "heists"
var slips := {}                  # the jobs on the table: {t, list, S}

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func store_default() -> Dictionary:
	return {"done": 0, "live": ""}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	slips = {}

func hands() -> int:
	return HANDS[clampi(g.dens.rank(DEN), 0, 5)]

## What is on the table: one of each kind, each in some city near by.
func offers() -> Array:
	if slips.is_empty() or not is_same(slips.S, g.S) or g.dens.clock() - float(slips.t) > g.dens.WORK_T or (slips.list as Array).is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = hash("heist:%d:%d:%d" % [int(g.dens.clock() / g.dens.WORK_T), int(st().done), int(g.S.get("galaxy", {}).get("seed", 0))])
		var near: Array = g.galaxy.local(g.dens.si_of(DEN)).keys()
		var list: Array = []
		for k in KINDS:
			for tries in range(8):
				var o := make(near[r.randi() % near.size()], k, r.randi())
				if not o.is_empty() and not list.any(func(x): return x.site_key == o.site_key):
					list.append(o)
					break
		slips = {"t": g.dens.clock(), "list": list, "S": g.S}
	return slips.list

func make(si: int, kind: String, salt: int) -> Dictionary:
	var m: Dictionary = g.ground.street_offer(si, salt, "afterhours")
	if m.is_empty():
		return {}
	m.sv = kind
	m.den = DEN
	m.name = "%s: %s" % [TITLES[kind], str(m.site)]
	m.desc = str(TEXT.get(kind, g.ground.HIGH_VARS.afterhours.get(kind, "%s"))) % str(m.site)
	m.full = g.pay.tidy(minf(g.ground.MAX_PAY, float(m.reward) * float(PAY[kind]) * maxf(1.0, g.orgs.pay_mult(str(g.dens.DENS[DEN].org)))))
	m.reward = m.full
	return m

## Your share of it with this plan.
func share(way: String, crew: Array) -> float:
	var k := 1.0 - (PASS_CUT if way == "front" else 0.0)
	for c in crew:
		k -= float(CREW[c].cut)
	return k

func pay(m: Dictionary, way: String, crew: Array) -> float:
	return g.pay.tidy(float(m.full) * share(way, crew))

## "" or why you can't take it.
func lock(m: Dictionary, crew: Array) -> String:
	if not g.ground.active().is_empty():
		return "Finish the on-foot contract you have first"
	if crew.size() > hands():
		return "He won't lend you more than %d of his people yet" % hands()
	return g.ground.tier_lock(m)

func take(m: Dictionary, way: String, crew: Array) -> bool:
	if lock(m, crew) != "" or not WAYS.has(way):
		return false
	m.reward = pay(m, way, crew)
	m.plan = way
	m.crew = crew.duplicate()
	if way == "front":
		m["pass"] = true
	if not g.ground.give(m):
		return false
	st().live = str(m.id)
	(slips.list as Array).erase(m)
	return true

static func has(m: Dictionary, who: String) -> bool:
	return (m.get("crew", []) as Array).has(who)

## One of them, in your ear.
func say(m: Dictionary, who: String, text := ""):
	if has(m, who):
		g.comms.say(str(CREW[who].name), str(CREW[who].job), text if text != "" else str(CREW[who].line), Color("#e07aa8"), false)

func _on_contract(info: Dictionary):
	if str(info.get("kind", "")) != "ground" or str(st().live) == "" or str(info.get("id", "")) != "ground:" + str(st().live):
		return
	if str(info.get("state", "")) == "done":
		st().done = int(st().done) + 1
		g.orgs.change(str(g.dens.DENS[DEN].org), GAIN, "a break-in brought home")
		var si: int = g.db.system_of(int(g.S.current))
		g.news.report("crime", "A strongroom in %s has been emptied overnight. Nobody has been named" % str(g.db.systems[si].name), [si])
	st().live = ""
