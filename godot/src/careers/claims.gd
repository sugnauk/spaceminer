extends RefCounted
## Ring sectors and claims (factions stage 1).
##
## Each planet's ring is split into SECTORS equal arcs, fixed in space around
## the planet; the belt turns through them. Sector 0 is centred on the arc
## beside the station. A sector is unclaimed or owned by a faction ("you" for
## the player). The station's sector and its two neighbours start as yours.
##
## Rules:
##  * vehicles only pick rocks in sectors you own (the player ship can mine
##    anywhere it can fly);
##  * a new claim must border a sector you already own, and each claim on a
##    planet costs more than the last;
##  * an outpost in a claimed sector is a field drop-off depot placed in
##    that sector, so vehicles working there have a short trip.
##
## State lives on the world as `w.sectors` and is created lazily, so older
## saves need no migration: they get the same three home sectors.

const SECTORS := 12
const HOME := 1             # sectors either side of the station that start owned
const PLAYER := "you"
const OWNER_COL := {"you": Color("#ff9a3c"), "": Color(0.62, 0.7, 0.8)}

var g

func _init(game):
	g = game

func sectors(wi: int) -> Array:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("sectors") or (w.sectors as Array).size() != SECTORS:
		var a: Array = []
		for k in range(SECTORS):
			var home := mini(k, SECTORS - k) <= HOME
			a.append({"owner": PLAYER if home else "", "stage": 0, "home": home})
		w.sectors = a
	if not w.get("factions_seeded", false) and g.factions != null:
		g.factions.seed_sectors(wi, w.sectors)
	return w.sectors

func width() -> float:
	return TAU / SECTORS

## Angle (around the planet) of a sector's middle.
func mid_angle(k: int) -> float:
	return g.rocks.base_angle() + k * width()

func sector_at(wi: int, p: Vector2) -> int:
	var c: Vector2 = g.rocks.ring(wi).c
	var rel := fposmod((p - c).angle() - g.rocks.base_angle() + width() * 0.5, TAU)
	return int(rel / width()) % SECTORS

## A point on the ring's centre line in the middle of a sector.
func centre(wi: int, k: int, radial := 0.0) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	return (rg.c + Vector2.from_angle(mid_angle(k)) * (float(rg.r) + radial)).round()

func owner(wi: int, k: int) -> String:
	return str(sectors(wi)[posmod(k, SECTORS)].owner)

func owned(wi: int, k: int) -> bool:
	return owner(wi, k) == PLAYER

func owned_count(wi: int) -> int:
	var n := 0
	for s in sectors(wi):
		if str(s.owner) == PLAYER:
			n += 1
	return n

## Vehicles may work this spot.
func can_mine(wi: int, p: Vector2) -> bool:
	var k := sector_at(wi, p)
	return owned(wi, k) or (g.diplomacy != null and g.diplomacy.leased(wi, k)) or (g.get("plots") != null and g.plots.has_rights(wi, k))

func borders_owned(wi: int, k: int) -> bool:
	return owned(wi, k - 1) or owned(wi, k + 1)

## Ore still in a sector (rocks and formation layers).
func ore_in(wi: int, k: int) -> int:
	var n := 0
	for r in g.S.worlds[wi].rocks:
		if sector_at(wi, r.p) == k:
			n += int(r.amount)
			for l in r.get("layers", []):
				n += int(l.amount)
	return n

func claim_cost(wi: int) -> float:
	var extra := maxi(0, owned_count(wi) - (2 * HOME + 1))
	return float(g.price(250.0 * pow(g.db.rank(wi) + 1.0, 1.3) * (1.0 + g.fmod("claim_cost")), 1.55, extra)) * _cm(wi)

func _cm(wi: int) -> float:
	return g.colonies.cost_mult(wi) if g.get("colonies") != null else 1.0

func outpost_cost(wi: int) -> float:
	var depot := float(g.db.struct_by_key["depot"].cost)
	return float(g.price(depot * 2.5 * pow(g.db.rank(wi) + 1.0, 0.6) * (1.0 + g.fmod("outpost_cost")), 1.0, 0)) * _cm(wi)

## Why a sector cannot be claimed right now ("" when it can).
func claim_lock(wi: int, k: int) -> String:
	if owner(wi, k) == PLAYER:
		return "Already yours"
	if owner(wi, k) != "":
		return "Held by the " + str(g.factions.def(owner(wi, k)).get("name", "another faction"))
	if g.get("colonies") != null:
		if not g.colonies.in_reach(wi, k):
			return "Outside your influence: border a sector you own" + ("" if g.colonies.stage(wi) > 0 else ", or open a station here")
	elif not borders_owned(wi, k):
		return "Must border a sector you own"
	if float(g.S.credits) < claim_cost(wi):
		return "Not enough credits"
	return ""

func claim(wi: int, k: int) -> bool:
	if claim_lock(wi, k) != "":
		return false
	var paid := claim_cost(wi)
	g.S.credits = float(g.S.credits) - paid
	if g.get("goals") != null:
		g.goals.on_claim(paid)
	var s: Dictionary = sectors(wi)[k]
	s.owner = PLAYER
	s.stage = 1
	s["claimed"] = float(g.S.play_time)
	if wi == int(g.S.current):
		var p := centre(wi, k, float(g.rocks.ring(wi).w) * 0.5 + 40.0)
		g.notify("Sector %d claimed: vehicles will now work it" % (k + 1), OWNER_COL[PLAYER])
		g.audio.play("build", p)
	return true

func has_outpost(wi: int, k: int) -> bool:
	for b in g.S.worlds[wi].structures:
		if int(b.get("outpost", -1)) == k:
			return true
	return false

func outpost_lock(wi: int, k: int) -> String:
	if not owned(wi, k):
		return "Claim the sector first"
	if bool(sectors(wi)[k].home):
		return "The station already serves this sector"
	if has_outpost(wi, k):
		return "Outpost built"
	if float(g.S.credits) < outpost_cost(wi):
		return "Not enough credits"
	return ""

func build_outpost(wi: int, k: int) -> bool:
	if outpost_lock(wi, k) != "":
		return false
	g.S.credits = float(g.S.credits) - outpost_cost(wi)
	var pos := centre(wi, k)
	g.S.worlds[wi].structures.append({"key": "depot", "p": pos, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": g.time, "outpost": k})
	sectors(wi)[k].stage = 2
	if wi == int(g.S.current):
		g.notify("Mining outpost built in sector %d" % (k + 1), OWNER_COL[PLAYER])
		g.audio.play("build", pos)
		g.fx_explosion(pos, 26.0, -1)
	g.industry.refresh_needed()
	return true

# ------------------------------------------------------------------ drawing

## Sector borders, ownership bands and claim beacons on the ring.
func draw(d, wi: int):
	var ci: CanvasItem = d.ci
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var rin := float(rg["in"])
	var rout := float(rg.out)
	var px := 1.0 / maxf(0.05, float(g.zoom))
	var secs := sectors(wi)
	var far := float(g.zoom) < 0.35
	for k in range(SECTORS):
		var s: Dictionary = secs[k]
		var a0 := mid_angle(k) - width() * 0.5
		# border tick across the band
		var b0 := c + Vector2.from_angle(a0) * (rin - 30.0)
		var b1 := c + Vector2.from_angle(a0) * (rout + 30.0)
		if not d.behind((b0 + b1) * 0.5):
			ci.draw_line(b0, b1, Color(0.7, 0.8, 0.95, 0.18), 2.0 * px)
		# ownership band just outside the ring
		var mine := str(s.owner) == PLAYER
		var col: Color = OWNER_COL[str(s.owner)] if OWNER_COL.has(str(s.owner)) else g.factions.color(str(s.owner))
		col.a = 0.55 if mine or str(s.owner) != "" else 0.18
		var steps := 16
		for i in range(steps):
			var gap := 0.0 if str(s.owner) != "" else 0.08
			var t0 := a0 + width() * (float(i) + gap + (0.02 if i == 0 else 0.0)) / steps
			var t1 := a0 + width() * (float(i) + 1.0 - gap - (0.02 if i == steps - 1 else 0.0)) / steps
			var p0 := c + Vector2.from_angle(t0) * (rout + 24.0)
			var p1 := c + Vector2.from_angle(t1) * (rout + 24.0)
			if not d.visible((p0 + p1) * 0.5, 60.0) or d.behind((p0 + p1) * 0.5):
				continue
			if str(s.owner) != "" or i % 2 == 0:
				ci.draw_line(p0, p1, col, (5.0 if str(s.owner) != "" else 2.5) * px)
		var tag := c + Vector2.from_angle(mid_angle(k)) * (rout + 70.0 * maxf(1.0, px * 0.6))
		if far and not d.behind(tag) and not g.title_up():
			var held := str(s.owner) != "" and not mine
			var name := "SECTOR %d  %s" % [k + 1, "HOME" if bool(s.home) else ("YOURS" if mine else (str(g.factions.def(str(s.owner)).short).to_upper() if held else "OPEN"))]
			var fs := maxi(16, int(roundf(13.0 * px)))
			ci.draw_string(d.font(), tag - Vector2(d.font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, 0.95))
		if mine and not bool(s.home) and not voxel_ok("vx_struct_beacon"):
			draw_beacon(d, wi, k, px)

func draw_beacon(d, wi: int, k: int, px: float):
	var rg: Dictionary = g.rocks.ring(wi)
	var p := centre(wi, k, float(rg.w) * 0.5 + 40.0)
	if not d.visible(p, 40.0) or d.behind(p):
		return
	var ci: CanvasItem = d.ci
	var sc := maxf(1.0, px * 0.5)
	var dir := Vector2.from_angle(mid_angle(k))
	var side := dir.orthogonal()
	# pylon: gunmetal mast with white and orange bands, pulsing light on top
	var base := p - dir * 14.0 * sc
	var top := p + dir * 14.0 * sc
	ci.draw_line(base - side * 7.0 * sc, base + side * 7.0 * sc, Color("#4a5260"), 5.0 * sc)
	ci.draw_line(base, top, Color("#5b6472"), 5.0 * sc)
	ci.draw_line(base + dir * 6.0 * sc, base + dir * 11.0 * sc, Color("#e8e4da"), 6.0 * sc)
	ci.draw_line(base + dir * 12.0 * sc, base + dir * 17.0 * sc, OWNER_COL[PLAYER], 6.0 * sc)
	var pulse := 0.5 + 0.5 * sin(float(g.time) * 3.0 + k)
	ci.draw_circle(top, (5.0 + pulse * 5.0) * sc, Color(1.0, 0.6, 0.24, 0.18 + pulse * 0.2))
	ci.draw_circle(top, 3.0 * sc, Color("#ffd9a0"))

func beacon_pos(wi: int, k: int) -> Vector2:
	return centre(wi, k, float(g.rocks.ring(wi).w) * 0.5 + 40.0)

func voxel_ok(name: String) -> bool:
	return g.vworld != null and g.vworld.layer.has_sprite(name)

## Voxel beacons in claimed sectors (when the voxel layer is on).
func draw_voxel(v, wi: int):
	if not v.has_sprite("vx_struct_beacon"):
		return
	var secs := sectors(wi)
	for k in range(SECTORS):
		if str(secs[k].owner) == PLAYER and not bool(secs[k].home):
			var p := beacon_pos(wi, k)
			if g.drawer.visible(p, 60.0) and not g.drawer.behind(p):
				v.put("vx_struct_beacon", p, mid_angle(k))
				for l in v.anchor("vx_struct_beacon", "lamp", p, mid_angle(k)):
					v.add_light(l, 8.0, 50.0, OWNER_COL[PLAYER], 0.6 + 0.4 * sin(float(g.time) * 3.0 + k))
