extends RefCounted
## The job that takes your name off a law's list after you broke out of its
## prison (careers/law.gd, `escaped`). Reached as g.records. While you are on
## the run the Wristlink's Contracts page always has it, wherever you are: you
## can't dock where they would see you. It is an after-hours break-in
## (planets/after_hours.gd) in the nearest city under that law, never above what
## you can take on, and it pays nothing: the Concord's records office, where you
## delete your file, or a Clan counting house, where you burn your page in the
## debt book. The Swarm keeps your scent in a nest instead (stations/vharr_nest.gd,
## `sv` "scent"): that one is in space, near the closest world it doesn't rule. Done, the record is gone (law.wipe_file()). Arrested again, the
## job lapses.
##
## A contract of it carries m.file, the law whose file it is (a key of JOBS).

const JOBS := {
	"concord": {"sv": "records", "foe": "guard", "name": "Delete your file: %s",
		"desc": "Your file sits on one terminal on the top floor of the records office in %s. While it's there you're wanted in all Concord space, whatever you pay. Go in at night by any of three ways and delete it. If the alarm goes, the police are there in a minute and a half."},
	"clans": {"sv": "tally", "foe": "rust", "name": "Burn your page: %s",
		"desc": "What you still owe is written in the debt book on the top floor of the counting house in %s. While that page is there you're wanted in all Clan space, whatever you pay. Go in at night by any of three ways and burn it. If the alarm goes, more of them are there in a minute and a half."},
	"swarm": {"sv": "scent", "foe": "husk", "name": "Lose your scent: %s",
		"desc": "A nest remembers in glass. The one in %s has your scent in it, and while it does every Vharr alive will hunt you. Go in, smash the glass in its royal chamber and get back to your ship. They'll all hear it break."}}
const KEEP := ["id", "type", "illegal", "tier", "wi", "seed", "site", "site_key"]

var g
var slips := {}                  # law -> what the page shows: {m, n, S}

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func needed(k: String) -> bool:
	return g.law.st().get("escaped", {}).has(k) and not g.law.in_prison()

func mine(m: Dictionary) -> bool:
	return str(m.get("file", "")) != ""

## The job as it stands: one place for each time you escape.
func offer(k: String) -> Dictionary:
	var n := int(g.law.st().get("escapes", 0))
	var slip: Dictionary = slips.get(k, {})
	if not slip.is_empty() and is_same(slip.S, g.S) and int(slip.n) == n:
		return slip.m
	if k == "swarm":
		return _nest(n)
	var best := -1
	var bd := 999
	for si in g.law.wide_systems(k):
		for x in g.sites.sites_in_system(si):
			if str(x.kind) == "city" and not x.get("story", false):
				var d: int = g.jobs.jumps(int(g.S.current), g.sites.planet_of(x))
				if d < bd:
					bd = d
					best = si
				break
	if best < 0:
		return {}
	var was: Dictionary = g.ground.street_offer(best, n, "afterhours")
	if was.is_empty():
		return {}
	return _slip(k, n, was)

## The nest that remembers you.
func _nest(n: int) -> Dictionary:
	var best := -1
	var bd := 999
	for si in range(g.db.systems.size()):
		if g.authority.key_of(si) != "swarm" and g.universe.station_planet(si) >= 0:
			var d: int = g.jobs.jumps(int(g.S.current), g.universe.station_planet(si))
			if d < bd:
				bd = d
				best = si
	if best < 0:
		return {}
	var was: Dictionary = g.ground.deep_offer(best, n, "nest", false, "heart")
	was.wi = g.universe.station_planet(best)
	return _slip("swarm", n, was)

func _slip(k: String, n: int, was: Dictionary) -> Dictionary:
	var m := {}
	for f in KEEP:
		if was.has(f):
			m[f] = was[f]
	var j: Dictionary = JOBS[k]
	m.sv = str(j.sv)
	m.foe = str(j.foe)
	m.file = k
	m.reward = 0.0
	m.name = str(j.name) % str(m.site)
	m.desc = str(j.desc) % str(m.site)
	while int(m.tier) > 1 and g.ground.tier_lock(m) != "":
		m.tier = int(m.tier) - 1
	slips[k] = {"m": m, "n": n, "S": g.S}
	return m

func take(k := "concord") -> bool:
	var m := offer(k)
	if m.is_empty() or not needed(k) or not g.ground.give(m):
		return false
	slips.erase(k)
	return true

## Its rows on the Contracts page (ui/app_contracts.gd).
func entries(app) -> Array:
	var out: Array = []
	if mine(g.ground.active()):
		return out
	for k: String in JOBS:
		var m := offer(k) if needed(k) else {}
		if m.is_empty():
			continue
		var e: Dictionary = app._e("records" if k == "concord" else "records_" + k, "onfoot", str(m.name), "A clean record", g.ground.place_name(m), false)
		e.desc = str(m.desc)
		e.log = g.ground.log_key(m)
		e.tier = int(m.tier) - 1
		e.foot = true
		e.gm = m
		e.sig = true
		e.jumps = g.jobs.jumps(int(g.S.current), int(m.wi))
		if not g.ground.active().is_empty():
			e.lock = "Finish your on-foot contract first"
		else:
			e.accept = func():
				if take(k):
					g.notify("Contract accepted: " + str(m.name), Color("#8fe07a"))
		out.append(e)
	return out

## They have you again: what is on file is the least of it.
func lapse(by: String):
	slips.clear()
	if str(g.ground.active().get("file", "")) == by:
		g.ground.abandon()

func _on_contract(info: Dictionary):
	if str(info.get("kind", "")) != "ground" or str(info.get("file", "")) == "":
		return
	if str(info.get("state", "")) == "done":
		g.law.wipe_file(str(info.file))
