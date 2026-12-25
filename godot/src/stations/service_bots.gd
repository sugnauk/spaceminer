extends RefCounted
## The robots who staff your base and visit its museum: a body on wheels,
## tracks or a hover skirt, and a head that turns on its own. Models:
## art/voxel/pipeline/service_bots.py. People you hire stay people (folk.gd).

const BODY := "vx_sb_"
const V := 1.5
const WORKS := ["ambrose", "smith", "grower", "clerk"]      # those with a pose at work (_w)
const HOVER := ["ambrose", "grower", "clerk", "lamp", "dome"]
const VISITORS := ["porter", "lamp", "dome", "box"]
const TURN := 1.15               # how far a head turns from its body, radians

## kind at p. head: where it looks (the same as face when it has nothing to
## see); at_work: arms out; phase: so no two bob together.
static func draw(v, kind: String, p: Vector2, face: float, head: float, t: float, lift: float, order: float, at_work := false, phase := 0.0):
	var bob := 1.2 + 0.7 * sin(t * 1.9 + phase) if kind in HOVER else 0.0
	var nm := BODY + kind
	v.put(nm + ("_w" if at_work and kind in WORKS else ""), p, face, 1.0, Color(0, 0, 0, 1), lift + bob, order)
	var h = v.sprite(nm + "_head")
	if h == null:
		return
	var turn := clampf(angle_difference(face, head), -TURN, TURN)
	v.put(nm + "_head", p, face + turn, 1.0, Color(0, 0, 0, 1), lift + bob + float(h.get("neck", 16.0)) * V, order + 0.05)

## One of a room's npcs (home_base.gd): {p, bot, face, t, busy}. It looks
## round now and then, and at you when you come close.
static func draw_npc(v, n: Dictionary, you: Vector2, t: float, lift: float):
	var ph := float(n.t) * 3.7
	var face := float(n.face)
	var close: bool = you.distance_to(n.p) < 70.0
	var head := (you - (n.p as Vector2)).angle() if close else face + 0.7 * smoothstep(0.35, 0.8, sin(t * 0.55 + ph)) - 0.7 * smoothstep(0.35, 0.8, sin(t * 0.43 + ph * 2.0))
	var busy: bool = n.get("busy", false) and not close and fposmod(t * 0.4 + ph, 2.0) < 1.3
	draw(v, str(n.bot), n.p, face, head, t, lift, float((n.p as Vector2).y) + 0.1, busy, ph)
	if busy and str(n.bot) == "smith" and fposmod(t * 7.0, 1.0) < 0.55:
		v.add_light(n.p + Vector2.from_angle(face) * 17.0, lift + 18.0, 60.0, Color(0.6, 0.85, 1.0), 1.1)
