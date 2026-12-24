extends RefCounted
## Where the wonders of a great station, a criminal base, a mothership or a war
## base stand (art/wonders.gd): its own great piece and the small things round it. Built with the deck, before the rest
## of its furniture finds its places (station_deck.gd _fill). Saves nothing.

const Wonders := preload("res://src/art/wonders.gd")
const SmallFinds := preload("res://src/art/small_finds.gd")
const Items := preload("res://src/stations/shop_items.gd")
## System key (or den, lair:NAME, ship:FLEET, base:FLEET) -> [[kind, tile], ...]. The tile is its
## middle on the deck; without one it stands in the station's own court (deck_courts.gd).
const OF_STATION := {
	"concord_prime": [["orrery", Vector2(189, 330)], ["chess", Vector2(214, 338)]],
	"kepler": [["shuttle"]],
	"ember": [["spire"]],
	"glacier": [["berg"]],
	"aurora": [["veil"]],
	"eidolon": [["pendulum"]],
	"free_port": [["flaps"]],
	"highbank": [["vault"]],
	"clan_hold": [["anchor"]],
	"anvil": [["turbine"]],
	"cinder": [["cascade"]],
	"ironwake": [["longship"]],
	"foundry": [["printer"]],
	"vharr_hive": [["comb"]],
	"keth": [["loom"]],
	"silith": [["geode"]],
	"broodfall": [["honey"]],
	"vharr_gate": [["nautilus"]],
	"haven": [["lantern"]],
	"crossroads": [["reeds"]],
	"narrows": [["lens"]],
	"abandoned_works": [["toys"]],
	"pale_reach": [["relic"]],
	"farwatch": [["scope"]],
	"den": [["lamptree", Vector2(27, 16.2)]],
	"lair:kitchens": [["still", Vector2(28.4, 19.6)]],
	"lair:split": [["dragon", Vector2(47.6, 21.6)]],
	"lair:liner": [["ride", Vector2(61.6, 37.8)]],
	"ship:concord": [["flame", Vector2(63, 18)]],
	"base:concord": [["cannon", Vector2(63, 28.4)]],
	"ship:vharr": [["anemone", Vector2(54.5, 23.4)]],
	"base:vharr": [["drum", Vector2(69.5, 27.4)]],
	"ship:rust": [["prow", Vector2(53, 40.4)]],
	"base:rust": [["organ", Vector2(51.5, 41.4)]],
}

var room
var list: Array = []
var small: Array = []          # the ones that move on between visits (art/small_finds.gd)
var place := ""                 # one of the last ten rows, or "" for the station of this system

func _init(r, place_ := ""):
	room = r
	place = place_

static func rows(room_, place_ := "") -> Array:
	if place_ != "":
		return OF_STATION.get(place_, [])
	var sys: Dictionary = room_.g.db.systems[room_.g.db.system_of(int(room_.opts.get("wi", room_.g.S.current)))]
	return OF_STATION.get(str(sys.key), [])

## The ground the piece in the station's court takes up, round its middle.
static func foot(room_) -> Rect2:
	var out := Rect2()
	for row in rows(room_):
		if row.size() == 1:
			for q: Rect2 in Wonders.solids({"kind": row[0], "p": Vector2.ZERO}):
				out = q if out.size == Vector2.ZERO else out.merge(q)
	return out

## Is tile (x, y) open floor level with p: may the paving of a piece lie on it?
static func level(room_, p: Vector2, x: int, y: int) -> bool:
	var q: Vector2 = room_.at(0, x + 0.5, y + 0.5)
	if "grid" in room_.FLOORS[0]:
		var gr = room_.FLOORS[0].grid
		if gr.at(x, y) != gr.FLOOR or absf(gr.za[y * gr.w + x] - room_.base_z(p)) > 0.5 or absf(gr.zb[y * gr.w + x] - room_.base_z(p)) > 0.5:
			return false
		if room_.has_method("place_at") and room_.place_at(q) in ["", "dock", "M"]:
			return false
	elif absf(room_.floor_z(q) - room_.floor_z(p)) > 0.5 or q.x < 0.0 or q.x > room_.floor_w(0) * room_.T:
		return false
	if room_.has_method("on_track") and room_.on_track(q):
		return false
	return not range(Items.ZONES.size()).any(func(z): return room_.zone_open(z) and room_.zone_floor(z) == 0 and room_.shop_rect(z).has_point(q))

func build():
	for row in rows(room, place):
		var q: Vector2 = row[1] if row.size() > 1 else room.plan.get("court", Vector2.INF)
		if q == Vector2.INF:
			continue
		var a := {"kind": row[0], "p": room.at(0, q.x, q.y)}
		list.append(a)
		room.solids.append_array(Wonders.solids(a))
		room.lamp(a.p + Vector2(0, 40))

## Once the deck is built and furnished: what has changed since last time.
func settle():
	var key := place
	if key == "":
		key = str(room.g.db.systems[room.g.db.system_of(int(room.opts.get("wi", room.g.S.current)))].key)
	var shops: Array = range(Items.ZONES.size()).filter(func(z): return room.zone_open(z) and room.zone_floor(z) == 0).map(func(z): return room.shop_rect(z).grow(room.T))
	var ground = null                # the tiles you can walk to from the lift (a deck's grid ends at the windows)
	if "grid" in room.FLOORS[0]:
		var from: Vector2 = room.lift_front(room.hangar_lift())
		ground = room.FLOORS[0].grid.reach(floori(from.x / room.T), floori((from.y - room.oy(0)) / room.T))
	var free := func(p: Vector2, r: float) -> bool:
		if ground != null and not ground.has(Vector2i(floori(p.x / room.T), floori((p.y - room.oy(0)) / room.T))):
			return false
		if room.has_method("place_at") and room.place_at(p) != "street":
			return false
		if room.has_method("on_track") and [-1.5, 0.0, 1.5].any(func(k): return room.on_track(p + Vector2(k * room.T, 0))):
			return false
		return not shops.any(func(q): return q.has_point(p)) and not room.blocked(p, r) and not room.lifts.any(func(l): return p.distance_to(l.p) < 90.0) \
			and not room.displays.any(func(d): return p.distance_to(d.get("ap", d.p)) < 40.0) and not room.spots[0].any(func(q): return p.distance_to(q.p) < 22.0)
	small = SmallFinds.seat(room.g, key, room.lamps[0], free)
	for a in small:
		room.solids.append(SmallFinds.solid(a))
	for a in list:
		a["turn"] = SmallFinds.times(room.g, key) - 1

## The paving round each piece, baked with the floor it lies on.
func draw_ground(v, r: Rect2):
	for a in list:
		var nm := "vx_wo_ground_" + str(a.kind)
		if v.has_sprite(nm) and r.grow_individual(240, 180, 240, 240).has_point(a.p):
			v.put(nm, a.p, 0.0, 1.0, Wonders.NONE, room.floor_z(a.p) - 1.5, room.base_z(a.p) * 10.0 + a.p.y - room.oy(0) - 8450.0)

func draw(v):
	SmallFinds.draw(v, small, room.view_rect, room.base_z)
	for a in list:
		if Wonders.seen(a, room.view_rect):
			Wonders.draw(v, a, room.floor_z(a.p), room.t, room.tint(room.HALL_SLOT))
