extends RefCounted
## Authored pixel-art sprite library.
##
## Every ship, vehicle and structure is an individually drawn pixel grid. Grids
## list the TOP half of a sprite plus its centre row (last row); the bottom half
## is mirrored. Ships face +X. A shading pass adds a 1px outline, top-light
## highlights and a darker underside so all sprites share one lighting model.
##
## Legend:
##  .  empty            h  hull             H  hull highlight     n  hull panel/shadow
##  a  accent           A  accent dark      c  canopy             C  canopy glint
##  e  engine housing   E  nozzle (flame anchor)                  g  cargo container
##  G  container shade  w  weapon housing   W  muzzle (beam anchor)
##  l  light (blink anchor)                 y  hazard yellow      k  hazard dark
##  m  machinery        M  machinery dark   s  solar cell         S  solar frame
##  d  bay hatch (launch anchor)            r  radiator fin       o  outline
##  x  glow core (pulses with activity)     q  glass dome

const PX := 2.0 # world units per sprite pixel; shared by every sprite (consistent scale)

const SHIPS := {
"prospector":[
"......aa..............",
".....nhha.............",
"..eenhhhhh............",
"EeennhhhhhhhhwW.......",
"Eeehhhgghhhhhhhhh.....",
".eehhhgghhhhhhcCchhhW."],
"mule":[
"..gggggg.ggggg..........",
".gGGGGGG.GGGGGg.........",
".nhhhhhhhhhhhhhhha......",
"Eehhnnhhhhhhhhhhhhh.....",
"Eehhhhhhnnhhhhhhhhhhw...",
"Eehhyykhhhhhhhhhhccchhh.",
".ehhhhhhhhhhhhhhhcCchhhW"],
"sparrow":[
"......a...........",
".....nha..........",
"....nhhha.........",
"..eehhhhhha.......",
"Eeehhhhhhhhhhh....",
".eehhhhhhhccChhhW."],
"pilgrim":[
".....aaaa.............",
"....nhhhhn............",
"..eehhddhhhh..........",
"EeehhhddhhhhhhH.......",
"Eeehhhhhhhhhhhhhhw....",
".eehhhhhhhhhhhcCchhhW."],
"cutter":[
"................hhhhhw...",
"..............nhhmmmhhW..",
"......aaa...nhhh.........",
"..eeennhhhhhhhh..........",
"EeeehhhhhhhhhhhhH........",
"Eeeehhhhhhnhhhhhhhh......",
".eeehhhhhhnhhhhhccChhhhh."],
"nomad":[
"........aaaa..................",
"....gggnhhhhhn................",
"..eegGGnhhhhhhhw..............",
"Eeeehhhhhhhhhhhhhhw...........",
"EeeehhnnhhhhhhhhhhhhhH........",
"Eeeehhhhhhgggghhhhhhhhhh......",
".eeehhhhhhgGGghhhhhhhcCchhhhW."],
"packhorse":[
"...ggggg.ggggg.ggggg..............",
"...gGGGg.gGGGg.gGGGg..............",
"...ggggg.ggggg.ggggg..............",
"..eennnnnnnnnnnnnnnnnhh...........",
"EeehhhhhhhhhhhhhhhhhhhhhhH........",
"EeehhyykyykyykyykhhhhhhhhhhhhH....",
".eehhhhhhhhhhhhhhhhhhhhhhhhccChhW."],
"kestrel":[
"..............aaa.........",
"..........nhhhhhhwwW......",
"........nhhhhhh...........",
"..eeennhhhhhh.............",
"EeeehhhhhhhhhhhhH.........",
".eeehhhhhhhhhhhhhhhccChhW."],
"forge":[
"......r.r.r.r.r.....................",
".....rrrrrrrrrrr....................",
"....nhhhhhhhhhhhhn..................",
"..eenhhhhhhhhhhhhhhhw...............",
"EeeehhhhmmmmmmhhhhhhhhW.............",
"EeeehhhhmxxxxmhhhhhhhhhhhH..........",
"EeeehhhhmmmmmmhhhhhhhhhhhhhhhH......",
".eeehhhhhhhhhhhhhhhhhhhhhhhccChhhhhW."],
"tender":[
"..........l.........................",
"..........a.........................",
"....eehhhhhhhhhhhhn.................",
"...nnhhhhddhhhhddhhhhh..............",
"EeehhhhhhddhhhhddhhhhhhhhhH.........",
"Eeehhnhhhhhhhhhhhhhhhhhhhhhhhw......",
"Eeehhnhhhhhhhhhhhhhhhhhhhhhhhhhh....",
".eehhhhhhhyykyykhhhhhhhhhhhcCchhhhW."],
"lodestar":[
"........................aaaaaa....",
".....................aaA......Aa..",
"....eehhhhhhhhhhhhhhha..........a.",
"..eehhhhhhhhhhhhhhhhhhA..........A",
"EeehhhgggggghhhhhhhhhhA..........A",
"EeehhhgGGGGghhhhhhhhhhhhhhh......x",
".eehhhhhhhhhhhhhhhhhhhccChhhhhhhxx"],
"seeker":[
"..........l.....................",
"..........a.....................",
"........aaaaa...................",
"...........h....................",
"..eeeehhhhhhhhh.................",
"Eeeeehhhhhhhhhhhhhhhhhh.........",
".eeeehhhhhhhhhhhhhhhhhhccCChhhqW"],
"dreadminer":[
"...........yk.yk.yk.yk.yk.yk....................",
"........nhhhhhhhhhhhhhhhhhhhhhn.................",
"......eenhhhhhhwwhhhhhhhwwhhhhhhhn..............",
"....eeennhhhhhhwWhhhhhhhwWhhhhhhhhhh............",
"EEeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH.........",
"EEeeeeehhhggggggghhhhggggggghhhhhhhhhhhhh.......",
"EEeeeeehhhgGGGGGghhhhgGGGGGghhhhhhhhhhhhhhhh....",
"EEeeeeehhhggggggghhhhgggggggghhhhhhhhhhhhhhhhh..",
".eeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhccCchhhhwwwW"],
"leviathan":[
"......gggggg.gggggg.gggggg.gggggg.gggggg....................",
"......gGGGGg.gGGGGg.gGGGGg.gGGGGg.gGGGGg....................",
"......gggggg.gggggg.gggggg.gggggg.gggggg....................",
"....eennnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnhhhh...............",
"..eeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH.............",
"EEeeeehhyykyykyykyykyykyykyykyykyykyykyykhhhhhhhhhH.........",
"EEeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH.....",
".EeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhccCchhhhhW."],
"bastion":[
".........wwW..........wwW...........................",
"........nwwwn........nwwwn..........................",
"......nnhhhhhnnnnnnnnhhhhhnnnnnnn...................",
"....eehhhhhhhhhhhhhhhhhhhhhhhhhhhhhh................",
"..eeehhhhhhhyykyykyykhhhhhhhhhhhhhhhhhH.............",
"EEeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH.........",
"EEeeehhhhhmmmmmmmhhhhhhhhhhhwwWhhhhhhhhhhhhhhhH.....",
"EEeeehhhhhmxxxxxmhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh...",
".EeeehhhhhmmmmmmmhhhhhhhhhhhhhhhhhhhhhhhhhhccCchhhhW"],
"monarch":[
"..........l...........l.................................",
"..........a...........a.................................",
".......nnhhhhhhhhhhhhhhhhhhhhhhhhhhhn...................",
".....eehhhhddhhhhddhhhhddhhhhddhhhhhhhhn................",
"...eeeehhhhddhhhhddhhhhddhhhhddhhhhhhhhhhhh.............",
"EEeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH.........",
"EEeeeeehhyykyykyykyykyykyykyykyykhhhhhhhhhhhhhhhhhw.....",
"EEeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh...",
".EeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhccCchhhhhW"],
"wraith":[
"........................aa......",
".....................aaAA.......",
"..................aaAAh.........",
"...........aaaaaAAhhh...........",
"....eeeAAAAhhhhhhhhh............",
"EeeeehhhhhhhhhhxhhhhhH..........",
".eeeehhhhhhhhhxxxhhhhhhhcCchhhW."],
"eclipse":[
"....................aaaaa...............",
"...............aaaAAhhhhAa..............",
"............aaAAhhhh.....a..............",
"..........aAAhhhh.......................",
"......eeeAhhhhhhh.......................",
"...eeeehhhhhhhhhhhhhh...................",
"EEeeeehhhhhhxxhhhhhhhhhhhH..............",
".EeeeehhhhhxxxxhhhhhhhhhhhhhhhhcCChhhhhW"],
"paragon":[
"........................aa..............................",
".......................aAAh.............................",
"......................aAhhhw............................",
".....................aAhhhhhwW..........................",
"..........eeennhhhhhhhhhhhhhhh..........................",
"......eeeehhhhhhhhhhhhhhhhhhhhhhhhhh....................",
"..EEeeeehhhhhhhggggghhhhhhhhhhhhhhhhhhhhhH..............",
"EEEEeeeehhhhhhhgGGGGhhhhxxhhhhhhhhhhhhhhhhhhhhH.........",
".EEEeeeehhhhhhhhhhhhhhhxxxxhhhhhhhhhhhhhhhhhhhhhcCChhhhW"],
"worldbreaker":[
"........................................................mmmmmmmm........",
"......................................................mmMMMMMMmmmW......",
"................yk.yk.yk.yk.yk.yk...................mmMM..............",
"............nnhhhhhhhhhhhhhhhhhhhhhhhhn...........mMM.................",
"........eeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhn.......mM...................",
".....eeeeeehhhhhhwwWhhhhhhhhhhhwwWhhhhhhhhhhhn..mM....................",
"EEEeeeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhmM.....................",
"EEEeeeeeeehhhmmmmmmmmhhhhhhhhhhhhhhhhhhhhhhhhhhhmmm...................",
"EEEeeeeeeehhhmxxxxxxmhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH...............",
"EEEeeeeeeehhhmmmmmmmmhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH...........",
".EEeeeeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhccCchhhhhxxxW.."],
# ---------------------------------------------------------------- vehicles
"drone":[
".a...a...",
"nhn.nhn..",
".ehhhhh..",
"EehhcchhW"],
"tanker":[
"....yk.yk....",
"..nnhhhhhn...",
".EehqqqqhhA..",
"EeehqqqqhhhaW",
"EeehqqqqnhhcC"],
"tug":[
"..yk.yk.yk........",
".nhhhhhhhhhhn.....",
".EehhhhhhhhhhmM...",
"EeehnnnnnnhhhhmM..",
"EeehhhhhhhhhhhcCmm",
"EeehhhyykhhhhhcCmx"],
"collector":[
"......aa..",
"..nhhh..a.",
".Eehhhgga.",
"EeehhhggcW"],
"robot":[
"m.....m.....",
".m...m......",
"..mhhhhm....",
".EhhyhhhhmM.",
"EehhyhhcchmW"],
"shuttle":[
"..nnnnnnnn......",
".ehgggggghhh....",
"Eehgggggghhhhh..",
"EehnnnnnnhhhccCW"],
"barge":[
"....yk.yk.............",
"..eehhhhhhhhhh........",
".EehggggggnhhhhmM.....",
"EeehgGGGGgnhhhhhhmw...",
"EeehggggggnhhhhcChhwwW"],
"freighter":[
"....gggggg.gggggg.gggggg............",
"....gGGGGg.gGGGGg.gGGGGg............",
"..eennnnnnnnnnnnnnnnnnnnnnhh........",
"EeehhhhhhhhhhhhhhhhhhhhhhhhhhhH.....",
"EeehhyykyykyykyykyykyykhhhhhhhhhH...",
".eehhhhhhhhhhhhhhhhhhhhhhhhhhhcCchhW"],
"crusher":[
"......................MMMM........",
"..........yk.yk.yk...MmmmmM.......",
".....eehhhhhhhhhhhhhhMmMMmM.......",
"..eeehhhhhhhhhhhhhhhhMmmmmMmmm....",
"EEeeehhhgggggghhhhhhhhMMMMmMMMm...",
"EEeeehhhgGGGGghhhhhhhhhhhhhmxxxm..",
".EeeehhhggggggghhhhhhhhhcChhmxxxmW"],
"carrier":[
"............l...............l.....................",
"............a...............a.....................",
"......nnhhhhhhhhhhhhhhhhhhhhhhhhhhn...............",
"....eehhhhddddhhhhhhddddhhhhhhhhhhhhn.............",
"..eeeehhhhddddhhhhhhddddhhhhhhhhhhhhhhh...........",
"EEeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH........",
"EEeeeehhyykyykyykyykyykyykhhhhhhhhhhhhhhhhhhw.....",
".EeeeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhcCchhhhhhW"],
"refinery":[
"........m...m...m.................",
".......mxm.mxm.mxm................",
".......mmm.mmm.mmm................",
"....eehhhhhhhhhhhhhhhhn...........",
"..eeehhhhhhhhhhhhhhhhhhhhh........",
"EEeeehhgggggghhhhhhhhhhhhhhhH.....",
".EeeehhgGGGGghhyykyykhhhhhhhcChhhW"],
"excavator":[
".........................................mmmmm..........",
"......................................mmmMMMMMm.........",
"...................................mmmM.......mW........",
"................................mmmM...................",
"......yk.yk.yk.yk.yk.........mmmM.....................",
"....eenhhhhhhhhhhhhhhhhhhhhmmM........................",
"..eeeehhhhhhhhhhhhhhhhhhhhhhhhhn......................",
"EEeeeehhhgggggggghhhhhhhhhhhhhhhhhhH..................",
"EEeeeehhhgGGGGGGghhhhhhhhhhhhhhhhhhhhhH...............",
".EeeeehhhggggggggghhhhhhhhhhhhhhhhhhhcChhhhhmmmmmmmmmmW"],
"deeprobot":[
"m......m.....",
".m....m......",
"..mhhhhhm....",
".EhhyhhhhmMM.",
"EehhyhhcchmMMW"],
"titan":[
"mm........mm.......",
"..mm....mm.........",
"....mhhhhhhm.......",
"..eehhhhhhhhhmmM...",
".EehhyykyykhhhmMM..",
"EeehhhhhhhhhcchmMMW"],
"platform":[
"......................ss.ss.ss..............................",
"......................ss.ss.ss..............................",
"......................SSSSSSSS..............................",
".........................hh.................................",
".......................nhhhhn...............................",
"..................mmmnhhhhhhhhnmmm..........................",
"................mmM..hhhhhhhhhh..Mmm........................",
"...............mM...nhhggggghhhn...Mm.......................",
"..............mM....hhhgGGGGghhhh....Mm.....................",
".............mW....nhhhhhhhhhhhhhn....Wm....................",
"...ssSl............hhhhhhxxhhhhhhh............lSss..........",
"...ssSShhhhhhhhhhhhhhhhhxxxxhhhhhhhhhhhhhhhhhhSSss..........",
"...ssSl.......yk...hhhhhhxxhhhhhhh....yk......lSss.........."],
"hauler":[
"...gggggg.gggggg.gggggg.gggggg..........",
"...gGGGGg.gGGGGg.gGGGGg.gGGGGg..........",
"...gggggg.gggggg.gggggg.gggggg..........",
"..eennnnnnnnnnnnnnnnnnnnnnnnnnnnnh......",
"EeehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhH....",
".eehhhhhhhhhhhhhhhhhhhhhhhhhhhhhhcCchhW."],
}

## Structures (top-down, mirrored vertically).
const BUILDINGS := {
"station":[
"..............l...l...l...............",
"..............sssssssss...............",
"..............sSsSsSsSs...............",
"..............sssssssss...............",
"..................h...................",
"..................h...................",
"...........nnhhhhhhhhhhhnn............",
".........nhhhhhyykyykyhhhhhn..........",
"........nhhgggghhhhhhhgggghhn.........",
".......nhhhgGGGhhqqqhhhGGGghhhn.......",
"......nhhhhhhhhhqqqqqhhhhhhhhhhn......",
"l..mmhhhhhhhhhhqqCqqqhhhhhhhhhhhmm..l.",
"hhhhhhhhhhhhhhhqqqxqqhhhhhhhhhhhhhhhhh"],
"crusher":[
"..x..................x..",
".mxm................mxm.",
".mmm.nhhhhhhhhhhhhn.mmm.",
".mhmnhHHHHHHHHHHHHhnmhm.",
".mhmhhkddddddddddkhhmhm.",
".mhmhykddddddddddkyhmhm.",
".mhhhhkddddddddddkhhhhm.",
"nhhhhykddddddddddkyhhhhn",
"hhgghhkddddddddddkhhgghh",
"hgGGhhhkddddddddkhhhGGgh",
"hhhhhhhhkddddddkhhhhhhhh",
"nhlhhhhhhkddddkhhhhhhlhn",
".nhhhhhhhmmmmmmhhhhhhhn.",
"..nnnnnnnmMMMMmnnnnnnn..",
"........mMddddMm........",
"........mMddddMm........",
"........kykykyky........"],
"depot":[
"...l........l...",
"..hhhhhhhhhhhh..",
".hggggGgggggGhh.",
".hgGGGGgGGGGGgh.",
".hhhhhhhhhhhhhh.",
"hhggggGgggggGghh",
"hhgGGGGgGGGGGghh",
"yhhhhhhhhhhhhhhy",
"khhhhhhqqhhhhhhk"],
"refinery":[
"....mxm....mxm....",
"....mmm....mmm....",
"....mmm....mmm....",
"..nhhhhhhhhhhhhn..",
".nhhmmmmhhmmmmhhn.",
".hhhmxxmhhmxxmhhh.",
"lhhhmmmmhhmmmmhhhl",
"hhhhhhhhyykhhhhhhh",
"hggggghhhxxhhggggh"],
"factory":[
"......l........l......",
"....mmmmmm..mmmmmm....",
"...nhhhhhhhhhhhhhhn...",
"..nhhmmhhmmhhmmhhmhn..",
"..hhhmMhhmMhhmMhhmMh..",
"..hhhhhhhhhhhhhhhhhh..",
"mmhhyykyykyykyykyyhhmm",
"mMhhhhhhhhxxhhhhhhhhMm",
"mMhhgggggxxxxgggggghMm"],
"dronefab":[
"..l..........l..",
".nhhhhhhhhhhhhn.",
"nhhkkkkhhkkkkhhn",
"hhkyyyykkyyyykhh",
"hhkyddykkyddykhh",
"hhkyyyykkyyyykhh",
"hhhkkkkhhkkkkhhh",
"hhhhhhhhhhhhhhhh",
"hhhhhhqqqqhhhhhh"],
"power":[
"ssssss.ssssss.ssssss.",
"sSsSss.sSsSss.sSsSss.",
"ssssss.ssssss.ssssss.",
"SSSSSSSSSSSSSSSSSSSS.",
"........hhhhh........",
"......nhhhhhhhn......",
"..l..nhhmxxxmhhn..l..",
"hhhhhhhhmxxxmhhhhhhhh",
"hhhhhhhhmxxxmhhhhhhhh"],
"lab":[
".......l.......",
".......a.......",
".......a.......",
".....aaAaa.....",
"...nhhhhhhhn...",
"..nhhqqqqqhhn..",
".nhhqqqCqqqhhn.",
"lhhhqqqqqqqhhhl",
"hhhhqqqxqqqhhhh"],
"shipyard":[
"m.........l.........l..........m",
"mmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmm",
"m.......M.......M.......M......m",
"m.......M.......M.......M......m",
"m..............................m",
"m......yk.yk.yk.yk.yk.yk.......m",
"mhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhm",
"mhhnnnnnnnnnnnnnnnnnnnnnnnnnnhhm",
"mhhn........................nhhm",
"mhhn........................nhhm"],
"terminal":[
"......l....l......",
"....aaaaaaaaaa....",
"...aA........Aa...",
"..aA..........Aa..",
".aA....hhhh....Aa.",
".a....hhgghh....a.",
"la...hhgGGghh...al",
"a....hhhhhhhh....a",
"a...hhhhxxhhhh...a"],
"tradeport":[
"..........l....l..........",
".......aaaaaaaaaaaa.......",
".....aaA..........Aaa.....",
"....aA...ssssssss...Aa....",
"...aA....sSsSsSss....Aa...",
"..aA....nhhhhhhhhn....Aa..",
".la....nhhgggggghhn....al.",
".a....nhhhgGGGGghhhn....a.",
"a.....hhhhhhxxhhhhhh.....a",
"a.....hhhhhxxxxhhhhh.....a"],
}

## Equipment overlays: small authored parts placed on hull hardpoints.
const PARTS := {
"pod":["gggg","gGGg","gggg"],
"pod_big":["gggggg","gGGGGg","gGGGGg","gggggg"],
"turret":[".ww.","wwwW",".ww."],
"radiator":["r.r.r","rrrrr"],
"antenna":["..a","..a","aaa"],
"dish":[".aa.","a..a",".hh."],
"nacelle":["eehhh","Eehhh","eehhh"],
"bay":["kyyk","kddk"],
"ring":[".aa.","a..a","a..a",".aa."],
"jacket":["yk","ky"],
}

const BASE := {
	"h": Color("#8fa3b5"), "H": Color("#d6e6ee"), "n": Color("#5b6d80"),
	"c": Color("#2f88a8"), "C": Color("#b8f6ff"), "q": Color("#3a6f99"),
	"e": Color("#3d4655"), "E": Color("#20242c"),
	"g": Color("#c99a4e"), "G": Color("#8a6232"),
	"w": Color("#5d6470"), "W": Color("#e8f0ff"),
	"l": Color("#ff5f5f"), "y": Color("#f2c84b"), "k": Color("#2a2c33"),
	"m": Color("#7d7265"), "M": Color("#4d463e"),
	"s": Color("#2d5fae"), "S": Color("#9aa7b8"),
	"d": Color("#1b1f27"), "r": Color("#d06a4a"), "x": Color("#ffd27a"),
	"o": Color("#11161f"),
}

## Hull palettes per tier: civilian light grey, commercial steel, industrial
## warm grey, capital gunmetal, exotic dark violet.
const TIER_HULL := [Color("#9fb2c2"), Color("#8b9fb3"), Color("#a39a8e"), Color("#6f7d8c"), Color("#4b4266"), Color("#7c8a99")]

static func _shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)

## Build a sprite from a half-grid. Returns {tex, anchors, w, h}.
static func build(rows: Array, hull: Color, accent: Color, mirror: bool = true) -> Dictionary:
	var full: Array = rows.duplicate()
	if mirror:
		for i in range(rows.size() - 2, -1, -1):
			full.append(rows[i])
	var w := 0
	for r in full:
		w = maxi(w, r.length())
	var h := full.size()
	var pad := 1
	var img := Image.create(w + pad * 2, h + pad * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := rows.size() - 1 if mirror else h / 2
	var anchors := {"E": [], "W": [], "l": [], "d": [], "x": []}
	var pal := BASE.duplicate()
	pal["h"] = hull
	pal["H"] = hull.lightened(0.45)
	pal["n"] = _shade(hull, 0.66)
	pal["a"] = accent
	pal["A"] = _shade(accent, 0.62)
	var solid := {}
	for y in range(h):
		var row: String = full[y]
		for x in range(row.length()):
			var ch := row[x]
			if ch == ".":
				continue
			solid[Vector2i(x, y)] = ch
	for key in solid:
		var p: Vector2i = key
		var ch: String = solid[p]
		var col: Color = pal.get(ch, hull)
		if ch in anchors:
			anchors[ch].append(Vector2(p.x + 0.5 - w / 2.0, p.y + 0.5 - h / 2.0))
		# lighting: top edge lit, underside darker, hull fill gets panel dither
		if ch in ["h", "g", "m", "a", "e", "w", "y"]:
			if not solid.has(p + Vector2i(0, -1)):
				col = col.lightened(0.22)
			elif not solid.has(p + Vector2i(0, 1)):
				col = _shade(col, 0.7)
			if p.y > center:
				col = _shade(col, 0.82)
			if ch == "h" and (p.x + p.y * 3) % 11 == 0:
				col = _shade(col, 0.9)
		img.set_pixel(p.x + pad, p.y + pad, col)
	# outline
	var outline := BASE["o"] as Color
	for y in range(h + pad * 2):
		for x in range(w + pad * 2):
			if img.get_pixel(x, y).a > 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d - Vector2i(pad, pad)
				if solid.has(q):
					img.set_pixel(x, y, outline)
					break
	return {"tex": ImageTexture.create_from_image(img), "anchors": anchors, "w": w + pad * 2, "h": h + pad * 2, "img": img}

## Exhaust flame frames: 3 authored frames, length grows with throttle.
const FLAME := [
	["Fy", "FFyw"],
	["Fyy", "FFyyw"],
	["Fyyo", "FFFyyw"],
]

static func part(key: String, hull: Color, accent: Color) -> Dictionary:
	return build(PARTS[key], hull, accent, false)
