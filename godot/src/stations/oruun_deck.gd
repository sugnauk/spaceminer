extends "res://src/stations/exchange.gd"
## The Oruun Quarter on its own, up in the tower of a station that has one:
## you ride the tower's lift from the station's deck (station_deck.gd) and
## back down (oruun_quarter.gd builds the rooms).

func pick_region(o: Dictionary, args: Array):
	super(o, args)
	FLOORS = [OruunQuarter.FLOOR]

func zone_open(_z: int) -> bool:
	return false           # the shops are down on the deck

func zone_floor(_z: int) -> int:
	return -1

func open_lift():
	bank.go(player, car_of(lift_on(fl)), leave)

func leave():
	if leaving:
		return
	var host = g.get("exchange")
	if host != null:
		leaving = host.to_concourse({"quarter": false, "from_quarter": true, "zone": ""})

func update_near():
	super()
	if near is Dictionary and str(near.get("kind", "")) == "lift":
		near["title"] = "TOWER LIFT"
		near["what"] = "Down to the main deck"

## Its own lanterns light the evening here, not the hall's lamps.
func air_lights(_air):
	pass
