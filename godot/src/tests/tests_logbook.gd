extends RefCounted
## What your ships and guns have been through (careers/logbook.gd) and its page (ui/logbook_page.gd).

const Book := preload("res://src/careers/logbook.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_logbook_start, test_logbook_ships, test_logbook_fights, test_logbook_guns, test_logbook_full, test_logbook_page]

func _said(b: Dictionary, what: String) -> bool:
	return (b.log as Array).any(func(l): return str(l.s).contains(what))

func test_logbook_start():
	var lb = g.logbook
	var i := int(g.S.hull_id)
	lb.step(5.0)
	ok(_said(lb.ship(i), "started with") and lb.ship(i).log.size() == 1, "a new game: the ship you started with")
	ok(lb.guns().all(func(e): return lb.has_gun(e[0]) and _said(lb.gun(e[0]), "started with")), "and the guns")
	# a save from before there were books
	g.S.erase("logbook")
	g.S.play_time = 9000.0
	g.S.hull_owned.append(5)
	g.museum.st().got["ships:" + str(g.db.hull(5).key)] = {"t": 1700000000, "wi": 1}
	for e in lb.guns():
		e[0].erase("log")
	g.stores.migrate(g.S, 0)
	lb.step(5.0)
	ok(_said(lb.ship(i), "Already yours") and int(lb.ship(i).log[0].t) == 0, "an older save: no day is made up")
	ok(int(lb.ship(5).log[0].t) == 1700000000 and str(lb.ship(5).log[0].at) == lb.planet(1), "but the museum's is used")
	ok(lb.guns().all(func(e): return _said(lb.gun(e[0]), "Already yours")), "guns too")
	var s: Dictionary = JSON.parse_string(JSON.stringify(g.S.logbook))
	g.S.logbook = s
	ok(_said(lb.ship(5), "museum") and lb.has_gun(lb.guns()[0][0]), "it reads the same from a save file")

func test_logbook_ships():
	var lb = g.logbook
	lb.step(5.0)
	g.S.credits = 1.0e9
	g.progress.open_system(0)
	var i := 5
	lb.came(i, "Bought new for ₢1.", "Somewhere")
	g.S.hull_owned.append(i)
	g.S.hull_id = i
	g.ship.compute()
	lb.step(5.0)
	ok(lb.ship(i).log.size() == 1, "it is only written up once")
	for n in range(10):
		g.bus.emit_event("contract", {"id": "haul:%d" % n, "kind": "haul", "state": "done", "grade": 0})
	var b: Dictionary = lb.ship(i)
	ok(Book.num(b, "jobs") == 10 and int(b.jobs.cargo) == 10, "ten cargo runs are counted")
	ok(b.log.size() == 3 and _said(b, "First job of its kind: Cargo run") and _said(b, "Job number 10"), "the first and the tenth have a line")
	g.bus.emit_event("contract", {"id": "haul:99", "kind": "haul", "state": "failed"})
	g.bus.emit_event("contract", {"id": "ground:1", "kind": "ground", "state": "done"})
	ok(Book.num(b, "jobs") == 10, "a failed one and work on foot don't count for a ship")
	lb.board_job({"kind": "salvage", "tier": 4, "faction": "concord"}, 5000.0)
	ok(int(b.jobs.salvage) == 1 and _said(b, "Salvage. Paid ₢"), "a mission off the board does")
	lb.mended(0.05, 0)
	ok(Book.num(b, "mended") == 0, "a scratch is not worth a line")
	lb.mended(0.4, 2)
	ok(_said(b, "40% of the hull rebuilt, 2 holes plated over"), "a wreck is")
	g.S.hull_id = int(g.db.starter)      # the insurers have her: you are in the next one when the news comes
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": g.S.player, "wi": int(g.S.current), "by": "vharr"})
	ok(Book.num(b, "lost") == 1 and _said(b, "Lost to") and Book.num(lb.ship(int(g.db.starter)), "lost") == 0, "the ship that went down has the loss, not the next")
	g.purchases.rentals.st().active = {"hull": 7}
	g.S.hull_owned.append(7)
	lb.look_round()
	ok(not lb.has_ship(7), "a rented ship has no book")
	g.purchases.rentals.st().active = {}

func _down(cls: String, who := "vharr", ev := -1):
	g.bus.emit_event("ship_destroyed", {"who": who, "cls": cls, "p": g.S.player, "wi": int(g.S.current), "by": "you", "ev": ev})

func test_logbook_fights():
	var lb = g.logbook
	lb.step(5.0)
	var b: Dictionary = lb.ship(int(g.S.hull_id))
	_down("fighter")
	lb.step(Book.QUIET + 1.0)
	ok(Book.num(b, "downs") == 1 and Book.num(b, "big") == 0 and b.log.size() == 1, "one fighter is only counted")
	for c in ["fighter", "fighter", "cruiser", "gunship"]:
		_down(c)
		lb.step(2.0)
	ok(b.log.size() == 1, "nothing is written while the fight goes on")
	lb.step(Book.QUIET + 1.0)
	ok(Book.num(b, "big") == 1 and _said(b, "Shot down 4 ships, the biggest a cruiser."), "a big one is written up when it is quiet")
	ok(str(b.log[-1].m) == "vx_vharr_cruiser", "with a picture of the biggest")
	g.S.flag_hp = g.combat.flag_max() * 0.1
	_down("fighter")
	g.S.flag_hp = g.combat.flag_max()
	lb.step(Book.QUIET + 1.0)
	ok(_said(b, "Down to 10% of the hull"), "a close call counts as big")
	lb.battle({"joined": false, "ally": "concord", "foe": "vharr", "kills": 3, "wi": 0}, "concord")
	lb.battle({"joined": true, "ally": "concord", "foe": "vharr", "kills": 3, "wi": 0}, "concord")
	ok(b.log.filter(func(l): return l.k == "battle").size() == 1 and _said(b, "Fought for the Concord in a fleet battle, and won. Shot down 3 ships."), "a fleet battle you fought in")
	var before: int = b.log.size()
	lb.boss("moon")
	ok(b.log.size() == before + 1 and str(b.log[-1].k) == "boss", "a giant of space is your ship's")

func test_logbook_guns():
	var lb = g.logbook
	lb.step(5.0)
	g.S.credits = 1.0e6
	g.loadout.stowed().clear()
	g.personal.st().guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var gd: Dictionary = g.personal.gun()
	for n in range(3):
		lb.felled({}, false)
	lb.felled({}, true)
	var b: Dictionary = lb.gun(gd)
	ok(Book.num(b, "downs") == 3, "three put down, and a grenade's work is not the rifle's")
	lb.felled({"target": "a"}, false)
	ok(Book.num(b, "downs") == 3, "targets on a range don't count")
	g.personal.st().gun = 1
	lb.felled({"boss": true, "leader": "Old Pell"}, false)
	ok(_said(lb.gun(g.personal.gun()), "Beat Old Pell."), "a ringleader is written up")
	lb.foot_job({"type": "clear", "tier": 2, "site": "Old Tether", "wi": 0}, 900.0)
	ok(Book.num(b, "jobs") == 1 and str(b.log[-1].at) == "Old Tether" and Book.num(lb.gun(g.personal.gun()), "jobs") == 0, "the job goes to the gun that did the most")
	ok(lb.tally.is_empty(), "and the next starts from nothing")
	lb.boss("dax")
	ok(_said(lb.gun(g.personal.gun()), "Dax Hollow"), "an outlaw is the gun's")
	# on the wall and back it is the same gun, bought and found ones are new
	var id := int(gd.log)
	g.personal.st().gun = 0
	ok(g.home.gun_to_base(0) and g.home.gun_from_base(g.home.guns().size() - 1), "it hangs in the armoury and comes back")
	ok(lb.guns().any(func(e): return int(e[0].log) == id) and _said(b, "Yours from here on.") == false or b.log.filter(func(l): return l.k == "got").size() <= 1, "with its own book")
	g.personal.buy_gun("shotgun", 0, 10.0)
	var shot: Array = lb.guns().filter(func(e): return str(e[0].key) == "shotgun")
	ok(not shot.is_empty() and _said(lb.gun(shot[0][0]), "Bought new."), "a bought gun says so")
	# you die with it, and come back for it
	var box: Dictionary = g.loadout.make_box("test", "Old Tether", 0, Vector2.ZERO)
	ok(not lb.guns().any(func(e): return int(e[0].get("log", 0)) == id) and lb.lying().has(str(id)), "it lies in your body box")
	g.loadout.recover(box)
	ok(lb.guns().any(func(e): return int(e[0].get("log", 0)) == id) and _said(lb.gun(lb.guns().filter(func(e): return int(e[0].get("log", 0)) == id)[0][0]), "came back for it"), "and says you came back")

func test_logbook_full():
	var lb = g.logbook
	lb.step(5.0)
	var b: Dictionary = lb.ship(int(g.S.hull_id))
	lb.ship_line("boss", "A boss.")
	for n in range(200):
		lb.ship_line("mend" if n % 2 else "job", "Line %d." % n)
	ok(b.log.size() == Book.MOST, "a book holds %d lines" % Book.MOST)
	ok(str(b.log[0].k) == "got" and _said(b, "A boss."), "where you got it and the bosses stay")
	ok(_said(b, "Line 199."), "and so does the newest")
	for n in range(Book.GUNS + 20):
		lb.gun({"key": "pistol", "r": 0})
	lb.look_round()
	ok(lb.st().guns.size() == Book.GUNS and lb.guns().all(func(e): return lb.has_gun(e[0])), "books of guns long gone are thrown out, yours are not")
	ok(JSON.stringify(b).length() < 8000, "a full book is small: %d letters" % JSON.stringify(b).length())

func test_logbook_page():
	var lb = g.logbook
	g.S.hull_owned.append(5)
	lb.step(5.0)
	for n in range(6):
		g.bus.emit_event("contract", {"id": "haul:%d" % n, "kind": "haul", "state": "done", "grade": 0})
	g.ui.open("logbook")
	var words := func() -> Array: return g.ui.body.find_children("*", "Label", true, false).map(func(l): return str(l.text))
	var w: Array = words.call()
	ok(w.has(str(g.db.hull(5).name)) and w.has(str(g.db.hull(int(g.S.hull_id)).name)), "both ships are on the page")
	ok(w.has("6 jobs") and w.has("Your favourite") and w.has("Cargo  6"), "with what they did")
	ok(w.has("First job of its kind: Cargo run."), "and the story")
	g.ui.apps.log_page().show_ship(5)
	ok(words.call().any(func(x): return x.begins_with("The rest is still to be written")), "a ship that did nothing has room")
	g.ui.apps.log_page().show_gun(lb.guns()[0][0])
	ok(words.call().has("PUT DOWN"), "a gun has a page")
	g.ui.open("shipyard")
	ok(g.ui.body.find_children("*", "Button", true, false).any(func(b): return b.text == "Logbook"), "the hangar leads there")
	g.ui.close()
