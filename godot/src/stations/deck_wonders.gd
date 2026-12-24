extends RefCounted
## Where the wonders of a great station stand (art/wonders.gd): its own great
## piece and the small things round it. Built with the deck, before the rest
## of its furniture finds its places (station_deck.gd _fill). Saves nothing.

const Wonders := preload("res://src/art/wonders.gd")
## System key -> [[kind, tile], ...]: its middle on the deck.
const OF_STATION := {
	"concord_prime": [["orrery", Vector2(189, 330)], ["chess", Vector2(214, 338)]],
}

var room
var list: Array = []

func _init(r):
	room = r

func build():
	var key := str(room.g.db.systems[room.g.db.system_of(int(room.opts.get("wi", room.g.S.current)))].key)
	for row in OF_STATION.get(key, []):
		var a := {"kind": row[0], "p": room.at(0, row[1].x, row[1].y)}
		list.append(a)
		room.solids.append_array(Wonders.solids(a))
		room.lamp(a.p + Vector2(0, 40))

func draw(v):
	for a in list:
		if Wonders.seen(a, room.view_rect):
			Wonders.draw(v, a, room.base_z(a.p), room.t, room.tint(room.HALL_SLOT))
