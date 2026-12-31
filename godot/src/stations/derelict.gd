extends Node2D
## On-foot combat in a derelict or guarded station (v0.23). A twin-stick
## shooter in the same tilted voxel view as the exchange: WASD to move, the
## mouse to aim, left button to shoot, right button to aim down sights (tighter
## spread, slower walk, the camera leans out), Space to roll (a moment of
## invulnerability), R to reload, Q for a health shot, E to use things,
## mouse wheel or 1-5 to switch guns.
##
## The station is generated from the contract's seed: rooms on a 3x3 grid
## joined by corridors, cover (barricades and cases) in every room, loot
## crates, and the objective in the room farthest from the airlock. Cover
## halves the damage you take from the far side of it; armour adds health
## and cuts damage; the helmet's shield soaks hits and recharges.
##
## Guards patrol their room until they see or hear you, then take cover,
## shoot from it and now and then break out to flank. Husks charge and
## lunge the last few metres. v0.47 adds shield heavies, snipers and combat
## drones (ROLES), grenades (C) and melee strikes (V); guards and the Rust
## clan throw grenades of their own to flush you out of cover.
## Your crew off a dropship (src/careers/roles.gd squad()) fight beside you: they
## follow you, take cover near you and shoot what they can see. Guards shoot
## at them too; a downed crew member can be revived with E.
## Mounted by g.scenes ("derelict" mode, see src/onfoot/ground.gd) and freed on exit.
##
## v0.35 looting: crates and downed enemies hold items you take into your
## personal inventory yourself (a loot panel, win_inventory.LootPanel), as
## far as your suit's slots allow. Bulk cargo stacks (salvage, contraband,
## crated goods) are too big to carry: tag one (E) and your ship's loader
## robots walk in from the airlock, pick the crate up and carry it back
## into your hold. Die here and your gear stays in a body box where you
## fell (loadout.gd); come back while the contract is open to recover it.
##
## v0.48 ship mode (mission.ship, src/careers/boarding.gd): a disabled ship
## you docked with. v0.58: the interior is that hull's own walkable
## floorplan (src/stations/ship_layout.gd, the deck you walk on your own
## ship of that model), entered by the stern hatch, under the near top-down
## ship camera (FootZoom.SHIP_DEG). The hold compartments carry the ship's real load as
## cargo stacks, the crew holds every room and the captain the bridge. Beat
## the captain down and they surrender: an outlaw can be taken prisoner (E)
## for the bounty. Leaving hands what you took back to boarding.on_leave().

const Cast := preload("res://src/onfoot/cast.gd")
const HitShape := preload("res://src/core/hit_shape.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Style := preload("res://src/ui/ui_style.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")
const SuitHud := preload("res://src/ui/suit_hud.gd")
const SiteLayout := preload("res://src/stations/site_layout.gd")
const LineDead := preload("res://src/stations/line_dead.gd")
const SiteFurnish := preload("res://src/stations/site_furnish.gd")
const BigRows := preload("res://src/stations/big_rows.gd")
const SiteRun := preload("res://src/stations/site_run.gd")
const SiteTwist := preload("res://src/stations/site_twist.gd")
const SitePower := preload("res://src/stations/site_power.gd")
const SiteDark := preload("res://src/stations/site_dark.gd")
const SiteLife := preload("res://src/stations/site_life.gd")
const HomeFolk := preload("res://src/onfoot/home_folk.gd")
const Strongholds := preload("res://src/careers/strongholds.gd")
const SiteBeasts := preload("res://src/stations/site_beasts.gd")
const SiteStealth := preload("res://src/stations/site_stealth.gd")
const SiteBunker := preload("res://src/stations/site_bunker.gd")
const SiteBreach := preload("res://src/stations/site_breach.gd")
const DeadShip := preload("res://src/stations/dead_ship.gd")
const SiteBeam := preload("res://src/stations/site_beam.gd")
const CrewSite := preload("res://src/stations/crew_site.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")
const Boosts := preload("res://src/onfoot/boosts.gd")
const CrateLoot := preload("res://src/onfoot/crate_loot.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Throwables := preload("res://src/onfoot/throwables.gd")
const Acts := preload("res://src/onfoot/acts.gd")
const GunFeel := preload("res://src/onfoot/gun_feel.gd")
const FoeTactics := preload("res://src/onfoot/foe_tactics.gd")
const Wits := preload("res://src/onfoot/wits.gd")
const Lug := preload("res://src/onfoot/lug.gd")
const Brood := preload("res://src/onfoot/brood.gd")
const FoeRobots := preload("res://src/onfoot/foe_robots.gd")
const FoeWreckers := preload("res://src/onfoot/foe_wreckers.gd")
const FoeCompany := preload("res://src/onfoot/foe_company.gd")
const Duel := preload("res://src/onfoot/duel.gd")
const Rolls := preload("res://src/onfoot/rolls.gd")
const Tackle := preload("res://src/onfoot/tackle.gd")
const QuickLoad := preload("res://src/onfoot/quick_load.gd")
const SiteDoors := preload("res://src/stations/site_doors.gd")
const Vault := preload("res://src/onfoot/vault.gd")
const Tuck := preload("res://src/onfoot/tuck.gd")
const SiteRides := preload("res://src/stations/site_rides.gd")
const SiteGlass := preload("res://src/stations/site_glass.gd")
const GunTricks := preload("res://src/onfoot/gun_tricks.gd")
const ArcPairs := preload("res://src/onfoot/arc_pairs.gd")
const Powers := preload("res://src/onfoot/powers.gd")
const GunFx := preload("res://src/onfoot/gun_fx.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const SiteFinale := preload("res://src/stations/site_finale.gd")
const SiteDepth := preload("res://src/stations/site_depth.gd")
const SiteOffer := preload("res://src/stations/site_offer.gd")
const SiteRob := preload("res://src/stations/site_rob.gd")

const T := 24.0
const V := 1.5
const CW := 15                  # cell size in tiles (3x3 cells)
const CH := 11
const MW := CW * 3
const MH := CH * 3
const VIEW_DEG := FootZoom.VIEW_DEG   # same fixed on-foot camera as the high street
const ShipPlan := preload("res://src/stations/ship_layout.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const Air := preload("res://src/art/air.gd")
const SHIP_SLOT := 56                 # the ship floorplan's hull tint (ship_layout.gd)
const NAV_FINE := 8.0                 # ship mode: nav cell size, centred on tile edges
const ZOOM := 3.4
const SPEED := 112.0
const STANCE_T := 2.0            # v0.83.1 the weapon stays up this long after a shot
const SIGHTS_T := 0.15           # hipfire to aimed: bringing the sights to your eye
const OUT_T := 6.0               # and in your hands, muzzle down, this long after that
const FIGHT_R := 460.0           # a hostile this close who has seen you keeps it up
const STANCE_TURN := 22.0        # turn rate towards your aim with the weapon up
## Guns you find on each side's people and in their crates.
const LOOT_GUNS := {"bandit": ["pistol", "smg", "shotgun", "gravedigger", "whisper", "shroud"], "rust": ["shotgun", "stubhorn", "rivetdog", "rifle"],
	"guard": ["oathkeeper", "rampart", "smg", "rifle"], "wrecker": ["stubhorn", "machpistol", "rivetdog", "shotgun"]}
const GUN_H := 21.0             # muzzle height (wu)
const SHIELD_DELAY := 3.0
const SHIELD_RATE := 18.0
const SEE_R := 380.0
const GRACE := 3.0               # s after boarding before anyone can spot you (the airlock cycling)
## v0.47 enemy types that force tactics. Each multiplies the faction's own
## stats (FOES in src/onfoot/ground.gd):
##  heavy  - a riot shield blocks shots from the front: flank it, or break
##           the shield with a grenade or a melee strike. Slow, turns slowly,
##           pushes straight at you.
##  sniper - long range and a heavy hit, but paints you with a laser for
##           SNIPE_AIM seconds first: break line of sight or roll.
##  drone  - flies over cover (so your cover doesn't help against it),
##           circles you and peppers you; fragile, shoot it down first.
## Husks only come as armoured heavies (a carapace instead of a shield).
const ROLES := {
	"heavy": {"name": "Shield heavy", "hp": 2.2, "speed": 0.6, "dmg": 1.0, "rate": 0.75, "range": 0.8},
	"sniper": {"name": "Sniper", "hp": 0.8, "speed": 0.9, "dmg": 3.0, "rate": 0.3, "range": 1.0},
	"drone": {"name": "Combat drone", "hp": 0.45, "speed": 1.7, "dmg": 0.4, "rate": 2.4, "range": 0.75},
}
## v0.55: what each mission tier (1 Easy, 2 Standard, 3 Hard, 4 Veteran,
## 5 Elite; labels and pay in src/careers/tiers.gd) means inside a fight,
## tuned with the playtest bot so tier 1 is fair with starter gear for
## every job and Elite is a real fight with relic gear.
##  hp, dmg - multipliers on the faction's health and damage
##  extra   - guards per room on top of 1-2 (goal: more in the goal room)
##  spread  - enemy aim wobble (rad); react - [min, max] s to open fire
##  roles   - multiplier on ROLE_ODDS; nades - which foes throw grenades
##  alarm   - response team size after a facility's prize is taken
const TIERS := [
	{},
	{"hp": 0.85, "dmg": 0.7, "extra": 0, "goal": 1, "spread": 0.17, "react": [0.85, 1.25], "roles": 0.5, "nades": [], "alarm": 1},
	{"hp": 1.0, "dmg": 0.9, "extra": 0, "goal": 2, "spread": 0.13, "react": [0.6, 1.0], "roles": 1.0, "nades": ["guard", "rust"], "alarm": 2},
	{"hp": 1.15, "dmg": 1.05, "extra": 1, "goal": 2, "spread": 0.11, "react": [0.5, 0.85], "roles": 1.2, "nades": ["guard", "rust", "bandit", "wrecker"], "alarm": 3},
	{"hp": 1.35, "dmg": 1.3, "extra": 2, "goal": 3, "spread": 0.085, "react": [0.4, 0.7], "roles": 1.4, "nades": ["guard", "rust", "bandit", "wrecker"], "alarm": 4, "budget": 8},
	{"hp": 1.7, "dmg": 1.75, "extra": 3, "goal": 3, "spread": 0.06, "react": [0.3, 0.5], "roles": 1.6, "nades": ["guard", "rust", "bandit", "wrecker"], "alarm": 5, "budget": 10},
]

func tier_n() -> int:
	return clampi(int(mission.get("tier", 1)), 1, TIERS.size() - 1)

func td() -> Dictionary:
	return TIERS[tier_n()]

## Chance a spawn is each type: [base, per tier] for heavy, sniper, drone,
## times the tier's "roles" (never more than ROLE_CAP in all).
const ROLE_ODDS := {
	"bandit": [[0.0, 0.04], [0.02, 0.05], [0.0, 0.07]],
	"rust": [[0.03, 0.06], [0.0, 0.04], [0.0, 0.0]],
	"husk": [[0.0, 0.06], [0.0, 0.0], [0.0, 0.0]],
	"guard": [[0.0, 0.05], [0.0, 0.04], [0.04, 0.05]],
	"machine": [[0.0, 0.05], [0.0, 0.0], [0.0, 0.03]],
	"wrecker": [[0.0, 0.05], [0.0, 0.0], [0.0, 0.02]],
}
const ROLE_CAP := 0.6
const SNIPER_R := 640.0          # a sniper's reach (wu), whatever its faction
const SNIPE_AIM := 1.3           # s of laser before the shot
const SHIELD_ARC := 1.15         # rad either side of a heavy's facing its shield covers
const SHIELD_PASS := 0.1         # share of a blocked shot that gets through
const SHIELD_DOWN := 3.5         # s a grenade or a strike knocks the shield aside
const HEAVY_TURN := 1.7          # rad/s: a heavy turns slowly, so you can get round it
const DRONE_ORBIT := 115.0
const DRONE_Z := 20.0            # hover height (wu)
## Grenades (C / RB): thrown at the cursor (or ahead on a pad), they bounce
## to a stop short of walls and go off after FUSE. They hit through cover,
## stagger everyone in the blast, knock heavies' shields aside, and hurt you
## too if you're close. You carry GRENADE_MAX at most; buy them where you
## buy health shots, and crates sometimes hold one.
const NADE := {"dmg": 95.0, "r": 72.0, "fuse": 1.2, "fly": 0.55, "range": 270.0}
const NADE_SELF := 0.5           # share of the blast you take yourself
const FOE_NADE_GAP := 7.0        # s between enemy grenades
## Melee (V / R3): a quick strike in front of you. Knocks the target back,
## staggers it and knocks a heavy's shield aside. An enemy that hasn't
## noticed you goes down at once if you hit it from behind (a takedown).
const MELEE := {"dmg": 40.0, "r": 32.0, "arc": 1.1, "cd": 0.65, "push": 18.0}
const STAGGER := 0.9             # s a blast or a strike stuns its target
const LUNGE := {"r": 90.0, "t": 0.4, "k": 2.6, "cd": 2.2}   # husks: reach, burst length, speed boost, gap
const ALARM_DELAY := 6.0         # s after the alarm before the response team arrives
const HEAR_R := 330.0
const BULLET_SPEED := 900.0
const Bosses := preload("res://src/onfoot/bosses.gd")
const RUST_SLOT := 62
const SITE_SLOT := 63
const ALLY_DMG := 8.0
const ALLY_RATE := 1.3          # shots a second
const ALLY_RANGE := 320.0
const ALLY_SPEED := 104.0
const ALLY_FOLLOW := 46.0
const REVIVE_R := 34.0
const REVIVE_HP := 0.5          # share of health a revive brings back
const BOT_SPEED := 74.0         # loader robots (v0.35)
const SALVAGE := ["Electronics", "Machinery", "Hull plating", "Copper wire", "Steel", "Fuel cells"]

var g
var opts := {}
var mission := {}
var foe := {}
var vox
var floor_layer
var world: Node2D
var fx_node: Node2D
var shock_node: Node2D          # the textured pressure waves of blasts (art/blasts.gd)
var bg: ColorRect
var hud: Control
var rng := RandomNumberGenerator.new()
var t := 0.0
var tiles := {}                 # Vector2i -> 1 floor
var rooms: Array = []           # Rect2i (tiles)
var start_room := 0
var goal_room := 0
var solids: Array = []          # Rect2 (props that block movement and shots)
var covers: Array = []          # Rect2 (cover: blocks movement, halves damage)
var rows: Array = []                # the low cover along the ways, [box, prop] (site_furnish.gd rows())
var statics: Array = []
var props: Array = []
var lamps: Array = []
var lmap                          # InteriorLight.Map of the site (relight())
var enemies: Array = []
var crates: Array = []          # {p, rare, open, items}
var drops: Array = []           # v0.35 lootable bodies and body boxes: {p, items, kind, box, name}
var cargo: Array = []           # v0.35 bulk cargo stacks: {i, p, k, n, size, tagged, gone}
var bots: Array = []            # v0.35 loader robots: {p, path, job, carry, face, k, wait}
var haul_jobs: Array = []       # tagged cargo waiting for a robot
var astar: AStarGrid2D
var walk_astar: AStarGrid2D     # v0.47 for people on foot: props and cover count as walls
var loot_ui = null              # the open loot panel
var life = null                 # what they do until they notice you (onfoot/foe_life.gd)
var home_folk = null             # who has an outlaw's place now (onfoot/home_folk.gd)
var bullets: Array = []         # {p, v, dmg, from_player, life}
var sparks: Array = []          # {p, t, col}
var objective := {}             # {kind, p, done, taken}
var crew := {}                  # rescue target {p, following}
## v0.47 mission objectives: hostages to walk out, the engineer you escort,
## the escape pod an assassination target runs for, defence waves.
var hostages: Array = []        # {p, following, face, walk, v, name}
var vip := {}                   # escorted engineer {p, hp, max_hp, face, walk, v, moving, dead}
var pod_p := Vector2.INF        # where the assassination target (or a running bounty) escapes
var run := {}                   # a linked run's job or boss (site_run.gd)
var twist := {}                 # missions play item 1: the contract's twist here (site_twist.gd)
var offer := {}                 # a choice in the middle of the job (site_offer.gd)
var power := {}                 # missions play item 2: a deserted station's power and air (site_power.gd)
var dark := {}                  # missions play item 3: the suit light, cave lanterns and ambushes (site_dark.gd)
var sec := {}                   # missions play item 4: facility cameras, alarm panels, keycard doors (site_stealth.gd)
var breach := {}                # missions play item 6: pressure doors, venting, the self-destruct (site_breach.gd)
var beam_st := {}               # field engineering: a Beam Relay laser mirror chamber (site_beam.gd)
var fin := {}                   # a story's finale aboard an enemy flagship (site_finale.gd)
var bunker := {}                # missions play item 5: gun nests, breach charges, the comms relay (site_bunker.gd)
const Neighbours := preload("res://src/stations/neighbours.gd")
const HOSTAGE_NAMES := ["Pell Arno", "Dessa Wynn", "Corin Tal", "Mags Oduya", "Lio Brandt", "Suri Kaye"]
const VIP_HP := 90.0
const FLEE_SPEED := 0.62        # times your walking speed: you can always catch them
var fauna = null                  # animals: a planet's (planets/wildlife.gd) or a den's (site_beasts.gd)
var allies: Array = []          # your crew and others on your side: {name, p, hp, max_hp, face, walk, moving, cool, to, down, slot}
var exit_p := Vector2.ZERO
var player := {"p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "hp": 100.0, "shield": 0.0,
	"since_hit": 99.0, "roll": 0.0, "roll_cd": 0.0, "roll_dir": Vector2.ZERO, "cool": 0.0, "reload": 0.0, "ammo": 0, "aim": false, "stance": false, "stick_aim": false}
var aim := Vector2.RIGHT
var cam := Vector2.ZERO
var view_rect := Rect2()
var blackout := 0.0                # s a mini boss keeps the lights out (ringleaders.gd)
var baked_scale := Vector2.ZERO
var dead := false
var leaving := false
var alarm := false
var loot_log: Array = []
var prompt := ""
var near = null                 # {kind, ...}
var acts = Acts.new(self)      # what people are doing, as voxel models (acts.gd)
var sprig = preload("res://src/onfoot/sprig.gd").new(self)          # the Thessil's seedling, the same way
var glimmer = preload("res://src/onfoot/glimmer.gd").new(self)      # the Oruun's light, if it follows you
var feel = GunFeel.new(self)   # kick, hits, near misses and their sounds (gun_feel.gd)
var tactics = FoeTactics.new(self)   # how soldiers fight together (foe_tactics.gd)
var wits = Wits.new(self)            # noticing you, searching, losing you (wits.gd)
var lug = Lug.new(self)              # takedowns, and the bodies you drag off (lug.gd)
var brood = Brood.new(self)          # the Vharr's own soldiers (brood.gd)
var robots = FoeRobots.new(self)     # old security machines (foe_robots.gd)
var wreckers = FoeWreckers.new(self)   # the Wreckers' specialists (foe_wreckers.gd)
var company = FoeCompany.new(self)   # company security's specialists (foe_company.gd)
var rolls = Rolls.new(self)          # the slide: how far, how safe, what a close one pays (rolls.gd)
var tackles = Tackle.new(self)      # who a slide knocks down (tackle.gd)
var loader = QuickLoad.new(self)     # reload again at the right moment (quick_load.gd)
var doorways = SiteDoors.new(self)   # doors you push open or kick in (site_doors.gd)
var vaults = Vault.new(self)         # over low things without stopping (vault.gd)
var tuck = Tuck.new(self)            # tucked in behind cover (tuck.gd)
var rides = SiteRides.new(self)      # a factory's belts, a mine's carts: cover that moves (site_rides.gd)
var glass = SiteGlass.new(self)      # the panes on office desks (site_glass.gd)
var duel = Duel.new(self)            # a boss you have to learn (duel.gd)
var gfx = GunFx.new(self)   # each gun's own blast, round, hit and handling (gun_fx.gd)
var tricks = GunTricks.new(self)   # what each gun of yours can do (gun_tricks.gd)
var pair = ArcPairs.new(self)      # the blade and shield of a whole set of armour (arc_pairs.gd)
var might = Powers.new(self)       # what other whole sets can do (powers.gd)
var hurt_flash := 0.0
var suit                          # the Suit HUD (src/ui/suit_hud.gd)
var suit_t := 1.0
var free_later := true            # scenes: we leave from inside our own calls
var nades: Array = []             # grenades in flight or on the floor: {p0, p1, p, t, fly, fuse, player}
var booms: Array = []             # the 3D fireballs of those blasts: {p, r, t, a}
const BOOM_T := 0.75
var thrown = Throwables.new(self)  # the throwables one region sells (throwables.gd)
var smokes: Array = []            # smoke clouds (boosts.gd): {p, t, a}
var pulses: Array = []            # shock bursts and shield cells going off: {p, t, r, kind}
const PULSE_T := 0.55
const SHOCK_COL := Color(0.35, 0.72, 1.0, 1.0)
const HEX_COL := Color("#9a4dff")
var blasts: Array = []            # explosion flashes: {p, t, r}
var shake := 0.0
var melee_cd := 0.0
## Gun overhaul feedback: muzzle flashes {p, a, t, size, col, shot},
## spent casings {p, v, z, vz, t, col, spin} and fading beam trails
## {a, b, t, col} from marksman shots.
var flashes: Array = []
var casings: Array = []
var trails: Array = []
var foe_nade_t := -99.0
var alarm_wave := 0               # guards still to arrive after the alarm
var alarm_wave_t := 0.0
var bot = null                    # dev playtest bot (src/onfoot/foot_bot.gd) driving you, or null
var mw := MW                      # map size in tiles (ship mode sizes it by the hull)
var mh := MH
var ship_mode := false            # v0.48 boarding a disabled ship
var hold_rooms: Array = []        # ship mode: the cargo hold compartments
var captain := {}                 # ship mode: the captain (an enemy dict)
var overview := 0.0               # dev: --foot-overview zoom for layout review shots
var overview_at := Vector2.INF     # dev: what such a shot is centred on (INF: the middle of the map)
var music_heat := 0.0             # how tense the job is, 0..3, beyond what the enemies show (core/score.gd)
var plan := {}                    # v0.56 the site plan (site_layout.gd), {} in ship mode
var took := {}                    # ship mode: units your robots stowed {item id: n}
var layout = null                 # ship mode: the hull's ShipLayout floorplan
var room_kind: Array = []         # ship mode: each room's section (bridge, hab, cargo...)
var sdepth = null                 # height, layers and cast shadows (site_depth.gd)
var raised := false               # its floors have heights of their own: floor_rise() (warbase_raid.gd)
var deck_z := 0.0                 # ship mode: the deck slab's height (bodies stand on it)
var view_deg := VIEW_DEG
var nav_c := 24.0                 # nav grid: cell size and the offset of a cell's centre
var nav_o := 12.0

func setup(game, o := {}):
	g = game
	opts = o
	mission = o.get("mission", g.ground.active() if g.get("ground") != null else {})
	if mission.is_empty():
		mission = {"type": "clear", "foe": "bandit", "tier": 1, "seed": 7, "illegal": false, "name": "Training", "site": "Test site", "wi": int(g.S.current), "reward": 0}
	foe = g.ground.FOES.get(str(mission.foe), g.ground.FOES.bandit)
	rng.seed = int(mission.seed)
	ship_mode = bool(mission.get("ship", false))
	bg = ColorRect.new()
	bg.color = Color("#040507")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("bands", 12.0)
	vox.material.set_shader_parameter("grain", 0.16)
	vox.set_tint(RUST_SLOT, Color("#6a4a36") if str(mission.foe) != "guard" else Color("#3a4a5a"))
	var th0 := site_theme()
	if not ship_mode and THEME_TINT.has(th0) and str(mission.type) != "prison":
		vox.set_tint(RUST_SLOT, THEME_TINT[th0])
	vox.set_tint(SITE_SLOT, Color("#c8303a") if bool(mission.get("illegal", false)) else Color("#d9a522"))
	g.personal.apply_tints(vox)
	if ship_mode:
		# hull plating by who flies it: clan rust, Concord blue-grey, Vharr bone
		var hc := {"rust": Color("#6e5240"), "concord": Color("#5a6878"), "vharr": Color("#8a8070")}
		vox.set_tint(SHIP_SLOT, hc.get(str(mission.get("fac", "")), Color("#5d6470")))
		view_deg = FootZoom.SHIP_DEG
	if ship_mode:
		generate_ship()
	else:
		generate()
		if mission.has("after_of"):      # an outlaw's place, and nobody left to fight (strongholds.gd)
			enemies.clear()
			crates.clear()
			objective.done = true
		else:
			SiteFurnish.rows(self)
			BigRows.lay(self)
		SiteFurnish.open_up(self)
	SiteBeam.setup(self)
	SitePower.setup(self)
	SiteStealth.setup(self)
	SiteBunker.setup(self)
	SiteBreach.setup(self)
	DeadShip.setup(self)
	SiteFinale.setup(self)
	setup_loot()
	duel.setup()
	SiteRun.setup(self)
	SiteTwist.setup(self)
	SiteRun.late(self)
	SiteDark.setup(self)
	SiteBeasts.settle(self)
	SiteOffer.setup(self)
	doorways.setup()
	if life == null:
		life = SiteLife.make(self)      # what they do until you turn up
	if mission.has("after_of"):
		home_folk = HomeFolk.new(self, str(mission.after_of))
	g.casting.hand_kit(mission)
	acts.preload_models()
	sdepth = SiteDepth.new(self)
	if duel.place != null:             # its picture has all this in it
		props = duel.place.clear(props)
		statics = duel.place.clear(statics)
	if plan.has("calm_r"):             # and nobody inside what was set down after them
		for e in enemies:
			if str(e.get("role", "")) != "turret" and blocked(e.p, 8.0):
				e.p = clear_spot(e.p)
	rides.settle()
	relight()
	floor_layer = make_floor()
	floor_layer.calm = true
	world.add_child(floor_layer)
	world.add_child(vox)
	sdepth.attach(world, vox, self)
	fx_node = Node2D.new()
	fx_node.draw.connect(draw_fx)
	world.add_child(fx_node)
	shock_node = Node2D.new()
	shock_node.material = Blasts.shock_material()
	shock_node.draw.connect(draw_shocks)
	world.add_child(shock_node)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	add_child(hud)
	suit = SuitHud.new(g)
	hud.add_child(suit)
	player.hp = g.personal.max_hp()
	# injuries from an earlier site carry over until a med bay patches you up
	if g.get("roles") != null:
		player.hp = maxf(1.0, player.hp - g.roles.injury())
	spawn_allies()
	player.shield = g.personal.max_shield()
	player.ammo = int(stats().mag)
	player.gi = int(g.personal.st().gun)
	player.loaded = {}
	if g.get("loadout") != null:
		g.loadout.first_mags()
	player.stam = g.personal.stamina_cap()
	player.stam_t = -99.0
	cam = player.p
	var a := OS.get_cmdline_user_args()
	if "--foot-overview" in a and a.find("--foot-overview") + 1 < a.size():
		overview = float(a[a.find("--foot-overview") + 1])
	if "--foot-room" in a and a.find("--foot-room") + 1 < a.size():
		# dev: start in room N (layout review shots)
		var ri := clampi(int(a[a.find("--foot-room") + 1]), 0, rooms.size() - 1)
		if not plan.is_empty():
			print(SiteLayout.ascii(plan))
		player.p = clear_spot(room_centre(ri) + Vector2(0, T * 2.0))
		cam = player.p
	_process(0.0)

## The baked picture everything stands on (planets/high_place.gd has its own).
func make_floor() -> Node2D:
	var b = Voxel.Baked.new(vox, Rect2(-40, -60, mw * T + 80, mh * T + 100), draw_statics)
	b.thin = true
	return b

func stats() -> Dictionary:
	return g.personal.gun_stats(g.personal.gun())

# ------------------------------------------------------------- generation

func room_centre(i: int) -> Vector2:
	var r: Rect2i = rooms[i]
	var c := (Vector2(r.position) + Vector2(r.size) * 0.5) * T
	# A hand-drawn deck may have its biggest piece right there.
	if layout != null and not layout.drawn.is_empty():
		return layout.clear_near(c)
	return plan.get("spots", {}).get(i, c)

func carve(r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles[Vector2i(x, y)] = 1

func corridor(a: Vector2i, b: Vector2i):
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	carve(Rect2i(x0 - 1, a.y - 1, x1 - x0 + 3, 3))
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	carve(Rect2i(b.x - 1, y0 - 1, 3, y1 - y0 + 3))

## The kind of place this job is in (a named boss picks their own).
const CREW_MIN := 7               # guards at least, in a hand-drawn place

## The hand-drawn place this is (site_art.gd), or null.
func art():
	return plan.get("art")

func site_theme() -> String:
	return str(mission.get("theme", SiteLayout.theme_of(str(mission.type))))

func generate():
	# v0.56: a planned site (src/stations/site_layout.gd) themed by the job:
	# derelict, corporate facility, bunker or outpost, bigger with the tier
	plan = SiteBeam.plan(self) if SiteBeam.applies(self) else LineDead.make(str(mission.deck), tier_n()) if mission.has("deck") else SiteLayout.quiet(site_theme(), Duel.arena(mission), rng) if mission.has("after_of") else SiteLayout.plan(site_theme(), tier_n(), rng, Duel.arena(mission))
	mw = int(plan.w)
	mh = int(plan.h)
	for rm in plan.rooms:
		rooms.append(rm.r)
	tiles = plan.tiles
	start_room = int(plan.start)
	goal_room = int(plan.goal)
	# the goal room is what the job is about
	var gk: String = {"vault": "vault", "core": "server", "assassin": "office", "raid": "command", "strike": "command", "rob": "server" if site_theme() == "facility" else "store"}.get(str(mission.type), "")
	if gk != "":
		plan.rooms[goal_room].kind = gk
	exit_p = room_centre(start_room) if not plan.has("exit") else plan.exit
	player.p = exit_p + Vector2(0, T)
	build()
	if str(plan.theme) == "cave":
		cave_reskin()

## Missions pass 2: a cave hideout wears the prison kit's rock (art/voxel/
## pipeline/prison.py) instead of station plating: rock floors and faces,
## ore carts for cover, a floodlight in the old diggings.
func cave_reskin():
	var digs := Rect2()                       # where carts run on rails: none stand about beside them
	if not rides.tracks.is_empty():
		var dr: Rect2i = rooms[SiteFurnish.tram_room(self)]
		digs = Rect2(Vector2(dr.position) * T, Vector2(dr.size) * T).grow(T * 4.0)
	for st in statics:
		if st[0] == "vx_vr_rail":
			continue
		var key := Vector2i((st[1] as Vector2) / T)
		st[0] = Vary.tile("vx_pr_rock_floor", key.x, key.y)
	for pr in props:
		var nm := str(pr[0])
		var p: Vector2 = pr[1]
		if nm.begins_with("vx_int_hull_ew"):
			var k := Vector2i((p + Vector2(0, T * 0.5)) / T)
			pr[0] = Vary.tile("vx_pr_rock_wall", k.x, k.y)
		elif nm == "vx_int_wall_low":
			pr[0] = "vx_pr_rock_low"
		elif nm == "vx_int_hull_ns":
			pr[0] = "vx_pr_rock_side"
		elif nm == "vx_int_cover_cases":
			pr[0] = "vx_pr_ore_cart" if not digs.has_point(p) else "vx_int_low_cave_1"
		elif nm == "vx_pr_floodlight":
			lamps.append(p)

## Rooms other than the start and goal, nearest the middle of the route
## first (for charges, hostages and the like).
func side_rooms() -> Array:
	var out: Array = []
	for i in range(rooms.size()):
		if i != start_room and i != goal_room:
			out.append(i)
	if plan.is_empty():
		return out
	var half := int(plan.dist[goal_room]) / 2.0
	out.sort_custom(func(a, b): return absf(int(plan.dist[a]) - half) < absf(int(plan.dist[b]) - half))
	return out

## A room's kind (hab, server, armory...) from the plan, or "".
func site_kind(i: int) -> String:
	return str(plan.rooms[i].kind) if not plan.is_empty() and i < (plan.rooms as Array).size() else ""

## v0.58 ship mode: the hull's own floorplan (ship_layout.gd), the same
## deck you walk on your own ship of that model. Its rows become the floor
## tiles, its walls, bulkheads and fittings the solids, and each run of rows
## of one kind a room: the bridge forward (the captain's), quarters, the
## hold (the ship's load), and on capitals the shuttle bay and engine room.
## You come aboard by the stern hatch, where the ramp would be.
func generate_ship():
	var pad := 2
	var hd: Dictionary = mission.get("hull", {})
	if hd.is_empty():
		hd = {"key": "packhorse", "cls": "M", "role": "Cheapest bulk hauler"}
	var dm: Array = mission.get("dims", [])
	var dims := Vector2(float(dm[0]), float(dm[1])) if dm.size() == 2 else ShipPlan.shuttle_dims(str(mission.get("model", "vx_ship_packhorse")))
	var sz := ShipPlan.size_for(dims, str(hd.get("cls", "M")), hd)
	var centre := Vector2((pad + sz.x * 0.5) * T, (pad + (sz.y + 2) * 0.5) * T)
	layout = ShipPlan.new(str(hd.get("key", "")), centre, dims, hd)
	layout.wide = false
	layout.build(null, 0.0)
	layout.crate_props.clear()
	SiteBreach.shape(self)          # the deck follows the hull's own outline
	deck_z = ShipPlan.DECK_Z
	mw = layout.cols + pad * 2
	mh = layout.deck + 2 + pad * 2
	# the deck: every row past the nose glass
	for r in range(layout.rows.size()):
		var sp: Array = layout.rows[r]
		if str(sp[2]) == "nose":
			continue
		for c in range(int(sp[0]), int(sp[1]) + 1):
			tiles[Vector2i(c + pad, r + pad)] = 1
	solids.append_array(layout.solids)
	# no ramp out here: the stern hatch is the airlock, shut behind you
	layout.statics = layout.statics.filter(func(st): return not ShipPlan.is_piece(str(st[0]), "ramp"))
	var hatch := Rect2(layout.tile(layout.ramp_c0, layout.deck) - Vector2(0, 4), Vector2((layout.ramp_c1 - layout.ramp_c0 + 1) * T, 8))
	solids.append(hatch)
	props.append([layout.mk("hatch"), layout.tile(layout.cc, layout.deck), 0.0, SITE_SLOT, deck_z, layout.o.y + layout.deck * T + 1.0])
	for l in layout.lamps:
		lamps.append(l)
	# rooms: each run of rows of one kind
	var r0 := 0
	for r in range(1, layout.rows.size() + 1):
		if r < layout.rows.size() and str(layout.rows[r][2]) == str(layout.rows[r0][2]):
			continue
		var kind := str(layout.rows[r0][2])
		if kind != "nose":
			var c0 := 99
			var c1 := -1
			for q in range(r0, r):
				c0 = mini(c0, int(layout.rows[q][0]))
				c1 = maxi(c1, int(layout.rows[q][1]))
			rooms.append(Rect2i(c0 + pad, r0 + pad, c1 - c0 + 1, r - r0))
			room_kind.append(kind)
		r0 = r
	start_room = rooms.size() - 1
	goal_room = maxi(0, room_kind.find("bridge"))
	hold_rooms = []
	for i in range(room_kind.size()):
		if room_kind[i] == "cargo":
			hold_rooms.append(i)
	exit_p = layout.tile(layout.cc, layout.deck - 0.55)
	player.p = clear_spot(exit_p + Vector2(0, -T * 0.6))
	build_ship()

## Ship mode: the crew in its rooms, a stash or two, and the captain on the
## bridge. Nobody waits right at the hatch.
func build_ship():
	if DeadShip.applies(self):
		DeadShip.build(self)
		return
	var tier := int(mission.tier)
	var per := {"bridge": 1, "hab": 2, "crew": 2, "med": 1, "cell": 1, "hall": 1, "cargo": 2, "bay": 2, "engine": 1}
	for i in range(rooms.size()):
		var r: Rect2i = rooms[i]
		var kind: String = room_kind[i]
		var n := rng.randi_range(0, int(per.get(kind, 1))) + (1 if tier >= 3 and r.size.y >= 4 else 0)
		if kind == "bridge":
			n = 1 + (tier / 3)
		for k in range(n):
			var sp := room_spot(i, kind == "cargo" or i == start_room)
			if sp != Vector2.INF:
				spawn_enemy(sp, i)
		# a stash on the bridge and in the quarters
		if kind == "bridge" or kind == "hab" or kind == "crew":
			var lp := room_spot(i, false)
			if lp != Vector2.INF and not blocked(lp, 12.0):
				crates.append({"p": lp, "rare": false, "open": false})
				solids.append(Rect2(lp - Vector2(10, 7), Vector2(20, 14)))
	var gp := room_centre(goal_room)
	objective = {"kind": "ship", "p": gp, "done": false, "taken": false}
	var cs := str(mission.get("captain_state", ""))
	if cs != "captured" and cs != "dead":
		# behind the helm, by the pilot's seat
		var cp: Vector2 = layout.seat_p + Vector2(0, T * 0.9)
		var b := spawn_enemy(cp if floor_at(cp) else gp, goal_room, "")
		b.boss = true
		b.captain = true
		b.hp = float(foe.hp) * 2.5 + 30.0 * tier
		b.max_hp = b.hp
		b.dmg = float(foe.dmg) * 1.3
		b.name = "Captain " + str(mission.get("captain", ""))
		if mission.has("named"):
			g.bosses.fit(b, mission)       # led by a named boss: they never give up
			b.name = str(mission.boss)
		captain = b
		if cs == "surrendered":
			surrender(b, false)
	trim_crew()

## A free spot in a room (Vector2.INF if none). far_from_hatch keeps it a
## few tiles from the airlock so nobody is waiting on the threshold.
func room_spot(i: int, far_from_hatch: bool) -> Vector2:
	var r: Rect2i = rooms[i]
	for k in range(24):
		var p := Vector2((r.position.x + rng.randf_range(0.6, r.size.x - 0.6)) * T, (r.position.y + rng.randf_range(0.5, r.size.y - 0.5)) * T)
		if far_from_hatch and p.distance_to(exit_p) < T * 4.0:
			continue
		if floor_at(p) and not blocked(p, 7.0):
			return p
	return Vector2.INF

## A second trip finds only the crew still standing.
func trim_crew():
	if not ship_mode or int(mission.get("crew_left", -1)) < 0:
		return
	var hands: Array = enemies.filter(func(e): return not e.get("captain", false))
	for k in range(int(mission.crew_left), hands.size()):
		enemies.erase(hands[k])

## Floors, walls, cover, crates, guards and the objective for the rooms.
func build():
	shell()
	if str(plan.get("theme", "")) == "lab":
		return          # a Beam Relay chamber: its pieces are site_beam.gd's, and no one is here
	people_and_goods()

## The floor, the walls round it and the way in.
func shell():
	# floors (baked) and walls around them
	if art() != null:
		art().floors(self)              # drawn by hand (site_art.gd)
	elif not plan.is_empty():
		SiteFurnish.floors(self, str(plan.theme))
	else:
		for key in tiles:
			var p := (Vector2(key) + Vector2(0.5, 0.5)) * T
			# v0.55: one calm floor throughout (the odd raised ship-deck slab
			# read as a pale crate); the roll is kept so layouts stay the same
			rng.randf()
			statics.append([Vary.tile("vx_int_floor_dark", key.x, key.y), p, 0.0, RUST_SLOT, 0.0, -10000.0 + p.y])
	for key in tiles:
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = key + d
			if tiles.has(n):
				continue
			var c := (Vector2(key) + Vector2(0.5, 0.5)) * T
			if d.y == -1:
				# the same wall fittings as ship hulls (vents, lamps, cables, signs)
				props.append([Vary.tile("vx_int_hull_ew", key.x, key.y), c + Vector2(0, -T * 0.5), 0.0, RUST_SLOT, 0.0, c.y - T * 0.5])
			elif d.y == 1:
				props.append(["vx_int_wall_low", c + Vector2(0, T * 0.5), 0.0, RUST_SLOT, 0.0, c.y + T * 0.5])
			elif d.x == -1:
				props.append(["vx_int_hull_ns", c + Vector2(-T * 0.5, 0), 0.0, RUST_SLOT, 0.0, c.y])
			else:
				props.append(["vx_int_hull_ns", c + Vector2(T * 0.5, 0), 0.0, RUST_SLOT, 0.0, c.y])
	# airlock
	props.append(["vx_int_bulkhead", exit_p + Vector2(0, -T * 1.2), 0.0, SITE_SLOT, 0.0, exit_p.y - T])
	lamps.append(exit_p)

func people_and_goods():
	# every room: cover, junk, a lamp and its guards
	var tier := tier_n()
	var share := {}
	if art() != null:
		art().furnish(self)
	if not plan.is_empty():
		if art() == null:
			SiteFurnish.corridor_lamps(self, rng)
		# v0.56: the tier's extra guards as one budget (what the old nine-room
		# sites held), dealt out to rooms by size so the halls hold squads
		var weights: Array = []
		var total := 0.0
		for i in range(rooms.size()):
			var a := float(rooms[i].size.x * rooms[i].size.y) if i != start_room else 0.0
			weights.append(a)
			total += a
		# (Veteran and Elite deal more: v0.57 tuned Elite back to deadly)
		for k in range(int(td().extra) * int(td().get("budget", 7))):
			var pick := rng.randf() * total
			for i in range(rooms.size()):
				pick -= float(weights[i])
				if pick <= 0.0:
					share[i] = int(share.get(i, 0)) + 1
					break
	for i in range(rooms.size()):
		var r: Rect2i = rooms[i]
		var c := room_centre(i)
		if not plan.is_empty():
			if i != goal_room or Duel.arena(mission) == Vector2i.ZERO:      # duels/ dress their own
				if art() != null:
					SiteFurnish.supply(self, i, rng)
				else:
					SiteFurnish.room(self, i, str(plan.theme), rng)
		else:
			lamps.append(c)
		if i == start_room:
			continue
		var nc := rng.randi_range(2, 4) if plan.is_empty() else 0
		for k in range(nc):
			var p := Vector2((r.position.x + rng.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + rng.randf_range(1.5, r.size.y - 1.5)) * T)
			if p.distance_to(c) < 30.0 and i == goal_room:
				continue
			var cases := rng.randf() < 0.4
			var sz := Vector2(32, 14) if not cases else Vector2(26, 20)
			covers.append(Rect2(p - sz * 0.5, sz))
			props.append(["vx_int_cover_cases" if cases else "vx_int_cover_barricade", p, 0.0, RUST_SLOT, 0.0, p.y])
		if plan.is_empty() and rng.randf() < 0.6:
			var jp := Vector2((r.position.x + 1.0) * T, (r.position.y + 0.8) * T)
			solids.append(Rect2(jp - Vector2(12, 8), Vector2(24, 16)))
			props.append(["vx_int_crates" if rng.randf() < 0.5 else "vx_int_rack", jp, 0.0, RUST_SLOT, 0.0, jp.y])
		# loot crate in most rooms
		if plan.is_empty() and (rng.randf() < 0.65 or i == goal_room):
			var lp := Vector2((r.end.x - 1.2) * T, (r.position.y + 1.0) * T)
			crates.append({"p": lp, "rare": i == goal_room and str(mission.type) == "vault", "open": false})
			solids.append(Rect2(lp - Vector2(10, 7), Vector2(20, 14)))
		# the goal room holds two more (one more beside a bounty's boss)
		var base := rng.randi_range(1, 2)
		if not plan.is_empty():
			# v0.56: guards by room size (a side room may stand empty)
			var area := r.size.x * r.size.y
			base = rng.randi_range(0, 1) if area < 110 else (1 if area < 230 else rng.randi_range(1, 2) + (1 if area > 400 else 0))
		var extra := int(td().extra) if plan.is_empty() else int(share.get(i, 0))
		var n := base + extra + ((int(td().goal) - 1 if str(mission.type) == "bounty" else int(td().goal)) if i == goal_room else 0)
		if str(mission.type) == "defend":
			n = 0      # a friendly outpost: the enemy comes in waves
		if not plan.is_empty():
			# v0.56: in squads of up to three round a spot, so a big room is
			# a proper firefight rather than one guard at a time
			var anchor := Vector2.ZERO
			for k in range(n):
				if k % 3 == 0:
					anchor = Vector2((r.position.x + rng.randf_range(2.0, r.size.x - 2.0)) * T, (r.position.y + rng.randf_range(2.0, r.size.y - 2.0)) * T)
				var sp := anchor + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 2.2) * T
				if not floor_at(sp):
					sp = anchor
				spawn_enemy(sp, i)
			continue
		for k in range(n):
			spawn_enemy(Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T), i)
	if art() != null and str(mission.type) != "defend":
		# a small place is still held by a proper crew
		var posts := side_rooms() + [goal_room]
		for k in range(CREW_MIN - enemies.size()):
			var i: int = posts[k % posts.size()]
			spawn_enemy(room_centre(i) + Vector2.from_angle(rng.randf() * TAU) * T * 2.0, i)
		if plan.has("calm_r"):         # an open deck (line_dead.gd): nobody at the door, fewer in all
			enemies = enemies.filter(func(e): return e.p.distance_to(exit_p) > float(plan.calm_r) * T)
			while enemies.size() > int(plan.crew_max):
				var far: Array = enemies.filter(func(e): return int(e.get("room", -1)) != goal_room)
				enemies.erase(far[rng.randi() % far.size()] if not far.is_empty() else enemies.back())
	# objective
	var gp := room_centre(goal_room)
	match str(mission.type):
		"core":
			objective = {"kind": "core", "p": gp, "done": false, "taken": false}
		"vault":
			objective = {"kind": "vault", "p": gp, "done": false, "taken": false}
			solids.append(Rect2(gp - Vector2(16, 10), Vector2(32, 20)))
		"rescue":
			objective = {"kind": "rescue", "p": gp, "done": false, "taken": false}
			crew = {"p": gp, "following": false, "face": 0.0, "walk": 0.0, "folk": Folk.make("pilot", int(mission.seed))}
		"bounty":
			objective = {"kind": "bounty", "p": gp, "done": false, "taken": false}
			var b := spawn_enemy(gp, goal_room, "")
			b.boss = true
			b.hp = float(foe.hp) * 4.0 + 60.0 * tier
			b.max_hp = b.hp
			b.dmg = float(foe.dmg) * 1.5
			b.name = str(mission.get("boss", "The boss"))
			g.bosses.fit(b, mission)
		"rob":
			objective = {"kind": "rob", "p": gp, "done": false, "taken": false}      # site_rob.gd
		"raid", "strike":
			# plant a charge on three relay cores: the goal room and two more
			var spots: Array = [gp]
			var pool: Array = side_rooms().slice(0, 4)
			for k in range(2):
				var ri: int = pool.pop_at(rng.randi() % pool.size())
				spots.append(room_centre(ri) + Vector2(0, -T * 0.5))
				spawn_enemy(room_centre(ri) + Vector2(T, 0), ri)
			var ch: Array = []
			for sp in spots:
				ch.append({"p": sp, "set": false})
			objective = {"kind": "raid", "p": gp, "done": false, "taken": false, "charges": ch}
		"defend":
			objective = {"kind": "defend", "p": exit_p, "done": false, "taken": false, "wave": 0, "waves": 3 + (1 if tier >= 3 else 0), "next": 6.0}
		"hostage":
			var hr: Array = [goal_room]
			var pool2: Array = side_rooms().slice(0, 5)
			for k in range(1 + (1 if tier >= 3 else 0)):
				hr.append(pool2.pop_at(rng.randi() % pool2.size()))
			for k in range(hr.size()):
				hostages.append({"p": clear_spot(room_centre(int(hr[k])) + Vector2(-T, T * 0.5)), "following": false, "face": 0.0, "walk": 0.0, "moving": false,
					"folk": Folk.make(["clerk", "jacket", "engineer", "flannel", "medic", "hoodie"][(int(mission.seed) + k) % 6], int(mission.seed) + k),
					"name": HOSTAGE_NAMES[(int(mission.seed) + k) % HOSTAGE_NAMES.size()]})
				if str(mission.get("race", "")) != "":      # one of the peaceful aliens
					hostages[-1].folk = Neighbours.of(str(mission.race), "town", int(mission.seed) + k)
					hostages[-1].name = str(mission.get("names", ["They"])[k % (mission.get("names", ["They"]) as Array).size()])
			objective = {"kind": "hostage", "p": gp, "done": false, "taken": false}
		"assassin":
			objective = {"kind": "assassin", "p": gp, "done": false, "taken": false, "failed": false}
			var v := spawn_enemy(gp, goal_room)
			v.boss = true
			v.vip = true
			v.hp = float(foe.hp) * 2.5 + 30.0 * tier
			v.max_hp = v.hp
			v.dmg = float(foe.dmg) * 0.6
			v.name = str(mission.get("boss", "The fixer"))
			# the escape pod: the corner room away from you and the target
			var pod_r := -1
			for i in side_rooms():
				if pod_r < 0 or room_centre(i).distance_to(gp) + room_centre(i).distance_to(exit_p) * 0.5 > room_centre(pod_r).distance_to(gp) + room_centre(pod_r).distance_to(exit_p) * 0.5:
					pod_r = i
			pod_p = room_centre(pod_r)
		"escort":
			vip = {"p": clear_spot(player.p + Vector2(T * 0.6, 0)), "hp": VIP_HP + 15.0 * tier, "max_hp": VIP_HP + 15.0 * tier, "face": 0.0, "walk": 0.0, "moving": false, "dead": false, "name": "the engineer", "folk": Folk.make("engineer", int(mission.seed))}
			objective = {"kind": "escort", "p": gp, "done": false, "taken": false, "failed": false, "stage": "lead", "work": 0.0, "need": 10.0 + 2.0 * tier}
		_:
			objective = {"kind": "clear", "p": gp, "done": false, "taken": false}

## Your crew who came with you on a dropship start by the airlock.
func spawn_allies():
	if g.get("roles") == null:
		return
	SiteFinale.spawn_marines(self)
	var i := 0
	for c in g.roles.squad(mission):
		var p := exit_p + Vector2(-30.0 + 20.0 * i, T * 1.6)
		allies.append(g.bonds.ally(c, player.p if blocked(p, 6.0) else p, i).merged({"squad": true}))
		i += 1
	for c in g.bonds.along(mission):             # somebody of your own crew: it's their mission
		var at := clear_spot(player.p + Vector2(-26.0, 10.0))
		if not vip.is_empty():
			vip.merge({"mate": c, "name": str(c.name), "who": str(c.name)}, true)      # they have work to do in there
		else:
			allies.append(g.bonds.ally(c, at, i))
		g.bonds.arrived(mission)
	CrewSite.setup(self)

## role: "" a plain trooper, "heavy", "sniper", "drone", or "?" to roll
## one from ROLE_ODDS for this faction and tier.
func spawn_enemy(p: Vector2, room: int, role := "?") -> Dictionary:
	var tier := tier_n()
	p = clear_spot(p)
	if role == "?":
		role = roll_role()
	var rd: Dictionary = ROLES.get(role, {})
	var e := {"p": p, "room": room, "face": rng.randf() * TAU, "walk": 0.0, "hp": float(foe.hp) * float(td().hp) * float(rd.get("hp", 1.0)),
		"dmg": float(foe.dmg) * float(td().dmg) * float(rd.get("dmg", 1.0)), "state": "patrol", "to": p, "wait": rng.randf_range(0.5, 3.0), "cool": rng.randf_range(0.5, 1.5),
		"flank": rng.randf_range(4.0, 8.0), "hit": 0.0, "boss": false, "name": "", "dead": false, "moving": false,
		"role": role, "speed": float(foe.speed) * float(rd.get("speed", 1.0)), "rate": float(foe.rate) * float(rd.get("rate", 1.0)),
		"range": float(foe.range) * float(rd.get("range", 1.0)), "stagger": 0.0, "shield_down": 0.0, "snipe": 0.0, "aim_at": p, "n": enemies.size()}
	e.max_hp = e.hp
	if role == "sniper":
		e.range = SNIPER_R
	if role == "drone":
		e.rate = maxf(float(e.rate), 1.2)
		e.range = maxf(float(e.range), 220.0)
	enemies.append(e)
	return e

func roll_role() -> String:
	var odds: Array = ROLE_ODDS.get(str(mission.foe), [])
	var tier := tier_n()
	var r := rng.randf()
	var names := ["heavy", "sniper", "drone"]
	var total := 0.0
	for i in range(mini(odds.size(), 3)):
		total += float(odds[i][0]) + float(odds[i][1]) * tier
	var scale: float = float(td().roles) * (minf(1.0, ROLE_CAP / (total * float(td().roles))) if total > 0.0 else 1.0)
	for i in range(mini(odds.size(), 3)):
		var p: float = (float(odds[i][0]) + float(odds[i][1]) * tier) * scale
		if r < p:
			return names[i]
		r -= p
	return ""

func flies(e: Dictionary) -> bool:
	return str(e.get("role", "")) == "drone"

## The nearest spot to p a body can stand on (spawns inside a crate or a
## barricade got stuck there, and props block shots, so they couldn't be hit).
func clear_spot(p: Vector2) -> Vector2:
	if not blocked(p, 7.0):
		return p
	for k in range(1, 60):
		var q: Vector2 = p + Vector2.from_angle(float(k) * 2.4) * (4.0 + float(k) * 3.0)
		if not blocked(q, 7.0):
			return q
	return p

# ------------------------------------------------------------- geometry

func in_room(p: Vector2, i: int) -> bool:
	var r: Rect2i = rooms[i]
	return Rect2(Vector2(r.position) * T, Vector2(r.size) * T).has_point(p)

func floor_at(p: Vector2) -> bool:
	return tiles.has(Vector2i(floori(p.x / T), floori(p.y / T)))

func blocked(p: Vector2, r: float) -> bool:
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not floor_at(p + d):
			return true
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	for s in covers:
		if s.intersects(box):
			return true
	return SiteBeam.blocks(self, box)

## Clear line between two points (walls and big props block it; cover does not).
func los(a: Vector2, b: Vector2) -> bool:
	if doorways.stops(a, b):
		return false
	var d := b - a
	var n := int(d.length() / 8.0) + 1
	for i in range(1, n):
		var q := a + d * (float(i) / n)
		if not floor_at(q):
			return false
		for s in solids:
			if s.has_point(q):
				return false
	return true

## Does a wall stop a round that flies from a to b? Ship walls are thinner than
## a round travels in one frame, so the whole line is tested, far end and all:
## los() only looks at points along it, which is enough for eyes. h is the
## height of the ground the round was fired from (height_at).
func walled(a: Vector2, b: Vector2, _h := 0.0) -> bool:
	if doorways.stops(a, b):
		return true
	var n := maxi(1, ceili(a.distance_to(b) / 4.0))
	for i in range(1, n + 1):
		if not floor_at(a.lerp(b, float(i) / n)):
			return true
	return _solid_across(solids, a, b)

## A solid lies across a to b. Not one the round starts in (a turret fires out
## of its own fitting), nor one somebody stands in (they can still be hit).
func _solid_across(list: Array, a: Vector2, b: Vector2) -> bool:
	for s: Rect2 in list:
		if _crosses(s, a, b) and not s.has_point(a) and not s.has_point(player.p) \
				and not enemies.any(func(e): return not e.dead and s.has_point(e.p)):
			return true
	return false

static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	if maxf(a.x, b.x) < r.position.x or minf(a.x, b.x) > r.end.x or maxf(a.y, b.y) < r.position.y or minf(a.y, b.y) > r.end.y:
		return false
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for k in range(2):
		if absf(d[k]) < 0.001:
			continue
		var u := (r.position[k] - a[k]) / d[k]
		var w := (r.end[k] - a[k]) / d[k]
		t0 = maxf(t0, minf(u, w))
		t1 = minf(t1, maxf(u, w))
	return t0 <= t1

## The height a round leaves from: flat aboard, terraces on a planet.
func height_at(_p: Vector2) -> float:
	return 0.0

## Damage scale for a target at p shot from `from`: cover between halves it.
func cover_mult(p: Vector2, from: Vector2) -> float:
	for c in covers:
		if c.grow(14.0).has_point(p):
			var cc: Vector2 = c.get_center()
			if (cc - p).dot(from - p) > 0.0:
				return 0.5
	return 1.0

func move(p: Vector2, step: Vector2, r: float) -> Vector2:
	if not blocked(p + Vector2(step.x, 0), r):
		p.x += step.x
	if not blocked(p + Vector2(0, step.y), r):
		p.y += step.y
	return p

# ------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	dt = g.highs.slow(rolls.slow(feel.slow(dt)), self)
	t += dt
	hurt_flash = maxf(0.0, hurt_flash - dt * 3.0)
	var busy: bool = g.get("scenes") != null and g.scenes.busy()
	if not dead and not leaving and not busy and not duel.holds():
		step_player(dt)
	for e in enemies:
		if not e.dead:
			step_enemy(e, dt)
	step_allies(dt)
	step_bullets(dt)
	step_nades(dt)
	if not duel.shut_in():
		step_alarm_wave()
	step_bots(dt)
	step_crew(dt)
	step_mission(dt)
	acts.step(dt)
	glimmer.step(dt)
	sprig.step(dt)
	feel.step(dt)
	tactics.step(dt)
	lug.step(dt)
	wits.step(dt)
	brood.step(dt)
	robots.step(dt)
	wreckers.step(dt)
	company.step(dt)
	rolls.step(dt)
	doorways.step(dt)
	duel.step(dt)
	g.leaders.step(self, dt)
	tricks.step(dt)
	pair.step(dt)
	might.step(dt)
	gfx.step(dt)
	if not duel.shut_in():
		SiteTwist.step(self, dt)
	SiteBeam.step(self, dt)
	SitePower.step(self, dt)
	SiteDark.step(self, dt)
	SiteBeasts.tick(self, dt)
	SiteStealth.step(self, dt)
	if not duel.shut_in():
		SiteBunker.step(self, dt)
	rides.step(dt)
	SiteBreach.step(self, dt)
	DeadShip.step(self, dt)
	SiteFinale.step(self, dt)
	SiteOffer.step(self, dt)
	SiteRun.step(self, dt)
	SiteRob.step(self)
	if life is SiteLife:
		life.step(dt)
	if home_folk != null:
		home_folk.step(dt)
	bump_bodies()
	for s in sparks:
		s.t -= dt
	sparks = sparks.filter(func(s): return s.t > 0.0)
	check_objective()
	update_near()
	# camera
	var vs := get_viewport_rect().size
	view_deg = g.cams.foot(self, view_deg, dt)
	var sy := cos(deg_to_rad(view_deg))
	var vt := tan(deg_to_rad(view_deg))
	var focus: Vector2 = player.p - Vector2(0, (GUN_H + floor_rise(player.p)) * vt) + (aim * 70.0 * float(stats().get("look", 1.0)) if player.aim else aim * 24.0)
	focus = frame_on(focus)
	cam = cam.lerp(focus, minf(1.0, dt * 6.0)) if dt > 0.0 else focus
	var z := ZOOM * FootZoom.tick(dt) * (FootZoom.SHIP_ZOOM if ship_mode else 1.0) * wide()
	if overview > 0.0:
		# dev (--foot-overview 0.3): the whole map in view, for layout review
		z = ZOOM * overview
		cam = Vector2(mw, mh) * T * 0.5 if overview_at == Vector2.INF else overview_at
	world.scale = Vector2(z, z * sy)
	world.position = (vs * 0.5 - cam * world.scale + shake_offset()).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	vox.view_tan = vt
	if FootZoom.needs_bake(baked_scale, world.scale, FootZoom.settled() and view_deg == g.cams.foot_want(self)):
		baked_scale = world.scale
		floor_layer.bake(world.scale, vt)
	vox.queue_redraw()
	if sdepth != null:
		sdepth.step()
	fx_node.queue_redraw()
	shock_node.queue_redraw()
	hud.queue_redraw()
	suit_t += dt
	if suit_t >= 0.1:
		suit_t = 0.0
		feed_suit()

## What the camera looks at, and how much further back it stands: a scene that
## has to keep someone else in the picture changes these (pit_fight.gd).
func frame_on(focus: Vector2) -> Vector2:
	return SiteBeam.frame(self, duel.frame(focus))

func wide() -> float:
	return duel.wide() * (SiteBeam.VIEW if SiteBeam.on(self) else 1.0)

## The crew you came to rescue walk your footsteps (a breadcrumb trail), so
## they come round corners and cover after you instead of walking into them.
func step_crew(dt: float):
	if crew.is_empty() or not crew.following or crew.get("carried", false) or acts.rising(crew):
		return
	var trail: Array = crew.get("trail", [])
	if trail.is_empty() or (trail.back() as Vector2).distance_to(player.p) > 10.0:
		trail.append(player.p)
	crew["trail"] = trail
	var dp: Vector2 = player.p - crew.p
	# cut the corner when you're in plain sight, else walk the trail
	while trail.size() > 1 and (crew.p.distance_to(trail[0]) < 8.0 or (dp.length() < 120.0 and los(crew.p, player.p) and not blocked_line(crew.p, player.p))):
		trail.remove_at(0)
	var to: Vector2 = trail[0] if not trail.is_empty() else player.p
	var d: Vector2 = to - crew.p
	var cv: Vector2 = crew.get("v", Vector2.ZERO)
	var cw: Vector2 = Vector2.ZERO
	if dp.length() > 26.0 and d.length() > 2.0:
		cw = d.normalized() * SPEED * 0.95 * clampf((dp.length() - 26.0) / 20.0, 0.0, 1.0)
	cv = cv.move_toward(cw, 500.0 * dt)
	crew["v"] = cv
	crew.moving = cv.length() > 6.0
	if cv.length() > 2.0:
		crew.face = turn(float(crew.face), cv.angle(), dt)
		var np := move(crew.p, cv * dt, 6.0)
		crew.walk = float(crew.walk) + np.distance_to(crew.p)
		crew.p = np
	if crew.p.distance_to(player.p) > 260.0 and not visible_at(crew.p, 0.0):
		# lost well behind you out of sight: they catch up along the trail
		crew.p = trail[0] if not trail.is_empty() else player.p

## Would a body walking straight from a to b bump into something?
func blocked_line(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(d.length() / 8.0) + 1
	for i in range(1, n):
		if blocked(a + d * (float(i) / n), 6.0):
			return true
	return false

func mouse_room() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var q: Vector2 = (m - world.position) / world.scale
	return q + Vector2(0, GUN_H * vox.view_tan)

func step_player(dt: float):
	dt = g.highs.own(dt)              # Starsalt slows everything but you
	var p: Vector2 = player.p
	player.since_hit = float(player.since_hit) + dt
	if float(player.since_hit) > SHIELD_DELAY - g.personal.perk("shield_wait"):
		player.shield = minf(g.personal.max_shield(), float(player.shield) + SHIELD_RATE * dt)
	player.roll_cd = maxf(0.0, float(player.roll_cd) - dt)
	player.cool = maxf(0.0, float(player.cool) - dt)
	var gs := stats()
	step_gun(gs, dt)
	if float(player.reload) > 0.0:
		player.reload = float(player.reload) - dt
		if float(player.reload) <= 0.0:
			finish_reload()
	var stick: Vector2 = g.controls.aim_vector() if bot == null else Vector2.ZERO
	if bot != null:
		if bot.aim_dir.length() > 0.1:
			aim = bot.aim_dir.normalized()
	elif stick.length() > 0.2:
		aim = stick.normalized()
	elif not g.smoke and g.controls.device != "pad" and not g.touch:
		var ma := mouse_room() - p
		if ma.length() > 4.0:
			aim = ma.normalized()
	aim = g.highs.sway(aim, t)
	var aimed: bool = player.get("aim", false)
	player.aim = bot.ads if bot != null else Input.is_action_pressed("ads") and not g.controls.ui_captures_any()
	player.aim = might.held(pair.held(player.aim))
	if player.aim and not aimed:
		player.aim_t0 = t
	player.sights = move_toward(float(player.get("sights", 0.0)), 1.0 if player.aim else 0.0, dt / SIGHTS_T)
	var raw: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
	# v0.83.1 the station walk (Gait, as in the exchange and hangar): steps
	# ease in and out over a beat instead of snapping to full speed, and
	# the eased input keeps running through a roll so you come out of it
	# still moving.
	var dir: Vector2 = Gait.ease_move(player, raw, dt)
	player.stick_aim = stick.length() > 0.2
	if vaults.going():
		p = vaults.move(dt)
	elif tuck.on:
		p = tuck.move(p, raw, dt)
	elif rolls.busy():
		p = rolls.move(p, dt)
		# as below: with no aim of your own, you aim the way you go
		if bot == null and (g.controls.device == "pad" or g.touch) and stick.length() <= 0.2:
			aim = player.roll_dir
	else:
		player.moving = dir.length() > 0.02
		if player.moving:
			var sp: float = SPEED * g.personal.speed_mult() * (0.6 if player.aim else 1.0)
			# shops stage 3: sprint while you have the stamina for it
			var free: bool = g.boosts.free_sprint() or rolls.at_ease()      # as the slide: it costs only in a fight
			if not player.aim and want_sprint(raw) and (float(player.get("stam", 0.0)) > 0.0 or free):
				sp *= g.personal.SPRINT_MULT
				if not free:
					player.stam = maxf(0.0, float(player.stam) - g.personal.SPRINT_DRAIN * dt)
					player.stam_t = t
				player.sprint = true
			else:
				player.sprint = false
			sp *= pace_mult()
			if gs.has("slow") and t - float(player.get("last_shot", -99.0)) < 0.3:
				sp *= float(gs.slow)
			var step: Vector2 = dir * sp * dt
			if bot == null and vaults.run(raw):
				step = Vector2.ZERO
			p = move(p, step, 7.0)
			player.walk = float(player.walk) + step.length()
			# on a pad or touch with the aim stick at rest, you aim where you walk
			if bot == null and (g.controls.device == "pad" or g.touch) and stick.length() <= 0.2 and raw.length() > 0.1:
				aim = raw.normalized()
		player.stance = in_stance()
		player.face = face_toward(float(player.face), dir, dt)
	if g.ui.touch_ctrl.fire_held() and not g.smoke and not g.controls.ui_captures_any():
		fire()
	player.p = p
	step_stamina(dt)
	g.boosts.step(dt, self)

## What the job does to your pace: someone on your shoulders.
func pace_mult() -> float:
	return SiteOffer.pace(self) * brood.kin.pace() * lug.pace() * company.pace() * pair.pace() * might.pace()

## Sprint: hold the sprint key; on a pad or touch, push the stick all the
## way.
func want_sprint(raw: Vector2) -> bool:
	if SiteOffer.laden(self):
		return false
	if bot != null:
		return bool(bot.get("sprint"))
	return g.controls.sprinting(raw)

## Pay for a dodge out of your stamina. False, and you're told, when there
## isn't enough. Somebody without stamina (no "stam") dodges free.
func spend_dodge(cost: float) -> bool:
	if not player.has("stam"):
		return true
	if float(player.stam) < cost:
		if t - float(player.get("stam_warn", -9.0)) > 1.5:
			player.stam_warn = t
			g.notify("Too winded to slide: let your stamina come back", Color("#ffb347"))
		return false
	player.stam = float(player.stam) - cost
	player.stam_t = t
	return true

## Give some of it back.
func give_dodge(amount: float):
	if player.has("stam"):
		player.stam = minf(maxf(float(player.stam), g.personal.stamina_cap()), float(player.stam) + amount)

## Stamina comes back a beat after you stop spending it.
func step_stamina(dt: float):
	if not player.has("stam"):
		return
	var cap: float = g.personal.stamina_cap()
	if t - float(player.get("stam_t", -99.0)) > g.personal.STAMINA_DELAY and float(player.stam) < cap:
		player.stam = minf(cap, float(player.stam) + g.personal.stamina_regen() * dt)

## Eat or drink from your pouch on the go: whatever fills the most of what
## you're short of. Never from the ship's fridge: that's back home.
func eat_food() -> bool:
	var gr = g.get("gear")
	if gr == null:
		return false
	var pouch: Dictionary = gr.st().pouch
	var best := ""
	for k in pouch.keys():
		if int(pouch[k]) > 0 and (best == "" or g.needs.use_of(g.personal.FOODS.get(str(k), {})) > g.needs.use_of(g.personal.FOODS.get(best, {}))):
			best = str(k)
	if best == "":
		if t - float(player.get("food_warn", -9.0)) > 2.0:
			player.food_warn = t
			g.notify("Your food pouch is empty: buy food to go on a station's consumables floor", Color("#ffb347"))
		return false
	if not gr.eat(best):
		return false
	sparks.append({"p": player.p, "t": 0.5, "col": Color(1.0, 0.75, 0.3)})
	acts.healed(true)
	return true

## v0.83.1 weapon up or down. Out of a fight you walk like you do in a
## station: you face where you're going and stand at ease. Aiming down
## sights, shooting, holding the aim stick or a hostile within FIGHT_R who
## has seen you raises the weapon, and you turn to face your aim.
func in_stance() -> bool:
	if player.aim or pair.out or might.busy() or player.get("stick_aim", false):
		return true
	if rolls.runs() and t - float(player.get("last_shot", -99.0)) > 0.3:
		return false                   # sprinting: the gun comes down
	if t - float(player.get("last_shot", -99.0)) < STANCE_T:
		return true
	for e in enemies:
		if not e.dead and str(e.get("state", "")) == "fight" and (e.p as Vector2).distance_squared_to(player.p) < FIGHT_R * FIGHT_R:
			return true
	return false

## Your gun in your hands, muzzle down: not aiming, but hostiles are still
## about here, or you had it up a moment ago. Otherwise it goes on your back.
func gun_out() -> bool:
	if t < float(player.get("out_till", -99.0)):
		return true
	for e in enemies:
		if not e.dead and not e.get("down", false):
			return true
	return false

## Ease the body towards your aim (weapon up) or the way you walk (at ease).
func face_toward(face: float, dir: Vector2, dt: float) -> float:
	if player.get("stance", true):
		return Gait.turn(face, aim.angle(), dt, STANCE_TURN)
	if dir.length() > 0.02:
		return Gait.turn(face, dir.angle(), dt, 14.0)
	return face

## The player's pose and body lift, shared by the derelict and planet
## surfaces: the station gait while walking, aim or idle standing still.
## What you wear here: {} is your own look; a site can dress you in
## something else (Gravelock's jumpsuit) without touching the saved look.
func player_look() -> Dictionary:
	return {}

func player_pose() -> String:
	var act: String = acts.pose()
	if act == "" and get("pets") != null:
		act = get("pets").pose()
	if act != "":
		return act
	if pair.pose() != "":
		return pair.pose()
	if might.pose() != "":
		return might.pose()
	var up: bool = player.get("stance", true) and float(player.roll) <= 0.0
	if up:
		player.out_till = t + OUT_T
	var hold := "aim" if up else ("low" if float(player.roll) <= 0.0 and gun_out() else "")
	if rolls.jointed():                   # your legs are its
		return "idle" if hold == "" else hold
	if player.moving and float(player.roll) <= 0.0:
		var ps := Gait.pose(float(player.walk), true)
		# gun overhaul: weapon up, you walk with it raised
		return ps if hold == "" else (hold if ps == "idle" else hold + "_" + ps)
	return "idle" if hold == "" else hold

## Plates or stone underfoot, that a slide strikes sparks from.
func hard_floor() -> bool:
	return theme() != "cave"

func player_bob(pose: String) -> float:
	if vaults.going():
		return vaults.lift()
	if rolls.jointed() and (pose.begins_with("act:load") or not pose.begins_with("act:") or rolls.legs()):
		return 0.0
	if rolls.busy():
		return acts.Tumble.lift(acts.rolled(), rolls.on)
	if pose.begins_with("act:"):
		return (Gait.bounce(float(player.walk), true, 0.5) if player.moving and not pair.flying_high() else 0.0) + might.lift() + pair.lift()
	if pose in ["aim", "low", "idle"]:
		return 0.0
	if pose.begins_with("aim_"):
		return Gait.bounce(float(player.walk), true, 0.5)
	return Gait.bounce(float(player.walk), true, 0.6 if player.aim else Gait.BOB)

func _unhandled_input(e: InputEvent):
	if dead or leaving or g == null or g.controls.ui_captures(e) or get("pfly") != null:
		return
	var c = g.controls
	# the wheel zooms here too (controls audit); guns are on 1-5 and X
	if FootZoom.handle(e):
		get_viewport().set_input_as_handled()
		return
	if SiteOffer.swallow(self, e):
		return          # F and T (the d-pad) answer an offer while one is up
	if c.hit(e, "roll"):
		roll()
	elif c.hit(e, "reload"):
		if not SiteBeam.turn(self):
			reload()
	elif c.hit(e, "medpen"):
		medpen()
	elif c.by_id.has("eat") and c.hit(e, "eat"):
		eat_food()
	elif c.by_id.has("grenade") and c.hit(e, "grenade"):
		grenade()
	elif c.by_id.has("nade_next") and c.hit(e, "nade_next"):
		nade_next()
	elif c.by_id.has("stim") and c.hit(e, "stim"):
		stim()
	elif c.by_id.has("shield_cell") and c.hit(e, "shield_cell"):
		shield_cell()
	elif c.by_id.has("melee") and c.hit(e, "melee"):
		melee()
	elif c.by_id.has("shop_terminal") and c.hit(e, "shop_terminal") and has_method("open_terminal") and call("open_terminal"):
		pass
	elif c.by_id.has("suit_light") and c.hit(e, "suit_light"):
		SiteDark.toggle(self)
	elif c.by_id.has("foot_flare") and c.hit(e, "foot_flare"):
		flare()
	elif c.hit(e, "interact"):
		interact()
	elif c.by_id.has("drop") and c.hit(e, "drop"):
		if g.dropped.drop_drawn():
			swapped()
	elif c.by_id.has("shop_dest") and c.hit(e, "shop_dest") and has_method("stand_dest") and call("stand_dest"):
		pass
	elif c.hit(e, "gun_next") or c.hit(e, "gun_prev"):
		g.personal.cycle_gun(1 if c.hit(e, "gun_next") else -1)
		swapped()
	else:
		for i in range(5):
			if c.hit(e, "gun_%d" % (i + 1)):
				if i < g.personal.st().guns.size():
					g.personal.st().gun = i
					swapped()
				break

## How your hands are in a slide: your gun up or low, or "" with none out.
func slide_arms() -> String:
	if pair.out or might.busy():
		return ""
	var big := str(stats().get("hold", "rifle")) == "rifle"
	if in_stance():
		return "rifle" if big else "aim"
	return ("low" if big else "lowp") if gun_out() else ""

## A fight you learn, where every close dodge slows time.
func quick_rolls() -> bool:
	return duel.live()

func roll():
	if duel.holds():
		return
	if rolls.busy():
		rolls.keep = Rolls.KEEP      # asked for a little early: it comes as soon as it can
		return
	if SiteOffer.laden(self):
		return
	var dir: Vector2 = g.controls.move_vector() if bot == null or not quick_rolls() else bot.move_dir
	if bot == null and vaults.press(dir):
		tuck.leave()
		return
	if not rolls.at_ease() and not spend_dodge(g.personal.ROLL_STAMINA):
		return
	tuck.leave()
	rolls.begin(dir.normalized() if dir.length() > 0.1 else aim)

## Reload from your spare magazines (shops stage 2): the gun is topped up
## when the reload ends, a part-used magazine kept for the next one. With
## nothing left the gun runs dry.
func reload():
	if pair.out:
		pair.special()
		return
	if might.busy():
		might.special()
		return
	tricks.reload()
	if float(player.reload) > 0.0:
		loader.tap()
		return
	if int(player.ammo) >= int(stats().mag) or stats().has("regrow"):
		return
	var gk := str(g.personal.gun().get("key", ""))
	var lo = g.get("loadout")
	if lo != null and lo.reserve(gk, spare_size()) <= 0:
		if t - float(player.get("dry_warn", -9.0)) > 2.0:
			player.dry_warn = t
			g.notify("Out of magazines for the %s: swap guns, loot spares or restock at your ship" % g.personal.gun_name(g.personal.gun()), Color("#ffb347"))
		return
	player.reload = float(stats().reload)
	loader.start()

## The reload is done: the gun is topped up from your spare magazines.
func finish_reload():
	player.reload = 0.0
	var mag := int(stats().mag)
	var lo = g.get("loadout")
	if lo == null:
		player.ammo = mag
		return
	player.ammo = int(player.ammo) + lo.draw_rounds(str(g.personal.gun().get("key", "")), mag - int(player.ammo), spare_size())

## Spare magazines for the gun in your hands (a part-used one counts).
## Rounds in a spare magazine: a one-shot gun's holds more than the gun does.
func spare_size() -> int:
	var gs := stats()
	return int(gs.get("case", gs.mag))

func spare_mags() -> int:
	var lo = g.get("loadout")
	if lo == null:
		return 0
	var gk := str(g.personal.gun().get("key", ""))
	return lo.mags(gk) + (1 if lo.loose(gk) > 0 else 0)

func medpen() -> bool:
	var s: Dictionary = g.personal.st()
	if int(s.medpens) <= 0 or float(player.hp) >= g.personal.max_hp():
		return false
	s.medpens = int(s.medpens) - 1
	player.hp = minf(g.personal.max_hp(), float(player.hp) + g.personal.medpen_heal())
	acts.healed()
	g.audio.play("collect", Vector2.ZERO)
	return true

## You drew another gun: the rounds it had left (a full magazine the first
## time), a beat to bring it up, and the old gun's bloom, burst and spin
## are gone. A reload you broke off is lost with its magazine.
func swapped():
	var loaded: Dictionary = player.get("loaded", {})
	loaded[int(player.get("gi", 0))] = int(player.ammo)
	player.loaded = loaded
	player.gi = int(g.personal.st().gun)
	player.ammo = int(loaded.get(int(player.gi), int(stats().mag)))
	player.reload = 0.0
	player.cool = 0.22
	player.bloom = 0.0
	player.spin = 0.0
	player.burst_left = 0
	tricks.swapped()
	pair.away()
	might.away()
	gfx.want(str(g.personal.gun().get("key", "")))
	g.audio.play("equip", Vector2.ZERO, -10.0)

## Per-frame gun state: the rest of a burst, the LMG's spin winding down
## when you let go, and the spread bloom settling.
func step_gun(gs: Dictionary, dt: float):
	player.bloom = maxf(0.0, float(player.get("bloom", 0.0)) - dt * 2.4)
	if float(player.get("pump_t", 0.0)) > 0.0 and t >= float(player.pump_t):
		player.pump_t = 0.0
		g.audio.play("pump", Vector2.ZERO, -9.0)
	if t - float(player.get("pull_t", -99.0)) > 0.12:
		player.spin = maxf(0.0, float(player.get("spin", 0.0)) - dt / 0.7)
	if int(player.get("burst_left", 0)) > 0 and float(player.reload) <= 0.0:
		player.burst_t = float(player.get("burst_t", 0.0)) - dt
		if float(player.burst_t) <= 0.0:
			if int(player.ammo) <= 0:
				player.burst_left = 0
			else:
				player.burst_left = int(player.burst_left) - 1
				player.burst_t = float(gs.get("burst_gap", 0.06))
				shoot(gs)

## Pull the trigger (held fire calls this every frame): each gun's own
## pattern. Semi and pump fire at their rate; a burst gun fires burst_n
## rounds burst_gap apart then waits; the LMG spins up from rate0 to rate
## over spin_t of held fire; a charge gun's capacitor fills between shots.
func fire() -> bool:
	if vaults.going():
		return false                       # one hand is on the crate
	if pair.out:
		return not rolls.busy() and pair.attack()
	if might.busy():
		return not rolls.busy() and might.attack()
	var may: bool = tricks.pull(stats())
	player.pull_t = t
	if float(player.cool) > 0.0 or float(player.reload) > 0.0 or int(player.get("burst_left", 0)) > 0 or not may:
		return false
	var gs := stats()
	if int(player.ammo) <= 0:
		feel.dry()
		reload()
		return false
	var rate := float(gs.rate)
	match str(gs.get("fire", "semi")):
		"burst":
			player.burst_left = int(gs.get("burst_n", 3)) - 1
			player.burst_t = float(gs.get("burst_gap", 0.06))
		"spin":
			player.spin = minf(1.0, float(player.get("spin", 0.0)) + 1.0 / maxf(1.0, rate) / float(gs.get("spin_t", 1.0)) * 2.0)
			rate = lerpf(float(gs.get("rate0", rate * 0.3)), rate, float(player.spin))
	player.cool = SiteOffer.grip(self, gs) / tricks.rate(gs, rate)
	shoot(gs)
	return true

## How far a shot may stray from your aim now, radians either way: wide at the
## hip (hipfire), tight down the sights, wider the longer you hold the trigger.
func shot_spread(gs: Dictionary) -> float:
	return GunMods.scatter(gs, player, t) * SiteOffer.grip(self, gs, true)

## One round leaves the gun (all its pellets): bullets in the gun's own
## style, a muzzle flash, a spent casing, recoil bloom and a screen kick.
func shoot(gs: Dictionary):
	if int(player.ammo) <= 0:
		return
	tricks.ready(gs)
	player.ammo = int(player.ammo) - 1
	var spread := shot_spread(gs)
	player.bloom = minf(1.8, float(player.get("bloom", 0.0)) + float(gs.get("kick", 0.1)))
	# v0.26 crafted guns: a charge rifle's capacitor fills between shots
	var dmg := float(gs.dmg)
	var charged := 1.0
	if gs.has("charge"):
		var idle: float = t - float(player.get("last_shot", -99.0))
		charged = clampf(idle / float(gs.charge), 0.0, 1.0)
		dmg *= 1.0 + float(gs.get("charge_k", 1.0)) * charged
	player.last_shot = t
	if rolls.busy():
		rolls.face = aim.angle()      # round at once: the shot leaves your gun, not your back
	# up against a wall or a crate the muzzle is inside it: fire from the body
	var reach := 22.0 if str(gs.get("hold", "rifle")) == "rifle" else 14.0
	var muzzle: Vector2 = player.p + aim * reach
	if walled(player.p, muzzle, height_at(player.p)):
		muzzle = player.p
	var shot := str(gs.get("shot", "tracer"))
	var gk := str(g.personal.gun().get("key", ""))
	var speed := float(gs.get("speed", BULLET_SPEED))
	var col := Color(gs.get("col", "#ffd27a"))
	for k in range(int(gs.pellets)):
		var a := aim.angle() + rng.randf_range(-spread, spread)
		var sp := speed * (rng.randf_range(0.86, 1.08) if shot == "pellet" else 1.0)
		var life := float(gs.range) / sp * (rng.randf_range(0.7, 1.0) if shot == "pellet" else 1.0)
		var b := {"p": muzzle, "o": muzzle, "v": Vector2.from_angle(a) * sp, "dmg": dmg, "player": true,
			"life": life, "life0": life, "col": col, "shot": shot, "gun": gk}
		g.highs.arm(b)
		if shot == "grenade" or gs.get("nade", false):
			# lobbed: it lands at the cursor (or its range) and bursts there
			var to: Vector2 = mouse_room() if bot == null and not g.smoke and g.controls.device != "pad" and not g.touch else player.p + aim * float(gs.range)
			var dist := clampf(muzzle.distance_to(to), 60.0, float(gs.range))
			b.life = dist / sp
			b.life0 = b.life
			b.nade = true
			b.blast = float(gs.get("blast", 60.0))
		for f in ["bounce", "pierce", "leech", "knock"]:
			if gs.has(f):
				b[f] = gs[f]
		if gs.has("burst"):
			b.burst = float(gs.burst)
			b.frags = int(gs.get("frags", 6))
		tricks.arm(b, gs)
		bullets.append(b)
	tricks.after(gs)
	g.highs.fired(self)
	var big := 0.8 + charged * 0.4 if gs.has("charge") else 1.0
	flashes.append({"far": GunMods.reach(g.personal.gun()), "p": muzzle, "a": aim.angle(), "t": GunFx.blast_time(gk), "t0": GunFx.blast_time(gk), "size": float(gs.get("flash", 6.0)) * big, "col": col, "shot": shot, "gun": gk, "k": big, "who": player.p})
	gfx.fired(gk, big)
	var cs := str(gs.get("casing", ""))
	if cs != "" and casings.size() < 60:
		var side := Vector2.from_angle(aim.angle() - PI * 0.5)
		casings.append({"p": player.p + aim * 6.0 + side * 3.0, "v": side * rng.randf_range(50.0, 85.0) - aim * rng.randf_range(5.0, 25.0),
			"z": GUN_H - 2.0, "vz": rng.randf_range(40.0, 70.0), "t": 1.4, "col": Color("#d9a84a") if cs == "brass" else Color("#c8302a"), "spin": rng.randf() * TAU, "big": cs == "shell"})
	shake = maxf(shake, float(gs.get("shake", 0.05)) * 0.7)
	feel.shot(gs, aim)
	g.audio.play(str(gs.get("sfx", "pulse")) if g.audio.streams.has(str(gs.get("sfx", ""))) else "pulse", Vector2.ZERO, -6.0)
	if str(gs.get("fire", "")) == "pump":
		player.pump_t = t + 0.35        # racking the slide half a beat after the shot
	alert_near(player.p, hear_r() * tricks.noise(gs))
	if int(player.ammo) <= 0:
		reload()

# ------------------------------------------------------------- grenades, melee

func grenades() -> int:
	return g.boosts.nades(g.boosts.nade())

## Throw one of your grenades (the kind you picked, boosts.gd) at the cursor (ahead of you on a pad).
func grenade() -> bool:
	if grenades() <= 0 or dead or rolls.busy():
		if grenades() <= 0 and t - float(player.get("nade_warn", -9.0)) > 2.0:
			player.nade_warn = t
			g.notify("The Bloom pack is growing a new flower: %d seconds" % ceili(g.boosts.grow) if g.boosts.nade() == "bloom" else g.controls.fill("No %ss: field supplies shops sell them, and {nade_next} changes grenade" % g.boosts.nade_name(g.boosts.nade()).to_lower()), Color("#ffb347"))
		return false
	var to: Vector2 = player.p + aim * 180.0
	if bot != null:
		to = bot.nade_to
	elif not g.smoke and g.controls.device != "pad" and not g.touch:
		to = mouse_room()
	var kind: String = g.boosts.nade()
	g.boosts.spend_nade(kind)
	throw_nade(player.p, to, true, kind)
	acts.thrown(to)
	return true

## An empty can, thrown to draw them off (wits.gd): the touch LURE button, or
## picked like a grenade.
func throw_can() -> bool:
	if dead or rolls.busy() or lug.on() or t - float(player.get("can_t", -9.0)) < 1.0:
		return false
	player.can_t = t
	var to: Vector2 = player.p + aim * 200.0
	throw_nade(player.p, to, true, "can")
	acts.thrown(to)
	return true

## Pick the next kind of grenade you carry.
func nade_next() -> bool:
	var was: String = g.boosts.nade()
	var k: String = g.boosts.nade_next()
	if k == was:
		return false
	g.notify("%s ready (%d)" % [g.boosts.nade_name(k), g.boosts.nades(k)], Color("#8fe07a"))
	g.audio.play("equip", Vector2.ZERO, -10.0)
	return true

## Take a stim (boosts.gd). One works at a time.
func stim() -> bool:
	if dead:
		return false
	if not g.boosts.use_stim(self):
		if t - float(player.get("stim_warn", -9.0)) > 2.0:
			player.stim_warn = t
			g.notify("%s is still working" % str(g.boosts.ITEMS[g.boosts.on].name) if g.boosts.active() else "You're still coming down: nothing else will take" if g.boosts.crashing() else "No stims: buy them at a stim shop, or pocket a dose of what you smuggle", Color("#ffb347"))
		return false
	if g.boosts.on in g.boosts.DRUGS:
		g.highs.felt(self)
		return true
	var it: Dictionary = g.boosts.ITEMS[g.boosts.on]
	g.notify("%s: %s" % [str(it.name), g.boosts.text(g.boosts.on)], Color(str(it.col)))
	acts.healed()
	g.audio.play("collect", Vector2.ZERO)
	return true

## Snap a shield cell on: your helmet's shield is full again.
func shield_cell() -> bool:
	if dead or g.boosts.count("cell") <= 0:
		return false
	var full: float = g.personal.max_shield()
	if full <= 0.0 or float(player.shield) >= full:
		if t - float(player.get("cell_warn", -9.0)) > 2.0:
			player.cell_warn = t
			g.notify("Your helmet has no shield to fill" if full <= 0.0 else "Your shield is already full", Color("#ffb347"))
		return false
	g.boosts.add("cell", -1)
	player.shield = full
	pulses.append({"p": player.p, "t": 0.0, "r": 24.0, "kind": "cell"})
	g.audio.play("collect", Vector2.ZERO)
	return true

## A grenade from `from` towards `to`: it lands short of any wall and goes
## off after NADE.fuse.
func throw_nade(from: Vector2, to: Vector2, by_player: bool, kind := "frag"):
	var d := to - from
	if d.length() > NADE.range:
		d = d.normalized() * float(NADE.range)
	var land := from
	var n := int(d.length() / 6.0) + 1
	for i in range(1, n + 1):
		var q := from + d * (float(i) / n)
		if not los(land, q) or not los(from, q):
			break
		land = q
	nades.append({"p0": from, "p1": land, "p": from, "t": 0.0, "fly": float(NADE.fly) * clampf(d.length() / 200.0, 0.4, 1.0),
		"fuse": float(NADE.fly) * clampf(d.length() / 200.0, 0.4, 1.0) if kind == "can" else float(NADE.fuse) + (0.0 if by_player else 0.5), "player": by_player, "kind": kind})
	g.audio.play("clamp", Vector2.ZERO, -4.0)

func step_nades(dt: float):
	for nd in nades:
		nd.t = float(nd.t) + dt
		nd.p = (nd.p0 as Vector2).lerp(nd.p1, minf(1.0, float(nd.t) / float(nd.fly)))
		if float(nd.t) >= float(nd.fuse):
			match str(nd.kind):
				"shock":
					shock(nd.p1)
				"smoke":
					smokes.append({"p": nd.p1, "t": 0.0, "a": rng.randf() * TAU})
					g.audio.play("gun_thump", Vector2.ZERO, -8.0)
				_:
					if Throwables.knows(str(nd.kind)):
						thrown.burst(nd)
					else:
						explode(nd.p1, bool(nd.player))
			nd.t = -1.0
	nades = nades.filter(func(nd): return float(nd.t) >= 0.0)
	thrown.step(dt)
	for s in smokes:
		s.t = float(s.t) + dt
	smokes = smokes.filter(func(s): return float(s.t) < Boosts.SMOKE_T)
	for q in pulses:
		q.t = float(q.t) + dt
	pulses = pulses.filter(func(q): return float(q.t) < PULSE_T)
	for b in blasts:
		if not b.has("boom"):
			b.boom = true
			booms.append({"p": b.p, "r": float(b.r), "t": 0.0, "a": rng.randf() * TAU, "gun": b.get("gun", "")})
		b.t = float(b.t) - dt
	for b in booms:
		b.t = float(b.t) + dt
	booms = booms.filter(func(b): return float(b.t) < BOOM_T)
	blasts = blasts.filter(func(b): return float(b.t) > 0.0)
	shake = maxf(0.0, shake - dt * 2.5)
	melee_cd = maxf(0.0, melee_cd - dt)

## Height of a grenade above the floor (it arcs, then rests).
func nade_z(nd: Dictionary) -> float:
	var k := clampf(float(nd.t) / float(nd.fly), 0.0, 1.0)
	return sin(k * PI) * 26.0 + 2.0

## A shock grenade: everyone hostile in sight of it is stunned, turrets too.
func shock(p: Vector2):
	pulses.append({"p": p, "t": 0.0, "r": Boosts.SHOCK_R, "kind": "shock"})
	g.audio.play("pulse", Vector2.ZERO, 0.0)
	for e in enemies:
		if e.dead or e.get("surrendered", false) or e.p.distance_to(p) > Boosts.SHOCK_R or not los(p, e.p):
			continue
		e.shocked = Boosts.STUN_BOSS if e.boss else Boosts.STUN
		e.shield_down = maxf(float(e.get("shield_down", 0.0)), float(e.shocked))
		if e.state == "patrol":
			e.state = "fight"
	alert_near(p, hear_r())

## Is the line from a to b lost in smoke? Up close they still see you.
func smoked(a: Vector2, b: Vector2) -> bool:
	if smokes.is_empty() or a.distance_to(b) < Boosts.SMOKE_NEAR:
		return false
	for s in smokes:
		if float(s.t) > 0.3 and (Geometry2D.get_closest_point_to_segment(s.p, a, b) as Vector2).distance_to(s.p) < Boosts.SMOKE_R * 0.9:
			return true
	return false

func explode(p: Vector2, by_player: bool, r: float = NADE.r, dmg: float = NADE.dmg, gun := ""):
	blasts.append({"p": p, "t": 0.45, "r": r, "gun": gun})
	doorways.blast(p, r)
	for k in range(10):
		sparks.append({"p": p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, r * 0.7), "t": rng.randf_range(0.3, 0.6), "col": Color(1.0, rng.randf_range(0.4, 0.8), 0.2)})
	g.audio.play("explode", Vector2.ZERO, -3.0)
	glass.blast(p, r)
	if player.p.distance_to(p) < 260.0:
		shake = maxf(shake, 1.0 - player.p.distance_to(p) / 300.0)
	for e in enemies:
		if e.dead:
			continue
		var dd: float = maxf(0.0, e.p.distance_to(p) - maxf(0.0, HitShape.girth(e, p) - HitShape.BODY))
		if dd < r and los(p, e.p):
			e.stagger = STAGGER
			e.shield_down = SHIELD_DOWN
			if e.state == "patrol":
				e.state = "fight"
			hurt_enemy(e, dmg * (1.0 - 0.6 * dd / r) * (1.0 if by_player else 0.5), p, true, by_player)
	wild_blast(p, r, dmg)
	if by_player:
		SiteRun.blast(self, p, r)
		duel.burst(p, r, dmg)
	var pd: float = player.p.distance_to(p)
	if pd < r and los(p, player.p):
		hurt_player(dmg * (1.0 - 0.6 * pd / r) * (NADE_SELF if by_player else 0.6) * (1.0 - g.personal.perk("blast")), p, true)
	for a in allies:
		if not a.down and a.p.distance_to(p) < r and los(p, a.p):
			hurt_ally(a, dmg * 0.3, p)
	alert_near(p, hear_r() * 1.3)

## Animals: a planet's (planets/wildlife.gd) or a den's (site_beasts.gd), both
## fought through planets/hunting.gd. A shot of yours crossing one, a round
## that should burst on one, a strike, a blast.
func wild_shot(b: Dictionary, q: Vector2):
	if _hunted() and float(b.life) > 0.0:
		fauna.hunt.shot(b, q)

func wild_hit(p: Vector2, q: Vector2) -> bool:
	return _hunted() and not fauna.hunt.on_line(p, q).is_empty()

## The same for a round, or a claw, of the site's own people.
func wild_foe(b: Dictionary, q: Vector2) -> bool:
	return _hunted() and fauna.hunt.grazed(b, q)

func wild_bite(a: Dictionary, dmg: float, from: Vector2):
	fauna.hunt.hurt(a, dmg, from, false)

func wild_melee(r := float(MELEE.r), arc := float(MELEE.arc), dmg := float(MELEE.dmg) * float(g.personal.dmg_mult())) -> bool:
	return _hunted() and fauna.hunt.swing(r, arc, dmg)

func wild_blast(p: Vector2, r: float, dmg: float):
	if _hunted():
		fauna.hunt.blast(p, r, dmg)

func _hunted() -> bool:
	return fauna != null and fauna.hunt != null

## How far you and they can see (1 = as usual).
func see_mult() -> float:
	return float(dark.get("sight", 1.0))

## A beast's step: the ground's own rules on a planet (surface.gd). In here the
## big ones squeeze through wherever a person can.
func _move(p: Vector2, step: Vector2, r: float) -> Vector2:
	return move(p, step, minf(r, 6.0))

## A quick strike in front of you; in a whole set that has one, its blade and
## shield come out instead, or the set does what it can (powers.gd).
func melee() -> bool:
	if doorways.kick():
		return false
	if melee_cd <= 0.0 and not dead and not rolls.busy() and lug.grab():
		melee_cd = float(MELEE.cd)
		return true
	if pair.toggle() or might.press():
		return false
	if melee_cd > 0.0 or dead or rolls.busy():
		return false
	melee_cd = float(MELEE.cd)
	g.audio.play("clamp", Vector2.ZERO, -2.0)
	var hit := false
	for e in enemies:
		if e.dead:
			continue
		var d: Vector2 = e.p - player.p
		if d.length() > float(MELEE.r) + 8.0 + HitShape.girth(e, player.p) - HitShape.BODY or absf(angle_difference(aim.angle(), d.angle())) > float(MELEE.arc):
			continue
		hit = true
		# a takedown: an enemy that hasn't seen you, struck from behind
		var unaware: bool = e.state == "patrol" and absf(angle_difference(float(e.face), d.angle())) < PI * 0.5 or life != null and life.helpless(e)
		var dmg: float = float(MELEE.dmg) * g.personal.dmg_mult()
		if unaware and not e.boss:
			dmg = float(e.hp) + 1.0
			g.notify("Takedown", Color("#8fe07a"))
		e.stagger = STAGGER
		e.shield_down = SHIELD_DOWN
		e.p = move(e.p, d.normalized() * float(MELEE.push), 6.0) if not flies(e) else fly(e.p, d.normalized() * float(MELEE.push))
		hurt_enemy(e, dmg, player.p, true)
		sparks.append({"p": e.p, "t": 0.25, "col": Color(1.0, 0.9, 0.6)})
	hit = wild_melee() or hit
	acts.struck(aim.angle(), hit)
	if hit:
		shake = maxf(shake, 0.35)
		g.audio.play("break", Vector2.ZERO, -4.0)
	return hit

func shake_offset() -> Vector2:
	if shake <= 0.0:
		return feel.offset() + rolls.motion.jolt(g)
	return feel.offset() + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 7.0 * shake * shake

func alert_near(p: Vector2, r: float, room := -1):
	if room < 0:
		wits.gave_away(p)
	for e in enemies:
		if not e.dead and e.state == "patrol" and (e.p.distance_to(p) < r or (room >= 0 and int(e.room) == room and not plan.is_empty())):
			e.state = "fight"

## air: drone fire and blasts, which cover doesn't stop.
func hurt_player(dmg: float, from: Vector2, air := false):
	if dead or duel.calm():
		return
	if rolls.going():
		rolls.missed(dmg, from)
		return
	if g.get("devmode") != null and g.devmode.god():
		return                     # developer mode god mode
	dmg = might.guard(pair.guard(dmg, from, air), from, air)
	if dmg <= 0.0:
		return
	dmg *= (1.0 if air else cover_mult(player.p, from)) * (1.0 - g.personal.damage_cut()) * (1.0 if air else tricks.guard(from))
	if float(player.hp) < g.personal.max_hp() / 3.0:
		dmg *= 1.0 - g.personal.perk("last")
	player.since_hit = 0.0
	var sh: float = minf(float(player.shield), dmg)
	if sh > 0.0:
		acts.ward(player.p, (from - player.p).angle())
	player.shield = float(player.shield) - sh
	player.hp = float(player.hp) - (dmg - sh)
	if not g.highs.numb():
		hurt_flash = 1.0 if sh < dmg else maxf(hurt_flash, 0.25)
		feel.hurt(from, dmg, sh >= dmg)
	if float(player.hp) <= 0.0:
		die()

func die():
	if dead or might.fall() or duel.fall():
		return
	dead = true
	player.hp = 0.0
	close_loot()
	var at := str(mission.get("site", ""))
	var bx: Dictionary = g.loadout.make_box(body_key(), at, int(mission.get("wi", -1)), player.p)
	var lost: Array = bx.items               # what you had on you waits here a while (careers/losses.gd)
	if g.get("roles") != null:
		g.roles.squad_back(allies, true)
		g.roles.set_injury(0.0)
	if ship_mode:
		finish_ship(true)
	var where: String = g.ground.on_death()
	g.losses.tell("You died", "At %s." % at if at != "" else "", lost, [], [], bx if body_key() != "" else {})
	g.audio.play("explode", Vector2.ZERO)
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "PRISON" if where == "prison" else "MED BAY", "exit_sub": str(g.law.house().name) if where == "prison" else "You died"})

# ------------------------------------------------------------- enemies

## How far a guard can spot you (further on open ground, src/planets/surface.gd).
## How far gunfire carries (v0.56: further on the bigger planned sites, so
## the next room over comes to see what the noise is).
func hear_r() -> float:
	return HEAR_R * (1.35 if not plan.is_empty() else 1.0)

func see_r() -> float:
	return SEE_R * g.bonds.deeds.unseen() * float(dark.get("sight", 1.0))     # your suit light off in the dark (site_dark.gd)

## Does everyone here take you for somebody who may be here? (after_hours.gd)
func passes() -> bool:
	return false

func sees(e: Dictionary) -> bool:
	return not tricks.hidden() and not might.under() and e.p.distance_to(player.p) < see_r() and los(e.p, player.p) and not smoked(e.p, player.p) and (life == null or life.looks(e, player.p))

## Who a guard goes for: the closest of you and your standing crew that it
## can see ({} = nobody in sight). {"p", "ally" (the crew dict, or null)}.
func target_of(e: Dictionary) -> Dictionary:
	return _beast_first(e, _target_of(e))

## The site's people turn on a beast that has come among them.
func _beast_first(e: Dictionary, best: Dictionary) -> Dictionary:
	if not _hunted() or str(e.state) != "fight" or bool(e.get("turned", false)):
		return best
	var bd: float = minf(230.0, e.p.distance_to(best.p) if not best.is_empty() else INF)
	for a in fauna.beasts:
		if a.get("temper", "") == "hunter" and a.st != "calm" and not a.st == "leave" and not fauna.hunt.Beasts.safe(a) and e.p.distance_to(a.p) < bd and los(e.p, a.p):
			bd = e.p.distance_to(a.p)
			best = {"p": a.p, "ally": null, "beast": a}
	return best

func _target_of(e: Dictionary) -> Dictionary:
	var best := {}
	var bd := see_r()
	var turned := bool(e.get("turned", false))      # a husk who won't fight you (site_run.gd)
	if not turned and not thrown.decoys.is_empty():
		var dc = thrown.lure(e)
		if dc != null:
			return {"p": dc.p, "ally": dc}
	if not turned and sees(e):
		best = {"p": player.p, "ally": null}
		bd = e.p.distance_to(player.p)
	for a in allies:
		if a.down or turned:
			continue
		var d: float = e.p.distance_to(a.p)
		if d < bd and los(e.p, a.p) and not smoked(e.p, a.p):
			bd = d
			best = {"p": a.p, "ally": a}
	if not vip.is_empty() and not vip.dead:
		var dv: float = e.p.distance_to(vip.p)
		if dv < bd and los(e.p, vip.p) and not smoked(e.p, vip.p):
			best = {"p": vip.p, "ally": null, "vip": true}
			bd = dv
	# a rival crew (site_twist.gd) and the site's holders fight each other too
	if not twist.get("rivals", []).is_empty():
		var rv := bool(e.get("rival", false))
		for o in (enemies if rv else twist.rivals):
			if o.dead or o.get("surrendered", false) or bool(o.get("rival", false)) == rv:
				continue
			var d2: float = e.p.distance_to(o.p)
			if d2 < bd and los(e.p, o.p):
				bd = d2
				best = {"p": o.p, "ally": null, "foe": o}
	return best

## Where one of them heads with nobody in sight: after you, unless the place
## has something they want more (planets/field_jobs.gd).
func quarry(e: Dictionary) -> Vector2:
	return wits.mark(e)

func step_enemy(e: Dictionary, dt: float):
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	if duel.owns(e):
		duel.act(dt)
		return
	if e.has("leader") and g.leaders.act(self, e, dt):
		return
	if life != null and life.first(e, dt):
		return
	brood.kind(e)                              # settles which husks are soldiers
	robots.kind(e)
	wreckers.kind(e)
	company.kind(e)
	if tricks.frozen(e):
		return                                 # frozen solid (gun_tricks.gd counts it down)
	if float(e.get("shocked", 0.0)) > 0.0:
		e.shocked = float(e.shocked) - dt      # a shock grenade: stunned, turrets too
		e.snipe = 0.0
		e.moving = false
		e.shield_down = maxf(0.0, float(e.get("shield_down", 0.0)) - dt)
		return
	if not e.get("surrendered", false) and thrown.blinded(e, dt):
		return                                 # a flash charge
	if str(e.get("role", "")) == "turret":
		if e.get("emplace", false):
			SiteBunker.turret(self, e, dt)  # a bunker's gun nest
		else:
			SitePower.turret(self, e, dt)   # a deserted station's sentry
		return
	if SiteOffer.pact(self, e, dt):
		return          # you let them go (site_offer.gd)
	if e.get("surrendered", false):
		e.moving = false
		return
	if SiteFinale.boss(self, e, dt):
		return          # the target of a story's finale, waiting for you (site_finale.gd)
	if SiteBreach.hold(self, e, dt):
		return          # behind a sealed pressure door, or falling back (site_breach.gd)
	e.cool = float(e.cool) - dt
	e.shield_down = maxf(0.0, float(e.get("shield_down", 0.0)) - dt)
	var melee: bool = float(e.get("rate", foe.rate)) <= 0.0
	e.moving = false
	if dead:
		return
	if float(e.get("stagger", 0.0)) > 0.0:
		# knocked about by a blast or a strike: no moving, no shooting
		e.stagger = float(e.stagger) - dt
		e.snipe = 0.0
		return
	if e.state == "ambush" and SiteDark.lurk(self, e):
		return          # waiting in a side tunnel (site_dark.gd)
	if SiteStealth.run(self, e, dt):
		return          # running for an alarm panel (site_stealth.gd)
	if SiteRun.sleeps(self, e):
		return          # a boss you caught asleep (site_run.gd)
	var tg := target_of(e)
	if SiteRun.tame(self, e, tg, dt):
		return          # a husk on your side now, with nobody to fight
	var sp: float = float(e.get("speed", foe.speed))
	var role := str(e.get("role", ""))
	if e.state == "patrol":
		if alarm or t > GRACE and wits.sure(e, tg, dt):
			e.state = "fight"
			e.cool = maxf(float(e.cool), rng.randf_range(float(td().react[0]), float(td().react[1])))
			g.audio.play("alert", Vector2.ZERO, -8.0)
			alert_near(e.p, 220.0, int(e.room))     # v0.56: the whole room wakes with them
		elif wits.act(e, sp, dt) or life != null and life.idle(e, sp, dt):
			return
		else:
			e.wait = float(e.wait) - dt
			if float(e.wait) <= 0.0:
				var r: Rect2i = rooms[int(e.room)]
				e.to = Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T)
				e.wait = rng.randf_range(2.0, 5.0)
			walk_to(e, e.to, sp * 0.5, dt)
			return
	if (e.get("vip", false) or e.get("runner", false)) and pod_p != Vector2.INF:
		flee(e, dt)
		return
	if wits.fighting(e, tg):
		return
	var tp: Vector2 = tg.p if not tg.is_empty() else quarry(e)
	var d: Vector2 = tp - e.p
	var see := not tg.is_empty()
	if brood.act(e, tg, sp, dt) or robots.act(e, tg, sp, dt) or wreckers.act(e, tg, sp, dt) or company.act(e, tg, sp, dt):
		return
	if melee:
		# husks close the last stretch in a lunge: roll aside or strike first
		e.lunge = float(e.get("lunge", 0.0)) - dt
		if see and float(e.lunge) <= -LUNGE.cd and d.length() < LUNGE.r and d.length() > 30.0:
			e.lunge = LUNGE.t
		if float(e.lunge) > 0.0:
			sp *= float(LUNGE.k)
		var go := tp
		if see and d.length() > 90.0:
			go = tp - d.normalized().rotated(0.55 * float(int(e.get("n", 0)) % 3 - 1)) * 60.0      # a pack comes at you from more than one side
			if not los(e.p, go) or blocked(go, 6.0):
				go = tp
		chase(e, go, sp, dt, see)      # out of sight, wave hunters walk the corridors to you
		if role == "heavy" and see:
			e.face = turn_slow(float(e.face), d.angle(), dt)
		if d.length() < float(e.get("range", foe.range)) + 6.0 and float(e.cool) <= 0.0:
			e.cool = 0.8
			if tg.has("foe"):
				hurt_enemy(tg.foe, float(e.dmg), e.p, false, false)
			elif tg.has("beast"):
				wild_bite(tg.beast, float(e.dmg), e.p)
			elif not tg.is_empty() and tg.get("vip", false):
				hurt_vip(float(e.dmg), e.p)
			elif not tg.is_empty() and tg.ally != null:
				hurt_ally(tg.ally, float(e.dmg), e.p)
			else:
				hurt_player(float(e.dmg), e.p)
		return
	match role:
		"drone":
			step_drone(e, tg, dt)
			return
		"sniper":
			step_sniper(e, tg, dt)
			return
	tactics.act(e, tg, sp, dt)

## A heavy behind its shield swings round slowly.
func turn_slow(face: float, to: float, dt: float) -> float:
	var dd := angle_difference(face, to)
	return face + clampf(dd, -HEAVY_TURN * dt, HEAVY_TURN * dt)

## Drones circle you over the cover and pepper you.
func step_drone(e: Dictionary, tg: Dictionary, dt: float):
	var tp: Vector2 = tg.p if not tg.is_empty() else player.p
	var d: Vector2 = tp - e.p
	var side := 1.0 if int(hash(e.room)) % 2 == 0 else -1.0
	var want: Vector2 = tp - d.normalized().rotated(0.7 * side) * DRONE_ORBIT
	if tg.is_empty() and d.length() > 60.0 and not los(e.p, tp):
		var pth := path_to(e.p, tp)
		want = pth[0] if not pth.is_empty() else tp
	var v: Vector2 = e.get("v", Vector2.ZERO)
	var w: Vector2 = want - e.p
	v = v.move_toward(w.normalized() * float(e.speed) * clampf(w.length() / 30.0, 0.2, 1.0), 360.0 * dt)
	e.v = v
	var np := fly(e.p, v * dt)
	e.moving = np.distance_to(e.p) > 0.01
	e.p = np
	e.face = turn(float(e.face), d.angle(), dt)
	if not tg.is_empty() and float(e.cool) <= 0.0 and d.length() < float(e.range):
		e.cool = 1.0 / float(e.rate) * rng.randf_range(0.7, 1.3)
		var a := d.angle() + rng.randf_range(-float(td().spread) * 1.3, float(td().spread) * 1.3)
		bullets.append({"p": e.p + Vector2.from_angle(a) * 8.0, "v": Vector2.from_angle(a) * BULLET_SPEED * 0.7, "dmg": float(e.dmg), "player": false,
			"air": true, "life": float(e.range) / (BULLET_SPEED * 0.7), "col": Color("#ff8a3a")})
		feel.other_shot(e, a, "", Color("#ff8a3a"))

## Flying: only walls stop a drone (it goes over crates and cover).
func fly(p: Vector2, step: Vector2) -> Vector2:
	if floor_at(p + Vector2(step.x, 0) + Vector2(signf(step.x) * 6.0, 0)):
		p.x += step.x
	if floor_at(p + Vector2(0, step.y) + Vector2(0, signf(step.y) * 4.0)):
		p.y += step.y
	return p

## Snipers keep their distance, paint you with a laser, then fire one
## heavy round. Breaking line of sight cancels the shot.
func step_sniper(e: Dictionary, tg: Dictionary, dt: float):
	var tp: Vector2 = tg.p if not tg.is_empty() else quarry(e)
	var d: Vector2 = tp - e.p
	var sp: float = float(e.speed)
	if tg.is_empty():
		e.snipe = 0.0
		# go looking, but carefully
		if e.to.distance_to(e.p) < 6.0:
			e.to = cover_spot(e) if rng.randf() < 0.5 else quarry(e)
		chase(e, e.to, sp * 0.7, dt, false)
		return
	e.face = turn(float(e.face), d.angle(), dt, 6.0)
	if float(e.snipe) > 0.0:
		e.snipe = float(e.snipe) - dt
		e.aim_at = (e.aim_at as Vector2).lerp(tp, minf(1.0, dt * 2.2))
		if float(e.snipe) <= 0.0:
			e.snipe = 0.0
			e.cool = 1.0 / float(e.rate)
			var a: float = ((e.aim_at as Vector2) - e.p).angle()
			bullets.append({"p": e.p + Vector2.from_angle(a) * 12.0, "v": Vector2.from_angle(a) * BULLET_SPEED * 1.5, "dmg": float(e.dmg), "player": false,
				"life": float(e.range) / (BULLET_SPEED * 1.5), "col": Color("#ff2a5a"), "snipe": true})
			feel.other_shot(e, a, "dmr", Color("#ff2a5a"))
		return
	if d.length() < 220.0:
		# too close: back off to a spot further away
		var away: Vector2 = clear_spot(e.p - d.normalized() * 90.0)
		walk_to(e, away, sp, dt)
	elif float(e.cool) <= 0.0 and d.length() < float(e.range):
		e.snipe = SNIPE_AIM
		e.aim_at = tp + Vector2.from_angle(rng.randf() * TAU) * 30.0

## Guards and Clan outcasts flush you out of cover with a grenade now and then.
func maybe_foe_nade(e: Dictionary, tp: Vector2):
	var f := str(mission.foe)
	var tier := tier_n()
	if t - foe_nade_t < FOE_NADE_GAP or not (td().nades as Array).has(f) or e.boss:
		return
	var dist: float = e.p.distance_to(tp)
	if dist < 110.0 or dist > 260.0 or cover_mult(player.p, e.p) >= 1.0 or rng.randf() > 0.25:
		return
	foe_nade_t = t
	tactics.shout(e, "nade")
	throw_nade(e.p, tp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 26.0), false)

# ------------------------------------------------------------ your side

func hurt_ally(a: Dictionary, dmg: float, from: Vector2):
	if a.has("decoy"):
		thrown.hurt_decoy(a, dmg)
		return
	if a.down:
		return
	a.hp = float(a.hp) - dmg * cover_mult(a.p, from)
	if float(a.hp) <= 0.0:
		a.hp = 0.0
		a.down = true
		a.moving = false
		sparks.append({"p": a.p, "t": 0.6, "col": Color(1.0, 0.3, 0.3)})
		g.notify("%s is down: get to them and press %s to revive" % [str(a.name), g.controls.prompt("interact")], Color("#ff8a4a"))

func revive(a: Dictionary):
	a.down = false
	a.hp = float(a.max_hp) * REVIVE_HP
	sparks.append({"p": a.p, "t": 0.5, "col": Color(0.4, 1.0, 0.5)})
	if g.get("roles") != null:
		g.roles.st().revives = int(g.roles.st().revives) + 1
	g.notify("%s is back on their feet" % str(a.name), Color("#8fe07a"))

func downed() -> int:
	return allies.filter(func(a): return a.down).size()

## The closest living guard a crew member at p can see and reach.
func ally_target(p: Vector2) -> Dictionary:
	var best := {}
	var bd := ALLY_RANGE
	for e in enemies:
		if e.dead or e.get("surrendered", false):
			continue
		var d: float = e.p.distance_to(p) * (0.3 if float(e.get("marked", 0.0)) > 0.0 else 1.0)      # one you marked goes first
		if d < bd and los(p, e.p):
			bd = d
			best = e
	return best

## Cover near you, on the side away from the threat.
func ally_cover(a: Dictionary, from: Vector2) -> Vector2:
	var best: Vector2 = a.p
	var bd := 200.0
	for c in covers:
		var cc: Vector2 = c.get_center()
		var dd: float = cc.distance_to(a.p) + cc.distance_to(player.p) * 0.5
		if dd < bd:
			var away: Vector2 = (cc - from).normalized()
			var spot: Vector2 = cc + away * (maxf(c.size.x, c.size.y) * 0.5 + 12.0)
			if not blocked(spot, 6.0) and spot.distance_to(player.p) < 220.0:
				bd = dd
				best = spot
	return best

## Crew follow you in a loose fan, take cover and shoot what they see.
func step_allies(dt: float):
	for a in allies:
		if a.down:
			continue
		a.cool = float(a.cool) - dt
		a.moving = false
		var e := ally_target(a.p)
		var to: Vector2 = a.to
		if not e.is_empty():
			a.face = (e.p - a.p).angle()
			if cover_mult(a.p, e.p) >= 1.0 and a.to.distance_to(a.p) < 6.0:
				a.to = ally_cover(a, e.p)
			to = a.to
			if float(a.cool) <= 0.0:
				a.cool = 1.0 / ALLY_RATE * rng.randf_range(0.8, 1.3)
				var ang: float = (e.p - a.p).angle() + rng.randf_range(-0.1, 0.1)
				bullets.append({"p": a.p + Vector2.from_angle(ang) * 12.0, "v": Vector2.from_angle(ang) * BULLET_SPEED, "dmg": ALLY_DMG * float(a.get("hit", 1.0)), "player": true,
					"from": a.p, "life": ALLY_RANGE / BULLET_SPEED, "col": Color("#8fd8ff")})
				feel.other_shot(a, ang, str(a.get("gun", "rifle")), Color("#8fd8ff"))
				a["aim_t"] = t
				if e.state == "patrol":
					e.state = "fight"
		else:
			var side := (float(int(a.slot) % 2) * 2.0 - 1.0) * (0.5 + 0.35 * float(int(a.slot) / 2))
			to = player.p + Vector2.from_angle(float(player.face) + PI + side) * (ALLY_FOLLOW + 14.0 * float(int(a.slot) / 2))
			a.to = to
			if a.get("join", false) and not los(a.p, player.p):
				follow(a, player.p, ALLY_FOLLOW, dt)       # coming in from the airlock (site_offer.gd)
				continue
		var d: Vector2 = to - a.p
		if d.length() > 6.0 and (not e.is_empty() or a.p.distance_to(player.p) > ALLY_FOLLOW * 0.7):
			var av: Vector2 = a.get("v", Vector2.ZERO)
			av = av.move_toward(d.normalized() * ALLY_SPEED * clampf(d.length() / 20.0, 0.35, 1.0), 500.0 * dt)
			a["v"] = av
			var np := move(a.p, av * dt, 6.0)
			a.walk = float(a.walk) + np.distance_to(a.p)
			a.moving = np.distance_to(a.p) > 0.01
			if e.is_empty():
				a.face = turn(float(a.face), av.angle(), dt)
			a.p = np
		else:
			a["v"] = (a.get("v", Vector2.ZERO) as Vector2).move_toward(Vector2.ZERO, 500.0 * dt)

## Head for a spot: straight there when it's in sight, else along the
## station's corridors (hunters used to walk into the wall between rooms).
func chase(e: Dictionary, to: Vector2, sp: float, dt: float, see := false):
	if see or e.p.distance_to(to) < 40.0 or los(e.p, to):
		e.erase("path")
		walk_to(e, to, sp, dt)
		return
	walk_path(e, to, sp, dt)

## Walk the nav grid's way there.
func walk_path(e: Dictionary, to: Vector2, sp: float, dt: float):
	var pth: Array = e.get("path", [])
	e.path_t = float(e.get("path_t", 0.0)) - dt
	if pth.is_empty() or float(e.path_t) <= 0.0 or (pth.back() as Vector2).distance_to(to) > 48.0:
		pth = path_to(e.p, to)
		e.path = pth
		e.path_t = rng.randf_range(0.8, 1.4)
	while pth.size() > 1 and e.p.distance_to(pth[0]) < 10.0:
		pth.remove_at(0)
	walk_to(e, pth[0] if not pth.is_empty() else to, sp, dt)

## Walk like a person: ease into the stride, slow down to stop and
## turn smoothly instead of snapping to face where you're going.
func walk_to(e: Dictionary, to: Vector2, sp: float, dt: float):
	sp *= tricks.pace(e)
	var d: Vector2 = to - e.p
	var v: Vector2 = e.get("v", Vector2.ZERO)
	var dl := d.length()
	var want: Vector2 = Vector2.ZERO if dl < 4.0 else d / dl * sp * clampf(dl / 20.0, 0.35, 1.0)
	v = v.move_toward(want, 420.0 * dt)
	e.v = v
	if v.length() < 2.0:
		return
	var np := move(e.p, v * dt, 6.0)
	# up against something (not just setting off): try another way
	if want != Vector2.ZERO and v.length() > sp * 0.5 and np.distance_to(e.p) < sp * dt * 0.3:
		e.to = e.p + Vector2.from_angle(rng.randf() * TAU) * 40.0
	e.walk = float(e.walk) + np.distance_to(e.p)
	e.face = turn(float(e.face), v.angle(), dt)
	e.p = np
	e.moving = true

## Ease round toward an angle, at most half a turn in a quarter second.
func turn(face: float, to: float, dt: float, rate := 10.0) -> float:
	var dd := angle_difference(face, to)
	return face + clampf(dd * minf(1.0, dt * rate), -12.0 * dt, 12.0 * dt)

## Bodies don't overlap: enemies, your crew and the crewman you came
## to rescue shuffle apart, and you push any of them aside as you walk.
func bump_bodies():
	var bodies: Array = []
	for e in enemies:
		if not e.dead and str(e.get("role", "")) != "turret":
			bodies.append(e)
	for a in allies:
		bodies.append(a)
	if not crew.is_empty():
		bodies.append(crew)
	for h in hostages:
		bodies.append(h)
	if not vip.is_empty() and not vip.dead:
		bodies.append(vip)
	var mind := 12.0
	for i in range(bodies.size()):
		var a: Dictionary = bodies[i]
		for j in range(i + 1, bodies.size()):
			var b: Dictionary = bodies[j]
			var d: Vector2 = (b.p as Vector2) - (a.p as Vector2)
			if absf(d.x) >= mind or absf(d.y) >= mind:
				continue
			var dl := d.length()
			if dl >= mind:
				continue
			var dir: Vector2 = d / dl if dl > 0.01 else Vector2.RIGHT
			var half := dir * (mind - dl) * 0.5
			a.p = move(a.p, -half, 6.0)
			b.p = move(b.p, half, 6.0)
		var pd: Vector2 = (a.p as Vector2) - player.p
		if pd.length() < 13.0:
			a.p = move(a.p, (pd.normalized() if pd.length() > 0.01 else Vector2.DOWN) * (13.0 - pd.length()), 6.0)

## A spot behind the nearest cover, on the side away from you.
func cover_spot(e: Dictionary) -> Vector2:
	var best: Vector2 = e.p
	var bd := 240.0
	for c in covers:
		var cc: Vector2 = c.get_center()
		var dd: float = cc.distance_to(e.p)
		if dd < bd:
			var away: Vector2 = (cc - player.p).normalized()
			var spot: Vector2 = cc + away * (maxf(c.size.x, c.size.y) * 0.5 + 12.0)
			if not blocked(spot, 6.0) and not tactics.taken(e, spot):
				bd = dd
				best = spot
	return best

## Swing round your side.
func flank_spot(e: Dictionary) -> Vector2:
	var d: Vector2 = player.p - e.p
	var side := d.orthogonal().normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var spot: Vector2 = player.p - d.normalized() * 110.0 + side * 120.0
	return spot if not blocked(spot, 6.0) else cover_spot(e)

## True when a heavy's shield is up and facing `from`.
func shielded(e: Dictionary, from: Vector2) -> bool:
	return str(e.get("role", "")) == "heavy" and float(e.get("shield_down", 0.0)) <= 0.0 and float(e.get("stagger", 0.0)) <= 0.0 \
		and absf(angle_difference(float(e.face), (from - e.p).angle())) < SHIELD_ARC

## mine: it was you who hit them (your crosshair answers).
func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if mine and (flies(e) or str(e.get("role", "")) == "turret" or str(e.get("bot", "")) != "" or str(e.get("co", "")) == "hound"):
		dmg *= 1.0 + g.personal.perk("bots")
	dmg = company.hurt(e, wreckers.hurt(e, robots.hurt(e, brood.hurt(e, dmg, from, blast), from, blast), from, blast), from, blast)
	if duel.owns(e):
		dmg = duel.hurt(dmg, from, blast)
		if dmg < 0.0:
			return
		blast = true                           # its own plate decides, not what it stands behind
	elif mine:
		dmg *= rolls.bonus() * tackles.worth(e)
	var full := dmg
	if not blast and shielded(e, from):
		dmg *= SHIELD_PASS
		acts.ward(e.p, (from - e.p).angle())
		sparks.append({"p": e.p + (from - e.p).normalized() * 9.0, "t": 0.18, "col": Color(0.55, 0.85, 1.0)})
	elif not blast and SiteBunker.front(e, from):
		dmg *= SiteBunker.FRONT_PASS      # a gun nest's shield
		sparks.append({"p": e.p + (from - e.p).normalized() * 12.0, "t": 0.15, "col": Color(1.0, 0.85, 0.5)})
	var taken := dmg * (1.0 if blast or flies(e) else cover_mult(e.p, from))
	if life != null and life.hurt(e, taken):
		return
	taken = SiteFinale.hurt(self, e, taken, from, blast)
	if taken < 0.0:
		return
	if SiteOffer.hurt(self, e, taken):
		feel.hit(e, from, taken, false, blast, mine)
		return          # they give up rather than go down (site_offer.gd)
	# v0.48: a beaten captain gives up before going down
	if e.get("captain", false) and not e.get("king", false) and not e.has("named") and not e.get("surrendered", false):
		var left := float(e.hp) - taken
		# (unless they've armed the self-destruct: then it's to the end, site_breach.gd)
		if left <= float(e.max_hp) * 0.3 and not SiteBreach.stand(self, e):
			e.hp = maxf(1.0, left)
			e.hit = 1.0
			feel.hit(e, from, taken, false, blast, mine)
			surrender(e)
			return
	e.hp = float(e.hp) - taken
	e.hit = 1.0
	if e.state == "patrol":
		e.state = "fight"
	feel.hit(e, from, taken, (taken < full * 0.6 or duel.owns(e) and duel.glance) and float(e.hp) > 0.0, blast, mine)
	if float(e.hp) <= 0.0 and not e.dead:
		e.dead = true
		acts.fell(e, from, taken)
		tricks.killed(e, mine)
		if mine:
			might.kill(e)
			g.logbook.felled(e, blast)
		tactics.lost(e)
		brood.lost(e)
		robots.lost(e)
		wreckers.lost(e)
		company.lost(e)
		var duelled: bool = duel.owns(e)
		g.audio.play("break", Vector2.ZERO)
		if e.get("captain", false):
			captain_down(e)
		leave_body(e)
		if duelled:
			duel.over()

## What they carried stays with them for you to search.
## What a fighter with a trade of its own is called ("" for the plain crew).
func special(e: Dictionary) -> String:
	return brood.title(e) + robots.title(e) + wreckers.title(e) + company.title(e)

func leave_body(e: Dictionary):
	# v0.26: bosses can carry a crafting blueprint
	if e.boss and g.get("crafting") != null:
		var bk: String = g.crafting.roll("boss", int(mission.tier) + 1)
		if bk != "":
			loot_log.append(str(g.crafting.bp(bk).name) + " blueprint")
	sparks.append({"p": e.p, "t": 0.6, "col": Color(1.0, 0.6, 0.3)})
	# v0.35: what they carried stays on the body for you to search
	var its: Array = e.kept if e.has("kept") else body_loot(e) if str(e.get("role", "")) != "turret" and not e.get("bare", false) else []
	if not its.is_empty() and not e.has("kept") and g.boosts.buff("luck") > 0.0 and rng.randf() < g.boosts.buff("luck"):
		its = merge(its + body_loot(e))        # a lucky streak (boosts.gd)
	its.append_array(g.bosses.spoils(e, mission))
	if not e.has("kept"):                  # a robot that got up again keeps what you found on it found
		its = CrateLoot.cover(its)         # searched one find at a time, like a crate
	if not its.is_empty():
		drops.append({"p": e.p, "wreck": int(e.get("n", -1)), "items": its, "kind": "body", "cuffed": e.get("cuffed", false), "name": ("%s's %s" % [str(e.name), "gear" if e.get("cuffed", false) else "body"]) if e.boss else special(e) if special(e) != "" else (str(ROLES[e.role].name) if ROLES.has(str(e.get("role", ""))) else str(foe.name).trim_suffix("s"))})

## Turn a round back off the wall it is about to hit.
func ricochet(b: Dictionary, dt: float):
	b.bounce = int(b.bounce) - 1
	var v: Vector2 = b.v
	var h: float = b.get("h", height_at(b.p))
	if walled(b.p, b.p + Vector2(v.x * dt, 0), h):
		v.x = -v.x
	if walled(b.p, b.p + Vector2(0, v.y * dt), h):
		v.y = -v.y
	b.v = -v if v == b.v else v
	sparks.append({"p": b.p, "t": 0.15, "col": b.col})
	tricks.bounced(b)

func step_bullets(dt: float):
	step_gun_fx(dt)
	var frags: Array = []
	for b in bullets:
		if not b.has("o"):
			b["o"] = b.p              # where it was fired from: a beam's trail starts there
		if not b.has("h"):
			var from: Vector2 = b.p - (b.v as Vector2).normalized() * 12.0       # the shooter, a muzzle's length back
			b["h"] = height_at(from)
			# their gun can poke through a thin wall: the round stays on their side
			if not b.player and walled(from, b.p, b.h):
				b.life = -1.0
				continue
		if b.has("trick"):
			tricks.steer(b, dt)
		var np: Vector2 = b.p + b.v * dt
		b.life = float(b.life) - dt
		if b.player and duel.learn and duel.shot(b, np):
			b.life = -1.0
			continue
		# launcher rounds: burst where they land, on a wall or on a body
		if b.get("nade", false):
			var hit_body := false
			for e in enemies:
				if not e.dead and HitShape.on_line(HitShape.foe(e), b.p, np):
					hit_body = true
					break
			hit_body = hit_body or wild_hit(b.p, np)
			var into: bool = walled(b.p, np, b.h)
			if not hit_body and float(b.life) > 0.0 and int(b.get("bounce", 0)) > 0 and into:
				ricochet(b, dt)
				continue
			if float(b.life) <= 0.0 or hit_body or into:
				var at: Vector2 = b.p if into else np
				explode(at, true, float(b.blast), float(b.dmg), str(b.get("gun", "")))
				tricks.burst(b, at)
				b.life = -1.0
				continue
			b.p = np
			continue
		# flechette slug (Scatterhawk): bursts into fragments a short way out
		if float(b.get("burst", 0.0)) > 0.0:
			b.burst = float(b.burst) - dt
			if float(b.burst) <= 0.0:
				for k in range(int(b.frags)):
					var a: float = (b.v as Vector2).angle() + rng.randf_range(-0.3, 0.3)
					frags.append({"p": b.p, "v": Vector2.from_angle(a) * BULLET_SPEED, "dmg": float(b.dmg), "player": true, "life": minf(float(b.life), 0.3), "col": b.col})
				sparks.append({"p": b.p, "t": 0.2, "col": b.col})
				b.life = -1.0
				continue
		var wall: bool = walled(b.p, np, b.h) and not (b.has("trick") and tricks.through(b, b.p, np))
		if wall:
			# ricochet rounds (Caromel) bounce off the wall instead
			if int(b.get("bounce", 0)) > 0:
				ricochet(b, dt)
				continue
			# it flies as far as the wall, and can still hit whoever stands against it
			var clear: Vector2 = b.p
			var past := np
			for i in range(4):
				var mid: Vector2 = clear.lerp(past, 0.5)
				if walled(b.p, mid, b.h):
					past = mid
				else:
					clear = mid
			np = clear
		if b.player:
			for ei in range(enemies.size()):
				var e: Dictionary = enemies[ei]
				if not e.dead and not (b.get("hits", []) as Array).has(ei) and HitShape.on_line(HitShape.foe(e), b.p, np):
					if b.get("cinder", false):
						tricks.light(e, float(b.dmg) * g.highs.CINDER_K)
					hurt_enemy(e, float(b.dmg) * tricks.hit(b, e), b.get("from", player.p), false, not b.has("from"))
					if not b.has("from"):
						pair.fed(float(b.dmg))
						might.fed(float(b.dmg))
					# shotgun pellets and heavy slugs shove the target back
					if float(b.get("knock", 0.0)) > 0.0 and not e.dead and not e.has("duel") and not flies(e):
						e.p = move(e.p, (b.v as Vector2).normalized() * float(b.knock), 7.0)
					sparks.append({"p": e.p, "t": 0.12, "col": b.col})
					var skin: Vector2 = e.p - (b.v as Vector2).normalized() * (HitShape.girth(e, e.p - b.v) - 4.0 if not e.has("r") else 6.0)
					if not gfx.hit(str(b.get("gun", "")), skin, (b.v as Vector2).angle(), GUN_H):
						acts.splash(skin, (b.v as Vector2).angle(), GUN_H)
					if float(b.get("leech", 0.0)) > 0.0:
						player.hp = minf(g.personal.max_hp(), float(player.hp) + float(b.dmg) * float(b.leech))
					# a charged Arc-9 slug punches through
					if int(b.get("pierce", 0)) > 0:
						b.pierce = int(b.pierce) - 1
						if not b.has("hits"):
							b.hits = []
						b.hits.append(ei)
					else:
						b.life = -1.0
					break
			if float(b.life) > 0.0:
				tactics.scare(b.p, np)
				wild_shot(b, np)
		else:
			if b.has("rv"):
				for e2 in enemies:
					if not e2.dead and bool(e2.get("rival", false)) != bool(b.rv) and HitShape.on_line(HitShape.foe(e2), b.p, np):
						hurt_enemy(e2, float(b.dmg), b.from, false, false)
						b.life = -1.0
						break
				if float(b.life) <= 0.0:
					b.p = np
					continue
			if wild_foe(b, np):
				b.life = -1.0
				b.p = np
				continue
			if thrown.stops(b, np) or pair.stops(b, np) or tuck.stops(b, np) or glass.stops(b, np):
				b.life = -1.0
				b.p = np
				continue
			for a in allies:
				if not a.down and Geometry2D.get_closest_point_to_segment(a.p, b.p, np).distance_to(a.p) < 9.0:
					hurt_ally(a, float(b.dmg), b.p - b.v.normalized() * 200.0)
					b.life = -1.0
					break
			if float(b.life) > 0.0 and not vip.is_empty() and not vip.dead and Geometry2D.get_closest_point_to_segment(vip.p, b.p, np).distance_to(vip.p) < 9.0:
				hurt_vip(float(b.dmg), b.p - b.v.normalized() * 200.0)
				b.life = -1.0
			if float(b.life) > 0.0 and Geometry2D.get_closest_point_to_segment(player.p, b.p, np).distance_to(player.p) < 9.0:
				hurt_player(float(b.dmg), b.p - b.v.normalized() * 200.0, bool(b.get("air", false)))
				b.life = -1.0
			if float(b.life) > 0.0:
				feel.passing(b, b.p, np)
		b.p = np
		if wall and float(b.life) > 0.0:
			b.life = -1.0
			sparks.append({"p": b.p, "t": 0.2, "col": b.col})
			if not gfx.hit(str(b.get("gun", "")), b.p, (b.v as Vector2).angle(), GUN_H):
				acts.splash(b.p, (b.v as Vector2).angle(), GUN_H)
			feel.wall(b.p, b.v, GUN_H, str(b.get("shot", "tracer")))
	bullets.append_array(frags)
	for b in bullets:
		if float(b.life) <= 0.0 and str(b.get("shot", "")) == "beam":
			trails.append({"a": b.o, "b": b.p, "t": 0.3, "col": b.col, "gun": b.get("gun", "")})
		if float(b.life) <= 0.0 and b.has("trick"):
			tricks.landed(b)
	bullets = bullets.filter(func(b): return float(b.life) > 0.0)

## Flashes fade, casings tumble out, bounce once and settle, beam trails
## fade out.
func step_gun_fx(dt: float):
	for f in flashes:
		f.t = float(f.t) - dt
	flashes = flashes.filter(func(f): return float(f.t) > 0.0)
	for c in casings:
		c.t = float(c.t) - dt
		if float(c.z) > 0.0 or float(c.vz) > 0.0:
			c.p = (c.p as Vector2) + (c.v as Vector2) * dt
			c.vz = float(c.vz) - 420.0 * dt
			c.z = float(c.z) + float(c.vz) * dt
			c.spin = float(c.spin) + dt * 18.0
			if float(c.z) <= 0.0:
				c.z = 0.0
				c.vz = -float(c.vz) * 0.3 if absf(float(c.vz)) > 40.0 else 0.0
				c.v = (c.v as Vector2) * 0.4
	casings = casings.filter(func(c): return float(c.t) > 0.0)
	for tr in trails:
		tr.t = float(tr.t) - dt
	trails = trails.filter(func(tr): return float(tr.t) > 0.0)

# ------------------------------------------------------------- objective

func alive() -> int:
	var n := 0
	for e in enemies:
		# (a station's sentry turrets are fittings, not crew: site_power.gd)
		if not e.dead and not e.get("surrendered", false) and str(e.get("role", "")) != "turret" and not e.get("turned", false):
			n += 1
	return n

## Ship mode: crew still standing, the captain not counted.
func crew_left() -> int:
	var n := 0
	for e in enemies:
		if not e.dead and not e.get("captain", false):
			n += 1
	return n

## Ship mode: the captain throws down their gun and stops fighting.
func surrender(e: Dictionary, loud := true):
	e.surrendered = true
	e.state = "surrender"
	e.moving = false
	e.hp = maxf(float(e.hp), 1.0)
	if loud:
		g.audio.play("contract", Vector2.ZERO, -6.0)
		var what := "take them prisoner for the bounty" if bool(mission.get("outlaw", false)) else "killing them now is murder"
		g.notify("%s surrenders: %s" % [str(e.name), what], Color("#ffd27a"))

## Ship mode: the captain is dead. A lawful one who had surrendered was
## murdered.
func captain_down(e: Dictionary):
	if e.get("surrendered", false) and not bool(mission.get("outlaw", false)) and g.get("law") != null:
		g.law.report("murder", int(mission.get("wi", g.S.current)), g.S.player, {"victim": "concord"})
		g.combat.alert("You executed a captain who had surrendered: murder", Color("#ff6b4a"))

## Ship mode: where the captain stands now ("", surrendered, captured, dead).
func captain_state() -> String:
	if captain.is_empty():
		return str(mission.get("captain_state", ""))
	if captain.get("captured", false):
		return "captured"
	if captain.dead:
		return "dead"
	return "surrendered" if captain.get("surrendered", false) else ""

## Ship mode: hand what happened aboard back to boarding.gd.
func finish_ship(died: bool):
	if not fin.is_empty():
		SiteFinale.left(self, died)
		return
	if g.get("boarding") == null:
		return
	g.boarding.on_leave(mission, {"took": took, "crew_left": crew_left(), "captain": captain_state(), "crates": mission.get("crates", {}), "died": died,
		"breach": SiteBreach.save(self)})

## Ship mode: cargo stacks still in the hold.
func stacks_left() -> int:
	var n := 0
	for cg in cargo:
		if not cg.gone and not cg.tagged:
			n += 1
	return n

func charges_left() -> int:
	var n := 0
	for c in objective.get("charges", []):
		if not c.set:
			n += 1
	return n

## Bunker raid: a charge on a relay core. The first one trips the alarm.
func plant(c: Dictionary):
	if c.set or CrewSite.wake(self, c):
		return
	c.set = true
	sparks.append({"p": c.p, "t": 0.6, "col": Color(1.0, 0.35, 0.2)})
	g.audio.play("tick", Vector2.ZERO)
	if not alarm:
		raise_alarm()
	g.notify("Charge planted: %d to go" % charges_left() if charges_left() > 0 else "Last charge planted: get out", Color("#ffb347"))

## The contract is lost here (the target ran, the engineer died). It ends at
## once; you still walk out by the airlock.
func fail_objective(why: String):
	if objective.get("failed", false) or objective.done:
		return
	objective.failed = true
	g.audio.play("alert", Vector2.ZERO)
	if g.get("ground") != null:
		g.ground.fail(why)

func hurt_vip(dmg: float, from: Vector2):
	if vip.is_empty() or vip.dead:
		return
	vip.hp = float(vip.hp) - dmg * cover_mult(vip.p, from)
	vip.hurt = 1.0
	if float(vip.hp) <= 0.0:
		vip.hp = 0.0
		vip.dead = true
		sparks.append({"p": vip.p, "t": 0.8, "col": Color(1.0, 0.3, 0.3)})
		fail_objective(("%s is hurt, and you had to get out" if vip.has("mate") else "%s was killed") % str(vip.get("who", "the engineer")))

## Whoever you are escorting: the engineer, or one of your own crew.
func _vip_name(first := true) -> String:
	return str(vip.name) if vip.has("mate") else ("The engineer" if first else "the engineer")

## Hostages, the engineer and the crew follow you in a line. Out of sight
## of whoever they follow they take the corridors (A*) instead of walking
## into a wall, so they never get left behind on a corner.
func follow(b: Dictionary, lead: Vector2, gap: float, dt: float):
	var d: Vector2 = lead - b.p
	var aim: Vector2 = lead
	b.stuck_t = maxf(0.0, float(b.get("stuck_t", 0.0)) - dt)
	if d.length() > gap and (float(b.stuck_t) > 0.0 or not los(b.p, lead)):
		b.fpath_t = float(b.get("fpath_t", 0.0)) - dt
		var path: Array = b.get("fpath", [])
		if float(b.fpath_t) <= 0.0 or path.is_empty():
			path = foot_path(b.p, lead)
			b.fpath_t = 0.6
		while path.size() > 1 and (path[0] as Vector2).distance_to(b.p) < 8.0:
			path.pop_front()
		b.fpath = path
		if not path.is_empty():
			aim = path[0]
	else:
		b.fpath = []
	b.aside_t = maxf(0.0, float(b.get("aside_t", 0.0)) - dt)
	if float(b.aside_t) > 0.0:
		aim = b.p + b.aside * 40.0
	var to: Vector2 = aim - b.p
	var cv: Vector2 = b.get("v", Vector2.ZERO)
	var want: Vector2 = Vector2.ZERO
	if d.length() > gap:
		want = to.normalized() * SPEED * 0.95 * (clampf((d.length() - gap) / 20.0, 0.0, 1.0) if aim == lead else 1.0)
	cv = cv.move_toward(want, 500.0 * dt)
	b["v"] = cv
	b.moving = cv.length() > 6.0
	if cv.length() > 2.0:
		b.face = turn(float(b.face), cv.angle(), dt)
		var np := move(b.p, cv * dt, 6.0)
		# walking into a prop: take the walking route for a while
		if want.length() > SPEED * 0.5 and np.distance_to(b.p) < cv.length() * dt * 0.3:
			if not (b.fpath as Array).is_empty():
				_aside(b, cv.normalized())
			b.stuck_t = 1.5
			b.fpath = []
		b.p = np
		b.walk = float(b.get("walk", 0.0)) + cv.length() * dt

## Wedged on the walking route too (between a lamp post and the corner of a
## house): back out the first way that is open, and set off again from there.
func _aside(b: Dictionary, ahead: Vector2):
	for a in [0.5, -0.5, 0.75, -0.75, 1.0]:
		var way := ahead.rotated(PI * a)
		if move(b.p, way * 12.0, 6.0).distance_to(b.p) > 9.0:
			b["aside"] = way
			b.aside_t = 0.35
			return

## A wave of attackers comes in from the far rooms and hunts you down.
func spawn_wave():
	objective.wave = int(objective.wave) + 1
	var n := 2 + int(mission.tier) + int(objective.wave)
	var far: Array = []
	for i in range(rooms.size()):
		if i != start_room and room_centre(i).distance_to(exit_p) > T * 10.0:
			far.append(i)
	var lead := {}
	for k in range(n):
		var ri: int = far[k % far.size()]
		var r: Rect2i = rooms[ri]
		var e := spawn_enemy(Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T), ri)
		e.state = "fight"
		e.hunt = true
		if lead.is_empty():
			lead = e
	g.audio.play("alert", Vector2.ZERO)
	var says := CrewSite.wave(self, lead)
	g.notify(says if says != "" else "Wave %d of %d incoming" % [int(objective.wave), int(objective.waves)], Color("#ff8a4a"))

## Walk the corridors toward you when you're out of sight.
func hunt(e: Dictionary, dt: float):
	e.path_t = float(e.get("path_t", 0.0)) - dt
	var path: Array = e.get("path", [])
	if float(e.path_t) <= 0.0 or path.is_empty():
		path = foot_path(e.p, player.p)
		e.path_t = 1.2
	while path.size() > 1 and (path[0] as Vector2).distance_to(e.p) < float(e.get("r", 10.0)):
		path.pop_front()
	e.path = path
	e.to = path[0] if not path.is_empty() else player.p

## The assassination target bolts for the escape pod once they know you're
## there. Reaching it ends the contract.
func flee(e: Dictionary, dt: float):
	if e.state != "fight" and not alarm:
		return
	var path: Array = e.get("path", [])
	if path.is_empty():
		path = foot_path(e.p, pod_p)
	while path.size() > 1 and (path[0] as Vector2).distance_to(e.p) < float(e.get("r", 10.0)):
		path.pop_front()
	e.path = path
	var to: Vector2 = path[0] if not path.is_empty() else pod_p
	walk_to(e, to, SPEED * FLEE_SPEED, dt)
	if e.p.distance_to(pod_p) < 30.0:
		e.dead = true      # gone, not killed
		e.escaped = true
		sparks.append({"p": pod_p, "t": 1.0, "col": Color(0.5, 0.8, 1.0)})
		fail_objective(escape_text(e))

## Why the contract was lost when a runner got away (the surface scene says
## dropship).
func escape_text(e: Dictionary) -> String:
	if e.get("vip", false):
		return "the target reached the escape pod"
	return ("%s got away down a back tunnel" if theme() == "cave" else "%s got away in an escape shuttle") % str(e.name)

## A flare (night jobs on a planet surface, src/planets/night_ops.gd);
## nothing aboard a station.
func flare() -> bool:
	return false

## Per-frame work for the v0.47 objectives.
func step_mission(dt: float):
	if CrewSite.step(self, dt):
		return
	match str(objective.get("kind", "")):
		"defend":
			if int(objective.wave) < int(objective.waves) and alive() == 0:
				objective.next = float(objective.next) - dt
				if float(objective.next) <= 0.0:
					objective.next = 8.0
					spawn_wave()
		"escort":
			if vip.is_empty() or vip.dead:
				return
			vip.hurt = maxf(0.0, float(vip.get("hurt", 0.0)) - dt * 3.0)
			match str(objective.stage):
				"lead":
					follow(vip, player.p, 30.0, dt)
					if vip.p.distance_to(objective.p) < 50.0:
						objective.stage = "work"
						g.notify("%s is at the relay. Hold them off" % _vip_name(), Color("#ffb347"))
						for k in range(2 + int(mission.tier)):
							var e := spawn_enemy(exit_p + Vector2(rng.randf_range(-30, 30), rng.randf_range(-10, 10)), start_room)
							e.state = "fight"
							e.hunt = true
				"work":
					vip.moving = false
					vip.act = "act:type%d:idle" % (int(t * 7.0) % 2)
					vip.face = turn(float(vip.face), (objective.p - vip.p).angle(), dt)
					objective.work = float(objective.work) + dt
					if float(objective.work) >= float(objective.need):
						objective.stage = "return"
						vip.erase("act")
						g.notify("Relay fixed: get %s back to the airlock" % _vip_name(false), Color("#8fe07a"))
				"return":
					follow(vip, player.p, 30.0, dt)
	for i in range(hostages.size()):
		var h: Dictionary = hostages[i]
		if h.following and not acts.rising(h) and not h.get("carried", false):
			var lead: Vector2 = player.p
			for j in range(i - 1, -1, -1):
				if hostages[j].following:
					lead = hostages[j].p
					break
			follow(h, lead, 22.0, dt)

func check_objective():
	if objective.done or not fin.is_empty() or SiteOffer.holds(self):
		return
	match str(objective.kind):
		"clear", "ship":
			objective.done = alive() == 0
		"bounty":
			for e in enemies:
				if e.boss and e.dead:
					objective.done = true
		"core", "vault", "beam":
			objective.done = objective.taken
		"rescue":
			objective.done = crew.following and crew.p.distance_to(exit_p) < 60.0
		"raid":
			objective.done = charges_left() == 0
		"rob":
			objective.done = SiteRob.done(self)
		"defend" when not CrewSite.timed(self):
			objective.done = int(objective.wave) >= int(objective.waves) and alive() == 0
		"hostage":
			var all_out := not hostages.is_empty()
			for h in hostages:
				# out: at the airlock, or anywhere in its room (a line of three
				# trails further back than one)
				if not h.following or (h.p.distance_to(exit_p) > 70.0 and not in_room(h.p, start_room)):
					all_out = false
			objective.done = all_out
		"assassin":
			if not objective.failed:
				for e in enemies:
					if e.get("vip", false) and e.dead and not e.get("escaped", false):
						objective.done = true
						SiteRob.took(self)
		"escort":
			objective.done = not objective.failed and str(objective.stage) == "return" and vip.p.distance_to(exit_p) < 60.0
	if objective.done:
		g.audio.play("contract", Vector2.ZERO)

func objective_text() -> String:
	var done: bool = objective.done or (str(objective.kind) in ["core", "vault"] and objective.taken)
	if not fin.is_empty():
		return SiteFinale.text(self)
	if DeadShip.applies(self):
		return DeadShip.text(self)
	if mission.get("stray", false) and mission.has("home"):
		return Strongholds.text(mission, done)
	if ship_mode:
		var hold := "hold empty" if stacks_left() == 0 else "%d cargo stack%s in the hold" % [stacks_left(), "" if stacks_left() == 1 else "s"]
		if done:
			return "Ship secured: %s · undock at the airlock" % hold
		var cap := ""
		match captain_state():
			"":
				cap = " · the captain holds the bridge"
			"surrendered":
				cap = " · the captain has surrendered"
		return "Take the ship: %d crew left%s · %s" % [alive(), cap, hold]
	if objective.get("failed", false):
		pass
	elif done:
		return "Done: return to the airlock (E) to finish the contract"
	var own := CrewSite.text(self)
	if own != "":
		return own
	match str(objective.kind):
		"beam":
			return SiteBeam.objective_text(self)
		"clear":
			return "Clear the station: %d hostiles left" % alive()
		"bounty":
			return "Take down %s" % str(mission.get("boss", "the boss"))
		"core":
			return "Find the data core and take it (E)"
		"vault":
			return "Find the vault and crack it (E)"
		"rescue":
			return "Lead the crew to the airlock" if crew.following else "Find the trapped crew (%s to free them)" % g.controls.prompt("interact")
		"rob":
			return SiteRob.text(self)
		"raid":
			return "Plant charges on the relay cores: %d of %d left (%s)" % [charges_left(), (objective.charges as Array).size(), g.controls.prompt("interact")]
		"defend":
			if int(objective.wave) == 0:
				return "Dig in: the first wave hits in %d s" % ceili(float(objective.next))
			if alive() == 0 and int(objective.wave) < int(objective.waves):
				return "Wave %d of %d beaten: next in %d s" % [int(objective.wave), int(objective.waves), ceili(float(objective.next))]
			return "Hold the outpost: wave %d of %d, %d hostiles left" % [int(objective.wave), int(objective.waves), alive()]
		"hostage":
			var freed := 0
			for h in hostages:
				if h.following:
					freed += 1
			if freed < hostages.size():
				return "Find and free the hostages: %d of %d freed (%s)" % [freed, hostages.size(), g.controls.prompt("interact")]
			return "Walk all %d hostages to the airlock" % hostages.size()
		"assassin":
			if objective.failed:
				return "Failed: the target escaped. Leave by the airlock"
			return "Eliminate %s before they reach the escape pod" % str(mission.get("boss", "the target"))
		"escort":
			if objective.failed:
				return "Failed: %s is %s. Leave by the airlock" % [_vip_name(false), "hurt" if vip.has("mate") else "dead"]
			match str(objective.stage):
				"lead":
					return "Lead %s to the relay (%d m)" % [_vip_name(false), int(vip.p.distance_to(objective.p) / 10.0)]
				"work":
					return "Hold them off while %s works: %d%%" % [_vip_name(false), int(100.0 * float(objective.work) / float(objective.need))]
			return "Get %s back to the airlock" % _vip_name(false)
	return ""

func update_near():
	near = null
	prompt = ""
	var p: Vector2 = player.p
	if lug.on() and lug.near():
		return                   # your hands are full
	# a downed crewmate comes first: it beats a crate, the exit or the objective
	for a in allies:
		if a.down and p.distance_to(a.p) < REVIVE_R:
			near = {"kind": "revive", "a": a}
			prompt = g.controls.prompt("interact") + " Revive %s" % str(a.name)
			return
	if SiteFinale.near(self):
		return
	# a captain who gave up beats a stash beside them
	if not captain.is_empty() and captain.get("surrendered", false) and not captain.dead and p.distance_to(captain.p) < 34.0:
		near = {"kind": "captain"}
		if not bool(mission.get("outlaw", false)):
			prompt = "%s has surrendered. Leave them be: killing them is murder" % str(captain.name)
		elif g.get("merc") != null and g.merc.cells() > 0:
			prompt = g.controls.prompt("interact") + " Take %s prisoner (bounty)" % str(captain.name)
		else:
			prompt = "%s has surrendered: your ship has no prisoner cell" % str(captain.name)
		return
	# a pressure door, its vent panel or the helm's override beats the
	# airlock beside it (site_breach.gd)
	if SiteBreach.near(self) or DeadShip.near(self):
		return
	# something you dropped beats the airlock it lies by (floor_items.gd)
	var fl: Dictionary = g.dropped.in_reach() if g.get("dropped") != null else {}
	if not fl.is_empty():
		near = {"kind": "floor", "it": fl}
		prompt = g.dropped.prompt(fl)
		return
	if SiteBeam.faces(self) and SiteBeam.near(self):
		return          # a mirror cube beside the airlock
	if p.distance_to(exit_p) < 40.0:
		near = {"kind": "exit"}
		prompt = g.controls.prompt("interact") + " Leave the station" + (" and finish the contract" if objective.done else (" (contract failed)" if objective.get("failed", false) else " (contract stays open)"))
		if mission.get("stray", false) and mission.has("home"):
			prompt = g.controls.prompt("interact") + Strongholds.way_out(objective.done)
		var late: String = SiteOffer.behind(self)
		if late != "":
			prompt += "  ·  " + late
		if ship_mode:
			prompt = g.controls.prompt("interact") + " Undock" + ("" if stacks_left() == 0 else " (what's left stays aboard)")
		var busy := hauling()
		if busy > 0:
			prompt += "  ·  robots still hauling %d crate%s" % [busy, "" if busy == 1 else "s"]
		if objective.done and not drops.filter(func(d): return d.kind == "box" and not (d.items as Array).is_empty()).is_empty():
			prompt += "  ·  your gear is still here"
		return
	# the job comes before loot: a body lying on the vault used to block it
	if not objective.taken and str(objective.kind) in ["core", "vault"] and p.distance_to(objective.p) < 34.0:
		near = {"kind": "objective"}
		prompt = g.controls.prompt("interact") + (CrewSite.prompt(self) if mission.has("item") else " Take the data core" if objective.kind == "core" else " Crack the vault")
		return
	if str(objective.kind) == "raid":
		for c in objective.charges:
			if not c.set and p.distance_to(c.p) < 34.0:
				near = {"kind": "charge", "c": c}
				prompt = g.controls.prompt("interact") + (CrewSite.prompt(self, c) if CrewSite.waking(self) else " Plant a charge on the relay core")
				return
	for h in hostages:
		if not h.following and not h.get("stay", false) and p.distance_to(h.p) < 34.0:
			near = {"kind": "hostage", "h": h}
			prompt = g.controls.prompt("interact") + " Cut %s loose" % str(h.name)
			return
	if SiteOffer.near(self):
		return
	if not crew.is_empty() and not crew.following and not crew.get("lame", false) and p.distance_to(crew.p) < 34.0:
		near = {"kind": "crew"}
		prompt = g.controls.prompt("interact") + " Free the crew"
		return
	if SiteBeam.near(self):
		return
	if SiteTwist.near(self):
		return
	if SitePower.near(self):
		return
	if SiteStealth.near(self):
		return
	if SiteBunker.near(self) or life is SiteLife and life.near():
		return
	if home_folk != null and home_folk.near():
		return
	for c in crates:
		if p.distance_to(c.p) < 30.0 and (not c.open or not (c.get("items", []) as Array).is_empty()):
			near = {"kind": "crate", "c": c}
			prompt = g.controls.prompt("interact") + (" Open the %s" % ("vault" if c.rare else "crate") if not c.open else " Search the crate")
			return
	for d in drops:
		if p.distance_to(d.p) < 28.0 and not (d.items as Array).is_empty():
			near = {"kind": "drop", "d": d}
			prompt = g.controls.prompt("interact") + (box_prompt(d) if d.kind == "box" else " Skin %s" % str(d.who) if d.has("an") else " Search them" if d.get("cuffed", false) else " " + str(d.get("ask", "Search the body")))
			return
	if lug.near():
		return
	for cg in cargo:
		if not cg.gone and p.distance_to(cg.p) < 30.0:
			near = {"kind": "cargo", "cg": cg}
			var nm: String = g.loadout.item_name(str(cg.k)).trim_suffix(" (cargo)")
			if cg.tagged:
				prompt = "%d %s: tagged, your robots are on it" % [int(cg.n), nm]
			elif tag_room(cg) <= 0:
				prompt = "%d %s: no room in your hold" % [int(cg.n), nm]
			else:
				prompt = g.controls.prompt("interact") + " Tag %d %s for your loader robots" % [mini(int(cg.n), tag_room(cg)) if cg.has("stash") else int(cg.n), nm]
			return
	if rides.near():
		return
	SiteOffer.last(self)

func interact():
	if near == null or not acts.later.is_empty():
		return
	acts.used(near)
	match str(near.kind):
		"exit":
			leave()
		"folk":
			home_folk.use(near)
		"crate":
			open_crate(near.c)
		"drop":
			var dr: Dictionary = near.d
			acts.then(0.35, func(): open_drop(dr))
		"floor":
			if g.dropped.take(near.it) > 0 and str(near.it.k).begins_with("gun:"):
				swapped()
		"cargo":
			tag_cargo(near.cg)
		"objective":
			objective.taken = true
			if objective.kind == "vault":
				var vi: Array = CrateLoot.cover(vault_loot())
				drops.append({"p": objective.p + Vector2(0, 22), "items": vi, "kind": "body", "name": "The vault", "hint": "What you left in it.", "ask": "Search the vault"})
				open_loot("THE VAULT", "Relic gear. Take what fits, and get out before anyone notices.", vi, Callable(), {"sealed": true})
			if bool(mission.get("illegal", false)):
				SiteRob.took(self)
			else:
				raise_alarm()
		"crew":
			crew.following = true
			g.notify("The crew is following you: get them to the airlock", Color("#8fe07a"))
		"charge":
			plant(near.c)
		"hostage":
			near.h.following = true
			SiteRob.took(self)
			g.notify("%s is free and following you" % str(near.h.name), Color("#8fe07a"))
		"revive":
			revive(near.a)
		"captain":
			take_captain()
		"sos":
			SiteTwist.use(self)
		"breaker":
			SitePower.use(self)
		"hack":
			SiteStealth.use(self, near.term)
		"breach", "bk_locker", "bk_relay":
			SiteBunker.use(self, near)
		"belts", "cart":
			rides.use(near)
		"life":
			life.use(near)
		"lug":
			lug.use(near)
		"fin_take":
			SiteFinale.use(self)
		"br_door", "br_vent", "br_abort":
			SiteBreach.use(self, near)
		"dead_log":
			DeadShip.use(self, int(near.i))
		"offer_cuff", "offer_lift", "offer_down":
			SiteOffer.use(self, near)
		"beam_pick", "beam_place", "beam_turn", "beam_reset", "beam_console":
			SiteBeam.use(self, near)

## Ship mode: march a surrendered outlaw captain to your prisoner cell.
func take_captain() -> bool:
	if captain.is_empty() or not captain.get("surrendered", false) or captain.dead or not bool(mission.get("outlaw", false)):
		return false
	if g.get("merc") == null or g.merc.cells() <= 0:
		return false
	captain.captured = true
	captain.dead = true
	acts.bind(captain)
	loot_log.append(str(captain.name))
	g.audio.play("clamp", Vector2.ZERO)
	g.notify("%s is cuffed and on the way to your prisoner cell" % str(captain.name), Color("#8fe07a"))
	return true

## Taking the prize trips the alarm: everyone hunts you and more arrive.
func raise_alarm():
	alarm = true
	for e in enemies:
		if not e.dead:
			e.state = "fight"
	if SiteBunker.alarm(self):
		return          # a bunker calls up its own over the comms relay (site_bunker.gd)
	# a response team cycles in through the airlock a few seconds later
	alarm_wave = int(td().alarm)
	alarm_wave_t = t + ALARM_DELAY
	g.notify("Security response team inbound at the airlock", Color("#ff6b4a"))
	g.audio.play("alert", Vector2.ZERO)

func step_alarm_wave():
	if alarm_wave <= 0 or t < alarm_wave_t:
		return
	for k in range(alarm_wave):
		spawn_enemy(exit_p + Vector2(rng.randf_range(-40, 40), rng.randf_range(-20, 20)), start_room).state = "fight"
	alarm_wave = 0

func roll_rarity(bonus := 0) -> int:
	var r := rng.randf() * 100.0 - 6.0 * (int(mission.tier) + bonus)
	if r < 2.0:
		return 3
	if r < 10.0:
		return 2
	if r < 32.0:
		return 1
	return 0

func open_crate(c: Dictionary):
	if not c.open:
		c.open = true
		g.audio.play("collect", Vector2.ZERO)
		c.items = CrateLoot.cover(crate_loot(c))        # the search uncovers them (ui/loot_reveal.gd)
		save_crate(c)
		Air.pulse(self, c.p, Color(1.0, 0.78, 0.4), 130.0 if c.rare else 60.0, 1.4 if c.rare else 0.8)
	acts.then(0.45 if t - float(c.get("lid_t", -9.0)) < 0.1 else 0.15, func(): open_loot("SUPPLY CRATE" if not c.rare else "VAULT CRATE", "Take what fits in your inventory.", c.items, func(): save_crate(c), {"sealed": true}))

## Credits you turn up, with your armour's perk.
func found_cr(n: int) -> int:
	return int(round(float(n) * (1.0 + g.personal.perk("loot"))))

## A crate's contents, rolled when it's first opened (onfoot/crate_loot.gd).
func crate_loot(c: Dictionary) -> Array:
	var its := CrateLoot.roll(self, c)
	if c.rare:
		its.append_array(vault_loot())
	its.append_array(g.casting.crate_extra(self))
	its = CrateLoot.sort(merge(its))
	var top := CrateLoot.best(its)
	loot_log.append(g.loadout.item_name(top) if top != "" else "a crate")
	return its

## Spare magazines in loot fit a gun you carry (the one in your hands
## most often).
func loot_mag_gun() -> String:
	var lo = g.get("loadout")
	var keys: Array = lo.mag_keys() if lo != null else []
	var mine := str(g.personal.gun().get("key", "pistol"))
	if keys.is_empty() or rng.randf() < 0.6 and keys.has(mine):
		return mine if keys.has(mine) else "pistol"
	return str(keys[rng.randi() % keys.size()])

## A downed enemy's gear: often their gun, sometimes a suit piece, gang
## tags or data chips, and a few credits.
func body_loot(e: Dictionary) -> Array:
	if e.has("leader"):
		return g.leaders.loot(self, e)
	var tier := tier_n()
	var fk := str(mission.foe)
	if str(e.get("bot", "")) != "" or str(e.get("co", "")) == "hound":
		return robots.loot()
	var its: Array = []
	if LOOT_GUNS.has(fk) and (rng.randf() < 0.45 or e.boss):
		var gl: Array = LOOT_GUNS[fk]
		its.append({"k": GunMods.found("gun:%s:%d" % [gl[rng.randi() % gl.size()], mini(2, roll_rarity(1)) if e.boss else 0], rng), "n": 1})
	if rng.randf() < (0.6 if e.boss else 0.2):
		var pc := roll_piece()
		if pc != "":
			its.append({"k": pc, "n": 1})
	match fk:
		"bandit", "rust", "wrecker":
			if rng.randf() < 0.5:
				its.append({"k": "tags", "n": rng.randi_range(1, 3)})
		"guard":
			if rng.randf() < 0.4:
				its.append({"k": "chip", "n": rng.randi_range(1, 2)})
		"husk":
			if rng.randf() < 0.7:
				its.append({"k": "husk", "n": rng.randi_range(1, 2)})
	if rng.randf() < 0.25:
		its.append({"k": "cell", "n": 1})
	if rng.randf() < 0.15:
		its.append({"k": "medpen", "n": 1})
	if (fk != "husk" or str(e.get("brood", "")) != "") and rng.randf() < 0.3:     # a soldier keeps what it took
		its.append({"k": "mag:" + loot_mag_gun(), "n": 1})
	if str(e.get("brood", "")) == "carrier":                 # its young cost you rounds and carry none
		its.append({"k": "mag:" + loot_mag_gun(), "n": 2})
	if tier >= 3 and rng.randf() < 0.04 + (0.2 if e.boss else 0.0):
		its.append({"k": "relic", "n": 1})
	if rng.randf() < 0.5:
		its.append({"k": "cr", "n": found_cr(rng.randi_range(20, 60) * tier)})
	return its

## A suit piece off a body: what these foes wear, or for want of that any
## shop's set of the site's tier.
func roll_piece() -> String:
	var tier := tier_n()
	var pool: Array = Suits.foe_sets(str(mission.foe), tier)
	if pool.is_empty():
		pool = Suits.SET_ORDER.filter(func(k): return int(Suits.SETS[k].tier) <= clampi(1 + tier / 2, 1, 3))
	pool = pool.filter(func(k): return Bosses.sold(k))
	if pool.is_empty():
		return ""
	var sl: String = ["helmet", "torso", "legs", "legs", "helmet"][rng.randi() % 5]
	return "suit:%s:%s" % [sl, str(pool[rng.randi() % pool.size()])]

static func merge(its: Array) -> Array:
	var out: Array = []
	for e in its:
		var found := false
		for o in out:
			if str(o.k) == str(e.k):
				o.n = int(o.n) + int(e.n)
				found = true
				break
		if not found:
			out.append({"k": str(e.k), "n": int(e.n)})
	return out

## Opened crates keep what you left in them if you come back (a death, a
## second trip): stored on the contract.
func save_crate(c: Dictionary):
	if not mission.has("crates") or not mission.crates is Dictionary:
		mission["crates"] = {}
	mission.crates[str(crates.find(c))] = c.get("items", [])

## The place a body box here belongs to ("": gear can't wait here).
func body_key() -> String:
	if mission.has("home"):
		return "home:" + str(mission.home)    # the same place, whoever sent you (strongholds.gd)
	if str(mission.get("id", "")) != "":
		return str(mission.id)                # a contract's site
	if mission.has("ship_id"):
		return "ship:%d:%d" % [int(mission.get("wi", -1)), int(mission.ship_id)]       # a ship you boarded
	return "at:" + str(mission.site) if str(mission.get("site", "")) != "" else ""     # a story's last stand

## Your gear, if you died here and it is still waiting.
func restore_boxes():
	if g.get("loadout") == null or body_key() == "":
		return
	for b in g.loadout.boxes_for(body_key()):
		drops.append({"p": clear_spot(Vector2(float(b.p[0]), float(b.p[1]))), "items": b.items, "kind": "box", "box": b, "name": "Body box"})

func box_prompt(d: Dictionary) -> String:
	return " Get your gear back (%s left)" % g.losses.clock(d.box)

func restore_crates():
	var saved = mission.get("crates", {})
	if saved is Dictionary:
		for k in saved:
			var i := int(k)
			if i >= 0 and i < crates.size():
				crates[i].open = true
				crates[i].items = saved[k]

func open_drop(d: Dictionary):
	d["opened"] = true
	if d.kind == "box":
		g.losses.opened(d.box)
		open_loot("YOUR GEAR", "Everything you had on you when you died. Put it back on, or take it piece by piece.", d.items, Callable(), {"box": d.box})
	else:
		open_loot(str(d.get("name", "Body")).to_upper(), str(d.get("hint", "Search them for anything useful.")), d.items)

func open_loot(title: String, sub: String, items: Array, on_close := Callable(), o := {}):
	close_loot()
	loot_ui = InvWin.LootPanel.new(g, title, sub, items, o)
	add_child(loot_ui)
	loot_ui.closed.connect(func():
		loot_ui = null
		if on_close.is_valid():
			on_close.call())

func close_loot():
	if loot_ui != null and is_instance_valid(loot_ui):
		loot_ui.close()
	loot_ui = null

# ---------------------------------------------------------- loot and robots

## v0.35: restore what a second trip finds (opened crates, hauled cargo,
## your body box), add the site's bulk cargo stacks and the robots' paths.
func setup_loot():
	restore_crates()
	restore_boxes()
	gen_cargo()
	if "--loot-demo" in OS.get_cmdline_user_args():
		loot_demo.call_deferred()
	if ship_mode and "--board-view" in OS.get_cmdline_user_args():
		board_demo.call_deferred()
	if ship_mode:
		build_ship_nav()
		return
	build_nav()

## The nav grids of a planned site: walls, props and cover (again when a
## deserted station's blast doors open, site_power.gd).
func build_nav():
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, mw, mh)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T * 0.5, T * 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for x in range(mw):
		for y in range(mh):
			if not tiles.has(Vector2i(x, y)):
				astar.set_point_solid(Vector2i(x, y), true)
	# props stand in the way too, so paths go round crates and barricades
	for r in solids + covers:
		var rr: Rect2 = r
		for x in range(floori(rr.position.x / T), floori(rr.end.x / T) + 1):
			for y in range(floori(rr.position.y / T), floori(rr.end.y / T) + 1):
				var cc := (Vector2(x, y) + Vector2(0.5, 0.5)) * T
				# v0.56 planned sites: any prop a walker at the tile's centre
				# would brush counts (wall pieces don't line up with tiles)
				var hit := rr.grow(2.0).has_point(cc) if plan.is_empty() else rr.intersects(Rect2(cc - Vector2(8.0, 5.0), Vector2(16.0, 10.0)))
				if x >= 0 and y >= 0 and x < mw and y < mh and hit:
					astar.set_point_solid(Vector2i(x, y), true)
	build_walk_astar()

## Ship mode: the floorplan's walls are thin plates on the tile edges with
## hatches between them, so the nav grids are finer (NAV_FINE) and centred
## on the edges: a wall fills its row of cells, an open hatch leaves a gap.
## astar (robots) counts walls and fittings; walk_astar (people) keeps a
## body's width off them and counts cover too.
func build_ship_nav():
	nav_c = NAV_FINE
	nav_o = 0.0
	var n := nav_size()
	astar = AStarGrid2D.new()
	walk_astar = AStarGrid2D.new()
	for a in [astar, walk_astar]:
		a.region = Rect2i(Vector2i.ZERO, n)
		a.cell_size = Vector2(nav_c, nav_c)
		a.offset = Vector2(nav_o, nav_o)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES if a == astar else AStarGrid2D.DIAGONAL_MODE_NEVER
		a.update()
	for x in range(n.x):
		for y in range(n.y):
			if not floor_at(nav_centre(Vector2i(x, y))):
				astar.set_point_solid(Vector2i(x, y), true)
				walk_astar.set_point_solid(Vector2i(x, y), true)
	_nav_mark(astar, solids, 0.0)
	_nav_mark(walk_astar, solids + covers, 4.0)
	_nav_mark(walk_astar, rows.map(func(q): return q[0]), 7.0)      # out in the open: nobody has to brush past those

func _nav_mark(a: AStarGrid2D, rects: Array, grow: float):
	var n := nav_size()
	for r in rects:
		var rr: Rect2 = (r as Rect2).grow(grow)
		var lo := nav_cell(rr.position)
		var hi := nav_cell(rr.end)
		for x in range(maxi(0, lo.x - 1), mini(n.x, hi.x + 2)):
			for y in range(maxi(0, lo.y - 1), mini(n.y, hi.y + 2)):
				if rr.has_point(nav_centre(Vector2i(x, y))):
					a.set_point_solid(Vector2i(x, y), true)

## Nav grid size, and the cell under a point / the centre of a cell.
func nav_size() -> Vector2i:
	return Vector2i(int(ceil(mw * T / nav_c)) + 1, int(ceil(mh * T / nav_c)) + 1)

func nav_cell(p: Vector2) -> Vector2i:
	var n := nav_size()
	return Vector2i(clampi(floori((p.x - nav_o) / nav_c + 0.5), 0, n.x - 1), clampi(floori((p.y - nav_o) / nav_c + 0.5), 0, n.y - 1))

func nav_centre(c: Vector2i) -> Vector2:
	return Vector2(c) * nav_c + Vector2(nav_o, nav_o)

## A grid for followers, hunters and runners that steers round props and
## cover too, so nobody walks into a crate and stays there.
func build_walk_astar():
	walk_astar = AStarGrid2D.new()
	walk_astar.region = Rect2i(0, 0, mw, mh)
	walk_astar.cell_size = Vector2(T, T)
	walk_astar.offset = Vector2(T * 0.5, T * 0.5)
	walk_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	walk_astar.update()
	var blocks: Array = solids + covers
	for x in range(mw):
		for y in range(mh):
			var c := Vector2i(x, y)
			if not tiles.has(c):
				walk_astar.set_point_solid(c, true)
				continue
			var r := Rect2(Vector2(x, y) * T, Vector2(T, T)).grow(-3.0)
			for b in blocks:
				if (b as Rect2).intersects(r):
					walk_astar.set_point_solid(c, true)
					break

## dev (-- --derelict --loot-demo [crate|robots|body]): a looting scene
## for renders: the guards near the first cargo stack are down, a body to
## search beside you, the stack tagged and a robot on its way back with it.
func loot_demo():
	var args := OS.get_cmdline_user_args()
	var i := args.find("--loot-demo")
	var what := args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "robots"
	if cargo.is_empty():
		return
	var cg: Dictionary = cargo[0]
	for e in enemies:
		e.dead = true
	player.p = cg.p + Vector2(36, 26)
	cam = player.p
	var dp: Vector2 = player.p + Vector2(-22, 14)
	if blocked(dp, 6.0):
		dp = player.p + Vector2(22, -10)
	drops.append({"p": dp, "items": [{"k": "gun:rifle:1", "n": 1}, {"k": "suit:helmet:scav", "n": 1}, {"k": "tags", "n": 2}], "kind": "body", "name": "Bandit"})
	CrateLoot.cover(drops.back().items)
	match what:
		"crate":
			if not crates.is_empty():
				player.p = crates[0].p + Vector2(0, 24)
				cam = player.p
				open_crate(crates[0])
		"body":
			open_drop(drops.back())
		_:
			if cargo.size() > 1:
				tag_cargo(cargo[1])
			tag_cargo(cg)
			for k in range(1200):
				step_bots(1.0 / 30.0)
				if bots.any(func(b): return str(b.carry) != "" and b.p.distance_to(player.p) < 140.0):
					for b in bots:
						b.wait = 12.0         # hold the pose for the render
					break

## dev (-- --board corvette --board-view hold|bridge): the hold with the
## robots carrying stacks out, or the bridge with the captain beaten, for
## renders.
func board_demo():
	var args := OS.get_cmdline_user_args()
	var i := args.find("--board-view")
	var what := args[i + 1] if i + 1 < args.size() else "hold"
	for e in enemies:
		if not e.get("captain", false):
			e.dead = true
	if what == "bridge" and not captain.is_empty():
		hurt_enemy(captain, 9999.0, captain.p)
		player.p = clear_spot(captain.p + Vector2(-28, 6))
	elif not cargo.is_empty():
		player.p = cargo[0].p + Vector2(-20, 34)
		for cg in cargo.slice(0, 3):
			tag_cargo(cg)
		for k in range(1200):
			step_bots(1.0 / 30.0)
			if bots.any(func(b): return str(b.carry) != ""):
				break
		for k in range(40):
			step_bots(1.0 / 30.0)
	cam = player.p

## What a stack to be stolen looks like.
func stack_model(cg: Dictionary) -> String:
	return CargoFx.hold_crate(str(cg.stash), str(cg.size))

## Bulk cargo on this site, from its own random stream so the rest of the
## layout doesn't change: salvage everywhere, contraband in bandit holds,
## crated corporate goods in guarded facilities.
func gen_cargo():
	if ship_mode:
		gen_ship_cargo()
		return
	_gen_loose()
	SiteRob.lay(self)

func _gen_loose():
	if SiteBeam.applies(self):
		return
	var cr := RandomNumberGenerator.new()
	cr.seed = int(mission.seed) * 31 + 7
	var tier := tier_n()
	var n := 1 + cr.randi() % 2 + (1 if bool(mission.get("illegal", false)) else 0)
	var hauled: Array = mission.get("hauled", []) if mission.get("hauled") is Array else []
	var used := {}
	# draw rooms until n stacks are placed (a draw that hits the start room or
	# a used room is redrawn; before v0.43 it was skipped, so an unlucky seed
	# left a site with no cargo at all)
	var tries := 0
	while cargo.size() < n and tries < 24:
		tries += 1
		var ri := cr.randi() % rooms.size()
		# a roll on the start room or a used one moves to the next free room
		# (it used to be dropped, so a site could come with no cargo at all)
		for step in range(rooms.size()):
			if ri != start_room and not used.has(ri):
				break
			ri = (ri + 1) % rooms.size()
		if ri == start_room or used.has(ri):
			continue
		used[ri] = true
		var r: Rect2i = rooms[ri]
		var p := Vector2((r.position.x + 1.3) * T, (r.end.y - 1.2) * T)
		var id := ""
		var fk := str(mission.foe)
		if fk == "guard":
			var gk: Array = ["cores", "meds", "parts", "textiles"]
			id = "goods:" + str(gk[cr.randi() % gk.size()])
		elif fk == "bandit" and cr.randf() < 0.45 and g.get("contraband") != null:
			var ck: Array = g.contraband.GOODS.keys()
			id = "illicit:" + str(ck[cr.randi() % ck.size()])
		else:
			var ri2: int = g.crafting.res_index(SALVAGE[cr.randi() % SALVAGE.size()]) if g.get("crafting") != null else 0
			id = "ore:%d" % maxi(0, ri2)
		var units := cr.randi_range(2, 4) + 2 * tier
		var cu := int(g.ship.CELL_UNITS) if g.get("ship") != null else 3
		var size := "1x1" if units <= cu else ("1x2" if units <= cu * 2 else "2x2")
		var idx := cargo.size()
		cargo.append({"i": idx, "p": p, "k": "cargo:" + id, "n": units, "size": size, "tagged": false, "gone": hauled.has(idx)})
		if not hauled.has(idx):
			# a cargo stack is waist-high cover: it halves fire and blocks
			# walking, but you (and the guards) can see and shoot over it
			covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))

## Ship mode: the ship's real load (mission.items) as stacks in the hold,
## in rows with an aisle between them. A big load packs more per stack.
func gen_ship_cargo():
	var items: Dictionary = mission.get("items", {})
	var spots: Array = []
	# the hold's floor either side of the centre aisle, clear of the hatch
	var aisle: float = (layout.cc + float(mw - layout.cols) * 0.5) if layout != null else -9.0
	for ri in hold_rooms:
		var r: Rect2i = rooms[ri]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var p := Vector2((x + 0.5) * T, (y + 0.55) * T)
				if absf(x + 0.5 - aisle) < 1.1 or p.distance_to(exit_p) < T * 2.5:
					continue
				if floor_at(p) and not blocked(p, 10.0):
					spots.append(p)
	if spots.is_empty() or items.is_empty():
		return
	var cu := int(g.ship.CELL_UNITS) if g.get("ship") != null else 3
	var per := cu * 2
	var total := 0
	var need := 0
	for k in items:
		total += int(items[k])
		need += int(ceil(float(items[k]) / float(per)))
	if need > spots.size():
		per = int(ceil(float(total) / float(maxi(1, spots.size() - items.size()))))
	var keys: Array = items.keys()
	keys.sort()
	var lots: Array = []
	for k in keys:
		var left := int(items[k])
		while left > 0 and lots.size() < spots.size():
			var units := mini(per, left)
			left -= units
			lots.append([str(k), units])
	# spread the stacks through the hold rather than packing the first row
	for i in range(lots.size()):
		var p := _stack_spot(spots, int(float(i) * float(spots.size()) / float(lots.size())))
		var units: int = lots[i][1]
		var size := "1x1" if units <= cu else ("1x2" if units <= cu * 2 else "2x2")
		cargo.append({"i": cargo.size(), "p": p, "k": "cargo:" + str(lots[i][0]), "n": units, "size": size, "tagged": false, "gone": false})
		covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))

## Where a stack goes: the spot at i, or on a drawn deck (whose doors aren't
## all on the aisle) the next one along that doesn't shut a way through.
func _stack_spot(spots: Array, i: int) -> Vector2:
	if layout == null or layout.drawn.is_empty():
		return spots[i]
	for k in range(mini(8, spots.size())):
		var p: Vector2 = spots[(i + k) % spots.size()]
		var box := Rect2(p - Vector2(9, 7), Vector2(18, 14))
		if not covers.any(func(c): return (c as Rect2).intersects(box)) and layout.leaves_way(covers + [box]):
			return p
	return spots[i]

## Room in your hold for a stack, after what's already tagged.
func tag_room(cg: Dictionary) -> int:
	if g.get("hold") == null:
		return 0
	var id := str(cg.k).substr(6)
	var pending := 0
	for c2 in cargo:
		if c2.tagged and not c2.gone and str(c2.k).substr(6).split(":")[0] == id.split(":")[0]:
			pending += int(c2.n)
	return g.hold.open_room(id) - pending

## You point, they carry: tag a stack and the next free robot fetches it.
func tag_cargo(cg: Dictionary) -> bool:
	if not cg.tagged and not cg.gone:
		SiteRob.split(self, cg)
	if cg.tagged or cg.gone or tag_room(cg) < int(cg.n):
		if not cg.tagged and not cg.gone:
			g.notify("No room in your hold for that", Color("#ff8a4a"))
		return false
	cg.tagged = true
	if cg.has("stash"):
		SiteRob.took(self)
	haul_jobs.append(cg)
	if bots.is_empty():
		spawn_bots()
	g.audio.play("tick", Vector2.ZERO)
	g.notify("Tagged: your loader robots are coming for it", Color("#56d8ff"))
	return true

## Where your robots come in and put things down (store_deck.gd: the loading lock).
func load_p() -> Vector2:
	return exit_p

func spawn_bots():
	var n := 2
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	if str(h.get("cls", "S")) in ["L", "XL", "C"]:
		n = 3
	for i in range(n):
		bots.append({"p": load_p() + Vector2(-14.0 + 14.0 * i, -T * 0.6), "home": load_p() + Vector2(-14.0 + 14.0 * i, -T * 0.4), "path": [],
			"job": {}, "carry": "", "face": PI * 0.5, "k": rng.randf() * 3.0, "wait": 0.6 * i, "stage": ""})

func path_to(a: Vector2, b: Vector2) -> Array:
	var ta := nav_cell(a)
	var tb := nav_cell(b)
	if astar != null:
		ta = open_cell(ta)
		tb = open_cell(tb)
	var pts: Array = Array(astar.get_point_path(ta, tb)) if astar != null and not astar.is_point_solid(ta) and not astar.is_point_solid(tb) else []
	pts.append(b)
	return pts

## A walking route round props and cover (walk_astar). Ends on a blocked
## tile snap to the nearest open one.
func foot_path(a: Vector2, b: Vector2) -> Array:
	if walk_astar == null:
		return path_to(a, b)
	var ta := open_tile(a)
	var tb := open_tile(b)
	if ta.x < 0 or tb.x < 0:
		return path_to(a, b)
	var pts: Array = Array(walk_astar.get_point_path(ta, tb))
	if pts.is_empty():
		return path_to(a, b)
	pts.append(b)
	return pts

func open_tile(p: Vector2) -> Vector2i:
	var t0 := nav_cell(p)
	var n := nav_size()
	if not walk_astar.is_point_solid(t0):
		return t0
	for r in range(1, 4):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := t0 + Vector2i(dx, dy)
				if c.x < 0 or c.y < 0 or c.x >= n.x or c.y >= n.y or walk_astar.is_point_solid(c):
					continue
				var d := nav_centre(c).distance_to(p)
				if d < bd:
					bd = d
					best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## The nearest open nav cell to c (a body beside a crate can stand in a cell
## the crate half fills).
func open_cell(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 3):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return c

## Crates being fetched or waiting for a robot.
func hauling() -> int:
	var n := haul_jobs.size()
	for b in bots:
		if not (b.job as Dictionary).is_empty():
			n += 1
	return n

func step_bots(dt: float):
	for b in bots:
		b.k = float(b.k) + dt
		CargoFx.step_bot(b, dt, float(b.wait) <= 0.0 and not (b.path as Array).is_empty())
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if (b.path as Array).is_empty():
			if (b.job as Dictionary).is_empty():
				if not haul_jobs.is_empty():
					b.job = haul_jobs.pop_front()
					b.stage = "fetch"
					b.path = path_to(b.p, b.job.p + Vector2(0, 12))
				elif b.p.distance_to(b.home) > 3.0:
					b.path = path_to(b.p, b.home)
			continue
		var to: Vector2 = b.path[0]
		var d: Vector2 = to - b.p
		var stp := BOT_SPEED * dt
		if d.length() <= stp:
			b.p = to
			b.path.pop_front()
			if (b.path as Array).is_empty():
				bot_arrived(b)
		else:
			b.p = b.p + d.normalized() * stp
			b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))

func bot_arrived(b: Dictionary):
	var j: Dictionary = b.job
	if j.is_empty():
		return
	if b.stage == "fetch":
		# lift the crate onto its back and head for the airlock
		b.stage = "deliver"
		CargoFx.bot_take(b, str(j.size), j.p)
		b.wait = 0.5
		j.gone = true
		for i in range(covers.size() - 1, -1, -1):
			if (covers[i] as Rect2).has_point(j.p):
				covers.remove_at(i)
		b.path = path_to(b.p, load_p() + Vector2(0, -T * 0.6))
		g.audio.play("clamp", Vector2.ZERO, -8.0)
	else:
		var id := str(j.k).substr(6)
		var put: int = g.hold.load_units(id, int(j.n))
		if j.has("stash"):
			SiteRob.stowed(self, j, put)
		else:
			if not mission.get("hauled") is Array:
				mission["hauled"] = []
			mission.hauled.append(int(j.i))
		var nm: String = g.hold.item_info(id).name
		if put > 0:
			g.notify("Loader robot stowed %d %s in your hold" % [put, nm], Color("#56d8ff"))
			loot_log.append("%d %s" % [put, nm])
			# v0.48: what comes off a boarded ship leaves its load, and a
			# heist counts it
			if ship_mode:
				took[id] = int(took.get(id, 0)) + put
				if int(mission.get("job", -1)) >= 0 and g.get("merc") != null:
					g.merc.on_hauled(int(mission.job), put)
		if put < int(j.n):
			g.notify("Hold full: %d %s left on the dock" % [int(j.n) - put, nm], Color("#ff8a4a"))
		CargoFx.bot_put(b, b.p + Vector2.from_angle(float(b.face)) * CargoFx.BOT_GRIP, float(b.face))
		b.job = {}
		b.stage = ""
		b.wait = 0.4
		b.path = []

## Relic gear only vaults and bosses carry (v0.35: as items to take).
func vault_loot() -> Array:
	var its: Array = []
	var pool := [["helmet", "bounty"], ["helmet", "relic"], ["torso", "stealth"]]
	var pick: Array = pool[rng.randi() % pool.size()]
	if g.personal.owns(pick[0], pick[1]):
		var gk: String = ["rifle", "smg", "shotgun", "machpistol"][rng.randi() % 4]
		its.append({"k": GunMods.found("gun:%s:3" % gk, rng), "n": 1})
		loot_log.append("Relic " + str(g.personal.WEAPONS[gk].name))
	else:
		its.append({"k": "suit:%s:%s" % [pick[0], pick[1]], "n": 1})
		loot_log.append(str(g.personal.info(pick[0], pick[1]).get("name", pick[1])))
	its.append({"k": "relic", "n": rng.randi_range(1, 2)})
	# v0.26: vaults hold crafting blueprints too
	if g.get("crafting") != null:
		var bk: String = g.crafting.roll("vault", int(mission.tier) + 1)
		if bk != "":
			loot_log.append(str(g.crafting.bp(bk).name) + " blueprint")
	return SiteOffer.share(self, its)

## Things you drop here lie on the site's floor while you're on it
## (floor_items.gd).
func floor_area() -> String:
	return "site:%s" % str(mission.get("id", get_instance_id()))

func _exit_tree():
	if g != null and g.get("dropped") != null:
		g.dropped.left(floor_area())
	_keep_won()

## What a boss you can't fight again had and you left lying goes to your base (careers/once.gd).
func _keep_won():
	if g == null or g.get("once") == null:
		return
	for d in drops:
		if not d.has("box"):
			g.once.rescue(d.items)
	var h = get("giant")                  # a giant beast nobody cut up (surface.gd)
	if h != null and bool(h.terms.get("done", false)) and not bool(h.terms.get("taken", false)):
		h.terms.taken = true
		g.once.rescue(g.giants.loot(h.terms))

func leave():
	if leaving:
		return
	close_loot()
	SiteOffer.leaving(self)
	var left := hauling()
	if left > 0:
		g.notify("%d tagged crate%s left behind" % [left, "" if left == 1 else "s"], Color("#ff8a4a"))
	var note := ""
	if g.get("roles") != null:
		g.roles.squad_back(allies, objective.done)
		g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	if ship_mode:
		finish_ship(false)
	elif mission.get("stray", false):
		pass                                     # nobody sent you (careers/strongholds.gd)
	elif objective.done:
		if not loot_log.is_empty():
			note = " · loot: " + ", ".join(loot_log.slice(0, 4))
		g.ground.complete(note)
	leaving = true
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "UNDOCKING" if fin.is_empty() else "POD AWAY", "exit_sub": str(mission.site)})

# ------------------------------------------------------------- light

## v0.153 cosy interiors (src/art/interior_light.gd): the site's look
## (light_mood()) and a light map painted once: a pool under every lamp in
## the lamp's colour (lamp_light()) and a faint glow along the foot of
## every wall (edge_light()), plus anything a kind of site adds
## (paint_light()). Boarded ships run on warm cabin lamps with the odd red
## emergency light and cyan wall strips; other sites on worn warm lamps.
func relight():
	InteriorLight.mood(vox.material, light_mood())
	var lm := InteriorLight.Map.new(Rect2(-40, -60, mw * T + 80, mh * T + 100), 10.0)
	for i in range(lamps.size()):
		var lc: Array = duel.light(CrewSite.lamp(self, lamp_light(i, lamps[i]), lamps[i]), lamps[i])
		if not lc.is_empty():
			lm.pool(lamps[i], T * float(lc[2]), lc[0], float(lc[1]))
	# rooms the lamps leave dark get a dim pool every few tiles, so no room
	# is one flat shade
	for ri in range(rooms.size()):
		var rr: Rect2i = rooms[ri]
		var nx := maxi(1, roundi(rr.size.x / 6.0))
		var ny := maxi(1, roundi(rr.size.y / 6.0))
		for i in range(nx):
			for j in range(ny):
				var p := (Vector2(rr.position) + Vector2(rr.size) * Vector2((i + 0.5) / nx, (j + 0.5) / ny)) * T
				if lm.at(p).get_luminance() < 0.25:
					var lc: Array = duel.light(CrewSite.lamp(self, lamp_light(i + j + ri, p), p), p)
					if not lc.is_empty():
						lm.pool(p, T * 2.8, lc[0], float(lc[1]) * 0.7)
	var dirs := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	var dark_now: bool = blackout > 0.0 or life is SiteLife and life.out()      # somebody pulled the breaker
	for q in tiles if not dark_now else {}:
		var ec: Array = edge_light(q)
		if ec.is_empty():
			continue
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		for d in dirs:
			if not tiles.has(q + d):
				var e := c + Vector2(d) * T * 0.42
				var along := Vector2(-d.y, d.x) * T * 0.5
				lm.strip(e - along, e + along, T * 0.55, ec[0], float(ec[1]))
	if not dark_now:
		paint_light(lm)
		if sdepth != null:
			sdepth.paint(lm)
	if layout != null:
		layout.lit = true
	lmap = lm
	lm.apply(vox.material)
	baked_scale = Vector2.ZERO       # the floor is a picture with its light in it: a new one

## Missions pass 2: each kind of site has its own look. The site's theme
## (site_layout.gd) picks the mood: a deserted station is cold and nearly
## dark, a corporate facility clean and bright, a bunker low and harsh, an
## outpost floodlit, a cave hideout black rock under strung lanterns.
const THEME_MOOD := {"derelict": "deserted", "facility": "facility", "bunker": "bunker", "outpost": "outpost", "cave": "cave", "lab": "atelier", "dock": "outpost", "range": "facility"}
## Wall and fitting tint per theme (the rust slot): rust-brown wrecks, pale
## corporate panels, olive military, frontier orange-grey, dark rock.
const THEME_TINT := {"derelict": Color("#5a4a40"), "facility": Color("#8c96a4"), "bunker": Color("#4d5238"),
	"outpost": Color("#6e5a48"), "cave": Color("#4a3f38"), "lab": Color("#8a7a66"), "dock": Color("#5f5f66"), "range": Color("#8a7a66")}

func theme() -> String:
	return "ship" if ship_mode else str(plan.get("theme", "derelict"))

## The air of a site (art/air.gd), by the light it lies in: it follows when
## the power comes back or the alarm goes up.
const AIRS := {
	"deserted": {"haze": 0.34, "haze_col": Color(0.7, 0.85, 1.0), "motes": 1.2, "edge": 0.5, "wet": 0.25},
	"restored": {"haze": 0.24, "haze_col": Color(1.0, 0.86, 0.66), "motes": 0.9, "edge": 0.3, "wet": 0.25},
	"facility": {"haze": 0.16, "haze_col": Color(0.85, 0.95, 1.0), "motes": 0.3, "edge": 0.3, "wet": 0.45},
	"bunker": {"haze": 0.3, "haze_col": Color(1.0, 0.86, 0.6), "motes": 0.9, "edge": 0.44, "wet": 0.1},
	"outpost": {"haze": 0.24, "haze_col": Color(1.0, 0.84, 0.62), "motes": 0.8, "edge": 0.34, "wet": 0.05},
	"cave": {"haze": 0.36, "haze_col": Color(1.0, 0.8, 0.56), "motes": 1.0, "edge": 0.52, "wet": 0.35},
	"atelier": {"haze": 0.16, "haze_col": Color(1.0, 0.92, 0.8), "motes": 0.5, "edge": 0.28, "wet": 0.3},
	"boarded": {"haze": 0.26, "haze_col": Color(1.0, 0.82, 0.7), "motes": 0.8, "edge": 0.4, "wet": 0.15},
	"lockdown": {"haze": 0.4, "haze_col": Color(1.0, 0.45, 0.4), "motes": 0.8, "edge": 0.46, "wet": 0.3}}

## Hulls and stations adrift have the system's sky round them.
func air_sky() -> Dictionary:
	if sdepth == null or sdepth.sky == null:
		return {}
	return {"dark": 0.4, "hide": [sdepth.sky]}

func air_mood() -> Dictionary:
	return AIRS.get(light_mood(), {})

func light_mood() -> String:
	if blackout > 0.0:
		return "deserted"        # a mini boss put the lights out (ringleaders.gd)
	if CrewSite.mood(self) != "":
		return CrewSite.mood(self)
	if theme() == "facility" and life is SiteLife and life.out():
		return "deserted"        # somebody pulled the company's breaker (site_shift.gd)
	if theme() == "derelict" and powered():
		return "restored"        # the power's back: lamps lit (site_power.gd)
	if DeadShip.applies(self):
		return "deserted"
	if ship_mode and (SiteBreach.alarmed(self) or SiteFinale.alarmed(self)):
		return "lockdown"        # the self-destruct is counting down (site_breach.gd)
	if theme() == "facility" and SiteStealth.alarmed(self):
		return "lockdown"        # the alarm is up: red emergency light (site_stealth.gd)
	return "boarded" if ship_mode else str(THEME_MOOD.get(theme(), "derelict"))

## A deserted station with its breaker thrown (site_power.gd).
func powered() -> bool:
	return SitePower.on(self)

## A lamp that is dying and flickers (deserted stations: one in four).
func _dying(p: Vector2) -> bool:
	return theme() == "derelict" and not powered() and absi(int(p.x / T) * 7 + int(p.y / T) * 13) % 4 == 0

## [colour, strength, radius in tiles] of lamp i ([] = dark).
func lamp_light(i: int, p: Vector2) -> Array:
	if blackout > 0.0:
		return [InteriorLight.RED, 0.45, 2.4] if i % 3 == 0 else []      # ringleaders.gd
	return life.lamp(_lamp_light(i, p), p) if life is SiteLife else _lamp_light(i, p)

func _lamp_light(i: int, p: Vector2) -> Array:
	if art() != null and theme() != "derelict":
		return art().lamp_at(p)          # company sites and outposts have their power
	match theme():
		"ship":
			if DeadShip.applies(self):
				return [InteriorLight.RED, 0.45, 2.6] if i % 4 == 2 else ([InteriorLight.COLD, 0.35, 2.6] if i % 2 == 0 else [])
			# breaching: the ship's crew have hit the alarms
			return [InteriorLight.RED, 0.8, 3.2] if i % 3 == 2 else [InteriorLight.WARM, 0.7, 3.2]
		"derelict":
			if powered() and art() != null:
				return art().lamp_at(p)      # the place as it was: its own lamps
			if powered():
				# the breaker's thrown: cold work light, an emergency red now and then
				return [InteriorLight.RED, 0.55, 2.8] if i % 5 == 4 else ([InteriorLight.COLD, 0.85, 3.8] if i % 2 == 0 else [InteriorLight.WHITE, 0.7, 3.4])
			# the power's long gone: most lamps dead, the rest cold and failing
			if _dying(p):
				return [InteriorLight.COLD, 0.25, 2.6]      # the flicker is live (live_lamp())
			if i % 3 == 1:
				return []
			return [InteriorLight.COLD, 0.55, 3.2] if i % 2 == 0 else [InteriorLight.WARM, 0.4, 2.8]
		"facility":
			return [InteriorLight.WHITE, 0.95, 4.2]
		"bunker":
			return [InteriorLight.SODIUM, 0.95, 3.0] if i % 4 != 3 else [InteriorLight.RED, 0.75, 2.8]
		"outpost":
			return [InteriorLight.SOFT, 1.0, 4.4] if i % 2 == 0 else [InteriorLight.HAZARD, 0.8, 3.6]
		"cave":
			# only some caverns keep their lanterns (site_dark.gd)
			return [InteriorLight.LANTERN, 0.95, 2.8] if SiteDark.lit(self, p) else []
	# one lamp in five has failed: darker gaps between the pools
	if i % 5 == 4:
		return [InteriorLight.WARM, 0.25, 2.4]
	return [InteriorLight.WARM, 0.85, 3.8] if i % 2 == 0 else [InteriorLight.SOFT, 0.75, 3.8]

## [colour, strength] of the glow along floor tile q's walls ([] = none).
func edge_light(_q: Vector2i) -> Array:
	match theme():
		"ship":
			return [InteriorLight.RED, 0.22]
		"derelict":
			return [InteriorLight.COLD, 0.16 if powered() else 0.06]
		"facility":
			return [InteriorLight.CYAN, 0.32]
		"bunker":
			return [InteriorLight.TACTICAL, 0.08]
		"outpost":
			return [InteriorLight.HAZARD, 0.1]
		"cave":
			return []
	return [InteriorLight.TEAL, 0.1]

## What a theme adds over the lamps: starlight through the breaches of a
## deserted station, red alarm bars at a bunker's doors, a facility's lit
## corridor ceilings, floodlit outpost yards, a cave's lantern string down
## every tunnel and patches of glowing fungus.
func paint_light(lm):
	var th := theme()
	if th == "ship":
		SiteBreach.paint(self, lm)
		SiteFinale.paint(self, lm)
		return
	if plan.is_empty():
		return
	var lr := RandomNumberGenerator.new()
	lr.seed = int(mission.get("seed", 7)) ^ 0x5eed
	var in_room := {}
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				in_room[Vector2i(x, y)] = true
	match th:
		"derelict":
			SitePower.paint(self, lm)
			# the torn ends of the blown-out ring: starlight pours in there
			for q in plan.get("breaches", []):
				lm.pool((q as Vector2) * T, T * 3.2, InteriorLight.COLD, 1.2)
			# hull breaches: a few cold shafts of starlight
			for i in range(rooms.size()):
				if i != start_room and lr.randf() < 0.55:
					var rr: Rect2i = rooms[i]
					var p := (Vector2(rr.position) + Vector2(lr.randf_range(1, rr.size.x - 1), lr.randf_range(1, rr.size.y - 1))) * T
					lm.pool(p, T * 2.4, InteriorLight.COLD, 1.0)
		"bunker":
			SiteBunker.paint(self, lm)
			for dc in plan.get("doors", []):
				var p := (Vector2(dc) + Vector2(0.5, 0.5)) * T
				lm.pool(p, T * 1.6, InteriorLight.RED, 0.5)
		"lab":
			SiteBeam.paint(self, lm)
		"facility", "cave":
			SiteStealth.paint(self, lm)
			# corridors: lit ceiling strips (facility), a lantern every few
			# tiles (cave)
			var n := 0
			for q in tiles:
				if in_room.has(q):
					continue
				n += 1
				var step := 5 if th == "facility" else 11
				if (q.x + q.y * 3) % step == 0 and (th != "cave" or SiteDark.lit(self, (Vector2(q) + Vector2(0.5, 0.5)) * T)):
					var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
					if th == "facility":
						lm.pool(p, T * 2.2, InteriorLight.WHITE, 0.45)
					else:
						lm.pool(p, T * 1.7, InteriorLight.LANTERN, 0.5)
			if th == "cave":
				for i in range(rooms.size()):
					if lr.randf() < 0.6:
						var rr: Rect2i = rooms[i]
						var p := (Vector2(rr.position) + Vector2(lr.randf_range(1, rr.size.x - 1), lr.randf_range(1, rr.size.y - 1))) * T
						lm.pool(p, T * 1.5, InteriorLight.GLOW, 0.38)
		"outpost":
			for i in range(rooms.size()):
				if site_kind(i) == "yard":
					lm.pool(room_centre(i), T * 6.0, InteriorLight.SOFT, 0.6)

# ------------------------------------------------------------- draw

func visible_at(p: Vector2, r: float) -> bool:
	return view_rect.grow(r).has_point(p)

## A room lamp's colour at p, its strength in alpha (prison.gd colours its
## tunnels, cell block and old workings apart).
func lamp_col(p: Vector2) -> Color:
	if _dying(p):
		# a failing tube: mostly off, catching now and then
		var f := 0.5 + 0.5 * sin(t * 13.0 + p.x * 0.31) * sin(t * 2.3 + p.y * 0.17)
		return Color(InteriorLight.COLD.r, InteriorLight.COLD.g, InteriorLight.COLD.b, 0.9 * f * f)
	return Color(1.0, 0.75, 0.55, 0.7)

## Is this lamp drawn live as well as in the light map (it changes)?
func live_lamp(p: Vector2) -> bool:
	return _dying(p)

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func draw_statics(v):
	if layout != null:
		layout.draw_statics(v)
	if sdepth != null:
		sdepth.draw_fixed(v)
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])

## Ship mode: what the floorplan's draw_live wants of its room (no gear on
## show: it isn't your ship).
class LayoutView:
	var g = null
	var d
	func _init(owner):
		d = owner
	func visible_at(p: Vector2, r: float, _z := 0.0) -> bool:
		return d.visible_at(p, r)

var layout_view = null

func draw_room(v):
	SiteDark.lights(self, v)        # the suit light's beam first, so it gets light slots
	GunMods.eye(self, v)
	if layout != null:
		if layout_view == null:
			layout_view = LayoutView.new(self)
		layout.draw_live(v, layout_view)
	for pr in props:             # a hand-drawn site's pieces carry a scale and a reach too
		if visible_at(pr[1], 60.0 if pr.size() < 8 else pr[7]):
			v.put(pr[0], pr[1], pr[2], 1.0 if pr.size() < 8 else pr[6], tint(pr[3]), pr[4], pr[5])
	if g.get("dropped") != null:
		g.dropped.draw(v, floor_area(), deck_z, near.get("it") if near is Dictionary else null, visible_at)
	SiteBeasts.show(self, v)
	for d in drops:
		if d.has("an"):
			continue                      # an animal's body (site_beasts.gd)
		if visible_at(d.p, 30.0) and not (d.items as Array).is_empty():
			var hl := 0.3 if near is Dictionary and near.get("d") == d else 0.0
			if d.kind == "box":
				v.put("vx_int_body_box", d.p, 0.0, 1.0, Color(0, 0, hl, 1), deck_z, d.p.y)
				v.add_light(d.p, 14.0, 60.0, Color(0.3, 1.0, 0.9), 0.7 + 0.3 * sin(t * 3.0))
			else:
				v.put("vx_int_loot_drop", d.p + Vector2(10, 7), 0.5, 0.65, Color(0, 0, hl, 1), deck_z, d.p.y - 2.0)
				var best := CrateLoot.glow_of(d.items)
				if best >= Rarity.EPIC:
					Rarity.light(v, d.p, deck_z + 12.0, best, t)
				else:
					v.add_light(d.p, 10.0, 34.0, Color(1.0, 0.75, 0.3), 0.45)
	for cg in cargo:
		if not cg.gone and visible_at(cg.p, 30.0):
			var hl2 := 0.3 if near is Dictionary and near.get("cg") == cg else 0.0
			if cg.has("stash"):
				v.put(stack_model(cg), cg.p, 0.0, 1.0, CargoFx.tint(str(cg.stash), hl2), deck_z, cg.p.y)
			else:
				v.put("vx_int_crate_" + str(cg.size), cg.p, 0.0, 1.0, Color(float(RUST_SLOT) / 255.0, 0, hl2, 1), deck_z, cg.p.y)
			if cg.tagged:
				v.put("vx_act_tag", cg.p, t * 1.8, 0.7, Color(0, 0, 0, 1), deck_z + 26.0 + sin(t * 4.0) * 1.5, cg.p.y + 0.3)
				v.add_light(cg.p, 18.0, 40.0, Color(0.35, 0.9, 1.0), 0.7)
	for b in bots:
		if visible_at(b.p, 30.0):
			CargoFx.draw_bot(v, b, Color(float(SITE_SLOT) / 255.0, 0, 0, 1), Color(float(RUST_SLOT) / 255.0, 0, 0, 1),
				deck_z + (absf(sin(float(b.k) * 9.0)) * 0.3 if not (b.path as Array).is_empty() else 0.0))
	for c in crates:
		if visible_at(c.p, 40.0):
			v.put(acts.crate_model(c), c.p, 0.0, 1.0 if not c.rare else 1.4, Color(0, 0, 0.3 if near is Dictionary and near.get("c") == c else 0.0, 1), deck_z, c.p.y)
			if not c.open:
				v.add_light(c.p, 20.0 + floor_rise(c.p), 50.0, Color(1.0, 0.8, 0.3) if not c.rare else Color(0.8, 0.4, 1.0), 0.6)
			else:
				Rarity.light(v, c.p, deck_z + 16.0, CrateLoot.glow_of(c.get("items", [])), t)
	var own := CrewSite.draw(self, v)
	if str(objective.kind) == "core" and not objective.taken and not own:
		v.put("vx_int_pedestal", objective.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, objective.p.y)
		if v.has_sprite("vx_holo_range"):
			v.put("vx_holo_range", objective.p, t * 1.5, 0.8, Color(0, 0, 0, 1), 14.0 + sin(t * 2.0) * 1.5, objective.p.y + 0.2)
		v.add_light(objective.p, 20.0, 80.0, Color(0.4, 0.9, 1.0), 1.0)
	if str(objective.kind) == "vault":
		v.put("vx_int_loot_crate_rare", objective.p, 0.0, 2.0, Color(0, 0, 0, 1), 0.0, objective.p.y)
		if not objective.taken:
			v.add_light(objective.p, 24.0, 90.0, Color(0.8, 0.4, 1.0), 1.0)
	for c in objective.get("charges", []) if not own else []:
		if visible_at(c.p, 40.0):
			v.put("vx_int_pedestal", c.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, c.p.y)
			var blink := 0.5 + 0.5 * float(int(t * 4.0) % 2)
			if c.set:
				v.put("vx_bk_charge", c.p + Vector2(0, 6), 0.0, 1.0, Color(0, 0, 0, 1), 6.0, c.p.y + 0.3)
			v.add_light(c.p, 18.0, 70.0, Color(1.0, 0.25, 0.15) if c.set else Color(1.0, 0.75, 0.3), blink if c.set else 0.8)
	if str(objective.kind) == "escort":
		v.put("vx_int_pedestal", objective.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, objective.p.y)
		v.add_light(objective.p, 20.0, 80.0, Color(0.4, 1.0, 0.6) if str(objective.stage) != "lead" else Color(0.4, 0.8, 1.0), 0.9)
	if pod_p != Vector2.INF and visible_at(pod_p, 60.0):
		if theme() == "cave":
			# a cave's back exit: a crack in the rock, cold air blowing in
			v.add_light(pod_p, 30.0, 90.0, Color(0.6, 0.8, 1.0), 0.6 + 0.4 * sin(t * 4.0))
		else:
			v.put("vx_int_bulkhead", pod_p + Vector2(0, -T * 0.6), 0.0, 1.0, tint(SITE_SLOT), 0.0, pod_p.y - T * 0.5)
			v.add_light(pod_p, 30.0, 90.0, Color(1.0, 0.3, 0.2), 0.5 + 0.5 * sin(t * 4.0))
	for h in hostages:
		if visible_at(h.p, 30.0) and not h.get("carried", false):
			acts.person(v, h, 0.0, h.p.y + 0.1, not h.following and not h.get("lame", false), Color(0, 0, 0, 1), h.get("lame", false))
	if not vip.is_empty() and not vip.dead and visible_at(vip.p, 30.0):
		acts.person(v, vip, 0.0, vip.p.y + 0.1, false, Color(0, 0, 0.6 * float(vip.get("hurt", 0.0)), 1))
		v.add_light(vip.p, 20.0, 40.0, Color(1.0, 0.8, 0.3), 0.5)
	SiteTwist.draw(self, v)
	SiteRun.draw(self, v)
	SiteBeam.draw(self, v)
	SitePower.draw(self, v)
	SiteBreach.draw(self, v)
	DeadShip.draw(self, v)
	SiteFinale.draw(self, v)
	SiteStealth.draw(self, v)
	doorways.draw(v)
	SiteBunker.draw(self, v)
	rides.draw(v)
	SiteOffer.draw(self, v)
	if life is SiteLife:
		life.draw_place(v)
	if home_folk != null:
		home_folk.draw(v)
	duel.draw(v)
	for e in enemies:
		if not e.dead and visible_at(e.p, 30.0):
			draw_enemy(v, e)
	for nd in nades:
		if visible_at(nd.p, 20.0):
			v.put(Boosts.model(str(nd.kind)), nd.p, float(nd.t) * 9.0, 1.0, Color(0, 0, 0, 1), ground_lift(nd.p) + nade_z(nd), nd.p.y + 0.2)
			if float(nd.t) >= float(nd.fly):
				v.add_light(nd.p, ground_lift(nd.p) + 4.0, 26.0, Color(1.0, 0.25, 0.15), 0.5 + 0.5 * float(int(t * 10.0) % 2))
	for b in blasts:
		v.add_light(b.p, ground_lift(b.p) + 16.0, float(b.r) * 2.2, Color(1.0, 0.65, 0.3), float(b.t) * 3.0)
	draw_booms(v)
	if not crew.is_empty() and not crew.get("carried", false):
		acts.person(v, crew, 0.0, crew.p.y + 0.1, not crew.following and not crew.get("lame", false), Color(0, 0, 0, 1), crew.get("lame", false))
	for a in allies:
		if visible_at(a.p, 30.0):
			draw_ally(v, a)
	if might.under():
		pass
	elif not dead:
		var pose := player_pose()
		var lift := deck_z + player_bob(pose)
		rolls.draw(v)
		var n0: int = v.queue.size()
		g.personal.draw(v, player.p, acts.face(float(player.face)), lift, vaults.order(player.p.y) + 0.1, pose, player_look(), feel.your_kick(), acts.spin(), acts.joints(pose))
		duel.mine(v, n0)
	else:
		g.personal.draw(v, player.p, float(player.face), deck_z, player.p.y + 0.1, "act:work1:kneel", player_look())
	pair.draw(v)
	might.draw(v)
	feel.draw(v)
	acts.draw(v)
	wits.draw(v)
	glimmer.draw(v)
	sprig.draw(v)
	acts.draw_shots(v, GUN_H)
	# lights (the lamps themselves are in the light map, relight(); a kind
	# of site can keep some live, live_lamp(), such as flickering ones)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(6, ls.size())):
		if lmap == null or live_lamp(ls[i]):
			var lc := lamp_col(ls[i])
			v.add_light(ls[i], 50.0, 200.0, Color(lc.r, lc.g, lc.b), lc.a)
	v.add_light(player.p, 30.0 + floor_rise(player.p), 120.0, Color(0.7, 0.85, 1.0), (0.5 if lmap == null else 0.3) * SiteDark.glow(self))
	v.add_light(exit_p, 30.0 + floor_rise(exit_p), 90.0, Color(0.4, 1.0, 0.6) if objective.done else Color(0.4, 0.8, 1.0), 0.9)
	var nb := 0
	for b in bullets:
		if b.get("nade", false):
			continue                           # lobbed ones light themselves (gun_tricks.gd)
		if nb < 10 and visible_at(b.p, 20.0):
			v.add_light(b.p, GUN_H + floor_rise(b.p), 40.0, b.col, 0.8)
			nb += 1
	for f in flashes:
		v.add_light(f.p, GUN_H + deck_z + floor_rise(f.p), float(f.size) * 9.0, f.col, 1.4 * float(f.t) / float(f.t0))

func draw_ally(v, a: Dictionary):
	acts.person(v, a, deck_z, a.p.y + 0.1)

## How high the floor itself is at p, where floors differ: everything the
## voxel layer draws there is lifted by it (site_depth.gd rise()).
func floor_rise(_p: Vector2) -> float:
	return 0.0

## Height of the ground at p (flat in a station; terraces on a planet; a
## ship's deck slab in ship mode).
func ground_lift(_p: Vector2) -> float:
	return deck_z

## One enemy: its faction's model and pose, plus what its type carries
## (the heavy's shield, a husk's carapace, the sniper's scope light) or a
## combat drone hovering in its place.
func draw_enemy(v, e: Dictionary):
	if duel.owns(e):
		return                             # duel.gd draws it
	if not tackles.draw(v, e, draw_up.bind(v, e)):
		draw_up(v, e)

func draw_up(v, e: Dictionary):
	var z := ground_lift(e.p)
	var tn := Color(0, 0, 0.6 * float(e.hit), 1)
	var role := str(e.get("role", ""))
	if role == "turret":
		if e.get("emplace", false):
			SiteBunker.draw_gun(self, v, e)
		else:
			SitePower.draw_turret(self, v, e)
		return
	if role == "drone" and str(e.get("co", "")) == "":
		var bob := sin(t * 5.0 + float(e.room)) * 1.5
		v.put("vx_foot_drone", e.p, e.face, 1.0, tn, z + DRONE_Z + bob, e.p.y + 0.15)
		v.add_light(e.p, z + DRONE_Z - 2.0, 30.0, Color(1.0, 0.3, 0.2), 0.6)
		return
	if Cast.fight(v, e, z):              # someone out of the stories, as they always look
		return
	if acts.gave_up(v, e, tn, z):
		return
	if brood.draw(v, e, z, tn) or robots.draw(v, e, z, tn) or wreckers.draw(v, e, z, tn) or company.draw(v, e, z, tn):
		return
	if life != null and life.draw(v, e, tn, z):
		return
	z += brood.rise_z(e)
	if e.get("asleep", false):
		SiteRun.draw_asleep(self, v, e, z, tn)
		return
	if e.has("outfit"):
		g.bosses.draw(v, e, z)       # a named boss, in the armour they carry (bosses.gd)
		return
	var sc := Acts.size_of(e)
	var fk := FoeLook.crew_of(str(e.get("model", foe.model)))
	FoeLook.draw(v, e, fk, sc, tn, z, e.p.y + 0.1)
	if role == "heavy" and fk != "husk":
		var up: bool = float(e.get("shield_down", 0.0)) <= 0.0 and float(e.get("stagger", 0.0)) <= 0.0
		var sp: Vector2 = e.p + Vector2.from_angle(float(e.face) + (0.0 if up else 1.2)) * 10.0
		v.put("vx_foot_shield_" + fk, sp, float(e.face) + (0.0 if up else 1.2), 1.0, tn, z + (0.0 if up else 2.0), sp.y + 0.12 if up else e.p.y + 0.05)
	elif role == "sniper":
		var mz: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 10.0
		v.add_light(mz, z + GUN_H, 18.0 + 30.0 * float(e.get("snipe", 0.0) > 0.0), Color(1.0, 0.2, 0.3), 0.5 + 0.5 * float(e.get("snipe", 0.0) > 0.0))

## Blasts as 3D fireballs standing on the floor, and their pressure waves.
func draw_booms(v):
	brood.draw_bits(v)
	robots.draw_bits(v)
	wreckers.draw_bits(v)
	company.draw_bits(v)
	draw_boosts(v)
	g.highs.draw(self, v)
	for s in sparks:
		if visible_at(s.p, 20.0):
			acts.spark(v, s)
	for b in booms:
		if visible_at(b.p, float(b.r) * 1.5):
			var u := float(b.t) / BOOM_T
			var r := float(b.r) * 0.62
			if not gfx.draw_boom(v, b, u):
				Blasts.fire(v, b.p, u, r, float(b.a), ground_lift(b.p) + r * (0.55 + 0.5 * u), b.p.y + r * 0.6)

## Smoke clouds, the shock grenade's burst and what it leaves on the
## stunned, a shield cell's flash.
func draw_boosts(v):
	thrown.draw(v)
	for s in smokes:
		if not visible_at(s.p, Boosts.SMOKE_R + 20.0):
			continue
		var age := float(s.t)
		var fade := clampf((Boosts.SMOKE_T - age) / 1.2, 0.0, 1.0)
		for i in range(19):
			var ring := 0 if i == 0 else (1 if i < 7 else 2)
			var out: float = float([0.0, 0.42, 0.82][ring]) * Boosts.SMOKE_R * minf(1.0, age * 2.2)
			var a := float(s.a) + i * TAU / (6.0 if ring == 1 else 12.0) + ring * 0.4 + age * 0.06
			var p: Vector2 = s.p + Vector2.from_angle(a) * out
			var k := 0.5 + 0.5 * sin(age * 0.9 + i * 2.1)
			v.put("vx_act_smoke_%d" % clampi(int((1.0 - fade) * 4.0), 0, 4), p, a + age * 0.2, (2.1 + 0.4 * k) * minf(1.0, 0.3 + age * 2.0), Color(0, 0, 0, 1),
				ground_lift(p) + 9.0 + 5.0 * k + (8.0 if ring == 0 else 0.0), p.y + 14.0)
	for q in pulses:
		if not visible_at(q.p, float(q.r)):
			continue
		var u := float(q.t) / PULSE_T
		var z := ground_lift(q.p) + 12.0
		var hexed: bool = str(q.kind) == "hex"       # a cursed death (gun_tricks.gd)
		var col: Color = v.energy(HEX_COL if hexed else SHOCK_COL, 0.15)
		if str(q.kind) == "cell":
			Energy.shell(v, player.p, 16.0 + 6.0 * u, col, t, z, player.p.y + 8.0)
		else:
			Energy.orb(v, q.p, 16.0 * (1.0 - u), col, t, z, q.p.y + 8.0)
			for i in range(8):
				var a := i * TAU / 8.0 + float(int(t * 16.0)) * 0.9
				var b: Vector2 = q.p + Vector2.from_angle(a) * float(q.r) * minf(1.0, 0.35 + u * 1.6)
				Energy.bolt(v, q.p, b, col, i * 13 + int(t * 16.0), 0.5, z, 0.0, b.y + 8.0, ground_lift(b) + 3.0)
		v.add_light(q.p, z + 10.0, float(q.r) * 2.4, Color(0.6, 0.35, 1.0) if hexed else Color(0.4, 0.75, 1.0), 2.4 * (1.0 - u))
	for e in enemies:
		if not e.dead and float(e.get("shocked", 0.0)) > 0.0 and visible_at(e.p, 30.0):
			var z2 := ground_lift(e.p)
			for i in range(2):
				var a2 := float(int(t * 12.0) * 5 + i * 3 + int(e.n))
				var o := Vector2.from_angle(a2) * 9.0
				Energy.bolt(v, e.p + o, e.p - o, v.energy(SHOCK_COL, 0.15), int(t * 12.0) + i * 7, 0.35, z2 + 4.0 + i * 9.0, 3.0, e.p.y + 6.0, z2 + 16.0 - i * 8.0)
			v.add_light(e.p, z2 + 14.0, 40.0, Color(0.4, 0.75, 1.0), 0.7)

func draw_shocks():
	for b in booms:
		if visible_at(b.p, float(b.r) * 2.0):
			Blasts.quad(shock_node, b.p + Vector2(0, -ground_lift(b.p) * vox.view_tan), float(b.r) * 1.7, float(b.t) / BOOM_T, float(b.a) / TAU)

## Grenade warnings and sniper lasers, over the
## voxels. lift(p) is how far up the screen gun height is at p.
func draw_combat_fx(lift: Callable):
	brood.draw_fx(fx_node)
	duel.draw_fx(fx_node, vox.view_tan)
	if _hunted():
		fauna.hunt.bars(fx_node, vox.view_tan)
	wreckers.draw_fx(fx_node)
	for e in enemies:
		if e.dead or float(e.get("snipe", 0.0)) <= 0.0:
			continue
		var k: float = 1.0 - float(e.snipe) / SNIPE_AIM
		var col := Color(1.0, 0.15, 0.25, 0.25 + 0.55 * k)
		if float(e.snipe) < 0.3 and int(t * 20.0) % 2 == 0:
			col = Color(1.0, 0.9, 0.9, 0.9)
		var a: Vector2 = e.p + lift.call(e.p)
		var b: Vector2 = (e.aim_at as Vector2) + lift.call(e.aim_at)
		fx_node.draw_line(a, b, col, 0.8 + 1.4 * k)
		fx_node.draw_circle(b, 2.0 + 2.0 * k, col)
	for nd in nades:
		if float(nd.t) >= float(nd.fly) * 0.6:
			# where it will go off, so you can get clear
			var gp: Vector2 = nd.p1 + Vector2(0, -ground_lift(nd.p1) * vox.view_tan)
			var urgency: float = clampf(float(nd.t) / float(nd.fuse), 0.0, 1.0)
			var col := Color(1.0, 0.3, 0.2, 0.25 + 0.4 * urgency) if not bool(nd.player) else Color(1.0, 0.75, 0.3, 0.2 + 0.25 * urgency)
			fx_node.draw_arc(gp, float({"shock": Boosts.SHOCK_R, "smoke": Boosts.SMOKE_R}.get(str(nd.kind), Throwables.REACH.get(str(nd.kind), NADE.r))), 0.0, TAU, 40, col, 1.2)

## Marks and the aim line, over the voxels (room space,
## lifted to gun height).
func draw_fx():
	var lift := Vector2(0, -(GUN_H + deck_z) * vox.view_tan)
	draw_ally_fx()
	draw_combat_fx(func(_p): return lift)
	draw_captain_fx()
	draw_cone(lift)
	SiteBeam.draw_fx(self)
	SiteFinale.draw_fx(self)
	if life is SiteLife:
		life.fx()
	draw_aim(lift)
	for e in enemies:
		if not e.dead and not e.has("duel") and not e.get("surrendered", false) and (e.boss or e.get("rival", false) and e.get("turned", false) or float(e.hp) < float(e.max_hp)) and visible_at(e.p, 20.0):
			var top: Vector2 = e.p + Vector2(-10, -40.0 * vox.view_tan - 6.0)
			fx_node.draw_rect(Rect2(top, Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top, Vector2(20.0 * float(e.hp) / float(e.max_hp), 2.5)), Color(0.4, 0.9, 1.0) if e.get("rival", false) and e.get("turned", false) else Color(1.0, 0.3, 0.2))
			g.bosses.name_tag(fx_node, e, top, t)

## Ship mode: a pulsing white ring round a captain
## who has surrendered.
func draw_captain_fx():
	if captain.is_empty() or captain.dead or not captain.get("surrendered", false) or not visible_at(captain.p, 20.0):
		return
	var k := 0.6 + 0.4 * sin(t * 4.0)
	fx_node.draw_arc(captain.p, 13.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35 * k), 1.0)

func draw_ally_fx():
	if not vip.is_empty() and not vip.dead and visible_at(vip.p, 20.0):
		var vt: Vector2 = vip.p + Vector2(-12, -40.0 * vox.view_tan - 6.0)
		fx_node.draw_rect(Rect2(vt, Vector2(24, 3)), Color(0, 0, 0, 0.6))
		fx_node.draw_rect(Rect2(vt, Vector2(24.0 * float(vip.hp) / float(vip.max_hp), 3)), Color(1.0, 0.8, 0.3))
	for a in allies:
		if not visible_at(a.p, 20.0):
			continue
		var top: Vector2 = a.p + Vector2(-10, -40.0 * vox.view_tan - 6.0)
		if not a.down and float(a.hp) < float(a.max_hp):
			fx_node.draw_rect(Rect2(top, Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top, Vector2(20.0 * float(a.hp) / float(a.max_hp), 2.5)), Color(0.4, 0.9, 1.0))

## Suit HUD: how full the magazine is, or how far along the reload.
func ammo_load() -> float:
	var s: Dictionary = stats()
	if float(player.reload) > 0.0:
		return 1.0 - clampf(float(player.reload) / maxf(0.1, float(s.reload)), 0.0, 1.0)
	return float(player.ammo) / maxf(1.0, float(s.mag))

## Rounds in the gun and what is left to feed it.
func ammo_text() -> String:
	if pair.out:
		return pair.ammo_text()
	if might.busy() and might.ammo_text() != "":
		return might.ammo_text()
	var gs: Dictionary = stats()
	var n := spare_mags()
	var tail := "REGROWS" if gs.has("regrow") else "%d MAG%s" % [n, "" if n == 1 else "S"]
	return "%d / %d  ·  %s" % [int(player.ammo), int(gs.mag), tail]

func hud_hints() -> Array:
	if pair.out:
		return pair.hints()
	if might.busy():
		return might.hints()
	return [[g.controls.label("reload"), "Reload"], [g.controls.label("ads"), "Aim"]]

## A picture tile for every gun you carry, the drawn one lit.
func hud_guns() -> Array:
	var out: Array = []
	var guns: Array = g.personal.st().guns
	var pad: bool = g.controls.shown_device() == "pad"
	for i in range(guns.size()):
		var gd: Dictionary = guns[i]
		var on: bool = gd == g.personal.gun()
		var nm: String = str(g.personal.WEAPONS.get(str(gd.key), {}).get("name", "")).trim_prefix("Kessler ").get_slice(" ", 0)
		var tex = preload("res://src/ui/ui_style.gd").gun_view(g, gd)
		out.append({"icon": "cannon", "tex": tex, "col": Color(g.personal.RARITY_COL[int(gd.get("r", 0))]), "hot": on, "dim": not on,
			"name": nm.left(1).to_upper() + nm.substr(1),
			"key": "" if guns.size() < 2 else g.controls.label("gun_next") if pad and not on else "" if pad else g.controls.label("gun_%d" % (i + 1))})
	return out

## What you can do besides shooting, with counts and cooldowns.
func hud_tiles() -> Array:
	var c = g.controls
	var n := grenades()
	var stam := float(player.get("stam", 999.0))
	var out: Array = [
		{"icon": "grenade", "name": "Grenade" if g.boosts.nade() == "frag" else g.boosts.nade_name(g.boosts.nade()).get_slice(" ", 0), "col": Color("#8fe07a") if g.boosts.nade() == "frag" else Color(str(g.boosts.ITEMS[g.boosts.nade()].col)), "key": c.label("grenade"), "count": str(n), "dim": n <= 0},
		{"icon": "melee", "name": "Strike", "col": Style.CYAN, "key": c.label("melee"), "cd": snappedf(melee_cd / float(MELEE.cd), 0.1)},
		{"icon": "slide", "name": "Slide", "col": Style.CYAN, "key": c.label("roll"), "cd": snappedf(clampf(float(player.roll_cd) / rolls.whole(), 0.0, 1.0), 0.1), "dim": stam < g.personal.ROLL_STAMINA}]
	if pair.key != "":
		out.remove_at(1)
		out.append_array(pair.tiles())
	elif might.key != "":
		out.remove_at(1)
		out.append_array(might.tiles())
	if player.has("stam"):
		out.append({"icon": "stamina", "name": "Sprint", "col": Color("#ffb347"), "key": c.label("sprint"), "hot": bool(player.get("sprint", false)), "dim": stam < 1.0})
	var bo = g.boosts
	if bo.active():
		out.append({"icon": "stim", "name": str(bo.ITEMS[bo.on].name), "col": Color(str(bo.ITEMS[bo.on].col)), "key": "", "count": "%d%%" % int(g.highs.heat * 100.0) if bo.on == "cindrite" else "%ds" % int(ceilf(bo.left)), "hot": true, "boost": true})
	elif bo.crashing():
		out.append({"icon": "stim", "name": "Crash", "col": Color("#8a93a0"), "key": "", "count": "%ds" % int(ceilf(bo.crash)), "dim": true, "boost": true})
	elif bo.ready_stim() != "":
		var rk: String = bo.ready_stim()
		out.append({"icon": "stim", "name": str(bo.ITEMS[rk].name), "col": Color(str(bo.ITEMS[rk].col)), "key": c.label("stim"), "count": str(bo.doses() if rk in bo.DRUGS else bo.stims()), "boost": true})
	if bo.count("cell") > 0:
		out.append({"icon": "armour", "name": "Cell", "col": Style.CYAN, "key": c.label("shield_cell"), "count": str(bo.count("cell")), "dim": float(player.shield) >= g.personal.max_shield(), "boost": true})
	if SiteDark.usable(self) and not dark.is_empty():
		out.append({"icon": "light", "name": "Light", "col": Color("#ffe9b0"), "key": c.label("suit_light"), "hot": bool(dark.get("on", false)), "dim": not bool(dark.get("on", false))})
	return out

## The Suit HUD's combat block: contract and objective top-left, vitals
## bottom-left, gun and ammo bottom-right, squad line, the world prompt.
func feed_suit():
	if suit == null:
		return
	var legal := "weapons free" if not bool(mission.get("illegal", false)) else "illegal boarding"
	if ship_mode:
		legal = "nobody answers" if DeadShip.applies(self) else "enemy flagship: weapons free" if not fin.is_empty() else "outlaw crew: weapons free" if bool(mission.get("outlaw", false)) else "piracy: the law knows"
	elif SiteBeam.applies(self):
		legal = "field engineering: a safe site"
	suit.set_place(str(mission.name), "%s  ·  %s" % [str(mission.get("site", "Derelict")), legal])
	var hdr := "BOARDING" if ship_mode else "CONTRACT"
	var obj: Array = [[objective_text(), Style.GOLD if objective.done else Color("#a7e2d6")]]
	obj.append_array(SiteOffer.hud(self))
	obj.append_array(SiteTwist.hud(self))
	obj.append_array(SiteRun.hud(self))
	obj.append_array(SiteBeam.hud(self))
	obj.append_array(SitePower.hud(self))
	obj.append_array(SiteStealth.hud(self))
	obj.append_array(SiteBunker.hud(self))
	obj.append_array(DeadShip.hud(self) if DeadShip.applies(self) else SiteBreach.hud(self))
	obj.append_array(SiteFinale.hud(self))
	if life is SiteLife:
		obj.append_array(life.hud())
	suit.set_objective(hdr, obj)
	var gd: Dictionary = g.personal.gun()
	var ammo := "RELOADING" if float(player.reload) > 0.0 else ammo_text()
	if g.get("loadout") != null and not SiteBeam.on(self):
		var lo = g.loadout
		var inv_line: String = g.controls.fill("Inventory %d / %d slots  ·  {win_inventory} open" % [lo.used(), lo.capacity()]) + ("  ·  robots hauling %d" % hauling() if hauling() > 0 else "")
		obj.append([inv_line, Color("#ffc457") if lo.free_slots() > 0 else Color("#ff8a4a")])
		suit.set_objective(hdr, obj)
	var squad := ""
	if not allies.is_empty():
		squad = "SQUAD  %d/%d STANDING" % [allies.size() - downed(), allies.size()]
	suit.set_combat({"numb": g.highs.numb(), "hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"stam": float(player.get("stam", -1.0)), "stam_cap": g.personal.stamina_cap(), "sprint": bool(player.get("sprint", false)),
		"gun": g.personal.gun_name(gd), "gun_col": Color(g.personal.RARITY_COL[int(gd.get("r", 0))]), "ammo": ammo,
		"load": ammo_load(), "hints": hud_hints(), "guns": hud_guns(), "tiles": hud_tiles(),
		"quiet": SiteBeam.on(self) and g.touch, "squad": squad, "squad_col": Style.CYAN if downed() == 0 else Color("#ffb347"), "air": SiteBreach.air(self) if ship_mode else SitePower.air(self)})
	var at = null
	if near is Dictionary:
		var np: Vector2 = player.p
		match str(near.kind):
			"revive":
				np = near.a.p
			"exit":
				np = exit_p
			"crate":
				np = near.c.p
			"drop":
				np = near.d.p
			"cargo":
				np = near.cg.p
			"objective":
				np = objective.p
			"crew":
				np = crew.p
			"charge":
				np = near.c.p
			"hostage":
				np = near.h.p
			"captain":
				np = captain.p
			"sos":
				np = SiteTwist.at(self)
			"breaker":
				np = power.breaker
			"hack":
				np = near.term.p
			"offer_cuff", "offer_lift", "offer_down":
				np = near.at
		at = world.position + (np - Vector2(0, 30.0)) * world.scale
	if not acts.held.is_empty():
		# clear of the work itself: under your feet
		at = world.position + (player.p + Vector2(0, 46.0 - ground_lift(player.p) * vox.view_tan)) * world.scale
	suit.set_prompt(prompt if prompt != "" else doorways.prompt(), at)

## World-space marks only: the crosshair and the hurt flash. Every readout
## is on the Suit HUD (feed_suit).
func draw_hud():
	SiteFinale.draw_hud(self)
	var vs := get_viewport_rect().size
	# crosshair
	var m := get_viewport().get_mouse_position()
	hud.draw_arc(m, 8.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
	if g.controls.device != "pad" and not g.touch:
		draw_scatter(m)
	feel.draw_hud(hud, m)
	loader.draw(hud, m)
	wits.draw_hud(hud)
	lug.draw_hud(hud)
	tactics.draw_hud(hud)
	duel.draw_hud(hud, vs)
	if hurt_flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0, 0, 0.18 * hurt_flash))

## A broken ring round the crosshair, as far out as your shots may stray at that
## range: wide at the hip, closing as you aim.
func draw_scatter(m: Vector2):
	if dead or pair.out or might.busy():
		return
	var r := clampf((mouse_room() - player.p).length() * tan(shot_spread(stats())) * world.scale.x, 9.0, 160.0)
	for i in range(4):
		var c := PI * 0.5 * i
		hud.draw_arc(m, r, c - 0.42, c + 0.42, 16, Color(0, 0, 0, 0.45), 5.0)
		hud.draw_arc(m, r, c - 0.4, c + 0.4, 16, Color(1, 1, 1, 0.85), 2.5)

## Your aim, a red line from the muzzle to your crosshair; a laser goes on along
## your line of fire. lift: from the floor under you to gun height, on the screen.
func draw_aim(lift: Vector2):
	var laser: bool = stats().get("laser", false)
	if dead or not (player.aim or player.get("stance", false) and laser):
		return
	var far := 320.0 if laser else 140.0
	if not laser and g.controls.device != "pad" and not g.touch:
		far = clampf((mouse_room() - player.p).dot(aim), 45.0, far)
	fx_node.draw_line(gfx.muzzle_at(), player.p + lift + aim * far, Color(1.0, 0.3, 0.2, 0.35 * (float(player.get("sights", 1.0)) if player.aim else 1.0)), 1.0)

## On a pad or touch, with no crosshair: the edges of that spread, from the gun.
func draw_cone(lift: Vector2):
	if dead or pair.out or might.busy() or not player.get("stance", false) or not (g.controls.device == "pad" or g.touch):
		return
	var a := shot_spread(stats())
	for side in [-a, a]:
		var d := aim.rotated(side)
		fx_node.draw_line(player.p + lift + d * 34.0, player.p + lift + d * 90.0, Color(1, 1, 1, 0.45), 1.0)

## For tests: aim at a point, down the sights, and fire one shot.
func shoot_at(p: Vector2) -> bool:
	player.sights = 1.0
	aim = (p - player.p).normalized()
	player.cool = 0.0
	return fire()
