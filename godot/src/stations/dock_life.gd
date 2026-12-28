extends "res://src/stations/site_life.gd"
## What goes on behind the door of the loading dock (loading_dock.gd): three at
## cards near it, and their dog asleep by the fire drum.
## Everything stands where the drawing has it.

const CARDS := Vector2(34.2, 10.4)
const DRUM := Vector2(35.2, 5.6)
const REST := Vector2(37.4, 5.9)

func places() -> Dictionary:
	return {}

func plan_() -> Array:
	return []

func _workers():
	pass

func tell() -> String:
	return ""

func _people():
	fire = DRUM * T
	roam = 0.0
	told = true
	var n := _build("cards", CARDS * T)
	n.room = 2
	for i in range(3):
		settle(s.post(n.seats[i].p, float(n.seats[i].face), 2, "bandit" if i == 1 else ""), n.seats[i])
	for e in s.enemies:
		if e.has("life"):
			e.life.t = 1.0e6             # nobody gets up until you walk in
	var d := hound(REST * T, null)
	d.p = REST * T
	d.room = 2
	d.dog.rest = d.p
	d.dog.still = 60.0

func can_cut() -> bool:
	return false

func can_douse() -> bool:
	return false
