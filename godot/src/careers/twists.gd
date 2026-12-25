extends RefCounted
## Mission twists (missions play item 1, Dec 2026). Reached as g.twists.
## Every mission rolls one surprise from its kind's pool, kept hidden until
## it happens (the contract card never says), Star Citizen style:
##
##   reinforce  more of the enemy arrive partway through
##   rival      a rival crew turns up after the same prize and fights everyone
##   flee       the target breaks off and runs: stop them or the job is lost
##   distress   a distress call nearby: answer it for extra pay (or walk into
##              a pirate lure)
##
## Space board jobs (jobs.gd kinds, conflict and story work built on them,
## combat ladder rungs) roll on accept (on_accept, from jobs.on_accept) into
## o.mtwist and play out here (step(), called from jobs.step() at the job's
## planet). On-foot contracts (ground.gd) roll when the offer is made
## (roll_foot) into m.mtwist; the site scene plays them out
## (src/stations/site_twist.gd). Planet surface jobs roll from SURFACE and
## play out with dropships (play item 7, src/planets/dropships.gd). The key is "mtwist" because cargo contracts
## already use "twist" for their own kinds (merchant.gd).
##
## State on the contract dict (old saves have none and play as before):
## mtwist, tw_t (seconds engaged), tw_on (it has happened), tw_end (how it
## ended: "met", "lure", "missed", "caught", "escaped"), tw_left (seconds
## left on a run or a call), tw_p (the distress beacon).

var g

const SPACE := {
	"extract": ["reinforce", "rival", "distress"], "jumpers": ["flee", "reinforce", "distress"],
	"bounty": ["flee", "reinforce", "distress"], "salvage": ["rival", "reinforce", "distress"],
	"prospect": ["rival", "distress"], "combat": ["reinforce", "distress"],
	"convoy": ["reinforce", "distress"], "blockade": ["reinforce", "distress"],
}
const FOOT := {
	"clear": ["reinforce", "rival", "distress"], "rescue": ["reinforce", "rival", "distress"],
	"bounty": ["flee", "reinforce", "rival"], "core": ["rival", "distress"], "rob": ["rival"], "vault": ["rival", "distress"],
	"raid": ["reinforce", "rival", "distress"], "strike": ["reinforce", "distress"],
	"defend": ["rival", "distress"], "hostage": ["reinforce", "rival", "distress"],
	"escort": ["reinforce", "distress"], "assassin": ["reinforce", "rival"],
}
## Planet surface jobs (ground.gd SURFACE_TYPES): squads come by dropship.
const SURFACE := {
	"clear": ["reinforce", "rival", "distress"], "bounty": ["flee", "reinforce", "rival"],
	"rescue": ["reinforce", "rival", "distress"], "salvage": ["rival", "reinforce", "distress"],
	"hunt": ["rival", "distress"], "survey": ["distress"],
}
const NAMES := {"reinforce": "Reinforcements", "rival": "Rival crew", "flee": "The target ran", "distress": "Distress call"}

const NEAR := 1500.0            # within this of the site you count as engaged
const REINFORCE_AT := 25.0      # s engaged before reinforcements jump in
const RIVAL_AT := 6.0           # s engaged before a rival crew shows up
const DISTRESS_AT := 4.0        # s at the planet before the call comes in
const DISTRESS_LIFE := 240.0    # s the call stays open
const DISTRESS_R := 180.0       # fly this close to answer it
const DISTRESS_PAY := 0.2       # survivors pay this share of the job's credits
const LURE_ODDS := 0.3          # share of calls that are a pirate lure
const FLEE_AT := 0.5            # the target runs below this share of its hull
const FLEE_T := 35.0            # s to stop them before the jump drive spools (less 2 s a tier)
const FLEE_SPEED := 0.6         # times their class speed while they spool
const STRIP_RATE := 0.5         # salvage: a rival over the wreck strips it this fast

func _init(game):
	g = game

# ---------------------------------------------------------------- rolling

func _pick(pool: Array, seed_v: int) -> String:
	if pool.is_empty():
		return ""
	return str(pool[absi(seed_v) % pool.size()])

## jobs.on_accept() calls this: the job's hidden twist. Easy jobs only get a
## distress call, and a new pilot's first job (`starter`, ladder rung 0) gets nothing.
func on_accept(o: Dictionary):
	if o.has("mtwist") or o.has("starter"):
		return
	if bool(o.get("ladder", false)) and int(o.get("rung", -1)) == 0:
		return
	var pool: Array = SPACE.get(str(o.get("kind", "")), [])
	if int(o.get("tier", 0)) <= 0:
		pool = pool.filter(func(k): return k == "distress")
	# from the job's id, so rolling takes nothing from the shared RNG
	var k := _pick(pool, hash("%s:%d" % [str(o.get("kind", "")), int(o.get("id", 0))]))
	if k != "":
		o.mtwist = k

## ground.gd calls this for each on-foot offer it makes (not the tutorial).
func roll_foot(m: Dictionary, rng: RandomNumberGenerator):
	var pools: Dictionary = SURFACE if m.has("site_key") else FOOT
	var k := _pick(pools.get(str(m.get("type", "")), []), rng.randi())
	if k != "":
		m.mtwist = k

# ------------------------------------------------------------ space side

## The faction the job fights.
func foe_fac(o: Dictionary) -> String:
	if g.jobs.sided(o) and g.get("cjobs") != null:
		return g.cjobs.ship_fac(o, "vharr")
	var f := str(o.get("foe", ""))
	if f in ["vharr", "rust"]:
		return f
	return "rust" if str(o.get("kind", "")) in ["combat", "convoy"] else "vharr"

func rival_fac(o: Dictionary) -> String:
	return "vharr" if foe_fac(o) == "rust" else "rust"

## Where the job's action is right now.
func centre(o: Dictionary) -> Vector2:
	if str(o.get("kind", "")) == "convoy" and g.get("jobs") != null:
		var ships: Array = g.jobs.convoy(o)
		if not ships.is_empty():
			return g.jobs.convoy_centre(ships)
	return o.get("site", Vector2.ZERO)

func engaged(o: Dictionary, pos: Vector2) -> bool:
	if str(o.get("kind", "")) == "convoy":
		return bool(o.get("spawned", false))
	return o.get("site", null) is Vector2 and pos.distance_to(o.site) < NEAR

## Twist ships still standing.
func ships(o: Dictionary) -> Array:
	var out: Array = []
	var wi := int(o.get("planet", -1))
	if wi < 0 or wi >= g.S.worlds.size():
		return out
	for s in g.S.worlds[wi].get("warships", []):
		if int(s.get("twist", -1)) == int(o.id) and float(s.hp) > 0.0:
			out.append(s)
	return out

## Who turned up, in a word.
func _who(o: Dictionary, made: Array, fac: String) -> String:
	return g.combat.whose(made[0]) if not made.is_empty() else str(g.factions.def(fac).get("short", "Hostile"))

## Raiders are pirates, unless the job is against the Clans themselves.
func _ship(o: Dictionary, wi: int, fac: String, cls: String, p: Vector2) -> Dictionary:
	return g.jobs._raider(o, wi, cls, p) if fac == "rust" else g.combat.spawn(wi, fac, cls, p)

func _spawn(o: Dictionary, wi: int, fac: String, n: int, at: Vector2, guard: bool) -> Array:
	var tier := int(o.get("tier", 0))
	var out: Array = []
	for k in range(n):
		var cls := "fighter" if k == 0 or tier < 2 else "corvette"
		var s: Dictionary = g.combat.toughen(_ship(o, wi, fac, cls, at + Vector2.from_angle(TAU * k / maxf(1.0, n)) * 70.0), tier, false)
		s.home = o.get("site", at)
		s.aggro = true
		s.twist = int(o.id)
		if guard:
			s.guard = int(o.id)     # counts with the job's group (a combat rung waits for them)
		out.append(s)
	return out

## jobs.step() calls this for each active job at the current planet.
func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var k := str(o.get("mtwist", ""))
	if k == "" or str(o.get("tw_end", "")) != "":
		return
	if not bool(o.get("tw_on", false)):
		if k == "distress" or engaged(o, pos):
			o.tw_t = float(o.get("tw_t", 0.0)) + dt
		var at: float = {"reinforce": REINFORCE_AT + float(absi(int(o.id)) % 15), "rival": RIVAL_AT, "distress": DISTRESS_AT}.get(k, 0.0)
		if k == "flee":
			var tg: Dictionary = g.jobs.target_ship(o)
			if tg.is_empty() or tg.get("disabled", false) or float(tg.hp) > g.combat.hp_cap(tg) * FLEE_AT:
				return
		elif float(o.get("tw_t", 0.0)) < at:
			return
		_fire(o, k, wi, pos)
		return
	match k:
		"flee":
			_step_flee(o, wi, dt)
		"distress":
			_step_distress(o, wi, pos, dt)
		"rival":
			if str(o.kind) == "salvage":
				for s in ships(o):
					if s.p.distance_to(o.site) < g.jobs.SALVAGE_R * 2.5:
						o.t = maxf(0.0, float(o.get("t", 0.0)) - dt * STRIP_RATE)
						break

func _alert(text: String, col := Color("#ff8a5c")):
	if not g.smoke:
		g.combat.alert(text, col)

func _fire(o: Dictionary, k: String, wi: int, pos: Vector2):
	o.tw_on = true
	var tier := int(o.get("tier", 0))
	match k:
		"reinforce":
			var c := centre(o)
			var at: Vector2 = c + (pos - c).normalized().rotated(randf_range(-1.2, 1.2)) * 650.0 if pos != c else c + Vector2(650, 0)
			var rs := _spawn(o, wi, foe_fac(o), clampi(1 + tier / 2, 1, 3), at, true)
			_alert("Reinforcements jumping in: %s ships on the scope" % _who(o, rs, foe_fac(o)))
		"rival":
			var c2: Vector2 = o.get("site", pos)
			var rc := _spawn(o, wi, rival_fac(o), 2 if tier < 3 else 3, c2 + Vector2.from_angle(randf() * TAU) * 420.0, false)
			var what := "stripping the wreck" if str(o.kind) == "salvage" else "after the same prize"
			_alert("A rival %s crew has turned up, %s" % [_who(o, rc, rival_fac(o)), what])
		"flee":
			var s: Dictionary = g.jobs.target_ship(o)
			s.scripted = true      # moved here, not by the combat AI
			s.tid = -1
			var away: Vector2 = (s.p - pos).normalized() if s.p != pos else Vector2.RIGHT
			o.tw_to = s.p + away * 3000.0
			o.tw_left = maxf(15.0, FLEE_T - 2.0 * tier)
			_alert("%s is running: their jump drive spools in %d s. Disable them first" % [str(o.get("target", "The target")), int(o.tw_left)])
		"distress":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(o.id) * 4241
			var rg: Dictionary = g.rocks.ring(wi)
			var ang: float = rng.randf() * TAU
			o.tw_p = (rg.c + Vector2.from_angle(ang) * (float(rg.out) + rng.randf_range(150.0, 700.0))).round()
			o.tw_left = DISTRESS_LIFE
			o.tw_lure = rng.randf() < LURE_ODDS
			_alert("Distress call: a crew is calling for help %d m away. Answer it for a reward" % int(pos.distance_to(o.tw_p) / 10.0), Color("#ffd27a"))

func _step_flee(o: Dictionary, wi: int, dt: float):
	var s: Dictionary = g.jobs.target_ship(o)
	if s.is_empty() or s.get("disabled", false):
		o.tw_end = "caught"
		if not s.is_empty():
			s.erase("scripted")
		return
	s.tid = -1
	g.combat.fly(s, o.tw_to, dt, FLEE_SPEED)
	o.tw_left = float(o.tw_left) - dt
	if float(o.tw_left) <= 0.0:
		o.tw_end = "escaped"
		g.S.worlds[wi].warships.erase(s)
		if not g.smoke:
			g.fx_spark(s.p, Color(0.5, 0.8, 1.0), 1.0)
		g.jobs.fail(o, "%s jumped out" % str(o.get("target", "the target")))

func _step_distress(o: Dictionary, wi: int, pos: Vector2, dt: float):
	o.tw_left = float(o.tw_left) - dt
	if float(o.tw_left) <= 0.0:
		o.tw_end = "missed"
		_alert("The distress call has gone silent", Color("#9fb3c8"))
		return
	if pos.distance_to(o.tw_p) > DISTRESS_R:
		return
	if bool(o.get("tw_lure", false)):
		o.tw_end = "lure"
		_spawn(o, wi, "rust", 2, o.tw_p + Vector2(260, 0), false)
		_alert("It was a pirate lure! Raiders decloaking")
		return
	o.tw_end = "met"
	var pay := tw_pay(o)
	g.earn(pay)
	if not g.smoke:
		g.notify("You took the stranded crew aboard: +%s CR" % g.fmt(pay), Color("#8fe07a"))

## What answering a distress call pays.
func tw_pay(o: Dictionary) -> float:
	var c := float(o.get("reward", {}).get("credits", 0.0)) * DISTRESS_PAY
	return g.pay.tidy(c) if g.get("pay") != null else roundf(c)

## Twist ships leave with the job (jobs.on_abandon, economy.complete).
func cleanup(o: Dictionary):
	var wi := int(o.get("planet", -1))
	if wi < 0 or wi >= g.S.worlds.size():
		return
	var ws: Array = g.S.worlds[wi].get("warships", [])
	for s in ws.duplicate():
		if int(s.get("twist", -1)) == int(o.id) and not s.get("disabled", false):
			ws.erase(s)

# ----------------------------------------------------------- read-outs

## A line for the objectives checklist once the twist has happened ({} before).
func line(o: Dictionary) -> Dictionary:
	if not bool(o.get("tw_on", false)):
		return {}
	var end := str(o.get("tw_end", ""))
	match str(o.get("mtwist", "")):
		"reinforce":
			var n := ships(o).size()
			return {"text": "Reinforcements arrived" + ("  %d left" % n if n > 0 else ""), "state": "now" if n > 0 else "done"}
		"rival":
			var n2 := ships(o).size()
			return {"text": "A rival crew is here" + ("  %d left" % n2 if n2 > 0 else ""), "state": "now" if n2 > 0 else "done"}
		"flee":
			if end == "":
				return {"text": "Disable %s before they jump  (%d s)" % [str(o.get("target", "the target")), ceili(float(o.get("tw_left", 0.0)))], "state": "now"}
			return {"text": "%s tried to run" % str(o.get("target", "The target")), "state": "done"}
		"distress":
			match end:
				"":
					var d := int(g.S.player.distance_to(o.tw_p) / 10.0) if int(g.S.current) == int(o.get("planet", -1)) else -1
					var left := int(float(o.get("tw_left", 0.0)))
					return {"text": "Optional: answer the distress call%s  (%d:%02d left)  +%s CR" % [("  %d m" % d) if d >= 0 else "", left / 60, left % 60, g.fmt(tw_pay(o))], "state": "bonus"}
				"met":
					return {"text": "Answered the distress call  +%s CR" % g.fmt(tw_pay(o)), "state": "met"}
				"lure":
					return {"text": "The distress call was a pirate lure", "state": "missed"}
			return {"text": "The distress call went unanswered", "state": "missed"}
	return {}

## A debrief line for the twist ("" when nothing happened).
func debrief(o: Dictionary) -> String:
	if not bool(o.get("tw_on", false)):
		return ""
	match str(o.get("mtwist", "")):
		"reinforce":
			return "⚑ Twist: you beat back their reinforcements"
		"rival":
			return "⚑ Twist: a rival crew tried to take the prize"
		"flee":
			return "⚑ Twist: %s ran, and you caught them" % str(o.get("target", "the target"))
		"distress":
			match str(o.get("tw_end", "")):
				"met":
					return "⚑ Twist: you answered a distress call (+%s CR)" % g.fmt(tw_pay(o))
				"lure":
					return "⚑ Twist: you flew into a pirate lure and lived"
			return "⚑ Twist: a distress call went unanswered"
	return ""

## The distress beacon on the planet view.
func draw(d, wi: int):
	var ci = d.ci
	var k := 1.0 / maxf(0.3, g.zoom)
	for o in g.S.contracts.active:
		if str(o.get("mtwist", "")) != "distress" or not bool(o.get("tw_on", false)) or str(o.get("tw_end", "")) != "" or int(o.get("planet", -1)) != wi:
			continue
		var p: Vector2 = o.tw_p
		if not d.visible(p, DISTRESS_R + 40.0):
			continue
		var col := Color("#ffd27a")
		var pulse := fmod(g.time * 0.8, 1.0)
		ci.draw_arc(p, DISTRESS_R * pulse, 0, TAU, 40, Color(col, 0.7 * (1.0 - pulse)), 2.0 * k)
		ci.draw_arc(p, DISTRESS_R, 0, TAU, 48, Color(col, 0.25), 1.5 * k)
		ci.draw_circle(p, 3.0 * k, col)
		d.label(p + Vector2(0, -DISTRESS_R - 10.0 * k), "DISTRESS CALL", col, 12)

## The on-foot debrief line ("" when nothing happened).
func foot_debrief(m: Dictionary) -> String:
	if not bool(m.get("tw_on", false)):
		return ""
	var sf := m.has("site_key")
	match str(m.get("mtwist", "")):
		"reinforce":
			return "⚑ Twist: " + ("a dropship brought them reinforcements" if sf else "reinforcements came through the airlock")
		"rival":
			return "⚑ Twist: a rival crew " + ("dropped in" if sf else "boarded") + " for the prize"
		"flee":
			if sf:
				return "⚑ Twist: %s ran for a pickup dropship" % str(m.get("boss", "the target"))
			var way := "a back way out of the cave" if str(m.get("type", "")) == "bounty" else "an escape shuttle"
			return "⚑ Twist: %s ran for %s" % [str(m.get("boss", "the target")), way]
		"distress":
			if sf and str(m.get("tw_end", "")) == "met":
				return "⚑ Twist: you patched up a downed pilot"
			return "⚑ Twist: you patched up a stranded crewman" if str(m.get("tw_end", "")) == "met" else "⚑ Twist: a distress call went unanswered"
	return ""
