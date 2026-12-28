extends RefCounted
## Run them down (street_jobs.gd type "chase"). A courier waits near the top
## of the market canyon and bolts when you come close, zigzagging down its
## levels to a ride out of town: a boat at the jetty, a car on the south
## street, or a ship on a pad ("ship"). They run a little faster than you
## walk and slower than you sprint, so your stamina decides it, with
## stims behind it. They pull stalls down behind them: vault those at a
## sprint, and drop off a terrace where that cuts a corner.
## Catch up and tackle them (slide into them, interact or strike): brought in alive and
## unhurt pays more.
##
## Variations (m.sv): "ship" (a longer run to the spaceport), "friends" (some
## of the gang hold the stairs, and shoot), "drop" (they throw the goods
## away: fetch those, or stay on them).
##
## street_tail.gd starts one too, from wherever the mark is (start_from).

const T := 24.0
const RUN := 120.0               # you walk 112 and sprint 162
const HEAD_T := 4.0              # s of a flat-out start
const HEAD_K := 1.4
const TIRE_T := 20.0             # s before they start to flag
const TIRED := 0.82
const WAKE := 170.0
const SHIP_RUN := 6500.0           # how long a run to a ship should be
const ALIVE := 1.2
const HURT_K := 0.72             # how a wound slows them
const HP := 70.0
const SPILL_GAP := [4.5, 7.5]
const SPILL_R := 25.0
const SPILL_T := 16.0
const SPILL_PACE := 0.42
const SPILL_K := 0.66            # how big it lies: low enough to vault
const SPILL_BOX := Vector2(40, 24)
const SPILL_H := 17.0
const SLIDE_R := 26.0            # a slide this near takes their legs
const JUMP_R := 27.0
const DOWN_T := 1.3
const LINES := ["Oh no. No, no, no!", "Not today!", "It's not mine! I'm only carrying it!"]
const RIDES := {"boat": "the boat", "car": "the car", "ship": "the ship"}

var h
var s
var stage := "wait"
var run := {}                    # the one running
var ids := PackedInt64Array()    # their way, tile by tile
var total := 1.0
var ledges: Array = []
var ways: Array = []             # the ways they could go: {ids, path, ledges}
var spills: Array = []           # {p, a, k, t}
var spill_t := 3.0
var t := 0.0
var end_p := Vector2.ZERO
var end_kind := "car"
var end_at := Vector2.ZERO       # where the ride itself stands
var end_a := 0.0
var end_model := "vx_cd_car_v3"
var end_k := 1.0
var gone := 0.0                  # the ride pulling away
var hp := HP
var bag := {}
var friends: Array = []
var sprung := false
var spooked := false             # a tail that went wrong
var down_t := 0.0

func _init(hub):
	h = hub
	s = h.s

func start():
	var mk: Rect2 = h.area("market")
	var top := Rect2(mk.position + Vector2(mk.size.x * 0.12, 18.0 * T), Vector2(mk.size.x * 0.76, 11.0 * T))
	var p := _corner_off(top, mk)
	run = h.person(p, h.Folk.make("racer", int(h.m.seed) % 99999, 18), {"doing": "browse", "aloof": true, "satchel": true})
	_ride_out()
	_ways()
	s.objective = {"kind": "street", "p": p, "done": false, "taken": false}
	h.Rows.lay(h, ways.map(func(w): return [run.p] + Array(w.path)))

## Somewhere near the top with a way out that isn't the way you come in.
func _corner_off(top: Rect2, mk: Rect2) -> Vector2:
	var stop: Vector2 = s.map.stops.market
	var best: Vector2 = h.nav.at(h.nav.near(top.get_center(), 20))
	var bv := INF
	for _k in range(8):
		var p: Vector2 = h.nav.spot(top, h.rng, true, stop, 330.0)
		if p == Vector2.INF:
			continue
		var came := Array(h.nav.tiles(stop, p)).slice(-14)
		var v := INF
		for fx in [0.24, 0.76]:
			var out := Array(h.nav.tiles(p, h.nav.at(h.nav.near(mk.position + Vector2(mk.size.x * fx, 36.0 * T), 8)))).slice(0, 14)
			v = minf(v, out.filter(func(i): return came.has(i) or came.has(i + 1) or came.has(i - 1)).size())
		if v < bv:
			bv = v
			best = p
	return best

## A tail that was noticed: the mark runs from where they stand.
func start_from(who: Dictionary):
	spooked = true
	run = who
	run.goal = Vector2.INF
	h.m.erase("sv")
	_ride_out()
	_bolt()

# ---------------------------------------------------------------- the way

## From side to side down the canyon, a level or two at a time. Both hands of
## it are worked out while they wait (it takes a moment), and as they bolt
## they take the one that starts out away from you.
func _ways():
	var mk: Rect2 = h.area("market")
	for right: bool in [true, false]:
		var stops: Array = []
		if s.map.has("run_spots"):               # a city with streets of its own says where (city_plan.gd)
			for k in range(1, maxi(s.map.run_spots[0].size(), s.map.run_spots[1].size()) if end_kind != "ship" else 2):
				var l: Array = s.map.run_spots[int(right)]
				right = not right
				if k < l.size():
					stops.append(h.nav.at(h.nav.near(l[k], 8)))
			_add_way(stops)
			continue
		for y in ([36.0, 52.0, 68.0, 84.0] if end_kind != "ship" else [40.0]):
			var x: float = mk.position.x + mk.size.x * (h.rng.randf_range(0.68, 0.84) if right else h.rng.randf_range(0.16, 0.32))
			right = not right
			var i: int = h.nav.near(Vector2(x, y * T), 8)
			if i >= 0:
				stops.append(h.nav.at(i))
		_add_way(stops)
	if s.map.has("run_spots") and ways.all(func(w): return w.ledges.is_empty()):
		var over: Array = s.map.stairs.filter(func(r): return mk.has_point(Vector2(r.get_center()) * T)).map(func(r): return (Vector2(r.get_center()) - Vector2(0, 3)) * T)
		for q: Vector2 in s.map.run_spots[0] + s.map.run_spots[1] + over:      # by way of any one spot or flight, so long as there is a corner to cut
			_add_way([h.nav.at(h.nav.near(q, 8))])
			if not ways[-1].ledges.is_empty():
				break

func _add_way(stops: Array):
	var tiles := PackedInt64Array()
	var here: Vector2 = run.p
	for q: Vector2 in stops + [end_p]:
		tiles.append_array(h.nav.tiles(here, q))
		here = q
	tiles = h.nav.unloop(tiles)
	if not tiles.is_empty():
		ways.append({"ids": tiles, "path": h.nav.pull(tiles, run.p, end_p), "ledges": h.nav.ledges(tiles, 230.0, 3)})

func _pick_way():
	if ways.is_empty():
		_add_way([])
	var bv := -INF
	for w in ways:
		var v := INF                 # how near you it comes in its first stretch
		for k in range(0, mini(26, w.ids.size()), 3):
			v = minf(v, h.nav.at(w.ids[k]).distance_to(h.me()) - k * 2.0)
		if w.ledges.is_empty():      # rather one with a drop you can cut them off by
			v -= 200.0
		if v > bv:
			bv = v
			ids = w.ids
			run.path = w.path
			ledges = w.ledges
	run.goal = end_p
	total = maxf(1.0, h.Nav.measure(run.path, run.p))

## Their ride. A boat where the market has a river to sail; a ship when the
## job says so; a car on the south street for everyone else.
func _ride_out():
	var here: String = h.district(run.p)
	if str(h.m.get("sv", "")) == "ship" and not s.traffic.is_empty():
		var best := {}
		var bv := INF
		for tr in s.traffic:
			if bool(tr.pad.big):
				continue
			var v := absf(h.nav.length(run.p, h.nav.at(h.nav.near(tr.pad.c + Vector2(0, float(tr.pad.size) * T * 0.6), 14))) - SHIP_RUN)
			if v < bv:
				bv = v
				best = tr
		if not best.is_empty():
			if str(best.model) == "":
				s._traffic_pick(best)
			best.state = "sit"       # engines warm, waiting for them
			best.t = 99999.0
			best.z = 0.0
			s._traffic_park(best, true)
			end_kind = "ship"
			end_at = best.pad.c
			end_p = h.nav.at(h.nav.near(best.pad.c + Vector2(0, float(best.pad.size) * T * 0.6), 14))
			bag["ship"] = best
			return
	if here == "market" and h.form in ["river", "island", "fort"] and s.map.has("jetty"):
		var jt: Rect2i = s.map.jetty
		end_kind = "boat"
		end_model = "vx_cd_barge"
		end_k = 1.15
		end_at = (Vector2(jt.position) + Vector2(13.0, float(jt.size.y) + 1.35)) * T
		end_p = h.nav.at(h.nav.near((Vector2(jt.position) + Vector2(13.0, float(jt.size.y) - 1.5)) * T, 6))
		return
	if here == "market" and s.map.has("run_end"):
		end_p = h.nav.at(h.nav.near(s.map.run_end, 12))
		end_at = end_p + Vector2(34.0, 8.0)
		return
	var a: Rect2 = h.area(here)
	var y := 132.0 * T
	var x: float = clampf(run.p.x + (500.0 if run.p.x < a.get_center().x else -500.0), a.position.x + 12.0 * T, a.end.x - 12.0 * T)
	for off in [0.0, 7.0, -7.0, 14.0, -14.0]:        # not into a corner nobody can walk to
		end_p = h.nav.at(h.nav.near(Vector2(x + off * T, y), 30))
		if h.nav.length(run.p, end_p) < INF:
			break
	end_at = end_p + Vector2(34.0, 8.0)

## Two or three of the gang on the way, at the head of a stair if one comes
## soon, and near enough that you meet them before you catch up.
func _post_friends():
	var at := mini(int(ids.size() * 0.22), 48)
	for i in range(at, mini(at + 24, ids.size())):
		if s.map.ramp[ids[i]] != 0:
			at = i
			break
	for k in range(h.many(2)):
		var i: int = h.nav.near(h.nav.at(ids[maxi(0, at - 2)]) + Vector2(26.0 * (k - 1), -8.0 * k), 4)
		if i >= 0:
			friends.append(h.person(h.nav.at(i), h.gang(20 + k), {"doing": "watch", "stay": true}))

func heat() -> float:
	return 3.0 if stage == "run" else 0.0

func pace() -> float:
	if s.player.roll > 0.0:
		return 1.0
	for q in spills:
		if not q.has("r") and q.p.distance_to(h.me()) < SPILL_R:
			return SPILL_PACE
	return 1.0

## A round of yours in the runner: it slows them, and it isn't clean.
func shot(b: Dictionary, q: Vector2):
	if stage != "run" or Geometry2D.get_closest_point_to_segment(run.p, b.p, q).distance_to(run.p) >= 9.0:
		return
	b.life = -1.0
	s.acts.splash(run.p, (b.v as Vector2).angle(), s.GUN_H)
	hp -= float(b.dmg)
	h.m["shot"] = true
	if hp <= 0.0:
		_caught()

# -------------------------------------------------------------------- step

func step(dt: float):
	for q in spills:
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0 and q.has("r"):
			s.covers.erase(q.r)
			h.nav.remove(q.r)
			s.solid_n = -1
	spills = spills.filter(func(q): return float(q.t) > 0.0)
	match stage:
		"wait":
			s.objective.p = run.p
			if h.seen(run.p, WAKE):
				_bolt()
		"run":
			_run(dt)
		"down":
			down_t += dt
			if down_t >= DOWN_T:
				_pay()

func _bolt():
	stage = "run"
	_pick_way()
	if str(h.m.get("sv", "")) == "friends":
		_post_friends()
	run.erase("doing")
	run.erase("eyes")
	if not spooked:
		h.say("The courier", str(s.site.name), LINES[absi(int(h.m.seed)) % LINES.size()], h.WARN)
	h.g.audio.play("alert", Vector2.ZERO)
	h.g.notify("They're off! Run them down before they reach %s" % str(RIDES[end_kind]), h.WARN)
	h.scare(run.p, 90.0)

func speed() -> float:
	# half of what your suit and stims do to you, they match
	var k: float = RUN * lerpf(1.0, clampf(h.g.personal.suit_speed(), 0.7, 1.15), 0.7) * (1.0 + 0.012 * (s.tier_n() - 1))
	if t < HEAD_T:
		k *= HEAD_K
	k *= lerpf(1.0, TIRED, clampf((t - TIRE_T) / 20.0, 0.0, 1.0))
	return k * (HURT_K if h.m.get("shot", false) else 1.0)

func gap() -> float:
	return run.p.distance_to(h.me())

func left() -> float:
	return h.Nav.measure(run.path, run.p)

func _run(dt: float):
	t += dt
	var d := gap()
	# well ahead, they look back and save their breath
	var sp := speed() * (0.86 if d > 520.0 else 1.0)
	var home: bool = h.along(run, sp, dt)
	s.objective.p = run.p
	for n in h.by:
		if n.p.distance_squared_to(run.p) < 1600.0 and not n.has("flee_t"):
			n["flee_t"] = 0.7
			n["from"] = run.p
	spill_t -= dt
	if spill_t <= 0.0 and d < 300.0 and d > 40.0:
		_spill()
	var done := 1.0 - left() / total
	if str(h.m.get("sv", "")) == "drop" and bag.is_empty() and done > 0.35:
		bag = {"p": run.p, "k": "bag"}
		run.erase("satchel")
		h.g.audio.play("clamp", Vector2.ZERO)
		h.g.notify("They've thrown the goods away! Pick them up, or stay on their heels: they're worth more than the bag", h.WARN)
	_spring()
	if home:
		stage = "gone"
		run["hidden"] = true
		gone = 0.01
		if end_kind == "ship" and bag.has("ship"):
			bag.ship.state = "up"
			bag.ship.dur = 5.0
			bag.ship.t = 5.0
			s._traffic_park(bag.ship, false)
			h.g.audio.play("launch", Vector2.ZERO)
		h.fail("they got away on %s" % str(RIDES[end_kind]))

func _spill():
	spill_t = h.rng.randf_range(SPILL_GAP[0], SPILL_GAP[1]) - minf(1.6, 0.35 * (s.tier_n() - 1))
	var back: Vector2 = run.p - Vector2.from_angle(float(run.face)) * 16.0
	if s.map.ramp[h.nav.near(back, 2)] != 0:
		return                        # not on the stairs
	spills.append({"p": back, "a": h.rng.randf() * TAU, "k": h.rng.randi() % 3, "t": SPILL_T, "t0": s.t})
	_heap(spills[-1])
	h.g.audio.play("break", Vector2.ZERO, -4.0)
	s.acts.smoke(back, 6.0, 0.7)

## Where there is a way past, it lies in the way: go round it, or vault it.
## Where there is none it is only loose stuff underfoot, and slows you.
func _heap(q: Dictionary):
	var sz := SPILL_BOX if absf(sin(float(run.face))) > 0.7 else Vector2(SPILL_BOX.y, SPILL_BOX.x)
	var r := Rect2((q.p as Vector2) - sz * 0.5, sz)
	var wide := r.grow(9.0)
	if wide.has_point(h.me()) or h.by.any(func(n): return wide.has_point(n.p)) or h.people.any(func(a): return wide.has_point(a.p) and not is_same(a, run)) or s.low_near(q.p).any(func(o): return (o as Rect2).intersects(wide)):
		return
	if h.nav.add(r, true):
		q["r"] = r
		s.covers.append(r)
		s.solid_n = -1

func low(r: Rect2) -> float:
	return SPILL_H if spills.any(func(q): return q.get("r", Rect2()) == r) else -1.0

## Feet first into their legs.
func slid():
	if stage == "run" and gap() < SLIDE_R:
		_tackle()

func _spring():
	if friends.is_empty() or sprung:
		return
	var at: Vector2 = friends[0].p
	if at.distance_to(h.me()) > 260.0 or not s.los(at, h.me()):
		return
	sprung = true
	h.say("One of them", str(s.site.name), "That's far enough!", h.BAD, true)
	for k in range(friends.size()):
		h.drop(friends[k])
		h.gunman(friends[k].p, friends[k].folk, 0.7 + 0.3 * k)

func strike() -> bool:
	if stage != "run" or gap() > h.GRAB:
		return false
	_tackle()
	return true

func _tackle():
	var d: Vector2 = run.p - h.me()
	s.player.p = s.clear_spot(run.p - d.normalized() * 14.0)
	s.shake = maxf(s.shake, 0.5)
	_caught()

func _caught():
	stage = "down"
	down_t = 0.0
	run["down"] = true
	run["stay"] = true
	run.moving = false
	run.erase("satchel")
	h.g.audio.play("break", Vector2.ZERO)
	s.acts.play("cuff", run.p)

func _pay():
	run["down"] = false
	run["tied"] = true
	run["name"] = "Courier"
	h.m.caught = not h.m.get("shot", false)
	if not h.m.get("shot", false) and not spooked:
		h.m.reward = h.g.pay.tidy(float(h.m.reward) * ALIVE)
		h.finish("brought in unhurt")
	else:
		h.finish("" if not spooked else "caught, but they knew you were there")

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	if stage != "run":
		return {}
	var p: Vector2 = h.me()
	if gap() < h.GRAB:
		return {"at": run.p, "do": "tackle", "text": h.key() + " Tackle"}
	if str(bag.get("k", "")) == "bag" and p.distance_to(bag.p) < 34.0:
		return {"at": bag.p, "do": "bag", "text": h.key() + " Take the goods and let them run"}
	for l in ledges:
		if p.distance_to(l.p) < JUMP_R and h.jump.is_empty():
			return {"at": l.p, "do": "jump", "ref": l, "text": h.key() + " Jump down"}
	return {}

func use(what: String, ref):
	match what:
		"tackle":
			_tackle()
		"jump":
			h.leap(ref)
		"bag":
			stage = "done"
			s.acts.play("take", bag.p)
			h.g.audio.play("collect", Vector2.ZERO)
			bag = {}
			h.finish("the goods are back, the courier isn't")

func text() -> String:
	match stage:
		"wait":
			return "Find the courier in the Market Plaza: orange racing jacket" if h.district(h.me()) != "market" else "Walk up to the courier"
		"run":
			return "Run them down before they reach %s" % str(RIDES[end_kind])
	return "Got them"

func hud() -> Array:
	if stage != "run":
		return []
	var d := gap()
	var out: Array = [["%d m ahead of you  ·  %d m to %s" % [int(d / 12.0), int(left() / 12.0), str(RIDES[end_kind])], h.GOOD if d < 160.0 else (h.WARN if d < 380.0 else h.BAD)]]
	if pace() < 1.0:
		out.append(["Slide to get clear of the wreckage", h.WARN])
	elif d < 120.0:
		out.append(["Slide into them to bring them down", h.GOOD])
	return out

# ----------------------------------------------------------------- drawing

func draw(v):
	for q in spills:
		if s.visible_at(q.p, 40.0):
			var k := clampf((s.t - float(q.t0)) / 0.25, 0.0, 1.0)
			v.put("vx_sj_spill_%d" % int(q.k), q.p, float(q.a), lerpf(0.6, 1.0, k) * (SPILL_K if q.has("r") else 1.0), Color(0, 0, 0, 1), s.ground_lift(q.p) + 10.0 * sin(k * PI), q.p.y - 4.0)
	if str(bag.get("k", "")) == "bag" and s.visible_at(bag.p, 30.0):
		v.put("vx_sj_bag", bag.p, 0.4, 1.1, Color(0, 0, 0.2, 1), s.ground_lift(bag.p), bag.p.y)
		v.add_light(bag.p, s.ground_lift(bag.p) + 14.0, 50.0, Color(1.0, 0.7, 0.3), 0.7)
	if stage in ["wait", "run", "gone"] and end_kind != "ship":
		gone += 0.0 if gone <= 0.0 else s.get_process_delta_time()
		var at := end_at + Vector2((60.0 if end_kind == "boat" else 150.0) * gone * minf(1.0, gone), 0.0)
		if s.visible_at(at, 140.0):
			v.put(end_model, at, end_a, end_k, Color(0, 0, 0, 1), 1.0 + (sin(s.t * 0.9) * 0.6 if end_kind == "boat" else s.ground_lift(end_p)), at.y)
			v.add_light(at, 24.0, 90.0, Color(1.0, 0.75, 0.4), 0.7)
	if stage == "run":
		for l in ledges:
			if s.visible_at(l.p, 30.0):
				h.mark(v, "vx_sj_drop", l.p + Vector2(0, 6), 24.0, 1.1)
				v.add_light(l.p, s.ground_lift(l.p) + 14.0, 60.0, Color(0.4, 0.95, 1.0), 0.8)

func fx():
	pass

func over_hud():
	pass
