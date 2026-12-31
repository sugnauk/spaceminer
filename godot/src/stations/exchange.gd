extends Node2D
## The walkable station (v0.25, tickets #72, #87, #101): a big landing-zone
## station on four floors joined by lifts, under the same fixed on-foot camera (src/onfoot/foot_zoom.gd).
##   L1 Concourse    the hangar lift, the contract hub and back room, the
##                   Concord Yards hull preview, the doors to the ship sales
##                   hall and a big contract board in the atrium.
##   L2 Consumables  a cafe, noodle bar, grill and bar, dining tables, combat
##                   stims and field supplies (boosts.gd)
##                   and an arcade corner. Food heals and buffs you on foot.
##   L3 Outfitters   barber, clothes (wardrobe mirror), helmets, armour,
##                   guns and health shots.
##   L4 Shipworks    ship upgrades, mining gear, ship systems, ordnance,
##                   drones, base kits, hauler hire, BOLT & BEEP (companion
##                   bots) and service bays.
## Every floor has the same bones: a raised mezzanine along the back with a
## row of shops and a railing over the atrium, two wide stairs down, an
## open atrium with "islands" of seating, holo displays and kiosks between
## walking lanes, a row of shops along the front, and a lift lobby at the
## west end (a lift to every other floor; the concourse also has the cyan
## hangar lift). Shops stay human-sized; the station is big.
## The station is alive: a crowd (station_crowd.gd) walks the lanes,
## browses displays, queues at counters, sits and eats, leans on the
## railings and rides the lifts. Only the floor you are on is simulated,
## and only what is on screen is animated and drawn.
## Floors are laid out one below another in room space (FSPAN tiles apart);
## only the current floor is baked and drawn. Static floor tiles are baked
## in chunks (Voxel.Baked), each lit by its nearest amber lamps.
## Mounted by g.scenes / exchange_dock and freed on exit.
##
## Room space: world units, +x east, +y south (toward the camera). Tiles are
## 16 voxels = 24 wu. Floor-local rows: 0..8 mezzanine (DECK_Z up), 9..10
## the mezzanine edge and stairs, 11..33 the atrium.

const Skid := preload("res://src/onfoot/skid.gd")
const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const BrowseZoom := preload("res://src/stations/browse_zoom.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Lively := preload("res://src/art/lively.gd")
const RoomMoves := preload("res://src/stations/room_moves.gd")
const Clutter := preload("res://src/art/clutter.gd")
const Items := preload("res://src/stations/shop_items.gd")
const LiftPanel := preload("res://src/stations/lift_panel.gd")
const LiftBank := preload("res://src/stations/lift_bank.gd")
const LiftCar := preload("res://src/stations/lift_car.gd")
const HallAdverts := preload("res://src/stations/hall_adverts.gd")
const ShopSigns := preload("res://src/stations/shop_signs.gd")
const StationAds := preload("res://src/stations/station_ads.gd")
const ShopPanel := preload("res://src/stations/shop_panel.gd")
const ContractBoard := preload("res://src/stations/contract_board.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const Crowd := preload("res://src/stations/station_crowd.gd")
const CrowdTalk := preload("res://src/stations/crowd_talk.gd")
const Roster := preload("res://src/stations/roster.gd")
const Regulars := preload("res://src/stations/regulars.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const CrewMeet := preload("res://src/stations/crew_meet.gd")
const DecorShop := preload("res://src/stations/decor_shop.gd")
const PaintShop := preload("res://src/stations/paint_shop.gd")
const CraftWin := preload("res://src/ui/win_crafting.gd")
const Shopkeep := preload("res://src/stations/shopkeep.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const Creator := preload("res://src/stations/creator.gd")
const Showroom := preload("res://src/stations/showroom.gd")
const Terminal := preload("res://src/stations/shop_terminal.gd")
const HallDepth := preload("res://src/stations/hall_depth.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const OruunQuarter := preload("res://src/stations/oruun_quarter.gd")
const POOL := "vx_or_basin"     # the Oruun quarter's pool, baked apart from the floor
const Folk := preload("res://src/onfoot/folk.gd")
const Spots := preload("res://src/arcade/spots.gd")
const Shelter := preload("res://src/stations/pet_shelter.gd")
const FishTank := preload("res://src/stations/fish_tank.gd")

const T := 24.0                 # tile size (wu)
const V := 1.5                  # wu per voxel
const H := 34                   # floor depth in tiles
const FSPAN := 48               # tiles between floor origins in room space
const DECK_D := 9               # mezzanine: local rows 0..8
const DECK_Z := 36.0            # mezzanine height (24 voxels)
const SHOP_W := 8               # shop width (tiles)
const SHOP_D := 5               # shop depth (tiles)
const ROW_N := 0                # first row of the mezzanine shops
const ROW_S := 28               # first row of the atrium's front shops
## Walking lanes (local rows): mezzanine, atrium north, middle, south.
const LANES := [6.9, 12.6, 19.5, 26.4]
## Atrium islands between the lanes: [first row, last row] of each half.
const ISLE_A := [14.0, 18.4]
const ISLE_B := [20.6, 25.4]
const LIFT_ROW := 10.0          # the lift bank stands in the mezzanine facade
const LIFT_COLS := [1.6, 4.0, 6.4, 8.8]   # old lift bank (v0.86 and before)
const LIFT_X := 4.0             # the one lift in each floor's lobby (v0.87)
const LIFT_ANY := -4            # a lift's "to": pick the floor inside
const CHUNK := 16               # baked floor chunk width (tiles)
## The floors, bottom up. w: width in tiles; stairs: west column of each
## wide stair; isles: what stands on each atrium island [north half, south
## half], west to east; bays: service bays in the mezzanine facade (west
## column, 6 wide); crowd: people on the floor. A station may have more
## (floors_at): use FLOORS, this station's own list.
const BASE_FLOORS := [
	{"id": "lobby", "name": "CONCOURSE", "lv": 1, "w": 46, "stairs": [20, 40], "crowd": 32, "sub": "Hangar lift · contracts · hull showcase",
		"isles": [["board", "seats"], ["globe", "terminals"], ["seats", "plants"]], "bays": [12, 28]},
	{"id": "food", "name": "CONSUMABLES", "lv": 2, "w": 48, "stairs": [14, 38], "crowd": 40, "sub": "Food · stims · field supplies · arcade",
		"isles": [["dining", "dining"], ["plants", "dining"], ["dining", "dining"], ["vending", "dining"]], "bays": []},
	{"id": "gear", "name": "OUTFITTERS", "lv": 3, "w": 46, "stairs": [14, 36], "crowd": 30, "sub": "Clothes · armour · helmets · guns",
		"isles": [["armour", "seats"], ["globe", "weapons"], ["seats", "armour"]], "bays": []},
	{"id": "ship", "name": "SHIPWORKS", "lv": 4, "w": 60, "stairs": [38, 52], "crowd": 34, "sub": "Upgrades · mining gear · drones · bots",
		"isles": [["ship_holo", "crates"], ["seats", "plants"], ["ship_holo", "terminals"], ["crates", "seats"], ["plants", "vending"]], "bays": [14, 22, 30]},
]
## Stand-in models for seating and plants. Every spot is also listed in
## DECOR_SPOTS so the decor pass can swap in new chairs, tables and plants.
const HiveLook := preload("res://src/stations/hive_look.gd")
const LocalShops := preload("res://src/stations/local_shops.gd")
const DECOR_MODEL := {"table": "vx_decor_table_round", "bench": "vx_decor_bench", "plant": "vx_decor_fern", "planter": "vx_int_planter_big", "seat": "vx_decor_chair_cafe"}
var decor_model := DECOR_MODEL.duplicate()   # this station's (DECOR_MODEL + its style's decor)
var VIEW_DEG := FootZoom.VIEW_DEG   # fixed on-foot camera, degrees from straight down
var ZOOM := 4.2
const STEP := 8.0                # heights this close are one floor (a stage is a step, not a storey)
const REACH := 24.0             # how close you must stand to a display
const SPEED := 104.0            # walking speed (wu/s)
const ZONE_SLOT := 48           # sector livery slots: 48 + sector index
const PAINT_SLOTS := [42, 43, 44, 45, 46, 47]   # the paint shop's schemes (mineral slots: nothing here is ore)
const HALL_SLOT := 56           # hall livery
const SKIN_SLOTS := [54, 55]   # crowd skin tones (free livery slots; 62, 63 are crowd hair)
const LAMP_COL := Color(1.0, 0.78, 0.5)
## v0.93: the shops open at Gallows Rock, the outlaw port. The rest stand
## shuttered behind cargo. Lawful stations have no Back Room ("hidden").
const DEN_ZONES := ["hidden", "bar", "noodles", "food2", "rations", "guns", "armour", "pharmacy", "ordnance", "haulers", "cafe"]
const DEN_HALL := Color("#7a3a26")
const DEN_LAMP := Color(1.0, 0.45, 0.3)

var g
var opts := {}
var lean := BrowseZoom.new()      # the camera at a display you stop at
var FLOORS: Array = BASE_FLOORS   # this station's floors (deck_room.gd makes its own)
var quarter                     # its Oruun deck (oruun_quarter.gd), or null
var vox
var floor_layer                 # first baked chunk (kept for older callers)
var bakes: Array = []           # baked chunks of the current floor
var baked_floor := -1
var world: Node2D
var bg: ColorRect
var panel
var items
var crowd
const Everyday := preload("res://src/onfoot/everyday.gd")
const Jukebox := preload("res://src/stations/jukebox.gd")
var games: Spots                # the old machines and the pool table, where there are any
var modal = null                # wardrobe / contracts panel while open
var t := 0.0
var jukebox: Jukebox            # in the bar, where there is one
var everyday                    # vending machines, food stalls and seats (onfoot/everyday.gd)
var seated := false            # in the barber's chair (sit_in_chair)
var seat_z := 0.0              # and how high its seat is
var skid = Skid.new(self)          # the slide (skid.gd)
var player := {"p": Vector2(3.2 * T, 25.6 * T), "face": 0.0, "walk": 0.0, "moving": false, "down": false, "down_k": 0.0}
var cam := Vector2.ZERO
var gaze = null                 # what the camera looks at in your place (a Vector2 in the world), while you play at a table
var cam_rate := 5.0             # how fast it catches up with you (faster aboard a tram)
var fl := 0                     # the floor you are on
var displays: Array = []        # {p, item, zone, fl, info, t, base, h, sc, spin}
var solids: Array = []          # Rect2 blockers
var props: Array = []           # per floor: [model, pos, angle, tint slot, lift, order]
var statics: Array = []         # per floor (baked): [model, pos, angle, tint slot, lift, order]
var lamps: Array = []           # per floor: light positions (ground)
var glows: Array = []           # per floor: coloured floor glows [pos, radius, colour]
var shopkeep                    # what the shopkeepers do (shopkeep.gd)
var keepers: Array = []         # {p, zone, fl, room: Rect2, face, state, st, inside, z}
var bank                        # LiftBank: the lifts' doors and rides (lift_bank.gd)
var lifts: Array = []           # one per floor: {p, fl, to = LIFT_ANY, dests (floors, -1 hangar), label}
var LIFTS: Array = []           # lift positions in tiles (older callers)
var spots: Array = []           # per floor: crowd activity spots (station_crowd.gd)
var queues: Array = []          # per floor: counter queues
var signs: Array = []           # wayfinding pylons: {p, fl}
var shop_signs                  # the shops' signs (shop_signs.gd)
var ads                         # what only this station sells (station_ads.gd)
var hub = null                  # the Contract Hub's own people and holograms (contract_hub.gd)
var holos: Array = []           # spinning hulls on the shipworks platforms: {p, fl, key}
var DECOR_SPOTS: Array = []     # {floor, kind, p, ang}: where seating and plants stand
var wonders = null              # what there is to find here (deck_wonders.gd)
var day = null                  # its hours and shifts (day_shift.gd, den_day.gd), where it has them
var talk                        # what they say about you (crowd_talk.gd)
var roster = null               # who works here, by name (roster.gd)
var regulars = null             # those who are always here and know you (regulars.gd)
var moves := RoomMoves.new()    # machines and furniture that move
var pets = null                 # its cats and dogs (station_pets.gd)
var shelter = null              # where you adopt one, in some stations (pet_shelter.gd)
var tank = null                 # the fish tank, in some stations (fish_tank.gd)
var fun = null                  # music, cards, repairs on the deck (station_pastimes.gd)
var npcs: Array = []            # the crowd (crowd.npcs; kept for older callers)
var desk_p := Vector2.INF       # the rescue desk (onfoot/crew.gd), and its floor
var desk_fl := 0
var desk_who := {}              # who works at it
var meet                         # somebody one of your crew has come to see (crew_meet.gd)
var door := Vector2.ZERO        # the hangar lift
var near = null                 # display, or {"kind": "lift", "p", ...}
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var flash := 0.0
var fade := 0.0                 # black veil after a lift ride (panel draws it)
var arrived_t := -10.0          # when you last arrived on a floor
var leaving := false
var white := false           # bright Concord showroom variant
## Task 5.7: the station's regional style (faction_style.gd STATIONS): its
## key, the style itself and the hall kit suffix ("" dark steel).
var region := "colony"
var rs: Dictionary = {}
var kit := ""
var lent := false               # building the one shop on a Swarm station that is let to outsiders (hive_look.gd)
var lamp_col := LAMP_COL
var lamp_k := 1.0
var lamp_r := 180.0             # how far a lamp reaches, how wide its pool is and how close two share the work (walk_deck.gd has them wide and even)
var pool_r := 92.0
var crowd_r := CROWD
var pool_col := Color(1.0, 0.62, 0.3, 0.24)
var fence := false           # the Back Room is a black market (lawless space, not Gallows Rock)
var den := false             # v0.93 Gallows Rock, the outlaw port (DEN_ZONES only)
var rng := RandomNumberGenerator.new()
var buddy                       # your companion bot on foot (companion_follow.gd)
var bf := 0                     # the floor being built
var pools: Node2D               # soft amber light pools on the floor under the lamps
var pool_tex: Texture2D
var depth                       # terraces, channels, columns, shadows (hall_depth.gd)
var shade: Node2D               # moving shadows, under the voxel layer
var flows: Node2D               # moving light (additive)

func setup(game, o := {}):
	g = game
	opts = o
	FLOORS = floors_at(g, int(o.get("wi", g.S.current)), bool(o.get("home", false)))
	items = make_items()
	rng.seed = 4242 + int(o.get("wi", 0))
	var args := OS.get_cmdline_user_args()
	white = str(o.get("style", "")) == "white" or args.has("--ex-white")
	den = str(o.get("style", "")) == "den" or args.has("--ex-den")
	pick_region(o, args)
	shopkeep = Shopkeep.new(self, str(get("fac")) if get("fac") != null else region, den or fence)
	var va := args.find("--ex-view")
	if va >= 0 and va + 2 < args.size():
		VIEW_DEG = float(args[va + 1])
		ZOOM = float(args[va + 2])
	bg = ColorRect.new()
	bg.color = Color(str(rs.bg))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	vox.material.set_shader_parameter("sun_power", float(rs.sun))
	vox.material.set_shader_parameter("bands", 14.0)
	vox.material.set_shader_parameter("grain", float(rs.grain))
	vox.material.set_shader_parameter("soft", 1.0)       # pale decks and leaves keep their colour under the lamps
	vox.material.set_shader_parameter("amb_col", Color(str(rs.amb)))
	for i in range(Items.SECTORS.size()):
		vox.set_tint(ZONE_SLOT + i, Items.SECTORS[i].livery)
	vox.material.set_shader_parameter("livery_from", int(PAINT_SLOTS[0]))
	vox.set_tint(HALL_SLOT, DEN_HALL if den else Color(str(rs.hall)))
	var skins: Array = ["#e8c4a0", "#8a5a38"]
	for i in range(SKIN_SLOTS.size()):
		vox.set_tint(SKIN_SLOTS[i], Color(skins[i]))
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	bank = LiftBank.new(g, LiftCar.kit_for(o))
	build()
	if wonders != null:
		wonders.settle()
	pools = Node2D.new()
	var pm := CanvasItemMaterial.new()
	pm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pools.material = pm
	pools.draw.connect(_draw_pools)
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.45, Color(1, 1, 1, 0.45))
	gt.gradient = gr
	pool_tex = gt
	world.add_child(pools)
	flows = Node2D.new()
	flows.material = pm
	flows.show_behind_parent = true      # with the baked floor and the voxel layer
	flows.draw.connect(func(): depth.draw_flow(flows))
	world.add_child(flows)
	shade = Node2D.new()
	shade.show_behind_parent = true
	shade.draw.connect(func(): depth.draw_live(shade))
	world.add_child(shade)
	world.add_child(vox)
	talk = CrowdTalk.new(g, g.db.system_of(int(o.get("wi", g.S.current))), func(p): return to_screen(p, floor_z(p) + 34.0))
	add_child(talk)
	panel = ShopPanel.new(g, self)
	add_child(panel)
	crowd = make_crowd(777 + int(o.get("wi", 0)))
	npcs = crowd.npcs
	if str(crowd.guard_model) != str(crowd.VHARR):
		roster = Roster.new(self, talk, func(n): return int(n.fl) == fl and n.vis)
	_regulars()
	g.crew.settle(self, crowd)
	if str(crowd.guard_model) != str(crowd.VHARR):
		fun = load("res://src/stations/station_pastimes.gd").new(self, 777 + int(o.get("wi", 0)))
		pets = load("res://src/stations/station_pets.gd").new(self, 777 + int(o.get("wi", 0)))
	rescue_desk()
	meet = CrewMeet.new(self)
	everyday = Everyday.new(g, self)
	var over_them := CrewUI.Signs.new(g, self)
	add_child(over_them)
	move_child(over_them, panel.get_index())
	# where you come in: the hangar lift, or the shop an auto-route wanted
	player.p = lift_front(hangar_lift())
	var zone := str(o.get("zone", ""))
	var zi := Items.zone_index(zone)
	if zi >= 0 and zone_open(zi):
		player.p = shop_entry(zi)
		player.face = -PI * 0.5 if Items.ZONES[zi].row == "n" else PI * 0.5
	# the sales hall's stage lifts drop you at a floor's lift lobby
	# (one ride only, so later swaps that copy these opts don't repeat it)
	var af := int(o.get("floor", -1))
	o.erase("floor")
	if af > 0 and af < FLOORS.size():
		player.p = lift_front(lift_on(af))
		player.face = PI * 0.5
	if zi < 0 and not g.smoke and args.find("--ex-floor") < 0:
		bank.arrive(player, bank.nearest(player.p) if bank.nearest(player.p) != null and bank.nearest(player.p).front().distance_to(player.p) < 40.0 else null)
	# dev: start on a floor (--ex-floor N), stand somewhere (--ex-xy, tiles
	# on that floor), at a display (--ex-at)
	var ef := args.find("--ex-floor")
	var dev_fl := -1
	if ef >= 0 and ef + 1 < args.size():
		dev_fl = clampi(int(args[ef + 1]), 0, FLOORS.size() - 1)
		player.p = lift_front(lift_on(dev_fl, 0 if dev_fl != 0 else 1))
		player.face = PI * 0.5
	var j := args.find("--ex-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T + Vector2(0, oy(maxi(dev_fl, 0)))
		player.moving = true
	var i2 := args.find("--ex-at")
	if i2 >= 0 and i2 + 1 < args.size() and int(args[i2 + 1]) < displays.size():
		player.p = displays[int(args[i2 + 1])].p + Vector2(0, 18)
		player.face = -PI * 0.5
	if den and o.get("from_auction", false):
		player.p = gate_point() + Vector2(0, 0.8 * T)
		player.face = PI * 0.5
		o.erase("from_auction")
	if g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	enter_floor(floor_of(player.p))
	if g.get("captains") != null:
		(func(): load("res://src/ui/captain_ui.gd").offer(g, self)).call_deferred()
	cam = player.p
	_process(0.0)

# ------------------------------------------------- what a deck_room.gd changes

func make_items():
	return Items.new(g)

## A few of the crowd are always here, each with a corner of their own.
func _regulars():
	if str(crowd.guard_model) == str(crowd.VHARR):
		return
	regulars = Regulars.new(g, g.crew._place(self), talk, func(n): return int(n.fl) == fl and n.vis)
	var free: Array = crowd.npcs.filter(func(n): return str(n.style) == "human" and not n.has("rt") and not n.has("duty") and not n.has("face_id") and not n.has("owl"))
	var food: Array = []
	for id in ["bar", "noodles", "cafe", "grill", "food2"]:
		var z := Items.zone_index(id)
		if z >= 0 and zone_open(z):
			food.append(shop_entry(z))
	regulars.seat(crowd.mix, free)
	if g.get("captains") != null:
		regulars.room = self
		for k in ["cup", "fest"]:
			if get(k) != null and get(k).c != Vector2.INF:
				regulars.show = get(k)
				regulars.showing = "cup" if k == "cup" else str(get(k).kind)
		regulars.seat_captains(free, food)
	for n in regulars.all + regulars.captains:
		n.look.helmet = ""
		n.bot = ""
		n.erase("local")
		if str(n.state) == "gone":
			n.t = 0.1
		var by: Array = food.filter(func(p): return floor_of(p) == int(n.fl) and (not has_method("area_of") or call("area_of", p / T) == call("area_of", n.p / T)))
		if n.regular.has("captain") and regulars.suits(n, str(n.errand)):
			regulars.haunt(n)
			continue
		crowd.settle_in(n, by[int(n.regular.nr) % by.size()] if not by.is_empty() else n.p)

## The captains (galaxy/captains.gd) who are about in here.
func captains_here() -> Array:
	return g.captains.docked_at(int(g.S.current))

func make_crowd(seed_: int):
	if den and g.get("routines") != null:      # the outlaw port lives by night (den_day.gd)
		day = load("res://src/stations/den_day.gd").new(self)
		var c = load("res://src/stations/den_crowd.gd").new(self, seed_)
		day.people(c)
		return c
	return Crowd.new(self, seed_)

func make_quarter(f: int):
	return OruunQuarter.new(self, f)

func make_depth():
	return HallDepth.new(self)

## The height of shop z's floor.
func shop_z(z: int) -> float:
	return DECK_Z if Items.ZONES[z].row == "n" else 0.0

## Its name and line on the sign.
func shop_sign(z: int) -> Array:
	if kit == "hive" and HiveLook.SIGNS.has(str(Items.ZONES[z].id)):
		return HiveLook.SIGNS[str(Items.ZONES[z].id)]
	var own := LocalShops.at(local_key(), str(Items.ZONES[z].id))
	return own if not own.is_empty() else Items.chain(g, z)

## The system whose own shops trade here (local_shops.gd), "" where only the
## chains do: your own stations, and any place that is not a great station.
func local_key() -> String:
	return great_key()

func great_key() -> String:
	return "" if g == null or g.get("db") == null or bool(opts.get("home", false)) or kit == "hive" else str(g.db.systems[g.db.system_of(int(opts.get("wi", g.S.current)))].key)

## Floor height without the shops' stages or the terraces.
func base_z(p: Vector2) -> float:
	return DECK_Z if is_up(p) else 0.0

func draw_keeper(v, k: Dictionary):
	if k.has("oruun"):
		OruunQuarter.draw_keeper(self, v, k)
	elif kit == "hive" and str(Items.ZONES[k.zone].id) != HiveLook.TRADER:
		keeper_who(k)
		HiveLook.draw_keeper(v, k, t, tint(HALL_SLOT))
	else:
		keeper_who(k)
		Folk.keeper(v, k, float(k.z), k.p.y + 0.1, t, player.p)

## Props worth looking at this frame.
func near_props() -> Array:
	return props[fl]

## Lamps to light the people near p by.
func near_lamps(_p: Vector2) -> Array:
	return lamps[fl].duplicate() if day == null else lamps[fl].filter(func(l): return not day.unlit(l))

## How bright the lamp at p burns. A shop has several close together: at full
## strength they wash the colour out of what is for sale.
const SHOP_LAMP := 0.55
const CROWD := 110.0             # lamps closer than this light the same floor
var shares := {}                 # lamp -> its share, worked out once
func lamp_share(p: Vector2) -> float:
	if not shares.has(p):
		if range(Items.ZONES.size()).any(func(z): return zone_open(z) and shop_rect(z).has_point(p)):
			shares[p] = SHOP_LAMP
		else:
			# out on the deck, lamps whose pools overlap share the work
			var near := 0.0
			for l in lamps[floor_of(p)]:
				var d := p.distance_to(l)
				if d > 1.0 and d < crowd_r:
					near += 1.0 - d / crowd_r
			shares[p] = 1.0 / (1.0 + 0.75 * near)
	return shares[p]

## The hall's own lamps up under the roof: each lifts the evening from the
## floor and the people below it (art/air.gd, `dusk`).
func air_lights(air):
	if air.evening() <= 0.01:
		return
	for l in near_lamps(player.p):
		if visible_at(l, 90.0, floor_z(l)):
			air.light(air.LAMPLIGHT, l, Vector2(100, 74) * lamp_r / 180.0, lamp_col, 0.12 * air.shop_k(l), 0.8 * air.shop_k(l), floor_z(l))      # it lifts more than it colours: the halls are bright by themselves

## The shops on this floor (art/air.gd burns their lamps lower).
func air_shops() -> Array:
	return range(Items.ZONES.size()).filter(func(z): return zone_open(z) and zone_floor(z) == fl).map(func(z): return shop_rect(z))

## Keep the camera on the floor (hw, hh: half the view, world units).
func clamp_cam(hw: float, hh: float):
	var w := floor_w(fl) * T
	var o := oy(fl)
	cam.x = clampf(cam.x, minf(hw - 30.0, w * 0.5), maxf(w - hw + 30.0, w * 0.5))
	cam.y = clampf(cam.y, o + hh - 165.0, maxf(o + H * T - hh + 40.0, o + hh - 165.0))       # up to the top of the shops' signs

# --------------------------------------------------------------- geometry

## The floors of planet wi's station: the four every station has, and an
## Oruun quarter on top where there is one.
static func floors_at(game, wi: int, own_station := false) -> Array:
	var q: Dictionary = OruunQuarter.floor_for(game, wi, own_station)
	return BASE_FLOORS if q.is_empty() else BASE_FLOORS + [q]

func is_quarter(f: int) -> bool:
	return quarter != null and f == quarter.f

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## Room-space y of a floor's north edge.
func oy(f: int) -> float:
	return float(f) * FSPAN * T

func floor_of(p: Vector2) -> int:
	return clampi(int(floor(p.y / (FSPAN * T))), 0, FLOORS.size() - 1)

func floor_index(id: String) -> int:
	for i in range(FLOORS.size()):
		if FLOORS[i].id == id:
			return i
	return 0

func floor_w(f: int) -> int:
	return int(FLOORS[f].w)

## A point on a floor from floor-local tile coordinates.
func at(f: int, tx: float, ty: float) -> Vector2:
	return Vector2(tx * T, oy(f) + ty * T)

func local_y(p: Vector2) -> float:
	return p.y - oy(floor_of(p))

func zone_floor(z: int) -> int:
	return floor_index(str(Items.ZONES[z].floor))

## A shop's floor rectangle (world units).
## Shop z in tiles: most are the same, a deck may give one more room.
func shop_size(_z: int) -> Vector2i:
	return Vector2i(SHOP_W, SHOP_D)

func shop_rect(z: int) -> Rect2:
	var zd: Dictionary = Items.ZONES[z]
	var r0: int = ROW_N if zd.row == "n" else ROW_S
	return Rect2(float(zd.col) * T, oy(zone_floor(z)) + r0 * T, SHOP_W * T, SHOP_D * T)

## Is this shop a hall of its own (station_stores.gd, tube_deck.gd)?
func big_store(_z: int) -> bool:
	return false

func shop_centre(z: int) -> Vector2:
	return shop_rect(z).get_center()

## The shop's edge on the street (where its sign frame stands).
func shop_front(z: int) -> Vector2:
	var r := shop_rect(z)
	var y: float = r.end.y if Items.ZONES[z].row == "n" else r.position.y
	return Vector2(r.get_center().x, y)

## Where a pilot routed to a shop arrives: just inside its open front.
func shop_entry(z: int) -> Vector2:
	var f := shop_front(z)
	return f + Vector2(0, -0.8 * T if Items.ZONES[z].row == "n" else 0.8 * T)

## On the mezzanine (not the atrium below)?
func is_up(p: Vector2) -> bool:
	return local_y(p) < DECK_D * T

func _stair_k(p: Vector2) -> float:
	var f := floor_of(p)
	var ly := p.y - oy(f)
	if ly < DECK_D * T - 2.0 or ly > (DECK_D + 2) * T:
		return -1.0
	for sx in FLOORS[f].stairs:
		if p.x >= float(sx) * T and p.x <= float(sx + 2) * T:
			return clampf(1.0 - (ly - DECK_D * T) / (2.0 * T), 0.0, 1.0)
	return -1.0

## Floor height at a point: mezzanine, stairs or the atrium.
func floor_z(p: Vector2) -> float:
	var k := _stair_k(p)
	if k >= 0.0:
		return DECK_Z * k
	var f := floor_of(p)
	var step: float = depth.shops.rise(f, p) if depth != null else 0.0
	if is_up(p):
		return DECK_Z + step
	return depth.rise(f, p) + step if depth != null else 0.0

func on_stairs(p: Vector2) -> bool:
	var z := floor_z(p)
	return _stair_k(p) >= 0.0 and z > 0.5 and z < DECK_Z - 0.5

## The hall kit model to use: its regional twin (white in a Concord
## showroom, rusted iron in a Clan hold, resin in a Swarm station, gilt in a
## free port) where the kit has one.
func sk(nm: String, p := Vector2.ZERO) -> String:
	if kit == "hive" and not lent:
		var own := HiveLook.swap(nm, p, oy(bf))
		if own != "" and vox.has_sprite(own):
			return own
	if is_quarter(bf) and vox.has_sprite(nm + "_" + OruunQuarter.KIT):
		return nm + "_" + OruunQuarter.KIT
	if kit != "" and vox.has_sprite(nm + "_" + kit):
		return nm + "_" + kit
	return nm

## Task 5.7: which regional style this station wears. Gallows Rock is the
## syndicate den, your own stations keep the plain dark hall, every other
## station follows its system's authority (or the faction holding it).
## Dev: --ex-region KEY.
func pick_region(o: Dictionary, args: Array):
	var key := str(o.get("region", ""))
	var ra := args.find("--ex-region")
	if ra >= 0 and ra + 1 < args.size():
		key = str(args[ra + 1])
	if key == "":
		if den:
			key = "syndicate"
		elif white:
			key = "concord"
		elif bool(o.get("home", false)):
			key = "colony"
		else:
			key = FStyle.station_key(g, int(g.db.system_of(int(o.get("wi", g.S.current)))) if g.get("db") != null else -1)
	region = key if FStyle.STATIONS.has(key) else "colony"
	rs = FStyle.station(region)
	white = white or region == "concord"
	kit = str(rs.kit)
	lamp_col = DEN_LAMP if den else Color(str(rs.lamp))
	lamp_k = float(rs.lamp_k)
	pool_col = Color(str(rs.pool))
	decor_model = DECOR_MODEL.duplicate()
	decor_model.merge(rs.get("decor", {}), true)
	# the Back Room fences contraband wherever the law allows a black market
	# (contraband.gd black_market); Gallows Rock keeps it for its fixers
	var u = g.get("universe")
	fence = not den and u != null and g.get("db") != null and not u.lawful(int(g.db.system_of(int(o.get("wi", g.S.current)))))
	if items != null:
		items.fence = fence

## A floor's name here (the style renames them: MUSTER DECK, FEEDING DECK).
func floor_name(f: int) -> String:
	var names: Array = rs.get("floors", [])
	return str(names[f]) if f < names.size() else str(FLOORS[f].name)

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, solid := Vector2.ZERO, lift := -1.0, order = null):
	var z := floor_z(p) if lift < 0.0 else lift
	props[bf].append([sk(nm, p), p, ang, slot, z, p.y if order == null else float(order)])
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))
		depth.cast(bf, sk(nm, p), p, solid, z)

func add_static(nm: String, p: Vector2, slot: int, ang := 0.0, lift := 0.0, order := 0.0):
	statics[bf].append([sk(nm, p), p, ang, slot, lift, order])

func lamp(p: Vector2):
	lamps[bf].append(p)

## A coloured glow on the floor (neon signs, holo displays, lifts).
func glow(p: Vector2, r: float, c: Color):
	glows[bf].append([p, r, c])

## v0.29 set dressing: one clutter piece (src/art/clutter.gd) as a prop.
func _clut_add(m: String, p: Vector2, solid: Vector2):
	add_prop(m, p, HALL_SLOT, 0.0, solid)

## Seating or a plant at a decor spot (stand-in model from DECOR_MODEL).
func decor(kind: String, p: Vector2, ang := 0.0, solid := Vector2.ZERO):
	DECOR_SPOTS.append({"floor": FLOORS[bf].id, "kind": kind, "p": p, "ang": ang})
	add_prop(decor_model[kind], p, HALL_SLOT, ang, solid)

## A crowd activity spot. lane: the lane it is reached from; dx: where on
## that lane (defaults to straight across); via: extra points after the lane.
func add_spot(kind: String, p: Vector2, face: float, lane: int, dx := INF, via: Array = []) -> Dictionary:
	var s := {"kind": kind, "p": p, "face": face, "lane": lane, "dx": p.x if dx == INF else dx, "via": via, "taken": null}
	spots[bf].append(s)
	return s

## The lane (1..3) nearest a point in the atrium.
func near_lane(p: Vector2) -> int:
	var ly := local_y(p) / T
	var best := 1
	for k in range(1, LANES.size()):
		if absf(float(LANES[k]) - ly) < absf(float(LANES[best]) - ly):
			best = k
	return best

func lane_y(f: int, lane: int) -> float:
	if lane == 2 and is_quarter(f):
		lane = 3        # its terraces run the atrium's whole depth
	return oy(f) + float(LANES[lane]) * T

## Aisles: where people cross the atrium between lanes (tiles).
func aisles(f: int) -> Array:
	if is_quarter(f):
		return OruunQuarter.AISLES
	var w := floor_w(f)
	var out: Array = [4.5]
	var a := 12.0
	while a < w - 6:
		out.append(a)
		a += 10.0
	out.append(w - 2.5)
	return out

# ------------------------------------------------------------------ build

func build():
	var qf := floor_index(OruunQuarter.ID)
	if str(FLOORS[qf].id) == OruunQuarter.ID:
		quarter = make_quarter(qf)
	depth = make_depth()
	for f in range(FLOORS.size()):
		props.append([])
		statics.append([])
		lamps.append([])
		glows.append([])
		spots.append([])
		queues.append([])
	for f in range(FLOORS.size()):
		build_floor(f)
		dress_region(f)
	for z in range(Items.ZONES.size()):
		if zone_open(z):
			var from: Dictionary = depth.shops.marks(zone_floor(z))
			build_shop(z)
			depth.shops.settle(z, from)
			staff(z, int(from.keepers))
			depth.shops.build(z)
		elif zone_floor(z) >= 0:
			build_shutter(z)
	shop_signs = ShopSigns.new(self)
	shop_signs.build()
	ads = StationAds.new(self)
	ads.build()
	HallAdverts.new(self).build()
	for l in lifts:
		LIFTS.append(l.p / T)
	door = hangar_lift().p

## Who keeps shop z (its keepers from number `first` on): an Oruun or a
## Thessil in some.
func staff(z: int, first: int):
	var who: Dictionary = Oruun.shops(int(opts.get("wi", 0)), float(rs.get("crowd", {}).get("oruun", 0.0)))
	var id := str(Items.ZONES[z].id)
	var green: Dictionary = Thessil.shops(int(opts.get("wi", 0)), float(rs.get("crowd", {}).get("thessil", 0.0)), who)
	if not who.has(id) and not green.has(id):
		return
	var or_rng := RandomNumberGenerator.new()
	or_rng.seed = 91 + int(opts.get("wi", 0)) * 31 + z
	for k in keepers.slice(first):
		k["oruun"] = Oruun.worker(str(who[id]), or_rng, ZONE_SLOT + int(Items.ZONES[z].sector)) if who.has(id) else Thessil.worker(str(green[id]), or_rng, ZONE_SLOT + int(Items.ZONES[z].sector))

## Task 5.7: the style's own set dressing. A Clan hold hangs war banners
## along the foot of the mezzanine, between the stairs and the service bays.
func dress_region(f: int):
	bf = f
	if str(rs.get("dress", "")) != "banners" or is_quarter(f):
		return
	var bays: Array = FLOORS[f].get("bays", [])
	var x := 11
	while x < floor_w(f) - 2:
		var clear := not _is_stair_col(f, x) and not _is_stair_col(f, x + 1) and not _is_stair_col(f, x - 1)
		for bx in bays:
			if x >= int(bx) - 1 and x < int(bx) + 7:
				clear = false
		if clear:
			add_prop("vx_int_banner", at(f, x + 0.5, DECK_D + 2.3), ZONE_SLOT + 6, 0.0, Vector2(10, 6))
			lamp(at(f, x + 0.5, DECK_D + 2.6))
			x += 6
		else:
			x += 1

func build_floor(f: int):
	bf = f
	var w := floor_w(f)
	var o := oy(f)
	var rw := w * T
	var rh := H * T
	var fd: Dictionary = FLOORS[f]
	var stairs: Array = fd.stairs
	solids.append(Rect2(-40, o - 40, rw + 80, 40))
	solids.append(Rect2(-40, o, 40, rh))
	solids.append(Rect2(rw, o, 40, rh))
	solids.append(Rect2(-40, o + rh, rw + 80, 40))
	var dy := o + DECK_D * T
	for x in range(w):
		if not _is_stair_col(f, x):
			solids.append(Rect2(x * T, dy - 4.0, T, 10.0))
	for sx in stairs:
		solids.append(Rect2(float(sx) * T - 6.0, dy, 6.0, 2.0 * T))
		solids.append(Rect2(float(sx + 2) * T, dy, 6.0, 2.0 * T))
	# ---- floors (baked): carpet in each shop, light plating on the islands,
	# dark plating on the lanes with amber guide lines, hazard by the lifts
	var carpet := {}
	for z in range(Items.ZONES.size()):
		if zone_floor(z) != f:
			continue
		var r := shop_rect(z)
		for yy in range(int((r.position.y - o) / T), int((r.end.y - o) / T)):
			for xx in range(int(r.position.x / T), int(r.end.x / T)):
				carpet[Vector2i(xx, yy)] = z
	if fd.id == "food":
		for yy in range(ROW_S, ROW_S + SHOP_D + 1):
			for xx in range(24, 32):
				carpet[Vector2i(xx, yy)] = -1    # arcade corner
	var ais := aisles(f)
	for y in range(H):
		var up := y < DECK_D
		for x in range(w):
			var p := at(f, x + 0.5, y + 0.5)
			var lz := DECK_Z if up else 0.0
			var ord := (-9000.0 if up else -10000.0) + y * T
			var key := Vector2i(x, y)
			if carpet.has(key):
				if int(carpet[key]) < 0:
					add_static("vx_int_floor_shop", p, ZONE_SLOT, 0.0, lz, ord)
				else:
					depth.shops.floor_tile(int(carpet[key]), f, x, y, lz, ord)
				continue
			var nm := "vx_int_floor_walk" if not is_quarter(f) else "vx_int_floor_dark"
			if up:
				if y == 5 or y == DECK_D - 1:
					nm = "vx_int_floor_line"
			elif y == DECK_D or y == DECK_D + 1:
				nm = "vx_int_floor_dark"
			elif x < 10 and y == DECK_D + 2:
				nm = "vx_int_floor_hazard"
			elif y == DECK_D + 2 or y == ROW_S - 1:
				nm = "vx_int_floor_line"
			elif quarter.in_isle(ais, x + 0.5, y + 0.5) if is_quarter(f) else _in_isle(ais, x + 0.5, y + 0.5):
				continue        # a terrace (hall_depth.gd)
			elif is_quarter(f) and y > OruunQuarter.STREAM_ROW and x >= int(OruunQuarter.STREAM[0]) and x < int(OruunQuarter.STREAM[1]):
				continue        # the quarter's garden
			elif depth.channel(f, x, y):
				add_static("vx_int_dp_channel" + ("_v2" if x % 2 == 1 else ""), p, HALL_SLOT, 0.0, HallDepth.CHANNEL_LIFT, ord)
				continue
			if kit == "white" and not is_quarter(f) and nm in ["vx_int_floor_dark", "vx_int_floor_line"]:
				nm = "vx_int_dp_isle"      # the white plates glare under these lamps: a stone promenade instead
			add_static(Vary.tile(nm, x, y, f), p, HALL_SLOT, 0.0 if nm != "vx_int_floor_hazard" else PI, lz, ord)
	# ---- back wall: windows onto space behind the mezzanine shops
	for x in range(w):
		add_prop("vx_int_wall_back_window" if x % 4 == 1 else Vary.tile("vx_int_wall_back", x, int(o), 21), Vector2((x + 0.5) * T, o - 4.5), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	# ---- mezzanine edge: facade (service bays in it), railing, stairs
	var bays: Array = fd.get("bays", [])
	for x in range(w):
		if _is_stair_col(f, x):
			continue
		var p := Vector2((x + 0.5) * T, dy + 3.0)
		var in_bay := false
		for bx in bays:
			if x >= int(bx) and x < int(bx) + 6:
				in_bay = true
		if not in_bay:
			var fm: String = Vary.tile("vx_int_deck_front", x, f, 25)
			if x % 7 == 3 and x > 10:
				fm = "vx_int_wall_back_door"
			elif x % 7 == 5 and x > 10:
				fm = "vx_int_wall_back_window"
			add_prop(fm, p, HALL_SLOT, 0.0, Vector2.ZERO, 0.0, p.y)
		add_prop("vx_int_rail", Vector2(p.x, dy - 2.0), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z, dy - 2.0)
	for bx in bays:
		var bp := Vector2((float(bx) + 3.0) * T, dy + 4.0)
		add_prop("vx_int_service_bay", bp, HALL_SLOT, 0.0, Vector2.ZERO, 0.0, bp.y)
		lamp(bp + Vector2(0, 1.6 * T))
		add_spot("watch", bp + Vector2(1.2 * T, 1.5 * T), -PI * 0.5, 1)
	for sx in stairs:
		add_prop("vx_int_stairs_wide", Vector2((float(sx) + 1.0) * T, dy + T), HALL_SLOT, 0.0, Vector2.ZERO, 0.0, dy + 2.0 * T - 1.0)
	# ---- walls: low cutaway front wall, side walls
	for x in range(w):
		add_prop("vx_int_wall_front", Vector2((x + 0.5) * T, o + rh + 3.0), HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
	for y in range(H):
		var z := DECK_Z if y < DECK_D else 0.0
		for wx in [-3.0, rw + 3.0]:
			add_prop("vx_int_wall_side", Vector2(wx, o + (y + 0.5) * T), HALL_SLOT, 0.0, Vector2.ZERO, z)
	# ---- lift lobby at the west end: one lift that stops at every floor
	# (and the hangar from the concourse); you pick the floor inside
	var dests: Array = []
	if f == 0:
		dests.append(-1)
	for k in range(FLOORS.size()):
		if k != f:
			dests.append(k)
	var lp := at(f, LIFT_X, LIFT_ROW)
	add_lift_car(lp)
	lifts.append({"p": lp, "fl": f, "to": LIFT_ANY, "dests": dests, "label": "LIFT"})
	lamp(lp + Vector2(0, 1.5 * T))
	glow(lp + Vector2(0, 1.0 * T), 56.0, Color(0.35, 0.85, 1.0, 0.32))
	for sx in [-0.7, 0.0, 0.7]:
		add_spot("lift", lp + Vector2(sx * T, 1.3 * T), -PI * 0.5, 1)
	sign_at(at(f, 1.2, 16.0))
	for sx in stairs:
		sign_at(at(f, float(sx) - 1.0, DECK_D - 1.1))
	# ---- lights: along every lane, over the lobby
	for k in range(LANES.size()):
		if k == 2 and is_quarter(f):
			continue
		var lz := float(LANES[k])
		var step := 7.0
		var x0 := 4.0 if k > 0 else 3.0
		while x0 < w - 1:
			lamp(at(f, x0, lz))
			x0 += step
	# ---- the atrium islands
	var isles: Array = fd.get("isles", [])
	for i in range(ais.size() - 2):
		var a0: float = ais[i + 1]
		var a1: float = ais[i + 2]
		if i >= isles.size():
			break
		var cx := (a0 + a1) * 0.5
		var half_w := (a1 - a0) * 0.5 - 1.2
		if den and f == 0 and i == 1:          # a mast of stolen lamps where a station has its globe
			wonders = load("res://src/stations/deck_wonders.gd").new(self, "den")
			wonders.build()
		else:
			dress(f, str(isles[i][0]), cx, half_w, ISLE_A)
		dress(f, str(isles[i][1]), cx, half_w, ISLE_B)
	# ---- leaning on the railing, plants along it
	for x in range(3, w - 2, 3):
		if _is_stair_col(f, x) or _is_stair_col(f, x - 1) or _is_stair_col(f, x + 1):
			continue
		if x % 9 == 0:
			decor("plant", at(f, x + 0.5, DECK_D - 0.55), 0.0, Vector2(12, 10))
		else:
			add_spot("lean", at(f, x + 0.5, DECK_D - 0.45), PI * 0.5, 0)
	# ---- the floor's own pieces (free mezzanine and front-row space)
	match str(fd.id):
		"lobby":
			build_lobby(f)
		"food":
			build_food(f)
		"gear":
			build_gear(f)
		"ship":
			build_ship(f)
		OruunQuarter.ID:
			quarter.build()
	depth.shops.build_lounge(f)
	if not is_quarter(f):
		fill_rows(f)
	depth.build(f)

func _is_stair_col(f: int, x: int) -> bool:
	for sx in FLOORS[f].stairs:
		if x == int(sx) or x == int(sx) + 1:
			return true
	return false

func _in_isle(ais: Array, x: float, y: float) -> bool:
	if not ((y >= ISLE_A[0] and y <= ISLE_A[1] + 0.3) or (y >= ISLE_B[0] - 0.3 and y <= ISLE_B[1])):
		return false
	for i in range(1, ais.size() - 1):
		if x > float(ais[i]) + 1.0 and x < float(ais[i + 1]) - 1.0:
			return true
	return false

func sign_at(p: Vector2):
	add_prop("vx_int_wayfinder", p, HALL_SLOT, 0.0, Vector2(20, 8))
	signs.append({"p": p, "fl": floor_of(p)})

## Dress one half of an atrium island. cx: centre column; hw: half width
## (tiles); rows: the half's [first, last] row.
func dress(f: int, kind: String, cx: float, hw: float, rows: Array):
	var top: float = rows[0]
	var bot: float = rows[1]
	var mid := (top + bot) * 0.5
	var north := top < float(LANES[2])
	var lane_top := 1 if north else 2
	var lane_bot := 2 if north else 3
	match kind:
		"dining":
			for sx in [-1.0, 1.0]:
				var tp := at(f, cx + sx * minf(2.4, hw - 0.8), mid)
				decor("table", tp, 0.0, Vector2(30, 12))
				for side in [-1.0, 1.0]:
					add_spot("sit", tp + Vector2(side * 8.25, 0), 0.0 if side < 0 else PI, lane_top if north else lane_bot, tp.x + side * 14.0)
			decor("planter", at(f, cx, mid), 0.0, Vector2(26, 18))
			decor("plant", at(f, cx - minf(2.4, hw - 0.8), top + 0.3), 0.0, Vector2(12, 10))
			decor("plant", at(f, cx + minf(2.4, hw - 0.8), bot - 0.3), 0.0, Vector2(12, 10))
			lamp(at(f, cx, mid))
		"seats":
			for sx in [-1.0, 1.0]:
				var bp := at(f, cx + sx * 2.0, bot - 0.6)
				decor("bench", bp, 0.0, Vector2(20, 10))
				for side in [-1.0, 1.0]:
					add_spot("sit", bp + Vector2(side * 4.5, 3.0), PI * 0.5, lane_bot)
			if str(FLOORS[f].id) == "gear" and north:
				depth.centrepiece(f, at(f, cx, top + 1.2))
			else:
				decor("planter", at(f, cx, top + 1.0), 0.0, Vector2(26, 18))
			decor("plant", at(f, cx - 2.6, top + 0.8), 0.0, Vector2(12, 10))
			decor("plant", at(f, cx + 2.6, top + 0.8), 0.0, Vector2(12, 10))
		"plants":
			decor("planter", at(f, cx - 2.2, mid), 0.0, Vector2(26, 18))
			decor("planter", at(f, cx + 2.2, mid), 0.0, Vector2(26, 18))
			if hw > 3.0:
				depth.centrepiece(f, at(f, cx, mid - 0.4))
			decor("bench", at(f, cx, bot - 0.5), 0.0, Vector2(20, 10))
			add_spot("sit", at(f, cx, bot - 0.5) + Vector2(4.5, 3.0), PI * 0.5, lane_bot)
		"globe":
			var gp := at(f, cx, mid)
			add_prop("vx_int_holo_globe", gp, HALL_SLOT, 0.0, Vector2(30, 22))
			lamp(gp)
			glow(gp, 70.0, Color(0.3, 0.9, 1.0, 0.22))
			for sx in [-1.0, 1.0]:
				add_spot("watch", gp + Vector2(sx * 1.2 * T, 1.3 * T), -PI * 0.5, lane_bot)
				decor("plant", gp + Vector2(sx * 2.6 * T, 0), 0.0, Vector2(12, 10))
		"board":
			var bp2 := at(f, cx, mid - 0.3)
			add_prop("vx_int_mission_board", bp2, ZONE_SLOT + 5, 0.0, Vector2(64, 10))
			var cz := Items.zone_index("hidden" if den else "contracts")
			add_display(bp2 + Vector2(0, 1.0 * T), {"kind": "missions", "key": "illegal" if den else "legal"}, cz, "none", 0.0, 0.0, false, Vector2.ZERO)
			lamp(bp2 + Vector2(0, T))
			for sx in [-1.6, 1.6]:
				add_spot("watch", bp2 + Vector2(sx * T, 1.4 * T), -PI * 0.5, lane_bot)
		"terminals":
			for sx in [-2.0, 0.0, 2.0]:
				var tp2 := at(f, cx + sx, mid)
				add_prop("vx_int_terminal", tp2, HALL_SLOT, 0.0, Vector2(10, 8))
				add_spot("watch", tp2 + Vector2(0, 11), -PI * 0.5, lane_bot)
			decor("plant", at(f, cx - 3.4, mid), 0.0, Vector2(12, 10))
			decor("plant", at(f, cx + 3.4, mid), 0.0, Vector2(12, 10))
		"vending":
			for sx in [-2.4, -0.8, 0.8]:
				var vp := at(f, cx + sx, mid - 0.3)
				add_prop("vx_int_vending", vp, ZONE_SLOT + 2, 0.0, Vector2(18, 10))
				add_spot("watch", vp + Vector2(0, 14), -PI * 0.5, lane_bot)
			decor("bench", at(f, cx + 2.6, mid), PI * 0.5, Vector2(10, 20))
		"armour":
			for sx in [-2.2, 0.0, 2.2]:
				var ap := at(f, cx + sx, mid)
				add_prop("vx_int_armour_stand", ap, ZONE_SLOT + 1, 0.0, Vector2(18, 12))
				add_spot("watch", ap + Vector2(0, 16), -PI * 0.5, lane_bot)
			lamp(at(f, cx, mid))
		"weapons":
			var wp := at(f, cx, mid - 0.4)
			add_prop("vx_int_weapon_wall", wp, ZONE_SLOT + 1, 0.0, Vector2(50, 10))
			add_spot("watch", wp + Vector2(-12, 16), -PI * 0.5, lane_bot)
			add_spot("watch", wp + Vector2(14, 16), -PI * 0.5, lane_bot)
			decor("plant", at(f, cx - 3.0, mid), 0.0, Vector2(12, 10))
			decor("plant", at(f, cx + 3.0, mid), 0.0, Vector2(12, 10))
		"ship_holo":
			var hp := at(f, cx, mid)
			add_prop("vx_int_platform", hp, HALL_SLOT, 0.0, Vector2(80, 44))
			holos.append({"p": hp, "fl": f, "key": holos.size()})
			lamp(hp)
			glow(hp, 80.0, Color(0.3, 0.9, 1.0, 0.18))
			add_spot("watch", hp + Vector2(-2.2 * T, 1.8 * T), -PI * 0.5, lane_bot)
			add_spot("watch", hp + Vector2(2.2 * T, 1.8 * T), -PI * 0.5, lane_bot)
		"crates":
			Clutter.pile(_clut_add, "cargo", at(f, cx - 2.4, mid), 2, Vector2.RIGHT, 22.0)
			add_prop("vx_int_loader_bot", at(f, cx + 0.4, mid + 0.3), HALL_SLOT, PI, Vector2(20, 16))
			add_prop("vx_int_fuel_cart", at(f, cx + 2.6, mid), HALL_SLOT, 0.0, Vector2(26, 16))
			add_spot("watch", at(f, cx - 0.8, bot + 0.2), -PI * 0.5, lane_bot)

## The concourse: the doors to the ship sales hall at the back of the
## mezzanine, a lounge under a big screen, pillars by the lift lobby.
func build_lobby(f: int):
	if has_hall():
		build_hall_gate(f)
	# mezzanine lounge between the contract hub and the back room, under a
	# big screen on the back wall
	build_lounge(f)

## Ships are sold in capital cities (audit v0.71): station exchanges no
## longer open onto the Sales Hall, which you walk into from a capital
## city's showroom (v0.77).
func has_hall() -> bool:
	return house() != ""

## The ship auction held here (careers/auctions.gd HOUSES), "" for none: The
## Drop off Gallows Rock's lobby, The Round on the Central Free Port's deck.
func house() -> String:
	if g.get("auctions") == null or bool(opts.get("home", false)):
		return ""
	var h: String = g.auctions.house_at(g.db.system_of(int(opts.get("wi", g.S.current))))
	return h if den == (h == "drop") else ""

func hall_name() -> String:
	return str(g.auctions.HOUSES[house()].name).to_upper() if house() != "" else "SHIP SALES HALL"

## The doors of an auction house at p, for whoever builds them.
func add_house_door(f: int, p: Vector2, z: float):
	var rough := house() == "drop"
	add_prop("vx_au_door" + ("_b" if rough else ""), p, HALL_SLOT, 0.0, Vector2(92, 18), z)
	glow(p + Vector2(0, 1.4 * T), 110.0, Color(1.0, 0.35, 0.25, 0.26) if rough else Color(1.0, 0.76, 0.4, 0.3))
	lamp(p + Vector2(0, 1.4 * T))
	add_spot("watch", p + Vector2(2.6 * T, 1.8 * T), PI * 0.75, 0)

func build_hall_gate(f: int):
	if house() != "":
		add_house_door(f, at(f, 38.5, 1.0), DECK_Z)
		return
	var gp := at(f, 38.5, 0.9)
	add_prop("vx_int_showroom_gate", gp, ZONE_SLOT + 4, 0.0, Vector2(168, 20), DECK_Z)
	add_prop("vx_int_banner", at(f, 34.4, 0.6), ZONE_SLOT + 4, 0.0, Vector2.ZERO, DECK_Z)
	add_prop("vx_int_banner", at(f, 42.6, 0.6), ZONE_SLOT + 4, 0.0, Vector2.ZERO, DECK_Z)
	for x in range(35, 43):
		for y in range(1, 5):
			add_static("vx_int_floor_shop", at(f, x + 0.5, y + 0.5), ZONE_SLOT + 4, 0.0, DECK_Z, -9000.0 + y * T + 1.0)
	lamp(gate_point())
	lamp(gate_point() + Vector2(0, 2.0 * T))
	glow(gate_point(), 120.0, Color(0.2, 0.85, 0.75, 0.22))
	add_spot("lift", gate_point(), -PI * 0.5, 0)

func build_lounge(f: int):
	add_prop("vx_int_screen", at(f, 22.0, -0.1), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	for sx in [19.8, 24.2]:
		var bp := at(f, sx, 3.0)
		decor("bench", bp, 0.0, Vector2(20, 10))
		add_spot("sit", bp + Vector2(4.5, 3.0), PI * 0.5, 0)
		add_spot("sit", bp + Vector2(-4.5, 3.0), PI * 0.5, 0)
	decor("planter", at(f, 22.0, 1.4), 0.0, Vector2(26, 18))
	add_prop("vx_int_banner", at(f, 9.4, 0.6), ZONE_SLOT + 5, 0.0, Vector2.ZERO, DECK_Z)
	add_prop("vx_int_pillar", at(f, 10.6, DECK_D + 1.4), HALL_SLOT, 0.0, Vector2(16, 16))
	add_prop("vx_int_pillar", at(f, 7.2, ROW_S - 0.4), HALL_SLOT, 0.0, Vector2(16, 16))

## The consumables floor: the arcade corner (arcade/spots.gd) and the dining terrace.
func build_food(f: int):
	games = Spots.new(g, "den")
	for i in range(4):
		var ap := at(f, 25.2 + i * 1.9, ROW_S + 3.4)
		solids.append(games.put(["swarm", "rock", "hull", "swarm"][i], ap))
		add_spot("watch", ap + Vector2(0, 1.2 * T), -PI * 0.5, 3, ap.x + 0.95 * T, [ap + Vector2(0.95 * T, 1.2 * T)])
	lamp(at(f, 28.0, ROW_S + 2.5))
	glow(at(f, 28.0, ROW_S + 3.5), 120.0, Color(0.7, 0.35, 1.0, 0.24))
	# dining terrace on the mezzanine east of the shops
	for x in [38.6, 42.2, 45.8]:
		for y in [2.0, 5.6]:
			var tp := at(f, x, y)
			decor("table", tp, 0.0, Vector2(30, 12))
			for side in [-1.0, 1.0]:
				add_spot("sit", tp + Vector2(side * 8.25, 0), 0.0 if side < 0 else PI, 0, tp.x + side * 14.0)
	add_prop("vx_int_screen", at(f, 42.2, -0.1), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	lamp(at(f, 42.2, 4.0))

## The outfitters: a window lounge on the mezzanine.
func build_gear(f: int):
	add_prop("vx_int_screen", at(f, 41.0, -0.1), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	for x in [38.0, 43.0]:
		decor("bench", at(f, x, 3.2), 0.0, Vector2(20, 10))
		add_spot("sit", at(f, x, 3.2) + Vector2(4.5, 3.0), PI * 0.5, 0)
		add_spot("sit", at(f, x, 3.2) + Vector2(-4.5, 3.0), PI * 0.5, 0)
	decor("planter", at(f, 40.5, 1.2), 0.0, Vector2(26, 18))

## The shipworks: a lounge on the mezzanine, a cargo pickup in front, both
## east of the shops (paint and decor end at column 52).
func build_ship(f: int):
	add_prop("vx_int_screen", at(f, 56.0, -0.1), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	for x in [54.2, 57.6]:
		decor("bench", at(f, x, 3.2), 0.0, Vector2(20, 10))
		add_spot("sit", at(f, x, 3.2) + Vector2(4.5, 3.0), PI * 0.5, 0)
	for x in [43.0, 54.0, 57.0]:
		if int(x) % 2 == 1:
			add_prop("vx_int_crate_2x2", at(f, x, ROW_S + 3.0), HALL_SLOT, 0.0, Vector2(30, 24))
		else:
			Clutter.pile(_clut_add, "cargo", at(f, x, ROW_S + 3.0), 2, Vector2.RIGHT, 22.0)
	add_prop("vx_int_loader_bot", at(f, 55.6, ROW_S + 1.4), HALL_SLOT, 0.0, Vector2(20, 16))
	add_prop("vx_int_pillar", at(f, 10.6, DECK_D + 1.4), HALL_SLOT, 0.0, Vector2(16, 16))

## Free space in the front row and the west end of the mezzanine: vending,
## plants, a bench.
func fill_rows(f: int):
	var w := floor_w(f)
	var used := {}
	for z in range(Items.ZONES.size()):
		if zone_floor(z) == f and Items.ZONES[z].row == "s":
			for c in range(int(Items.ZONES[z].col), int(Items.ZONES[z].col) + SHOP_W):
				used[c] = true
	if FLOORS[f].id == "food":
		for c in range(24, 32):
			used[c] = true
	if FLOORS[f].id == "ship":
		for c in range(41, w):
			used[c] = true
	var c0 := 8
	var n := 0
	while c0 < w - 2:
		if used.has(c0) or used.has(c0 + 1) or used.has(c0 + 2):
			c0 += 1
			continue
		var k := n % 3
		n += 1
		var p := at(f, c0 + 1.5, ROW_S + 1.6)
		if k == 0:
			add_prop("vx_int_vending", p, ZONE_SLOT + 2, PI, Vector2(18, 10))
			add_spot("watch", p + Vector2(0, -14), PI * 0.5, 3)
		elif k == 1:
			decor("planter", p, 0.0, Vector2(26, 18))
			Clutter.pile(_clut_add, "green", p + Vector2(1.25 * T, 0.5 * T), 1)
		else:
			decor("bench", p + Vector2(0, 0.6 * T), PI, Vector2(20, 10))
			add_spot("sit", p + Vector2(4.5, 0.6 * T - 3.0), -PI * 0.5, 3)
		c0 += 3
	# west end of the mezzanine (above the lift lobby)
	decor("planter", at(f, 1.6, 5.6), 0.0, Vector2(26, 18))
	Clutter.pile(_clut_add, "green", at(f, 1.4, 3.4), 1)
	# south-west corner of the lobby
	decor("plant", at(f, 1.2, ROW_S + 0.6), 0.0, Vector2(12, 10))
	decor("bench", at(f, 4.0, ROW_S + 3.0), 0.0, Vector2(20, 10))
	add_spot("sit", at(f, 4.0, ROW_S + 3.0) + Vector2(-4.5, 3.0), PI * 0.5, 3, 4.0 * T - 4.5)

## One open shop: the sign frame over its street edge, its counter at the
## back with the keeper behind, and up to six displays in two rows.
## GREEN THUMB (Decor & Plants) is dressed with its own stock (v0.25 decor).
func _dress_garden(r: Rect2, north: bool):
	var back := r.position.y + 0.9 * T if north else r.end.y - 0.9 * T
	var dir := 1.0 if north else -1.0
	add_prop("vx_decor_tree_small", Vector2(r.end.x - 0.9 * T, back), 0, 0.0, Vector2(20, 18))
	add_prop("vx_decor_palm", Vector2(r.position.x + 0.4 * T, back + dir * 1.1 * T), 0, 0.0, Vector2(14, 12))
	add_prop("vx_decor_bloom", Vector2(r.end.x - 0.5 * T, back + dir * 2.0 * T), 0, 0.0, Vector2(12, 12))
	add_prop("vx_decor_bamboo", Vector2(r.position.x + 0.4 * T, back + dir * 2.4 * T), 0, 0.0, Vector2(14, 10))
	lamp(Vector2(r.end.x - 1.4 * T, back + T))

## Is this shop open here? Gallows Rock opens only DEN_ZONES. Elsewhere
## the style shutters some shops (task 5.7: no barber in a Swarm station),
## and the Back Room opens as a black market only in lawless space.
func zone_open(z: int) -> bool:
	var id := str(Items.ZONES[z].id)
	if den:
		return DEN_ZONES.has(id)
	if id == "hidden":
		return fence
	if id == "yard" and not g.first_ship.complete():
		return false
	return not rs.get("closed", []).has(id)

## A closed shop: a low front with its unit piled with cargo, walled off.
func build_shutter(z: int):
	var zd: Dictionary = Items.ZONES[z]
	bf = zone_floor(z)
	var r := shop_rect(z)
	var north: bool = zd.row == "n"
	var front := shop_front(z)
	add_prop("vx_int_shopfront_low", front, HALL_SLOT, 0.0 if north else PI, Vector2.ZERO, DECK_Z if north else 0.0, front.y + (0.5 if north else -0.5))
	solids.append(Rect2(r.position.x, front.y - 5.0, r.size.x, 10.0))
	Clutter.pile(_clut_add, "cargo", r.get_center(), 3, Vector2.RIGHT, 26.0)

func build_shop(z: int):
	var zd: Dictionary = Items.ZONES[z]
	var f := zone_floor(z)
	bf = f
	var slot := ZONE_SLOT + int(zd.sector)
	var r := shop_rect(z)
	var north: bool = zd.row == "n"
	if str(zd.id) == "decor":
		_dress_garden(r, north)
	var fz := shop_z(z)
	var lane := 0 if north else 3
	var front := shop_front(z)
	# the front row is seen from behind, so it gets a low open front
	var fname := "vx_int_shopfront_" + str(zd.front) if north else "vx_int_shopfront_low"
	if Showroom.front_model(str(zd.id), north) != "":
		fname = Showroom.front_model(str(zd.id), north)
	add_prop(fname, front, slot, 0.0 if north else PI, Vector2.ZERO, fz, front.y + (0.5 if north else -0.5))
	for sgn in [-1.0, 1.0]:
		solids.append(Rect2(front + Vector2(sgn * 3.35 * T - 5.0, -5.0), Vector2(10, 10)))
	# shops stage 1: the gun and armour shops are laid out as showrooms
	if Showroom.handles(str(zd.id), north):
		Showroom.build(self, z, items.stock(str(zd.id)))
		return
	# the barber, the clothes shop and the food places have fittings of
	# their own instead of the generic counter
	if Showroom.FITTED.has(str(zd.id)):
		Showroom.build_floor(self, z, items.stock(str(zd.id)), north)
		return
	# counter and keeper at the back of the shop
	var back_y: float = r.position.y + 0.9 * T if north else r.end.y - 0.9 * T
	var till := Vector2(r.get_center().x, back_y)
	var ctr := "vx_int_" + str(zd.get("ctr", "counter"))
	var cw: int = {"vx_int_noodlebar": 60, "vx_int_bar": 72}.get(ctr, 50)
	add_prop(ctr, till, slot, 0.0 if north else PI, Vector2(cw, 16), fz)
	var kp := till + Vector2(0, -15 if north else 15)
	if ctr == "vx_int_bar":
		kp = till + Vector2(0, -2 if north else 2)
	keepers.append({"p": kp, "zone": z, "fl": f, "room": r.grow(-2.0), "face": PI * 0.5 if north else -PI * 0.5, "state": "idle", "st": 0.0, "inside": false, "z": fz})
	solids.append(Rect2(kp - Vector2(10, 6), Vector2(20, 12)))
	# not where the ONLY SOLD HERE strip stands (station_ads.gd)
	if ctr == "vx_int_counter" and not (str(Items.ZONES[z].id) == "modules" and items.keepsake() != ""):
		add_prop("vx_int_kiosk_brand", till + Vector2(-3.0 * T, 0), slot, 0.0, Vector2(12, 10), fz)
	lamp(r.get_center())
	var lc: Color = Items.livery(z)
	glow(front + Vector2(0, 0.6 * T if north else -0.6 * T), 110.0, Color(lc.r, lc.g, lc.b, 0.16))
	var cdir := 1.0 if north else -1.0
	if ctr == "vx_int_counter":
		# a queue for the counter: three places stepping out toward the street
		var q := {"slots": [], "occ": [], "face": -PI * 0.5 if north else PI * 0.5, "lane": lane, "zone": z}
		for k in range(3):
			q.slots.append(till + Vector2(0.8 * T, cdir * (17.0 + 13.0 * k)))
			q.occ.append(null)
		queues[f].append(q)
	else:
		# stools along the bar: sit and eat
		var n := 5 if ctr == "vx_int_noodlebar" else 6
		var span := 72.0 if ctr == "vx_int_noodlebar" else 80.0
		for k in range(n):
			var sp := till + Vector2(-span * 0.5 + span * (k + 0.5) / n, cdir * 13.0)
			add_spot("sit", sp, -PI * 0.5 if north else PI * 0.5, lane, sp.x)
	# displays: two rows of three across the shop floor
	var stock: Array = items.stock(str(zd.id))
	# shops stage 4: these keep their counter and lay their floor out as
	# a showroom (busts, rails, cabinets)
	if Showroom.FLOOR_SHOPS.has(str(zd.id)):
		Showroom.build_floor(self, z, stock, north)
		return
	for i in range(stock.size()):
		var row := i / 3
		var col := i % 3
		var dyy: float = (2.3 + row * 1.5) if north else (shop_size(z).y - 2.3 - row * 1.5)
		var p := Vector2(r.position.x + (1.6 + col * 2.4) * T, r.position.y + dyy * T)
		var it: Dictionary = stock[i]
		var big := str(it.kind) in ["hull", "insure", "spare", "shipdir"]
		if str(it.kind) == "wardrobe":
			add_prop("vx_int_mirror", p, slot, 0.0, Vector2(18, 8), fz)
			add_display(p + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			continue
		if str(it.kind) in ["suitshop", "catalogue"]:
			add_prop("vx_int_terminal", p, slot, 0.0, Vector2(14, 8), fz)
			add_display(p + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			add_spot("browse", p + Vector2(11, 15), -PI * 0.5 - 0.5, lane, p.x + 11)
			continue
		add_display(p, it, z, "pedestal", 9.0, 18.0 if big else 0.0, true, Vector2(16, 12))
		add_spot("browse", p + Vector2(11, 15), -PI * 0.5 - 0.5, lane, p.x + 11)

## Displays: {p, item, zone, fl} plus how they are shown (base, hover h in
## voxels, model size sc in voxels across, spin).
func add_display(p: Vector2, item: Dictionary, z: int, base := "pedestal", h := 9.0, sc := 0.0, spin := true, solid := Vector2(16, 12)) -> Dictionary:
	var d := {"p": p, "item": item, "zone": z, "fl": bf, "info": {}, "t": -1.0, "base": base, "h": h, "sc": sc, "spin": spin}
	displays.append(d)
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))
	return d

## A free spot on a floor's lanes.
func rand_spot(up, f := -1) -> Vector2:
	if f < 0:
		f = fl
	var lane := 0 if bool(up) else 1 + rng.randi() % 3
	for _i in range(20):
		var p := Vector2(rng.randf_range(5.0, floor_w(f) - 3.0) * T, lane_y(f, lane))
		if not blocked(p, 6.0) and _stair_k(p) < 0.0:
			return p
	return Vector2(floor_w(f) * 0.5 * T, lane_y(f, lane))

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	return false

# ------------------------------------------------------------------ lifts

func hangar_lift() -> Dictionary:
	for l in lifts:
		if -1 in l.dests:
			return l
	return lifts[0]

## The lift on a floor (one per floor since v0.87; k is kept for old calls).
func lift_on(f: int, _k := 0) -> Dictionary:
	for l in lifts:
		if int(l.fl) == f:
			return l
	return lifts[0]

## The lift on floor f that goes to floor `to` (-1 the hangar), or {}.
func lift_to(f: int, to: int) -> Dictionary:
	for l in lifts:
		if int(l.fl) == f and to in l.dests:
			return l
	return {}

## Where the lift on your floor goes: [{to, label, sub, here}], the hangar
## first, then every floor top-down from the concourse.
func lift_dests() -> Array:
	var out: Array = []
	if fl == 0:
		out.append({"to": -1, "label": "HANGAR", "sub": "Down to your ship's bay", "here": false})
	for k in range(FLOORS.size()):
		var fd: Dictionary = FLOORS[k]
		out.append({"to": k, "label": "L%d  %s" % [int(fd.lv), floor_name(k)], "sub": str(fd.sub), "here": k == fl})
	return out

## Ride the lift to a pick from lift_dests(): -1 the hangar, else a floor.
func ride_to(to: int) -> bool:
	if to == -1:
		if fl != 0:
			return false
		bank.go(player, car_of(lift_on(fl)), leave)
		return true
	return ride(to)

## The doors of a lift that stands at p (lift_car.gd), facing the room.
func add_lift_car(p: Vector2):
	var c = bank.add(p + Vector2(0, 10), floor_z(p))
	solids.append(c.solid())
	depth.cast(bf, "vx_lf_%s_front" % c.kit, p, Vector2(66, 40), floor_z(p))

## The lift car at one of lifts, or null where the way out is a door.
func car_of(l: Dictionary):
	var c = bank.nearest(l.p)
	return c if c != null and c.p.distance_to(l.p) < 24.0 else null

## Step into the lift: the floor picker (a kiosk over the room).
func open_lift():
	open_modal(LiftPanel.new(g, self))

func lift_front(l: Dictionary) -> Vector2:
	return (l.p as Vector2) + Vector2(0, 1.4 * T)

## The sales hall doors on the concourse (in front of them, on the mezzanine).
func gate_point() -> Vector2:
	return at(0, 38.5, 2.3)

## Ride a lift to another floor: you step out of the lift that comes back.
func ride(to: int) -> bool:
	if to < 0 or to >= FLOORS.size() or to == fl:
		return false
	if bank.busy():
		return false
	bank.floor_ride(player, bank.nearest(player.p), floor_name(to), int(FLOORS[to].lv) > int(FLOORS[fl].lv), _step_out.bind(to))
	return true

func _step_out(to: int):
	var l: Dictionary = lift_on(to)
	enter_floor(to)
	player.p = lift_front(l)
	player.face = PI * 0.5
	bank.arrive(player, car_of(l))
	if g.smoke:
		player.p = lift_front(l)
	cam = player.p
	if buddy != null and buddy.has_method("place_near"):
		buddy.place_near()
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)

## Into the ship sales hall (another scene); a note until it opens.
func showroom() -> bool:
	if house() != "":
		return g.auction_enter(house())
	if g.has_method("sales_hall_enter"):
		g.call("sales_hall_enter")
		return true
	g.notify("Showroom closed", Color("#ffcf4a"))
	return false

func enter_floor(f: int):
	fl = f
	arrived_t = t
	light_floor(f)
	if is_quarter(f) and g.get("codex") != null:
		g.codex.meet_oruun()
	if crowd != null:
		if g.get("codex") != null and crowd.npcs.any(func(n): return str(n.look.get("race", "")) == "thessil"):
			g.codex.discover("fac_thessil")
		crowd.wake(f)
	if baked_floor != f:
		rebake_floor()

## The station's light, or the Oruun quarter's own.
func light_floor(f: int):
	if quarter == null:
		return
	var q := is_quarter(f)
	var lk: Dictionary = quarter.look if q else rs
	lamp_col = Color(str(lk.lamp)) if q or not den else DEN_LAMP
	lamp_k = float(lk.lamp_k)
	pool_col = Color(str(lk.pool))
	bg.color = Color(str(lk.bg))
	vox.material.set_shader_parameter("amb_col", Color(str(lk.amb)))
	vox.set_tint(HALL_SLOT, Color(str(lk.hall)) if q or not den else DEN_HALL)

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	flash = maxf(0.0, flash - dt * 2.5)
	g.boosts.step(dt, self)
	fade = maxf(0.0, fade - dt * 2.2)
	bank.step(dt, player, crowd.floors[fl].map(func(n): return n.p))
	if not leaving and modal == null and not bank.busy() and not (g.get("scenes") != null and g.scenes.busy()):
		walk(dt)
	everyday.step(dt)
	if jukebox != null:
		jukebox.step(dt)
	var pf := floor_of(player.p)
	if pf != fl:
		enter_floor(pf)
	crowd.step(dt, fl)
	if pets != null:
		pets.step(dt)
	if shelter != null:
		shelter.step(dt)
	if tank != null and fl == 0 and visible_at(tank.p, 120.0):
		tank.step(minf(dt, 0.1))
	if fun != null:
		fun.step(dt)
	moves.step_all(dt, player.p, crowd.floors[fl].filter(func(n): return not bool(n.get("moving", false))).map(func(n): return n.p), g.settings.get("motion", false), g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	var quiet: bool = leaving or modal != null or near is Dictionary or get("hush") == true
	talk.step(dt, player.p, crowd.floors[fl], quiet)
	if regulars != null:
		regulars.step(dt, player.p, leaving or modal != null or get("hush") == true)
	update_near()
	if near == null and not leaving and modal == null:
		near = meet_near()
	if everyday.sat():
		near = null
	elif not leaving and modal == null and (near == null or near is Dictionary and near.has("line")):      # a tram stop reaches far
		var own = _everyday_near()
		near = own if own != null else near
	shopkeep.step(dt, keepers.filter(func(k): return int(k.fl) == fl))
	if roster != null:
		roster.step(dt, player.p, leaving or modal != null or get("hush") == true)
	if day != null:
		day.step(dt)
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, floor_z(player.p) * vt) if gaze == null else gaze
	var look: Dictionary = near if near is Dictionary and near.has("item") and near.has("zone") else {}
	lean.step(dt, look, look.p - Vector2(0, display_z(look) * vt) if not look.is_empty() else Vector2.ZERO, player.moving,
		not leaving and not seated and gaze == null and not g.settings.get("motion", false), modal != null)
	var z := ZOOM * FootZoom.tick(dt) * lean.factor()
	var hw := vs.x * 0.5 / z
	var hh := vs.y * 0.5 / (z * sy)
	focus = lean.focus(focus, Vector2(hw, hh), g.touch)
	cam = cam.lerp(focus, minf(1.0, dt * cam_rate)) if dt > 0.0 and fade <= 0.0 else focus
	clamp_cam(hw, hh)
	world.scale = Vector2(z, z * sy)
	world.position = (vs * 0.5 - cam * world.scale + skid.motion.jolt(g)).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	bg.position = Vector2.ZERO
	vox.view_tan = vt
	vox.xray_k = FootZoom.xray(vox.xray_k, hidden_at(player.p), dt)
	vox.xray_p = player.p
	if gaze == null and lean.settled() and FootZoom.needs_bake(baked_scale, world.scale, FootZoom.settled()):
		baked_scale = world.scale
		for b in bakes:
			b.bake(world.scale, vt)
		pools.queue_redraw()
	vox.queue_redraw()
	shade.queue_redraw()
	flows.queue_redraw()
	panel.refresh()

func walk(dt: float):
	if everyday.hold(g.controls.move_vector()):
		return
	# v0.57 eased steps: the input ramps up and down over a beat (Gait)
	var dir: Vector2 = skid.lead(Gait.ease_move(player, g.controls.move_vector(), dt), dt)
	player.moving = dir.length() > 0.02
	Gait.heading(player, dir, dt)
	if not player.moving:
		return
	var p: Vector2 = player.p
	if on_stairs(p):
		dir.x *= 0.3
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var sp: float = SPEED * stair_slow(p) * (1.0 + g.highs.pace())
	var step: Vector2 = dir * sp * dt
	step = slide(p, step)
	if not blocked(p + step, 7.0):
		p += step
	else:
		if not blocked(p + Vector2(step.x, 0), 7.0):
			p.x += step.x
		if not blocked(p + Vector2(0, step.y), 7.0):
			p.y += step.y
	player.p = p
	player.walk = float(player.walk) + step.length()

## A step as the walls let you take it (deck_room.gd: along a slanted one).
func slide(_p: Vector2, step: Vector2) -> Vector2:
	return step

## Who keeps this shop (folk.gd), dressed for the job in the sector's colour.
func keeper_who(k: Dictionary) -> Dictionary:
	if not k.has("folk"):
		var z: Dictionary = Items.ZONES[k.zone]
		k["folk"] = Folk.make(Folk.keeper_job(str(z.id)), int(opts.get("wi", 0)) * 97 + int(k.p.x), Folk.near(Items.SECTORS[int(z.sector)].livery))
	return k.folk

## The nearest lift on your floor.
func nearest_lift() -> Vector2:
	var best := Vector2.ZERO
	var bd := INF
	for l in lifts:
		if int(l.fl) == fl and (l.p as Vector2).distance_to(player.p) < bd:
			bd = (l.p as Vector2).distance_to(player.p)
			best = l.p
	return best

func update_near():
	near = null
	var best := REACH
	var pz := floor_z(player.p)
	for d in displays:
		if int(d.fl) != fl or absf(display_z(d) - pz) > STEP or d.get("gone", false):
			continue
		var dist: float = player.p.distance_to(d.get("ap", d.p + Vector2(0, 10)))
		if dist < best:
			best = dist
			near = d
	for l in lifts:
		if int(l.fl) != fl:
			continue
		var q: Vector2 = (l.p as Vector2) + Vector2(0, 1.2 * T)
		if player.p.distance_to(q) < 26.0 and absf(floor_z(q) - pz) < STEP:
			near = {"kind": "lift", "p": l.p, "to": LIFT_ANY, "label": l.label}
	if near == null and games != null and not games.near(player.p).is_empty():
		var m: Dictionary = games.near(player.p)
		near = {"kind": "tram", "p": m.p, "machine": m, "title": g.arcade.title(m.kind).to_upper(), "what": "Have a go"}
	if near == null and shelter != null and fl == 0:
		near = shelter.near(player.p)
	if near == null and tank != null and fl == 0:
		near = tank.near(player.p)
	if near == null and jukebox != null and jukebox.close():
		near = {"kind": "tram", "p": jukebox.p, "jukebox": true, "title": "JUKEBOX", "what": "Choose what the bar hears"}
	if fl == 0 and player.p.distance_to(gate_point()) < 34.0 and has_hall():
		near = {"kind": "lift", "p": gate_point() - Vector2(0, 0.9 * T), "to": -2, "label": hall_name()}
		if house() != "":
			near["title"] = hall_name()
			near["what"] = "Ship auctions: %s" % str(g.auctions.HOUSES[house()].motto).to_lower()

## Does the bar have a jukebox? The Vharr have no use for one.
func takes_jukebox() -> bool:
	return kit != "hive" or lent

## What is there for anybody: a machine, a stall, a free seat.
func _everyday_near():
	var a: Dictionary = everyday.near()
	if not a.is_empty():
		return {"kind": "tram", "p": a.p, "thing": a, "title": everyday.title(a), "what": everyday.what(a)}
	var s: Dictionary = everyday.near_seat(spots[fl], [])
	return null if s.is_empty() else {"kind": "tram", "p": s.p, "seat": s, "title": "SEAT", "what": "Sit down"}

## With nothing else in reach: the rescue desk, or whoever you stand beside
## (onfoot/crew.gd). Inside a shop the use key is its terminal, so there only
## somebody looking for a ship.
func meet_near():
	if desk_p != Vector2.INF and fl == desk_fl and player.p.distance_to(desk_p + Vector2(0, 14)) < 30.0:
		return {"kind": "person", "p": desk_p, "desk": true, "title": "RESCUE DESK", "what": "Send a crew out for a lost pod"}
	var them = meet.near()
	if them == null:
		them = g.crew.beside(self, crowd.floors[fl], shop_at(player.p) >= 0)
		var pet = pets.near() if pets != null else null
		if pet != null and (them == null or float(pet.d) < (them.p as Vector2).distance_to(player.p)):
			return pet
	return them

## The rescue desk stands by the lift to the hangars, where there is room.
func rescue_desk():
	if crowd == null or str(crowd.guard_model) == str(crowd.VHARR):
		return
	var l: Dictionary = hangar_lift()
	var at0: Vector2 = lift_front(l)
	desk_fl = floor_of(at0)
	desk_p = desk_place()
	for i in range(120 if desk_p == Vector2.INF else 0):      # round and out from it, never right in front
		var p: Vector2 = at0 + Vector2.from_angle(i * 2.4) * Vector2(1.2, 0.8) * (2.6 + 0.07 * i) * T
		if absf(floor_z(p) - floor_z(at0)) < 1.0 and absf(floor_z(p + Vector2(0, 14)) - floor_z(at0)) < 1.0 and not blocked(p, 26.0) and not blocked(p + Vector2(0, 20), 10.0) and bank.cars.all(func(c): return absf(c.front().x - p.x) > 46.0 or absf(c.front().y + 10.0 - p.y) > 46.0):
			desk_p = p
			break
	if desk_p == Vector2.INF:
		return
	desk_who = Folk.make("medic", int(opts.get("wi", 0)) * 31 + 7)
	solids.append(Rect2(desk_p - Vector2(24, 16), Vector2(48, 24)))

## A place kept for it, or INF: wherever there is room by the lift.
func desk_place() -> Vector2:
	return Vector2.INF

## The rescue desk with somebody behind it.
func draw_desk(v):
	if desk_p == Vector2.INF or desk_fl != fl or not visible_at(desk_p, 60.0):
		return
	var z := floor_z(desk_p)
	v.put("vx_int_counter", desk_p, 0.0, 1.0, Color(float(HALL_SLOT) / 255.0, 0, 0, 1), z, desk_p.y)
	var close: bool = player.p.distance_to(desk_p) < 60.0
	var at_p := desk_p - Vector2(0, 11)
	Folk.draw(v, desk_who, at_p, PI * 0.5, z, at_p.y, 0.0, false, Folk.doing(desk_who, "talk" if close else "serve", t), "", Folk.toward(at_p, PI * 0.5, player.p) if close else 0.0)
	v.add_light(desk_p + Vector2(0, 8), z + 18.0, 46.0, Color(0.5, 0.95, 0.6), 0.5)

func _unhandled_input(e: InputEvent):
	if g == null or leaving or modal != null or bank.busy():
		return
	if g.controls.ui_captures(e):
		return
	if FootZoom.handle(e):
		get_viewport().set_input_as_handled()
		return
	if g.controls.hit(e, "interact") or g.controls.hit(e, "interact_alt"):
		interact()
		get_viewport().set_input_as_handled()
	elif not everyday.sat() and skid.key(e):
		get_viewport().set_input_as_handled()
	elif g.controls.hit(e, "shop_dest") and near is Dictionary and near.has("item") and items.dest_applies(near.item):
		# UI overhaul stage 3: keep it on you, or send it to your ship
		items.toggle_dest()
		g.audio.play("tick", Vector2.ZERO)
		get_viewport().set_input_as_handled()
	elif g.controls.hit(e, "shop_terminal") and open_terminal():
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and near != null:
		interact()
		get_viewport().set_input_as_handled()

## The open shop you are standing in (an index in ZONES), or -1.
func shop_at(p: Vector2) -> int:
	for z in range(Items.ZONES.size()):
		if zone_floor(z) == fl and zone_open(z) and shop_rect(z).has_point(p):
			return z
	return -1

## That shop's name and colour, for the terminal prompt; [] outside one.
func shop_here() -> Array:
	var z := shop_at(player.p)
	return [str(shop_sign(z)[0]), Items.livery(z)] if z >= 0 else []

## The shop's terminal, from anywhere inside it (shop_terminal.gd).
func open_terminal() -> bool:
	var z := shop_at(player.p)
	if z < 0 or leaving or modal != null:
		return false
	var d: Dictionary = Terminal.desk(self, z)
	if not d.is_empty():
		near = d
		interact()
		return true
	var m = Terminal.panel_for(g, self, z)
	if "on_bought" in m:
		m.on_bought = func(item):
			# the shelves restock with what's next, as when you buy off them
			if str(item.kind) in ["hull", "unit", "insure", "spare"]:
				restock(z)
	open_modal(m)
	return true

func interact():
	if everyday.sat():
		everyday.rise()
		return
	if near is Dictionary and near.has("thing"):
		everyday.use(near.thing)
		return
	if near is Dictionary and near.has("jukebox"):
		open_modal(Jukebox.Songs.new(g, self))
		return
	if near is Dictionary and near.has("seat"):
		everyday.sit(near.seat)
		return
	if near == null:
		open_terminal()
		return
	var d: Dictionary = near
	if d.has("machine"):
		games.open(self, d.machine)
		return
	if d.has("shelter"):
		shelter.open()
		return
	if d.has("tank"):
		tank.feed()
		g.audio.play("tick", Vector2.ZERO)
		return
	match str(d.get("kind", "")):
		"person":
			if d.has("pet"):
				pets.pet(d.pet)
			elif d.get("desk", false):
				open_modal(CrewUI.Desk.new(g, self))
			elif d.get("meet", false):
				meet.open()
			else:
				CrewUI.talk_to(g, self, d)
			return
		"lift":
			var to := int(d.get("to", -1))
			if to == LIFT_ANY:
				open_lift()
			elif to == -1:
				bank.go(player, car_of(d), leave)
			elif to == -2:
				showroom()
			else:
				ride(to)
			return
	var kind := str(d.item.kind)
	if kind == "wardrobe":
		open_modal(Creator.new(g, self))
		return
	if kind == "suitshop":
		open_modal(Creator.new(g, self, "helmets", "", "helmet") if str(d.item.key) == "helmet" else Creator.new(g, self, "armour"))
		return
	if kind == "chair":
		sit_in_chair(d)
		return
	if kind == "rack":
		open_modal(Creator.new(g, self, "threads", "", "clothes:" + str(d.item.key)))
		return
	if kind == "decor_cat":
		open_modal(DecorShop.new(g, self))
		return
	if kind == "paintshop":
		open_modal(PaintShop.Counter.new(g, self))
		return
	if kind == "catalogue":
		# v0.66: everything this ship shop stocks here (shop_items.gd catalogue)
		open_modal(preload("res://src/planets/city_shop.gd").new(g, self, str(d.item.key), {}, false, true))
		return
	if kind == "lawdesk":
		open_modal(CharPanels.LawDesk.new(g, self))
		return
	if kind == "gunbench":
		open_modal(preload("res://src/ui/gun_fit.gd").Bench.new(g, self))
		return
	if kind == "fabricator":
		open_modal(CraftWin.Bench.new(g, self, "station"))
		return
	if kind == "fence":
		# task 5.7: the black market room: sell, buy, the crew's boss, prices
		open_modal(preload("res://src/stations/fence_desk.gd").new(g, self))
		return
	if kind == "missions":
		var inf0: Dictionary = items.info(d.item)
		if str(inf0.lock) != "":
			g.notify(str(inf0.lock), Color("#ff8a4a"))
			panel.nope(d)
			return
		# v0.92: the Contract Hub, the atrium board and the Back Room are a
		# terminal like the Security office (contract_board.gd), reading the
		# Contracts app's jobs
		open_modal(ContractBoard.Board.new(g, self, "illegal" if str(d.item.key) == "illegal" else "legal"))
		return
	if kind == "kith":
		open_modal(preload("res://src/stations/kith_desk.gd").new(g, self, str(d.item.key)))
		return
	if kind == "oruun":
		quarter.use(d)
		return
	var inf: Dictionary = items.info(d.item)
	if inf.get("info_only", false):
		# a signpost, not stock (v0.85): it tells you where to go
		items.buy(d.item)
		return
	if (str(inf.lock) != "" and not (inf.owned and str(inf.lock) == "")) or inf.get("short", false):
		if str(inf.lock) != "" or inf.get("short", false):
			g.audio.play("tick", Vector2.ZERO)
			panel.nope(d)
			shopkeep.refused(d.zone, keepers)
			return
	var before := float(g.S.credits)
	if items.buy(d.item):
		d.t = t
		flash = 1.0
		g.audio.play("purchase", Vector2.ZERO, -4.0)
		shopkeep.sold(d.zone, before - float(g.S.credits), keepers)
		g.notify(str(inf.name) + (" fitted" if inf.verb == "Fit" else (" equipped" if inf.verb in ["Wear", "Equip"] else (" enjoyed" if inf.verb == "Eat" else " purchased"))), Color("#8fe07a"))
		if g.get("personal") != null:
			g.personal.apply_tints(vox)
		# shelves restock with what's next
		if kind in ["hull", "unit", "insure", "spare"]:
			restock(d.zone)
	else:
		panel.nope(d)
		shopkeep.refused(d.zone, keepers)

## The barber's chair: you sit down facing the room and the character
## screen opens on hair; closing it stands you back up beside the chair.
func sit_in_chair(d: Dictionary):
	var was: Vector2 = player.p
	player.p = d.p + Vector2(0, 0.5)
	player.face = PI * 0.5
	player.moving = false
	seated = true
	var m = Creator.new(g, self, "barber")
	open_modal(m)
	m.closed.connect(func():
		seated = false
		player.p = was)

func open_modal(m):
	if modal != null:
		modal.queue_free()
	modal = m
	add_child(m)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	m.closed.connect(func():
		modal = null
		if g.get("personal") != null:
			g.personal.apply_tints(vox))

## Unused since v0.23 (kept for older callers).
func browse(_step: int):
	pass

func restock(z: int):
	var stock: Array = items.stock(Items.ZONES[z].id)
	var k := 0
	for d in displays:
		if d.zone == z and str(d.item.kind) != "missions":
			# v0.85: a shelf with nothing left to sell goes dark rather
			# than keep what it can't sell
			d.gone = k >= stock.size()
			if k < stock.size():
				d.item = stock[k]
			k += 1

func leave():
	if leaving:
		return
	var host = g.get("exchange")
	if host != null and host.has_method("undock"):
		leaving = host.undock()

# ----------------------------------------------------------------- draw

## (Re)build the baked chunks for the floor you are on.
func rebake_floor():
	for b in bakes:
		b.queue_free()
	bakes.clear()
	baked_floor = fl
	var w := floor_w(fl)
	var x0 := 0
	while x0 < w:
		var x1 := mini(w, x0 + CHUNK)
		var r := Rect2(x0 * T - (40.0 if x0 == 0 else 0.0), oy(fl) - 90.0, (x1 - x0) * T + (40.0 if x0 == 0 else 0.0) + (40.0 if x1 == w else 0.0), H * T + 130.0)
		var f := fl
		var b = Voxel.Baked.new(vox, r, func(v): draw_statics_chunk(v, f, r))
		b.calm = true
		b.roam = true
		var sd := Node2D.new()
		sd.draw.connect(func(): depth.draw_fixed(sd, f, r))
		b.holder.add_child(sd)
		world.add_child(b)
		world.move_child(b, vox.get_index())
		bakes.append(b)
		x0 = x1
	# the Oruun pool lies over floor tiles: in a picture of its own, or the
	# tile under it would wipe out the mark that keeps its water moving
	for st in statics[fl]:
		if str(st[0]) != POOL:
			continue
		var f := fl
		var pr := Rect2(st[1], Vector2.ZERO).grow_individual(140.0, 100.0, 140.0, 100.0)
		var b = Voxel.Baked.new(vox, pr, func(v): draw_statics_chunk(v, f, pr, true))
		b.calm = true
		b.roam = true
		world.add_child(b)
		world.move_child(b, vox.get_index())
		bakes.append(b)
	floor_layer = bakes[0] if not bakes.is_empty() else null
	if baked_scale != Vector2.ZERO:
		for b in bakes:
			b.bake(baked_scale, vox.view_tan)
	if pools != null:
		world.move_child(pools, vox.get_index())
		pools.queue_redraw()
		for n in [flows, shade]:      # on the new floor, under the people
			world.move_child(n, vox.get_index() - 1)

## Baked once per chunk: the floor tiles under it and its 12 nearest lamps.
func draw_statics_chunk(v, f: int, r: Rect2, pool := false):
	var rr := r.grow(30.0)
	for st in statics[f]:
		if (str(st[0]) == POOL) == pool and rr.has_point(st[1]):
			v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	var c := r.get_center()
	var ls: Array = lamps[f].duplicate()
	ls.sort_custom(func(a, b): return absf(a.x - c.x) + absf(a.y - c.y) * 0.5 < absf(b.x - c.x) + absf(b.y - c.y) * 0.5)
	for i in range(mini(12, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 40.0, lamp_r, lamp_col, lamp_k * lamp_share(ls[i]))

## Warm pools of light on the floor under the lamps (additive), so the
## halls read amber on every renderer.
func _draw_pools():
	for l in lamps[fl]:
		if pool_col.a <= 0.0:
			break
		if day != null and day.unlit(l):
			continue
		var z := floor_z(l)
		var c: Vector2 = l - Vector2(0, z * vox.view_tan)
		var r := pool_r
		pools.draw_texture_rect(pool_tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(pool_col, pool_col.a * lamp_share(l)))
	for gl in glows[fl]:
		var gp: Vector2 = gl[0]
		var c2: Vector2 = gp - Vector2(0, floor_z(gp) * vox.view_tan)
		var r2: float = gl[1]
		pools.draw_texture_rect(pool_tex, Rect2(c2 - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(gl[2], gl[2].a * lamp_share(gp)))

## Kept for older callers: every floor's statics (not used for drawing).
func draw_statics(v):
	draw_statics_chunk(v, fl, Rect2(-40, oy(fl) - 90, floor_w(fl) * T + 80, H * T + 130))

## floor_z() where a display stands. It never moves, and a big hall asks this of
## a hundred displays three times a frame.
func display_z(d: Dictionary) -> float:
	if d.get("z_at") != d.p:
		d.z_at = d.p
		d.z_is = floor_z(d.p)
	return d.z_is

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

func draw_room(v):
	var t0 := t
	var still: bool = g != null and g.settings.get("motion", false)      # reduced motion
	for pr in near_props():
		if visible_at(pr[1], 140.0, pr[4]):
			var sc := float(pr[6]) if pr.size() > 6 else 1.0
			var nm := moves.skin_at(pr[0], pr[1], pr[2], sc, tint(pr[3]), pr[4], pr[5])
			v.put(nm if still else Lively.pose(v, nm, pr[1], t), pr[1], pr[2], sc, tint(pr[3]), pr[4], pr[5])
	moves.draw_seen(v)
	if games != null:
		games.draw(v, view_rect, floor_z, t)
	if shelter != null and fl == 0:
		shelter.draw(v)
	if tank != null:
		tank.draw(v)
	if jukebox != null:
		jukebox.draw(v)
	shop_signs.draw(v, t0, still)
	if ads != null:
		ads.draw(v)
	# spinning hulls on the shipworks platforms
	for hd in holos:
		if int(hd.fl) != fl or not visible_at(hd.p, 80.0):
			continue
		var hulls: Array = g.db.data.HULLS if g.get("db") != null else []
		if hulls.is_empty():
			continue
		var hk := int((t0 / 12.0) + int(hd.key) * 3) % hulls.size()
		var m: String = "vx_ship_" + str(g.db.hull(hk).key)
		if v.has_sprite(m):
			var s = v.sprite(m)
			v.put(m, hd.p, t0 * 0.35, 36.0 / maxf(Voxel.dims(s).x, Voxel.dims(s).y), Color(0, 0, 0, 1), 4.0 * V + sin(t0 * 1.3) * 1.5, hd.p.y + 0.3)
	# displays
	for d in displays:
		if int(d.fl) != fl or not visible_at(d.p, 60.0, display_z(d)):
			continue
		var inf: Dictionary = items.info(d.item)
		d.info = inf
		var dz := display_z(d)
		if Showroom.BASES.has(str(d.base)):
			if not d.get("gone", false):
				Showroom.draw(self, v, d, inf, dz, near is Dictionary and is_same(near, d))
			continue
		if d.base == "oruun":
			quarter.draw_item(v, d, inf, dz, near is Dictionary and is_same(near, d))
			continue
		if d.base == "none":
			continue        # the prop it stands at is the display
		if d.base == "pedestal":
			v.put("vx_int_pedestal", d.p, 0.0, 1.0, tint(ZONE_SLOT + int(Items.ZONES[d.zone].sector)), dz)
		var m := str(inf.model)
		if m == "" or not v.has_sprite(m) or d.get("gone", false):
			continue
		var s = v.sprite(m)
		var sc := float(inf.scale)
		# sizes are in world voxels: a finer-voxel model (guns, suits) has
		# more texels across, and voxel.gd already halves it
		var across := maxf(float(s.w), float(s.h)) * float(s.get("fine", 1.0))
		if float(d.sc) > 0.0:
			sc = float(d.sc) / across
		elif sc < 0.0:
			sc = -sc / across
		if str(d.item.kind) == "food":
			sc = 1.25
		var bob := sin(t0 * 2.0 + d.p.x * 0.05) * 1.2
		var pop := 1.0 + 0.3 * maxf(0.0, 1.0 - (t0 - float(d.t)) * 2.0) if d.t >= 0.0 else 1.0
		var ang: float = t0 * 0.6 + d.p.x * 0.1 if d.spin else -PI * 0.5 + sin(t0 * 0.3) * 0.35
		var hl: bool = near is Dictionary and is_same(near, d)
		var fl2 := 0.25 + 0.25 * sin(t0 * 8.0) if hl else 0.0
		var dtint := Color(0, 0, fl2, 1)
		var kind := str(d.item.kind)
		if kind in ["hair", "helmet", "torso"]:
			var slot: int = {"hair": g.personal.SLOT_HAIR, "helmet": g.personal.SLOT_HELMET, "torso": g.personal.SLOT_TORSO}[kind] if g.get("personal") != null else HALL_SLOT
			dtint = Color(float(slot) / 255.0, 0, fl2, 1)
		elif kind == "food":
			dtint = Color(float(ZONE_SLOT + 2) / 255.0, 0, fl2, 1)
		if m.begins_with("vx_ship_"):
			dtint = v.engines(dtint, v.ENGINES_IDLE)
		v.put(m, d.p, ang, sc * pop, dtint, dz + float(d.h) * V + bob, d.p.y + 0.2)
	# people
	for k in keepers:
		if int(k.fl) != fl or k.has("away") or not visible_at(k.p, 30.0, float(k.z)):
			continue
		draw_keeper(v, k)
	if hub != null:
		hub.draw(v)
	crowd.draw(v, fl)
	if pets != null:
		pets.draw(v)
	if fun != null:
		fun.draw(v)
	if den:
		if wonders != null and fl == 0:
			wonders.draw(v)
		if day != null:
			day.draw(v)
	draw_desk(v)
	meet.draw(v)
	depth.draw_drones(v)
	if buddy != null:
		buddy.draw(v)
	if g.get("guided") != null:
		g.guided.draw_bot(v, self)
	var pose := "idle" if not player.moving else Gait.pose(float(player.walk), true)
	if seated:
		pose = "sit"
	elif pets != null and pose == "idle" and pets.pose() != "":
		pose = pets.pose()
	if not seated and everyday.pose(pose) != "":
		pose = everyday.pose(pose)
	if games != null and games.pose() != "":
		pose = games.pose()
	var pz := floor_z(player.p)
	if on_stairs(player.p):
		var k := _stair_k(player.p)
		if player.moving:
			pose = Gait.down_pose(k) if player.down else "climb" + str(int(player.walk / 9.0) % 2)
		pz += lerpf(bounce(player.walk, player.moving), Gait.down_lift(k), float(player.down_k))
	else:
		pz += bounce(player.walk, player.moving) + (seat_z if seated else everyday.up())
		everyday.draw(v, pz, char_order(player.p))
	if g.get("personal") != null:
		skid.draw(v, pz, char_order(player.p), pose)
	else:
		v.put("vx_chr_player_idle", player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, char_order(player.p))
	# lights: the nearest lamps, the lifts, the display you're at
	var ls: Array = near_lamps(player.p)
	ls.sort_custom(func(a, b): return a.distance_squared_to(player.p) < b.distance_squared_to(player.p))
	for i in range(mini(7, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 40.0, lamp_r, lamp_col, lamp_k * lamp_share(ls[i]) * (1.15 if white else 1.0))
	var pulse := 0.8 + 0.4 * sin(t0 * 3.0)
	var nl := 0
	for l in lifts:
		if int(l.fl) == fl and nl < 2 and (l.p as Vector2).distance_to(player.p) < 300.0:
			v.add_light(l.p, floor_z(l.p) + 30.0, 120.0, Color(0.35, 0.85, 1.0), pulse)
			nl += 1
	bank.draw(v, view_rect)
	bank.light(v, player.p)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 60.0, Color(0.45, 0.95, 1.0), 1.0 + flash)

func char_order(p: Vector2) -> float:
	if on_stairs(p) or (floor_z(p) >= DECK_Z - 0.5 and local_y(p) > DECK_D * T - 8.0):
		return oy(floor_of(p)) + (DECK_D + 2) * T + 0.5
	return p.y + 0.1

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return Gait.frame(base, dist, true, vox)

## You take stairs slower than the floor, and slowest on the way down.
func stair_slow(p: Vector2) -> float:
	if not on_stairs(p):
		return 1.0
	return Gait.DOWN_SPEED if player.down else 0.75

## Something tall stands between the camera and p, so it goes see-through
## there (shaders/voxel.gdshader xray_*).
func hidden_at(p: Vector2) -> bool:
	return shop_signs.hides(p, vox.view_tan)

func bounce(dist: float, moving: bool) -> float:
	return Gait.bounce(dist, moving)

## Screen position of a room point at a height above the plane (for the panel).
func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale
