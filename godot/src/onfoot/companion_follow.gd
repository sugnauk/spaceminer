extends Control
## Your active companion bot on foot (v0.24): follows you around a walkable
## room (the hangar and your ship's interior, the high street) and idles
## with little personality animations: a bob, a spin, looking around, a cheer,
## and a sign held up now and then. Its poses come from art/machines.gd. The data lives in
## companions.gd; this node only moves and draws the follower.
##
## The room needs: player {p, face, moving}, blocked(p, r), floor_z(p),
## to_screen(p, h) and visible_at(p, r, h); char_order(p) when it has one.
## The room calls draw(v) from its voxel draw function. Room space: world
## units, +x east, +y south.

const SPEED := 118.0
const NEAR := 10.0               # close enough to the spot behind you
const SNAP := 150.0              # this far away (or stuck): pop over to you
const Machines := preload("res://src/art/machines.gd")
## Signs it holds up (vx_emote_<name>).
const EMOTES := {
	"tink": ["zap", "bang", "ask", "note"],
	"rollo": ["beep", "star", "heart", "bang"],
	"glim": ["note", "heart", "star", "beep"],
	"glimmer": ["note", "heart", "star"],
	"sprig": ["heart", "star", "note"],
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
var gone := 0.0                  # how far it has walked: its legs and ball keep step with it
var stuck := 0.0
var errand := Vector2.INF        # a repair it is at, instead of your heels
var idle_t := 2.0                # seconds to the next idle act
var act := ""                    # "", "bob", "spin", "look", "hop", "cheer"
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
	if not emote.is_empty():
		emote.t = float(emote.t) + dt
		if float(emote.t) > EMOTE_T:
			emote = {}

## Mending your ship (companions.gd mender()): where, or INF.
func _errand() -> Vector2:
	var cm = g.get("companions")
	if room.get("repair") == null or room.get("aboard") != true or cm == null or cm.fixing_k == "" or int(cm.mender().get("id", -1)) != int(bot.id):
		return Vector2.INF
	return g.damage.spot_pos(room.ship, cm.fixing_k)

func step(dt: float):
	k += dt
	var pp: Vector2 = room.player.p
	var fw := Vector2.from_angle(float(room.player.face))
	var want: Vector2 = pp - fw * 20.0 + fw.orthogonal() * 10.0
	if room.blocked(want, 4.0):
		want = pp - fw * 16.0
	errand = _errand()
	if errand != Vector2.INF:
		want = errand + Vector2(0, 12)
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
		gone += np.distance_to(p)
		p = np
		face = lerp_angle(face, v.angle(), minf(1.0, dt * 10.0))
		if (p.distance_to(pp) > SNAP and errand == Vector2.INF) or stuck > 1.2 or absf(room.floor_z(p) - room.floor_z(pp)) > 30.0:
			stuck = 0.0
			if errand != Vector2.INF:
				p = want                       # it knows a way through the ducts
				return
			place_near()
			say("bang")
		idle_t = maxf(idle_t, 1.0)
		return
	stuck = 0.0
	if errand != Vector2.INF:
		face = lerp_angle(face, (errand - p).angle(), minf(1.0, dt * 8.0))
		act = ""
		return
	# idle: face you, and now and then do something
	var look_at := (pp - p).angle()
	if act == "":
		face = lerp_angle(face, look_at, minf(1.0, dt * 4.0))
		idle_t -= dt
		if idle_t <= 0.0:
			idle_t = rng.randf_range(2.5, 6.0)
			var acts := ["bob", "look", "cheer", "spin", "hop", "beep"]
			if kind == "rollo":
				acts = ["spin", "look", "cheer", "hop", "beep"]
			elif kind in ["glim", "glimmer"]:
				acts = ["bob", "look", "cheer", "spin", "beep"]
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
				if act_t >= 1.6:
					act = ""
			_:
				if act_t >= 1.0:
					act = ""

const EMOTE_T := 1.6             # s a sign stays up

func say(text: String):
	emote = {"text": text, "t": 0.0}

## Height off the floor: hovering, bobbing or hopping.
func lift() -> float:
	var z := 0.0
	if hover:
		z += 5.0 + sin(k * 2.2) * 1.2
	if moving and not hover:
		z += absf(sin(gone * 0.42)) * (0.0 if kind == "rollo" else 0.7)
	match act:
		"bob":
			z += absf(sin(act_t * PI * 2.0)) * 1.6
		"hop":
			z += sin(clampf(act_t / 0.5, 0.0, 1.0) * PI) * 5.0
		"cheer":
			z += absf(sin(act_t * PI * 3.0)) * 2.2
	return z

func draw(v):
	if hidden() or not room.visible_at(p, 30.0, room.floor_z(p)):
		return
	var fz: float = room.floor_z(p)
	var order: float = room.char_order(p) if room.has_method("char_order") else p.y + 0.1
	var pose := "walk" if moving else "work" if errand != Vector2.INF else ("cheer" if act == "cheer" or act == "hop" else ("look" if act == "look" else ""))
	v.put(Machines.bot_pose(model, pose, act_t if act != "" else k, gone), p, face, float(g.companions.KINDS.get(kind, {}).get("scale", g.companions.DRAW_SCALE)), Color(0, 0, 0, 1), fz + lift(), order)
	if hover:
		v.add_light(p, fz + 2.0, 28.0 if kind == "glim" else 60.0, Color(0.3, 1.0, 0.95) if kind == "glim" else Color(1.0, 0.8, 0.5), 0.7 + 0.2 * sin(k * 3.0))
	else:
		v.add_light(p + Vector2.from_angle(face) * 4.0, fz + 10.0, 18.0, Color(1.0, 0.85, 0.5) if kind == "tink" else Color(0.7, 1.0, 0.5) if kind == "sprig" else Color(0.45, 0.95, 1.0), 0.35)
	_draw_emote(v, fz + lift(), order)

## The sign over its head: pops up, turns a little, sinks away.
func _draw_emote(v, z: float, order: float):
	if emote.is_empty():
		return
	var t: float = emote.t
	var sc := minf(1.0, t * 7.0) * (1.0 + 0.35 * maxf(0.0, 1.0 - absf(t - 0.16) * 9.0)) * clampf((EMOTE_T - t) * 6.0, 0.0, 1.0)
	if sc > 0.02:
		v.put("vx_emote_" + str(emote.text), p, sin(t * 5.0) * 0.3, 0.72 * sc, Color(0, 0, 0, 1), z + 19.0 + minf(t * 10.0, 5.0), order + 0.2)
