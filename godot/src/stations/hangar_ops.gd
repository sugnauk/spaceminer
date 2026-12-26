extends RefCounted
## v0.158 hangar life and bay services (hangar.gd): what makes a hangar deck
## feel worked in, and the terminal that runs your bay.
##
##  * The bay services terminal stands on the walkway at the foot of your
##    bay (vx_int_hangar_terminal). It shows your ship's state and the deck's
##    traffic board, and sends the ground crew out: a repair crew fixes the
##    whole ship (the station repair price; fixing spots yourself aboard
##    stays cheaper), a munitions run rearms it, the fuel cart fills the
##    drive tank. The work is paid up front and done when the crew finish;
##    launching or leaving first finishes it at once (flush()).
##  * Ground crew: after you land, the fuel cart drives out to your ship with
##    a crew hand and hoses it down; repair crews weld at your stern (sparks).
##  * Traffic pilots: before a parked ship leaves, its pilot walks out from
##    the lift and boards; after one lands its pilot walks off to the lift
##    and a crew hand looks it over. At your base nobody else comes and goes.
##  * The deck PA: a line at the top of the screen when ships are cleared
##    in or out and when your crew finish.
##
## Station and home hangars only (not moored outside, not aboard).

const Folk := preload("res://src/onfoot/folk.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const CrewLook := preload("res://src/onfoot/crew_look.gd")
const Char := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

const T := 24.0
const CREW_SPEED := 46.0
const PILOT_SPEED := 52.0
const CART_SPEED := 40.0
const REPAIR_T := 9.0
const REARM_T := 5.0
const FUEL_T := 6.0
const PA_T := 5.5
const BOARD_MAX := 40.0         # a pilot who takes longer than this just launches

var room
var g
var on := false
var term_p := Vector2.INF       # the terminal (room space), INF when none
var post := Vector2.ZERO        # where your bay's crew wait on the walkway
var cart := {}                  # your bay's fuel cart: {p, home, path, face}
var crew: Array = []            # {p, path, face, walk, job, work, t, done}
var pilots: Array = []          # {p, path, face, walk, tr, board, t}
var orders: Array = []          # paid work under way: {kind, left}
var pa: Array = []              # [{text, t}] newest last

func _init(r):
	room = r
	g = r.g
	on = not r.external and not r.aboard

## Lay out the terminal and the crew post at the foot of your bay (called
## from hangar.build(), so its props light and bake with the rest).
func build():
	if not on:
		return
	var b: Dictionary = room.bays[room.bay]
	var c: Vector2 = room.bay_centre(room.bay)
	var bw := float(b.w)
	var by := float(room.BAY_D)
	term_p = Vector2(c.x + minf(4.2, bw * 0.5 - 1.6) * T, (by + 0.9) * T)
	room.props.append(["vx_int_hangar_terminal", term_p, 0.0, room.SLOT, 0.0, term_p.y])
	room.solids.append(Rect2(term_p - Vector2(10, 6), Vector2(20, 12)))
	room.lamps.append(term_p + Vector2(0, 0.6 * T))
	post = Vector2(c.x + minf(6.0, bw * 0.5 - 0.8) * T, (by + 2.6) * T)
	var home_p := Vector2((float(b.x0) + bw - 1.1) * T, (by - 1.9) * T)
	cart = {"p": home_p, "home": home_p, "path": [], "face": 0.0}
	# a service rack at the walkway end of each bay divider, facing the deck
	var edges: Array = room.edges()
	var k := 0
	for e in edges:
		var x := float(e)
		if x < room.spec.side + 1.0 or x > room.W - room.spec.side - 1.0:
			continue
		var q := Vector2(x * T, (by + 0.7) * T)
		if term_p.distance_to(q) < 2.5 * T:
			continue
		room.props.append(["vx_int_tool_wall", q, 0.0, room.SLOT, 0.0, q.y])
		room.solids.append(Rect2(q - Vector2(22, 5), Vector2(44, 10)))
		var lk := q + Vector2((1.25 if k % 2 == 0 else -1.25) * T, 0)
		room.props.append(["vx_int_locker", lk, 0.0, room.SLOT, 0.0, lk.y])
		room.solids.append(Rect2(lk - Vector2(8, 5), Vector2(16, 10)))
		k += 1

## The spot beside your ship's stern where the crew work.
func service_p(side := 1.0) -> Vector2:
	return room.ramp_low() + Vector2(side * 1.7 * T, -0.2 * T)

# ------------------------------------------------------------------ orders

func ordered(kind: String) -> bool:
	for o in orders:
		if str(o.kind) == kind:
			return true
	return false

func repair_cost() -> float:
	return g.pilot.repair_cost() if g.get("pilot") != null else 0.0

## What a full rearm costs (missiles and flares you can afford).
func rearm_cost() -> float:
	return rearm_price(g)

static func rearm_price(g) -> float:
	if g.get("pilot") == null:
		return 0.0
	var pl = g.pilot
	var s: Dictionary = pl.st()
	var rounds: float = g.sguns.rearm_cost() if g.get("sguns") != null else 0.0
	return maxi(0, pl.missiles_max() - int(s.missiles)) * pl.MISSILE_PRICE + maxi(0, pl.flares_max() - int(s.flares)) * pl.FLARE_PRICE + rounds

func fuel_cost() -> float:
	return fuel_price(g)

## Filling the drive tank here (-1: no fuel sold).
static func fuel_price(g) -> float:
	var u = g.get("universe")
	if u == null or g.get("fuel") == null:
		return 0.0
	var si: int = g.db.system_of(int(g.S.current))
	if not g.fuel.sells(si):
		return -1.0
	return maxf(0.0, u.DRIVE_TANK - u.drive()) * g.fuel.unit_price(si, 1.0)

## Send the repair crew: paid now, fixed when they finish.
func order_repair() -> bool:
	var c := repair_cost()
	if ordered("repair") or c <= 0.0 or float(g.S.credits) < c:
		return false
	g.S.credits = float(g.S.credits) - c
	orders.append({"kind": "repair", "left": REPAIR_T})
	send_crew("repair", 2, REPAIR_T)
	g.notify("Repair crew on the way: -%s CR" % g.fmt(c), Color("#ffd27a"))
	return true

func order_rearm() -> bool:
	if ordered("rearm") or rearm_cost() <= 0.0:
		return false
	var spent: float = g.pilot.rearm()
	if spent <= 0.0:
		return false
	orders.append({"kind": "rearm", "left": REARM_T})
	send_crew("rearm", 1, REARM_T)
	g.notify("Munitions loaded: -%s CR" % g.fmt(spent), Color("#ffd27a"))
	return true

func order_fuel() -> bool:
	if ordered("fuel") or fuel_cost() <= 0.0:
		return false
	var spent: float = g.universe.refuel_drive(1.0)
	if spent <= 0.0:
		return false
	g.S.fuel = g.fuel.cap()
	orders.append({"kind": "fuel", "left": FUEL_T})
	send_cart()
	g.notify("Drive tank filled: -%s CR" % g.fmt(spent), Color("#9fe8ff"))
	return true

## Work that's paid for but not done yet happens at once (you're launching
## or leaving the deck).
func flush():
	for o in orders:
		_done(str(o.kind), false)
	orders.clear()

func _done(kind: String, say := true):
	match kind:
		"repair":
			if g.get("pilot") != null:
				g.pilot.repair_now()
			if say:
				announce("Bay %02d · repair crew done: your ship is good as new" % (room.bay + 1))
		"rearm":
			if say:
				announce("Bay %02d · munitions loaded" % (room.bay + 1))
		"fuel":
			if say:
				announce("Bay %02d · drive tank full" % (room.bay + 1))

## After you land: the fuel cart and a hand come out to your ship.
func arrived():
	if not on:
		return
	send_cart()
	send_crew("hose", 1, FUEL_T)
	announce("%s · welcome aboard. Bay %02d is yours" % [str(room.opts.get("label", "Hangar")).capitalize(), room.bay + 1])

func send_crew(job: String, n: int, work: float):
	for i in range(n):
		var side := 1.0 if i % 2 == 0 else -1.0
		var to := service_p(side) + Vector2(0, 0.3 * T * i)
		if job == "hose":
			to = service_p(1.0) + Vector2(0.9 * T, 0.5 * T)
		var start := post + Vector2(0.6 * T * i, 0)
		crew.append({"p": start, "path": [Vector2(to.x, post.y), to, Vector2(to.x, post.y), start], "face": -PI * 0.5,
			"walk": 0.0, "job": job, "work": work, "t": -0.4 * i})

func send_cart():
	if cart.is_empty():
		return
	var to := service_p(1.0) + Vector2(1.2 * T, -0.6 * T)
	cart.path = [to]
	cart.wait = FUEL_T + 1.5

# ------------------------------------------------------------ traffic life

## A parked traffic ship is due out: its pilot walks out from the lift.
func board(tr: Dictionary):
	if not on or room.home:
		tr.state = "launching"
		tr.k = 0.0
		return
	var c: Vector2 = room.bay_centre(int(tr.bay))
	var foot := Vector2(c.x + 0.6 * T, (room.BAY_D - 3.2) * T)
	var lp: Vector2 = room.lift_near(c).front()
	tr.state = "boarding"
	pilots.append({"p": lp, "path": [Vector2(lp.x, (room.BAY_D + 1.6) * T), Vector2(foot.x, (room.BAY_D + 1.6) * T), foot],
		"face": -PI * 0.5, "walk": 0.0, "tr": tr, "board": true, "t": 0.0, "who": str(tr.get("guest", {}).get("who", "")), "captain": int(tr.get("captain", -1))})

## A traffic ship just landed: its pilot heads for the lift, a hand checks it.
func landed(tr: Dictionary):
	if not on or room.home:
		return
	var c: Vector2 = room.bay_centre(int(tr.bay))
	var foot := Vector2(c.x - 0.6 * T, (room.BAY_D - 3.2) * T)
	var lp: Vector2 = room.lift_near(c).front()
	pilots.append({"p": foot, "path": [Vector2(foot.x, (room.BAY_D + 1.6) * T), Vector2(lp.x, (room.BAY_D + 1.6) * T), lp],
		"face": PI * 0.5, "walk": 0.0, "tr": null, "board": false, "t": 0.0, "who": str(tr.get("guest", {}).get("who", "")), "captain": int(tr.get("captain", -1))})
	var spot := Vector2(c.x + 1.4 * T, (room.BAY_D - 3.0) * T)
	var start := Vector2(c.x + 3.0 * T, (room.BAY_D + 2.4) * T)
	crew.append({"p": start, "path": [Vector2(spot.x, start.y), spot, Vector2(spot.x, start.y), start], "face": -PI * 0.5,
		"walk": 0.0, "job": "check", "work": 6.0, "t": 1.5})
	announce("%s %02d · %s down and clamped" % [pad_word(int(tr.bay)), int(tr.bay) + 1, ship_name(tr)])

func cleared_out(tr: Dictionary):
	if on and not room.home:
		announce("%s %02d · %s cleared for departure" % [pad_word(int(tr.bay)), int(tr.bay) + 1, ship_name(tr)])

func inbound(tr: Dictionary):
	if on and not room.home:
		announce("%s %02d · inbound %s, keep the bay clear" % [pad_word(int(tr.bay)), int(tr.bay) + 1, ship_name(tr)])

func pad_word(b: int) -> String:
	return "Pad" if str(room.bays[b].cls) == "S" and room.size == "S_pad" else "Bay"

func ship_name(tr: Dictionary) -> String:
	if tr.has("captain"):
		return "the " + str(g.captains.who(int(tr.captain)).ship)
	return str(tr.guest.name) if tr.has("guest") else hull_name(str(tr.model))

func hull_name(m: String) -> String:
	var key := m.trim_prefix("vx_ship_")
	if g != null and g.get("db") != null:
		for h in g.db.data.HULLS:
			if str(h.key) == key:
				return str(h.name)
	return key.capitalize()

func announce(text: String):
	pa.append({"text": text, "t": 0.0})
	while pa.size() > 2:
		pa.pop_front()

## The PA line showing now ("" for none) and its fade (0..1).
func pa_line() -> Array:
	if pa.is_empty():
		return ["", 0.0]
	var e: Dictionary = pa.back()
	var a := clampf(minf(float(e.t) * 4.0, (PA_T - float(e.t)) * 1.5), 0.0, 1.0)
	return [str(e.text), a]

# -------------------------------------------------------------------- step

func step(dt: float):
	if not on:
		return
	for e in pa:
		e.t = float(e.t) + dt
	while not pa.is_empty() and float(pa[0].t) > PA_T:
		pa.pop_front()
	for o in orders:
		o.left = float(o.left) - dt
	for o in orders.duplicate():
		if float(o.left) <= 0.0:
			orders.erase(o)
			_done(str(o.kind))
	_step_cart(dt)
	for c in crew.duplicate():
		if _walk(c, dt, CREW_SPEED):
			crew.erase(c)
	for p in pilots.duplicate():
		p.t = float(p.t) + dt
		var tr = p.tr
		if _walk(p, dt, PILOT_SPEED) or (tr != null and float(p.t) > BOARD_MAX):
			pilots.erase(p)
			if tr != null and str(tr.state) == "boarding":
				tr.state = "launching"
				tr.k = 0.0
				cleared_out(tr)

## Walk a path. A crew hand works c.work seconds once it reaches the
## second point of its path (its spot by the ship). True once the path is
## done (they've walked off the deck).
func _walk(c: Dictionary, dt: float, speed: float) -> bool:
	c.t = float(c.t) + dt
	if float(c.t) < 0.0:
		return false
	var path: Array = c.path
	if path.is_empty():
		return true
	if bool(c.get("at_work", false)):
		c.work = float(c.work) - dt
		c.moving = false
		if float(c.work) > 0.0:
			return false
		c.at_work = false
	var to: Vector2 = path[0]
	var d: Vector2 = to - (c.p as Vector2)
	var stp := speed * dt
	c.moving = true
	if d.length() <= stp:
		c.p = to
		path.pop_front()
		c.leg = int(c.get("leg", 0)) + 1
		if c.has("work") and int(c.leg) == 2 and float(c.work) > 0.0:
			c.at_work = true
			c.face = service_face(c)
		return path.is_empty()
	c.p = (c.p as Vector2) + d.normalized() * stp
	c.face = lerp_angle(float(c.face), d.angle(), minf(1.0, dt * 10.0))
	c.walk = float(c.walk) + stp
	return false

func service_face(c: Dictionary) -> float:
	return -PI * 0.5 if str(c.job) == "check" else (PI if float((c.p as Vector2).x) > room.ramp_low().x else 0.0)

func _step_cart(dt: float):
	if cart.is_empty():
		return
	if float(cart.get("wait", 0.0)) > 0.0 and (cart.path as Array).is_empty():
		cart.wait = float(cart.wait) - dt
		if float(cart.wait) <= 0.0:
			cart.path = [cart.home]
		return
	if (cart.path as Array).is_empty():
		return
	var to: Vector2 = cart.path[0]
	var d: Vector2 = to - (cart.p as Vector2)
	var stp := CART_SPEED * dt
	if d.length() <= stp:
		cart.p = to
		cart.path.pop_front()
	else:
		cart.p = (cart.p as Vector2) + d.normalized() * stp
		cart.face = lerp_angle(float(cart.face), d.angle() if d.x >= 0.0 else d.angle() + PI, minf(1.0, dt * 6.0))

## Busy: anything out on your bay (tests and the HUD read it).
func busy() -> bool:
	return not orders.is_empty()

# -------------------------------------------------------------------- draw

func draw(v, t: float):
	if not on:
		return
	if not cart.is_empty() and room.visible_at(cart.p, 40.0):
		v.put("vx_int_fuel_cart", cart.p, float(cart.face), 1.0, room.tint(room.SLOT), room.floor_z(cart.p), (cart.p as Vector2).y)
		if float(cart.get("wait", 0.0)) > 0.0 and (cart.path as Array).is_empty():
			v.add_light(cart.p + Vector2(-8, -4), 8.0, 22.0, Color(1.0, 0.75, 0.3), 0.5 + 0.3 * sin(t * 5.0))
	for c in crew:
		if float(c.t) < 0.0 or not room.visible_at(c.p, 30.0):
			continue
		var working: bool = bool(c.get("at_work", false))
		var who := Folk.of(c, "dockhand" if str(c.job) == "rearm" else "engineer", int(c.p.x) + int(float(c.t) * -10.0))
		var beat := int(t * 6.0) % 2
		var act := ""
		if working:
			act = {"repair": "act:work%d:kneel:low_torch_%d" % [beat, beat], "check": "act:slate%d:idle" % (int(t * 2.0) % 2)}.get(str(c.job), "act:type%d:idle" % beat)
		elif str(c.job) == "rearm" and int(c.get("leg", 0)) < 2:
			act = "act:carry:idle"         # the crate goes out to the ship and stays there
		Gait.crew(v, c.p, float(c.face), Color(0, 0, 0, 1), room.floor_z(c.p), (c.p as Vector2).y + 0.1, float(c.walk), bool(c.get("moving", false)), act, who)
		if working:
			var hand: Vector2 = (c.p as Vector2) + Vector2.from_angle(float(c.face)) * 7.0
			match str(c.job):
				"repair":
					var flick := 0.5 + 0.5 * absf(sin(t * 23.0 + float(c.walk))) * (0.6 + 0.4 * sin(t * 5.0))
					v.add_light(hand, 9.0, 30.0, Color(1.0, 0.72, 0.35), flick * 1.2)
				"rearm":
					v.put("vx_int_crate_1x1", hand, 0.0, 0.8, room.tint(room.SLOT), 6.0, (c.p as Vector2).y + 0.2)
				"hose", "check":
					v.add_light(hand, 8.0, 20.0, Color(0.45, 0.95, 1.0), 0.45 + 0.2 * sin(t * 3.0))
	for p in pilots:
		if not room.visible_at(p.p, 30.0):
			continue
		if str(p.who) != "":
			Cast.draw(v, str(p.who), p.p, float(p.face), room.floor_z(p.p), (p.p as Vector2).y + 0.1)
			continue
		if int(p.captain) >= 0:
			CrewLook.draw(v, g.captains.who(int(p.captain)).who, p.p, float(p.face), room.floor_z(p.p), (p.p as Vector2).y + 0.1, {"walk": float(p.walk), "moving": true})
			continue
		Folk.draw(v, Folk.of(p, "pilot", int(p.p.x) + int(p.board)), p.p, float(p.face), room.floor_z(p.p), (p.p as Vector2).y + 0.1, float(p.walk), true)
	if term_p != Vector2.INF and room.visible_at(term_p, 60.0):
		v.add_light(term_p + Vector2(0, 6), 14.0, 26.0, Color(0.45, 0.95, 1.0), 0.55 + (0.25 * sin(t * 4.0) if busy() else 0.0))

# --------------------------------------------------------------- terminal

## Ore sells on a station's market from your bay (not at your own base).
func ore_market() -> bool:
	return not room.home and g.universe.has_station(int(g.S.current))

## The bay services terminal panel (the kiosk frame every counter shares).
class Terminal extends Char.Base:
	var ops

	func _init(game, r, o):
		ops = o
		super(game, r)

	func accent() -> Color:
		return Color("#3fd0c0")

	func icon_name() -> String:
		return "ship"

	func _process(dt: float):
		super(dt)
		# the crew's progress ticks down while the panel's open
		if Engine.get_process_frames() % 20 == 0 and ops.busy():
			rebuild()

	func rebuild():
		clear()
		var pl = g.pilot
		var h: Dictionary = g.db.hull(int(g.S.hull_id))
		var where := "%s %02d" % ["Pad" if room.size == "S_pad" else "Bay", room.bay + 1]
		heading("BAY SERVICES  ·  " + where, str(h.name) + ("  ·  your hangar" if room.home else "  ·  ground crew on call"))
		# your ship
		var rows: Array = []
		var dm = g.get("damage")
		var hull_ok: float = 1.0 - (float(dm.scar()) if dm != null else 0.0)
		rows.append(["Hull structure", "%d%%" % roundi(hull_ok * 100.0), "", hull_ok >= 0.999])
		var worst := 1.0
		var worst_k := ""
		for k in pl.SUBSYSTEMS:
			if pl.sub(k) < worst:
				worst = pl.sub(k)
				worst_k = k
		rows.append(["Systems", "all good" if worst >= 0.999 else "%s %d%%" % [worst_k.capitalize(), roundi(worst * 100.0)], "", worst >= 0.999])
		var s: Dictionary = pl.st()
		rows.append(["Missiles", "%d / %d" % [int(s.missiles), pl.missiles_max()], "", null])
		rows.append(["Flares", "%d / %d" % [int(s.flares), pl.flares_max()], "", null])
		rows.append(["Drive fuel", "%d%%" % roundi(g.universe.drive() / g.universe.DRIVE_TANK * 100.0), "", null])
		rows.append(["Hold", "%d / %d" % [g.total(g.S.cargo), int(g.ship.st.get("cap", 0))], "", null])
		var hid := int(g.S.hull_id)
		rows.append(["Insurance", ("claim %s CR" % g.fmt(g.purchases.insure_fee(hid))) if g.purchases.insure_fee(hid) > 0.0 else "free starter", "", g.purchases.insured(hid)])
		stats(rows, "YOUR SHIP")
		# work under way
		if ops.busy():
			box.add_child(Kiosk.caps(g, "GROUND CREW AT WORK", accent().lightened(0.35)))
			for o in ops.orders:
				var what: String = {"repair": "Repair crew welding at your stern", "rearm": "Munitions team loading the racks", "fuel": "Fuel cart filling the drive tank"}.get(str(o.kind), str(o.kind))
				box.add_child(para("%s  ·  %ds" % [what, ceili(float(o.left))], g.ui.C_TEXT))
		# the deck board
		var board: Array = []
		for b in range(room.BAYS):
			var word := "%s %02d" % ["Pad" if str(room.bays[b].cls) == "S" and room.size == "S_pad" else "Bay", b + 1]
			if b == room.bay:
				board.append([word, str(h.name), "yours", true])
				continue
			var st := "open"
			var who := "—"
			for tr in room.traffic:
				if int(tr.bay) != b:
					continue
				who = ops.ship_name(tr)
				st = {"parked": "parked" if not bool(tr.get("home", false)) else "stored", "boarding": "boarding", "launching": "departing", "landing": "inbound", "empty": "open"}.get(str(tr.state), str(tr.state))
				if str(tr.state) == "empty":
					who = "—"
			board.append([word, who, st, null])
		stats(board, "DECK BOARD")
		box.add_child(para("Fixing damage spots yourself aboard costs 60% of the station price. Bigger hulls cost more to service.", g.ui.C_DIM))
		# v0.190 cargo storage; UI overhaul stage 2: the cargo screen unloads
		# (a deck crew fee at public stations) and sells on this market
		var cb = g.get("cbay")
		if cb != null:
			var place: String = "base" if room.home else cb.here_station()
			var stored: int = cb.units_at(place)
			var aboard: int = g.hold.lots().size()
			if room.home:
				action("Cargo  ·  %s" % ("%d units in the bay" % stored if stored > 0 else "the bay is empty"), func():
					close()
					room.open_cargo.call_deferred(), false, "", false)
			else:
				var offer := 0.0
				for lot in g.hold.lots():
					offer += cb.sell_offer("hold", str(lot.id))
				for lot in cb.lots(place):
					offer += cb.sell_offer(place, str(lot.id))
				action("Sell cargo  ·  %s" % (("up to %s CR" % g.fmt(offer)) if offer > 0.0 else "nothing this market buys"), func():
					close()
					room.open_cargo.call_deferred("sell"), aboard == 0 and stored == 0, "Nothing aboard or stored here", offer > 0.0)
				action("Cargo storage  ·  %s" % ("%d units stored" % stored if stored > 0 else "empty"), func():
					close()
					room.open_cargo.call_deferred(), false, "", false)
		var rc: float = ops.repair_cost()
		if rc > 0.0:
			var poor := float(g.S.credits) < rc
			action("Send the repair crew  ·  %s CR" % g.fmt(rc), func():
				ops.order_repair()
				rebuild(), ops.ordered("repair") or poor, "Not enough credits" if poor else "")
		var ac: float = ops.rearm_cost()
		if ac > 0.0:
			action("Rearm missiles and flares  ·  %s CR" % g.fmt(ac), func():
				ops.order_rearm()
				rebuild(), ops.ordered("rearm") or float(g.S.credits) < minf(ac, pl.FLARE_PRICE), "", rc <= 0.0)
		var fc: float = ops.fuel_cost()
		if fc > 0.5:
			action("Fill the drive tank  ·  %s CR" % g.fmt(fc), func():
				ops.order_fuel()
				rebuild(), ops.ordered("fuel") or float(g.S.credits) <= 0.0, "", rc <= 0.0 and ac <= 0.0)
		elif fc < 0.0:
			box.add_child(para("No drive fuel sold in this system.", g.ui.C_BAD))
		# v0.196: settle unpaid insurance claims here
		for c in g.ownership.st().claims:
			var cc: Dictionary = c
			if not bool(cc.paid):
				action("Pay the claim on your %s  ·  %s CR" % [str(g.db.hull(int(cc.hull)).name), g.fmt(float(cc.fee))], func():
					g.ownership.pay(cc)
					rebuild(), float(g.S.credits) < float(cc.fee), "", false)
		action("Board and launch", func():
			close()
			room.start_launch(), false, "", false)
