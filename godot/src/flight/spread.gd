extends RefCounted
## Damage that spreads (g.damage.spread). A hole left open or a fire left
## burning can cost you the ship, but only down a chain you are warned about at
## every step, and each step has a way out:
##
##   1. a hole lets the air out of its room (ship_repair.gd: weld it, or shut
##      the room's door);
##   2. a bad hit on a worn hull lights a fire beside its hole (damage.gd
##      tear()). It burns SPREAD_T, then gets into the next room, aft first,
##      through any open bulkhead door;
##   3. a fire that has burnt SPREAD_T in the last room is at the reactor,
##      which heats up over HEAT_T;
##   4. then, or when the hull has nothing left (pilot.gd take_hit), the reactor
##      goes critical: a countdown, which hits shorten. Only when it runs out is
##      the ship lost (pilot.gd die()).
##
## Ways out: vent the ship (act(): all the air goes, and every fire with it;
## VENTS charges, filled when you dock), shut the reactor down (act() again,
## once it is the reactor that is in trouble: DARK_T adrift with no engines,
## guns or shields), put the fire out by hand or let an engineer bot do it, shut
## a fire in until it has no air left, get the hull back over CURE, dock, reach
## your line in a fleet battle, or eject, which costs the ship and all aboard
## but not what is on you.
##
## Nothing here moves while you can't act on it: jumping, docking, on foot
## anywhere but your own ship, under tow, in the tutorial (live()).
##
## The rooms, their air and doors are here too; ship_repair.gd borrows them when
## you walk the deck. What you did wrong on the way is slips.gd.
##
## State, in the damage store beside the wounds and kept per ship (KEEP):
## blaze (fires that got into rooms with no hole: {s, x, y, f, b, r}), heat
## 0..1, crit seconds left (0 = not critical), crits how often lately, cause
## "hull"/"fire", by (who did it), vents. A fire's b is how long it has burnt
## towards the next step, r its room.

const Slips := preload("res://src/flight/slips.gd")
const LAYOUT := "res://src/stations/ship_layout.gd"

const KEEP := ["blaze", "heat", "crit", "crits", "cause", "by", "vents", "log"]
const SPREAD_T := 35.0           # a fire gets into the next room after this
const HEAT_T := 30.0             # and from the reactor's bulkhead to critical
const COOL_T := 20.0
const CRIT_T := [20.0, 14.0, 10.0, 7.0]      # the countdown, shorter each time you let it get there
const CRIT_MIN := 5.0
const HIT_SECS := 170.0          # a hit worth a whole hull takes this off the clock
const HIT_MOST := 6.0            # ...but no single hit takes more than this
const CURE := 0.1                # a hull back over this holds again
const LEFT := 0.08               # what a shut-down reactor leaves you with
const DARK_T := 10.0
const VENTS := 2
const VENT_T := 3.0
const EJECT_T := 3.0             # to press eject the second time
const MAX_BLAZE := 5
const RELIGHT := 12.0            # between two hits that light a fire

const LEAK := 0.04               # share of a room's air a big hole takes a second
const SUPPLY := 0.06             # what life support puts back, times what is missing
const FLOW := 0.5                # through an open door, times the difference
const BURN := 0.03               # what a fire takes in a room that is shut off
const THIN := 0.35               # low air
const NO_FIRE := 0.12            # too thin for a fire
const HELMET_AIR := 60.0
const BREATH := 5.0
const GASP := 2.0                # health a second without air
const HURT_MAX := 0.6            # the ship itself never takes more of your health than this
const ROOMS := {"bridge": "Bridge", "hab": "Crew quarters", "cargo": "Hold", "bay": "Shuttle bay", "engine": "Engine room", "med": "Med bay", "crew": "Crew bay", "cell": "Brig", "hall": "Cabin", "magazine": "Magazine"}

const RED := Color("#ff6b4a")
const AMBER := Color("#ffb347")
const CALM := Color("#8fe07a")

var g
var dm                           # flight/damage.gd
var slips                        # flight/slips.gd
var rooms: Array = []            # {name, r0, r1, air}, fore to aft
var doors: Array = []            # {r, shut, k}: door i is between rooms i and i + 1
var hull := -1                   # whose rooms they are
var vent_t := 0.0
var dark_t := 0.0
var sure_t := 0.0                # eject pressed once
var lit_t := 99.0                # since the last fire was lit
var beep := 0.0
var breath := HELMET_AIR
var gasping := false
var said := {}                   # warning -> game time it was last given
var auto := false                # playtest bots react to the warnings by themselves...
var auto_t := 0.0                # ...after a moment, like a person

func _init(damage):
	dm = damage
	g = damage.g
	slips = Slips.new(self)

static func defaults() -> Dictionary:
	return {"blaze": [], "heat": 0.0, "crit": 0.0, "crits": 0, "cause": "", "by": "", "vents": VENTS, "log": {}}

static func clean(d: Dictionary):
	var df := defaults()
	for k in ["heat", "crit"]:
		d[k] = maxf(0.0, float(d.get(k, 0.0)))
	for k in ["crits", "vents"]:
		d[k] = int(d.get(k, df[k]))
	for k in ["cause", "by"]:
		d[k] = str(d.get(k, ""))
	if not d.get("log") is Dictionary:
		d.log = {}
	d.blaze = (d.blaze as Array).filter(func(f): return f is Dictionary and f.has_all(["s", "x", "y", "f", "b", "r"])) if d.get("blaze") is Array else []
	for f in d.blaze:
		f.s = int(f.s)
		f.r = int(f.r)

func st() -> Dictionary:
	return dm.st()

## The ship is whole again, gone, or another one.
func reset():
	st().merge(defaults(), true)
	forget()

func forget():
	rooms = []
	doors = []
	hull = -1
	vent_t = 0.0
	dark_t = 0.0
	sure_t = 0.0
	lit_t = 99.0
	said.clear()
	slips.counted = 0.0

# ------------------------------------------------------------------- rooms

## The rooms of a deck plan (ShipLayout): the bulkheads with a hatch in them
## divide it.
static func rooms_of(layout) -> Array:
	var out: Array = []
	var r0 := 0
	for r in layout.bulkheads() + [layout.deck]:
		out.append({"name": str(ROOMS.get(str(layout.rows[r - 1][2]), "Cabin")), "r0": r0, "r1": int(r), "air": 1.0})
		r0 = r
	if out.size() == 1:
		out[0].name = "Cabin"
	return out

static func doors_of(rm: Array) -> Array:
	return rm.slice(0, -1).map(func(q): return {"r": int(q.r1), "shut": false, "k": 0.0})

## Lay out the rooms of the ship you fly, if they aren't yet. A ship that has
## been holed for a while has lost its air already.
func plan(layout = null):
	st()                         # (another ship than last time forgets the old rooms first)
	var now := int(g.S.hull_id)
	if hull == now and not rooms.is_empty() and (layout == null or int(rooms.back().r1) == int(layout.deck)):
		return
	if layout == null:
		var hd: Dictionary = g.db.hull(now)
		layout = load(LAYOUT).new(str(hd.key), Vector2.ZERO, _dims(str(hd.key)), hd)
	hull = now
	rooms = rooms_of(layout)
	doors = doors_of(rooms)
	for d in doors:
		if (st().shut as Array).has(d.r):
			d.shut = true
			d.k = 1.0
	var age := 0.0
	for w in dm.open_wounds():
		age = maxf(age, float(w.t))
	for i in range(int(minf(age, 60.0) / 0.25)):
		step_air(0.25)

func _dims(key: String) -> Vector2:
	var Voxel = load("res://src/art/voxel.gd")
	var s = g.vworld.layer.sprite("vx_ship_" + key) if g.get("vworld") != null and g.vworld != null else null
	return Voxel.dims(s) if s != null else Vector2(72, 40)

func last() -> int:
	return maxi(0, rooms.size() - 1)

## The room a wound or a fire is in: where ship_repair.gd put it, or where it
## is along the hull.
func room_of(w: Dictionary) -> int:
	var r := int(w.get("r", -1))
	if r >= 0 and r <= last():
		return r
	if rooms.is_empty():
		return 0
	var row := (1.0 - float(w.x)) * 0.5 * float(rooms.back().r1)
	for i in range(rooms.size()):
		if row < float(rooms[i].r1):
			return i
	return last()

func open(i: int) -> bool:
	return i >= 0 and i < doors.size() and not doors[i].shut

## Shut off from the rest of the ship. A ship of one room never is.
func sealed(r: int) -> bool:
	return rooms.size() > 1 and not open(r - 1) and not open(r)

func step_air(dt: float):
	var burning := {}
	for f in dm.fires():
		burning[room_of(f)] = true
	var d: Array = []
	for i in range(rooms.size()):
		if burning.has(i) and sealed(i):
			d.append(-BURN)
		else:
			d.append((1.0 - float(rooms[i].air)) * SUPPLY if vent_t <= 0.0 else -1.0)
	for w in dm.open_wounds():
		d[room_of(w)] -= LEAK * (0.45 + 0.55 * float(w.k))
	for i in range(doors.size()):
		if not doors[i].shut:
			var f := (float(rooms[i].air) - float(rooms[i + 1].air)) * FLOW
			d[i] -= f
			d[i + 1] += f
	for i in range(rooms.size()):
		rooms[i].air = clampf(float(rooms[i].air) + float(d[i]) * dt, 0.0, 1.0)

func suited() -> bool:
	var h := str(g.personal.look().get("helmet", ""))
	return h != "" and not g.personal.bareheaded() and not g.personal.is_clothes("helmet", h)

func hurt_you(amt: float):
	if g.get("roles") == null or (g.get("devmode") != null and g.devmode.god()):
		return
	var top: float = g.personal.max_hp() * HURT_MAX
	if g.roles.injury() < top:
		g.roles.set_injury(minf(top, g.roles.injury() + amt))

## In the pilot's seat you breathe the bridge's air (walking: ship_repair.gd).
func _breathe(dt: float):
	if g.aboard.active():
		return
	var most := HELMET_AIR if suited() else BREATH
	if float(rooms[0].air) >= THIN:
		breath = minf(most, breath + dt * 12.0)
		gasping = false
		return
	breath = maxf(0.0, minf(most, breath) - dt)
	if breath <= 0.0:
		hurt_you(GASP * dt)
		if not gasping:
			gasping = true
			say("air", "No air on the bridge. Seal the holes, or you will need a med bay.", RED)

# ------------------------------------------------------------------- state

func crit() -> float:
	return float(st().get("crit", 0.0))

func heat() -> float:
	return float(st().get("heat", 0.0))

func vents() -> int:
	return int(st().get("vents", VENTS))

## The reactor is down: nothing has any power (damage.gd power_cut()).
func dark() -> bool:
	return dark_t > 0.0

## Anything to deal with?
func trouble() -> bool:
	return crit() > 0.0 or heat() > 0.0 or dark() or vent_t > 0.0 or not dm.fires().is_empty()

func docked() -> bool:
	var ex = g.get("exchange")
	if ex == null or not ex.inside():
		return false
	return ex.node == null or ex.node.get("aboard") != true

## Can you do something about it right now? If not, it waits.
func live() -> bool:
	if g.combat.flag_down() or g.rescue_active() or g.battle.pod_on() or g.entrances.on():
		return false
	if g.scenes.busy() or g.scenes.jumping() or (g.scenes.in_mode() and not g.aboard.active()):
		return false
	if g.exchange.busy() or docked() or g.lightspeed.jumping() or g.landing.landed() or g.landing.busy():
		return false
	if g.law.in_prison() or g.devmode.god():
		return false
	return not (g.guided.active() and not g.smoke)

## A hit may set the deck alight: not one after the other.
func may_light() -> bool:
	return lit_t >= RELIGHT

# -------------------------------------------------------------------- step

func step(dt: float):
	if docked():
		port()
		return
	if not live():
		return
	var hurt: bool = trouble() or not dm.open_wounds().is_empty()
	if not hurt and (rooms.is_empty() or rooms.all(func(r): return float(r.air) > 0.98)):
		slips.step(dt)
		return
	plan()
	lit_t += dt
	vent_t = maxf(0.0, vent_t - dt)
	sure_t = maxf(0.0, sure_t - dt)
	step_air(dt)
	_breathe(dt)
	_step_fires(dt)
	_step_reactor(dt)
	slips.step(dt)
	if auto:
		_step_auto(dt)

func _step_fires(dt: float):
	var d := st()
	var hot := false
	for f in dm.fires():
		var r := room_of(f)
		if float(rooms[r].air) < NO_FIRE:
			f.f = 0.0
			if dm.fires().is_empty():
				say("out", "Fire out.", CALM)
			continue
		f.b = float(f.get("b", 0.0)) + dt
		if r == last():
			hot = hot or float(f.b) >= SPREAD_T
			if float(f.b) >= SPREAD_T:
				say("reactor", "The fire is at the reactor. %s" % _way(), RED)
		elif float(f.b) >= SPREAD_T:
			_spread(f, r)
	d.blaze = (d.blaze as Array).filter(func(q): return float(q.f) > 0.0)
	for f in dm.fires():
		say("fire", "Fire in the %s. %s" % [str(rooms[room_of(f)].name).to_lower(), _way()], RED)
		break
	if hot:
		d.heat = minf(1.0, heat() + dt / HEAT_T)
	elif crit() <= 0.0:
		d.heat = maxf(0.0, heat() - dt / COOL_T)

## Into the next room, aft and forward in turn. A shut door holds it.
func _spread(f: Dictionary, r: int):
	var n := int(f.get("n", 0))
	var burning := {}
	for q in dm.fires():
		burning[room_of(q)] = true
	for to in ([r + 1, r - 1] if n % 2 == 0 else [r - 1, r + 1]):
		if to < 0 or to > last() or not open(mini(r, to)) or burning.has(to) or float(rooms[to].air) < NO_FIRE or (st().blaze as Array).size() >= MAX_BLAZE:
			continue
		light(to)
		f.b = 0.0
		f.n = n + 1
		say("spread", "The fire is into the %s. %s" % [str(rooms[to].name).to_lower(), _way()], RED, 4.0)
		return
	f.b = SPREAD_T - 3.0

## Start a fire in a room.
func light(r: int):
	var rm: Dictionary = rooms[r]
	var mid := (float(rm.r0) + float(rm.r1)) * 0.5 / maxf(1.0, float(rooms.back().r1))
	st().blaze.append({"s": 100000 + dm.rng.randi() % 100000, "x": 1.0 - 2.0 * mid, "y": 0.0, "k": 0.6, "t": 0.0, "f": 1.0, "b": 0.0, "r": r})
	lit_t = 0.0

func _step_reactor(dt: float):
	var d := st()
	if dark_t > 0.0:
		dark_t = maxf(0.0, dark_t - dt)
		if dark_t <= 0.0:
			_hold("Reactor restarted. %s" % ("Get her to a dock." if dm.hull_frac() < 0.3 else "She will hold."))
		return
	if crit() <= 0.0:
		if heat() >= 1.0:
			critical(str(d.by), "fire")
		elif dm.hull_frac() > 0.6 and dm.fires().is_empty():
			d.crits = 0
		return
	if str(d.cause) == "hull" and dm.hull_frac() >= CURE:
		_hold("The hull is holding. Reactor stable.")
		return
	d.crit = crit() - dt
	slips.counting(dt)
	beep -= dt
	if beep <= 0.0:
		beep = 2.6 if crit() > 8.0 else 1.0
		g.audio.play("hull_alarm", Vector2.ZERO, -4.0)
	if float(d.crit) <= 0.0:
		lose()

## The reactor starts to go. `over`: how much worse than nothing the hull is, in
## hulls: a crash that would have broken two ships leaves less time.
func critical(by: String, cause: String, over := 0.0):
	var d := st()
	if crit() > 0.0:
		return
	d.crit = maxf(CRIT_MIN, float(CRIT_T[mini(int(d.crits), CRIT_T.size() - 1)]) - over * HIT_SECS)
	d.crits = int(d.crits) + 1
	d.cause = cause
	d.by = by
	dark_t = 0.0
	beep = 0.0
	slips.critical()
	said.erase("crit")
	say("crit", "%s Reactor critical, %d seconds. %s" % ["The hull is gone." if cause == "hull" else "", ceili(float(d.crit)), _way() + " Or eject now, while you can still take your gear."], RED, 0.0, true)
	if not g.smoke:
		g.flash(RED, 0.35)

## Hit past the shields while it counts down. True: that was the end of it.
func hit(amt: float, by: String) -> bool:
	var d := st()
	var off: float = minf(HIT_MOST, amt / maxf(1.0, g.combat.flag_max()) * HIT_SECS)
	d.crit = crit() - off
	d.by = by
	if off >= 0.5 and not g.smoke:
		g.float_text(g.S.player + Vector2(0, -36), "-%.0f s" % maxf(1.0, off), RED)
	if float(d.crit) > 0.0:
		return false
	d.crit = 0.0
	return true

func _hold(line: String):
	var d := st()
	d.crit = 0.0
	d.heat = 0.0
	d.cause = ""
	dark_t = 0.0
	g.S.flag_hp = maxf(g.combat.flag_hp(), minf(dm.hull_cap(), g.combat.flag_max() * LEFT))
	said.erase("hold")
	say("hold", line, CALM)

func lose():
	st().crit = 0.0
	g.pilot.die(str(st().by))

## In a dock: the yard's crew puts the fires out and holds the reactor.
func port():
	if trouble():
		for f in dm.fires():
			f.f = 0.0
		st().blaze = []
		if crit() > 0.0 or heat() > 0.0 or dark():
			_hold("Docked. The yard has the reactor.")
	if vents() < VENTS:
		st().vents = VENTS
	if not rooms.is_empty():
		forget()

## Back out of it (exchange_dock.gd).
func undocked():
	port()
	slips.undocked()

## Behind your own line in a fleet battle (fleet_battle.gd safe_step): their
## crews are on the hoses.
func calm(dt: float):
	for f in dm.fires():
		f.b = minf(float(f.get("b", 0.0)), 8.0) - dt * 3.0
		if float(f.b) <= 0.0:
			f.f = 0.0
	st().heat = maxf(0.0, heat() - dt / 5.0)

# --------------------------------------------------------------- your answers

## What the damage control key does now: "vent", "shut" or "".
func can() -> String:
	if not live() or dark() or vent_t > 0.0:
		return ""
	if crit() > 0.0:
		return "shut"
	if not dm.fires().is_empty() and vents() > 0:
		return "vent"
	return "shut" if heat() > 0.0 else ""

func can_eject() -> bool:
	return crit() > 0.0 and live()

## Damage control: the one key for whatever is worst.
func act() -> bool:
	match can():
		"vent":
			plan()
			st().vents = vents() - 1
			vent_t = VENT_T
			slips.did("vent")
			g.audio.play("tin_steam", Vector2.ZERO)
			g.notify("Venting the ship: every fire goes out with the air" + ("" if suited() else ". Hold your breath, you have no helmet on"), AMBER)
			return true
		"shut":
			dark_t = DARK_T
			slips.did("shut")
			g.ship.autopilot = false
			g.audio.play("clamp", Vector2.ZERO)
			g.notify("Reactor shutting down: %d s with no engines, guns or shields" % int(DARK_T), AMBER)
			return true
	return false

## Eject: once to arm it, again to go. Returns true when you are out.
func eject() -> bool:
	if not can_eject():
		return false
	if sure_t <= 0.0:
		sure_t = EJECT_T
		g.audio.play("alert", Vector2.ZERO, -6.0)
		g.notify(g.controls.fill("Eject? You keep what is on you. The ship and everything stored aboard is lost. {eject} again to go"), AMBER)
		return false
	st().crit = 0.0
	slips.did("eject")
	g.pilot.die(str(st().by), true)
	return true

func _step_auto(dt: float):
	auto_t = auto_t + dt if can() != "" else 0.0
	if auto_t > 4.0:
		auto_t = 0.0
		act()

# ------------------------------------------------------------------- words

## The quickest way out, for the end of a warning.
func _way() -> String:
	match can():
		"vent":
			return g.controls.fill("{damage_control} vents the ship and puts it out.")
		"shut":
			return g.controls.fill("{damage_control} shuts the reactor down.")
	return "Leave the seat and put it out by hand." if not dm.fires().is_empty() else ""

## The ship's computer, not more often than every `gap` seconds.
func say(k: String, line: String, col: Color, gap := 45.0, now := false):
	var t := float(g.S.play_time)
	if said.has(k) and t - float(said[k]) < gap:
		return
	said[k] = t
	line = line.strip_edges()
	g.comms.say("Ship's computer", str(g.db.hull(int(g.S.hull_id)).name).to_upper(), line, col, false, now)
	if col != CALM:
		g.audio.play("alert", Vector2.ZERO, -6.0)

## Seconds until a fire is at the reactor as things stand (INF: none will be).
func eta() -> float:
	var best := INF
	for f in dm.fires():
		var t := maxf(0.0, SPREAD_T - float(f.get("b", 0.0)))
		for i in range(room_of(f), last()):
			t = t + SPREAD_T if open(i) else INF
		best = minf(best, t)
	return best

## The heading of the alarm card (ui/hull_alarm.gd): [title, line, seconds or -1].
func headline() -> Array:
	if dark():
		return ["REACTOR SHUT DOWN", "Adrift until it restarts", dark_t]
	if crit() > 0.0:
		return ["REACTOR CRITICAL", "Hits take time off the clock. Get clear and shut it down", crit()]
	if vent_t > 0.0:
		return ["VENTING THE SHIP", "The air is going, and the fire with it", vent_t]
	if heat() > 0.0:
		return ["REACTOR OVERHEATING", "Critical when it is full", (1.0 - heat()) * HEAT_T if eta() <= 0.0 else -1.0]
	var fs: Array = dm.fires()
	if fs.is_empty():
		return []
	var where := {}
	for f in fs:
		where[str(rooms[room_of(f)].name) if not rooms.is_empty() else "ship"] = true
	var e := eta()
	return ["FIRE  ·  " + ", ".join(where.keys()).to_upper(), "Shut in: it dies when the air does" if e == INF else "Reaches the reactor in", e if e < INF else -1.0]

## What finished the ship, for the loss screen.
func how(who: String) -> String:
	match str(st().get("cause", "")):
		"fire":
			return "A fire aboard reached the reactor."
		"hull":
			if str(st().by) == "collision":
				return "A collision broke the hull and the reactor went."
			return "Fire from %s broke the hull and the reactor went." % who
	return "Destroyed by %s." % who
