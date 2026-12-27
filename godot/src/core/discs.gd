extends RefCounted
## Records (`g.discs`): which there are, which you have found, and which one
## plays at your base. DISCS is the one list of songs with a name in the game:
## anything else that lets you choose a song (a bar's jukebox) reads it too.
##
## A record is a piece of the score (score.gd), heard all the way through and
## never put to rest. You find each at one place: seat() stands it there, leaning
## on a crate, until you take it. The player itself is
## stations/record_player.gd; the sleeves are art/voxel/pipeline/records.py.
##
## State: S.discs (store): {got: [keys found], on: the one playing ("" for the
## base's own music), all: true: one after the other}

const SmallFinds := preload("res://src/art/small_finds.gd")
const T := 24.0
const REACH := 26.0
const STAND := Vector2(26, 14)
## title, by; piece: what of the score it is; loud: how much of a piece in
## three parts plays (score.gd parts(), 0 calm to 3 all of it) or up to which
## of a story piece's; col: its label; at: where it is ("" : yours from the
## start); clue: said of a place that is not on the map for everyone.
const DISCS := {
	"slow": {"title": "Slow Rotation, Side One", "by": "The Night Shift Four", "piece": "lounge", "loud": 0.0, "col": "#c96b5c", "at": ""},
	"ship": {"title": "One Seat, No Cargo", "by": "Wren Halloran", "piece": "you", "loud": 0.6, "col": "#d9883c", "at": ""},
	"green": {"title": "Grass Taller Than Us", "by": "Meadow Choir No. 4", "piece": "land_green", "loud": 0.0, "col": "#5aa04e", "at": "kepler"},
	"river": {"title": "Last Train Over Meridian", "by": "Meridian Late Service", "piece": "city_river", "loud": 0.0, "col": "#3a68c0", "at": "city_terra"},
	"dome": {"title": "Snow on the Dome", "by": "Ilse Varn", "piece": "city_dome", "loud": 0.0, "col": "#e09a4a", "at": "city_boreal"},
	"ice": {"title": "First Light in Ninety Days", "by": "Glacier Drift Strings", "piece": "land_ice", "loud": 0.0, "col": "#8fc8e0", "at": "glacier"},
	"island": {"title": "Harbour Light, Both Ways", "by": "The Breakwater Five", "piece": "city_island", "loud": 0.0, "col": "#c84848", "at": "city_mercato"},
	"spire": {"title": "Six Sides of Lumen", "by": "Facet", "piece": "city_spire", "loud": 0.0, "col": "#8a5ad0", "at": "city_lumen"},
	"glass": {"title": "The Ground Hums Back", "by": "The Tuning Fork Society", "piece": "land_glass", "loud": 0.0, "col": "#48b8b0", "at": "eidolon"},
	"fort": {"title": "Through the Sand Gate", "by": "Caravan Nine", "piece": "city_fort", "loud": 0.0, "col": "#b06a3a", "at": "city_tollgate"},
	"crater": {"title": "Pour Before Dawn", "by": "The Ladle Crew", "piece": "city_crater", "loud": 0.0, "col": "#e07a30", "at": "city_forgeheart"},
	"moon": {"title": "Drinks Below the Pads", "by": "The Pressure Hands", "piece": "city_moon", "loud": 0.0, "col": "#d85a9a", "at": "city_gibbet"},
	"concord": {"title": "Lamps of the Concord", "by": "The Prime Chorale", "piece": "concord", "loud": 0.5, "col": "#c8a04a", "at": "concord_prime"},
	"rust": {"title": "Eleven Hammers Reel", "by": "Old Kesh and the Bilge Band", "piece": "rust", "loud": 1.3, "col": "#a05030", "at": "clan_hold"},
	"oruun": {"title": "What the Water Keeps", "by": "Voices of the Quarter", "piece": "oruun", "loud": 0.5, "col": "#a88ad8", "at": "haven"},
	"roofs": {"title": "One Window Lit", "by": "Sol Amari", "piece": "rooflines", "loud": 0.8, "col": "#4a78c0", "at": "crossroads"},
	"airless": {"title": "Hab Seven at Noon", "by": "Hab Seven", "piece": "land_airless", "loud": 0.0, "col": "#a8a8b0", "at": "farwatch"},
	"outlaw": {"title": "Nobody Came In", "by": "The Ajar Door", "piece": "outlaw", "loud": 1.0, "col": "#b03038", "at": "free_port"},
	"runner": {"title": "Gone Before the Count", "by": "The Redshift Riders", "piece": "runner", "loud": 1.4, "col": "#e0a040", "at": "lair:split", "clue": "At a hideout no honest map shows"},
	"house": {"title": "The House Is Open", "by": "The Perihelion Band", "piece": "house", "loud": 1.0, "col": "#c89a48", "at": "casino", "clue": "By the old machines at the Perihelion"},
}
const FIXED := {"casino": Vector2(28.4, 30.2)}      # just there, in tiles of the plan; anywhere else it finds a corner

var g
var store_key := "discs"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"got": [], "on": "", "all": false}

func st() -> Dictionary:
	return g.stores.section(self)

func has(k: String) -> bool:
	return DISCS.has(k) and (str(DISCS[k].at) == "" or k in st().got)

## Yours, in the order of the list.
func mine() -> Array:
	return DISCS.keys().filter(func(k): return has(k))

## Where one you have not found is.
func clue(k: String) -> String:
	var d: Dictionary = DISCS[k]
	if d.has("clue"):
		return str(d.clue)
	var at := str(d.at)
	if at.begins_with("city_"):
		return "Somewhere in the streets of %s" % str(g.landing.site(at).get("name", "a city"))
	return "Somewhere on the station at %s" % str(g.db.systems[g.db.system_by_key(at)].name)

# ----------------------------------------------------------------- playing

## The key of what is playing, or "".
func on() -> String:
	var k := str(st().on)
	return k if has(k) else ""

func play(k: String):
	if k == "" or has(k):
		st().on = k

## The one after it, round and round.
func next():
	var l := mine()
	st().on = l[(l.find(on()) + 1) % l.size()]

func keep_going(yes: bool):
	st().all = yes

## The row of what you hear where you are: your record player's at your base,
## the jukebox's by a bar (stations/jukebox.gd), or {} (score.gd asks).
func on_air() -> Dictionary:
	var room = g.exchange.node if g.exchange.inside() else null
	if room == null or not "opts" in room:
		return {}
	var k: String = on() if bool(room.opts.get("home", false)) else jukebox().heard() if jukebox() != null else ""
	return DISCS[k] if k != "" else {}

## The one in the station you are in, or null.
func jukebox():
	var room = g.exchange.node if g.exchange.inside() else null
	return room.jukebox if room != null and "jukebox" in room else null

## It has been heard to the end.
func ended():
	if jukebox() != null:
		jukebox().stop()
	elif st().all:
		next()

# ----------------------------------------------------------------- finding

## The one still lying about at a place (a system's key, a site's, lair:NAME), or "".
func lying(place: String) -> String:
	for k in DISCS:
		if str(DISCS[k].at) == place and place != "" and not has(k):
			return k
	return ""

## Stand it there: {key, p}, or {}. near, free and taken as SmallFinds.spot().
func seat(place: String, near: Array, free: Callable, taken: Array = []) -> Dictionary:
	var k := lying(place)
	if k == "" or near.is_empty():
		return {}
	var r := RandomNumberGenerator.new()
	r.seed = hash([place, "record"])
	var p: Vector2 = SmallFinds.spot(r, near, free, taken)
	return {} if p == Vector2.INF else {"key": k, "p": p}

static func solid(a: Dictionary) -> Rect2:
	return Rect2((a.p as Vector2) - STAND * 0.5, STAND)

static func close_to(a: Dictionary, p: Vector2) -> bool:
	return not a.is_empty() and not a.get("gone", false) and p.distance_to((a.p as Vector2) + Vector2(0, 14)) < REACH

func take(a: Dictionary):
	var k := str(a.key)
	a.gone = true
	if not has(k):
		st().got.append(k)
	g.audio.play("purchase", Vector2.ZERO, -4.0)
	g.notify("Record found: %s, by %s. Play it at your base" % [DISCS[k].title, DISCS[k].by], Color("#ffd9a0"))

## Its crate stays when it is gone.
static func draw(v, a: Dictionary, lift: float, t: float):
	if a.is_empty():
		return
	var p: Vector2 = a.p
	v.put("vx_rec_crate", p, 0.0, 1.0, Color(0, 0, 0, 1), lift, p.y)
	if not a.get("gone", false):
		v.put("vx_rec_" + str(a.key), p + Vector2(2, 8), 0.0, 0.46, Color(0, 0, 0, 1), lift, p.y + 0.4)
		v.add_light(p + Vector2(0, 14), lift + 14.0, 52.0, Color(1.0, 0.86, 0.62), 0.6 + 0.12 * sin(t * 2.0))
