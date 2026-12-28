extends "res://src/planets/high_place.gd"
## After hours (mission overhaul stage 4, Dec 2026; contract type "afterhours",
## scene mode "afterhours"): a break-in at the top of a tower, at night. `sv`
## says whose floor it is:
##
##   home    a rich owner's penthouse; the safe in the study
##   works   a shipmaker's design office; the plans on the drawing table
##   bank    the night vault over a bank, only from the Last Call
##           (careers/heists.gd), whose jobs also bring a crew (m.crew): dead
##           cameras, a driver who keeps your way out open, fewer guards, or a
##           quicker hand on the lock
##   records  a Concord records office; the terminal your own file is on
##           (careers/records_job.gd, after breaking out of Gravelock)
##   tally    a Clan counting house; the page of the debt book you are on
##           (the same job, after breaking out of Deadweight)
##
## Three ways in, chosen down in the street (street_lift.gd, opts.way):
##
##   roof     down a rope through the skylight, into the middle of it
##   service  the goods lift, by the kitchen or the model shop
##   front    the front door, with a stolen pass. While your gun is away and
##            you keep to the open rooms (OPEN), guards and cameras let you be
##
## Cameras, terminals, keycards and guards who run for a panel are the
## corporate facility's (stations/site_stealth.gd). Nothing rings when you
## take the prize. If the alarm does go, the way you came in shuts and the
## city police come up in the front lift POLICE_T seconds later, and again
## until you are out. Any way that is open is a way out.
##
## Floors are drawn from rooms and corridors (PLANS), mirrored for half of the
## seeds: no two rooms the same shape, windows where one meets the sky.

const Heists := preload("res://src/careers/heists.gd")
const POLICE_T := 90.0
const LATE := 45.0               # s more, with a driver outside
const POLICE_GAP := 22.0
const POLICE_WAVES := 3
const CRACK_T := 7.0
const WALL_HI := 34.5

## rooms: name, shape, x, y, wide, deep, floor, what is in it, guards.
## ways: corridors [x, y, wide, deep]. In tiles; walls fill the rest of `body`.
const PLANS := {
	"home": {
		"body": [4, 4, 52, 37], "cut": 7,
		"rooms": [
			["The salon", "ell", 21, 14, 19, 14, "marble", "salon", 2],
			["The front hall", "oct", 24, 32, 13, 8, "marble", "hall", 1],
			["The kitchen", "cut", 6, 26, 13, 10, "pave", "kitchen", 1],
			["The library", "bay", 6, 11, 12, 11, "parquet", "library", 1],
			["The bedroom", "bay2", 43, 9, 12, 12, "parquet", "bedroom", 0],
			["The gallery", "cut", 42, 25, 12, 11, "marble", "gallery", 1],
			["The guard room", "cut", 20, 5, 8, 6, "carpet", "guard", 1],
			["The study", "oct2", 31, 4, 10, 8, "parquet", "prize", 1]],
		"ways": [[29, 27, 3, 6], [18, 29, 7, 2], [17, 17, 5, 2], [39, 17, 5, 2], [38, 26, 5, 2], [11, 21, 2, 6], [48, 20, 2, 6], [24, 10, 2, 5], [36, 11, 2, 5], [36, 32, 7, 2]],
		"open": ["The salon", "The front hall", "The kitchen", "The gallery"],
		"service": [8, 29]},
	"works": {
		"body": [4, 4, 52, 37], "cut": 9,
		"rooms": [
			["The atrium", "oct", 20, 15, 18, 13, "basalt", "atrium", 2],
			["Reception", "ell", 22, 32, 15, 8, "carpet", "hall", 1],
			["The model shop", "cut", 6, 25, 12, 11, "metal", "models", 1],
			["The drafting floor", "bay", 5, 10, 13, 11, "pave", "drafts", 2],
			["The paint lab", "cut", 42, 26, 12, 10, "metal", "paint", 1],
			["The server room", "oct2", 22, 5, 10, 7, "metal", "server", 0],
			["The director's office", "bay2", 41, 10, 14, 12, "parquet", "prize", 1]],
		"ways": [[28, 27, 3, 6], [17, 29, 6, 2], [17, 17, 4, 2], [37, 18, 5, 2], [30, 30, 13, 2], [10, 20, 2, 6], [26, 11, 2, 5]],
		"open": ["The atrium", "Reception", "The model shop"],
		"service": [8, 28]},
	"bank": {
		"body": [4, 4, 52, 37], "cut": 8,
		"rooms": [
			["The trading hall", "oct", 19, 15, 20, 13, "marble", "trading", 2],
			["The private entrance", "cut", 23, 32, 13, 8, "marble", "hall", 1],
			["The counting room", "cut", 6, 25, 12, 11, "metal", "counting", 1],
			["The partners' room", "ell", 5, 10, 13, 12, "parquet", "library", 1],
			["The deposit boxes", "cut", 42, 26, 12, 10, "metal", "boxes", 1],
			["The guard room", "cut", 21, 5, 8, 7, "carpet", "guard", 1],
			["The night vault", "oct2", 41, 9, 14, 12, "basalt", "prize", 1]],
		"ways": [[27, 27, 3, 6], [17, 29, 7, 2], [17, 17, 4, 2], [38, 18, 5, 2], [35, 33, 9, 2], [10, 20, 2, 6], [25, 11, 2, 5], [47, 20, 2, 7]],
		"open": ["The trading hall", "The private entrance", "The partners' room"],
		"service": [8, 28]},
	"records": {
		"body": [4, 3, 52, 38], "cut": 6,
		"rooms": [
			["The stacks", "cut", 20, 13, 20, 15, "basalt", "stacks", 2],
			["The public counter", "cut", 21, 32, 16, 8, "carpet", "counter", 1],
			["The sorting room", "cut", 6, 25, 12, 11, "metal", "sorting", 1],
			["The clerks' floor", "bay", 5, 8, 13, 13, "pave", "clerks", 1],
			["The evidence store", "cut", 42, 26, 12, 10, "metal", "boxes", 1],
			["The guard room", "cut", 24, 4, 9, 6, "carpet", "guard", 1],
			["The registry", "oct2", 42, 8, 13, 13, "metal", "prize", 1]],
		"ways": [[29, 27, 3, 6], [17, 29, 7, 2], [17, 15, 4, 2], [39, 15, 5, 2], [10, 20, 2, 6], [28, 9, 2, 5], [47, 20, 2, 7], [36, 33, 8, 2]],
		"open": ["The stacks", "The public counter"],
		"service": [8, 28]},
	"tally": {
		"body": [3, 3, 53, 38], "cut": 7,
		"rooms": [
			["The weigh hall", "oct", 18, 13, 20, 15, "metal", "weighhall", 2],
			["The tellers' counter", "cut", 21, 32, 16, 8, "parquet", "counter", 1],
			["The ore store", "cut", 5, 25, 13, 12, "metal", "orestore", 1],
			["The tally room", "bay", 5, 7, 12, 14, "parquet", "tallies", 1],
			["The strongroom", "cut", 42, 27, 12, 10, "metal", "boxes", 1],
			["The guard room", "cut", 23, 4, 10, 6, "carpet", "guard", 1],
			["The book room", "oct2", 42, 8, 12, 14, "parquet", "prize", 1]],
		"ways": [[27, 27, 3, 6], [17, 30, 6, 2], [16, 16, 4, 2], [37, 16, 6, 2], [10, 20, 2, 6], [27, 9, 2, 5], [47, 21, 2, 7], [36, 33, 8, 2]],
		"open": ["The weigh hall", "The tellers' counter"],
		"service": [7, 28]}}
const OFFICE := ["works", "records"]          # plain walls and working light
const PAPERS := ["records", "tally"]          # what a law has on you: no new crime to be charged with
const WORDS := {"tally": ["your page", "Burning your page", "Burn your page", "Get to the debt book in %s"],
	"records": ["your file", "Deleting your file", "Delete your file", "Get to the terminal in %s"],
	"home": ["the safe", "Cracking the safe", "Crack the safe", "Get to the safe in %s"], "works": ["the plans", "Copying the plans", "Copy the plans", "Get to the drawing table in %s"],
	"bank": ["the vault", "Working the vault door", "Open the vault", "Get to the vault door in %s"]}
const LINES := {
	"tally": ["Up it goes. Nobody remembers a debt that isn't written down. Get out.", "One page less, and they'll blame the damp. Leave the chain on. Go."],
	"records": ["That's it gone, and the copy, and the copy of the copy. Walk out like you never had a name.", "Nothing under your name but a parking fine. I left that in. Now leave."],
	"home": ["That's the lot. Out you go, whichever way is quiet.", "The owner's collection, and nobody the wiser. Get out of there."],
	"works": ["Got every sheet. A whole ship nobody's meant to see till spring.", "The plans are copied. Leave the lights as you found them."],
	"bank": ["That's a good night's work. Shut the door behind you, it's only polite.", "All of it? Oh, very good. Come home."]}

var pd := {}
var way := "roof"
var flip := false
var shut_way := {}
var police_t := -1.0
var waves := 0
var wave_t := 0.0
var cops := 0
var got := false
var pass_ok := false
var pass_said := 0.0
var skylit := Vector2.ZERO
var prize_p := Vector2.ZERO
var public := {}

func sv() -> String:
	return str(mission.get("sv", "home"))

func site_theme() -> String:
	return "topfloor"

func theme_name() -> String:
	return "topfloor"

## Benches and low cabinets, and doors where a passage meets a room.
func low_kit() -> Dictionary:
	return {"look": "facility" if sv() in OFFICE else "top", "per": 90, "door": "office"}

## The square under the skylight, and the front of what you came for.
func low_keep() -> Array:
	return [Rect2(skylit, Vector2.ZERO).grow(40.0), Rect2(prize_p + Vector2(0, 30), Vector2.ZERO).grow(48.0)]

# -------------------------------------------------------------------- build

func rx(x: int, w: int) -> int:
	return mw - x - w if flip else x

static func inside(shape: String, u: int, v: int, w: int, h: int) -> bool:
	var a := mini(u, w - 1 - u)
	var b := mini(v, h - 1 - v)
	match shape:
		"cut":
			return a + b >= 2
		"oct":
			return a + b >= 4
		"oct2":
			return a + (v if v < h / 2 else 9) >= 3
		"ell":
			return Vector2((u + 0.5) / w * 2.0 - 1.0, (v + 0.5) / h * 2.0 - 1.0).length() <= 1.02
		"bay":                 # one long side bows out
			return u >= 3 or absf(v + 0.5 - h * 0.5) < h * 0.5 - (3 - u) * 1.3
		"bay2":
			return u < w - 4 or absf(v + 0.5 - h * 0.5) < h * 0.5 - (u - w + 5) * 1.2
	return true

## What the floor is drawn from; a place with one of its own has its plan here.
func plan_of() -> Dictionary:
	return PLANS.get(sv(), PLANS.home)

func generate():
	read_city()
	pd = plan_of()
	way = str(opts.get("way", "roof"))
	pass_ok = way == "front"
	mw = 60
	mh = 45
	flip = int(mission.seed) % 2 == 1
	bs = {"name": "the lift", "hall": "#5b5566", "theme": "topfloor", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	var names: Array = []
	for d in pd.rooms:
		var r := Rect2i(rx(d[2], d[4]), d[3], d[4], d[5])
		for v in range(r.size.y):
			for u in range(r.size.x):
				if inside(str(d[1]), r.size.x - 1 - u if flip else u, v, r.size.x, r.size.y):
					gr.put(r.position.x + u, r.position.y + v, 0.0, str(d[6]), str(d[0]))
		names.append(str(d[0]))
		# with somebody on the inside, a big room is one short and the small ones half empty
		bs.posts.append([str(d[0]), maxi(0, int(d[8]) - (1 if Heists.has(mission, "inside") and (int(d[8]) > 1 or names.size() % 2 == 0) else 0))])
	var halls: Array = []
	for w in pd.ways:
		var r := Rect2i(rx(w[0], w[2]), w[1], w[2], w[3])
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if gr.at(x, y) == Grid.VOID:
					gr.put(x, y, 0.0, "carpet" if not sv() in OFFICE else "basalt", "")
					halls.append(Vector2i(x, y))
	_body()
	settle(names)
	# a doorway is where a corridor meets a room
	for q: Vector2i in halls:
		for dir in Grid.DIRS:
			if gr.place(q.x + dir.x, q.y + dir.y) != "":
				plan.doors.append(q)
				break
	for n in pd.open:
		public[n] = true
	goal_room = names.find(str(pd.rooms.filter(func(d): return str(d[7]) == "prize")[0][0]))
	start_room = 1
	for i in range(rooms.size()):
		plan.rooms[i].kind = str({"guard": "security", "server": "server", "library": "office", "drafts": "office"}.get(str(pd.rooms[i][7]), str(pd.rooms[i][7])))
	skylit = room_centre(0)
	_ways()
	lay_floors({"marble": [3, 22], "basalt": [3, 22], "parquet": [1, 0], "carpet": [1, 0], "pave": [1, 0], "metal": [1, 0]})
	lay_edges(func(_q: Vector2i) -> String: return neon(0))
	_walls()
	for i in range(rooms.size()):
		_furnish(i, str(pd.rooms[i][7]))
	_guards()

func room_centre(i: int) -> Vector2:
	return (Vector2(rooms[i].position) + Vector2(rooms[i].size) * 0.5) * T

## The rest of the floor is wall, out to the building's own outline.
func _body():
	var b: Array = pd.body
	var c := int(pd.cut)
	for y in range(b[1], b[1] + b[3]):
		for x in range(b[0], b[0] + b[2]):
			var a := mini(x - int(b[0]), int(b[0]) + int(b[2]) - 1 - x)
			var e := mini(y - int(b[1]), int(b[1]) + int(b[3]) - 1 - y)
			if a + e < c or gr.at(x, y) != Grid.VOID:
				continue
			mass[Vector2i(x, y)] = true

func _ways():
	var hall := 1
	var r: Rect2i = rooms[hall]
	var front := Vector2(r.position.x + r.size.x * 0.5, r.end.y - 1.7) * T
	var s: Array = pd.service
	var serv := Vector2(rx(s[0], 1) + 0.5, s[1] + 0.5) * T
	way_out = [
		{"k": "roof", "p": skylit + Vector2(0, 8), "name": "the rope to the skylight", "go": "Climb the rope"},
		{"k": "service", "p": serv, "name": "the service lift", "go": "Take the service lift"},
		{"k": "front", "p": front, "name": "the front lift", "go": "Take the front lift"}]
	for w in way_out:
		if str(w.k) == way:
			shut_way = w
	exit_p = shut_way.p
	player.p = exit_p + (Vector2(0, -20) if way == "front" else Vector2(0, 14))

## The wall, the same cut low, what lies over the rest of the floor, and in how many kinds.
func wall_kit() -> Array:
	var nm := "vx_rf_wall_" + ("home" if not sv() in OFFICE else "works")
	return [nm, nm + "_low", "vx_rf_tar", 4]

## The kit of one piece of wall, where a place has more than one.
func wall_at(_q: Vector2i, kit: Array) -> Array:
	return kit

## Walls: tall where you see their face, cut low where they'd hide a floor.
func _wall_art():
	var all := wall_kit()
	var f := str(FACE_OF.get(look, "a"))
	for q: Vector2i in mass:
		var kit := wall_at(q, all)
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		var hides: bool = gr.at(q.x, q.y - 1) != Grid.VOID or gr.at(q.x, q.y - 2) != Grid.VOID
		if not hides and _deep(q):
			var top := pick(kit[2], kit[3], q.x, q.y, 45)      # over the rest of the floor its roof is still on
			props.append([top, c, 0.0, RUST_SLOT, WALL_HI, c.y + T * 0.4])
		else:
			props.append([kit[1 if hides else 0], c, 0.0, RUST_SLOT, 0.0, c.y + T * 0.4])
		if not full(q.x, q.y + 1):
			hang(q, 0.0, f)
	_roof_gear()

func _walls():
	_wall_art()
	# as few boxes as will hold them
	var rows := {}
	for y in range(mh):
		var x := 0
		while x < mw:
			if mass.has(Vector2i(x, y)):
				var x0 := x
				while mass.has(Vector2i(x, y)):
					x += 1
				var key := Vector2i(x0, x)
				if rows.has(key) and int((rows[key] as Rect2).end.y / T + 0.5) == y:
					rows[key] = (rows[key] as Rect2).merge(Rect2(x0 * T, y * T, (x - x0) * T, T))
				else:
					if rows.has(key):
						solids.append(rows[key])
					rows[key] = Rect2(x0 * T, y * T, (x - x0) * T, T)
			else:
				x += 1
	solids.append_array(rows.values())

## Nothing but wall all round it.
func _deep(q: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not mass.has(q + Vector2i(x, y)):
				return false
	return gr.at(q.x, q.y - 2) == Grid.VOID

func _roof_gear():
	var kit := ["vx_rf_solar", "vx_rf_dish", "vx_rf_tank", "vx_rf_solar", "vx_rf_garden", "vx_rf_solar"]
	var taken := {}
	var n := 0
	for q: Vector2i in mass:
		var ok := posmod(q.x * 7 + q.y * 13, 5) == 0
		for y in range(-1, 2):
			for x in range(-1, 2):
				var k := q + Vector2i(x, y)
				ok = ok and mass.has(k) and _deep(k) and not taken.has(k)
		if not ok:
			continue
		for y in range(-2, 3):
			for x in range(-2, 3):
				taken[q + Vector2i(x, y)] = true
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		props.append([kit[n % kit.size()], c, 0.0, RUST_SLOT, WALL_HI, c.y + T * 1.6])
		n += 1

## Windows instead of a parapet where a room meets the sky.
func lay_edges(neon_of: Callable):
	var f := str(FACE_OF.get(look, "a"))
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var nb: Vector2i = q + Grid.DIRS[int(e[2])]
		if mass.has(nb):
			continue
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		match int(e[2]):
			Grid.N:
				props.append(["vx_rf_glass", c + Vector2(0, -T * 0.5 - 1.0), 0.0, RUST_SLOT, 0.0, c.y - T * 0.5 - 2.0])
			Grid.S:
				props.append(["vx_rf_glass_low", c + Vector2(0, T * 0.5 + 1.0), 0.0, RUST_SLOT, 0.0, c.y + T * 0.5 + 1.0])
				hang(q, 0.0, f)
			_:
				var s := 1.0 if int(e[2]) == Grid.E else -1.0
				props.append(["vx_rf_glass_side", c + Vector2(s * (T * 0.5 + 1.0), 0), 0.0, RUST_SLOT, 0.0, c.y])

## You are indoors: the weather stays on the other side of the glass.
func outdoors() -> bool:
	return false

func see_r() -> float:
	return super() / float(WEATHER[weather])

# --------------------------------------------------------------- furniture

func put(nm: String, i: int, p: Vector2, sz: Vector2, tall := false, gap := 13.0, flat := false) -> bool:
	if not vox.has_sprite(nm) or not free_at(p, sz, str(pd.rooms[i][0]), gap):
		return false
	var box := Rect2(p - sz * 0.5, sz)
	for d in plan.doors:
		if box.grow(26.0).has_point((Vector2(d) + Vector2(0.5, 0.5)) * T):
			return false
	for w in way_out:
		if box.grow(24.0).has_point(w.p):
			return false
	props.append([nm, p, 0.0, RUST_SLOT, 0.0, p.y + sz.y * 0.5 - 3.0 if not flat else -8000.0])
	if not flat:
		(solids if tall else covers).append(box)
	return true

## Against the north wall: the first stretch from `u` (0..1) on that is free.
func back(nm: String, i: int, u: float, sz: Vector2, tall := true) -> Vector2:
	var r: Rect2i = rooms[i]
	for k in range(24):
		var x: float = r.position.x + 1.0 + fposmod(u * r.size.x + k * 0.6, r.size.x - 2.0)
		if flip:
			x = r.position.x + r.end.x - x
		var y := r.position.y
		while y < r.end.y and gr.place(floori(x), y) != str(pd.rooms[i][0]):
			y += 1
		for off in [0.45, 0.8, 1.3, 1.8]:
			var p := Vector2(x, y + off + sz.y / T * 0.5) * T
			if put(nm, i, p, sz, tall, 4.0):
				return p
	return Vector2.INF

func scatter(nm: String, i: int, n: int, sz: Vector2, tall := false) -> Array:
	var r: Rect2i = rooms[i]
	var out: Array = []
	for k in range(n):
		for tries in range(50):
			var p := Vector2(rng.randf_range(r.position.x + 1.2, r.end.x - 1.2), rng.randf_range(r.position.y + 1.4, r.end.y - 1.2)) * T
			if put(nm, i, p, sz, tall):
				out.append(p)
				break
	return out

func _lamp(p: Vector2):
	if p != Vector2.INF:
		lamps.append(p + Vector2(0, 14))

func _chest(i: int):
	for tries in range(50):
		var r: Rect2i = rooms[i]
		var p := Vector2(rng.randf_range(r.position.x + 1.2, r.end.x - 1.2), rng.randf_range(r.position.y + 1.2, r.end.y - 1.2)) * T
		if free_at(p, Vector2(20, 14), str(pd.rooms[i][0])) and plan.doors.all(func(d): return ((Vector2(d) + Vector2(0.5, 0.5)) * T).distance_to(p) > 44.0):
			crates.append({"p": p, "rare": false, "open": false})
			solids.append(Rect2(p - Vector2(10, 7), Vector2(20, 14)))
			return

func _furnish(i: int, what: String):
	var c := room_centre(i)
	var r: Rect2i = rooms[i]
	match what:
		"salon":
			for k in [-1.0, 1.0]:
				props.append(["vx_at_rug", c + Vector2(k * 84.0, 4), 0.0, RUST_SLOT, 0.0, -8000.0])
			for s in [-1.0, 1.0]:
				put("vx_at_sofa_w", i, c + Vector2(s * 128.0, 4), Vector2(26, 50), false, 6.0)
				_lamp(back("vx_at_lamp", i, 0.5 + s * 0.27, Vector2(18, 12)))
			back("vx_at_hearth", i, 0.36, Vector2(54, 20))
			back("vx_rf_sculpt_0", i, 0.62, Vector2(20, 18))
			scatter("vx_at_planter", i, 2, Vector2(40, 18))
			scatter("vx_rf_sculpt_1", i, 1, Vector2(20, 18), true)
			scatter("vx_at_coffee", i, 1, Vector2(36, 22))
		"atrium":
			scatter("vx_at_ship_case", i, 2, Vector2(40, 18))
			scatter("vx_sh_model_table", i, 1, Vector2(46, 30))
			for u in [0.2, 0.75]:
				back("vx_rf_sculpt_1", i, u, Vector2(20, 18))
			scatter("vx_at_planter", i, 3, Vector2(40, 18))
			scatter("vx_ch_bench", i, 2, Vector2(46, 16))
		"hall":
			put("vx_ch_desk", i, c + Vector2(0, -26), Vector2(58, 22), false, 4.0)
			for u in [0.12, 0.8]:
				_lamp(back("vx_at_lamp", i, u, Vector2(18, 12)))
			scatter("vx_at_plant", i, 2, Vector2(18, 14))
		"kitchen":
			_lamp(back("vx_at_kitchen", i, 0.35, Vector2(66, 20)))
			scatter("vx_at_dining", i, 1, Vector2(62, 34))
			scatter("vx_int_crates", i, 2, Vector2(28, 18), true)
			_chest(i)
		"library":
			for u in [0.2, 0.5, 0.8]:
				_lamp(back("vx_at_bookshelf", i, u, Vector2(49, 12)))
			scatter("vx_at_sofa_n", i, 1, Vector2(52, 22))
			scatter("vx_at_telescope", i, 1, Vector2(20, 18))
			scatter("vx_at_lamp", i, 1, Vector2(18, 12))
		"bedroom":
			back("vx_at_bed", i, 0.42, Vector2(70, 60), false)
			_lamp(back("vx_at_lamp", i, 0.12, Vector2(18, 12)))
			scatter("vx_at_tree", i, 1, Vector2(26, 22), true)
			_chest(i)
		"gallery":
			for u in [0.2, 0.5, 0.8]:
				var p := back("vx_rf_sculpt_%d" % (int(u * 10.0) % 2), i, u, Vector2(20, 18))
				_lamp(p)
			scatter("vx_rf_sculpt_0", i, 2, Vector2(20, 18), true)
			scatter("vx_sh_plinth", i, 2, Vector2(26, 20))
			scatter("vx_ch_bench", i, 1, Vector2(46, 16))
		"guard":
			_lamp(back("vx_sc_war_locker", i, 0.2, Vector2(24, 12)))
			scatter("vx_at_side", i, 1, Vector2(16, 12))
		"models", "paint":
			_lamp(back("vx_at_workbench" if what == "models" else "vx_at_paint_rack", i, 0.3, Vector2(56, 20)))
			back("vx_at_tool_cart", i, 0.75, Vector2(26, 16))
			scatter("vx_sh_model_table", i, 2, Vector2(46, 30))
			scatter("vx_sh_easel", i, 1, Vector2(36, 20))
			scatter("vx_int_crates", i, 2, Vector2(28, 18), true)
			_chest(i)
		"drafts":
			for v in range(2):
				for u in range(3):
					put("vx_sh_easel" if (u + v) % 3 == 2 else "vx_ch_desk_low", i, Vector2(r.position.x + 3.2 + u * 3.4, r.position.y + 4.2 + v * 3.6) * T, Vector2(40, 20), false, 6.0)
			for u in [0.3, 0.7]:
				_lamp(back("vx_ch_servers", i, u, Vector2(40, 14)))
		"trading":
			for s in [-1.0, 1.0]:
				props.append(["vx_at_rug", c + Vector2(s * 92.0, 6), 0.0, RUST_SLOT, 0.0, -8000.0])
				for k in range(2):
					put("vx_ch_desk", i, c + Vector2(s * 96.0, -44.0 + k * 78.0), Vector2(58, 22), false, 4.0)
				_lamp(back("vx_at_lamp", i, 0.5 + s * 0.22, Vector2(18, 12)))
			back("vx_rf_sculpt_1", i, 0.5, Vector2(20, 18))
			scatter("vx_at_planter", i, 2, Vector2(40, 18))
			scatter("vx_ch_bench", i, 2, Vector2(46, 16))
		"counting":
			for u in [0.2, 0.6]:
				_lamp(back("vx_ch_servers", i, u, Vector2(40, 14)))
			scatter("vx_ch_desk_low", i, 3, Vector2(40, 20))
			scatter("vx_int_crates", i, 1, Vector2(28, 18), true)
			_chest(i)
		"boxes":
			for u in [0.12, 0.38, 0.64, 0.88]:
				back("vx_sc_war_locker", i, u, Vector2(24, 12))
			_lamp(c)
			scatter("vx_at_console", i, 1, Vector2(44, 18))
			scatter("vx_sc_war_locker", i, 2, Vector2(24, 12), true)
			_chest(i)
			_chest(i)
		"stacks":
			# rows of files with aisles between them, the middle one left open
			for row in [3.6, 6.6, 11.4]:
				for k in range(12):
					if k != 5 and k != 6 or row == 3.6:
						var q := Vector2(r.position.x + 2.6 + k * 1.35, r.position.y + row) * T
						put("vx_ch_servers" if k % 4 == 3 else "vx_sc_war_locker", i, q, Vector2(40, 14) if k % 4 == 3 else Vector2(24, 12), true, 2.0)
				_lamp(Vector2(c.x + (row - 7.0) * 26.0, (r.position.y + row + 1.0) * T))
			scatter("vx_at_tool_cart", i, 2, Vector2(26, 16))
		"weighhall":
			for s in [-1.0, 1.0]:
				put("vx_dw_scale", i, c + Vector2(s * 104.0, -10), Vector2(84, 34), false, 4.0)
				_lamp(back("vx_dw_tally", i, 0.5 + s * 0.2, Vector2(80, 10)))
			scatter("vx_dw_cart_full", i, 2, Vector2(34, 22))
			scatter("vx_int_bench", i, 2, Vector2(46, 16))
		"orestore":
			for u in [0.2, 0.6]:
				_lamp(back("vx_int_crates", i, u, Vector2(28, 18)))
			scatter("vx_dw_cart_full", i, 3, Vector2(34, 22))
			scatter("vx_dw_cart", i, 1, Vector2(34, 22))
			_chest(i)
		"tallies":
			for u in [0.3, 0.75]:
				_lamp(back("vx_dw_tally", i, u, Vector2(80, 10)))
			scatter("vx_dw_table", i, 2, Vector2(64, 36))
			scatter("vx_dw_stove", i, 1, Vector2(26, 22), true)
			_chest(i)
		"counter":
			for s in [-1.0, 1.0]:
				put("vx_ch_desk", i, c + Vector2(s * 84.0, -30), Vector2(58, 22), false, 4.0)
				_lamp(c + Vector2(s * 84.0, -30))
			scatter("vx_ch_bench", i, 2, Vector2(46, 16))
			scatter("vx_at_plant", i, 1, Vector2(18, 14))
		"sorting":
			for u in [0.15, 0.4, 0.8]:
				back("vx_sc_war_locker", i, u, Vector2(24, 12))
			_lamp(back("vx_at_workbench", i, 0.6, Vector2(56, 20)))
			scatter("vx_at_tool_cart", i, 2, Vector2(26, 16))
			scatter("vx_int_crates", i, 3, Vector2(28, 18), true)
			_chest(i)
		"clerks":
			for v in range(3):
				for u in range(3):
					put("vx_ch_desk_low", i, Vector2(r.position.x + 3.6 + u * 3.3, r.position.y + 3.6 + v * 3.1) * T, Vector2(40, 20), false, 6.0)
			for u in [0.3, 0.7]:
				_lamp(back("vx_ch_servers", i, u, Vector2(40, 14)))
		"server":
			for u in [0.15, 0.5, 0.85]:
				_lamp(back("vx_ch_servers", i, u, Vector2(40, 14)))
			_chest(i)
		"prize":
			_prize(i)
	lamps.append(c)

func _prize(i: int):
	var home := not sv() in OFFICE and sv() != "tally"
	var sz := Vector2(68, 34)
	if home:
		sz = Vector2(34, 16) if sv() == "home" else Vector2(58, 26)
		prize_p = back("vx_rf_safe" if sv() == "home" else "vx_rf_vault", i, 0.4, sz)
		props.pop_back()           # drawn by hand: it opens
		var keep := Rect2(prize_p + Vector2(-34, 8), Vector2(68, 70))      # nothing in front of it
		covers.append(keep)
		scatter("vx_at_console", i, 1, Vector2(44, 18))
		scatter("vx_at_plant", i, 1, Vector2(18, 14))
		covers.erase(keep)
	elif sv() == "tally":
		sz = Vector2(62, 20)
		prize_p = room_centre(i) + Vector2(0, 4)
		solids.append(Rect2(prize_p - sz * 0.5, sz))
		for u in [0.2, 0.7]:
			_lamp(back("vx_at_bookshelf", i, u, Vector2(49, 12)))
		scatter("vx_sc_war_locker", i, 1, Vector2(24, 12), true)
	elif sv() == "records":
		sz = Vector2(52, 20)
		prize_p = room_centre(i) + Vector2(0, 4)
		solids.append(Rect2(prize_p - sz * 0.5, sz))
		for u in [0.1, 0.35, 0.65, 0.9]:
			_lamp(back("vx_ch_servers", i, u, Vector2(40, 14)))
		scatter("vx_sc_war_locker", i, 2, Vector2(24, 12), true)
	else:
		prize_p = room_centre(i) + Vector2(0, 10)
		solids.append(Rect2(prize_p - sz * 0.5, sz))
		for u in [0.2, 0.6]:
			_lamp(back("vx_at_bookshelf", i, u, Vector2(49, 12)))
		scatter("vx_at_ship_case", i, 1, Vector2(40, 18))
		scatter("vx_at_plant", i, 1, Vector2(18, 14))
	goals.append({"k": "prize", "name": str(says()[0]), "p": prize_p + Vector2(0, sz.y * 0.5 + 12.0), "t": 0.0, "done": bool(mission.get("took", false))})
	got = bool(mission.get("took", false))
	objective = {"kind": "warbase", "p": goals[0].p, "done": got, "taken": got}

func _guards():
	for i in range(rooms.size()):
		var n := int(bs.posts[i][1]) + (int(td().extra) if i % 3 != 1 else 0)
		for k in range(n):
			for tries in range(40):
				var p := _in_place(i)
				if not blocked(p, 7.0) and p.distance_to(player.p) > (250.0 if str(mission.get("plan", "")) == way else 150.0):
					spawn_enemy(p, i, "").notice = 0.0
					break

# -------------------------------------------------------------- being there

## A pass gets you past them, in the rooms where visitors go, gun away.
func passes() -> bool:
	return pass_ok and not alarm and not got and not gun_out() and (in_public() or gr.place(floori(player.p.x / T), floori(player.p.y / T)) == "" and _by_public())

## With a pass it stays on your back until you use it.
func gun_out() -> bool:
	if not pass_ok or alarm or got or enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
		return super()
	return bool(player.aim) or t < float(player.get("out_till", -99.0))

func in_public() -> bool:
	return public.has(gr.place(floori(player.p.x / T), floori(player.p.y / T)))

## A corridor counts as open when it runs between open rooms.
func _by_public() -> bool:
	for d in Grid.DIRS:
		for k in range(1, 8):
			var nm: String = gr.place(floori(player.p.x / T) + d.x * k, floori(player.p.y / T) + d.y * k)
			if nm != "":
				if not public.has(nm):
					return false
				break
	return true

func visible_to(e: Dictionary) -> bool:
	return not passes() and super(e)

func _step_alarm(_dt: float):
	pass               # a guard has to reach a panel or a radio (site_stealth.gd)

func raise_alarm():
	if alarm:
		return
	alarm = true
	var ride: bool = Heists.has(mission, "driver")      # somebody is holding the way you came in
	police_t = POLICE_T + (LATE if ride else 0.0)
	if not ride:
		shut_way["shut"] = true
	if near is Dictionary and str(near.kind) == "exit":
		near = null
	for e in enemies:
		if not e.dead:
			e.state = "fight"
			e.hunt = true
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("T%s is %s. City police in %d seconds" % [str(shut_way.name).substr(1), "still open" if ride else "shut", int(police_t)], Color("#ff6b4a"), true, "Alarm")
	if ride:
		g.heists.say(mission, "driver", "That's torn it. I'm still here. Out the way you went in, and quick about it.")
	elif way != "roof":
		solids.append(Rect2((shut_way.p as Vector2) + Vector2(-30, -6 if way == "service" else 4), Vector2(60, 10)))
		build_nav()
	relight()

func step_mission(dt: float):
	super(dt)
	var w := nearest_way()
	if not w.is_empty():
		exit_p = w.p
	if police_t >= 0.0 and not dead and not leaving:
		police_t -= dt
		if police_t < 0.0:
			_police()
			waves = POLICE_WAVES - (2 if Heists.has(mission, "driver") else 1)
			wave_t = POLICE_GAP
	elif waves > 0 and not dead and not leaving:
		wave_t -= dt
		if wave_t <= 0.0:
			waves -= 1
			wave_t = POLICE_GAP
			_police()
	for e in enemies:
		if e.get("police", false) and e.dead and not e.has("told"):
			e["told"] = true
			g.law.report("police_kill", int(mission.wi), Vector2.INF, {"witnessed": true, "by": "the police"})
	music_heat = 3.0 if alarm else (2.0 if enemies.any(func(e): return not e.dead and str(e.state) == "fight") else (1.0 if not objective.done else 1.4))

## Out of the front lift, or the service lift when that one is shut.
func _police():
	var from_w: Dictionary = way_out[2] if way != "front" else way_out[1]
	var was: Dictionary = foe
	foe = g.ground.FOES.guard
	for k in range(2 + int(tier_n() / 2)):
		var e := spawn_enemy((from_w.p as Vector2) + Vector2(rng.randf_range(-26, 26), rng.randf_range(-20, 8)), 1 if way != "front" else 2, "")
		e["model"] = foe.model
		e["police"] = true
		e.state = "fight"
		e.hunt = true
		cops += 1
	foe = was
	g.audio.play("alert", Vector2.ZERO)
	g.notify("City police are coming out of %s" % str(from_w.name), Color("#8fb8ff"))

# ------------------------------------------------------------------ the job

func work_t() -> float:
	return CRACK_T * (0.5 if Heists.has(mission, "box") else 1.0)

## Your crew has been at it before you came up.
func setup(game, o := {}):
	super(game, o)
	if not mission.has("crew") or sec.is_empty():
		return
	if Heists.has(mission, "wire"):
		sec.looped = true
	if Heists.has(mission, "inside") and not bool(sec.open):
		SiteStealth.open(self)
	if not mission.get("told", false):
		mission["told"] = true
		for k in mission.crew:
			g.heists.say(mission, str(k))

## What the prize is called and how it is worked; a crew story has its own.
func says() -> Array:
	return (mission.get("words", {}) as Dictionary).get("prize", WORDS[sv()])

func _finish(q: Dictionary):
	q.done = true
	q.on = false
	got = true
	mission["took"] = true
	objective.done = true
	objective.taken = true
	sparks.append({"p": q.p, "t": 0.6, "col": Color(1.0, 0.85, 0.4)})
	g.audio.play("discover", Vector2.ZERO, -4.0)
	if not sv() in PAPERS:
		g.ground.crime(mission)        # there is nobody left on file to charge
	var l: Array = LINES[sv()]
	if mission.has("words"):
		g.comms.say(str(g.crew.by_id(int(mission.mate)).get("name", "")), str(mission.site), str(mission.words.got), Color("#ffcf6a"), false)
	else:
		g.comms.say("Your contact", str(mission.site), str(l[absi(int(mission.seed)) % l.size()]), Color("#ffcf6a"), false)

func check_objective():
	pass

func update_near():
	super()
	if near is Dictionary and str(near.kind) == "exit":
		var w := nearest_way()
		if w.is_empty() or (w.p as Vector2).distance_to(player.p) > 60.0:
			near = null
			prompt = ""

func exit_prompt() -> String:
	return "%s %s%s" % [g.controls.prompt("interact"), str(nearest_way().get("go", "Leave")), "" if objective.done else " (without what you came for)"]

func goal_prompt(q: Dictionary) -> String:
	return "%s  %d%%" % [says()[1], int(100.0 * float(q.t) / work_t())] if working else g.controls.prompt("interact") + " " + str(says()[2])

func objective_text() -> String:
	var where := str(pd.rooms[goal_room][0]).to_lower()
	if objective.done:
		if alarm:
			return "You have it. Get out by %s" % _open_names()
		return "You have it, and nobody knows. Leave any way you like"
	var what: String = str(says()[3]) % where
	return "%s, %d m" % [what, int((goals[0].p as Vector2).distance_to(player.p) / 10.0)]

func _open_names() -> String:
	var l: Array = way_out.filter(func(w): return not w.get("shut", false)).map(func(w): return str(w.name))
	return " or ".join(l)

func feed_suit():
	super()
	if suit == null:
		return
	var line := "unseen"
	if alarm:
		line = "ALARM  ·  police in %d s" % ceili(police_t) if police_t >= 0.0 else "ALARM  ·  the police are here"
	elif passes():
		line = "your pass is good here"
	elif pass_ok and not got:
		line = "put the gun away" if gun_out() else "no visitors past this point"
	elif enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
		line = "seen"
	var here: String = gr.place(floori(player.p.x / T), floori(player.p.y / T))
	suit.set_place(str(mission.name), "%s  ·  %s" % [here if here != "" else "A corridor", line])

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if alarm else "penthouse"

func lamp_light(i: int, _p: Vector2) -> Array:
	if alarm:
		return [InteriorLight.RED, 0.85, 3.6] if i % 2 == 0 else [InteriorLight.WARM, 0.35, 3.0]
	if not sv() in OFFICE:
		return [InteriorLight.WARM, 1.0, 3.6] if i % 3 != 2 else [InteriorLight.LANTERN, 0.8, 3.2]
	return [InteriorLight.SOFT, 0.85, 3.6] if i % 3 != 1 else [InteriorLight.CYAN, 0.7, 3.4]

func paint_light(lm):
	# the city's own light through the windows, and the skylight's square
	for q in tiles:
		for d in Grid.DIRS:
			if not full(q.x + d.x, q.y + d.y):
				var p := (Vector2(q) + Vector2(0.5, 0.5)) * T + Vector2(d) * T * 0.3
				lm.pool(p, T * 2.2, NEON[neon(0 if q.x < mw / 2 else 1)], 0.16)
	lm.pool(skylit, T * 4.2, Color(0.62, 0.72, 1.0), 0.75)
	lm.pool(prize_p + Vector2(0, 16), T * 2.4, Color(1.0, 0.84, 0.5), 0.8)
	for w in way_out:
		if not w.get("shut", false) and str(w.k) != "roof":
			lm.pool(w.p, T * 2.4, Color(0.45, 1.0, 0.75), 0.7)
	SiteStealth.paint(self, lm)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	for w in way_out:
		if visible_at(w.p, 90.0):
			draw_way(v, w, w.get("shut", false))
	draw_prize(v)

func draw_way(v, w: Dictionary, off: bool):
	var z0 := Color(0, 0, 0, 1)
	var p: Vector2 = w.p
	if str(w.k) == "roof":
		if not off:
			v.put("vx_rf_rope", p, 0.0, 1.0, z0, 0.0, p.y - 1.0)
		v.add_light(p, 60.0, 130.0, Color(1.0, 0.25, 0.2) if off else Color(0.6, 0.75, 1.0), 0.7)
		return
	var gate := p + Vector2(0, 14.0 if str(w.k) == "front" else -12.0)
	if off:
		v.put("vx_rf_shutter", gate, 0.0, 1.0, z0, 0.0, gate.y)
		v.add_light(gate, 24.0, 100.0, Color(1.0, 0.2, 0.15), 0.6 + 0.4 * sin(t * 7.0))
	else:
		v.put("vx_int_floor_grate", p, 0.0, 1.2, tint(RUST_SLOT), 0.6, -7500.0)

func draw_prize(v):
	var z0 := Color(0, 0, 0, 1)
	if sv() == "home":
		v.put("vx_rf_safe_open" if got else "vx_rf_safe", prize_p, 0.0, 1.0, z0, 0.0, prize_p.y + 6.0)
	elif sv() == "bank":
		v.put("vx_rf_vault_open" if got else "vx_rf_vault", prize_p, 0.0, 1.0, z0, 0.0, prize_p.y + 10.0)
	elif sv() == "tally":
		v.put("vx_dw_book_burned" if got else "vx_dw_book", prize_p, 0.0, 1.0, z0, 0.0, prize_p.y + 8.0)
		v.add_light(prize_p + Vector2(28 if not got else -6, 4), 26.0, 80.0, Color(1.0, 0.55, 0.2), 1.0 + 0.2 * sin(t * 11.0))
	elif sv() == "records":
		v.put("vx_ph_console", prize_p, 0.0, 1.0, z0, 0.0, prize_p.y + 8.0)
	else:
		v.put("vx_rf_drawing", prize_p, 0.0, 1.0, z0, 0.0, prize_p.y + 14.0)
	v.add_light(prize_p + Vector2(0, 12), 26.0, 90.0, Color(0.4, 0.9, 1.0) if sv() in OFFICE else Color(1.0, 0.8, 0.4), 0.7)

func draw_goal(_v, _q: Dictionary):
	pass
