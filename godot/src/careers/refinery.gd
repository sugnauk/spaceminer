extends RefCounted
## Refining your ore at a station (g.refinery). Hand over a load of raw ore and
## fetch it later as fewer, better units: more ore fits in the hold, and it sells
## for more than the raw load would have. Two ways: quick, with a lot of waste, or
## slow. Refining only ever makes less ore, never more.
##
## A batch waits at its station until you take it: {si, i (ore), raw, n (units you
## get), add (CR on top of their market price), t0, ready, how}. Refined units in
## the hold are plain ore of their kind with their extra pay noted in st().got, as
## clean ore is (industry.gd). Shown on the trade terminal (ui/ui_career.gd).

const WAYS := {
	"quick": {"name": "Quick", "t": 120.0, "keep": 0.5, "pay": 1.1},
	"slow": {"name": "Slow", "t": 600.0, "keep": 0.65, "pay": 1.35},
}
const MOST := 3                       # batches at one station
const LEAST := 4                      # units worth firing it up for

var store_key := "refinery"
var store_version := 1

var g
var tick := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"batches": [], "got": {}}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func batches(si: int) -> Array:
	return st().batches.filter(func(b): return int(b.si) == si)

func left(b: Dictionary) -> float:
	return maxf(0.0, float(b.ready) - float(g.S.play_time))

## Refined units of ore i aboard, and what they pay on top.
func refined(i: int) -> Dictionary:
	var r: Dictionary = st().got.get(str(i), {})
	if r.is_empty():
		return {"n": 0, "add": 0.0}
	var n := mini(int(r.n), int(g.S.cargo[i]))
	return {"n": n, "add": float(r.add) * n / maxf(1.0, float(r.n))}

func extra(i: int) -> float:
	return float(refined(i).add)

func sold(i: int):
	st().got.erase(str(i))

## Raw units of ore i aboard.
func raw(i: int) -> int:
	return int(g.S.cargo[i]) - int(refined(i).n)

## What refining all the raw ore i would give: {raw, n, cr (what it sells for
## here afterwards), was (what it sells for now), t}.
func plan(i: int, how: String) -> Dictionary:
	var w: Dictionary = WAYS[how]
	var n := raw(i)
	var each: float = g.industry.market_price(i, n)
	var was: float = each * n + g.industry.clean_extra(i)
	return {"raw": n, "n": int(floor(n * float(w.keep))), "was": was, "cr": was * float(w.pay), "t": float(w.t)}

func lock(i: int) -> String:
	if not g.merchant.docked() or not g.universe.has_station(int(g.S.current)):
		return "Dock at a station to refine"
	if raw(i) < LEAST:
		return "Too little raw ore to refine"
	if batches(g.merchant.here_si()).size() >= MOST:
		return "The refinery is full: take a batch out first"
	return ""

func start(i: int, how: String) -> bool:
	if not WAYS.has(how) or lock(i) != "":
		return false
	var p := plan(i, how)
	g.S.cargo[i] = int(g.S.cargo[i]) - int(p.raw)
	if g.S.get("clean_ore") is Dictionary:
		g.S.clean_ore.erase(str(i))
	var b := {"si": g.merchant.here_si(), "i": i, "raw": int(p.raw), "n": int(p.n), "how": how, "t0": float(g.S.play_time),
		"add": maxf(0.0, float(p.cr) - g.industry.market_price(i, int(p.n)) * int(p.n)), "ready": float(g.S.play_time) + float(p.t)}
	st().batches.append(b)
	g.audio.play("crunch", Vector2.ZERO)
	if not g.smoke:
		g.notify("%d %s went into the refinery" % [int(p.raw), g.db.res(i).name], Color("#ffd27a"))
	return true

func room() -> int:
	return maxi(0, int(g.ship.st.cap) - int(g.total(g.S.cargo)))

func take_lock(b: Dictionary) -> String:
	if not g.merchant.docked() or g.merchant.here_si() != int(b.si):
		return "It is at %s" % g.universe.station_name(int(b.si))
	if left(b) > 0.0:
		return "Not ready yet"
	return "Your hold is full" if room() < int(b.n) else ""

func take(b: Dictionary) -> bool:
	if take_lock(b) != "" or not st().batches.has(b):
		return false
	var i := int(b.i)
	var had := refined(i)
	st().batches.erase(b)
	g.S.cargo[i] = int(g.S.cargo[i]) + int(b.n)
	st().got[str(i)] = {"n": int(had.n) + int(b.n), "add": float(had.add) + float(b.add)}
	g.audio.play("collect", Vector2.ZERO)
	return true

func step(dt: float):
	tick -= dt
	if tick > 0.0:
		return
	tick = 1.0
	for b in st().batches:
		if not b.get("told", false) and left(b) <= 0.0:
			b.told = true
			if not g.smoke:
				g.notify("Refined %s is ready at %s" % [g.db.res(int(b.i)).name, g.universe.station_name(int(b.si))], Color("#8fe07a"))
