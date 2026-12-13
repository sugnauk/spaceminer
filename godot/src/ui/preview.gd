extends Control
## Large animated spacecraft preview for the shipyard.

var g
var hull := 0

func _init(game):
	g = game
	custom_minimum_size = Vector2(300, 140)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt):
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.08, 1.0))
	for i in range(40):
		var x := fposmod(i * 97.0 - g.time * (8.0 + i % 3 * 6.0), size.x)
		draw_rect(Rect2(Vector2(x, fposmod(i * 53.0, size.y)), Vector2(1 + i % 2, 1)), Color(0.7, 0.8, 1.0, 0.5))
	var vt: Texture2D = g.vworld.hull_thumb(hull, Vector2i(300, 140), 0.0) if g.vworld else null
	if vt:
		# the voxel hull, gently bobbing, lit like it is in flight
		var bob := Vector2(0, sin(g.time * 1.4) * 3.0)
		draw_texture_rect(vt, Rect2(Vector2(size.x - 300.0, size.y - 140.0) * 0.5 + bob, Vector2(300, 140)), false)
		return
	var sp: Dictionary = g.drawer.hull_sprite(hull)
	var scale := floorf(minf((size.x - 60.0) / sp.w, (size.y - 40.0) / sp.h))
	scale = clampf(scale, 2.0, 5.0)
	var pos := size * 0.5 + Vector2(0, sin(g.time * 1.4) * 3.0)
	var thrust := 0.6 + 0.4 * sin(g.time * 2.0)
	var back := Vector2.LEFT
	for a in sp.anchors.E:
		var b: Vector2 = pos + a * scale + back * scale * 0.5
		var length := (4.0 + 8.0 * thrust) * scale * (0.85 + 0.15 * sin(g.time * 40.0 + a.y))
		draw_line(b, b + back * length, Color(1, 0.7, 0.3, 0.5), scale * 1.4)
		draw_line(b, b + back * length * 0.6, Color(1, 0.9, 0.5, 0.95), scale * 0.8)
	if hull == int(g.S.hull_id):
		for pt in g.drawer.ship_parts(g.db.hull(hull), sp):
			var ps: Dictionary = g.drawer.part_sprite(pt[0], pt[2])
			var t2: Texture2D = ps.tex
			draw_texture_rect(t2, Rect2(pos + pt[1] * scale - t2.get_size() * scale / 2.0, t2.get_size() * scale), false)
	var t: Texture2D = sp.tex
	draw_texture_rect(t, Rect2(pos - t.get_size() * scale / 2.0, t.get_size() * scale), false)
	var i := 0
	for a in sp.anchors.l:
		if fmod(g.time + i * 0.4, 1.2) < 0.2:
			draw_rect(Rect2(pos + a * scale - Vector2.ONE * scale * 0.5, Vector2.ONE * scale), Color("#ff5f5f") if a.y < 0 else Color("#6fff9f"))
		i += 1
	for a in sp.anchors.x:
		draw_rect(Rect2(pos + a * scale - Vector2.ONE * scale * 0.5, Vector2.ONE * scale), Color(1, 0.85, 0.5, 0.5 + 0.5 * sin(g.time * 5.0)))
