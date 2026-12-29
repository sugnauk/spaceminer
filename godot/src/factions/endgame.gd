extends RefCounted
## Endgame (factions stage 7): the invasion by whoever you went to war with
## (careers/war_side.gd) and Concord relic sites.
##
## v0.71: galaxy share, the eight milestone areas and the four victory paths
## are gone: the late game is an open sandbox of stations you own.
##
## State: S.endgame = {arc: {foe, wave, t, wi, live, ev}, won: {faction: true},
## relics: {wi: {k, prog, done}}}.

var g

const ARC_WAVES := 3
const ARC_FIRST := 600.0       # s from going to war to their first wave
const ARC_NEXT := 120.0        # s from a wave beaten to the next
const ARC_AGAIN := 180.0       # s until they strike again where they held the field
const ALONE := 0.7             # the line that meets them when nobody stands with you

const RELIC_EXCAVATE := 20.0
const RELIC_RANGE := 140.0

func _init(game):
	g = game

func state() -> Dictionary:
	if not g.S.has("endgame"):
		g.S.endgame = {"arc": {}, "won": {}, "relics": {}, "tick": 0.0}
	var s: Dictionary = g.S.endgame
	if not s.has("won"):
		# saves from when only the Vharr came, whoever you had chosen to fight
		s.won = {"vharr": true} if s.arc.get("done", false) else {}
		if s.arc.get("done", false):
			s.arc = {}
		elif not s.arc.is_empty():
			s.arc.foe = "vharr"
	return s

# ---------------------------------------------------------------- war arc

## Go to war with somebody at the end of The Hunt and they come for you: three
## fleets, each bigger than the last, at your most valuable station. Whoever
## stands with you meets them. Beat all three and their offensive is broken for
## good; a truce or a peace calls it off.
func step_arc(dt: float):
	var s := state()
	var a: Dictionary = s.arc
	var foe: String = g.war.foe()
	if not a.is_empty() and str(a.foe) != foe:
		_call_off(a)
		s.arc = {}
		return
	if foe == "" or won(foe):
		return
	if a.is_empty():
		if target_world() < 0:
			return
		a.foe = foe
		a.wave = 0
		a.t = ARC_FIRST
		a.wi = target_world()
		g.combat.alert("%s invasion: their war fleets are massing against %s" % [title(foe), place(a)], g.factions.color(foe))
		return
	if not g.combat.raids_allowed(foe, int(a.wi)):
		return  # a truce pauses the offensive
	if a.get("live", false):
		_step_wave(a, foe)
		return
	a.t = float(a.t) - dt
	# one battle at a planet at a time
	if float(a.t) > 0.0 or not g.gevents.event_at(int(a.wi)).is_empty():
		return
	# each wave is bigger; the line that meets it grows less
	var ally := defender(foe)
	var size: float = (38.0 + 24.0 * int(a.wave)) * (1.0 + minf(0.4, g.combat.escalation() * 0.03))
	var line: float = (38.0 + 20.0 * int(a.wave)) * (1.0 if g.war.will(ally) else ALONE)
	a.ev = int(g.gevents.open_arc(int(a.wi), size, line, foe, ally).id)
	a.live = true
	g.combat.alert("%s invasion wave %d of %d strikes %s. The %s hold the line%s" % [title(foe), int(a.wave) + 1, ARC_WAVES, place(a), g.factions.def(ally).short, "" if g.war.will(ally) else ", but few of them came"], g.factions.color(foe))

func _step_wave(a: Dictionary, foe: String):
	var ev: Dictionary = g.gevents.get_event(int(a.get("ev", -1)))
	if not ev.is_empty() and not ev.get("done", false):
		return
	a.live = false
	a.erase("ev")
	if not ev.get("won", false):
		a.t = ARC_AGAIN
		g.combat.alert("The %s hold the field at %s. They will strike again" % [title(foe), place(a)], g.factions.color(foe))
		return
	a.wave = int(a.wave) + 1
	if int(a.wave) < ARC_WAVES:
		a.t = ARC_NEXT
		g.combat.alert("Wave %d of %d beaten. The %s regroup" % [int(a.wave), ARC_WAVES, title(foe)], Color("#7be07b"), false)
		return
	state().won[foe] = true
	state().arc = {}
	g.earn(500000.0)
	for k in g.war.ALLIES[foe]:
		if g.factions.is_ai(k):
			g.factions.change(k, 10.0, "Broke the %s invasion" % title(foe))
	g.S.stats["arc_won"] = 1
	g.combat.alert("The %s invasion is broken: +₢500K, and your friends take notice" % title(foe), Color("#7be07b"), false)

func _call_off(a: Dictionary):
	var ev: Dictionary = g.gevents.get_event(int(a.get("ev", -1)))
	if not ev.is_empty() and not ev.get("done", false):
		g.gevents.close(ev)
	g.combat.alert("The %s call off their invasion of %s" % [title(str(a.foe)), place(a)], Color("#7be07b"), false)

func won(f: String) -> bool:
	return state().won.get(f, false)

func title(f: String) -> String:
	return str(g.factions.def(f).short)

func place(a: Dictionary) -> String:
	return str(g.db.planets[int(a.wi)].name)

## Whose ships meet them: a friend who stands with you, else the first of the
## fleets that have their own reasons to.
func defender(foe: String) -> String:
	var fleets: Array = (g.war.ALLIES[foe] as Array).filter(func(k): return g.factions.is_ai(k))
	for k in fleets:
		if g.war.will(k):
			return k
	return fleets[0]

func target_world() -> int:
	var best := -1
	var best_v := -1.0
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		if g.S.worlds[wi].get("stub", false):
			continue
		var v := float(g.claims.owned_count(wi)) + float(g.colonies.stage(wi)) * 10.0
		if v > best_v:
			best_v = v
			best = wi
	return best

# ---------------------------------------------------------------- relic sites

## Concord relic sites: one ancient site appears in an unowned sector on
## each charted planet from the fourth on. Fly your ship to it and hold
## position to excavate it for credits and Concord technology.
func relic(wi: int) -> Dictionary:
	var rs: Dictionary = state().relics
	if rs.has(wi):
		return rs[wi]
	if wi < 3 or g.S.worlds[wi].get("stub", false):
		return {}
	var secs: Array = g.claims.sectors(wi)
	var k := (wi * 5 + 3) % secs.size()
	for d in range(secs.size()):
		var kk := (k + d) % secs.size()
		if not secs[kk].get("home", false):
			k = kk
			break
	rs[wi] = {"k": k, "prog": 0.0, "done": false}
	return rs[wi]

func relic_pos(wi: int) -> Vector2:
	var r := relic(wi)
	if r.is_empty():
		return Vector2.INF
	return g.claims.centre(wi, int(r.k), float(g.rocks.ring(wi).w) * 0.5 + 120.0)

func step_relic(wi: int, dt: float, ship_pos: Vector2):
	var r := relic(wi)
	if r.is_empty() or r.done:
		return
	if ship_pos.distance_to(relic_pos(wi)) > RELIC_RANGE:
		r.prog = maxf(0.0, float(r.prog) - dt * 0.25)
		return
	r.prog = float(r.prog) + dt / RELIC_EXCAVATE
	if float(r.prog) >= 1.0:
		r.done = true
		g.ffx.relic_won(relic_pos(wi))
		g.earn(2000.0 + 500.0 * wi)
		g.S.stats["relics"] = int(g.S.stats.get("relics", 0)) + 1
		var f = g.get("ftech")
		if f != null:
			f.add_salvage("concord", 2)
		else:
			var nv: Dictionary = g.combat.navy()
			nv.frag["concord"] = int(nv.frag.get("concord", 0)) + 2
			g.combat.check_fragments("concord")
		g.factions.change("concord", 3.0, "Recovered a relic")
		g.combat.alert("Relic recovered at %s: +₢%s and Concord fragments" % [g.db.planets[wi].name, g.fmt(2000.0 + 500.0 * wi)], Color("#7fd6ff"), false)

# ---------------------------------------------------------------- tick

func step(wi: int, dt: float, ship_pos: Vector2):
	step_relic(wi, dt, ship_pos)
	var st := state()
	st.tick = float(st.tick) + dt
	if float(st.tick) >= 1.0:
		step_arc(float(st.tick))
		st.tick = 0.0

func draw(d, wi: int):
	var r := relic(wi)
	if r.is_empty() or r.done:
		return
	var p := relic_pos(wi)
	if not d.visible(p, 120.0) or d.behind(p):
		return
	var ci: CanvasItem = d.ci
	var pulse := 0.5 + 0.5 * sin(float(g.time) * 2.5)
	var col := Color("#7fd6ff")
	var solid: bool = g.ffx.near()
	for i in range(0 if solid else 6):
		var a := TAU * i / 6.0 + float(g.time) * 0.2
		ci.draw_line(p + Vector2.from_angle(a) * 18.0, p + Vector2.from_angle(a) * 30.0, Color(col, 0.6), 3.0)
	if not solid:
		ci.draw_circle(p, 10.0 + pulse * 4.0, Color(col, 0.5))
	g.jrings.ring(p, RELIC_RANGE, Color(col, 0.18 + 0.1 * pulse))
	if float(r.prog) > 0.0 and not solid:
		ci.draw_arc(p, 40.0, -PI / 2.0, -PI / 2.0 + TAU * float(r.prog), 32, col, 4.0)
	d.label(p + Vector2(0, -132 if solid else -50), "RELIC SITE" + ("  %d%%" % int(float(r.prog) * 100.0) if float(r.prog) > 0.0 else ""), col, 8)
