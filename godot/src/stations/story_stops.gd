extends RefCounted
## The people a story sends you to aboard a mothership or a war base
## (careers/story.gd `stops`), on the decks of mother_deck.gd. Each is a
## display of the deck's own, so walking up, the prompt and the interact key
## are the shops'. Something to look after (look "tend") is on the deck already
## and takes the same moment of standing still, whoever watches. A nerve knot (look "knot") can only be read while none of
## the crew stands close, and takes a moment of standing still beside it.

const Cast := preload("res://src/onfoot/cast.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Oruun := preload("res://src/stations/oruun.gd")

const KNOT_T := 3.5              # s beside a knot to copy it
const KNOT_R := 40.0
const CLOSE := 74.0              # crew this near you see what you are doing
const COL := Color("#ffce69")

var room
var g
var id := ""
var spots: Array = []            # {d: its display, sp: the stop, who, t}
var sig := ""
var marks: Control               # over the world, under the panels

func _init(r, place := ""):
	room = r
	g = r.g
	id = place if place != "" else str(r.opts.get("mother", ""))
	marks = Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(func(): draw_marks(marks, room.to_screen))
	room.talk.add_sibling(marks)

## Called every frame: people come and go as the story moves on.
func step(dt: float):
	var now: Array = g.story.stops_aboard(id)
	var s := ",".join(now.map(func(x): return "%s%d" % [x.key, int(x.open)]))
	if s != sig:
		sig = s
		_place(now)
	marks.visible = room.modal == null
	marks.queue_redraw()
	for x in spots:
		if str(x.sp.look[0]) in ["knot", "tend"] and bool(x.sp.open) and int(x.sp.fl) == room.fl:
			_listen(x, dt)

func _place(now: Array):
	for x in spots:
		x.d["gone"] = true
		room.displays.erase(x.d)
	spots.clear()
	for sp in now:
		var f := int(sp.fl)
		var p: Vector2 = room.at(f, float(sp.x), float(sp.y))
		if str(sp.look[0]) == "none" and room.get("admiral") != null and room.admiral != Vector2.INF:
			p = room.admiral
		var d := {"p": p + Vector2(0, 9), "item": {"kind": "story_stop", "key": str(sp.key), "sp": sp, "id": id}, "zone": 0, "fl": f, "info": {}, "t": -1.0, "base": "none", "h": 0.0, "sc": 0.0, "spin": false}
		room.displays.push_front(d)
		var x := {"d": d, "sp": sp, "p": p, "t": 0.0}
		x.cast = Cast.key_of(str(sp.name)) if not str(sp.look[0]) in ["none", "knot", "tend"] else ""
		match str(sp.look[0]):
			"person":
				x.who = Folk.make(str(sp.look[1]), hash(str(sp.key)))
			"oruun":
				var r := RandomNumberGenerator.new()
				r.seed = hash(str(sp.key))
				x.who = Oruun.make("singer", r) if not Oruun.JOBS.has(str(sp.look[1])) or str(sp.key) in ["solune", "ilu"] else Oruun.worker(str(sp.look[1]), r)
		spots.append(x)

## What the prompt says of a stop (mother_items.gd info()).
static func info(game, sp: Dictionary) -> Dictionary:
	var knot := str(sp.look[0]) == "knot"
	var tend := str(sp.look[0]) == "tend"
	var d := {"name": str(sp.name), "desc": "%s. %s" % [str(sp.where), "Stand beside it, out of sight, and let the recorder listen." if knot else "Stand still beside it for a moment." if tend else "They are expecting you."], "lock": "",
		"verb": "Listen" if knot else "Look after it" if tend else "Talk"}
	if not bool(sp.open):
		d.lock = "Listen to the others first" if knot or tend else "See the others first"
	return d

## The interact key on one of them.
func use(d: Dictionary):
	var sp: Dictionary = d.item.sp
	if not bool(sp.open):
		g.notify(str(info(g, sp).lock), COL)
		return
	if str(sp.look[0]) == "knot":
		g.notify("Stand still beside it until the recorder has it all" if not seen_by() else "Someone is watching. Wait until they have gone by", COL)
		return
	if str(sp.look[0]) == "tend":
		g.notify("Stand still beside it for a moment", COL)
		return
	var q: Dictionary = g.story.waiting()
	if str(q.get("stop", "")) == str(sp.key):
		g.choice.open(q)                 # you had put the question off
		return
	g.story.use_stop(id, str(sp.key))

## Is one of the crew close enough to see your recorder?
func seen_by() -> bool:
	for n in room.crowd.npcs:
		if int(n.get("fl", room.fl)) == room.fl and (n.p as Vector2).distance_to(room.player.p) < CLOSE:
			return true
	return false

func _listen(x: Dictionary, dt: float):
	var me: Vector2 = room.player.p
	if me.distance_to(x.p) > KNOT_R or room.modal != null:
		x.t = maxf(0.0, float(x.t) - dt)
		return
	x.seen = str(x.sp.look[0]) == "knot" and seen_by()
	if x.seen or bool(room.player.get("moving", false)):
		return
	x.t = float(x.t) + dt
	if float(x.t) >= KNOT_T:
		g.audio.play("discover", Vector2.ZERO, -8.0)
		g.story.use_stop(id, str(x.sp.key))

func draw(v):
	for x in spots:
		if int(x.sp.fl) != room.fl or not room.visible_at(x.p, 60.0):
			continue
		var p: Vector2 = x.p
		var z: float = room.floor_z(p)
		var d: Vector2 = room.player.p - p
		var near := d.length() < 90.0
		match str(x.sp.look[0]) if x.cast == "" else "cast":
			"cast":
				Cast.meet(v, x.cast, p, z, p.y + 0.1, room.player.p, room.t)
			"person":
				Folk.draw(v, x.who, p, d.angle() if near else PI * 0.5, z, p.y + 0.1, 0.0, false, Folk.doing(x.who, "talk" if near else "idle", room.t))
			"vharr":
				v.put("vx_foe_husk_boss_idle", p, d.angle() if near else PI * 0.5, 1.15, room.tint(room.HALL_SLOT), z, p.y + 0.1)
			"oruun":
				Oruun.put(v, x.who, "idle", p, d.angle() if near else PI * 0.5, z, p.y + 0.1, 0.0, Folk.doing(x.who, "talk" if near else "idle", room.t))
			"knot":
				var k := float(x.t) / KNOT_T
				var beat := 0.5 + 0.5 * sin(room.t * (3.0 + 5.0 * k))
				v.put("vx_wb_knot", p, 0.0, 1.0 + 0.05 * beat, Color(0, 0, 0, 1), z, p.y + 0.1)
				v.add_light(p, z + 16.0, 70.0 + 50.0 * k, Color(1.0, 0.25, 0.3).lerp(Color(0.5, 1.0, 0.8), k), 0.7 + 0.5 * beat)
		if str(x.sp.look[0]) != "knot" and bool(x.sp.open):
			# a lamp over whoever wants you, so they are easy to pick out
			v.add_light(p + Vector2(0, 6), z + 40.0, 80.0, Color(1.0, 0.82, 0.45), 0.9)

## Over the world: a mark on each, and how far the recorder has got.
func draw_marks(ci: CanvasItem, to_screen: Callable):
	for x in spots:
		if int(x.sp.fl) != room.fl or not bool(x.sp.open):
			continue
		var p: Vector2 = to_screen.call(x.p, room.floor_z(x.p) + 52.0)
		var bob := 3.0 * sin(room.t * 3.0)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -12 + bob), p + Vector2(7, -12 + bob), p + Vector2(0, bob)]), COL)
		if float(x.t) > 0.0:
			ci.draw_arc(p + Vector2(0, -26), 12.0, -PI / 2, -PI / 2 + TAU * minf(1.0, float(x.t) / KNOT_T), 24, Color("#ff6a5a") if x.get("seen", false) else Color("#8fe07a"), 4.0)
