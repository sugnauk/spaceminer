extends "res://src/planets/high_place.gd"
## What the prison ship (prison_ship.gd) and the refinery (refinery.gd) share
## (mission overhaul stage 6, Dec 2026). Both hang in space and are boarded
## from your ship like a station, on the open-air map of high_place.gd:
##
##   * stars below instead of a city, and you leave the way you came in;
##   * `uses`: anything you hold F at for a while (a valve, a lock, a lever),
##     each {k, p, need, verb, doing, ...}; used(u) says what it did;
##   * bars and gates that come and go (block(), unblock()) with the paths
##     patched round them instead of worked out afresh;
##   * furniture placed by room name (put, back, scatter), people in ordinary
##     clothes who fight, and others who take your side.
##
## Sight: walls are `mass`, looked up tile by tile; only big furniture is in
## `solids`.

const Folk3 := preload("res://src/onfoot/folk.gd")

const NAV := 12.0
const BODY := 5.2                # how far off things people on foot keep

var painted: Array = []          # the stars drawn below, for when the real sky is up
var bars: Array = []             # covers that stop everyone until they open
var lanes: Array = []            # [from, to]: ways through that furniture keeps off
var nav_rev := 0                 # goes up when a way opens or shuts
var names: Array = []            # the rooms, in the order of `rooms`
var uses: Array = []
var flip := false
var boss := {}
var hatch := Vector2.ZERO

func sv() -> String:
	return str(mission.get("sv", ""))

## A tile column, or a point, mirrored for half of the seeds.
func fx(x: int, w := 1) -> int:
	return mw - x - w if flip else x

func at(x: float, y: float) -> Vector2:
	return Vector2((mw - x) if flip else x, y) * T

## Every seed has its own dice for what is not a matter of balance.
func dice(k: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(mission.seed), k])
	return r

# -------------------------------------------------------------- the outside

func read_city():
	raised = true
	weather = "clear"
	air = Color(0.05, 0.06, 0.1)

func outdoors() -> bool:
	return false

## Stars, and whatever the site hangs over.
func _below():
	below = Node2D.new()
	below.show_behind_parent = true
	world.add_child(below)
	var area := Rect2(-460, -420, mw * T + 920, mh * T + 900)
	var ground := ColorRect.new()
	ground.color = Color("#05070d")
	ground.position = area.position
	ground.size = area.size
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	below.add_child(ground)
	var r := dice("stars")
	var pts: Array = []
	for i in range(int(area.size.x * area.size.y / 5200.0)):
		pts.append([area.position + Vector2(r.randf() * area.size.x, r.randf() * area.size.y), 0.6 + pow(r.randf(), 3.0) * 1.5, Color.from_hsv(r.randf_range(0.55, 0.68) if r.randf() < 0.7 else 0.09, 0.25, r.randf_range(0.25, 0.9))])
	var sky := Node2D.new()
	painted = [ground, sky]
	sky.draw.connect(func():
		for s in pts:
			sky.draw_rect(Rect2(s[0], Vector2(s[1], s[1])), s[2]))
	below.add_child(sky)

func air_sky() -> Dictionary:
	return {"dark": 0.35, "hide": painted}

func _step_below():
	if below != null:
		below.position = (cam - Vector2(mw, mh) * T * 0.5) * SLIDE

func down():
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "UNDOCKING", "exit_sub": str(mission.site)})

# ------------------------------------------------------------------ sight

func los(a: Vector2, b: Vector2) -> bool:
	if b.x < -200.0 or b.y < -200.0 or b.x > mw * T + 200.0 or b.y > mh * T + 200.0:
		return false
	if not mass.is_empty():
		var n := ceili(a.distance_to(b) / 11.0)
		for i in range(1, n + 1):
			var q := a.lerp(b, float(i) / n) / T
			if mass.has(Vector2i(floori(q.x), floori(q.y))):
				return false
	return super(a, b)

# ---------------------------------------------------- what comes and goes

## The walking grids: coarser than a boarded ship's (these maps are big), and
## bars stop everyone, not only people who go round furniture.
func build_nav():
	nav_c = NAV
	nav_o = 0.0
	var n := nav_size()
	astar = AStarGrid2D.new()
	walk_astar = AStarGrid2D.new()
	for a in [astar, walk_astar]:
		a.region = Rect2i(Vector2i.ZERO, n)
		a.cell_size = Vector2(nav_c, nav_c)
		a.offset = Vector2(nav_o, nav_o)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES if a == astar else AStarGrid2D.DIAGONAL_MODE_NEVER
		a.update()
		a.fill_solid_region(a.region, true)
	for q: Vector2i in tiles:
		for y in range(q.y * 2, q.y * 2 + 3):
			for x in range(q.x * 2, q.x * 2 + 3):
				if _all_floor(Vector2(x, y) * nav_c):
					astar.set_point_solid(Vector2i(x, y), false)
					walk_astar.set_point_solid(Vector2i(x, y), false)
	_nav_mark(astar, solids + bars, 1.0)
	_nav_mark(walk_astar, solids + covers, BODY)

## A body standing here has floor on every side.
func _all_floor(p: Vector2) -> bool:
	return floor_at(p + Vector2(3, 2)) and floor_at(p + Vector2(-3, 2)) and floor_at(p + Vector2(3, -2)) and floor_at(p + Vector2(-3, -2))

func block(r: Rect2):
	covers.append(r)
	bars.append(r)
	if walk_astar != null:
		_nav_mark(astar, [r], 1.0)
		_nav_mark(walk_astar, [r], BODY)
	for b in [player] + enemies + hostages + allies:
		if not b.get("dead", false) and r.grow(8.0).has_point(b.p):
			b.p = clear_spot(b.p)
	_new_paths()

func unblock(r: Rect2):
	covers = covers.filter(func(c): return c != r)
	bars = bars.filter(func(c): return c != r)
	if walk_astar != null:
		patch(r.grow(8.0))
	_new_paths()

## Work out this piece of the walking grids again.
func patch(r: Rect2):
	if walk_astar == null:
		return
	var lo := nav_cell(r.position)
	var hi := nav_cell(r.end)
	var hard: Array = (solids + bars).filter(func(c): return (c as Rect2).grow(6.0).intersects(r))
	var soft: Array = covers.filter(func(c): return (c as Rect2).grow(6.0).intersects(r))
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var c := nav_centre(Vector2i(x, y))
			var shut: bool = not _all_floor(c)
			astar.set_point_solid(Vector2i(x, y), shut or hard.any(func(b): return (b as Rect2).grow(1.0).has_point(c)))
			walk_astar.set_point_solid(Vector2i(x, y), shut or (hard + soft).any(func(b): return (b as Rect2).grow(BODY).has_point(c)))

## Nobody looks for a way that isn't there on every frame.
func walk_path(e: Dictionary, to: Vector2, sp: float, dt: float):
	if float(e.get("lost", 0.0)) > t:
		e.moving = false
		return
	super(e, to, sp, dt)
	if (e.get("path", []) as Array).size() < 2 and (e.p as Vector2).distance_to(to) > 60.0 and not _straight(e.p, to):
		e.lost = t + rng.randf_range(1.2, 2.2)

func _new_paths():
	nav_rev += 1
	for b in enemies + hostages:
		b.erase("path")
		b.erase("fpath")
		b.erase("lost")

# --------------------------------------------------------------- furniture

func put(nm: String, i: int, p: Vector2, sz: Vector2, tall := false, gap := 13.0, flat := false) -> bool:
	if not free_at(p, sz, str(names[i]), gap):
		return false
	var box := Rect2(p - sz * 0.5, sz)
	for u in uses:
		if box.grow(26.0).has_point(u.p):
			return false
	if box.grow(34.0).has_point(hatch):
		return false
	for l in lanes:
		if box.grow(17.0).has_point(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])):
			return false
	props.append([nm, p, 0.0, RUST_SLOT, 0.0, p.y + sz.y * 0.5 - 3.0 if not flat else -8000.0])
	if not flat:
		(solids if tall else covers).append(box)
	return true

## Against the north wall: the first stretch from `u` (0..1) on that is free.
func back(nm: String, i: int, u: float, sz: Vector2, tall := true) -> Vector2:
	var r: Rect2i = rooms[i]
	for k in range(24):
		var x: float = r.position.x + 1.0 + fposmod(u * r.size.x + k * 0.6, maxf(1.0, r.size.x - 2.0))
		if flip:
			x = r.position.x + r.end.x - x
		var y := r.position.y
		while y < r.end.y and gr.place(floori(x), y) != str(names[i]):
			y += 1
		for off in [0.45, 0.8, 1.3, 1.8]:
			var p := Vector2(x, y + off + sz.y / T * 0.5) * T
			if put(nm, i, p, sz, tall, 4.0):
				return p
	return Vector2.INF

func scatter(nm: String, i: int, n: int, sz: Vector2, tall := false) -> Array:
	var r: Rect2i = rooms[i]
	var out: Array = []
	for k in range(n):
		for tries in range(50):
			var p := Vector2(rng.randf_range(r.position.x + 1.2, r.end.x - 1.2), rng.randf_range(r.position.y + 1.4, r.end.y - 1.2)) * T
			if put(nm, i, p, sz, tall):
				out.append(p)
				break
	return out

func chest(i: int):
	var p := scatter("", i, 1, Vector2(20, 14), true)
	if not p.is_empty():
		props.pop_back()
		crates.append({"p": p[0], "rare": false, "open": false})

func light_at(p: Vector2):
	if p != Vector2.INF:
		lamps.append(p + Vector2(0, 14))

# ------------------------------------------------------------------ people

func post(n: int, i: int, role := "", away := 200.0) -> Array:
	var out: Array = []
	for k in range(n):
		for tries in range(50):
			var p := _in_place(i)
			if not blocked(p, 7.0) and p.distance_to(player.p) > away:
				var e := spawn_enemy(p, i, role if role != "mix" else ("" if k == 0 else _role()))
				e.notice = 0.0
				out.append(e)
				break
	return out

func _role() -> String:
	var r := roll_role()
	return "" if r == "sniper" else r

## Somewhere on the tiles that are really this place's.
func _in_place(i: int) -> Vector2:
	var r: Rect2i = rooms[i]
	for k in range(30):
		var q := Vector2i(r.position.x + rng.randi() % r.size.x, r.position.y + rng.randi() % r.size.y)
		if gr.place(q.x, q.y) == str(names[i]):
			return (Vector2(q) + Vector2(0.5, 0.5)) * T
	return (Vector2(r.position) + Vector2(r.size) * 0.5) * T

func lead(e: Dictionary, nm: String, mult := 3.2):
	boss = e
	e.boss = true
	e.hp = float(foe.hp) * mult + 45.0 * tier_n()
	e.max_hp = e.hp
	e.dmg = float(foe.dmg) * 1.35
	e.name = nm
	e.notice = 0.0
	g.bosses.fit(e, mission)

## Busy, they see half as far, and asleep not at all (onfoot/foe_life.gd).
func visible_to(e: Dictionary) -> bool:
	return super(e) and (life == null or life.looks(e, player.p))

## Who lives here, beside the fight (deep_life.gd). A place says for itself.
func make_life():
	return null

func draw_enemy(v, e: Dictionary):
	if e.has("street") and not e.get("surrendered", false):
		var gz := ground_lift(e.p) - (4.0 if float(e.get("scared", 0.0)) > 0.0 else 0.0)
		if life != null and life.has_method("draw_street") and life.draw_street(v, e, gz):
			return
		var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
		Folk3.draw(v, e.street, p, float(e.face), gz, e.p.y + 0.1, float(e.walk), bool(e.moving), "", "", 0.0, 0.6 * float(e.hit))
		return
	super(v, e)

func fighting() -> bool:
	return enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("surrendered", false) and not e.get("turned", false))

# ---------------------------------------------------------------- the uses

func use(k: String, p: Vector2, need: float, verb: String, doing: String, more := {}) -> Dictionary:
	var u := {"k": k, "p": p, "need": need, "verb": verb, "doing": doing, "t": 0.0, "on": false, "shut": false, "mark": false}
	u.merge(more, true)
	uses.append(u)
	return u

func using() -> Dictionary:
	for u in uses:
		if bool(u.on):
			return u
	return {}

## What F does to it now, or "" for nothing (sites say more).
func can_use(u: Dictionary) -> bool:
	return not bool(u.shut)

func used(_u: Dictionary):
	pass

func reach_of(_u: Dictionary) -> float:
	return USE_R

func work_on(dt: float):
	for u in uses:
		if not bool(u.on):
			continue
		if not can_use(u) or bool(player.moving) or float(player.since_hit) < 0.3 or (player.p as Vector2).distance_to(u.p) > reach_of(u) + 6.0:
			u.on = false
			u.t = 0.0
			continue
		working = true
		u.t = float(u.t) + dt
		if float(u.t) >= float(u.need):
			u.on = false
			u.t = 0.0
			used(u)

func update_near():
	super()
	if near is Dictionary and not str(near.kind) in ["crate", "drop", "cargo", "floor"]:
		return
	# the job comes before loot: a body lying on it used to block it for good
	var loot: bool = near is Dictionary and str(near.kind) != "crate"
	var best := {}
	for u in uses:
		var d: float = (player.p as Vector2).distance_to(u.p)
		if (not loot or bool(u.get("mark", false))) and can_use(u) and d < reach_of(u) and (best.is_empty() or d < (player.p as Vector2).distance_to(best.p)):
			best = u
	if best.is_empty():
		return
	near = {"kind": "use", "u": best}
	prompt = "%s  %d%%" % [str(best.doing), int(100.0 * float(best.t) / float(best.need))] if bool(best.on) else g.controls.prompt("interact") + " " + str(best.verb)

func interact():
	if near is Dictionary and str(near.kind) == "use":
		if not bool(near.u.on):
			near.u.on = true
			near.u.t = 0.0
			g.audio.play("tick", Vector2.ZERO, -4.0)
		return
	super()

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Back to your ship" if objective.done else (" Leave (the contract failed)" if objective.get("failed", false) else " Leave (you'll have to start again)"))

func nearest(k: String) -> Dictionary:
	var q := {}
	for u in uses:
		if str(u.k) == k and can_use(u) and (q.is_empty() or (u.p as Vector2).distance_to(player.p) < (q.p as Vector2).distance_to(player.p)):
			q = u
	return q

func metres(p: Vector2) -> int:
	return int(p.distance_to(player.p) / 10.0)

func check_objective():
	pass

func win(line: String):
	if objective.done or objective.get("failed", false):
		return
	objective.done = true
	g.audio.play("contract", Vector2.ZERO)
	g.notify(line, Color("#8fe07a"))

# -------------------------------------------------------------- the alarm

var from_room := 0               # where the squads that answer it come from

## How much longer than usual a fight lasts before somebody calls it in.
func call_k() -> float:
	return 1.0

func squad_line() -> String:
	return "More of them are on their way"

## One of a squad, before it sets off.
func arrive(_e: Dictionary):
	pass

func _rouse():
	alarm = true
	squads = 1 + tier_n() / 2
	squad_t = 9.0
	var l: Array = enemies.filter(func(e): return not e.dead and not e.get("rival", false) and not e.get("surrendered", false))
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	for i in range(mini(3, l.size())):
		l[i].state = "fight"
		l[i].hunt = true
	g.audio.play("alert", Vector2.ZERO)

func _step_alarm(dt: float):
	if not alarm:
		var hot := enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("rival", false) and not e.get("surrendered", false) and float(e.get("stagger", 0.0)) <= 0.0)
		call_t = call_t + dt if hot else maxf(0.0, call_t - dt)
		if call_t > CALL * call_k():
			raise_alarm()
		return
	if squads <= 0:
		return
	squad_t -= dt
	if squad_t > 0.0:
		return
	squads -= 1
	squad_t = SQUAD_GAP
	for k in range(2 + int(tier_n() / 3)):
		var e := spawn_enemy(clear_spot(from + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30))), from_room, "")
		e.notice = 0.0
		arrive(e)
		e.state = "fight"
		e.hunt = true
	g.notify(squad_line(), Color("#ff6b4a"))

# ------------------------------------------------- the test player's next step

var bot_use := {}

## What the job needs next, best first: [where, the use there or {}].
func bot_wants() -> Array:
	return []

## The kinds of use that open a way on.
func bot_opens() -> Array:
	return []

## Does this use open the way to p?
func opens_to(_u: Dictionary, _p: Vector2) -> bool:
	return false

func bot_reach(p: Vector2) -> bool:
	var a := open_tile(player.p)
	var b := open_tile(p)
	return a.x >= 0 and b.x >= 0 and not walk_astar.get_id_path(a, b).is_empty()

var bot_at := [-9.0, Vector2.ZERO]

## Worked out twice a second: it looks for a way to each in turn.
func bot_goal() -> Vector2:
	if t - float(bot_at[0]) > 0.5 or t < float(bot_at[0]) or not bot_use.is_empty() and not can_use(bot_use):
		bot_at = [t, _bot_goal()]
	return bot_at[1]

func _bot_goal() -> Vector2:
	bot_use = {}
	var l: Array = [[hatch, {}]] if objective.done or objective.get("failed", false) else bot_wants()
	for w in l:
		if bot_reach(w[0]):
			bot_use = w[1]
			return w[0]
	var ways: Array = uses.filter(func(u): return str(u.k) in bot_opens() and can_use(u))
	ways.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	if not l.is_empty():
		ways = ways.filter(func(u): return opens_to(u, l[0][0])) + ways
	for u in ways:
		if bot_reach(u.p):
			bot_use = u
			return u.p
	return hatch

## Uses of these kinds that can be used, nearest first, as bot_wants() has them.
func _todo(kinds: Array, only := Callable()) -> Array:
	var l: Array = uses.filter(func(u): return str(u.k) in kinds and can_use(u) and (not only.is_valid() or only.call(u)))
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	return l.map(func(u): return [u.p, u])

# --------------------------------------------------------------- the frame

## What the place itself does, then what the job wants.
func step_site(_dt: float):
	pass

func _step_job(_dt: float):
	pass

func step_mission(dt: float):
	_step_alarm(dt)
	working = false
	step_site(dt)
	if dead or leaving:
		return
	work_on(dt)
	for i in range(hostages.size()):
		var h: Dictionary = hostages[i]
		if h.following:
			follow(h, player.p if i == 0 else hostages[i - 1].p, 22.0, dt)
	_step_job(dt)
	music_heat = 3.0 if alarm and fighting() else (2.0 if fighting() else (1.0 if not objective.done else 0.6))

func up_at(p: Vector2, h: float) -> Vector2:
	return p - Vector2(0, (h + floor_rise(p)) * vox.view_tan)

func draw_goal(_v, _q: Dictionary):
	pass

func draw_fx():
	super()
	for u in uses:
		if not can_use(u) or not visible_at(u.p, 60.0) or not (bool(u.mark) or float(u.t) > 0.0):
			continue
		var m := up_at((u.p as Vector2) + Vector2(0, -14), 58.0 + 2.0 * sin(t * 3.0))
		fx_node.draw_colored_polygon(PackedVector2Array([m + Vector2(-4, -6), m + Vector2(4, -6), m]), Color("#ffce69"))
		if float(u.t) > 0.0:
			fx_node.draw_arc(m + Vector2(0, -14), 6.0, -PI / 2, -PI / 2 + TAU * minf(1.0, float(u.t) / float(u.need)), 24, Color("#8fe07a"), 2.4)

func place_now() -> String:
	var nm: String = gr.place(floori(player.p.x / T), floori(player.p.y / T))
	return nm if nm != "" else str(mission.site)

func mood_line() -> String:
	return "ALARM" if alarm else ("they are calling it in" if call_t > 0.0 else ("seen" if fighting() else "unseen"))

func feed_suit():
	super()
	if suit == null:
		return
	suit.set_place(str(mission.name), "%s  ·  %s" % [place_now(), mood_line()])
	if near is Dictionary and str(near.kind) == "use":
		suit.set_prompt(prompt, world.position + ((near.u.p as Vector2) - Vector2(0, 30.0 + floor_rise(near.u.p) * vox.view_tan)) * world.scale)
