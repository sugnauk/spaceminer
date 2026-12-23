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
## Crashed ship:
##   scar      along the furrow            deck      the two crews at it
##   camp      the pirates' camp           clan      the salvagers' camp
##   brk       the break between halves    hatch     the Burro at the hatch
##   dark      inside the back half        leak      the reactor
##   cabin     the survivors               stern     the back half from outside

const BASE := ["road", "gate", "shove", "cliff", "breach", "mine", "yard", "boss", "cells", "blow"]
const WANT := {"blow": "charges", "cells": "prisoners", "leak": "reactor", "cabin": "survivors"}

func _enter():
	var g = game
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var spot := str(spots[at]).trim_prefix("night_")
	var ty := "assault" if spot in BASE else "fallen"
	var m: Dictionary = {}
	for si in range(g.db.systems.size()):
		m = g.ground.field_offer(si, 1, ty)
		if not m.is_empty():
			break
	m.merge({"tier": 2, "foe": "bandit", "seed": sd, "sv": WANT.get(spot, "plans" if ty == "assault" else "recorder")}, true)
	for k in ["dil", "mtwist", "night"]:
		m.erase(k)
	if str(spots[at]).begins_with("night_"):
		m.night = true
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.sites.enter(str(m.site_key), 0, {})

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
	spot = spot.trim_prefix("night_")
	var f: Dictionary = j.f
	match spot:
		"road":
			_go(f.gate + Vector2(-40, 330), f.gate)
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
		"brk":
			_go(f.gap + Vector2(-10, 100), f.gap)
		"hatch":
			_drive(j, "hatch", Vector2(0, -48))
		"stern":
			_go(Vector2(f.back.get_center().x, f.back.end.y + 120.0), f.back.get_center())
		"dark":
			_go(f.nest + Vector2(130, 60), f.nest)
		"leak":
			_go(f.reactor + Vector2(-60, 60), f.reactor)
		"cabin":
			_go(f.cabin + Vector2(-60, 20), f.cabin)
			j._free()

func _hold(spot: String, j):
	spot = spot.trim_prefix("night_")
	if spot in ["shove", "mine", "hatch"]:
		sc.mech.hp = 420.0
	if spot in ["scar", "camp", "clan", "deck", "brk"]:
		j.noticed = {"pirates": 0.0, "clan": 0.0}
	if spot == "dark":
		for a in sc.fauna.beasts:
			if a.has("hp") and a.p.distance_to(sc.player.p) < 50.0:
				a.p = sc.player.p + Vector2(-110, -30)
