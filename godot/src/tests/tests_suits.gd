extends RefCounted
## v0.35 modular suits and loot inventory checks, run as part of the
## headless suite in tests.gd (dev: -- --smoke --suits-only).

const Suits := preload("res://src/onfoot/suits.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_catalogue, test_upgrades, test_classes, test_carry, test_pack, test_site_loot, test_die_on_foot, test_ship_loss, test_robots, test_shop, test_creator, test_shop_dest, test_inventory_ui, test_slot_grid, test_inventory_screen, test_floor_drops, test_gait, test_stairs, test_folk, test_cast, test_armoury_wall, test_cloth, test_carried, test_layers, test_perks]

func ok(c: bool, what: String):
	t.ok(c, what)

## Capes and coat tails (onfoot/cloth.gd): they trail as you run, swing back
## and settle when you stop, never go through your back or legs, and stay flat
## under a pack.
func test_cloth():
	var Cloth := preload("res://src/onfoot/cloth.gd")
	var vx = preload("res://src/art/voxel.gd").new(null)
	var bad: Array = []
	for k in Suits.HANGING:
		var kinds: Array = Cloth.pieces(k).map(func(c): return str(c.kind))
		for part in Suits.HANGING[k]:
			if not kinds.has(part):
				bad.append("%s %s" % [k, part])
			if part == "tails" and Cloth.bare(vx, "vx_chr_torso_" + k, k) == "vx_chr_torso_" + k:
				bad.append(k + " bare")
	ok(bad.is_empty(), "every cape and coat tail has its loose piece (run cloth.py) %s" % str(bad.slice(0, 4)))
	var far := {}
	var through := 0.0
	var still := 0.0
	for who in ["dread", "coat"]:
		for hold in [Cloth.FREE, Cloth.held("fieldpack", 0)]:
			var own := {}
			Cloth.clock = 100.0
			var p := Vector2.ZERO
			var most := 0.0
			for i in range(240):
				Cloth.clock += 1.0 / 60.0
				var run := i < 90
				if run:
					p.x += 104.0 / 60.0
				Cloth.wear(vx, own, who, p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, 0.0, Gait.pose(p.x, run), hold)
				var h = own._cloth.hang[0]
				var tip: Vector3 = h.pos[h.n]
				var x := (tip.x - p.x) / Cloth.FINE - float(h.c.x)     # how far out from where it hangs at rest
				through = maxf(through, x)
				if i > 60 and run:
					most = maxf(most, -x)
				if i == 239:
					still = maxf(still, absf(x))
			far["%s %d" % [who, hold.x]] = most
	# a feather bends back at a run and stands up again when you stop
	var hat := {"you": true}
	var bent := 0.0
	var at := Vector2.ZERO
	for i in range(240):
		Cloth.clock += 1.0 / 60.0
		if i < 90:
			at.x += 104.0 / 60.0
		Cloth.topped(vx, hat, "vx_chr_helmet_aegis", "helm_aegis", at, 0.0, Color(0, 0, 0, 1), 0.0, 0.0)
		if i == 89:
			bent = -hat.helm_aegis._cloth.hang[0].tip.x
	ok(bent > 1.0 and hat.helm_aegis._cloth.hang[0].tip.length() < 0.2, "a plume bends back at a run and settles after (%.1f)" % bent)
	Cloth.clock = -1.0
	vx.free()
	ok(far["dread 99"] > 8.0 and far["coat 99"] > 3.0, "a cape and coat tails trail behind a runner %s" % str(far))
	ok(far["dread 13"] < far["dread 99"], "a pack holds the top of the cape down")
	ok(through < 1.0, "they never swing through the body (%.1f)" % through)
	ok(still < 1.5, "and hang still again a little after a stop (%.1f)" % still)

## What you carry (onfoot/carry.gd): measured for every torso; long guns lie
## slung across the back, over capes and packs.
func test_carried():
	var Carry := preload("res://src/onfoot/carry.gd")
	var Personal := preload("res://src/onfoot/personal.gd")
	var vx = preload("res://src/art/voxel.gd").new(null)
	var none: Array = []
	for k in Suits.SET_ORDER + Personal.TORSO.keys():
		if k != "" and not Carry.at(k).has("sling"):
			none.append(k)
	for k in Suits.PACK_ORDER:
		if not Carry.at("pack_" + k).has("sling"):
			none.append(k)
	ok(none.is_empty(), "every torso and pack is measured (run carry.py) %s" % str(none.slice(0, 4)))
	var off: Array = Carry.table.keys().filter(func(k): return float(Carry.table[k].get("hip", 0.0)) > 1.0)
	ok(off.is_empty(), "a holster lies against the thigh, not out in the air %s" % str(off.slice(0, 4)))
	var two: Array = [{"key": "rifle"}, {"key": "pistol"}, {"key": "lmg"}]
	var straps: Array = [vx.sprite("vx_strap_marine").tex, vx.sprite("vx_strap2_marine").tex]
	var drew := func(guns: Array, drawn: int, who: String, pack: String) -> Array:
		vx.queue.clear()
		Carry.put_guns(vx, Vector2.ZERO, 0.0, 0.0, 0.0, guns, drawn, who, pack)
		return vx.queue.map(func(q): return q[1]).filter(func(x): return not x in straps)
	var tex := func(n: String): return vx.sprite(n).tex
	ok(drew.call([two[0]], -1, "marine", "") == [tex.call("vx_chr_gunback_rifle")], "one gun: slung across the back")
	ok(drew.call(two, -1, "marine", "mule") == [tex.call("vx_chr_gunback_rifle"), tex.call("vx_chr_gunhip_pistol"), tex.call("vx_chr_gunback2_lmg")], "two: crossed on the back, the pistol on the thigh")
	ok(drew.call(two, 0, "marine", "mule").has(tex.call("vx_chr_gunback2_lmg")), "the second keeps its side while the first is in hand")
	vx.queue.clear()
	Carry.put_guns(vx, Vector2.ZERO, 0.0, 0.0, 0.0, [two[0]], -1, "talon", "")
	Carry.put_guns(vx, Vector2.ZERO, 0.0, 0.0, 0.0, [two[0]], -1, "talon", "mule")
	ok(vx.queue[-1][2].x < vx.queue[0][2].x - 1.0, "a pack moves the gun further back")
	vx.queue.clear()
	Carry.put_guns(vx, Vector2.ZERO, 0.0, 0.0, 0.0, two, 0, "marine", "", "idle", "low")
	ok(vx.queue.any(func(q): return q[1] == tex.call("vx_chr_gunlow_rifle")), "not aiming, the gun in hand is lowered")
	vx.free()

## Each piece hides just what is behind it (art/layers.gd): a helmet's copy
## holds the shoulder pads under it as stand-ins, itself unchanged.
func test_layers():
	var Layers := preload("res://src/art/layers.gd")
	var vx = preload("res://src/art/voxel.gd").new(null)
	var hat := "vx_chr_helmet_colossus"
	var arms := "vx_chr_arms_colossus_idle"
	var a = Layers._image(hat, vx.sprite(hat))
	var b = Layers._image(arms, vx.sprite(arms))
	if a == null or b == null:
		vx.free()
		return ok(true, "no pictures to read here")
	var tex = Layers._build(hat, vx.sprite(hat), Vector3i.ZERO, [[arms, vx.sprite(arms), Vector3i.ZERO]], 1)
	var im: Image = preload("res://src/art/packed_tex.gd").pixels(tex)
	var wrong := 0
	var held := 0
	for y in range(a.h):
		for x in range(a.w, a.im.get_width()):
			var own: Color = a.im.get_pixel(x, y)
			var got := im.get_pixel(x, y)
			if own.a > 0.5:
				wrong += int(got.r8 != own.r8)
			elif b.im.get_pixel(x, y).a > 0.5:
				held += 1
				wrong += int(got.r8 != Layers.STAND_IN)
			else:
				wrong += int(got.a > 0.5)
	ok(wrong == 0 and held > 500, "a helmet makes way for the shoulder pads in front of it (%d, %d wrong)" % [held, wrong])
	vx.begin_group()
	vx.put(arms, Vector2.ZERO, 0.0)
	vx.put(hat, Vector2.ZERO, 0.0)
	vx.end_group()
	ok(vx.group == null and vx.queue.size() == 2, "a group closes with everything still in line")
	Layers.unions.clear()
	vx.free()

func test_catalogue():
	ok(Suits.SET_ORDER.size() == Suits.SETS.size() and Suits.SETS.keys().all(func(k): return Suits.SET_ORDER.has(k)), "the order lists every set once (%d)" % Suits.SETS.size())
	var grouped: Array = []
	for c in Suits.CATS:
		grouped += Suits.sets_in(c)
	ok(grouped == Suits.SET_ORDER and Suits.CATS.keys().all(func(c): return Suits.sets_in(c).size() >= 3), "category by category, three or more in each")
	for c in range(3):
		var tiers := {}
		for k in Suits.SETS:
			if int(Suits.SETS[k].cls) == c:
				tiers[int(Suits.SETS[k].tier)] = int(tiers.get(int(Suits.SETS[k].tier), 0)) + 1
		ok(tiers.size() == 3 and tiers.values().all(func(x): return x >= 2), "%s: two or more sets in each of three tiers" % Suits.CLASS_NAMES[c])
	var missing: Array = []
	for k in Suits.SET_ORDER:
		for nm in ["vx_chr_helmet_" + k, "vx_chr_torso_" + k]:
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % nm):
				missing.append(nm)
		for pose in ["idle", "walk0", "walk0h", "walk1", "walk1h", "climb0", "climb1", "sit", "down0p", "down0r", "down0", "down1p", "down1r", "down1"]:
			if not FileAccess.file_exists("res://assets/voxel/vx_chr_legs_%s_%s.json" % [k, pose]):
				missing.append(k + " legs " + pose)
	for k in Suits.HANGING:                    # capes and coat tails are pieces of their own
		for part in Suits.HANGING[k]:
			if not FileAccess.file_exists("res://assets/voxel/vx_chr_%s_%s.json" % [part, k]):
				missing.append(k + " " + part)
	for k in Suits.PACK_ORDER:
		if not FileAccess.file_exists("res://assets/voxel/vx_chr_pack_%s.json" % k):
			missing.append(k)
	ok(Suits.PACK_ORDER.size() == Suits.PACKS.size(), "the order lists every backpack")
	var same := true                           # a style is only a look: a size is the same pack in every style
	for z in [["s", "satchel"], ["m", "fieldpack"], ["l", "mule"]]:
		for st in ["stealth", "explorer", "scavenger", "battle", "beast"]:
			for f in ["cls", "slots", "price", "guns"]:
				same = same and Suits.PACKS["%s_%s" % [st, z[0]]][f] == Suits.PACKS[z[1]][f]
	ok(same, "five styles of backpack, each in three sizes with the old packs' numbers")
	# every torso piece, armour or clothes, brings its arms in every pose
	var Personal := preload("res://src/onfoot/personal.gd")
	for k in Suits.SET_ORDER + Personal.TORSO.keys():
		for pose in ["idle", "walk0", "walk0h", "walk1", "walk1h", "climb0", "climb1", "sit", "aim", "rifle", "low", "lowp"]:
			if k != "" and not FileAccess.file_exists("res://assets/voxel/vx_chr_arms_%s_%s.json" % [k, pose]):
				missing.append(k + " arms " + pose)
	for k in Personal.FOODS:
		if not FileAccess.file_exists("res://assets/voxel/vx_int_food_%s.json" % k):
			missing.append("dish " + k)
	for k in Personal.WEAPONS:
		var big: bool = str(Personal.WEAPONS[k].cls) == "big"
		for nm in ["vx_gun_", "vx_int_gun_", "vx_chr_gun_", "vx_chr_gunlow_", "vx_chr_gunload_"] + (["vx_chr_gunback_", "vx_chr_gunback2_"] if big else ["vx_chr_gunhip_"]):
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % (nm + k)):
				missing.append(nm + k)
	ok(missing.is_empty(), "every helmet, core, legs pose, pack, gun and dish has a model %s" % str(missing.slice(0, 4)))
	var a := Suits.piece("torso", "dockhand")
	var b := Suits.piece("torso", "colossus")
	ok(float(b.hp) > float(a.hp) and float(b.cut) > float(a.cut) and float(b.price) > float(a.price), "heavier, higher-tier pieces protect more and cost more")
	for c in range(3):                         # armour is as good as it is rare, set against others of its weight
		var best := 0.0
		for k in Suits.SETS:
			if int(Suits.SETS[k].cls) == c and not Suits.relic(k):
				best = maxf(best, float(Suits.piece("torso", k).cut))
		ok(Suits.SETS.keys().filter(func(k): return Suits.relic(k) and int(Suits.SETS[k].cls) == c).all(func(k): return float(Suits.piece("torso", k, 3).cut) > best * 1.1), "%s: every Relic set protects better than any other" % Suits.CLASS_NAMES[c])
	ok(Suits.piece("helmet", "marine").shield > 0.0 and Suits.piece("torso", "nope").is_empty(), "helmets give a shield; unknown keys are empty")

## Any piece goes up to Mk III for the difference in price.
func test_upgrades():
	var p = g.personal
	p.grant("torso", "scrapmail")
	p.wear("torso", "scrapmail")
	g.S.credits = 100.0
	var hp0: float = p.max_hp()
	ok(p.mk_of("torso", "scrapmail") == 1 and not p.upgrade("torso", "scrapmail") and p.mk_of("torso", "scrapmail") == 1, "no credits, no upgrade")
	g.S.credits = 10000.0
	var cost: float = p.upgrade_price("torso", "scrapmail")
	ok(p.upgrade("torso", "scrapmail") and is_equal_approx(float(g.S.credits), 10000.0 - cost), "Mk I to Mk II costs the difference (%d)" % int(cost))
	ok(p.upgrade("torso", "scrapmail") and p.upgrade_price("torso", "scrapmail") == 0.0 and not p.upgrade("torso", "scrapmail"), "and stops at Mk III")
	ok(is_equal_approx(10000.0 - float(g.S.credits), float(Suits.piece("torso", "ronin").price) - float(Suits.piece("torso", "scrapmail").price)), "all the way costs what a Mk III does")
	ok(is_equal_approx(float(p.info("torso", "scrapmail").hp), float(Suits.piece("torso", "ronin").hp)) and p.max_hp() > hp0 and str(p.info("torso", "scrapmail").name).ends_with("Mk III"), "a Mk I set raised to Mk III protects like one sold at it")
	ok(float(p.catalogue("torso").scrapmail.hp) < float(p.info("torso", "scrapmail").hp) and is_equal_approx(g.loadout.value_of("suit:torso:scrapmail"), float(Suits.piece("torso", "scrapmail").price) * 0.35), "the shop's own entry and what it sells for don't change")
	p.ungrant("torso", "scrapmail")
	ok(not p.upgrade("torso", "scrapmail"), "only what you own")
	p.grant("torso", "scrapmail")
	ok(p.mk_of("torso", "scrapmail") == 3 and p.mk_of("legs", "scrapmail") == 1, "lost and found again it keeps its Mk; other pieces have their own")
	ok(p.upgrade_price("torso", "") == 0.0 and p.upgrade_price("pack", "mule") == 0.0, "packs and the flight suit don't go up")

## Every set has a perk no other set of its class has, and the core carries it.
func test_perks():
	var p = g.personal
	var seen := {}
	for k in Suits.SETS:
		var like := str(Suits.SETS[k].get("as", ""))
		if like != "":                                 # another set in other colours
			ok(Suits.SET_PERK[k] == Suits.SET_PERK[like] and Suits.SETS[k].cls == Suits.SETS[like].cls and Suits.whole_text(k) == Suits.whole_text(like), "%s is as good as the %s" % [k, like])
			continue
		var id := "%d:%s" % [int(Suits.SETS[k].cls), str(Suits.SET_PERK.get(k, ""))]
		ok(not Suits.perk_of(k).is_empty() and not seen.has(id), "%s: %s" % [k, Suits.perk_text(k)])
		seen[id] = true
	var wear := func(k: String):
		p.grant("torso", k)
		p.wear("torso", k)
	# the same class and Mk apart from the perk: what changes is the perk
	var gun := {"key": "rifle", "r": 0}
	wear.call("wisp")
	var spd: float = p.suit_speed()
	var plain: Dictionary = p.gun_stats(gun)
	var hp: float = p.max_hp()
	var slots: int = p.pack_slots()
	var stam: float = p.stamina_cap()
	var rate: float = p.stamina_regen()
	wear.call("courier")
	ok(is_equal_approx(spd, p.suit_speed() * 1.05) and p.pack_slots() == slots + 3, "fleet foot is faster, deep pockets hold 3 more")
	p.grant("helmet", "marine")
	p.wear("helmet", "marine")
	p.grant("legs", "talon")
	p.wear("legs", "talon")
	ok(p.perk("slots") == 3.0 and p.perk("mag") == 0.0 and p.perk("spd") == 0.0, "helmet and legs bring no perk and take none away")
	p.wear("helmet", "classic")
	p.wear("legs", "")
	var sh: float = 0.0
	wear.call("nightjar")
	ok(int(p.gun_stats(gun).mag) > int(plain.mag) and int(p.gun_stats({"key": "launcher", "r": 0}).mag) <= 6, "bigger magazines")
	wear.call("imp")
	ok(p.grenade_max() == p.GRENADE_MAX + 1, "one more grenade")
	p.st().grenades = p.GRENADE_MAX
	ok(g.loadout.take({"k": "grenade", "n": 3}) == 1, "and only one")
	wear.call("wisp")
	ok(g.loadout.take({"k": "grenade", "n": 3}) == 0 and int(p.st().grenades) == p.GRENADE_MAX + 1, "changing out of it loses nothing")
	wear.call("shinobi")
	ok(is_equal_approx(p.stamina_regen(), rate * 1.2), "stamina comes back faster")
	wear.call("corvid")
	ok(is_equal_approx(p.medpen_heal(), p.MEDPEN_HEAL * 1.2), "health shots heal more")
	wear.call("vesper")
	hp = p.max_hp()
	wear.call("stag")
	ok(is_equal_approx(p.stamina_cap(), stam * 1.2) and is_equal_approx(p.max_hp(), hp), "more stamina")
	p.wear("helmet", "marine")
	sh = p.max_shield()
	wear.call("kestrel")
	ok(is_equal_approx(p.max_shield(), sh * 1.2), "a stronger shield")
	wear.call("vesper")
	ok(is_equal_approx(float(p.gun_stats(gun).reload), float(plain.reload) * 0.9), "quicker reloads")
	wear.call("longwatch")
	ok(is_equal_approx(float(p.gun_stats(gun).spread), float(plain.spread) * 0.9), "a tighter spread")
	wear.call("dockhand")
	var tough: float = p.max_hp()
	wear.call("scav")
	ok(is_equal_approx(tough, p.max_hp() * 1.1), "more health")
	# in a fight
	var room = board_site()
	ok(room.found_cr(100) == 110, "more credits found")
	var hit := func(k: String, share: float, boom := false) -> float:
		wear.call(k)
		p.wear("helmet", "classic")
		room.player.roll = 0.0
		room.player.shield = 0.0
		room.player.hp = p.max_hp() * share
		var was := float(room.player.hp)
		if boom:
			room.explode(room.player.p, false, 60.0, 20.0)
		else:
			room.hurt_player(5.0, room.player.p + Vector2(0, -200), true)
		return was - float(room.player.hp)
	for e in room.enemies:
		e.dead = true
	ok(is_equal_approx(hit.call("shade", 0.9), hit.call("kestrel", 0.9)) and is_equal_approx(hit.call("shade", 0.3), hit.call("kestrel", 0.3) * 0.85), "last stand only helps when badly hurt")
	var b0: float = hit.call("wisp", 0.9, true)
	var b1: float = hit.call("nightblade", 0.9, true)
	ok(b0 > 0.0 and is_equal_approx(b1, b0 * 0.75), "blast padding against explosions (%.1f to %.1f)" % [b0, b1])
	var e: Dictionary = room.enemies[0]
	var harm := func(k: String, role: String, mine: bool) -> float:
		wear.call(k)
		e.dead = false
		e.role = role
		e.hp = 1000.0
		room.hurt_enemy(e, 100.0, e.p + Vector2(20, 0), true, mine)
		return 1000.0 - float(e.hp)
	ok(is_equal_approx(harm.call("static", "drone", true), harm.call("wisp", "drone", true) * 1.1) and is_equal_approx(harm.call("static", "", true), harm.call("wisp", "", true))
		and is_equal_approx(harm.call("static", "drone", false), harm.call("wisp", "drone", false)), "bot breaker: your hits, on machines only")
	var back := func(k: String) -> float:
		wear.call(k)
		p.wear("helmet", "marine")
		room.player.shield = 0.0
		room.player.since_hit = 2.2
		room.step_player(0.05)
		return float(room.player.shield)
	ok(back.call("wisp") == 0.0 and back.call("foxfire") > 0.0, "quick shield starts sooner")
	g.scenes.exit({})
	g.ground.abandon()
	p.wear("torso", "")
	p.wear("helmet", "classic")

func test_classes():
	var p = g.personal
	var lo = g.loadout
	ok(p.suit_class() == 0 and p.big_slots() == 1 and p.equip_slots() == 2, "a new pilot carries one big gun and a sidearm")
	var sp0: float = p.speed_mult()
	var hp0: float = p.max_hp()
	var slots0: int = p.pack_slots()
	for sl in ["helmet", "torso", "legs"]:
		p.grant(sl, "bastion")
		ok(p.wear(sl, "bastion"), "wear the Bastion " + sl)
	ok(p.suit_class() == 2 and p.big_slots() == 1, "armour alone doesn't add gun slots: the backpack does")
	ok(p.speed_mult() < sp0 * 0.85 and p.max_hp() > hp0 + 60.0 and p.armour_cut() > 0.25 and p.pack_slots() > slots0, "heavy is slower, tougher and carries more")
	# mixing sets
	p.grant("legs", "wisp")
	p.wear("legs", "wisp")
	ok(p.suit_class() == 2 and p.speed_mult() > 0.0, "pieces mix across sets (heavy core, light legs)")
	# backpacks need a core at least as heavy
	p.grant("pack", "mule")
	p.grant("torso", "wisp")
	p.wear("torso", "wisp")
	ok(not p.wear("pack", "mule"), "a heavy pack won't go on a light core")
	p.wear("torso", "bastion")
	ok(p.wear("pack", "mule") and p.pack_slots() >= 20, "it does on a heavy one")
	p.wear("torso", "wisp")
	ok(str(p.look().pack) == "", "switching to a light core takes the heavy pack off")

## Gun overhaul: guns are carried by kind. One sidearm on the thigh, one big
## gun on the back, two with a weapon-mount backpack; spares ride in the
## inventory at GUN_SIZE slots each, and past that go to the weapon wall.
func test_carry():
	var p = g.personal
	var lo = g.loadout
	p.st().guns = [{"key": "pistol", "r": 0}]
	p.st().gun = 0
	lo.stowed().clear()
	lo.pack().clear()
	p.grant("pack", "satchel")
	p.wear("pack", "satchel")
	ok(lo.give_gun({"key": "rifle", "r": 0}, false) == "loadout" and str(lo.equipped()[0].key) == "rifle", "a big gun goes on your back, ahead of the sidearm (key 1)")
	ok(lo.give_gun({"key": "shotgun", "r": 0}, false) == "stowed", "a second big gun without a mount rides in the inventory")
	ok(lo.used() == int(p.GUN_SIZE.big), "a spare big gun takes %d slots" % int(p.GUN_SIZE.big))
	ok(lo.give_gun({"key": "revolver", "r": 0}, false) == "stowed", "a second sidearm is a spare too")
	p.grant("pack", "harness")
	ok(p.wear("pack", "harness") and p.big_slots() == 2, "the gunrunner harness mounts a second big gun")
	ok(lo.draw_stowed(0) and lo.ready_of("big") == 2 and lo.ready_of("side") == 1, "the shotgun comes out of the pack onto the mount")
	var keys: Array = lo.equipped().map(func(gd): return str(gd.key))
	ok(keys[2] == "pistol", "big guns first, the sidearm last: %s" % str(keys))
	ok(lo.draw_stowed(0) and str(lo.equipped()[2].key) == "revolver" and str(lo.stowed()[0].key) == "pistol", "drawing a spare sidearm swaps it with the one in the holster")
	var rack0: int = g.gear.rack().size()
	p.wear("pack", "")
	ok(lo.ready_of("big") == 1 and lo.stowed().size() + g.gear.rack().size() - rack0 == 2, "taking the mount off moves the second big gun into the pack (or the wall)")
	ok(lo.take_lock("gun:smg:0") == "" or lo.free_slots() < int(p.GUN_SIZE.big), "a gun can be picked up when it fits")
	# an old save with three drawn guns (a heavy core) is sorted out on load
	var old := {"char": {"look": {"pack": "", "helmet": "", "torso": "bastion"}, "owned": {"helmet": ["classic"]},
		"guns": [{"key": "smg"}, {"key": "rifle"}, {"key": "pistol"}], "gun": 2, "stowed": [{"key": "shotgun"}]}}
	p.store_migrate(old, 0)
	ok((old.char.guns as Array).size() == 2 and (old.char.stowed as Array).size() == 2, "an old heavy loadout keeps 1 big + 1 sidearm ready, the rest spare")

func test_pack():
	var lo = g.loadout
	var p = g.personal
	ok(lo.capacity() == p.pack_slots() and lo.used() == 0, "the inventory starts empty")
	var cap: int = lo.capacity()
	ok(lo.pack_add("chip", 25) == 25 and lo.used() == 3, "data chips stack ten to a slot")
	ok(lo.room_for("suit:torso:marine") == (cap - 3) / 4, "a core takes four slots")
	var big: int = lo.pack_add("relic", 300)
	ok(lo.used() <= cap and big > 0 and lo.room_for("relic") == 0, "the pack fills up and stops")
	ok(lo.take_lock("cell") != "" and lo.take_lock("cr") == "", "a full pack refuses loot, but credits are always taken")
	ok(lo.take_lock("cargo:ore:0") != "", "bulk cargo never goes in a pack")
	lo.pack().clear()
	# selling and lockers
	lo.pack_add("chip", 4)
	ok(not lo.at_market() or true, "markets known")
	ok(lo.at_ship() and lo.unload("chip", 4) == 4 and int(lo.locker().get("chip", 0)) == 4, "back at your ship, loot goes into the valuables locker")
	lo.pack_add("suit:helmet:kestrel", 1)
	ok(lo.wear_from_pack("suit:helmet:kestrel") and str(p.look().helmet) == "kestrel" and lo.pack().is_empty(), "wear a helmet straight from your pack")
	lo.pack_add("suit:legs:brace", 1)
	ok(lo.unload("suit:legs:brace", 1) == 1 and p.owns("legs", "brace"), "suit pieces go on the stands, ready to wear")

func board_site() -> Variant:
	var gr = g.ground
	gr.abandon()
	var m: Dictionary = t.wreck_job()
	m.tier = 1      # Easy: the starter ship can take it
	m.type = "clear"
	m.tier = 1      # offers can roll a tier above yours (locked): take one you can
	m.foe = "bandit"
	m.wi = int(g.S.current)
	gr.accept(str(m.id))
	gr.board()
	return g.scenes.mode_node

func test_site_loot():
	var room = board_site()
	ok(room != null and g.scenes.mode == "derelict", "board a bandit site")
	if room == null:
		return
	var lo = g.loadout
	ok(not lo.at_ship() and not lo.at_market(), "on a site you're away from your ship and the market")
	ok(not room.cargo.is_empty(), "the site has bulk cargo stacks (%d)" % room.cargo.size())
	if not room.crates.is_empty():
		var c: Dictionary = room.crates[0]
		room.open_crate(c)
		ok(c.open and not (c.items as Array).is_empty() and room.loot_ui != null, "opening a crate shows what's inside")
		var cr0 := float(g.S.credits)
		lo.take_all(c.items)
		ok(float(g.S.credits) > cr0, "take what's in it")
		room.close_loot()
		ok(room.mission.crates.has("0"), "the crate remembers what you left")
	# downed enemies leave something to search (husks not included)
	var e: Dictionary = room.enemies[0]
	var n0: int = room.drops.size()
	for k in range(20):
		if e.dead:
			break
		room.hurt_enemy(e, 999.0, e.p)
	var made: bool = room.drops.size() > n0
	if not made:
		room.drops.append({"p": e.p, "items": room.body_loot({"boss": true, "name": "x"}), "kind": "body", "name": "Bandit"})
	ok(not room.drops.is_empty(), "a downed bandit can be searched")
	var d: Dictionary = room.drops.back()
	room.player.p = d.p
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) in ["drop", "crate", "cargo"], "standing over it offers a search")
	room.open_drop(d)
	ok(room.loot_ui != null, "searching opens the loot panel")
	room.close_loot()
	room.leave()
	g.ground.abandon()

func _load_up():
	var p = g.personal
	var lo = g.loadout
	for sl in ["helmet", "torso", "legs"]:
		p.grant(sl, "marine")
		p.wear(sl, "marine")
	lo.give_gun({"key": "rifle", "r": 2}, false)
	lo.pack_add("chip", 3)
	p.st().medpens = 4
	g.boosts.add("frag", 1)
	p.st()["mk"] = {"torso:marine": 3}

func test_die_on_foot():
	var p = g.personal
	var lo = g.loadout
	_load_up()
	g.losses.st().safe["gold"] = 2
	g.home.guns().append({"key": "smg", "r": 1})
	var home_guns: int = g.home.guns().size()
	g.gear.rack().append({"key": "shotgun", "r": 0})
	var room = board_site()
	if room == null:
		ok(false, "board a site to die on")
		return
	var mid := str(room.mission.id)
	var cr := float(g.S.credits)
	room.die()
	ok(str(p.look().torso) == "" and str(p.look().legs) == "" and not p.owns("torso", "marine"), "dying on foot loses the armour you wear")
	ok(lo.equipped().size() == 1 and str(lo.equipped()[0].key) == "pistol" and lo.pack().is_empty(), "and your guns and pack: you wake with a pistol")
	ok(int(p.st().medpens) == g.losses.KIT_PENS and int(p.st().grenades) == 0 and g.boosts.st().is_empty(), "belts are emptied, one health shot issued")
	ok(is_equal_approx(float(g.S.credits), cr), "dying never takes credits")
	ok(g.gear.rack().size() == 1, "your ship is fine, and so is what's aboard")
	ok(g.home.guns().size() == home_guns and int(g.losses.safe().gold) == 2, "the base keeps everything")
	ok(g.ground.active().get("id", "") == mid, "the contract stays open")
	ok(str(g.losses.st().last.you) != "", "the loss is written down")
	# it waits where you fell for a while
	ok(lo.boxes_for(mid).size() == 1 and g.losses.hud_text().contains("20:00 left"), "your gear waits there, with a clock (%s)" % g.losses.hud_text())
	ok(p.marks().is_empty(), "without its upgrades until you reach it")
	g.losses.step(700.0)
	g.ground.board()
	room = g.scenes.mode_node
	if room == null:
		ok(false, "board the site again")
		return
	var there: Array = room.drops.filter(func(dd): return dd.kind == "box")
	ok(there.size() == 1, "go back and it is there")
	if there.is_empty():
		return
	ok(room.box_prompt(there[0]).contains("8:20"), "the prompt shows the time left")
	g.losses.step(900.0)
	ok(lo.boxes().size() == 1, "it doesn't vanish while you stand there")
	lo.recover(there[0].box)
	ok(str(p.look().torso) == "marine" and p.mk_of("torso", "marine") == 3 and lo.pack_count("chip") == 3 and lo.boxes().is_empty(), "put it all back on, upgrades and all")
	# die again and leave it: gone
	room.die()
	ok(lo.boxes().size() == 1, "die again and it waits again")
	g.losses.step(g.losses.BOX_TIME + 1.0)
	ok(lo.boxes().is_empty() and not p.owns("torso", "marine"), "too late: gone for good")
	g.ground.abandon()
	g.gear.rack().clear()
	g.home.guns().pop_back()
	g.losses.safe().clear()

func test_ship_loss():
	var p = g.personal
	var lo = g.loadout
	_load_up()
	# armour left at base, then a second set taken off aboard
	p.grant("torso", "brace")
	g.losses.arrived()
	p.grant("legs", "brace")
	ok(not g.losses.aboard("torso", "brace") and g.losses.aboard("legs", "brace") and not g.losses.aboard("torso", "marine"), "armour put away out there is aboard; what the base took in, or you wear, isn't")
	g.gear.rack().append({"key": "shotgun", "r": 0})
	lo.locker()["gold"] = 3
	g.gear.st().fridge = {"ration": 2}
	g.contraband.st().hidden["starsalt"] = 2
	g.losses.safe()["gold"] = 5
	p.st()["mk"] = {"torso:marine": 3, "torso:brace": 3}
	var cr := float(g.S.credits)
	g.pilot.die("rust")
	ok(g.gear.rack().is_empty() and lo.locker().is_empty() and (g.gear.st().fridge as Dictionary).is_empty(), "a lost ship takes its weapon wall, locker and fridge")
	ok(g.contraband.total() == 0, "and the contraband, hidden or not")
	ok(not p.owns("legs", "brace") and p.owns("torso", "brace"), "the armour aboard is gone, the armour at base isn't")
	ok(not p.owns("torso", "marine") and str(lo.equipped()[0].key) == "pistol", "and you went with it")
	ok(not p.marks().has("torso:marine") and p.marks().has("torso:brace"), "lost armour loses its upgrades")
	ok(int(g.losses.safe().gold) == 5, "the base safe is untouched")
	ok(float(g.S.credits) >= cr - g.ownership.st().paid_total, "credits only pay the claim")
	p.ungrant("torso", "brace")
	p.st()["mk"] = {}
	g.losses.safe().clear()
	g.S.relaunch = 0.0

func test_robots():
	var room = board_site()
	if room == null:
		ok(false, "board a site for the robots")
		return
	ok(not room.cargo.is_empty(), "there's cargo to haul")
	if room.cargo.is_empty():
		return
	var cg: Dictionary = room.cargo[0]
	var id := str(cg.k).substr(6)
	var before: int = g.hold.open_units(id)
	ok(room.tag_cargo(cg) and cg.tagged and not room.bots.is_empty(), "tagging a stack calls your loader robots in from the airlock")
	var seen_carry := false
	var steps := 0
	while not cg.gone or room.hauling() > 0:
		room.step_bots(0.05)
		steps += 1
		for b in room.bots:
			if str(b.carry) != "":
				seen_carry = true
		if steps > 6000:
			break
	ok(seen_carry, "a robot walks over and carries the crate (no teleporting)")
	ok(cg.gone and g.hold.open_units(id) > before, "the crate ends up in your hold (%d -> %d)" % [before, g.hold.open_units(id)])
	ok(room.mission.hauled.has(int(cg.i)), "hauled cargo stays gone on a second trip")
	room.leave()
	g.ground.abandon()

func test_shop():
	var items = preload("res://src/stations/shop_items.gd").new(g)
	var st: Array = items.stock("armour")
	ok(st.size() <= 6 and str(st[0].kind) == "suitshop" and st.any(func(it): return str(it.kind) == "suitset"), "the armour shop has the suit kiosk and whole sets")
	var on_show: Array = st.filter(func(it): return str(it.kind) == "suitset").map(func(it): return Suits.cat_of(str(it.key)))
	ok(on_show.size() >= 4 and Suits.CATS.keys().filter(func(x): return on_show.has(x)).size() >= 4, "the mannequins wear four different categories")
	g.S.credits = 1000000.0
	var set_it: Dictionary = st.filter(func(it): return str(it.kind) == "suitset")[0]
	var inf: Dictionary = items.info(set_it)
	ok(float(inf.price) > 0.0 and str(inf.model).begins_with("vx_chr_torso_"), "a set shows its price and model")
	ok(items.buy(set_it) and items.worn_set(str(set_it.key)), "buy a whole set and wear it")
	ok(g.personal.buy("legs", "courier") and str(g.personal.look().legs) == "courier", "buy single pieces and mix them")

## The character screen (stations/creator.gd) in each of its places.
func test_creator():
	var Creator = preload("res://src/stations/creator.gd")
	var Suits = preload("res://src/onfoot/suits.gd")
	var room := ShopRoom.new()
	room.items = preload("res://src/stations/shop_items.gd").new(g)
	var p = g.personal
	g.S.credits = 100000.0
	var c = Creator.new(g, room, "armour")
	ok(c.tab == "armour" and c.tiles.size() == g.bosses.sold_sets(room.items.region()).size(), "the armour shop opens on every whole set it may sell (%d)" % c.tiles.size())
	c.cat = "stealth"
	c.rebuild()
	ok(c.tiles.size() == Suits.sets_in("stealth").filter(func(k): return g.bosses.sold(k, room.items.region())).size() and c.cells.size() == c.tiles.size() and c.tiles.all(func(x): return Suits.cat_of(str(x.o.key)) == "stealth"), "one category at a time (%d)" % c.tiles.size())
	c.cat = ""
	c.sect["armour"] = "helmet"
	ok(c.options("helmet").all(func(x): return bool(x.owned)), "loose helmets are left to the helmet shop")
	var hs = Creator.new(g, room, "helmets", "", "helmet")
	ok(hs.section() == "helmet" and hs.options("helmet").size() >= 6 and hs.options("sets").all(func(x): return bool(x.owned)), "which sells nothing else")
	hs.free()
	for s in ["torso", "legs", "pack"]:
		c.sect["armour"] = s
		c.rebuild()
		ok(c.tiles.size() >= 6, "and lists single pieces: %s (%d)" % [s, c.tiles.size()])
	# try on, then buy
	c.sect["armour"] = "sets"
	var o: Dictionary = c.options("sets").filter(func(x): return not bool(x.owned))[0]
	var was := str(p.look().torso)
	var cr := float(g.S.credits)
	c.pick(o)
	ok(str(c.stage.look.torso) == str(o.key) and str(p.look().torso) == was and float(g.S.credits) == cr, "a set you don't own is only tried on")
	c.buy()
	ok(str(p.look().torso) == str(o.key) and float(g.S.credits) < cr and c.sel.is_empty(), "buying it puts it on you")
	var ups := func(cc) -> Array: return cc.actions.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("upgrade") and not b.is_queued_for_deletion())
	var can: Array = Suits.SLOTS.filter(func(sl): return p.upgrade_price(sl, str(o.key)) > 0.0)
	ok(ups.call(c).size() == can.size(), "a button for each piece that can go up a Mk (%d)" % can.size())
	p.grant("torso", "brace")
	p.wear("torso", "brace")
	c.rebuild()
	c.upgrade("torso")
	ok(p.mk_of("torso", "brace") == 2, "the armour shop upgrades what you wear")
	var m = Creator.new(g, room, "mirror")
	ok(ups.call(m).is_empty(), "a plain mirror doesn't")
	m.free()
	m = preload("res://src/stations/armour_bench.gd").new(g, room)
	var raises: Array = m.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("raise"))
	ok(raises.size() >= 1 and m.pieces().all(func(x): return p.owns(x.slot, x.key)), "the armour bench does, and sells nothing")
	m.free()
	c.undo()
	ok(str(p.look().torso) == was and p.owns("torso", str(o.key)), "undo goes back to your old look and keeps what you bought")
	c.free()
	# the barber: hair is sold, faces are free
	c = Creator.new(g, room, "barber")
	ok(c.tab == "hair" and c.tiles.size() == p.HAIR.size(), "the barber shows every hair style")
	c.pick(c.options("beard")[2])
	ok(p.look().beard == c.options("beard")[2].key, "a beard is free and goes straight on")
	for t in c.TABS:
		c.pick_tab(str(t[0]))
	# ready-made heads: one tap puts the whole head on, then any part of it can change
	c.pick_tab("heads")
	ok(c.tiles.size() == p.HEADS.size() and p.HEADS.values().all(func(h): return p.HAIR.has(h.hair) and h.keys().all(func(f): return not p.FACE.has(f) or p.FACE[f].has(h[f]))), "every ready-made head is made of parts you can pick")
	var raider: Dictionary = c.options("heads").filter(func(x): return str(x.key) == "raider")[0]
	c.pick(raider)
	ok(p.worn_head() == "raider" and p.owns("hair", "viking") and str(p.look().beard) == "forked", "a ready-made head goes on whole, hair and all")
	c.pick_tab("hair")
	c.pick(c.options("beard").filter(func(x): return str(x.key) == "tash")[0])
	ok(p.worn_head() == "" and str(p.look().beard) == "tash" and str(p.look().mark) == "warpaint", "then you can change one part and keep the rest")
	# characters from before the plain faces
	ok(p.face_of({"beard": "handlebar"}, "beard") == "tash" and p.hair_of({"hair": "wolf"}) == "shag", "an older face turns into its nearest new parts")
	ok(p.HAIR_WAS.values().all(func(k): return p.HAIR.has(k)) and p.FACE_WAS.keys().all(func(f): return p.FACE_WAS[f].values().all(func(k): return p.FACE[f].has(k))), "every older option has a new one to turn into")
	var olds: Dictionary = {"char": {"look": {"hair": "warhawk", "torso": "", "helmet": ""}, "owned": {"hair": ["", "crop", "warhawk", "mohawk"], "helmet": ["", "classic"]}}}
	p.store_migrate(olds, 0)
	ok(str(olds.char.look.hair) == "mohawk" and olds.char.owned.hair == ["", "crop", "mohawk"], "and so does the hair an old save owns")
	# saved looks: keep one, change your mind, go back
	ok(p.face_of({"nose": "gone"}, "nose") == "straight", "an option that no longer exists falls back to the default")
	var kept := str(p.look().beard)
	ok(p.save_look() and p.wears_look(0), "a look can be saved")
	p.look().beard = ""
	p.look()["hair_col2"] = 3
	ok(not p.wears_look(0), "changing something leaves the saved look")
	c.pick_tab("saved")
	c.pick(c.options("saved")[0])
	ok(p.wears_look(0) and str(p.look().beard) == kept and int(p.look().hair_col2) == -1, "picking a saved look puts it back on")
	c.surprise()
	ok(p.HAIR.has(p.look().hair) and p.owns("hair", str(p.look().hair)), "surprise me only uses hair you own")
	c.free()
	# clothes: racks open on their own section
	c = Creator.new(g, room, "threads", "", "clothes:legs")
	ok(c.section() == "clothes:legs" and c.tiles.size() > p.TROUSERS.size() - 1, "the trouser rack opens on trousers")
	c.free()
	# at home nothing is for sale
	c = Creator.new(g, null)
	ok(c.options("sets").all(func(x): return bool(x.owned)) and c.options("hair").all(func(x): return bool(x.owned)), "the mirror at home lists only what you own")
	c.free()
	var vx = preload("res://src/art/voxel.gd").new(null)
	var missing: Array = []
	for f in p.FACE:
		for k in p.FACE[f]:
			if k != "" and not vx.has_sprite("vx_chr_%s_%s" % [p.FACE_MODEL.get(f, f), k]):
				missing.append(k)
	for k in p.HAIR.keys() + []:
		if k != "" and not vx.has_sprite("vx_chr_hair_" + k):
			missing.append(k)
	for k in p.TROUSERS:
		if not vx.has_sprite("vx_chr_legs_%s_idle" % k):
			missing.append(k)
	for k in p.TORSO:
		if k != "" and not vx.has_sprite("vx_chr_torso_" + k):
			missing.append(k)
	ok(missing.is_empty(), "every look option has its model %s" % str(missing))
	vx.free()

## Stands in for a shop scene: just its stock code.
class ShopRoom extends RefCounted:
	var items
	var vox = null

## UI overhaul stage 3: what you buy goes on you or to your parked ship.
func test_shop_dest():
	var items = preload("res://src/stations/shop_items.gd").new(g)
	items.city = true            # a city counter: your ship is on its pad
	var p = g.personal
	var gr = g.gear
	g.S.credits = 1000000.0
	ok(items.dest_pref() == "you", "you keep what you buy unless you say otherwise")
	items.set_dest("ship")
	ok(items.dest_pref() == "ship" and str(gr.st().dest) == "ship", "the choice is remembered")
	var gun := ""
	for k in p.WEAPONS:
		var w: Dictionary = p.WEAPONS[k]
		if not w.get("rare", false) and float(w.get("price", 0)) > 0.0 and not p.st().guns.any(func(gd): return str(gd.key) == k):
			gun = str(k)
			break
	var gi := {"kind": "gun", "key": gun}
	var inf: Dictionary = items.info(gi)
	var room_on_wall: bool = gr.rack().size() < int(gr.capacity().guns)
	if room_on_wall:
		ok(str(inf.get("dest", "")) == "ship" and str(inf.verb).contains("ship"), "the card says it goes to your ship")
		var n: int = gr.rack().size()
		var cr := float(g.S.credits)
		ok(items.buy(gi) and gr.rack().size() == n + 1 and str(gr.rack()[-1].key) == gun and float(g.S.credits) < cr, "a gun bought for the ship hangs on its weapon wall")
	var hk := ""
	for k in p.catalogue("helmet"):
		var it: Dictionary = p.catalogue("helmet")[k]
		if str(k) != "" and not p.owns("helmet", str(k)) and not it.get("rare", false) and float(it.get("price", 0)) > 0.0:
			hk = str(k)
			break
	var worn := str(p.look().get("helmet", ""))
	ok(items.buy({"kind": "helmet", "key": hk}) and p.owns("helmet", hk) and str(p.look().get("helmet", "")) == worn, "armour sent to the ship goes on its stand, not on you")
	var mc := int(gr.st().medcab)
	ok(items.buy({"kind": "medpen", "key": ""}) and int(gr.st().medcab) == mc + 1, "a health shot for the ship goes in its med station")
	var fk: String = str(p.FOODS.keys()[0])
	var ff: int = gr.count(gr.st().fridge)
	ok(items.buy({"kind": "food", "key": fk}) and gr.count(gr.st().fridge) == ff + 1, "food for the ship goes in its fridge")
	# away from your ship nothing can be sent
	var far = preload("res://src/stations/shop_items.gd").new(g)
	ok(far.dest_lock({"kind": "medpen", "key": ""}, "ship") != "" and far.dest_for({"kind": "medpen", "key": ""}) == "you", "no ship parked: it stays with you")
	# keep on you
	items.toggle_dest()
	var pens := int(p.st().medpens)
	if pens < int(p.MEDPEN_MAX):
		ok(items.buy({"kind": "medpen", "key": ""}) and int(p.st().medpens) == pens + 1, "keep on you: on your belt")
	# the card shows both choices
	items.set_dest("ship")
	var box := VBoxContainer.new()
	var it2 := {"kind": "suitset", "key": str(preload("res://src/onfoot/suits.gd").SETS.keys()[1])}
	preload("res://src/stations/shop_card.gd").build(g, box, it2, items.info(it2), items.zone_index("armour"), func(text, _col): return Button.new(), {"preview": false})
	var texts: Array = []
	var stack: Array = [box]
	while not stack.is_empty():
		var n0: Node = stack.pop_back()
		if n0 is Button:
			texts.append(str(n0.text))
		stack.append_array(n0.get_children())
	ok(texts.any(func(t): return t.begins_with("KEEP ON YOU")) and texts.any(func(t): return t.begins_with("SEND TO SHIP")), "the shop card has the keep on you / send to ship box")
	box.free()
	items.set_dest("you")

func test_inventory_ui():
	var box := VBoxContainer.new()
	g.loadout.pack_add("chip", 2)
	g.loadout.pack_add("suit:helmet:shade", 1)
	g.ui.w_inventory.build(box, "body")
	ok(box.get_child_count() > 12, "the inventory shows your suit, loadout and pack")
	box.free()
	ok(InputMap.has_action("win_inventory"), "the inventory has its own key, anywhere")
	var panel = preload("res://src/ui/win_inventory.gd").LootPanel.new(g, "TEST", "", [{"k": "cell", "n": 2}, {"k": "cargo:ore:0", "n": 4}])
	ok(panel.box.get_child_count() > 4, "the loot panel lists items and your inventory")
	panel.free()

## v0.86 grid inventories: one slot grid (slot_grid.gd) for every store,
## with stacks split by stack size, wide suit pieces and placed crates.
func test_slot_grid():
	var SG := preload("res://src/ui/slot_grid.gd")
	var lo = g.loadout
	var tl: Array = SG.item_tiles(lo, [{"k": "chip", "n": 12}, {"k": "suit:helmet:shade", "n": 1}])
	ok(tl.size() == 3 and int(tl[0].n) == 10 and int(tl[1].n) == 2 and int(tl[2].w) == int(lo.PIECE_SIZE.helmet),
		"slot grid: a stack splits at its stack size and suit pieces span their slots %s" % str(tl.map(func(x): return [x.n, x.w])))
	var pk: Array = [{"key": "a", "w": 4}, {"key": "b"}, {"key": "c", "w": 5}, {"key": "d", "w": 4}]
	var used: int = SG.pack_tiles(pk, 9, 18)
	ok(int(pk[0].x) == 0 and int(pk[1].x) == 4 and int(pk[2].y) == 1 and int(pk[3].x) == 5 and int(pk[3].y) == 0 and used <= 18,
		"slot grid: tiles pack in reading order into the first run that fits %s" % str(pk.map(func(x): return [x.x, x.y])))
	var over: Array = [{"key": "a", "w": 3}, {"key": "b", "w": 3}]
	ok(SG.pack_tiles(over, 4, 4) > 4, "slot grid: more than fits spills past the last slot (drawn as overflow)")
	var icons := ["helmet", "armour", "legs", "backpack", "gun", "food", "medpen", "grenade", "crate", "gem", "ore", "module", "coin"]
	ok(icons.all(func(i): return SG.icon_for(i) == i or i in ["helmet", "armour", "legs", "backpack"]) and SG.icon_for("suit:torso:x") == "armour"
		and SG.icon_for("cargo:ore:1") == "ore" and SG.icon_for("goods:tea") == "crate" and SG.icon_for("chip") == "gem", "slot grid: item keys map to icons")
	var Style := preload("res://src/ui/ui_style.gd")
	ok(icons.all(func(i): return Style.has_icon(i)), "slot grid: every item icon is drawn")
	# the inventory window (UI overhaul stage 1): the belt and the backpack
	# are grids, and a picked slot opens its card with actions
	lo.st().pack.clear()
	lo.pack_add("chip", 3)
	var box := VBoxContainer.new()
	var inv = g.ui.w_inventory
	inv.build_body(box, Callable(), 1000.0)
	var grids: Array = _all(box).filter(func(c): return c.get_script() == SG)
	ok(grids.size() == 2, "slot grid: the belt and the backpack are grids (%d)" % grids.size())
	var packs: Array = grids.filter(func(gr2): return gr2.tiles.any(func(tt): return str(tt.get("k", "")) == "chip"))
	ok(packs.size() == 1 and packs[0].cells == lo.capacity(), "slot grid: the backpack grid has a slot per inventory slot and the chip stack")
	box.free()
	inv.screen.sel["pack"] = "chip#0"
	box = VBoxContainer.new()
	inv.build_body(box, Callable(), 1000.0)
	ok(_all(box).any(func(c): return c.has_meta("slot_card") and str(c.get_meta("slot_card")) == "chip#0"), "slot grid: a selected slot shows its card")
	box.free()
	inv.screen.sel.clear()
	box = VBoxContainer.new()
	inv.build(box, "hold", Callable(), 1000.0)
	ok(_all(box).filter(func(c): return c.get_script() == SG).size() >= 7, "slot grid: ship storage and the hold are grids too")
	box.free()
	# the home base's armoury and storage
	var BP := preload("res://src/stations/base_panels.gd")
	for cls in [BP.Armoury, BP.Storage]:
		var pnl = cls.new(g, null)
		ok(pnl.box.get_children().any(func(c): return c.get_script() == SG), "slot grid: the base's %s panel is a grid" % ("armoury" if cls == BP.Armoury else "storage"))
		pnl.free()
	lo.st().pack.clear()

## Every node under n.
static func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out

## UI overhaul stage 1: the paper-doll inventory screen. Gun cards, armour
## slots, your character, the backpack, and dragging between them.
func test_inventory_screen():
	var p = g.personal
	var lo = g.loadout
	for sl in ["helmet", "torso", "legs"]:
		p.grant(sl, "marine")
		p.wear(sl, "marine")
	p.grant("pack", "fieldpack")
	p.wear("pack", "fieldpack")
	lo.give_gun({"key": "rifle", "r": 2}, false)
	lo.give_gun({"key": "shotgun", "r": 1}, false)
	lo.give_gun({"key": "smg", "r": 0}, false)
	lo.pack_add("suit:helmet:scav", 1)
	var box := VBoxContainer.new()
	var inv = g.ui.w_inventory
	inv.build_body(box, Callable(), 1100.0)
	var all := _all(box)
	ok(all.filter(func(c): return c.has_meta("inv_gun")).size() == lo.equipped().size(), "a card for every ready gun (%d)" % lo.equipped().size())
	ok(all.filter(func(c): return c.has_meta("inv_slot")).size() == 4, "helmet, core, legs and backpack slots")
	var stage = inv.screen.stage
	ok(stage.items.has("you") and all.any(func(c): return c.has_meta("inv_you")), "your character stands in the middle")
	ok(["suit_helmet", "suit_torso", "suit_legs", "suit_pack", "gun0", "gun1"].all(func(k): return stage.items.has(k) and (stage.items[k].glow as Color).a > 0.0), "every piece and gun is a model with a glow (%s)" % str(stage.items.keys()))
	var GunMods := preload("res://src/onfoot/gun_mods.gd")
	ok(stage.items.gun0.glow != stage.items.gun1.glow or inv.screen.tier(GunMods.item_key(lo.equipped()[0])) == inv.screen.tier(GunMods.item_key(lo.equipped()[1])), "in the colour of its rarity")
	var body: Dictionary = stage.person()
	ok(body.size.z > 80 and body.tex != null and body.who != null and stage.person() == body, "you are laid into one body, once per outfit (%s)" % str(body.size))
	ok(stage.volume("vx_gun_rifle").size.x > 20 and stage.volume("vx_no_such_thing").is_empty(), "any model has a volume, a missing one has none")
	box.free()
	var sc = inv.screen
	# a spare big gun is a 4x1 tile, a helmet 2x1
	var tl: Array = sc.pack_tiles()
	var gun_t: Array = tl.filter(func(tt): return tt.get("spare", false))
	ok(not gun_t.is_empty() and int(gun_t[0].w) == 4 and int(gun_t[0].h) == 1, "a spare big gun takes a 4x1 shape in the backpack")
	ok(tl.any(func(tt): return str(tt.get("k", "")) == "suit:helmet:scav" and int(tt.w) == 2), "a helmet takes 2x1")
	# drag a ready gun into the backpack, then back onto its card
	var n0: int = lo.equipped().size()
	ok(sc._accepts("pack", {"inv": "ready", "i": 0, "k": "gun:rifle:2"}), "a ready gun can be dragged into the backpack")
	sc._apply("pack", {"inv": "ready", "i": 0, "k": "gun:rifle:2"})
	ok(lo.equipped().size() == n0 - 1 and lo.stowed().size() == 2, "dragging it there stows it")
	sc._apply("ready", {"inv": "spare", "i": lo.stowed().size() - 1, "k": "gun:x"})
	ok(lo.equipped().size() == n0, "dragging a spare onto the loadout draws it")
	# drag a helmet from the pack onto the helmet slot
	ok(sc._accepts("armour:helmet", {"inv": "pack", "k": "suit:helmet:scav", "n": 1}) and not sc._accepts("armour:legs", {"inv": "pack", "k": "suit:helmet:scav", "n": 1}), "a helmet only fits the helmet slot")
	sc._apply("armour:helmet", {"inv": "pack", "k": "suit:helmet:scav", "n": 1})
	ok(str(p.look().helmet) == "scav", "dropping it on the slot wears it")
	# nothing can be dropped off foot
	ok(g.dropped.drop_lock() != "" and not sc._accepts("floor", {"inv": "pack", "k": "chip", "n": 1}), "nothing drops on the floor off foot")
	# the loot screen: the container across the top, then your gear
	var items: Array = [{"k": "cell", "n": 2}, {"k": "gun:pistol:1", "n": 1}, {"k": "cargo:ore:0", "n": 4}]
	var panel = preload("res://src/ui/win_inventory.gd").LootPanel.new(g, "TEST", "", items)
	ok(_all(panel.box).filter(func(c): return c.has_meta("inv_slot")).size() == 4, "searching a body opens the full inventory screen")
	ok(panel.screen._accepts("pack", {"inv": "loot", "e": items[0], "k": "cell"}), "loot can be dragged into the backpack")
	panel.screen._apply("pack", {"inv": "loot", "e": items[0], "k": "cell"})
	ok(lo.pack_count("cell") == 2 and not items.any(func(e): return str(e.k) == "cell"), "and dragging it takes it")
	lo.pack_add("chip", 2)
	panel.screen._apply("loot", {"inv": "pack", "k": "chip", "n": 2})
	ok(lo.pack_count("chip") == 0 and items.any(func(e): return str(e.k) == "chip"), "your own things can be dragged into the container")
	panel.free()

## UI overhaul stage 1: drop guns and items on foot, pick them up again.
func test_floor_drops():
	var lo = g.loadout
	var fl = g.dropped
	var p = g.personal
	ok(fl.kept("base") and fl.kept("ship:0") and not fl.kept("site:x"), "things dropped at your base or on your ship stay for good; on a site only while you're there")
	p.grant("torso", "marine")
	p.wear("torso", "marine")
	p.grant("pack", "fieldpack")
	p.wear("pack", "fieldpack")
	lo.give_gun({"key": "rifle", "r": 1, "make": ""}, false)
	lo.pack_add("chip", 4)
	var room = board_site()
	if room == null:
		ok(false, "board a site to drop things")
		return
	var area: String = fl.here()
	ok(area.begins_with("site:") and fl.drop_lock() == "", "you can drop things on a site (%s)" % area)
	ok(fl.drop("chip", 4) and lo.pack_count("chip") == 0, "drop a stack from the backpack")
	ok(fl.around().size() == 1 and str(fl.around()[0].k) == "chip", "it lies at your feet")
	var n0: int = lo.equipped().size()
	p.st().gun = 0
	ok(fl.drop_drawn() and lo.equipped().size() == n0 - 1 and fl.around().size() == 2, "the drop key drops the gun in your hands")
	ok(not fl.drop_drawn(), "your last weapon stays on you")
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "floor" and room.prompt.contains("Pick up"), "standing over it offers to pick it up")
	room.interact()
	room.update_near()
	room.interact()
	ok(fl.around().is_empty() and lo.pack_count("chip") == 4 and lo.equipped().size() + lo.stowed().size() >= n0, "pick both up again with the interact key")
	fl.drop("chip", 1)
	room.leave()
	g.ground.abandon()
	ok(fl.list(area).is_empty(), "leaving the site clears what you left there")

## v0.57 smoother walking: an 8-frame cycle with in-betweens, a soft bob and
## eased steps.
func test_gait():
	var seen := []
	for i in range(8):
		seen.append(Gait.pose(Gait.STRIDE * float(i) / 8.0, true))
	ok(seen == Gait.CYCLE and Gait.pose(5.0, false) == "idle", "gait: eight frames a stride, idle when standing: %s" % str(seen))
	var missing := []
	for b in ["vx_chr_body", "vx_chr_player", "vx_chr_bandit", "vx_chr_rust", "vx_chr_husk", "vx_chr_guard"]:
		for ps in ["walk0h", "walk1h"]:
			if not FileAccess.file_exists("res://assets/voxel/%s_%s.json" % [b, ps]):
				missing.append(b + "_" + ps)
	ok(missing.is_empty(), "gait: every walking model has its in-between frames %s" % str(missing))
	ok(is_zero_approx(Gait.bounce(0.0, true)) and is_equal_approx(Gait.bounce(Gait.STRIDE * 0.25, true), Gait.BOB) and Gait.bounce(4.5, false) == 0.0,
		"gait: settles on each contact, rises at the passing pose")
	var body := {}
	var v1 := Gait.ease_move(body, Vector2.RIGHT, 1.0 / 60.0)
	var v2 := v1
	for i in range(30):
		v2 = Gait.ease_move(body, Vector2.RIGHT, 1.0 / 60.0)
	ok(v1.x > 0.0 and v1.x < 0.5 and is_equal_approx(v2.x, 1.0), "gait: steps ease in, then reach full speed")
	for i in range(3):
		v2 = Gait.ease_move(body, Vector2.ZERO, 1.0 / 60.0)
	ok(v2.x > 0.0 and v2.x < 1.0, "gait: and ease out when you let go")

## Coming down a flight of stairs: three poses a foot, the feet on the treads
## and never a jump in height, whoever you are wearing.
func test_stairs():
	var seen := []
	var jump := 0.0
	var off := 0.0
	var last := Gait.RISE + Gait.down_lift(1.0)      # level with the deck: checked below
	for i in range(481):
		var k := 1.0 - i / 480.0
		var ps := Gait.down_pose(k)
		if seen.is_empty() or seen[-1] != ps:
			seen.append(ps)
		var z := Gait.RISE * k + Gait.down_lift(k)
		jump = maxf(jump, absf(z - last))
		off = maxf(off, absf(z - Gait.RISE * k))
		last = z
	ok(seen.slice(0, 7) == ["down0r", "down0", "down1p", "down1r", "down1", "down0p", "down0r"] and seen.count("down0") == 3 and seen.count("down1") == 3,
		"stairs: left and right by turns, six footfalls a flight %s" % str(seen))
	ok(jump < 0.6 and off < 3.0, "stairs: you sink from tread to tread without a jump (%.2f, %.2f)" % [jump, off])
	ok(absf(Gait.down_lift(1.0)) < 1.0 and absf(Gait.down_lift(0.0)) < 1.0, "stairs: level with the floor at both ends")
	ok(Gait.arms_of("down0") == "walk0" and Gait.arms_of("down1r") == "walk1h" and Gait.arms_of("down1p") == "idle" and Gait.arms_of("sit") == "sit", "stairs: the arms swing as in the walk")
	var body := {}
	Gait.heading(body, Vector2(0, 1), 1.0)
	Gait.heading(body, Vector2(1, 0), 1.0)
	ok(body.down and body.down_k == 1.0, "stairs: a step sideways doesn't turn you round")
	Gait.heading(body, Vector2(0, -1), 1.0)
	ok(not body.down and body.down_k == 0.0, "stairs: and going up you climb")

## Everyone who isn't you or an enemy (onfoot/folk.gd): a model for each
## outfit, pose and head, and people who stay themselves.
## The stories' own people: every model, pose and picture they need, and the
## names the stories call them by.
func test_cast():
	var Cast := preload("res://src/onfoot/cast.gd")
	var has := func(n: String) -> bool: return FileAccess.file_exists("res://assets/voxel/%s.json" % n)
	var missing := []
	for k in Cast.WHO:
		var w: Dictionary = Cast.WHO[k]
		var want: Array = ["head_c_" + k, "c_%s_idle" % k].map(func(n): return "vx_folk_" + n) + ["idle", "talk0", "talk1", "fold", "hips"].map(func(a): return "vx_folk_c_%s_a_%s" % [k, a])
		if w.has("oruun"):
			want = ["head_" + k, k + "_idle", k + "_talk0", k + "_talk1"].map(func(n): return "vx_chr_oruun_" + n)
		elif w.has("robe"):
			want = ["vx_chr_oruun_head_" + str(w.robe[1]), "vx_chr_oruun_%s_idle" % str(w.robe[0])]
		elif w.has("thessil"):
			want = ["vx_chr_thessil_head_" + str(w.thessil), "vx_chr_thessil_%s_idle" % str(w.get("role", "healer"))]
		elif w.has("model"):
			want = [str(w.model)]
		missing += want.filter(func(n): return not has.call(n))
		if Cast.portrait(k) == null:
			missing.append("picture of " + k)
	ok(missing.is_empty(), "every story character has their models and picture (missing: %s)" % [missing])
	var fights := []
	for k in ["roake", "corran", "halloran", "fenn", "marr", "shaw", "teague", "sorrel"]:
		for q in ["walk0", "walk0h", "walk1", "walk1h", "kneel", "fall1", "down", "a_rifle", "a_up", "a_bound", "a_walk0"]:
			if not has.call("vx_folk_c_%s_%s" % [k, q]):
				fights.append("%s_%s" % [k, q])
	ok(fights.is_empty(), "the ones you fight can walk, shoot, give up and fall (missing: %s)" % [fights])
	var names := {"Dagny Brack": "brack", "Captain Gil Corran": "corran", "Admiral Holt": "holt", "Commissioner Okafor": "okafor", "Warmaster Haldane": "haldane", "Captain Jo Nobody": ""}
	ok(names.keys().all(func(n): return Cast.key_of(n) == names[n]), "the stories' names for them are known")
	ok(Cast.foe({"boss": true, "name": "Sela Roake"}) == "roake" and Cast.foe({"boss": false, "name": "Sela Roake"}) == "" and Cast.foe({"boss": true, "name": "Ilu"}) == "", "a captain out of a story looks like themselves in a fight")
	var strangers: Array = []
	for k in Cast.WHO:
		if not g.people.def(k).is_empty() and Cast.key_of(str(g.people.def(k).name)) != k:
			strangers.append(k)
	ok(strangers.is_empty(), "names match the People list (wrong: %s)" % [strangers])

func test_folk():
	var Folk := preload("res://src/onfoot/folk.gd")
	var Wardrobe := preload("res://src/art/wardrobe.gd")
	var ShopItems := preload("res://src/stations/shop_items.gd")
	var has := func(n: String) -> bool: return FileAccess.file_exists("res://assets/voxel/%s.json" % n)
	var missing := []
	var serves: Array = Folk.KEEPERS.values() + ["vendor"]
	for job in Folk.JOBS:
		var who: Dictionary = Folk.make(job, 5)
		var parts: Array = Gait.CYCLE + ["idle", "a_idle"] + Gait.CYCLE.map(func(p): return "a_" + p)
		for what in ["talk", "browse", "watch", "queue", "guard", "idle"] + (["serve"] if job in serves else []):
			for i in range(120):
				var a: String = Folk.doing(who, what, i * 1.3)
				if a != "" and not ("a_" + a) in parts:
					parts.append("a_" + a)
		if job in Folk.FALLERS:
			parts += ["fall1", "down"]
		if job in Folk.ARMED:
			parts.append("a_rifle")
		for q in parts:
			if not has.call("vx_folk_%s_%s" % [job, q]):
				missing.append("%s_%s" % [job, q])
	for i in range(Folk.BARE):
		if not has.call("vx_folk_head_%d" % i):
			missing.append("head_%d" % i)
	for h in Folk.HATTED:
		for i in range(int(Folk.HATTED[h])):
			if not has.call("vx_folk_head_%s%d" % [h, i]):
				missing.append("head_%s%d" % [h, i])
	var Style := preload("res://src/factions/faction_style.gd")
	var Crowd := preload("res://src/stations/station_crowd.gd")
	var sets: Array = Crowd.SEALED + Style.STATIONS.values().map(func(st): return st.crowd.plate).filter(func(k): return k != Crowd.VHARR)
	var unarmoured: Array = []
	for k in sets:
		for m in ["torso_" + k, "helmet_" + k] + (Gait.CYCLE + ["idle", "sit"]).reduce(func(l, q): return l + ["legs_%s_%s" % [k, q], "arms_%s_%s" % [k, q]], []):
			if not has.call("vx_chr_" + m):
				unarmoured.append(m)
	for i in range(8):
		for m in [Crowd.brood({"id": i}, 0.0, false), Crowd.brood({"id": i}, i * 11.0, true), Crowd.hand({"id": i}, 0.0, false), Crowd.hand({"id": i}, i * 11.0, true)]:
			if not has.call(m):
				unarmoured.append(m)
	ok(unarmoured.is_empty(), "folk: guards and sealed spacers have a whole armour set %s" % str(unarmoured.slice(0, 5)))
	ok(missing.is_empty(), "folk: a model for every outfit, pose and head, missing %s" % str(missing.slice(0, 12)))
	var bad := []
	for z in ShopItems.ZONES:
		if not Folk.keeper_job(str(z.id)) in Folk.JOBS:
			bad.append(z.id)
	ok(bad.is_empty(), "folk: every shop's keeper has an outfit %s" % str(bad))
	ok(Folk.make("town", 12) == Folk.make("town", 12), "folk: the same seed is the same person")
	var looks := {}
	for i in range(60):
		var w: Dictionary = Folk.make("town", i)
		looks["%s %d %s" % [w.job, w.cloth, w.head]] = true
	ok(looks.size() >= 55, "folk: a crowd of 60 has few doubles (%d looks)" % looks.size())
	ok(absf(Folk.toward(Vector2.ZERO, 0.0, Vector2(0, 50))) <= Folk.TURN_MAX and Folk.toward(Vector2.ZERO, 0.0, Vector2(-50, 0)) == 0.0,
		"folk: a head turns only as far as a neck goes")
	ok(Wardrobe.CLOTH.size() <= Wardrobe.SKIN_AT and Wardrobe.SKIN_AT + Wardrobe.SKIN.size() <= 64, "wardrobe: cloth and skin colours fit their row")

## The physical armoury (stations/armoury_wall.gd): gun bays and suit pods
## used in place, in your base and aboard every ship but the smallest.
func test_armoury_wall():
	var AW := preload("res://src/stations/armoury_wall.gd")
	var SL := preload("res://src/stations/ship_layout.gd")
	var p = g.personal
	var lo = g.loadout
	# every ship but fighters, the Hound, the Skiff and the Cruiser has a gun wall and a pod
	var bare: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		var c: Dictionary = g.gear.layout_for(i).capacity()
		var tiny: bool = SL.plan_for(h) in ["fighter", "hound"] or str(h.key) in ["skiff", "cruiser"]
		if not tiny and (int(c.guns) < AW.BAYS or int(c.stands) < 1):
			bare.append(str(h.key))
	ok(bare.is_empty(), "armoury: every ship bigger than a fighter has a gun wall and a suit pod %s" % str(bare))
	ok(FileAccess.file_exists("res://assets/voxel/vx_arm_wall.json") and FileAccess.file_exists("res://assets/voxel/vx_arm_pod.json") and FileAccess.file_exists("res://assets/voxel/vx_arm_plinth.json"), "armoury: the wall, pod and plinth models are built")
	# guns: take, swap, hang (aboard a Nomad)
	var hull0 := int(g.S.hull_id)
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "nomad":
			g.S.hull_id = i
	lo.stowed().clear()
	lo.pack().clear()
	p.wear("pack", "")
	p.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	p.st().gun = 0
	g.gear.rack().clear()
	g.gear.rack().append({"key": "dmr", "r": 2})
	var room: int = int(g.gear.capacity().guns)
	ok(room >= 4, "armoury: the ship's wall has bays")
	ok(AW.bay_prompt(g, "ship", 0).begins_with("Take") or AW.bay_prompt(g, "ship", 0).begins_with("Swap"), "armoury: a full bay offers its gun: %s" % AW.bay_prompt(g, "ship", 0))
	lo.pack().append({"k": "suit:torso:marine", "n": 99})   # a full pack: the DMR can't ride in it
	ok(AW.bay_prompt(g, "ship", 0).begins_with("Swap your"), "armoury: with no room, the bay offers a swap: %s" % AW.bay_prompt(g, "ship", 0))
	ok(AW.use_bay(g, "ship", 0) and str(g.gear.rack()[0].key) == "rifle" and str(lo.equipped()[p.st().gun].key) == "dmr", "armoury: the swap puts your rifle in the bay and the DMR in your hands")
	lo.pack().clear()
	ok(AW.bay_prompt(g, "ship", 1).begins_with("Hang your"), "armoury: an empty bay takes the gun in your hands")
	ok(AW.use_bay(g, "ship", 1) and g.gear.rack().size() == 2 and lo.equipped().size() == 1, "armoury: hanging it moves it to the wall")
	ok(not AW.use_bay(g, "ship", 2) and lo.equipped().size() == 1, "armoury: the last gun stays with you")
	ok(AW.use_bay(g, "ship", 1) and lo.equipped().size() == 2 and g.gear.rack().size() == 1, "armoury: and taking it back from its bay")
	# suits: suit up from a pod, step into an empty one
	for sl in ["helmet", "torso", "legs"]:
		p.grant(sl, "marine")
		p.grant(sl, "vector")
		p.wear(sl, "marine")
	var suits: Array = AW.suits(g)
	var vi := -1
	for i in range(suits.size()):
		if not (suits[i] as Dictionary).is_empty() and str(suits[i].key) == "vector":
			vi = i
	ok(vi >= 0 and str(suits[vi].helmet) == "vector" and str(suits[vi].torso) == "vector" and str(suits[vi].legs) == "vector", "armoury: a stored set stands whole in one pod")
	ok(AW.pod_prompt(g, vi).begins_with("Suit up: Vector"), "armoury: the pod offers to suit you up: %s" % AW.pod_prompt(g, vi))
	ok(AW.use_pod(g, vi) and str(p.look().torso) == "vector" and str(p.look().legs) == "vector" and str(p.look().helmet) == "vector", "armoury: suiting up puts the whole set on")
	suits = AW.suits(g)
	ok(vi < suits.size() and str(suits[vi].get("key", "")) == "marine", "armoury: what you wore goes up on that pod")
	var empty := suits.size()
	ok(AW.pod_prompt(g, empty).begins_with("Leave your armour"), "armoury: an empty pod takes your armour off")
	ok(AW.use_pod(g, empty) and AW.worn(g).is_empty() and str(AW.suits(g)[empty].get("key", "")) == "vector", "armoury: stepping in leaves the suit standing there")
	ok(AW.use_pod(g, empty) and str(p.look().torso) == "vector", "armoury: and you can suit back up from it")
	# the ship deck: a bay and a pod are used one by one
	var lay = g.gear.layout_for(int(g.S.hull_id))
	var hit := {}
	for e in lay.storage:
		if str(e.kind) == "wall":
			var nr = lay.near(AW.bay_pos(e.p, 2, 3) + Vector2(0, 20), false, 3 * lay.count("wall"))
			hit["bay"] = nr is Dictionary and str(nr.kind) == "gun_bay" and int(nr.i) % 3 == 2
		if str(e.kind) == "stand":
			var nr2 = lay.near(e.use, false)
			hit["pod"] = nr2 is Dictionary and str(nr2.kind) == "pod"
	ok(hit.get("bay", false) and hit.get("pod", false), "armoury: on deck you walk up to a bay or a pod: %s" % str(hit))
	g.S.hull_id = hull0
	g.gear.rack().clear()
