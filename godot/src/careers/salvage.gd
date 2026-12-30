extends RefCounted
## Salvager career (rework milestone 7) and blueprint crafting.
##
##  * Hull scraping (v0.81): derelict hulks are real voxel hulls. Hold fire
##    near one and the salvage laser washes the hull away patch by patch:
##    you sweep it with the pointer, or it works along rows by itself
##    (salvage_beam.gd), and bare frame is left where it has been. You fly
##    round a big hull to reach the rest. Every block is reclaimed into
##    material in your hold (mostly steel, some hull plating, a little
##    electronics), which you sell or craft with like any other material.
##    A full hold stops the beam.
##  * Components still come loose as the hull comes apart: one each time a
##    third of it is gone. They go in the salvage rack and sell when you dock
##    at any station.
##  * A fully stripped hulk may give up a black box (data the stations pay
##    for) and a blueprint for a piece of gear you can then craft at the
##    bench. Very rarely a component is rare tech: a guaranteed blueprint plus
##    a cash bonus.
##  * Two kinds of hulk: the derelict orbital site at a planet (a new one
##    drifts in about 40 minutes after you strip it), and deep-space
##    derelicts your scanner ping finds (explore.gd), which are gone for good
##    once stripped.
##  * Satellites and orbital debris (orbit_junk.gd) are small hulks of their
##    own: `def()` says what each gives and how long it takes.
##  * Warship wrecks from fights still salvage on contact (combat.gd); they
##    can also give up a black box or a blueprint.
##  * Salvage rating (ticket #82): hulls with "salvage" in HULLS (the
##    Scrapjaw's claws and strip beam, 2.0) scrape hulks far faster and pull
##    more out of wrecks. Other ships salvage at half rate, and ships with
##    almost no hold (under 10: fighters, scouts) can't salvage.
##  * Blueprint crafting: gear recipes at the bench need their blueprint.
##    New pilots start with a few; old saves keep everything they had.
##
## State: S.salvage (store). Scraped blocks live in S.salvage.hulks[id].cut.

const Voxel := preload("res://src/art/voxel.gd")

var g
var store_key := "salvage"

const BEAM_RANGE := 120.0         # from your ship to the nearest hull block
const POINT_NEAR := 30.0          # pointing this close to a hulk means that one
const STRIP_TIME := 30.0          # seconds to strip a whole hulk at rating x1.0
const COMPONENTS := 3
const BLOCK := 4                  # a scraped block is BLOCK x BLOCK voxel columns
## Reclaimed material in a whole hulk at rating x1.0 (rating scales it, like
## wreck yields), and what each unit comes out as: [material, weight].
const RECLAIM_UNITS := 12.0
const RECLAIM := [["Steel", 0.75], ["Hull plating", 0.2], ["Electronics", 0.05]]
const SITE_MODEL := "vx_wreck_large"
const DEEP_MODEL := "vx_wreck_medium"
const RESPAWN := 2400.0
const PARTS := {
	"power": {"name": "Power plant", "value": 900.0},
	"shield": {"name": "Shield emitter", "value": 750.0},
	"weapon": {"name": "Weapon mount", "value": 650.0},
	"pods": {"name": "Cargo pods", "value": 400.0},
	"nav": {"name": "Nav computer", "value": 1100.0},
}
## Parts only satellites hold (orbit_junk.gd).
const SAT_PARTS := {
	"array": {"name": "Comms array", "value": 500.0},
	"sensor": {"name": "Sensor package", "value": 650.0},
	"cells": {"name": "Solar cell bank", "value": 400.0},
	"seeker": {"name": "Targeting unit", "value": 700.0},
}
const HULL := {"units": RECLAIM_UNITS, "time": STRIP_TIME, "mix": RECLAIM}
const BLACK_BOX_VALUE := 1500.0
const BLACK_BOX_CHANCE := 0.4
const BLUEPRINT_CHANCE := 0.3
const RARE_CHANCE := 0.04
const WRECK_BOX := 0.12
const WRECK_BP := 0.08
const STARTER_BPS := 4
const BASIC_RATING := 0.5         # hulls without salvage gear
const MIN_HOLD := 10              # smaller holds can't salvage at all

var rng := RandomNumberGenerator.new()
const Jet := preload("res://src/careers/salvage_beam.gd")
var jet                           # the laser itself: how it moves and wears the hull
var cut_id := ""                  # the hulk under the beam
var beam_on := false
var beam_to := Vector2.ZERO
var beaming := false              # was it on last step
var model_cache := {}             # model name -> block data (blocks())
var tex_cache := {}               # hulk id -> {"img", "tex", "n"} (scraped look)
var full_warned := 0.0

func _init(game):
	g = game
	rng.seed = 8642
	jet = Jet.new(g, self)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"bps": starter_bps(), "rack": {}, "boxes": 0, "rare": 0, "stripped": 0, "earned": 0.0, "hulks": {}, "blocks": 0, "reclaimed": 0, "frac": 0.0}

## Old saves keep every gear recipe they could already make.
func store_migrate(s: Dictionary, from_version: int):
	if from_version < 7:
		var all := {}
		for c in gear_recipes():
			all[str(c.key)] = true
		s[store_key].bps = all

func st() -> Dictionary:
	return g.stores.section(self)

func gear_recipes() -> Array:
	var out: Array = []
	for c in g.db.data.CRAFT:
		if c.has("eq"):
			out.append(c)
	return out

func starter_bps() -> Dictionary:
	var d := {}
	var n := 0
	for c in gear_recipes():
		if n >= STARTER_BPS:
			break
		d[str(c.key)] = true
		n += 1
	return d

func has_bp(key: String) -> bool:
	return st().bps.has(key)

## Unlock a random gear blueprint you don't have. Returns its key or "".
func grant_bp() -> String:
	var locked: Array = []
	for c in gear_recipes():
		if not has_bp(str(c.key)):
			locked.append(c)
	if locked.is_empty():
		return ""
	var c: Dictionary = locked[rng.randi() % locked.size()]
	st().bps[str(c.key)] = true
	var nm := str(c.key)
	if c.has("eq"):
		nm = str(g.db.eq(str(c.eq[0]), int(c.eq[1])).get("name", nm))
	g.notify("Blueprint recovered: %s (craft it at the bench)" % nm, Color("#56d8ff"))
	return str(c.key)

# ------------------------------------------------------------ salvage rating

## How well the current hull salvages: scales wreck yields and cut speed.
func rating() -> float:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	if h.has("salvage"):
		return float(h.salvage)
	return 0.0 if int(h.get("cargo", 0)) < MIN_HOLD else BASIC_RATING

func can_salvage() -> bool:
	return rating() > 0.0

## Seconds to scrape a whole hulk bare with this hull.
func strip_time() -> float:
	return STRIP_TIME / maxf(0.1, rating())

var warned := 0.0

## Tell the pilot (now and then) that this hull can't salvage.
func warn_no_gear():
	if float(g.time) - warned > 20.0:
		warned = float(g.time)
		g.notify("This ship has no room for salvage: fly a ship with a hold (a Scrapjaw is best)", Color("#ffb347"))

# --------------------------------------------------------------- hull blocks

## The scrapable blocks of a hulk model, read from its voxel data map:
## {"list": [{"r": Rect2i texels, "o": Vector2 world offset, "vol": voxels}],
##  "total": voxels, "w", "h", "depth", "img": Image or null}.
func blocks(model: String) -> Dictionary:
	if model_cache.has(model):
		return model_cache[model]
	var out := {"list": [], "total": 0.0, "w": 1, "h": 1, "depth": 0, "img": null, "fine": 1.0}
	var man = null
	var path := Voxel.DIR + model + ".json"
	if FileAccess.file_exists(path):
		man = JSON.parse_string(FileAccess.get_file_as_string(path))
	var tex = load(Voxel.DIR + model + ".png") if man is Dictionary and ResourceLoader.exists(Voxel.DIR + model + ".png") else null
	var img: Image = tex.get_image() if tex is Texture2D else null
	if img != null and man is Dictionary:
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w := int(man.w)
		var h := int(man.h)
		# a block is the same size in the world whatever the model's voxels are
		var fine := float(man.get("fine", 1.0))
		var n := maxi(BLOCK, roundi(BLOCK / fine))
		out.fine = fine
		out.w = w
		out.h = h
		out.depth = int(man.get("depth", 0))
		out.img = img
		for by in range(0, h, n):
			for bx in range(0, w, n):
				var vol := 0.0
				for y in range(by, mini(by + n, h)):
					for x in range(bx, mini(bx + n, w)):
						var c := img.get_pixel(x, y)
						if c.a > 0.5 and c.r > 0.0:
							vol += maxf(1.0, c.r * 255.0)
				if vol <= 0.0:
					continue
				var r := Rect2i(bx, by, mini(n, w - bx), mini(n, h - by))
				var o := (Vector2(r.position) + Vector2(r.size) / 2.0 - Vector2(w, h) / 2.0) * Voxel.VOXEL * fine
				out.list.append({"r": r, "o": o, "vol": vol})
				out.total = float(out.total) + vol
	if (out.list as Array).is_empty():
		# no voxel data (should not happen): one block the size of the hulk
		out.list = [{"r": Rect2i(0, 0, 1, 1), "o": Vector2.ZERO, "vol": 100.0}]
		out.total = 100.0
	model_cache[model] = out
	return out

# --------------------------------------------------------------- derelicts

## Every hulk you can scrape at planet wi: the derelict orbital site and any
## deep-space derelicts your scanner has pinned down. [{id, p, model, name, deep}]
func hulks(wi: int) -> Array:
	var out: Array = []
	for s in g.universe.sites(wi):
		if str(s.kind) == "derelict":
			out.append({"id": str(s.id), "p": s.p, "model": SITE_MODEL, "name": str(s.name), "deep": false})
	var ex = g.get("explore")
	if ex != null:
		for s in ex.derelicts(wi):
			out.append({"id": "deep:" + str(s.id), "p": s.p, "model": DEEP_MODEL, "name": "Deep-space derelict", "deep": true, "sig": str(s.id)})
	out.append_array(g.junk.hulks(wi))
	out.append_array(g.dhomes.hulks(wi))
	return out

func hulk(id: String) -> Dictionary:
	for h in hulks(int(g.S.current)):
		if str(h.id) == id:
			return h
	return {}

## Scrape state of a hulk; a stripped orbital hulk is replaced by a fresh one
## after a while (deep-space ones are gone for good).
func hulk_state(id: String, make := false) -> Dictionary:
	if not st().has("hulks"):
		st().hulks = {}
	var all: Dictionary = st().hulks
	if all.has(id):
		var hs: Dictionary = all[id]
		if g.junk.is_junk(id):
			if g.junk.returns(id) and g.junk.expired(hs):
				all.erase(id)
				tex_cache.erase(id)
		elif not id.begins_with("deep:") and int(hs.get("comps", 0)) >= COMPONENTS and float(g.S.play_time) - float(hs.get("t", 0.0)) > RESPAWN:
			all.erase(id)
			tex_cache.erase(id)
	if not all.has(id):
		var fresh := {"cut": [], "comps": 0, "t": 0.0, "box": false}
		if not make:
			return fresh
		all[id] = fresh
	return all[id]

func components_left(id: String) -> int:
	return comps(id) - int(hulk_state(id).get("comps", 0))

## What a hulk gives: {units, time, mix} and, for junk, its own parts.
func def(id: String) -> Dictionary:
	return g.junk.info(str(g.junk.piece(id).kind)) if g.junk.is_junk(id) and not g.junk.piece(id).is_empty() else HULL

func comps(id: String) -> int:
	return (def(id).get("parts", []) as Array).size() if g.junk.is_junk(id) else COMPONENTS

func part_def(part: String) -> Dictionary:
	return PARTS[part] if PARTS.has(part) else SAT_PARTS[part]

func _model_of(id: String) -> String:
	if g.junk.is_junk(id):
		return str(g.junk.piece(id).get("model", DEEP_MODEL))
	if id.begins_with("deep:home:"):
		return g.dhomes.model_of(id)
	return DEEP_MODEL if id.begins_with("deep:") else SITE_MODEL

## Share of the hull still there (1 = untouched, 0 = stripped bare).
func hull_left(id: String) -> float:
	var b := blocks(_model_of(id))
	var hs := hulk_state(id)
	if hs.get("box", false):
		return 0.0
	var gone := 0.0
	for i in hs.cut:
		gone += float(b.list[int(i)].vol)
	return clampf(1.0 - gone / maxf(1.0, float(b.total)), 0.0, 1.0)

func stripped(id: String) -> bool:
	var hs := hulk_state(id)
	return hs.get("box", false) or hs.cut.size() >= (blocks(_model_of(id)).list as Array).size()

## Index of the block of hulk h nearest to pos that is still there, or -1.
func nearest_block(h: Dictionary, pos: Vector2) -> int:
	var b := blocks(str(h.model))
	var hs := hulk_state(str(h.id))
	if hs.get("box", false):
		return -1
	var cut: Array = hs.cut
	var best := -1
	var bd := INF
	# in the hulk's own frame: loose debris turns
	pos = h.p + (pos - h.p).rotated(-float(h.get("a", 0.0)))
	for i in range((b.list as Array).size()):
		if cut.has(i):
			continue
		var d := pos.distance_squared_to(h.p + b.list[i].o)
		if d < bd:
			bd = d
			best = i
	return best

func block_pos(h: Dictionary, i: int) -> Vector2:
	return h.p + (blocks(str(h.model)).list[i].o as Vector2).rotated(float(h.get("a", 0.0)))

## The hulk in scraper range (its nearest block within BEAM_RANGE), or {}.
## With several in range it is the one nearest you (or nearest at, where you
## point), or the one being cut.
func target_hulk(at = null) -> Dictionary:
	var me: Vector2 = g.S.player
	var nose: Vector2 = jet.emitter()
	var best := {}
	var bd := INF
	var spare := {}          # a working satellite, only when nothing else is in reach
	for h in hulks(int(g.S.current)):
		if me.distance_to(h.p) > BEAM_RANGE + 200.0 or stripped(str(h.id)):
			continue
		var i := nearest_block(h, me)
		if i < 0:
			continue
		# from the ship's middle or the head on its nose, whichever is nearer
		var d := minf(me.distance_to(block_pos(h, i)), nose.distance_to(block_pos(h, nearest_block(h, nose))))
		if d >= BEAM_RANGE:
			continue
		if at != null:
			d = (at as Vector2).distance_to(block_pos(h, nearest_block(h, at)))
			if d > POINT_NEAR and str(h.id) == cut_id and beaming:
				d = 0.0           # pointing at nothing else: stay on this one
		elif str(h.id) == cut_id and beaming:
			return h
		if g.junk.in_service(h) and (at == null or d > POINT_NEAR):
			spare = h
			continue
		if d < bd:
			bd = d
			best = h
	return best if not best.is_empty() else spare

## Voxels a second the scraper takes off a hulk with this hull.
func scrape_rate(h: Dictionary) -> float:
	return float(blocks(str(h.model)).total) / strip_time() * STRIP_TIME / float(def(str(h.id)).time)

## Room in the hold for reclaimed material.
func hold_room() -> int:
	return int(g.hold.open_room("ore:0")) if g.get("hold") != null else 999

## One block scraped off: reclaimed material into the hold, and a component
## each time another third of the hull is gone.
func scrape(h: Dictionary, i: int):
	var id := str(h.id)
	var hs := hulk_state(id, true)
	if hs.cut.has(i):
		return
	# galaxy 6.1: the first cut is the act; whether it is a crime is up to
	# the system's authority (the Swarm owns every wreck in its space)
	# (a clearance job comes with its licence)
	if hs.cut.is_empty() and g.get("law") != null and not h.has("job"):
		g.law.report("sat_theft" if h.has("live") else "salvage", int(g.S.current), g.S.player)
	hs.cut.append(i)
	g.strikes.reel(block_pos(h, i), jet.top, h.p.y)
	var b := blocks(str(h.model))
	var s := st()
	s.blocks = int(s.get("blocks", 0)) + 1
	_mark_tex(id)
	var df := def(id)
	if g.junk.is_junk(id):
		hs.t = float(g.S.play_time)
	# reclaimed material
	s.frac = float(s.get("frac", 0.0)) + float(df.units) * maxf(0.5, rating()) * float(b.list[i].vol) / maxf(1.0, float(b.total))
	var got := {}
	while float(s.frac) >= 1.0:
		s.frac = float(s.frac) - 1.0
		var m := _reclaim_pick(df.mix)
		var r: int = g.crafting.res_index(m) if g.get("crafting") != null else -1
		if r < 0 or g.hold.load_units("ore:%d" % r, 1) <= 0:
			continue
		got[m] = int(got.get(m, 0)) + 1
		s.reclaimed = int(s.get("reclaimed", 0)) + 1
	if not got.is_empty() and not g.smoke:
		var parts: Array = []
		for m in got:
			parts.append("+%d %s" % [int(got[m]), m])
		g.float_text(block_pos(h, i), " ".join(parts), Color("#b9c9d6"))
	# components come loose as the hull goes, a third at a time on a ship
	var most := comps(id)
	var due := mini(most, int(floor((1.0 - hull_left(id)) * float(most) + 0.001)))
	if stripped(id):
		due = most
	while int(hs.comps) < due:
		hs.comps = int(hs.comps) + 1
		hs.t = float(g.S.play_time)
		_component_loose(h)
	if stripped(id):
		_stripped(h)

func _reclaim_pick(mix: Array) -> String:
	var r := rng.randf()
	for m in mix:
		r -= float(m[1])
		if r <= 0.0:
			return str(m[0])
	return str(mix[0][0])

func _component_loose(h: Dictionary):
	var s := st()
	s.stripped = int(s.stripped) + 1
	g.progress.flew(g.progress.SALVAGE_MIN)
	g.audio.play("wash_clunk", h.p, -7.0)
	var keys: Array = PARTS.keys()
	var own: Array = def(str(h.id)).get("parts", [])
	var part: String = own[clampi(int(hulk_state(str(h.id)).comps) - 1, 0, own.size() - 1)] if not own.is_empty() else keys[rng.randi() % keys.size()]
	s.rack[part] = int(s.rack.get(part, 0)) + 1
	var msg := "Came loose: %s" % str(part_def(part).name)
	if rng.randf() < RARE_CHANCE:
		s.rare = int(s.rare) + 1
		var tech: float = 750.0 * g.pay.found_mult()
		g.earn(tech)
		grant_bp()
		msg += ". Rare tech inside! +₢%s" % g.fmt(tech)
	g.notify(msg, Color("#ffd27a"))
	var cr = g.get("crafting")
	if cr != null:
		cr.salvage_parts(1, 0.5)

func _stripped(h: Dictionary):
	var id := str(h.id)
	var hs := hulk_state(id)
	if hs.get("box", false):
		return
	hs.box = true
	var b := blocks(str(h.model))
	g.audio.play("wash_done", h.p, -6.0)
	g.strikes.fall_apart(h.p, minf(60.0, Vector2(b.w, b.h).length() * 0.4 * Voxel.VOXEL * float(b.fine)))
	hs.t = float(g.S.play_time)
	if h.has("kind"):
		hs.cut = []          # gone is all the save needs to know
		tex_cache.erase(id)
		if rng.randf() < float(def(id).get("box", 0.0)):
			st().boxes = int(st().boxes) + 1
			g.notify("Data core recovered: stations pay for flight data", Color("#56d8ff"))
		g.junk.on_stripped(h)
		return
	if g.get("finds") != null:
		g.finds.on_salvage(int(g.S.current))     # 7.2: survey logs give passages away
	var s := st()
	var cr = g.get("crafting")
	if cr != null:
		cr.roll("derelict", 2)
	# the Graveyard's wrecks keep more of their flight data (regions.gd CONTENT)
	var box_k: float = float(g.regions.content_of_planet(int(g.S.current)).get("box", 1.0)) if g.get("regions") != null else 1.0
	if rng.randf() < BLACK_BOX_CHANCE * box_k:
		s.boxes = int(s.boxes) + 1
		g.notify("Black box recovered: stations pay for flight data", Color("#56d8ff"))
		g.bus.emit_event("scanned", {"by": "you", "wi": int(g.S.current), "black_box": true, "site": id})
	if g.get("broadside") != null:
		g.broadside.album.wreck(str(h.model))    # a card out of its rec room
	if rng.randf() < BLUEPRINT_CHANCE:
		grant_bp()
	if str(h.get("sig", "")) != "" and g.get("explore") != null:
		g.explore.salvaged(str(h.sig))
	g.notify("%s stripped bare" % str(h.name), Color("#8fe07a"))

## Cut a whole hulk at once (tests, dev): returns blocks scraped.
func strip_all(h: Dictionary) -> int:
	var n := 0
	var i := nearest_block(h, h.p)
	while i >= 0:
		scrape(h, i)
		n += 1
		i = nearest_block(h, h.p)
	return n

## A hulk as good as new (tests, dev).
func strip_reset(id: String):
	st().get("hulks", {}).erase(id)
	tex_cache.erase(id)
	jet.wear.erase(id)

# ------------------------------------------------------------ scraped look

func _mark_tex(id: String):
	if tex_cache.has(id):
		tex_cache[id].dirty = true

## The beam wore some blocks of a hulk down (salvage_beam.gd).
func worn(id: String):
	_mark_tex(id)

const FRAME_Z := 2                # voxels of bare frame left where a block is gone
const STEEL := 7                  # materials (voxlib.py MATERIALS): cut metal,
const BARE := 2                   # the frame, washed clean,
const EMBER := 49                 # and a face still hot from the beam
const MOLTEN := 31                # or right under it
const HOT_STEPS := 4              # steps a face glows in
const LEVELS := 5.0               # steps a block wears down in

## The hulk's texture as far as it is washed (null = untouched): worn blocks
## stand lower with a glowing face, cut ones are down to a bare steel frame.
func hulk_tex(h: Dictionary):
	var id := str(h.id)
	var cut: Array = hulk_state(id).cut
	var wear: Dictionary = jet.wear.get(id, {})
	var heat: Dictionary = jet.heat.get(id, {})
	if cut.is_empty() and wear.is_empty() and heat.is_empty() and not tex_cache.has(id):
		return null
	var b := blocks(str(h.model))
	if b.img == null:
		return null
	var e: Dictionary = tex_cache.get(id, {})
	if e.is_empty() or int(e.n) > cut.size():
		e = {"img": (b.img as Image).duplicate(), "tex": null, "n": 0, "dirty": true, "low": {}, "hot": {}}
		tex_cache[id] = e
	if e.dirty or int(e.n) != cut.size():
		var img: Image = e.img
		var mark := img.get_pixel(0, 0)      # the shader's note about this model
		var changed: bool = int(e.n) != cut.size() or e.tex == null
		for i in wear:
			var lv := int(float(wear[i]) * LEVELS)
			if lv > int(e.low.get(i, 0)):
				e.low[i] = lv
				_lower(img, b, b.list[int(i)].r, 1.0 - lv / LEVELS)
				e.hot[i] = -1        # a new face: painted below
				changed = true
		for k in range(int(e.n), cut.size()):
			_lower(img, b, b.list[int(cut[k])].r, 0.0)
			e.hot.erase(int(cut[k]))
		for i in heat:
			if not cut.has(i) and not e.hot.has(i):
				e.hot[i] = 0
		for i in e.hot.keys():
			var lv := clampi(ceili(float(heat.get(i, 0.0)) * HOT_STEPS), 0, HOT_STEPS)
			if lv != int(e.hot[i]):
				_glow(img, b, b.list[int(i)].r, lv)
				e.hot[i] = lv
				changed = true
			if lv == 0:
				e.hot.erase(i)
		e.n = cut.size()
		e.dirty = false
		if changed:
			img.set_pixel(0, 0, mark)
			if e.tex == null:
				e.tex = ImageTexture.create_from_image(img)
			else:
				(e.tex as ImageTexture).update(img)
	return e.tex

## Bring one block of a hulk's voxels down to a share k of its height, its
## new top hot from the beam; at 0 only a lattice of bare frame is left.
func _lower(img: Image, b: Dictionary, r: Rect2i, k: float):
	var whole: Image = b.img
	var w := int(b.w)
	var depth := int(b.depth)
	var rib := maxi(1, roundi(1.0 / float(b.fine)))
	var gap := roundi(BLOCK / float(b.fine))
	var hi := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			hi = maxi(hi, roundi(whole.get_pixel(x, y).r * 255.0))
	var top := maxi(1, ceili(hi * k)) if k > 0.0 else 0
	# everything above goes in one go, slice by slice
	for q in range(top, depth):
		img.fill_rect(Rect2i(r.position + Vector2i(w * (q + 1), 0), r.size), Color(0, 0, 0, 0))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var ao := roundi(c.b * 255.0)
			if k <= 0.0:
				var z := 0
				if x % gap < rib or y % gap < rib:
					# the lowest voxels of the column, now bare steel
					for q in range(depth):
						if whole.get_pixel(x + w * (q + 1), y).a > 0.5:
							z = mini(q + FRAME_Z * rib, depth)
							for j in range(q, z):
								img.set_pixel(x + w * (j + 1), y, Color8(BARE, 0, 0, 255))
							break
				img.set_pixel(x, y, Color8(z, BARE, ao, 255) if z > 0 else Color(0, 0, 0, 0))
				continue
			var tall := roundi(c.r * 255.0)
			if tall <= top:
				continue
			var z := top
			while z > 0 and img.get_pixel(x + w * z, y).a < 0.5:
				z -= 1
			if z == 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var m := EMBER if (x * 7 + y * 13) % 3 else STEEL
			img.set_pixel(x + w * z, y, Color8(m, 0, 0, 255))
			img.set_pixel(x, y, Color8(z, m, ao, 255))

## A block's face as hot as lv says (0 cold to HOT_STEPS), and its own metal
## again once it is cold.
func _glow(img: Image, b: Dictionary, r: Rect2i, lv: int):
	var whole: Image = b.img
	var w := int(b.w)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			var z := roundi(c.r * 255.0)
			if c.a < 0.5 or z <= 0:
				continue
			var was := whole.get_pixel(x, y)
			# a face cut lower than it was is bare steel
			var m := was.g8 if was.r8 == z else STEEL
			var n := (x * 7 + y * 13) % 4
			if lv >= HOT_STEPS and n != 0:
				m = MOLTEN
			elif n < lv:
				m = EMBER
			img.set_pixel(x + w * z, y, Color8(m, 0, 0, 255))
			img.set_pixel(x, y, Color8(z, m, c.b8, 255))

## How high bare frame stands.
func frame_top() -> float:
	return FRAME_Z * Voxel.VOXEL + 0.1

## How high the hulk's metal stands at p, over the flight plane (world units):
## the tallest of a few columns round it, as it is cut now.
func height_at(h: Dictionary, p: Vector2) -> float:
	var b := blocks(str(h.model))
	if b.img == null:
		return Jet.CUT_Z
	var img: Image = tex_cache[str(h.id)].img if tex_cache.has(str(h.id)) else b.img
	var u: float = Voxel.VOXEL * float(b.fine)
	var at: Vector2 = (p - h.p).rotated(-float(h.get("a", 0.0))) / u + Vector2(b.w, b.h) * 0.5
	var step := maxi(1, roundi(2.0 / float(b.fine)))
	var z := 0
	for dy in [-step, 0, step]:
		for dx in [-step, 0, step]:
			var x := floori(at.x) + int(dx)
			var y := floori(at.y) + int(dy)
			if x >= 0 and y >= 0 and x < int(b.w) and y < int(b.h) and x + y > 0:
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					z = maxi(z, c.r8)
	return z * u

## World view: queue a hulk's voxel model, scraped blocks cut away.
func put_hulk(v, h: Dictionary):
	var id := str(h.id)
	if stripped(id):
		return
	var t = hulk_tex(h)
	if t == null:
		v.put(str(h.model), h.p, float(h.get("a", 0.0)), 1.0)
		return
	var at: Vector2 = h.p + jet.shove(id)
	var b := blocks(str(h.model))
	v.put_tex(t, at, float(h.get("a", 0.0)), float(b.fine), Color(0, 1, 0, 1), float(b.depth), 0.0, null, float(b.w))

## Deep-space derelicts (orbital ones are drawn with their site, universe.gd).
func draw_voxel(v, wi: int):
	for h in hulks(wi):
		if h.deep and g.drawer.visible(h.p, 220):
			put_hulk(v, h)
	g.junk.draw_voxel(v, wi)
	g.sjobs.draw_voxel(v, wi)
	g.ojobs.draw_voxel(v, wi)
	g.tjobs.draw_voxel(v, wi)
	g.jjobs.draw_voxel(v, wi)
	g.kjobs.draw_voxel(v, wi)
	g.mjobs.draw_voxel(v, wi)
	g.fjobs.draw_voxel(v, wi)
	g.wjobs.draw_voxel(v, wi)

## Warship wrecks (combat.salvage calls this).
func on_wreck(_x: Dictionary):
	var s := st()
	if rng.randf() < WRECK_BOX:
		s.boxes = int(s.boxes) + 1
		g.notify("Black box recovered from the wreck", Color("#56d8ff"))
	if rng.randf() < WRECK_BP:
		grant_bp()
	var cr = g.get("crafting")
	if cr != null:
		cr.salvage_parts(1, 0.3)
		cr.roll("wreck", 1)

## One random component onto the salvage rack (sells when you dock).
## Returns its name.
func add_component() -> String:
	var keys: Array = PARTS.keys()
	var part: String = keys[rng.randi() % keys.size()]
	st().rack[part] = int(st().rack.get(part, 0)) + 1
	return str(PARTS[part].name)

func rack_value() -> float:
	var v := 0.0
	for k in st().rack:
		v += float(part_def(k).value) * int(st().rack[k])
	# payscale.found_mult: better salvage ships bring back better parts
	return (v + BLACK_BOX_VALUE * int(st().boxes)) * g.pay.found_mult()

## Docked: the rack and black boxes sell.
func sell_rack() -> float:
	var v := rack_value()
	if v <= 0.0:
		return 0.0
	var s := st()
	s.rack = {}
	s.boxes = 0
	g.earn(v)
	s.earned = float(s.earned) + v
	g.notify("Salvage sold: +₢%s" % g.fmt(v), Color("#ffd27a"))
	return v

## at: where you point the beam (mouse, aim stick), or null.
func step(dt: float, trigger: bool, docked: bool, at = null):
	g.junk.step(dt)
	beaming = beam_on
	beam_on = false
	if docked and rack_value() > 0.0:
		sell_rack()
	var aim = at
	if at != null:
		at -= jet.up()
	var h := target_hulk(at) if trigger and not g.combat.flag_down() else {}
	if not h.is_empty() and not can_salvage():
		warn_no_gear()
		h = {}
	if not h.is_empty() and hold_room() <= 0 and not h.has("job"):
		if float(g.time) - full_warned > 15.0:
			full_warned = float(g.time)
			g.notify("Hold full: sell or unload reclaimed material to keep scraping", Color("#ffb347"))
		h = {}
	if not g.junk.may_cut(h, dt):
		h = {}
	if h.is_empty():
		jet.rest(dt)
		return
	cut_id = str(h.id)
	if aim != null:
		at = jet.under(h, aim)
	jet.step(dt, h, at)
	beam_on = jet.on
	beam_to = jet.spot

func draw(dr, wi: int):
	var lw := 2.0 / maxf(0.25, g.zoom)
	if beam_on:
		var solid: bool = g.strikes.on()     # the torch and its cut are models (art/strikes.gd)
		if not solid:
			var from: Vector2 = jet.emitter()
			dr.ci.draw_line(from, beam_to, Color(1.0, 0.62, 0.25, 0.7 * jet.spool), lw * 1.5)
			dr.ci.draw_line(from, beam_to, Color(1.0, 0.95, 0.8, 0.9 * jet.spool), lw * 0.5)
		var h := hulk(cut_id)
		if not h.is_empty():
			jet.draw(dr, h, lw)
		# sparks off the cut face
		for k in range(0 if solid or not jet.biting else 4):
			var a: float = g.time * 13.0 + float(k) * 1.7
			var d: float = fmod(g.time * 90.0 + float(k) * 9.0, 18.0)
			dr.ci.draw_circle(beam_to + Vector2.from_angle(a) * d, 1.2, Color(1.0, 0.85, 0.4, 1.0 - d / 18.0))
	g.junk.draw(dr, wi)
	_label_junk(dr, wi)
	for h in hulks(wi):
		if h.has("kind") or not dr.visible(h.p, 200) or (g.S.player as Vector2).distance_to(h.p) > 600.0:
			continue
		var id := str(h.id)
		var txt := "STRIPPED" if stripped(id) else "HULL %d%%  //  %d COMPONENTS" % [ceili(jet.left(h) * 100.0), components_left(id)]
		dr.label(h.p + Vector2(0, 70), txt, Color("#8fe07a"), 8)

## The name of the piece of debris nearest you.
func _label_junk(dr, wi: int):
	var me: Vector2 = g.S.player
	var best := {}
	var bd := BEAM_RANGE + 100.0
	for h in g.junk.hulks(wi):
		if g.junk.in_service(h):
			continue          # it has a label of its own
		var d: float = me.distance_to(h.p) if not (beam_on and str(h.id) == cut_id) else 0.0
		if d < bd:
			bd = d
			best = h
	if not best.is_empty():
		var pct := ceili(jet.left(best) * 100.0)
		dr.label(best.p + Vector2(0, 62), str(best.name).to_upper() + ("  //  %d%% LEFT" % pct if pct < 100 else ""), Color("#8fe07a"), 8)

func career_lines() -> Array:
	var s := st()
	return ["Salvage", "Salvage rating of this ship: %s" % ("none" if not can_salvage() else "x%.1f" % rating()), "Hull blocks scraped %d  //  material reclaimed %d" % [int(s.get("blocks", 0)), int(s.get("reclaimed", 0))],
		"Components stripped %d  //  rare tech %d  //  blueprints %d of %d" % [int(s.stripped), int(s.rare), s.bps.size(), gear_recipes().size()],
		"Satellites cut up %d  //  pieces of debris %d" % [int(g.junk.st().sats), int(g.junk.st().bits) - int(g.junk.st().sats)],
		"In the rack: ₢%s of parts and %d black boxes (sold when you dock)" % [g.fmt(rack_value() - BLACK_BOX_VALUE * int(s.boxes)), int(s.boxes)]]
