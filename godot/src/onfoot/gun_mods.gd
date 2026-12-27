extends RefCounted
## Attachments for your guns: a sight, something on the muzzle and something
## under the barrel. Reached as g.gmods. They show on the gun wherever it is
## drawn, because they are set into the gun's own model:
##
##   model name + tag(gun)   "vx_chr_gun_rifle" + "+farglass+hush+bipod"
##
## voxel.gd sprite() hands any name with a "+" to compose(), which reads the
## gun's model, takes off what is in the way, puts the attachments' voxels
## where that model holds the gun, and keeps the result. So any attachment
## fits any gun that has the place for it, in hands, on backs, on walls and
## in menus, with no picture of its own on disk. Shapes, places and colours:
## assets/voxel/gun_mods.json, written by art/voxel/pipeline/gun_mods.py.
## "vx_gmod_<key>" (or "vx_gmod_<key>@<gun>" in that gun's colours) is the
## attachment by itself.
##
## A gun keeps what is on it: gd.mods = {slot: key}. Loose ones are counted
## in the save (store "gun_mods"), weigh nothing and are always with you. Gun
## shops sell them (shop_items.gd), the crafting bench makes them
## (crafting.gd, kind "gunmod"), found guns sometimes carry one (found()).
## The page they are fitted on: ui/gun_fit.gd.

const Packed := preload("res://src/art/packed_tex.gd")
const SLOTS := ["sight", "muzzle", "under"]
const SLOT_NAMES := {"sight": "Sight", "muzzle": "Muzzle", "under": "Under the barrel"}
## fx: what it does to a gun's stats (personal.gd gun_stats()), as factors:
##   spread, aimed (spread while you aim), still (spread while you stand),
##   kick, dmg, range, reload, quiet (how far its noise carries)
## and settle (s of aiming before `aimed` counts in full), look (how far
## ahead you see while you aim), eye (enemies show up in the dark while you
## aim), lamp (a longer beam on your suit light), laser.
const MODS := {
	"spark": {"name": "Spark sight", "slot": "sight", "price": 900, "fx": {"spread": 0.85},
		"desc": "One red dot in a hooded pane. Quick to use.", "short": "Steadier from the hip and aimed"},
	"hunter": {"name": "Hunter scope", "slot": "sight", "price": 1800, "fx": {"aimed": 0.7, "range": 1.1, "look": 1.25},
		"desc": "Short, fat and hard to break.", "short": "30% tighter aim, 10% more range"},
	"farglass": {"name": "Farglass", "slot": "sight", "price": 3200, "fx": {"aimed": 0.45, "range": 1.3, "look": 1.8, "settle": 0.6},
		"desc": "A scope as long as your forearm.", "short": "30% more range, very tight aim, slow to settle"},
	"owl": {"name": "Owl eye", "slot": "sight", "price": 3800, "fx": {"aimed": 0.85, "eye": 1.0},
		"desc": "Two green eyes that see warm things.", "short": "Enemies glow in the dark while you aim"},
	"hush": {"name": "Hush", "slot": "muzzle", "price": 1600, "fx": {"quiet": 0.35, "dmg": 0.92},
		"desc": "A silencer wrapped in ribs.", "short": "Heard from a third as far, 8% less damage"},
	"longbarrel": {"name": "Long barrel", "slot": "muzzle", "price": 2200, "fx": {"range": 1.2, "dmg": 1.08, "reload": 1.1},
		"desc": "A fluted barrel with a ringed end.", "short": "20% more range, 8% more damage, slower reload"},
	"howler": {"name": "Howler brake", "slot": "muzzle", "price": 2000, "fx": {"kick": 0.55, "quiet": 1.4},
		"desc": "Slots that throw the blast sideways.", "short": "45% less kick, louder"},
	"bell": {"name": "Bell mouth", "slot": "muzzle", "price": 1500, "fx": {"dmg": 1.15, "range": 0.75, "spread": 1.1},
		"desc": "A flared mouth for close work.", "short": "15% more damage, 25% less range"},
	"post": {"name": "Post grip", "slot": "under", "price": 500, "fx": {"kick": 0.7},
		"desc": "Something to hold on to.", "short": "30% less kick"},
	"claw": {"name": "Talon grip", "slot": "under", "price": 900, "fx": {"reload": 0.85},
		"desc": "A hooked grip with a spare magazine clip.", "short": "15% quicker reload"},
	"bipod": {"name": "Bipod", "slot": "under", "price": 1400, "fx": {"still": 0.5},
		"desc": "Two legs that fold down when you stop.", "short": "Twice as steady when you stand still"},
	"lamp": {"name": "Lamp and laser", "slot": "under", "price": 1200, "fx": {"lamp": 1.5, "laser": 1.0, "spread": 0.92},
		"desc": "A torch and a laser in one box.", "short": "Lights further ahead, shows your line of fire"},
}
const FIND := 0.35               # the share of better guns found that carry one
const PX := 0.75                 # world units to a voxel of the guns
const OPEN := 232                # a new voxel's open sky (voxlib.py ao())

static var table := {}

static func data() -> Dictionary:
	if table.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/gun_mods.json"))
		table = d if d is Dictionary else {"guns": {}, "mods": {}}
	return table

# ------------------------------------------------------- what is on a gun

## Whether a gun has a place for this attachment.
static func fits(gun: String, mod: String) -> bool:
	return MODS.has(mod) and data().guns.get(gun, {}).get("mounts", {}).has(MODS[mod].slot)

static func places(gun: String) -> Array:
	var m: Dictionary = data().guns.get(gun, {}).get("mounts", {})
	return SLOTS.filter(func(s): return m.has(s))

## The attachments on a gun, in the order of SLOTS.
static func on(gd: Dictionary) -> Array:
	var m = gd.get("mods")
	if not m is Dictionary or m.is_empty():
		return []
	return SLOTS.filter(func(s): return fits(str(gd.get("key", "")), str(m.get(s, "")))).map(func(s): return str(m[s]))

## What to add to a gun's model name to show them.
static func tag(gd: Dictionary) -> String:
	var l := on(gd)
	return "" if l.is_empty() else "+" + "+".join(l)

## A gun as an item in a container: "gun:<key>:<rarity>[:<mod>+<mod>]"
## (loadout.gd), and back.
static func item_key(gd: Dictionary) -> String:
	var k := "gun:%s:%d" % [str(gd.get("key", "pistol")), int(gd.get("r", 0))]
	var l := on(gd)
	return k if l.is_empty() else k + ":" + "+".join(l)

static func from_item(k: String) -> Dictionary:
	var p := k.split(":")
	var gd := {"key": p[1] if p.size() > 1 else "pistol", "r": int(p[2]) if p.size() > 2 else 0}
	if p.size() > 3:
		for m in p[3].split("+", false):
			put_on(gd, m)
	return gd

static func put_on(gd: Dictionary, mod: String) -> bool:
	if not fits(str(gd.get("key", "")), mod):
		return false
	if not gd.get("mods") is Dictionary:
		gd["mods"] = {}
	gd.mods[MODS[mod].slot] = mod
	return true

## A gun's stats with what is on it.
static func apply(s: Dictionary, gd: Dictionary):
	for m in on(gd):
		var fx: Dictionary = MODS[m].fx
		for k in fx:
			match k:
				"dmg", "range", "reload", "spread":
					s[k] = float(s[k]) * float(fx[k])
				"kick":
					s.kick = float(s.get("kick", 0.1)) * float(fx[k])
					s.shake = float(s.get("shake", 0.05)) * float(fx[k])
				"laser":
					s.laser = true
				_:
					s[k] = float(s.get(k, 1.0)) * float(fx[k])

## The spread of a shot from how you stand and aim. who: the shooter
## ({aim, aim_t0, moving}), t: now.
static func steady(gs: Dictionary, who: Dictionary, t: float) -> float:
	var k := 1.0
	if who.get("aim", false):
		k = 0.4 * float(gs.get("aimed", 1.0))
		var settle := float(gs.get("settle", 0.0))
		if settle > 0.0:
			k = lerpf(0.7, k, clampf((t - float(who.get("aim_t0", -99.0))) / settle, 0.0, 1.0))
	return k if who.get("moving", false) else k * float(gs.get("still", 1.0))

## Hipfire: how much wider a gun shoots when you aren't aiming, radians either
## side of your aim, on top of its own spread. Light guns point quicker, long
## ones swing about; shotguns are made for it.
const HIP := 0.22
const HIP_LIGHT := 0.16           # sidearms and submachine guns
const HIP_LONG := 0.30            # anything that reaches LONG_R
const HIP_WIDE := 0.05            # shotguns
const HIP_SPRAY := 0.08           # flames and arcs: short, and held on you
const HIP_LOB := 0.10             # what you throw in an arc
const LONG_R := 800.0
const SPRAY_R := 240.0

static func hip_of(w: Dictionary) -> float:
	if int(w.get("pellets", 1)) >= 6:
		return HIP_WIDE
	if str(w.get("shot", "")) == "grenade" or w.get("nade", false):
		return HIP_LOB
	if float(w.range) <= SPRAY_R:
		return HIP_SPRAY
	if float(w.range) >= LONG_R:
		return HIP_LONG
	return HIP_LIGHT if str(w.get("cls", "")) == "side" or float(w.range) <= 300.0 else HIP

## How far a shot may stray from your aim, radians either way. who: as for
## steady(), with `sights`, how far the gun has come up to your eye, 0..1, and
## `bloom`, how far your last shots have shaken it.
static func scatter(gs: Dictionary, who: Dictionary, t: float) -> float:
	var up := float(who.get("sights", 1.0 if who.get("aim", false) else 0.0))
	var shook := float(who.get("bloom", 0.0))
	return float(gs.spread) * steady(gs, who, t) * (1.0 + shook) + float(gs.get("hip", 0.0)) * (1.0 - up) * (1.0 + shook * 0.3)

## The Owl eye: whoever is ahead of you glows while you aim, up to four of
## them. s: the scene (derelict.gd).
static func eye(s, v):
	if s.dead or not s.player.get("aim", false) or not s.stats().has("eye"):
		return
	var o: Vector2 = s.player.p
	var far := float(s.stats().range) * 1.1
	var l: Array = s.enemies.filter(func(e): return not e.dead and o.distance_to(e.p) < far and absf(s.aim.angle_to(e.p - o)) < 0.6 and s.los(o, e.p))
	l.sort_custom(func(a, b): return o.distance_squared_to(a.p) < o.distance_squared_to(b.p))
	for e in l.slice(0, 4):
		v.add_light(e.p + Vector2(0, 7), 24.0 + s.floor_rise(e.p), 34.0, Color(0.35, 1.0, 0.5), 2.2)

## How far the muzzle has moved out, world units.
static func reach(gd: Dictionary) -> float:
	for m in on(gd):
		if MODS[m].slot == "muzzle":
			var gun: Dictionary = data().guns[str(gd.key)]
			return (float(gun.mounts.muzzle[0]) + float(data().mods[m]["small_long" if gun.small else "long"]) - float(gun.size[0])) * PX
	return 0.0

## A better gun somebody left behind may have something on it (derelict.gd).
static func found(k: String, rng: RandomNumberGenerator) -> String:
	var gd := from_item(k)
	if int(gd.r) < 1 or not on(gd).is_empty() or rng.randf() >= FIND:
		return k
	var l := MODS.keys().filter(func(m): return fits(gd.key, m))
	if not l.is_empty():
		put_on(gd, l[rng.randi() % l.size()])
	return item_key(gd)

# ---------------------------------------------------------------- loose ones

var g
var store_key := "gun_mods"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"have": {}}

func have() -> Dictionary:
	return g.stores.section(self).have

func loose(mod: String) -> int:
	return int(have().get(mod, 0))

func add(mod: String, n := 1):
	if not MODS.has(mod):
		return
	have()[mod] = maxi(0, loose(mod) + n)
	if loose(mod) == 0:
		have().erase(mod)

func price(mod: String) -> float:
	return float(MODS[mod].price)

func buy(mod: String, cost := -1.0) -> bool:
	if not MODS.has(mod):
		return false
	var c := price(mod) if cost < 0.0 else cost
	if float(g.S.credits) < c:
		g.notify("Not enough credits", Color("#ff8a96"))
		return false
	g.S.credits = float(g.S.credits) - c
	add(mod)
	g.notify("Bought: %s. Fit it from your inventory" % str(MODS[mod].name), Color("#8fe07a"))
	return true

## Put a loose attachment on a gun; what was there comes off and stays yours.
func fit(gd: Dictionary, mod: String) -> bool:
	if loose(mod) <= 0 or not fits(str(gd.get("key", "")), mod):
		return false
	strip(gd, str(MODS[mod].slot))
	add(mod, -1)
	put_on(gd, mod)
	return true

## Take off what is in a slot ("": everything).
func strip(gd: Dictionary, slot := ""):
	var m = gd.get("mods")
	if not m is Dictionary:
		return
	for s in SLOTS:
		if (slot == "" or slot == s) and str(m.get(s, "")) != "":
			add(str(m[s]))
			m.erase(s)
	if m.is_empty():
		gd.erase("mods")

# ---------------------------------------------------------------- the models

## The poses a gun's model name can start with, longest first.
const POSES := ["chr_gunback2", "chr_gunback", "chr_gunload", "chr_gunlow", "chr_gunhip", "chr_gun", "int_gun", "arm_named", "gun"]

## A model for voxel.gd sprite(): a gun with its attachments, or one of them
## by itself. null: no such thing.
static func model(v, name: String):
	if name.begins_with("vx_gmod_"):
		return alone(name.trim_prefix("vx_gmod_"))
	var base := name.get_slice("+", 0)
	var s = v.sprite(base)
	if s == null:
		return null
	for pose in POSES:
		if base.begins_with("vx_%s_" % pose):
			var key := base.trim_prefix("vx_%s_" % pose)
			if data().guns.has(key):
				return compose(s, key, pose, name.split("+").slice(1))
	return s

static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

## The gun cells an attachment takes: {cell: material}.
static func cells(gun: Dictionary, mod: String) -> Dictionary:
	var d := data()
	var slot := str(d.mods[mod].slot)
	var at: Array = gun.mounts[slot]
	var o := Vector3i(int(at[0]), int(d.mid), int(at[1]) - (1 if slot == "under" else 0))
	var c: Array = d.mods[mod]["small" if gun.small else "cells"]     # short guns take a smaller make of it
	var out := {}
	for i in range(0, c.size(), 4):
		var m := int(c[i + 3])
		var h: int = (d.house as Array).find(float(m))
		out[o + Vector3i(int(c[i]), int(c[i + 1]), int(c[i + 2]))] = int(gun.livery[h]) if h >= 0 else m
	return out

static func compose(s: Dictionary, key: String, pose: String, mods: Array):
	var gun: Dictionary = data().guns[key]
	mods = mods.filter(func(m): return fits(key, m) and not (pose == "chr_gunhip" and MODS[m].slot == "muzzle"))    # a holster has no room for it
	var tex: Texture2D = s.tex
	var src: Image = Packed.pixels(tex)
	if mods.is_empty() or src == null or src.is_empty():
		return s
	if src.is_compressed():
		src.decompress()
	src.clear_mipmaps()
	src.convert(Image.FORMAT_RGBA8)
	var way: Array = gun.poses[pose]
	var org := _vec(way[0])
	var ax := _vec(way[1])
	var ay := _vec(way[2])
	var az := _vec(way[3])
	var mid := float(data().mid) + 0.5
	# what goes: boxes of gun cells, [from, to)
	var off: Array = []
	var new := {}
	for m in mods:
		var at: Array = gun.mounts[MODS[m].slot]
		for b in at[2]:
			off.append(AABB(Vector3(b[0], -1, b[2]), Vector3(float(b[1]) - float(b[0]), float(data().thick) + 2.0, float(b[3]) - float(b[2]))))
		if MODS[m].slot == "muzzle":
			off.append(AABB(Vector3(at[0], -1, float(at[1]) - 2.0), Vector3(maxf(1.0, float(gun.size[0]) - float(at[0])), float(data().thick) + 2.0, float(gun.size[1]) - float(at[1]) + 2.0)))
	for m in mods:
		new.merge(cells(gun, m), true)
	# how much room it needs, in the model's own voxels from its middle and foot
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for c: Vector3i in new:
		var q := org + ax * (c.x + 0.5) + ay * (c.y + 0.5 - mid) + az * (c.z + 0.5)
		lo = lo.min(q)
		hi = hi.max(q)
	var w0 := int(s.w)
	var h0 := int(s.h)
	var d0 := int(s.depth)
	# a gun slung muzzle down slides up its strap until it clears the floor
	var move := Vector3i.ZERO
	if lo.z < 1.5 and pose.begins_with("chr_gunback"):
		var n := ceilf(2.0 - lo.z)
		move = Vector3i(0, roundi(n * ax.y / ax.z), int(n))
		org += Vector3(move)
		lo += Vector3(move)
		hi += Vector3(move)
	var gx := maxi(0, ceili(maxf(-lo.x, hi.x) + 2.0 - w0 * 0.5))
	var gy := maxi(0, ceili(maxf(-lo.y, hi.y) + 2.0 - h0 * 0.5) + absi(move.y))
	var w := w0 + gx * 2
	var h := h0 + gy * 2
	var d := maxi(d0 + move.z, ceili(hi.z) + 1)
	var from := src.get_region(Rect2i(0, 0, w0, h0)).get_data()
	var im := Image.create(w * (1 + d), h, false, Image.FORMAT_RGBA8)
	for z in range(d0):
		im.blit_rect(src, Rect2i(w0 * (1 + z), 0, w0, h0), Vector2i(w * (1 + z + move.z) + gx, gy - move.y))
	var to := im.get_data()
	var row := w * (1 + d) * 4
	var row0 := w0 * 4
	# the columns' tops as they were, then every one touched again
	for y in range(h0):
		for x in range(w0):
			var a := y * row0 + x * 4
			if from[a + 3] > 0:
				var b := (y + gy - move.y) * row + (x + gx) * 4
				to[b] = from[a] + move.z
				to[b + 1] = from[a + 1]
				to[b + 2] = from[a + 2]
				to[b + 3] = from[a + 3]
	for i in range(4):
		to[i] = from[i]              # the corner's own flags (voxlib.py volume_atlas)
	var skip := int(data().skip)
	var seen := {}
	# taking off: any voxel of the gun that lies in one of the boxes
	if not off.is_empty():
		var a := Vector3(INF, INF, INF)
		var z1 := -a
		for b in off:
			for k in range(8):
				var e: Vector3 = b.get_endpoint(k)
				var q := org + ax * e.x + ay * (e.y - mid) + az * e.z
				a = a.min(q)
				z1 = z1.max(q)
		for z in range(maxi(0, floori(a.z)), mini(d, ceili(z1.z))):
			for y in range(maxi(0, floori(h * 0.5 - z1.y)), mini(h, ceili(h * 0.5 - a.y))):
				var i := y * row + w * (1 + z) * 4
				for x in range(maxi(0, floori(a.x + w * 0.5)), mini(w, ceili(z1.x + w * 0.5))):
					if to[i + x * 4 + 3] == 0 or to[i + x * 4] == skip:
						continue
					var c := _cell(Vector3(x + 0.5 - w * 0.5, h * 0.5 - y - 0.5, z + 0.5) - org, ax, ay, az, mid)
					for b in off:
						if b.has_point(Vector3(c) + Vector3(0.5, 0.5, 0.5)):
							to[i + x * 4] = 0
							to[i + x * 4 + 3] = 0
							seen[Vector2i(x, y)] = true
							break
	# putting on: every voxel near them that looks up one of their cells
	for z in range(maxi(0, floori(lo.z) - 1), mini(d, ceili(hi.z) + 2)):
		for y in range(maxi(1, floori(h * 0.5 - hi.y) - 2), mini(h - 1, ceili(h * 0.5 - lo.y) + 2)):
			var i := y * row + w * (1 + z) * 4
			for x in range(maxi(1, floori(lo.x + w * 0.5) - 2), mini(w - 1, ceili(hi.x + w * 0.5) + 2)):
				var m = new.get(_cell(Vector3(x + 0.5 - w * 0.5, h * 0.5 - y - 0.5, z + 0.5) - org, ax, ay, az, mid))
				if m != null and to[i + x * 4] != skip:
					to[i + x * 4] = m
					to[i + x * 4 + 3] = 255
					seen[Vector2i(x, y)] = true
	_tops(to, seen, w, d, row)
	return _sprite(s, to, w, h, d)

static func _cell(q: Vector3, ax: Vector3, ay: Vector3, az: Vector3, mid: float) -> Vector3i:
	return Vector3i(floori(q.dot(ax)), floori(q.dot(ay) + mid), floori(q.dot(az)))

## The data map of the columns that changed: how high, what is on top.
static func _tops(to: PackedByteArray, seen: Dictionary, w: int, d: int, row: int):
	for c: Vector2i in seen:
		var i: int = c.y * row + c.x * 4
		var top := 0
		for z in range(d - 1, -1, -1):
			if to[i + w * (1 + z) * 4 + 3] > 0:
				top = z + 1
				break
		to[i] = top
		to[i + 1] = to[i + w * top * 4] if top > 0 else 0
		to[i + 2] = OPEN if top > 0 else 0
		to[i + 3] = 255 if top > 0 else 0

static func _sprite(s: Dictionary, px: PackedByteArray, w: int, h: int, d: int) -> Dictionary:
	var out := s.duplicate()
	out.w = float(w)
	out.h = float(h)
	out.depth = float(d)
	out.tex = Packed.of(Image.create_from_data(w * (1 + d), h, false, Image.FORMAT_RGBA8, px), w, h, d)
	return out

## One attachment lying on its side, as guns lie in shops; what: "<key>" or
## "<key>@<gun>" for that gun's colours.
static func alone(what: String):
	var mod := what.get_slice("@", 0)
	if not MODS.has(mod):
		return null
	var gun: Dictionary = data().guns.get(what.get_slice("@", 1) if what.contains("@") else "rifle", data().guns.rifle)
	var c := cells({"livery": gun.livery, "small": gun.small, "mounts": {MODS[mod].slot: [0, 0]}}, mod)
	var lo := Vector3i(99, 99, 99)
	var hi := -lo
	for q: Vector3i in c:
		lo = lo.min(q)
		hi = hi.max(q)
	var n := hi - lo + Vector3i.ONE
	var w := n.x + 4
	var h := n.z + 4
	var d := n.y + 1
	var to := PackedByteArray()
	var row := w * (1 + d) * 4
	to.resize(row * h)
	var seen := {}
	for q: Vector3i in c:
		var p: Vector3i = q - lo
		var x := p.x + 2
		var y := h - 3 - p.z
		var i := y * row + (w * (1 + p.y) + x) * 4
		to[i] = c[q]
		to[i + 3] = 255
		seen[Vector2i(x, y)] = true
	_tops(to, seen, w, d, row)
	return _sprite({"name": "vx_gmod_" + what, "voxel": 1.5, "pad": 1, "volume_atlas": true, "anchors": {}, "parts": {}, "facing": "+x", "fine": 0.5}, to, w, h, d)
