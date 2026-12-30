extends "res://src/stations/larder_site.gd"
## Outside the Larder: the last leg on foot (larder_gullet.gd before it). The
## nest is broken here, and pieces of its shell hang in open space between the
## split and the boneyard, where the Swarm ties up the ships it hasn't eaten.
##
##  * Roll at an edge and you leap: to whatever piece lies that way within
##    LEAP_R. Nothing there and you drift out and have to come back.
##  * No air out here but what is in your chest: LUNGFUL seconds, and BOTTLE more
##    in each bottle on the two pieces off the short way.
##  * Four tendons hold your ship. Burn one through and it whips: whatever they
##    grew from you comes for you after the first, and a tendon let go near it
##    lays it out for a while. With all four gone, get aboard
##    (law.foot_escape()).
## Scene mode "larder_split".

const Parts := preload("res://src/art/ship_parts.gd")
const Refit := preload("res://src/core/refit.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const K := {"w": 128, "h": 52, "rooms": [["The split", Vector2(9, 27), Vector2(6.2, 5.6)], ["Open space", Vector2(24, 20), Vector2(3.4, 2.8)], ["Open space", Vector2(35, 28), Vector2(4.4, 3.2)], ["Open space", Vector2(47, 18), Vector2(3.0, 2.6)], ["Open space", Vector2(50, 36), Vector2(3.4, 2.6)], ["Open space", Vector2(60, 27), Vector2(4.8, 3.4)],
	["Open space", Vector2(74, 19), Vector2(3.2, 2.6)], ["Open space", Vector2(76, 34), Vector2(3.0, 2.4)], ["The boneyard", Vector2(96, 26), Vector2(11, 8.6)], ["The boneyard", Vector2(110, 29), Vector2(11, 9.4)], ["The boneyard", Vector2(108, 18), Vector2(7, 5.0)]], "links": []}
const WAY := [1, 2, 4, 5, 6, 8]          # the short way over
const LEAP_R := 290.0
const LEAP_V := 250.0
const LUNGFUL := 42.0
const BOTTLE := 15.0
const BOTTLES := [Vector2(47, 17.6), Vector2(76, 33.6)]
const GASP := 14.0               # hp a second without any
const BURN_T := 2.4
const WHIP_R := 150.0
const WHIP_T := 5.0
const SHIP := Vector2(104, 25.6)
const LONGEST := 260.0

var air_left := LUNGFUL
var hop := {}                    # {from, to, t, secs, back}
var bottles: Array = []          # {p, got}
var ship := ["vx_ship_prospector", 1.0, 120.0]       # model, scale, length
var paint := NONE
var tendons: Array = []          # {p, rot, v, cut}
var gasp_t := 0.0

func plan_map() -> Dictionary:
	return K

func furnish():
	statics = statics.filter(func(s): return not (str(s[0]).begins_with("vx_vn_spine") or (str(s[0]).begins_with("vx_vn_mound") or str(s[0]).begins_with("vx_vn_deep")) and f(s[1]) < -2.3))
	player.p = Vector2(6.4, 27.4) * T
	player.face = 0.0
	thing("vx_vn_stalk", 6.4, 24.0)
	lamps.append(Vector2(6.4, 24.6) * T)
	for i in range(1, 8):
		pools.append([mid(i), 3.6, [BLOOD, HONEY][i % 2], 0.7])
	for q in BOTTLES:
		bottles.append({"p": q * T, "got": false})
	for q in [["vx_vn_rib", 88.6, 22.0], ["vx_vn_plate", 90.4, 32.0], ["vx_vn_plate_v2", 117.0, 33.4], ["vx_vn_crate", 93.0, 30.6], ["vx_vn_crate", 117.4, 28.6], ["vx_vn_plate_v2", 105.0, 15.8], ["vx_vn_rib", 113.0, 16.6], ["vx_vn_crate", 98.6, 20.0],
			["vx_vn_heap", 101.0, 34.0], ["vx_vn_stalk_amber", 97.0, 19.0], ["vx_vn_stalk_amber", 118.4, 23.8], ["vx_vn_stalk", 107.0, 36.0], ["vx_vn_heap_v2", 117.0, 21.4], ["vx_vn_polyp", 102.6, 17.6], ["vx_vn_husk", 94.6, 33.0], ["vx_vn_bones", 100.0, 31.6]]:
		thing(q[0], q[1], q[2])
	for q in [[92.4, 27.0], [97.4, 28.6], [111.4, 24.4], [108.6, 33.4], [103.4, 32.0], [94.6, 23.4]]:
		thing("vx_vn_bones", q[0], q[1])      # low enough to go over, or to duck behind from the gunner
	glow(104, 26, 8.0, HONEY, 1.0)
	glow(91, 26, 5.0, BLOOD, 0.7)
	glow(108, 17, 5.0, VIOLET, 0.6)
	bug("leaper", [[89.4, 30.0, 9.0, 0.2]], true)
	bug("gunner", [[117.6, 31.2, 9.0, 3.0]], true)
	_place_ship()

## Yours. One too long for the place is drawn as long as fits.
func _place_ship():
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var m := "vx_ship_" + str(h.key)
	var k: float = ShipLayout.hull_k(str(h.get("cls", "S")), str(h.key))
	if g.get("landing") != null:
		g.landing.sync_hull()
		m = g.landing.pad_model()
		k = g.landing.ground_scale()
	var s = vox.sprite(m)
	var wide_ := 60.0
	if s != null:
		k = minf(k, LONGEST / (Voxel.dims(s).x * V))
		ship = [m, k, Voxel.dims(s).x * V * k]
		wide_ = minf(Voxel.dims(s).y * V * k, 150.0)
	if m.begins_with("vx_ship_") and Refit.paint_color(g.S, int(g.S.hull_id)).a > 0.0:
		paint = Color(float(Refit.PAINT_SLOT) / 255.0, 0, 0, 1)
	var c := SHIP * T
	var half := Vector2(float(ship[2]) * 0.42, wide_ * 0.32)
	covers.append(Rect2(c - half, half * 2.0))
	var x := float(ship[2]) * 0.5 + 34.0
	for q in [[-x, -26.0, 0.12], [-x, 40.0, -0.42], [x, 40.0, PI + 0.42], [x, -26.0, PI - 0.12]]:
		var p := c + Vector2(q[0], q[1])
		tendons.append({"p": p, "rot": q[2], "v": "_v2" if q[1] > 0.0 else "", "cut": false})
		var end: Vector2 = p - Vector2.from_angle(q[2]) * 52.0
		use("tendon", clear_spot(end + Vector2(0, 18)), BURN_T, "Burn this tendon through", "Burning it", {"i": tendons.size() - 1, "mark": true})
	use("board", clear_spot(c + Vector2(0, half.y + 16.0)), 0.9, "Get aboard your ship", "Climbing in", {"mark": true})

func outside() -> bool:
	return place_now() != "The boneyard"

func how_down() -> String:
	return "they caught you among the pieces" if air_left <= 0.0 else "it carried you back"

# -------------------------------------------------------------- the leaping

## Where a leap that way comes down (INF: nowhere), looking a little to
## either side of it.
func landing(dir: Vector2) -> Vector2:
	var best := Vector2.INF
	var score := INF
	for i in range(-6, 7):
		var a := i * 0.09
		var d := dir.rotated(a)
		var gap := false
		var r := 8.0
		while r < LEAP_R:
			var q: Vector2 = player.p + d * r
			var v := f(q)
			if v < 0.0:
				gap = true
			elif gap and v > 0.75:
				var sc := r + absf(a) * 160.0
				if sc < score:
					score = sc
					best = q
				break
			r += 8.0
	return best

func at_edge(dir: Vector2) -> bool:
	return f(player.p + dir * 34.0) < 0.0

func roll():
	if not hop.is_empty() or dead or leaving:
		return
	var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
	var dir := mv.normalized() if mv.length() > 0.1 else aim
	if not at_edge(dir):
		super()
		return
	var to := landing(dir)
	var back := to == Vector2.INF
	if back:
		to = player.p + dir * LEAP_R * 0.7
	else:
		to = clear_spot(to)
	hop = {"from": player.p, "to": to, "t": 0.0, "secs": (player.p as Vector2).distance_to(to) / LEAP_V, "back": back}
	player.face = dir.angle()
	g.audio.play("foot_whizz", Vector2.ZERO, -4.0)

func step_player(dt: float):
	if hop.is_empty():
		super(dt)
		return
	player.moving = false
	hop.t = float(hop.t) + dt
	var u := minf(1.0, float(hop.t) / maxf(0.05, float(hop.secs)))
	player.p = (hop.from as Vector2).lerp(hop.to, u)
	step_stamina(dt)
	if u < 1.0:
		return
	if hop.back:
		if not hop.has("home"):
			g.notify("Nothing there to hold on to", Color("#ffb347"))
		hop = {"from": hop.to, "to": clear_spot(hop.from), "t": 0.0, "secs": float(hop.secs) * 1.6, "back": false, "home": true}
		return
	hop = {}
	feel.sound("slam", -14.0)

func player_bob(pose: String) -> float:
	if hop.is_empty():
		return super(pose)
	return 4.0 + 24.0 * sin(PI * minf(1.0, float(hop.t) / maxf(0.05, float(hop.secs)))) if not hop.back and not hop.has("home") else 16.0

func offence() -> bool:
	return hop.is_empty()

# --------------------------------------------------------------- the frame

func step_site(dt: float):
	super(dt)
	if leaving or dead:
		return
	for b in bottles:
		if not b.got and (player.p as Vector2).distance_to(b.p) < 26.0:
			b.got = true
			air_left += BOTTLE
			g.audio.play("discover", Vector2.ZERO, -8.0)
			g.notify("Air: %d s more" % int(BOTTLE), Color("#8fe07a"))
	if hop.is_empty() and not outside():
		air_left = minf(maxf(LUNGFUL, air_left), air_left + dt * 8.0)     # what leaks out of all these hulls
	else:
		var was := air_left
		air_left = maxf(0.0, air_left - dt)
		if was > 12.0 and air_left <= 12.0:
			g.notify("You are running out of air", Color("#ff6b4a"))
	gasp_t = gasp_t + dt if air_left <= 0.0 else 0.0
	if gasp_t > 0.5:
		gasp_t = 0.0
		hurt_player(GASP * 0.5, player.p + Vector2(0, 8), true)
	if dbl.has("z"):
		dbl.z = maxf(0.0, float(dbl.z) - 130.0 * dt)

func left_() -> int:
	return tendons.filter(func(q): return not q.cut).size()

func can_use(u: Dictionary) -> bool:
	if leaving or bool(u.shut):
		return false
	return str(u.k) != "board" or left_() == 0

func reach_of(_u: Dictionary) -> float:
	return 40.0

func used(u: Dictionary):
	if leaving:
		return
	if str(u.k) == "board":
		leaving = true
		law().foot_escape()
		g.scenes.exit({"exit_label": "LIFT OFF", "exit_sub": "The Larder"})
		return
	u.shut = true
	tendons[int(u.i)].cut = true
	g.audio.play("break_big", Vector2.ZERO, -4.0)
	shake = maxf(shake, 0.5)
	if dbl.is_empty():
		var p := clear_spot(Vector2(88.0, 26.0) * T if (player.p as Vector2).x > 100.0 * T else Vector2(118.0, 28.0) * T)
		set_double(p, 0.0)
		dbl.z = 90.0
		g.combat.alert("It has come after you", Color("#ff6a5a"), true, "One last time")
	elif (dbl.p as Vector2).distance_to(u.p) < WHIP_R:
		floor_double(WHIP_T)
		g.notify("The tendon whips round and lays it out", Color("#8fe07a"))
	if left_() == 0:
		g.notify("She's loose. Get aboard", Color("#8fe07a"))

func step_text() -> Array:
	if dead or leaving:
		return []
	if outside():
		var x: float = (player.p as Vector2).x
		for i in WAY:
			if mid(i).x - 60.0 > x:
				return ["Leap across", mid(i)]
	var u := nearest("tendon")
	if u.is_empty():
		u = nearest("board")
	return [str(u.verb), u.p] if not u.is_empty() else []

func objective_text() -> String:
	if outside():
		return "Leap over to the boneyard: %d s of air" % ceili(air_left)
	return "Burn the tendons off your ship: %d left" % left_() if left_() > 0 else "Get aboard"

func hint() -> String:
	if outside():
		return "%s at an edge to leap to the next piece" % g.controls.prompt("roll")
	if not dbl.is_empty() and left_() > 0:
		return "Let a tendon go while it is close: the end whips"
	return ""

func mood_line() -> String:
	return super() if not outside() else "no air"

func shows_sight() -> bool:
	return false

# ------------------------------------------------------------------ drawing

func draw_fx():
	super()
	if dead:
		return
	if hop.is_empty() and outside():
		var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
		var dir := mv.normalized() if mv.length() > 0.1 else aim
		if at_edge(dir):
			var to := landing(dir)
			if to != Vector2.INF:
				for i in range(1, 9):
					var u := i / 9.0
					fx_node.draw_circle(up_at((player.p as Vector2).lerp(to, u), 8.0 + 26.0 * sin(PI * u)), 1.8, Color(WAY_COL, 0.75))
				fx_node.draw_arc(up_at(to, 1.0), 10.0, 0.0, TAU, 24, WAY_COL, 1.6)
	if outside() and air_left < LUNGFUL * 0.6:
		var m := up_at(player.p, 62.0)
		fx_node.draw_arc(m, 7.0, 0.0, TAU, 24, Color(0, 0, 0, 0.5), 3.6)
		fx_node.draw_arc(m, 7.0, -PI / 2, -PI / 2 + TAU * air_left / LUNGFUL, 24, WAY_COL.lerp(Color("#ff6b4a"), 1.0 - air_left / (LUNGFUL * 0.6)), 2.4)

func draw_room(v):
	super(v)
	for b in bottles:
		if not b.got and visible_at(b.p, 40.0):
			v.put("vx_int_clut_canisters", b.p, t * 0.8, 1.0, NONE, 5.0 + 2.0 * sin(t * 2.0), b.p.y)
			v.add_light(b.p, 24.0, 80.0, WAY_COL, 1.0)
	for q in tendons:
		if visible_at(q.p, 100.0):
			v.put("vx_vl_strand_end" if q.cut else "vx_vl_strand" + str(q.v), q.p, float(q.rot), 1.0, NONE, 0.0, q.p.y + 40.0 if not q.cut else q.p.y - 20.0)
	var c := SHIP * T
	if visible_at(c, 260.0):
		var up := 4.0 + (3.0 + 2.0 * sin(t * 1.4) if left_() == 0 else 0.0)
		Parts.put_hull(v, ship[0], c, 0.0, float(ship[1]), paint, up, c.y + 20.0, null)
