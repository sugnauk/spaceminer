extends RefCounted
## Where the wonders of a great station stand (art/wonders.gd): its own great
## piece and the small things round it. Built with the deck, before the rest
## of its furniture finds its places (station_deck.gd _fill). Saves nothing.

const Wonders := preload("res://src/art/wonders.gd")
## System key -> [[kind, tile or square], ...]. A Vector2 is its middle on the
## deck; a number is one of the plan's squares (station_plans.gd "squares"),
## which it has to itself, and after it how far off its middle.
## Stations share plans, so no two on one plan take the same square.
const OF_STATION := {
	"concord_prime": [["orrery", Vector2(189, 330)], ["chess", Vector2(214, 338)]],
	"kepler": [["shuttle", 1]],
	"ember": [["spire", 2, Vector2(0, -1)]],
	"glacier": [["berg", 5]],
	"aurora": [["veil", 1, Vector2(0, -0.8)]],
	"eidolon": [["pendulum", 0]],
	"free_port": [["flaps", 0]],
	"highbank": [["vault", 0]],
	"clan_hold": [["anchor", 0]],
	"anvil": [["turbine", 3, Vector2(0, -0.6)]],
	"cinder": [["cascade", 2, Vector2(0, -0.4)]],
	"ironwake": [["longship", 4]],
	"foundry": [["printer", 1]],
	"vharr_hive": [["comb", 4]],
	"keth": [["loom", 3]],
	"silith": [["geode", 0]],
	"broodfall": [["honey", 2]],
	"vharr_gate": [["nautilus", 1]],
	"haven": [["lantern", 2]],
	"crossroads": [["reeds", 0]],
	"narrows": [["lens", 5, Vector2(0, -1)]],
	"abandoned_works": [["toys", 3]],
	"pale_reach": [["relic", 2]],
	"farwatch": [["scope", 4, Vector2(0, -1)]],
}

var room
var list: Array = []

func _init(r):
	room = r

static func rows(room_) -> Array:
	var sys: Dictionary = room_.g.db.systems[room_.g.db.system_of(int(room_.opts.get("wi", room_.g.S.current)))]
	return OF_STATION.get(str(sys.key), [])

## The squares of the plan that a wonder has: nothing else is put on them.
static func squares(room_) -> Array:
	return rows(room_).filter(func(r): return r[1] is int).map(func(r): return r[1])

func build():
	for row in rows(room):
		var q := Vector2.ZERO
		if row[1] is int:
			var s: Array = room.plan.squares[row[1]]
			q = Vector2(s[0] + s[2] * 0.5, s[1] + s[3] * 0.5) + (row[2] if row.size() > 2 else Vector2.ZERO)
		else:
			q = row[1]
		var a := {"kind": row[0], "p": room.at(0, q.x, q.y)}
		list.append(a)
		room.solids.append_array(Wonders.solids(a))
		room.lamp(a.p + Vector2(0, 40))

func draw(v):
	for a in list:
		if Wonders.seen(a, room.view_rect):
			Wonders.draw(v, a, room.base_z(a.p), room.t, room.tint(room.HALL_SLOT))
