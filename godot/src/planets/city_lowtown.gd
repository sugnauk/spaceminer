extends RefCounted
## Lowtown, the one capital with streets of its own (city_form.gd OWN). The
## other capitals share the ground plan of city_gen.gd's three districts; here
## all of it is drawn for this city, on one mag-train line straight through the
## middle with a stop in the heart of each district:
##
##   * the Sink (market): a round pit. Shops stand on five rings that step
##     down to a pool, and the train stops on the bridge over it;
##   * the Lungs: the city's air works, two courts of moss under glass either
##     side of the Windpipe, passed on the train; below them the Stacks, rows
##     of houses with back lanes;
##   * the Ring Docks (port): the stop is the centre, the service counters
##     circle it, and the fourteen pads circle those;
##   * the Bends (food): one street bent like the pipe under a sink, five bends
##     over the line and back, with the places to eat and the Kettle, a pot of
##     soup as big as a house;
##   * the Breaker Yard (show): one open, crooked yard with only ships in it,
##     the sellers along the high ledge on its north side;
##   * Smugglers' Cut: a back lane on foot from the Sink through the Stacks to
##     the docks, and Hull Walk from the docks through the Bends to the yard.
##
## Two steps: ground() works out every tile (level, stairs, surface, what can be
## walked), which is all the pictures from the air need (city_air.gd,
## ground_places.gd); generate() builds the city on it with the same shops,
## counters, houses and street dressing as the others, and returns the same kind
## of map as CityForm.generate(). Everything is in tiles unless it says so.
##
## To draw another city this way: a file like this one and a row in OWN.

const Gen := preload("res://src/planets/surface_gen.gd")
const Depth := preload("res://src/planets/city_depth.gd")
const T := 24.0
const W := 944
const H := 176
const OUT := -1                      # outside the city's outline
const LINE := 90.4                   # the train's row
const BAND := Vector2i(86, 98)       # rows of the flat way it runs along, from and to
const STOPS := {"market": 108.0, "port": 416.0, "food": 628.0, "show": 836.0}
const SINK := Vector2(108, 97)       # middle of the pool
const DOCKS := Vector2(416, 88)
const YARD := Vector2(836, 88)
const AREAS := [{"d": "market", "r": Rect2i(18, 0, 180, 166)}, {"d": "port", "r": Rect2i(310, 0, 206, 166)}, {"d": "food", "r": Rect2i(516, 0, 224, 166)}, {"d": "show", "r": Rect2i(744, 0, 184, 166)}]

# ------------------------------------------------------------------ the Sink

const WIDE := 1.18                   # the pit is this much wider than it is deep
const POOL := 20.0
## Outer radius of each ring (level 1 first) and how far round it you can
## walk, from the east: the rest is housing.
const RINGS := [[34.0, 0.0, 180.0], [47.0, 11.0, 169.0], [59.0, 24.0, 156.0], [71.0, 36.0, 144.0], [84.0, 48.0, 132.0]]
## The shops of each ring: [zone, tiles east of the middle].
const SHOPS := [
	[["rations", -31], ["pharmacy", 31]],
	[["food2", -41], ["decor", 41]],
	[["haulers", -44], ["bots", -13], ["modules", 4], ["law", 44]],
	[["armour", -36], ["guns", -8], ["barber", 36]],
	[["threads", -13], ["helmets", 13]]]
## The stairs down onto each ring: [tiles east of the middle, how wide].
const FLIGHTS := [[[-22, 4], [22, 4]], [[-7, 5], [27, 5]], [[-30, 5], [20, 5]], [[-23, 5], [16, 5]]]

# ------------------------------------------------------------- the Ring Docks

const APRON := Vector2(96, 70)       # half the size of the whole ring
const HUB := Vector2(54, 35)         # and of the round deck in its middle
## Middle of each pad, from the centre: twelve, then the two large ones.
const PADS := [[-73, -22], [-60, -42], [-38, -56], [-12, -60], [14, -60], [39, -55], [-73, 24], [-61, 44], [-39, 58], [-13, 60], [14, 60], [39, 57], [63, -33], [63, 35]]
## The counters: [kind, label, model, solid, west side, back], each in a unit
## of its own facing south.
const COUNTERS := [["sf_contracts", "Contract board", "vx_int_mission_board", Vector2(60, 10), -42, -21], ["sf_med", "Med bay", "vx_int_med_station", Vector2(26, 12), -24, -29],
	["sf_trade", "Ore & salvage buyer", "vx_int_terminal", Vector2(14, 12), 16, -29], ["sf_fab", "Fabricator", "vx_int_craft_bench", Vector2(26, 14), 34, -21],
	["sf_galley", "Galley", "vx_int_galley", Vector2(30, 14), -39, 14], ["sf_outfit", "Outfitter", "vx_int_kiosk_brand", Vector2(14, 12), 31, 14]]
## Freight sheds and dockers' houses between the round deck and the pads: x, y, w, h from the centre.
const SHEDS := [[-56, -34, 17, 8], [-27, -48, 18, 8], [3, -48, 20, 8], [34, -46, 13, 8], [-54, 28, 15, 9], [-27, 44, 17, 6], [6, 45, 18, 6], [34, 36, 14, 10], [-94, -8, 10, 6], [72, -10, 18, 7], [74, 10, 16, 8]]
const ENDS := [333, 499]
const GANGWAYS := [[-33, 5], [-4, 8], [28, 5]]     # stairs up to the north pads and down to the south ones

# ----------------------------------------------------------- the Breaker Yard

const WALL := [Vector2(758, 74), Vector2(780, 42), Vector2(810, 25), Vector2(848, 18), Vector2(884, 27), Vector2(912, 48), Vector2(924, 88), Vector2(912, 118), Vector2(884, 141), Vector2(848, 152), Vector2(810, 144), Vector2(780, 130), Vector2(752, 104)]
const LEDGE := [Vector2(758, 74), Vector2(780, 42), Vector2(810, 25), Vector2(848, 18), Vector2(884, 27), Vector2(912, 48), Vector2(918, 64), Vector2(902, 66), Vector2(886, 52), Vector2(866, 44), Vector2(846, 38), Vector2(826, 41), Vector2(806, 50), Vector2(788, 63), Vector2(770, 78)]
const LOW := [Vector2(736, 128), Vector2(782, 122), Vector2(812, 128), Vector2(842, 124), Vector2(870, 130), Vector2(896, 120), Vector2(936, 114), Vector2(936, 176), Vector2(736, 176)]
const SELLERS := [["outfit", 776, 54], ["outfit2", 793, 42], ["paint", 811, 33], ["systems", 833, 25], ["ordnance", 853, 25], ["gear", 873, 31], ["fleet", 892, 43]]
const HERO := Vector2(840, 68)
## Where the other hulls stand, set down as the breakers left them.
const HULLS := [[788, 78], [802, 64], [817, 78], [863, 78], [874, 60], [888, 74], [906, 80],
	[774, 108], [792, 113], [812, 108], [866, 108], [886, 112], [904, 104], [804, 136], [828, 140], [872, 138]]
## What is being broken up between them: [model, solid (world units), x, y, scale].
const BREAKING := [["vx_ld_wreck_0", Vector2(270, 130), 820, 56, 1.0], ["vx_ld_wreck_1", Vector2(270, 130), 862, 51, 1.0], ["vx_ld_wreck_2", Vector2(270, 130), 839, 112, 1.0], ["vx_ld_wreck_1", Vector2(270, 130), 850, 141, 1.0],
	["vx_ld_hook", Vector2(60, 40), 831, 54, 1.15], ["vx_ld_hook", Vector2(60, 40), 851, 109, 1.15], ["vx_ld_hook", Vector2(60, 40), 839, 137, 1.15],
	["vx_ld_torch", Vector2(70, 40), 810, 58, 1.0], ["vx_ld_torch", Vector2(70, 40), 828, 113, 1.0], ["vx_dw_bow", Vector2(110, 230), 791, 104, 1.0],
	["vx_dw_engine", Vector2(80, 70), 855, 63, 1.0], ["vx_dw_engine", Vector2(80, 70), 824, 65, 1.0], ["vx_dw_reactor_off", Vector2(96, 74), 881, 121, 1.0], ["vx_dw_engine", Vector2(80, 70), 802, 118, 1.0],
	["vx_ld_plates_0", Vector2(130, 40), 877, 74, 1.0], ["vx_ld_sorted", Vector2(100, 28), 797, 84, 1.0], ["vx_dw_gun", Vector2(100, 50), 901, 88, 1.0], ["vx_ld_plates_1", Vector2(130, 40), 816, 119, 1.0],
	["vx_ld_hung", Vector2(170, 60), 830, 103, 1.0], ["vx_dw_reactor_off", Vector2(96, 74), 810, 54, 1.0], ["vx_dw_gun", Vector2(100, 50), 846, 48, 1.0], ["vx_ld_plates_0", Vector2(130, 40), 834, 47, 1.0], ["vx_dw_engine", Vector2(80, 70), 894, 64, 1.0],
	["vx_ld_sorted", Vector2(100, 28), 818, 88, 1.0], ["vx_ld_plates_0", Vector2(130, 40), 814, 137, 1.0]]
const FLOODS := [[808, 70], [826, 78], [855, 79], [870, 66], [881, 82], [782, 104], [802, 104], [824, 108], [856, 106], [877, 107], [896, 108], [816, 131], [862, 134], [882, 133], [851, 47], [823, 47]]
## Worn ways across the yard, from the stop to the stairs and the low end.
const WAYS := [[Vector2(836, 98), Vector2(851, 82), Vector2(862, 62), Vector2(861, 44)], [Vector2(836, 86), Vector2(822, 70), Vector2(810, 62), Vector2(798, 60)], [Vector2(844, 97), Vector2(854, 112), Vector2(844, 128), Vector2(840, 146)],
	[Vector2(851, 84), Vector2(882, 82), Vector2(896, 66)], [Vector2(832, 98), Vector2(816, 104), Vector2(794, 124), Vector2(806, 142)], [Vector2(854, 112), Vector2(876, 116), Vector2(885, 132)]]
const STEPS := [[797, 5], [823, 5], [861, 5], [894, 5], [792, 5], [844, 7], [884, 5]]      # four off the ledge, three to the low end

# ------------------------------------------------- the Lungs (Sink to docks)

## The city's air works: two courts like a pair of lungs either side of the
## Windpipe, the stairs up from the train line; below it the Stacks, rows of
## houses with back lanes between them.
const LUNGS := 254.0
const LOBES := [[Vector2(231, 53), Vector2(17, 25)], [Vector2(277, 53), Vector2(17, 25)]]
const WINDPIPE := [Vector2(254, 86), Vector2(254, 20)]
const BRONCHI := [[Vector2(254, 34), Vector2(231, 42)], [Vector2(254, 34), Vector2(277, 42)], [Vector2(231, 62), Vector2(277, 62)], [Vector2(280, 62), Vector2(303, 62), Vector2(303, 82), Vector2(324, 82)]]
const HIGH_WAY := [Vector2(164, 73), Vector2(182, 66), Vector2(198, 68), Vector2(218, 60)]          # from the Sink's third ring
const STACKS := [[Vector2(222, 98), Vector2(222, 114), Vector2(230, 128), Vector2(226, 146), Vector2(240, 154), Vector2(262, 150), Vector2(276, 154), Vector2(290, 142), Vector2(286, 126), Vector2(292, 112), Vector2(286, 98)], [Vector2(254, 98), Vector2(254, 112), Vector2(248, 124), Vector2(256, 138), Vector2(262, 150)], [Vector2(222, 112), Vector2(254, 109), Vector2(292, 112)], [Vector2(228, 139), Vector2(256, 138), Vector2(289, 141)]]

# --------------------------------------------- the Bends (docks to the yard)

## The food street: one street bent like the pipe under a sink, five bends in
## all, over the train line and back. The Kettle stands in the middle one.
const BENDS := 628.0
const RUNS := [523, 565, 607, 649, 691, 733]          # columns of its straight parts
const TURN := 21.0
const TURNS := [48.0, 122.0, 40.0, 132.0, 44.0]      # the row each bend turns round, north and south of the line in turn
const PIPE := 11.0                   # how wide the street is
const COURTS := [[Vector2(544, 37), Vector2(17, 11)], [Vector2(628, 36), Vector2(20, 19)], [Vector2(712, 33), Vector2(17, 11)], [Vector2(586, 134), Vector2(17, 11)], [Vector2(670, 143), Vector2(17, 13)]]
## The places to eat: [zone, west side, level, from row].
const FOOD := [["cafe", 540, 4, 15], ["noodles", 612, 4, 15], ["bar", 636, 4, 15], ["grill", 708, 4, 15]]
const KETTLE := Vector2(628, 34)
const TABLES := [Rect2i(531, 34, 28, 11), Rect2i(608, 30, 14, 14), Rect2i(635, 30, 14, 14), Rect2i(612, 47, 33, 7), Rect2i(698, 28, 28, 14), Rect2i(573, 126, 28, 17), Rect2i(656, 133, 28, 21)]
const ALLEYS := [[Vector2(544, 42), Vector2(544, 86)], [Vector2(628, 50), Vector2(628, 86)], [Vector2(712, 40), Vector2(712, 86)], [Vector2(586, 98), Vector2(586, 126)], [Vector2(670, 98), Vector2(670, 132)], [Vector2(565, 62), Vector2(607, 62)], [Vector2(649, 62), Vector2(691, 62)]]

# ------------------------------------------------------------------ the lanes

const LANE := 5.0
const CUT := [Vector2(132, 112), Vector2(146, 121), Vector2(148, 136), Vector2(164, 141), Vector2(178, 132), Vector2(190, 135), Vector2(206, 124), Vector2(238, 128), Vector2(262, 122), Vector2(290, 130), Vector2(310, 122), Vector2(338, 118)]
const DRAIN := [Vector2(108, 118), Vector2(106, 136), Vector2(122, 146), Vector2(148, 140)]          # the back ways round the pit's south side
const GUTTER := [Vector2(78, 112), Vector2(64, 119), Vector2(60, 131), Vector2(74, 142), Vector2(92, 140), Vector2(106, 137)]
## Where somebody might lie low, for the street jobs: far ends with two ways to the Sink.
const BACK_ENDS := [Vector2(338, 120), Vector2(348, 124), Vector2(362, 128), Vector2(384, 142), Vector2(416, 138), Vector2(66, 34), Vector2(150, 34), Vector2(108, 20)]
const WALK := [Vector2(496, 122), Vector2(508, 128), Vector2(523, 122), Vector2(548, 116), Vector2(586, 122), Vector2(628, 112), Vector2(670, 122), Vector2(708, 116), Vector2(733, 124), Vector2(746, 124), Vector2(758, 132), Vector2(774, 126)]

static func City():
	return load("res://src/planets/city_gen.gd")

static func Form():
	return load("res://src/planets/city_form.gd")

## The city's outline: three bowls and the necks between them.
static func outline() -> Array:
	var out: Array = []
	for e in [[Vector2(108, 86), Vector2(96, 80)], [Vector2(LUNGS, 86), Vector2(62, 78)], [Vector2(416, 87), Vector2(108, 80)], [Vector2(836, 86), Vector2(98, 80)]]:
		var p := PackedVector2Array()
		for i in range(72):
			p.append(e[0] + Vector2.from_angle(TAU * i / 72.0) * e[1])
		out.append(p)
	out.append(PackedVector2Array([Vector2(170, 74), Vector2(342, 74), Vector2(342, 146), Vector2(340, 158), Vector2(300, 160), Vector2(206, 160), Vector2(150, 162)]))
	out.append(PackedVector2Array([Vector2(160, 26), Vector2(214, 26), Vector2(214, 90), Vector2(160, 90)]))
	out.append(PackedVector2Array([Vector2(294, 30), Vector2(346, 30), Vector2(346, 90), Vector2(294, 90)]))
	out.append(PackedVector2Array([Vector2(484, 34), Vector2(512, 28), Vector2(530, 14), Vector2(558, 14), Vector2(586, 28), Vector2(604, 7), Vector2(652, 7), Vector2(670, 28), Vector2(698, 11), Vector2(726, 11), Vector2(744, 28), Vector2(782, 32),
		Vector2(782, 156), Vector2(724, 156), Vector2(700, 165), Vector2(644, 165), Vector2(628, 148), Vector2(612, 156), Vector2(558, 156), Vector2(540, 156), Vector2(484, 156)]))
	return out

# ================================================================= the ground

## {lv, ramp, surf, open (1: walked on), ins (1: inside the outline), stairs}.
static func ground() -> Dictionary:
	var n := W * H
	var G := {"stairs": []}
	for k in ["lv", "ramp", "surf", "open"]:
		var a := PackedByteArray()
		a.resize(n)
		G[k] = a
	G.ins = Form().mask({"shape": "own", "outline": outline()}, W)
	var wall := _mask([WALL])
	var ledge := _mask([LEDGE])
	var low := _mask([LOW])
	var lv := PackedByteArray()
	lv.resize(n)
	var surf := PackedByteArray()
	surf.resize(n)
	var open := PackedByteArray()
	open.resize(n)
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			var p := Vector2(x + 0.5, y + 0.5)
			var band := y >= BAND.x and y < BAND.y
			if x < 200:
				var q := (p - SINK) / Vector2(WIDE, 1.0)
				var r := q.length() if y < BAND.y else Vector2(q.x, q.y * 1.1).length()
				var l := 0
				while l < 4 and r >= float(RINGS[l][0]):
					l += 1
				lv[i] = (l + 1) if y < BAND.x else (1 if band or (y < 130 and x < 168) else 0)
				if r < POOL and not band:
					surf[i] = 7
					lv[i] = 0
				elif band:
					open[i] = 1
				elif y < BAND.x and r < 84.0:
					var a := rad_to_deg(atan2(-q.y, q.x))
					open[i] = int(a >= float(RINGS[l][1]) and a <= float(RINGS[l][2]))
				elif y >= BAND.y and r < 32.0:
					open[i] = 1
			elif x < 310:                   # the Lungs and the Stacks
				lv[i] = 1 if band else ((3 if y < 79 else 2) if y < BAND.x else 0)
				open[i] = int(band)
				for o in LOBES:
					var k := ((p - o[0]) / o[1] as Vector2).length()
					if k < 1.0 and not band:
						open[i] = 1
						surf[i] = Gen.SURF_CHANNEL if absf(k - 0.68) < 0.03 else (Gen.SURF_PLAZA if k < 0.68 else Gen.SURF_GROUND)      # the water that feeds the moss
			elif x < 516:
				var q := p - DOCKS
				var hub := (q / HUB).length_squared() < 1.0
				lv[i] = 1 if band or hub else (2 if y < BAND.x else 0)
				open[i] = int(band or ((q / APRON).length_squared() < 1.0 and not SHEDS.any(func(b): return Rect2(b[0], b[1], b[2], b[3]).has_point(q))))
				if hub and not band:             # the deck is laid in rings round the stop
					var k := (q / HUB).length()
					surf[i] = Gen.SURF_CHANNEL if absf(k - 0.62) < 0.014 or absf(k - 0.965) < 0.012 else (Gen.SURF_PLAZA if k < 0.62 else Gen.SURF_GROUND)
				elif not band and open[i] == 1 and absf((q / APRON).length() - 0.955) < 0.007:
					surf[i] = Gen.SURF_CHANNEL
			elif x < 740:                   # the Bends
				lv[i] = 1 if band else ((4 if y < 46 else (3 if y < 60 else 2)) if y < BAND.x else 0)
				open[i] = int(band or _in_bends(p))
			else:
				lv[i] = 1 if band else (3 if ledge[i] == 1 or (wall[i] == 0 and y < 76) else (0 if low[i] == 1 else 1))
				open[i] = int(band or wall[i] == 1)
				if wall[i] == 1 and lv[i] < 3:          # burnt ground round what is being cut up
					surf[i] = Gen.SURF_FIELD
					for b in BREAKING:
						if absf(p.y - float(b[3])) < 6.0 and Vector2((p.x - float(b[2])) * 0.75, p.y - float(b[3])).length() < 3.0 + (b[1] as Vector2).x / 75.0 + 0.8 * sin(x * 1.3) + 0.8 * sin(y * 1.7):
							surf[i] = Gen.SURF_SCORCH
							break
			if band:
				surf[i] = Gen.SURF_PLAZA if absf(p.y - LINE) > 1.6 else Gen.SURF_PATH
				if x < 16 or x >= W - 16:
					open[i] = 0
	G.lv = lv
	G.surf = surf
	G.open = open
	_lane(G, DRAIN, -1)
	_lane(G, GUTTER, -1)
	for w in BRONCHI + STACKS + ALLEYS + [WINDPIPE]:
		_lane(G, w, -1, Gen.SURF_GROUND)
	_lane(G, HIGH_WAY, 3, Gen.SURF_GROUND)
	_lane(G, CUT, -1)
	_lane(G, WALK, 0)
	for w in WAYS:
		_lane(G, w, -1, Gen.SURF_PLAZA)
	# stairs: each cuts its own straight piece out of the wall
	for l in range(FLIGHTS.size()):
		for f in FLIGHTS[l]:
			_flight(G, int(SINK.x) + int(f[0]), int(f[1]), l + 1, 12, BAND.x)
	for f in GANGWAYS:
		_flight(G, int(DOCKS.x) + int(f[0]), int(f[1]), 1, 30, BAND.x)
		_flight(G, int(DOCKS.x) + int(f[0]), int(f[1]), 0, BAND.y, 140)
	for x in ENDS:                                     # and at both ends of the ring, from the way in
		_flight(G, x, 5, 1, 60, BAND.x + 1)
		_flight(G, x, 5, 0, BAND.y, 110)
	for k in range(STEPS.size()):
		_flight(G, int(STEPS[k][0]), int(STEPS[k][1]), 1 if k < 4 else 0, 30 if k < 4 else BAND.y, BAND.x if k < 4 else 145)
	for f in [[254, 7, 2, 66, 82], [254, 7, 1, 80, 90], [303, 5, 2, 66, 82]]:   # the Windpipe, and the way on to the docks
		_flight(G, f[0], f[1], f[2], f[3], f[4])
	for x in [222, 254, 286]:                          # and down into the Stacks
		_flight(G, x, 5, 0, BAND.y, 106)
	for x in RUNS:                                     # the Bends climb and fall with every run
		_flight(G, x, 9, 3, 40, 52)
		_flight(G, x, 9, 2, 54, 66)
		_flight(G, x, 9, 1, 78, 90)
		_flight(G, x, 9, 0, BAND.y, 106)
	for x in [544, 628, 712]:                          # the alleys inside them
		_flight(G, x, 7 if x == 628 else 5, 3, 40, 52)
		_flight(G, x, 5, 2, 54, 66)
		_flight(G, x, 5, 1, 78, 90)
	for x in [586, 670]:
		_flight(G, x, 5, 0, BAND.y, 106)
	_flight(G, 146, 5, 0, 118, 140)                   # down into Smugglers' Cut
	_flight(G, 104, 5, 0, 118, 140)
	_flight(G, 60, 5, 0, 118, 140)
	return G

## The street of the Bends: straight runs, half circles joining them, a court in
## every bend.
static func _in_bends(p: Vector2) -> bool:
	for x in RUNS:
		if absf(p.x - x) < PIPE * 0.5 and p.y > 48.0 and p.y < 126.0:
			return true
	for k in range(5):
		var c := Vector2(RUNS[k] + TURN, TURNS[k])
		var beyond := c.y - p.y if k % 2 == 0 else p.y - c.y
		if beyond >= 0.0 and absf(p.distance_to(c) - TURN) < PIPE * 0.5:
			return true
		if beyond < 0.0 and beyond > -14.0 and absf(absf(p.x - c.x) - TURN) < PIPE * 0.5 and absf(p.y - 92.0) > 28.0:
			return true
	return COURTS.any(func(o): return ((p - o[0]) / o[1]).length_squared() < 1.0)

static func _mask(polys: Array) -> PackedByteArray:
	return Form().mask({"shape": "own", "outline": polys.map(func(p): return PackedVector2Array(p))}, W)

## A crooked way through the houses, at one level or (-1) as the ground lies.
static func _lane(G: Dictionary, way: Array, level: int, paving := Gen.SURF_PATH):
	for k in range(way.size() - 1):
		var a: Vector2 = way[k]
		var b: Vector2 = way[k + 1]
		for y in range(int(minf(a.y, b.y) - LANE), int(maxf(a.y, b.y) + LANE) + 1):
			for x in range(int(minf(a.x, b.x) - LANE), int(maxf(a.x, b.x) + LANE) + 1):
				var p := Vector2(x + 0.5, y + 0.5)
				var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				var i := y * W + x
				if d > LANE * 0.5 or int(G.surf[i]) == 7:
					continue
				if level >= 0 and G.open[i] == 0:
					G.lv[i] = level
				G.open[i] = 1
				if int(G.surf[i]) in [Gen.SURF_GROUND, Gen.SURF_FIELD]:
					G.surf[i] = paving

## Stairs w tiles wide round column cx, down onto `low`: the wall is found
## between rows from and to, and made straight for them.
static func _flight(G: Dictionary, cx: int, w: int, low: int, from: int, to: int):
	var y := from
	while y < to and not (int(G.lv[y * W + cx]) == low and int(G.lv[(y - 1) * W + cx]) > low):
		y += 1
	if y >= to:
		push_error("Lowtown: no wall for the stairs at %d" % cx)
		return
	var hi := int(G.lv[(y - 1) * W + cx])
	var x0 := cx - w / 2
	for yy in range(y - 4, y + hi - low + 4):
		for x in range(x0 - 1, x0 + w + 1):
			var i := yy * W + x
			if int(G.surf[i]) == 7 or (yy >= BAND.x and yy < BAND.y):
				continue
			G.lv[i] = hi if yy < y else low
			if x >= x0 and x < x0 + w:
				G.open[i] = 1
	for k in range(hi - low):
		for x in range(x0, x0 + w):
			G.lv[(y + k) * W + x] = hi - 1 - k
			G.ramp[(y + k) * W + x] = 1
	G.stairs.append(Rect2i(x0, y, w, hi - low))

# =================================================================== the city

static func generate(site: Dictionary, form: Dictionary, key: String) -> Dictionary:
	Gen.W = W
	Gen.H = H
	Gen.LEVEL_H = 24.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x51f0
	var G := ground()
	var m := {"w": W, "h": H, "district": "", "joined": true, "whole": true, "biome": Gen.biome_of(site), "style": str(form.get("style", Gen.style_of(site))), "shops": bool(site.get("shops", false)),
		"kind": "city", "beast": "", "form": key, "own": int(site.get("seed", 1)), "liquid": int(form.liquid), "survivors": [], "boss_p": Vector2.ZERO,
		"areas": [], "stops": {}, "lanes": [], "walls": [], "train_y": LINE * T, "focus_city": true, "plan": str(form.own), "names": {"food": "The Bends"}, "back_ends": BACK_ENDS.map(func(p): return p * T), "food_gap": 34.0,
		"giant_spots": [Vector2(76, 17) * T, Vector2(416, 17.5) * T, Vector2(884, 23) * T]}
	for k in ["pads", "npc_zones", "props", "solids", "covers", "kiosks", "ore", "salvage", "lamps", "rooms", "foes", "crates", "npcs", "stamps", "shop_lamps", "shop_stands", "keepers", "displays", "daises", "globes", "fans", "beds", "keep", "streets"]:
		m[k] = []
	m.land = Gen.biomes().of(site)
	if form.has("land"):
		m.land = Gen.biomes().LANDS[str(form.land)]
	m.stairs = G.stairs
	_lay(m, G, site)
	# what every district is there for, before anything is set down round it
	m.keep.append(Rect2(0, (LINE - 1.8) * T, W * T, 3.6 * T))
	for way in [DRAIN, GUTTER, CUT, WALK, HIGH_WAY, WINDPIPE] + BRONCHI + STACKS + ALLEYS:           # the lanes stay open down their middle
		for k in range(way.size() - 1):
			var n := int((way[k] as Vector2).distance_to(way[k + 1]) / 1.5) + 1
			for j in range(n + 1):
				m.keep.append(Rect2(((way[k] as Vector2).lerp(way[k + 1], float(j) / n) - Vector2(1.3, 1.3)) * T, Vector2(2.6, 2.6) * T))
	for d in STOPS:
		_stop(m, d, STOPS[d], LINE, STOPS.keys())
	_line(m)
	_sink(m, G, rng)
	_lungs(m, rng)
	_docks(m, G, site, rng)
	_bends(m, G, rng)
	_yard(m, site, rng)
	var p0: Dictionary = m.pads[0]
	m.train_p = m.stops.port
	m.landing = p0.c
	m.spawn = p0.c + Vector2(float(p0.size) * T * 0.5 + 30.0, 0)
	m.focus = m.train_p
	var open: PackedByteArray = G.open
	Form()._reach(m, open, W)
	_walls(m, open, rng)
	# street furniture, thick in the market, working gear on the apron
	var avoid: Array = City().keep_clear(m)
	for z in [["market", Rect2(14, 14, 190, 116), 1500], ["port", Rect2(320, 18, 192, 140), 900], ["", Rect2(752, 18, 172, 134), 260], ["", Rect2(92, 112, 340, 46), 620], ["market", Rect2(518, 14, 220, 148), 2200], ["", Rect2(208, 28, 96, 52), 260]]:
		m.district = z[0]
		var r: Rect2 = z[1]
		for i in range(int(z[2])):
			var p := r.position + Vector2(rng.randf(), rng.randf()) * r.size
			if open[int(p.y) * W + int(p.x)] == 1 and ((p - DOCKS) / HUB).length_squared() > 1.0:
				City()._fill_one(m, rng, avoid, p * T)
	m.district = ""
	Gen.flora().greens(m, site, City().keep_clear(m))
	# the city round it: wall, houses, country
	Form()._edge(m, form, G.ins, open, W, rng)
	m.built = []
	_skyline(m, G, rng)
	Form()._housing(m, form, [], G.ins, open, W, rng, 12, AREAS)
	_people(m, open, rng)
	Form()._country(m, form, G.ins, W, rng)
	m.areas = AREAS.duplicate(true)
	load("res://src/planets/city_adverts.gd").city(m, form, m.areas, open, W, site)
	m.paving = load("res://src/planets/city_paving.gd").of(site)
	load("res://src/planets/city_wonders.gd").city(m, m.areas, W, site)      # the moon garden, in the pool
	load("res://src/planets/city_wear.gd").city(m, form, open, W, site)
	return m

## How well off a street is (city_wear.gd): the rings by height, the yard's
## ledge best, the lanes and the low aprons worst.
static func wealth(m: Dictionary, t: Vector2i) -> float:
	if t.y >= BAND.x and t.y < BAND.y:
		return 0.55
	var l: int = m.lv[t.y * W + t.x]
	var p := Vector2(t)
	if t.x < 200:
		return [0.1, 0.32, 0.4, 0.5, 0.62, 0.74][clampi(l, 0, 5)]
	if t.x < 310:
		return 0.45 if l > 0 else 0.14
	if t.x >= 516 and t.x < 740:
		return [0.2, 0.4, 0.42, 0.5, 0.6][clampi(l, 0, 4)]
	if t.x < 516:
		return 0.6 if ((p - DOCKS) / HUB).length_squared() < 1.0 else 0.25
	return 0.92 if l >= 3 else (0.6 if l == 1 else 0.28)

## The tiles as the scene wants them, and the open country round the city.
static func _lay(m: Dictionary, G: Dictionary, site: Dictionary):
	var nz := FastNoiseLite.new()
	nz.seed = int(site.get("seed", 5)) + 11
	nz.frequency = 0.035
	var block := PackedByteArray()
	block.resize(W * H)
	var lv: PackedByteArray = G.lv
	var surf: PackedByteArray = G.surf
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			block[i] = int(G.open[i] == 0 or x < Gen.EDGE or x >= W - Gen.EDGE or y >= H - Gen.EDGE)
			if G.ins[i] == 0 and G.open[i] == 0:
				lv[i] = clampi(5 - int((float(y) + nz.get_noise_2d(float(x), float(y)) * 16.0 - 4.0) / 26.0), 0, 5) if y > 8 else 5
				surf[i] = 10
	m.lv = lv
	m.ramp = G.ramp
	m.surf = surf
	m.block = block

## This and the others city_plan.gd borrows go by the city's own width (m.w).
static func _surf(m: Dictionary, r: Rect2i, s: int):
	var w: int = m.w
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			m.surf[y * w + x] = s

static func _prop(m: Dictionary, nm: String, p: Vector2, solid := Vector2.ZERO, sc := 1.0, ang := 0.0, slot := 0):
	Gen._prop(m, nm, p * T, ang, sc, solid, slot)

static func _lamp(m: Dictionary, p: Vector2):
	m.lamps.append(p * T)

# --------------------------------------------------------------- the mag-train

## The stop in the middle of a district: the train on the line, canopies, a
## barrier along the edge and the two kiosks (city_gen.gd _platform()).
static func _stop(m: Dictionary, d: String, x: float, line := LINE, all: Array = []):
	m.solids.append(Rect2((x - 12.2) * T, (line - 1.3) * T, 24.4 * T, 2.5 * T))
	for sx in [-7.0, 7.0]:
		_prop(m, "vx_city_canopy", Vector2(x + sx, line + 2.6))
	for i in range(16):
		var bx := x - 15.0 + 2.0 * i
		if absf(bx - x) > 2.5:
			_prop(m, "vx_city_barrier", Vector2(bx, line + 1.5), Vector2(T, 6))
	var to: Array = (City().DISTRICTS if all.is_empty() else all).filter(func(o): return o != d)
	for i in range(to.size()):
		var kp := Vector2(x + [-4.0, 4.0, 9.0][i], line + 3.6)
		m.kiosks.append({"kind": "sf_train", "to": str(to[i]), "p": kp * T, "label": "Mag-train to the " + City().name_of(m, to[i]), "model": "vx_int_kiosk_brand"})
		_prop(m, "vx_int_kiosk_brand", kp, Vector2(16, 10), 1.2)
		_lamp(m, kp + Vector2(0, 0.6))
	m.stops[d] = Vector2(x, line + 5.2) * T
	m.keep.append(Rect2((x - 16.0) * T, (line - 2.0) * T, 32.0 * T, 9.0 * T))
	m.npc_zones.append(Rect2((x - 15.0) * T, (line + 2.6) * T, 30.0 * T, 3.6 * T))

## Its track lies in the paving, so you can walk over it.
static func _line(m: Dictionary):
	var x := 18.0
	while x < W - 17.0:
		_prop(m, "vx_lt_track", Vector2(x, LINE))
		m.props[-1].append(-6400.0 + LINE)
		x += 4.0
	for e in [[17.0, PI], [W - 17.0, 0.0]]:
		_prop(m, "vx_lt_buffer", Vector2(e[0], LINE), Vector2(20, 50), 1.0, e[1])
		_lamp(m, Vector2(e[0], LINE + 2.0))
	x = 26.0
	var k := 0
	while x < W - 24.0:
		for r in [BAND.x + 0.6, BAND.y - 0.6]:
			if STOPS.values().all(func(s): return absf(s - x) > 18.0):
				City()._post(m, Vector2(x, r) * T)
		x += 9.0
		k += 1

# ------------------------------------------------------------------ the Sink

static func _sink(m: Dictionary, G: Dictionary, rng: RandomNumberGenerator):
	for l in range(SHOPS.size()):
		for s in SHOPS[l]:
			var x0 := int(SINK.x) + int(s[1]) - 4
			var y := _back(G, x0, 8, 8, l + 1, 13)
			if y < 0:
				push_error("Lowtown: no room for %s" % s[0])
				continue
			_shop(m, str(s[0]), x0, y)
	# the bridge and the water's edge
	var water := func(x: int, y: int) -> bool: return int(m.surf[y * W + x]) == 7
	for y in range(BAND.x - 14, BAND.y + 26):
		for x in range(76, 142):
			if not water.call(x, y):
				continue
			if not water.call(x, y - 1):
				_prop(m, "vx_city_rail_y", Vector2(x + 0.5, float(y) - 0.2), Vector2(T, 5), 1.5)
			if not water.call(x, y + 1):
				_prop(m, "vx_city_rail_y", Vector2(x + 0.5, float(y) + 1.1), Vector2(T, 5), 1.5)
			for dx in [-1, 1]:
				if not water.call(x + dx, y):
					_prop(m, "vx_city_rail_y_side", Vector2(x + 0.5 + 0.5 * dx, y + 0.5), Vector2(5, T), 1.5)
	Gen._kiosk(m, "sf_contracts", Vector2(77.0, 101.0) * T, "Contract board", "vx_int_mission_board", Vector2(60, 10))
	Gen._kiosk(m, "sf_fab", Vector2(140.0, 101.0) * T, "Fabricator", "vx_int_craft_bench", Vector2(26, 14))
	# lanterns round the pool, stalls and carts between the shops
	for i in range(26):
		var a := TAU * i / 26.0
		var p := SINK + Vector2(cos(a) * WIDE, sin(a) * (0.91 if sin(a) > 0.0 else 1.0)) * 22.0
		if p.y < BAND.x - 1 or p.y > BAND.y + 1:
			City()._post(m, p * T)
	for l in range(1, 5):
		var r: float = float(RINGS[l - 1][0]) + 1.4
		var deg: float = float(RINGS[l][1]) + 4.0
		while deg < float(RINGS[l][2]) - 3.0:
			var a := deg_to_rad(deg)
			var p := SINK + Vector2(cos(a) * WIDE, -sin(a)) * r
			if int(m.lv[int(p.y) * W + int(p.x)]) == l + 1 and not Depth.near_stair(m, int(p.x), int(p.y), 1):
				City()._post(m, p * T)
			deg += rad_to_deg(8.5 / r)
	var spots: Array = []
	for q in [[-4, -31.5], [6, -31.5], [-37, -16], [37, -16], [-30, -34], [27, -36], [-2, -48.5], [34, -40], [-34, -47], [-2, -60.5], [27, -53], [-27, -60], [0, -72.5], [-26, 18], [27, 19], [-12, 27], [14, 27]]:
		spots.append([SINK.x + q[0], SINK.y + q[1]])
	Depth.stalls(m, rng, spots)

## The first row at or below `from` where w x h tiles from x0 are all open
## ground of one level: a building's back wall.
static func _back(G: Dictionary, x0: int, w: int, h: int, level: int, from: int) -> int:
	for y in range(from, BAND.y + 30):
		var ok := true
		for yy in range(y, y + h):
			for i in range(yy * W + x0, yy * W + x0 + w):
				if G.open[i] == 0 or int(G.lv[i]) != level or G.ramp[i] != 0:
					ok = false
					break
			if not ok:
				break
		if ok:
			return y
	return -1

static func _shop(m: Dictionary, zone: String, x0: int, y0: int):
	_surf(m, Rect2i(x0, y0, Depth.SHOP_W, Depth.SHOP_STAGE), Gen.SURF_DAIS)
	City()._shop(m, zone, float(x0), float(y0))

# ------------------------------------------------------------ the new quarters

## Something large that also keeps off the lanes and the way along the train.
static func _stand(m: Dictionary, nm: String, p: Vector2, solid: Vector2) -> bool:
	var box := Rect2(p * T - solid * 0.5, solid).grow(6.0)
	return not m.keep.any(func(k): return (k as Rect2).intersects(box)) and _try_level(m, nm, p, solid)

## Stalls, trees and seats down both sides of the way along the train.
static func _verge(m: Dictionary, from: int, to: int):
	var Plan = load("res://src/planets/city_plan.gd")
	for k in 2:
		var i := k * 3
		for x in range(from + k * 2, to, 5):
			var e: Array = Plan.VERGE[i % Plan.VERGE.size()]
			if (x / 5) % 6 != 5:                 # a gap now and then to cross by
				_stand(m, e[0], Vector2(x, BAND.x + 2.0 if k == 0 else BAND.y - 2.0), e[1])
			i += 1

static func _lungs(m: Dictionary, rng: RandomNumberGenerator):
	m.haul = [Rect2i(270, 66, 15, 9), Rect2i(int(DOCKS.x) - 27, int(DOCKS.y) - 40, 18, 6)]       # where crates are carried (city_day.gd)
	for r in m.haul:
		m.keep.append(Rect2(Vector2(r.position) * T, Vector2(r.size) * T))
	for o in LOBES:
		var c: Vector2 = o[0]
		var n := 0
		for y in range(-21, 23, 4):              # tanks of moss under glass, and beds of what goes into them
			for x in range(-15 + (absi(y) / 4 % 2) * 2, 16, 5):
				var p := c + Vector2(x + rng.randf_range(-0.6, 0.6), y + rng.randf_range(-0.4, 0.4))
				n += 1
				if n % 5 in [0, 2]:
					_stand(m, "vx_ltn_lung", p, Vector2(56, 50))
				elif n % 5 != 4:             # and room to get by
					_stand(m, "vx_ltn_moss" if n % 2 else "vx_ltn_moss_v2", p, Vector2(64, 28))
		City()._crowd(m, Rect2((c - Vector2(10, 14)) * T, Vector2(20, 28) * T), 7, rng)
		for i in range(26):                   # pipework, seats and green against the walls
			var p := c + Vector2.from_angle(TAU * i / 26.0) * ((o[1] as Vector2) - Vector2(2.4, 2.4))
			var e: Array = [["vx_cd_tree", Vector2(26, 22)], ["vx_ter_tanks", Vector2(62, 36)], ["vx_cd_seats", Vector2(80, 14)], ["vx_cd_planter", Vector2(72, 24)], ["vx_rn_pump", Vector2(96, 44)], ["vx_cd_tree_v2", Vector2(26, 22)]][i % 6]
			_stand(m, e[0], p, e[1])
	_verge(m, 200, 310)
	for x in [214, 230, 270, 288]:
		Depth.lights(m, x - 5.0, x + 7.0, BAND.x + 3.4, x)

static func _bends(m: Dictionary, G: Dictionary, rng: RandomNumberGenerator):
	for s in FOOD:
		var y := _back(G, int(s[1]), 8, 8, int(s[2]), int(s[3]))
		if y < 0:
			push_error("Lowtown: no room for %s" % s[0])
			continue
		_shop(m, str(s[0]), int(s[1]), y)
	_prop(m, "vx_ltn_kettle", KETTLE, Vector2(126, 104))
	m.landmark = KETTLE * T
	m.steam = [[KETTLE * T + Vector2(-14, -66), 34.0, 2.2, Color(1.0, 0.92, 0.8)], [KETTLE * T + Vector2(16, -78), 34.0, 2.0, Color(1.0, 0.92, 0.8)], [KETTLE * T + Vector2(2, -54), 34.0, 1.8, Color(1.0, 0.92, 0.8)]]
	for q in [[-3.0, 3.0], [3.0, 3.0], [0.0, 3.4], [-4.0, 0.0], [4.0, 0.0]]:
		_lamp(m, KETTLE + Vector2(q[0], q[1]))
	m.keep.append(Rect2((KETTLE - Vector2(3.4, 3.0)) * T, Vector2(6.8, 7.0) * T))
	for t in TABLES:                         # tables wherever there is a court
		var r: Rect2i = t
		for y in range(r.position.y + 3, r.end.y, 8):      # lanterns over every other row
			Depth.lights(m, r.position.x + 0.5, r.end.x, y, y / 8)
		for k in range((r.size.y + 3) / 4):
			for x in range(r.position.x + 1 + (k % 2) * 2, r.end.x, 4):
				var p := Vector2(x + 0.5 + rng.randf_range(-0.5, 0.5), r.position.y + 1.5 + k * 4 + rng.randf_range(-0.3, 0.3))
				var v := rng.randi() % 9
				if v < 2:                # a cook, some green, a gap
					_stand(m, ["vx_cd_steamer", "vx_cd_tree"][v], p, Vector2(40, 28))
				elif v < 8 and _stand(m, "vx_decor_table_round", p, Vector2(40, 52)):
					_prop(m, "vx_city_bench", p - Vector2(0, 0.85), Vector2(40, 10))
					if v % 2:
						_prop(m, "vx_city_bench", p + Vector2(0, 0.9), Vector2(40, 10))
		for k in 2:
			City()._crowd(m, Rect2((Vector2(r.position) + Vector2(k * r.size.x * 0.5, 0)) * T, Vector2(r.size.x * 0.5, r.size.y) * T), 5, rng)
	# the street itself: stalls down alternate sides of every run, lanterns across it
	var kinds := [["vx_cd_stall", Vector2(66, 26)], ["vx_cd_steamer", Vector2(38, 26)], ["vx_cd_stall_v2", Vector2(66, 26)], ["vx_city_foodcart", Vector2(44, 22)], ["vx_cd_booth", Vector2(28, 24)], ["vx_city_stall", Vector2(40, 22)], ["vx_int_vending", Vector2(20, 12)]]
	var n := 0
	for x in RUNS:
		for y in range(38, 142, 4):
			if absf(y - 92.0) < 8.0:
				continue
			var e: Array = kinds[n % kinds.size()]
			_stand(m, e[0], Vector2(x + (3.6 if (n / 2) % 2 else -3.6), y), e[1])
			if n % 2 == 0 and G.open[y * W + x] == 1 and not Depth.near_stair(m, x, y, 2):
				Depth.lights(m, x + 0.5 - Depth.SPAN * 0.5, x + 0.6 + Depth.SPAN * 0.5, y, n)
			n += 1
	for k in range(5):                       # and round every bend
		var c := Vector2(RUNS[k] + TURN, TURNS[k])
		for i in range(9):
			var a := PI * (i + 0.5) / 9.0
			var e: Array = kinds[(i + k * 2) % kinds.size()]
			_stand(m, e[0], c + Vector2(cos(a), -sin(a) if k % 2 == 0 else sin(a)) * (TURN + 3.0), e[1])
	_verge(m, 520, 738)

# ------------------------------------------------------------- the Ring Docks

static func _docks(m: Dictionary, G: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	for i in range(PADS.size()):
		var size: int = Gen.PAD if i < 12 else Gen.PAD_L
		var r := Rect2i(int(DOCKS.x) + int(PADS[i][0]) - size / 2, int(DOCKS.y) + int(PADS[i][1]) - size / 2, size, size)
		_surf(m, r, Gen.SURF_PAD)
		m.pads.append({"r": r, "c": Vector2(r.get_center()) * T, "size": size, "n": i + 1, "big": i >= 12})
		for c in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
			m.lamps.append(Gen.centre(c))
	m.concourse = Rect2i(int(DOCKS.x) - 16, 92, 32, 6)
	m.plaza = m.concourse
	m.tower = (DOCKS + Vector2(0, -26)) * T
	_prop(m, "vx_city_ctower", DOCKS + Vector2(0, -27), Vector2(50, 50))
	_prop(m, "vx_city_departures", Vector2(DOCKS.x, 79.0), Vector2(110, 10))
	_lamp(m, Vector2(DOCKS.x, 80.0))
	Gen._kiosk(m, "sf_tower", Vector2(DOCKS.x, 66.0) * T, str(site.get("name", "City")) + " Tower desk", "vx_int_terminal")
	_prop(m, "vx_int_counter", Vector2(DOCKS.x, 65.5), Vector2.ZERO, 1.4)
	for k in COUNTERS:
		var r := Rect2(DOCKS + Vector2(k[4], k[5]), Vector2(8, 5))
		_booth(m, r)
		Gen._kiosk(m, str(k[0]), (r.position + Vector2(4.0, 2.2)) * T, str(k[1]), str(k[2]), k[3])
	Gen._kiosk(m, "sf_fuel", (DOCKS + Vector2(52, 14)) * T, "Fuel & repair", "vx_int_fuel_cart", Vector2(26, 16))
	_prop(m, "vx_ter_tanks", DOCKS + Vector2(0, 41), Vector2(60, 30), 1.2)
	_prop(m, "vx_city_fueltruck", DOCKS + Vector2(-25, 40), Vector2(50, 22))
	for s in [-1.0, 1.0]:
		Depth.globe(m, (DOCKS + Vector2(s * 24.0, -8.0)) * T)
		City()._billboard(m, (DOCKS + Vector2(s * 12.0, -14.0)) * T)
		_prop(m, "vx_int_vending", DOCKS + Vector2(s * 10.0, 14.0), Vector2(20, 12))
		_prop(m, "vx_decor_table_round", DOCKS + Vector2(s * 14.0, 20.0), Vector2(20, 16))
		_prop(m, "vx_decor_table_round", DOCKS + Vector2(s * 6.0, 23.0), Vector2(20, 16))
	for f in m.stairs:
		var r: Rect2i = f
		if r.position.x > 322 and r.end.x < 512:
			Depth.gate(m, Vector2(r.get_center().x + (0.5 if r.size.x % 2 else 0.0), r.position.y - (1.0 if r.position.y < BAND.x else 1.2)) * T)
	# planted beds in an arc round the stop, seats facing in, bollards at the rim
	for i in range(28):
		var a := TAU * (i + 0.5) / 28.0
		var u := Vector2.from_angle(a)
		var p := DOCKS + u * HUB * 0.72
		if absf(p.y - 92.0) < 8.5:
			continue
		Depth._try(m, ["vx_cd_planter", "vx_cd_planter_v2"][i % 2], p * T, Vector2(72, 24))
		Depth._try(m, "vx_cd_seats" if i % 2 else "vx_city_bench", (DOCKS + u * HUB * 0.55) * T, Vector2(82, 26) if i % 2 else Vector2(40, 10))
		if Depth._try(m, "vx_cd_bollard", (DOCKS + u * HUB * 0.93) * T, Vector2(8, 8)):
			_lamp(m, DOCKS + u * HUB * 0.93)
	# trees round the deck, floodlights and freight between the pads
	for i in range(20):
		var a := TAU * (i + 0.5) / 20.0
		Depth._try(m, "vx_cd_tree" if i % 2 == 0 else "vx_cd_tree_v2", (DOCKS + Vector2.from_angle(a) * HUB * 0.85) * T, Vector2(26, 22))
		var q := DOCKS + Vector2.from_angle(a) * (APRON - Vector2(5, 5))
		if q.y < BAND.x - 2 or q.y > BAND.y + 2:
			_try_level(m, "vx_cd_mast", q, Vector2(28, 28))
	for i in range(90):
		var a := rng.randf() * TAU
		_try_level(m, ["vx_cd_stack", "vx_cd_stack_v2", "vx_cd_stack_v3"][i % 3], DOCKS + Vector2.from_angle(a) * (APRON - Vector2(6, 6)) * rng.randf_range(0.9, 1.0), Vector2(84, 38))

## A counter's own unit: the shell of a shop with an open front.
static func _booth(m: Dictionary, r: Rect2):
	_prop(m, "vx_city_shop_shell", r.get_center())
	m.props[-1].append(r.position.y * T)
	var a := r.position * T
	var z := r.size * T
	m.solids.append(Rect2(a, Vector2(z.x, 10.0)))
	for x in [a.x, a.x + z.x - 7.0]:
		m.solids.append(Rect2(x, a.y, 7.0, z.y - 6.0))
	_prop(m, "vx_int_shopfront_low", Vector2(r.get_center().x, r.end.y), Vector2.ZERO, 1.0, 0.0, 1)
	m.lamps.append(r.get_center() * T)
	m.shop_lamps.append(r.get_center() * T)

## Something large, only on open ground of one level clear of the pads.
static func _try_level(m: Dictionary, nm: String, p: Vector2, solid: Vector2) -> bool:
	var a := Vector2i((p - solid / T * 0.5).floor()) - Vector2i.ONE
	var b := Vector2i((p + solid / T * 0.5).ceil()) + Vector2i.ONE
	var w: int = m.w
	var l := int(m.lv[a.y * w + a.x])
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			var i := y * w + x
			if m.block[i] != 0 or int(m.lv[i]) != l or m.ramp[i] != 0 or int(m.surf[i]) == Gen.SURF_PAD:
				return false
	if not Depth._try(m, nm, p * T, solid):
		return false
	_lamp(m, p + Vector2(0, 1.3))
	return true

# ----------------------------------------------------------- the Breaker Yard

static func _yard(m: Dictionary, site: Dictionary, rng: RandomNumberGenerator):
	for s in SELLERS:
		_shop(m, str(s[0]), int(s[1]), int(s[2]))
	m.showroom = Rect2i(766, 56, 144, 84)
	var i := 0
	for spot in [[HERO.x, HERO.y]] + HULLS:
		var c := Vector2(spot[0], spot[1])
		var hero := i == 0
		var e: Array = Depth.SHOW_HERO if hero else Depth.SHOW_ISLE
		_surf(m, Rect2i(int(c.x) - e[0], int(c.y) - e[1], e[0] * 2, e[1] + e[2]), Gen.SURF_DAIS)
		_prop(m, "vx_int_platform_hero", c, Vector2(150, 110) if hero else Vector2(110, 64), 1.7 if hero else 0.85)
		m.displays.append({"p": c * T, "i": i, "hero": true} if hero else {"p": c * T, "i": i})
		_lamp(m, c + Vector2(0, 3.7 if hero else 2.1))
		var k := 1.75 if hero else 1.0
		if hero or i % 3 == 1:
			var q := c * T + Vector2(0, -104.0 if hero else -52.0)
			Gen._prop(m, "vx_cd_truss", q, 0.0, k)
			for s in [-81.0, 81.0]:
				m.solids.append(Rect2(q + Vector2(s * k - 8.0, -8.0), Vector2(16, 16)))
		Depth._try(m, "vx_cd_spec", c * T + Vector2(150.0 if hero else 84.0, 84.0 if hero else 34.0), Vector2(18, 14))
		i += 1
	var desk := Vector2(YARD.x + 4.0, 80.5)
	m.kiosks.append({"kind": "sf_showroom", "zone": "yard", "p": desk * T, "label": str(site.get("maker", "Ship")) + " showroom · every hull for sale", "model": "vx_int_kiosk_brand",
		"room": Rect2(Vector2(m.showroom.position) * T, Vector2(m.showroom.size) * T)})
	_prop(m, "vx_int_counter", desk, Vector2(54, 12), 1.6)
	_prop(m, "vx_int_holo_globe", desk + Vector2(-4, 0), Vector2(20, 14))
	m.kiosks.append({"kind": "sf_hall", "p": (desk + Vector2(6, 0)) * T, "label": "Ship Sales Hall · walk in among every hull", "model": "vx_int_kiosk_brand"})
	_prop(m, "vx_int_kiosk_brand", desk + Vector2(6, 0), Vector2(16, 10), 1.4)
	_lamp(m, desk + Vector2(0, 0.6))
	for b in BREAKING:
		if _try_level(m, b[0], Vector2(b[2], b[3]), b[1]):
			m.props[-1][3] = float(b[4])
	for f in FLOODS:
		_try_level(m, "vx_ld_mast", Vector2(f[0], f[1]), Vector2(40, 30))
		_lamp(m, Vector2(f[0], f[1] + 3.0))
	# neon along the yard's wall, the breakers' piles at its foot
	for k in range(WALL.size()):
		var a: Vector2 = WALL[k]
		var b: Vector2 = WALL[(k + 1) % WALL.size()]
		var n := int(a.distance_to(b) / 9.0)
		for j in range(n):
			var p := a.lerp(b, (j + 0.5) / n)
			p += (YARD - p).normalized() * 3.4
			if absf(p.y - 92.0) < 8.0:
				continue
			if j % 2 == 0:
				_try_level(m, "vx_city_neonpost", p, Vector2(6, 6))
			else:
				_try_level(m, ["vx_dw_heap_0", "vx_dw_heap_1", "vx_dw_chunk_0", "vx_dw_heap_2", "vx_dw_chunk_2", "vx_dw_sled"][rng.randi() % 6], p, Vector2(84, 44))

# ------------------------------------------------------------- round about it

## Fronts, rails and columns on the walls of the streets, as in the other
## capitals; none where only houses stand.
static func _walls(m: Dictionary, open: PackedByteArray, rng: RandomNumberGenerator):
	var w: int = m.w
	var np: int = m.props.size()
	var ns: int = m.solids.size()
	var nl: int = m.lamps.size()
	City()._dress_walls(m, rng)
	var near := func(p: Vector2) -> bool:
		var t := Gen.tile_of(p)
		for y in range(maxi(0, t.y - 1), mini(H, t.y + 2)):
			for x in range(maxi(0, t.x - 1), mini(w, t.x + 2)):
				if open[y * w + x] == 1:
					return true
		return false
	m.props = m.props.slice(0, np) + m.props.slice(np).filter(func(q): return near.call(q[1]) and int(m.surf[Gen.idx(int(q[1].x / T), int(q[1].y / T))]) != 7)
	m.solids = m.solids.slice(0, ns) + m.solids.slice(ns).filter(func(q): return near.call(q.get_center()))
	m.lamps = m.lamps.slice(0, nl) + m.lamps.slice(nl).filter(near)

## The great towers behind each bowl.
static func _skyline(m: Dictionary, G: Dictionary, rng: RandomNumberGenerator):
	for a in AREAS:
		var mid := float((a.r as Rect2i).get_center().x)
		_prop(m, "vx_city_arcology", Vector2(mid, 7.6), Vector2(220, 60), 2.0)
		for s in [-1.0, 1.0]:
			for k in range(5):
				var x: float = mid + s * (9.0 + 7.0 * k)
				var y := 6.0
				while y < 30.0 and G.ins[int(y) * W + int(x)] == 0:
					y += 1.0
				_prop(m, City().next_tower(m, rng), Vector2(x, y + rng.randf_range(0.6, 2.0)), Vector2(128, 40), rng.randf_range(1.7, 2.2))
				m.built.append(Rect2i(int(x) - 3, int(y) - 1, 7, 4))

## People wherever there is room for a few, thickest in the Sink.
static func _people(m: Dictionary, open: PackedByteArray, rng: RandomNumberGenerator):
	# the way along the train is always busy: whoever wants to be alone takes the Cut
	for x in [146, 178, 214, 262, 318, 348, 456, 488, 532, 572, 650, 690, 746, 780]:
		City()._crowd(m, Rect2(x * T, (BAND.y - 5) * T, 26.0 * T, 4.0 * T), 5, rng)
		m.npc_zones.append(Rect2(x * T, BAND.x * T, 32.0 * T, 12.0 * T))
	for z in [[Rect2i(24, 13, 170, 114), 34], [Rect2i(324, 20, 184, 138), 24], [Rect2i(756, 24, 160, 124), 22], [Rect2i(98, 114, 214, 42), 12], [Rect2i(212, 28, 84, 50), 9], [Rect2i(518, 14, 218, 148), 34]]:
		var left: int = z[1]
		for k in range(4000):
			if left == 0:
				break
			var r: Rect2i = z[0]
			var t := r.position + Vector2i(rng.randi() % r.size.x, rng.randi() % r.size.y)
			var ok := true
			for y in range(t.y, mini(H, t.y + 3)):
				for x in range(t.x, mini(W, t.x + 6)):
					var i := y * W + x
					ok = ok and open[i] == 1 and int(m.lv[i]) == int(m.lv[t.y * W + t.x]) and m.ramp[i] == 0 and int(m.surf[i]) != Gen.SURF_PAD
			if ok:
				City()._crowd(m, Rect2(Vector2(t) * T, Vector2(6, 3) * T), 3 if r.position.x in [24, 518] else 2, rng)
				left -= 1
