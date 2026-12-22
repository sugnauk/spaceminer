extends RefCounted
## The lifts of one room (lift_car.gd): steps their doors, walks you into one
## and out of it again, and plays the ride between (lift_ride.gd, run by
## exchange_dock.gd so it covers a change of scene too).
##
##   bank = LiftBank.new(g, LiftCar.kit_for(opts))
##   bank.add(p)                         # while the room is built
##   bank.step(dt, player, crowd)        # every frame; don't walk while bank.busy()
##   bank.draw(v); bank.light(v, near)
##   bank.go(player, car, then)          # in, doors shut, then()
##   bank.floor_ride(player, from, to, label, up, swap)   # a floor of the same scene

const LiftCar := preload("res://src/stations/lift_car.gd")

var g
var kit := "yard"
var cars: Array = []

func _init(game, k: String):
	g = game
	kit = k

## A lift with the middle of its sill at p, on a floor z above the ground.
func add(p: Vector2, z := 0.0) -> LiftCar:
	var c := LiftCar.new(p, kit)
	c.z = z
	cars.append(c)
	return c

func nearest(p: Vector2) -> LiftCar:
	var best: LiftCar = null
	for c in cars:
		if best == null or c.p.distance_squared_to(p) < best.p.distance_squared_to(p):
			best = c
	return best

func busy() -> bool:
	return cars.any(func(c): return c.busy())

## True while the ride still hides the room.
func covered() -> bool:
	var host = g.get("exchange") if g != null else null
	return host != null and host.has_method("covered") and host.covered()

func step(dt: float, player: Dictionary, others: Array = []):
	if cars.is_empty() or covered():
		return
	for c in cars:
		if not c.busy() and c.k <= 0.0 and c.p.distance_squared_to(player.p) > 160000.0:
			continue
		c.step(dt, player, others)
		if c.sound != "" and g != null and g.get("audio") != null and c.p.distance_to(player.p) < 200.0:
			g.audio.play(c.sound, Vector2.ZERO, -8.0)

## Walk in, and call then once the doors have shut (at once in smoke tests or
## when you aren't standing at a lift).
func go(player: Dictionary, car, then: Callable):
	if g.smoke or car == null or car.front().distance_to(player.p) > 90.0:
		then.call()
		return
	car.ride(then)

## Come out of a lift: through its doors, or straight to its front.
func arrive(player: Dictionary, car):
	for c in cars:
		c.rest()
	if car == null:
		return
	if g.smoke:
		player.p = car.front() + Vector2(0, 8)
		player.face = PI * 0.5
	else:
		car.arrive(player)

## Ride to another floor of this same room: swap moves you there.
func floor_ride(player: Dictionary, from, label: String, up: bool, swap: Callable):
	var host = g.get("exchange")
	go(player, from, func():
		if g.smoke or host == null or not host.has_method("play_lift") or not host.play_lift(label, up, kit, swap):
			swap.call())

func draw(v, view := Rect2()):
	for c in cars:
		if view.size == Vector2.ZERO or view.grow(90.0).has_point(c.p):
			c.draw(v)

## The doorway's glow and the car's lamp, for lifts near a point.
func light(v, at: Vector2, reach := 320.0):
	for c in cars:
		if c.p.distance_to(at) < reach:
			c.light(v)
