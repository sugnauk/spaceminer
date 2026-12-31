extends RefCounted
## One interact key in flight (v0.58). Reached as g.interact.
##
## Docking, landing, boarding and the other "do the thing here" actions all
## share one key: E on a keyboard, A on a pad, the gold USE button on touch
## (the same key that interacts on foot). Fly into a zone and the HUD names
## what the key will do ("[E] Dock at Kepler Reach Exchange"); nothing
## happens until you press it.
##
## In priority order (the first that applies wins):
##   deep     over the split in a giant's moon: fly in (careers/deep_hunts.gd)
##   dock     an exchange's docking lane or entry beacon, or your base pad
##            (exchange_dock.port_here(): keyed off ports(), not offsets)
##   drop     at a drop-off in empty space: cut the lights, blink back (careers/dead_drop.gd)
##   recover  beside your parked capital ship: land aboard (flagship.gd)
##   board    alongside a disabled cargo ship (boarding.gd)
##   tow      near a disabled ship: hand it to the Shears whole (careers/chop.gd)
##   enlist   at a fleet battle you have not joined: hail a side (fleet_battle.gd)
##   gate     in a jump gate's ring: start the gate sequence (gates.gd)
##   swap     beside a ship moored at your base: change over to it (harbour.gd)
##   land     over a planet's or moon's landing zone (landing.gd): lands at
##            the default site (landing.default_site())
##   haul     loose cargo in drone range: send the loader drones (haul.gd)
##   autopilot a waypoint is set but the autopilot is off: resume it
##   seat     parked or on autopilot: get up and walk the ship (aboard.gd)
##
## current() -> {kind, text, short, pos, held, run}: text is the HUD line,
## short the touch button's word, pos the world point the floating chip
## sits over (null for none), held why pressing won't work yet ("" = it
## will) and run the Callable. use() presses the key.

const C_CHIP := Color("#ffd27a")
const C_HELD := Color("#9fb3c8")

var g
var cache := {}
var cache_t := -1.0

func _init(game):
	g = game

## Nothing to interact with while a scene, a window or a hand-off owns the screen.
func _blocked() -> bool:
	if g.S.is_empty() or g.get("scenes") == null:
		return true
	if g.scenes.in_mode() or g.scenes.busy():
		return true
	if g.exchange != null and (g.exchange.inside() or g.exchange.busy()):
		return true
	if g.get("landing") != null and g.landing.busy():
		return true
	return false

## The best interaction in range now, or {} (cached for the frame).
func current() -> Dictionary:
	if is_equal_approx(cache_t, float(g.time)) and not g.smoke:
		return cache
	cache_t = float(g.time)
	cache = _find()
	return cache

func _find() -> Dictionary:
	if _blocked():
		return {}
	var o: Dictionary = g.epod.prompt()
	if g.epod.on():
		return o
	o = g.finale.prompt() if g.get("finale") != null else {}
	if o.is_empty():
		o = g.wfinale.prompt()
	if o.is_empty():
		o = g.dhunts.prompt()
	if o.is_empty():
		o = g.haunts.prompt()
	if o.is_empty():
		o = _dock()
	if o.is_empty():
		o = g.sraid.prompt()
	if o.is_empty():
		o = g.drops.prompt()
	if o.is_empty():
		o = _recover()
	if o.is_empty():
		o = _board()
	if o.is_empty():
		o = g.chop.prompt()
	if o.is_empty() and g.get("battle") != null:
		o = g.battle.hail()
	if o.is_empty():
		o = g.gates.interact() if g.get("gates") != null else {}
	if o.is_empty():
		o = g.harbour.prompt()
	if o.is_empty():
		o = _land()
	if o.is_empty():
		o = g.freight.interact()
	if o.is_empty():
		o = _haul()
	if o.is_empty():
		o = _autopilot()
	if o.is_empty():
		o = _seat()
	return o

## Press the interact key. Returns true when something happened.
func use() -> bool:
	cache_t = -1.0
	var o := current()
	if o.is_empty():
		return false
	if str(o.get("held", "")) != "":
		g.notify(str(o.held), Color("#ff8a4a"))
		return false
	var cb: Callable = o.run
	cache_t = -1.0
	var r = cb.call()
	return r != false

## The HUD prompt for the current interaction: "[E] Dock at ..." or "".
func prompt_text() -> String:
	var o := current()
	if o.is_empty():
		return ""
	return "%s %s" % [g.controls.prompt("use"), str(o.text)]

# ------------------------------------------------------------- the zones

func _dock() -> Dictionary:
	if g.exchange == null or not g.exchange.has_method("port_here"):
		return {}
	var pt: Dictionary = g.exchange.port_here()
	return {} if pt.is_empty() else dock_offer(pt)

## What docking at a port comes to: the prompt, and "held" when it refuses you.
func dock_offer(pt: Dictionary) -> Dictionary:
	var home := str(pt.kind) == "base"
	var nm: String = "home base" if home else (g.exchange.port_label(pt) if g.exchange.has_method("port_label") else g.exchange.label(int(g.S.current)))
	# task 6.6: a Hostile organisation that runs the dock refuses clearance
	var held: String = "" if home or g.get("orgs") == null else g.orgs.dock_refusal(g.db.system_of(int(g.S.current)))
	if pt.has("mother"):
		held = g.mothers.refusal(g.mothers.by_id(str(pt.mother)))
	elif pt.has("lair"):
		held = g.dens.refusal(str(pt.lair))
	elif pt.has("casino"):
		held = g.bigjob.refusal()
	elif held == "" and str(pt.kind) == "exchange":
		# you robbed their store: shut out for a while, or pay for it (careers/station_raid.gd)
		var si: int = g.db.system_of(int(g.S.current))
		held = g.sraid.refusal(si)
		if held != "" and g.sraid.can_pay(si):
			return {"kind": "dock", "text": "Pay ₢%s damages, or stay shut out for %s" % [g.sraid._money(g.sraid.damages(si)), g.sraid._mins(g.sraid._left("shut", si))], "short": "PAY", "pos": pt.entry, "held": "",
				"run": func(): return g.sraid.settle(si)}
	return {"kind": "dock", "text": ("Land at " if home else "Dock at ") + nm, "short": "LAND" if home else "DOCK",
		"pos": pt.door if home else pt.entry, "held": held, "run": func(): return g.exchange.dock(pt)}

func _recover() -> Dictionary:
	var fs = g.get("flagship")
	if fs == null or not fs.has_method("recover_range"):
		return {}
	if not fs.recover_range():
		return {}
	var s: Dictionary = fs.carrier()
	return {"kind": "recover", "text": "Land aboard the " + fs.parked_name(), "short": "LAND",
		"pos": s.p if not s.is_empty() else null, "held": fs.recover_held(), "run": func(): return fs.recover_now()}

func _board() -> Dictionary:
	var b = g.get("boarding")
	if b == null:
		return {}
	var o: Dictionary = b.target()
	if o.is_empty():
		return {}
	return {"kind": "board", "text": "Board the " + b.ship_name(o), "short": "BOARD", "pos": o.p,
		"held": b.held_reason(), "run": func(): return b.answer(true)}

func _land() -> Dictionary:
	var L = g.get("landing")
	if L == null or L.landed():
		return {}
	var here: String = L.in_corridor()
	if here == "":
		return {}
	var key: String = L.default_site(here)
	var pos: Vector2 = L.site_pos(key) if key != "" else L.corridor(here)
	if key == "":
		var bn := str(L.body(here).get("name", here))
		return {"kind": "land", "text": "Choose a landing site on " + bn, "short": "LAND", "pos": pos, "held": "",
			"run": _open_sites.bind(here)}
	var text := "Land at " + str(L.site(key).get("name", key))
	if L.beacons.land_t > 0.0:
		text += " now  ·  landing in %d, steer to stay up" % int(ceil(L.beacons.land_t))
	return {"kind": "land", "text": text, "short": "LAND", "pos": pos,
		"held": L.lock(key), "site": key, "run": func(): return L.begin(key)}

func _haul() -> Dictionary:
	var h = g.get("haul")
	if h == null or h.near().is_empty() or h.bays() == 0:
		return {}
	var tagged := true
	for c in h.near():
		if not c.tag:
			tagged = false
	if tagged:
		return {}
	return {"kind": "haul", "text": "Send loader drones", "short": "DRONES", "pos": null, "held": "", "run": func(): return h.tag_near() > 0}

func _autopilot() -> Dictionary:
	if g.waypoint == null or g.ship.autopilot:
		return {}
	return {"kind": "autopilot", "text": "Resume autopilot", "short": "AUTO", "pos": null, "held": "",
		"run": _resume}

func _seat() -> Dictionary:
	var a = g.get("aboard")
	if a == null or a.leave_lock() != "":
		return {}
	return {"kind": "seat", "text": "Walk the ship", "short": "WALK", "pos": null, "held": "", "run": func(): return a.leave_seat()}

func _open_sites(body_key: String) -> bool:
	g.landing.focus_body = body_key
	g.ui.open("landing")
	return true

func _resume() -> bool:
	g.ship.autopilot = true
	return true

# ------------------------------------------------------------- drawing

## World overlay (voxel_world.gd's fx layer): the landing sites of this
## planet (planets/site_beacons.gd), and the floating key chip over
## the zone you are in.
func draw_fx(fx: Node2D):
	if g.S.is_empty() or (g.exchange != null and g.exchange.inside()):
		return
	var font := ThemeDB.fallback_font
	var L = g.get("landing")
	var pulse := 0.5 + 0.5 * sin(float(g.time) * 3.0)
	if L != null and not g.title_up():
		L.beacons.draw_fx(fx)
	var o := current()
	if o.is_empty() or not str(o.kind) in ["dock", "recover", "board", "tow", "land", "haul", "drop"]:
		return
	# the chip rides under your ship, the same size at every zoom, so it
	# never hides behind the station or the flight rings
	var z: float = g.camera.zoom.x if g.camera != null else 1.0
	var k := 1.0 / maxf(z, 0.05)
	var held := str(o.get("held", "")) != ""
	var col2 := C_HELD if held else C_CHIP
	var line := "%s  %s" % [g.controls.prompt("use"), str(o.text)]
	if g.touch:
		line = str(o.text)
	var fs := 14
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	var at: Vector2 = g.S.player + Vector2(0, (112.0 if g.touch else 212.0 if str(o.kind) == "drop" else 150.0) * k)      # (a drop-off's stays clear of the ability keys)
	fx.draw_set_transform(at, 0.0, Vector2(k, k))
	var r := Rect2(Vector2(-w * 0.5, 0), Vector2(w, 26))
	fx.draw_rect(r, Color(0.03, 0.05, 0.09, 0.82))
	fx.draw_rect(r, Color(col2, 0.6 + 0.3 * pulse), false, 2.0)
	fx.draw_string(font, Vector2(-w * 0.5 + 12, 18), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col2)
	if held:
		fx.draw_string(font, Vector2(-w * 0.5 - 80, 44), str(o.held), HORIZONTAL_ALIGNMENT_CENTER, w + 160, 11, Color(1.0, 0.6, 0.4, 0.95))
	fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
