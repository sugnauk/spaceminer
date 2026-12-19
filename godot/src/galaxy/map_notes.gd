extends RefCounted
## Personal map tools (galaxy 7.4): your own marks and notes on the galaxy
## map, routes you saved to fly again, the journeys you flew and the history
## of what you found (read from intel, careers/intel.gd).
##
## State: S.mapnotes (store):
##   marks   {si: {icon, note, t}}   one mark per system you know
##   routes  [{name, stops, mode, avoid, t}]   saved plotted routes
##   trips   [{from, to, how, t}]    jumps between systems, oldest first
##   last    the system you were last in (to tell where a jump came from)
## The map (galaxy_map.gd) draws marks on every overlay and the trips and
## full notes on the "Your notes" overlay; the side panel (win_galaxy.gd)
## edits them.

var g
var store_key := "mapnotes"

## Mark kinds: name and colour (drawn as a pin beside the star).
const ICONS := {
	"pin": {"name": "Pin", "col": "#ffc457"},
	"trade": {"name": "Trade", "col": "#5dffb4"},
	"mining": {"name": "Mining", "col": "#ff9a3c"},
	"danger": {"name": "Danger", "col": "#ff4a6a"},
	"explore": {"name": "Explore", "col": "#7fd8ff"},
	"base": {"name": "Base", "col": "#c99bff"},
}
const ICON_ORDER := ["pin", "trade", "mining", "danger", "explore", "base"]
const MAX_MARKS := 40
const NOTE_LEN := 80
const MAX_ROUTES := 8
const NAME_LEN := 32
const MAX_TRIPS := 20
const HISTORY_KINDS := ["chart", "passage", "place"]
const TRAVEL := {"jump": true, "gate": true, "lightspeed": true}

func _init(game):
	g = game

func connect_bus():
	g.bus.location_entered.connect(_on_enter)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"marks": {}, "routes": [], "trips": [], "last": -1}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("marks") is Dictionary:
		s.marks = {}
	for k in ["routes", "trips"]:
		if not s.get(k) is Array:
			s[k] = []
	if not s.has("last"):
		s.last = -1
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

func _valid(si: int) -> bool:
	return si >= 0 and si < g.db.systems.size()

# ------------------------------------------------------------------ marks

## Mark a system with a kind of pin (and optionally a note); marking it
## again changes the pin and keeps the note unless a new one is given.
## Returns false for a system you know nothing of, or past MAX_MARKS.
func mark(si: int, icon := "pin", note = null) -> bool:
	if not _valid(si) or not ICONS.has(icon) or g.intel.level(si) < 1:
		return false
	var m: Dictionary = st().marks
	var k := str(si)
	if not m.has(k) and m.size() >= MAX_MARKS:
		return false
	var old: Dictionary = m.get(k, {})
	m[k] = {"icon": icon, "note": clean(str(note), NOTE_LEN) if note != null else str(old.get("note", "")), "t": _now()}
	return true

## Write the note on a system's mark (a plain pin if it had none). An empty
## note on a pin keeps the pin.
func set_note(si: int, text: String) -> bool:
	var m := mark_of(si)
	return mark(si, str(m.get("icon", "pin")), text)

func unmark(si: int):
	st().marks.erase(str(si))

func mark_of(si: int) -> Dictionary:
	return st().marks.get(str(si), {})

func marked(si: int) -> bool:
	return st().marks.has(str(si))

## Every mark as [{si, icon, note, t}], by system name.
func marks() -> Array:
	var out: Array = []
	for k in st().marks:
		var si := int(k)
		if _valid(si):
			var m: Dictionary = st().marks[k].duplicate()
			m.si = si
			out.append(m)
	out.sort_custom(func(x, y): return str(g.db.systems[x.si].name) < str(g.db.systems[y.si].name))
	return out

func icon_col(icon: String) -> Color:
	return Color(ICONS.get(icon, ICONS.pin).col)

func icon_name(icon: String) -> String:
	return str(ICONS.get(icon, ICONS.pin).name)

## One line of text, trimmed to n characters.
static func clean(s: String, n: int) -> String:
	s = s.replace("\n", " ").replace("\t", " ").strip_edges()
	return s.substr(0, n)

# ----------------------------------------------------------------- routes

## Save the route plotted on the map (galaxy.plan) with the planner's
## profile and the faction it avoids. The same stops saved again replace the
## old entry. Returns its index, -1 with nothing plotted or no room.
func save_route(name := "") -> int:
	var stops: Array = g.galaxy.plan().duplicate()
	if stops.is_empty():
		return -1
	var rs: Array = st().routes
	var idx := -1
	for i in range(rs.size()):
		if _same(rs[i].stops, stops):
			idx = i
	if idx < 0 and rs.size() >= MAX_ROUTES:
		return -1
	name = clean(name, NAME_LEN)
	if name == "":
		name = default_name(stops)
	var r := {"name": name, "stops": stops, "mode": g.planner.mode(), "avoid": g.planner.avoid(), "t": _now()}
	if idx >= 0:
		rs[idx] = r
		return idx
	rs.append(r)
	return rs.size() - 1

static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if int(a[i]) != int(b[i]):
			return false
	return true

## "To Highbank" or "Crossroads, Highbank" (via its stops).
func default_name(stops: Array) -> String:
	var names: Array = stops.map(func(si): return str(g.db.systems[int(si)].name))
	if names.size() == 1:
		return "To " + str(names[0])
	return clean(" › ".join(names), NAME_LEN)

func routes() -> Array:
	return st().routes

## Plot a saved route again: its stops (only those you still know) become
## the plan, with its profile and avoid. Returns false if none are usable.
func load_route(i: int) -> bool:
	if i < 0 or i >= routes().size():
		return false
	var r: Dictionary = routes()[i]
	var here: int = g.db.system_of(int(g.S.current))
	var stops: Array = []
	for si in r.stops:
		if _valid(int(si)) and g.intel.level(int(si)) >= 1 and int(si) != here:
			stops.append(int(si))
	if stops.is_empty():
		return false
	g.galaxy.state().plan = stops
	g.planner.set_mode(str(r.get("mode", "fastest")))
	g.planner.set_avoid(str(r.get("avoid", "")))
	return true

func delete_route(i: int):
	if i >= 0 and i < routes().size():
		routes().remove_at(i)

func rename_route(i: int, name: String):
	name = clean(name, NAME_LEN)
	if i >= 0 and i < routes().size() and name != "":
		routes()[i].name = name

# ---------------------------------------------------------------- journeys

## A jump or a trip that ends in another system adds a journey.
func _on_enter(info: Dictionary):
	var wi := int(info.get("wi", -1))
	if wi < 0 or wi >= g.db.planets.size():
		return
	var to: int = g.db.system_of(wi)
	var from := int(st().last)
	if from < 0:
		from = to
	if from != to and TRAVEL.has(str(info.get("how", ""))):
		var tr: Array = st().trips
		tr.append({"from": from, "to": to, "how": str(info.how), "t": _now()})
		while tr.size() > MAX_TRIPS:
			tr.pop_front()
	st().last = to

## Your most recent journeys, newest first.
func trips(n := MAX_TRIPS) -> Array:
	var tr: Array = st().trips.duplicate()
	tr.reverse()
	return tr.slice(0, n)

# ----------------------------------------------------------------- history

## What you found, newest first: charts, surveys, hidden passages and places
## you learned in play (not your starting charts), from intel.
## [{t, si, kind, label, src}]
func history(n := 10) -> Array:
	var out: Array = []
	for k in HISTORY_KINDS:
		for r in g.intel.records(k):
			if float(r.t) <= 0.0 or str(r.src) == g.intel.START_SRC:
				continue
			out.append({"t": float(r.t), "si": int(r.si), "kind": str(r.kind), "label": g.brokers.label(r), "src": str(r.src)})
	out.sort_custom(func(x, y): return float(x.t) > float(y.t))
	return out.slice(0, n)

## "12 min ago" for a time in play seconds.
func ago(t: float) -> String:
	var a := maxf(0.0, _now() - t)
	if a < 60.0:
		return "just now"
	if a < 3600.0:
		return "%d min ago" % int(a / 60.0)
	if a < 172800.0:
		return "%d h ago" % int(a / 3600.0)
	return "%d days ago" % int(a / 86400.0)
