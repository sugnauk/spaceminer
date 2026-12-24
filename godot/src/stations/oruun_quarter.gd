extends RefCounted
## The Oruun Quarter: a fifth deck on top of a human station where Oruun
## families live (exchange.gd builds it as one more floor, reached by the
## same lift; docs/SYSTEMS.md "The Oruun"). A street of homes runs along the
## mezzanine, with the Envoy's House (kith_desk.gd: their work and gifts), the
## Thessil envoy's glasshouse (the same desk for the other people here) and the
## Listening Room open among them. Below are the Low Kitchen (three dishes), the court
## of the Great Chime, the workshop with the technology the Oruun share, and
## a garden along a stream.
##
## Nothing the Oruun build is for sale here: the workshop shows it and says
## so. Models: art/voxel/pipeline/oruun.py (vx_or_*); the hall's own walls,
## floors and railings in the "oruun" look (interior.py, depth.py).

const Cast := preload("res://src/onfoot/cast.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const Vary := preload("res://src/art/vx_vary.gd")

## Systems whose capital station has a quarter.
const SYSTEMS := ["crossroads"]
const ID := "quarter"
const KIT := "oruun"
const FLOOR := {"id": ID, "name": "ORUUN QUARTER", "lv": 5, "w": 48, "stairs": [12, 27, 42], "crowd": 34, "sub": "Homes · kitchen · workshop · envoys", "isles": [], "bays": []}
const AISLES := [4.5, 11.0, 21.0, 35.0, 45.5]
const SHARE := 0.52             # Oruun in the quarter's crowd: the door is open to everyone
const GREEN := 0.35             # and Thessil among the rest
const STREAM_ROW := 29
const STREAM := [9, 46]         # its first column, and one past its last
## The light in here (exchange.gd light_floor).
const LOOK := {"bg": "#08050e", "amb": "#5c4a6e", "lamp": "#ffcf8c", "lamp_k": 1.1, "pool": "#ffb45a38", "hall": "#8562bb"}
const LILAC := Color("#a583d6")       # its colour on the area map

## Places in the quarter: a display's zone here is minus its number. r:
## floor-local tiles, also drawn on the area map.
const PLACES := {
	"kitchen": {"zone": -2, "name": "The Low Kitchen", "sub": "Oruun dishes, eat in or take away", "r": [12.0, 14.0, 8.0, 5.0], "entry": [16.0, 19.4]},
	"workshop": {"zone": -3, "name": "Resonance Workshop", "sub": "What the Oruun build, on show", "r": [36.0, 14.0, 8.0, 7.0], "entry": [40.0, 22.0]},
	"envoy": {"zone": -4, "name": "Envoy's House", "sub": "Work for the Oruun, and what they give friends", "r": [14.0, 0.0, 6.0, 4.0], "entry": [17.0, 4.6]},
	"glasshouse": {"zone": -9, "name": "The Glasshouse", "sub": "Work for the Thessil, and what they give friends", "r": [20.4, 0.0, 6.2, 4.0], "entry": [23.5, 4.6]},
	"listening": {"zone": -5, "name": "Listening Room", "sub": "Stories of the Oruun", "r": [34.0, 0.0, 7.0, 4.0], "entry": [37.5, 4.6]},
	"chime": {"zone": -7, "name": "The Great Chime", "sub": "The court and its pool", "r": [22.0, 14.0, 12.0, 11.0], "entry": [28.0, 24.4]},
}
const WELCOME := -6
const HOME := -8

## Things you can listen to or look at (shop_items.gd kind "oruun").
const TALK := {
	"welcome": {"name": "Warden Isha", "verb": "Listen", "lines": [
		"Welcome to the quarter, friend. Four hundred of us live on this deck. Your ears will be fine. We tuned the Chime down for human guests.",
		"I carry no weapon. If someone starts trouble I hum at them until their teeth ache. It has always been enough.",
		"The Swarm took our home worlds. The Concord opened its docks to us, and the lane wardens here gave us this deck. We remember who made room."]},
	"envoy": {"name": "Envoy Solune", "verb": "Listen", "lines": [
		"We hold no territory and want none. We ask for a deck, a dock and honest neighbours, and we pay for them with what we know.",
		"The work on my desk is ours, and we ask it of nobody we would not eat with. Bring one delivery home whole and you are a guest here. We hear most things."]},
	"imbry": {"name": "Envoy Imbry", "verb": "Listen", "lines": [
		"The Oruun gave us this corner because it gets the most lamp. We gave them tomatoes. I think we did better out of it.",
		"I was a healer for forty years before anyone asked me to be an envoy. It's the same work. You sit, you listen, and you find out where it hurts.",
		"Our world was all forest, once. The Vharr left the stones. So we're starting again with stones."]},
	"story": {"name": "Singer Auren", "verb": "Listen", "lines": [
		"Sit, sit. We do not write our history down. We sing it, and every singer adds one note of their own.",
		"An Oruun ship has no engine room. It has a choir. Forty voices hold one chord and the hull moves with it. Yes, we get sore throats.",
		"When the Vharr came we could have made weapons of sound. The old singers refused. So we left singing, all of us, on nine ships. Five arrived.",
		"The Rustbanner Clans call us the Hummers. They think it is an insult. We have made it into quite a good song."]},
	"glimmer": {"name": "Glimmer", "verb": "Look", "model": "vx_or_glimmer", "lines": [
		"A small companion that floats beside its owner and hums when something valuable, or something dangerous, is close by. Oruun children get one at birth. It is not for sale: the Oruun give one to a guest who has done them a kindness."],
		"yours": "Yours has a brother. This one leans out of its glass whenever yours goes by, and the two of them hum at each other until somebody separates them."},
	"cutter": {"name": "Resonance cutter", "verb": "Look", "model": "vx_or_cutter", "lines": [
		"It finds the note a rock breaks at and holds it, so ore falls out whole. The makers will not sell one. They lend tools to friends, and the Envoy keeps the list of friends."],
		"yours": "The same as the one on your belt. The makers would like you to know that yours is slightly better, and that they argued about it."},
	"chorus": {"name": "Chorus projector", "verb": "Look", "model": "vx_or_chorus", "lines": [
		"Five of these singing together make a shield out of standing waves. It covers everyone nearby, not only the one who carries it. The Oruun share it with friends and never with armies."],
		"yours": "The first one, with a dent where somebody dropped a spanner on it. It holds the same note as the one on your ship. Stand close and you can feel both."},
	# after the sixth ship (tools/content_act3.py), by how it ended
	"marune_trade": {"name": "Marune", "verb": "Listen", "lines": [
		"I slept. Nine hours! Nobody asked me the way to anywhere.",
		"The Swarm has its lamp. It'll see everything now. I try not to lie awake over that. I'm out of practice at lying awake.",
		"You said forty, and it was forty. I counted us out of the door myself, twice."]},
	"marune_all": {"name": "Marune", "verb": "Listen", "lines": [
		"I can see it from my window. I had them turn my chair round.",
		"All those years they had us sing the way. And it was only ever a lamp somebody had locked in a cupboard.",
		"The admiral wrote to me. A long letter, on paper. I'm still deciding what to say back."]},
	"ilu_trade": {"name": "Ilu", "verb": "Listen", "lines": [
		"She talks in her sleep. Headings, mostly.",
		"My brother flies patrol out by Keth. They see the Swarm coming less often now, and the Swarm sees him first. So. I'm glad she's home. Both things."]},
	"ilu_all": {"name": "Ilu", "verb": "Listen", "lines": [
		"She waves at it. Every night, before bed. I've started doing it too.",
		"A Vharr ship came past the station yesterday and flashed its lights. We all just stood there. Then somebody flashed back."]},
	"marune_home": {"name": "Marune", "verb": "Listen", "lines": [
		"They gave me a room with a door. I open it and close it. You would be surprised how long that stays interesting.",
		"She is on the ring dock, all lit up. The children are allowed to touch her. She is humming at them. We none of us taught her that.",
		"All those years I held one note. Do you know what I want to sing now? Anything else. Anything at all."]},
	"marune_lure": {"name": "Marune", "verb": "Listen", "lines": [
		"I still hear where her voice should be. It is like a stair that is not there. One learns to step over it.",
		"The young ones ask what was in her walls. So we are singing it to them, all forty of us, before we forget. We have got as far as the kitchens.",
		"You did what we asked you to choose, child. Do not carry it for us. We have carried heavier."]},
	"ilu_home": {"name": "Ilu", "verb": "Listen", "lines": [
		"That's my grandmother. She says I'm flat. She said it in front of EVERYONE.",
		"She heard me, you know. On the recording. She said it was the first new thing she had heard since my mother was small."]},
	"ilu_lure": {"name": "Ilu", "verb": "Listen", "lines": [
		"Grandmother walked the whole way out holding your sleeve. She says you walk too fast.",
		"I ring the Chime for the ship every night. Nobody told me to. Now other people come as well."]},
	"marune_ship": {"name": "Marune", "verb": "Listen", "lines": [
		"She is on the ring dock with every lamp lit. The dockmaster sent me a bill for the lamps. I framed it.",
		"There is a hollow in the wheel where a hand went. Mine fits it. I did not expect that. I had to sit down for a while.",
		"I think about the woman with the wall of names. We could hear some of them, you know, if she let us listen. Perhaps in a few years she will."]},
	"ilu_ship": {"name": "Ilu", "verb": "Listen", "lines": [
		"I'm allowed to steer. In the dock. With the engines off. It still counts.",
		"The Clan traders don't talk to me any more. One of them used to save me the good oranges."]},
	"marune_moot": {"name": "Marune", "verb": "Listen", "lines": [
		"She goes out on the first of the month with a Clan crew and nine of ours. They cut the engine and everybody is quiet. Clan people! Quiet!",
		"We found the Tin Kettle. Six aboard, and all of them furious about the food. Ada Kell took a chisel to her wall and then could not see to use it.",
		"It was never a wreck. It was never quite ours either. It is a ship. It likes to be going somewhere."]},
	"ilu_moot": {"name": "Ilu", "verb": "Listen", "lines": [
		"I went out with them once. You sit in the dark for hours. Then somebody hums back.",
		"Kell taught me a song on the way home. Grandmother says I'm not to sing it in the quarter."]},
	"chime": {"name": "The Great Chime", "verb": "Ring it", "lines": [
		"Cut from the keel of the first ship to arrive. Anyone may ring it once: to say hello, to say goodbye, or because they could not resist."]},
}
const DISHES := ["chime_bowl", "lownote_broth", "sunroot_cakes"]
const HomeTalk := preload("res://src/stations/home_talk.gd")
const COUNTER_BED := 13.0       # oruun.py
const PLINTH_BED := 10.0
const RING := 5.0               # seconds a note spreads over the pool

var room
var f := 0
var places: Dictionary = PLACES   # home_garden.gd has its own rooms, light and people
var look: Dictionary = LOOK
var share := SHARE
var green := GREEN
var signs: Array = []           # [name, point, height] for shop_signs.gd
var floor_signs: Array = []     # [name, point]: names set in the floor
var rung := -100.0              # when the Great Chime was last rung
var rng := RandomNumberGenerator.new()

## The quarter's floor entry for planet wi's station, or {} without one.
static func floor_for(g, wi: int, own_station := false) -> Dictionary:
	if own_station or g == null or g.get("db") == null or wi < 0:
		return {}
	var si: int = g.db.system_of(wi)
	if si < 0 or not SYSTEMS.has(str(g.db.systems[si].get("key", ""))) or int(g.db.capital_planet(si)) != wi:
		return {}
	return FLOOR

static func talk(item: Dictionary) -> Dictionary:
	return TALK.get(str(item.key), HomeTalk.TALK.get(str(item.key), {}))

## The card for something you can listen to or look at.
static func fill_info(d: Dictionary, item: Dictionary, g = null):
	var k := talk(item)
	if k.is_empty():
		return
	d.name = str(k.name)
	d.desc = str(k.lines[int(item.get("line", 0)) % (k.lines as Array).size()])
	if g != null and k.has("yours") and g.kith.has(str(item.key)):
		d.desc = str(k.yours)
	d.verb = str(k.verb)
	d.model = str(k.get("model", ""))
	d.info_only = true

func _init(r, floor_i: int):
	room = r
	f = floor_i
	rng.seed = 5150 + floor_i

# --------------------------------------------------------------- geometry

func in_isle(ais: Array, x: float, y: float) -> bool:
	if y < 14.0 or y > 25.0:
		return false
	for i in range(1, ais.size() - 1):
		if x > float(ais[i]) + 1.0 and x < float(ais[i + 1]) - 1.0:
			return true
	return false

func stream(x: int, y: int) -> bool:
	return y == STREAM_ROW and x >= int(STREAM[0]) and x < int(STREAM[1])

func at(x: float, y: float) -> Vector2:
	return room.at(f, x, y)

func prop(nm: String, x: float, y: float, solid := Vector2.ZERO, order = null):
	room.add_prop(nm, at(x, y), room.HALL_SLOT, 0.0, solid, -1.0, order)

func block(x0: float, y0: float, x1: float, y1: float):
	room.solids.append(Rect2(at(x0, y0), Vector2(x1 - x0, y1 - y0) * room.T))

## What you stand in front of. lift: voxels above the floor its model floats.
func show(place: int, item: Dictionary, x: float, y: float, ax: float, ay: float, lift := 0.0) -> Dictionary:
	var d: Dictionary = room.add_display(at(x, y), item, place, "oruun", lift, 0.0, false, Vector2.ZERO)
	d.ap = at(ax, ay)
	return d

## cast: one of the stories' own people (onfoot/cast.gd) instead.
func keeper(place: int, role: String, head: String, x: float, y: float, face: float, r: Array, sit := false, cast := ""):
	var p := at(x, y)
	room.keepers.append({"p": p, "zone": place, "fl": f, "room": Rect2(at(r[0], r[1]), Vector2(r[2], r[3]) * room.T), "face": face,
		"state": "idle", "st": 0.0, "inside": false, "z": room.floor_z(p), "oruun": Oruun.dressed(Oruun.JOBS[role].torso, head, room.HALL_SLOT, room.HALL_SLOT, role, absi(hash([role, head])) % 100000) if Oruun.JOBS.has(role) else Oruun.in_role(role, head), "sit": sit, "cast": cast})
	room.solids.append(Rect2(p - Vector2(8, 5), Vector2(16, 10)))

func sign_over(k: String, x: float, y: float, up: float):
	signs.append([str(places[k].name).to_upper(), at(x, y), up])

## A cushion someone may sit on, facing `face`.
func seat(x: float, y: float, face: float, lane: int, dx := INF, via: Array = []):
	room.add_static("vx_or_cushion" + ["", "_v2"][rng.randi() % 2], at(x, y), room.HALL_SLOT, 0.0, room.floor_z(at(x, y)), -7000.0 + y)
	room.add_spot("sit", at(x, y) + Vector2(0, 1.0), face, lane, INF if dx == INF else dx * room.T, via)

## A low table with cushions round it; out: how far they stand off (tiles).
func table(x: float, y: float, lane: int, dx := INF, out := 1.05):
	prop("vx_or_table", x, y, Vector2(32, 16))
	seat(x - out, y, 0.0, lane, dx)
	seat(x + out, y, PI, lane, dx)

func lantern(x: float, y: float, one_arm := false):
	prop("vx_or_lantern" + ("_v2" if one_arm else ""), x, y, Vector2(10, 8))
	room.lamp(at(x, y) + Vector2(0, 6))

# ------------------------------------------------------------------ build

func build():
	_street()
	_kitchen()
	_court()
	_workshop()
	_garden()
	_homecoming()

## The mezzanine: homes shoulder to shoulder, two rooms open among them.
func _street():
	var n := 0
	for x in [4.4, 10.4, 30.0, 44.5]:
		prop("vx_or_home" + ["", "_v2", "_v3"][n % 3], x, 1.9, Vector2(128, 66))
		var door: float = x + [-17.0, 15.0, 0.0][n % 3] / 16.0
		room.lamp(at(door, 4.0))
		room.glow(at(door, 3.8), 46.0, Color(1.0, 0.72, 0.35, 0.22))
		n += 1
	for x in [7.4, 26.7, 33.2]:
		lantern(x, 4.0, x > 30.0)
	for x in [41.5, 13.4]:
		prop("vx_or_reeds" + ("_v2" if x < 20.0 else ""), x, 3.7, Vector2(38, 18))
	# the Envoy's House
	prop("vx_or_alcove", 17.0, 0.6, Vector2(136, 14))
	prop("vx_or_desk", 17.0, 2.7, Vector2(84, 20))
	keeper(int(PLACES.envoy.zone), "singer", "elder", 17.0, 1.75, PI * 0.5, PLACES.envoy.r, false, "solune")
	show(int(PLACES.envoy.zone), {"kind": "kith", "key": "oruun"}, 16.2, 2.7, 16.1, 3.9)
	show(int(PLACES.envoy.zone), {"kind": "oruun", "key": "envoy"}, 17.9, 2.7, 18.0, 3.9)
	for x in [14.6, 19.4]:
		prop("vx_or_banner", x, 1.3)
	room.lamp(at(17.0, 3.4))
	room.add_spot("watch", at(15.2, 4.4), -PI * 0.5, 0)
	sign_over("envoy", 17.0, 0.6, room.DECK_Z + 46.0 * room.V)
	# the Thessil envoy's glasshouse
	prop("vx_th_glasshouse", 23.5, 0.6, Vector2(100, 14))
	prop("vx_th_desk", 23.5, 2.7, Vector2(70, 20))
	keeper(int(PLACES.glasshouse.zone), "singer", "elder", 23.5, 1.75, PI * 0.5, PLACES.glasshouse.r, false, "imbry")
	room.keepers.back()["oruun"] = Cast.person("imbry")
	show(int(PLACES.glasshouse.zone), {"kind": "kith", "key": "thessil"}, 22.7, 2.7, 22.6, 3.9)
	show(int(PLACES.glasshouse.zone), {"kind": "oruun", "key": "imbry"}, 24.4, 2.7, 24.5, 3.9)
	prop("vx_th_pot", 20.9, 2.1, Vector2(14, 10))
	prop("vx_th_pot_v2", 26.1, 1.9, Vector2(14, 10))
	prop("vx_th_pot_v2", 21.1, 3.5, Vector2(14, 10))
	room.lamp(at(23.5, 3.4))
	room.glow(at(23.5, 1.6), 90.0, Color(0.6, 1.0, 0.45, 0.16))
	room.add_spot("watch", at(25.2, 4.4), -PI * 0.5, 0)
	sign_over("glasshouse", 23.5, 0.6, room.DECK_Z + 42.0 * room.V)
	# the Listening Room, on its own terrace (shop_depth.gd LOUNGES)
	prop("vx_or_alcove", 37.5, 0.6, Vector2(136, 14))
	prop("vx_or_table", 37.5, 2.5, Vector2(32, 16))
	keeper(int(PLACES.listening.zone), "singer", "pale", 37.5, 1.55, PI * 0.5, PLACES.listening.r, true, "auren")
	room.add_static("vx_or_cushion", at(37.5, 1.5), room.HALL_SLOT, 0.0, room.floor_z(at(37.5, 1.5)), -7000.0)
	show(int(PLACES.listening.zone), {"kind": "oruun", "key": "story"}, 37.5, 2.5, 37.5, 3.5)
	for s in [[35.5, 1.7, 0.2], [36.0, 3.1, -0.5], [39.5, 1.7, PI - 0.2], [39.0, 3.1, PI + 0.5]]:
		seat(s[0], s[1], s[2], 0)
	room.lamp(at(37.5, 2.8))
	room.glow(at(37.5, 2.4), 90.0, Color(0.7, 0.45, 1.0, 0.16))
	sign_over("listening", 37.5, 0.6, room.DECK_Z + 47.0 * room.V)

## West terrace: the stove, a counter of three dishes, tables in front.
func _kitchen():
	var z := int(places.kitchen.zone)
	prop("vx_or_kitchen", 16.0, 15.2, Vector2(168, 30))
	keeper(z, "kin", "dusk", 15.1, 16.45, PI * 0.5, places.kitchen.r)
	keeper(z, "cook", "chef", 17.6, 16.4, PI * 0.5, places.kitchen.r)
	room.keepers.back()["oruun"] = Thessil.worker("cook", rng, room.HALL_SLOT)      # a neighbour cooks here too
	prop("vx_or_counter", 16.0, 17.5, Vector2(168, 18))
	block(12.0, 14.6, 12.5, 17.9)
	block(19.5, 14.6, 20.0, 17.9)
	for i in range(DISHES.size()):
		show(z, {"kind": "food", "key": DISHES[i]}, 13.9 + i * 2.1, 17.5, 13.9 + i * 2.1, 18.4, COUNTER_BED)
	room.lamp(at(14.0, 18.2))
	room.lamp(at(18.0, 18.2))
	room.glow(at(16.0, 16.4), 80.0, Color(1.0, 0.55, 0.2, 0.26))
	var q := {"slots": [], "occ": [], "face": -PI * 0.5, "lane": 3, "zone": z}
	for k in range(3):
		q.slots.append(at(16.0, 18.6 + k * 0.62))
		q.occ.append(null)
	room.queues[f].append(q)
	for t in [[13.9, 21.3], [18.1, 21.7], [13.7, 23.9], [18.3, 24.1]]:
		table(t[0], t[1], 3, 16.0)
	sign_over("kitchen", 16.0, 15.2, 6.0 + 56.0 * room.V)

## The court: the Great Chime in its pool.
func _court():
	var c := at(28.0, 19.3)
	room.add_static("vx_or_basin", c, room.HALL_SLOT, 0.0, room.floor_z(c), -7500.0)
	room.add_prop("vx_or_chime", c, room.HALL_SLOT, 0.0, Vector2.ZERO, room.floor_z(c) + 3.0 * room.V, c.y + 6.0)
	room.depth.cast(f, "vx_or_chime", c, Vector2(48, 20), room.floor_z(c))
	block(23.2, 17.3, 32.8, 21.3)
	block(24.8, 16.3, 31.2, 22.3)
	block(26.3, 15.9, 29.7, 22.7)
	room.lamp(c + Vector2(0, room.T))
	room.glow(c, 150.0, Color(1.0, 0.78, 0.35, 0.2))
	room.glow(c, 210.0, Color(0.55, 0.3, 0.95, 0.14))
	show(int(PLACES.chime.zone), {"kind": "oruun", "key": "chime"}, 28.0, 22.3, 28.0, 23.3)
	for x in [23.4, 24.9, 31.1, 32.6]:
		seat(x, 23.7, -PI * 0.5 + (0.4 if x < 28.0 else -0.4), 3)
	for x in [26.4, 29.6]:
		room.add_spot("watch", at(x, 23.6), -PI * 0.5, 3)
	for x in [22.6, 33.4]:
		prop("vx_or_reeds", x, 15.7, Vector2(38, 18))
		prop("vx_or_reeds_v2", x, 21.9, Vector2(38, 18))
	floor_signs.append([str(PLACES.chime.name).to_upper(), at(28.0, 24.5)])

## The singers of the sixth ship, once they are out, by whichever war: Marune and
## her granddaughter by the court, and more of them round it.
func _homecoming():
	if room.g == null or room.g.get("story") == null:
		return
	var how := ""
	for f in [["song_lure", "lure"], ["song_home", "home"], ["light_trade", "trade"], ["light_all", "all"], ["hands_home", "ship"], ["hands_moot", "moot"]]:
		if room.g.story.flag(str(f[0])):
			how = str(f[1])
	if how == "":
		return
	keeper(HOME, "singer", "elder", 26.7, 25.7, PI * 0.5, [22.0, 24.6, 12.0, 4.0], false, "marune")
	keeper(HOME, "kin", "young", 28.2, 25.9, PI * 0.6, [22.0, 24.6, 12.0, 4.0], false, "ilu")
	for i in range(4):
		keeper(HOME, "singer" if i % 2 == 0 else "kin", ["pale", "orchid", "lilac", "mauve"][i], [23.6, 24.7, 30.9, 32.1][i], [26.4, 25.8, 25.8, 26.4][i], [0.2, 0.6, PI - 0.6, PI - 0.2][i], [22.0, 24.6, 12.0, 4.0])
	show(HOME, {"kind": "oruun", "key": "marune_" + how}, 26.7, 25.7, 26.6, 26.7)
	show(HOME, {"kind": "oruun", "key": "ilu_" + how}, 28.2, 25.9, 28.4, 26.9)
	room.lamp(at(27.4, 27.0))
	room.glow(at(27.6, 26.2), 130.0, Color(1.0, 0.8, 0.4, 0.22))

## East terrace: a bench of tuning forks, a resonator, and what they make.
func _workshop():
	var z := int(PLACES.workshop.zone)
	prop("vx_or_workbench", 40.0, 15.2, Vector2(150, 32))
	keeper(z, "tuner", "tuner", 38.7, 16.6, -PI * 0.5, PLACES.workshop.r)
	prop("vx_or_resonator", 37.5, 19.6, Vector2(56, 28))
	room.glow(at(37.5, 19.6), 80.0, Color(1.0, 0.8, 0.4, 0.24))
	var x := 39.8
	for k in ["glimmer", "cutter", "chorus"]:
		prop("vx_or_plinth", x, 19.7, Vector2(22, 16))
		show(z, {"kind": "oruun", "key": k}, x, 19.7, x, 20.6, PLINTH_BED + 1.0)
		room.add_spot("browse", at(x + 0.3, 21.0), -PI * 0.5, 3)
		x += 1.65
	room.lamp(at(41.4, 20.4))
	room.lamp(at(39.0, 17.0))
	table(38.4, 23.7, 3)
	prop("vx_or_reeds", 42.8, 24.0, Vector2(38, 18))
	for bx in [36.4, 43.6]:
		prop("vx_or_banner_v2", bx, 14.35)
	sign_over("workshop", 40.0, 15.2, 6.0 + 40.0 * room.V)

## The south side: a stream and a garden to sit in. Reeds by the lift, and
## the warden who greets you.
func _garden():
	for x in range(int(STREAM[0]), int(STREAM[1])):
		for y in range(STREAM_ROW + 1, room.H):
			var p := at(x + 0.5, y + 0.5)
			room.add_static("vx_or_moss" + ["", "_v3", "_v2", "_v2", "_v2"][Vary.cell_hash(x, y, 43) % 5], p, room.HALL_SLOT, 0.0, 0.0, -8500.0 + y)
	for x in [14.0, 22.5, 31.0, 40.0]:
		table(x, 31.7, 3)
		lantern(x + 2.3, 32.4, int(x) % 2 == 0)
		prop("vx_or_reeds" + ("_v2" if int(x) % 2 == 0 else ""), x - 2.6, 32.3, Vector2(38, 18))
	for x in [11.0, 18.5, 27.0, 36.0, 44.5]:
		prop("vx_or_reeds" + ("_v2" if x > 20.0 else ""), x, 30.4 if x < 40.0 else 31.0, Vector2(38, 18))
	for y in [13.1, 27.0]:
		lantern(20.9, y)
		lantern(35.0, y)
	keeper(WELCOME, "warden", "warden", 7.6, 12.6, PI * 0.75, [5.0, 11.0, 6.0, 5.0])
	show(WELCOME, {"kind": "oruun", "key": "welcome"}, 7.6, 12.6, 7.5, 13.4)
	prop("vx_or_reeds", 1.6, 19.5, Vector2(38, 18))
	prop("vx_or_reeds_v2", 1.6, 24.0, Vector2(38, 18))
	prop("vx_or_reeds", 4.0, 31.6, Vector2(38, 18))
	lantern(1.4, 28.4, true)
	for x in [8.4, 9.6]:
		prop("vx_or_banner" + ("_v2" if x > 9.0 else ""), x, 9.6)

# ---------------------------------------------------------------- playing

## You listened to someone, looked at something or rang the Chime.
func use(d: Dictionary):
	var k := str(d.item.key)
	if k == "chime":
		rung = room.t
		room.g.audio.play("discover", Vector2.ZERO, -10.0)
	else:
		room.g.audio.play("tick", Vector2.ZERO)
	if room.g.get("story") != null and room.g.story.on_talk(k):
		rung = room.t             # the Chime answers the recording
		room.g.audio.play("discover", Vector2.ZERO, -10.0)
		return
	d.item.line = (int(d.item.get("line", 0)) + 1) % (talk(d.item).lines as Array).size()

## A display in the quarter: a dish on the counter, a tool over its plinth.
func draw_item(v, d: Dictionary, inf: Dictionary, dz: float, hl: bool):
	var m := str(inf.model)
	if m == "" or str(d.item.kind) == "kith" or not v.has_sprite(m):
		return
	var tint := Color(0, 0, 0.25 + 0.25 * sin(room.t * 8.0) if hl else 0.0, 1)
	if str(d.item.kind) == "food":
		v.put(m, d.p, -PI * 0.5 + sin(room.t * 0.4 + d.p.x * 0.05) * 0.4, 1.25, tint, dz + float(d.h) * room.V, d.p.y + 0.2)
	else:
		v.put(m, d.p, room.t * 0.5 + d.p.x, 1.0, tint, dz + float(d.h) * room.V + 1.5 + sin(room.t * 1.6 + d.p.x) * 1.5, d.p.y + 0.2)

## An Oruun behind a counter, here or in a human shop.
static func draw_keeper(r, v, k: Dictionary):
	var pose := "sit" if k.get("sit", false) else "idle"
	var bob := 0.0
	var who: Dictionary = k.oruun
	var near: bool = (r.player.p as Vector2).distance_to(k.p) < 70.0
	var arms := Folk.doing(who, "sit" if pose == "sit" else ("talk" if near else "serve"), r.t)
	match str(k.state):
		"wave":
			arms = "wave%d" % (int(float(k.st) * 5.0) % 2)
		"bow":
			arms = "clasp"
			bob = -absf(sin(float(k.st) * 3.5)) * 1.5        # a nod
	if str(k.get("cast", "")) != "":
		Cast.draw(v, str(k.cast), k.p, k.face, float(k.z) + bob - (r.Crowd.SIT_DROP if pose == "sit" else 0.0), k.p.y + 0.1, "sit" if pose == "sit" else arms,
			Folk.toward(k.p, float(k.face), r.player.p) if near else Folk.glance(who, r.t))
		return
	Oruun.put(v, who, pose, k.p, k.face, float(k.z) + (bob if pose == "idle" else 0.0), k.p.y + 0.1, r.Crowd.SIT_DROP, arms,
		Folk.toward(k.p, float(k.face), r.player.p) if near else Folk.glance(who, r.t))

## Light drifting down the stream, and rings on the pool: a slow one always,
## bright ones after the Chime is rung.
func draw_flow(ci: CanvasItem, tex: Texture2D):
	var y: float = at(0, STREAM_ROW + 0.5).y
	for k in range(6):
		var u := fposmod(room.t * 0.03 + k / 6.0, 1.0)
		var p := Vector2(lerpf(float(STREAM[0]), float(STREAM[1]), u) * room.T, y)
		if room.visible_at(p, 50.0):
			ci.draw_texture_rect(tex, Rect2(p - Vector2(44, 11), Vector2(88, 22)), false, Color(0.75, 0.5, 1.0, 0.3 * sin(u * PI)))
	var c := at(28.0, 19.3)
	if not room.visible_at(c, 160.0):
		return
	c.y -= room.floor_z(c) * room.vox.view_tan
	_ring(ci, c, fposmod(room.t * 0.22, 1.0), 0.16)
	var since: float = room.t - rung
	for k in range(4):
		var u2 := (since - k * 0.45) / (RING - 1.8)
		if u2 > 0.0 and u2 < 1.0:
			_ring(ci, c, u2, 0.7)

func _ring(ci: CanvasItem, c: Vector2, u: float, a: float):
	var pts := PackedVector2Array()
	for i in range(41):
		var an := i * TAU / 40.0
		pts.append(c + Vector2(cos(an) * 114.0, sin(an) * 72.0) * (0.25 + 0.75 * u))
	ci.draw_polyline(pts, Color(1.0, 0.85, 0.5, a * (1.0 - u)), 2.5)
