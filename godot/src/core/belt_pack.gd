extends RefCounted
## One belt, packed for the save (save.gd, v13 format): its rocks as typed
## columns instead of a dictionary each.
##
## An autosave packs belts a slice at a time (step()), while the game runs on.
## By the time the save is written some rocks have been mined, broken or grown
## back, so catch_up() brings the columns up to date with the live belt. That is
## far quicker than packing again: only the rocks that changed are rewritten.

## Every field a normal rock has. One with more keeps the rest in `extra`, one
## with less is kept whole in `raw`.
const KEYS := ["id", "type", "sec", "amount", "a0", "shape", "hp", "max", "chip", "size", "spin", "spin_w", "speed", "p", "drift", "rare"]
const SLICE := 64            # rocks between looks at the clock

var src: Array = []          # the rocks still to pack, as they stood at the start
var at := 0                  # the next one
var n := 0                   # rows filled

var id := PackedInt32Array()
var a0 := PackedInt32Array()
var type := PackedByteArray()
var shape := PackedByteArray()
var top := PackedFloat32Array()        # "max"
var size := PackedFloat32Array()
var spin_w := PackedFloat32Array()
var speed := PackedFloat32Array()
var sec := PackedByteArray()
var spin := PackedByteArray()          # the turn a rock shows: 256 steps is plenty
var p := PackedVector2Array()
var rare := PackedByteArray()
## Fields most rocks still have at their starting value, by row, only for the
## rocks that changed: ore taken, damage, a chipped face, a shove from a blast.
var amount := {}
var hp := {}
var chip := {}
var drift := {}
var extra := {}
var raw: Array = []

func _init(rocks: Array):
	src = rocks.duplicate()
	_resize(src.size())

func _resize(k: int):
	id.resize(k)
	a0.resize(k)
	type.resize(k)
	shape.resize(k)
	top.resize(k)
	size.resize(k)
	spin_w.resize(k)
	speed.resize(k)
	sec.resize(k)
	spin.resize(k)
	p.resize(k)
	rare.resize(k)

func done() -> bool:
	return at >= src.size()

## Pack more rocks until the clock (Time.get_ticks_usec()) passes `until`;
## at least one slice, so it always gets there.
func step(until: int):
	while at < src.size():
		var end := mini(at + SLICE, src.size())
		while at < end:
			_add(src[at])
			at += 1
		if Time.get_ticks_usec() >= until:
			return

func all():
	while at < src.size():
		_add(src[at])
		at += 1

## A rock the columns can hold exactly: every field there, of the usual type.
static func fits(r) -> bool:
	if not r is Dictionary or not r.has_all(KEYS):
		return false
	# TYPE_INT is 2 and TYPE_FLOAT is 3: anything else leaves a higher bit set
	if ((typeof(r.id) ^ 2) | (typeof(r.type) ^ 2) | (typeof(r.sec) ^ 2) | (typeof(r.amount) ^ 2) | (typeof(r.a0) ^ 2) | (typeof(r.shape) ^ 2)
			| (typeof(r.hp) ^ 2) | (typeof(r["max"]) ^ 2) | (typeof(r.chip) ^ 2) | (typeof(r["size"]) ^ 2) | (typeof(r.spin) ^ 2)
			| (typeof(r.spin_w) ^ 2) | (typeof(r.speed) ^ 2)) > 1:
		return false
	if not (r.p is Vector2 and r.drift is Vector2 and r.rare is bool):
		return false
	var ty := int(r.type)
	var sc := int(r.sec)
	var sh := int(r.shape)
	return ty >= 0 and ty < 255 and sc >= -1 and sc < 254 and sh >= 0 and sh < 256

func _add(r):
	if not fits(r):
		raw.append(r)
		return
	if n >= id.size():
		_resize(n + 16)
	_put(n, r)
	n += 1

func _put(row: int, r: Dictionary):
	id[row] = int(r.id)
	a0[row] = int(r.a0)
	type[row] = int(r.type)
	shape[row] = int(r.shape)
	top[row] = float(r["max"])
	size[row] = float(r["size"])
	spin_w[row] = float(r.spin_w)
	speed[row] = float(r.speed)
	sec[row] = int(r.sec) + 1
	spin[row] = int(fposmod(float(r.spin), TAU) / TAU * 256.0) % 256
	p[row] = r.p
	rare[row] = 1 if r.rare else 0
	if r.amount != r.a0:
		amount[row] = r.amount
	if r.hp != r["max"]:
		hp[row] = r.hp
	if r.chip != 0.0:
		chip[row] = r.chip
	if r.drift != Vector2.ZERO:
		drift[row] = r.drift
	if r.size() > KEYS.size():
		var x := {}
		for k in r:
			if not k in KEYS:
				x[k] = r[k]
		extra[row] = x

func _clear_row(row: int):
	for d in [amount, hp, chip, drift, extra]:
		d.erase(row)

## Take a row out: the last one moves into its place.
func _drop(row: int):
	var last := n - 1
	_clear_row(row)
	if row != last:
		for c in [id, a0, type, shape, top, size, spin_w, speed, sec, spin, p, rare]:
			c[row] = c[last]
		for d in [amount, hp, chip, drift, extra]:
			if d.has(last):
				d[row] = d[last]
				d.erase(last)
	n = last

## Bring the columns up to date with the live belt: rocks that are gone, new
## ones, and ones with ore or strength taken since they were packed.
func catch_up(rocks: Array):
	all()
	var rows := {}
	for i in range(n):
		rows[id[i]] = i
	if rows.size() != n:                # two rocks share an id: start over
		src = rocks.duplicate()
		at = 0
		n = 0
		raw = []
		for d in [amount, hp, chip, drift, extra]:
			d.clear()
		all()
		return
	raw = []
	var seen := PackedByteArray()
	seen.resize(n)
	var fresh: Array = []
	for r in rocks:
		var row: int = rows.get(r.get("id", -1), -1)
		if row < 0 or seen[row] == 1:
			fresh.append(r)
			continue
		if r.get("amount") != amount.get(row, a0[row]) or r.get("a0") != a0[row] or r.get("type") != type[row] or (r.get("hp") != hp[row] if hp.has(row) else r.get("hp") != r.get("max")):
			if not fits(r):
				fresh.append(r)
				continue
			_clear_row(row)
			_put(row, r)
		seen[row] = 1
	for row in range(n - 1, -1, -1):
		if seen[row] == 0:
			_drop(row)
	for r in fresh:
		_add(r)

## The columns as the save file holds them (save.gd unpack_rocks reads them).
func data() -> Dictionary:
	_resize(n)
	var out := {"type": type, "shape": shape, "id": id, "a0": a0, "max": top, "size": size, "spin_w": spin_w, "speed": speed,
		"sec": sec, "spin": spin, "p": p, "rare": rare, "n": n}
	var sparse := {"s_amount": amount, "s_hp": hp, "s_chip": chip, "s_drift": drift, "x": extra, "raw": raw}
	for k in sparse:
		if not sparse[k].is_empty():
			out[k] = sparse[k]
	return out
