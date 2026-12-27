extends "res://src/stations/hall_depth.gd"
## Depth for a deck_room.gd: the shadows a deck of any shape throws. Shop
## stages, prop shadows and the rest are hall_depth.gd's.

const DeckSlants := preload("res://src/stations/deck_slants.gd")

func _isles(_f: int) -> Array:
	return []

func build(_f: int):
	pass

func channel(_f: int, _x: int, _y: int) -> bool:
	return false

## Upper decks shade the floor at their foot, walls the floor before them.
func draw_fixed(ci: CanvasItem, f: int, rect: Rect2):
	var T: float = room.T
	var grid = room.FLOORS[f].grid
	var vt: float = room.vox.view_tan
	var near := rect.grow(T * 3.0)
	for e in room.floor_edges(f):
		var p: Vector2 = room.at(f, e[0], e[1])
		if not near.has_point(p):
			continue
		if int(e[2]) == grid.S and float(e[4]) != INF and float(e[4]) > 0.0:
			var y: float = p.y + T + 6.0 - (float(e[3]) - float(e[4])) * vt
			for k in range(5):
				ci.draw_rect(Rect2(p.x, y, T, 7.0 + k * 7.0), Color(0, 0, 0, 0.09))
		elif int(e[2]) == grid.N and float(e[4]) == INF:
			var y2: float = p.y - float(e[3]) * vt
			for k in range(3):
				ci.draw_rect(Rect2(p.x, y2, T, 5.0 + k * 6.0), Color(0, 0, 0, 0.09))
		elif int(e[2]) == grid.W and float(e[4]) == INF:
			ci.draw_rect(Rect2(p.x, p.y - float(e[3]) * vt, 9.0, T), Color(0, 0, 0, 0.14))
	if not room.cuts.is_empty():
		DeckSlants.shade(ci, room, f, room.cuts[f], near)
	shops.draw_fixed(ci, f, rect)
	draw_casts(ci, f, rect)

func drone_at(f: int, i: int) -> Vector2:
	var c: Vector2 = room.flyway(f)
	var w: float = room.floor_w(f) * room.T
	var x := fposmod(room.t * (34.0 + i * 9.0) + i * w * 0.55, w)
	return Vector2(x if i % 2 == 0 else w - x, c.y + (i - 0.5) * 60.0 + sin(room.t * 0.5 + i) * 6.0)
