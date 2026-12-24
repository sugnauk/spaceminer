extends RefCounted
## Companion bots (v0.24): small helper robots bought at the Companion bots
## shop on the high street (BOLT & BEEP, Promenade). You can own up to
## MAX_BOTS.
##
##  * One bot is your active follower: it trots after you on foot in your
##    ship's interior and the hangar, and on the high street (your base's
##    hangar and concourse included), with little idle animations and emotes
##    (companion_follow.gd draws it).
##  * Any bot can be assigned to a turret on the current ship. It crews that
##    turret for free, for good, at its own aim: AIM_BASE plus AIM_CHIP per
##    upgrade chip (CHIP_PRICES). Rented robot pilots (pilot.rent_crew) only
##    cover the turrets that have no bot.
##  * Bots ride in the ship but are never lost with it: they wake up with you
##    in the med bay.
##
## v0.71 crew jobs: besides gunner, a bot can take one of two stations on the
## current ship (one bot each):
##  * Engineer: in flight it works its way round damaged subsystems, failed
##    ones first, patching them back up to FIELD_CAP (step_crew). Then it
##    puts out fires and plates over holes, MEND_T seconds each. With no
##    engineer aboard, the bot that follows you does the job while you walk
##    your ship in space.
##  * Co-pilot: has the helm, so you can leave the seat with hostiles close,
##    and it drops flares against missiles locked on to you (pilot.gd flares).
## Chips upgrade a bot at whatever job it does: turret aim, repair speed or
## how fast the co-pilot reacts. Walking your ship you see each bot at its
## station (crew_spots, drawn by the hangar room): the co-pilot in the seat
## beside yours, the engineer at the panel it is fixing, gunners at the gun
## feeds.
##
## State: S.companions (store): {list: [{id, kind, name, chips, hull, slot,
## job}], active: bot id (-1 none), next: next id}. hull/slot = the turret the
## bot crews (-1 none); job "engineer"/"copilot" with hull set and slot -1
## for the other stations. A bot works only while you fly that hull.

var g
var store_key := "companions"

const MAX_BOTS := 4
const AIM_BASE := 0.75
const AIM_CHIP := 0.10
const CHIP_PRICES := [10000.0, 25000.0]
const KINDS := {
	"tink": {"name": "Tink", "price": 25000.0, "model": "vx_bot_tink", "hover": false,
		"desc": "A squat workshop bot on three stubby legs, with a periscope eye and a little tool arm."},
	"rollo": {"name": "Rollo", "price": 40000.0, "model": "vx_bot_rollo", "hover": false,
		"desc": "A rolling ball bot with one big round lens and two whisker antennae."},
	"glim": {"name": "Glim", "price": 60000.0, "model": "vx_bot_glim", "hover": true,
		"desc": "A hovering lantern bot with a glowing face and two little arms."},
	# given by the Oruun (factions/kith.gd), never sold: not in ORDER
	"glimmer": {"name": "Glimmer", "price": 0.0, "model": "vx_bot_glimmer", "hover": true,
		"desc": "A light the Oruun grew for you. Follows you aboard ships and bases too, and knows when a room is wrong (onfoot/glimmer.gd)."},
	# given by the Thessil, the same way
	"sprig": {"name": "Sprig", "price": 0.0, "model": "vx_bot_sprig", "hover": false, "scale": 0.5,
		"desc": "A seedling that learned to walk. Carries 4 things for you, and forages while you work (onfoot/sprig.gd)."},
}
const ORDER := ["tink", "rollo", "glim"]
## Crew jobs (one engineer and one co-pilot per hull; gunners per turret).
const JOBS := ["gunner", "engineer", "copilot"]
const JOB_NAMES := {"gunner": "Gunner", "engineer": "Engineer", "copilot": "Co-pilot"}
## Engineer: subsystem share patched per second, plus this per chip; it
## stops at FIELD_CAP (the rest is a hangar or station job).
const REPAIR_RATE := 0.025
const REPAIR_CHIP := 0.0125
const FIELD_CAP := 0.8
const MEND_T := {"fire": 10.0, "hole": 45.0}      # seconds, less a quarter per chip
## Co-pilot: seconds before it answers an incoming missile with flares, less
## per chip; it reacts to missiles closer than FLARE_R.
const FLARE_DELAY := 1.0
const FLARE_CHIP := 0.3
const FLARE_R := 260.0
## On-foot draw scale: the bots are built at 0.06 m a voxel, people at ~0.09.
const DRAW_SCALE := 0.667

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"list": [], "active": -1, "next": 1}

func st() -> Dictionary:
	return g.stores.section(self)

func owned() -> Array:
	return st().list

func by_id(id: int) -> Dictionary:
	for b in owned():
		if int(b.id) == id:
			return b
	return {}

func kind_of(b: Dictionary) -> Dictionary:
	return KINDS.get(str(b.get("kind", "")), {})

func model(b: Dictionary) -> String:
	return str(kind_of(b).get("model", "vx_bot_tink"))

func aim(b: Dictionary) -> float:
	return minf(AIM_BASE + AIM_CHIP * int(b.get("chips", 0)), AIM_BASE + AIM_CHIP * CHIP_PRICES.size())

# ---------------------------------------------------------------- buying

## Why you can't buy this bot ("" when you can).
func buy_lock(kind: String) -> String:
	if not KINDS.has(kind):
		return "Unknown bot"
	if owned().size() >= MAX_BOTS:
		return "You have %d bots (the most)" % MAX_BOTS
	return ""

## Default name: "Tink", then "Tink 2", "Tink 3" ...
func default_name(kind: String) -> String:
	var base := str(KINDS[kind].name)
	var taken := {}
	for b in owned():
		taken[str(b.name)] = true
	if not taken.has(base):
		return base
	var n := 2
	while taken.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]

func buy(kind: String) -> bool:
	var lock := buy_lock(kind)
	if lock != "":
		g.notify(lock, Color("#ff8a4a"))
		return false
	if not kind in ORDER:
		return false
	var price := float(KINDS[kind].price)
	if float(g.S.credits) < price:
		g.notify("Not enough credits for a %s" % str(KINDS[kind].name), Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	var b := _add(kind)
	g.notify("%s joins you. Give it a job (gunner, engineer, co-pilot) in the Pilot record (Ship window, U)" % str(b.name), Color("#8fe07a"))
	return true

## A present: it comes even when you have all the bots you can keep, and follows you at once.
func gift(kind: String):
	st().active = int(_add(kind).id)

func _add(kind: String) -> Dictionary:
	var s := st()
	var b := {"id": int(s.next), "kind": kind, "name": default_name(kind), "chips": 0, "hull": -1, "slot": -1, "job": ""}
	s.next = int(s.next) + 1
	s.list.append(b)
	if int(s.active) < 0:
		s.active = int(b.id)
	return b

func chip_price(b: Dictionary) -> float:
	var c := int(b.get("chips", 0))
	return float(CHIP_PRICES[c]) if c < CHIP_PRICES.size() else -1.0

func buy_chip(id: int) -> bool:
	var b := by_id(id)
	if b.is_empty():
		return false
	var price := chip_price(b)
	if price < 0.0:
		g.notify("%s has every upgrade chip" % str(b.name), Color("#ff8a4a"))
		return false
	if float(g.S.credits) < price:
		g.notify("Not enough credits for an upgrade chip", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	b.chips = int(b.get("chips", 0)) + 1
	g.notify("%s upgraded: %s" % [str(b.name), skill_line(b)], Color("#8fe07a"))
	return true

# -------------------------------------------------------------- follower

func active() -> Dictionary:
	return by_id(int(st().active))

func set_active(id: int):
	st().active = id if not by_id(id).is_empty() else -1

# ---------------------------------------------------------------- turrets

## Turret sizes on the current hull.
func turrets() -> Array:
	return g.ship.guns(true)

## Bot id crewing each turret of the current hull (-1 = none).
func turret_map() -> Array:
	var n := turrets().size()
	var out: Array = []
	out.resize(n)
	out.fill(-1)
	var hid := int(g.S.hull_id)
	for b in owned():
		var sl := int(b.get("slot", -1))
		if int(b.get("hull", -1)) == hid and sl >= 0 and sl < n and int(out[sl]) < 0:
			out[sl] = int(b.id)
	return out

## Sizes of the current hull's turrets that no bot crews.
func free_turrets() -> Array:
	var ts := turrets()
	var m := turret_map()
	var out: Array = []
	for i in range(ts.size()):
		if int(m[i]) < 0:
			out.append(ts[i])
	return out

## The turret slot this bot crews on the current hull (-1 none).
func crewing(b: Dictionary) -> int:
	var m := turret_map()
	var i := m.find(int(b.get("id", -1)))
	return i

## Put a bot on a turret of the current hull (the first free one when slot
## is -1). Moves it off any other turret.
func assign(id: int, slot := -1) -> bool:
	var b := by_id(id)
	var ts := turrets()
	if b.is_empty() or ts.is_empty():
		if not b.is_empty():
			g.notify("This ship has no turrets", Color("#ff8a4a"))
		return false
	var m := turret_map()
	if slot < 0:
		slot = m.find(-1)
	if slot < 0 or slot >= ts.size():
		g.notify("Every turret already has a bot", Color("#ff8a4a"))
		return false
	if int(m[slot]) >= 0 and int(m[slot]) != id:
		unassign(int(m[slot]))
	b.hull = int(g.S.hull_id)
	b.slot = slot
	b.job = "gunner"
	g.notify("%s is crewing turret %d (%s)" % [str(b.name), slot + 1, str(ts[slot])], Color("#8fd8ff"))
	return true

func unassign(id: int):
	var b := by_id(id)
	if not b.is_empty():
		b.hull = -1
		b.slot = -1
		b.job = ""

# ------------------------------------------------------------ other jobs

## The job this bot does on the current hull ("" none).
func job_of(b: Dictionary) -> String:
	if b.is_empty() or int(b.get("hull", -1)) != int(g.S.hull_id):
		return ""
	if crewing(b) >= 0:
		return "gunner"
	var j := str(b.get("job", ""))
	return j if j == "engineer" or j == "copilot" else ""

## The bot doing this station's job on the current hull ({} none).
func on_job(job: String) -> Dictionary:
	for b in owned():
		if job_of(b) == job:
			return b
	return g.crew.as_bot(job) if g.get("crew") != null else {}      # no bot there: one of your crew (crew.gd)

func engineer() -> Dictionary:
	return on_job("engineer")

func copilot() -> Dictionary:
	return on_job("copilot")

## Put a bot on a job on the current hull: "gunner" takes the first free
## turret; "engineer" and "copilot" take that station, moving any bot already
## there off it.
func assign_job(id: int, job: String) -> bool:
	if job == "gunner":
		return assign(id)
	var b := by_id(id)
	if b.is_empty() or not JOB_NAMES.has(job):
		return false
	var cur := on_job(job)
	if not cur.is_empty() and int(cur.id) != id:
		unassign(int(cur.id))
	b.hull = int(g.S.hull_id)
	b.slot = -1
	b.job = job
	var what := "will patch up damaged systems in flight" if job == "engineer" else "has the helm and the flares"
	g.notify("%s is your %s: it %s" % [str(b.name), str(JOB_NAMES[job]).to_lower(), what], Color("#8fd8ff"))
	return true

## Subsystem share the engineer patches per second.
func repair_rate(b: Dictionary) -> float:
	return REPAIR_RATE + REPAIR_CHIP * int(b.get("chips", 0))

## Seconds the co-pilot takes to answer a missile.
func flare_delay(b: Dictionary) -> float:
	return maxf(0.2, FLARE_DELAY - FLARE_CHIP * int(b.get("chips", 0)))

## What chips do for this bot at its job, as a short line.
func skill_line(b: Dictionary) -> String:
	match job_of(b):
		"engineer":
			return "repairs %d%%/s" % int(round(repair_rate(b) * 100.0))
		"copilot":
			return "flares in %.1fs" % flare_delay(b)
	return "aim %d%%" % int(round(aim(b) * 100.0))

# ------------------------------------------------------- crew at work

var fixing_k := ""               # subsystem (or a hole or fire, damage.gd spots()) the engineer is working on
var mend_t := 0.0                # seconds into this hole or fire
var missile_t := 0.0             # co-pilot: how long a missile has been close
var flares_out := 0              # flares the co-pilot dropped (tests, HUD)

## Who does the repairs: the engineer, or the bot at your heels while you walk
## your ship in space and it has no other job there.
func mender() -> Dictionary:
	var en := engineer()
	if en.is_empty() and g.get("aboard") != null and g.aboard.active() and job_of(active()) == "":
		return active()
	return en

## The next fire or hole.
func _mend(en: Dictionary, was_k: String, dt: float):
	for s in g.damage.spots():
		if not MEND_T.has(str(s.kind)):
			continue
		fixing_k = str(s.id)
		mend_t = mend_t + dt if fixing_k == was_k else 0.0
		if mend_t >= mend_time(en, str(s.kind)):
			mend_t = 0.0
			g.damage.fix(fixing_k, true)
			fixing_k = ""
			g.notify("%s %s" % [str(en.name), "put the fire out" if str(s.kind) == "fire" else "welded a plate over a hole"], Color("#8fe07a"))
		return

func mend_time(b: Dictionary, kind: String) -> float:
	return float(MEND_T[kind]) * (1.0 - 0.25 * int(b.get("chips", 0)))

## The subsystem the engineer should work on: failed ones first, then the
## most damaged under FIELD_CAP ("" none).
func repair_target() -> String:
	var best := ""
	var lo := FIELD_CAP - 0.001
	for k in g.pilot.SUBSYSTEMS:
		var v: float = g.pilot.sub(k)
		if v < lo:
			lo = v
			best = k
	return best

## In flight (pilot.step): the engineer patches subsystems, the co-pilot
## answers incoming missiles with flares.
func step_crew(dt: float):
	if g.get("pilot") == null:
		return
	var en := mender()
	var was_k := fixing_k
	fixing_k = ""
	if not en.is_empty():
		var k := repair_target()
		if k != "":
			fixing_k = k
			var subs: Dictionary = g.pilot.st().sub
			var was: float = float(subs[k])
			subs[k] = minf(FIELD_CAP, was + repair_rate(en) * dt)
			if was <= 0.001 and float(subs[k]) > 0.001:
				g.notify("%s got the %s back online" % [str(en.name), str(g.damage.SPOT_NAMES.get(k, k))], Color("#8fe07a"))
		elif g.get("damage") != null:
			_mend(en, was_k, dt)
	var cp := copilot()
	if cp.is_empty():
		missile_t = 0.0
		return
	var close := false
	var pl = g.pilot
	for i in range(pl.m_pos.size()):
		if pl.m_tgt[i] == -1 and pl.m_own[i] == 1 and pl.m_pos[i].distance_to(g.S.player) < FLARE_R:
			close = true
			break
	missile_t = missile_t + dt if close else 0.0
	if close and missile_t >= flare_delay(cp) and pl.drop_flares():
		flares_out += 1
		missile_t = 0.0

## A short HUD line on what the crew is doing ("" nothing to report).
func crew_line() -> String:
	var parts: Array = []
	var en := mender()
	if not en.is_empty() and fixing_k != "":
		var kind := fixing_k.get_slice(":", 0)
		var done: float = mend_t / mend_time(en, kind) if MEND_T.has(kind) else g.pilot.sub(fixing_k)
		parts.append("%s repairing %s %d%%" % [str(en.name), g.damage.spot_name(fixing_k), int(done * 100.0)])
	var cp := copilot()
	if not cp.is_empty() and missile_t > 0.0:
		parts.append("%s: missile inbound" % str(cp.name))
	return "  •  ".join(parts)

## Where each crew bot stands at work in the ship's interior (ShipLayout):
## [{bot, p, face, job, busy}]. The co-pilot sits beside the pilot seat, the
## engineer at the panel it is working on (the engine bay when all's well),
## gunners at the gun feeds.
func crew_spots(layout) -> Array:
	var out: Array = []
	if layout == null:
		return out
	var b0: int = maxi(0, layout.first_row("bridge"))
	var nose := -PI / 2.0
	var gi := 0
	for b in owned():
		var j := job_of(b)
		if j == "":
			continue
		var e := {"bot": b, "job": j, "face": nose, "busy": false}
		match j:
			"copilot":
				var span: Array = layout.row_span(b0)
				var wide: bool = span.size() >= 2 and int(span[1]) - int(span[0]) + 1 >= 7
				e.p = layout.tile(layout.cc + (1.6 if wide else 0.9), b0 + (1.5 if wide else 1.3))
				e.busy = missile_t > 0.0
			"engineer":
				var k := fixing_k
				if k == "" and g.get("damage") != null:
					for s in g.damage.spots():
						if str(s.kind) == "fuse":
							k = str(s.id)
							break
				e.busy = fixing_k != ""
				var at: Vector2 = g.damage.spot_pos(layout, k if k != "" else "engines")
				e.p = at + Vector2(0, 9)
				e.face = nose
			_:
				var f: Vector2 = g.damage.spot_pos(layout, "weapons")
				e.p = f + Vector2((-1.0 if gi % 2 == 0 else 1.0) * (12.0 + 10.0 * float(gi / 2)), 6.0 + 8.0 * float(gi / 2))
				e.face = PI if gi % 2 == 0 else 0.0
				gi += 1
		out.append(e)
	return out

# -------------------------------------------------------------- UI lines

func status(b: Dictionary) -> String:
	var parts: Array = []
	if int(b.id) == int(st().active):
		parts.append("following you")
	var sl := crewing(b)
	var j := job_of(b)
	if sl >= 0:
		parts.append("gunner on turret %d" % (sl + 1))
	elif j != "":
		parts.append(str(JOB_NAMES[j]).to_lower())
	elif int(b.get("hull", -1)) >= 0:
		var oj := "a turret" if int(b.get("slot", -1)) >= 0 else str(JOB_NAMES.get(str(b.get("job", "")), "crew")).to_lower()
		parts.append("%s on your %s" % [oj, str(g.db.hull(int(b.hull)).name)])
	parts.append(skill_line(b))
	return ", ".join(parts)

## Dev (--bots): one of each bot, the first following you, the rest crewing
## the current ship's turrets.
func dev_grant():
	g.S.credits = float(g.S.credits) + 125000.0
	for k in ORDER:
		if owned().size() < MAX_BOTS:
			buy(k)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--bots")
	if i + 1 < args.size() and KINDS.has(args[i + 1]):
		for b in owned():
			if str(b.kind) == args[i + 1]:
				set_active(int(b.id))
	for b in owned():
		if int(b.id) != int(st().active):
			assign(int(b.id))
