extends RefCounted
## Somebody one of your crew wants to talk to (onfoot/crew_tales_own.gd, steps
## "meet"), waiting on an ordinary station's deck near the lift to the hangars.
## exchange.gd keeps one as `meet`. Your crew member has come along, and stands
## with them.

const Own := preload("res://src/onfoot/crew_tales_own.gd")
const Look := preload("res://src/onfoot/crew_look.gd")

const Folk := preload("res://src/onfoot/folk.gd")

const T := 24.0
const REACH := 40.0

var room
var g
var o := {}                      # the contract, {} for nobody here
var p := Vector2.INF
var fl := 0
var who := {}
var mate := {}
var mate_p := Vector2.INF
var said := false

func _init(r):
	room = r
	g = r.g
	if room.opts.has("mother") or room.opts.has("lair"):
		return
	o = g.bonds.meeting(int(room.opts.get("wi", g.S.current)))
	if o.is_empty():
		return
	who = Own.person(str(o.npc))
	mate = g.crew.by_id(int(o.mate))
	var from: Vector2 = room.lift_front(room.hangar_lift())
	fl = room.floor_of(from)
	p = _room_for(from, 5.0, [])
	if p == Vector2.INF:
		o = {}
		return
	room.solids.append(Rect2(p - Vector2(9, 6), Vector2(18, 12)))
	mate_p = _room_for(p, 2.0, [p])

## The first free floor going round and out from `from`.
func _room_for(from: Vector2, first: float, off: Array) -> Vector2:
	var z: float = room.floor_z(from)
	var shaft: Vector2 = room.lift_front(room.hangar_lift())
	for i in range(220):
		var q: Vector2 = from + Vector2.from_angle(0.5 + i * 2.4) * Vector2(1.2, 0.8) * (first + 0.05 * i) * T
		if room.floor_of(q) != fl or absf(room.floor_z(q) - z) > 1.0 or room.blocked(q, 13.0) or room.blocked(q + Vector2(0, 20), 9.0):
			continue
		if absf(q.x - shaft.x) < 3.6 * T and q.y < shaft.y - 0.4 * T:
			continue                 # out of sight behind the lift
		if room.desk_p != Vector2.INF and q.distance_to(room.desk_p) < 74.0 or off.any(func(x): return q.distance_to(x) < 44.0):
			continue
		return q
	return Vector2.INF

func here() -> bool:
	return not o.is_empty() and fl == int(room.fl) and g.S.contracts.active.has(o)

func near() -> Variant:
	if not here() or (room.player.p as Vector2).distance_to(p + Vector2(0, 8)) > REACH:
		return null
	return {"kind": "person", "p": p, "meet": true, "title": str(who.name).to_upper(), "what": str(who.title)}

func open():
	room.open_modal(load("res://src/ui/crew_talk.gd").new(g, room, who, o))

func draw(v):
	if here() and not said:
		said = true
		g.bonds.say(mate, str(g.bonds.step_def(mate).brief))
	if o.is_empty() or fl != int(room.fl) or not room.visible_at(p, 80.0):
		return
	var me: Vector2 = room.player.p
	var z: float = room.floor_z(p)
	var close := me.distance_to(p) < 100.0
	Look.draw(v, who, p, (me - p).angle() if close else PI * 0.5, z, p.y + 0.1, {"arms": Folk.doing(Look.who(who), "talk" if close else "idle", room.t) if not who.has("model") else "", "talk": close, "t": room.t})
	v.add_light(p + Vector2(0, 8), z + 40.0, 84.0, Color(1.0, 0.82, 0.5), 0.8)
	if mate_p != Vector2.INF:
		Look.draw(v, mate, mate_p, (p - mate_p).angle(), room.floor_z(mate_p), mate_p.y + 0.1, {"t": room.t})
