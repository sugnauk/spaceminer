extends Node2D
## Under the people of an on-foot place `s` (derelict.gd and what is built on
## it): the dust and cracks a leader's blow leaves over just the floor it hurt
## (art/scorch.gd), and the shadow of anything on its way down. Nothing else is
## marked before a blow lands: the wind-up and its sound are the warning.
## For leaders who fight outside duel.gd: stations/site_finale.gd, heart_raid.gd,
## dock_raid.gd.

const Scorch := preload("res://src/art/scorch.gd")
const PX := 3.0

var s
var marks: Scorch
var falling: Array = []          # {p, r, u, box}: this frame's shadows, u 0 to 1 as it comes down

## over: aboard a mothership the deck itself is in the voxel layer, so there it
## lies over everything, as duel.gd's does.
static func on(scene, dust: Color, over := false) -> Node2D:
	var n = new()
	n.s = scene
	n.marks = Scorch.new(dust, func(p): return scene.ground_lift(p) * scene.vox.view_tan)
	n.marks.near = func(c, r): return scene.visible_at(c, r)
	n.show_behind_parent = not over
	scene.vox.get_parent().add_child(n)
	scene.vox.get_parent().move_child(n, scene.vox.get_index())
	return n

func step(dt: float):
	falling.clear()
	marks.step([], dt)
	queue_redraw()

func disc(p: Vector2, r: float):
	marks.disc(p, r)

func line(a: Vector2, b: Vector2, r: float):
	marks.line(a, b, r)

## box: half its depth, for something square.
func shadow(p: Vector2, r: float, u: float, box := 0.0):
	falling.append({"p": p, "r": r, "u": u, "box": box})

func _draw():
	marks.draw(self)
	for f in falling:
		var c: Vector2 = (f.p as Vector2) - Vector2(0, s.ground_lift(f.p) * s.vox.view_tan)
		var k := 0.4 + 0.6 * float(f.u)
		var r := float(f.r) * k
		var ink := Color(0.0, 0.0, 0.0, 0.28 + 0.4 * float(f.u))
		if float(f.box) > 0.0:
			draw_rect(Rect2(c - Vector2(r, float(f.box) * k), Vector2(r, float(f.box) * k) * 2.0), ink)
			continue
		var y := -r
		while y < r:                     # in the squares everything here is made of
			var w := snappedf(sqrt(maxf(0.0, r * r - y * y)), PX)
			draw_rect(Rect2(c + Vector2(-w, y * 0.8), Vector2(w * 2.0, PX * 0.8)), ink)
			y += PX
