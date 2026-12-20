extends CanvasLayer
## Galaxy dev tools (planning board, cross-cutting): an atlas graph view,
## economy and faction inspectors and time acceleration for the galaxy layer.
## Dev only: game.gd makes it only with the `--devtools` launch flag, so no
## player build ever has it (exports pass no flags). Everything it shows
## ignores fog and intel: it reads the sim directly.
##
## Keys (fixed, not in the remap screen):
##   F9           cycle the panel: off > atlas graph > economy > factions
##   F10          cycle galaxy speed: 1x > 4x > 16x > 60x
##   Shift+F10    skip the galaxy ahead one hour
##   [ / ]        previous / next system in the economy inspector
##   click        a system in the graph selects it for the economy inspector
##
## Time acceleration runs only the galaxy layer faster: faction strategy
## (battles, sovereignty, diplomacy, colonies, conflicts, news), the station
## economy and freight, supply-run stockpiles and named characters. Your own
## ship, flight and the local world keep real time. Play time (the galaxy
## clock everything above reads) moves with it.

const PANELS := ["", "graph", "economy", "factions"]
const SPEEDS := [1.0, 4.0, 16.0, 60.0]
const SKIP := 3600.0
const MARKET_DT := 60.0          # economy step on acceleration and skips
const SKIP_DT := 20.0            # strategy step on a skip (the soak's step)
const FONT_SIZE := 13

var g
var panel := ""
var speed := 1.0
var sel := -1                    # system the economy inspector shows
var _strat_acc := 0.0
var _mk_acc := 0.0
var _view: Control

func _init(game):
	g = game
	layer = 90
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)

## Whether this launch asked for the dev tools.
static func wanted(args: PackedStringArray) -> bool:
	return "--devtools" in args

# --------------------------------------------------------------- controls

func cycle_panel():
	panel = PANELS[(PANELS.find(panel) + 1) % PANELS.size()]
	if sel < 0:
		sel = current_si()
	_view.queue_redraw()

func cycle_speed():
	set_speed(SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()])

func set_speed(x: float):
	speed = maxf(1.0, x)
	g.notify("Dev: galaxy speed %dx" % int(speed), Color("#7fd4ff"))

func select_step(d: int):
	var n: int = g.db.systems.size()
	if n > 0:
		sel = posmod((sel if sel >= 0 else current_si()) + d, n)
	_view.queue_redraw()

func current_si() -> int:
	var wi := int(g.S.get("current", 0))
	return g.db.system_of(wi) if wi >= 0 and wi < g.db.planets.size() else 0

func _unhandled_input(e: InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F9:
				cycle_panel()
			KEY_F10:
				if e.shift_pressed:
					var t := skip(SKIP)
					g.notify("Dev: galaxy skipped 1 h (%d ms)" % t, Color("#7fd4ff"))
				else:
					cycle_speed()
			KEY_BRACKETLEFT:
				if panel == "economy":
					select_step(-1)
				else:
					return
			KEY_BRACKETRIGHT:
				if panel == "economy":
					select_step(1)
				else:
					return
			_:
				return
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and panel == "graph":
		var si := system_at(e.position)
		if si >= 0:
			sel = si
			_view.queue_redraw()
			get_viewport().set_input_as_handled()

func _process(dt: float):
	if g.S.is_empty() or g.smoke:
		return
	if speed > 1.0 and not g.paused and not (g.ui and g.ui.blocking()):
		advance(minf(dt, 0.1) * (speed - 1.0))
	if panel != "":
		_view.queue_redraw()

# ------------------------------------------------------- time acceleration

## Run the galaxy layer `secs` of play time ahead, on top of the normal
## step (acceleration calls it every frame with the extra time).
func advance(secs: float, strat_dt: float = -1.0):
	if secs <= 0.0:
		return
	var sd: float = g.gsim.STRAT_DT if strat_dt <= 0.0 else strat_dt
	g.S.play_time = float(g.S.play_time) + secs
	_strat_acc += secs
	_mk_acc += secs
	while _strat_acc >= sd:
		g.gsim.strategy(sd)
		g.people.step(sd)
		_strat_acc -= sd
	while _mk_acc >= MARKET_DT:
		g.market.sim(MARKET_DT)
		g.sruns.step(MARKET_DT)
		_mk_acc -= MARKET_DT

## Jump the galaxy layer ahead in one go, in slices so the clock, battles,
## conflicts and freight stay in step. Returns the milliseconds it took.
func skip(secs: float) -> int:
	var t0 := Time.get_ticks_msec()
	var left := secs
	while left > 0.0:
		var d := minf(left, MARKET_DT)
		advance(d, SKIP_DT)
		left -= d
	_view.queue_redraw()
	return Time.get_ticks_msec() - t0

# ------------------------------------------------------------------ data

func fac_col(f: String) -> Color:
	if f == "":
		return Color("#6d7780")
	if f == "player":
		return Color("#ffce69")
	return g.factions.def(f).get("glow", Color.WHITE)

func fac_short(f: String) -> String:
	if f == "":
		return "free"
	if f == "player":
		return "you"
	return str(g.factions.def(f).get("short", f))

## Every system and route as plain data for the graph view.
func graph_data() -> Dictionary:
	var gs: Dictionary = g.galaxy.state()
	var nodes: Array = []
	for si in range(g.db.systems.size()):
		var sy: Dictionary = g.db.systems[si]
		var c: String = g.galaxy.owner(si)
		nodes.append({
			"si": si, "name": str(sy.name), "at": sy.get("atlas", Vector2(50, 50)),
			"owner": c, "sov": g.galaxy.sovereign(si), "home": bool(sy.get("protected", false)),
			"garrison": float(gs.strength.get(str(si), 0.0)), "supply": g.gsim.supply(si),
			"contested": gs.contested.has(str(si)), "loyalty": g.galaxy.loyalty(si),
			"colony": int(g.colonies.fcol(si).get("stage", 0)), "down": g.market.is_down(si),
		})
	var edges: Array = []
	for r in g.routes.all():
		var stt: String = g.routes.status(r)
		if stt == "open" and g.market.raided(str(r.id)):
			stt = "raided"
		edges.append({"a": int(r.ia), "b": int(r.ib), "cls": g.routes.cls(r), "status": stt,
			"hidden": bool(r.get("hidden", false)), "known": g.routes.known(r)})
	return {"nodes": nodes, "edges": edges}

## The economy inspector's rows for one system: every good it trades.
func economy_rows(si: int) -> Array:
	var out: Array = []
	for k in g.merchant.ORDER:
		var role: String = g.market.role(si, k)
		if role == "":
			continue
		out.append({"good": str(k), "name": g.merchant.goods_name(k), "role": role,
			"stock": g.market.stock(si, k), "target": g.market.target(si, k),
			"price": g.market.factor(si, k), "inbound": g.market.inbound(si, k),
			"need": g.market.need(si, k), "short": g.market.short(si, k),
			"cause": g.market.cause(si, k)})
	return out

## One row per faction for the faction inspector.
func faction_rows() -> Array:
	var gs: Dictionary = g.galaxy.state()
	var out: Array = []
	for f in g.gsim.PERSONA:
		var mine: Array = g.gsim.systems_of(f)
		var inc := 0.0
		var sup := 0.0
		for si in mine:
			inc += g.gsim.income(si)
			sup += g.gsim.supply(si)
		var fleets := 0
		for fl in gs.fleets:
			if str(fl.fac) == f:
				fleets += 1
		var col := ""
		for k in g.colonies.fcols():
			if str(g.colonies.fcols()[k].get("fac", "")) == f:
				col = "%s (stage %d)" % [g.db.systems[int(k)].name, int(g.colonies.fcols()[k].get("stage", 0))]
		out.append({"fac": f, "systems": mine.size(), "share": g.gsim.share(f),
			"strength": g.gsim.total_strength(f), "credits": float(g.factions.econ(f).credits),
			"income": inc, "supply": sup / maxf(1.0, mine.size()), "overreach": g.gsim.overreach(f),
			"fleets": fleets, "colony": col})
	return out

func system_at(p: Vector2) -> int:
	var best := -1
	var bd := 18.0
	for si in range(g.db.systems.size()):
		var d: float = _to_screen(g.db.systems[si].get("atlas", Vector2(50, 50))).distance_to(p)
		if d < bd:
			bd = d
			best = si
	return best

# --------------------------------------------------------------- drawing

func _frame() -> Rect2:
	var vp := _view.get_viewport_rect().size
	var w := minf(vp.x - 40.0, (vp.y - 120.0) * 1.6)
	return Rect2(Vector2((vp.x - w) * 0.5, 70.0), Vector2(w, w / 1.6))

func _to_screen(at: Vector2) -> Vector2:
	var r := _frame()
	return r.position + Vector2(at.x / 100.0 * r.size.x, at.y / 100.0 * r.size.y)

func _draw_view():
	if panel == "":
		if speed > 1.0:
			_text(Vector2(12, 24), "DEV galaxy %dx" % int(speed), Color("#7fd4ff"))
		return
	var vp := _view.get_viewport_rect().size
	_view.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.05, 0.94))
	var clock := float(g.S.get("play_time", 0.0))
	_text(Vector2(16, 28), "DEV  %s   galaxy %dx   play time %d:%02d   F9 panel  F10 speed  Shift+F10 skip 1 h" % [panel.to_upper(), int(speed), int(clock / 3600.0), int(fmod(clock, 3600.0) / 60.0)], Color("#7fd4ff"))
	match panel:
		"graph":
			_draw_graph()
		"economy":
			_draw_economy()
		"factions":
			_draw_factions()

func _text(p: Vector2, s: String, c := Color.WHITE, size := FONT_SIZE):
	_view.draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

const EDGE_COL := {"open": Color("#4f6b80"), "blockaded": Color("#ff4a4a"), "raided": Color("#ff9a3a"), "closed": Color("#2a3138")}

func _draw_graph():
	var d := graph_data()
	for e in d.edges:
		var a := _to_screen(d.nodes[int(e.a)].at)
		var b := _to_screen(d.nodes[int(e.b)].at)
		var c: Color = EDGE_COL.get(str(e.status), Color.GRAY)
		var w := 3.0 if str(e.cls) == "highway" else 1.5
		if str(e.status) == "open" and str(e.cls) == "highway":
			c = Color("#7fb8e0")
		if bool(e.hidden):
			c = Color("#b07fe0") if bool(e.known) else Color("#5a4870")
			_view.draw_dashed_line(a, b, c, w, 6.0)
		else:
			_view.draw_line(a, b, c, w, true)
	for n in d.nodes:
		var p := _to_screen(n.at)
		var r := 6.0 + clampf(sqrt(float(n.garrison)) * 0.6, 0.0, 10.0)
		if bool(n.contested):
			_view.draw_circle(p, r + 6.0, Color(1, 0.2, 0.2, 0.35))
		_view.draw_circle(p, r, fac_col(str(n.owner)))
		if str(n.sov) != str(n.owner):
			_view.draw_arc(p, r + 2.5, 0, TAU, 24, fac_col(str(n.sov)), 2.0)
		if bool(n.home):
			_view.draw_arc(p, r + 4.5, 0, TAU, 24, Color(1, 1, 1, 0.4), 1.0)
		if int(n.si) == sel:
			_view.draw_arc(p, r + 8.0, 0, TAU, 32, Color("#7fd4ff"), 2.0)
		var line := "%s  g%d s%d%%" % [n.name, int(n.garrison), int(float(n.supply) * 100.0)]
		if str(n.sov) != str(n.owner):
			line += " L%d" % int(n.loyalty)
		if int(n.colony) > 0:
			line += " col%d" % int(n.colony)
		if bool(n.down):
			line += " DOWN"
		_text(p + Vector2(r + 4.0, 4.0), line, Color(0.9, 0.93, 0.95))
	var vp := _view.get_viewport_rect().size
	_text(Vector2(16, vp.y - 16), "fill: controller   ring: legal owner if different   white ring: protected home   red halo: contested   g garrison  s supply  L loyalty  col colony stage   lines: highway thick, blockaded red, raided orange, closed dark, hidden dashed", Color(0.7, 0.75, 0.8), 12)

func _draw_economy():
	var si := sel if sel >= 0 else current_si()
	var sy: Dictionary = g.db.systems[si]
	var y := 60.0
	_text(Vector2(16, y), "%s  (%d)   controller %s   cap %d   ore rate %.2fx   works %s   [ / ] other system" % [sy.name, si, fac_short(g.galaxy.owner(si)), int(g.market.cap(si)), g.economy.region_si(si) if g.economy.has_method("region_si") else 1.0, "DOWN" if g.market.is_down(si) else "running"], Color("#ffce69"), 15)
	y += 26.0
	var cols := [16, 170, 230, 330, 400, 480, 560, 640]
	var head := ["good", "role", "stock/target", "price", "inbound", "need", "short of", "why"]
	for i in range(head.size()):
		_text(Vector2(cols[i], y), head[i], Color(0.6, 0.7, 0.8))
	y += 18.0
	for r in economy_rows(si):
		var low: bool = float(r.stock) < float(r.target) * 0.5
		var c: Color = Color("#ff9a7a") if low else Color(0.9, 0.93, 0.95)
		var vals := [str(r.name), "makes" if r.role == "sell" else "uses", "%d / %d" % [int(r.stock), int(r.target)], "%.2fx" % float(r.price), str(int(r.inbound)), str(int(r.need)), ", ".join(r.short), str(r.cause)]
		for i in range(vals.size()):
			_text(Vector2(cols[i], y), vals[i], c)
		y += 17.0
	y += 14.0
	var lots: Array = g.market.freight()
	_text(Vector2(16, y), "Freight in transit: %d lots" % lots.size(), Color("#ffce69"))
	y += 18.0
	var line := ""
	for k in g.merchant.ORDER:
		var n: float = g.market.in_transit(k)
		if n > 0.0:
			line += "%s %d   " % [g.merchant.goods_name(k), int(n)]
	_text(Vector2(16, y), line if line != "" else "none", Color(0.9, 0.93, 0.95))
	y += 24.0
	_text(Vector2(16, y), "Galaxy stock by good", Color("#ffce69"))
	y += 18.0
	line = ""
	var i2 := 0
	for k in g.merchant.ORDER:
		line += "%s %d   " % [g.merchant.goods_name(k), int(g.market.total(k))]
		i2 += 1
		if i2 % 6 == 0:
			_text(Vector2(16, y), line, Color(0.9, 0.93, 0.95))
			y += 17.0
			line = ""
	if line != "":
		_text(Vector2(16, y), line, Color(0.9, 0.93, 0.95))

func _draw_factions():
	var y := 60.0
	var cols := [16, 130, 200, 260, 350, 450, 540, 610, 700, 770]
	var head := ["faction", "systems", "share", "garrison", "treasury", "income/s", "supply", "overreach", "fleets", "colony"]
	for i in range(head.size()):
		_text(Vector2(cols[i], y), head[i], Color(0.6, 0.7, 0.8))
	y += 18.0
	for r in faction_rows():
		var vals := [fac_short(r.fac), str(r.systems), "%d%%" % int(float(r.share) * 100.0), str(int(r.strength)), str(int(r.credits)), "%.1f" % float(r.income), "%d%%" % int(float(r.supply) * 100.0), "%.2f" % float(r.overreach), str(r.fleets), str(r.colony)]
		for i in range(vals.size()):
			_text(Vector2(cols[i], y), vals[i], fac_col(str(r.fac)))
		y += 17.0
	y += 16.0
	_text(Vector2(16, y), "Relations", Color("#ffce69"))
	y += 18.0
	var fs: Array = g.gsim.PERSONA.keys()
	for i in range(fs.size()):
		for j in range(i + 1, fs.size()):
			var st: String = g.diplomacy.rel_state(fs[i], fs[j])
			var emb := "  embargo" if g.diplomacy.embargo(fs[i], fs[j]) else ""
			_text(Vector2(16, y), "%s - %s: %s%s   tension %d" % [fac_short(fs[i]), fac_short(fs[j]), g.diplomacy.rel_name(st), emb, int(float(g.diplomacy.rel(fs[i], fs[j]).get("tension", 0.0)))], g.diplomacy.rel_color(st))
			y += 17.0
	y += 16.0
	var gs: Dictionary = g.galaxy.state()
	_text(Vector2(16, y), "Contested (%d)   fleets moving %d   conflicts %d" % [gs.contested.size(), gs.fleets.size(), g.conflicts.active().size()], Color("#ffce69"))
	y += 18.0
	for k in gs.contested:
		var c: Dictionary = gs.contested[k]
		_text(Vector2(16, y), "%s: %s attacking %s with %d" % [g.db.systems[int(k)].name, fac_short(str(c.att)), fac_short(str(c.def)), int(float(c.s))], Color(0.9, 0.93, 0.95))
		y += 17.0
	for e in g.conflicts.active():
		_text(Vector2(16, y), g.conflicts.text(e), Color("#ff9a7a"))
		y += 17.0
	y += 16.0
	_text(Vector2(16, y), "Latest relation changes", Color("#ffce69"))
	y += 18.0
	var lg: Array = g.diplomacy.rel_log()
	for e in lg.slice(maxi(0, lg.size() - 6)):
		_text(Vector2(16, y), "%dm  %s-%s %s: %s" % [int(float(e.t) / 60.0), fac_short(str(e.a)), fac_short(str(e.b)), str(e.to), str(e.why)], Color(0.9, 0.93, 0.95))
		y += 17.0
