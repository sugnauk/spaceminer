extends RefCounted
## Your racing drone (`g.racing`): its body, rotors, battery, paint and lights, what you
## have won and your best times. Most of it is there from the start; the rest is only won
## by racing (PRIZES: one for the first win in each class of a course). Nothing is sold.
##
## State: S.racing (store): {body, rotor, pack, paint, light: what is on, won: [keys], best: {"<course>": s},
## wins: {"<course>/<class>": n}, raced: n}

const Courses := preload("res://src/arcade/race_courses.gd")
## top speed, turn: how tight, grip: how little it slides, pull: how quickly it is up to speed, tank: how long its boost lasts.
const BODY := {
	"needle": {"name": "Needle", "text": "Fast on the straights, wide in the turns.", "do": {"top": 1.05, "turn": 0.94, "grip": 0.92}},
	"ray": {"name": "Ray", "text": "Holds its line and turns tight.", "do": {"top": 0.98, "turn": 1.1, "grip": 1.2}},
	"wasp": {"name": "Wasp", "text": "Quick off the mark, with a big tank.", "do": {"top": 1.0, "pull": 1.25, "tank": 1.2}}}
const ROTOR := {
	"three": {"name": "Three blades", "text": "A bit of everything.", "do": {}},
	"broad": {"name": "Broad blades", "text": "More grip, less speed.", "do": {"grip": 1.25, "turn": 1.05, "top": 0.98}},
	"twin": {"name": "Twin blades", "text": "More speed, less grip.", "do": {"top": 1.04, "grip": 0.85}},
	"five": {"name": "Five blades", "text": "Bites hard: grip and pull.", "do": {"grip": 1.2, "pull": 1.25}}}
const PACK := {
	"plain": {"name": "Plain cell", "text": "The one it came with.", "do": {}},
	"long": {"name": "Long cell", "text": "Boost lasts longer, slower to get going.", "do": {"tank": 1.4, "pull": 0.88}},
	"quick": {"name": "Quick cell", "text": "Up to speed at once, a short boost.", "do": {"pull": 1.35, "tank": 0.85}},
	"twin": {"name": "Twin cell", "text": "Heavy, and worth it: boost and speed.", "do": {"tank": 1.35, "top": 1.02, "turn": 0.95}}}
const PAINT := {
	"orange": {"name": "Signal orange", "col": "#e0631c"}, "teal": {"name": "Harbour teal", "col": "#1fa7a0"}, "yellow": {"name": "Hazard yellow", "col": "#d8c13a"},
	"red": {"name": "Brick red", "col": "#b2352c"}, "blue": {"name": "Deep blue", "col": "#2c56b8"}, "black": {"name": "Soot", "col": "#2a2c33"},
	"rose": {"name": "Neon rose", "col": "#e0408a"}, "violet": {"name": "Night violet", "col": "#6a3fd0"}, "gold": {"name": "Winner's gold", "col": "#d9a02e"}}
const LIGHT := {
	"cyan": {"name": "Cyan", "col": "#38d8ff"}, "amber": {"name": "Amber", "col": "#ffb23a"}, "white": {"name": "White", "col": "#e8f4ff"},
	"pink": {"name": "Pink", "col": "#ff4fae"}, "green": {"name": "Acid green", "col": "#7dff4a"}, "ember": {"name": "Ember", "col": "#ff5a2a"}}
const SETS := {"body": BODY, "rotor": ROTOR, "pack": PACK, "paint": PAINT, "light": LIGHT}
const NAMES := {"body": "Body", "rotor": "Rotors", "pack": "Battery", "paint": "Paint", "light": "Lights"}
const SHOWS := {"top": "Speed", "turn": "Turning", "grip": "Grip", "pull": "Pull", "tank": "Boost"}
const CLASSES := ["easy", "quick", "ace"]
const CLASS := {
	"easy": {"name": "Easy", "skill": [0.12, 0.28, 0.42], "pay": 0.35},
	"quick": {"name": "Quick", "skill": [0.4, 0.55, 0.7], "pay": 0.6},
	"ace": {"name": "Ace", "skill": [0.7, 0.86, 1.0], "pay": 1.0}}
## What the first win of a class gives, only there.
const PRIZES := {
	"river/easy": "rotor:twin", "river/quick": "paint:rose", "river/ace": "pack:twin",
	"hangar/easy": "pack:quick", "hangar/quick": "light:green", "hangar/ace": "rotor:five"}
const EXTRA := {"river/quick": "light:pink", "river/ace": "paint:gold", "hangar/quick": "paint:violet", "hangar/ace": "light:ember"}
const PAY := 400.0               # for a win in the top class, before rank; a few minutes' pay it is not
const SHARE := [1.0, 0.5, 0.25, 0.0]
## Who races where: {name, wear, body, rotor, paint, light}
const LOCALS := {
	"river": [{"name": "Odile", "wear": "racer", "seed": 41, "body": "needle", "rotor": "three", "paint": "red", "light": "amber"},
		{"name": "Bram", "wear": "jacket", "seed": 77, "body": "wasp", "rotor": "broad", "paint": "blue", "light": "white"},
		{"name": "Keiko", "wear": "bomber", "seed": 12, "body": "ray", "rotor": "three", "paint": "yellow", "light": "cyan"}],
	"hangar": [{"name": "Rudd", "wear": "engineer", "seed": 23, "body": "wasp", "rotor": "three", "paint": "yellow", "light": "amber"},
		{"name": "Ilse", "wear": "pilot", "seed": 58, "body": "ray", "rotor": "broad", "paint": "teal", "light": "cyan"},
		{"name": "Marek", "wear": "dockhand", "seed": 91, "body": "needle", "rotor": "three", "paint": "black", "light": "white"}]}

var g
var store_key := "racing"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"body": "needle", "rotor": "three", "pack": "plain", "paint": "orange", "light": "cyan", "won": [], "best": {}, "wins": {}, "raced": 0}

func st() -> Dictionary:
	return g.stores.section(self)

static func prize_of(item: String) -> String:
	for l in [PRIZES, EXTRA]:
		for k in l:
			if l[k] == item:
				return k
	return ""

func has(part: String, key: String) -> bool:
	return prize_of(part + ":" + key) == "" or st().won.has(part + ":" + key)

## Put something on. Returns whether you have it.
func fit(part: String, key: String) -> bool:
	if not SETS.has(part) or not SETS[part].has(key) or not has(part, key):
		return false
	st()[part] = key
	return true

static func title(item: String) -> String:
	var q := item.split(":")
	return str(SETS[q[0]][q[1]].name)

## What a drone of these parts can do, 1.0 being plain.
static func numbers(d: Dictionary) -> Dictionary:
	var out := {"top": 1.0, "turn": 1.0, "grip": 1.0, "pull": 1.0, "tank": 1.0}
	for part in ["body", "rotor", "pack"]:
		var row: Dictionary = SETS[part].get(str(d.get(part, "")), {"do": {}}).do
		for k in row:
			out[k] *= float(row[k])
	return out

func mine() -> Dictionary:
	var s := st()
	return {"name": "You", "body": s.body, "rotor": s.rotor, "pack": s.pack, "paint": s.paint, "light": s.light}

## The first class is open, each next one once you have won the one before it there.
func open(course: String, cls: String) -> bool:
	var i := CLASSES.find(cls)
	return i == 0 or int(st().wins.get("%s/%s" % [course, CLASSES[i - 1]], 0)) > 0

func pay(cls: String, rank: int) -> int:
	return int(g.pay.grown(PAY * float(CLASS[cls].pay) * float(SHARE[clampi(rank - 1, 0, 3)])))

## A race of yours is over. secs under 0: you never got home. Returns {pay, items: [won now], best: a new one, was}.
func done(course: String, cls: String, rank: int, secs: float) -> Dictionary:
	var s := st()
	s.raced = int(s.raced) + 1
	var out := {"pay": 0, "items": [], "best": false, "was": float(s.best.get(course, 0.0))}
	if secs < 0.0:
		return out
	out.pay = pay(cls, rank)
	g.S.credits = float(g.S.credits) + out.pay
	if out.was <= 0.0 or secs < out.was:
		s.best[course] = secs
		out.best = true
	if rank == 1:
		var k := "%s/%s" % [course, cls]
		s.wins[k] = int(s.wins.get(k, 0)) + 1
		for l in [PRIZES, EXTRA]:
			if l.has(k) and not s.won.has(l[k]):
				s.won.append(l[k])
				out.items.append(l[k])
	return out

static func clock(secs: float) -> String:
	return "%d:%05.2f" % [int(secs / 60.0), fmod(secs, 60.0)]
