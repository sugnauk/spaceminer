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
