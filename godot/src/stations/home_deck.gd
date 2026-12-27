extends "res://src/stations/exchange.gd"
## Aboard the Fermata, the home ship at Crossroads (galaxy/home_ship.gd): the
## harbour's lift brings you up into her garden (home_garden.gd). Whoever a
## story wants you to see stands here too (story_stops.gd).

const HomeGarden := preload("res://src/stations/home_garden.gd")
const StoryStops := preload("res://src/stations/story_stops.gd")

var stops = null
var admiral := Vector2.INF       # story_stops.gd asks: nobody commands her

func pick_region(o: Dictionary, args: Array):
	super(o, args)
	FLOORS = [HomeGarden.DECK]

func make_quarter(f: int):
	return HomeGarden.new(self, f)

## Her terraces are plated, where the quarter's are paved.
func sk(nm: String, p := Vector2.ZERO) -> String:
	return super(nm.replace("vx_int_dp_isle", "vx_fm_isle"), p)

func zone_open(_z: int) -> bool:
	return false

func zone_floor(_z: int) -> int:
	return -1

func rescue_desk():
	pass

func open_lift():
	bank.go(player, car_of(lift_on(fl)), leave)

func update_near():
	super()
	if near is Dictionary and str(near.get("kind", "")) == "lift":
		near["title"] = "HARBOUR LIFT"
		near["what"] = "Down to your ship"

func _process(dt: float):
	super(dt)
	if g == null:
		return
	if stops == null:
		stops = StoryStops.new(self, str(g.fermata.ID))
	stops.step(dt)

func draw_room(v):
	super(v)
	if stops != null:
		stops.draw(v)

func interact():
	if near is Dictionary and near.has("item") and str(near.item.kind) == "story_stop":
		stops.use(near)
		return
	super()
