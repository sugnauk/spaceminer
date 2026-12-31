extends Node
## Ship rentals (v0.25, ticket #57): fly a hull you don't own for a fixed
## time, booked at the Ship Sales Hall. A rental costs SHARE of the hull's
## price per in-game hour (HOUR_S seconds of play) for 1 to MAX_HOURS hours.
## One rental at a time; renting the same hull again extends it.
##
## While rented the hull sits in S.hull_owned (so saves keep it and every
## flight system treats it as yours) and S.rentals.active records it, which
## is what makes it rented: it can't be insured, painted or modded, and the
## sales hall won't sell it on. When the time runs out the hull goes back on
## its own: at once if you're docked, otherwise you get a warning and keep
## flying it until you next dock (the grace period). Losing a rented hull
## costs PENALTY of its price and you get your previous ship back.
##
## Reached as g.purchases.rentals. A Node (a child of the game) so expiry is
## checked every frame wherever you are.

const SHARE := 0.02              # of the price, per in-game hour
const HOUR_S := 300.0            # seconds of play per in-game hour
const MIN_HOURS := 1
const MAX_HOURS := 24
const PENALTY := 0.5             # of the price, when a rented hull is destroyed

var g
var check_t := 0.0

func _init(game):
	g = game
	name = "Rentals"

## S.rentals, created on first use (older saves load unchanged).
func st() -> Dictionary:
	if not g.S.has("rentals") or not g.S.rentals is Dictionary:
		g.S["rentals"] = {"active": {}, "count": 0, "penalties": 0.0}
	return g.S.rentals

func active() -> Dictionary:
	return st().get("active", {})

func has_active() -> bool:
	return not active().is_empty()

func is_rented(i: int) -> bool:
	var a := active()
	return not a.is_empty() and int(a.hull) == i

func now() -> float:
	return float(g.S.get("play_time", 0.0))

## Seconds of play left on the rental (0 once it has run out).
func time_left() -> float:
	var a := active()
	return maxf(0.0, float(a.until) - now()) if not a.is_empty() else 0.0

## In-game hours left, rounded up, for labels.
func hours_left() -> int:
	return ceili(time_left() / HOUR_S)

func expired() -> bool:
	return has_active() and now() >= float(active().until)

func fee(i: int, hours: int) -> float:
	return roundf(float(g.hull_cost(i)) * SHARE * float(clampi(hours, MIN_HOURS, MAX_HOURS)))

func penalty(i: int) -> float:
	return roundf(float(g.hull_cost(i)) * PENALTY)

## Why a hull can't be rented for that long ("" = it can).
func lock(i: int, hours: int) -> String:
	if i < 0 or i >= g.db.data.HULLS.size():
		return "Unknown ship"
	if hours < MIN_HOURS or hours > MAX_HOURS:
		return "Rent for 1 to 24 hours"
	if g.S.hull_owned.has(i) and not is_rented(i):
		return "You already own this ship"
	if float(g.db.hull(i).get("price", 0)) <= 0.0:
		return "Not for hire"
	if g.hull_lock(i) != "" and not is_rented(i):
		return "Not for hire"
	if has_active() and not is_rented(i):
		return "Return your %s first" % g.db.hull(int(active().hull)).name
	if float(g.S.credits) < fee(i, hours):
		return "Not enough credits"
	return ""

## Rent hull i for some in-game hours (or extend the rental you have).
func rent(i: int, hours: int) -> bool:
	if lock(i, hours) != "":
		return false
	var c := fee(i, hours)
	if is_rented(i):
		g.S.credits = float(g.S.credits) - c
		var a := active()
		a.until = maxf(float(a.until), now()) + float(hours) * HOUR_S
		a.hours = int(a.hours) + hours
		a.fee = float(a.fee) + c
		a.warned = false
		g.notify("%s rental extended by %dh" % [g.db.hull(i).name, hours], Color("#8fe07a"))
		return true
	var prev := int(g.S.hull_id)
	g.S.hull_owned.append(i)
	g.S.hull_id = i
	g.ship.compute()
	if g.total(g.S.cargo) > int(g.ship.st.cap):
		g.S.hull_id = prev
		g.S.hull_owned.erase(i)
		g.ship.compute()
		g.notify("Unload your cargo before renting a smaller hold")
		return false
	g.S.credits = float(g.S.credits) - c
	st().active = {"hull": i, "prev": prev, "start": now(), "until": now() + float(hours) * HOUR_S,
		"hours": hours, "fee": c, "warned": false}
	st().count = int(st().get("count", 0)) + 1
	g.rebuild_companions()
	g.audio.play("upgrade", Vector2.ZERO)
	g.notify("%s rented for %dh: it goes back on its own when the time is up" % [g.db.hull(i).name, hours], Color("#8fe07a"))
	return true

## Buy the hull you are renting: full price, and it stays yours.
func buy_out(i: int) -> bool:
	if not is_rented(i):
		return false
	var c := float(g.hull_cost(i))
	if not g.industry.pay(c, {}):
		return false
	st().active = {}
	g.logbook.came(i, "You rented it, liked it and bought it for ₢%s." % g.fmt(c))
	g.audio.play("upgrade", Vector2.ZERO)
	return true

## Hand the rented hull back and fly your previous ship again.
func give_back(why := "returned"):
	var a := active()
	if a.is_empty():
		return
	var i := int(a.hull)
	st().active = {}
	g.S.hull_owned.erase(i)
	if g.purchases != null and g.purchases.refit != null:
		g.purchases.refit.strip(i)
	if int(g.S.hull_id) == i:
		var prev := int(a.get("prev", g.db.starter))
		if not g.S.hull_owned.has(prev):
			prev = g.db.starter
		if not g.S.hull_owned.has(g.db.starter):
			g.S.hull_owned.append(g.db.starter)
		g.S.hull_id = prev
		g.ship.compute()
		g.rebuild_companions()
	var nm: String = g.db.hull(i).name
	match why:
		"expired":
			g.notify("Your %s rental is over: it has gone back and your %s is waiting" % [nm, g.db.hull(int(g.S.hull_id)).name], Color("#ffc457"))
		"lost":
			pass
		_:
			g.notify("%s returned to the sales hall" % nm, Color("#a7e2d6"))

## The rented hull was destroyed (purchases.lose_uninsured): charge the
## penalty, give your previous ship back and return the hull's name.
func on_lost() -> String:
	var a := active()
	if a.is_empty():
		return ""
	var i := int(a.hull)
	var p := penalty(i)
	g.S.credits = maxf(0.0, float(g.S.credits) - p)
	st().penalties = float(st().get("penalties", 0.0)) + p
	var nm: String = g.db.hull(i).name
	give_back("lost")
	g.notify("Rented %s lost: ₢%s penalty (half its price)" % [nm, g.fmt(p)], Color("#ff6b4a"))
	return nm

## True when you're inside a station: the hangar, the concourse or the hall.
func docked() -> bool:
	var ex = g.get("exchange")
	if ex != null and ex.has_method("inside") and ex.inside():
		return true
	var sc = g.get("scenes")
	return sc != null and sc.has_method("in_mode") and sc.in_mode() and str(sc.mode) in ["sales_hall", "station_interior"]

## Expiry: back at once when docked, else warn once and wait for the dock.
func tick():
	if g.S.is_empty() or not has_active() or not expired():
		return
	if docked():
		give_back("expired")
		return
	var a := active()
	if not bool(a.get("warned", false)):
		a.warned = true
		var msg := "Your %s rental has run out. Dock at any station to hand it back" % g.db.hull(int(a.hull)).name
		if g.get("combat") != null and g.combat.has_method("alert"):
			g.combat.alert(msg, Color("#ffc457"))
		else:
			g.notify(msg, Color("#ffc457"))

func _process(dt: float):
	check_t += dt
	if check_t < 0.5 or g == null or g.S.is_empty():
		return
	check_t = 0.0
	tick()
