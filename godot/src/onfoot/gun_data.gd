extends RefCounted
## Every personal gun and the gun shops that sell them. personal.gd reads
## WEAPONS from here; what each gun's trick does is in gun_tricks.gd, its
## model in art/voxel/pipeline/guns.py and gun_houses.py.
##
## A gun house (HOUSES) is one range of guns with one look and one habit. No
## gun is sold by two houses, and a station and the city under it never have
## the same one (house_of(), city_house()).
##
## Fields beyond the plain numbers:
##   house: who sells it; none = never sold (rare)
##   trick: its ability (gun_tricks.gd TRICKS); power scales it (1.0)
##   kin: the older gun an enemy handles it like (foe_tactics.gd GUNS)
##   case: rounds in a spare magazine when that isn't what the gun holds
##   regrow: rounds a second it grows back: it never needs a magazine
##   quiet: how far its noise carries, as a share of other guns
##   nade: its shot is lobbed and bursts (blast)
##   pierce, knock, bounce, burst, leech, charge: see derelict.gd shoot()
## A gun you own is {"key", "r"} and may carry "make" (local_makes.gd), and
## for one of a kind versions "name", "tint" (its finish) and "power".

const WEAPONS := {
	# sidearms
	"pistol": {"house": "kessler", "trick": "last", "name": "Kessler P9", "maker": "Kessler Arms", "cls": "side", "hold": "pistol", "price": 300, "dmg": 14.0, "rate": 3.2, "spread": 0.05, "mag": 12, "reload": 1.1, "range": 360.0, "pellets": 1,
		"fire": "semi", "shot": "tracer", "speed": 950.0, "kick": 0.15, "shake": 0.04, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "col": "#ffd27a",
		"desc": "The last round in the magazine hits three times as hard."},
	"revolver": {"house": "kessler", "trick": "fan", "name": "Kessler Hammer .50", "maker": "Kessler Arms", "cls": "side", "hold": "pistol", "price": 950, "dmg": 38.0, "rate": 1.5, "spread": 0.03, "mag": 6, "reload": 2.2, "range": 430.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1150.0, "kick": 0.6, "shake": 0.2, "flash": 9.0, "casing": "", "sfx": "gun_heavy", "col": "#fff0c8", "pierce": 1, "knock": 6.0,
		"desc": "Heavy slugs that punch through the first body. Hold fire to fan the hammer."},
	"machpistol": {"house": "optimus", "trick": "triple", "name": "Optimus Wasp", "maker": "Optimus", "cls": "side", "hold": "pistol", "price": 750, "dmg": 9.0, "rate": 2.6, "spread": 0.09, "mag": 21, "reload": 1.3, "range": 300.0, "pellets": 1,
		"fire": "burst", "burst_n": 3, "burst_gap": 0.055, "shot": "needle", "speed": 980.0, "kick": 0.22, "shake": 0.05, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "col": "#ffcf4a",
		"desc": "Three-round bursts. Land all three and the burst is free."},
	# big guns
	"smg": {"house": "kessler", "trick": "frenzy", "name": "Hornet SMG", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 1400, "dmg": 8.0, "rate": 11.0, "spread": 0.09, "mag": 36, "reload": 1.6, "range": 300.0, "pellets": 1,
		"fire": "auto", "shot": "needle", "speed": 1000.0, "kick": 0.09, "shake": 0.03, "flash": 5.0, "casing": "brass", "sfx": "gun_smg", "col": "#9fe8ff",
		"desc": "A hose of fast needles that fires faster while you keep hitting."},
	"rifle": {"house": "kessler", "trick": "bayonet", "name": "Lancer assault rifle", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 3200, "dmg": 21.0, "rate": 6.0, "spread": 0.03, "mag": 30, "reload": 2.0, "range": 540.0, "pellets": 1,
		"fire": "auto", "shot": "tracer", "speed": 1100.0, "kick": 0.12, "shake": 0.06, "flash": 7.0, "casing": "brass", "sfx": "gun_rifle", "col": "#ffae4a",
		"desc": "Steady automatic fire at any range. Sprint into someone to use the bayonet."},
	"shotgun": {"house": "rust", "trick": "double", "name": "Breacher pump shotgun", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 2400, "dmg": 9.0, "rate": 1.1, "spread": 0.3, "mag": 6, "reload": 2.6, "range": 230.0, "pellets": 9,
		"fire": "pump", "shot": "pellet", "speed": 820.0, "kick": 0.0, "shake": 0.35, "flash": 14.0, "casing": "shell", "sfx": "gun_shotgun", "col": "#ffcf8a", "knock": 9.0,
		"desc": "Knocks people off their feet up close. Hold fire to let off two shells at once."},
	"dmr": {"house": "corvane", "trick": "still", "name": "Corvane Longshot", "maker": "Corvane", "cls": "big", "hold": "rifle", "price": 4200, "dmg": 62.0, "rate": 1.0, "spread": 0.008, "mag": 8, "reload": 2.4, "range": 900.0, "pellets": 1,
		"fire": "semi", "shot": "beam", "speed": 2600.0, "kick": 0.7, "shake": 0.22, "flash": 10.0, "casing": "brass", "sfx": "gun_dmr", "col": "#bff4ff", "pierce": 1, "laser": true,
		"desc": "One hard shot that crosses a room. Aim and stand still for a second to double it."},
	"lmg": {"house": "wartech", "trick": "dig", "name": "WarTech Mauler LMG", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 5400, "dmg": 15.0, "rate": 13.0, "rate0": 4.0, "spin_t": 0.9, "spread": 0.07, "mag": 90, "reload": 3.6, "range": 480.0, "pellets": 1,
		"fire": "spin", "shot": "tracer", "speed": 1050.0, "kick": 0.035, "shake": 0.07, "flash": 8.0, "casing": "brass", "sfx": "gun_lmg", "col": "#ff8a4a", "slow": 0.7, "heavy": true,
		"desc": "Spins up into a wall of fire. Stand still to dig in: tighter fire, less damage taken."},
	"launcher": {"house": "optimus", "trick": "skip", "name": "Optimus Thumper", "maker": "Optimus", "cls": "big", "hold": "rifle", "price": 6200, "dmg": 70.0, "rate": 0.9, "spread": 0.02, "mag": 4, "reload": 3.0, "range": 460.0, "pellets": 1,
		"fire": "semi", "shot": "grenade", "speed": 520.0, "kick": 0.0, "shake": 0.25, "flash": 9.0, "casing": "", "sfx": "gun_thump", "col": "#ffb347", "blast": 64.0, "heavy": true,
		"desc": "Lobs grenades that skip off walls. A direct hit goes off at once."},
	"energy": {"trick": "drag", "name": "Voidcaster", "maker": "Relic", "cls": "big", "hold": "rifle", "price": 0, "dmg": 40.0, "rate": 2.2, "spread": 0.02, "mag": 10, "reload": 1.8, "range": 600.0, "pellets": 1, "rare": true,
		"fire": "semi", "shot": "plasma", "speed": 700.0, "kick": 0.2, "shake": 0.08, "flash": 9.0, "casing": "", "sfx": "gun_plasma", "col": "#c07aff",
		"desc": "Slow glowing bolts that hit very hard and drag people towards where they land."},
	# v0.26 unique weapons: crafted from blueprints only (src/careers/crafting.gd).
	# bounce: wall ricochets; charge: seconds of held fire for a full charge
	# (charge_k extra damage) and pierce: targets a shot passes through;
	# burst: seconds before the slug splits into frags; leech: share of
	# damage dealt that comes back as health.
	"caromel": {"trick": "ping", "name": "Corvane Caromel", "maker": "Corvane", "cls": "side", "hold": "pistol", "price": 0, "dmg": 16.0, "rate": 3.2, "spread": 0.04, "mag": 14, "reload": 1.1, "range": 460.0, "pellets": 1, "rare": true, "craft": true, "bounce": 2, "col": "#ffb36a",
		"fire": "semi", "shot": "tracer", "speed": 950.0, "kick": 0.15, "shake": 0.04, "flash": 5.0, "casing": "brass", "sfx": "gun_light", "desc": "Rounds ricochet off walls twice, and each bounce hits harder."},
	"arc9": {"name": "Helix Arc-9", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 0, "dmg": 30.0, "rate": 1.6, "spread": 0.01, "mag": 8, "reload": 2.2, "range": 650.0, "pellets": 1, "rare": true, "craft": true, "charge": 1.2, "charge_k": 1.2, "pierce": 2, "col": "#7fe6ff",
		"fire": "charge", "shot": "bolt", "speed": 1600.0, "kick": 0.3, "shake": 0.12, "flash": 8.0, "casing": "", "sfx": "gun_plasma", "desc": "Charges between shots for up to 2.2x damage; every bolt punches through two targets."},
	"scatterhawk": {"name": "WarTech Scatterhawk", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 0, "dmg": 9.0, "rate": 2.5, "spread": 0.05, "mag": 16, "reload": 1.8, "range": 380.0, "pellets": 1, "rare": true, "craft": true, "burst": 0.16, "frags": 6, "col": "#ff6a4a",
		"fire": "semi", "shot": "slug", "speed": 900.0, "kick": 0.2, "shake": 0.1, "flash": 8.0, "casing": "shell", "sfx": "gun_rifle", "desc": "Flechette slugs that burst into six fragments a short way out."},
	"leech": {"name": "Umbra Leech", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 0, "dmg": 7.0, "rate": 10.0, "spread": 0.1, "mag": 40, "reload": 1.5, "range": 300.0, "pellets": 1, "rare": true, "craft": true, "leech": 0.15, "col": "#b06aff",
		"fire": "auto", "shot": "needle", "speed": 1000.0, "kick": 0.08, "shake": 0.03, "flash": 5.0, "casing": "brass", "sfx": "gun_smg", "desc": "Every hit drains a little health back to you."},
	# one of a kind: taken off the target of a story's finale (story_finale.gd)
	"maul": {"trick": "reload2", "name": "Teague's Maul", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 0, "dmg": 13.0, "rate": 1.9, "spread": 0.2, "mag": 10, "reload": 2.2, "range": 300.0, "pellets": 9, "rare": true, "unique": true, "knock": 16.0, "col": "#ff6a3a",
		"fire": "auto", "shot": "pellet", "speed": 900.0, "kick": 0.05, "shake": 0.4, "flash": 16.0, "casing": "shell", "sfx": "gun_shotgun", "desc": "The outcast Warmaster's own twin-drum shotgun. Nobody stays standing, and every kill loads two shells."},
	"reliquary": {"name": "The Reliquary Lance", "maker": "Relic", "cls": "big", "hold": "rifle", "price": 0, "dmg": 46.0, "rate": 1.9, "spread": 0.006, "mag": 12, "reload": 2.0, "range": 900.0, "pellets": 1, "rare": true, "unique": true, "pierce": 4, "leech": 0.05, "col": "#c9a0ff",
		"fire": "semi", "shot": "beam", "speed": 2600.0, "kick": 0.3, "shake": 0.16, "flash": 12.0, "casing": "", "sfx": "gun_plasma", "laser": true, "desc": "The Archivist's relic lance. One beam goes through everyone in the room and gives a little of it back to you."},
	# one of a kind versions of a house's gun, each held by a named outlaw (bosses.gd):
	# finish and model gun_houses.py NAMED, effects gun_fx.py NAMED
	"lastrites": {"trick": "refill", "kin": "dmr", "name": "Last Rites", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 50.0, "rate": 1.5, "spread": 0.012, "mag": 8, "reload": 2.6, "range": 620.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1300.0, "kick": 0.4, "shake": 0.16, "flash": 9.0, "casing": "brass", "sfx": "gun_lever", "col": "#9fe6ff", "knock": 4.0,
		"desc": "The Gravekeeper's own lever rifle. Every kill loads two rounds, so a good shot never stops to reload."},
	"turncoat": {"trick": "saw", "kin": "launcher", "name": "Turncoat", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 44.0, "rate": 1.1, "spread": 0.01, "mag": 5, "reload": 2.4, "range": 420.0, "pellets": 1,
		"fire": "semi", "shot": "saw", "speed": 520.0, "kick": 0.2, "shake": 0.14, "flash": 3.0, "casing": "", "sfx": "gun_saw", "col": "#ffe9b0", "pierce": 99, "bounce": 5,
		"desc": "Rask Malo's saw gun, painted for whichever side is paying. Its blades bounce five times and hit far harder on the way back."},
	"hushmoney": {"trick": "quiet", "kin": "pistol", "name": "Hush Money", "maker": "Umbra", "cls": "side", "hold": "pistol", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 26.0, "rate": 2.6, "spread": 0.03, "mag": 12, "reload": 1.2, "range": 380.0, "pellets": 1,
		"fire": "semi", "shot": "needle", "speed": 1000.0, "kick": 0.1, "shake": 0.02, "flash": 1.5, "casing": "brass", "sfx": "gun_hush", "col": "#ffd27a", "quiet": 0.05,
		"desc": "Orrin Vale's pistol. Nobody hears it, not even the ones it is pointed at, and unseen shots stay secret."},
	"clearday": {"trick": "rail", "kin": "dmr", "name": "Clear Day", "maker": "Atlas", "cls": "big", "hold": "rifle", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 80.0, "rate": 0.75, "spread": 0.004, "mag": 5, "reload": 2.6, "range": 1000.0, "pellets": 1,
		"fire": "charge", "shot": "beam", "speed": 3000.0, "kick": 0.6, "shake": 0.26, "flash": 11.0, "casing": "", "sfx": "gun_rail", "col": "#8fe6ff", "pierce": 99, "laser": true,
		"desc": "The Glass Marshal's rail rifle. One shot goes through everyone in a line and hits harder with each of them."},
	"firefly": {"trick": "needles", "kin": "smg", "name": "Firefly", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 7.0, "rate": 9.0, "spread": 0.07, "mag": 50, "regrow": 6.0, "reload": 1.0, "range": 480.0, "pellets": 1,
		"fire": "auto", "shot": "spine", "speed": 620.0, "kick": 0.03, "shake": 0.02, "flash": 3.0, "casing": "", "sfx": "gun_needle", "col": "#ffb347",
		"desc": "Greenwing's needle rifle. Amber needles hunt for a target and burst half as hard again when enough of them stick."},
	"bitterroot": {"trick": "acid", "kin": "pistol", "name": "Bitterroot", "maker": "Vharr", "cls": "side", "hold": "pistol", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 15.0, "rate": 2.6, "spread": 0.05, "mag": 12, "regrow": 1.6, "reload": 1.0, "range": 320.0, "pellets": 1,
		"fire": "semi", "shot": "glob", "speed": 560.0, "kick": 0.12, "shake": 0.03, "flash": 3.0, "casing": "", "sfx": "gun_spit", "col": "#ffc23a",
		"desc": "Thornmother's pistol, grown from something that should have stayed in the ground. Its pools burn half as hard again."},
	"lullaby": {"trick": "feed", "kin": "lmg", "name": "Lullaby", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 0, "rare": true, "unique": true, "power": 1.5, "dmg": 17.0, "rate": 6.0, "spread": 0.07, "mag": 80, "regrow": 8.0, "reload": 1.0, "range": 440.0, "pellets": 1,
		"fire": "auto", "shot": "glob", "speed": 780.0, "kick": 0.03, "shake": 0.07, "flash": 5.0, "casing": "", "sfx": "gun_maw", "col": "#b06aff", "slow": 0.75, "heavy": true,
		"desc": "The Brood Warden's own. It speeds up with every kill, faster than any Maw, and the hatchery sleeps through it."},
	# ---- Kessler Arms: frontier stations
	"gravedigger": {"house": "kessler", "trick": "refill", "kin": "dmr", "name": "Kessler Gravedigger", "maker": "Kessler Arms", "cls": "big", "hold": "rifle", "price": 2600, "dmg": 44.0, "rate": 1.5, "spread": 0.012, "mag": 8, "reload": 2.6, "range": 620.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1300.0, "kick": 0.4, "shake": 0.16, "flash": 9.0, "casing": "brass", "sfx": "gun_lever", "col": "#ffe0a0", "knock": 4.0,
		"desc": "A lever rifle with a tally cut in the stock. Every kill loads a round back in."},
	# ---- Atlas Armoury: Concord stations
	"oathkeeper": {"house": "atlas", "trick": "wounded", "kin": "pistol", "name": "Atlas Oathkeeper", "maker": "Atlas", "cls": "side", "hold": "pistol", "price": 700, "dmg": 22.0, "rate": 2.4, "spread": 0.03, "mag": 10, "reload": 1.3, "range": 400.0, "pellets": 1,
		"fire": "semi", "shot": "tracer", "speed": 1000.0, "kick": 0.18, "shake": 0.05, "flash": 6.0, "casing": "brass", "sfx": "gun_slab", "col": "#d8ffb0",
		"desc": "A slab of a service pistol. It hits harder the more hurt you are."},
	"rampart": {"house": "atlas", "trick": "mark", "kin": "rifle", "name": "Atlas Rampart", "maker": "Atlas", "cls": "big", "hold": "rifle", "price": 3000, "dmg": 27.0, "rate": 2.0, "spread": 0.022, "mag": 24, "reload": 2.1, "range": 600.0, "pellets": 1,
		"fire": "burst", "burst_n": 2, "burst_gap": 0.1, "shot": "tracer", "speed": 1150.0, "kick": 0.2, "shake": 0.09, "flash": 8.0, "casing": "brass", "sfx": "gun_battle", "col": "#d8ffb0",
		"desc": "Heavy bursts of two. Hits mark the target: it takes more damage, and your crew go for it."},
	"longbow": {"house": "atlas", "trick": "rail", "kin": "dmr", "name": "Atlas Longbow", "maker": "Atlas", "cls": "big", "hold": "rifle", "price": 5600, "dmg": 80.0, "rate": 0.75, "spread": 0.004, "mag": 5, "reload": 2.6, "range": 1000.0, "pellets": 1,
		"fire": "charge", "shot": "beam", "speed": 3000.0, "kick": 0.6, "shake": 0.26, "flash": 11.0, "casing": "", "sfx": "gun_rail", "col": "#9affc0", "pierce": 99, "laser": true,
		"desc": "A rail rifle. One shot goes through everyone in a line."},
	"avalanche": {"house": "atlas", "trick": "choke", "kin": "shotgun", "name": "Atlas Avalanche", "maker": "Atlas", "cls": "big", "hold": "rifle", "price": 5200, "dmg": 7.0, "rate": 3.0, "spread": 0.34, "mag": 12, "reload": 3.2, "range": 240.0, "pellets": 7,
		"fire": "auto", "shot": "pellet", "speed": 850.0, "kick": 0.0, "shake": 0.24, "flash": 13.0, "casing": "shell", "sfx": "gun_drum", "col": "#ffe9a0", "knock": 4.0, "slow": 0.75, "heavy": true,
		"desc": "A drum-fed automatic shotgun. The spread tightens the longer you hold fire."},
	"goliath": {"house": "atlas", "trick": "siege", "kin": "launcher", "name": "Atlas Goliath", "maker": "Atlas", "cls": "big", "hold": "rifle", "price": 7800, "dmg": 125.0, "rate": 0.6, "spread": 0.01, "mag": 1, "case": 4, "reload": 2.4, "range": 520.0, "pellets": 1,
		"fire": "semi", "shot": "shell", "nade": true, "speed": 430.0, "kick": 0.0, "shake": 0.6, "flash": 18.0, "casing": "", "sfx": "gun_siege", "col": "#ffd27a", "blast": 88.0, "slow": 0.7, "heavy": true,
		"desc": "A siege cannon carried by one person. One slow shell throws everyone near it."},
	# ---- Rustbanner Scrapworks: Clan stations
	"stubhorn": {"house": "rust", "trick": "shove", "kin": "shotgun", "name": "Rustbanner Stubhorn", "maker": "Rustbanner", "cls": "side", "hold": "pistol", "price": 650, "dmg": 8.0, "rate": 2.6, "spread": 0.36, "mag": 2, "reload": 1.5, "range": 180.0, "pellets": 8,
		"fire": "semi", "shot": "pellet", "speed": 800.0, "kick": 0.0, "shake": 0.3, "flash": 13.0, "casing": "", "sfx": "gun_sawn", "col": "#ffb060", "knock": 8.0,
		"desc": "Two barrels sawn off short. The blast also shoves you back, out of trouble."},
	"rivetdog": {"house": "rust", "trick": "cripple", "kin": "smg", "name": "Rustbanner Rivet Dog", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 1500, "dmg": 11.0, "rate": 8.0, "spread": 0.06, "mag": 28, "reload": 1.9, "range": 300.0, "pellets": 1,
		"fire": "auto", "shot": "rivet", "speed": 820.0, "kick": 0.07, "shake": 0.05, "flash": 4.0, "casing": "", "sfx": "gun_rivet", "col": "#ffcf8a",
		"desc": "A shipyard rivet gun with the guard filed off. Rivets in the legs slow people down."},
	"cinderjaw": {"house": "rust", "trick": "burn", "kin": "smg", "name": "Rustbanner Cinder Jaw", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 4200, "dmg": 4.5, "rate": 14.0, "spread": 0.16, "mag": 70, "reload": 3.2, "range": 150.0, "pellets": 1,
		"fire": "auto", "shot": "flame", "speed": 320.0, "kick": 0.0, "shake": 0.02, "flash": 7.0, "casing": "", "sfx": "gun_flame", "col": "#ff8a3a", "pierce": 3, "slow": 0.8, "heavy": true,
		"desc": "A flamethrower. It sets people alight, and the fire spreads between them."},
	"flywheel": {"house": "rust", "trick": "saw", "kin": "launcher", "name": "Rustbanner Flywheel", "maker": "Rustbanner", "cls": "big", "hold": "rifle", "price": 4800, "dmg": 44.0, "rate": 1.1, "spread": 0.01, "mag": 5, "reload": 2.4, "range": 420.0, "pellets": 1,
		"fire": "semi", "shot": "saw", "speed": 520.0, "kick": 0.2, "shake": 0.14, "flash": 3.0, "casing": "", "sfx": "gun_saw", "col": "#ffd27a", "pierce": 99, "bounce": 3,
		"desc": "Throws saw blades that bounce off walls and come back to you."},
	# ---- The Brood Pit: Vharr stations. Grown: no magazines, regrow rounds a second
	"spitter": {"house": "vharr", "trick": "acid", "kin": "pistol", "name": "Vharr Spitter", "maker": "Vharr", "cls": "side", "hold": "pistol", "price": 800, "dmg": 15.0, "rate": 2.6, "spread": 0.05, "mag": 10, "regrow": 1.6, "reload": 1.0, "range": 320.0, "pellets": 1,
		"fire": "semi", "shot": "glob", "speed": 560.0, "kick": 0.12, "shake": 0.03, "flash": 3.0, "casing": "", "sfx": "gun_spit", "col": "#7dff6a",
		"desc": "A small, unhappy animal with a grip. It leaves pools of acid where it lands."},
	"gazer": {"house": "vharr", "trick": "needles", "kin": "smg", "name": "Vharr Gazer", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 2800, "dmg": 7.0, "rate": 9.0, "spread": 0.07, "mag": 40, "regrow": 6.0, "reload": 1.0, "range": 480.0, "pellets": 1,
		"fire": "auto", "shot": "spine", "speed": 620.0, "kick": 0.03, "shake": 0.02, "flash": 3.0, "casing": "", "sfx": "gun_needle", "col": "#7dff6a",
		"desc": "Needles bend towards whoever you aim at, and six in one body burst."},
	"ribcage": {"house": "vharr", "trick": "spikes", "kin": "shotgun", "name": "Vharr Ribcage", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 3000, "dmg": 7.0, "rate": 1.2, "spread": 0.26, "mag": 6, "regrow": 0.9, "reload": 1.0, "range": 240.0, "pellets": 8,
		"fire": "semi", "shot": "spine", "speed": 760.0, "kick": 0.0, "shake": 0.28, "flash": 6.0, "casing": "", "sfx": "gun_bone", "col": "#ff6a5a", "knock": 5.0,
		"desc": "A bone shotgun. The spikes stay in, then burst a second later."},
	"brood": {"house": "vharr", "trick": "grubs", "kin": "launcher", "name": "Vharr Broodcaster", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 5600, "dmg": 58.0, "rate": 0.9, "spread": 0.03, "mag": 4, "regrow": 0.42, "reload": 1.0, "range": 460.0, "pellets": 1,
		"fire": "semi", "shot": "grub", "nade": true, "speed": 230.0, "kick": 0.0, "shake": 0.12, "flash": 4.0, "casing": "", "sfx": "gun_grub", "col": "#7dff6a", "blast": 54.0, "heavy": true,
		"desc": "Lets out grubs that chase whoever you are aiming at, then burst."},
	"maw": {"house": "vharr", "trick": "feed", "kin": "lmg", "name": "Vharr Maw", "maker": "Vharr", "cls": "big", "hold": "rifle", "price": 6200, "dmg": 17.0, "rate": 6.0, "spread": 0.07, "mag": 80, "regrow": 8.0, "reload": 1.0, "range": 440.0, "pellets": 1,
		"fire": "auto", "shot": "glob", "speed": 780.0, "kick": 0.03, "shake": 0.07, "flash": 5.0, "casing": "", "sfx": "gun_maw", "col": "#ff5a4a", "slow": 0.75, "heavy": true,
		"desc": "Always hungry. Kills feed it, and it fires up to twice as fast until it is hungry again."},
	# ---- The Gilded Barrel: free ports
	"highroller": {"house": "gilded", "trick": "lucky", "kin": "pistol", "name": "Highroller", "maker": "The Gilded Barrel", "cls": "side", "hold": "pistol", "price": 1200, "dmg": 30.0, "rate": 1.6, "spread": 0.03, "mag": 6, "reload": 2.0, "range": 420.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1100.0, "kick": 0.45, "shake": 0.14, "flash": 8.0, "casing": "", "sfx": "gun_royal", "col": "#ffe27a",
		"desc": "A gambler's revolver. One random chamber hits four times as hard."},
	"sixkings": {"house": "gilded", "trick": "all", "kin": "shotgun", "name": "Six Kings", "maker": "The Gilded Barrel", "cls": "side", "hold": "pistol", "price": 1500, "dmg": 20.0, "rate": 5.0, "spread": 0.05, "mag": 6, "reload": 2.2, "range": 320.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 950.0, "kick": 0.2, "shake": 0.1, "flash": 7.0, "casing": "", "sfx": "gun_king", "col": "#ffe27a",
		"desc": "Six barrels in one fist. Tap for one, hold to fire all that are left."},
	"jadefang": {"house": "gilded", "trick": "streak", "kin": "rifle", "name": "Jade Fang", "maker": "The Gilded Barrel", "cls": "big", "hold": "rifle", "price": 3600, "dmg": 16.0, "rate": 5.0, "spread": 0.022, "mag": 24, "reload": 1.8, "range": 480.0, "pellets": 1,
		"fire": "auto", "shot": "tracer", "speed": 1100.0, "kick": 0.08, "shake": 0.04, "flash": 6.0, "casing": "brass", "sfx": "gun_jade", "col": "#6affd8",
		"desc": "A light carbine. Each hit in a row on one target does more, up to twice as much."},
	"longodds": {"house": "gilded", "trick": "distance", "kin": "dmr", "name": "Long Odds", "maker": "The Gilded Barrel", "cls": "big", "hold": "rifle", "price": 5000, "dmg": 38.0, "rate": 1.0, "spread": 0.006, "mag": 6, "reload": 2.5, "range": 950.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 2000.0, "kick": 0.6, "shake": 0.18, "flash": 9.0, "casing": "brass", "sfx": "gun_odds", "col": "#ffe27a", "laser": true,
		"desc": "A duelling rifle as long as its owner. The further the shot, the harder it hits."},
	"dragonmouth": {"house": "gilded", "trick": "embers", "kin": "shotgun", "name": "Dragonmouth", "maker": "The Gilded Barrel", "cls": "big", "hold": "rifle", "price": 4600, "dmg": 9.0, "rate": 0.85, "spread": 0.3, "mag": 3, "reload": 2.8, "range": 210.0, "pellets": 9,
		"fire": "semi", "shot": "ember", "speed": 640.0, "kick": 0.0, "shake": 0.42, "flash": 18.0, "casing": "", "sfx": "gun_dragon", "col": "#ff9a3a", "knock": 6.0, "heavy": true,
		"desc": "A blunderbuss that breathes fire and leaves the floor burning."},
	# ---- Umbra: Gallows Rock and Umbra cities. quiet: share of a gun's usual noise
	"whisper": {"house": "umbra", "trick": "quiet", "kin": "pistol", "name": "Umbra Whisper", "maker": "Umbra", "cls": "side", "hold": "pistol", "price": 1100, "dmg": 20.0, "rate": 2.6, "spread": 0.03, "mag": 12, "reload": 1.2, "range": 380.0, "pellets": 1,
		"fire": "semi", "shot": "needle", "speed": 1000.0, "kick": 0.1, "shake": 0.02, "flash": 1.5, "casing": "brass", "sfx": "gun_hush", "col": "#c79aff", "quiet": 0.25,
		"desc": "Mostly silencer. Shots nobody sees you take don't give you away."},
	"shroud": {"house": "umbra", "trick": "fade", "kin": "smg", "name": "Umbra Shroud", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 2600, "dmg": 8.0, "rate": 13.0, "spread": 0.085, "mag": 32, "reload": 1.5, "range": 270.0, "pellets": 1,
		"fire": "auto", "shot": "needle", "speed": 1000.0, "kick": 0.07, "shake": 0.02, "flash": 2.0, "casing": "brass", "sfx": "gun_patter", "col": "#c79aff", "quiet": 0.5,
		"desc": "Soft and very fast. A kill fades you from sight for two seconds."},
	"hex": {"house": "umbra", "trick": "hex", "kin": "rifle", "name": "Umbra Hex", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 4400, "dmg": 30.0, "rate": 2.2, "spread": 0.015, "mag": 14, "reload": 2.0, "range": 560.0, "pellets": 1,
		"fire": "semi", "shot": "bolt", "speed": 1100.0, "kick": 0.2, "shake": 0.08, "flash": 7.0, "casing": "", "sfx": "gun_hex", "col": "#b06aff", "quiet": 0.7,
		"desc": "Curses whoever it hits. When they die, everyone close to them is hurt."},
	"harrow": {"house": "umbra", "trick": "pin", "kin": "dmr", "name": "Umbra Harrow", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 3800, "dmg": 95.0, "rate": 1.0, "spread": 0.006, "mag": 1, "case": 6, "reload": 1.4, "range": 600.0, "pellets": 1,
		"fire": "semi", "shot": "quarrel", "speed": 1000.0, "kick": 0.1, "shake": 0.05, "flash": 0.5, "casing": "", "sfx": "gun_bow", "col": "#c79aff", "quiet": 0.1,
		"desc": "A silent crossbow. The bolt pins people in place, and you can walk over it to take it back."},
	"nightfall": {"house": "umbra", "trick": "phase", "kin": "dmr", "name": "Umbra Nightfall", "maker": "Umbra", "cls": "big", "hold": "rifle", "price": 4800, "dmg": 42.0, "rate": 1.5, "spread": 0.01, "mag": 10, "reload": 2.3, "range": 700.0, "pellets": 1,
		"fire": "semi", "shot": "bolt", "speed": 1500.0, "kick": 0.35, "shake": 0.12, "flash": 3.0, "casing": "brass", "sfx": "gun_night", "col": "#8a5aff", "quiet": 0.6,
		"desc": "A heavy, muffled rifle. Its rounds pass through crates and cover."},
	# ---- WarTech Arsenal
	"knuckle": {"house": "wartech", "trick": "stagger", "kin": "pistol", "name": "WarTech Knuckle", "maker": "WarTech", "cls": "side", "hold": "pistol", "price": 850, "dmg": 26.0, "rate": 2.0, "spread": 0.05, "mag": 8, "reload": 1.5, "range": 300.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 900.0, "kick": 0.4, "shake": 0.16, "flash": 9.0, "casing": "brass", "sfx": "gun_knuckle", "col": "#ff9a5a", "knock": 5.0,
		"desc": "A blast pistol that staggers anyone it hits up close."},
	"warhound": {"house": "wartech", "trick": "eighth", "kin": "rifle", "name": "WarTech Warhound", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 3800, "dmg": 25.0, "rate": 4.4, "spread": 0.035, "mag": 32, "reload": 2.6, "range": 520.0, "pellets": 1,
		"fire": "auto", "shot": "tracer", "speed": 1000.0, "kick": 0.16, "shake": 0.09, "flash": 8.0, "casing": "brass", "sfx": "gun_warhound", "col": "#ff8a4a", "slow": 0.85,
		"desc": "A heavy rifle. Every eighth round explodes, so count them."},
	"ironclad": {"house": "wartech", "trick": "plate", "kin": "shotgun", "name": "WarTech Ironclad", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 4600, "dmg": 10.0, "rate": 0.95, "spread": 0.24, "mag": 6, "reload": 2.8, "range": 230.0, "pellets": 8,
		"fire": "pump", "shot": "pellet", "speed": 840.0, "kick": 0.0, "shake": 0.34, "flash": 13.0, "casing": "shell", "sfx": "gun_ironclad", "col": "#ffb070", "knock": 7.0, "slow": 0.75, "heavy": true,
		"desc": "A shotgun behind its own shield. While you aim, the plate stops most of what comes from the front."},
	"cerberus": {"house": "wartech", "trick": "pack", "kin": "launcher", "name": "WarTech Cerberus", "maker": "WarTech", "cls": "big", "hold": "rifle", "price": 7600, "dmg": 46.0, "rate": 0.7, "spread": 0.0, "mag": 1, "case": 3, "reload": 2.5, "range": 460.0, "pellets": 3,
		"fire": "semi", "shot": "rocket", "nade": true, "speed": 380.0, "kick": 0.0, "shake": 0.4, "flash": 15.0, "casing": "", "sfx": "gun_rockets", "col": "#ff9a4a", "blast": 46.0, "slow": 0.7, "heavy": true,
		"desc": "Three rockets at a time. They fan out, then close on your crosshair."},
	# ---- Optimus Industrial
	"arcwelder": {"house": "optimus", "trick": "melt", "kin": "smg", "name": "Optimus Arc Welder", "maker": "Optimus", "cls": "big", "hold": "rifle", "price": 2900, "dmg": 3.4, "rate": 18.0, "spread": 0.008, "mag": 100, "reload": 2.2, "range": 190.0, "pellets": 1,
		"fire": "auto", "shot": "ray", "speed": 2600.0, "kick": 0.0, "shake": 0.015, "flash": 2.0, "casing": "", "sfx": "gun_weld", "col": "#8fe4ff",
		"desc": "A cutting torch turned up too far. The longer the beam stays on someone, the more it does."},
	"piledriver": {"house": "optimus", "trick": "ram", "kin": "shotgun", "name": "Optimus Pile Driver", "maker": "Optimus", "cls": "big", "hold": "rifle", "price": 4400, "dmg": 120.0, "rate": 1.6, "spread": 0.01, "mag": 6, "reload": 2.4, "range": 210.0, "pellets": 1,
		"fire": "semi", "shot": "stake", "speed": 1100.0, "kick": 0.2, "shake": 0.45, "flash": 8.0, "casing": "", "sfx": "gun_ram", "col": "#ffd84a", "knock": 16.0, "pierce": 1, "heavy": true,
		"desc": "Hold fire to load the ram. The hit smashes shields aside and sends people flying."},
	"sapper": {"house": "optimus", "trick": "sticky", "kin": "launcher", "name": "Optimus Sapper", "maker": "Optimus", "cls": "big", "hold": "rifle", "price": 5600, "dmg": 62.0, "rate": 1.7, "spread": 0.02, "mag": 6, "reload": 2.6, "range": 360.0, "pellets": 1,
		"fire": "semi", "shot": "charge", "speed": 520.0, "kick": 0.1, "shake": 0.12, "flash": 4.0, "casing": "", "sfx": "gun_sapper", "col": "#ffb347", "blast": 58.0, "heavy": true,
		"desc": "Charges that stick to walls and people. Reload to set them all off."},
	# ---- Helix Labs
	"volt": {"house": "helix", "trick": "tenth", "kin": "pistol", "name": "Helix Volt", "maker": "Helix", "cls": "side", "hold": "pistol", "price": 900, "dmg": 12.0, "rate": 4.6, "spread": 0.035, "mag": 20, "reload": 1.2, "range": 380.0, "pellets": 1,
		"fire": "auto", "shot": "bolt", "speed": 1200.0, "kick": 0.08, "shake": 0.03, "flash": 5.0, "casing": "", "sfx": "gun_volt", "col": "#7ff3ff",
		"desc": "Hits build up a charge. The tenth stuns them."},
	"echo": {"house": "helix", "trick": "echo", "kin": "rifle", "name": "Helix Echo", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 3300, "dmg": 14.0, "rate": 5.0, "spread": 0.025, "mag": 28, "reload": 1.9, "range": 520.0, "pellets": 1,
		"fire": "auto", "shot": "plasma", "speed": 950.0, "kick": 0.09, "shake": 0.04, "flash": 6.0, "casing": "", "sfx": "gun_echo", "col": "#7ff3ff",
		"desc": "Every hit lands again half a second later."},
	"frostline": {"house": "helix", "trick": "freeze", "kin": "smg", "name": "Helix Frostline", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 3600, "dmg": 3.0, "rate": 18.0, "spread": 0.02, "mag": 100, "reload": 2.0, "range": 240.0, "pellets": 1,
		"fire": "auto", "shot": "ray", "speed": 2600.0, "kick": 0.0, "shake": 0.01, "flash": 0.5, "casing": "", "sfx": "gun_frost", "col": "#cfeaff",
		"desc": "A beam of cold. It slows people down, then freezes them where they stand."},
	"prism": {"house": "helix", "trick": "split", "kin": "dmr", "name": "Helix Prism", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 4700, "dmg": 40.0, "rate": 1.5, "spread": 0.006, "mag": 10, "reload": 2.1, "range": 800.0, "pellets": 1,
		"fire": "semi", "shot": "beam", "speed": 2400.0, "kick": 0.35, "shake": 0.12, "flash": 9.0, "casing": "", "sfx": "gun_prism", "col": "#7ff3ff", "laser": true,
		"desc": "The beam splits in three when it leaves the first body it hits."},
	"coilstorm": {"house": "helix", "trick": "chain", "kin": "lmg", "name": "Helix Coilstorm", "maker": "Helix", "cls": "big", "hold": "rifle", "price": 6400, "dmg": 8.5, "rate": 11.0, "spread": 0.05, "mag": 70, "reload": 2.8, "range": 230.0, "pellets": 1,
		"fire": "auto", "shot": "ray", "speed": 2400.0, "kick": 0.02, "shake": 0.05, "flash": 6.0, "casing": "", "sfx": "gun_coil", "col": "#7ff3ff", "slow": 0.75, "heavy": true,
		"desc": "A lightning gun. The arc jumps between people standing close together."},
	# ---- Corvane
	"magistrate": {"house": "corvane", "trick": "duel", "kin": "pistol", "name": "Corvane Magistrate", "maker": "Corvane", "cls": "side", "hold": "pistol", "price": 1300, "dmg": 34.0, "rate": 1.3, "spread": 0.012, "mag": 6, "reload": 1.7, "range": 520.0, "pellets": 1,
		"fire": "semi", "shot": "slug", "speed": 1500.0, "kick": 0.35, "shake": 0.1, "flash": 7.0, "casing": "brass", "sfx": "gun_duel", "col": "#ffe9a8",
		"desc": "A duelling pistol. Shoot right after you start aiming and it hits twice as hard."},
	"verdict": {"house": "corvane", "trick": "third", "kin": "rifle", "name": "Corvane Verdict", "maker": "Corvane", "cls": "big", "hold": "rifle", "price": 3900, "dmg": 18.0, "rate": 1.9, "spread": 0.016, "mag": 27, "reload": 2.0, "range": 600.0, "pellets": 1,
		"fire": "burst", "burst_n": 3, "burst_gap": 0.085, "shot": "tracer", "speed": 1400.0, "kick": 0.12, "shake": 0.06, "flash": 7.0, "casing": "brass", "sfx": "gun_verdict", "col": "#ffe9a8",
		"desc": "Bursts of three. If the first two hit, the third hits twice as hard."},
	"gavel": {"house": "corvane", "trick": "order", "kin": "shotgun", "name": "Corvane Gavel", "maker": "Corvane", "cls": "big", "hold": "rifle", "price": 4300, "dmg": 74.0, "rate": 0.95, "spread": 0.02, "mag": 5, "reload": 2.7, "range": 380.0, "pellets": 1,
		"fire": "pump", "shot": "slug", "speed": 1100.0, "kick": 0.3, "shake": 0.38, "flash": 13.0, "casing": "shell", "sfx": "gun_gavel", "col": "#ffe9a8", "knock": 12.0, "heavy": true,
		"desc": "One heavy slug that knocks shields aside."},
	"nightjar": {"house": "corvane", "trick": "ambush", "kin": "smg", "name": "Corvane Nightjar", "maker": "Corvane", "cls": "big", "hold": "rifle", "price": 4400, "dmg": 16.0, "rate": 5.5, "spread": 0.025, "mag": 24, "reload": 1.7, "range": 460.0, "pellets": 1,
		"fire": "auto", "shot": "needle", "speed": 1200.0, "kick": 0.08, "shake": 0.02, "flash": 1.5, "casing": "brass", "sfx": "gun_jar", "col": "#bcd0ff", "quiet": 0.25,
		"desc": "A silenced carbine. It hits three times as hard on someone who doesn't know you are there."},
}
## The shelves, sidearms first, then big guns from light to heavy.
const HOUSES := {
	"kessler": {"name": "KESSLER ARMS", "sub": "Honest guns for good shots", "guns": ["pistol", "revolver", "smg", "gravedigger", "rifle"]},
	"atlas": {"name": "ATLAS ARMOURY", "sub": "Made for holding ground", "guns": ["oathkeeper", "rampart", "longbow", "avalanche", "goliath"]},
	"rust": {"name": "RUSTBANNER SCRAPWORKS", "sub": "Loud, close and dangerous", "guns": ["stubhorn", "rivetdog", "shotgun", "cinderjaw", "flywheel"]},
	"vharr": {"name": "THE BROOD PIT", "sub": "Living guns that regrow their ammo", "guns": ["spitter", "gazer", "ribcage", "brood", "maw"]},
	"gilded": {"name": "THE GILDED BARREL", "sub": "Showpieces for gamblers", "guns": ["highroller", "sixkings", "jadefang", "dragonmouth", "longodds"]},
	"umbra": {"name": "UMBRA", "sub": "Quiet guns", "guns": ["whisper", "shroud", "harrow", "hex", "nightfall"]},
	"wartech": {"name": "WARTECH ARSENAL", "sub": "Big, slow and brutal", "guns": ["knuckle", "warhound", "ironclad", "lmg", "cerberus"]},
	"optimus": {"name": "OPTIMUS INDUSTRIAL", "sub": "Tools that work on people", "guns": ["machpistol", "arcwelder", "piledriver", "launcher", "sapper"]},
	"helix": {"name": "HELIX LABS", "sub": "Clean energy weapons", "guns": ["volt", "echo", "frostline", "prism", "coilstorm"]},
	"corvane": {"name": "CORVANE", "sub": "Guns for one perfect shot", "guns": ["magistrate", "verdict", "gavel", "nightjar", "dmr"]},
}
## Whose guns a station sells, by its system's culture (galaxy.gd CULTURES).
const STATION := {"frontier": "kessler", "concord": "atlas", "rust": "rust", "vharr": "vharr", "traders": "gilded"}
## Whose guns a capital city sells, by its maker (capitals.gd MAKERS).
const CITY := {"Atlas": "atlas", "Umbra": "umbra", "WarTech": "wartech", "Optimus": "optimus", "Helix": "helix", "Corvane": "corvane"}
const CITY_ORDER := ["Optimus", "Atlas", "Corvane", "WarTech", "Helix", "Umbra"]
const DEN := "umbra"             # Gallows Rock
## Strict law keeps these behind the counter until you are trusted this much.
const TRUSTED := 25.0

static func guns_of(house: String) -> Array:
	var h: Dictionary = HOUSES.get(house, HOUSES.kessler)
	return (h.guns as Array).duplicate()

## The house of a station in a place with this culture.
static func house_of(culture: String, den := false) -> String:
	return DEN if den else str(STATION.get(culture, "kessler"))

## A capital city's house: its maker's, or the next maker's when the
## station above it already sells that range.
static func city_house(maker: String, station: String) -> String:
	var i := maxi(0, CITY_ORDER.find(maker))
	var h := str(CITY[CITY_ORDER[i]])
	if h != station:
		return h
	for k in range(1, CITY_ORDER.size()):
		h = str(CITY[CITY_ORDER[(i + k) % CITY_ORDER.size()]])
		if h != station:
			return h
	return "atlas"

## Every gun a shop somewhere sells.
static func for_sale() -> Array:
	var out: Array = []
	for h in HOUSES:
		out.append_array(HOUSES[h].guns)
	return out
