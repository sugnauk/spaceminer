extends RefCounted
## Your walkable home base (v0.25, tickets #88 #93 #71 #89).
##
## The base is a set of modules on a grid. Each module is a room you can walk
## (src/stations/home_base.gd): hangar bays sized for your hulls, ore
## processing, storage, the armoury, the ship workshop, the trophy room,
## mission ops, a firing range, the hire hall, hydroponics, quarters, and
## the reactor and life support that keep it all running. Corridors join
## modules that aren't side by side.
##
## Building (#71): buy a module with credits and place it on a free grid
## cell that touches the base. Every module draws on two utilities, power
## and life support (simple capacity numbers); the command hub, reactors,
## life support plants and hydroponics supply them, and a module only goes
## down when there is capacity for it. Themes tint the walls and floors.
##
## v0.71: storage is the armoury (guns, armour), the cargo bay and ship
## storage (spare ship equipment). Shop deliveries to the base are gone.
##
## Decor (another ticket): each room keeps free tiles (decor_spots) and the
## base stores what is placed on them (place_decor). The scene draws a
## placed item's key as a voxel sprite when one exists.
##
## v0.77: every station you own (colonies.gd) is walkable too, built from the
## same modules with the same planner. Each keeps its own layout, theme and
## decor (w.colony.home); your guns, items, garden and records stay with the
## home base. `site` is the station being walked or planned (-1: home base).
##
## State: S.base.home (inside the base store, filled in for older saves).

var g

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const BaseLook := preload("res://src/stations/base_look.gd")

## Cell size in tiles (the scene's rooms are carved inside their cells).
const CW := 12
const CH := 10
const GRID_MIN := Vector2i(-5, -4)
const GRID_MAX := Vector2i(5, 4)

## Modules: name, size in cells, price, power and life support (+ supplies,
## - draws), accent colour for the room's carpet and a line of what it does.
const MODULES := {
	"core": {"name": "Command hub", "size": [1, 1], "cost": 0, "power": 10, "life": 6, "col": "#3a8fd8", "unique": true,
		"desc": "The heart of the base: the base planner. Your ships launch from their hangar bays."},
	"corridor": {"name": "Corridor", "size": [1, 1], "cost": 400, "power": 0, "life": 0, "col": "#5a6270",
		"desc": "Joins modules that aren't side by side."},
	"hangar_s": {"name": "Hangar bay S", "size": [1, 1], "cost": 6000, "power": -1, "life": 0, "col": "#e0823a", "bay": "S",
		"desc": "Berths one small hull."},
	"hangar_m": {"name": "Hangar bay M", "size": [2, 1], "cost": 15000, "power": -2, "life": 0, "col": "#e0823a", "bay": "M",
		"desc": "Berths one medium hull (or a small one)."},
	"hangar_l": {"name": "Hangar bay L", "size": [2, 2], "cost": 40000, "power": -3, "life": 0, "col": "#e0823a", "bay": "L",
		"desc": "Berths one large hull."},
	"hangar_xl": {"name": "Hangar bay XL", "size": [3, 2], "cost": 90000, "power": -4, "life": -1, "col": "#e0823a", "bay": "XL",
		"desc": "Berths a capital hull."},
	"ore": {"name": "Ore processing", "size": [2, 1], "cost": 12000, "power": -3, "life": -1, "col": "#b5653a",
		"desc": "Crusher and refinery line: watch your ore stock and refining jobs."},
	"storage": {"name": "Ship storage", "size": [1, 1], "cost": 3000, "power": -1, "life": 0, "col": "#d9a522",
		"desc": "Racks for the ship equipment you own but aren't flying with."},
	"armoury": {"name": "Armoury", "size": [2, 1], "cost": 9000, "power": -1, "life": -1, "col": "#c8303a",
		"desc": "Armour stands and weapon walls: everything you own, on show."},
	"workshop": {"name": "Ship workshop", "size": [2, 1], "cost": 14000, "power": -2, "life": -1, "col": "#e0631c",
		"desc": "Repairs at a discount, paint jobs and fitting stored equipment."},
	"paint": {"name": "Paint bay", "size": [1, 1], "cost": 10000, "power": -1, "life": 0, "col": "#ff6a9a", "hub": true,
		"desc": "A spray booth with two paint robots: repaint your ship at home."},
	"cargo": {"name": "Cargo bay", "size": [2, 2], "cost": 0, "power": 0, "life": 0, "col": "#e0a23a", "hub": true,
		"desc": "Stored cargo stands on its floor grid as crates; loader drones carry them to and from your ship (careers/cargo_bay.gd)."},
	"obs": {"name": "Observation deck", "size": [1, 1], "cost": 20000, "power": -1, "life": -1, "col": "#7fb8ff", "hub": true,
		"desc": "A glass floor over open space, chairs to watch it from and room for decor."},
	"trophy": {"name": "Trophy room", "size": [1, 1], "cost": 5000, "power": -1, "life": -1, "col": "#ffcf4a",
		"desc": "Achievements, kill tallies and finished contracts on display."},
	"ops": {"name": "Mission ops", "size": [1, 1], "cost": 7000, "power": -2, "life": -1, "col": "#2ab8d0",
		"desc": "A holo map table: the mission board and the galaxy map."},
	"range": {"name": "Firing range", "size": [2, 1], "cost": 8000, "power": -2, "life": -1, "col": "#7cba2a",
		"desc": "Test your guns on foot against pop-up targets."},
	"hire": {"name": "Hire hall", "size": [1, 1], "cost": 6000, "power": -1, "life": -2, "col": "#8a4ad0",
		"desc": "Sign on crew and call parked haulers and drones into your wing."},
	"hydro": {"name": "Hydroponics", "size": [1, 1], "cost": 4500, "power": -1, "life": 3, "col": "#4ec26a",
		"desc": "A garden that freshens the air and grows food packs."},
	"quarters": {"name": "Personal quarters", "size": [1, 1], "cost": 2500, "power": -1, "life": -1, "col": "#d03a8a",
		"desc": "Your bunk, a wardrobe mirror and a locker. Rest to heal up."},
	"common": {"name": "Common room", "size": [2, 1], "cost": 0, "power": 0, "life": 0, "col": "#d03a8a", "hub": true,
		"desc": "The hearth, the books and a long table, next door to your quarters."},
	"museum": {"name": "Museum", "size": [3, 3], "cost": 60000, "power": 0, "life": 0, "col": "#d6a03a", "hub": true,
		"desc": "A great hall for everything you have found, beaten and flown, with your giants in the middle and a place on the shelves for every ship."},
	"reactor": {"name": "Reactor", "size": [1, 1], "cost": 5000, "power": 8, "life": 0, "col": "#ffb347",
		"desc": "+8 power."},
	"lifesup": {"name": "Life support", "size": [1, 1], "cost": 5000, "power": -1, "life": 8, "col": "#7fe6ff",
		"desc": "+8 life support."},
}
## Order modules appear in the planner.
const SHOP_ORDER := ["corridor", "hangar_s", "hangar_m", "hangar_l", "hangar_xl", "ore", "storage", "armoury", "workshop", "paint",
	"trophy", "ops", "range", "hire", "hydro", "obs", "museum", "quarters", "reactor", "lifesup"]

## What a new base (and an older save's base) starts with.
const STARTER := [["core", 0, 0], ["hangar_m", 1, 0], ["armoury", -2, 0], ["storage", -1, 1], ["quarters", 0, 1], ["ops", 1, 1]]

## v0.175 hub layout (base revamp, stage 1): the home base is a round hub
## with four wings. North is only ever hangar; the armoury is west, the
## workshop east and your quarters south. A bought room takes the next place
## in its wing (relayout()), so there is no plot to plan: just buy and sell.
## v0.278 the wings pack into one solid block: what you see from space is
## these same rooms (base_hull.gd).
## Owned stations (colonies) keep the old grid planner ("layout": "grid").
const WING_OF := {"cargo": "north", "hangar_s": "north", "hangar_m": "north", "hangar_l": "north", "hangar_xl": "north",
	"armoury": "west", "range": "west", "workshop": "east", "paint": "east", "storage": "east", "ore": "east",
	"quarters": "south", "hydro": "south", "trophy": "south", "hire": "south", "obs": "south", "common": "south", "museum": "south"}
const WING_NAMES := {"north": "North · Hangar", "west": "West · Armoury", "east": "East · Workshop", "south": "South · Quarters"}
const WING_ORDER := ["north", "west", "east", "south"]
## The first room of each side wing: every base has one, and it stays.
const WING_ROOT := {"west": "armoury", "east": "workshop", "south": "quarters"}
## How many of a room a hub base may hold (hangar bays: as many as you like).
const HUB_CAP := {"storage": 3, "hangar_s": 99, "hangar_m": 99, "hangar_l": 99, "hangar_xl": 99}
## (The north wing's bays come from your ships: sync_bays().)
const HUB_STARTER := [["core", "hub"], ["armoury", "west"], ["workshop", "east"], ["quarters", "south"], ["common", "south"], ["range", "west"]]
## A hub base's rooms that are bigger than an owned station's.
const HUB_SIZE := {"quarters": [2, 1]}
## The hub's own workshop racks hold this much before you buy storage.
const HUB_RACKS := 24
## v0.180 base revamp stage 4: a hub base's prices where they differ from
## an owned station's (the firing range is a whole wing room now).
const HUB_PRICE := {"storage": 4000, "ore": 18000, "hydro": 8000, "trophy": 10000, "hire": 12000}
## v0.182 what a hub base calls some rooms (the quarters' expansions).
const HUB_NAME := {"storage": "Equipment racks", "ore": "Ore refinery", "hydro": "Galley and garden",
	"trophy": "Lounge and trophies", "hire": "Crew deck"}
## The west wing's fittings, bought one at a time from the planner or at
## the armoury console: each gun wall holds WALL_BAYS guns, each
## suit pod one armour set. A new base starts with one of each.
const ARM_FIT := {
	"wall": {"name": "Gun wall", "cost": 6000, "max": 4, "desc": "Four more lit gun bays on the armoury's back wall."},
	"pod": {"name": "Suit pod", "cost": 5000, "max": 4, "desc": "Another suit pod: one more armour set stands ready to step into."},
}
const ARM_ORDER := ["wall", "pod"]
const WALL_BAYS := 4

## Wall and floor palettes.
const THEMES := {
	"steel": {"name": "Station steel", "wall": "#8a96a6", "floor": "#4a5260", "trim": "#56d8ff", "amb": "#3c424e"},
	"ember": {"name": "Ember forge", "wall": "#a86a48", "floor": "#4a3428", "trim": "#ffb347", "amb": "#4a3a30"},
	"glacier": {"name": "Glacier white", "wall": "#dfe8ee", "floor": "#9aa8b4", "trim": "#7fe6ff", "amb": "#7c8894"},
	"verdant": {"name": "Verdant", "wall": "#6e9a6a", "floor": "#34463a", "trim": "#8fe07a", "amb": "#38463c"},
	"midnight": {"name": "Midnight neon", "wall": "#3a3f5c", "floor": "#1c1e2c", "trim": "#d03aff", "amb": "#24263a"},
	# v0.184 warm pass: warm white panels, and the south wing (where you
	# live) in natural wood (home_base.gd wood_room())
	"atelier": {"name": "Atelier white", "wall": "#f6f0e8", "floor": "#cdc5bb", "trim": "#5fe0ff", "amb": "#a3927e", "lift": 0.75, "flift": 0.6,
		"wood": ["south"]},
}
const THEME_PRICE := 2500.0

## Base styles, bought at the planner: the walls, furniture and tone inside
## (base_look.gd), the shape of the rooms (SHAPES) and the roofs from space
## (base_hull.gd kit()) of one of the named locations. You own every one you
## bought, Kepler's, and the one that goes with the place your base stands
## in; changing between those is free. h.style is the one you chose ("" goes
## with the place, h.local), h.styles the ones you bought, h.shape the one
## in use.
const STYLES := {
	"yard": {"name": "Kepler Yard", "kit": "yard", "desc": "White panels, brass and planting, in one solid block."},
	"ice": {"name": "Glacier Drift", "kit": "frost", "desc": "Frosted walls, heat pipes and pines, round a tower of living rooms."},
	"forge": {"name": "Ember Cut", "kit": "forge", "desc": "Riveted iron, gears and molten metal, in long terraces."},
	"den": {"name": "Gallows Rock", "kit": "rock", "desc": "Patched plates, music and loot, in a hook of rooms round a gap."},
}
const STYLE_PRICE := 15000.0
const SELL_BACK := 0.5

## Hangar bay classes, smallest first. X-class hulls berth in an XL bay.
const BAY_RANK := {"S": 0, "M": 1, "L": 2, "XL": 3, "X": 3}

const GUNS_PER_ARMOURY := 16
const ITEMS_PER_STORAGE := 24
const HYDRO_GROW := 240.0          # seconds per food pack, per garden
const HYDRO_MAX := 6               # packs a garden holds
const REPAIR_DISCOUNT := 0.75

var site := -1                     # v0.77: the owned station being walked (-1: home base)
var _hangar_fn := ""               # hangar.gd's own size mapping, when it has one
var _hangar_script = null

func _init(game):
	g = game

# ------------------------------------------------------------------ store

static func default_home() -> Dictionary:
	var cells: Array = []
	var id := 1
	for s in HUB_STARTER:
		cells.append({"id": id, "key": str(s[0]), "wing": str(s[1]), "x": 0, "y": 0})
		id += 1
	var h := {"v": 5, "layout": "hub", "cells": cells, "next_id": id, "theme": "atelier", "style": "", "styles": [], "guns": [], "items": [],
		"hydro": 0.0, "pantry": 0, "decor": [], "range_time": 0.0, "range_hits": 0, "delivered": 0, "refund": 0.0,
		"hangar": {"order": [], "hidden": [], "new": []}, "arm": {"wall": 1, "pod": 1}}
	relayout(h)
	return h

## Fill in a base section's home (older saves, damaged saves): every field
## gets its default, cells with unknown modules are dropped, and a base
## without a command hub gets the starter layout back.
static func ensure(b: Dictionary) -> Dictionary:
	if not b.has("home") or not b.home is Dictionary or (b.home as Dictionary).is_empty():
		b["home"] = default_home()
	var h: Dictionary = b.home
	var old_v := int(h.get("v", 0))
	# bases from before v0.180 keep the full armoury they had (4 walls, 4 pods)
	if not h.get("arm") is Dictionary:
		h["arm"] = {"wall": 4, "pod": 4}
	# bases from before v0.175 are grids of modules: st() turns them into
	# the hub layout (it needs the game for the refunds)
	if not h.has("layout"):
		h["layout"] = "grid"
	var d: Dictionary = default_home()
	for k in d:
		if not h.has(k) or typeof(h[k]) != typeof(d[k]):
			h[k] = d[k]
	var good: Array = []
	var has_core := false
	for c in h.cells:
		if c is Dictionary and MODULES.has(str(c.get("key", ""))):
			good.append(c)
			has_core = has_core or str(c.key) == "core"
	if not has_core:
		for k in ["cells", "layout", "theme"]:
			h[k] = d[k]
	else:
		h.cells = good
	if not THEMES.has(str(h.theme)):
		h.theme = "steel"
	if not STYLES.has(str(h.style)):
		h.style = ""
	# v0.181 paint and mods moved out of the workshop into their own bay:
	# a base from before that had a workshop gets the bay free
	h.v = 5
	if old_v < 3 and has_core:
		var shop := false
		var paint := false
		for c in h.cells:
			shop = shop or str(c.key) == "workshop"
			paint = paint or str(c.key) == "paint"
		if shop and not paint:
			var nid := int(h.next_id)
			for c in h.cells:
				nid = maxi(nid, int(c.id) + 1)
			h.cells.append({"id": nid, "key": "paint", "wing": "east", "x": 0, "y": 0})
			h.next_id = nid + 1
	# v0.278 every hub base has a common room beside bigger quarters; decor
	# that stood where their doorway is moves over
	if old_v < 5 and str(h.layout) == "hub":
		add_free(h, "range")
	if old_v < 4 and str(h.layout) == "hub":
		add_free(h, "common")
		for c in h.cells:
			if str(c.key) == "quarters":
				for dd in h.decor:
					if int(dd.get("room", -1)) == int(c.id):
						var at_ := Vector2i(int(dd.get("x", 0)), int(dd.get("y", 0)))
						if QUARTERS_MOVED.has(at_):
							dd.x = QUARTERS_MOVED[at_].x
							dd.y = QUARTERS_MOVED[at_].y
	var top := 0
	for c in h.cells:
		top = maxi(top, int(c.id))
	h.next_id = maxi(int(h.next_id), top + 1)
	if str(h.layout) == "hub":
		for c in h.cells:
			if str(c.key) != "core":
				c["wing"] = str(WING_OF.get(str(c.key), "south"))
		relayout(h)
	return h

## The common room and the firing range are free and every hub base has them.
static func add_free(h: Dictionary, key: String):
	var nid := int(h.next_id)
	for c in h.cells:
		if str(c.key) == key:
			return
		nid = maxi(nid, int(c.id) + 1)
	h.cells.append({"id": nid, "key": key, "wing": str(WING_OF[key]), "x": 0, "y": 0})
	h.next_id = nid + 1

## Where the south wing's bought rooms go, in the order you buy them: two
## stacks below the quarters.
const SOUTH_SLOTS := [Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)]

## The base's shape (h.shape, a base_look.gd look: st() sets it from the
## planet, or set_style() to one you own). Kepler's "yard" is the solid block relayout() packs;
## these move the rooms south of the hangar row, everything else stays:
##   ice    a tower of living rooms going south
##   forge  long terraces either side, the museum below them to the east
##   den    a hook of rooms round a gap
## storage, south: places in the order you buy them; chain: one row of places
## the racks and the south wing's bought rooms share. Each place must touch a
## room every base has, or the place before it in its list. The firing range
## needs its first square under a room, or one west of it (hub_door()). The
## square west of the armoury is the ore crusher's (base_hull.gd).
## The museum is entered from the east, or from above through its middle
## square: its other walls are full, so no room but the range touches them.
## Rooms never move by themselves (Angus). Only with the museum's first
## expansion, whose price has a fee for it, is the base built round the hall
## (h.hall, the _hall shapes): the museum is then the middle of the south side
## and grows both ways at once, with the smaller rooms beside it.
const SHAPES := {
	"ice": {"common": Vector2i(0, 1), "quarters": Vector2i(0, 2), "range": Vector2i(-2, 1), "museum": Vector2i(-3, 2),
		"storage": [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)],
		"south": [Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)]},
	"forge": {"common": Vector2i(0, 1), "quarters": Vector2i(2, 1), "range": Vector2i(4, 1), "museum": Vector2i(2, 2),
		"storage": [Vector2i(-1, 1), Vector2i(-2, 1), Vector2i(-3, 1)],
		"south": [Vector2i(0, 2), Vector2i(-1, 2), Vector2i(-2, 2), Vector2i(-3, 2)]},
	"den": {"common": Vector2i(-3, 1), "quarters": Vector2i(-1, 1), "range": Vector2i(1, 1), "museum": Vector2i(-6, 1),
		"chain": [Vector2i(0, 2), Vector2i(0, 3), Vector2i(-1, 3), Vector2i(-2, 3), Vector2i(-3, 3), Vector2i(-3, 2), Vector2i(1, 2)]},
	"yard_hall": {"common": Vector2i(-2, 1), "quarters": Vector2i(0, 1), "range": Vector2i(2, 1), "museum": Vector2i(-1, 2),
		"chain": [Vector2i(-3, 1), Vector2i(-4, 1), Vector2i(-3, 2), Vector2i(-4, 2), Vector2i(-3, 3), Vector2i(-4, 3), Vector2i(-3, 4)]},
	"ice_hall": {"common": Vector2i(0, 1), "quarters": Vector2i(0, 2), "range": Vector2i(-2, 1), "museum": Vector2i(-1, 3),
		"storage": [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)],
		"south": [Vector2i(2, 2), Vector2i(-1, 2), Vector2i(3, 2), Vector2i(-2, 2)]},
	"forge_hall": {"common": Vector2i(0, 1), "quarters": Vector2i(2, 1), "range": Vector2i(4, 1), "museum": Vector2i(0, 2),
		"chain": [Vector2i(-1, 1), Vector2i(-2, 1), Vector2i(-3, 1), Vector2i(-2, 2), Vector2i(-3, 2), Vector2i(-2, 3), Vector2i(-3, 3)]},
	"den_hall": {"common": Vector2i(-3, 1), "quarters": Vector2i(-1, 1), "range": Vector2i(1, 1), "museum": Vector2i(-2, 2),
		"chain": [Vector2i(-4, 1), Vector2i(-5, 1), Vector2i(-4, 2), Vector2i(-4, 3), Vector2i(-4, 4), Vector2i(-5, 2), Vector2i(-5, 3)]},
}

## Move the rooms relayout() has packed to their places in this shape.
static func reshape(h: Dictionary):
	var shape := str(h.get("shape", "yard"))
	if bool(h.get("hall", false)):
		shape = ("yard" if shape == "" else shape) + "_hall"
	var s: Dictionary = SHAPES.get(shape, {})
	if s.is_empty():
		return
	var used := {"storage": 0, "south": 0, "chain": 0}
	var by_id: Array = (h.cells as Array).filter(func(c): return str(c.key) != "core" and str(c.get("wing", "")) != "north")
	by_id.sort_custom(func(a, b): return int(a.id) < int(b.id))
	for c in by_id:
		var k := str(c.key)
		var p := Vector2i(int(c.x), int(c.y))       # the row by the hub keeps its place
		if k != "storage" and s.has(k):
			p = s[k]
			if k == "museum":                      # it grows as much to either side
				p.x -= (cell_size(c).x - 3) / 2
		elif k == "storage" or str(c.wing) == "south":
			var list := "chain" if s.has("chain") else ("storage" if k == "storage" else "south")
			p = s[list][used[list]] if used[list] < (s[list] as Array).size() else Vector2i(6 + used[list], 0)
			used[list] += 1
		c.x = p.x
		c.y = p.y

## Place a hub base's rooms in one solid block round the hub at (0, 0):
##   north  hangar bays, one per ship, in the order set at the hangar
##          terminal; the cargo bay keeps its place just west of the hub's
##          bay and the row runs on past it when that keeps it balanced
##   west   the armoury; the firing range below the common room
##   east   the workshop, paint and refinery; equipment racks below them
##   south  the quarters and the common room, the rest below (SOUTH_SLOTS)
## Away from Kepler the rooms south of the hangar row then move (SHAPES).
static func relayout(h: Dictionary):
	var by := {"north": [], "west": [], "east": [], "south": []}
	for c in h.cells:
		if str(c.key) == "core":
			c.x = 0
			c.y = 0
		else:
			by[str(c.get("wing", "south"))].append(c)
	# each wing's root room first, then the rest in the order you bought them
	for w in by:
		var root: String = str(WING_ROOT.get(w, ""))
		(by[w] as Array).sort_custom(func(a, b):
			var ra := str(a.key) == root
			var rb := str(b.key) == root
			return ra and not rb or (ra == rb and int(a.id) < int(b.id)))
	for c in by.west:
		c.x = -size_of(str(c.key)).x
		c.y = 2 if str(c.key) == "range" else 0
	var x := 1
	var rack := 2                      # the quarters end at column 1
	for c in by.east:
		if str(c.key) == "storage":
			c.x = rack
			c.y = 1
			rack += 1
		else:
			c.x = x
			c.y = 0
			x += size_of(str(c.key)).x
	var n := 0
	for c in by.south:
		var p := Vector2i(0, 1)
		if str(c.key) == "common":
			p = Vector2i(-2, 1)
		elif str(c.key) == "museum":
			p = Vector2i(-5, 1)
		elif str(c.key) != "quarters":
			p = SOUTH_SLOTS[n] if n < SOUTH_SLOTS.size() else Vector2i(0, 2 + n)
			n += 1
		c.x = p.x
		c.y = p.y
	# the hangar row, left to right in your order. The cargo bay stands
	# between the bays west of it and the ones over the hub and east of it.
	(by.north as Array).sort_custom(func(a, b): return int(a.get("ord", int(a.id))) < int(b.get("ord", int(b.id))))
	var hold_rooms: Array = (by.north as Array).filter(func(c): return str(c.key) == "cargo")
	var row: Array = (by.north as Array).filter(func(c): return str(c.key) != "cargo")
	var hold_w := 0
	for c in hold_rooms:
		hold_w += cell_size(c).x
	var total := 0
	for c in row:
		total += cell_size(c).x
	var split := 0                     # how many bays stand west of the cargo bay
	var best := maxi(total, hold_w)
	var wide := 0
	for i in range(row.size() - 1):
		wide += cell_size(row[i]).x
		var reach := maxi(total - wide, hold_w + wide)
		if reach < best:
			best = reach
			split = i + 1
	var bx := 0
	for c in row.slice(split) as Array:
		c.x = bx
		bx += cell_size(c).x
	bx = 0
	for c in hold_rooms:
		bx -= cell_size(c).x
		c.x = bx
	var west: Array = row.slice(0, split)
	west.reverse()
	for c in west:
		bx -= cell_size(c).x
		c.x = bx
	for c in by.north:
		c.y = -cell_size(c).y
	reshape(h)

## v0.181 can you paint and mod at home? A hub base needs its paint and
## mods bay; an owned station's workshop still does it all.
func can_paint() -> bool:
	if is_hub():
		return not cells_of("paint").is_empty()
	return not cells_of("workshop").is_empty()

# ------------------------------------------------------------- relocation
## v0.183 base revamp stage 7: late in a career you can move the whole base
## to another system's station. It unlocks once you've earned RELOCATE_AT in
## total; the station must lease you a berth (standing Neutral or better
## with whoever holds the system, not wanted there, no siege); it costs
## RELOCATE_FEE + RELOCATE_SHARE of what you've spent on the base +
## RELOCATE_JUMP a jump; and one move per RELOCATE_GAP of galaxy time.
## Everything moves: rooms, ships, guns, stored gear; haulers and your med
## bay follow.
const RELOCATE_AT := 250000.0
const RELOCATE_FEE := 25000.0
const RELOCATE_SHARE := 0.1
const RELOCATE_JUMP := 5000.0
const RELOCATE_GAP := 1800.0

func can_see_relocate() -> bool:
	return is_hub() and site < 0 and float(g.S.get("earned", 0.0)) >= RELOCATE_AT

## What you've put into the base: its rooms and fittings at today's prices.
func base_spend() -> float:
	var out := 0.0
	for c in st().cells:
		var k := str(c.key)
		if k != "core" and str(c.get("wing", "")) != "north" and MODULES.has(k):
			out += worth(c)
	for k in ARM_FIT:
		out += float(arm_count(k) - 1) * float(ARM_FIT[k].cost)
	return out

func base_si() -> int:
	return int(g.db.system_of(g.base.base_wi()))

## What moving the base to system si costs (-1: no way there).
func relocate_fee(si: int) -> float:
	var j: int = g.galaxy.hops(base_si(), si)
	if j < 0:
		return -1.0
	return roundf(RELOCATE_FEE + RELOCATE_SHARE * base_spend() + RELOCATE_JUMP * float(j))

## Why the base can't move to system si ("" when it can).
func relocate_lock(si: int) -> String:
	if not can_see_relocate():
		return "Earn ₢%s in all to unlock" % g.fmt(RELOCATE_AT)
	if si == base_si():
		return "Your base is here"
	var wi: int = g.universe.station_planet(si)
	if wi < 0 or not g.universe.has_station(wi):
		return "No station to lease a berth"
	var f: String = g.galaxy.owner(si)
	if f != "" and g.get("reputation") != null and g.reputation.known(f) and g.reputation.rank(f) < 2:
		return "%s won't lease you a berth" % str(g.factions.def(f).get("name", f.capitalize()))
	if g.get("law") != null and g.law.wanted(si) > 0:
		return "You're wanted there"
	if g.get("conflicts") != null and g.conflicts.at(si).any(func(e): return int(e.si) == si and str(e.kind) in ["siege", "liberation"]):
		return "Under siege"
	var left := RELOCATE_GAP - (now() - float(st().get("moved_t", -RELOCATE_GAP)))
	if left > 0.0:
		return "The movers need %d more minutes" % ceili(left / 60.0)
	var fee := relocate_fee(si)
	if fee < 0.0:
		return "No known route there"
	if float(g.S.credits) < fee:
		return "Not enough credits"
	return ""

func now() -> float:
	return g.conflicts.now() if g.get("conflicts") != null else float(g.S.get("play_time", 0.0))

## Systems you could move to, nearest first: [{si, name, fee, lock}].
func relocate_options() -> Array:
	var out: Array = []
	for si in range(g.db.systems.size()):
		if si == base_si():
			continue
		var wi: int = g.universe.station_planet(si)
		if wi < 0 or not g.universe.has_station(wi) or g.galaxy.hops(base_si(), si) < 0:
			continue
		out.append({"si": si, "name": str(g.db.systems[si].name), "fee": relocate_fee(si), "lock": relocate_lock(si),
			"j": g.galaxy.hops(base_si(), si)})
	out.sort_custom(func(a, b): return int(a.j) < int(b.j) or (int(a.j) == int(b.j) and str(a.name) < str(b.name)))
	return out

## Move the base to system si. Everything comes with it.
func relocate(si: int) -> bool:
	if relocate_lock(si) != "":
		return false
	var fee := relocate_fee(si)
	var wi: int = g.universe.station_planet(si)
	g.S.credits = float(g.S.credits) - fee
	var bs: Dictionary = g.base.st()
	bs.wi = wi
	g.pilot.st().med_wi = wi
	st()["moved_t"] = now()
	g.progress.open_system(si)
	var nm := str(g.db.systems[si].name)
	if g.get("news") != null:
		g.news.report("you", "Your base has moved to %s." % nm, [si], {"mine": true})
	return true

## Is the layout being walked or planned a hub base?
func is_hub() -> bool:
	return str(lay().get("layout", "grid")) == "hub"

## How many of a room a hub base may hold.
static func hub_cap(key: String) -> int:
	return int(HUB_CAP.get(key, 1))

## Turn an old grid base into the hub layout: each module joins its wing,
## the hub's holo table takes over mission ops, and whatever has no place
## (corridors, reactors, life support, extra copies) is refunded in full.
## Decor in a refunded room goes back to storage. Returns the refund.
static func to_hub(h: Dictionary) -> float:
	var keep: Array = []
	var count := {}
	var refund := 0.0
	var gone := {}
	for c in h.cells:
		var k := str(c.key)
		if k == "core":
			keep.append(c)
			continue
		if not WING_OF.has(k) or int(count.get(k, 0)) >= hub_cap(k):
			refund += float(MODULES[k].cost)
			gone[int(c.id)] = true
			continue
		count[k] = int(count.get(k, 0)) + 1
		c["wing"] = str(WING_OF[k])
		keep.append(c)
	var id := int(h.next_id)
	for w in WING_ROOT:
		if not count.has(WING_ROOT[w]):
			keep.append({"id": id, "key": str(WING_ROOT[w]), "wing": w, "x": 0, "y": 0})
			id += 1
	h.cells = keep
	h.next_id = id
	add_free(h, "common")
	add_free(h, "range")
	var deco: Array = []
	for d in h.decor:
		if gone.has(int(d.get("room", -1))):
			(h.items as Array).append({"kind": "decor", "key": str(d.get("key", "")), "name": str(d.get("key", "")).capitalize()})
		else:
			deco.append(d)
	h.decor = deco
	h.layout = "hub"
	h.v = 5
	if str(h.theme) == "steel":
		h.theme = "atelier"
	h.refund = float(h.get("refund", 0.0)) + refund
	relayout(h)
	return refund

var _seen: Array = []         # [frame, home, rooms] st() last checked

func st() -> Dictionary:
	# asked for dozens of times a frame, and checking a base over lays out all
	# its rooms: once a frame, and again when a room comes or goes
	var b: Dictionary = g.base.st()
	if not _seen.is_empty() and not g.smoke and int(_seen[0]) == Engine.get_process_frames() \
			and is_same(b.get("home"), _seen[1]) and (_seen[1].cells as Array).size() == int(_seen[2]) \
			and int(_seen[1].get("shape_wi", -1)) == int(b.get("wi", 0)):
		return _seen[1]
	var h := _checked(b)
	_seen = [Engine.get_process_frames(), h, (h.cells as Array).size()]
	return h

func _checked(b: Dictionary) -> Dictionary:
	var h := ensure(b)
	if str(h.layout) == "grid":
		g.S.credits = float(g.S.credits) + to_hub(h)
	# its shape is settled when it moves in: a new owner of the system
	# doesn't rearrange your rooms
	if int(h.get("shape_wi", -1)) != int(b.get("wi", 0)):
		h["shape_wi"] = int(b.get("wi", 0))
		h["local"] = BaseLook.key_for(g, int(h.shape_wi))
		h["shape"] = str(h.local) if str(h.style) == "" else str(h.style)
		relayout(h)
	elif not h.has("local"):             # a save from before styles were sold
		h["local"] = str(h.shape)
	return h

## Starter layouts for a station you own, by its speciality: the hub, a
## hangar, and the rooms that suit it.
const STATION_STARTER := {
	"": [["core", 0, 0], ["hangar_m", 1, 0], ["storage", -1, 0], ["quarters", 0, 1]],
	"fortress": [["core", 0, 0], ["hangar_m", 1, 0], ["armoury", -2, 0], ["range", 0, 1]],
	"mining": [["core", 0, 0], ["hangar_m", 1, 0], ["ore", -2, 0], ["storage", 0, 1]],
	"manufacturing": [["core", 0, 0], ["hangar_m", 1, 0], ["workshop", -2, 0], ["ore", 0, 1]],
	"logistics": [["core", 0, 0], ["hangar_l", 1, 0], ["storage", -1, 0], ["hire", 0, 1]],
	"commercial": [["core", 0, 0], ["hangar_m", 1, 0], ["ops", -1, 0], ["trophy", 0, 1]],
	"research": [["core", 0, 0], ["hangar_m", 1, 0], ["ops", -1, 0], ["hydro", 0, 1]],
	"balanced": [["core", 0, 0], ["hangar_m", 1, 0], ["hydro", -1, 0], ["quarters", 0, 1]],
	"freeport": [["core", 0, 0], ["hangar_m", 1, 0], ["hire", -1, 0], ["quarters", 0, 1]],
}
const STATION_THEME := {"fortress": "midnight", "mining": "ember", "manufacturing": "ember", "research": "glacier", "balanced": "verdant", "freeport": "ember"}

## The layout being walked or planned: the home base, or the station you own
## at `site` ({cells, next_id, theme, decor}).
func lay() -> Dictionary:
	if site < 0 or g.get("colonies") == null or site >= g.S.worlds.size() or g.colonies.stage(site) < 1:
		return st()
	return station_layout(site)

func station_layout(wi: int) -> Dictionary:
	var c: Dictionary = g.colonies.colony(wi)
	var t: String = str(c.get("template", ""))
	if not c.has("home") or not c.home is Dictionary or not (c.home as Dictionary).has("cells"):
		var cells: Array = []
		var id := 1
		for s in STATION_STARTER.get(t, STATION_STARTER[""]):
			cells.append({"id": id, "key": str(s[0]), "x": int(s[1]), "y": int(s[2])})
			id += 1
		var th: String = str(STATION_THEME.get(t, "steel"))
		c["home"] = {"cells": cells, "next_id": id, "theme": th if THEMES.has(th) else "steel", "decor": []}
	return c.home

## Pick which layout the scene and planner use (wi -1 or your home base:
## the home base itself).
func use_site(wi: int):
	site = wi if wi >= 0 and wi != g.base.base_wi() and g.get("colonies") != null and g.colonies.stage(wi) >= 1 else -1

## The home base's own modules (storage caps and the garden live there).
func _base_cells_of(key: String) -> Array:
	return st().cells.filter(func(c): return str(c.key) == key)

# ---------------------------------------------------------------- modules

static func size_of(key: String) -> Vector2i:
	var s: Array = MODULES.get(key, MODULES.corridor).size
	return Vector2i(int(s[0]), int(s[1]))

## v0.179 a gallery bay stands its ship nose-north at true scale, as the
## station hangars do (ship_layout.gd hull_k), so it is deep: cells
## [wide, deep] by class. Fits every hull of the class but the Worldbreaker,
## which is drawn smaller to fit an XL bay.
const GALLERY_SIZE := {"hangar_s": [1, 2], "hangar_m": [2, 4], "hangar_l": [3, 6], "hangar_xl": [5, 9]}

## The museum with each of its expansions (careers/museum.gd STEPS; how many it
## has is `step` on its cell).
const MUSEUM_SIZE := [Vector2i(3, 3), Vector2i(5, 3), Vector2i(5, 5), Vector2i(5, 5)]

## A cell's size in grid squares: a gallery bay's own, else its module's.
static func cell_size(c: Dictionary) -> Vector2i:
	var key := str(c.get("key", ""))
	if key == "museum":
		return MUSEUM_SIZE[int(c.get("step", 0))]
	if str(c.get("wing", "")) == "north" and c.has("hull") and GALLERY_SIZE.has(key):
		var s: Array = GALLERY_SIZE[key]
		return Vector2i(int(s[0]), int(s[1]))
	if HUB_SIZE.has(key) and str(c.get("wing", "")) != "":
		return Vector2i(int(HUB_SIZE[key][0]), int(HUB_SIZE[key][1]))
	return size_of(key)

func cells() -> Array:
	if site < 0:
		sync_bays()
	return lay().cells

func cell(id: int) -> Dictionary:
	for c in cells():
		if int(c.id) == id:
			return c
	return {}

func cells_of(key: String) -> Array:
	var out: Array = []
	for c in cells():
		if str(c.key) == key:
			out.append(c)
	return out

func has_module(key: String) -> bool:
	return not cells_of(key).is_empty()

## Grid squares a module covers.
static func covers(key: String, x: int, y: int) -> Array:
	var out: Array = []
	var s := size_of(key)
	for yy in range(s.y):
		for xx in range(s.x):
			out.append(Vector2i(x + xx, y + yy))
	return out

## Grid square -> cell id.
func occupancy(skip := -1) -> Dictionary:
	var occ := {}
	for c in cells():
		if int(c.id) == skip:
			continue
		var cs := cell_size(c)
		for yy in range(cs.y):
			for xx in range(cs.x):
				occ[Vector2i(int(c.x) + xx, int(c.y) + yy)] = int(c.id)
	return occ

## Grid squares covered by every module (for the scene's bounds).
func bounds() -> Rect2i:
	var r := Rect2i()
	var first := true
	for c in cells():
		var s := cell_size(c)
		var cr := Rect2i(int(c.x), int(c.y), s.x, s.y)
		r = cr if first else r.merge(cr)
		first = false
	return r

## Supplied and drawn power and life support: {power: Vector2(cap, use), life: ...}.
func utilities(extra := "", without := -1) -> Dictionary:
	var pc := 0
	var pu := 0
	var lc := 0
	var lu := 0
	var keys: Array = []
	for c in cells():
		if int(c.id) != without:
			keys.append(str(c.key))
	if extra != "":
		keys.append(extra)
	for k in keys:
		var m: Dictionary = MODULES[k]
		var p := int(m.power)
		var l := int(m.life)
		if p > 0:
			pc += p
		else:
			pu -= p
		if l > 0:
			lc += l
		else:
			lu -= l
	return {"power": Vector2i(pc, pu), "life": Vector2i(lc, lu)}

func utilities_ok(u: Dictionary) -> bool:
	if is_hub():
		return true                     # a hub base has no power or life support to balance
	return (u.power as Vector2i).y <= (u.power as Vector2i).x and (u.life as Vector2i).y <= (u.life as Vector2i).x

## Why a module can't go at grid square (x, y) ("" when it can).
func place_lock(key: String, x: int, y: int) -> String:
	if not MODULES.has(key):
		return "Unknown module"
	if is_hub():
		return buy_lock(key)
	var m: Dictionary = MODULES[key]
	if m.get("hub", false):
		return "Only in your home base"
	if m.get("unique", false) and has_module(key):
		return "You already have one"
	var occ := occupancy()
	var touches := false
	for q in covers(key, x, y):
		if q.x < GRID_MIN.x or q.y < GRID_MIN.y or q.x > GRID_MAX.x or q.y > GRID_MAX.y:
			return "Outside the base's plot"
		if occ.has(q):
			return "That space is taken"
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if occ.has(q + d):
				touches = true
	if not touches:
		return "Must join the base (build a corridor)"
	var u := utilities(key)
	if (u.power as Vector2i).y > (u.power as Vector2i).x:
		return "Not enough power: build a reactor"
	if (u.life as Vector2i).y > (u.life as Vector2i).x:
		return "Not enough life support: build life support or hydroponics"
	if float(g.S.credits) < float(m.cost):
		return "Not enough credits"
	return ""

## Buy and place a module. Returns its cell id (or -1).
func place(key: String, x: int, y: int) -> int:
	if is_hub():
		return buy(key)
	if place_lock(key, x, y) != "":
		return -1
	var h := lay()
	g.S.credits = float(g.S.credits) - float(MODULES[key].cost)
	var id := int(h.next_id)
	h.next_id = id + 1
	h.cells.append({"id": id, "key": key, "x": x, "y": y})
	return id

## Why a hub base can't buy a room ("" when it can).
func buy_lock(key: String) -> String:
	if not MODULES.has(key):
		return "Unknown module"
	if not WING_OF.has(key):
		return "The hub has this built in" if key == "ops" or key == "core" else "Not part of a hub base"
	if str(WING_OF[key]) == "north":
		return "Each ship you buy gets its own bay"
	var cap := hub_cap(key)
	if cells_of(key).size() >= cap:
		return "You already have one" if cap == 1 else "The wing holds %d" % cap
	if float(g.S.credits) < cost_of(key):
		return "Not enough credits"
	return ""

## What a room is called here: a hub base has its own names for some.
func name_of(key: String) -> String:
	if is_hub() and HUB_NAME.has(key):
		return str(HUB_NAME[key])
	return str(MODULES[key].name)

## What a room costs here: a hub base has its own prices for some.
func cost_of(key: String) -> float:
	if is_hub() and HUB_PRICE.has(key):
		return float(HUB_PRICE[key])
	return float(MODULES[key].cost)

## Buy a room for a hub base: it joins the far end of its wing. Returns
## its cell id (or -1).
func buy(key: String) -> int:
	if buy_lock(key) != "":
		return -1
	var h := lay()
	g.S.credits = float(g.S.credits) - cost_of(key)
	var id := int(h.next_id)
	h.next_id = id + 1
	h.cells.append({"id": id, "key": key, "wing": str(WING_OF[key]), "x": 0, "y": 0})
	relayout(h)
	return id

## The museum's next expansion, already paid for (careers/museum.gd grow()).
## The first has the base built round it. Decor on its floor keeps its corner,
## or its place along the south wall.
func grow_museum():
	var c: Dictionary = cells_of("museum")[0]
	var was := decor_spots(int(c.id))
	c.step = int(c.get("step", 0)) + 1
	lay().hall = true
	relayout(lay())
	var now := decor_spots(int(c.id))
	for d in decor_in(int(c.id)):
		var i := was.find(Vector2i(int(d.x), int(d.y)))
		if i >= 0:
			d.x = now[i].x
			d.y = now[i].y

## What a room of yours cost, expansions and all.
func worth(c: Dictionary) -> float:
	var out := cost_of(str(c.key))
	for i in range(int(c.get("step", 0))):
		out += float(g.museum.STEPS[i].cost)
	return out

## A hub base's rooms in one wing, in their order out from the hub.
func wing_cells(w: String) -> Array:
	var out: Array = cells().filter(func(c): return str(c.get("wing", "")) == w)
	match w:
		"west":
			out.sort_custom(func(a, b): return int(a.x) > int(b.x))
		"east":
			out.sort_custom(func(a, b): return int(a.x) < int(b.x))
		"south":
			out.sort_custom(func(a, b): return int(a.y) < int(b.y))
		_:
			out.sort_custom(func(a, b): return int(a.x) < int(b.x))
	if w != "north":                  # by row, out from the hub
		out.sort_custom(func(a, b): return absi(int(a.y)) < absi(int(b.y)) or (int(a.y) == int(b.y) and absi(int(a.x)) < absi(int(b.x))))
	return out

## Every free square where a module fits (for the planner).
func free_spots(key: String) -> Array:
	var out: Array = []
	if is_hub():
		var cr0 := float(g.S.credits)
		g.S.credits = 1e15
		if buy_lock(key) == "":
			out.append(Vector2i.ZERO)       # a hub base picks the spot itself
		g.S.credits = cr0
		return out
	var cr := float(g.S.credits)
	g.S.credits = 1e15                 # ask about space and utilities only
	for y in range(GRID_MIN.y, GRID_MAX.y + 1):
		for x in range(GRID_MIN.x, GRID_MAX.x + 1):
			if place_lock(key, x, y) == "":
				out.append(Vector2i(x, y))
	g.S.credits = cr
	return out

## Why a module can't be sold ("" when it can): not the hub, nothing left
## cut off, and the utilities must still hold.
func remove_lock(id: int) -> String:
	var c := cell(id)
	if c.is_empty():
		return "No such module"
	if str(c.key) == "core":
		return "The command hub stays"
	if is_hub():
		var w := str(c.get("wing", ""))
		if WING_ROOT.get(w, "") == str(c.key) and cells_of(str(c.key)).size() <= 1:
			return "The wing's first room stays"
		if str(c.key) == "cargo":
			return "The cargo bay stays"
		if str(c.key) in ["common", "range"]:
			return "The %s stays" % str(MODULES[str(c.key)].name).to_lower()
		if w == "north":
			return "Bays come and go with your ships: hide one at the hangar terminal"
		return ""
	if not utilities_ok(utilities("", id)):
		return "Other modules need its power or life support"
	# everything else must still connect to the hub
	var occ := occupancy(id)
	var hub: Dictionary = cells_of("core")[0]
	var start := Vector2i(int(hub.x), int(hub.y))
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = q + d
			if occ.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	for q in occ:
		if not seen.has(q):
			return "That would cut off other modules"
	return ""

func remove(id: int) -> bool:
	if remove_lock(id) != "":
		return false
	var c := cell(id)
	g.S.credits = float(g.S.credits) + worth(c) * SELL_BACK
	cells().erase(c)
	if is_hub():
		relayout(lay())
	var keep: Array = []
	for dd in lay().decor:
		if int(dd.get("room", -1)) != id:
			keep.append(dd)
	lay().decor = keep
	return true

## Doors between modules that share an edge: [{a, b, q (grid square of a),
## d (direction from a to b)}], one per neighbouring pair. In a hub base two
## rooms of different wings share one doorway however long their wall is.
func links() -> Array:
	var out: Array = []
	var occ := occupancy()
	var done := {}
	var single := {}                   # pair -> its one doorway
	var by_id := {}
	if is_hub():
		for c in cells():
			by_id[int(c.id)] = c
	for q in occ:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: Vector2i = q + d
			if occ.has(n) and int(occ[n]) != int(occ[q]):
				if not by_id.is_empty() and not hub_door(by_id[int(occ[q])], by_id[int(occ[n])], q, d):
					continue
				var pair := "%d-%d" % [mini(occ[q], occ[n]), maxi(occ[q], occ[n])]
				if not by_id.is_empty() and one_door(by_id[int(occ[q])], by_id[int(occ[n])], d):
					var l := {"a": int(occ[q]), "b": int(occ[n]), "q": q, "d": d}
					if not single.has(pair):
						single[pair] = l
						out.append(l)
					elif door_first(by_id[l.a], by_id[l.b], q, single[pair].q):
						single[pair].q = q
					continue
				if done.has(pair + str(q)):
					continue
				done[pair + str(q)] = true
				out.append({"a": int(occ[q]), "b": int(occ[n]), "q": q, "d": d})
	return out

## Is there a way through between two neighbouring rooms of a hub base, at
## grid square q of room a in direction d? Always, but for the firing range:
## you come in behind the firing line, never through the wall the targets
## stand against.
static func hub_door(a: Dictionary, b: Dictionary, q: Vector2i, d: Vector2i) -> bool:
	var ka := str(a.key)
	var kb := str(b.key)
	if ka == "range":
		return false                         # its far wall, behind the targets
	if kb == "museum":                       # shelves and trophies all along its walls, but for the middle of the north one
		return d.y == 1 and q.x == int(b.x) + cell_size(b).x / 2
	if ka == "museum":
		return d.x == 1
	if kb == "range":
		return d.x == 1 or q.x == int(b.x)   # behind the firing line
	return true

## Rooms that meet at a doorway, not along the whole wall: those of two wings,
## the workshops over the racks, and a room over the museum.
static func one_door(a: Dictionary, b: Dictionary, d: Vector2i) -> bool:
	if str(a.key) == "core" or str(b.key) == "core":
		return false
	return str(a.get("wing", "")) != str(b.get("wing", "")) or (d.y == 1 and (str(a.get("wing", "")) == "east" or str(b.key) == "museum"))

## Is grid square q a better place for the doorway than `was`? The armoury's
## doors are at its east end, by the hub, and the way down into the museum is
## between its ships and its flags; anywhere else the first square does.
static func door_first(a: Dictionary, b: Dictionary, q: Vector2i, was: Vector2i) -> bool:
	if str(b.key) == "museum":
		return q.x == int(b.x) + cell_size(b).x / 2
	return (str(a.key) == "armoury" or str(b.key) == "armoury") and q.x > was.x

# ----------------------------------------------------------------- themes

func theme() -> Dictionary:
	return THEMES.get(str(lay().theme), THEMES.steel)

func set_theme(key: String) -> bool:
	if not THEMES.has(key) or key == str(lay().theme):
		return false
	if float(g.S.credits) < THEME_PRICE:
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - THEME_PRICE
	lay().theme = key
	return true

func owns_style(key: String) -> bool:
	return key == "yard" or key == str(st().local) or (st().styles as Array).has(key)

## Put the home base in a style, buying it first when it isn't yours yet.
func set_style(key: String) -> bool:
	var h := st()
	if not STYLES.has(key) or key == str(h.shape):
		return false
	if not owns_style(key):
		if float(g.S.credits) < STYLE_PRICE:
			g.notify("Not enough credits", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - STYLE_PRICE
		(h.styles as Array).append(key)
	h.style = "" if key == str(h.local) else key
	h.shape = key
	relayout(h)
	return true

# ----------------------------------------------------------- hangar bays

## A hull's bay class ("S", "M", "L", "XL"). Uses the hangar's own mapping
## when hangar.gd has a static hangar_size_for(), else the hull's class.
func bay_class_for(hi: int) -> String:
	if _hangar_fn == "":
		_hangar_fn = "-"
		var sc = load("res://src/stations/hangar.gd")
		if sc is GDScript:
			for m in (sc as GDScript).get_script_method_list():
				if str(m.name) == "hangar_size_for" and (int(m.flags) & METHOD_FLAG_STATIC) != 0:
					_hangar_fn = "hangar_size_for"
					_hangar_script = sc
	if _hangar_fn != "-" and _hangar_script != null:
		var v = _hangar_script.call(_hangar_fn, hi)
		if v is String and BAY_RANK.has(str(v)):
			return "XL" if str(v) == "X" else str(v)
	var cls := str(g.db.hull(hi).get("cls", "S"))
	if cls == "X":
		return "XL"
	return cls if BAY_RANK.has(cls) else "S"

# ---------------------------------------------- v0.177 the hangar gallery

## Bay fees: building a bay for a ship you buy (shown at the dealer).
const BAY_FEE := {"S": 5000.0, "M": 12000.0, "L": 35000.0, "XL": 80000.0}
const BAY_FEE_X := 150000.0             # the Worldbreaker's berth
const BAY_KEY := {"S": "hangar_s", "M": "hangar_m", "L": "hangar_l", "XL": "hangar_xl"}
var _bay_sig := ""

## What building a bay for hull hi costs (a hub base; else nothing).
func bay_fee(hi: int) -> float:
	if not str(st().layout) == "hub" or (g.S.hull_owned as Array).has(hi) or g.harbour.would_moor(hi):
		return 0.0
	if str(g.db.hull(hi).get("cls", "S")) == "X":
		return BAY_FEE_X
	return float(BAY_FEE.get(bay_class_for(hi), 5000.0))

## The hangar's own record: {order: [hull], hidden: [hull], new: [hull]}.
func hangar() -> Dictionary:
	var h := st()
	if not h.get("hangar") is Dictionary:
		h["hangar"] = {}
	var hg: Dictionary = h.hangar
	for k in ["order", "hidden", "new"]:
		if not hg.get(k) is Array:
			hg[k] = []
	return hg

## Ships shown in the gallery, left to right: every hull you own that you
## haven't hidden and that isn't moored outside (harbour.gd), in your order
## (new ones join the end). A moored one you fly has a bay meanwhile.
func gallery() -> Array:
	g.harbour.sync()
	var hg := hangar()
	var owned: Array = g.S.hull_owned
	var out: Array = []
	for hi in hg.order:
		if owned.has(int(hi)) and not out.has(int(hi)) and not (hg.hidden as Array).has(int(hi)):
			out.append(int(hi))
	for hi in owned:
		if not out.has(int(hi)) and not (hg.hidden as Array).has(int(hi)):
			out.append(int(hi))
	return out.filter(func(hi): return hi == int(g.S.hull_id) or not g.harbour.moored(hi))

## Keep the north wing in step with your ships: a bay per ship shown, in
## gallery order; old bought bay modules are refunded in full the first
## time. A hangar with no ship shown keeps one empty small bay.
func sync_bays():
	var h := st()
	if str(h.layout) != "hub":
		return
	g.harbour.sync()
	var hg := hangar()
	var sig := "%s|%s|%s|%s|%d" % [str(g.S.hull_owned), str(hg.order), str(hg.hidden), str(g.harbour.st().berths), _guest()]
	if sig == _bay_sig and h.cells.any(func(c): return str(c.get("wing", "")) == "north"):
		return
	_bay_sig = sig
	var shown := gallery()
	# the order remembers everything you own, shown or hidden
	var ordr: Array = []
	var first: bool = (hg.order as Array).is_empty()    # a new or converted base: nothing to build
	for hi in hg.order:
		if (g.S.hull_owned as Array).has(int(hi)) and not ordr.has(int(hi)):
			ordr.append(int(hi))
	for hi in g.S.hull_owned:
		if not ordr.has(int(hi)):
			ordr.append(int(hi))
			if not first:
				(hg.new as Array).append(int(hi))   # a bay to build: the scene shows the crew at it
	hg.order = ordr
	var keep: Array = []
	var refund := 0.0
	var old_ids := {}
	var has_cargo := false
	for c in h.cells:
		if str(c.get("wing", "")) != "north" or str(c.key) == "cargo":
			keep.append(c)
			has_cargo = has_cargo or str(c.key) == "cargo"
		elif c.has("hull"):
			old_ids[int(c.hull)] = int(c.id)
		else:
			refund += float(MODULES[str(c.key)].cost)
	var n := 0
	for hi in shown:
		var cls := bay_class_for(int(hi))
		var id: int = int(old_ids.get(int(hi), -1))
		if id < 0:
			id = int(h.next_id)
			h.next_id = id + 1
		keep.append({"id": id, "key": str(BAY_KEY.get(cls, "hangar_s")), "wing": "north", "hull": int(hi), "ord": n, "x": 0, "y": 0})
		n += 1
	if shown.is_empty():
		var id2: int = int(old_ids.get(-1, h.next_id))
		if id2 == int(h.next_id):
			h.next_id = id2 + 1
		keep.append({"id": id2, "key": "hangar_s", "wing": "north", "hull": -1, "ord": 0, "x": 0, "y": 0})
	if not has_cargo:
		# v0.190 every hub base has a cargo bay by the hangar (free)
		keep.append({"id": int(h.next_id), "key": "cargo", "wing": "north", "x": 0, "y": 0})
		h.next_id = int(h.next_id) + 1
	h.cells = keep
	if refund > 0.0:
		g.S.credits = float(g.S.credits) + refund
		h.refund = float(h.get("refund", 0.0)) + refund
	relayout(h)

## The moored ship you fly, which has a bay for now (-1: none).
func _guest() -> int:
	return int(g.S.hull_id) if g.harbour.moored(int(g.S.hull_id)) else -1

## Hangar terminal: move a ship one bay left (-1) or right (+1).
func move_ship(hi: int, d: int) -> bool:
	var shown := gallery()
	var i := shown.find(hi)
	var j := i + d
	if i < 0 or j < 0 or j >= shown.size():
		return false
	var hg := hangar()
	var a: int = (hg.order as Array).find(hi)
	var b: int = (hg.order as Array).find(int(shown[j]))
	hg.order[a] = int(shown[j])
	hg.order[b] = hi
	sync_bays()
	return true

## Why a ship can't be hidden ("" when it can): not the one you fly.
func hide_lock(hi: int) -> String:
	if not (g.S.hull_owned as Array).has(hi):
		return "Not yours"
	if hi == int(g.S.hull_id):
		return "You fly this one"
	return ""

## Hide a ship: its bay lowers it into the vault and the row closes up.
func hide_ship(hi: int) -> bool:
	if hide_lock(hi) != "":
		return false
	var hg := hangar()
	if not (hg.hidden as Array).has(hi):
		(hg.hidden as Array).append(hi)
	sync_bays()
	return true

func show_ship(hi: int) -> bool:
	var hg := hangar()
	if not (hg.hidden as Array).has(hi):
		return false
	(hg.hidden as Array).erase(hi)
	sync_bays()
	return true

func hidden_ships() -> Array:
	return (hangar().hidden as Array).filter(func(hi): return (g.S.hull_owned as Array).has(int(hi)))

## Bays just built (the scene plays the build once, then clears them).
func take_new() -> Array:
	var hg := hangar()
	var out: Array = (hg.new as Array).duplicate()
	hg.new = []
	return out

## Owned hulls berthed in your bays: {cell id: hull index}. Biggest hulls
## take the bays first; a hull goes in the smallest bay it fits.
func berths() -> Dictionary:
	var out := {}
	if is_hub():
		for c in cells():
			if int(c.get("hull", -1)) >= 0:
				out[int(c.id)] = int(c.hull)
		return out
	var bays: Array = []
	for c in cells():
		var m: Dictionary = MODULES[str(c.key)]
		if m.has("bay"):
			bays.append(c)
	bays.sort_custom(func(a, b): return int(BAY_RANK[MODULES[str(a.key)].bay]) < int(BAY_RANK[MODULES[str(b.key)].bay]))
	var hulls: Array = (g.S.hull_owned as Array).duplicate()
	hulls.sort_custom(func(a, b): return int(BAY_RANK[bay_class_for(int(a))]) > int(BAY_RANK[bay_class_for(int(b))]))
	var used := {}
	for hi in hulls:
		var need := int(BAY_RANK[bay_class_for(int(hi))])
		for c in bays:
			if used.has(int(c.id)):
				continue
			if int(BAY_RANK[MODULES[str(c.key)].bay]) >= need:
				used[int(c.id)] = true
				out[int(c.id)] = int(hi)
				break
	return out

## The bay (cell id) a hull is berthed in, or -1 when it has none.
func bay_of(hi: int) -> int:
	var b := berths()
	for id in b:
		if int(b[id]) == hi:
			return int(id)
	return -1

## Hulls you own with no bay to berth in.
func unberthed() -> Array:
	var b := berths()
	var out: Array = []
	for hi in g.S.hull_owned:
		if not b.values().has(int(hi)) and not g.harbour.moored(int(hi)):
			out.append(int(hi))
	return out

# ---------------------------------------------------------------- armoury

func gun_cap() -> int:
	if str(st().get("layout", "grid")) == "hub":
		return arm_count("wall") * WALL_BAYS
	return _base_cells_of("armoury").size() * GUNS_PER_ARMOURY

## v0.180 how many gun walls or suit pods the hub's armoury has (1 to 4).
func arm_count(k: String) -> int:
	var a = st().get("arm", {})
	return clampi(int(a.get(k, 1)) if a is Dictionary else 1, 1, int(ARM_FIT[k].max))

## Why the armoury can't take another gun wall or suit pod ("" when it can).
func fit_lock(k: String) -> String:
	if not ARM_FIT.has(k):
		return "Unknown fitting"
	if str(st().get("layout", "grid")) != "hub":
		return "Only in a hub base"
	if arm_count(k) >= int(ARM_FIT[k].max):
		return "The armoury holds %d" % int(ARM_FIT[k].max)
	if float(g.S.credits) < float(ARM_FIT[k].cost):
		return "Not enough credits"
	return ""

## Fit another gun wall or suit pod in the armoury.
func buy_fit(k: String) -> bool:
	if fit_lock(k) != "":
		return false
	g.S.credits = float(g.S.credits) - float(ARM_FIT[k].cost)
	var a: Dictionary = st().arm
	a[k] = arm_count(k) + 1
	return true

func item_cap() -> int:
	var racks := HUB_RACKS if str(st().layout) == "hub" else 0
	return racks + _base_cells_of("storage").size() * ITEMS_PER_STORAGE

func guns() -> Array:
	return st().guns

## Hang a carried gun in the base armoury (the last gun stays on you).
func gun_to_base(i: int) -> bool:
	var gs: Array = g.personal.st().guns
	if i < 0 or i >= gs.size() or gs.size() <= 1 or guns().size() >= gun_cap():
		return false
	guns().append(gs[i])
	gs.remove_at(i)
	var ps: Dictionary = g.personal.st()
	ps.gun = clampi(int(ps.gun) if int(ps.gun) < i else int(ps.gun) - 1, 0, gs.size() - 1)
	return true

func gun_from_base(i: int) -> bool:
	if i < 0 or i >= guns().size() or not g.loadout.can_carry(str(guns()[i].get("key", "pistol"))):
		return false
	g.loadout.give_gun(guns()[i], false)
	guns().remove_at(i)
	return true

## What the armoury shows: guns on the walls, armour and helmets you own
## but aren't wearing on the stands.
func armoury_display() -> Dictionary:
	var out := {"guns": [], "armour": [], "helmets": []}
	for gd in guns():
		out.guns.append(str(gd.get("key", "pistol")) + GunMods.tag(gd))
	if g.get("gear") != null:
		out.armour = g.gear.stored_armour() + g.gear.stored_clothes()
		out.helmets = g.gear.stored_helmets()
	return out

# ---------------------------------------------------------------- storage

func items() -> Array:
	return st().items

## Ship equipment waiting in storage: owned modules you aren't flying with.
func stored_equipment() -> Array:
	var out: Array = []
	for slot in g.S.owned:
		if not g.S.equipment.has(slot):
			continue
		for i in g.S.owned[slot]:
			if int(i) != int(g.S.equipment[slot]):
				out.append({"slot": str(slot), "i": int(i), "name": str(g.db.eq(str(slot), int(i)).name)})
	return out

func step(dt: float):
	var h := st()
	# the gardens grow food packs
	var gardens := _base_cells_of("hydro").size()
	if gardens > 0 and int(h.pantry) < HYDRO_MAX * gardens:
		h.hydro = float(h.hydro) + dt * gardens
		while float(h.hydro) >= HYDRO_GROW and int(h.pantry) < HYDRO_MAX * gardens:
			h.hydro = float(h.hydro) - HYDRO_GROW
			h.pantry = int(h.pantry) + 1

# ------------------------------------------------------------ room actions

## Pick the garden's food packs: into your pouch, then the ship's fridge.
func harvest() -> int:
	var h := st()
	var n := 0
	while int(h.pantry) > 0:
		var gs: Dictionary = g.gear.st()
		var room_p: bool = g.gear.count(gs.pouch) < int(g.gear.POUCH_MAX)
		var room_f: bool = g.gear.count(gs.fridge) < int(g.gear.capacity().get("food", 0))
		if not room_p and not room_f:
			break
		g.gear._add(gs.pouch if room_p else gs.fridge, "greens", 1)
		h.pantry = int(h.pantry) - 1
		n += 1
	return n

## Station repairs at a discount in your own workshop.
func repair_cost() -> float:
	return roundf(float(g.pilot.repair_cost()) * REPAIR_DISCOUNT)

func repair() -> bool:
	var c := repair_cost()
	if c <= 0.0 or float(g.S.credits) < c:
		return false
	g.S.credits = float(g.S.credits) - c
	for k in g.pilot.SUBSYSTEMS:
		g.pilot.st().sub[k] = 1.0
	if g.get("damage") != null:
		g.logbook.mended(g.damage.scar(), g.damage.open_wounds().size())
		g.damage.repaired()
	return true

## Rest in your bunk: heals on-foot injuries and makes the base your med bay.
func rest():
	if g.get("roles") != null:
		g.roles.set_injury(0.0)
	g.pilot.st().med_wi = site if site >= 0 else g.base.base_wi()

## Trophies for the trophy room: [{name, desc, tier}] (tier 0..3 picks the
## stand: plaque, bronze, silver, gold).
func trophies() -> Array:
	var out: Array = []
	for a in g.db.data.get("ACHIEVEMENTS", []):
		if g.S.achievements.get(str(a.key), false):
			out.append({"name": str(a.name), "desc": str(a.get("desc", "")), "tier": 0, "kind": "achievement"})
	if g.get("giants") != null:
		for h in g.giants.heads():
			out.push_front({"name": str(h.name), "desc": g.giants.about(h), "tier": 3, "kind": "giant", "model": str(g.giants.row(h).get("trophy", "vx_gb_worm_jaw"))})
	var kills := int(g.pilot.st().get("kills", 0))
	for m in [[10, 1], [50, 2], [200, 3]]:
		if kills >= int(m[0]):
			out.append({"name": "%d kills" % int(m[0]), "desc": "Ships destroyed in combat", "tier": int(m[1]), "kind": "kills"})
	var done := 0
	var hidden := 0
	if g.get("ground") != null:
		done = int(g.ground.st().get("done", 0))
		hidden = int(g.ground.st().get("done_illegal", 0))
	for m in [[1, 1], [10, 2], [25, 3]]:
		if done >= int(m[0]):
			out.append({"name": "%d contract%s" % [int(m[0]), "" if int(m[0]) == 1 else "s"], "desc": "On-foot contracts finished", "tier": int(m[1]), "kind": "contracts"})
	if hidden >= 1:
		out.append({"name": "Back-room job", "desc": "A job for hidden sources", "tier": 2, "kind": "contracts"})
	return out

# ------------------------------------------------------------------ decor

## Free floor tiles a room keeps for decor, in room-local tiles from the
## room's north-west floor tile. The scene never puts its own props there.
func decor_spots(id: int) -> Array:
	var c := cell(id)
	if c.is_empty() or str(c.key) == "corridor":
		return []
	if str(c.key) == "core" and is_hub():
		return HUB_DECOR.duplicate()       # inside the round floor, by the seats
	if str(c.key) == "quarters" and is_hub():
		return HUB_QUARTERS_DECOR.duplicate()   # clear of the kitchen, bed and lounge
	var r := room_rect_tiles(c)
	var w := r.size.x
	var h := r.size.y
	var out: Array = [Vector2i(0, 1), Vector2i(w - 1, 1), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]
	if str(c.key) == "museum":
		out = out.slice(2)                 # shelves of ships fill its north corners
	# multi-cell rooms: the floor where two cells meet, along the south wall
	for k in range(1, cell_size(c).x):
		out.append(Vector2i(k * CW - 1, h - 1))
	return out

const HUB_DECOR := [Vector2i(1, 3), Vector2i(8, 3), Vector2i(1, 5), Vector2i(8, 5)]
const HUB_QUARTERS_DECOR := [Vector2i(10, 1), Vector2i(7, 3), Vector2i(12, 7), Vector2i(9, 7), Vector2i(21, 7), Vector2i(16, 7)]
const QUARTERS_MOVED := {Vector2i(0, 4): Vector2i(10, 1), Vector2i(0, 7): Vector2i(12, 7)}   # before v0.278

## A module's walkable floor in base tiles (inside its cells, 1-tile walls).
static func room_rect_tiles(c: Dictionary) -> Rect2i:
	var s := cell_size(c)
	return Rect2i(int(c.x) * CW + 1, int(c.y) * CH + 1, s.x * CW - 2, s.y * CH - 2)

func decor_in(id: int) -> Array:
	var out: Array = []
	for d in lay().decor:
		if int(d.get("room", -1)) == id:
			out.append(d)
	return out

## Put a decor item (its sprite key) on one of a room's free spots.
func place_decor(id: int, spot: Vector2i, key: String) -> bool:
	if not decor_spots(id).has(spot):
		return false
	for d in decor_in(id):
		if Vector2i(int(d.x), int(d.y)) == spot:
			return false
	lay().decor.append({"room": id, "x": spot.x, "y": spot.y, "key": key})
	return true

func remove_decor(id: int, spot: Vector2i) -> bool:
	for d in decor_in(id):
		if Vector2i(int(d.x), int(d.y)) == spot:
			lay().decor.erase(d)
			return true
	return false

# -------------------------------------------------------------------- dev

## Dev (--base-walk): every kind of module built, for renders and checks.
const DEV_LAYOUT := [["core", 0, 0], ["hangar_l", -4, -2], ["hangar_xl", -2, -2], ["hangar_s", 1, -2], ["reactor", 2, -2],
	["reactor", 3, -2], ["workshop", 1, -1], ["lifesup", 3, -1], ["hydro", -4, 0], ["armoury", -3, 0], ["storage", -1, 0],
	["hangar_m", 1, 0], ["hire", 3, 0], ["range", -4, 1], ["ore", -2, 1], ["quarters", 0, 1], ["ops", 1, 1], ["trophy", 2, 1],
	["corridor", 3, 1]]

const DEV_HUB := ["armoury", "range", "workshop", "paint", "storage", "ore",
	"quarters", "common", "hydro", "trophy", "hire", "obs", "museum"]

func dev_full():
	var h := st()
	var out: Array = []
	var id := 1
	if str(h.layout) == "hub":
		# the hub, every wing room, and one bay of each size
		for k in ["core"] + DEV_HUB:
			out.append({"id": id, "key": k, "wing": str(WING_OF.get(k, "hub")), "x": 0, "y": 0})
			id += 1
		h.cells = out
		h.next_id = id
		h["arm"] = {"wall": 4, "pod": 4}
		relayout(h)
	else:
		for s in DEV_LAYOUT:
			out.append({"id": id, "key": str(s[0]), "x": int(s[1]), "y": int(s[2])})
			id += 1
		h.cells = out
		h.next_id = id
	for k in [3, 4, 14, 16]:
		if k < g.db.data.HULLS.size() and not (g.S.hull_owned as Array).has(k):
			g.S.hull_owned.append(k)
	if h.guns.is_empty():
		for k in ["rifle", "smg", "shotgun", "pistol", "rifle"]:
			h.guns.append({"key": k, "r": 0})
	for sl in ["torso", "helmet"]:
		for k in (["light", "medium", "heavy", "coat"] if sl == "torso" else ["visor", "combat", "dome"]):
			g.personal.grant(sl, k)
	if h.items.is_empty():
		for k in ["Hanging fern", "Lounge chair", "Neon sign", "Holo poster"]:
			h.items.append({"kind": "decor", "key": k.to_snake_case(), "name": k})
	h.pantry = 3
	var args := OS.get_cmdline_user_args()
	var ti := args.find("--bw-theme")
	if ti >= 0 and ti + 1 < args.size() and THEMES.has(args[ti + 1]):
		h.theme = args[ti + 1]
	# a few trophies for the trophy room
	var ach: Array = g.db.data.get("ACHIEVEMENTS", [])
	for i in range(mini(5, ach.size())):
		g.S.achievements[str(ach[i].key)] = true
	g.pilot.st().kills = maxi(int(g.pilot.st().get("kills", 0)), 60)
	if g.get("ground") != null:
		g.ground.st().done = maxi(int(g.ground.st().done), 3)

# ------------------------------------------------------------------- text

func utility_text() -> String:
	if is_hub():
		return "%d rooms" % cells().size()
	var u := utilities()
	return "Power %d/%d  ·  Life support %d/%d" % [(u.power as Vector2i).y, (u.power as Vector2i).x, (u.life as Vector2i).y, (u.life as Vector2i).x]

func career_lines() -> Array:
	return ["Home base", "%d modules  ·  %s" % [cells().size(), utility_text()] if not is_hub() else "%d rooms round the hub" % cells().size(),
		"Armoury %d/%d guns  ·  %d spare ship parts" % [guns().size(), gun_cap(), stored_equipment().size()]]

# --------------------------------------------------------- the firing range

const DRILLS := {"range": ["range", "bandit", "range", "FIRING RANGE", "Your own range"], "loaddock": ["hostage", "wrecker", "dock", "LOADING DOCK", "Practice run"]}

## From the range room into the range itself (stations/training_range.gd), or
## into the loading dock of the opening again (stations/loading_dock.gd). Nothing
## in there costs, hurts or pays; leaving puts you back in the range room.
func enter_range(which := "range") -> bool:
	var n = g.exchange.node
	if g.exchange.busy() or n == null or not "opts" in n or not DRILLS.has(which):
		return false
	var d: Array = DRILLS[which]
	var back: Dictionary = n.opts.duplicate()
	var m := {"id": "drill_" + which, "type": str(d[0]), "foe": str(d[1]), "theme": str(d[2]), "tier": 1, "seed": 7, "illegal": false, "name": str(d[3]).capitalize(), "site": str(d[4]),
		"wi": int(g.S.current), "reward": 0.0}
	g.ground.ensure_mode()
	var path := str(g.scenes.modes[which].scene)
	ResourceLoader.load_threaded_request(path)
	var ready := func() -> bool: return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
	return g.scenes.transition("fade", str(d[3]), func():
		g.exchange.step_out()
		g.scenes._mount(which, {"mission": m, "back": back}), ready, str(d[4]))
