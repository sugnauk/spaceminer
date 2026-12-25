extends RefCounted
## Your ships as a collection (g.harbour): which are moored in the ring outside
## your home base, how far you are with each maker, and what a maker does for
## you as its row fills. The ring itself is stations/harbour_view.gd (`view`),
## the page ui/fleet_book.gd (Ship > Collection).
##
##   st().berths   hull ids by place on the ring (-1: free), PER to a section
##   st().inside   ships you asked for a bay inside for
##   st().told     "<maker>:<step>" already announced
##   st().mend     hull id -> seconds the maker's crew has worked on it
##
## The first BAYS ships have a bay in the hangar (home.gd gallery()), the rest
## moor outside, until ROOM are out there. The one you fly keeps its place on
## the ring and has a bay while you fly it.

const View := preload("res://src/stations/harbour_view.gd")
const MAKERS := ["Optimus Heavy Industries", "WarTech Arms", "Helix Dynamics", "Atlas Haulage", "Corvane Systems", "Umbra Works", "Tidewright Yards", "Halcyon Coachworks"]
## The ships nobody sells (careers/laurels.gd) make one row of their own.
const EARNED := "Given, never sold"
const COLS := {"Optimus Heavy Industries": "#f2c230", "WarTech Arms": "#e0505a", "Helix Dynamics": "#7fd6ff", "Atlas Haulage": "#8fcd6e",
	"Corvane Systems": "#d8b25a", "Umbra Works": "#b18cff", "Tidewright Yards": "#4fc8b8", "Halcyon Coachworks": "#ff8a7a", EARNED: "#e4ebf0"}
## What a row pays, by how much of it you own. The colours are refit.gd PAINTS
## of kind "set": free on any ship of yours.
const STEPS := [
	{"key": "price", "share": 0.5, "name": "A tenth off", "text": "Their ships cost you a tenth less"},
	{"key": "crew", "share": 0.75, "name": "Their crew", "text": "Their robots mend whatever you moor outside"},
	{"key": "paint", "share": 1.0, "name": "Their colours", "text": "A colour nobody can buy, for any ship"},
]
const DISCOUNT := 0.1
const MEND := 120.0                # seconds of play to mend a moored ship

const BAYS := 4
const SECTIONS := 8
const PER := 3
const ROOM := SECTIONS * PER

var g
var store_key := "harbour"
var view
var _sig := 0
var _t := 0.0
var _rows := {}                 # row -> its hull ids, cheapest first

func _init(game):
	g = game
	view = View.new(game)

func store_default() -> Dictionary:
	return {"berths": [], "inside": [], "told": [], "mend": {}}

## Numbers come back from a save as floats.
func store_migrate(s: Dictionary, _from_version: int):
	for k in ["berths", "inside"]:
		s[store_key][k] = (s[store_key][k] as Array).map(func(h): return int(h))

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------- the ring

## A hub home base has a harbour; an old single-room base has none.
func open() -> bool:
	return g.get("home") != null and str(g.home.st().get("layout", "")) == "hub"

func rented(i: int) -> bool:
	return g.purchases.rentals.is_rented(i)

func moored(i: int) -> bool:
	return berth_of(i) >= 0

func berth_of(i: int) -> int:
	return (st().berths as Array).find(i)

func count() -> int:
	return (st().berths as Array).filter(func(h): return int(h) >= 0).size()

## Whether it lies at its berth now: not flown, not lost, not out with a capital ship.
func lies(i: int) -> bool:
	if not moored(i):
		return false
	if g.flagship.is_parked() and int(g.flagship.parked().hull) == i:
		return false
	if i == int(g.S.hull_id):
		return g.ownership.at_hand(i) > 1        # you fly one of several
	return g.ownership.at_hand(i) > 0

## Sections of the ring that stand: as many as the ships need.
func sections() -> int:
	var b: Array = st().berths
	var last := -1
	for k in range(b.size()):
		if int(b[k]) >= 0:
			last = k
	return clampi(last / PER + 1, 0, SECTIONS) if last >= 0 else 0

## Bring the berths in step with the ships you own. Cheap when nothing changed.
func sync():
	if not open():
		return
	var s := st()
	var hidden: Array = g.home.hangar().hidden
	var now := hash([g.S.hull_owned, hidden, s.berths, s.inside, g.home.hangar().order])
	if now == _sig:
		return
	var b: Array = s.berths
	for k in range(b.size()):
		if b[k] >= 0 and (not _may(b[k]) or b.find(b[k]) < k):
			b[k] = -1
	s.inside = (s.inside as Array).filter(func(h): return g.S.hull_owned.has(h))
	var bays := 0
	for h in _in_order():
		if b.has(h) or _is_in(hidden, h):
			continue
		if bays < BAYS or (s.inside as Array).has(h) or not _may(h) or not _put(h):
			bays += 1
	while not b.is_empty() and int(b[-1]) < 0:
		b.pop_back()
	_sig = hash([g.S.hull_owned, hidden, s.berths, s.inside, g.home.hangar().order])

func _is_in(list: Array, h: int) -> bool:
	return list.any(func(x): return int(x) == h)

## Your ships as the hangar has them, newest last.
func _in_order() -> Array:
	var out: Array = []
	for h in (g.home.hangar().order as Array) + (g.S.hull_owned as Array):
		if g.S.hull_owned.has(int(h)) and not out.has(int(h)):
			out.append(int(h))
	return out

func _may(i: int) -> bool:
	return g.S.hull_owned.has(i) and not rented(i) and not _is_in(g.home.hangar().hidden, i)

## Into the first free berth.
func _put(i: int) -> bool:
	var b: Array = st().berths
	var k := b.find(-1)
	if k < 0:
		if b.size() >= ROOM:
			return false
		b.append(i)
	else:
		b[k] = i
	return true

## Why a ship can't be moored outside ("" when it can).
func moor_lock(i: int) -> String:
	if not open():
		return "Needs a home base with a hangar wing"
	if not g.S.hull_owned.has(i):
		return "Not yours"
	if rented(i):
		return "It goes back to the rental yard"
	if count() >= ROOM and not moored(i):
		return "All %d berths are taken" % ROOM
	return ""

func moor(i: int) -> bool:
	if moor_lock(i) != "" or moored(i):
		return false
	(st().inside as Array).erase(i)
	var hid: Array = g.home.hangar().hidden
	for h in hid.duplicate():
		if int(h) == i:
			hid.erase(h)
	_put(i)
	sync()
	return true

## Off the ring and into a bay of its own.
func bring_in(i: int) -> bool:
	var k := berth_of(i)
	if k < 0:
		return false
	st().berths[k] = -1
	st().inside.append(i)
	sync()
	return true

## Whether a ship you buy now would moor outside, so it needs no bay.
func would_moor(i: int) -> bool:
	if not open() or g.S.hull_owned.has(i) or count() >= ROOM:
		return false
	sync()
	return g.S.hull_owned.filter(func(h): return not moored(int(h)) and not _is_in(g.home.hangar().hidden, int(h))).size() >= BAYS

## Beside a moored ship (flight/interact.gd): change over to it.
func prompt() -> Dictionary:
	if count() == 0 or not g.base_hull.on(int(g.S.current)) or (g.S.velocity as Vector2).length() > 160.0:
		return {}
	var b: Dictionary = view.beside(g.S.player)
	if b.is_empty():
		return {}
	var h: int = b.hull
	var held := "Not with enemies near" if g.ship.cruise_block(Vector2.ZERO) == "hostiles near" else ""
	return {"kind": "swap", "text": "Take the %s out" % str(g.db.hull(h).name), "short": "SWAP", "pos": b.p, "held": held, "run": func(): return take_out(h)}

func take_out(i: int) -> bool:
	var b: Dictionary = view.berth(berth_of(i))
	if b.is_empty() or not lies(i) or not g.select_hull(i):
		return false
	g.S.player = b.ship
	g.S.velocity = Vector2.from_angle(b.a) * 40.0
	g.S.facing = b.a
	g.audio.play("clamp", b.ship)
	g.notify("You have the %s. Robots take your last ship in." % str(g.db.hull(i).name), Color("#8fe07a"))
	return true

# ------------------------------------------------------- the collection

## The maker a hull is filed under: the first named in its brand.
static func maker(h: Dictionary) -> String:
	var b := str(h.get("brand", ""))
	var best := ""
	var at := 1 << 30
	for m in MAKERS:
		var k := b.find(str(m).split(" ")[0])
		if k >= 0 and k < at:
			at = k
			best = m
	return best if best != "" else b

## Its row in the collection.
static func row(h: Dictionary) -> String:
	var m := maker(h)
	return m if m in MAKERS else EARNED

func rows() -> Array:
	return MAKERS + [EARNED]

func ships(m: String) -> Array:
	if _rows.has(m):
		return _rows[m]
	var out: Array = range(g.db.data.HULLS.size()).filter(func(i): return row(g.db.hull(i)) == m)
	out.sort_custom(func(a, b): return float(g.db.hull(a).price) < float(g.db.hull(b).price))
	_rows[m] = out
	return out

## Yours for good: a rental doesn't count.
func have(i: int) -> bool:
	return g.S.hull_owned.has(i) and not rented(i)

func total() -> int:
	return range(g.db.data.HULLS.size()).filter(have).size()

## Ships it takes for a step of a row.
func need(m: String, step: Dictionary) -> int:
	return ceili(ships(m).size() * float(step.share) - 0.001)

## What a row pays: nobody sells the ones you earn, so no price for those.
func steps(m: String) -> Array:
	return STEPS.filter(func(s): return m != EARNED or s.key != "price")

func reached(m: String, key: String) -> bool:
	for s in steps(m):
		if s.key == key:
			return ships(m).filter(have).size() >= need(m, s)
	return false

## The share off a hull's price for having half its maker's ships.
func discount(i: int) -> float:
	var m := maker(g.db.hull(i))
	return DISCOUNT if m in MAKERS and reached(m, "price") else 0.0

## Where to get a ship you lack.
func how(i: int) -> String:
	var h: Dictionary = g.db.hull(i)
	if g.laurels.earned_only(i):
		return str(h.earned)
	var key := str(h.key)
	return "Capital cities, some stations" if key in g.purchases.WORKBOATS or key in g.purchases.FIGHTERS else "Capital cities"

func step(dt: float):
	_t += dt
	if _t < 2.0:
		return
	var went := _t
	_t = 0.0
	sync()
	_announce()
	_mend(went)

func _announce():
	var told: Array = st().told
	for m in rows():
		for s in steps(m):
			var k := "%s:%s" % [m, s.key]
			if not told.has(k) and reached(m, s.key):
				told.append(k)
				g.notify("%s: %d of %d. %s." % [m, ships(m).filter(have).size(), ships(m).size(), s.text], Color(COLS[m]))

## A maker's robots mend its ships at their berths.
func _mend(dt: float):
	var hurt: Dictionary = g.damage.st().others
	var on: Dictionary = st().mend
	for k in on.keys():
		if not hurt.has(k):
			on.erase(k)
	for k in hurt.keys():
		var i := int(k)
		if not lies(i) or not reached(row(g.db.hull(i)), "crew"):
			continue
		on[k] = float(on.get(k, 0.0)) + dt
		if float(on[k]) >= MEND:
			hurt.erase(k)
			on.erase(k)
			g.notify("The %s at its berth is as good as new" % str(g.db.hull(i).name), Color("#8fe07a"))
