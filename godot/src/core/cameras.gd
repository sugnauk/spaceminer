extends RefCounted
## How low the camera stands (g.cams), in degrees from straight down. Flying
## and walking keep the view they always had; a big moment brings the camera
## down so that things stand up in front of you, and it goes back up after.
##
## In space (space(), read by game.gd play_angle()): coming up to a station or
## your base, cruising, something huge arriving (galaxy/entrances.gd), the
## seconds after a won fight, a space boss (DEEP). In an ordinary fight it only comes nearer (close()).
## On foot (foot(), read by derelict.gd and surface.gd): a boss (DUEL), a giant
## beast (GIANT, or `cam` in giants.gd KINDS), a kind of mission with a view of its own (JOBS, or `cam` on
## the mission itself), the look over a capital.
##
## Setting space_cam: "moves" (the DEFAULT), "low" (flying is always low) or
## "still" (never moves). Reduced motion keeps it still as well.

const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const MODES := ["moves", "low", "still"]
const DEFAULT := "moves"
const NAMES := ["Moves", "Always low", "Never moves"]

# flying
const LOW := 52.0
const DOCK := 50.0
const CRUISE := 50.0
const ARRIVAL := 53.0
const WON := 49.0
const WON_T := 2.6              # s it stays down after the last of them
const DOCK_FAR := 950.0         # from a station's edge: where it starts, and where it is down
const DOCK_NEAR := 320.0
const DEEP_STILL := 38.0        # a space boss before the camera moved (never the wound: its ground is painted for its own)
const DEEP := {"moon": 47.0, "nebula": 50.0, "ring": 50.0, "storm": 48.0, "hole": 48.0, "sun": 50.0, "grave": 48.0, "wound": 48.0, "chain": 46.0, "ram": 48.0, "squat": 48.0}
const FALL := 0.9               # how fast it comes down (a second's share) ...
const RISE := 2.4               # ... and gets out of the way of a fight
const CLOSE_SIZES := ["small", "light", "medium", "heavy", "capital"]
const CLOSE := [1.3, 1.3, 1.15, 1.0, 1.0]      # zoom in a fight, by the biggest ship in it
const CLOSE_BOSS := [0.6, 1.25]    # a captain (space_boss.gd): nearer, or further out on a phone ...
const BOSS_SEES := 300.0        # ... so that you see this far up and down
const CLOSE_FROM := 0.55        # flying further out than this, it stays out
const CLOSE_MOST := 1.3         # and it never comes nearer than this
const CLOSE_STAY := 2.0         # s it stays after the fight
const BANK := 0.38              # rad a ship leans into a turn with the camera down

# walking
const DUEL := 50.0
const DUEL_LOOK := 55.0         # ... while they are shown to you
const GIANT := 50.0
const CITY := 54.0
const FINALE := 50.0
# by mission type. Set pieces come down; quiet work (listening, following,
# breaking in) isn't here, so you can still see round corners
const JOBS := {"rooftop": 50.0, "nest": 48.0, "refinery": 48.0, "hulk": 47.0, "defend": 47.0, "raid": 46.0, "strike": 46.0}

var g
var deg := 0.0                  # where the flight camera is, 0: at its usual height
var won := 0.0
var near := 1.0                 # how much nearer than usual it is (close())
var stay := 0.0
var fought := false
var downed := -99.0             # when a foe last went down near you

func _init(game):
	g = game
	g.bus.ship_destroyed.connect(func(_i): downed = g.time)

func mode() -> String:
	var m := str(g.settings.get("space_cam", DEFAULT))
	if m == "moves" and bool(g.settings.get("motion", false)):
		return "still"
	return m

func cycle():
	g.settings.space_cam = MODES[(MODES.find(mode()) + 1) % MODES.size()]
	g.saver.save_settings()

func mode_name() -> String:
	return NAMES[maxi(0, MODES.find(mode()))]

# ------------------------------------------------------------------ flying

## Moves the flight camera; `usual` is where it would stand without this.
func step(dt: float, usual: float):
	won = maxf(0.0, won - dt)
	var fight: bool = g.dogfight.in_fight()
	if fought and not fight and g.time - downed < 6.0:
		won = WON_T
	fought = fight
	var to := maxf(want(fight), usual)
	if deg <= 0.0:
		deg = usual
	deg = maxf(usual, lerpf(deg, to, 1.0 - exp(-dt * (FALL if to > deg else RISE if fight else FALL))))
	if absf(deg - to) < 0.03:
		deg = to

func want(fight: bool) -> float:
	if g.title_up() or not g.voxel:
		return 0.0
	var m := mode()
	if g.deep.inside():
		return DEEP_STILL if m == "still" and g.deep.kind != "wound" else float(DEEP.get(g.deep.kind, DEEP_STILL))
	if m == "still":
		return 0.0
	if m == "low":
		return LOW
	if g.entrances.leads():
		return ARRIVAL
	if fight:
		return 0.0
	var to: float = WON if won > 0.0 else 0.0
	if g.ship.cruise_k > 0.05:
		to = maxf(to, CRUISE)
	return maxf(to, lerpf(0.0, DOCK, near_dock()) if near_dock() > 0.55 else 0.0)

## How much nearer the camera comes in a fight with small ships (game.gd
## update_camera): less for bigger ones, not at all when you fly zoomed out.
func close(dt: float) -> float:
	var to := 1.0
	if g.dogfight.in_fight() and mode() != "still" and not g.deep.inside() and not g.title_up() and g.zoom_target >= CLOSE_FROM and g.battle.cur.is_empty():
		var far := 1
		for s in g.S.worlds[int(g.S.current)].get("warships", []):
			if g.combat.foe_of_player(s) and not s.get("disabled", false) and s.p.distance_squared_to(g.S.player) < 700.0 * 700.0:
				far = maxi(far, CLOSE_SIZES.find(g.dogfight.size_of(s)))
		to = float(CLOSE[far]) if g.sboss.now().is_empty() else _boss_view()
		stay = CLOSE_STAY
	elif stay > 0.0:
		stay -= dt
		to = near
	near = lerpf(near, minf(to, maxf(1.0, CLOSE_MOST / maxf(0.1, g.zoom_target))), 1.0 - exp(-dt * 1.1))
	return near

func _boss_view() -> float:
	return clampf(g.get_viewport_rect().size.y * 0.5 / BOSS_SEES / maxf(0.1, g.zoom_target), CLOSE_BOSS[0], CLOSE_BOSS[1])

## 0..1: how close a station or your base is.
func near_dock() -> float:
	var best := 0.0
	for b in g.exchange.bodies(int(g.S.current)):
		var d: float = (b[0] as Vector2).distance_to(g.S.player) - float(b[1])
		best = maxf(best, 1.0 - smoothstep(DOCK_NEAR, DOCK_FAR, d))
	return best

## Your ship leaning into a turn, for voxel.gd's `spun`: only when the camera
## is down far enough to see it.
func bank() -> float:
	if mode() == "still" or g.deep.inside() and deg <= DEEP_STILL:
		return 0.0
	return BANK * float(g.ship.turn_vis) * smoothstep(34.0, 46.0, deg)

# ----------------------------------------------------------------- walking

## The angle a walked scene (derelict.gd, surface.gd) has this frame. dt 0 snaps.
func foot(s, cur: float, dt: float) -> float:
	var to := foot_want(s)
	if dt <= 0.0:
		return to
	var nxt := lerpf(cur, to, 1.0 - exp(-dt * 1.8))
	return to if absf(nxt - to) < 0.15 else nxt

func foot_want(s) -> float:
	if mode() == "still" or s.SiteBeam.on(s):       # a beam chamber fits the screen as it is
		return FootZoom.VIEW_DEG
	if s.get("canyon") != null:                     # what lies in it was looked at from here
		return s.canyon.pitch
	var to := float(s.mission.get("cam", JOBS.get(str(s.mission.get("type", "")), FootZoom.VIEW_DEG)))
	if s.duel.on():
		if s.duel.calm():
			return DUEL_LOOK
		if s.duel.live():
			return DUEL
	if not s.fin.is_empty() and str(s.fin.phase) != "assault":
		to = maxf(to, FINALE)
	var beast = s.get("giant")
	if beast != null:
		to = lerpf(to, float(beast.info.get("cam", GIANT)), smoothstep(0.0, 1.0, float(beast.cam_k)))
	return lerpf(to, CITY, g.entrances.city_k(s))
