extends RefCounted
## Test group "records": every record has its sleeve, its piece of the score and
## a place where it can be walked to and taken; the player at the base plays
## what you choose, and only there.

const Discs := preload("res://src/core/discs.gd")
const RecordPlayer := preload("res://src/stations/record_player.gd")
const Jukebox := preload("res://src/stations/jukebox.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Gen := preload("res://src/planets/surface_gen.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_records_list, test_records_places, test_records_streets, test_record_player, test_jukebox]

func run_all():
	for s in suites():
		t.fresh()
		s.call()

func test_records_list():
	var sc = g.audio.score
	var bad: Array = []
	var pieces: Array = []
	for k in Discs.DISCS:
		var d: Dictionary = Discs.DISCS[k]
		if not ResourceLoader.exists("res://assets/voxel/vx_rec_%s.png" % k):
			bad.append(k + ": sleeve")
		if not sc.mix.has(str(d.piece)) or d.piece in pieces:
			bad.append(k + ": piece")
		pieces.append(d.piece)
		if str(d.at) != "" and str(g.discs.clue(k)).length() < 12:
			bad.append(k + ": clue")
	ok(bad.is_empty(), "every record has its sleeve, a piece of its own and a place %s" % str(bad))
	for n in ["blank", "crate"]:
		ok(ResourceLoader.exists("res://assets/voxel/vx_rec_%s.png" % n), "the %s is built" % n)
	for n in range(RecordPlayer.MORE.size() + 1):
		ok(ResourceLoader.exists("res://assets/voxel/vx_rp_deck_%d.png" % n), "the player's shelf, step %d" % n)
	ok(g.discs.mine() == ["slow", "ship"] and RecordPlayer.model(2) == "vx_rp_deck_0" and RecordPlayer.model(Discs.DISCS.size()) == "vx_rp_deck_4", "you start with two, and the shelf fills")
	g.discs.play("rust")
	ok(g.discs.on() == "", "one you haven't found doesn't play")
	g.discs.play("ship")
	g.discs.ended()
	ok(g.discs.on() == "ship", "it goes round again")
	g.discs.keep_going(true)
	g.discs.ended()
	ok(g.discs.on() == "slow", "or on to the next, and round")

## On a station, at a hideout and at the casino: you can walk up and take it, once.
func test_records_places():
	var walk = load("res://src/tests/tests_station.gd").new(t)
	var ex = g.exchange
	for k in Discs.DISCS:
		var at := str(Discs.DISCS[k].at)
		if at == "" or at.begins_with("city_"):
			continue
		if ex.node != null:
			ex._unmount()
		if at.begins_with("lair:"):
			var o: Dictionary = g.dens.dock_opts(at.trim_prefix("lair:"))
			g.S.current = int(o.get("wi", 0))
			ex._swap(ex.LAIR, o)
		elif at == "casino":
			_casino(ex)
		else:
			walk._enter(at)
		var room = ex.node
		if room.record.is_empty():
			ok(false, "%s: there is a record" % at)
			continue
		var p: Vector2 = room.record.p
		var seen: Dictionary = walk._walk(room, room.lift_front(room.hangar_lift()))
		ok(str(room.record.key) == k and walk._near(seen, p + Vector2(0, 16), 14.0), "%s: its record can be walked to" % at)
		room.player.p = p + Vector2(0, 16)
		room.update_near()
		ok(room.near is Dictionary and room.near.has("record"), "%s: and nothing else is in the way of taking it" % at)
		if room.near is Dictionary and room.near.has("record"):
			room.interact()
		room.update_near()
		ok(g.discs.has(k) and g.discs.lying(at) == "" and not (room.near is Dictionary and room.near.has("record")), "%s: it is yours, and gone" % at)
	walk._off()

func _casino(ex):
	var o: Dictionary = g.casino.space.dock_opts()
	g.S.current = int(o.get("wi", 0))
	ex._swap(ex.CASINO, o)

func test_records_streets(keys := ["city_terra", "city_gibbet"]):
	for key in keys:
		g.sites.enter(key)
		var sc = g.sites.scene()
		if sc == null or sc.record.is_empty():
			ok(false, "%s: there is a record" % key)
			continue
		var seen := Gen.reach(sc.map, Gen.tile_of(sc.map.spawn))
		var q := Gen.tile_of(sc.record.p + Vector2(0, 30))
		ok(seen[Gen.idx(q.x, q.y)] != 0, "%s: its record can be walked to" % key)
		sc.player.p = sc.record.p + Vector2(0, 16)
		sc.update_near()
		var there: bool = sc.near is Dictionary and str(sc.near.kind) == "record"
		if there:
			sc.interact()
		ok(there and g.discs.lying(key) == "", "%s: and taken" % key)
		g.scenes.exit()

## The bar's jukebox: its own songs, a coin each, heard near the bar only.
func test_jukebox():
	var rw = load("res://src/tests/tests_rework.gd").new(g, t)
	var sc = g.audio.score
	sc.reset()
	var seen := {}
	for key in ["kepler", "crossroads", "foundry", "anvil", "pale_reach", "free_port"]:
		var room = rw._station_at(key)
		var jb = room.jukebox
		if jb == null:
			ok(room.zone_open(Items.zone_index("bar")) == false, "%s: a bar has a jukebox" % key)
			continue
		seen[str(jb.songs)] = true
		ok(jb.songs.size() == Jukebox.SONGS and jb.songs.all(func(k): return Discs.DISCS.has(k)) and jb.songs == Jukebox.pick(key), "%s: it has its songs, always the same" % key)
		room.player.p = jb.p + Vector2(0, 17)
		room.update_near()
		ok(not room.blocked(room.player.p, 6.0) and room.near is Dictionary and room.near.has("jukebox"), "%s: you can walk up to it" % key)
		if key != "kepler":
			rw._leave_station()
			continue
		var own: String = sc.place_theme()
		room.interact()
		ok(room.modal is Jukebox.Songs, "using it opens its songs")
		g.S.credits = 2.0
		room.modal.choose(jb.songs[1])
		ok(jb.on == "" and g.S.credits == 2.0, "no coin, no song")
		g.S.credits = 100.0
		room.modal.choose(jb.songs[1])
		ok(jb.on == jb.songs[1] and g.S.credits == 100.0 - Jukebox.PRICE and sc.place_theme() == str(Discs.DISCS[jb.on].piece), "a coin plays the one you choose")
		room.player.p.x += Jukebox.EARSHOT + 10.0
		ok(sc.place_theme() == own, "far from the bar the station has its own music")
		room.player.p.x -= Jukebox.EARSHOT + 10.0
		g.discs.ended()
		ok(jb.on == "" and sc.place_theme() == own, "and it stops at the end of the song")
		rw._leave_station()
	ok(seen.size() > 2, "bars differ in what they play")

func test_record_player():
	var rw = load("res://src/tests/tests_rework.gd").new(g, t)
	var sc = g.audio.score
	sc.reset()
	var room = rw.enter_home_base()
	var spots: Array = room.stations.filter(func(q): return str(q.kind) == "records")
	ok(not spots.is_empty() and spots.size() == room.players.size() and spots.all(func(q): return room.floor_at(q.p) and not room.blocked(q.p, 6.0)), "the base's record player can be walked up to")
	room.player.seated = false
	room.player.p = spots[0].p
	room.update_near()
	room.interact()
	ok(room.modal is RecordPlayer.Shelf, "using it opens the shelf")
	ok(sc.place_theme() == "you", "until you choose, the base has its own music")
	room.modal.press("slow")
	ok(g.discs.on() == "slow" and sc.place_theme() == "lounge", "choosing a record plays it")
	room.modal.press("rust")
	ok(g.discs.on() == "slow" and room.modal.pick == "rust", "one you haven't found only says where it is")
	for k in Discs.DISCS:
		if not g.discs.has(k):
			g.discs.st().got.append(k)
	for i in range(30):
		sc.step(0.2)
	ok(sc.lead() > 0.99 and float(sc.mix.lounge) > 0.99, "and nothing plays over it")
	g.discs.keep_going(true)
	sc.played = sc.length("lounge")
	sc.step(0.1)
	ok(g.discs.on() == "ship", "at its end the next one comes on")
	g.discs.play("house")
	for i in range(30):
		sc.step(0.2)
		for q in room.players:
			q.step(0.2)
	ok(float(sc.mix.house) > 0.99 and room.players[0].shown == "house" and room.players[0].speed > 0.9, "a band's record plays, and lies on the player")
	room.modal.choose("")
	for i in range(30):
		sc.step(0.2)
	ok(sc.place_theme() == "you" and float(sc.mix.house) <= 0.0, "stopped, the base's own music is back")
	g.discs.play("rust")
	room.modal.close()
	rw.leave_home_base()
	sc.step(0.3)
	ok(g.discs.on_air().is_empty() and sc.disc.is_empty(), "nowhere else hears it")
