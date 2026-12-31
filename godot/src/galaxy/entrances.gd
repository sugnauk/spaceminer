extends CanvasLayer
## Big entrances: the first time you meet something huge, the camera pulls back
## until you are a speck beside it, a horn sounds, the radio crackles and its
## name comes up. Once each, kept in the save. Reached as g.entrances.
##
##  * In space (_space(), every sim step): each mothership and war base, the
##    Vharr fleet the first time you meet it in battle, the first titan, and
##    each great station with its name in lights (_station()), but not where
##    you begin or, in a save from before that, where you have been.
##    game.gd asks leads(), zoom() and focus() for its camera; everything runs
##    at SLOW meanwhile and nothing can hurt you (pilot.take_hit).
##  * On foot (_city()): each capital city, once you have set down.
##    surface.gd asks city_zoom() and city_focus().
##
## E, Escape or a tap skips. Reduced motion (Settings) keeps the horn, the name
## and the voice, and leaves the camera and the clock alone.
## Save (store "entrances"): {seen: {id: 1}, stations: true once the ones you know are in it}.

const Style := preload("res://src/ui/ui_style.gd")
const FStyle := preload("res://src/factions/faction_style.gd")

const OUT_T := 2.2             # the camera pulls back
const LAST := 7.0              # and starts home here
const BACK_T := 1.5
const NAME_AT := 1.3           # the horn and the name
const SKIP_AT := 0.5
const SLOW := 0.35             # how fast the world runs meanwhile
const RATE := 1.8              # how eagerly the camera follows
const MIN_Z := 0.3             # any further out and the orbital tilt takes over
const START_Z := 0.27          # both of you must fit the screen at this zoom, or
const CLOSE := 2000.0          # be this close (narrow screens)
const GAP := 20.0              # seconds between two entrances
const SETTLE := 1.5            # after you arrive somewhere
const CITY_Z := 0.45           # of the walking camera's zoom
const BAKE_WAIT := 6.0         # seconds a city look waits for its ground at most
const BAR := 0.1               # each black bar, of the screen's height

const FLEET_CALL := "Vharr on every scope. They came in force. Hold your nerve, pilot."
const TITAN_CALL := "Titan on the field! All ships, that is the one we came for."
const CITY_CALLS := {
	"concord": "Welcome to %s. Keep your weapons holstered and your papers handy.",
	"vharr": "You walk in %s, outsider. Walk softly.",
	"rust": "Welcome to %s! Nobody asks where you came from here.",
	"": "Welcome to %s, traveller. Everything here has a price.",
}
## What a great station's sting is, by its style; its call, or the plain one.
const PORT_STINGS := {"concord": "concord", "clans": "rust", "swarm": "vharr"}
const PORT_CALLS := {
	"concord": "%s control. We have you on approach. Keep to your lane and mind the speed limit.",
	"clans": "%s here. Guns cold, engines low, and you are welcome.",
	"swarm": "%s sees you, outsider. Follow the lights. Touch nothing.",
	"": "%s control. First time here? Follow a lane in, there is room for you.",
}

var store_key := "entrances"
var g
var cur: Dictionary = {}       # {id, name, sub, col, snd, at: Callable, r, room, line, who, from, foe, still}
var t := 0.0
var wait := SETTLE
var last_wi := -1
var named := false
var bake_t := 0.0
var view: Control
var ui_was := true

func _init(game):
	g = game
	layer = 65                  # over the mode scenes (60), under the voices (70)
	view = Card.new(self)
	add_child(view)

func store_default() -> Dictionary:
	return {"seen": {}}

func seen(id: String) -> bool:
	return g.stores.section(self).seen.has(id)

func clear():
	if on():
		stop()
	cur = {}
	wait = SETTLE
	last_wi = -1

## One is playing and has the controls.
func on() -> bool:
	return not cur.is_empty() and not bool(cur.still) and t < LAST

## ... and the flight camera.
func leads() -> bool:
	return not cur.is_empty() and not bool(cur.still) and cur.room == null

func start(d: Dictionary):
	g.stores.section(self).seen[str(d.id)] = 1
	wait = GAP
	if g.smoke:
		return                    # tests: only that it was due
	cur = {"room": null, "line": "", "who": "", "from": "", "foe": false, "snd": "city"}
	cur.merge(d, true)
	cur["still"] = bool(g.settings.get("motion", false))
	t = 0.0
	named = false
	view.visible = true
	if not bool(cur.still):
		_hud(false)
	g.audio.play("radio_crackle", Vector2.ZERO, -8.0)

func _hud(show_: bool):
	if cur.room != null:
		if is_instance_valid(cur.room):
			cur.room.hud.visible = show_
	elif g.ui != null:
		if not show_:
			ui_was = g.ui.visible
		g.ui.visible = ui_was if show_ else false

## Over, or cut short: hand everything back.
func stop():
	if cur.is_empty():
		return
	if t < LAST and not bool(cur.still):
		_hud(true)
	if leads():
		g.cam_ease = maxf(g.cam_ease, 0.8)
	cur = {}
	view.visible = false

# ------------------------------------------------------------ what is due

## The zoom that fits you and a thing of radius r at p on the screen.
func fit(p: Vector2, r: float) -> float:
	var vs := get_viewport().get_visible_rect().size
	var d := ((g.S.player as Vector2) - p).abs()
	var need := Vector2(maxf(d.x + r, r * 2.0), maxf(d.y + r * 0.45, r * 0.9)) * 1.12
	return minf(vs.x / need.x, vs.y * (1.0 - BAR * 2.0) / (need.y * 0.88))

func _near(p: Vector2, r: float) -> bool:
	return fit(p, r) >= START_Z or p.distance_to(g.S.player) < CLOSE

## Nothing else has the screen or your hands.
func clear_view() -> bool:
	if not cur.is_empty() or _card_up() or g.combat.flag_down() or g.battle.pod_on() or g.lightspeed.busy() or g.scenes.in_mode() or g.scenes.busy():
		return false
	if g.title_up() or (g.ui != null and g.ui.blocking()) or g.exchange.inside():
		return false
	return (g.exchange.appr as Dictionary).is_empty() and not g.exchange.run.holds()

## A level-up or debrief card is on the screen: let it be read first.
func _card_up() -> bool:
	return g.rewards != null and g.rewards.card != null

## Every sim step in space (universe.step).
func step(dt: float):
	if int(g.S.current) != last_wi:
		last_wi = int(g.S.current)
		wait = maxf(wait, SETTLE)
	_known_stations()
	wait = maxf(0.0, wait - dt)
	if wait > 0.0 or not clear_view():
		return
	var d := due()
	if not d.is_empty():
		start(d)

## The entrance waiting to be played where you are, or {}.
func due() -> Dictionary:
	var wi := int(g.S.current)
	if g.msiege.breaking(wi):
		return {}                 # one is about to blow: you need your hands
	for m in g.mothers.here(wi):
		if bool(m.war) and g.pilot.engaged():
			continue              # in a siege it waits for a quiet moment
		if not seen(str(m.id)) and _near(m.p, g.mothers.REACH):
			var p: Vector2 = m.p
			# its own hail (motherships.gd) is the voice
			return {"id": str(m.id), "name": str(m.name), "sub": str(m.sub), "col": g.factions.color(str(m.fac)), "snd": str(m.fac), "at": func(): return p, "r": g.mothers.REACH}
	if g.fermata.here(wi) and not seen("fermata") and not g.pilot.engaged() and _near(g.fermata.pos(), g.fermata.REACH):
		return {"id": "fermata", "name": "The " + g.fermata.NAME, "sub": g.fermata.SUB, "col": g.fermata.COL, "snd": "concord", "at": func(): return g.fermata.pos(), "r": g.fermata.REACH}
	var cas = g.casino.space
	if cas.here(wi) and not seen("casino") and not g.pilot.engaged() and _near(cas.pos(), cas.REACH):
		return {"id": "casino", "name": cas.NAME, "sub": cas.SUB, "col": cas.COL, "snd": "concord", "at": func(): return cas.pos(), "r": cas.REACH}
	for m in g.yards.here(wi):
		if m.open and not seen("line:" + str(m.id)) and not g.pilot.engaged() and _near(m.p, g.yards.REACH):
			var y: Vector2 = m.p
			return {"id": "line:" + str(m.id), "name": str(m.name), "sub": "Open again", "col": g.yards.COL, "snd": "concord", "at": func(): return y, "r": g.yards.REACH}
	for m in g.dens.here(wi):
		if not seen("den:" + str(m.id)) and not g.pilot.engaged() and _near(m.p, g.dens.REACH):
			var c: Vector2 = m.p
			return {"id": "den:" + str(m.id), "name": str(m.name), "sub": str(m.sub), "col": Color("#ff5a5a"), "snd": "vharr", "at": func(): return c, "r": g.dens.REACH}
	var port := _station(wi)
	if not port.is_empty():
		return port
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or int(e.wi) != wi or str(e.bt.over) != "" or g.pilot.engaged():
		return {}
	var ally := str(e.ally) if e.joined else str(e.def)
	var talk := {"who": g.battle.commander(ally), "from": "OPEN CHANNEL"}
	for side in [str(e.att), str(e.def)]:
		if side == "vharr" and not seen("fleet:vharr") and not g.battle.ships(e, side).is_empty() and _near(middle(e, side), 950.0):
			var d := {"id": "fleet:vharr", "name": "The Vharr Swarm", "sub": "%d ships and more behind them" % g.battle.ships(e, side).size(), "col": g.factions.color(side), "snd": "vharr",
				"at": func(): return middle(e, side), "r": 950.0}
			if ally != "vharr":
				d.merge(talk)
				d["line"] = FLEET_CALL
			return d
	var foe: String = g.battle.other(e, ally)
	if not seen("titan") and g.titans.has(e) and g.titans.alive(e, foe) and _near(g.titans.pos(e, foe), 700.0):
		var d := {"id": "titan", "name": "%s titan" % g.battle.fac(foe), "sub": "The heart of their fleet", "col": g.factions.color(foe), "snd": g.titans.fleet(foe),
			"at": func(): return g.titans.pos(e, foe), "r": 700.0, "line": TITAN_CALL}
		d.merge(talk)
		return d
	return {}

## The great station here, named as its sign is, if you have never seen it, or {}.
func _station(wi: int) -> Dictionary:
	var at: Array = g.exchange.spots(wi)
	var si: int = g.db.system_of(wi)
	var id := "station:" + str(g.db.systems[si].key)
	if at.is_empty() or g.exchange.sign_name(wi) == "" or seen(id) or g.pilot.engaged() or not _near(at[0], g.exchange.BODY_R):
		return {}
	var c: Vector2 = at[0]
	var rk: String = FStyle.station_key(g, si)
	var nm: String = g.universe.station_name(si)
	return {"id": id, "name": str(g.db.systems[si].name), "sub": nm, "col": Color(str(FStyle.station(rk).lamp)), "snd": str(PORT_STINGS.get(rk, "city")),
		"at": func(): return c, "r": g.exchange.BODY_R, "who": nm, "from": "TRAFFIC CONTROL", "line": str(PORT_CALLS.get(rk, PORT_CALLS[""])) % nm}

## Once a save: where you are when it starts, and every system you have been
## to by then, holds no surprise.
func _known_stations():
	var sec: Dictionary = g.stores.section(self)
	if sec.has("stations"):
		return
	sec["stations"] = true
	var been: Array = g.galaxy.state().get("visited", {}).keys().map(func(k): return int(k))
	for si in been + [g.db.system_of(int(g.S.current))]:
		if si < g.db.systems.size():
			sec.seen["station:" + str(g.db.systems[si].key)] = 1

## The middle of one side's ships.
func middle(e: Dictionary, side: String) -> Vector2:
	var l: Array = g.battle.ships(e, side)
	if l.is_empty():
		return e.p
	var c := Vector2.ZERO
	for s in l:
		c += s.p
	return c / l.size()

## A capital you have not walked before, once you are down.
func _city(dt: float):
	if not cur.is_empty() or _card_up() or not g.scenes.in_mode() or g.scenes.busy():
		return
	var room = g.sites.scene()
	if room == null or not is_instance_valid(room):
		return
	var d := city_due(room)
	if d.is_empty():
		bake_t = 0.0
		return
	# the ground bakes a piece a frame: have all of it before looking
	bake_t += dt
	if room.terrain.ready_for(city_view(room), room.vox.view_tan) or bake_t > BAKE_WAIT:
		start(d)

## The ground the look over a city takes in at its widest.
func city_view(room) -> Rect2:
	var size: Vector2 = get_viewport().get_visible_rect().size / (Vector2(room.zoom, room.zoom * cos(deg_to_rad(room.VIEW_DEG))) * CITY_Z)
	return Rect2(city_lead(room) - size * 0.5, size)

## What surface.gd should have baked: its view, and that look once it is due
## (from the moment you fly in).
func city_bake(room, seen_: Rect2) -> Rect2:
	var playing: bool = not cur.is_empty() and cur.room == room and t < LAST and not bool(cur.still)
	if not playing and (g.smoke or not bool(room.site.get("capital", false)) or seen(str(room.site.key)) or bool(g.settings.get("motion", false))):
		return seen_
	return seen_.merge(city_view(room))

func city_due(room) -> Dictionary:
	if not bool(room.site.get("capital", false)) or seen(str(room.site.key)) or not room.started or room.pfly != null or room.modal != null or room.dead or room.leaving or room.t < 0.4:
		return {}
	var f := str(room.site.get("faction", ""))
	var nm := str(room.site.name)
	var lead: Vector2 = city_lead(room)
	return {"id": str(room.site.key), "name": nm, "sub": "Capital of %s" % str(g.db.systems[int(room.site.si)].name), "col": g.factions.color(f) if f != "" else Style.CYAN,
		"room": room, "at": func(): return lead, "r": 0.0, "who": nm, "from": "CITY CONTROL", "line": str(CITY_CALLS.get(f, CITY_CALLS[""])) % nm}

## Where the look over a city goes: from you towards its great hall or plaza.
func city_lead(room) -> Vector2:
	var mid := Vector2((room.map.plaza as Rect2i).get_center()) * float(room.T)
	return (room.player.p as Vector2).lerp(mid, 0.9)

# ------------------------------------------------------------- the camera

func time_scale() -> float:
	if not leads():
		return 1.0
	return lerpf(1.0, SLOW, minf(smoothstep(0.0, 0.8, t), 1.0 - smoothstep(LAST, LAST + BACK_T, t)))

## The flight camera's zoom this frame.
func zoom(dt: float) -> float:
	var to := float(g.zoom_target)
	if t < LAST:
		to = clampf(fit(cur.at.call(), float(cur.r)), MIN_Z, maxf(MIN_Z, minf(float(g.zoom_target), 0.6)))
		to *= 1.0 + 0.05 * smoothstep(OUT_T, LAST, t)     # leaning in again, slowly
	return exp(lerpf(log(g.zoom), log(to), minf(1.0, dt * (RATE if t < LAST else 3.5))))

## ... and where it looks: at the thing, with you still in the picture.
func focus(home: Vector2) -> Vector2:
	if t >= LAST:
		return home
	var me: Vector2 = g.S.player
	var c: Vector2 = cur.at.call()
	var f := c.lerp(me, 0.3)
	var half: Vector2 = g.view_world() * 0.5 * Vector2(0.86, 0.86 - BAR * 2.0)
	return Vector2(clampf(f.x, me.x - half.x, me.x + half.x), clampf(f.y, me.y - half.y, me.y + half.y))

func city_k(room) -> float:
	if cur.is_empty() or bool(cur.still) or cur.room != room:
		return 0.0
	return smoothstep(0.0, OUT_T, t) * (1.0 - smoothstep(LAST, LAST + BACK_T, t))

func city_zoom(room) -> float:
	return lerpf(1.0, CITY_Z, city_k(room))

func city_focus(room, home: Vector2) -> Vector2:
	var k := city_k(room)
	return home if k <= 0.0 else home.lerp(cur.at.call(), k)

# --------------------------------------------------------------- running

func _process(dt: float):
	if g.S.is_empty() or g.smoke:
		return
	if cur.is_empty():
		_city(dt)
		return
	# whatever takes the screen or your ship ends it
	var lost: bool = not is_instance_valid(cur.room) if cur.room != null else g.scenes.in_mode()
	if lost or g.scenes.busy() or g.paused or (g.ui != null and g.ui.blocking()) or g.combat.flag_down():
		if lost:
			cur.room = null
		stop()
		return
	var was := t
	t += minf(dt, 0.1)
	if not named and t >= NAME_AT:
		named = true
		g.audio.score.sting(str(cur.snd))
		if cur.room == null:
			g.effects.shake(7.0)
		if str(cur.line) != "":
			g.comms.say(str(cur.who), str(cur.from), str(cur.line), cur.col, bool(cur.foe))
	if was < LAST and t >= LAST and not bool(cur.still):
		_hud(true)
	if t >= LAST + BACK_T:
		stop()
		return
	view.queue_redraw()

## While it plays it takes every press; E, Escape or a tap skips to the end.
func _input(e: InputEvent):
	if not on() or not e.is_pressed() or not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton or e is InputEventScreenTouch):
		return
	get_viewport().set_input_as_handled()
	if t < SKIP_AT:
		return
	if e is InputEventScreenTouch or g.controls.hit(e, "use") or g.controls.hit(e, "menu") or e.is_action_pressed("ui_cancel"):
		skip()

func skip():
	if on():
		_hud(true)
		t = LAST

# --------------------------------------------------------------- the card

class Card extends Control:
	var hub
	func _init(h):
		hub = h
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw():
		var d: Dictionary = hub.cur
		if d.is_empty():
			return
		var g = hub.g
		var t: float = hub.t
		var vs := get_viewport_rect().size
		var sc := clampf(minf(vs.y / 900.0, vs.x / 900.0), 0.5, 1.8)
		var gone := 1.0 - smoothstep(hub.LAST - 0.2, hub.LAST + 0.5, t)
		var bar: float = vs.y * hub.BAR * smoothstep(0.0, 0.9, t) * gone
		if not bool(d.still):
			draw_rect(Rect2(0, 0, vs.x, bar), Color.BLACK)
			draw_rect(Rect2(0, vs.y - bar, vs.x, bar), Color.BLACK)
		var f: Font = g.ui.ui_caps if g.ui != null and g.ui.get("ui_caps") != null else ThemeDB.fallback_font
		var k := smoothstep(hub.NAME_AT, hub.NAME_AT + 0.7, t) * gone
		var col: Color = d.col
		# you, a speck beside it
		if hub.leads() and k > 0.0:
			var p: Vector2 = g.get_global_transform_with_canvas() * (g.S.player as Vector2)
			var q := 16.0 * sc
			for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				draw_polyline(PackedVector2Array([p + s * q - Vector2(s.x * q * 0.5, 0), p + s * q, p + s * q - Vector2(0, s.y * q * 0.5)]), Color(Style.WHITE, 0.8 * k), 1.5)
			draw_string(f, p + Vector2(q + 6.0, 5.0), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * sc), Color(Style.WHITE, 0.8 * k))
		if k > 0.0:
			var nm := str(d.name).to_upper()
			var fs := int(58 * sc)
			var room := vs.x - 48.0
			var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if w > room:
				fs = int(fs * room / w)
				w = room
			var y: float = vs.y * (1.0 - hub.BAR) - 62.0 * sc
			var x := (vs.x - w) * 0.5
			# a soft dark bed keeps the name readable over anything
			for i in range(12):
				var h := (150.0 - i * 10.0) * sc
				draw_rect(Rect2(0, vs.y * (1.0 - hub.BAR) - h, vs.x, h), Color(0.01, 0.02, 0.04, 0.055 * k))
			draw_string(f, Vector2(x, y + 3.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7 * k))
			draw_string(f, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Style.WHITE, k))
			var lw := w * smoothstep(hub.NAME_AT + 0.2, hub.NAME_AT + 1.3, t)
			draw_rect(Rect2((vs.x - lw) * 0.5, y + 13.0 * sc, lw, 2.0), Color(col, k))
			var sub := str(d.sub)
			var ss := int(20 * sc)
			var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
			draw_string(f, Vector2((vs.x - sw) * 0.5, y + 42.0 * sc), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(col.lightened(0.35), k))
		if hub.on() and t > 1.0:
			var tip: String = "Tap to skip" if g.touch else g.controls.prompt("use") + " skip"
			var tw := f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * sc)).x
			draw_string(f, Vector2(vs.x - tw - 20.0, vs.y - 14.0 * sc), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * sc), Color(Style.DIM, gone))
