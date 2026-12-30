extends RefCounted
## Where the named outlaws live in space (g.holds): a cave, a dark ship, a
## smelter, a wreck with a bell in it, an office, a false harbour, a glassworks,
## a dead station, a hatchery in the Vharr war base. HOMES in haunts.gd says where
## each is, how you hear of it and what crowds say; this is the rest:
##
##   round it   OF: what drifts there (the clue you can follow), whose boats
##              wait near by, what they say. Another lot of each once the
##              outlaw is dead. The place itself is a picture (deep_hunts.gd
##              places(), assets/deep/home_<key>_on and _off)
##   the way in prompt(): fly up to it and go in. No contract is needed. With
##              one for this outlaw you go in on that; on the last step of a
##              run (runs.gd) going in starts it; else it is a visit nobody
##              pays for (terms()). What your run's jobs did counts either way
##   inside     derelict.gd, the same place every time (bosses.gd make()).
##              Leave with them alive and the guards are back, but what you
##              emptied stays empty and your body box waits
##   after      the room they fought in and the way to it, with no guards, and
##              the people who have it now (onfoot/home_folk.gd)
##
## Malo, Sanna Kroll and Thornmother live on the ground: twocoat, last_marker and
## motherwood in tools/content.py, planets/lair_gen.gd. The Brood Warden lives in
## the war base (`base` in its row): the hatch at the tail is the way in, the inside
## is stations/warbase_raid.gd, and once it is dead the hatch stays shut and dark.
## How to add one: docs/SYSTEMS.md, `strongholds`.

const Energy := preload("res://src/art/energy.gd")
const SiteLayout := preload("res://src/stations/site_layout.gd")
const COL := Color("#d9b48a")
const WARM := Color(1.0, 0.78, 0.48)
const SONG := Color(1.0, 0.36, 0.62)
const RED := Color(1.0, 0.24, 0.18)
## What you hear of them over your radio, louder the nearer you are: [sound, s between two, how far].
const HEARD := {"keeper": ["keep_bell", 10.0, 6500.0], "warden": ["ward_hum", 13.0, 5200.0]}
const VOICE := ["Kneel.", "You came a long way to stand. Kneel.", "There is a place beside the others.", "I can hear your engine. Bring it to me.", "They were frightened too. Look how still they are now."]
const VOICE_T := 26.0             # s between two things the king says
const VOICE_FAR := 5200.0
const HUSH := 3600.0              # s of play without anybody to wake the Swarm's young
const SAFER := 0.5                # share of the ambushes in the Narrows that don't happen once Dax is dead
## boats, later: [hull, how far off, where round it, how fast it goes round] (haunts.gd fleet()).
const OF := {
	"ivy": {"enter": "Go into Sorrow's Hollow", "back": "Go into the burial ground", "calls": "burial barge",
		"boats": [["lifeline", 690.0, 2.2, 0.006], ["pilgrim", 610.0, 3.6, -0.007]], "later": [["lifeline", 430.0, 2.5, 0.0], ["pilgrim", 480.0, 0.7, 0.0], ["skiff", 380.0, 5.4, 0.0], ["sparrow", 560.0, 4.0, -0.007]],
		"before": ["Nine coffins so far. We know the names. We carved them.", "She puts a fresh lantern on each one. I think she wants the families to follow.", "The way in is under the mask. We can hear digging. We are not fighters, so we count coffins and we pray.",
			"She comes up out of the graves, the boy who got away said. Fill them in as you go."],
		"fight": ["Turn us round! Leave the lanterns!"],
		"after": ["Every one of them is back where they belong, or on the way.", "The families come out on the quiet days. Mind the flowers.", "We left her mask where it was. Then somebody hung a wreath on it, and we left that too."],
		"later_who": {"who": "Brother Anselm", "from": "Burial ground, Lumen", "job": "kaftan", "seed": 3311}},
	"dax": {"enter": "Board the Long Count", "back": "Dock at the wardens' post", "calls": "freighter",
		"boats": [["mule", 1010.0, 0.45, 0.0]], "later": [["buckler", 470.0, 0.6, 0.008], ["buckler", 540.0, 3.4, -0.007], ["packhorse", 690.0, 5.2, 0.0]],
		"before": ["Honest Weight here. We've air for a day and no engine. Don't light up near that ship.", "He puts a cable on your hull and everything goes dark. Then you hear him in the hold, counting.",
			"There are breakers all along his wall. If you ever get in there, they're what he runs on.", "Eleven ships. That's what's scratched on his side. We'd be twelve."],
		"fight": ["We can't move! Take it somewhere else!"],
		"after": ["Warden Post Squeeze. You're clear to pass, and nobody's going to count your cargo.", "We left the marks on the hull. It does people good to see where it stopped.", "Fewer distress calls this week than last. I could get used to that."],
		"later_who": {"who": "Warden Ilse Brandt", "from": "Warden Post Squeeze", "job": "officer", "seed": 4433}},
	"tinman": {"enter": "Go into the Old Smelter", "back": "Dock at the Old Smelter", "calls": "salvage tug",
		"boats": [["scrapjaw", 720.0, 1.0, 0.005], ["cutter", 860.0, 2.3, 0.0]], "later": [["mule", 480.0, 1.2, 0.0], ["forge", 520.0, 2.6, 0.0], ["packhorse", 640.0, 0.2, 0.0], ["dray", 610.0, 4.4, 0.006]],
		"before": ["Second Wind. Look at that crane. It's bent over like it's asleep.", "He feeds the furnace himself, by hand. If those doors were to shut on him, I'd like to be watching.",
			"There were two of us tugs. Now there's one, and a puddle.", "The door's round the front, past the slag. It isn't locked. That's what worries me."],
		"fight": ["Not near the slag! Not near the slag!"],
		"after": ["Old Smelter, under new management. We buy scrap, we sell steel, and nobody goes in the furnace.", "Kell sent the first charge herself. She said it was a waste of a good fire.", "Come aboard if you want metal. It's cheaper than you're used to."],
		"later_who": {"who": "Osk Tarn", "from": "The Old Smelter, Keelhaven", "job": "armourer", "seed": 5171}},
	"keeper": {"enter": "Go into the Tolling Bell", "back": "Go into the cemetery", "calls": "Wreckwrights' boat",
		"boats": [["scrapjaw", 780.0, 2.6, -0.005], ["skiff", 700.0, 1.4, 0.004]], "later": [["scrapjaw", 450.0, 2.2, 0.0], ["lifeline", 560.0, 0.6, 0.0], ["skiff", 480.0, 4.6, 0.005]],
		"before": ["Holm, Wreckwrights. Keep your voice down. I don't know why. It feels like you should.", "He's tidy. That's the worst of it. Every grave is straight.", "When the bell goes, count. It's ten seconds. He walks on the last three.",
			"Third helmet from the left is Anders. I'd like him back."],
		"fight": ["He's heard you! Go!"],
		"after": ["We take turns at the bell. One stroke when a ship comes home.", "Two hundred and six graves. We've names for all but nine.", "Anders has a place by the big rib. You can see the star from there."],
		"later_who": {"who": "Ruta Holm", "from": "Wreckwrights, the Tolling Bell", "job": "overalls", "seed": 6604}},
	"vale": {"enter": "Go into the Quiet Ledger", "back": "Go into the Quiet Ledger", "calls": "parked ship",
		"boats": [["sirocco", 470.0, 0.5, 0.0], ["seneschal", 540.0, 1.2, 0.0]], "later": [["sparrow", 450.0, 0.5, 0.0], ["skiff", 480.0, 1.2, 0.0], ["mule", 560.0, 2.4, 0.0], ["buckler", 520.0, 4.3, 0.006]],
		"before": ["This ship isn't here, and you haven't seen who's in it.", "I have an appointment. You don't. Good day.", "He keeps a page on everybody. I've seen mine. I came to buy it back.",
			"Who told you to ask me that? ... No. I don't know any Vale."],
		"fight": ["I was never here!"],
		"after": ["We're queueing for our files. It's slow. Nobody minds.", "Judge Ferro is in there, handing back a house.", "Orrin Vale. Orrin Vale. Sorry, I just like saying it out loud."],
		"later_who": {"who": "Tomas Reel", "from": "In the queue, Tradewind", "job": "flannel", "seed": 7733}},
	"greenwing": {"enter": "Go into the Lantern Trap", "back": "Dock at the lighthouse", "calls": "settler ship",
		"boats": [["pilgrim", 900.0, 1.1, 0.0], ["skiff", 800.0, 2.4, 0.006]], "later": [["pilgrim", 460.0, 0.7, 0.0], ["mule", 520.0, 2.5, 0.0], ["lifeline", 600.0, 4.3, 0.005]],
		"before": ["Good Harvest. The children think it's pretty. I've stopped them looking at it.", "Those buoys are lit, one after the other, right up to the door. Somebody went to a lot of trouble.",
			"Shoot a lamp and she'll come to it. That's what the pilot who got out told us. She can't leave a light alone.", "We've air until Thursday. After that we'd have to go in, whatever it is."],
		"fight": ["Away from the light! Everybody, away from the light!"],
		"after": ["We came in by the lighthouse. My youngest waved at it.", "There's a list on the wall of everyone who followed the old light. We read it before we light the new one.", "Nell Abara sent us seeds. We're growing beans on a pirate's landing pad."],
		"later_who": {"who": "Hester Lune", "from": "Lune Harbour, Scaffold", "job": "flannel", "seed": 8230}},
	"marshal": {"enter": "Go into the Glassworks", "back": "Dock at the Customs post", "calls": "tug",
		"boats": [["scrapjaw", 930.0, 0.7, 0.0]], "later": [["buckler", 470.0, 0.5, 0.007], ["packhorse", 520.0, 1.35, 0.0], ["mule", 620.0, 1.75, 0.0], ["buckler", 560.0, 3.9, -0.006]],
		"before": ["Patience, holding well back. She's had that lens on us for an hour. I waved. I don't know why.", "Every one of them shot once, and every one from further off than I can see.", "Her glass bends it. The shot, I mean. If you see a pane out there, don't stand in front of it.",
			"She used to inspect my cargo. She was fair. She'd ask after my mother."],
		"fight": ["I'm behind the wreck! I'm staying behind the wreck!"],
		"after": ["Customs, Glassworks lane two. Papers ready, please, and thank you for waiting.", "We tow the last of her ships in this week. We're keeping one, so the new recruits can look through it.", "Commissioner Okafor hung the badge up in the hall. It's facing the wall."],
		"later_who": {"who": "Inspector Bram Sole", "from": "Customs post, the Glassworks", "job": "officer", "seed": 8351}},
	"king": {"enter": "Go into the Last Throne", "back": "Dock at the Last Throne", "calls": "lifeboat",
		"boats": [["lifeline", 1000.0, 1.0, 0.004]], "later": [["lifeline", 480.0, 0.6, 0.0], ["mule", 540.0, 2.6, 0.0], ["skiff", 460.0, 4.8, 0.006]],
		"before": ["Lifeboat Nine. We hum when he talks. It helps, a bit.", "That's my crew on the steps. I know them by their backs.", "They shoot his fires out and he can't see, the last one told me. Then she went and knelt.",
			"He isn't loud. That's what's wrong with it. He sounds sorry for you."],
		"fight": ["Don't listen to him! Sing! Sing something!"],
		"after": ["Last Throne here. We thought about changing the name. Then we thought, no, let it be a joke.", "Eleven of them got up off those steps. They don't remember much. They remember their names.", "It's quiet on this channel. We leave it open all night, just to hear it."],
		"later_who": {"who": "Corporal Edda Voss", "from": "The Last Throne, Terminus", "job": "officer", "seed": 8560}},
	"warden": {"enter": "Board by the tail hatch", "back": "", "calls": "Clan scout",
		"boats": [["skiff", 520.0, 3.05, 0.0], ["sparrow", 640.0, 3.3, 0.0]], "later": [["sparrow", 560.0, 3.1, 0.0], ["buckler", 700.0, 3.35, 0.0]],
		"before": ["Kettering. Engine off, lights off, tea cold. Listen to that. It's nearly pretty.", "Its guns don't reach back here. Stay in the tail's shadow and it never knows you came.", "It sings them to sleep. If it stops, count the cradles and get out.",
			"Nobody goes in until they've got something that cuts shell. Or until they're you, I suppose."],
		"fight": ["They've seen us! Starting up! Go, go!"],
		"after": ["Kettering, still here. Nothing to hear. I've never been so glad to be bored.", "Haldane sent a bottle to every scout on the line. Mine says: for listening.", "Their raiders sit in the dock with nobody to fly them. It won't last. Enjoy it."],
		"later_who": {"who": "Scout Bram Kettering", "from": "Clan scout, at the war base", "job": "bomber", "seed": 8673}},
}

var g
var tick := 0.0                   # when you last heard something from in there
var spoken := 0                   # how much of what the king says you have heard
var hailed := 0

func _init(game):
	g = game

func clear():
	tick = 0.0
	spoken = 0
	hailed = 0

func _st() -> Dictionary:
	return g.haunts.st().inside

## The outlaw who lives in space round a planet (the one you are at), or "".
func here(wi := -1) -> String:
	var at := int(g.S.current) if wi < 0 else wi
	for key in OF:
		if g.haunts.planet(key) == at and g.haunts.there(key):
			return key
	return ""

## In a war base: no picture of its own, and nothing to go back for once its keeper is dead.
func in_base(key: String) -> bool:
	return g.haunts.HOMES[key].has("base")

func dead(key: String) -> bool:
	return g.haunts.beaten(key)

## Fewer ambushes there (travel_events.gd): in the Narrows, with Dax gone and
## wardens in his ship; round the Swarm's space, while it has no one to wake its young.
func guarded(si: int) -> bool:
	return dead("dax") and g.regions.key_of_system(si) == "narrows" or lull() and _by_swarm(si)

func lull() -> bool:
	return dead("warden") and g.wjobs.quiet("base:" + str(g.haunts.HOMES.warden.base))

func _by_swarm(si: int) -> bool:
	return ([si] + (g.db.systems[si].lanes as Array)).any(func(x): return str(g.db.systems[int(x)].get("faction", "")) == str(g.haunts.HOMES.warden.base))

## The keeper of a war base's young is dead: its guns, its fleets and its raiders rest (war_jobs.gd quiet()).
func hush(fac: String):
	var q: Dictionary = g.wjobs.st().quiet
	q["base:" + fac] = maxf(float(q.get("base:" + fac, 0.0)), g.wjobs.now() + HUSH)

# ------------------------------------------------------------------ the way in

func prompt() -> Dictionary:
	var key := here()
	if key == "":
		return {}
	var at: Vector2 = g.haunts.spot(key)
	var me: Vector2 = g.S.player
	if me.distance_to(at) <= float(g.dhunts.REACH) and not (dead(key) and in_base(key)) and (not in_base(key) or g.ground.active().get("warbase", "") == "" or g.ground.active().has("home")):
		return {"kind": "deep", "text": str(OF[key].back if dead(key) else OF[key].enter), "short": "GO IN", "pos": at,
			"held": "Lose whoever is after you first" if g.pilot.engaged() else "", "run": func(): return go_in(key)}
	for b in boats(key):
		if me.distance_to(b.p) < g.haunts.HAIL:
			return {"kind": "hail", "text": "Hail the %s" % ("nearest boat" if dead(key) else str(OF[key].calls)), "short": "HAIL", "pos": b.p, "held": "", "run": func(): return hail(key)}
	return {}

func go_in(key: String) -> bool:
	if g.scenes.in_mode() or g.scenes.busy():
		return false
	g.haunts.find(key)
	var m := ticket(key)
	if m.is_empty():
		return false
	g.ground.ensure_mode()
	if in_base(key):
		return g.scenes.enter("warbase", {"label": "BOARDING", "sub": str(m.site), "mission": m})
	return g.scenes.enter("derelict", {"label": str(g.haunts.HOMES[key].label), "sub": "", "mission": m})

## The terms you go in on: your contract, the end of your run, a visit, or what became of it.
func ticket(key: String) -> Dictionary:
	if dead(key) and str(g.ground.active().get("home", "")) != key:
		return {} if in_base(key) else _calm(key)
	var a := run_end(key)
	if a.is_empty():
		a = g.ground.active()
	var m := a if str(a.get("home", "")) == key else terms(key)
	if m.is_empty():
		return m
	if not _st().has(key):
		_st()[key] = {"crates": {}}
	m.crates = _st()[key].crates
	return m

## You are at their door with the three jobs of their run done (runs.gd): this is
## what those were for, so the last one starts, and pays. {} when it doesn't.
func run_end(key: String) -> Dictionary:
	var ready: bool = g.runs.state(key) == "on" and int(g.runs.rec(key).step) >= g.runs.STEPS and (g.runs.rec(key).job as Dictionary).is_empty()
	return g.ground.active() if ready and g.ground.active().is_empty() and g.runs.start(key) else {}

## A visit: the same fight, and nobody pays.
func terms(key: String) -> Dictionary:
	var m: Dictionary = g.bosses.make(key, g.db.system_of(g.haunts.planet(key)))
	if m.is_empty():
		return m
	m.id = "home:" + key
	return unpaid(key, m)

func unpaid(key: String, m: Dictionary) -> Dictionary:
	m.merge({"reward": 0, "name": str(g.haunts.HOMES[key].name), "stray": true}, true)
	if g.runs.state(key) == "on":
		m.run = key
		m.run_step = g.runs.STEPS
		g.runs.arm(key, m)
	for k in ["mtwist", "bonus", "par", "dil", "kit"]:
		m.erase(k)
	return m

func _calm(key: String) -> Dictionary:
	var h: Dictionary = g.haunts.HOMES[key]
	return {"id": "home:" + key, "type": "after", "after_of": key, "home": key, "stray": true, "illegal": false, "foe": "bandit", "tier": 1, "reward": 0,
		"seed": hash("after:" + key) & 0x7fffffff, "theme": str(h.theme), "wi": g.haunts.planet(key), "name": str(h.name), "site": str(h.name), "desc": ""}

## What the site's screen says (derelict.gd objective_text(), update_near()).
static func text(m: Dictionary, done: bool) -> String:
	if m.has("after_of"):
		return str(m.site)
	return "%s is dead. Leave when you are ready" % str(m.boss) if done else "%s lives here. Take them down, or turn back" % str(m.boss)

static func way_out(done: bool) -> String:
	return " Leave" + ("" if done else " (they will still be here)")

# ------------------------------------------------------------------ round it

func boats(key: String) -> Array:
	if g.haunts.fear >= 1.0:
		return []
	return g.haunts.fleet(key, OF[key].later if dead(key) else OF[key].boats, 2 if dead(key) else 1)

func hail(key: String) -> bool:
	var row: Dictionary = OF[key]
	var l: Array = row.fight if g.haunts.fear > 0.3 else row.after if dead(key) else row.before
	var r: Dictionary = row.later_who if dead(key) else g.haunts.HOMES[key].radio
	g.comms.say(str(r.who), str(r.from), str(l[hailed % l.size()]), COL, false, true, "", g.haunts._face(r))
	hailed += 1
	return true

## The Gravekeeper's bell and the Brood Warden's lullaby come over your radio, and so does the king.
func step(_dt: float):
	var key := here()
	if key == "" or dead(key):
		return
	var far: float = g.S.player.distance_to(g.haunts.spot(key))
	if HEARD.has(key):
		var h: Array = HEARD[key]
		if g.time - tick >= float(h[1]) and far < float(h[2]):
			tick = g.time
			g.audio.play(str(h[0]), Vector2.ZERO, lerpf(-5.0, -30.0, sqrt(far / float(h[2]))))
	elif key == "king" and spoken < VOICE.size() and far < VOICE_FAR and g.time - tick >= VOICE_T and g.haunts._quiet():
		tick = g.time
		g.comms.say("A voice", "No name, no call sign", VOICE[spoken], g.haunts.HOMES.king.col)
		spoken += 1

## What drifts out there: [model, from its middle, turned, size, light (or none), how strong].
## The line of it leads in from the station's side.
func drift(key: String) -> Array:
	var out: Array = []
	var home: Vector2 = g.haunts.spot(key)
	var ring: Dictionary = g.rocks.ring(g.haunts.planet(key))
	var in_: Vector2 = ((ring.c as Vector2) - home).normalized()      # towards the belt
	var side := in_.orthogonal()
	var gone := dead(key)
	match key:
		"ivy":
			for i in range(0 if gone else 9):
				var p := in_ * (330.0 + i * 175.0) + side * sin(i * 0.75) * 120.0
				out.append(["vx_ivy_box", p, 0.5 * sin(i * 2.1) + in_.angle(), 1.5, RED, 0.8])
				out.append(["vx_ivy_lantern", p + Vector2(20, 6), 0.0, 1.3])
		"dax":
			for q in [] if gone else [["mule", 620.0, -190.0, 0.9], ["packhorse", 960.0, 170.0, 2.7], ["bullock", 1330.0, -120.0, 4.4]]:
				var p := in_ * float(q[1]) + side * float(q[2])
				out.append(["vx_ship_" + str(q[0]), p, float(q[3]), 0.8, RED, 0.5])
				for i in range(3):
					out.append(["vx_junk_bit_%d" % i, p + Vector2.from_angle(i * 2.2 + float(q[3])) * (90.0 + i * 14.0), i * 1.3, 1.2])
				out.append(["vx_junk_container", p + Vector2.from_angle(float(q[3]) + 0.8) * 120.0, float(q[3]) + 0.4, 1.0])
		"tinman":
			for q in [] if gone else [["junk_truss", 430.0, 150.0], ["junk_hab", 640.0, -170.0], ["junk_plate_b", 840.0, 130.0], ["junk_truss", 1080.0, -90.0], ["junk_tank", 1300.0, 160.0]]:
				out.append(["vx_" + str(q[0]), in_ * float(q[1]) + side * float(q[2]), float(q[1]) * 0.01, 1.7])
			for i in range(0 if gone else 22):          # slag, cooling the further it has drifted
				var hot := 1.0 - i / 23.0
				out.append(["vx_tin_slag_%d" % (0 if i < 4 else 1 if i < 9 else 2), in_ * (270.0 + i * 56.0) + side * (sin(i * 1.7) * 34.0 + sin(i * 0.4) * 50.0), i * 1.1, 0.42 + 0.3 * absf(sin(i * 2.3)), Color(1.0, 0.30 + 0.32 * hot, 0.10), 0.2 + 0.6 * hot])
		"keeper":
			for i in range(0 if gone else 8):           # what is left of the boats that went to look
				out.append(["vx_junk_" + ["plate_a", "bit_1", "truss", "bit_3", "hab", "bit_4", "plate_b", "bit_5"][i], in_ * (420.0 + i * 130.0) + side * sin(i * 2.4) * 210.0, i * 0.9, 1.3])
		"greenwing":                                  # a lane of lamps in to her door, and who followed it
			for i in range(5 if gone else 9):
				for sd in [-1.0, 1.0] if not gone else [1.0 if i % 2 == 0 else -1.0]:
					out.append(["vx_hm_buoy_ok" if gone else "vx_hm_buoy", in_ * (360.0 + i * (260.0 if gone else 150.0)) + side * sd * (150.0 - i * 4.0), 0.0, 1.0, WARM if gone else Color(0.20, 1.0, 0.45), 1.5 if gone else 2.4])
			for q in [] if gone else [["junk_hab", 520.0, -290.0], ["junk_engine", 760.0, 300.0], ["junk_plate_a", 980.0, -260.0], ["junk_panel", 1210.0, 250.0]]:
				out.append(["vx_" + str(q[0]), in_ * float(q[1]) + side * float(q[2]), float(q[1]) * 0.013, 1.3])
		"marshal":                                    # shot once each, and the glass that bent it
			for q in [] if gone else [["holed_0", 560.0, -210.0, 0.7], ["holed_1", 900.0, 190.0, 2.4], ["holed_0", 1290.0, -130.0, 4.0]]:
				out.append(["vx_hm_" + str(q[0]), in_ * float(q[1]) + side * float(q[2]), float(q[3]), 1.0])
			for i in range(0 if gone else 26):
				var p := in_ * (300.0 + i * 43.0) + side * (sin(i * 2.2) * 150.0 + sin(i * 0.5) * 60.0)
				out.append(["vx_marsh_shard", p, i * 1.7, 1.0 + 0.5 * absf(sin(i * 1.3))] + ([Color(0.62, 0.90, 1.0), 0.55 + 0.45 * absf(sin(i * 3.1))] if i % 3 == 0 else []))
		"king":                                       # pieces of his station, and the ones who never got to the door
			for i in range(0 if gone else 7):
				out.append(["vx_junk_" + ["hab", "truss", "dish", "plate_b", "hab", "arc", "truss"][i], in_ * (440.0 + i * 160.0) + side * sin(i * 1.9) * 260.0, i * 0.8, 1.6])
			for i in range(0 if gone else 6):
				var p := in_ * (380.0 + i * 170.0) + side * sin(i * 2.7 + 1.0) * 110.0
				out.append(["vx_king_husk_%d" % (i % 2), p, (-p).angle(), 1.3, Color(0.72, 0.42, 1.0), 0.7])
		"warden":                                     # what fell out of the hatch
			for i in range(0 if gone else 6):
				out.append(["vx_vh_pod", Vector2.LEFT.rotated(sin(i * 2.3) * 0.2) * (190.0 + i * 95.0), i * 1.1, 1.5, Color(1.0, 0.28, 0.24), 0.8])
		"vale":
			pass
	return out

func draw_voxel(v):
	var key := here()
	if key == "":
		return
	var at: Vector2 = g.haunts.spot(key)
	if not g.drawer.visible(at, 2300.0):
		return
	var none := Color(0, 0, 0, 1)
	var i := 0
	for x in drift(key):
		i += 1
		var p: Vector2 = at + (x[1] as Vector2) + Vector2(sin(g.time * 0.23 + i * 1.9), cos(g.time * 0.19 + i)) * 5.0
		if not g.drawer.visible(p, 140.0) or not v.has_sprite(x[0]):
			continue
		if str(x[0]).begins_with("vx_hm_buoy"):         # a lamp that is really lit
			Energy.orb(v, p, 7.0, v.energy(x[4]), float(g.time) + i * 1.7, 26.0, p.y + 1.0)
		v.put(x[0], p, float(x[2]) + 0.07 * sin(g.time * 0.13 + i), float(x[3]), none, 0.0, p.y)
		if x.size() > 4:
			var beat := 1.0 if key != "dax" else float(fmod(g.time + i * 0.4, 1.6) < 0.25)      # the last of their batteries
			if beat > 0.0:
				v.add_light(p + Vector2(0, 14), 18.0, 95.0, x[4], float(x[5]) * (0.9 + 0.1 * sin(g.time * 5.0 + i)))
	if in_base(key) and str(g.ground.active().get("warbase", "")) == "":
		_hatch(v, str(g.haunts.HOMES[key].base), at, dead(key))
	g.haunts.draw_fleet(v, key, boats(key))

## The way in at the tail of a war base: lit from inside while somebody tends what is in there.
func _hatch(v, fac: String, at: Vector2, dark: bool):
	if not dark:
		var k := 0.75 + 0.25 * sin(g.time * 1.3)              # it breathes with the song
		g.wjobs.way_in(v, fac, at)
		v.add_light(at + Vector2(-20, 10), 34.0, 420.0, SONG, 1.7 * k)
		Energy.orb(v, at + Vector2(34, 0), 26.0 * k, v.energy(SONG), float(g.time), 12.0, at.y + 60.0)
	elif v.has_sprite("vx_wb_hatch_" + fac):
		v.put("vx_wb_hatch_" + fac, at + Vector2(95, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, at.y)
