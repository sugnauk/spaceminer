extends RefCounted
## Versioned saves with atomic writes, rotating backups, migration of older
## saves and bounded offline progression.

const Refit := preload("res://src/core/refit.gd")

var g
const PATH := "user://beltbreaker.save"
## Developer mode's test game (devmode.gd) is saved apart from your own.
const TEST_PATH := "user://beltbreaker-test.save"
const TEST := "dev_test"          # settings key: the test game is the one being played
const SETTINGS := "user://settings.cfg"
## 7: the rework (careers, law, locations); saves are written zstd-compressed.
## 8: one chosen home base (S.base); old saves keep outposts where they built.
## 9: v0.23 (base fields).
## 10: v0.24 hulls, refits (S.paint / S.paints / S.mods), insurance
##     (S.insured), the hold, gear, roles and damage stores. Every load also
##     runs sanitize(), so any older save's ship fields default safely.
## 11: v0.9x stores.
## 12: the Galactic Atlas (docs/galaxy/): the fixed 25-system map. Saves from
##     before it are not migrated (Angus, design decision 4): see load_game.
## 13: belts are written packed (pack_rocks): each world's rocks as typed
##     columns instead of one dictionary per rock. read() unpacks them, so
##     the game only ever sees plain rocks; v12 saves load as they are.
## 14: The Hunt has a new fourth mission (story.gd store_migrate).
## 15: so has The White Ravager, a third.
const VERSION := 15
const ATLAS_VERSION := 12
const PRE_ATLAS := ".pre-atlas"
## v0.47: offline time only finishes work you started (refining your own
## ore, megastructure stages, belt regrowth). No taxes, royalties or trade
## sales accrue while you are away, and it stops after two hours.
const OFFLINE_CAP := 2.0 * 3600.0

var running_offline := false     # v0.66: offline() is running (assay fees skip it)
var pre_atlas := false           # the last load found a pre-atlas save and started fresh

func _init(game):
	g = game

## The save being played: your own, or developer mode's test game.
func here() -> String:
	return TEST_PATH if bool(g.settings.get(TEST, false)) else PATH

func save(path := here()) -> bool:
	g.S.version = VERSION
	g.S.time_saved = Time.get_unix_time_from_system()
	var tmp := path + ".tmp"
	# compressed: a late game with many generated rings is about a fifth of
	# its raw size (a 19 MB save becomes under 4 MB)
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(packed(g.S))
	f.close()
	# rotate backups: .bak1 -> .bak2, current -> .bak1, tmp -> current
	var dir := DirAccess.open(path.get_base_dir())
	if dir:
		var name := path.get_file()
		if FileAccess.file_exists(path + ".bak1"):
			dir.rename(name + ".bak1", name + ".bak2")
		if FileAccess.file_exists(path):
			dir.rename(name, name + ".bak1")
		dir.rename(name + ".tmp", name)
	return true

func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	# version 7 saves are compressed; older ones are plain store_var
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var s = f.get_var()
	if not s is Dictionary or not s.has("worlds") or not s.worlds is Array:
		return {}
	for w in s.worlds:
		if w is Dictionary and w.has("rk"):
			w.rocks = unpack_rocks(w.rk)
			w.erase("rk")
	return s

# ------------------------------------------------------------ packed belts

## v13: a reached planet's belt is a thousand or so rocks, and store_var
## wrote every one as a dictionary that spells out all sixteen field names:
## about 370 KB raw per visited planet. The save keeps the same rocks as
## typed columns (bytes, ints, floats, vectors) and writes the fields that
## change in play only for the rocks that changed. Every rock is
## kept as it is (nothing is regenerated from the seed on load, so a later
## change to belt generation can't scramble a saved belt). A rock with
## extra fields (formation layers and names, contract prizes) keeps those in
## `x` by its row; one with a missing or odd field is kept whole in `raw`.
const ROCK_B := ["type", "shape"]                         # small ints, one byte each
const ROCK_I := ["id", "a0"]
const ROCK_F := ["max", "size", "spin_w", "speed"]        # fixed per rock
## Fields that most rocks still have at their starting value are written only
## for the rocks that changed: ore taken (`amount` below `a0`), damage (`hp`
## below `max`), a chipped face, a shove from a blast.
const ROCK_SPARSE := {"amount": "a0", "hp": "max", "chip": 0.0, "drift": Vector2.ZERO}
const ROCK_NUM := ["id", "type", "sec", "amount", "a0", "shape", "hp", "max", "chip", "size", "spin", "spin_w", "speed"]

## A copy of the state to write: worlds with rocks get them packed. Only
## the top level, the worlds list and each world dictionary are copied; the
## live state is never changed.
func packed(S: Dictionary) -> Dictionary:
	var out := S.duplicate()
	var ws: Array = []
	for w in S.worlds:
		if w is Dictionary and w.get("rocks", []) is Array and not (w.get("rocks", []) as Array).is_empty():
			var c: Dictionary = w.duplicate()
			c.rk = pack_rocks(w.rocks)
			c.erase("rocks")
			ws.append(c)
		else:
			ws.append(w)
	out.worlds = ws
	return out

## A rock the columns can hold exactly: every field there, of the usual type.
func _rock_ok(r) -> bool:
	if not r is Dictionary:
		return false
	for k in ROCK_NUM:
		if not r.has(k) or not (r[k] is int or r[k] is float):
			return false
	if not (r.has("p") and r.p is Vector2 and r.has("drift") and r.drift is Vector2 and r.has("rare") and r.rare is bool):
		return false
	return int(r.type) >= 0 and int(r.type) < 255 and int(r.sec) >= -1 and int(r.sec) < 254 and int(r.shape) >= 0 and int(r.shape) < 256

func pack_rocks(rocks: Array) -> Dictionary:
	var cols := {}
	for k in ROCK_B:
		cols[k] = PackedByteArray()
	for k in ROCK_I:
		cols[k] = PackedInt32Array()
	for k in ROCK_F:
		cols[k] = PackedFloat32Array()
	var sec := PackedByteArray()
	var spin := PackedByteArray()        # the turn a rock shows: 256 steps is plenty
	var p := PackedVector2Array()
	var rare := PackedByteArray()
	var sparse := {}
	for k in ROCK_SPARSE:
		sparse[k] = {}
	var extra := {}
	var raw: Array = []
	var std := {"rare": true, "p": true, "drift": true}
	for k in ROCK_NUM:
		std[k] = true
	for r in rocks:
		if not _rock_ok(r):
			raw.append(r)
			continue
		var row: int = p.size()
		for k in ROCK_B + ROCK_I:
			cols[k].append(int(r[k]))
		for k in ROCK_F:
			cols[k].append(float(r[k]))
		sec.append(int(r.sec) + 1)
		spin.append(int(fposmod(float(r.spin), TAU) / TAU * 256.0) % 256)
		p.append(r.p)
		rare.append(1 if r.rare else 0)
		for k in ROCK_SPARSE:
			var base = ROCK_SPARSE[k]
			var at = r[base] if base is String else base
			if r[k] != at:
				sparse[k][row] = r[k]
		var x := {}
		for k in r:
			if not std.has(k):
				x[k] = r[k]
		if not x.is_empty():
			extra[row] = x
	cols.sec = sec
	cols.spin = spin
	cols.p = p
	cols.rare = rare
	cols.n = p.size()
	for k in ROCK_SPARSE:
		if not sparse[k].is_empty():
			cols["s_" + k] = sparse[k]
	if not extra.is_empty():
		cols.x = extra
	if not raw.is_empty():
		cols.raw = raw
	return cols

func unpack_rocks(rk) -> Array:
	var out: Array = []
	if not rk is Dictionary:
		return out
	var n := int(rk.get("n", 0))
	var extra: Dictionary = rk.get("x", {}) if rk.get("x", {}) is Dictionary else {}
	for i in range(n):
		var r := {}
		for k in ROCK_B + ROCK_I:
			r[k] = int(rk[k][i])
		for k in ROCK_F:
			r[k] = float(rk[k][i])
		r.sec = int(rk.sec[i]) - 1
		r.spin = float(rk.spin[i]) / 256.0 * TAU
		r.p = rk.p[i]
		r.rare = int(rk.rare[i]) != 0
		for k in ROCK_SPARSE:
			var sp: Dictionary = rk.get("s_" + k, {})
			var base = ROCK_SPARSE[k]
			if sp.has(i):
				r[k] = sp[i]
			elif base is String:
				r[k] = r[base]
			else:
				r[k] = base
		r.amount = int(r.amount)
		r.hp = float(r.hp)
		r.chip = float(r.chip)
		if extra.has(i):
			var x: Dictionary = extra[i]
			for k in x:
				r[k] = x[k]
		out.append(r)
	for r in rk.get("raw", []):
		out.append(r)
	return out

## Load the newest readable save, falling back to backups.
func load_game(path := here()) -> bool:
	pre_atlas = false
	for p in [path, path + ".bak1", path + ".bak2"]:
		var s := read(p)
		if s.is_empty():
			continue
		# a save from before the atlas is not migrated: it is copied aside as
		# <save>.pre-atlas (once; nothing is deleted) and a new game starts.
		# The first save of the new game rotates the old file into .bak1.
		if int(s.get("version", 0)) < ATLAS_VERSION:
			if not FileAccess.file_exists(path + PRE_ATLAS):
				copy_file(p, path + PRE_ATLAS)
			pre_atlas = true
			return false
		# a dev galaxy (--galaxy-size) comes from the save's own seed and size;
		# every other save is on the atlas
		var gal = s.get("galaxy", {})
		if not gal is Dictionary:
			gal = {}
		g.db.build_galaxy(int(gal.get("seed", g.db.DEFAULT_GALAXY_SEED)), int(gal.get("size", g.db.GALAXY_SYSTEMS)))
		var old_v := int(s.get("version", 0))
		if old_v < VERSION:
			keep_old(p, old_v)
		g.S = migrate(s)
		# ore that was mid-way into a crusher when the game saved pays out now
		for wi in range(g.S.worlds.size()):
			g.industry.flush_intake(wi)
		if p != path:
			g.notify("Main save was unreadable: restored from backup", Color("#ff8a4a"))
		return true
	return false

## Before an older save is converted, a copy of the file is kept beside it
## as beltbreaker.v<old>.save (once), so an upgrade can always be undone.
func keep_old(p: String, old_v: int):
	var dst := here().get_basename() + ".v%d.save" % old_v
	if FileAccess.file_exists(dst) or not FileAccess.file_exists(p):
		return
	copy_file(p, dst)

func copy_file(from: String, to: String) -> bool:
	var src := FileAccess.open(from, FileAccess.READ)
	if src == null:
		return false
	var bytes := src.get_buffer(src.get_length())
	src.close()
	var out := FileAccess.open(to, FileAccess.WRITE)
	if out == null:
		return false
	out.store_buffer(bytes)
	out.close()
	return true

## Start fresh (menu): the current save is copied aside as
## beltbreaker.fresh-<date>-<time>.save (kept, never rotated away), then the
## game resets as a brand new one. Returns the backup's path ("" if there
## was no save to keep). Only the newest FRESH_KEEP backups are kept.
const FRESH_KEEP := 3

func backup_current(path := here()) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var d := Time.get_datetime_dict_from_system()
	var dst := path.get_basename() + ".fresh-%04d%02d%02d-%02d%02d%02d.save" % [d.year, d.month, d.day, d.hour, d.minute, d.second]
	if not copy_file(path, dst):
		return ""
	var dir := DirAccess.open(path.get_base_dir())
	if dir != null:
		var olds: Array = []
		for f in dir.get_files():
			if f.begins_with(path.get_file().get_basename() + ".fresh-") and f.ends_with(".save"):
				olds.append(f)
		olds.sort()
		while olds.size() > FRESH_KEEP:
			dir.remove(olds.pop_front())
	return dst

func start_fresh() -> String:
	if not g.smoke:
		save()
	var b := backup_current()
	if OS.has_feature("web"):
		# give the browser's file store a moment to take the backup first
		g.get_tree().create_timer(1.0).timeout.connect(g.reset_progress)
	else:
		g.reset_progress()
	return b

## Bring any older save up to VERSION while keeping its progress.
func migrate(s: Dictionary) -> Dictionary:
	var fresh: Dictionary = g.new_state(false)
	var v := int(s.get("version", 0))
	var rc: int = g.db.res_count
	# v0.57: jump permits are gone. The systems a save had permits for (and so
	# had already opened) carry over as charted systems; a permit was spent
	# the moment it was bought, so nothing is left in hand to refund. A
	# "permit" corporation goal that was being worked on is simply dropped.
	if s.has("permits"):
		var opened: Dictionary = s.get("open_systems", {}) if s.get("open_systems", {}) is Dictionary else {}
		if s.permits is Dictionary:
			for k in s.permits:
				if s.permits[k]:
					opened[str(k)] = true
		s.open_systems = opened
		s.erase("permits")
	if s.has("corp") and s.corp is Dictionary and str(s.corp.get("goal", "")).begins_with("permit:"):
		s.corp.goal = ""
		s.corp.run = false
	# fill missing top-level keys
	for k in fresh:
		if not s.has(k):
			s[k] = fresh[k]
	for k in fresh.stats:
		if not s.stats.has(k):
			s.stats[k] = 0
	if v < 4:
		# legacy equipment: utility slot split into tractor + scanner
		var util := int(s.equipment.get("utility", 0))
		var owned_util: Array = s.owned.get("utility", [0])
		s.equipment["tractor"] = 1 if util == 1 else 0
		s.equipment["scanner"] = 1 if util == 2 else 0
		s.owned["tractor"] = [0, 1] if owned_util.has(1) else [0]
		s.owned["scanner"] = [0, 1] if owned_util.has(2) else [0]
		s.equipment.erase("utility")
		s.owned.erase("utility")
	for slot in g.db.slots:
		if not s.equipment.has(slot):
			s.equipment[slot] = 0
		if not s.owned.has(slot):
			s.owned[slot] = [0]
	for k in fresh.upgrades:       # company upgrades; a ship's marks: core/upgrades.gd
		if not s.upgrades.has(k):
			s.upgrades[k] = 0
	s.cargo = pad(s.cargo, rc)
	s.stock = pad(s.stock, rc)
	s.policy = pad_str(s.policy, rc)
	s.market.mult = pad_f(s.market.get("mult", []), rc, 1.0)
	s.market.sold = pad_f(s.market.get("sold", []), rc, 0.0)
	if not s.market.has("events"):
		s.market.events = []
	# worlds: upgrade legacy entries, append planets that did not exist
	var uid := int(s.get("next_uid", 1))
	for wi in range(s.worlds.size()):
		var w: Dictionary = s.worlds[wi]
		if not w.has("planet"):
			w.planet = wi
		var maxid := -1
		for r in w.rocks:
			maxid = maxi(maxid, int(r.id))
			if not r.has("a0"):
				r.a0 = int(r.amount)
				r.sec = -1
				r.chip = 0.0
				r.shape = int(r.id) % 8
				r.spin_w = (0.08 + int(r.id) % 9 * 0.015) * (1.0 if int(r.id) % 2 == 0 else -1.0)
				r.drift = Vector2.ZERO
		if not w.has("next_id"):
			w.next_id = maxid + 1
		for o in w.ore:
			if not o.has("v"):
				o.v = Vector2.ZERO
		for u in w.units:
			if not u.has("uid"):
				u.uid = uid
				uid += 1
				u.fleet = 0
				u.state = "return" if u.get("returning", false) else "idle"
				u.tid = -1
				u.mined = 0.0
				u.hauled = 0.0
				u.transit = 0.0
				u.erase("returning")
				u.erase("sector")
			u.cargo = pad(u.cargo, rc)
		for b in w.structures:
			if not b.has("recipe"):
				b.recipe = "auto"
				b.prog = 0.0
				b.busy = ""
				b.status = "idle"
		if not w.has("initial"):
			var rem: int = g.rocks.remaining(w)
			var p: Dictionary = g.db.planets[wi]
			var frac := float(w.rocks.size()) / maxf(1.0, float(p.count))
			w.initial = maxi(rem, roundi(rem / maxf(0.05, frac))) if not w.done else maxi(1, rem)
		if not w.has("demand"):
			w.demand = []
		if not w.has("time"):
			w.time = 0.0
	s.next_uid = uid
	if int(s.get("version", 0)) < 5:
		ring_migrate(s)
	elif int(s.get("version", 0)) < 6:
		rotate_layout(s, g.rocks.RING_DIR - g.rocks.OLD_RING_DIR)
	if int(s.get("version", 0)) >= 5 and int(s.get("version", 0)) < 8:
		scale_layout(s)
	if int(s.get("version", 0)) >= 5 and int(s.get("version", 0)) < 11:
		grow_layout(s)
	while s.worlds.size() < g.db.planets.size():
		s.worlds.append(g.rocks.stub_world(s.worlds.size()))
	if s.fleets.is_empty():
		s.fleets = fresh.fleets
	# v0.66: research is gone; researched technology becomes plans, the rest
	# is refunded as credits (src/progression/plans.gd)
	g.plans.migrate(s)
	# the rework's own stores (law, universe, careers...) convert themselves,
	# each in its own step, in a fixed order (src/core/stores.gd)
	g.stores.migrate(s, v)
	sanitize(s)
	s.version = VERSION
	return s

## Repair the ship-related fields of any save (run on every load, so it also
## covers saves edited by hand or written by a newer build): hull indices in
## range and owned, refits keyed by owned hulls with known paints and mods,
## insurance a list of owned hulls, and the v0.24 stores the right shape.
func sanitize(s: Dictionary):
	var n: int = g.db.data.HULLS.size()
	var owned: Array = []
	var st: int = g.db.starter
	var ho = s.get("hull_owned", [st])
	for i in (ho if ho is Array else [st]):
		if (i is int or i is float) and int(i) >= 0 and int(i) < n and not owned.has(int(i)):
			owned.append(int(i))
	# the starter is always yours (v0.87: older saves keep their Prospector
	# and are handed the new Skiff starter too)
	if not owned.has(st):
		owned.append(st)
	s.hull_owned = owned
	var hid = s.get("hull_id", st)
	if not (hid is int or hid is float) or not owned.has(int(hid)):
		hid = st
	s.hull_id = int(hid)
	var ins: Array = []
	var si = s.get("insured", [])
	for i in (si if si is Array else []):
		if (i is int or i is float) and owned.has(int(i)) and not ins.has(int(i)):
			ins.append(int(i))
	s.insured = ins
	var paint := {}
	var sp = s.get("paint", {})
	if sp is Dictionary:
		for k in sp:
			if owned.has(int(str(k))) and str(k).is_valid_int() and not Refit.paint_def(str(sp[k])).is_empty():
				paint[str(k)] = str(sp[k])
	s.paint = paint
	for field in ["paints", "mods"]:
		var out := {}
		var src = s.get(field, {})
		if src is Dictionary:
			for k in src:
				if not str(k).is_valid_int() or not owned.has(int(str(k))) or not src[k] is Array:
					continue
				var keep: Array = []
				for key in src[k]:
					var known: bool = not (Refit.paint_def(str(key)) if field == "paints" else Refit.mod_def(str(key))).is_empty()
					if known and not keep.has(str(key)):
						keep.append(str(key))
				if not keep.is_empty():
					out[str(k)] = keep
		s[field] = out
	# saved loadouts that point at a hull you no longer own are cleared
	var lo = s.get("loadouts", [])
	if lo is Array:
		for j in range(lo.size()):
			var l = lo[j]
			if not l is Dictionary or (l.has("hull") and not owned.has(int(l.get("hull", 0)))):
				lo[j] = {}
	# hull points: a broken value means a full hull
	var hp = s.get("flag_hp", null)
	if hp != null and (not (hp is float or hp is int) or not is_finite(float(hp)) or float(hp) <= 0.0):
		s.erase("flag_hp")
	# v0.24 stores: right types inside (stores.migrate fills missing keys)
	var shapes := {"hold": {"hidden": {}}, "gear": {"rack": [], "fridge": {}, "pouch": {}},
		"roles": {"squad": [], "offers": {}, "rescues": []}, "pilot": {"sub": {}}}
	for sk in shapes:
		var sec = s.get(sk)
		if not sec is Dictionary:
			continue
		for f in shapes[sk]:
			if typeof(sec.get(f)) != typeof(shapes[sk][f]):
				sec[f] = shapes[sk][f].duplicate()
	var pl = s.get("pilot")
	if pl is Dictionary:
		for k in ["engines", "weapons", "shields", "power"]:
			var v = pl.sub.get(k, 1.0)
			pl.sub[k] = clampf(float(v), 0.0, 1.0) if (v is float or v is int) else 1.0

## v6: the planet moved from the station's lower left to straight above it.
## Everything in each world turns about the station by the same angle, so
## the ring, its rocks, ore, vehicles and structures keep their places
## relative to the planet. Fleet sectors (eighths around the station) are
## renumbered to cover the same ground.
func rotate_layout(s: Dictionary, delta: float):
	for w in s.worlds:
		for key in ["rocks", "ore", "units", "structures", "intake"]:
			for item in w.get(key, []):
				if item is Dictionary:
					rotate_fields(item, delta)
	s.player = Vector2(s.player).rotated(delta)
	s.velocity = Vector2(s.velocity).rotated(delta)
	s.facing = float(s.facing) + delta
	var shift := int(round(delta / (TAU / 8.0)))
	for fl in s.fleets:
		if int(fl.get("sector", -1)) >= 0:
			fl.sector = posmod(int(fl.sector) + shift, 8)

## v8: the base hub is drawn to scale with your ship (2.4x), so the belt
## moved out to keep the same clear space round it, and station modules
## moved out from the hub. Rocks, loose ore and field buildings move with
## the ring; hub modules move out to the new rings.
func scale_layout(s: Dictionary):
	var shift: Vector2 = -Vector2.from_angle(g.rocks.RING_DIR) * (g.rocks.V8_BASE_GAP - g.rocks.OLD_BASE_GAP)
	for w in s.worlds:
		if w.get("stub", false):
			continue
		for key in ["rocks", "ore", "intake"]:
			for item in w.get(key, []):
				if item is Dictionary and item.get("p") is Vector2:
					item.p = item.p + shift
		var k := 0
		for b in w.get("structures", []):
			if g.db.struct_by_key.get(b.key, {}).has("field"):
				b.p = b.p + shift
			else:
				var ring := 0 if k < 6 else 1
				var kk := k if k < 6 else k - 6
				b.p = Vector2.from_angle(kk * TAU / (6 if ring == 0 else 12) + ring * 0.26) * (g.industry.PLACE_R0 + ring * g.industry.PLACE_DR)
				k += 1
	s.player = Vector2(0, 220)
	s.velocity = Vector2.ZERO

## v11 (v0.65): planet space is three times bigger. Each belt keeps its
## rocks: every rock, loose chunk and field building keeps its bearing round
## the planet and its place across the band, mapped onto the new, wider and
## further ring. Your hub and its modules stay where they are; drones gather
## at the hub and you start beside it.
func grow_layout(s: Dictionary):
	for wi in range(s.worlds.size()):
		var w: Dictionary = s.worlds[wi]
		if w.get("stub", false) or wi >= g.db.planets.size():
			continue
		for key in ["rocks", "ore"]:
			for item in w.get(key, []):
				if item is Dictionary and item.get("p") is Vector2:
					item.p = layout_remap(wi, item.p, true)
		for b in w.get("structures", []):
			if g.db.struct_by_key.get(b.key, {}).has("field") and b.get("p") is Vector2:
				b.p = layout_remap(wi, b.p, true)
		for u in w.get("units", []):
			if u is Dictionary and u.get("p") is Vector2:
				u.p = Vector2(randf_range(-160.0, 160.0), randf_range(60.0, 220.0))
				u.tid = -1
				u.state = "idle"
	s.player = Vector2(0, 220)
	s.velocity = Vector2.ZERO

## A point of a world's belt from the v8-v10 ring onto the v11 ring (or
## back with to_new false): same bearing round the planet, same place across
## the band.
func layout_remap(wi: int, p: Vector2, to_new: bool) -> Vector2:
	var R = g.rocks
	var pr := float(g.db.planets[wi].radius)
	var rr0: float = pr * R.V8_RING_SCALE
	var w0: float = pr * R.V8_RING_WIDTH
	var a := {"c": Vector2.from_angle(R.RING_DIR) * (rr0 - w0 * 0.5 - R.V8_BASE_GAP), "in": rr0 - w0 * 0.5, "w": w0}
	var rg: Dictionary = R.ring(wi)
	var b := {"c": Vector2(rg.c), "in": float(rg["in"]), "w": float(rg.w)}
	if not to_new:
		var t := a
		a = b
		b = t
	var rel: Vector2 = p - (a.c as Vector2)
	var f := (rel.length() - float(a["in"])) / maxf(float(a.w), 1.0)
	return (b.c as Vector2) + rel.normalized() * (float(b["in"]) + f * float(b.w))

func rotate_fields(d: Dictionary, delta: float):
	for k in d:
		var v = d[k]
		if v is Vector2 and v.is_finite():
			d[k] = v.rotated(delta)
		elif k in ["angle"] and (v is float or v is int):
			d[k] = float(v) + delta

## v5: belts became wide rings circling a planet off to the side. Each planet
## that was reached is regenerated in the new layout and trimmed (whole rocks
## removed) to the same clearance it had, so progress carries over. Loose ore,
## vehicles with their cargo, and structures are kept and moved beside the
## station. Planets never reached become stubs that generate on unlock.
func ring_migrate(s: Dictionary):
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for wi in range(s.worlds.size()):
		var w: Dictionary = s.worlds[wi]
		var init := maxf(1.0, float(w.get("initial", 1)))
		var cl := 1.0 if w.done else clampf(1.0 - float(g.rocks.remaining(w)) / init, 0.0, 1.0)
		var reached: bool = wi < int(s.get("unlocked", 1)) or cl > 0.001 or not w.units.is_empty() or not w.structures.is_empty()
		if not reached:
			s.worlds[wi] = g.rocks.stub_world(wi)
			continue
		var fresh: Dictionary = g.rocks.gen_world(wi)
		var loose := 0
		for o in w.ore:
			loose += int(o.n)
			o.p = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 220.0)
			o.v = Vector2.ZERO
		var target := roundi(float(fresh.initial) * (1.0 - cl)) - loose
		var left: int = g.rocks.remaining(fresh)
		var order: Array = fresh.rocks.duplicate()
		order.shuffle()
		for r in order:
			if left <= target:
				break
			var n := int(r.amount)
			for l in r.get("layers", []):
				n += int(l.amount)
			fresh.rocks.erase(r)
			left -= n
		w.rocks = fresh.rocks
		w.next_id = fresh.next_id
		w.initial = fresh.initial
		for u in w.units:
			u.p = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 160.0)
			u.tid = -1
			u.state = "idle"
		var k := 0
		for b in w.structures:
			if g.db.struct_by_key.get(b.key, {}).has("field"):
				b.p = g.rocks.field_spot(wi, k)
				k += 1

func pad(a, n: int) -> Array:
	var out: Array = a if a is Array else []
	while out.size() < n:
		out.append(0)
	return out

func pad_f(a, n: int, v: float) -> Array:
	var out: Array = a if a is Array else []
	while out.size() < n:
		out.append(v)
	return out

func pad_str(a, n: int) -> Array:
	var out: Array = a if a is Array else []
	while out.size() < n:
		out.append("auto")
	return out

# -------------------------------------------------------------- offline

## Bounded offline progression: processing, megastructures, market recovery
## and belt regrowth for up to OFFLINE_CAP. Parked drones don't mine and
## passive income doesn't pay (accounts.gd), so credits only change through
## refined overflow sold from your own stock. v0.67.1: there is no "while you
## were away" report any more; the result is only used by tests and probes.
func offline(elapsed: float) -> Dictionary:
	running_offline = true
	var rep := _offline(elapsed)
	running_offline = false
	return rep

func _offline(elapsed: float) -> Dictionary:
	var t := minf(elapsed, OFFLINE_CAP)
	if t < 60.0:
		return {}
	var credits0 := float(g.S.credits)
	# mined belts slowly grow back while away (every generated ring)
	for wi in range(g.S.worlds.size()):
		g.rocks.regen(wi, t)
	# processing, labs, market recovery, megastructures
	var steps := 240
	var dt := t / steps
	for s in range(steps):
		g.industry.step(dt)
		g.economy.step(dt)
	g.diplomacy.step(t)
	if g.get("outposts") != null:
		g.outposts.offline(t)
	g.progress.check_planets()
	g.progress.check_contracts()
	# raids while away: never ships or territory, at most a tenth of the earnings
	g.combat.offline(t, float(g.S.credits) - credits0)
	# the factions' galaxy-level strategy, in coarse steps (never touches yours)
	g.gsim.offline(t)
	return {"seconds": t, "capped": elapsed > OFFLINE_CAP, "credits": float(g.S.credits) - credits0}

## Ore per second a world's fleet can sustainably extract AND haul.
func throughput(wi: int) -> float:
	var w: Dictionary = g.S.worlds[wi]
	if w.rocks.is_empty() and w.ore.is_empty():
		return 0.0
	var hp_per_ore := 0.0
	var n := 0
	for r in w.rocks:
		hp_per_ore += float(r.max) / maxf(1.0, float(r.get("a0", r.amount)))
		n += 1
		if n > 60:
			break
	hp_per_ore = hp_per_ore / maxf(1, n) if n > 0 else 1.0
	var mine := 0.0
	var haul := 0.0
	var dist := float(g.db.planets[wi].radius) * 0.75
	for b in w.structures:
		if g.db.struct_by_key[b.key].has("dropoff"):
			dist = minf(dist, float(g.db.planets[wi].radius) * 0.3)
	g.fleet.c_pr[wi] = g.industry.power_ratio(wi)
	var dm: float = g.fleet.damage_mult(wi)
	var sp_mult: float = 0.5 + 0.5 * g.fleet.c_power(wi)
	for u in w.units:
		var sp: Dictionary = g.db.unit(int(u.kind))
		mine += float(sp.dmg) * dm / hp_per_ore
		if int(sp.cap) > 0:
			haul += float(g.fleet.capacity(u)) * float(sp.spd) * sp_mult / (2.0 * dist + 200.0)
		if sp.role == "refiner":
			haul += 1000.0
	return minf(mine, haul)

## Remove up to `amount` ore from loose chunks then rocks into `hold`.
func extract(wi: int, amount: int, hold: Array) -> int:
	var w: Dictionary = g.S.worlds[wi]
	var got := 0
	for o in w.ore.duplicate():
		if got >= amount:
			break
		var k := mini(int(o.n), amount - got)
		hold[int(o.type)] = int(hold[int(o.type)]) + k
		o.n = int(o.n) - k
		got += k
		if int(o.n) <= 0:
			w.ore.erase(o)
	if got >= amount:
		return got
	var rocks: Array = w.rocks.duplicate()
	rocks.sort_custom(func(a, b): return a.p.length_squared() < b.p.length_squared())
	for r in rocks:
		if got >= amount:
			break
		var k := mini(int(r.amount), amount - got)
		hold[int(r.type)] = int(hold[int(r.type)]) + k
		r.amount = int(r.amount) - k
		got += k
		r.hp = float(r.max) * float(r.amount) / maxf(1.0, float(r.get("a0", 1)))
		if int(r.amount) <= 0:
			if r.has("layers") and not r.layers.is_empty():
				var nx: Dictionary = r.layers.pop_front()
				r.type = int(nx.type)
				r.amount = int(nx.amount)
				r.a0 = int(nx.amount)
				r.hp = float(nx.hp)
				r.max = float(nx.hp)
			else:
				w.rocks.erase(r)
				g.S.stats.rocks = int(g.S.stats.get("rocks", 0)) + 1
	return got

# -------------------------------------------------------------- settings

func load_settings(path := SETTINGS) -> Dictionary:
	var d := {"master": 0.8, "music": 0.6, "ambience": 0.6, "sfx": 0.8, "shake": 1.0, "flash": true, "motion": false,
		"ui_scale": 1.0, "colorblind": false, "assist": true, "touch": "auto", "render": "auto", "air": "full", "binds": {},
		"pad_binds": {}, "deadzone": 0.2, "pad_sens": 1.0, "prompts": "auto"}
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		# every key kept, not only those with a default here: developer mode,
		# fleet battle size and the minimap switch have theirs where they are read
		for k in cf.get_section_keys("settings") if cf.has_section("settings") else PackedStringArray():
			d[k] = cf.get_value("settings", k)
	# a test game that was never written has nothing to go back to
	if bool(d.get(TEST, false)) and not FileAccess.file_exists(TEST_PATH):
		d[TEST] = false
	return d

func save_settings(path := SETTINGS):
	var cf := ConfigFile.new()
	for k in g.settings:
		cf.set_value("settings", k, g.settings[k])
	cf.save(path)
