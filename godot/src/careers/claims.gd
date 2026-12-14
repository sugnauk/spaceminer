extends RefCounted
## Ring sectors: the layout of faction space around each planet.
##
## Each planet's ring is split into SECTORS equal arcs, fixed in space around
## the planet; the belt turns through them. Sector 0 is centred on the arc
## beside the station. A sector is open or held by a faction; the station's
## sector and its two neighbours are home space ("you").
##
## v0.75: you no longer claim sectors, build sector outposts or buy and lease
## them. The late game is your own stations (colonies.gd). Your vehicles work
## any sector no other faction holds, plus plots you have a contract on.
##
## State lives on the world as `w.sectors` and is created lazily.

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

## Vehicles may work this spot: anywhere outside another faction's space,
## or a plot you hold a contract on.
func can_mine(wi: int, p: Vector2) -> bool:
	var k := sector_at(wi, p)
	var o := owner(wi, k)
	return o == "" or o == PLAYER or (g.get("plots") != null and g.plots.has_rights(wi, k))

## Ore still in a sector (rocks and formation layers).
func ore_in(wi: int, k: int) -> int:
	var n := 0
	for r in g.S.worlds[wi].rocks:
		if sector_at(wi, r.p) == k:
			n += int(r.amount)
			for l in r.get("layers", []):
				n += int(l.amount)
	return n

# ------------------------------------------------------------------ drawing

## Sector borders and ownership bands on the ring.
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
			var name := "SECTOR %d  %s" % [k + 1, "HOME" if bool(s.home) else (str(g.factions.def(str(s.owner)).short).to_upper() if held else "OPEN")]
			var fs := maxi(16, int(roundf(13.0 * px)))
			ci.draw_string(d.font(), tag - Vector2(d.font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, 0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, 0.95))

func voxel_ok(name: String) -> bool:
	return g.vworld != null and g.vworld.layer.has_sprite(name)
