extends RefCounted
## Combat ladder (v0.26, issue #91): the combat-first way into the game.
##
## Five rungs of security contracts from the Kepler Mining Authority, posted
## in the Contracts app (Combat tab) above everything else. Since v0.65
## the five rungs line up with the five mission tiers (tiers.gd), Easy to Elite. A new pilot is pointed at
## rung 1 first; finishing NEED contracts on a rung opens the next one, and
## the upper rungs also want a better ship (HULL: the progression rank from
## payscale.gd, 1 = any bought ship, 2 = a medium hull, 3 = a large hull).
##   1 Drone sweep      a lone pirate drone on your own planet's rim
##   2 Wing patrol      a pair of raiders
##   3 Gunship escort   a gunship and its two fighters
##   4 Corvette strike  a corvette group
##   5 Warlord hunt     a destroyer battle group: the hardest space contract
## The contracts themselves are mission-board field missions (kind "combat"
## in jobs.gd): the raiders camp on a planet's outer rim, and the contract is
## done when the whole group is gone. Pay comes from payscale.gd: rung tier
## x minutes, plus the board's travel bonus (capped for the ladder).
##
## Other code can start the very first contract with
## g.jobs.offer_first_combat() (the guided start uses it).
## State: S.ladder (store): contracts finished on each rung.

var g
var store_key := "ladder"

const POSTER := "gov"
const RUNGS := [
	{"key": "drone", "name": "Drone sweep", "lead": "fighter", "escorts": [], "tier": 0, "minutes": 4.0, "need": 3, "hull": 0,
		"text": "Drone sweep: a pirate scout drone is harassing miners on the rim of %s"},
	{"key": "wing", "name": "Wing patrol", "lead": "fighter", "escorts": ["fighter"], "tier": 1, "minutes": 5.0, "need": 3, "hull": 0,
		"text": "Wing patrol: a pair of Rustbanner raiders hunts the rim of %s"},
	{"key": "gunship", "name": "Gunship escort", "lead": "gunship", "escorts": ["fighter", "fighter"], "tier": 1, "minutes": 7.0, "need": 4, "hull": 1,
		"text": "Gunship escort: a raider gunship and its fighters camp past the rim of %s"},
	{"key": "strike", "name": "Corvette strike", "lead": "corvette", "escorts": ["gunship", "fighter", "fighter"], "tier": 2, "minutes": 9.0, "need": 4, "hull": 2,
		"text": "Corvette strike: break a Rustbanner corvette group off %s"},
	{"key": "warlord", "name": "Warlord hunt", "lead": "destroyer", "escorts": ["corvette", "gunship", "gunship", "fighter"], "tier": 3, "minutes": 28.0, "need": 0, "hull": 3,
		"text": "Warlord hunt: %s's destroyer battle group holds the rim of %s"},
]
const WARLORDS := ["Brann Ironjaw", "Mother Kessel", "Oru the Red", "Vexa Hallow", "Captain Dross"]
const TRAVEL_CAP := 1.6          # ladder pay rises with travel, but only so far
## v0.60: the five rungs are the five mission tiers (tiers.gd), Easy to
## Elite. The rungs keep their own ship gates and pay, tuned as the
## combat-first start (EXPECT says what each wants).
const TIER_SHOWN := [0, 1, 2, 3, 4]
const EXPECT := ["The starter ship", "The starter ship", "A ship you bought", "A medium (M) hull", "A large (L) hull"]

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"done": [0, 0, 0, 0, 0], "first": false}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func done(r: int) -> int:
	var d: Array = st().done
	return int(d[r]) if r >= 0 and r < d.size() else 0

## Highest rung (0-based) you may take right now.
func top() -> int:
	var t := 0
	for r in range(1, RUNGS.size()):
		if lock_text(r) == "":
			t = r
	return t

## Why a rung is shut ("" when it is open).
func lock_text(r: int) -> String:
	if r <= 0:
		return ""
	if r >= RUNGS.size():
		return "No such rung"
	var prev: Dictionary = RUNGS[r - 1]
	if done(r - 1) < int(prev.need):
		return "Finish %d %s contracts (%d/%d)" % [int(prev.need), str(prev.name), done(r - 1), int(prev.need)]
	var need := int(RUNGS[r].hull)
	if g.pay.rank() < need:
		return ["", "Needs a ship you bought (any S hull)", "Needs a medium (M) hull or bigger", "Needs a large (L) hull or bigger"][need]
	return ""

func unlocked(r: int) -> bool:
	return lock_text(r) == ""

## Rung pay tier: the warlord hunt pays at the late rate for capital owners.
## Combat contracts carry a hazard bonus over the plain rate, so the ladder
## stays the quicker start even against a starter with a mining wing.
const HAZARD := 1.1

func rung_pay(tier: int, minutes: float) -> float:
	return g.pay.tidy(g.pay.rate(tier) * minutes * HAZARD)

func pay_tier(r: int) -> int:
	var t := int(RUNGS[r].tier)
	if r == RUNGS.size() - 1:
		t = clampi(g.pay.rank(), t, 4)
	return t

# ------------------------------------------------------------------ offers

## A ladder contract for rung r. wi < 0 picks the site: rung 1 is on the
## planet you are at (no travel for the first fights), higher rungs on
## another open planet, preferring this system.
func make_offer(r: int, wi := -1) -> Dictionary:
	var c: Dictionary = g.S.contracts
	var rd: Dictionary = RUNGS[r]
	if wi < 0:
		if r == 0:
			wi = int(g.S.current)
		else:
			# the warlord holds out in another system when one is open
			var ws: Array = g.jobs.site_worlds(r == RUNGS.size() - 1)
			wi = int(ws[randi() % ws.size()])
	var id := int(c.get("next", 1))
	c.next = id + 1
	var travel := minf(TRAVEL_CAP, g.jobs.travel_mult(wi))
	var pt := pay_tier(r)
	var o := {"id": id, "faction": POSTER, "kind": "combat", "rung": r, "tier": TIER_SHOWN[r], "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "",
		"lead": str(rd.lead), "escorts": (rd.escorts as Array).duplicate(), "site": g.jobs.rim_pos(wi), "ship_id": -1, "wait": 0.0, "ladder": true}
	var place: String = g.jobs.place(wi) if wi != int(g.S.current) else str(g.db.planets[wi].name)
	if r == RUNGS.size() - 1:
		o.target = WARLORDS[randi() % WARLORDS.size()]
		o.text = str(rd.text) % [o.target, place]
	else:
		o.target = str(rd.name)
		o.text = str(rd.text) % place
	o.reward = {"credits": rung_pay(pt, float(rd.minutes) * travel), "items": {}, "rep": 4.0 + 2.0 * r}
	return o

func on_board(r: int) -> bool:
	for list in [g.S.contracts.offers, g.S.contracts.active]:
		for o in list:
			if str(o.get("kind", "")) == "combat" and int(o.get("rung", -1)) == r:
				return true
	return false

## Keep the ladder on the board: the highest open rung and (while you still
## need it) the one below, at the front of the list. Called by economy.step.
func ensure_offers():
	var t := top()
	for r in range(t, maxi(-1, t - 2), -1):
		if r < t and done(r) >= int(RUNGS[r].need):
			continue
		if not on_board(r):
			g.S.contracts.offers.push_front(make_offer(r))

## The first basic combat contract, on the board and (accept) taken, on the
## planet you are at. Returns the contract, or {} if the board is full.
func offer_first(accept := true) -> Dictionary:
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "combat" and int(o.get("rung", -1)) == 0:
			return o
	var o: Dictionary = {}
	for x in g.S.contracts.offers:
		if str(x.get("kind", "")) == "combat" and int(x.get("rung", -1)) == 0:
			o = x
			break
	if o.is_empty() or int(o.planet) != int(g.S.current):
		if not o.is_empty():
			g.S.contracts.offers.erase(o)
		o = make_offer(0, int(g.S.current))
		g.S.contracts.offers.push_front(o)
	st().first = true
	if accept and not g.economy.accept(int(o.id)):
		return {}
	return o

## economy.complete calls this for every finished contract.
func on_complete(o: Dictionary):
	if str(o.get("kind", "")) != "combat":
		return
	var r := int(o.get("rung", 0))
	var d: Array = st().done
	while d.size() < RUNGS.size():
		d.append(0)
	var before := top()
	d[r] = int(d[r]) + 1
	g.S.stats["ladder"] = int(g.S.stats.get("ladder", 0)) + 1
	if g.get("codex") != null:
		g.codex.on_ladder(o)
	if top() > before:
		var nx: Dictionary = RUNGS[top()]
		g.notify("Combat ladder: %s contracts are open on the mission board" % str(nx.name), Color("#ffd27a"))
		if g.goals:
			g.goals.toast("contract", "New combat rung: " + str(nx.name), "Open Contracts (%s)" % g.controls.label("win_contracts"), Color("#ffd27a"))
	elif r + 1 < RUNGS.size() and d[r] == int(RUNGS[r].need):
		var why := lock_text(r + 1)
		if why != "":
			g.notify("Combat ladder: %s next. %s" % [str(RUNGS[r + 1].name), why], Color("#ffd27a"))

# ------------------------------------------------------------------ board

## One line per rung for the mission board: name, progress and lock.
func board_rows() -> Array:
	var out: Array = []
	for r in range(RUNGS.size()):
		var rd: Dictionary = RUNGS[r]
		var lk := lock_text(r)
		var prog := ("%d/%d done" % [mini(done(r), int(rd.need)), int(rd.need)]) if int(rd.need) > 0 else ("%d done" % done(r))
		out.append({"rung": r, "name": str(rd.name), "tier": int(TIER_SHOWN[r]), "open": lk == "", "lock": lk, "progress": prog,
			"pay": rung_pay(pay_tier(r), float(rd.minutes))})
	return out

## The hint shown to a pilot who has not fought a contract yet.
func start_hint() -> String:
	if done(0) > 0 or int(g.S.contracts.get("done", 0)) > 0:
		return ""
	return "New here? Start with a Drone sweep: a short fight close to home that pays well and opens harder combat work."
