extends RefCounted
## The job that takes your name off the Concord's list after you broke out of
## Gravelock (careers/law.gd, `escaped`). Reached as g.records. While you are on
## the run the Wristlink's Contracts page always has it, wherever you are: you
## can't dock where the Concord would see you. It is an after-hours break-in
## (planets/after_hours.gd, sv "records") at the records office of the nearest
## Concord city, never above what you can take on, and it pays nothing. Done,
## the file is gone (law.wipe_file()). Arrested again, the job lapses.
##
## A contract of it carries m.file, the law whose file it is.

const LAW := "concord"
const KEEP := ["id", "type", "illegal", "foe", "tier", "wi", "seed", "site", "site_key"]
const DESC := "Your file sits on one terminal on the top floor of the records office in %s. While it's there you're wanted in all Concord space, whatever you pay. Go in at night by any of three ways and delete it. If the alarm goes, the police are there in a minute and a half."

var g
var slip := {}                   # what the page shows: {m, n, S}

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func needed() -> bool:
	return g.law.st().get("escaped", {}).has(LAW) and not g.law.in_prison()

func mine(m: Dictionary) -> bool:
	return str(m.get("file", "")) != ""

## The job as it stands: one place for each time you escape.
func offer() -> Dictionary:
	var n := int(g.law.st().get("escapes", 0))
	if not slip.is_empty() and is_same(slip.S, g.S) and int(slip.n) == n:
		return slip.m
	var best := -1
	var bd := 999
	for si in g.law.wide_systems(LAW):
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
	var m := {}
	for k in KEEP:
		m[k] = was[k]
	m.sv = "records"
	m.file = LAW
	m.reward = 0.0
	m.name = "Delete your file: %s" % str(m.site)
	m.desc = DESC % str(m.site)
	while int(m.tier) > 1 and g.ground.tier_lock(m) != "":
		m.tier = int(m.tier) - 1
	slip = {"m": m, "n": n, "S": g.S}
	return m

func take() -> bool:
	var m := offer()
	if m.is_empty() or not needed() or not g.ground.give(m):
		return false
	slip = {}
	return true

## Its row on the Contracts page (ui/app_contracts.gd).
func entries(app) -> Array:
	if not needed() or mine(g.ground.active()):
		return []
	var m := offer()
	if m.is_empty():
		return []
	var e: Dictionary = app._e("records", "onfoot", str(m.name), "A clean record", g.ground.place_name(m), false)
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
			if take():
				g.notify("Contract accepted: " + str(m.name), Color("#8fe07a"))
	return [e]

## They have you again: what is on file is the least of it.
func lapse():
	slip = {}
	if mine(g.ground.active()):
		g.ground.abandon()

func _on_contract(info: Dictionary):
	if str(info.get("kind", "")) != "ground" or str(info.get("file", "")) == "":
		return
	if str(info.get("state", "")) == "done":
		g.law.wipe_file(str(info.file))
