extends RefCounted
## Glass on the desks of a company office (`scene.glass`). A pane stops the
## first shot that crosses it and comes down; with it up you can't go over the
## desk, without it you can (onfoot/vault.gd reads how high the desk is from
## the pieces that stand on it).

const WIDE := 37.0
const UP := 11.0                    # it stands on the desk top

var s                               # the scene
var panes: Array = []               # {p, prop, up}
var broken := 0

func _init(scene):
	s = scene

func add(p: Vector2):
	var pr := ["vx_vr_glass", p, 0.0, 0, UP, p.y + 0.3]
	s.props.append(pr)
	panes.append({"p": p, "prop": pr, "up": true})

## step_bullets(): does a pane stop this one on its way to `to`?
func stops(b: Dictionary, to: Vector2) -> bool:
	for q in panes:
		if q.up and Geometry2D.segment_intersects_segment(b.p, to, q.p - Vector2(WIDE * 0.5, 0), q.p + Vector2(WIDE * 0.5, 0)) != null:
			_break(q, (b.v as Vector2).normalized())
			return true
	return false

## explode(): all of it within r.
func blast(p: Vector2, r: float):
	for q in panes:
		if q.up and (q.p as Vector2).distance_to(p) < r:
			_break(q, ((q.p as Vector2) - p).normalized())

func _break(q: Dictionary, d: Vector2):
	q.up = false
	broken += 1
	q.prop[0] = "vx_vr_glass_cut"
	for k in range(9):
		s.sparks.append({"p": (q.p as Vector2) + Vector2((k - 4) * 4.0, 0) + d * (4.0 + (k * 7) % 11), "t": 0.22 + 0.03 * ((k * 5) % 7), "col": Color(0.7, 0.95, 1.0)})
	s.acts.glitter(q.p, "bit", 8, 14.0)
	if s.player.p.distance_to(q.p) < 420.0:
		s.g.audio.play("break", Vector2.ZERO, -7.0)
