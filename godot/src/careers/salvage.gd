extends RefCounted
## Salvager career (rework milestone 7) and blueprint crafting.
##
##  * Derelict hulks (an orbital site kind) hold three components each. Fly
##    within beam range and hold fire to cut one free (8 seconds each with the
##    salvage beam). Components go in the salvage rack and sell when you
##    dock at any station.
##  * Each hulk has a chance of a black box (data the stations pay for) and
##    a blueprint for a piece of gear you can then craft at the bench.
##  * Very rarely a component is rare tech: a guaranteed blueprint plus
##    research points.
##  * Warship wrecks from fights still salvage on contact (combat.gd); now
##    they can also give up a black box or a blueprint.
##  * A stripped hulk drifts off; a new one appears in about 40 minutes.
##  * Salvage rating (ticket #82): hulls with "salvage" in HULLS (the
##    Scrapjaw's claws and strip beam, 2.0) cut hulks and pull materials and
##    credits out of wrecks far better. Other ships salvage at half rate, and
##    ships with almost no hold (under 10: fighters, scouts) can't salvage.
##  * Blueprint crafting: gear recipes at the bench need their blueprint.
##    New pilots start with a few; old saves keep everything they had.
##
## State: S.salvage (store).

var g
var store_key := "salvage"

const BEAM_RANGE := 120.0
const CUT_TIME := 8.0
const COMPONENTS := 3
const RESPAWN := 2400.0
const PARTS := {
	"power": {"name": "Power plant", "value": 900.0},
	"shield": {"name": "Shield emitter", "value": 750.0},
	"weapon": {"name": "Weapon mount", "value": 650.0},
	"pods": {"name": "Cargo pods", "value": 400.0},
	"nav": {"name": "Nav computer", "value": 1100.0},
}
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
var cut_t := 0.0
var cut_id := ""
var beam_on := false
var beam_to := Vector2.ZERO

func _init(game):
	g = game
	rng.seed = 8642

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"bps": starter_bps(), "rack": {}, "boxes": 0, "rare": 0, "stripped": 0, "earned": 0.0}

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

## Seconds to cut one component free of a hulk with this hull.
func cut_time() -> float:
	return CUT_TIME / maxf(0.1, rating())

var warned := 0.0

## Tell the pilot (now and then) that this hull can't salvage.
func warn_no_gear():
	if float(g.time) - warned > 20.0:
		warned = float(g.time)
		g.notify("This ship has no room for salvage: fly a ship with a hold (a Scrapjaw is best)", Color("#ffb347"))

# --------------------------------------------------------------- derelicts

func hulk_state(id: String) -> Dictionary:
	var ss: Dictionary = g.universe.site_state(id)
	# a stripped hulk is replaced by a fresh one after a while
	if int(ss.get("stripped", 0)) >= COMPONENTS and float(g.S.play_time) - float(ss.get("stripped_t", 0.0)) > RESPAWN:
		ss.stripped = 0
		ss.box_done = false
	return ss

func components_left(id: String) -> int:
	return COMPONENTS - int(hulk_state(id).get("stripped", 0))

func target_hulk() -> Dictionary:
	for s in g.universe.sites(int(g.S.current)):
		if str(s.kind) == "derelict" and (g.S.player as Vector2).distance_to(s.p) < BEAM_RANGE and components_left(str(s.id)) > 0:
			return s
	return {}

## One component cut free.
func strip(site: Dictionary):
	var id := str(site.id)
	var ss := hulk_state(id)
	ss.stripped = int(ss.get("stripped", 0)) + 1
	ss.stripped_t = float(g.S.play_time)
	var s := st()
	s.stripped = int(s.stripped) + 1
	var keys: Array = PARTS.keys()
	var part: String = keys[rng.randi() % keys.size()]
	s.rack[part] = int(s.rack.get(part, 0)) + 1
	var msg := "Cut free: %s" % str(PARTS[part].name)
	if rng.randf() < RARE_CHANCE:
		s.rare = int(s.rare) + 1
		g.S.rp = float(g.S.rp) + 150.0
		grant_bp()
		msg += ". Rare tech inside! +150 RP"
	g.notify(msg, Color("#ffd27a"))
	# v0.26 crafting: parts for the bench, and a crafting blueprint at the end
	var cr = g.get("crafting")
	if cr != null:
		cr.salvage_parts(1, 0.5)
		if int(ss.stripped) >= COMPONENTS:
			cr.roll("derelict", 2)
	if int(ss.stripped) >= COMPONENTS:
		if not ss.get("box_done", false):
			ss.box_done = true
			if rng.randf() < BLACK_BOX_CHANCE:
				s.boxes = int(s.boxes) + 1
				g.notify("Black box recovered: stations pay for flight data", Color("#56d8ff"))
				g.bus.emit_event("scanned", {"by": "you", "wi": int(g.S.current), "black_box": true, "site": id})
			if rng.randf() < BLUEPRINT_CHANCE:
				grant_bp()
		g.notify("%s stripped bare" % str(site.name), Color("#8fe07a"))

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
		v += float(PARTS[k].value) * int(st().rack[k])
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
	g.notify("Salvage sold: +%s CR" % g.fmt(v), Color("#ffd27a"))
	return v

func step(dt: float, trigger: bool, docked: bool):
	beam_on = false
	if docked and rack_value() > 0.0:
		sell_rack()
	var hulk := target_hulk() if trigger and not g.combat.flag_down() else {}
	if not hulk.is_empty() and not can_salvage():
		warn_no_gear()
		hulk = {}
	if hulk.is_empty():
		cut_t = maxf(0.0, cut_t - dt)
		return
	if str(hulk.id) != cut_id:
		cut_id = str(hulk.id)
		cut_t = 0.0
	beam_on = true
	beam_to = hulk.p
	cut_t += dt
	if cut_t >= cut_time():
		cut_t = 0.0
		strip(hulk)

func draw(dr, wi: int):
	if beam_on:
		dr.ci.draw_line(g.S.player, beam_to, Color(0.4, 1.0, 0.6, 0.7), 2.0 / maxf(0.25, g.zoom))
		var r := 14.0 + 6.0 * sin(g.time * 8.0)
		dr.ci.draw_arc(beam_to, r, 0, TAU * cut_t / cut_time(), 20, Color(0.4, 1.0, 0.6, 0.9), 2.0 / maxf(0.25, g.zoom))
	for s in g.universe.sites(wi):
		if str(s.kind) == "derelict" and dr.visible(s.p, 200) and (g.S.player as Vector2).distance_to(s.p) < 600.0:
			dr.label(s.p + Vector2(0, 70), "%d COMPONENTS" % components_left(str(s.id)) if components_left(str(s.id)) > 0 else "STRIPPED", Color("#8fe07a"), 8)

func career_lines() -> Array:
	var s := st()
	return ["Salvage", "Salvage rating of this ship: %s" % ("none" if not can_salvage() else "x%.1f" % rating()), "Components stripped %d  //  rare tech %d  //  blueprints %d of %d" % [int(s.stripped), int(s.rare), s.bps.size(), gear_recipes().size()],
		"In the rack: %s CR of parts and %d black boxes (sold when you dock)" % [g.fmt(rack_value() - BLACK_BOX_VALUE * int(s.boxes)), int(s.boxes)]]
