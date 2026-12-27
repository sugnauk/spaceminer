extends RefCounted
## The heist on the Perihelion (g.casino): the biggest job Lucan Fairweather
## has (galaxy/dens.gd "liner"), once you have brought home a few of his
## break-ins (heists.gd). Reached as g.bigjob. Its stages (st().stage):
##
##   ""     on his table, once `next` has passed
##   case   you go in as a guest and look for ways downstairs (SPOTS,
##          stations/casino_watch.gd); each you find is one you can use
##   plan   back at his table with at least one: the way in, and the crew
##   go     through that door, to the staff floor (stations/casino_vault.gd)
##   hall   out through the hall with the bags, past the guards on the door
##
## What is in the vault: the house's own money (house()), and everything you
## have lost at its tables and not had back yet (owed()). Your crew take their
## shares of the house's money only; what was yours is yours again. It comes out
## in BAGS bags, and you go with as many as you filled.
##
## They know you if the alarm goes, or you are stopped in the hall: recognised().
## Then the casino keeps you out for BAN, and pays bounty hunters to find you
## (flight/ambush.gd "debt"): beat one and it hires another until the ban is
## over; pay one off and the hunt ends, but not the ban.
##
## Save (stores "casino_heist"): {stage, found, way, crew, tier, next (play
## time), done, back (losses had back), bags, ban (play time it ends)}.

const Heists := preload("res://src/careers/heists.gd")
const DEN := "liner"
const FIRST := 3                 # break-ins brought home before he brings it up
const AGAIN := 3600.0            # s of play before the vault is full again
const RETRY := 900.0             # after one that went wrong
const BAN := 2400.0              # s of play you are shut out, once they know you
const ANOTHER := "The casino will pay for another as long as you're banned"
const HEAD := 420.0              # s off the time a hunter needs to find you (ambush.gd HUNT_WAIT): they pay well
const PRICE := 8.0               # what buys a hunter off, in minutes of flying pay
const BAGS := 6
const HOUSE_K := 5.0             # the house's money, in on-foot jobs of your tier
const GAIN := 20.0
const NAME := "The Perihelion job"
const COL := Color("#e07aa8")
const WAYS := {
	"front": {"name": "The cashier's door", "text": "With a pass in your pocket. Gun away, and nobody minds you in the office or on the counting floor until you touch the vault.",
		"find": "Lift the floor manager's pass, by the cashier", "go": "Go in by the cashier's door. Your pass is good"},
	"service": {"name": "The kitchens", "text": "In with the staff. Gun away, and nobody minds you in the kitchens, the laundry or on the dock.",
		"find": "Look at the kitchen door, by the bar", "go": "Go in by the kitchen door, by the bar"},
	"dock": {"name": "A delivery crate", "text": "Carried down to the loading dock past everybody. Once the lid is off you're nobody's guest, but the way out by the docks is right behind you.",
		"find": "Look at the crates in the foyer", "go": "Get into the crate in the foyer"}}
## What they do for you here, where it is not what they always do.
const CREW_TEXT := {
	"driver": "If the alarm goes, the stairs to the hall stay open as well as the docks, and the guards from upstairs come late, and fewer.",
	"inside": "Works there. Fewer guards tonight, and the clerks have been told to see nothing."}
const TEXT := "\"There is one casino in this galaxy and one vault under it. Everything anybody has ever lost up there goes down to that room. Go and be a guest. Lose a little, look around, and tell me how you'd get downstairs.\""

var g
var store_key := "casino_heist"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stage": "", "found": [], "way": "", "crew": [], "tier": 1, "next": 0.0, "done": 0, "back": 0.0, "bags": 0, "ban": 0.0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func stage() -> String:
	return str(st().stage)

func open() -> bool:
	return int(g.heists.st().done) >= FIRST or int(st().done) > 0 or stage() != ""

func wait() -> float:
	return maxf(0.0, maxf(float(st().next), float(st().ban)) - now())

# ------------------------------------------------------------- when they know you

func banned() -> bool:
	return float(st().ban) > now()

## Why you may not dock there, "" if you may. With their money in your hands you are still inside.
func refusal() -> String:
	if not banned() or stage() == "hall":
		return ""
	return "The Perihelion has your face on the door: banned for %d min" % ceili((float(st().ban) - now()) / 60.0)

func recognised():
	st().ban = now() + BAN
	hunt()
	g.notify("The casino knows your face. You're banned for %d minutes, and they're paying for you to be found" % int(BAN / 60.0), Color("#ff6b4a"))

## Somebody takes the casino's money to come after you.
func hunt():
	var te: Dictionary = g.travel_events.st()
	te.debt = {"why": "the vault of the Perihelion", "sum": maxf(float((te.get("debt", {}) as Dictionary).get("sum", 0.0)), g.pay.job_pay(g.pay.flying_rank(), PRICE)), "at": float(te.clock) - HEAD, "casino": true}

# ------------------------------------------------------------------ the money

## What you have lost there and not had back.
func owed() -> float:
	return maxf(0.0, g.casino.lost() - float(st().back))

func tier() -> int:
	return clampi(int(g.ground.top_tier()), 1, g.ground.MAX_TIER)

func house(t := -1) -> float:
	return g.pay.tidy(minf(g.ground.MAX_PAY, g.ground.pay_for(tier() if t < 0 else t) * HOUSE_K))

func share(crew: Array) -> float:
	var k := 1.0
	for c in crew:
		k -= float(Heists.CREW[c].cut)
	return k

## What n bags are worth to you: [of the house's, of your own].
func worth(n: int) -> Array:
	var k := clampf(float(n) / BAGS, 0.0, 1.0)
	return [g.pay.tidy(house(int(st().tier)) * share(st().crew) * k), floorf(owed() * k)]

# ------------------------------------------------------------------ the stages

func take() -> bool:
	if not open() or stage() != "" or wait() > 0.0:
		return false
	st().merge({"stage": "case", "found": [], "way": "", "crew": [], "bags": 0, "tier": tier()}, true)
	return true

func drop():
	st().merge({"stage": "", "found": [], "way": "", "crew": [], "bags": 0}, true)

func found(k: String) -> bool:
	return (st().found as Array).has(k)

func find(k: String):
	if stage() != "case" and stage() != "plan" or found(k):
		return
	st().found.append(k)
	st().stage = "plan"
	g.audio.play("discover", Vector2.ZERO, -8.0)
	var n: int = WAYS.size() - (st().found as Array).size()
	g.notify("%s: you can get in that way. %s" % [str(WAYS[k].name), "Look for another, or go back to Lucan at the Last Call" if n > 0 else "That's all three. Go back to Lucan at the Last Call"], Color("#8fe07a"))

func lock(way: String, crew: Array) -> String:
	if not found(way):
		return "You haven't found that way in"
	if crew.size() > g.heists.hands():
		return "He won't lend you more than %d of his people yet" % g.heists.hands()
	return ""

func plan(way: String, crew: Array) -> bool:
	if not stage() in ["plan", "go"] or lock(way, crew) != "":
		return false
	st().merge({"stage": "go", "way": way, "crew": crew.duplicate()}, true)
	return true

## The contract the scene below is built from. It never sits on a board.
func contract() -> Dictionary:
	return {"id": "bigjob", "type": "afterhours", "sv": "casino", "foe": "guard", "tier": int(st().tier), "seed": 77100 + int(st().done) * 14 + int(now()) % 7 * 2, "illegal": true,
		"name": NAME, "site": "The Perihelion", "wi": int(g.casino.space.wi()), "reward": 0.0, "crew": (st().crew as Array).duplicate(), "plan": str(st().way), "fc_open": true, "weather": "clear"}

## Through the door and down.
func enter() -> bool:
	var ex = g.exchange
	if stage() != "go" or ex.busy() or ex.node == null or not "opts" in ex.node:
		return false
	if not g.ground.active().is_empty():
		g.notify("Finish the on-foot contract you have first", Color("#ff6b4a"))
		return false
	var back: Dictionary = ex.node.opts.duplicate()
	var way := str(st().way)
	g.ground.ensure_mode()
	var path := str(g.scenes.modes.casinovault.scene)
	ResourceLoader.load_threaded_request(path)
	var ready := func() -> bool: return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
	return g.scenes.transition("fade", "DOWNSTAIRS", func():
		ex.step_out()
		g.scenes._mount("casinovault", {"mission": contract(), "way": way, "back": back}), ready, str(WAYS[way].name))

## Out of the vault: up into the hall, or off the dock and away. n bags filled.
func leave(how: String, n: int, alarm: bool, back: Dictionary) -> bool:
	return g.scenes.transition("fade", "THE HALL" if how != "dock" else "THE DOCKS", func():
		g.scenes._unmount()
		if alarm:
			recognised()
		if how == "dock":
			g.exchange._park()
			if n > 0:
				settle(n)
			elif alarm:
				fail()
			if alarm:
				_chase()
			return
		if n > 0:
			st().merge({"stage": "hall", "bags": n}, true)
		elif alarm:
			fail()
		back["from_job"] = how
		g.exchange.step_in(back))

## Ships after you, if they know.
func _chase():
	var wi := int(g.S.current)
	for k in range(2 + int(st().tier) / 2):
		var s: Dictionary = g.combat.spawn_pirate(wi, "raider" if k == 0 and int(st().tier) >= 3 else "fighter", (g.S.player as Vector2) + Vector2.from_angle(TAU * k / 4.0 + 0.6) * 900.0)
		s.crew = "hunter"
		s.band = "Casino security"
		s.aggro = true
	g.combat.alert("Casino security is launching after you. Get clear", Color("#ff6a5a"))

func settle(n: int):
	var w := worth(n)
	g.S.credits = float(g.S.credits) + float(w[0]) + float(w[1])
	st().back = float(st().back) + float(w[1])
	st().done = int(st().done) + 1
	g.news.report("crime", "The vault of the Perihelion has been robbed. The house says very little is missing and will not say how much", [g.casino.space.si()], {"hist": true})
	st().next = now() + AGAIN
	drop()
	g.orgs.change(str(g.dens.DENS[DEN].org), GAIN, "the Perihelion job")
	g.audio.play("purchase", Vector2.ZERO)
	g.notify("%s: +₢%s%s" % [NAME, g.fmt(float(w[0]) + float(w[1])), ", %s of it your own money back" % g.fmt(w[1]) if float(w[1]) > 0.0 else ""], Color("#8fe07a"))
	g.comms.say("Lucan Fairweather", "The Last Call", "They're still counting what's left. It won't take them long. Do come and tell me everything.", COL, false)

## It went wrong: what was in the bags is back in the vault.
func fail():
	drop()
	st().next = now() + RETRY

## Stopped in the hall.
func caught():
	recognised()
	fail()

# ------------------------------------------------------------------ on the page

func objective() -> String:
	match stage():
		"case":
			return "Visit the Perihelion as a guest and find a way downstairs"
		"plan":
			return "Go back to Lucan Fairweather at the Last Call and settle the plan"
		"go":
			return str(WAYS[st().way].go)
		"hall":
			return "Walk out to your ship with %d bag%s. Keep out of the guards' sight" % [int(st().bags), "" if int(st().bags) == 1 else "s"]
	return ""

func entries(app) -> Array:
	if stage() == "":
		return []
	var e: Dictionary = app._e("bigjob", "onfoot", NAME, "₢%s" % g.fmt(float(worth(BAGS)[0]) + float(worth(BAGS)[1])), "The Perihelion", true)
	e.desc = objective() + "." + ("" if stage() != "case" else "\n" + "\n".join(WAYS.keys().map(func(k): return "%s." % str(WAYS[k].find))))
	e.tier = int(st().tier) - 1
	e.foot = true
	e.sig = true
	e.gm = contract()
	var wi: int = g.casino.space.wi() if stage() != "plan" else g.universe.station_planet(g.dens.si_of(DEN))
	e.where = str(g.db.systems[g.db.system_of(wi)].name)
	e.jumps = g.jobs.jumps(int(g.S.current), wi)
	e.route = func(): app._route(wi, null)
	e.abandon = func(): drop()
	return [e]
