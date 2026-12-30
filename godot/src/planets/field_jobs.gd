extends "res://src/planets/street_jobs.gd"
## Fights over a place on open ground (mission overhaul stage 5, Dec 2026):
## on-foot contracts whose site is a village or a gorge road for as long as
## they last. Reached as scene.street, like the city jobs whose hub this
## extends: the scene already asks that hub about everything (surface.gd).
##
##   "settle"   settlement.gd    hold a walled village: set down its turrets,
##                               barricades and floodlight, then hold on
##   "convoy"   convoy.gd        stop three crawlers in a gorge and take, free
##                               or burn what they carry
##   "ride"     convoy.gd        the same road from the other side: ride with them
##   "assault"  base_assault.gd  get into a walled base your own way, shut down
##                               two of its three posts, take its commander
##   "fallen"   crashed_ship.gd  a capital ship in two halves, and two crews
##                               who were there first
##   "icebreak" prison_run.gd    not a contract: the last of the way out of prison
##
## The ground is laid out by field_gen.gd: ground_for() swaps the wild site's
## kind while the contract is on, so no site a save knows ever changes.
##
## Shared here:
##   * things (thing): what enemies can go for besides you: turrets,
##     barricades, people, crawlers. They pick the nearest (target), shoot
##     (foe_shot) and bite it (surface.gd wild_bite); lost() on the job is told;
##   * marchers (attacker): enemies with a goal of their own, who find their
##     way round the walls (way);
##   * work you hold on to (toil): stand still by it and it gets done;
##   * jobs the Burro mech can do as well (heavy): it takes seconds where your
##     hands take most of a minute, and what one began the other finishes. The
##     client leaves a mech where you land if you brought none (LENDS);
##   * leaving in the middle (left) loses the contract.
## Nothing here locks your guns or calls the police: that is the city's.

const Gen := preload("res://src/planets/surface_gen.gd")
const FIELD := {"settle": "res://src/planets/settlement.gd", "convoy": "res://src/planets/convoy.gd", "ride": "res://src/planets/convoy.gd",
	"assault": "res://src/planets/base_assault.gd", "fallen": "res://src/planets/crashed_ship.gd",
	"icebreak": "res://src/planets/prison_run.gd"}
const GROUND := {"settle": "settlement", "convoy": "gorge", "ride": "gorge", "assault": "fortress", "fallen": "fallen", "icebreak": "camp"}
const LENDS := ["assault", "fallen"]
const REACH_MAX := 330.0         # they don't notice a turret further off than this
const PICK_T := 0.35             # s between looks round for something to shoot
const WAY_T := 0.3

var things: Array = []           # see thing()
var boxes: Array = []            # {p, used}: magazines, see box_near()
var toil := {}                   # {id, at, t, need, r, do, text, kind, of}

static func wants(scene) -> bool:
	return FIELD.has(str(scene.contract.get("type", "")))

## The wild site a contract is at, as the place it is about.
static func ground_for(scene) -> Dictionary:
	var c: Dictionary = scene.contract
	var out: Dictionary = scene.site.duplicate()
	out.kind = GROUND[str(c.type)]
	out.seed = int(scene.site.seed) ^ (int(c.seed) & 0xffff)
	out.ride = str(c.type) == "ride"
	out.lost = str(c.get("sv", "")) == "evac"
	return out

func begin():
	rng.seed = int(m.seed) ^ 0x3a77
	s.map.reached = Gen.reach(s.map, Gen.tile_of(s.map.spawn))
	nav = Nav.new(s.map, s.solids + s.covers, [])
	job = load(FIELD[str(m.type)]).new(self)
	s.objective = {"kind": "street", "p": s.map.focus, "done": false, "taken": false}
	job.start()

# ------------------------------------------------------------------ things

## Something the other side can hurt. more: a, b (it is a line, not a spot),
## r (how big), pull (under 1: they would rather have this), plate (the share
## of a hit that gets through).
func thing(kind: String, p: Vector2, hp: float, more := {}) -> Dictionary:
	var th := {"thing": true, "kind": kind, "p": p, "hp": hp, "max": hp, "r": 10.0, "pull": 1.0, "hit": 0.0, "off": false}
	th.merge(more, true)
	things.append(th)
	return th

func unthing(th: Dictionary):
	for i in range(things.size()):
		if is_same(things[i], th):
			things.remove_at(i)
			return

func alive(th: Dictionary) -> bool:
	return float(th.hp) > 0.0 and not bool(th.off)

func hurt_thing(th: Dictionary, dmg: float, from: Vector2):
	if not alive(th) or over:
		return
	th.hp = float(th.hp) - dmg * float(th.get("plate", 1.0)) * (s.cover_mult(th.p, from) if str(th.kind) == "man" else 1.0)
	th.hit = 1.0
	if float(th.hp) <= 0.0:
		th.hp = 0.0
		job.lost(th, from)

func mend(th: Dictionary, share: float):
	th.hp = minf(float(th.max), float(th.hp) + float(th.max) * share)

func target(e: Dictionary, best: Dictionary) -> Dictionary:
	if over or e.get("turned", false):
		return best
	var bd: float = e.p.distance_to(best.p) if not best.is_empty() else INF
	if s.t >= float(e.get("tg_t", 0.0)):
		e.tg_t = s.t + PICK_T * rng.randf_range(0.8, 1.2)
		e.tg = _pick(e)
	var th: Dictionary = e.get("tg", {})
	if th.is_empty() or not alive(th):
		return best
	var p := _at(th, e.p)
	if e.p.distance_to(p) * float(th.pull) > bd:
		return best
	return {"p": p, "ally": null, "beast": th}

func _at(th: Dictionary, from: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(from, th.a, th.b) if th.has("a") else th.p

func _pick(e: Dictionary) -> Dictionary:
	var out := {}
	var bd := minf(REACH_MAX, maxf(170.0, float(e.get("range", 200.0))))
	for th in things:
		if not alive(th):
			continue
		var p := _at(th, e.p)
		var d: float = e.p.distance_to(p)
		if str(th.kind) == "wall" and (d > 70.0 or float(e.get("stuck", 0.0)) < 0.5):
			continue                    # nobody stops for a barricade they can walk round
		if d * float(th.pull) < bd and s.los(e.p, p):
			bd = d * float(th.pull)
			out = th
	return out

func foe_shot(b: Dictionary, q: Vector2) -> bool:
	if over:
		return false
	for th in things:
		if not alive(th):
			continue
		var hit := false
		if th.has("a"):
			var c := Geometry2D.get_closest_points_between_segments(b.p, q, th.a, th.b)
			hit = c[0].distance_to(c[1]) < float(th.r)
		else:
			hit = Geometry2D.get_closest_point_to_segment(th.p, b.p, q).distance_to(th.p) < float(th.r)
		if hit:
			s.acts.splash(q, (b.v as Vector2).angle(), s.GUN_H)
			hurt_thing(th, float(b.dmg), b.p - (b.v as Vector2).normalized() * 200.0)
			return true
	return false

func shot(b: Dictionary, q: Vector2):
	if float(b.life) > 0.0 and b.player and not over:
		job.shot(b, q)

func blast(p: Vector2, r: float, dmg: float):
	if not over:
		job.blast(p, r, dmg)

# ---------------------------------------------------------------- marchers

## One of them, on their way to a place.
func attacker(p: Vector2, goal: Vector2, role := "") -> Dictionary:
	var e: Dictionary = s.spawn_enemy(p, 0, role)
	march(e, goal)
	return e

func march(e: Dictionary, goal: Vector2):
	e.state = "fight"
	e.goal = goal
	e.march = true
	e.erase("hunt")

func way(e: Dictionary, to: Vector2, sp: float, dt: float) -> bool:
	if not e.has("march") or e.p.distance_to(to) < 16.0:
		return false
	e.way_t = float(e.get("way_t", 0.0)) - dt
	if float(e.way_t) <= 0.0:
		e.way_t = WAY_T * rng.randf_range(0.8, 1.2)
		e.clear = nav.straight(e.p, to)
	var was: Vector2 = e.p
	if bool(e.clear):
		e.erase("path")
		s.walk_to(e, to, sp, dt)
	else:
		s.walk_path(e, to, sp, dt)
	var went: float = e.p.distance_to(was)
	e.stuck = float(e.get("stuck", 0.0)) + dt if went < sp * dt * 0.35 else maxf(0.0, float(e.get("stuck", 0.0)) - dt * 2.0)
	return true

## Something put down (or gone) on the open ground: in the way of feet, and in
## the way finding, where a long way round is better than through it. How
## long is `cost`: 16 for a barricade, much more for what nobody climbs.
func block(r: Rect2, on: bool, cost := 16.0):
	if on:
		s.covers.append(r)
	else:
		s.covers.erase(r)
	for y in range(floori(r.position.y / T), floori(r.end.y / T) + 1):
		for x in range(floori(r.position.x / T), floori(r.end.x / T) + 1):
			var i: int = y * nav.W + x
			if nav.star.has_point(i):
				nav.star.set_point_weight_scale(i, cost if on else 1.0)
			if on:
				nav.shut[i] |= 4
				if not nav.things.has(i):
					nav.things[i] = []
				nav.things[i].append(r.grow(6.0))
			elif nav.things.has(i):
				(nav.things[i] as Array).erase(r.grow(6.0))

## Boxes of magazines a job leaves about: each fills your guns once.
func short() -> bool:
	return g.loadout.mag_keys().any(func(q): return int(g.loadout.mags(q)) < int(g.personal.MAG_FREE) - 1)

func box_near() -> Dictionary:
	for b in boxes:
		if not bool(b.used) and me().distance_to(b.p) < 38.0 and short():
			return {"do": "box", "at": b.p, "ref": b, "text": "%s Take magazines" % key()}
	return {}

func open_box(b: Dictionary):
	b.used = true
	g.loadout.restock()
	g.audio.play("clamp", Vector2.ZERO, -6.0)

## The nearest one still full, for the playtest bot.
func full_box() -> Vector2:
	var best := Vector2.INF
	for b in boxes:
		if not bool(b.used) and me().distance_to(b.p) < me().distance_to(best):
			best = b.p
	return best

## The playtest bot: low on rounds with a full box about, and once it has set
## off for one it goes there.
var boxed := false
func bot_box(r: float) -> bool:
	boxed = short() and full_box() != Vector2.INF and (boxed or full_box().distance_to(me()) < r)
	return boxed

## A lamp's light up from the ground at p. On high ground a model is drawn
## further up the picture and measures its light from there, so the lamp goes with it.
func lamp(v, p: Vector2, up: float, r: float, col: Color, k: float):
	v.add_light(p - Vector2(0, s.ground_lift(p) * float(v.view_tan)), up, r, col, k)

func draw_boxes(v):
	for b in boxes:
		if s.visible_at(b.p, 30.0):
			var z: float = s.ground_lift(b.p)
			v.put("vx_act_crate_open" if bool(b.used) else "vx_int_crates", b.p, 0.0, 0.9, Color(0, 0, 0, 1), z, b.p.y)
			if not bool(b.used):
				lamp(v, b.p, 16.0, 44.0, Color(0.45, 1.0, 0.7), 0.7 + 0.2 * sin(s.t * 3.0))

func label_boxes():
	for b in boxes:
		if not bool(b.used) and s.visible_at(b.p, 40.0) and short():
			label(b.p, "Magazines", TEAL, 34.0)

func standing() -> int:
	var n := 0
	for e in s.enemies:
		if not e.dead and not e.get("surrendered", false):
			n += 1
	return n

## Rounds of yours from somebody else's gun: a turret's, a settler's.
func friendly(from: Vector2, a: float, dmg: float, far: float, gun := "rifle", col := Color("#8fd8ff")):
	s.bullets.append({"p": from + Vector2.from_angle(a) * 16.0, "v": Vector2.from_angle(a) * s.BULLET_SPEED, "dmg": dmg, "player": true, "from": from,
		"life": far / s.BULLET_SPEED, "col": col})
	s.feel.other_shot({"p": from}, a, gun, col)

# ------------------------------------------------------------- work you hold

## Start on something: stand still by it for `need` seconds.
func hold(id: String, at: Vector2, need: float, text_: String, do: Callable, r := 46.0, kind := "weld"):
	toil = {"id": id, "at": at, "t": 0.0, "need": need, "r": r, "do": do, "text": text_, "kind": kind}
	s.work = {"kind": "cut", "at": at, "u": 0.0, "half": 6.0, "ref": null} if kind == "cut" else {"kind": "salvage", "ref": {"p": at, "t": 0.0, "done": false}, "at": at}
	g.audio.play("clamp", Vector2.ZERO, -8.0)

## Heavy work, for your hands or the mech's arms: `hand` and `mech` are the
## seconds it takes each, and it stays as far along as you left it (k, 0 to 1).
## arm: "drill" or "clamp". The job offers what is left in heavies().
func heavy(id: String, p: Vector2, hand: float, mech: float, text_: String, arm: String, do: Callable, more := {}) -> Dictionary:
	var w := {"id": id, "p": p, "hand": hand, "need": mech, "k": 0.0, "text": text_, "arm": arm, "do": do, "done": false, "r": 58.0}
	w.merge(more, true)
	return w

func mech_work() -> Array:
	return [] if over or not job.has_method("heavies") else (job.heavies() as Array).filter(func(w): return not bool(w.done))

func work_on(w: Dictionary, share: float):
	if bool(w.done):
		return
	w.k = minf(1.0, float(w.k) + share)
	if float(w.k) >= 1.0:
		w.done = true
		(w.do as Callable).call()

## The same by hand: near()'s row for it, and starting on it.
func by_hand() -> Dictionary:
	for w in mech_work():
		if me().distance_to(w.p) < float(w.r):
			return {"do": "heavy", "at": w.p, "ref": w, "text": "%s %s by hand  (%d s; the mech is quicker)" % [key(), str(w.text), ceili(float(w.hand) * (1.0 - float(w.k)))]}
	return {}

func take_on(w: Dictionary):
	hold(str(w.id), w.p, float(w.hand), str(w.text), func(): work_on(w, 1.0), float(w.r))
	toil.t = float(w.k) * float(w.hand)
	toil.of = w

func toiling(dt: float) -> bool:
	if toil.is_empty():
		return false
	if over or s.dead or s.player.moving or float(s.player.roll) > 0.0 or me().distance_to(toil.at) > float(toil.r) + 14.0:
		toil = {}
		s.work = {}
		return true
	toil.t = float(toil.t) + dt
	var u := float(toil.t) / float(toil.need)
	if toil.has("of"):
		toil.of.k = minf(u, 0.999)
	if str(toil.kind) == "cut":
		s.work.u = u
	else:
		s.work.ref.t = u * s.cut_time()
	if u >= 1.0:
		var do: Callable = toil.do
		if s.work.has("ref") and s.work.ref is Dictionary:
			s.work.ref.done = true
		toil = {}
		s.work = {}
		do.call()
	return true

func near() -> bool:
	if not toil.is_empty() and not over:
		s.near = {"kind": "street", "at": toil.at, "do": "", "ref": null}
		s.prompt = "%s  %d%%" % [str(toil.text), int(100.0 * float(toil.t) / float(toil.need))]
		return true
	return super()

func use(nr: Dictionary):
	if toil.is_empty():
		super(nr)

# -------------------------------------------------------------------- step

func step(dt: float):
	if dt <= 0.0:
		return
	for th in things:
		th.hit = maxf(0.0, float(th.hit) - dt * 4.0)
	for i in range(people.size() - 1, -1, -1):
		var a: Dictionary = people[i]
		if a.has("leave"):
			a.leave_t = float(a.leave_t) - dt
			if walk(a, a.leave, 62.0, dt) or float(a.leave_t) <= 0.0:
				if not s.visible_at(a.p, 40.0):
					people.remove_at(i)
	if not s.dead and not s.leaving:
		job.step(dt)
	music(0.0 if over else float(job.heat()))

func npc(_n: Dictionary, _dt: float) -> bool:
	return false

func draw_npc(_v, _n: Dictionary) -> bool:
	return false

func hud() -> Array:
	return [] if over else job.hud()

func lift() -> float:
	return job.lift()

func guard(e: Dictionary, mine: bool) -> float:
	return job.guard(e, mine) if not over and job.has_method("guard") else 1.0

func sight() -> float:
	return job.sight() if job.has_method("sight") else 1.0

func rise(p: Vector2) -> float:
	return job.rise(p) if job != null and job.has_method("rise") else 0.0

func lean() -> Vector2:
	return Vector2.ZERO if over else job.lean()

func left():
	if over or s.dead:
		return
	var why: String = job.leaving()
	if why != "":
		over = true
		g.ground.fail(why)
		s.contract = {}

## How much of it is left, over a thing that has been hit.
func bar(p: Vector2, z: float, k: float, col: Color, w := 26.0):
	var q: Vector2 = p - Vector2(w * 0.5, (s.ground_lift(p) + z) * s.vox.view_tan)
	s.fx_node.draw_rect(Rect2(q, Vector2(w, 3.0)), Color(0, 0, 0, 0.6))
	s.fx_node.draw_rect(Rect2(q, Vector2(w * clampf(k, 0.0, 1.0), 3.0)), col)
