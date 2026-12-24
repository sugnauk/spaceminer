extends RefCounted
## The Oruun's light on a job (factions/kith.gd): when Glimmer is the companion
## that follows you, it comes aboard derelicts and bases and out on planets too.
## Built by stations/derelict.gd as `glimmer`, whose step and draw it shares.
##
##  * its light is warm and close, and nobody but you minds it: the dark hides
##    you as well with it as without (site_dark.gd goes by the suit light alone)
##  * it leans towards the nearest crate you haven't opened, and hums
##  * near people lying in wait it turns red, shivers and keeps quiet

const Machines := preload("res://src/art/machines.gd")
const LEAN_R := 260.0
const FEAR_R := 330.0
const HUM_T := 3.4
const WARM := Color(1.0, 0.8, 0.5)
const FEAR := Color(1.0, 0.25, 0.3)

var s
var p := Vector2.INF
var face := 0.0
var k := 0.0
var hum := 1.0
var fear := 0.0                  # 0 at ease .. 1
var told := false
var find := Vector2.INF          # the crate it wants you to see

func _init(scene):
	s = scene

func on() -> bool:
	var cm = s.g.get("companions") if s.g != null else null
	return cm != null and str(cm.active().get("kind", "")) == "glimmer" and not s.dead and not (s.has_method("driving") and s.driving())

## The closest crate still shut, or INF.
func crate() -> Vector2:
	var best := Vector2.INF
	var bd := LEAN_R
	for c in s.crates:
		var d: float = (c.p as Vector2).distance_to(s.player.p)
		if not c.get("open", false) and d < bd:
			bd = d
			best = c.p
	return best

## Is a squad waiting close by?
func danger() -> bool:
	return (s.dark.get("ambush", []) as Array).any(func(a): return not bool(a.sprung) and (a.pk.mouth as Vector2).distance_to(s.player.p) < FEAR_R and (a.squad as Array).any(func(e): return not e.dead))

func step(dt: float):
	if not on():
		p = Vector2.INF
		return
	k += dt
	var me: Vector2 = s.player.p
	var fw := Vector2.from_angle(float(s.player.face))
	var bad := danger()
	fear = move_toward(fear, 1.0 if bad else 0.0, dt * 2.5)
	find = Vector2.INF if bad else crate()
	var at := me - fw * 15.0 + fw.orthogonal() * 13.0
	if bad:
		at = me - fw * 11.0 + fw.orthogonal() * 6.0          # behind your shoulder
	elif find != Vector2.INF:
		at += (find - me).limit_length(26.0)
	if p == Vector2.INF or p.distance_to(me) > 240.0:
		p = at
	p = p.lerp(at, 1.0 - exp(-dt * 5.0))
	var look := find if find != Vector2.INF else me + fw * 60.0
	face = lerp_angle(face, (look - p).angle(), minf(1.0, dt * 6.0))
	hum -= dt
	if bad:
		if not told:
			told = true
			s.g.audio.play("or_crack", Vector2.ZERO, -10.0, 1.3)
			s.g.notify("Glimmer has gone quiet. Somebody is waiting ahead", FEAR)
	else:
		told = told and fear > 0.0
		if hum <= 0.0 and find != Vector2.INF:
			hum = HUM_T
			s.g.audio.play("or_hum", Vector2.ZERO, -13.0, 1.5 - 0.4 * p.distance_to(find) / LEAN_R)

func draw(v):
	if p == Vector2.INF or not s.visible_at(p, 40.0):
		return
	var z: float = s.floor_rise(p) + float(s.deck_z) + 12.0 + sin(k * 2.2) * 1.6
	var q := p + Vector2(sin(k * 41.0), cos(k * 37.0)) * 0.9 * fear
	v.put(Machines.bot_pose("vx_bot_glimmer", "look" if find != Vector2.INF else "", k), q, face, s.g.companions.DRAW_SCALE, Color(0, 0, 0, 1), z, q.y + 0.2)
	v.add_light(q, z + 6.0, 150.0 - 60.0 * fear, WARM.lerp(FEAR, fear), 1.15 + 0.12 * sin(k * 3.0))
