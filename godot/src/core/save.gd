extends RefCounted
## Versioned saves with atomic writes, rotating backups, migration of older
## saves and bounded offline progression.

const Refit := preload("res://src/core/refit.gd")

var g
const PATH := "user://beltbreaker.save"
const SETTINGS := "user://settings.cfg"
## 7: the rework (careers, law, locations); saves are written zstd-compressed.
## 8: one chosen home base (S.base); old saves keep outposts where they built.
## 9: v0.23 (base fields).
## 10: v0.24 hulls, refits (S.paint / S.paints / S.mods), insurance
##     (S.insured), the hold, gear, roles and damage stores. Every load also
##     runs sanitize(), so any older save's ship fields default safely.
const VERSION := 11
## v0.47: offline time only finishes work you started (refining your own
## ore, megastructure stages, belt regrowth). No taxes, royalties or trade
## sales accrue while you are away, and it stops after two hours.
const OFFLINE_CAP := 2.0 * 3600.0
var offline_report := {}
const OFFLINE_MINING := false   # v0.23: no passive drone income

var running_offline := false     # v0.66: offline() is running (assay fees skip it)

func _init(game):
	g = game

func save(path := PATH) -> bool:
	g.S.version = VERSION
	g.S.time_saved = Time.get_unix_time_from_system()
	var tmp := path + ".tmp"
	# compressed: a late game with many generated rings is about a fifth of
	# its raw size (a 19 MB save becomes under 4 MB)
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(g.S)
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
	return s

## Load the newest readable save, falling back to backups.
func load_game(path := PATH) -> bool:
	for p in [path, path + ".bak1", path + ".bak2"]:
		var s := read(p)
		if s.is_empty():
			continue
		# the generated galaxy comes from the save's own seed and size, so planet
		# indices past the home cluster mean the same worlds they did when saved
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
	var dst := PATH.get_basename() + ".v%d.save" % old_v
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

func backup_current(path := PATH) -> String:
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
	for k in fresh.upgrades:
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
	var ho = s.get("hull_owned", [0])
	for i in (ho if ho is Array else [0]):
		if (i is int or i is float) and int(i) >= 0 and int(i) < n and not owned.has(int(i)):
			owned.append(int(i))
	if not owned.has(0):
		owned.push_front(0)
	s.hull_owned = owned
	var hid = s.get("hull_id", 0)
	if not (hid is int or hid is float) or not owned.has(int(hid)):
		hid = 0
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
		"roles": {"squad": [], "offers": {}, "rescues": []}, "pilot": {"sub": {}, "pips": {}}}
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
		for k in ["wep", "shd", "eng"]:
			if not (pl.pips.get(k) is int or pl.pips.get(k) is float):
				pl.pips = {"wep": 2, "shd": 2, "eng": 2}
				break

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
## and belt regrowth for up to OFFLINE_CAP. Parked drones don't mine
## (OFFLINE_MINING) and passive income doesn't pay (accounts.gd), so credits
## only change through refined overflow sold from your own stock.
func offline(elapsed: float) -> Dictionary:
	running_offline = true
	var rep := _offline(elapsed)
	running_offline = false
	return rep

func _offline(elapsed: float) -> Dictionary:
	var t := minf(elapsed, OFFLINE_CAP)
	var rep := {"seconds": t, "capped": elapsed > OFFLINE_CAP, "extracted": {}, "credits": 0.0, "processed": 0, "cleared": [], "royalties": 0.0}
	if t < 60.0:
		return {}
	var credits0 := float(g.S.credits)
	var made0 := int(g.S.stats.get("refined", 0)) + int(g.S.stats.get("manufactured", 0))
	# mined belts slowly grow back while away (every generated ring)
	rep.regrown = 0
	for wi in range(g.S.worlds.size()):
		rep.regrown = int(rep.regrown) + g.rocks.regen(wi, t)
	var slices := 24
	var dt := t / slices
	for s in range(slices):
		for wi in range(g.S.worlds.size()):
			var w: Dictionary = g.S.worlds[wi]
			# v0.23: parked vehicles don't mine while you're away
			if w.units.is_empty() or w.done or not OFFLINE_MINING:
				continue
			var rate := throughput(wi)
			var amount := int(rate * dt * 0.7)
			if amount <= 0:
				continue
			var hold: Array = g.empty_cargo()
			var got := extract(wi, amount, hold)
			for i in range(hold.size()):
				if int(hold[i]) > 0:
					rep.extracted[i] = int(rep.extracted.get(i, 0)) + int(hold[i])
			if got > 0:
				g.industry.deliver(wi, hold, Vector2.ZERO, false)
		# processing, labs, market recovery, megastructures
		var sub := dt / 10.0
		for k in range(10):
			g.industry.step(sub)
			g.economy.step(sub)
			g.industry.mega_step(sub)
	g.diplomacy.step(t)
	for wi in range(g.S.worlds.size()):
		var was: bool = g.S.worlds[wi].done
		g.progress.check_planets()
		if g.S.worlds[wi].done and not was:
			rep.cleared.append(g.db.planets[wi].name)
	g.progress.check_contracts()
	rep.colony = g.colonies.offline(t)
	# raids while away: never ships or territory, at most a tenth of the earnings
	rep.military = g.combat.offline(t, float(g.S.credits) - credits0)
	# the factions' galaxy-level strategy, in coarse steps (never touches yours)
	rep.galaxy = g.gsim.offline(t)
	rep.credits = float(g.S.credits) - credits0
	rep.processed = int(g.S.stats.get("refined", 0)) + int(g.S.stats.get("manufactured", 0)) - made0
	return rep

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
		"ui_scale": 1.0, "colorblind": false, "assist": true, "touch": "auto", "render": "auto", "binds": {},
		"pad_binds": {}, "deadzone": 0.2, "pad_sens": 1.0, "prompts": "auto"}
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		for k in d:
			d[k] = cf.get_value("settings", k, d[k])
	return d

func save_settings(path := SETTINGS):
	var cf := ConfigFile.new()
	for k in g.settings:
		cf.set_value("settings", k, g.settings[k])
	cf.save(path)
