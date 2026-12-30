extends "res://tools/field_shot.gd"
## Dev tool: the base assault and the crashed capital ship, staged and saved
## as screenshots, several in one run, with field_shot.gd's options. Run
## under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/big_shot.gd -- out_dir spot [spot ...] [bench] [nohud] [seed N]
## Base assault (in front of a name, night_ stages it after dark):
##   road      below the gate              gate      the fight for it
##   shove     the Burro at the wreck      cliff     past the lookouts
##   breach    the hole in the wall        mine      the Burro at the rubble
##   yard      inside, the shield up       boss      the commander, shielded
##   cells     prisoners at your side      blow      the charges
## Their day (planets/base_life.gd; dawn_ and storm_ in front of a name too):
##   fire      supper at the fire          cards     a hand of cards
##   cots      asleep behind a windbreak   talk      the quarrel by the gate
##   digging   the workers                 dog       a guard dog, and its walk
##   siren     the runner gets there       lights    the breaker pulled
##   beg       a worker, caught in it      held      the prisoners behind bars
##   herd      grazing by the road
## Crashed ship:
##   scar      along the furrow            deck      the two crews at it
##   camp      the pirates' camp           clan      the salvagers' camp
##   brk       the break between halves    hatch     the Burro at the hatch
##   mess      the pirates' cook         sick      their medic, and who is hurt
##   winners   the pirates once it is theirs
##   dark      inside the back half        leak      the reactor
##   cabin     the survivors               stern     the back half from outside

const BASE := ["road", "gate", "shove", "cliff", "breach", "mine", "yard", "boss", "cells", "blow", "fire", "cards", "cots", "talk", "digging", "dog", "siren", "lights", "beg", "held", "herd"]
const WANT := {"blow": "charges", "cells": "prisoners", "held": "prisoners", "leak": "reactor", "cabin": "survivors"}

func _enter():
	var g = game
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var spot := _bare(str(spots[at]))
	var ty := "assault" if spot in BASE else "fallen"
	var m: Dictionary = {}
	for si in range(g.db.systems.size()):
		m = g.ground.field_offer(si, 1, ty)
		if not m.is_empty():
			break
	m.merge({"tier": 2, "foe": "bandit", "seed": sd, "sv": WANT.get(spot, "plans" if ty == "assault" else "recorder")}, true)
	for k in ["dil", "mtwist", "night", "dawn", "storm"]:
		m.erase(k)
	for k in ["night", "dawn", "storm"]:
		if str(spots[at]).contains(k + "_"):
			m[k] = true
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.sites.enter(str(m.site_key), 0, {})

func _bare(spot: String) -> String:
	return spot.trim_prefix("night_").trim_prefix("dawn_").trim_prefix("storm_")

## By one of base_life.gd's places, a little south of it, out of their sight.
func _by(j, k: String, off := Vector2(20, 74)):
	var n: Array = j.s.life.nooks.filter(func(o): return str(o.k) == k)
	if n.is_empty():
		print("no %s here" % k)
		return
	_go(n[0].p + off, n[0].p)

func _drive(j, id: String, off: Vector2):
	var w: Dictionary = j.works.filter(func(x): return str(x.id) == id)[0]
	sc.mech.p = w.p + off
	sc.mech.ang = (-off).angle()
	sc.mech.board()
	sc.mech.start_job(w)
	w.need = 5.0
	sc.cam = sc.mech.p

func _awake(p: Vector2, r: float):
	for e in sc.enemies:
		e.hp = float(e.hp) * 8.0
		if e.p.distance_to(p) < r and str(e.role) != "turret":
			e.state = "fight"

func _set_up(spot: String, j):
	spot = _bare(spot)
	var f: Dictionary = j.f
	match spot:
		"road":
			_go(f.gate + Vector2(-40, 150), f.gate)
		"gate":
			_go(f.gate + Vector2(30, 190), f.gate)
			_awake(f.gate, 500.0)
		"shove":
			_drive(j, "jam", Vector2(-6, 60))
		"cliff":
			_go(f.cliff[1] + Vector2(-10, 60), f.cliff[2])
		"breach":
			_go(f.down + Vector2(50, 10), f.breach)
		"mine":
			_drive(j, "dig0", Vector2(4, 50))
		"yard":
			_go(f.door + Vector2(40, 170), f.door)
			for e in sc.enemies:
				e.state = "patrol"
				e.dead = str(e.role) != "turret"
		"boss":
			_go(f.door + Vector2(-20, 150), f.door)
			for e in sc.enemies:
				e.dead = true
			j._shut("guns")
			j._shut("radio")
			_awake(f.door, 300.0)
		"cells":
			_go(f.work.cells + Vector2(20, 50), f.work.cells + Vector2(300, 60))
			j._free()
		"fire", "cards", "cots", "talk":
			sc.life.blind = true
			_by(j, spot)
		"digging":
			_go(f.mine[-1] + Vector2(-20, 70), f.mine[-1])
		"dog":
			for e in sc.enemies:
				if e.has("dog"):
					_go(e.p + Vector2(20, 100), e.p)
					break
		"siren":
			_by(j, "siren")
			j.s.life.wail()
		"lights":
			_by(j, "breaker")
			j.s.life.douse(true)
		"beg":
			_go(f.mine[-1] + Vector2(-20, 70), f.mine[-1])
			for a in j.s.life.workers:
				a.temper = "beg"
				j.s.life._panic(a)
			_awake(f.mine[-1], 500.0)
		"held":
			_go(f.work.cells + Vector2(10, 60), f.work.cells)
		"herd":
			_go(j.s.life.herd[0].p + Vector2(215, 30), j.s.life.herd[0].p)
		"blow":
			_go(f.gate + Vector2(20, 60), f.door)
			for e in sc.enemies:
				e.dead = true
			for b in j.bombs:
				b.set = true
			j.stage = "out"
			sc.player.p = f.door + Vector2(60, 190)
			j.blown = 0.0
		"scar":
			_go(f.scar[8], f.scar[14])
		"deck":
			_go(f.front.get_center() + Vector2(-40, 190), f.front.get_center())
			_awake(Vector2.ZERO, 0.0)
		"camp":
			_go(f.pirates + Vector2(40, 70), f.pirates)
		"clan":
			_go(f.clan + Vector2(-60, 60), f.clan)
		"mess", "sick":
			var man: Dictionary = sc.life.workers.filter(func(a): return str(a.part) == ("cook" if spot == "mess" else "medic"))[0]
			_go(man.p + Vector2(60, 60), man.p)
		"winners":
			for e in j.crew.clan:
				e.dead = true
			var man: Dictionary = sc.life.workers.filter(func(a): return str(a.part) == "cook")[0]
			_go(man.p + Vector2(60, 60), man.p)
			sc.life._over()
			for e in j.crew.pirates:
				if e.has("life"):
					sc.life.settle(e, e.life.seat)
		"brk":
			_go(f.gap + Vector2(-10, 100), f.gap)
		"hatch":
			_drive(j, "hatch", Vector2(0, -48))
		"stern":
			_go(Vector2(f.back.get_center().x, f.back.end.y + 40.0), f.back.get_center())
		"dark":
			_go(f.nest + Vector2(130, 60), f.nest)
		"leak":
			_go(f.reactor + Vector2(-60, 60), f.reactor)
		"cabin":
			_go(f.cabin + Vector2(-60, 20), f.cabin)
			j._free()

func _hold(spot: String, j):
	spot = _bare(spot)
	if j.get("f") != null and spot in ["fire", "cards", "cots", "talk", "digging", "held", "herd", "lights"]:
		sc.life.blind = true                 # they don't mind you
		for e in sc.enemies:
			if e.has("dog"):
				e.dog.nose = 0.0
	if spot in ["shove", "mine", "hatch"]:
		sc.mech.hp = 420.0
	if spot in ["scar", "camp", "mess", "sick", "winners", "clan", "deck", "brk"]:
		j.noticed = {"pirates": 0.0, "clan": 0.0}
	if spot == "dark":
		for a in sc.fauna.beasts:
			if a.has("hp") and a.p.distance_to(sc.player.p) < 50.0:
				a.p = sc.player.p + Vector2(-110, -30)
