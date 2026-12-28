extends "res://src/stations/inside_job.gd"
## A warehouse of drugs, robbed: what the drug vault (drug_vault.gd) and the
## customs burn room (burn_room.gd) share. The contracts come from
## careers/crew_work.gd: type "rob", with m.scene, m.way (WAYS there) and the
## haul as m.stash {hold id: units}, like any other robbery (site_rob.gd).
##
##   the goods     on pallets (stack_at()), each a stack you tag for your loader
##                 robots. A pallet gets lower as units go
##   the dock      your robots come and go by it once it is open (lock_on). It is
##                 never shut again, so it is always a way out
##   being seen    guards and staff notice your robots as well as you
##   the alarm     the door you came in by shuts, and men come from the guard
##                 room, again and again (after_hours.gd POLICE_*)
##
## Goals (warbase_raid.gd) carry {k, name, p, need, verb, doing}: opened(q) says
## what one of them did.

const BOT_R := 200.0             # a guard notices a robot from here
const HELP_T := 30.0             # s from the alarm to the first of them
const PILE := Vector2(38, 26)    # what a pallet takes up
const LOOKS := {"illicit:starsalt": "salt", "illicit:burnrush": "tins", "illicit:driftmoss": "moss"}

var lock_on := false             # your robots can get in

# ------------------------------------------------------------- what a place says

## The middle of each pallet, in tiles, the ones that go first at the end.
func stack_at() -> Array:
	return []

## A goal has been worked through.
func opened(_q: Dictionary):
	pass

## They know you: once, when the alarm goes.
func known():
	pass

## Where the men who answer the alarm come from: [point, room, who they are].
func help() -> Array:
	return [exit_p, start_room, "Guards"]

# -------------------------------------------------------------------- build

func generate():
	opts["way"] = str(mission.get("way", "dock"))
	super()
	pass_ok = way == "shift"
	lock_on = way == "dock"

func low_kit() -> Dictionary:
	return {"look": "store", "per": 90, "door": "steel"}

func dock() -> Dictionary:
	return way_out[1]

func goal(k: String, nm: String, x: float, y: float, need: float, verb: String, doing: String, more := {}) -> Dictionary:
	var q := {"k": k, "name": nm, "p": Vector2(x, y) * T, "t": 0.0, "done": false, "need": need, "verb": verb, "doing": doing}
	q.merge(more, true)
	goals.append(q)
	return q

## A stain on the floor, wider than a tile.
func patch(nm: String, x: float, y: float):
	statics.append([nm, Vector2(x, y) * T, 0.0, RUST_SLOT, -1.4, -9000.0 + y * T])

func gen_cargo():
	var m := mission
	if not m.has("stash_n"):
		m.stash_n = SiteRob.left(self)
		m.want = mini(SiteRob.need(self), maxi(SiteRob.STACK_MIN, m.stash.keys().map(func(k): return int(g.hold.open_room(str(k)))).max()))
	var spots := stack_at()
	var keys: Array = m.stash.keys().filter(func(k): return int(m.stash[k]) > 0)
	keys.sort_custom(func(a, b): return int(m.stash[a]) > int(m.stash[b]))
	var per := maxi(SiteRob.STACK_MIN, ceili(float(SiteRob.left(self)) / float(maxi(1, spots.size() - keys.size() + 1))))
	var i := 0
	for k in keys:
		var n := int(m.stash[k])
		while n > 0 and i < spots.size():
			var u := n if i == spots.size() - 1 else mini(per, n)
			n -= u
			var p: Vector2 = spots[i] * T
			i += 1
			cargo.append({"i": -1, "p": p, "k": "cargo:" + str(k), "n": u, "full": per, "size": "2x2", "tagged": false, "gone": false, "stash": str(k)})
			covers.append(Rect2(p - PILE * 0.5, PILE))

func stack_model(cg: Dictionary) -> String:
	var u := float(cg.n) / maxf(1.0, float(cg.get("full", cg.n)))
	return "vx_hr_%s_%d" % [LOOKS.get(str(cg.stash), "salt"), 1 if u < 0.34 else (2 if u < 0.7 else 3)]

# ---------------------------------------------------------------- the goods

func caught() -> bool:
	return alarm

## Units aboard, and as many as they asked for: what your hold had room for, at
## most.
func haul() -> int:
	return maxi(0, SiteRob.got(self) - int(mission.get("burned", 0)))

func want() -> int:
	return int(mission.want)

func load_p() -> Vector2:
	return dock().p

func tag_cargo(cg: Dictionary) -> bool:
	if not lock_on:
		g.notify("Your robots can't get in: open the dock first", Color("#ff8a4a"))
		return false
	if not super(cg):
		return false
	touched = true
	return true

func _next() -> Dictionary:
	return SiteRob._next(self, player.p)

func _judge():
	if objective.done or haul() <= 0:
		return
	if haul() >= want() or hauling() == 0 and _next().is_empty():
		objective.done = true
		objective.taken = true
		got = true
		g.audio.play("contract", Vector2.ZERO)
		g.notify("That is what they sent you for. Take more, or go while you can", Color("#8fe07a"))

func step_mission(dt: float):
	super(dt)
	if dead or leaving:
		return
	_watch_bots(dt)
	_judge()

func _bot_seen(p: Vector2, face: float, r: float, cone: float) -> bool:
	return bots.any(func(b): return not (b.job as Dictionary).is_empty() and (b.p as Vector2).distance_to(p) < r and absf(angle_difference(face, ((b.p as Vector2) - p).angle())) < cone and los(p, b.p))

func odd(s: Dictionary) -> bool:
	return _bot_seen(s.p, float(s.face), STAFF_R, 1.2)

func _watch_bots(dt: float):
	if alarm or bots.is_empty():
		return
	for e in enemies:
		if not e.dead and str(e.state) == "patrol" and not e.get("surrendered", false) and _bot_seen(e.p, float(e.face), BOT_R, CONE):
			e.notice = float(e.get("notice", 0.0)) + dt * 0.9
			if float(e.notice) >= 1.0:
				g.notify("A guard has seen your robots", Color("#ff6b4a"))
				raise_alarm()
				return

# ---------------------------------------------------------------- the alarm

func raise_alarm():
	if alarm:
		return
	alarm = true
	touched = true
	police_t = HELP_T
	if way != "dock":
		shut_way["shut"] = true
	near = null
	for e in enemies:
		if not e.dead:
			e.state = "fight"
			e.hunt = true
	mission.took = true
	SiteRob.step(self)
	known()
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("Out by %s. More of them in %d seconds" % [_open_names(), int(police_t)], Color("#ff6b4a"), true, "Alarm")
	relight()

func _police():
	var h := help()
	for k in range(2 + int(tier_n() / 2)):
		var e := spawn_enemy(clear_spot((h[0] as Vector2) + Vector2(rng.randf_range(-40, 40), rng.randf_range(-16, 26))), int(h[1]), "")
		e.state = "fight"
		e.hunt = true
		cops += 1
	g.audio.play("alert", Vector2.ZERO)
	g.notify("%s are coming out of %s" % [h[2], str(pd.rooms[int(h[1])][0]).to_lower()], Color("#ff8a5a"))

# ------------------------------------------------------------------ the job

func work_t() -> float:
	return float(hand.get("need", 3.0))

func _finish(q: Dictionary):
	q.done = true
	q.on = false
	sparks.append({"p": q.p, "t": 0.6, "col": Color(1.0, 0.85, 0.4)})
	g.audio.play("clamp", Vector2.ZERO)
	opened(q)

func close_goal(k: String):
	for q in goals:
		if str(q.k) == k:
			q.done = true
			q.on = false

func open_dock():
	lock_on = true
	close_goal("dock")
	g.notify("The dock is open. Tag what you want and your robots fetch it", Color("#8fe07a"))

func goal_prompt(q: Dictionary) -> String:
	if working and q.get("on", false):
		return "%s  %d%%" % [str(q.doing), int(100.0 * float(q.t) / float(q.need))]
	return g.controls.prompt("interact") + " " + str(q.verb)

func update_near():
	super()
	if near is Dictionary and str(near.kind) == "cargo" and not lock_on:
		prompt = "%d %s: open the dock for your robots first" % [int(near.cg.n), g.loadout.item_name(str(near.cg.k)).trim_suffix(" (cargo)")]

func exit_prompt() -> String:
	var busy := hauling()
	return "%s %s%s%s" % [g.controls.prompt("interact"), str(nearest_way().get("go", "Leave")),
		" with %d units" % haul() + ("" if objective.done else ", not enough for the job") if haul() > 0 else " with nothing",
		"" if busy == 0 else "  ·  %d load%s still on the way" % [busy, "" if busy == 1 else "s"]]

func aboard_text() -> String:
	return "%d of %d units aboard" % [haul(), want()]

func objective_text() -> String:
	if not lock_on:
		for q in goals:
			if str(q.k) == "dock":
				return "Open the dock for your robots, %d m" % int((q.p as Vector2).distance_to(player.p) / 10.0)
	if alarm:
		return aboard_text() + ". Get out by %s" % _open_names()
	return aboard_text() + ". Tag what your robots should take"

func feed_suit():
	super()
	if suit == null:
		return
	var here: String = gr.place(floori(player.p.x / T), floori(player.p.y / T))
	var line := "unseen"
	if alarm:
		line = "ALARM"
	elif passes():
		line = "nobody minds you here"
	elif staff.any(func(s): return str(s.st) == "run"):
		line = "somebody is running for the alarm"
	elif pass_ok and not touched:
		line = "put the gun away" if gun_out() else "you're not expected here"
	elif enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
		line = "seen"
	suit.set_place(str(mission.name), "%s  ·  %s" % [here if here != "" else "A passage", line])

# --------------------------------------------------------------------- out

func leave():
	if leaving:
		return
	if hauling() > 0:
		g.notify("%d tagged pallet%s left behind" % [hauling(), "" if hauling() == 1 else "s"], Color("#ff8a4a"))
	var gone := lost()
	super()
	if gone:
		g.ground.fail("they know, and what is left has been moved" if alarm else "there is nothing left to take")

## Walking out now ends it for good.
func lost() -> bool:
	return not objective.done and (alarm or SiteRob.left(self) <= 0)

func down():
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "UNDOCKING", "exit_sub": str(mission.site)})

# -------------------------------------------------------------------- light

func paint_ways(lm):
	for w in way_out:
		if not w.get("shut", false):
			lm.pool(w.p, T * 2.8, Color(1.0, 0.8, 0.5), 0.7)
	SiteStealth.paint(self, lm)

# --------------------------------------------------------------------- draw

func draw_way(v, w: Dictionary, off: bool):
	var p: Vector2 = (w.p as Vector2) + Vector2(0, -T * 0.9)
	var d := str(w.k) == "dock"
	v.put("vx_rf_shutter" if off else "vx_cav_dock" if d else str(w.get("model", "vx_cav_staff")), p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y + 2.0)
	v.add_light(p + Vector2(0, 8), 30.0, 100.0, Color(1.0, 0.2, 0.15) if off or d and not lock_on else Color(1.0, 0.8, 0.5), 0.6 + (0.4 * sin(t * 7.0) if off else 0.0))

func draw_prize(v):
	draw_staff(v)
