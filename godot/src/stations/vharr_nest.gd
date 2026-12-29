extends "res://src/stations/deep_site.gd"
## A Vharr nest on foot (mission overhaul stage 8, Dec 2026; contract type and
## scene mode "nest"). You cut your way in at one end; the heart beats at the
## other. `sv` says what for:
##
##   heart   kill it, then get out before the nest goes dark round you
##   crew    three people in resin, cut free and walked back
##   map     sensors in five chambers; pays less if you wake the place
##   egg     (illegal) carry a royal egg out before noise hatches it
##   scent   smash the glass that remembers yours (careers/records_job.gd,
##           after a way out of the Larder: larder.gd). They all hear it go
##
## What is only here:
##
##   noise    shots, blasts and running feet stir the eggs and the sleepers in
##            earshot. A clutch that has had enough hatches. Silencers, knives
##            and slow feet keep them shut, and F slits a clutch for good
##   doors    muscle, across the tunnels. They open on the heartbeat, for
##            every Vharr that comes near, and for a cutting torch (loudly)
##   acid     a pool that burns everyone. They keep out of it on their rounds
##            and forget it when they see you. Prick its gland and it comes out
##   vats     what answers the alarm climbs out of these. Drain them first
##   heart    shut behind its plates but for the beat. Three arteries hold them
##   dying    with the heart gone the doors hang slack, the lights go out from
##            the heart outwards, and after DYE_T seconds acid comes up
##
## Who goes about their work in it: nest_life.gd.
##
## The shape is a field (f()): so many tiles inside the wall, less than nothing
## outside it. Feet, eyes and walls all ask it, so nothing here follows the
## tiles. There are two maps (m.map): the long nest (ROOMS) and the shell, wound
## round its heart (SHELL). Each is the same every time, mirrored for half of the
## seeds; outlines, eggs, sleepers and what lies about change. What the
## nest gives away about its makers is in TOLD, a line a job. Models: art/voxel/pipeline/vharr_nest.py
## (vx_vn_*).

## What you hear once the job is done, the next line each time you do that kind:
## the Voice, someone you cut free, or the nest itself on your sensors. Only
## what the Codex says too (lore_makers, lore_scent, lore_vats).
const TOLD := {
	"heart": ["We made that heart. We remember it. We remember every one we ever made. Do you remember yours?",
		"We had hands once. Small ones, and soft. We gave them up so that we could go on making. You will not stop that with a knife.",
		"You stop one mouth and there are six billion. They were hungry before you came. They are hungry now."],
	"crew": ["It never tried to eat us. It took a little blood, and the vat beside me started growing something new. I didn't like its hands.",
		"They don't talk in there. The big one opens its wings, there's a smell like hot copper, and every one of them turns round at once.",
		"I watched one hatch. It looked about, walked to a door and stood guard. Nobody showed it how. It already knew."],
	"map": ["...grow the digger. Grow the hauler. Something is coming to eat us. Grow something worse...",
		"...the star is cold. Feed the vats. The star is cold. Feed the vats...",
		"...no scent from home. No lights to steer by. Stay close to the heart. Stay close..."],
	"egg": ["You have taken a thing we designed, and you do not know what it is for. We do.",
		"That one was to carry our own scent, and be obeyed. Where you are taking it, nobody will obey it. It will still be hungry.",
		"Your buyer wants it for a shelf. We gave it one purpose, trader. It was not a shelf."]}

## name, middle and half size (tiles)
const ROOMS := [
	["The way in", Vector2(14, 57), Vector2(5.4, 5.0)],
	["The brood bed", Vector2(32, 49), Vector2(7.6, 6.6)],
	["The high brood", Vector2(21.5, 29.5), Vector2(7.2, 6.6)],
	["The dry pocket", Vector2(8.5, 41.5), Vector2(4.4, 4.0)],
	["The acid pool", Vector2(44.5, 23.5), Vector2(9.6, 8.2)],
	["The royal chamber", Vector2(61, 11.5), Vector2(5.8, 5.2)],
	["The vats", Vector2(76.5, 27), Vector2(10.2, 8.0)],
	["The resting hall", Vector2(54, 46.5), Vector2(10.6, 7.6)],
	["The bone pit", Vector2(41.5, 64), Vector2(4.8, 4.2)],
	["The low brood", Vector2(77.5, 53), Vector2(7.2, 6.2)],
	["The old wreck", Vector2(96, 61), Vector2(8.6, 6.4)],
	["The heart", Vector2(97, 38), Vector2(10.6, 9.6)]]
const TUNNELS := "The tunnels"
## from, to, bends between them, and whether a door closes it
const LINKS := [
	[0, 1, [Vector2(21, 59.5), Vector2(25, 53)], false],
	[1, 2, [Vector2(30.5, 40), Vector2(24, 38)], false],
	[2, 3, [Vector2(13, 34)], false],
	[2, 4, [Vector2(30, 24), Vector2(34, 26)], false],
	[4, 5, [Vector2(50, 14.5), Vector2(54.5, 13.5)], false],
	[4, 6, [Vector2(57, 29), Vector2(63, 24.5)], false],
	[4, 7, [Vector2(47.5, 34), Vector2(51.5, 37)], true],
	[1, 7, [Vector2(40, 52), Vector2(43, 49)], false],
	[7, 6, [Vector2(65, 40.5), Vector2(69, 36.5)], true],
	[7, 9, [Vector2(65.5, 51.5), Vector2(69, 54.5)], true],
	[6, 11, [Vector2(86, 31), Vector2(88.5, 31.5)], true],
	[9, 11, [Vector2(85, 49), Vector2(89, 46.5)], true],
	[9, 10, [Vector2(84.5, 58), Vector2(88, 62)], false],
	[1, 8, [Vector2(34, 57.5), Vector2(37, 63)], false],
	[8, 7, [Vector2(47, 62), Vector2(50.5, 55)], false]]
## The second map, the shell: the same kinds of chamber wound round the heart.
## The way in goes once round the outside and then once round the heart; the
## doors are short cuts from one turn to the next. In the order of ROOMS.
const SHELL := [
	["The way in", Vector2(99, 52), Vector2(5.4, 5.0)],
	["The brood bed", Vector2(22, 66), Vector2(7.6, 6.6)],
	["The high brood", Vector2(32, 43), Vector2(7.2, 6.6)],
	["The dry pocket", Vector2(13.5, 45), Vector2(4.4, 4.0)],
	["The acid pool", Vector2(27, 18), Vector2(9.6, 8.2)],
	["The royal chamber", Vector2(82, 44), Vector2(5.8, 5.2)],
	["The vats", Vector2(58, 18), Vector2(10.2, 8.0)],
	["The resting hall", Vector2(50, 64), Vector2(10.6, 7.6)],
	["The bone pit", Vector2(62, 80), Vector2(4.8, 4.2)],
	["The low brood", Vector2(80, 66), Vector2(7.2, 6.2)],
	["The old wreck", Vector2(85, 21), Vector2(8.6, 6.4)],
	["The heart", Vector2(55, 42), Vector2(10.6, 9.6)]]
const SHELL_LINKS := [
	[0, 9, [Vector2(95, 60), Vector2(89, 64)], false],
	[9, 8, [Vector2(76, 75), Vector2(70, 79)], false],
	[8, 1, [Vector2(48, 82), Vector2(33, 77)], false],
	[1, 3, [Vector2(14, 58), Vector2(12.5, 51)], false],
	[3, 4, [Vector2(12.5, 35), Vector2(17, 27)], false],
	[4, 6, [Vector2(39, 13.5), Vector2(46, 13)], false],
	[6, 10, [Vector2(69, 13.5), Vector2(75, 16)], false],
	[10, 5, [Vector2(89, 31), Vector2(86, 38)], false],
	[5, 7, [Vector2(75, 52), Vector2(67, 57)], false],
	[7, 2, [Vector2(38, 57), Vector2(32, 51)], false],
	[9, 7, [Vector2(71, 67.5), Vector2(64, 66.5)], true],
	[1, 7, [Vector2(31, 67.5), Vector2(38, 66.5)], true],
	[4, 2, [Vector2(30, 28), Vector2(32, 35)], true],
	[6, 11, [Vector2(59, 27), Vector2(56, 32)], true],
	[2, 11, [Vector2(38.5, 44), Vector2(43.5, 42.5)], true]]
const TUNNEL_R := 1.6
const FAR := 7.0                 # tiles from a wall at which nothing is left of the nest
const EGGS_IN := {1: 4, 2: 4, 9: 4, 11: 1}
## who is awake in each room, and who isn't
const ROUNDS := [0, 1, 1, 0, 1, 1, 2, 1, 0, 1, 1, 0, 1]

const BEAT := 5.2                # s from one beat to the next
const BEAT_FAST := 3.9           # and once it knows you are there
const OPEN_T := 2.5              # how long a door stays open for it
const DOOR_HALF := 34.5          # half of an open doorway (world units)
const DOOR_SEE := 0.8            # shut this far, nobody sees past it
const NIP := 5.0

const DIN_RATE := 0.62           # what steady fire beside a clutch does in a second
const LOUD := 445.0              # how far a plain gun is heard: a silenced one stirs them about a third as much
const DIN_T := 0.3               # how long one shot rings
const BLAST_STIR := 0.8
const RUN_R := 105.0
const RUN_RATE := 0.26
const CLEAR := 0.45              # tiles between a wall and anybody's way past it
const CALM := 0.07               # what they forget in a second
const NEAR_WAKE := 38.0          # walk this close to a sleeper and it stirs
const BROOD_MAX := 9             # young ones about at once
const CLUTCH_HP := 34.0

const POOL_R := Vector2(5.0, 3.7)
const SURGE := 1.62              # how far out of its bed the gland sends it
const SURGE_WARN := 1.6
const SURGE_T := 5.0
const SURGE_CD := 24.0
const ACID_DMG := 15.0           # a second, to you
const ACID_FOE := 0.62           # a second, of an ordinary one's health

const HEART_K := 9.0             # its health in ordinary Vharr
const PLATES := 0.14             # what gets through when they are shut
const HEART_R := 42.0
const DYE_T := 80.0
const DARK_V := 16.0             # wu a second the dark spreads at
const READ_T := 9.0              # a sensor's reading
const MAP_CUT := 0.6
const EGG_SLOW := 0.78

const AMBER := Color(1.0, 0.62, 0.28)
const BLOOD := Color(1.0, 0.2, 0.16)
const BILE := Color(1.0, 0.72, 0.24)
const VIOLET := Color(0.62, 0.46, 1.0)
const DUSK := Color(0.5, 0.45, 0.95)
const WORK := Color(1.0, 0.76, 0.48)
const ROOM_COL := [WORK, AMBER, AMBER, BLOOD, BILE, AMBER, VIOLET, DUSK, BLOOD, AMBER, Color(0.5, 0.78, 1.0), BLOOD, BLOOD]
const CREW := ["Marlow Reyes", "Ines Tamm", "Piet Aldous", "Hana Sorrel", "Joss Whitlock", "Dev Okafor"]

var halls: Array = ROOMS          # this map's chambers and tunnels
var links: Array = LINKS
var pool_c := Vector2(44.5, 24.0)
var field := PackedFloat32Array()        # f() at every half tile
var fw := 0
var fh := 0
var runs: Array = []             # the middle of every tunnel, a line of points
var rim: Array = []              # [point on the outline, which way the floor is]
var doors: Array = []            # {p, n (along the tunnel), k (0 open .. 1 shut), burnt}
var clutches: Array = []         # {p, v, stir, st, hp, room, box}
var vats: Array = []             # {p, live, v}
var beat := 0.0                  # s since the last one
var din := {}                    # {p, r, t}: the last loud thing you did
var surge := {"t": -1.0, "cd": 0.0, "k": 1.0}
var acid_t := 0.0
var heart_p := Vector2.ZERO
var heart := {}                  # the enemy that stands for it, on that job
var stopped := false             # it is dead
var dying := -1.0                # s since
var dark_n := -1
var cuts := 0
var carry := {}                  # the egg on your back: {stir}
var lost_eggs := 0
var woke := false

## The Larder and what else is built on this have people of their own.
func make_life():
	return load("res://src/stations/nest_life.gd").new(self, int(mission.seed) ^ 0x51fa) if str(get_script().resource_path) == "res://src/stations/vharr_nest.gd" else null

func theme_name() -> String:
	return "nest"

func site_theme() -> String:
	return "nest"

## Roots and cast shells.
func low_kit() -> Dictionary:
	return {"look": "nest", "per": 90}

## The acid, where it runs out to, and the ground in front of the heart.
func low_keep() -> Array:
	var c := at(pool_c.x, pool_c.y)
	var out: Array = [Rect2(c - POOL_R * T * SURGE, POOL_R * T * SURGE * 2.0), Rect2(heart_p, Vector2.ZERO).grow(HEART_R + 40.0)]
	for d in doors:
		out.append(Rect2(d.p, Vector2.ZERO).grow(60.0))
	return out

# ------------------------------------------------------------------ its shape

## Tiles inside the outline at p (world units); below zero is wall.
func f(p: Vector2) -> float:
	var x := p.x / T * 2.0
	var y := p.y / T * 2.0
	if x < 0.0 or y < 0.0 or x >= fw - 1.0 or y >= fh - 1.0:
		return -FAR
	var x0 := int(x)
	var y0 := int(y)
	x -= x0
	y -= y0
	var i := y0 * fw + x0
	return lerpf(lerpf(field[i], field[i + 1], x), lerpf(field[i + fw], field[i + fw + 1], x), y)

## Which way is in, at a point on the outline.
func inward(p: Vector2) -> Vector2:
	return Vector2(f(p + Vector2(9, 0)) - f(p - Vector2(9, 0)), f(p + Vector2(0, 9)) - f(p - Vector2(0, 9))).normalized()

func floor_at(p: Vector2) -> bool:
	return f(p) > 0.0

static func _smooth(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25

func _grow():
	fw = mw * 2 + 1
	fh = mh * 2 + 1
	field.resize(fw * fh)
	field.fill(-FAR)
	var owner := PackedInt32Array()          # the room each half tile belongs to
	owner.resize(fw * fh)
	owner.fill(halls.size())
	var best := PackedFloat32Array()
	best.resize(fw * fh)
	best.fill(-0.7)
	for i in range(halls.size()):
		var c := at(halls[i][1].x, halls[i][1].y) / T
		var r: Vector2 = halls[i][2]
		var dc := dice("room%d" % i)
		var a := [dc.randf() * TAU, dc.randf() * TAU, dc.randf() * TAU]
		for y in range(maxi(0, floori((c.y - r.y - FAR) * 2)), mini(fh, ceili((c.y + r.y + FAR) * 2) + 1)):
			for x in range(maxi(0, floori((c.x - r.x - FAR) * 2)), mini(fw, ceili((c.x + r.x + FAR) * 2) + 1)):
				var q := Vector2(x * 0.5 - c.x, y * 0.5 - c.y)
				var l := (q / r).length()
				var an := q.angle()
				var v := (q.length() * (1.0 / l - 1.0) if l > 0.01 else r.y) + 0.42 * sin(an * 3.0 + a[0]) + 0.3 * sin(an * 5.0 + a[1]) + 0.2 * sin(an * 9.0 + a[2])
				var k := y * fw + x
				field[k] = _smooth(field[k], v, 1.6)
				if v > best[k]:
					best[k] = v
					owner[k] = i
	for li in range(links.size()):
		var l: Array = links[li]
		var pts: Array = [halls[l[0]][1]] + (l[2] as Array) + [halls[l[1]][1]]
		var run: Array = []
		for i in range(pts.size() - 1):
			for k in range(7):
				var q: Vector2 = (pts[i] as Vector2).cubic_interpolate(pts[i + 1], pts[maxi(0, i - 1)], pts[mini(pts.size() - 1, i + 2)], k / 7.0)
				run.append(at(q.x, q.y))
		run.append(at(pts.back().x, pts.back().y))
		runs.append(run)
		var ph := dice("run%d" % li).randf() * TAU
		for i in range(run.size() - 1):
			var p0: Vector2 = run[i] / T
			var p1: Vector2 = run[i + 1] / T
			var wide := TUNNEL_R + (0.0 if l[3] else 0.28 * sin(i * 0.9 + ph))
			for y in range(maxi(0, floori((minf(p0.y, p1.y) - FAR) * 2)), mini(fh, ceili((maxf(p0.y, p1.y) + FAR) * 2) + 1)):
				for x in range(maxi(0, floori((minf(p0.x, p1.x) - FAR) * 2)), mini(fw, ceili((maxf(p0.x, p1.x) + FAR) * 2) + 1)):
					var q := Vector2(x * 0.5, y * 0.5)
					var v := wide - Geometry2D.get_closest_point_to_segment(q, p0, p1).distance_to(q)
					var k := y * fw + x
					if v > -FAR:
						field[k] = _smooth(field[k], v, 0.9) if v > field[k] - 0.9 else field[k]
	for y in range(mh):
		for x in range(mw):
			var on := false
			for q in [Vector2i(1, 1), Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]:
				on = on or field[(y * 2 + q.y) * fw + x * 2 + q.x] > 0.0
			if on:
				gr.put(x, y, 0.0, "flesh", names[owner[(y * 2 + 1) * fw + x * 2 + 1]])

## How deep into a room (tiles; less than nothing outside it).
func room_depth(i: int, p: Vector2) -> float:
	var q := (p - at(halls[i][1].x, halls[i][1].y)) / T
	var l := (q / (halls[i][2] as Vector2)).length()
	return q.length() * (1.0 / l - 1.0) if l > 0.01 else 4.0

func mid(i: int) -> Vector2:
	return at(halls[i][1].x, halls[i][1].y)

## A place in room i, off its middle by so many tiles.
func in_room_at(i: int, x: float, y: float) -> Vector2:
	return mid(i) + Vector2(-x if flip else x, y) * T

func generate():
	read_city()
	air = Color(0.09, 0.02, 0.05)
	side = "vharr"
	mw = 114
	mh = 77
	if second():
		halls = SHELL
		links = SHELL_LINKS
		pool_c = Vector2(27, 18.5)
		mw = 114
		mh = 93
	flip = int(mission.seed) % 2 == 1
	bs = {"name": "the hole you cut", "hall": "#5c2430", "theme": "nest", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	names = halls.map(func(r): return r[0]) + [TUNNELS]
	_grow()
	settle(names)
	for i in range(names.size()):
		bs.posts.append([names[i], ROUNDS[i]])
	start_room = 0
	goal_room = 11
	hatch = in_room_at(0, -1.4, -1.6)
	way_out = [{"k": "hatch", "p": hatch, "name": "the hole you cut", "go": "Leave"}]
	exit_p = hatch
	from_room = 6
	from = mid(6)
	heart_p = mid(11)
	player.p = hatch + Vector2(-24 if flip else 24, 40)
	for r in runs:
		for i in range(r.size() - 1):
			if range(halls.size()).all(func(k): return room_depth(k, r[i]) < 3.2):
				lanes.append([r[i], r[i + 1]])
	_floor()
	_shell()
	_doors()
	_pool_bed()
	_heart_room()
	_vat_room()
	_job()
	_eggs()
	_dress()
	objective = {"kind": "nest", "p": heart_p, "done": false, "taken": false}
	_people()

func _floor():
	for q in tiles:
		statics.append(["vx_vn_floor_%d%d" % [q.x % 4, 3 - q.y % 4], (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -2.4, -10000.0 + q.y])

## How high something may stand at p and hide no floor behind it.
func _clear_h(p: Vector2) -> float:
	var k := 5.0
	while k < 60.0:
		if f(p - Vector2(0, k)) > 0.05 or f(p - Vector2(10, k)) > 0.05 or f(p - Vector2(-10, k)) > 0.05:
			break
		k += 5.0
	return (k - 5.0) / tan(deg_to_rad(view_deg))

## The walls stand along the outline, each turned to the floor; the nest's own
## body is heaped up behind them and falls away at its edges.
func _shell():
	var grid := {}
	for y in range(fh - 1):
		for x in range(fw - 1):
			var i := y * fw + x
			var a := field[i]
			var b := field[i + 1]
			var c := field[i + fw]
			var d := field[i + fw + 1]
			if (a > 0.0) == (b > 0.0) and (a > 0.0) == (c > 0.0) and (a > 0.0) == (d > 0.0):
				continue
			var s := Vector2.ZERO
			var n := 0
			for e in [[a, b, Vector2(0, 0), Vector2(1, 0)], [a, c, Vector2(0, 0), Vector2(0, 1)], [b, d, Vector2(1, 0), Vector2(1, 1)], [c, d, Vector2(0, 1), Vector2(1, 1)]]:
				if (float(e[0]) > 0.0) != (float(e[1]) > 0.0):
					s += (e[2] as Vector2).lerp(e[3], float(e[0]) / (float(e[0]) - float(e[1])))
					n += 1
			var p := (Vector2(x, y) + s / maxf(n, 1.0)) * T * 0.5
			var cell := Vector2i(p / 16.0)
			var crowded := false
			for v in range(-1, 2):
				for u in range(-1, 2):
					for o in grid.get(cell + Vector2i(u, v), []):
						crowded = crowded or (o as Vector2).distance_to(p) < 14.0
			if crowded:
				continue
			grid[cell] = grid.get(cell, []) + [p]
			rim.append([p, inward(p)])
	var r := dice("walls")
	for q in rim:
		var n: Vector2 = q[1]
		var c: Vector2 = (q[0] as Vector2) - n * 9.0
		var high := _clear_h(c)
		var kind := "hi" if high > 36.0 else ("mid" if high > 19.0 else "lo")
		var v := r.randi() % 100
		var k := 0
		if kind == "lo":
			k = v % 3
		elif v < 46:
			k = 1 if v < 14 else (2 if v < 28 else (3 if v < 38 else 4))
		var one := ["vx_vn_wall_%s%s" % [kind, "" if k == 0 else "_v%d" % (k + 1)], c, n.angle() - PI * 0.5 + r.randf_range(-0.08, 0.08), RUST_SLOT, r.randf_range(-3.0, 0.0), c.y + 4.0]
		if kind == "lo":
			props.append(one)
		else:
			one[5] = -5000.0 + c.y
			statics.append(one)
	# the body of it
	var y := 6.0
	while y < mh * T:
		var x := 6.0 + (int(y / 26.0) % 2) * 13.0
		while x < mw * T:
			var p := Vector2(x + r.randf_range(-7, 7), y + r.randf_range(-6, 6))
			x += 26.0
			var d := -f(p)
			if second() and ((p / T - at(56, 45) / T) / Vector2(36, 31)).length() < 1.0:
				d = minf(d, 3.2)                 # between the turns it is solid
			if d < 0.95 or d > FAR - 0.35:
				continue
			var top := minf(_clear_h(p + Vector2(0, -10)) * 0.92 + 3.0, 34.0 + 12.0 * minf(d, 2.4) + r.randf_range(-5, 5))
			if d > 3.2:
				top -= 17.0 * (d - 3.2) * (d - 3.2)
			var deep := top < -6.0
			var nm: String = ("vx_vn_deep" if deep else "vx_vn_mound") + ["", "_v2", "_v3", "_v4", "_v5", "_v6"][r.randi() % (3 if deep else 6)]
			statics.append([nm, p, r.randf() * TAU, RUST_SLOT, top - 26.0, -5000.0 + p.y + (0.0 if d < 3.4 else -14.0)])
			if d > 4.4 and r.randf() < 0.16:
				var out := -inward(p)
				if f(p + out * T * 5.0) <= -FAR + 0.1:
					statics.append(["vx_vn_spine" + ["", "_v2", "_v3"][r.randi() % 3], p + out * 26.0, out.angle() + r.randf_range(-0.25, 0.25), RUST_SLOT, top - 12.0, -4990.0 + p.y])
		y += 22.0

func hang(_q: Vector2i, _z: float, _f: String):
	pass

func _haze_mesh() -> Array:
	return [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]

# --------------------------------------------------------------------- doors

func _doors():
	for i in range(links.size()):
		if not links[i][3]:
			continue
		var run: Array = runs[i]
		var best := -INF
		var at_i := 1
		for k in range(1, run.size() - 1):
			var v := INF
			for m in range(halls.size()):
				v = minf(v, -room_depth(m, run[k]))
			if v > best:
				best = v
				at_i = k
		var d := {"p": run[at_i], "n": ((run[at_i + 1] as Vector2) - run[at_i - 1]).normalized(), "k": 1.0, "burnt": false, "i": doors.size()}
		doors.append(d)
		for s in [-1.0, 1.0]:
			use("burn", d.p + d.n * 25.0 * s, 3.8, "Burn this door open (loud)", "Burning through", {"i": d.i})

## Where p is, seen from a door: x across it, y through it.
static func _at_door(d: Dictionary, p: Vector2) -> Vector2:
	var q: Vector2 = p - (d.p as Vector2)
	return Vector2(q.dot((d.n as Vector2).orthogonal()), q.dot(d.n))

func door_gap(d: Dictionary) -> float:
	return DOOR_HALF * (1.0 - float(d.k))

func in_leaf(d: Dictionary, p: Vector2, r: float) -> bool:
	if d.burnt or float(d.k) < 0.05 or (d.p as Vector2).distance_squared_to(p) > 3600.0:
		return false
	var q := _at_door(d, p)
	return absf(q.y) < 7.0 + r * 0.6 and absf(q.x) > door_gap(d) - r and absf(q.x) < 52.0

func blocked(p: Vector2, r: float) -> bool:
	for d in doors:
		if in_leaf(d, p, minf(r, 7.0)):
			return true
	return super(p, r)

func _step_doors(dt: float):
	var open := beat < OPEN_T
	for d in doors:
		if d.burnt:
			d.k = 0.0
			continue
		var want := 0.0 if open else 1.0
		if stopped:
			want = 0.0
		elif not open and enemies.any(func(e): return not e.dead and not e.get("asleep", false) and not e.has("heart") and (e.p as Vector2).distance_to(d.p) < 44.0) or not open and life != null and life.at_door(d.p):
			want = 0.0                       # it knows its own
		var was: float = d.k
		d.k = move_toward(was, want, dt / (0.42 if want < was else 0.75))
		if was < 0.3 and float(d.k) >= 0.3 and (player.p as Vector2).distance_to(d.p) < 320.0:
			feel.sound("nest_door", feel.far_db(d.p, -11.0))
		if float(d.k) <= was:
			continue
		for b in [player] + hostages + allies + enemies:
			if b.get("dead", false) or b.has("heart") or not in_leaf(d, b.p, 6.0):
				continue
			var q := _at_door(d, b.p)
			if absf(q.x) < door_gap(d) + 1.0 and float(d.k) < 0.86:
				continue                     # still room to squeeze through
			var out: float = 14.0 * (1.0 if q.y >= 0.0 else -1.0)
			b.p = clear_spot((d.p as Vector2) + (d.n as Vector2) * out + (d.n as Vector2).orthogonal() * clampf(q.x, -20.0, 20.0))
			if is_same(b, player):
				hurt_player(NIP, d.p, true)
				g.notify("The door shuts on you and spits you out", Color("#ffb347"))

# --------------------------------------------------------------------- sight

func los(a: Vector2, b: Vector2) -> bool:
	var l := a.distance_to(b)
	var n := ceili(l / 11.0)
	for i in range(1, n + 1):
		if f(a.lerp(b, float(i) / n)) < -0.08:
			return false
	for d in doors:
		if float(d.k) < 0.05 or d.burnt or (Geometry2D.get_closest_point_to_segment(d.p, a, b) as Vector2).distance_squared_to(d.p) > 2700.0:
			continue
		var u := _at_door(d, a)
		var v := _at_door(d, b)
		if (u.y > 0.0) == (v.y > 0.0):
			continue
		var x := lerpf(u.x, v.x, u.y / (u.y - v.y))
		if float(d.k) > DOOR_SEE or absf(x) > door_gap(d) + 5.0:
			return false
	return super(a, b)

func see_r() -> float:
	return super() * 0.9

# ------------------------------------------------------------------ the acid

func _pool_bed():
	var c := at(pool_c.x, pool_c.y)
	var r := dice("pool")
	var y := -POOL_R.y * T
	while y <= POOL_R.y * T:
		var x := -POOL_R.x * T
		while x <= POOL_R.x * T:
			var p := c + Vector2(x, y)
			if pool_at(p, 0.8):
				statics.append(["vx_vn_pool" + ("" if r.randf() < 0.8 else ["_v2", "_v3"][r.randi() % 2]), p, 0.0, RUST_SLOT, 0.3, -9500.0 + p.y])
			x += 11.0
		y += 11.0
	var n := 34
	for k in range(n):
		var a := k * TAU / n
		var p := c + Vector2(cos(a) * POOL_R.x, sin(a) * POOL_R.y) * T * _pool_wave(a)
		var out := Vector2(cos(a) / POOL_R.x, sin(a) / POOL_R.y).normalized()
		statics.append(["vx_vn_lip" + ("" if k % 3 else "_v2"), p, (-out).angle() - PI * 0.5, RUST_SLOT, -0.6, -9000.0 + p.y])
	vox.material.set_shader_parameter("bile", 1.0)
	var gp := in_room_at(4, -5.4, -4.4)
	covers.append(Rect2(gp - Vector2(22, 12), Vector2(44, 24)))
	use("gland", gp + Vector2(0, 24), 1.1, "Prick the gland (the acid comes out)", "Cutting into it", {"at": gp})

var bile_mat: ShaderMaterial

## The pool is drawn live over the baked floor: it rolls, bubbles and spits.
func sea_material() -> ShaderMaterial:
	if bile_mat == null:
		var c := at(pool_c.x, pool_c.y)
		bile_mat = load("res://src/art/liquid.gd").floor_material().duplicate()
		bile_mat.set_shader_parameter("bile", Vector4(c.x, c.y, POOL_R.x * T, POOL_R.y * T))
	return bile_mat

func _pool_wave(a: float) -> float:
	return 1.0 + 0.07 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 5.0 + 2.0)

## Is p in the pool, were it k times its size?
func pool_at(p: Vector2, k := 1.0) -> bool:
	var q := (p - at(pool_c.x, pool_c.y)) / T / POOL_R
	return q.length() < k * _pool_wave(q.angle())

func in_acid(p: Vector2) -> bool:
	return pool_at(p, float(surge.k) - 0.06)

func _step_acid(dt: float):
	surge.cd = maxf(0.0, float(surge.cd) - dt)
	if float(surge.t) >= 0.0:
		surge.t = float(surge.t) + dt
		var u: float = float(surge.t) - SURGE_WARN
		surge.k = 1.0 if u < 0.0 else 1.0 + (SURGE - 1.0) * minf(1.0, u * 2.2) * clampf((SURGE_T - u) * 1.4, 0.0, 1.0)
		if u >= 0.0 and u - dt < 0.0:
			feel.sound("acid_splash", feel.far_db(at(pool_c.x, pool_c.y), 0.0))
		if u > SURGE_T:
			surge.t = -1.0
			surge.k = 1.0
	acid_t -= dt
	if acid_t > 0.0:
		return
	acid_t = 0.25
	if visible_at(at(pool_c.x, pool_c.y), 330.0) and rng.randf() < 0.8:
		var a := rng.randf() * TAU                          # it fumes
		acts.smoke(at(pool_c.x, pool_c.y) + Vector2(cos(a) * POOL_R.x, sin(a) * POOL_R.y) * T * sqrt(rng.randf()) * 0.85 * float(surge.k), 6.0, rng.randf_range(1.2, 1.8))
	if in_acid(player.p):
		hurt_player(ACID_DMG * 0.25 * (0.8 + 0.12 * tier_n()), player.p + Vector2(0, 1), true)
	for a in allies:
		if not a.down and in_acid(a.p):
			hurt_ally(a, ACID_DMG * 0.25, a.p + Vector2(0, 1))
	for e in enemies:
		if e.dead or e.has("heart") or str(e.get("brood", "")) == "spitter" or float(e.get("z", 0.0)) > 4.0 or not in_acid(e.p):
			continue
		hurt_enemy(e, float(foe.hp) * float(td().hp) * ACID_FOE * 0.25, e.p + Vector2(0, 1), true, false)
		if e.dead:
			feel.sound("acid_splash", feel.far_db(e.p, -4.0))

## On their rounds they walk round it. Straight at you, they don't look.
func build_nav():
	super()
	# a wall that curves lets you stand at a point and not beside it: a way
	# keeps a body's width and a little more off it
	var n := nav_size()
	for x in range(n.x):
		for y in range(n.y):
			var c := Vector2i(x, y)
			if not walk_astar.is_point_solid(c) and f(nav_centre(c)) < CLEAR:
				walk_astar.set_point_solid(c, true)
				astar.set_point_solid(c, true)
	for grid in [astar, walk_astar]:
		var lo := nav_cell(at(pool_c.x, pool_c.y) - POOL_R * T * 1.2)
		var hi := nav_cell(at(pool_c.x, pool_c.y) + POOL_R * T * 1.2)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				if pool_at(nav_centre(Vector2i(x, y)), 1.12):
					grid.set_point_weight_scale(Vector2i(x, y), 9.0)

# -------------------------------------------------------------- eggs, sleepers

func _eggs():
	for i in EGGS_IN:
		for k in range(EGGS_IN[i]):
			var l := scatter("", i, 1, Vector2(44, 28))
			if l.is_empty():
				continue
			var p: Vector2 = l[0]
			props.pop_back()
			clutches.append({"p": p, "v": rng.randi() % 3, "stir": 0.0, "st": "", "hp": CLUTCH_HP, "room": i, "box": Rect2(p - Vector2(22, 14), Vector2(44, 28))})
			use("slit", p + Vector2(0, 26), 1.5, "Slit the clutch, quietly", "Cutting it open", {"i": clutches.size() - 1})

## Something loud: k says how much of a blast it was (0: a shot).
func noise(p: Vector2, r: float, k := 0.0):
	if k <= 0.0:
		din = {"p": p, "r": r, "t": DIN_T}
		return
	for c in clutches:
		if str(c.st) == "":
			c.stir = float(c.stir) + k * clampf(1.15 - (c.p as Vector2).distance_to(p) / r, 0.0, 1.0)
	if not carry.is_empty():
		carry.stir = float(carry.stir) + 0.4 * k * clampf(1.15 - (player.p as Vector2).distance_to(p) / r, 0.0, 1.0)

func shoot(gs: Dictionary):
	var had := int(player.ammo)
	super(gs)
	if int(player.ammo) < had:
		noise(player.p, hear_r() * tricks.noise(gs))

func explode(p: Vector2, by_player: bool, r: float = NADE.r, dmg: float = NADE.dmg, gun := ""):
	super(p, by_player, r, dmg, gun)
	for c in clutches:
		if str(c.st) == "" and (c.p as Vector2).distance_to(p) < r * 0.8:
			_burst(c)
	noise(p, hear_r() * 1.3, BLAST_STIR)

func alert_near(p: Vector2, r: float, room := -1):
	for e in enemies:
		if e.dead or str(e.state) != "patrol":
			continue
		var d: float = (e.p as Vector2).distance_to(p)
		if e.get("asleep", false):
			if d < r:
				e.stir = float(e.stir) + (1.0 if d < r * 0.35 else 0.42)
				if float(e.stir) >= 1.0:
					wake(e)
		elif d < r or room >= 0 and int(e.room) == room:
			e.state = "fight"

func running() -> bool:
	return bool(player.moving) and bool(player.get("sprint", false)) and not dead

func _step_noise(dt: float):
	din.t = float(din.get("t", 0.0)) - dt
	var run := running()
	var loud := clampf(float(din.get("r", 0.0)) / LOUD, 0.0, 1.2)
	for i in range(clutches.size()):
		var c: Dictionary = clutches[i]
		if str(c.st) != "":
			continue
		var up := 0.0
		if float(din.t) > 0.0:
			up += DIN_RATE * loud * clampf(1.1 - (c.p as Vector2).distance_to(din.p) / float(din.r), 0.0, 1.0)
		if run and (c.p as Vector2).distance_to(player.p) < RUN_R:
			up += RUN_RATE
		c.stir = maxf(0.0, float(c.stir) + (up if up > 0.0 else -CALM) * dt)
		if float(c.stir) >= 1.0:
			hatch_out(c)
	if not carry.is_empty():
		var up := 0.0
		if float(din.t) > 0.0:
			up = DIN_RATE * 0.5 * loud
		carry.stir = maxf(0.0, float(carry.stir) + (up if up > 0.0 else -CALM) * dt)
		if float(carry.stir) >= 1.0:
			_egg_lost()

## Let the young out of a clutch.
func hatch_out(c: Dictionary):
	if str(c.st) != "":
		return
	c.st = "open"
	_done_with(c)
	brood._sound("acid_splash", c.p, -4.0)
	acts.smoke(c.p, 4.0, 0.8, true)
	var n := mini(2 + tier_n() / 3, BROOD_MAX - young())
	for i in range(n):
		_young((c.p as Vector2) + Vector2(18.0 * (i - (n - 1) * 0.5), 20.0), int(c.room), "broodling")
	if (c.p as Vector2).distance_to(player.p) < 330.0:
		g.notify("You woke a clutch. They're out", Color("#ff6b4a"))

func young() -> int:
	return enemies.filter(func(e): return not e.dead and str(e.get("brood", "")) == "broodling").size()

func _young(p: Vector2, room: int, k: String) -> Dictionary:
	var e := spawn_enemy(p, room, "")
	e.called = true
	e.bare = true
	e.state = "fight"
	e.hunt = true
	e.notice = 0.0
	e.up = 0.0
	brood._become(e, k)
	return e

func _done_with(c: Dictionary):
	for u in uses:
		if str(u.k) == "slit" and int(u.i) == clutches.find(c):
			u.shut = true

## Shot or blown to pieces.
func _burst(c: Dictionary):
	c.st = "cut"
	_done_with(c)
	brood._sound("acid_splash", c.p, -2.0)
	acts.smoke(c.p, 4.0, 0.8, true)

func _sleeper(p: Vector2, k: String, face: float):
	var e := spawn_enemy(p, 7, "")
	brood._become(e, k)
	e.asleep = true
	e.stir = 0.0
	e.notice = 0.0
	e.face = face
	e.bed = p

func wake(e: Dictionary, chain := true):
	if not e.get("asleep", false):
		return
	e.erase("asleep")
	e.erase("rouse")
	e.state = "fight"
	e.cool = maxf(float(e.cool), 0.8)
	brood._sound("brood_hiss", e.p, -4.0)
	if chain:
		for o in enemies:
			if o.get("asleep", false) and (o.p as Vector2).distance_to(e.p) < 150.0 and not o.has("rouse"):
				o.rouse = rng.randf_range(0.8, 2.6)

func sleepers() -> Array:
	return enemies.filter(func(e): return not e.dead and e.get("asleep", false))

func step_enemy(e: Dictionary, dt: float):
	if e.has("heart"):
		e.p = heart_p
		e.state = "heart"
		e.moving = false
		return
	if not e.get("asleep", false):
		super(e, dt)
		return
	e.moving = false
	if dead:
		return
	if str(e.state) != "patrol" or float(e.hit) > 0.0 or float(e.get("stagger", 0.0)) > 0.0:
		wake(e)
		return
	if e.has("rouse"):
		e.rouse = float(e.rouse) - dt
		if float(e.rouse) <= 0.0:
			wake(e, false)
		return
	var l: float = (e.p as Vector2).distance_to(player.p)
	var up := 0.0
	if l < 125.0 and running():
		up = 0.75
	elif l < NEAR_WAKE and bool(player.moving) and not bool(player.get("aim", false)):
		up = 0.4
	e.stir = maxf(0.0, float(e.stir) + (up if up > 0.0 else -CALM * 1.6) * dt)
	if float(e.stir) >= 1.0:
		wake(e)

## A knife finds a sleeper from any side.
func melee() -> bool:
	for e in enemies:
		if not e.dead and e.get("asleep", false):
			e.face = ((e.p as Vector2) - player.p).angle()
	for c in clutches:
		var d: Vector2 = (c.p as Vector2) - player.p
		if melee_cd <= 0.0 and str(c.st) == "" and d.length() < 46.0 and absf(angle_difference(aim.angle(), d.angle())) < 0.9:
			c.hp = float(c.hp) - float(MELEE.dmg) * g.personal.dmg_mult()
			if float(c.hp) <= 0.0:
				_burst(c)
	return super()

## Your rounds break eggs; theirs go round them.
func step_bullets(dt: float):
	for b in bullets:
		if not b.player or b.get("nade", false) or float(b.life) <= 0.0:
			continue
		var to: Vector2 = b.p + b.v * dt
		for c in clutches:
			if str(c.st) == "" and (Geometry2D.get_closest_point_to_segment(c.p, b.p, to) as Vector2).distance_to(c.p) < 15.0:
				c.hp = float(c.hp) - float(b.dmg)
				c.stir = float(c.stir) + 0.12
				b.life = -1.0
				sparks.append({"p": c.p, "t": 0.2, "col": AMBER})
				acts.splash(c.p, (b.v as Vector2).angle(), 14.0)
				if float(c.hp) <= 0.0:
					_burst(c)
				break
	super(dt)

# ------------------------------------------------------------------- the vats

func _vat_room():
	var r := dice("vats")
	for q in [Vector2(-6.2, -2.6), Vector2(-2.2, -4.6), Vector2(2.6, -4.6), Vector2(6.4, -2.4), Vector2(0.4, 1.6)]:
		var p := in_room_at(6, q.x, q.y)
		vats.append({"p": p, "live": true, "v": r.randi() % 3})
		solids.append(Rect2(p - Vector2(23, 18), Vector2(46, 34)))
		use("vat", p + Vector2(0, 32), 2.2, "Drain this vat", "Cutting the feed", {"i": vats.size() - 1})

func living_vats() -> Array:
	return vats.filter(func(v): return v.live)

func call_k() -> float:
	return 1.5

func squad_line() -> String:
	return "Something climbs out of the vats"

func raise_alarm():
	if alarm:
		return
	_rouse()
	for e in sleepers():
		e.state = "patrol"
		if not e.has("rouse"):
			e.rouse = rng.randf_range(1.0, 7.0)
	if living_vats().is_empty():
		squads = 0
	g.combat.alert("The nest knows you're here. Its heart is racing", Color("#ff6b4a"), true, "Awake")
	if sv() == "map" and not objective.done and not woke:
		woke = true
		if not mission.get("nest_woke", false):
			mission.nest_woke = true
			mission.reward = g.pay.tidy(float(mission.reward) * MAP_CUT)
		g.notify("They wanted it mapped asleep. This pays ₢%s now" % g.fmt(mission.reward), Color("#ffb347"))
	relight()

## Each of a squad comes out of a vat that is still alive; two empty it.
func arrive(e: Dictionary):
	var l := living_vats()
	if l.is_empty():
		e.dead = true
		e.bare = true
		enemies.erase(e)
		return
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	var v: Dictionary = l[0]
	v.n = int(v.get("n", 0)) + 1
	e.p = clear_spot((v.p as Vector2) + Vector2(rng.randf_range(-16, 16), 34))
	e.up = 0.0
	if int(v.n) >= 2:
		_drain(v)
		if living_vats().is_empty():
			squads = 0

func _drain(v: Dictionary):
	v.live = false
	brood._sound("acid_splash", v.p, 0.0)
	acts.smoke(v.p, 5.0, 1.0, true)
	for u in uses:
		if str(u.k) == "vat" and int(u.i) == vats.find(v):
			u.shut = true

# ------------------------------------------------------------------ the heart

func _heart_room():
	covers.append(Rect2(heart_p - Vector2(44, 32), Vector2(88, 62)))
	bars.append(covers.back())
	for k in range(3):
		var p := in_room_at(11, [-6.6, 6.4, 0.6][k], [-3.2, -2.8, 6.0][k])
		covers.append(Rect2(p - Vector2(13, 9), Vector2(26, 18)))
		if sv() == "heart":
			use("artery", p + Vector2(0, 20), 2.6, "Cut this artery", "Cutting it", {"i": k, "at": p, "mark": true})
		else:
			props.append(["vx_vn_artery", p, 0.0, RUST_SLOT, 0.0, p.y + 6.0])
	if sv() != "heart":
		return
	heart = spawn_enemy(heart_p + Vector2(0, 90), 11, "")
	heart.merge({"heart": true, "brood": "", "boss": true, "bare": true, "name": "The heart", "state": "heart", "p": heart_p, "r": HEART_R, "speed": 0.0, "notice": 0.0}, true)
	heart.hp = float(foe.hp) * float(td().hp) * HEART_K
	heart.max_hp = heart.hp
	use("finish", heart_p + Vector2(0, 50), 3.0, "Cut the heart out", "Cutting", {"shut": true, "mark": true})

## Its plates: 0 shut .. 1 open.
func plates() -> float:
	if stopped or cuts >= 3:
		return 1.0
	if sv() != "heart":
		return 0.0
	var wide := OPEN_T * (0.8 + 0.28 * cuts)
	return clampf(minf(beat * 3.0, (wide - beat) * 3.0), 0.0, 1.0)

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if not e.has("heart"):
		super(e, dmg, from, blast, mine)
		return
	if e.dead or not mine:
		return
	var open := plates() > 0.4
	var taken := dmg * (1.0 if open else PLATES)
	e.hp = float(e.hp) - taken
	e.hit = 1.0 if open else 0.3
	feel.hit(e, from, taken, not open, blast, mine)
	if not open:
		acts.ward((e.p as Vector2) + (from - e.p).normalized() * 30.0, (from - (e.p as Vector2)).angle())
		if not e.get("told", false):
			e.told = true
			g.notify("The plates turn it. Shoot when they open on the beat, or cut the arteries", Color("#ffb347"))
	if float(e.hp) <= 0.0:
		kill_heart()

func kill_heart():
	if stopped:
		return
	stopped = true
	dying = 0.0
	squads = 0
	if not heart.is_empty():
		heart.dead = true
		heart.hp = 0.0
	for u in uses:
		if str(u.k) in ["artery", "finish"]:
			u.shut = true
	if not alarm:
		alarm = true
	for e in enemies:
		if not e.dead and not e.has("heart") and (e.p as Vector2).distance_to(player.p) < 420.0:
			e.state = "fight"
	for c in clutches:
		if (c.p as Vector2).distance_to(heart_p) < 300.0:
			c.stir = 0.9
	shake = maxf(shake, 0.9)
	brood._sound("brood_call", heart_p, 2.0)
	win("The heart has stopped. Get back to the hole you cut")
	g.combat.alert("The lights are dying from the heart out. In %d seconds the acid comes up" % int(DYE_T), Color("#ff6a5a"), true, "Run")
	relight()

func _step_dying(dt: float):
	if dying < 0.0 or leaving:
		return
	var was := dying
	dying += dt
	var n := int(dying * DARK_V / (T * 5.0))
	if n != dark_n and n <= 24:
		dark_n = n
		relight()
	for m in [40.0, 60.0]:
		if was < m and dying >= m and dying < DYE_T:
			g.notify("%d seconds before the acid comes up" % int(DYE_T - m), Color("#ffb347"))
	# the young come out of the walls behind you
	var gap := 6.5 - 0.6 * tier_n()
	if int(was / gap) != int(dying / gap) and young() < BROOD_MAX - 3 and (player.p as Vector2).distance_to(hatch) > 200.0:
		var l: Array = rim.filter(func(q): return (q[0] as Vector2).distance_to(player.p) > 110.0 and (q[0] as Vector2).distance_to(player.p) < 230.0 and (q[0] as Vector2).distance_to(hatch) > (player.p as Vector2).distance_to(hatch) - 40.0)
		if not l.is_empty():
			var q: Array = l[rng.randi() % l.size()]
			_young((q[0] as Vector2) + (q[1] as Vector2) * 18.0, 12, "broodling")
			brood._sound("brood_hiss", q[0], -4.0)
	if was < DYE_T and dying >= DYE_T:
		g.combat.alert("The acid is coming up through the floor", Color("#ff6a5a"), true, "Too long")
	if dying > DYE_T and int(was * 1.4) != int(dying * 1.4):
		var over := dying - DYE_T
		brood._pool((player.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, maxf(14.0, 60.0 - over)), 1.1)

# ------------------------------------------------------------------- the jobs

func _job():
	match sv():
		"crew":
			var who := dice("crew")
			var spots := [[10, Vector2(-3.4, -3.0)], [10, Vector2(4.6, 0.6)], [8 if who.randf() < 0.5 else 3, Vector2(0.4, -1.8)]]
			var n0 := who.randi() % CREW.size()
			for k in range(3):
				var p := in_room_at(spots[k][0], spots[k][1].x, spots[k][1].y)
				covers.append(Rect2(p - Vector2(14, 10), Vector2(28, 18)))
				use("free", p + Vector2(0, 22), 2.8, "Cut them out", "Cutting them out", {"at": p, "mark": true, "k2": k, "who": Folk3.make(["engineer", "officer", "engineer"][k], hash([int(mission.seed), "crew", k])), "name": CREW[(n0 + k * 2 + (k / 2)) % CREW.size()]})
		"map":
			for i in [2, 4, 7, 6, 9]:
				var p := in_room_at(i, {2: 0.0, 4: 6.6, 7: 0.0, 6: 4.6, 9: 0.4}[i], {2: 0.4, 4: 0.6, 7: 1.0, 6: 2.8, 9: 0.6}[i])
				use("sensor", p, 1.3, "Set a sensor", "Setting it", {"at": p + Vector2(0, -12), "mark": true, "place": halls[i][0], "read": -1.0})
		"egg" when mission.has("carry"):          # somebody's own, planted in the best room
			var p := in_room_at(5, 0.0, -1.4)
			covers.append(Rect2(p - Vector2(16, 10), Vector2(32, 20)))
			use("royal", p + Vector2(0, 28), 2.2, "Lift %s out" % str(mission.carry.name), "Loosening the roots", {"at": p, "mark": true, "gone": false})
		"scent":
			var p := in_room_at(5, 0.0, -1.4)
			covers.append(Rect2(p - Vector2(22, 14), Vector2(44, 28)))
			use("glass", p + Vector2(0, 30), 1.6, "Smash the glass", "Smashing it", {"at": p, "mark": true})
		"egg":
			for q in [[5, Vector2(0, -1.4)], [9, Vector2(3.4, -2.2)], [11, Vector2(-4.6, 4.6)]]:
				var p := in_room_at(q[0], q[1].x, q[1].y)
				covers.append(Rect2(p - Vector2(28, 18), Vector2(56, 34)))
				use("royal", p + Vector2(0, 34), 2.2, "Lift the royal egg", "Working it loose", {"at": p, "mark": q[0] == 5, "gone": false})

func pace_mult() -> float:
	return super() * (EGG_SLOW if not carry.is_empty() else 1.0)

func want_sprint(raw: Vector2) -> bool:
	return carry.is_empty() and super(raw)

func _egg_lost():
	if mission.has("carry"):          # it doesn't hatch, it tells everybody
		carry.stir = 0.0
		raise_alarm()
		g.notify("%s heard that, so all of them heard it" % str(mission.carry.name), Color("#ff6b4a"))
		return
	carry = {}
	lost_eggs += 1
	brood._sound("acid_splash", player.p, 0.0)
	var e := _young(player.p + Vector2(0, 22), 12, "leaper")
	e.cool = 1.0
	var left := uses.filter(func(u): return str(u.k) == "royal" and not u.gone)
	if left.is_empty():
		objective.failed = true
		g.notify("That was the last of them. There's nothing here to sell now", Color("#ff6b4a"))
		return
	for u in left:
		u.mark = true
	g.notify("It hatched on your back. There are %s in the nest" % ("two more" if left.size() == 2 else "one more"), Color("#ff6b4a"))

func can_use(u: Dictionary) -> bool:
	match str(u.k):
		"burn":
			return not doors[int(u.i)].burnt and not stopped
		"gland":
			return float(surge.cd) <= 0.0
		"slit":
			return str(clutches[int(u.i)].st) == "" and super(u)
		"royal":
			return not u.gone and carry.is_empty() and not objective.done
		"sensor":
			return float(u.read) < 0.0
	return super(u)

func work_on(dt: float):
	super(dt)
	var u := using()
	if u.is_empty():
		return
	if str(u.k) == "burn" and fmod(float(u.t), 0.5) < dt:
		alert_near(u.p, 260.0)
		noise(u.p, 260.0)
		var d: Dictionary = doors[int(u.i)]
		sparks.append({"p": (d.p as Vector2) + Vector2(rng.randf_range(-12, 12), 4), "t": 0.4, "col": Color(1.0, 0.7, 0.3)})
		feel.sound("clamp", -12.0)

func used(u: Dictionary):
	match str(u.k):
		"burn":
			doors[int(u.i)].burnt = true
			doors[int(u.i)].k = 0.0
			nav_rev += 1
			g.audio.play("discover", Vector2.ZERO, -8.0)
			g.notify("That one won't close again", Color("#8fe07a"))
		"gland":
			surge = {"t": 0.0, "cd": SURGE_CD, "k": 1.0}
			brood._sound("brood_fill", u.p, 0.0)
			g.notify("It's coming out. Get back", Color("#ffb347"))
		"slit":
			var c: Dictionary = clutches[int(u.i)]
			c.st = "cut"
			u.shut = true
			brood._sound("skin", c.p, -6.0)
		"vat":
			_drain(vats[int(u.i)])
			var n := living_vats().size()
			g.notify("Drained. %s" % ("%d still live" % n if n > 0 else "Nothing will climb out of these now"), Color("#8fe07a"))
		"artery":
			u.shut = true
			cuts += 1
			heart.hp = float(heart.hp) * 0.8
			brood._sound("brood_hiss", u.p, 0.0)
			alert_near(u.p, 230.0)
			shake = maxf(shake, 0.3)
			if cuts >= 3:
				for w in uses:
					if str(w.k) == "finish":
						w.shut = false
				g.notify("The plates fall open. Finish it", Color("#8fe07a"))
			else:
				g.notify("Artery %d of 3. Its plates open wider" % cuts, Color("#8fe07a"))
		"finish":
			kill_heart()
		"glass":
			u.shut = true
			u.mark = false
			g.audio.play("break_big", Vector2.ZERO)
			shake = maxf(shake, 0.5)
			raise_alarm()
			win("They have forgotten you. Get back to the hole you cut")
		"free":
			u.shut = true
			hostages.append({"p": u.p, "following": true, "face": PI * 0.5, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "name": str(u.name), "folk": u.who})
			brood._sound("skin", u.p, -4.0)
			g.audio.play("contract", Vector2.ZERO, -6.0)
			g.notify("%s is breathing, and on their feet" % str(u.name), Color("#8fe07a"))
		"sensor":
			u.read = 0.0
			u.mark = false
			g.audio.play("discover", Vector2.ZERO, -8.0)
		"royal":
			u.gone = true
			u.mark = false
			carry = {"stir": 0.0}
			g.ground.crime(mission)
			for w in uses:
				if str(w.k) == "royal":
					w.mark = false
			g.audio.play("contract", Vector2.ZERO, -4.0)
			g.notify("You have it. No running, and no noise: it can hear" if not mission.has("carry") else "You have %s. No running, and no noise: what she hears, they hear" % str(mission.carry.name), Color("#8fe07a"))

func win(line: String):
	var was: bool = objective.done
	super(line)
	if objective.done and not was:
		_tell()

func _tell():
	var l: Array = TOLD.get(sv(), []) if not mission.has("carry") else []     # Fern is nobody's egg
	if l.is_empty():
		return
	var text := str(l[g.codex.nest_done(sv()) % l.size()])
	match sv():
		"crew":
			g.comms.say(str(hostages[0].name), "BESIDE YOU", text, Color("#8fe07a"))
		"map":
			g.comms.say(str(mission.get("site", "The nest")), "YOUR SENSORS", text, Color("#ff8a7a"), true)
		_:
			g.comms.say(g.people.name_of("voice"), "OPEN CHANNEL", text, Color("#ff6b5a"), true)

func _step_job(dt: float):
	for u in uses:
		if str(u.k) == "sensor" and float(u.read) >= 0.0 and float(u.read) < READ_T:
			u.read = float(u.read) + dt * (0.5 if alarm else 1.0)
			if float(u.read) >= READ_T:
				g.audio.play("tick", Vector2.ZERO)
				var n := unread()
				if n > 0:
					g.notify("%s is on the map. %d to go" % [str(u.place), n], Color("#8fe07a"))
	if objective.done or objective.get("failed", false):
		return
	match sv():
		"crew":
			if hostages.size() >= 3 and hostages.all(func(h): return (h.p as Vector2).distance_to(hatch) < 110.0):
				win("All three aboard. Out through the hole you cut")
		"map":
			if unread() == 0:
				win("The whole nest is on the map. Back out the way you came")
		"egg":
			if not carry.is_empty() and (player.p as Vector2).distance_to(hatch) < 90.0:
				win("The egg is on your ship, still shut" if not mission.has("carry") else "%s is back in her pot" % str(mission.carry.name))

func unread() -> int:
	return uses.filter(func(u): return str(u.k) == "sensor" and float(u.read) < READ_T).size()

func objective_text() -> String:
	if objective.get("failed", false):
		return "Failed. Leave by the hole you cut"
	if objective.done:
		if dying >= 0.0:
			return "Get out: %d m to the hole you cut%s" % [metres(hatch), ", %d s before the acid" % int(DYE_T - dying) if dying < DYE_T else ". The acid is up"]
		return "Done: leave through the hole you cut"
	match sv():
		"scent":
			return "Smash the glass in the royal chamber, %d m" % metres(nearest("glass").p)
		"heart":
			if cuts >= 3:
				return "Its plates are open. Cut the heart out, %d m" % metres(heart_p)
			if (player.p as Vector2).distance_to(heart_p) > 330.0:
				return "Find the heart, %d m. Its doors open on the beat" % metres(heart_p)
			return "Stop the heart: shoot when its plates open, or cut the arteries (%d of 3)" % cuts
		"crew":
			if hostages.size() >= 3:
				return "Walk all three back to the hole you cut, %d m" % metres(hatch)
			var u := nearest("free")
			return "Find the crew: %d of 3 out. The nearest is %d m away" % [hostages.size(), metres(u.p) if not u.is_empty() else 0]
		"map":
			var u := nearest("sensor")
			var tail := "" if not alarm else ". It's awake: readings take twice as long"
			if u.is_empty():
				return "Wait for the last readings, %d left%s" % [unread(), tail]
			return "Set a sensor in %s, %d m. %d of 5 read%s" % [str(u.place).to_lower(), metres(u.p), 5 - unread(), tail]
		"egg":
			if mission.has("carry"):
				return "Carry %s back to your ship, %d m. Keep it quiet" % [str(mission.carry.name), metres(hatch)] if not carry.is_empty() else "Find %s in the royal chamber, %d m" % [str(mission.carry.name), metres(nearest("royal").p)]
			if not carry.is_empty():
				return "Carry the egg back to your ship, %d m. Keep it quiet" % metres(hatch)
			var u := nearest("royal")
			return "Take a royal egg, %d m" % (metres(u.p) if not u.is_empty() else 0)
	return ""

func bot_wants() -> Array:
	match sv():
		"heart":
			return _todo(["finish"]) + _todo(["artery"])
		"crew":
			var l := _todo(["free"])
			return l if not l.is_empty() else [[hatch, {}]]
		"map":
			var l := _todo(["sensor"])
			return l if not l.is_empty() else [[player.p, {}]]
		"scent":
			return _todo(["glass"])
		"egg":
			return _todo(["royal"]) if carry.is_empty() else [[hatch, {}]]
	return []

# ------------------------------------------------------------------ furniture

## Nothing hangs over the edge of the floor, or stands in the acid.
func free_at(p: Vector2, sz: Vector2, place: String, gap := 15.0) -> bool:
	var h := sz * 0.5 + Vector2(7, 6)
	for q in [Vector2(h.x, h.y), Vector2(-h.x, h.y), Vector2(h.x, -h.y), Vector2(-h.x, -h.y), Vector2(0, h.y), Vector2(0, -h.y)]:
		if f(p + q) < 0.12:
			return false
	if sz.x == 44.0 and [-24.0, 0.0, 24.0].any(func(x): return f(p + Vector2(x, 28)) < 0.8):
		return false                         # a clutch: room to kneel at it
	if place == halls[4][0] and pool_at(p, 1.0 + (sz.x * 0.5 + 16.0) / (POOL_R.y * T)):
		return false
	if place == halls[0][0] and p.distance_to(hatch + Vector2(0, 20)) < 70.0:
		return false
	return super(p, sz, place, maxf(gap, 22.0) if sz.x == 44.0 else gap)

func _dress():
	var cut := hatch + Vector2(0, -34)
	props.append(["vx_vn_cut", cut + Vector2(0, 20), 0.0, RUST_SLOT, 0.0, cut.y - 18.0])
	for q in [Vector2(-7.4, -1.8), Vector2(-3.4, -4.0), Vector2(1.4, -4.8), Vector2(5.8, -3.4), Vector2(-5.6, 4.0), Vector2(6.4, 3.4)]:
		var p := in_room_at(7, q.x, q.y)
		props.append(["vx_vn_roost" + ("" if int(q.x * 10) % 2 else "_v2"), p, 0.0, RUST_SLOT, 0.0, p.y - 16.0])
		covers.append(Rect2(p + Vector2(-26, -24), Vector2(52, 12)))
		beds.append(p + Vector2(0, 2))
	# the wreck the nest grew over
	for q in [[Vector2(-4.4, -0.6), 0.0], [Vector2(0.2, -2.4), 0.0], [Vector2(4.6, -1.8), 0.0]]:
		var p := in_room_at(10, q[0].x, q[0].y)
		props.append(["vx_vn_rib", p, PI if flip else 0.0, RUST_SLOT, 0.0, p.y])
		covers.append(Rect2(p + Vector2(-38 if not flip else 24, -7), Vector2(14, 14)))
	scatter("vx_vn_plate", 10, 1, Vector2(50, 28), true)
	scatter("vx_vn_plate_v2", 10, 1, Vector2(50, 28), true)
	scatter("vx_vn_crate", 10, 3, Vector2(30, 20))
	for i in [10, 10, 3, 8, 5]:
		chest(i)
	for l in [[2, "pillar", 1], [6, "pillar_v2", 2], [7, "pillar", 1], [9, "pillar_v2", 1], [11, "pillar", 2], [4, "pillar_v2", 1]]:
		scatter("vx_vn_" + str(l[1]), l[0], l[2], Vector2(30, 24), true)
	for l in [[1, "heap", 2], [2, "heap_v2", 1], [4, "heap", 2], [6, "heap", 2], [6, "heap_v2", 1], [7, "heap_v2", 2], [9, "heap", 2], [11, "heap", 2], [11, "heap_v2", 2], [10, "heap", 1], [3, "heap", 1]]:
		scatter("vx_vn_" + str(l[1]), l[0], l[2], Vector2(50, 24))
	for l in [[0, "polyp", 1], [1, "polyp", 1], [2, "polyp", 1], [4, "polyp", 2], [5, "polyp", 1], [7, "polyp", 1], [8, "bones", 3], [3, "bones", 1], [3, "husk", 2], [8, "husk_v2", 2], [9, "husk", 1], [7, "husk", 1], [10, "bones", 1], [6, "husk_v2", 1]]:
		scatter("vx_vn_" + str(l[1]), l[0], l[2], Vector2(30, 20))
	for l in [[0, "stalk", 1], [1, "stalk_amber", 3], [2, "stalk_amber", 3], [3, "stalk", 1], [4, "stalk_v2", 2], [5, "stalk_amber", 2], [6, "stalk_violet", 3], [7, "stalk_v2", 2], [8, "stalk", 1], [9, "stalk_amber", 3], [10, "stalk_v2", 1], [11, "stalk", 3]]:
		for p in scatter("vx_vn_" + str(l[1]), l[0], l[2], Vector2(14, 12)):
			lamps.append(p + Vector2(0, 8))
	# what grows over the floor
	var r := dice("creep")
	for run in runs:
		for i in range(1, run.size() - 1, 4):
			var d: Vector2 = (run[i + 1] as Vector2) - run[i - 1]
			if pool_at(run[i], 1.45):
				continue
			statics.append(["vx_vn_vein" + ["", "_v2", "_v3"][r.randi() % 3], (run[i] as Vector2) + d.orthogonal().normalized() * r.randf_range(-14, 14), d.angle(), RUST_SLOT, -0.6, -8900.0])
			if i % 8 == 1:
				lamps.append(run[i])
	for i in range(halls.size()):
		for k in range(3 + int(rooms[i].get_area() / 60)):
			var p := _in_place(i)
			if f(p) > 1.4 and not (i == 4 and pool_at(p, 1.5)) and p.distance_to(hatch) > 70.0:
				var nm: String = ["vx_vn_scales", "vx_vn_scales_v2", "vx_vn_vein", "vx_vn_vein_v3"][r.randi() % 4]
				statics.append([nm, p, r.randf() * TAU, RUST_SLOT, -0.8, -8950.0 + k])

var beds: Array = []

## The loose cargo that lies in every site: on open floor here, not in the
## corners that a nest hasn't got.
func gen_cargo():
	var before := covers.size()
	super()
	covers.resize(before)
	var r := dice("cargo")
	var free: Array = range(1, 11)
	for c in cargo:
		var l: Array = []
		while l.is_empty() and not free.is_empty():
			l = scatter("", free.pop_at(r.randi() % free.size()), 1, Vector2(24, 18))
			if not l.is_empty() and enemies.any(func(e): return (e.p as Vector2).distance_to(l[0]) < 30.0):
				props.pop_back()                # not at somebody's feet
				covers.pop_back()
				l = []
		if not l.is_empty():
			props.pop_back()
			if c.gone:
				covers.pop_back()
			c.p = l[0]

## Nobody is posted in the acid: burnt at once, they had the whole nest up.
func _in_place(i: int) -> Vector2:
	var p := super(i)
	for k in range(30):
		if not pool_at(p, 1.3):
			break
		p = super(i)
	return p

func _people():
	var tier := tier_n()
	for i in range(ROUNDS.size()):
		var n: int = ROUNDS[i] + (int(td().extra) if i in [6, 9] else 0)
		post(n, i, "", 260.0)
	# awake in the resting hall means on watch there; the rest lie in their beds
	var kinds := ["gunner", "", "gunner", "leaper", "gunner", "brute"]
	for k in range(mini(beds.size(), 3 + tier / 2)):
		var kind: String = kinds[k]
		if kind in ["", "leaper"] and tier < 3 or kind == "brute" and tier < 4:
			kind = "gunner"
		_sleeper(beds[(k + absi(int(mission.seed))) % beds.size()], kind if kind != "" else "gunner", -PI * 0.5 + rng.randf_range(-0.5, 0.5))
	# the guard at the heart
	var guard := ["gunner", "brute"] if tier < 3 else (["officer", "brute", "gunner"] if tier < 5 else ["officer", "brute", "brute", "spitter"])
	for k in range(guard.size()):
		var e := spawn_enemy(in_room_at(11, [-3.6, 3.4, 0.0, 5.0][k], [5.0, 4.6, -5.4, -4.6][k]), 11, "")
		e.notice = 0.0
		brood._become(e, guard[k])

# ------------------------------------------------------------------ the frame

func step_site(dt: float):
	if not stopped:
		beat += dt
		if beat >= (BEAT_FAST if alarm else BEAT):
			beat = 0.0
			feel.sound("nest_beat", feel.far_db(heart_p, -5.0))
	_step_doors(dt)
	_step_acid(dt)
	_step_noise(dt)
	_step_dying(dt)

func mood_line() -> String:
	if stopped:
		return "the nest is dying"
	if alarm:
		return "the nest is awake"
	if fighting():
		return super()
	if clutches.any(func(c): return str(c.st) == "" and float(c.stir) > 0.35):
		return "the eggs are stirring"
	return "asleep"

func exit_prompt() -> String:
	if not carry.is_empty() and not objective.done:
		return g.controls.prompt("interact") + " Get %s aboard" % ("the egg" if not mission.has("carry") else str(mission.carry.name))
	return super()

# --------------------------------------------------------------------- light

func light_mood() -> String:
	return "nest_dying" if stopped else ("nest_awake" if alarm else "nest")

func _room_no(p: Vector2) -> int:
	return maxi(0, names.find(gr.place(floori(p.x / T), floori(p.y / T))))

func _lit(p: Vector2) -> bool:
	return dying < 0.0 or p.distance_to(heart_p) > maxi(dark_n, 0) * T * 5.0 + 60.0

func lamp_light(i: int, p: Vector2) -> Array:
	if not _lit(p):
		return []
	var r := _room_no(p)
	var c: Color = ROOM_COL[r]
	if r == 12:
		return [c, 0.42, 3.0]
	if alarm and i % 2 == 0:
		c = c.lerp(BLOOD, 0.6)
	return [c, [0.95, 0.85, 0.85, 0.5, 0.8, 0.95, 0.9, 0.5, 0.5, 0.85, 0.7, 0.8][r], 4.0]

func paint_light(lm):
	lm.pool(hatch, T * 3.6, WORK, 0.95)
	if _lit(at(pool_c.x, pool_c.y)):
		lm.pool(at(pool_c.x, pool_c.y), T * 6.6, BILE, 0.85)
	if not stopped:
		lm.pool(heart_p, T * 6.5, BLOOD, 0.9)
	for v in vats:
		if v.live and _lit(v.p):
			lm.pool((v.p as Vector2) + Vector2(0, 14), T * 3.2, VIOLET, 0.8)
	for c in clutches:
		if _lit(c.p):
			lm.pool(c.p, T * 2.2, AMBER, 0.5)
	# a little of each room's colour along the foot of its walls
	for i in range(0, rim.size(), 2):
		var p: Vector2 = rim[i][0]
		if _lit(p):
			lm.pool(p, T * 1.6, ROOM_COL[_room_no(p + (rim[i][1] as Vector2) * 14.0)], 0.2)

## For stills (tools/deep_shot.gd): sets the moment up, says where to stand.
func stage(what: String) -> Vector2:
	match what:
		"door", "shut":
			beat = 0.0 if what == "door" else OPEN_T
			return (doors[1].p as Vector2) - (doors[1].n as Vector2) * 62.0
		"eggs", "hatch":
			var c: Dictionary = clutches[1]
			c.stir = 0.7 if what == "eggs" else 1.0
			return c.p + Vector2(30, 46)
		"surge":
			surge = {"t": SURGE_WARN + 0.5, "cd": SURGE_CD, "k": 1.0}
			return at(pool_c.x, pool_c.y) + Vector2(0, 172)
		"open", "awake":
			if what == "awake":
				raise_alarm()
			beat = 0.0
			return heart_p + Vector2(40, 118)
		"dying":
			for e in enemies:
				e.dead = e.dead or not e.has("heart")
			kill_heart()
			dying = 14.0
			return heart_p + Vector2(-60, 120)
		"carry":
			carry = {"stir": 0.3}
			return in_room_at(5, 1.0, 2.6)
	return hatch

# ---------------------------------------------------------------------- draw

const NONE := Color(0, 0, 0, 1)

func draw_enemy(v, e: Dictionary):
	if e.has("heart"):
		return
	if not e.get("asleep", false):
		super(v, e)
		return
	var br := 1.0 + 0.025 * sin(t * 1.7 + float(e.n))
	var sh := sin(t * 34.0) * float(e.stir) * 0.9 if float(e.stir) > 0.3 else 0.0
	v.put("vx_vh_%s_down" % str(e.brood), (e.p as Vector2) + Vector2(sh, 0), float(e.face), br, Color(0, 0, 0.6 * float(e.hit), 1), 3.0, e.p.y + 0.1)

func draw_room(v):
	super(v)
	for d in doors:
		if visible_at(d.p, 90.0):
			var nm := "vx_vn_door_burnt" if d.burnt else "vx_vn_door_%d" % clampi(roundi(float(d.k) * 4.0), 0, 4)
			v.put(nm, d.p, (d.n as Vector2).orthogonal().angle(), 1.0, NONE, 0.0, d.p.y)
			if not d.burnt and not stopped:
				v.add_light((d.p as Vector2) + Vector2(0, 16), 34.0, 130.0, BLOOD, 1.0 + 0.8 * float(d.k))
	for c in clutches:
		if not visible_at(c.p, 60.0):
			continue
		var s := float(c.stir)
		var nm: String = "vx_vn_clutch" + ["", "_v2", "_v3"][int(c.v)]
		var p: Vector2 = c.p
		if str(c.st) != "":
			nm += "_" + str(c.st)
		else:
			if s > 0.45:
				nm += "_b"
			if s > 0.2:
				p.x += sin(t * 40.0 + p.y) * s * 1.3
			v.add_light(p, 26.0, 90.0 + 50.0 * s, AMBER, 0.4 + 1.1 * s)
		v.put(nm, p, 0.0, 1.0, NONE, 0.0, p.y)
	for q in vats:
		if visible_at(q.p, 110.0):
			v.put("vx_vn_vat" + (["", "_v2", "_v3"][int(q.v)] if q.live else "_dead"), q.p, 0.0, 1.0, NONE, 0.0, q.p.y + 6.0)
			if q.live:
				v.add_light((q.p as Vector2) + Vector2(0, 22), 34.0, 110.0, VIOLET, 0.6 + 0.15 * sin(t * 1.3 + q.p.x))
	for u in uses:
		if not u.has("at") or not visible_at(u.at, 80.0):
			continue
		var p: Vector2 = u.at
		match str(u.k):
			"gland":
				v.put("vx_vn_gland" if float(surge.cd) <= 0.0 else "vx_vn_gland_b", p, 0.0, 1.0, NONE, 0.0, p.y)
				if float(surge.cd) <= 0.0:
					v.add_light(p, 22.0, 80.0, BILE, 0.7)
			"artery":
				var k := pow(maxf(0.0, 1.0 - beat * 2.2), 2.0) if not u.shut else 0.0
				v.put("vx_vn_artery_cut" if u.shut else "vx_vn_artery", p, 0.0, 1.0 + 0.05 * k, NONE, 0.0, p.y + 6.0)
				if not u.shut:
					v.add_light(p + Vector2(0, 12), 34.0, 100.0, BLOOD, 0.5 + 1.0 * k)
			"glass":
				v.put("vx_vl_glass_broken" if u.shut else "vx_vl_glass", p, 0.0, 1.0, NONE, 0.0, p.y + 4.0)
				if not u.shut:
					v.add_light(p + Vector2(0, 16), 36.0, 130.0, VIOLET, 1.0 + 0.2 * sin(t * 2.0))
			"free":
				v.put("vx_vn_cocoon_open" if u.shut else ("vx_vn_cocoon" if int(u.k2) % 2 == 0 else "vx_vn_cocoon_b"), p, 0.0, 1.0, NONE, 0.0, p.y)
				if not u.shut:
					v.add_light(p + Vector2(0, 14), 30.0, 90.0, AMBER, 0.8)
			"royal" when mission.has("carry"):
				if not u.gone:
					v.put(str(mission.carry.model), p, 0.0, 1.0, NONE, 0.0, p.y + 4.0)
					v.add_light(p + Vector2(0, 16), 36.0, 110.0, Color(0.55, 1.0, 0.6), 0.9 + 0.2 * sin(t * 2.0))
			"royal":
				v.put("vx_vn_royal_empty" if u.gone else "vx_vn_royal", p, 0.0, 1.0, NONE, 0.0, p.y + 4.0)
				if not u.gone:
					v.add_light(p + Vector2(0, 16), 36.0, 130.0, AMBER, 0.9 + 0.2 * sin(t * 2.0))
			"sensor":
				if float(u.read) >= 0.0:
					var on: bool = float(u.read) >= READ_T or fmod(t, 0.6) < 0.3
					v.put("vx_vn_sensor_on" if on else "vx_vn_sensor", p, 0.0, 1.0, NONE, 0.0, p.y)
					v.add_light(p, 34.0, 70.0, Color(0.4, 0.9, 1.0), 0.7)
	_draw_heart(v)
	_draw_surge(v)
	if not carry.is_empty() and not dead:
		var back: Vector2 = player.p - Vector2.from_angle(float(player.face)) * 9.0
		var s := float(carry.stir)
		v.put("vx_vn_royal_egg" if not mission.has("carry") else str(mission.carry.model), back + Vector2(sin(t * 40.0) * s, 0), float(player.face), 0.62, NONE, 15.0, player.p.y + (0.3 if sin(float(player.face)) < 0.0 else -0.3))
		v.add_light(back, 30.0, 80.0 + 40.0 * s, AMBER, 0.6 + s)

func _draw_heart(v):
	if not visible_at(heart_p, 170.0):
		return
	var k := pow(maxf(0.0, 1.0 - beat * 2.0), 2.0)
	var u := plates()
	var nm := "dead" if stopped else ("shut" if u < 0.25 else ("half" if u < 0.75 else ("b" if beat < 0.45 or cuts >= 3 and fmod(t, 0.7) < 0.35 else "a")))
	v.put("vx_vn_heart_" + nm, heart_p, 0.0, 1.0 + (0.025 * k if not stopped else 0.0), Color(0, 0, 0.45 * float(heart.get("hit", 0.0)) if not stopped else 0.0, 1), 0.0, heart_p.y + 18.0)
	if not stopped:
		v.add_light(heart_p + Vector2(0, 40), 60.0, 210.0, BLOOD, 0.5 + 0.9 * u + 0.8 * k)

## Acid out of its bed: a ring of it that goes as far as it burns.
func _draw_surge(v):
	var c := at(pool_c.x, pool_c.y)
	if float(surge.t) < 0.0 or not visible_at(c, 330.0):
		return
	if float(surge.t) < SURGE_WARN:
		for i in range(7):
			var a := i * 2.4 + floorf(t * 5.0)
			v.put("vx_vn_drop", c + Vector2(cos(a) * POOL_R.x, sin(a) * POOL_R.y) * T * 0.8 * fposmod(i * 0.37, 1.0), a, 0.9, NONE, 8.0 + 22.0 * fposmod(t * 2.0 + i * 0.3, 1.0), c.y)
		return
	var k := float(surge.k)
	# the flat of it, then what spits along its edge
	for ring in range(3):
		var u := lerpf(1.0, k, ring * 0.5) - 0.1
		var n := 22 + ring * 5
		for i in range(n):
			var a := (i + 0.5 * ring) * TAU / n
			var p := c + Vector2(cos(a) * POOL_R.x, sin(a) * POOL_R.y) * T * u * _pool_wave(a)
			if f(p) > 0.3:
				v.put("vx_vn_flood", p, float(i % 4) * PI * 0.5, 1.0, NONE, 0.4, c.y - 9400.0 + p.y - c.y)
	for i in range(20):
		var a := i * TAU / 20.0
		var p := c + Vector2(cos(a) * POOL_R.x, sin(a) * POOL_R.y) * T * k * 0.95 * _pool_wave(a)
		if f(p) > 0.2:
			v.put("vx_vn_drop", p, a, 0.55, NONE, 6.0 * fposmod(t * 1.7 + i * 0.37, 1.0), p.y)
			if i % 5 == 0:
				v.add_light(p, 20.0, 100.0, BILE, 0.8)

func draw_fx():
	super()
	var ring := func(p: Vector2, h: float, s: float):
		var m := up_at(p, h)
		fx_node.draw_arc(m, 7.0, 0.0, TAU, 24, Color(0, 0, 0, 0.45), 3.4)
		fx_node.draw_arc(m, 7.0, -PI / 2, -PI / 2 + TAU * clampf(s, 0.0, 1.0), 24, Color("#ffce69").lerp(Color("#ff4a34"), s), 2.4)
	for c in clutches:
		if str(c.st) == "" and float(c.stir) > 0.04 and visible_at(c.p, 60.0):
			ring.call(c.p, 46.0, float(c.stir))
	for e in enemies:
		if not e.dead and e.get("asleep", false) and visible_at(e.p, 60.0):
			if float(e.stir) > 0.04 or e.has("rouse"):
				ring.call(e.p, 34.0, 1.0 if e.has("rouse") else float(e.stir))
	if not carry.is_empty() and float(carry.stir) > 0.02:
		ring.call(player.p, 78.0, float(carry.stir))
	for u in uses:
		if str(u.k) == "sensor" and float(u.read) >= 0.0 and float(u.read) < READ_T and visible_at(u.at, 60.0):
			fx_node.draw_arc(up_at(u.at, 52.0), 7.0, -PI / 2, -PI / 2 + TAU * float(u.read) / READ_T, 24, Color("#7fe3ff"), 2.4)
