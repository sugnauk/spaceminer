extends "res://src/stations/mine_site.gd"
## The old drift under Deadweight: the second leg of the way out
## (mine_prison.gd, the roof fall you blew open). The blast let the river in and
## it climbs after you: along the bottom gallery, up, back along the middle one,
## up, and out along the top to the ore line and an empty cart (mine_ride.gd).
##
##  * `water` is how far along the way it has come. It is slower than you walk;
##    the ends that go nowhere and the roof cost you the lead. In it you wade,
##    and it wears you down.
##  * Two flood doors: wind one shut behind you (WIND_T) and it holds the water
##    for HOLD seconds, then gives.
##  * Pit props and ore boxes lie where the crew dropped them: sprint and you go
##    over them, walk and you lose a step or two going round.
## Scene mode "mine_drift".

const START := -120.0            # px behind the hole you came in by
const CREEP := 94.0              # px a second
const RUSH := 116.0              # and when it is a long way behind
const FAR := 330.0
const WIND_T := 1.7
const HOLD := 10.0
const WADE := 0.66
const DROWN := 9.0               # hp a second
const WAY := [[[6, 40], [18, 41], [30, 39], [44, 40], [56, 38], [60, 32], [55, 26]], [[55, 26], [42, 25], [30, 27], [18, 25], [10, 22], [9, 15], [15, 11]], [[15, 11], [28, 12], [42, 10], [54, 12], [66, 11]]]
const ENDS := [[[30, 39], [32, 45], [38, 46]], [[30, 27], [32, 20], [39, 18]], [[42, 10], [44, 5], [50, 4]], [[18, 25], [20, 32]]]

func generate():
	dress_up()
	mw = 76
	mh = 52
	gr = Grid.new(mw, mh)
	for l in WAY:
		dig(l, 1.9, "rock", "The old drift")
	for l in ENDS:
		dig(l, 1.4, "rock", "The old drift")
	chamber(66, 11, 5.0, 3.8, "rock", "The ore line")
	rails([[62, 11], [75, 11]])
	finish(["The old drift", "The ore line"], at_tile(70, 11))
	lay_rock()
	thing("vx_dw_fall", 5.0, 37.4, 4.0)
	thing("vx_dw_fall", 39.0, 45.4, 4.0)
	thing("vx_dw_fall", 40.0, 17.4, 4.0)
	thing("vx_dw_fall", 50.6, 3.4, 4.0)
	for l in [[12.0, 40.6], [24.0, 40.0], [37.0, 39.2], [50.0, 39.0], [48.0, 25.4], [36.0, 26.0], [24.0, 25.8], [21.0, 11.6], [35.0, 11.0], [48.0, 11.0]]:
		timber(l[0], l[1], 4)
	for l in [[64.0, 7.8], [69.0, 8.0], [18.6, 30.6]]:
		prop(l[0], l[1])
	thing("vx_dw_cart", 43.0, 23.8)
	thing("vx_dw_cart", 64.4, 13.4)
	for l in [[33.4, 25.6, 2], [21.0, 23.8, 1], [45.0, 8.6, 3]]:
		ore(l[0], l[1], l[2], false)
	pools.append([at_tile(67, 11), 5.0, OIL, 1.0])
	for l in WAY:
		for q in l:
			if way.is_empty() or way[-1] != at_tile(q[0], q[1]):
				way.append(at_tile(q[0], q[1]))
	for q in tiles_of():
		far_in[q] = progress(at_tile(q.x + 0.5, q.y + 0.5))
	for l in DOORS:
		var p := at_tile(l[0], l[1])
		doors.append({"p": p, "s": progress(p), "shut": -1.0, "r": Rect2(p - Vector2(2.6 * T, 7), Vector2(5.2 * T, 14))})
		pools.append([p + Vector2(0, 20), 3.6, OIL, 1.0])
		use("wind", p + Vector2(l[2], l[3]) * T, WIND_T, "Wind the flood door shut", "Winding", {"d": doors[-1], "mark": true})
	use("cart", at_tile(68.0, 12.4), 0.7, "Climb in the cart", "Climbing in", {"mark": true})
	hurdles(Array(way), [["vx_int_low_cave_0", Vector2(36, 15)], ["vx_int_low_cave_1", Vector2(26, 19)]], 235.0, 23.0, doors.map(func(d): return d.p) + [at_tile(7.5, 40.4)])
	player.p = at_tile(7.5, 40.4)
	player.face = 0.0

func tiles_of() -> Array:
	var out: Array = []
	for y in range(mh):
		for x in range(mw):
			if gr.at(x, y) != Grid.VOID:
				out.append(Vector2i(x, y))
	return out

const DOORS := [[57.6, 29.0, 0.0, -1.3], [9.4, 18.8, 0.0, -1.3]]      # x, y, and where you stand to wind it

var way := PackedVector2Array()
var far_in := {}                  # tile -> how far along the way it lies
var water := START
var doors: Array = []             # {p, s, r, shut: s it still holds (-1 open, -2 burst)}
var hurt_t := 0.0
var drowned := false

## How far along the way a place lies.
func progress(p: Vector2) -> float:
	var best := INF
	var out := 0.0
	var s := 0.0
	for i in range(way.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])
		var d := p.distance_squared_to(q)
		if d < best:
			best = d
			out = s + way[i].distance_to(q)
		s += way[i].distance_to(way[i + 1])
	return out

func way_n() -> int:
	return 0

func resting() -> bool:
	return false

func offence() -> String:
	return ""

func shows_sight() -> bool:
	return false

func raise_alarm():
	pass

func how_down() -> String:
	return "they fished you out of the old drift" if drowned else super()

func gap_to() -> float:
	return progress(player.p) - water

func wading() -> bool:
	return gap_to() < 0.0

func pace_mult() -> float:
	return super() * (WADE if wading() else 1.0)

func can_use(u: Dictionary) -> bool:
	if leaving:
		return false
	return str(u.k) != "wind" or float(u.d.shut) == -1.0 and progress(player.p) > float(u.d.s) + 4.0

func reach_of(_u: Dictionary) -> float:
	return 44.0

func used(u: Dictionary):
	if str(u.k) == "wind":
		u.d.shut = HOLD
		block(u.d.r)
		g.audio.play("keep_slam", Vector2.ZERO, -2.0)
		g.notify("Shut. It won't hold long", Color("#a7e2d6"))
		return
	if leaving:
		return
	leaving = true
	g.audio.play("keep_chain", Vector2.ZERO)
	g.scenes.switch(law().RIDE_MODE, {"label": "THE ORE LINE", "sub": "Deadweight"})

func step_site(dt: float):
	if leaving or dead:
		return
	if t < 0.1:
		g.notify("The river is coming in. Run", Color("#7fd3ff"))
	var was := water
	water += (RUSH if gap_to() > FAR else CREEP) * dt
	for d in doors:
		if float(d.shut) >= 0.0:
			d.shut = float(d.shut) - dt
			if was <= float(d.s) and water > float(d.s):
				water = float(d.s)
			if float(d.shut) < 0.0:
				d.shut = -2.0
				unblock(d.r)
				if water >= float(d.s) - 40.0:
					g.audio.play("break_big", Vector2.ZERO, -2.0)
					shake = maxf(shake, 0.5)
	if int(t / 2.6) != int((t - dt) / 2.6):
		g.audio.play("krak_splash", Vector2.ZERO, clampf(-6.0 - gap_to() / 40.0, -26.0, -4.0), 0.7)
	hurt_t = hurt_t + dt if wading() else 0.0
	if hurt_t > 0.5:
		hurt_t = 0.0
		drowned = true
		hurt_player(DROWN * 0.5, player.p + Vector2(0, 8), true)
		drowned = dead
	step_roof(dt, gap_to() > 0.0)

## A step or two ahead of where you are running.
func roof_spot() -> Vector2:
	return super() + (aim * 70.0 if player.moving else Vector2.ZERO)

func objective_text() -> String:
	if wading():
		return "The water has you: get ahead of it"
	return "Run: the water is %d m behind" % ceili(gap_to() / T)

func hint() -> String:
	for d in doors:
		var p := progress(player.p)
		if float(d.shut) == -1.0 and p > float(d.s) - 500.0 and p < float(d.s) + 130.0:
			return "Wind the flood door shut behind you: it buys you time"
	return "Follow the lamps. The side tunnels go nowhere. Sprint and you vault what lies in the way"

func mood_line() -> String:
	return "on the run"

func light_mood() -> String:
	return "mine_deep"

func draw_site(v):
	draw_people(v)
	draw_roof(v)
	var wall := tint(RUST_SLOT)
	var x0 := maxi(0, floori(view_rect.position.x / T) - 1)
	var x1 := mini(mw, ceili(view_rect.end.x / T) + 1)
	for y in range(maxi(0, floori(view_rect.position.y / T) - 1), mini(mh, ceili(view_rect.end.y / T) + 2)):
		for x in range(x0, x1):
			var q := Vector2i(x, y)
			if not far_in.has(q) or float(far_in[q]) > water:
				continue
			var p := at_tile(x + 0.5, y + 0.5)
			var h := minf(9.0, (water - float(far_in[q])) * 0.05) + 0.6 * sin(t * 2.4 + x * 0.4)
			v.put("vx_dw_water", p, PI * 0.5 * (posmod(x * 7 + y * 3 + x * y, 4)), 1.0, wall, h - 1.0, -7000.0 + p.y)
	for d in doors:
		if visible_at(d.p, 100.0):
			v.put("vx_dw_sluice_shut" if float(d.shut) >= 0.0 else "vx_dw_sluice", d.p, 0.0, 1.0, wall, 0.0, (d.p as Vector2).y + 1.0)
	var c := at_tile(68.0, 11.6)
	if visible_at(c, 60.0):
		v.put("vx_dw_tub", c, 0.0, 1.0, wall, 1.0, c.y + 6.0)
		v.put("vx_dw_tub_front", c, 0.0, 1.0, wall, 1.0, c.y + 7.0)

## Foam where it breaks.
func draw_fx():
	super()
	var at_ := along(way, clampf(water, 0.0, length_of(way)))
	if water <= 0.0 or not visible_at(at_[0], 120.0):
		return
	var side := (at_[1] as Vector2).orthogonal()
	for i in range(26):
		var u := fposmod(i * 0.618 + t * 0.9, 1.0)
		var q: Vector2 = (at_[0] as Vector2) + side * (sin(i * 1.7) * 46.0) + (at_[1] as Vector2) * (u * 26.0 - 16.0)
		fx_node.draw_circle(up_at(q, 4.0 + 12.0 * sin(u * PI)), 1.5 + 3.0 * u, Color(0.75, 0.9, 0.95, 0.5 * (1.0 - u)))
