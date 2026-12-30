extends RefCounted
## Versioned saves with atomic writes, rotating backups, migration of older
## saves and bounded offline progression.

const Refit := preload("res://src/core/refit.gd")
const BeltPack := preload("res://src/core/belt_pack.gd")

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

## Saves found to come from a newer version of the game (load_game). They are
## never written over: the game you play here goes into a file of its own.
var newer := {}
var at := ""                     # tests: play this file instead of your own

## The save being played: your own, or developer mode's test game.
func here() -> String:
	var p: String = at if at != "" else TEST_PATH if bool(g.settings.get(TEST, false)) else PATH
	while newer.has(p):
		p = p.get_basename() + ".older.save"
	return p

# --------------------------------------------------------------- writing

## Writing a save is a job in small steps, so an autosave can be spread over
## many frames (step()) while save() runs them all at once:
##   pack   every belt into columns (belt_pack.gd), nearly all of the work
##   press  the state, as bytes, is compressed a block at a time
##   write  the blocks go to <save>.tmp
##   check  the .tmp is read back and must hold the same bytes
##   decode and those bytes must come back as a save
##   swap   .bak1 -> .bak2, save -> .bak1, .tmp -> save
## Until the swap nothing but the .tmp has been touched, so a full disk costs
## you this save and never an older one.
var job := {}                    # the save being written: {path, step, packs, todo, hold, bytes, blocks}
var failed := false              # the last save could not be written
var told := false                # and you have been told

## Save completely, straight away.
func save(path := here()) -> bool:
	begin(path)
	return saving() and finish()

## Start writing a save; step() carries it on. `hold`: pack, but wait for
## finish() to write (scenes.gd: the moment before a fight you can't save in).
func begin(path := here(), hold := false):
	job = {}
	if newer.has(path):
		return
	job = {"path": path, "S": g.S, "step": "pack", "packs": {}, "todo": [], "hold": hold, "bytes": PackedByteArray(), "blocks": []}
	job.todo = _unpacked()

func saving() -> bool:
	return not job.is_empty()

## Forget a save that is half done. Its file was never touched.
func drop():
	if saving() and str(job.step) in ["check", "decode", "swap"]:
		_remove(str(job.path) + ".tmp")
	job = {}

## Carry the job on for about `usec` microseconds.
func step(usec: int):
	if job.is_empty():
		return
	if not is_same(job.S, g.S):          # another game was loaded meanwhile
		drop()
		return
	if str(job.step) == "pack":
		var until := Time.get_ticks_usec() + usec
		if job.todo.is_empty():
			job.todo = _unpacked()       # worlds reached since
		while not job.todo.is_empty():
			var b: BeltPack = job.packs[int(job.todo[0])]
			b.step(until)
			if not b.done():
				return
			job.todo.pop_front()
			if Time.get_ticks_usec() >= until:
				return
		if job.hold:
			return
	elif str(job.step) == "press":
		_press(Time.get_ticks_usec() + usec)
		return
	_advance()

## Do all that is left of the job now, or a whole save if there is none.
## True once the save is on disk.
func finish() -> bool:
	if job.is_empty():
		begin()
		if job.is_empty():
			return false
	while not job.is_empty():
		if str(job.step) == "pack":
			for wi in job.packs:
				job.packs[wi].all()
			for wi in _unpacked():
				job.packs[wi].all()
		elif str(job.step) == "press":
			_press(-1)
			continue
		_advance()
	return not failed

## Worlds with a belt that this job has not packed: starts a pack for each.
## The one you are at, and any your fleets mine, come last: least changes in
## them before the file is written.
func _unpacked() -> Array:
	var quiet: Array = []
	var busy: Array = []
	for wi in range(g.S.worlds.size()):
		var w = g.S.worlds[wi]
		if job.packs.has(wi) or not _has_belt(w):
			continue
		job.packs[wi] = BeltPack.new(w.rocks)
		if _changes(wi):
			busy.append(wi)
		else:
			quiet.append(wi)
	return quiet + busy

func _has_belt(w) -> bool:
	return w is Dictionary and w.get("rocks", []) is Array and not (w.get("rocks", []) as Array).is_empty()

func _changes(wi: int) -> bool:
	return wi == int(g.S.current) or not (g.S.worlds[wi].get("units", []) as Array).is_empty()

func _advance():
	var path: String = job.path
	var tmp := path + ".tmp"
	var good := true
	match str(job.step):
		"pack":
			g.S.version = VERSION
			g.S.time_saved = Time.get_unix_time_from_system()
			job.bytes = _to_bytes(_packed_with(g.S, job.packs))
			job.packs = {}
			job.step = "press"
		"write":
			good = _write(tmp, job.bytes.size(), job.blocks)
			job.blocks = []
			job.step = "check"
		"check":
			good = _check(tmp, job.bytes)
			job.step = "decode"
		"decode":
			var s = bytes_to_var(job.bytes.slice(4))
			good = s is Dictionary and s.get("worlds") is Array
			job.bytes = PackedByteArray()
			job.step = "swap"
		"swap":
			good = _swap(path)
			if good:
				if g.page_saver != null:
					g.page_saver.keep(path)
				job = {}
				failed = false
				told = false
	if not good:
		_remove(tmp)
		job = {}
		failed = true

## The state as store_var lays it out, so read() is one get_var: the length,
## then the bytes. (One more byte where the last block would be empty.)
func _to_bytes(state: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(state)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, body.size())
	out.append_array(body)
	if out.size() % BLOCK == 0:
		out.append(0)
	return out

## Compress blocks until the clock passes `until` (-1: all of them). A late
## game with many generated rings is about a fifth of its raw size (a 19 MB
## save becomes under 4 MB), too much to compress in one frame.
const BLOCK := 65536

func _press(until: int):
	while job.blocks.size() * BLOCK < job.bytes.size():
		var from: int = job.blocks.size() * BLOCK
		job.blocks.append(job.bytes.slice(from, from + BLOCK).compress(FileAccess.COMPRESSION_ZSTD))
		if until >= 0 and Time.get_ticks_usec() >= until:
			return
	job.step = "write"

## The file FileAccess.open_compressed() would write (it reads this one back):
## its mark, the method, the block size, the length, the size of every block,
## the blocks and its mark again.
func _write(tmp: String, length: int, blocks: Array) -> bool:
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var head := "GCPF".to_ascii_buffer()
	head.resize(16 + blocks.size() * 4)
	head.encode_u32(4, FileAccess.COMPRESSION_ZSTD)
	head.encode_u32(8, BLOCK)
	head.encode_u32(12, length)
	for i in range(blocks.size()):
		head.encode_u32(16 + i * 4, blocks[i].size())
	var good := f.store_buffer(head)
	for b in blocks:
		good = good and f.store_buffer(b)
	good = good and f.store_buffer("GCPF".to_ascii_buffer())
	f.flush()
	good = good and f.get_error() == OK
	f.close()
	return good

func _check(tmp: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open_compressed(tmp, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	return f != null and f.get_length() == bytes.size() and f.get_buffer(bytes.size()) == bytes

## Rotate the backups and put the new save in place. If any step fails the
## ones before it are undone.
func _swap(path: String) -> bool:
	var moves: Array = []
	if FileAccess.file_exists(path + ".bak1"):
		moves.append([path + ".bak1", path + ".bak2"])
	if FileAccess.file_exists(path):
		moves.append([path, path + ".bak1"])
	moves.append([path + ".tmp", path])
	for i in range(moves.size()):
		if DirAccess.rename_absolute(moves[i][0], moves[i][1]) != OK:
			for j in range(i - 1, -1, -1):
				DirAccess.rename_absolute(moves[j][1], moves[j][0])
			return false
	return true

func _remove(path: String):
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

## Tell the player, once, that the game is not being saved.
func warn():
	if failed and not told:
		told = true
		g.notify("The game couldn't be saved. Your last save is still there: check that the disk isn't full", Color("#ff6b4a"))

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
## belt_pack.gd does the packing.
const ROCK_B := ["type", "shape"]                         # small ints, one byte each
const ROCK_I := ["id", "a0"]
const ROCK_F := ["max", "size", "spin_w", "speed"]        # fixed per rock
## Fields that most rocks still have at their starting value are written only
## for the rocks that changed: ore taken (`amount` below `a0`), damage (`hp`
## below `max`), a chipped face, a shove from a blast.
const ROCK_SPARSE := {"amount": "a0", "hp": "max", "chip": 0.0, "drift": Vector2.ZERO}

## A copy of the state to write: worlds with rocks get them packed. Only
## the top level, the worlds list and each world dictionary are copied; the
## live state is never changed.
func packed(S: Dictionary) -> Dictionary:
	var packs := {}
	for wi in range(S.worlds.size()):
		if _has_belt(S.worlds[wi]):
			packs[wi] = BeltPack.new(S.worlds[wi].rocks)
			packs[wi].all()
	return _packed_with(S, packs)

func _packed_with(S: Dictionary, packs: Dictionary) -> Dictionary:
	var out := S.duplicate()
	var ws: Array = []
	for wi in range(S.worlds.size()):
		var w = S.worlds[wi]
		if not _has_belt(w):
			ws.append(w)
			continue
		var b: BeltPack = packs[wi]
		if _changes(wi) or b.n + b.raw.size() != w.rocks.size():
			b.catch_up(w.rocks)             # rocks mined or broken since they were packed
		var c: Dictionary = w.duplicate()
		c.rk = b.data()
		c.erase("rocks")
		ws.append(c)
	out.worlds = ws
	return out

func pack_rocks(rocks: Array) -> Dictionary:
	var b := BeltPack.new(rocks)
	b.all()
	return b.data()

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
		# a save from a newer version may hold things this one would lose, so
		# it is refused and left alone, backups too. What you play instead is
		# kept in <save>.older.save (here()), and picked up again next time.
		if int(s.get("version", 0)) > VERSION:
			var mine := path == here()
			newer[path] = true
			return mine and load_game(here())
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

## Copies a file and reads the copy back. A copy that came out wrong is removed.
func copy_file(from: String, to: String) -> bool:
	var src := FileAccess.open(from, FileAccess.READ)
	if src == null:
		return false
	var bytes := src.get_buffer(src.get_length())
	src.close()
	var out := FileAccess.open(to, FileAccess.WRITE)
	if out == null:
		return false
	var good := out.store_buffer(bytes) and out.get_error() == OK
	out.close()
	if good and FileAccess.get_file_as_bytes(to) == bytes:
		return true
	_remove(to)
	return false

## Why this file can't be played here, "" when it can.
func look(path: String) -> String:
	var s := read(path)
	if s.is_empty():
		return "This file isn't a save of this game, or it is damaged."
	if int(s.get("version", 0)) > VERSION:
		return "This save is from a newer version of the game. Update the game first."
	if int(s.get("version", 0)) < ATLAS_VERSION:
		return "This save is from the old galaxy and can't be played any more."
	return ""

## One line on a save that read() returned: ship, credits, time played, when.
func about(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	var id := int(s.get("hull_id", 0))
	var t := int(s.get("play_time", 0))
	var bias := int(Time.get_time_zone_from_system().bias) * 60
	return "%s  •  ₢%s  •  %dh %02dm played  •  saved %s" % [str(g.db.data.HULLS[id].name) if id >= 0 and id < g.db.data.HULLS.size() else "Unknown ship",
		g.fmt(float(s.get("credits", 0.0))), t / 3600, t / 60 % 60,
		Time.get_datetime_string_from_unix_time(int(s.get("time_saved", 0.0)) + bias, true).left(16)]

## Put the save in `from` in the place of `path`, whose file is backed up first
## as start_fresh() does. Returns the backup ("" if there was nothing to back
## up), or "-" when something failed and `path` is as it was.
func put_in(from: String, path: String) -> String:
	if look(from) != "":
		return "-"
	# first: the backup may be the fourth, and `from` the oldest that goes for it
	if not copy_file(from, path + ".tmp"):
		return "-"
	var mine := backup_current(path)
	if (mine == "" and FileAccess.file_exists(path)) or not _swap(path):
		_remove(path + ".tmp")
		return "-"
	return mine

## The game you had before the last Start fresh or loaded copy, "" if none.
func newest_fresh(path := here()) -> String:
	var found := ""
	for f in DirAccess.get_files_at(path.get_base_dir()):
		if f.begins_with(path.get_file().get_basename() + ".fresh-") and f.ends_with(".save") and f > found:
			found = f
	return "" if found == "" else path.get_base_dir().path_join(found)

## Start fresh (menu): the current save is copied aside as
## beltbreaker.fresh-<date>-<time>.save (kept, never rotated away), then the
## game resets as a brand new one. If the backup can't be made nothing is
## reset. Only the newest FRESH_KEEP backups are kept.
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

## The game as it is now, saved and backed up. True when it is safe to reset:
## also when there was no save to lose.
func back_up_first(path := here()) -> bool:
	var saved := save(path)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak1") and not FileAccess.file_exists(path + ".bak2"):
		return true
	return saved and backup_current(path) != ""

## False when the backup failed: the game goes on as it was. In a browser the
## backup has to arrive there first; bad() is called if it doesn't.
func start_fresh(bad: Callable) -> bool:
	if not back_up_first():
		return false
	var mine := newest_fresh()
	if g.page_saver != null and mine != "":
		g.page_saver.keep(mine, func(ok: bool): g.reset_progress() if ok else bad.call())
	else:
		g.reset_progress()
	return true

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

## The company freighter routes were cut: an older save gets back what its
## freighters and the Mercenary charter cost, once (S.route_refund is the
## note game.gd shows).
const FREIGHTER_PRICE := [2500.0, 1.18]     # g.price() of the nth freighter
const FREIGHTER_MATS := {32: 10, 34: 6}
const CHARTER := {"bought": 8000.0, "reversed": 2600.0}

func refund_routes(s: Dictionary):
	var cr := 0.0
	var parts: Array = []
	var t = s.get("trade")
	if t is Dictionary:
		var n := int(t.get("bought", 0))
		for i in range(n):
			cr += g.price(FREIGHTER_PRICE[0], FREIGHTER_PRICE[1], i)
		for k in FREIGHTER_MATS:
			s.stock[k] = int(s.stock[k]) + int(FREIGHTER_MATS[k]) * n
		if n > 0:
			parts.append("your %d freighter%s" % [n, "" if n == 1 else "s"])
		s.erase("trade")
	var ft = s.get("ftech")
	if ft is Dictionary and ft.get("owned", {}).has("rust_mercs"):
		var how := str(ft.get("src", {}).get("rust_mercs", ""))
		cr += float(CHARTER.get(how, 0.0))
		if how == "reversed":
			var fg: Dictionary = s.get("fgoods", {})
			fg["rust"] = int(fg.get("rust", 0)) + 8
			s.fgoods = fg
		if CHARTER.has(how):
			parts.append("the Mercenary charter")
	if ft is Dictionary:
		for k in ["owned", "active", "frag", "src"]:
			if ft.get(k) is Dictionary:
				ft[k].erase("rust_mercs")
	# a convoy of yours still on its way goes with its route
	var mc = s.get("merc")
	if mc is Dictionary and mc.get("jobs") is Array:
		var gone := {}
		for j in mc.jobs.duplicate():
			if j.has("route"):
				gone[int(j.id)] = true
				mc.jobs.erase(j)
		for w in s.get("worlds", []):
			if w.has("warships"):
				w.warships = w.warships.filter(func(f): return not gone.has(int(f.get("job", -1))))
	if parts.is_empty():
		return
	s.credits = float(s.get("credits", 0.0)) + cr
	s.route_cr = cr
	s.route_refund = "Company freighter routes are gone. You were refunded for %s: ₢%s%s." % [" and ".join(parts), g.fmt(cr), " and the materials" if cr > 0.0 else ""]

## The company navy that shipyards built, power stations, assay laboratories and
## the Fleet power routing upgrade are gone: what they cost comes back, and what
## was on its way too. Your own ships guard your stations now (careers/guards.gd).
const OLD_WORKS := {"power": 1500.0, "lab": 2000.0}
const OLD_ROUTING := [500.0, 1.7]

func refund_company(s: Dictionary):
	var cr := 0.0
	var ships := 0
	var works := 0
	var back := func(k: String) -> float:
		var c: Dictionary = g.combat.cls(k)
		for r in c.mats:
			s.stock[int(r)] = int(s.stock[int(r)]) + int(c.mats[r])
		return float(c.cost)
	for w in s.get("worlds", []):
		w.erase("war_order")
		for b in (w.get("structures", []) as Array).duplicate():
			if OLD_WORKS.has(str(b.key)):
				cr += float(OLD_WORKS[str(b.key)])
				works += 1
				w.structures.erase(b)
		for x in (w.get("warships", []) as Array).duplicate():
			if not _old_navy(x):
				continue
			w.warships.erase(x)
			if not x.has("from"):            # a carrier's fighters came with it
				cr += back.call(str(x.cls))
				ships += 1
		for x in (w.get("wrecks", []) as Array).duplicate():
			if str(x.get("fac", "")) == "you":
				cr += float(g.combat.cls(str(x.cls)).cost) * 0.5
				w.wrecks.erase(x)
	var n = s.get("navy")
	if n is Dictionary:
		for q in n.get("queue", []):
			if str(q.cls) == "pdturret":      # batteries are still built (careers/guards.gd)
				if not s.get("guards") is Dictionary:
					s.guards = g.guards.store_default()
				s.guards.building.append({"wi": int(q.wi), "t": g.guards.BUILD_T * (1.0 - float(q.get("prog", 0.0)))})
				continue
			cr += back.call(str(q.cls))
			ships += 1
		for k in ["queue", "fleets"]:
			n.erase(k)
	var up: Dictionary = s.get("upgrades", {})
	for l in range(int(up.get("fleetPower", 0))):
		cr += g.price(OLD_ROUTING[0], OLD_ROUTING[1], l)
		works += 1
	up.erase("fleetPower")
	var gl = s.get("corp")
	if gl is Dictionary and str(gl.get("goal", "")).begins_with("ship:"):
		gl.goal = ""
	if cr <= 0.0:
		return
	s.credits = float(s.get("credits", 0.0)) + cr
	var parts: Array = []
	if ships > 0:
		parts.append("Shipyard warships are gone: your own ships, flown by your crew, guard your stations now (Wristlink, Fleet)")
	if works > 0:
		parts.append("stations no longer need power" if ships > 0 else "Stations no longer need power")
	s.company_cr = cr
	s.company_refund = "%s. You were refunded ₢%s%s." % [", and ".join(parts) if not parts.is_empty() else "Lost warships are paid out", g.fmt(cr), " and the materials" if ships > 0 else ""]

## Foreign technology that was bought, rebuilt or reverse-engineered and then
## integrated is gone. Six of them are ship parts now (factions/ftech.gd): an owner
## has the finished part. The other five pay back what they cost: [bought, reverse-
## engineered, goods, whose]. Salvage towards one turns into that faction's goods.
const OLD_TECH := {"vharr_spawn": [0.0, 3000.0, 8, "vharr"], "vharr_swarm": [0.0, 3500.0, 8, "vharr"], "rust_scrap": [7500.0, 2400.0, 8, "rust"],
	"concord_harmonic": [22000.0, 6500.0, 12, "concord"], "concord_relic": [30000.0, 8000.0, 14, "concord"]}

func refund_tech(s: Dictionary):
	var ft = s.get("ftech")
	var old: Dictionary = {"owned": {}, "src": {}, "frag": {}}
	var found := false
	if ft is Dictionary and ft.has("owned"):
		found = true
		old.merge(ft, true)
		s.ftech = {"parts": {}, "fit": {}}
	var n = s.get("navy")
	if n is Dictionary and n.has("tech"):      # older still: the navy kept what it salvaged
		if not found and not (ft is Dictionary):
			found = true
			old.owned = n.tech
			old.frag = n.get("frag", {})
			s.ftech = {"parts": {}, "fit": {}}
		n.erase("tech")
		n.erase("frag")
	if not found:
		return
	var fg: Dictionary = {"vharr": 0, "rust": 0, "concord": 0}
	fg.merge(s.get("fgoods", {}), true)
	var cr := 0.0
	var parts: Array = []
	var cuts := 0
	for k in old.owned:
		if not old.owned[k]:
			continue
		if g.ftech.by_key.has(k):
			s.ftech.parts[k] = 1
			parts.append(str(g.ftech.def(k).name))
		elif OLD_TECH.has(k):
			var o: Array = OLD_TECH[k]
			var how := str(old.src.get(k, "salvaged"))
			cr += float(o[0]) if how == "bought" else (0.0 if how == "salvaged" else float(o[1]))
			if how != "bought":
				fg[o[3]] = int(fg[o[3]]) + int(o[2])
			cuts += 1
	for k in old.frag:
		var fac := str(k).get_slice("_", 0)
		if fg.has(fac):
			fg[fac] = int(fg[fac]) + int(old.frag[k])
	s.fgoods = fg
	if parts.is_empty() and cuts == 0:
		return
	s.credits = float(s.get("credits", 0.0)) + cr
	s.company_cr = float(s.get("company_cr", 0.0)) + cr
	var tx := "Foreign technology is now ship parts."
	if not parts.is_empty():
		tx += " Yours are ready to fit at any crafting bench: %s." % ", ".join(parts)
	if cuts > 0:
		tx += " %d that %s gone %s refunded%s." % [cuts, "is" if cuts == 1 else "are", "was" if cuts == 1 else "were", ": ₢" + g.fmt(cr) if cr > 0.0 else " in their goods"]
	s.tech_refund = tx

## Built at a shipyard: not a battery, a wingman, a ship from your bay, hired help or a
## hauler. A carrier's fighters carry its id in `from`.
func _old_navy(x: Dictionary) -> bool:
	if str(x.get("fac", "")) != "you" or str(x.get("cls", "")) == "pdturret" or (x.has("from") and x.from is String):
		return false
	for k in ["guard", "wing", "bay_wing", "ally_job", "captain", "hauler", "flagship", "scripted"]:
		if x.has(k):
			return false
	return true

## Repair the ship-related fields of any save (run on every load, so it also
## covers saves edited by hand or written by a newer build): hull indices in
## range and owned, refits keyed by owned hulls with known paints and mods,
## insurance a list of owned hulls, and the v0.24 stores the right shape.
func sanitize(s: Dictionary):
	refund_routes(s)
	refund_company(s)
	refund_tech(s)
	var n: int = g.db.data.HULLS.size()
	var owned: Array = []
	var st: int = g.db.starter
	var ho = s.get("hull_owned", [st])
	for i in (ho if ho is Array else [st]):
		if (i is int or i is float) and int(i) >= 0 and int(i) < n and not owned.has(int(i)):
			owned.append(int(i))
	# the starter is always yours (v0.87: older saves keep their Prospector
	# and are handed the starter too, now the finished Cruiser)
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
		"roles": {"offers": {}, "rescues": []}, "pilot": {"sub": {}}}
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
	var dm: float = g.fleet.damage_mult(wi)
	for u in w.units:
		var sp: Dictionary = g.db.unit(int(u.kind))
		mine += float(sp.dmg) * dm / hp_per_ore
		if int(sp.cap) > 0:
			haul += float(g.fleet.capacity(u)) * float(sp.spd) / (2.0 * dist + 200.0)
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
