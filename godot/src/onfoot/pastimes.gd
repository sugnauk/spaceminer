extends RefCounted
## What people do with their time, as little scenes that stand about a place:
## somebody plays a lute for whoever stops, two play cards on a folding table,
## a painter works at an easel, friends take each other's picture, some do slow
## exercises in the morning, and a floor hatch is open for repairs. Presentation
## only: the people in them are nobody's crowd (never hired, robbed, asked or
## hurt), nothing is saved, and they have their own dice.
##
## This file is the scenes; where they are is the place's own business:
## planets/street_play.gd (cities, with the children, and outposts) and
## stations/station_pastimes.gd add() them and answer `lift`, `order`, `seen`,
## `hour`. Things: art/voxel/pipeline/pastimes.py (vx_pt_*); the poses are
## PASTIMES in folk.py, made for the clothes in CAST alone.

const Folk := preload("res://src/onfoot/folk.gd")
const Routines := preload("res://src/stations/routines.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
## kind -> hours it is on, the clear ground it wants, whether its things are in
## the way (those stand there day and night, so its hours must be all of them).
const KINDS := {
	"music": [10.0, 23.5, Vector2(120, 78), false], "cards": [0.0, 24.0, Vector2(80, 62), true], "paint": [8.0, 19.0, Vector2(70, 66), false],
	"photo": [8.0, 22.0, Vector2(104, 44), false], "ease": [6.0, 11.0, Vector2(96, 78), false], "fix": [0.0, 24.0, Vector2(96, 62), true]}
## Who has the clothes for it (folk.py PASTIMES).
const CAST := {"strum": ["hoodie", "poncho"], "clap": ["hoodie", "flannel", "jacket", "racer"], "ease": ["racer", "bomber"], "photo": ["jacket", "bomber"], "pose": ["hoodie", "flannel", "jacket", "racer"],
	"brush": ["poncho", "coat"], "cards": ["flannel", "hoodie", "jacket", "bomber", "coat", "overalls"]}
const SONG := 24.0               # s of playing, and then of clapping
const THANKS := 4.5
const EASE := ["ease0", "ease1", "ease2", "ease1"]
const BREATH := 2.6              # s a pose
const HEAR := 210.0

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var list: Array = []             # {kind, p, on, cast: [person], k (its own clock's start)}
var mix := {}                    # whose people live here (neighbours.gd)
var tick := 0.0
var things := {}                 # models asked for, for the tests

func _init(scene):
	s = scene
	g = s.g

# ------------------------------------------------------ what a place answers

func lift(_p: Vector2) -> float:
	return 0.0

func order(p: Vector2) -> float:
	return p.y + 0.1

func seen(_e: Dictionary, _r: float) -> bool:
	return true

func hour() -> float:
	return g.routines.hour()

# -------------------------------------------------------------- who there is

func _who(part: String, seed_: int) -> Dictionary:
	var l: Array = CAST[part]
	return Folk.make(l[posmod(seed_, l.size())], seed_)

func _person(e: Dictionary, folk: Dictionary, o: Vector2, face: float, part: String) -> Dictionary:
	var n := {"folk": folk, "p": e.p + o, "face": face, "part": part, "walk": 0.0, "moving": false, "arms": "", "legs": "", "z": 0.0, "dip": 0.0, "turn": 0.0}
	e.cast.append(n)
	return n

func add(kind: String, p: Vector2) -> Dictionary:
	var e := {"kind": kind, "p": p, "on": true, "cast": [], "k": rng.randf() * 60.0}
	var q := rng.randi() % 100000
	match kind:
		"music":
			_person(e, _who("strum", q), Vector2(0, -14), PI * 0.5, "strum")
			var at := [Vector2(-42, 2), Vector2(44, -2), Vector2(-33, 25), Vector2(36, 24), Vector2(-56, 18)]
			for i in range(3 + rng.randi() % 3):
				var claps := i % 2 == 0
				_person(e, _who("clap", q + i * 7 + 1) if claps else Neighbours.make(mix, "town", q + i), at[i], (Vector2(0, -14) - at[i]).angle(), "clap" if claps else "hear")
		"cards":
			for i in range(2):
				_person(e, _who("cards", q + i * 5), Vector2(-17 + 34 * i, 1), 0.0 if i == 0 else PI, "cards")
			if rng.randf() < 0.7:
				_person(e, Neighbours.make(mix, "town", q + 3), Vector2(rng.randf_range(-8, 8), -24), PI * 0.5, "watch")
		"paint":
			_person(e, _who("brush", q), Vector2(17, 13), Vector2(-17, -13).angle(), "brush")
		"photo":
			_person(e, _who("photo", q), Vector2(-36, 4), 0.0, "photo")
			for i in range(2 + rng.randi() % 2):
				_person(e, _who("pose", q + i * 3 + 1), [Vector2(26, -2), Vector2(38, 9), Vector2(40, -11)][i], PI, "pose")
		"ease":
			for i in range(3 + rng.randi() % 2):
				_person(e, _who("ease", q + i * 5), [Vector2(-22, -14), Vector2(22, -14), Vector2(-22, 20), Vector2(22, 20)][i], PI * 0.5, "ease")
		"fix":
			_person(e, Folk.make("engineer", q), Vector2(-25, 6), 0.0, "fix")
			_person(e, Folk.make("dockhand" if q % 2 else "engineer", q + 9), Vector2(31, 12), PI, "hold")
	e.on = open_at(kind)
	list.append(e)
	return e

func open_at(kind: String) -> bool:
	return KINDS[kind][1] - KINDS[kind][0] >= 24.0 or Routines.within(hour(), KINDS[kind][0], KINDS[kind][1])

## What of a scene stands in the way.
static func solids(e: Dictionary) -> Array:
	match str(e.kind):
		"cards":
			return [Rect2(e.p - Vector2(24, 9), Vector2(48, 18))]
		"fix":
			return [Rect2(e.p - Vector2(16, 14), Vector2(34, 24))]
	return []

## Everyone where the hour has them, at once.
func settle():
	for e in list:
		e.on = open_at(str(e.kind))

# ------------------------------------------------------------------- moving

func step(dt: float):
	if dt <= 0.0:
		return
	tick -= dt
	if tick <= 0.0:                  # nobody comes or goes while you look
		tick = 0.5
		for e in list:
			var on := open_at(str(e.kind))
			if on != bool(e.on) and not seen(e, 90.0):
				e.on = on
	for e in list:
		if bool(e.on) and seen(e, 60.0):
			_play(e, float(s.t) + float(e.k), dt)

## Is the song over, and people clap?
static func thanks(t: float) -> bool:
	return fposmod(t, SONG + THANKS) > SONG

func _play(e: Dictionary, t: float, _dt: float):
	if str(e.kind) == "music":
		var d := (s.player.p as Vector2).distance_to(e.p)
		if d < HEAR and not thanks(t) and g.get("audio") != null:
			g.audio.band = maxf(float(g.audio.band), 1.0 - d / HEAR)
	for n in e.cast:
		var who: Dictionary = n.folk
		var glance := Folk.glance(who, t) * 0.5
		var tt := t + float(who.seed % 97) * 0.21
		n.legs = ""
		n.dip = 0.0
		n.turn = 0.0
		n.z = 0.0
		match str(n.part):
			"strum":
				n.arms = "strum%d" % (int(t * 3.4) % 2)
				n.dip = 0.5 + 0.5 * sin(t * 3.4 * PI)
				n.turn = glance
				if thanks(t):            # a bow
					n.arms = "strum0"
					n.dip = 2.0 * sin(clampf(fposmod(t, SONG + THANKS) - SONG, 0.0, 1.6) / 1.6 * PI)
			"clap", "hear":
				if thanks(t) and str(n.part) == "clap":
					n.arms = "clap%d" % (int(tt * 7.0) % 2) if who.seed % 4 else ("cheer" if fmod(tt, 0.6) < 0.4 else "hup")
				else:
					n.arms = Folk.doing(who, "watch", t)
					n.dip = 0.5 * absf(sin(t * 1.7 * PI)) if who.seed % 3 else 0.0       # nods along
			"cards":
				var mine: bool = (int(t / 4.2) + int(n.face > 1.0)) % 2 == 0
				n.legs = "sit"
				n.arms = "cards1" if mine and fmod(t, 4.2) > 2.9 else "cards0"
				n.dip = 0.8
				n.turn = glance * 0.4 if not mine else 0.0
			"watch":
				n.arms = Folk.doing(who, "watch", t)
				n.dip = 0.9
				n.turn = 0.5 * sin(t * 0.7)
			"brush":
				var looks := fmod(tt, 9.0) > 6.4       # steps back to see it
				n.arms = "brush0" if looks else "brush%d" % (int(tt * 1.9) % 2)
				n.turn = 0.5 if looks else 0.0
			"photo":
				n.arms = "photo"
			"pose":
				var beat := fmod(t, 7.0)
				n.arms = ["cheer", "hup", "", "hup"][who.seed % 4] if beat > 3.2 and beat < 6.0 else Folk.doing(who, "idle", t)
				n.turn = Folk.toward(n.p, n.face, e.cast[0].p) if beat > 3.2 else glance
			"ease":
				var b := t / BREATH
				n.arms = EASE[int(b) % 4]
				n.z = -0.6 * absf(sin(b * PI))
			"fix":
				n.legs = "kneel"
				n.arms = "work%d" % (int(tt * 3.0) % 2) if fmod(tt, 11.0) < 8.0 else ""
				n.dip = 0.8
			"hold":
				n.arms = "slate%d" % (int(tt * 2.2) % 2) if fmod(tt, 13.0) < 7.0 else ("point" if fmod(tt, 13.0) < 9.0 else "hips")
				if who.job == "dockhand" and n.arms == "point":
					n.arms = "fold"
		if str(n.part) in ["hear", "clap", "watch"] and (n.p as Vector2).distance_to(s.player.p) < 40.0:
			n.turn = Folk.toward(n.p, float(n.face), s.player.p) * 0.7

# ------------------------------------------------------------------ drawing

func thing(v, nm: String, p: Vector2, face := 0.0, z := 0.0, o := 0.0):
	things[nm] = true
	v.put("vx_pt_" + nm, p, face, 1.0, Color(0, 0, 0, 1), lift(p) + z, order(p) + o)

func person(v, n: Dictionary):
	Folk.draw(v, n.folk, n.p, float(n.face), lift(n.p) + float(n.z), order(n.p), float(n.walk), bool(n.moving), str(n.arms), str(n.legs), float(n.turn), 0.0, float(n.dip))

func draw(v):
	for e in list:
		if not bool(e.on) or not seen(e, 70.0):
			continue
		_things(v, e, float(s.t) + float(e.k))
		for n in e.cast:
			person(v, n)

func _things(v, e: Dictionary, t: float):
	var p: Vector2 = e.p
	match str(e.kind):
		"music":
			thing(v, "case", p + Vector2(0, 12))
		"cards":
			thing(v, "stool", p + Vector2(-19, 0), 0.0, 0.0, -0.3)
			thing(v, "stool", p + Vector2(19, 0), 0.0, 0.0, -0.3)
			thing(v, "table", p)
		"paint":
			# a new picture every few minutes
			thing(v, "easel_%d" % (int(t / 70.0) % 4), p, Vector2(17, 13).angle())
		"photo":
			if fmod(t, 7.0) > 5.4 and fmod(t, 7.0) < 5.52:
				v.add_light(e.cast[0].p + Vector2(10, 0), lift(p) + 24.0, 90.0, Color(1.0, 1.0, 1.0), 1.6)
		"fix":
			thing(v, "hatch", p)
			thing(v, "tools", p + Vector2(-24, 21), 0.3)
			v.add_light(p + Vector2(8, 4), lift(p) + 9.0, 46.0, Color(1.0, 0.93, 0.8), 0.7)
			if str(e.cast[0].arms) != "" and fmod(t, 3.7) < 1.1 and int(t * 23.0) % 3:         # sparks
				v.add_light(p + Vector2(-8, 4), lift(p) + 4.0, 40.0, Color(0.6, 0.85, 1.0), 1.5)

## blob(point, radius) lays one shadow.
func shade(blob: Callable):
	for e in list:
		if bool(e.on) and seen(e, 40.0):
			for n in e.cast:
				blob.call(n.p, 11.0)
			if str(e.kind) == "cards":
				blob.call(e.p, 13.0)
