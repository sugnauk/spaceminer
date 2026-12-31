extends "res://src/stations/tube_deck.gd"
## A small station: no tube, a few places joined by short streets, and you walk
## (Farwatch, Pale Reach, Abandoned Works, Broodfall, Ironwake). Its plan is one
## of tube_plans.gd's with "foot" set (art/voxel/pipeline/tube_small.py): the
## same areas, spots, shops and houses as a station with a tube, "+" in its rows
## where the streets are, and no line. What stands beside the streets is
## walk_sights.gd's.

const WalkSights := preload("res://src/stations/walk_sights.gd")
## Paving by whose streets they are (the plan's "grown"), and what stands along them.
const PAVING := {"courts": "vx_rf_pave", "hold": "vx_sd_floor_works", "burrows": "vx_int_floor_walk"}
const ALONG := {"courts": ["bench", "planter", "tree", "stall", "bench", "vend"], "hold": ["bench", "barrels", "tree", "stall", "cargo", "planter"], "burrows": ["planter", "bench", "planter", "tree"]}
const LAMPS := 7.0              # tiles from one street lamp to the next

## Wide soft light that runs together: out in the streets the lamps stand far
## apart, and each in a small bright pool left the paving dark between them.
func pick_region(o: Dictionary, args: Array):
	super(o, args)
	rs = rs.duplicate()
	rs.amb = "#" + Color(str(rs.amb)).lightened(0.16).to_html(false)
	lamp_r = 290.0
	pool_r = 210.0
	crowd_r = 230.0
	lamp_k *= 0.85
	pool_col.a *= 0.75

func glow(p: Vector2, r: float, c: Color):
	var wide := r >= 90.0
	super(p, r * 1.9 if wide else r, Color(c, c.a * 0.5) if wide else c)

func make_plan() -> Dictionary:
	var out := super()
	lift_hint = "at %s: your ship" % str(areas[0].long)
	out.floors[0].sub = "Everything on foot"
	out.floors[0].crowd = 118
	return out

func make_crowd(seed_: int):
	return with_day(DeckCrowd.new(self, seed_))

func make_sights():
	return WalkSights.new(self)

## Every street and place joins up.
func on_foot() -> Dictionary:
	var q := _tiles(lift_front(hangar_lift()))
	return FLOORS[0].grid.reach(floori(q.x), floori(q.y))

func dock_sites() -> Array:
	var c := area_rect(0).get_center()
	return [c, area_rect(areas.size() - 1).get_center() + Vector2(0, 60), c + Vector2(0, 200)]

## Houses line a street, no wall: its own edge has a lip of stone.
func wall_model(what: String, x: int, y: int) -> String:
	return "" if ch(x, y) == "+" else super(what, x, y)

func _stop(_i: int):
	pass

## The streets: lamps down both sides, seats and green between them, strings of
## light across, and old rails where the plan has some.
func _line():
	var things: Array = ALONG[plan.grown]
	var n := 0
	for w in plan.ways:
		var half := float(w[0]) * 0.5 - 1.2
		for i in range(w[1].size() - 1):
			var a := Vector2(w[1][i][0], w[1][i][1])
			var b := Vector2(w[1][i + 1][0], w[1][i + 1][1])
			var d := (b - a).normalized()
			var many := maxi(1, roundi(a.distance_to(b) / LAMPS))
			for k in range(many):
				var c := a.lerp(b, (k + 0.5) / many)
				for s in [-1.0, 1.0]:
					n += 1
					var p: Vector2 = c + d.orthogonal() * s * half
					if (k + (1 if s > 0.0 else 0)) % 2 == 0:
						if _roadside(p):
							add_prop("vx_ob_lamppost" if plan.grown != "burrows" else "vx_city_glowtree", at(0, p.x, p.y), HALL_SLOT, 0.0, Vector2(10, 8))
							lamp(at(0, p.x, p.y) + Vector2(0, 14))
							glow(at(0, p.x, p.y), 110.0, Color(lamp_col, 0.22))
					elif _roadside(p):
						_thing(things[n / 2 % things.size()], at(0, p.x, p.y))
				if k % 2 == 1 and plan.grown != "burrows" and absf(d.x) > 0.5:
					add_prop("vx_int_dp_festoon", at(0, c.x, c.y), HALL_SLOT, 0.0, Vector2.ZERO, 60.0, at(0, 0, c.y).y + 60.0)
	if plan.has("rails"):
		_rails()

## Beside the way and not in anybody's: all street round it, nothing there yet,
## and not where a street runs into a place.
func _roadside(p: Vector2) -> bool:
	if ch(floori(p.x), floori(p.y)) != "+" or blocked(at(0, p.x, p.y), 14.0):
		return false
	for y in range(-2, 3):
		for x in range(-2, 3):
			if ch(floori(p.x) + x, floori(p.y) + y) in ["=", "S"]:
				return false
	return not (plan.has("court") and p.distance_to(plan.court) < 11.0)

## The old ore rails, let into the street from end to end of it, a cart left on
## them here and there with something growing in it.
func _rails():
	var n := 0
	for i in range(plan.rails.size() - 1):
		var a: Vector2 = at(0, plan.rails[i][0], plan.rails[i][1])
		var b: Vector2 = at(0, plan.rails[i + 1][0], plan.rails[i + 1][1])
		var many := maxi(1, roundi(a.distance_to(b) / T))
		for k in range(many):
			n += 1
			var p := a.lerp(b, (k + 0.5) / many)
			add_static("vx_dw_rail_ew", p, HALL_SLOT, (b - a).angle(), 0.1, -8000.0 + p.y)
			if n % 26 == 13:
				add_prop("vx_dw_cart_full" if n % 4 == 1 else "vx_dw_cart", p, HALL_SLOT, (b - a).angle(), Vector2(30, 22))

# ------------------------------------------------------- getting about: on foot

func _step_trams(_dt: float):
	pass

func nearest_lift() -> Vector2:
	return lift_front(hangar_lift())

func out_name() -> String:
	return "LIFT"

func way_to(p: Vector2, what: String) -> Array:
	return [p, what]

func way_lines(p: Vector2) -> Array:
	var c := _tiles(p)
	var l: Array = plan.lifts[my_dock()]
	var out: Array = [[_arrow(Vector2(l[0], l[1]) - c) + "  Lift to your ship", true]]
	if areas.size() > 1:
		for i in range(areas.size()):
			out.append([_arrow(_tiles(area_rect(i).get_center()) - c) + "  " + str(areas[i].name) + ": " + str(areas[i].sub).to_lower(), false])
	else:                               # one hall: by its corners
		for z in ["cafe", "armour", "contracts", "outfit", "pharmacy"]:
			var q: Array = plan.shops[z]
			out.append([_arrow(Vector2(q[0] + 4, q[1] + 3) - c) + "  " + {"cafe": "Food and drink", "armour": "Armour and guns", "contracts": "Contracts", "outfit": "Shipworks", "pharmacy": "Supplies"}[z], false])
	return out

func place_line() -> String:
	return "THE STREETS" if area_here() < 0 or place in ["street", ""] else place_name(place).to_upper()

func floor_name(_f: int) -> String:
	return str(areas[maxi(0, area_here())].long).to_upper() if player != null else str(areas[0].long).to_upper()
