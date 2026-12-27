extends RefCounted
## The gun houses (onfoot/gun_data.gd): who sells what, that every gun has
## its model, picture and sound, and what each ability does in a fight
## (onfoot/gun_tricks.gd). dev: -- --smoke --group=guns

const Packed := preload("res://src/art/packed_tex.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const GunTricks := preload("res://src/onfoot/gun_tricks.gd")
const GunFx := preload("res://src/onfoot/gun_fx.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const GunFit := preload("res://src/ui/gun_fit.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Tactics := preload("res://src/onfoot/foe_tactics.gd")

const STEP := 1.0 / 60.0

var t
var g
var room

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_houses, test_shelves, test_gun_art, test_gun_effects, test_abilities, test_mod_models, test_mod_rules, test_mod_page, test_mod_fight]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_houses():
	var seen := {}
	for h in GunData.HOUSES:
		for k in GunData.HOUSES[h].guns:
			ok(GunData.WEAPONS.has(k) and not seen.has(k), "%s is sold by one house only" % k)
			seen[k] = h
			var w: Dictionary = GunData.WEAPONS[k]
			ok(str(w.get("house", "")) == h and not w.get("rare", false) and float(w.price) > 0.0, "%s knows its house and has a price" % k)
			ok(GunTricks.TRICKS.has(str(w.get("trick", ""))), "%s has an ability" % k)
	for h in GunData.HOUSES:
		var guns: Array = GunData.HOUSES[h].guns
		ok(guns.size() == 5, "%s sells five guns" % h)
		ok(guns.any(func(k): return str(GunData.WEAPONS[k].cls) == "side"), "%s has a sidearm" % h)
		var tricks := {}
		for k in guns:
			tricks[GunData.WEAPONS[k].trick] = true
		ok(tricks.size() == 5, "and each does something of its own")
	for k in GunData.WEAPONS:
		var w: Dictionary = GunData.WEAPONS[k]
		if w.get("rare", false):
			ok(not seen.has(k), "%s is rare: no shop sells it" % k)
		if w.has("kin"):
			ok(GunData.WEAPONS.has(str(w.kin)) and (str(w.kin) in ["dmr", "launcher"] or Tactics.GUNS.has(str(w.kin))), "%s: enemies know how to use it" % k)
	# a station and the city under it never share a house
	for m in GunData.CITY:
		for st in GunData.STATION.values() + [GunData.DEN]:
			var c: String = GunData.city_house(m, st)
			ok(c != st, "a %s city under a %s station sells other guns" % [m, st])
			var both: Array = GunData.guns_of(c).filter(func(k): return GunData.guns_of(st).has(k))
			ok(both.is_empty(), "%s and %s share nothing %s" % [c, st, str(both)])

func test_shelves():
	var items = Items.new(g)
	var was := int(g.S.current)
	var names := {}
	for w in range(0, g.S.worlds.size(), 4):
		g.S.current = w
		var stock: Array = items.stock("guns").filter(func(i): return str(i.kind) == "gun")
		var h: String = items.house()
		names[h] = true
		ok(stock.size() >= 3 and stock.all(func(i): return GunData.guns_of(h).has(str(i.key))), "world %d sells %s's guns (%d)" % [w, h, stock.size()])
	g.S.current = was
	ok(names.size() >= 3, "stations differ in what they sell (%s)" % str(names.keys()))
	for k in GunData.for_sale():
		var d: Dictionary = items.info({"kind": "gun", "key": k})
		ok(str(d.name) != "" and str(d.trick) != "" and (float(d.price) > 0.0 or d.owned) and not str(d.desc).contains("{"), "%s has a card that says what it can do" % k)
	ok(str(Items.title(g, Items.zone_index("guns"))[0]) == str(GunData.HOUSES[items.house()].name), "the shop trades under its house's name")

func test_gun_art():
	var missing: Array = []
	var pics: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/guns.json")).names
	for k in GunData.for_sale():
		var w: Dictionary = GunData.WEAPONS[k]
		var want := ["vx_gun_", "vx_int_gun_", "vx_chr_gun_", "vx_chr_gunhip_" if str(w.cls) == "side" else "vx_chr_gunback_"]
		for n in want:
			if not ResourceLoader.exists("res://assets/voxel/%s%s.png" % [n, k]):
				missing.append(n + k)
		if not pics.has(k):
			missing.append("picture of " + k)
		if not g.audio.streams.has(str(w.sfx)):
			missing.append(str(w.sfx))
	for n in ["rivet", "spine", "ember", "saw", "glob", "glob_red", "quarrel", "siege", "sign_mark", "sign_hex", "grub_0", "grub_1", "acid_0", "acid_1", "acid_2", "rocket", "stake", "charge", "ice", "rime"]:
		if not ResourceLoader.exists("res://assets/voxel/vx_act_%s.png" % n):
			missing.append(n)
	for n in ["lucky", "catch", "clang", "mark", "nail", "pop", "gulp", "fade", "curse", "wind", "ice"]:
		if not g.audio.streams.has("gun_" + n):
			missing.append("gun_" + n)
	ok(missing.is_empty(), "every gun has its models, picture and sound %s" % str(missing.slice(0, 6)))

# --------------------------------------------------------------- a fight

## This gun in your hands, full, and one enemy `far` ahead with lots of life.
## Every gun has a blast, a hit, a round (or a shot gun_tricks.gd draws) and
## handling of its own, and none of it changes how it shoots.
func test_gun_effects():
	var loads := {}
	var same := {}
	for k in GunData.WEAPONS:
		ok(GunFx.MOVES.has(k), "%s has its own handling" % k)
		var need: Array = ["mag"]
		for i in range(5):
			need.append_array(["m%d" % i, "h%d" % i])
		if not GunTricks.OWN.has(str(GunData.WEAPONS[k].get("shot", ""))):
			need.append("r0")
		var gone: Array = need.filter(func(n): return not ResourceLoader.exists("res://assets/voxel/vx_gfx_%s_%s.png" % [k, n]))
		ok(gone.is_empty(), "%s has all its effect models %s" % [k, gone])
		if GunFx.MOVES.has(k):
			var m: Dictionary = GunFx.MOVES[k]
			loads[str(m.load)] = true
			var how := str([m.back, m.up, m.turn, m.settle, m.get("after", ""), m.load, m.light])
			ok(not same.has(how), "%s doesn't handle just like another gun" % k)
			same[how] = k
			ok(float(m.blast) < 0.6 and Color(str(m.light)).v > 0.5, "its blast is short and lights the room")
			ok(GunFx.tip(k).x > 12.0, "and it knows where its muzzle is")
	ok(loads.size() >= 10, "ten ways to reload or more")

## The same, in a room.
func _effects_live():
	var e := _with("revolver")
	room.shoot_at(e.p)
	ok(room.flashes.any(func(f): return str(f.get("gun", "")) == "revolver") and room.bullets.any(func(b): return str(b.get("gun", "")) == "revolver"), "a shot carries which gun it came from")
	var kick: Dictionary = room.gfx.pose()
	room.t += 0.03
	kick = room.gfx.pose()
	ok(float(kick.back) > 1.0 and float(kick.up) > 0.5, "the revolver jumps back and up")
	room.t += 2.0
	kick = room.gfx.pose()
	ok(float(kick.back) == 0.0 and float(kick.turn) == 0.0, "and settles")
	var was: Vector2 = room.player.p
	var put: Array = GunFx.placed({"back": 0.0, "up": 0.0, "turn": TAU}, "highroller", was, 0.7)
	ok((put[0] as Vector2).distance_to(was) < 0.01, "a gun twirled right round ends up back in the hand")
	_run(0.5)
	ok(room.gfx.hit("goliath", was, 0.0, 14.0) and room.gfx.hits.size() >= 1 and not room.gfx.hit("", was, 0.0, 14.0), "hits show for a gun, not for a bare muzzle")
	_run(1.0)
	ok(room.gfx.hits.is_empty(), "and go away")

func _with(key: String, far := 90.0, hp := 1.0e5) -> Dictionary:
	var p = g.personal
	p.st().guns = [{"key": key, "r": 0}]
	p.st().gun = 0
	room.player.loaded = {}
	room.swapped()
	room.player.ammo = int(room.stats().mag)
	room.player.cool = 0.0
	room.player.bloom = 0.0
	room.player.pull_t = -99.0
	room.player.aim = false
	room.player.moving = false
	room.player.sprint = false
	room.player.roll = 0.0
	room.player.hp = p.max_hp()
	room.bullets.clear()
	room.enemies.clear()
	room.tricks.pools.clear()
	room.tricks.bolts.clear()
	room.tricks.wounds.clear()
	room.tricks.sticky.clear()
	room.tricks.fade = 0.0
	room.tricks.push = Vector2.ZERO
	room.player.p = _spot
	room.aim = _dir
	return _foe(far, hp)

func _foe(far: float, hp := 1.0e5, side := 0.0) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(_spot + _dir * far + _dir.orthogonal() * side, room.start_room, "")
	e.p = _spot + _dir * far + _dir.orthogonal() * side
	e.boss = false
	e.hp = hp
	e.max_hp = hp
	e.shield = 0.0
	e.state = "fight"
	return e

func _run(s: float, hold := false):
	for i in range(int(s / STEP)):
		room.t += STEP
		room.player.cool = maxf(0.0, float(room.player.cool) - STEP)
		if hold:
			room.player.sights = 1.0
			room.fire()
		room.step_gun(room.stats(), STEP)
		room.step_bullets(STEP)
		room.tricks.step(STEP)
		room.gfx.step(STEP)

## One shot at them: what it took off.
func _shot(e: Dictionary) -> float:
	var was := float(e.hp)
	room.player.cool = 0.0
	room.player.bloom = 0.0
	room.player.pull_t = -99.0
	room.player.sights = 1.0
	room.fire()
	room.player.reload = 0.0
	_run(0.35)
	return was - float(e.hp)

var _spot := Vector2.ZERO
var _dir := Vector2.RIGHT

## How far you can shoot down the open floor.
func _range():
	_spot = room.player.p          # t.open_floor() put you there
	_dir = Vector2.RIGHT
	var n := 0.0
	while n < 500.0 and room.los(_spot, _spot + _dir * (n + 10.0)) and room.floor_at(_spot + _dir * (n + 10.0)):
		n += 10.0
	return n

func test_abilities():
	var gr = g.ground
	var p = g.personal
	var had: Array = (p.st().guns as Array).duplicate(true)
	var gi := int(p.st().gun)
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "guard", "tier": 2, "seed": 77, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a site")
	room = g.scenes.mode_node
	t.open_floor(room)
	room.t = 50.0
	var len: float = _range()
	ok(len >= 180.0, "room to shoot (%d)" % int(len))
	var tr = room.tricks
	var e: Dictionary

	# Kessler
	e = _with("pistol")
	var d0 := _shot(e)
	room.player.ammo = 1
	ok(d0 > 0.0 and _shot(e) > d0 * 2.8, "the P9's last round hits three times as hard")
	e = _with("revolver")
	_run(2.2, true)
	var fanned := 6 - int(room.player.ammo)
	ok(fanned >= 5 or float(room.player.reload) > 0.0, "the Hammer is fanned while you hold the trigger")
	e = _with("smg")
	var r0: float = tr.rate(room.stats(), 10.0)
	_run(1.0, true)
	ok(tr.rate(room.stats(), 10.0) > r0 * 1.2, "the Hornet speeds up as it hits")
	e = _with("gravedigger", 90.0, 1.0)
	_shot(e)
	ok(e.dead and int(room.player.ammo) == int(room.stats().mag), "a Gravedigger kill puts the round back")
	e = _with("rifle", 16.0)
	var h0 := float(e.hp)
	room.player.sprint = true
	room.player.moving = true
	room.tricks.step(STEP)
	ok(float(e.hp) < h0 - 20.0, "sprinting into someone with the Lancer stabs them")

	# Atlas
	e = _with("oathkeeper")
	d0 = _shot(e)
	room.player.hp = p.max_hp() * 0.1
	ok(_shot(e) > d0 * 1.6, "the Oathkeeper hits harder when you are nearly down")
	e = _with("rampart")
	d0 = _shot(e)
	ok(float(e.get("marked", 0.0)) > 0.0, "the Rampart marks who it hits")
	e = _with("longbow", 60.0)
	var e2 := _foe(110.0)
	_shot(e)
	ok(float(e.hp) < 1.0e5 and float(e2.hp) < 1.0e5, "the Longbow goes through one into the next")
	e = _with("avalanche")
	tr.held = 0.0
	var gs: Dictionary = room.stats()
	tr.ready(gs)
	var wide := float(gs.spread)
	tr.held = 2.0
	gs = room.stats()
	tr.ready(gs)
	ok(float(gs.spread) < wide * 0.5, "the Avalanche tightens as you hold fire")
	e = _with("goliath", 100.0)
	ok(room.spare_size() == 4 and int(room.stats().mag) == 1, "the Goliath holds one shell and carries four")
	tr.burst({"trick": "siege", "blast": 90.0, "pw": 1.0}, e.p - _dir * 20.0)
	var p0: Vector2 = e.p
	_run(0.3)
	ok(((e.p as Vector2) - p0).dot(_dir) > 5.0, "its shell throws people away from it")

	# Rustbanner
	e = _with("stubhorn", 60.0)
	_shot(e)
	ok(((room.player.p as Vector2) - _spot).dot(_dir) < -3.0, "the Stubhorn shoves you back")
	e = _with("rivetdog")
	_shot(e)
	ok(tr.pace(e) == GunTricks.SLOW_K, "rivets slow them down")
	_run(2.5)
	ok(tr.pace(e) == 1.0, "for a while")
	e = _with("shotgun", 60.0)
	_run(1.8, true)
	ok(6 - int(room.player.ammo) >= 3, "holding the Breacher's trigger sends two shells")
	e = _with("cinderjaw", 50.0)
	e2 = _foe(50.0, 1.0e5, 20.0)
	_run(0.4, true)
	h0 = float(e.hp)
	_run(1.0)
	ok(float(e.hp) < h0 and (float(e2.get("burn", 0.0)) > 0.0 or float(e2.hp) < 1.0e5), "the Cinder Jaw's fire burns on and spreads")
	e = _with("flywheel", 60.0)
	_shot(e)
	var a0 := int(room.player.ammo)
	_run(3.0)
	ok(int(room.player.ammo) == a0 + 1 and float(e.hp) < 1.0e5, "a Flywheel blade cuts them and comes back to you")

	# Vharr
	e = _with("spitter")
	_shot(e)
	ok(tr.pools.size() == 1, "the Spitter leaves a pool of acid")
	h0 = float(e.hp)
	_run(1.0)
	ok(float(e.hp) < h0, "that burns whoever stands in it")
	room.player.ammo = 0
	room.player.reload = 0.0
	_run(4.0)
	ok(int(room.player.ammo) > 3 and room.ammo_text().contains("REGROWS"), "and it grows its rounds back")
	e = _with("gazer", 100.0)
	e.p = _spot + _dir.rotated(0.2) * 100.0
	_run(1.6, true)
	ok(float(e.hp) < 1.0e5, "the Gazer's needles find someone you aim beside")
	e = _with("ribcage", 50.0)
	_shot(e)
	h0 = float(e.hp)
	_run(1.0)
	ok(h0 < 1.0e5 and float(e.hp) < h0, "the Ribcage's spikes burst a moment later")
	e = _with("brood", 100.0)
	room.player.sights = 1.0
	room.fire()
	ok(room.bullets.size() == 1 and room.bullets[0].get("nade", false), "the Broodcaster lets a grub go")
	_run(2.0)
	ok(room.bullets.is_empty() and float(e.hp) < 1.0e5, "and it runs them down and bursts")
	e = _with("maw", 90.0, 1.0)
	r0 = tr.rate(room.stats(), 6.0)
	_shot(e)
	ok(e.dead and tr.rate(room.stats(), 6.0) > r0 * 1.2, "feeding the Maw speeds it up")

	# the Gilded Barrel
	e = _with("highroller")
	var best := 0.0
	var least := 1.0e9
	for i in range(6):
		var d := _shot(e)
		best = maxf(best, d)
		least = minf(least, d)
	ok(least > 0.0 and best > least * 3.5, "one chamber of the Highroller hits four times as hard")
	e = _with("sixkings")
	_run(0.8, true)
	ok(int(room.player.ammo) == 0, "holding Six Kings' trigger lets every barrel go")
	e = _with("jadefang")
	d0 = _shot(e)
	var dn := 0.0
	for i in range(8):
		dn = _shot(e)
	ok(dn > d0 * 1.6, "Jade Fang hits harder with every hit in a row")
	e = _with("longodds", 60.0)
	d0 = _shot(e)
	e.p = _spot + _dir * 170.0
	ok(_shot(e) > d0 * 1.1, "Long Odds hits harder from further off")
	e = _with("dragonmouth", 60.0)
	_shot(e)
	ok(not tr.pools.is_empty() and str(tr.pools[0].kind) == "embers" and float(e.get("burn", 0.0)) > 0.0, "Dragonmouth sets them and the floor on fire")

	# Umbra
	e = _with("whisper")
	e.state = "patrol"
	ok(tr.noise(room.stats()) == 0.0, "nobody hears a Whisper they didn't see")
	e = _with("shroud", 90.0, 1.0)
	ok(room.sees(e), "they see you")
	_shot(e)
	e2 = _foe(80.0)
	ok(e.dead and not room.sees(e2), "a Shroud kill hides you")
	_run(2.5)
	ok(room.sees(e2), "for two seconds")
	e = _with("hex", 90.0)
	e2 = _foe(90.0, 1.0e5, 25.0)
	_shot(e)
	ok(float(e.get("hexed", 0.0)) > 0.0 and float(e2.hp) == 1.0e5, "the Hex curses who it hits")
	room.hurt_enemy(e, 1.0e6, room.player.p)
	ok(e.dead and float(e2.hp) < 1.0e5, "and their death hurts the others")
	e = _with("harrow")
	_shot(e)
	ok(tr.pace(e) == 0.0 and tr.bolts.size() == 1, "a Harrow bolt pins them in place")
	room.player.p = tr.bolts[0].p
	_run(0.4)
	ok(tr.bolts.is_empty() and int(room.player.ammo) == 1, "and you can pick it up again")
	e = _with("nightfall")
	ok(tr.through({"trick": "phase"}, _spot, _spot + _dir * 10.0), "Nightfall's rounds pass through cover")

	# the rest
	e = _with("dmr")
	d0 = _shot(e)
	room.player.aim = true
	tr.stood = 2.0
	ok(_shot(e) > d0 * 1.8, "stand still and the Longshot hits twice as hard")
	e = _with("lmg")
	_run(1.0)
	ok(tr.dug() and tr.guard(_spot + _dir) < 1.0, "stand still with the Mauler and you are dug in")
	e = _with("machpistol", 60.0)
	_shot(e)
	ok(int(room.player.ammo) == int(room.stats().mag), "three hits from the Wasp make the burst free")
	# WarTech
	e = _with("knuckle", 60.0)
	room.player.sights = 1.0
	room.fire()
	_run(0.15)
	ok(float(e.get("stagger", 0.0)) > 0.0, "the Knuckle staggers up close")
	e = _with("warhound")
	d0 = _shot(e)
	for i in range(6):
		_shot(e)
	ok(_shot(e) > d0 * 1.5, "the Warhound's eighth round explodes")
	e = _with("ironclad")
	room.player.aim = true
	ok(tr.guard(_spot + _dir * 100.0) < 0.5 and tr.guard(_spot - _dir * 100.0) == 1.0, "the Ironclad's plate stops shots from the front only")
	room.player.aim = false
	ok(tr.guard(_spot + _dir * 100.0) == 1.0, "and only while you aim")
	e = _with("cerberus", 150.0)
	room.player.sights = 1.0
	room.fire()
	ok(room.bullets.size() == 3 and absf(angle_difference((room.bullets[0].v as Vector2).angle(), (room.bullets[2].v as Vector2).angle())) > 0.8, "the Cerberus sends three rockets, fanned out")
	for b in room.bullets:
		b.to = e.p
		b.life = 150.0 / 380.0 * 1.1
		b.life0 = b.life
	_run(1.2)
	ok(float(e.hp) < 1.0e5 - 60.0, "and they come back together on the crosshair")
	# Optimus
	e = _with("arcwelder", 70.0)
	h0 = float(e.hp)
	_run(0.4, true)
	var early := h0 - float(e.hp)
	_run(1.2, true)
	h0 = float(e.hp)
	_run(0.4, true)
	ok(early > 0.0 and h0 - float(e.hp) > early * 1.6, "the Arc Welder does more the longer it burns")
	e = _with("piledriver", 60.0)
	e.role = "heavy"
	e.face = (-_dir).angle()
	_run(0.4, true)
	ok(int(room.player.ammo) == 6, "the Pile Driver has to be loaded first")
	_run(0.6, true)
	ok(int(room.player.ammo) == 5 and float(e.hp) < 1.0e5 - 80.0 and not room.shielded(e, room.player.p), "then it smashes shields aside")
	e = _with("sapper", 100.0)
	_shot(e)
	_run(0.5)
	ok(tr.sticky.size() == 1 and float(e.hp) > 1.0e5 - 20.0, "the Sapper's charge sticks and waits")
	room.reload()
	ok(tr.sticky.is_empty() and float(e.hp) < 1.0e5 - 20.0, "until you reload")
	# Helix
	e = _with("volt")
	for i in range(9):
		_shot(e)
	ok(float(e.get("shocked", 0.0)) <= 0.0, "nine hits from the Volt don't stun")
	_shot(e)
	ok(float(e.get("shocked", 0.0)) > 0.0, "the tenth does")
	e = _with("echo")
	_shot(e)
	h0 = float(e.hp)
	_run(0.6)
	ok(float(e.hp) < h0, "the Echo's hit lands again")
	e = _with("frostline", 70.0)
	_run(0.35, true)
	ok(tr.pace(e) < 0.95 and not tr.frozen(e), "the Frostline slows them")
	_run(1.0, true)
	ok(tr.frozen(e), "then freezes them")
	_run(3.0)
	ok(not tr.frozen(e), "and they thaw")
	e = _with("prism", 60.0)
	e2 = _foe(120.0, 1.0e5, 21.0)
	var e3 := _foe(120.0, 1.0e5, -21.0)
	_shot(e)
	ok(float(e.hp) < 1.0e5 and float(e2.hp) < 1.0e5 and float(e3.hp) < 1.0e5, "the Prism's beam splits behind the first body")
	e = _with("coilstorm", 60.0)
	e2 = _foe(80.0, 1.0e5, 40.0)
	_shot(e)
	ok(float(e2.hp) < 1.0e5, "the Coilstorm's arc jumps to the next one")
	# Corvane
	e = _with("magistrate")
	d0 = _shot(e)
	room.player.aim = true
	tr.aimed = 0.1
	ok(_shot(e) > d0 * 1.8, "aim and fire at once, and the Magistrate hits twice as hard")
	tr.aimed = 2.0
	ok(_shot(e) < d0 * 1.2, "wait, and it doesn't")
	e = _with("verdict", 60.0)
	d0 = _shot(e)
	var one: float = float(room.stats().dmg)
	ok(d0 > one * 3.6, "two hits and the Verdict's third doubles (%.1f of %.1f)" % [d0, one])
	e = _with("gavel", 60.0)
	e.role = "heavy"
	e.face = (-_dir).angle()
	_shot(e)
	ok(not room.shielded(e, room.player.p), "the Gavel knocks a shield aside")
	e = _with("nightjar")
	d0 = _shot(e)
	e = _with("nightjar")
	e.state = "patrol"
	ok(_shot(e) > d0 * 2.5, "the Nightjar hits three times as hard on the unaware")
	# drawing them all runs clean
	for k in ["spitter", "dragonmouth", "flywheel", "harrow", "hex", "brood", "gazer", "goliath", "cinderjaw", "cerberus", "sapper", "frostline", "coilstorm", "piledriver", "arcwelder"]:
		e = _with(k, 90.0)
		room.player.sights = 1.0
		room.fire()
		_run(0.12)
		room.queue_redraw()
	_effects_live()
	p.st().guns = had
	p.st().gun = gi
	gr.abandon()
	g.scenes.exit({})

# ----------------------------------------------------- attachments (gun_mods.gd)

func test_mod_models():
	var v = load("res://src/art/voxel.gd").new(null)
	var d: Dictionary = GunMods.data()
	for m in GunMods.MODS:
		ok(d.mods.has(m) and str(d.mods[m].slot) == str(GunMods.MODS[m].slot), "%s has a shape for its place" % m)
		ok(v.has_sprite("vx_gmod_" + m), "and a model of its own")
	for k in GunData.WEAPONS:
		var w: Dictionary = GunData.WEAPONS[k]
		if not d.guns.has(k):
			ok(str(w.get("maker", "")).contains("Vharr") or str(w.get("house", "")) == "brood" or w.get("rare", false), "%s: only grown guns take no attachments" % k)
			continue
		ok(not GunMods.places(k).is_empty() or w.get("rare", false), "%s has a place for one" % k)
	# in every way a gun is drawn, for a long gun and a sidearm
	for gd in [{"key": "rifle", "mods": {"sight": "farglass", "muzzle": "longbarrel", "under": "bipod"}}, {"key": "pistol", "mods": {"sight": "spark", "muzzle": "hush", "under": "lamp"}}]:
		for pose in d.guns[gd.key].poses:
			var base: Dictionary = v.sprite("vx_%s_%s" % [pose, gd.key])
			var s: Dictionary = v.sprite("vx_%s_%s%s" % [pose, gd.key, GunMods.tag(gd)])
			ok(s != null and s.tex != base.tex, "%s shows what is on it (%s)" % [gd.key, pose])
			if s == null or s.tex == base.tex:
				continue
			var im: Image = Packed.pixels(s.tex)
			ok(im.get_width() == int(s.w) * (1 + int(s.depth)) and im.get_height() == int(s.h), "its sheet has all its slices")
			ok((int(s.w) - int(base.w)) % 2 == 0 and (int(s.h) - int(base.h)) % 2 == 0, "and it stays where the gun was")
			ok(_solid(s) > _solid(base) + 40, "with more to it than the bare gun")
	ok(v.sprite("vx_gun_spitter+hush").tex == v.sprite("vx_gun_spitter").tex, "a Vharr gun stays as it is")
	v.free()

## How many voxels a model has.
func _solid(s: Dictionary) -> int:
	var im: Image = Packed.pixels(s.tex)
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	var px := im.get_region(Rect2i(int(s.w), 0, int(s.w) * int(s.depth), int(s.h))).get_data()
	var n := 0
	for i in range(3, px.size(), 4):
		n += int(px[i] > 0)
	return n

func test_mod_rules():
	var p = g.personal
	var gm = g.gmods
	var lo = g.loadout
	gm.have().clear()
	var gd := {"key": "rifle", "r": 1}
	var bare: Dictionary = p.gun_stats(gd)
	ok(not gm.fit(gd, "hush") and GunMods.on(gd).is_empty(), "you can't fit what you don't have")
	g.S.credits = 10000.0
	ok(gm.buy("hush") and gm.loose("hush") == 1 and is_equal_approx(float(g.S.credits), 10000.0 - gm.price("hush")), "buying one costs its price")
	ok(gm.fit(gd, "hush") and gm.loose("hush") == 0 and GunMods.tag(gd) == "+hush", "fitting it uses it up")
	gm.add("howler")
	ok(gm.fit(gd, "howler") and gm.loose("hush") == 1 and GunMods.on(gd) == ["howler"], "one to a place: the old one comes off and stays yours")
	gm.strip(gd)
	ok(not gd.has("mods") and gm.loose("howler") == 1, "taking it off gives it back")
	gm.add("longbarrel")
	ok(not gm.fit({"key": "goliath"}, "longbarrel") and not gm.fit({"key": "spitter"}, "longbarrel"), "only where there is a place for it")
	for m in GunMods.MODS:
		var with := {"key": "rifle", "r": 1, "mods": {GunMods.MODS[m].slot: m}}
		var s: Dictionary = p.gun_stats(with)
		ok(s.hash() != bare.hash(), "%s changes how the gun works" % m)
	# in a container, on the floor and back
	gd = {"key": "rifle", "r": 2, "mods": {"muzzle": "hush", "under": "bipod"}}
	var k: String = GunMods.item_key(gd)
	ok(k == "gun:rifle:2:hush+bipod" and GunMods.from_item(k).hash() == {"key": "rifle", "r": 2, "mods": {"muzzle": "hush", "under": "bipod"}}.hash(), "a gun in a box keeps what is on it (%s)" % k)
	ok(GunMods.from_item("gun:rifle:2").hash() == {"key": "rifle", "r": 2}.hash() and GunMods.item_key({"key": "smg"}) == "gun:smg:0", "a bare one is written as before")
	var had: Array = (p.st().guns as Array).duplicate(true)
	p.st().guns = [gd.duplicate(true)]
	p.st().gun = 0
	var box: Dictionary = lo.make_box("t_mods", "", 0, Vector2.ZERO)
	ok(box.items.any(func(it): return str(it.k) == k), "so does a body box")
	lo.boxes().erase(box)
	# found guns
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var n := 0
	for i in range(200):
		n += int(GunMods.found("gun:rifle:1", r) != "gun:rifle:1")
	ok(n > 40 and n < 100, "some better guns are found with one on (%d in 200)" % n)
	ok(GunMods.found("gun:rifle:0", r) == "gun:rifle:0", "plain ones never")
	# taken apart, what was on it is left over
	gm.have().clear()
	lo.stowed().clear()
	lo.stowed().append(gd.duplicate(true))
	ok(g.crafting.apart.take("gun:pack:0", "workshop") and gm.loose("hush") == 1 and gm.loose("bipod") == 1, "taking a gun apart leaves you its attachments")
	p.st().guns = had
	p.st().gun = 0
	# the bench
	for m in GunMods.MODS:
		var b: Dictionary = g.crafting.bp("gunmod_" + m)
		ok(not b.is_empty() and is_equal_approx(float(b.get("ref", 0)), gm.price(m)) and str(b.name) == str(GunMods.MODS[m].name), "%s has a blueprint at its shop price" % m)
		ok(b.get("known", false) or not (b.sources as Array).is_empty(), "that you know or can find")
	var spark: Dictionary = g.crafting.bp("gunmod_spark")
	for i in spark.mats:
		g.S.stock[int(i)] = int(spark.mats[i])
	g.crafting.st().queue.clear()
	gm.have().clear()
	ok(g.crafting.craft("gunmod_spark", "workshop"), "a sight can be made (%s)" % g.crafting.lock("gunmod_spark", "workshop"))
	g.crafting.step(600.0)
	ok(gm.loose("spark") == 1, "and is yours when the bench is done")

func test_mod_page():
	var p = g.personal
	var gm = g.gmods
	var had: Array = (p.st().guns as Array).duplicate(true)
	gm.have().clear()
	gm.add("farglass")
	p.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	p.st().gun = 0
	var inv = g.ui.w_inventory
	var box := VBoxContainer.new()
	inv.build_body(box, Callable(), 1100.0)
	var open: Array = box.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("fit"))
	ok(open.size() == 2, "each gun's card opens its attachments (%d)" % open.size())
	open[0].pressed.emit()
	box.free()
	box = VBoxContainer.new()
	inv.build_body(box, Callable(), 1100.0)
	var on: Array = box.find_children("*", "Button", true, false).filter(func(b): return str(b.get_meta("mod", "")) == "farglass")
	ok(on.size() == 1, "the page offers the one you have")
	on[0].pressed.emit()
	ok(GunMods.on(p.st().guns[0]) == ["farglass"], "and fits it")
	box.free()
	inv.screen.fit = null
	# in the shop you can buy one straight onto the gun
	var page = GunFit.new(g, p.st().guns[0], Callable(), 1.0)
	box = VBoxContainer.new()
	g.S.credits = 5000.0
	page.build(box, Callable(), 1100.0)
	var buys: Array = box.find_children("*", "Button", true, false).filter(func(b): return str(b.get_meta("mod", "")) == "hush")
	buys[0].pressed.emit()
	ok(GunMods.on(p.st().guns[0]) == ["farglass", "hush"] and float(g.S.credits) < 5000.0, "a shop's bench sells and fits in one go")
	box.free()
	var stock: Array = Items.new(g).stock("guns")
	ok(stock.any(func(i): return str(i.kind) == "gunbench") and stock.filter(func(i): return str(i.kind) == "gunmod").size() == 2, "gun shops have the bench and two on show")
	p.st().guns = had

func test_mod_fight():
	var gr = g.ground
	var p = g.personal
	var had: Array = (p.st().guns as Array).duplicate(true)
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "guard", "tier": 2, "seed": 77, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a site")
	room = g.scenes.mode_node
	t.open_floor(room)
	room.t = 50.0
	_range()
	var e: Dictionary = _with("rifle", 100.0)
	var gd: Dictionary = p.gun()
	var d0 := _shot(e)
	var loud: float = room.tricks.noise(room.stats())
	ok(GunMods.reach(gd) == 0.0, "the flash comes out of a bare gun's muzzle")
	GunMods.put_on(gd, "hush")
	var d1 := _shot(e)
	ok(room.tricks.noise(room.stats()) < loud * 0.5 and d1 < d0, "a silencer is quiet and takes a little off the shot")
	ok(GunMods.reach(gd) > 0.0, "the flash comes out of its end")
	GunMods.put_on(gd, "bipod")
	var s: Dictionary = room.stats()
	ok(GunMods.steady(s, {"moving": false}, 0.0) < GunMods.steady(s, {"moving": true}, 0.0) * 0.6, "a bipod steadies you when you stand still")
	GunMods.put_on(gd, "farglass")
	s = room.stats()
	ok(GunMods.steady(s, {"aim": true, "aim_t0": 10.0}, 10.0) > GunMods.steady(s, {"aim": true, "aim_t0": 10.0}, 11.0) * 2.0, "the Farglass takes a moment to settle")
	var hip := GunMods.scatter(s, {}, 0.0)
	ok(hip > GunMods.scatter(s, {"aim": true}, 0.0) * 5.0 and hip > 0.12, "hipfire goes wide, the sights bring it in (%.2f)" % hip)
	GunMods.put_on(gd, "lamp")
	ok(room.SiteDark.reach(room) > room.SiteDark.BEAM_LEN * 1.4 and bool(room.stats().laser), "the lamp reaches further and has a laser")
	gd.erase("mods")
	ok(room.SiteDark.reach(room) == room.SiteDark.BEAM_LEN, "bare again, all as before")
	p.st().guns = had
	p.st().gun = 0
	gr.st().active = {}
	g.scenes.exit({})
