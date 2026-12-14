extends Control
## Your active companion bot on foot (v0.24): follows you around a walkable
## room (the hangar and your ship's interior, the high street) and idles
## with little personality animations: a bob, a spin, looking around, and a
## floating beep or emote mark now and then. The data lives in
## companions.gd; this node only moves and draws the follower.
##
## The room needs: player {p, face, moving}, blocked(p, r), floor_z(p),
## to_screen(p, h) and visible_at(p, r, h); char_order(p) when it has one.
## The room calls draw(v) from its voxel draw function. Room space: world
## units, +x east, +y south.

const SPEED := 118.0
const NEAR := 10.0               # close enough to the spot behind you
const SNAP := 150.0              # this far away (or stuck): pop over to you
const EMOTES := {
	"tink": ["bzzt", "!", "?", "note"],
	"rollo": ["beep", "boop", "heart", "!"],
	"glim": ["note", "heart", "ooh", "beep"],
}

var g
var room
var bot: Dictionary = {}
var kind := ""
var model := ""
var hover := false
var p := Vector2.ZERO
var face := 0.0
var k := 0.0                     # animation clock
var moving := false
var stuck := 0.0
var idle_t := 2.0                # seconds to the next idle act
var act := ""                    # "", "bob", "spin", "look", "hop"
var act_t := 0.0
var act_face := 0.0
var emote := {}                  # {text, t}
var rng := RandomNumberGenerator.new()

func _init(game, r):
	g = game
	room = r
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = 991
	refresh()
	place_near()

## Pick up the active follower (none: nothing is drawn).
func refresh():
	var cm = g.get("companions") if g != null else null
	bot = cm.active() if cm != null else {}
	kind = str(bot.get("kind", ""))
	model = cm.model(bot) if not bot.is_empty() else ""
	hover = bool(cm.KINDS.get(kind, {}).get("hover", false)) if cm != null else false

func active() -> bool:
	return not bot.is_empty()

## Stand just behind and beside the player (the first free spot).
func place_near():
	var pp: Vector2 = room.player.p
	var fw := Vector2.from_angle(float(room.player.face))
	for off in [-fw * 18.0 + fw.orthogonal() * 12.0, -fw * 18.0 - fw.orthogonal() * 12.0, fw.orthogonal() * 16.0, -fw.orthogonal() * 16.0, -fw * 28.0, fw * 18.0]:
		var q: Vector2 = pp + off
		if not room.blocked(q, 4.0):
			p = q
			face = (pp - q).angle()
			return
	p = pp + Vector2(10, 6)

func hidden() -> bool:
	if not active():
		return true
	# v0.71: walking your ship in space, a bot with a job stays at its station
	if room.get("aboard") == true and g.companions.job_of(bot) != "":
		return true
	var arr = room.get("arrive")
	var lau = room.get("launch")
	return (arr != null and float(arr) >= 0.0) or (lau != null and float(lau) >= 0.0)

func _process(dt: float):
	if g == null or room == null:
		return
	var cm = g.get("companions")
	if cm != null and int(cm.st().active) != int(bot.get("id", -1)):
		refresh()
		place_near()
	if not active():
		return
	step(dt)
	queue_redraw()

func step(dt: float):
	k += dt
	var pp: Vector2 = room.player.p
	var fw := Vector2.from_angle(float(room.player.face))
	var want: Vector2 = pp - fw * 20.0 + fw.orthogonal() * 10.0
	if room.blocked(want, 4.0):
		want = pp - fw * 16.0
	var d := want - p
	moving = d.length() > NEAR
	if moving:
		act = ""
		var v := d.normalized() * minf(SPEED, d.length() * 3.0) * dt
		var np := p
		if not room.blocked(np + Vector2(v.x, 0), 4.0):
			np.x += v.x
		if not room.blocked(np + Vector2(0, v.y), 4.0):
			np.y += v.y
		if np.distance_to(p) < v.length() * 0.3:
			stuck += dt
		else:
			stuck = 0.0
		p = np
		face = lerp_angle(face, v.angle(), minf(1.0, dt * 10.0))
		if p.distance_to(pp) > SNAP or stuck > 1.2 or absf(room.floor_z(p) - room.floor_z(pp)) > 30.0:
			stuck = 0.0
			place_near()
			say("!")
		idle_t = maxf(idle_t, 1.0)
		return
	stuck = 0.0
	# idle: face you, and now and then do something
	var look_at := (pp - p).angle()
	if act == "":
		face = lerp_angle(face, look_at, minf(1.0, dt * 4.0))
		idle_t -= dt
		if idle_t <= 0.0:
			idle_t = rng.randf_range(2.5, 6.0)
			var acts := ["bob", "look", "spin", "hop", "beep"]
			if kind == "rollo":
				acts = ["spin", "spin", "look", "hop", "beep"]
			elif kind == "glim":
				acts = ["bob", "bob", "look", "spin", "beep"]
			act = acts[rng.randi() % acts.size()]
			act_t = 0.0
			act_face = face
			if act == "beep" or rng.randf() < 0.35:
				var es: Array = EMOTES.get(kind, ["beep"])
				say(str(es[rng.randi() % es.size()]))
			if act == "beep":
				act = "bob"
	else:
		act_t += dt
		match act:
			"spin":
				face = act_face + TAU * smoothstep(0.0, 1.0, act_t / 0.9)
				if act_t >= 0.9:
					act = ""
			"look":
				face = act_face + sin(act_t * 4.0) * 0.9
				if act_t >= 1.6:
					act = ""
			_:
				if act_t >= 1.0:
					act = ""

func say(text: String):
	emote = {"text": text, "t": 0.0}

## Height off the floor: hovering, bobbing or hopping.
func lift() -> float:
	var z := 0.0
	if hover:
		z += 5.0 + sin(k * 2.2) * 1.2
	if moving and not hover:
		z += absf(sin(k * 14.0)) * (0.3 if kind == "rollo" else 0.9)
	match act:
		"bob":
			z += absf(sin(act_t * PI * 2.0)) * 1.6
		"hop":
			z += sin(clampf(act_t / 0.5, 0.0, 1.0) * PI) * 5.0
	return z

func draw(v):
	if hidden() or not room.visible_at(p, 30.0, room.floor_z(p)):
		return
	var fz: float = room.floor_z(p)
	var order: float = room.char_order(p) if room.has_method("char_order") else p.y + 0.1
	var ang := face
	if kind == "rollo" and moving:
		ang += sin(k * 12.0) * 0.12          # a little wobble as it rolls
	v.put(model, p, ang, g.companions.DRAW_SCALE, Color(0, 0, 0, 1), fz + lift(), order)
	if hover:
		v.add_light(p, fz + 2.0, 28.0, Color(0.3, 1.0, 0.95), 0.7 + 0.2 * sin(k * 3.0))
	else:
		v.add_light(p + Vector2.from_angle(face) * 4.0, fz + 10.0, 18.0, Color(1.0, 0.85, 0.5) if kind == "tink" else Color(0.45, 0.95, 1.0), 0.35)

# ------------------------------------------------------------- emotes

func _draw():
	if emote.is_empty() or hidden():
		return
	emote.t = float(emote.t) + get_process_delta_time()
	var t: float = emote.t
	if t > 1.6:
		emote = {}
		return
	var a := clampf(minf(t * 5.0, (1.6 - t) * 3.0), 0.0, 1.0)
	var sp: Vector2 = room.to_screen(p, room.floor_z(p) + 26.0 + t * 8.0)
	var txt := str(emote.text)
	var col := Color(0.6, 1.0, 0.95, a)
	draw_circle(sp, 13.0, Color(0.02, 0.04, 0.07, 0.75 * a))
	draw_arc(sp, 13.0, 0.0, TAU, 20, Color(0.45, 0.95, 1.0, 0.8 * a), 1.5)
	draw_colored_polygon(PackedVector2Array([sp + Vector2(-4, 11), sp + Vector2(3, 11), sp + Vector2(-6, 19)]), Color(0.02, 0.04, 0.07, 0.75 * a))
	if txt == "heart":
		var c := Color(1.0, 0.45, 0.6, a)
		draw_circle(sp + Vector2(-3, -2), 3.6, c)
		draw_circle(sp + Vector2(3, -2), 3.6, c)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(-6.4, -0.6), sp + Vector2(6.4, -0.6), sp + Vector2(0, 7)]), c)
	elif txt == "note":
		draw_circle(sp + Vector2(-3, 4), 3.0, col)
		draw_line(sp + Vector2(-0.4, 4), sp + Vector2(-0.4, -7), col, 1.6)
		draw_line(sp + Vector2(-0.4, -7), sp + Vector2(5, -4), col, 1.6)
	else:
		var f := ThemeDB.fallback_font
		var fs := 11 if txt.length() > 2 else 15
		draw_string(f, sp + Vector2(-13, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, 26, fs, col)
