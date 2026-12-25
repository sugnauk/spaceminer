extends Control
## The bar of how at home one of your crew is (onfoot/crew_bonds.gd): four
## steps, the next one part filled. Bond.new(level, part, tint).

var at := 0
var part := 0.0
var col := Color.WHITE

func _init(n: int, k: float, tint: Color, w := 150.0):
	at = n
	part = k
	col = tint
	custom_minimum_size = Vector2(w, 7)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw():
	var w := (size.x - 9.0) / 4.0
	for i in range(4):
		var r := Rect2(i * (w + 3.0), 0, w, size.y)
		draw_rect(r, Color(1, 1, 1, 0.12))
		var k := 1.0 if i <= at else (part if i == at + 1 else 0.0)
		draw_rect(Rect2(r.position, Vector2(w * k, size.y)), Color(col, 1.0 if i <= at else 0.55))
