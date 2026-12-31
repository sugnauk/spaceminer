extends RefCounted
## Taking someone down quietly from behind, and what you do with them after
## (scene.lug, one per on-foot scene).
##   near() / use()   update_near() and interact(): drag a body you have
##                    searched, let go of it, or hide it in a locker
##   step()           it comes along behind you; both hands are busy, so you
##                    walk at PACE, and a shot, a roll or a hit lets go
##   grab()           melee(): the takedown, a step up behind them and down
## wits.gd keeps the bodies and decides who finds one.

const Rig := preload("res://src/onfoot/rig.gd")
const REACH := 30.0
const HIDE_R := 42.0
const PACE := 0.52
const ROPE := 19.0               # how far behind you they come
const TAKE_R := 46.0             # a takedown reaches a little further than a punch
const BENT := {"hip": Vector3(-2.0, 0, 9.4), "lean": 0.3, "clean": 0.42, "nod": -0.3, "fl": Vector3(5, -4, 0), "fr": Vector3(-5, 4, 0), "pr": 0.5, "kl": 0.3, "kr": 0.3}

var s                            # the scene
var body = null                  # wits.gd's entry
var lockers: Array = []          # where they are, looked up once
var looked := false
var stuffed: Array = []          # lockers with somebody in them

func _init(scene):
	s = scene

func on() -> bool:
	return body != null

func pace() -> float:
	return PACE if on() else 1.0

## Is there anyone left it would be hidden from?
func worth() -> bool:
	return not s.alarm and s.enemies.any(func(e): return s.wits.minds(e) and str(e.state) == "patrol")

func hides() -> Array:
	if not looked:
		looked = true
		for pr in s.props:
			if str(pr[0]).contains("locker") and not str(pr[0]).contains("tiny"):
				lockers.append(pr[1])
	return lockers

func locker(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for q: Vector2 in hides():
		if not q in stuffed and q.distance_to(p) < HIDE_R and (best == Vector2.INF or q.distance_to(p) < best.distance_to(p)):
			best = q
	return best

## The drop that lies on a body, or {}.
func _drop(b: Dictionary) -> Dictionary:
	for d in s.drops:
		if str(d.kind) == "body" and int(d.get("wreck", -2)) == int(b.e.get("n", -1)):
			return d
	return {}

func near() -> bool:
	var key: String = s.g.controls.prompt("interact")
	if on():
		var q := locker(s.player.p)
		s.near = {"kind": "lug", "do": "hide" if q != Vector2.INF else "drop", "at": q}
		s.prompt = key + (" Hide the body" if q != Vector2.INF else " Let go")
		return true
	if not worth():
		return false
	for b in s.wits.bodies:
		if bool(b.hidden) or not s.Tackle.ordinary(b.e) or (b.f.p as Vector2).distance_to(s.player.p) > REACH:
			continue
		var d := _drop(b)
		if not d.is_empty() and not (d.items as Array).is_empty() and not d.get("opened", false):
			continue                 # search them first
		s.near = {"kind": "lug", "do": "take", "b": b}
		s.prompt = key + " Drag the body"
		return true
	return false

func use(nr: Dictionary):
	match str(nr.do):
		"take":
			body = nr.b
			s.g.audio.play("clamp", Vector2.ZERO, -12.0)
		"drop":
			let_go()
		"hide":
			hide(nr.at)

func let_go():
	body = null

func hide(at: Vector2):
	var b: Dictionary = body
	body = null
	b.hidden = true
	stuffed.append(at)
	s.acts.fallen = s.acts.fallen.filter(func(f): return not is_same(f, b.f))
	var d := _drop(b)
	if not d.is_empty():
		d.p = s.clear_spot(at + Vector2(0, 20))      # what you left on them lies in front
	b.e.p = at
	b.f.p = at
	s.acts.play("use", at)
	s.g.audio.play("clamp", Vector2.ZERO, -6.0)
	s.g.notify("Out of sight. Nobody will find them here", Color("#8fe07a"))

func step(_dt: float):
	if not on():
		return
	var pl: Dictionary = s.player
	if s.dead or float(pl.since_hit) < 0.1 or s.rolls.busy() or s.vaults.going() or s.t - float(pl.get("last_shot", -99.0)) < 0.2 or bool(pl.aim):
		let_go()
		return
	var f: Dictionary = body.f
	var d: Vector2 = f.p - pl.p
	if d.length() > ROPE * 3.0:
		let_go()
		return
	if d.length() > ROPE:
		f.p = s.move(f.p, d.normalized() * (ROPE - d.length()), 3.0)
	f.a = s.turn(float(f.a), d.angle() + PI, _dt, 6.0)
	body.e.p = f.p
	var dr := _drop(body)
	if not dr.is_empty():
		dr.p = f.p
	pl.face = s.turn(float(pl.face), d.angle(), _dt, 9.0)      # bent over them, walking backwards
	pl.sprint = false

func joints() -> Dictionary:
	var q := BENT.duplicate()
	if bool(s.player.moving):
		var w: float = float(s.player.walk) / 13.0 * TAU
		q.fl = Vector3(3.5 * cos(w), -4.0, 2.0 * maxf(0.0, -sin(w)))
		q.fr = Vector3(-3.5 * cos(w), 4.0, 2.0 * maxf(0.0, sin(w)))
	return q

# ---------------------------------------------------------------- takedowns

## Someone who doesn't know you're there, with their back to you.
func open(e: Dictionary) -> bool:
	if e.dead or e.boss or not s.Tackle.ordinary(e) or e.get("surrendered", false) or str(e.get("role", "")) in ["drone", "turret"]:
		return false
	var d: Vector2 = e.p - s.player.p
	return str(e.state) == "patrol" and d.length() < TAKE_R and absf(angle_difference(float(e.face), d.angle())) < PI * 0.42 and s.los(s.player.p, e.p)

func mark():
	if s.dead or on():
		return null
	for e in s.enemies:
		if open(e):
			return e
	return null

## melee(): true if it was a takedown. No noise, and they go down where they are.
func grab() -> bool:
	if on():
		let_go()
		return true
	var e = mark()
	if e == null:
		return false
	var d: Vector2 = e.p - s.player.p
	s.aim = d.normalized()
	s.player.face = d.angle()
	if d.length() > 18.0:
		s.player.p = s.move(s.player.p, d.normalized() * (d.length() - 18.0), 7.0)
	var n: int = s.acts.fallen.size()
	s.hurt_enemy(e, float(e.hp) * 4.0 + 1.0, s.player.p, true)
	if e.dead and s.acts.fallen.size() >= n and not s.acts.fallen.is_empty():
		s.acts.fallen.back().v = Vector2.ZERO
	s.acts.play("cuff", e.p)
	s.g.notify("Takedown", Color("#8fe07a"))
	return true

func draw_hud(ci: CanvasItem):
	var e = mark()
	if e == null or s.g.ui == null:
		return
	var f: Font = s.g.ui.ui_bold if s.g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var sc := clampf(ci.get_viewport_rect().size.y / 900.0, 0.8, 1.6)
	var fs := int(14 * sc)
	var line: String = s.g.controls.prompt("melee") + " Take down"
	var tip: Vector2 = s.world.position + (e.p - Vector2(0, (s.ground_lift(e.p) + 60.0) * s.vox.view_tan)) * s.world.scale
	var sz := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var box := Rect2((tip - Vector2(sz.x * 0.5 + 8.0 * sc, sz.y + 6.0 * sc)).round(), sz + Vector2(16.0, 6.0) * sc)
	ci.draw_rect(box, Color(0.025, 0.045, 0.07, 0.88))
	ci.draw_rect(Rect2(box.position, Vector2(box.size.x, 2.0)), Color(0.62, 0.9, 1.0, 0.9))
	ci.draw_string(f, box.position + Vector2(8.0 * sc, 3.0 * sc + f.get_ascent(fs)), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.94, 0.98, 1.0))
