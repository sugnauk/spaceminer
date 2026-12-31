extends RefCounted
## The logbook (g.logbook): what each of your ships and guns has been through.
## Where you got it, the jobs you did with it, its big fights, when it was lost
## and when it was mended. The page is ui/logbook_page.gd (Ship > Logbook).
##
##  * A ship is written up by its hull, as mastery is: spare copies share a
##    book. A rented ship has none.
##  * A gun carries the number of its book (`log` in its dictionary), so the
##    book goes where the gun goes: wall, pack, floor, body box. The gun in
##    your hands gets what you do with it; a job on foot goes to the gun that
##    put down the most (_job), or the one in hand if none did.
##  * Everything adds to the tallies (`n`, `jobs` by kind). Only what is worth
##    reading gets a line: a first of its kind, a hard or story job, a round
##    number (ROUND), a fight that was big (_big), a boss, a loss.
##  * A book holds MOST lines. When it is full the oldest of the least
##    important kind goes (WEIGHT); the first line, where you got it, stays.
##
## Store logbook: {begun, next, ships {hull: book}, guns {number: book}}.
## A book: {n {downs, jobs, big, lost, mended, mins, bosses}, jobs {kind: n}, log [line]}.
## A line: {k (WEIGHT), t (unix time, 0: before books were kept), at, s, m (model, "": by kind)}.
##
## Something new worth a line: ship_line() or gun_line() from where it happens.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Museum := preload("res://src/careers/museum.gd")
const Leaders := preload("res://src/onfoot/ringleaders.gd")
const FStyle := preload("res://src/factions/faction_style.gd")

const WEIGHT := {"mend": 0, "job": 1, "fight": 2, "back": 3, "lost": 4, "battle": 4, "boss": 5, "got": 9}
const MOST := 40
const GUNS := 80                 # gun books kept before those of guns long gone are thrown out
const SWEEP := 4.0               # s between looks at what you own
const QUIET := 12.0              # s without a ship shot down, and the fight is over
const BIG_N := 3                 # ships in one fight, or
const BIG_CLS := ["destroyer", "cruiser", "battleship", "carrier", "dreadnought"]
const CLOSE := 0.25              # or this little of your hull left
const HARD := 3                  # the grade (0-4) from which any job is worth a line
const HOLED := 0.2               # of the hull gone for good before a repair is
const ROUND := [10, 25, 50, 100, 250, 500, 1000, 2500, 5000]
const SIDES := {"concord": "the Concord", "rust": "the Rustbanner Clans", "vharr": "the Vharr", "pirate": "pirates", "pirates": "pirates", "bandits": "bandits", "police": "the police"}
const RANK := ["fighter", "interceptor", "gunship", "corvette", "frigate", "destroyer", "cruiser", "carrier", "battleship", "dreadnought"]

## Jobs the bus tells of: [museum.gd WORKS, what the line calls it]. Board jobs
## and work on foot come through board_job() and foot_job().
const KINDS := {"haul": ["cargo", "Cargo run"], "convoy": ["escort", "Convoy escort"], "escort": ["escort", "Freighter escort"], "bounty": ["bounty", "Outlaw bounty"],
	"prize": ["bounty", "Prize taken"], "runner": ["bounty", "Runner raid"], "outlaw": ["bounty", "Wanted outlaw"], "heist": ["heist", "Heist"],
	"rescue": ["rescue", "Rescue"], "site": ["fight", "Pirate site cleared"], "plot": ["mining", "Mining contract"], "boarding": ["salvage", "Ship boarded"]}

var g
var store_key := "logbook"
var wait := 0.0
var flying := -1                 # the ship you flew a moment ago: a lost one is out of your hands when the news comes
var fight := {}                  # going on now: {hull, n, cls {}, low, wi, idle}
var tally := {}                  # gun number -> put down on this job
var seen = null                  # the save these belong to
var how := ""                    # how the next gun gets to you ("bought", "made"), set by whoever hands it over

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"begun": false, "next": 1, "ships": {}, "guns": {}}

func st() -> Dictionary:
	return g.stores.section(self)

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.contract.connect(_on_contract)

func clear():
	fight = {}
	tally = {}
	flying = -1
	how = ""
	wait = 0.0

# ------------------------------------------------------------------ books

static func _new() -> Dictionary:
	return {"n": {}, "jobs": {}, "log": []}

func ship(i: int) -> Dictionary:
	var b: Dictionary = st().ships
	if not b.has(str(i)):
		b[str(i)] = _new()
	return b[str(i)]

func has_ship(i: int) -> bool:
	return st().ships.has(str(i))

## A gun's book. One that has none yet gets it here.
func gun(gd: Dictionary) -> Dictionary:
	var id := str(int(gd.get("log", 0)))
	if id == "0" or not st().guns.has(id):
		id = str(int(st().next))
		st().next = int(id) + 1
		gd["log"] = int(id)
		st().guns[id] = _new()
	return st().guns[id]

func has_gun(gd: Dictionary) -> bool:
	return st().guns.has(str(int(gd.get("log", 0))))

static func num(b: Dictionary, k: String) -> int:
	return int(b.n.get(k, 0))

static func _add(b: Dictionary, k: String, n := 1) -> int:
	b.n[k] = int(b.n.get(k, 0)) + n
	return int(b.n[k])

## at: where, "" for the planet you are at. t: unix time, -1 for now.
func _line(b: Dictionary, k: String, s: String, at := "", m := "", t := -1):
	var e := {"k": k, "t": int(Time.get_unix_time_from_system()) if t < 0 else t, "at": at if at != "" or t == 0 else here(), "s": s}
	if m != "":
		e.m = m
	var l: Array = b.log
	if k == "got":
		l.push_front(e)
	else:
		l.append(e)
	while l.size() > MOST:
		var worst := 1
		for i in range(1, l.size() - 1):          # never what was just written
			if int(WEIGHT.get(str(l[i].k), 1)) < int(WEIGHT.get(str(l[worst].k), 1)):
				worst = i
		l.remove_at(worst)

func ship_line(k: String, s: String, at := "", m := ""):
	if _mine(int(g.S.hull_id)):
		_line(ship(int(g.S.hull_id)), k, s, at, m)

func gun_line(k: String, s: String, at := "", m := ""):
	var gd := hand()
	if not gd.is_empty():
		_line(gun(gd), k, s, at, m)

func _mine(i: int) -> bool:
	return i >= 0 and g.S.hull_owned.has(i) and not g.purchases.rentals.is_rented(i)

## The gun in your hands, {} for none of your own.
func hand() -> Dictionary:
	return {} if g.personal.st().guns.is_empty() else g.personal.gun()

func here() -> String:
	return planet(int(g.S.current))

func planet(wi: int) -> String:
	return str(g.db.planets[wi].name) if wi >= 0 and wi < g.db.planets.size() else ""

static func many(n: int, one: String, more: String) -> String:
	return "%d %s" % [n, one if n == 1 else more]

# ------------------------------------------------------------ getting them

## Hull i is yours. way: how, as the line says it.
func came(i: int, way: String, at := ""):
	if not has_ship(i):
		_line(ship(i), "got", way, at)

## A gun was handed to you. One with a book already only changed places.
func gun_came(gd: Dictionary):
	var w := how
	how = ""
	if has_gun(gd):
		return
	var m: Dictionary = g.ground.active()
	var place := str(m.get("site", "")) if g.scenes.in_mode() else ""
	var s: String = {"bought": "Bought new.", "made": "Built at your own bench."}.get(w, "Found it on a job." if place != "" else "Yours from here on.")
	_line(gun(gd), "got", s, place if w == "" else "")

## Every gun of yours that can be looked at, with where it is: [[gun, place]].
func guns() -> Array:
	var out: Array = []
	for e in [[g.loadout.equipped(), "On you"], [g.loadout.stowed(), "In your pack"], [g.gear.rack(), "On your ship's weapon wall"], [g.home.guns(), "In your armoury"]]:
		for gd in e[0]:
			if gd is Dictionary:
				out.append([gd, e[1]])
	return out

func step(dt: float):
	if g.S.is_empty():
		return
	if not is_same(seen, g.S):       # another game was loaded or begun
		clear()
		seen = g.S
	var i := int(g.S.hull_id)
	if not fight.is_empty():
		if i != int(fight.hull):
			_fight_over()
		else:
			fight.low = minf(float(fight.low), hull_left())
			fight.idle = float(fight.idle) + dt
			if float(fight.idle) > QUIET:
				_fight_over()
	flying = i
	if not g.scenes.in_mode() and _mine(i):
		ship(i).n["mins"] = float(ship(i).n.get("mins", 0.0)) + dt / 60.0
	wait -= dt
	if wait <= 0.0:
		wait = SWEEP
		look_round()

func hull_left() -> float:
	return g.combat.flag_hp() / maxf(1.0, g.combat.flag_max())

## Give a book to whatever has none. The first time that is all you own.
func look_round():
	var old := not bool(st().begun)
	var fresh: bool = old and float(g.S.get("play_time", 0.0)) < 60.0
	for h in g.S.hull_owned:
		var i := int(h)
		if not _mine(i) or (has_ship(i) and not ship(i).log.is_empty()):
			continue
		if fresh:
			_line(ship(i), "got", "The ship you started with.")
		elif old:
			var was: Dictionary = g.museum.st().got.get("ships:" + str(g.db.hull(i).key), {})
			if int(was.get("t", 0)) > 0:           # the museum has kept the day
				_line(ship(i), "got", "Joined your fleet, by the museum's records.", planet(int(was.wi)), "", int(was.t))
			else:
				_line(ship(i), "got", "Already yours when this book was begun.", "", "", 0)
		else:
			_line(ship(i), "got", "Joined your fleet.")
	for e in guns():
		if not has_gun(e[0]):
			var b := gun(e[0])
			if fresh:
				_line(b, "got", "The gun you started with.")
			elif old:
				_line(b, "got", "Already yours when this book was begun.", "", "", 0)
			else:
				_line(b, "got", "Yours from here on.")
	st().begun = true
	_tidy()

## Throw out the books of guns that are gone, once there are too many.
func _tidy():
	var b: Dictionary = st().guns
	if b.size() <= GUNS:
		return
	var kept := {}
	for e in guns():
		kept[str(int(e[0].get("log", 0)))] = true
	for id in lying():
		kept[id] = true
	for id in b.keys():
		if b.size() > GUNS and not kept.has(id):
			b.erase(id)

## Books of guns you left somewhere and can still fetch.
func lying() -> Array:
	var out: Array = []
	var lists: Array = g.loadout.boxes().map(func(x): return x.items) + g.dropped.st().keep.values() + g.dropped.areas.values() + [g.once.st().owed]
	for l in lists:
		for it in l:
			if it is Dictionary and it.get("gd") is Dictionary:
				out.append(str(int(it.gd.get("log", 0))))
	return out

# ------------------------------------------------------------------- jobs

func _kind_of(key: String) -> String:
	for w in Museum.WORKS:
		if (Museum.WORKS[w].keys as Array).any(func(k): return key.begins_with(k) if str(k).ends_with(":") else key == k):
			return w
	return "fight"

func _job(b: Dictionary, kind: String, what: String, grade: int, pay: float, at := "", story := false):
	var n := _add(b, "jobs")
	b.jobs[kind] = int(b.jobs.get(kind, 0)) + 1
	var paid := " Paid ₢%s." % g.fmt(pay) if pay > 0.0 else ""
	var m := "vx_find_tags" if kind == "bounty" else str(Museum.WORKS[kind].model)
	if n in ROUND:
		_line(b, "job", "Job number %d: %s.%s" % [n, what, paid], at, m)
	elif int(b.jobs[kind]) == 1:
		_line(b, "job", "First job of its kind: %s.%s" % [what, paid], at, m)
	elif story or grade >= HARD:
		_line(b, "job", "%s: %s.%s" % ["A job for the story" if story else "A hard job", what, paid], at, m)

## A mission off a board in space (economy.complete).
func board_job(o: Dictionary, pay: float):
	var i := int(g.S.hull_id)
	if _mine(i):
		var key: String = g.jobs.log_key(o)
		_job(ship(i), _kind_of(key), g.mlog.type_name(key), int(o.get("tier", 0)), pay, "", o.has("story"))

## A contract on foot is done (ground.complete).
func foot_job(m: Dictionary, pay: float):
	var best := {}
	for e in guns():
		var n := int(tally.get(int(e[0].get("log", 0)), 0))
		if n > int(tally.get(int(best.get("log", 0)), 0)):
			best = e[0]
	tally = {}
	if best.is_empty():
		best = hand()
	if not best.is_empty():
		var key: String = g.ground.log_key(m)
		_job(gun(best), _kind_of(key), g.mlog.type_name(key), int(m.get("tier", 1)) - 1, pay, str(m.get("site", "")), m.has("story_job"))

func _on_contract(info: Dictionary):
	var i := int(g.S.hull_id)
	var kind := str(info.get("kind", ""))
	if str(info.get("state", "")) != "done" or not KINDS.has(kind) or not _mine(i):
		return
	var road := str(info.get("id", "")).begins_with("tev:")
	_job(ship(i), "fight" if road else str(KINDS[kind][0]), "Raiders beaten off" if road else str(KINDS[kind][1]), int(info.get("grade", 0)), float(info.get("pay", 0.0)))

# ----------------------------------------------------------------- fights

func _on_destroyed(info: Dictionary):
	var who := str(info.get("who", ""))
	if who == "player":
		_lost(str(info.get("by", "")))
		return
	if who == "you" or str(info.get("by", "")) != "you" or str(info.get("cls", "")) == "pdturret":
		return
	var i := int(g.S.hull_id)
	if not _mine(i):
		return
	var n := _add(ship(i), "downs")
	if n in ROUND and n >= 50:
		_line(ship(i), "fight", "Ship number %d shot down." % n, "", _model(who, str(info.cls)))
	if g.battle.live(g.battle.cur) and int(info.get("ev", -1)) >= 0:
		return                               # a fleet battle is written up when it ends
	if fight.is_empty():
		fight = {"hull": i, "n": 0, "cls": {}, "who": {}, "low": hull_left(), "wi": int(info.get("wi", g.S.current))}
	fight.n = int(fight.n) + 1
	fight.cls[str(info.cls)] = int(fight.cls.get(str(info.cls), 0)) + 1
	fight.who[who] = int(fight.who.get(who, 0)) + 1
	fight.idle = 0.0

static func _big(f: Dictionary) -> bool:
	return int(f.n) >= BIG_N or float(f.low) <= CLOSE or BIG_CLS.any(func(c): return f.cls.has(c))

static func _model(fac: String, cls: String) -> String:
	return str(FStyle.SHIPS.get(fac, FStyle.SHIPS.you).get(cls, FStyle.SHIPS.you.get(cls, "vx_war_fighter")))

func _fight_over():
	var f := fight
	fight = {}
	var i := int(f.hull)
	if not _big(f) or not _mine(i):
		return
	var top := ""
	for c in f.cls:
		if top == "" or RANK.find(c) > RANK.find(top):
			top = c
	var who := str(f.who.keys()[0])
	for w in f.who:
		if int(f.who[w]) > int(f.who[who]):
			who = w
	var s := "Shot down %s." % (_a(top) if int(f.n) == 1 else "%d ships" % int(f.n) + (", the biggest %s" % _a(top) if RANK.find(top) >= RANK.find("frigate") else ""))
	if float(f.low) <= 0.5:
		s += " Down to %d%% of the hull at the worst of it." % maxi(1, roundi(float(f.low) * 100.0))
	_add(ship(i), "big")
	_line(ship(i), "fight", s, planet(int(f.wi)), _model(who, top))

static func _a(w: String) -> String:
	return ("an " if w.left(1) in ["a", "e", "i", "o", "u"] else "a ") + w

## A fleet battle you fought in is over (fleet_battle.finish).
func battle(e: Dictionary, win: String):
	if not bool(e.get("joined", false)) or not _mine(int(g.S.hull_id)):
		return
	var n := int(e.get("kills", 0))
	_add(ship(int(g.S.hull_id)), "big")
	ship_line("battle", "Fought for %s in a fleet battle, and %s.%s" % [side(str(e.ally)), "won" if win == str(e.ally) else "lost",
		" Shot down %s." % many(n, "ship", "ships") if n > 0 else ""], planet(int(e.wi)), _model(str(e.foe), "battleship"))

## A side as a sentence says it.
func side(f: String) -> String:
	return str(SIDES.get(f, g.factions.def(f).get("name", f)))

func _lost(by: String):
	var i := flying if flying >= 0 else int(g.S.hull_id)
	fight = {}
	if not _mine(i):
		return
	_add(ship(i), "lost")
	var who: String = "a collision" if by == "collision" else side(by) if by != "" else "enemy fire"
	_line(ship(i), "lost", "Lost to %s.%s" % [who, "" if g.ownership.is_starter(i) else " The insurers built you another."])

## All her damage is mended at once (damage.repaired). scar: how much of the
## hull was gone, holes: how many there were.
func mended(scar: float, holes: int):
	if scar < HOLED or not _mine(int(g.S.hull_id)):
		return
	_add(ship(int(g.S.hull_id)), "mended")
	ship_line("mend", "Mended: %d%% of the hull rebuilt%s." % [roundi(scar * 100.0), ", %s plated over" % many(holes, "hole", "holes") if holes > 0 else ""])

# ---------------------------------------------------------------- on foot

## You put somebody down (derelict.hurt_enemy). blast: by an explosion, which
## counts for the gun only if it is one that makes them.
func felled(e: Dictionary, blast: bool):
	var gd := hand()
	if gd.is_empty() or e.has("target"):
		return
	if blast and not e.get("boss", false) and float(g.personal.gun_stats(gd).get("blast", 0.0)) <= 0.0:
		return
	var b := gun(gd)
	var n := _add(b, "downs")
	tally[int(gd.log)] = int(tally.get(int(gd.log), 0)) + 1
	if n in ROUND and n >= 50:
		_line(b, "fight", "Number %d put down with it." % n, str(g.ground.active().get("site", "")))
	if e.has("leader"):
		_add(b, "bosses")
		_line(b, "boss", "Beat %s." % str(e.leader), str(g.ground.active().get("site", "")), "helmet:" + str(Leaders.ROSTER.get(str(e.leader), {}).get("set", "marine")))

## A boss that dies once died (once.kill): the giants of space by your ship,
## outlaws and giant beasts by the gun in your hands.
func boss(id: String):
	var deep: bool = g.once.space(id)
	var m := str(Museum.DEEP[id].model) if deep and Museum.DEEP.has(id) else ("vx_pd_boss_" if g.once.outlaw(id) else "vx_gb_trophy_") + id
	if not ResourceLoader.exists("res://assets/voxel/%s.png" % m):
		m = "vx_find_tags"
	var s := "Killed %s." % (g.once.name_of(id) if g.once.outlaw(id) else "the " + str(g.once.name_of(id)).trim_prefix("The "))
	if deep:
		if _mine(int(g.S.hull_id)):
			_add(ship(int(g.S.hull_id)), "bosses")
		ship_line("boss", s, "", m)
	elif not hand().is_empty():
		_add(gun(hand()), "bosses")
		gun_line("boss", s, "", m)

## You took your things out of a body box (loadout.recover).
func fetched(box: Dictionary, had: Array):
	for e in guns():
		if had.has(int(e[0].get("log", 0))):
			_line(gun(e[0]), "back", "You died, and came back for it.", str(box.get("site", "")))

## The numbers of the guns in a list of container items.
static func numbers(items: Array) -> Array:
	return items.filter(func(it): return it.get("gd") is Dictionary and int(it.gd.get("log", 0)) > 0).map(func(it): return int(it.gd.log))

# --------------------------------------------------------------- the page

## How much a book has been through, to put the most used first.
static func worn(b: Dictionary) -> float:
	return num(b, "jobs") * 5.0 + num(b, "downs") + num(b, "big") * 5.0 + num(b, "bosses") * 20.0 + float(b.n.get("mins", 0.0)) * 0.1
