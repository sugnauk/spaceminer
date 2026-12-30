extends RefCounted
## Working your way up in a crew: four jobs from each boss, every one harder
## than the last, and the fourth is the big one. Reached as g.crewwork. The
## bosses' tables (stations/lair_desk.gd, and Vesna Crowe's page at Gallows Rock,
## stations/fence_desk.gd) show a crew's LADDER with rows().
##
##   cinder_hand   two robberies and a fire, then the Lantern Syndicate's drug
##                 vault (stations/drug_vault.gd)
##   lantern       a storeroom, a storage deck, a rescue, then the customs burn
##                 room (stations/burn_room.gd)
##   shears        a convoy, a whole ship, one off its mooring, then one out of
##                 the customs pound (side_jobs.gd "lift" with o.pound)
##   evening_set   three of the break-ins on Lucan's table (heists.gd), then the
##                 casino (casino_heist.gd): nothing of it is kept here
##
## A step is an ordinary contract with `cw` on it (its crew's key); done, the next
## one opens. The last can be done again AGAIN s of play later, or RETRY after
## one that went wrong.
##
## The drugs in the vault are the Lantern Syndicate's. If the alarm goes they
## know who it was (recognised()): standing with them drops, and for HUNT s of
## play they pay for hunters (flight/ambush.gd "debt"), one after another. Vesna
## Crowe has no work for you while it lasts.
##
## Save (stores "crew_work"): {step: {crew: steps done}, live: {contract: crew},
## next: {crew: play time}, big: {crew: times done}, hunted}.

const AGAIN := 3600.0
const RETRY := 900.0
const HUNT := 2400.0
const HEAD := 420.0              # s off the time a hunter needs to find you
const PRICE := 8.0               # what buys one off, in minutes of flying pay
const ANGER := 80.0              # standing lost with the Lantern Syndicate
const GAIN := 12.0               # standing for a step
const BIG_GAIN := 25.0
const ANOTHER := "The Lantern Syndicate will pay for another until they've calmed down"
const COL := Color("#c79bff")
const FAR := 6                   # jumps out to look for a customs station
const HUGE := [300, 800]

## k: a CRIMES row (blackmarket.gd), a side job's kind, or a row of BIG.
const LADDER := {
	"cinder_hand": {"den": "kitchens", "who": "Mother Slake", "jobs": [
		{"k": "crew_store", "name": "Somebody else's supper", "text": "\"There's a crew selling powder on my side of the belt. Bring me what's in their cave. It isn't a big cave.\""},
		{"k": "rival_lab", "name": "Too many cooks", "text": "\"Someone is cooking my recipe, and badly. Burn it down. Whatever's cooled is yours.\""},
		{"k": "main_store", "name": "The larder", "text": "\"Ships on guard this time, and a bunker under them. You've done well. Do this well and I'll tell you what I really want.\""},
		{"k": "drug_vault", "name": "The Lantern's cold vault", "text": "\"The Lantern keep everything they own in one cold room behind a packing floor. I want to see their faces. You'll see their hunters, if they see yours.\""}]},
	"lantern": {"den": "rock", "who": "Vesna Crowe", "jobs": [
		{"k": "depot", "name": "A quiet night", "text": "\"A company storeroom, and a guard who is bad at his job. If I hear about it on the news, we're done.\""},
		{"k": "deck", "name": "The storage deck", "text": "\"Under a station, this one, with people at work in it. The buyer has a list. Take more if you like. I would.\""},
		{"k": "spring", "name": "The stoker", "text": "\"Some of ours are in a hole, waiting for the police. One of them used to work a furnace for customs. I'd like to hear about that furnace.\""},
		{"k": "burn_room", "name": "The burn room", "text": "\"Everything customs ever took off us goes into a fire, on a belt, by the crate. It's burning now. How fast can your robots walk?\""}]},
	"shears": {"den": "split", "who": "Greta Cutler", "jobs": [
		{"k": "plunder", "name": "Loose plates", "text": "\"A convoy, some freighters, a few friends of mine. Stop them, don't sink them. Start small.\""},
		{"k": "prize", "name": "In one piece", "text": "\"Now a whole ship, with the crew still thinking it's theirs. Cripple it. If you blow it up I'll be sad.\""},
		{"k": "lift", "name": "Off the hook", "text": "\"Parked, clamped, guarded. Cut the clamps before they look round. My tug does the rest.\""},
		{"k": "pound", "name": "The customs pound", "text": "\"They took a ship I'd already sold. It's sitting in the customs pound with half the fleet round it. I want it back, and I want them to watch.\""}]},
	"evening_set": {"den": "liner", "who": "Lucan Fairweather", "jobs": [
		{"k": "", "name": "The first break-in"}, {"k": "", "name": "The second"}, {"k": "", "name": "The third"}, {"k": "", "name": "The Perihelion"}]},
}

const BIG := {
	"drug_vault": {"type": "rob", "scene": "drugvault", "name": "The Lantern's cold vault", "site": "The Lantern cold store", "foes": ["bandit"], "pay": 1.2, "outlaws": true,
		"desc": "The Lantern Syndicate's whole supply, in a cold vault behind a packing floor. Get the vault open and have your robots carry it out. They won't call the police. They'll remember your face, if they see it."},
	"burn_room": {"type": "rob", "scene": "burnroom", "name": "The customs burn room", "site": "The customs lock-up", "foes": ["guard"], "pay": 1.2,
		"desc": "Everything customs has seized, going into a furnace on a belt while you watch. Open the dock for your robots, stop the belt if you can, and save what you can carry."},
}
## Ways in: what each is, and what it does for you there.
const WAYS := {
	"drug_vault": {
		"shift": {"name": "With the shift", "text": "In a packer's coat. Gun away, and nobody minds you on the packing floor until you touch something. Your robots wait outside until you open the dock."},
		"dock": {"name": "The loading dock", "text": "Your robots with you from the first step, and guards in front of you. A freight gate leads straight to the vault, if you can force it."}},
	"burn_room": {
		"shift": {"name": "With the shift", "text": "In a clerk's uniform. Gun away, and nobody minds you in the burn room itself until you touch something."},
		"ash": {"name": "The ash hatch", "text": "Up through the ashes, beside the control room and the lever that stops the belt. Nobody expects you there, and nobody should see you."}}}

var g
var way := {}                    # the way in picked at the table, by job
var store_key := "crew_work"

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func store_default() -> Dictionary:
	return {"step": {}, "live": {}, "next": {}, "big": {}, "hunted": 0.0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

# ------------------------------------------------------------ where you are

func crew_of(den: String) -> String:
	for c in LADDER:
		if str(LADDER[c].den) == den:
			return c
	return ""

## Steps done, 0 to 4.
func step(c: String) -> int:
	if c == "evening_set":
		return 4 if int(g.bigjob.st().done) > 0 else mini(3, int(g.heists.st().done))
	return clampi(int(st().step.get(c, 0)), 0, 4)

## The job a boss has for you now: the next step, or the big one again.
func job(c: String) -> Dictionary:
	return LADDER[c].jobs[mini(3, step(c))]

func wait(c: String) -> float:
	return maxf(0.0, float(st().next.get(c, 0.0)) - now())

## Is one of theirs on your list?
func busy(c: String) -> bool:
	for id in st().live:
		if str(st().live[id]) == c and _alive(str(id)):
			return true
	return false

func _alive(id: String) -> bool:
	if id.begins_with("ground:"):
		return "ground:" + str(g.ground.active().get("id", "")) == id
	return g.S.contracts.active.any(func(o): return "job:%d" % int(o.id) == id)

func _si(c: String) -> int:
	return int(g.universe.outlaw_si()) if c == "lantern" else int(g.dens.si_of(str(LADDER[c].den)))

## "" or why there is nothing for you just now.
func lock(c: String) -> String:
	if g.orgs.hostile(c):
		return "They won't deal with you (Hostile)"
	if c == "lantern" and hunted():
		return "She knows about the vault. Stay out of her sight for %d minutes" % ceili((float(st().hunted) - now()) / 60.0)
	if busy(c):
		return "You're on it already"
	if wait(c) > 0.0:
		return "Nothing worth doing for %d minutes" % ceili(wait(c) / 60.0)
	if space(c):
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE else ""
	return "" if g.ground.active().is_empty() else "Finish the on-foot contract you have first"

func space(c: String) -> bool:
	return c == "shears"

# ------------------------------------------------------------------ the work

func tier(c: String) -> int:
	return clampi(int(g.ground.top_tier()) - 2 + mini(3, step(c)), 1, int(g.ground.top_tier()))

## Stations near a crew's base. lawful: only where there is law, as far out as
## it takes to find some.
func _near(c: String, lawful: bool) -> Array:
	for n in range(g.galaxy.LOCAL, FAR + 1):
		var out: Array = []
		for si in g.galaxy.local(_si(c), n):
			var wi := int(g.universe.station_planet(int(si)))
			if g.progress.system_open(int(si)) and (not lawful or g.universe.lawful(int(si))) and g.universe.has_station(wi):
				out.append(wi)
		if not out.is_empty():
			return out
	return [int(g.universe.station_planet(0 if lawful else _si(c)))]

## Where customs keep what they tow away: a lawful station the Shears can reach.
func pound_wi() -> int:
	return int(_near("shears", true).pick_random())

## The on-foot contract of a step.
func make(c: String, by := "") -> Dictionary:
	var k := str(job(c).k)
	var ws := _near(c, c == "lantern")
	if k == "deck" and not ws.any(func(w): return g.sraid.here(int(w))):
		k = "depot"
	var r := RandomNumberGenerator.new()
	r.seed = hash([c, k, int(now()), int(st().big.get(c, 0))])
	var m: Dictionary = g.bmarket.offer(r, k, true, {"row": BIG.get(k, {}), "ws": ws, "tier": tier(c)})
	m.name = "%s: %s" % [str(job(c).name), str(m.site)] if not BIG.has(k) else str(BIG[k].name)
	m.cw = c
	if BIG.has(k):
		m.way = by if WAYS[k].has(by) else str(WAYS[k].keys()[0])
		m.fc_open = true                       # no key doors: the vault has its own
		var n := r.randi_range(HUGE[0], HUGE[1])
		var pool: Array = g.bmarket.DRUGS.map(func(x): return "illicit:" + x)
		var a: String = pool.pop_at(r.randi() % pool.size())
		var b: String = pool[r.randi() % pool.size()]
		m.haul = "huge"
		m.stash = {a: int(n * 0.65), b: n - int(n * 0.65)}
	return m

## Take the step. "" or why not.
func take(c: String, by := "") -> String:
	var why := lock(c)
	if why != "":
		return why
	if space(c):
		return _take_space(c)
	var m := make(c, by)
	if g.bmarket.board_lock(m) != "":
		return g.bmarket.board_lock(m)
	if not g.ground.give(m):
		return g.ground.tier_lock(m)
	st().live["ground:" + str(m.id)] = c
	return ""

func _take_space(c: String) -> String:
	var k := str(job(c).k)
	var top := mini(int(g.pay.rank()), int(g.jobs.tier_unlocked(c)))
	var o: Dictionary = g.dens.job(str(LADDER[c].den), "lift" if k == "pound" else k,
		{"tier": clampi(top - 2 + mini(3, step(c)), 0, top), "cw": c}.merged({"pound": true} if k == "pound" else {}))
	if o.is_empty():
		return "Not now"
	var why: String = g.dens.sign_on(o)
	if why == "":
		st().live["job:%d" % int(o.id)] = c
	return why

## On foot by the bus, a space job by jobs.gd record().
func _on_contract(info: Dictionary):
	_over(str(info.get("id", "")), str(info.get("state", "")))

func on_job(o: Dictionary, what: String):
	_over("job:%d" % int(o.id), what)

func _over(id: String, how: String):
	if not st().live.has(id) or not how in ["done", "failed", "abandoned"]:
		return
	var c := str(st().live[id])
	st().live.erase(id)
	if how == "abandoned":
		return
	if how == "failed":
		if step(c) >= 3:
			st().next[c] = now() + RETRY
		return
	var big := step(c) >= 3
	st().step[c] = mini(4, step(c) + 1)
	g.orgs.change(c, BIG_GAIN if big else GAIN, "work for %s" % str(LADDER[c].who))
	if big:
		st().big[c] = int(st().big.get(c, 0)) + 1
		var si: int = g.db.system_of(int(g.S.current))
		g.news.report("crime", "Word in %s is that %s have pulled off something big" % [str(g.db.systems[si].name), g.orgs.name_of(c)], [si])
		st().next[c] = now() + AGAIN
	g.comms.say(str(LADDER[c].who), g.orgs.name_of(c), "That was the one I wanted. Give it an hour, and there'll be another like it." if big else ("Good. Come and see me. I have a big one, and it's yours." if step(c) == 3 else "Good. Come and see me when you want the next."), COL, false)

# ------------------------------------------------------------ the Lantern hunts you

func hunted() -> bool:
	return float(st().hunted) > now()

func recognised():
	if hunted():
		return
	st().hunted = now() + HUNT
	hunt()
	g.orgs.change("lantern", -ANGER, "their cold vault")
	g.notify("The Lantern Syndicate knows your face. They're paying hunters for the next %d minutes" % int(HUNT / 60.0), Color("#ff6b4a"))

func hunt():
	var te: Dictionary = g.travel_events.st()
	te.debt = {"why": "the Lantern Syndicate's cold vault", "sum": maxf(float((te.get("debt", {}) as Dictionary).get("sum", 0.0)), g.pay.job_pay(g.pay.flying_rank(), PRICE)), "at": float(te.clock) - HEAD, "lantern": true}

# --------------------------------------------------------------------- shown

## The ladder for a boss's page: [name, "done" | "now" | "later"] each.
func rows(c: String) -> Array:
	var n := step(c)
	var out: Array = []
	for i in range(4):
		out.append([str(LADDER[c].jobs[i].name), "done" if i < n else ("now" if i == n else "later")])
	return out
