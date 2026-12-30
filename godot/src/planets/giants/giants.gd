extends RefCounted
## The giant beasts (g.giants): who they are, the contracts for them, and what
## you have killed. The hunt itself is giant_hunt.gd, each beast its own file.
##
## Once you have killed NEED named animals (hunting.gd) somebody brings you
## hunts (careers/big_hunts.gd), in or near the country the beast lives in. Each is
## killed once (careers/once.gd); after a ray its cousin waits until you have done
## REST other jobs. The terms go in the contract's m.hunt, mode "giant".
##
## Store: kills {kind: n}, heads [{kind, name, t, tier, wi}] (what hangs in the
## base armoury), rest {kind: ground jobs done before the next}, seen.

const Biomes := preload("res://src/planets/biomes.gd")
const NEED := 3
const REST := 5
const ODDS := 0.35                # a board that could post one, once you have killed one
const JUMPS := 3                  # how far off its country may lie
const PAY := 1.7

## forms: {biome: a row of FORMS}, where its cousins live.
## at: places on the field, 0..1. model: a sprite, or a set giant_hunt.gd lays out.
const KINDS := {
	"worm": {"name": "Great worm", "biomes": ["desert", "badlands"], "tier": 4, "cuts": [0.6, 0.25], "zoom": 0.5, "pan": 390.0,
		"names": ["Old Tremor", "The Undertow", "Mother Dune", "Long Hunger", "The Sandking", "Deep Annie", "Grandfather Drum"],
		"desc": "%s, a Great worm, has eaten two survey crews at %s on %s. It hears footsteps through the sand. Track it, bait it and kill it",
		"rumour": "Two survey crews went out to %s on %s and only their boots came back. What did it has no name but the one the miners gave it, %s. It's desert country. Nobody has seen what lives there and walked home",
		"tip": "It hears footsteps, and it can't come up through bare rock",
		"signs": [
			{"key": "spines", "label": "Look at the broken spines", "at": [0.2, 0.56], "model": "spines", "say": "Fresh spines and a cracked plate: something has hurt its collar already. It'll break sooner"},
			{"key": "carcass", "label": "Look at the carcass", "at": [0.5, 0.17], "model": "vx_gb_worm_carcass", "k": 1.0, "a": 0.2, "say": "Bitten through in one go, from below. You know what to feel for now: more warning before it comes up"},
			{"key": "rock", "label": "Look at the split rock", "at": [0.82, 0.54], "model": "rock", "say": "It threw itself at the rock here, and lay stunned beside it. Lure it onto rock: it'll stay down longer"}],
		"baits": [
			{"key": "rocks", "label": "Rock on both sides", "at": [0.52, 0.32], "say": ""},
			{"key": "carcass", "label": "Near the carcass: it feeds longer", "at": [0.36, 0.42], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.5, 0.78], "say": ""}],
		"parts": {"collar": "gw_collar", "belly": "gw_belly", "back": "gw_spine", "jaws": "gw_fang"}, "always": "gw_ember"},
	"hill": {"name": "Hillback", "biomes": ["savanna", "meadow"], "tier": 3, "cuts": [0.6, 0.25], "den": "plain", "zoom": 0.52, "lair": [0.5, 0.27],
		"names": ["Old Barrow", "The Walking Acre", "Grandmother Hill", "The Landlord", "Sleeping Martha", "Mount Trouble", "Green Thunder"],
		"desc": "%s, a Hillback, got up from under a survey camp at %s on %s and flattened it. It looks like a hill until it moves. Track it, call it out and kill it",
		"slabs": [[0.15, 0.34], [0.33, 0.7], [0.385, 0.33], [0.6, 0.72], [0.6, 0.22], [0.88, 0.64]],
		"rumour": "A survey camp at %s on %s was flattened overnight, with nothing near it but grass and hills. The herders call whatever did it %s. It's plains country. Nobody can say what they saw",
		"tip": "A charge into standing rock stuns it, and its knees can be broken",
		"signs": [
			{"key": "prints", "label": "Look at the footprints", "at": [0.24, 0.55], "model": "prints", "say": "It drags its left foreleg: the knee is half gone already. Break it and it runs slower"},
			{"key": "wreck", "label": "Look at the flattened crawler", "at": [0.77, 0.86], "model": "vx_gb_hill_wreck", "k": 1.15, "a": 0.3, "say": "Run down in a straight line. You know the look of it now: more warning before it moves"},
			{"key": "scar", "label": "Look at the gored rock", "at": [0.5, 0.1], "model": "gored", "say": "It ran into the rock here, and lay beside it a good while. It'll stay down longer when it hits something"}],
		"baits": [
			{"key": "rocks", "label": "Between the standing rocks", "at": [0.47, 0.52], "say": ""},
			{"key": "cliff", "label": "Under the rock wall: it can't miss that, but there's little room", "at": [0.36, 0.1], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.46, 0.82], "say": ""}],
		"bait": "vx_gb_hill_post", "bait_say": "The horn is calling like a rival. Get clear of it",
		"parts": {"brow": "hb_brow", "knees": "hb_knee", "horns": "hb_horn", "shell": "hb_shell"}, "always": "hb_amber", "trophy": "vx_gb_hill_horn"},
	"kraken": {"name": "Ice kraken", "biomes": ["snowfield", "taiga", "tundra"], "tier": 4, "cuts": [0.6, 0.25], "den": "ice", "zoom": 0.56, "lair": [0.5, 0.42],
		"names": ["The Black Lantern", "Cold Mary", "Old Undertow", "The Hand Below", "Winter's Widow", "Long Tom", "The Drowner"],
		"desc": "%s, an Ice kraken, pulled a drilling crew through the ice at %s on %s. It lives under the lake, and the lake is what you'll be standing on. Track it, bait it and kill it",
		"slabs": [[0.14, 0.38], [0.33, 0.70], [0.35, 0.21], [0.66, 0.24], [0.69, 0.70], [0.87, 0.42]],
		"rumour": "A drilling crew at %s on %s went quiet, and their crawler went through the ice. The old hands call it %s and won't say more. It's frozen country, and you'll be standing on a lake",
		"tip": "Its arms tire after each run of blows and lie flat: that's when to cut them. Holes stay open until its breath freezes them",
		"signs": [
			{"key": "rig", "label": "Look at the crushed drill crawler", "at": [0.215, 0.62], "model": "vx_gb_krak_rig", "k": 1.0, "a": 0.0, "say": "The drill went right through one of its arms before it folded. That arm is half gone already"},
			{"key": "carcass", "label": "Look at the frozen carcass", "at": [0.5, 0.15], "model": "vx_gb_krak_carcass", "k": 1.0, "a": 0.0, "say": "Seized from below, through a ring of cracks. You know the look of it now: more warning before it strikes"},
			{"key": "dome", "label": "Look at the hole that froze over", "at": [0.80, 0.55], "model": "dome", "say": "Sucker marks all round, frozen deep. Its arms stick to cold old ice: they'll stay down longer"}],
		"baits": [
			{"key": "floes", "label": "Between the old thick floes", "at": [0.51, 0.64], "say": ""},
			{"key": "carcass", "label": "Near the carcass, with thick ice on both sides", "at": [0.5, 0.30], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.44, 0.80], "say": ""}],
		"bait": "vx_gb_krak_winch", "bait_say": "The meat is down the hole. Get clear of it",
		"parts": {"arms": "kr_hook", "crown": "kr_crown", "fins": "kr_fin", "eye": "kr_eye"}, "always": "kr_ink", "trophy": "vx_gb_krak_hook"},
	"ray": {"name": "Storm ray", "biomes": ["ashland", "ironwood", "crystal"], "tier": 4, "cuts": [0.6, 0.25], "den": "rock", "zoom": 0.45, "pan": 440.0, "lair": [0.5, 0.40],
		"names": ["Old Thunderhead", "The Grey Sail", "Mother Squall", "Long Weather", "The Ninth Wave", "Blue Agnes", "The Quiet Before"],
		"desc": "%s, a Storm ray, has brought down every survey drone sent over %s on %s. It never lands. It drinks lightning, and it hangs lightning under itself. Track it, call a storm down and kill it",
		"slabs": [[0.13, 0.42], [0.31, 0.66], [0.37, 0.22], [0.63, 0.24], [0.69, 0.68], [0.87, 0.40]],
		"rumour": "Every survey drone sent over %s on %s has come down burnt. The last pilot to fly there only said one thing, %s, and won't fly again. It's high rock, under a storm that never moves",
		"tip": "It has to hang still to feed, and that's when its veins can be cut",
		"signs": [
			{"key": "scar", "label": "Look at the burnt lines", "at": [0.235, 0.50], "model": "vx_gb_ray_scar", "k": 1.0, "a": 0.12, "say": "Three lines burnt into the rock, side by side, a stride apart. You know what to look for now: more warning before it strikes"},
			{"key": "wreck", "label": "Look at the fallen drone", "at": [0.79, 0.58], "model": "vx_gb_ray_wreck", "k": 1.0, "a": 0.3, "say": "The drone went into its wing before it fell: one vein on its right side is half cut already"},
			{"key": "roost", "label": "Look at the worn spire", "at": [0.5, 0.17], "model": "vx_gb_ray_roost", "k": 1.0, "a": 0.0, "say": "Rubbed smooth where it hangs to feed. It holds still for longer than you would think: that is when to shoot"}],
		"baits": [
			{"key": "spires", "label": "Among the storm spires: cover, and it will feed close by", "at": [0.5, 0.50], "say": ""},
			{"key": "open", "label": "Out on the open rock: room to run", "at": [0.31, 0.42], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.47, 0.80], "say": ""}],
		"bait": "vx_gb_ray_rod", "bait_say": "The rod is calling the lightning down. Get clear of it",
		"parts": {"left": "sr_vein", "right": "sr_vein", "tail": "sr_sting", "horns": "sr_scoop"}, "always": "sr_spark", "forms": {"ashland": "stone", "ironwood": "stone", "crystal": "spotted"}, "trophy": "vx_gb_ray_blade"},
	"crab": {"name": "Volcano crab", "biomes": ["emberwood", "ashland"], "tier": 4, "cuts": [0.6, 0.25], "den": "lava", "zoom": 0.45, "pan": 400.0, "lair": [0.5, 0.27],
		"names": ["Old Cinder", "The Sunday Mountain", "Mother Slag", "Grandfather Kiln", "The Hill That Left", "Two-Hand Tully", "The Slow Eruption"],
		"desc": "%s, a Volcano crab, sleeps in the lava at %s on %s. All you see of it is a small volcano, which isn't on last year's map. Track it, wake it and kill it",
		"slabs": [[0.19, 0.42], [0.335, 0.66], [0.27, 0.90], [0.655, 0.68], [0.795, 0.45], [0.86, 0.90]],
		"rumour": "The survey maps of %s on %s keep coming out wrong. There is a small volcano in the lava there, and every year it's somewhere else. The mappers call it %s, and they've stopped going back to check",
		"tip": "It has to open its back to erupt, and it can't shut it again for a while",
		"signs": [
			{"key": "tracks", "label": "Look at the glass in the ground", "at": [0.25, 0.60], "model": "tracks", "say": "Eight feet, and a claw it lets hang, all melted into the rock. You know how it stands before it strikes now: more warning"},
			{"key": "moult", "label": "Look at the cast claw", "at": [0.80, 0.70], "model": "vx_gb_crab_moult", "k": 1.0, "a": 0.25, "say": "It grew out of this one last year. It split along the seam, and the new one will too: its big claw is half cracked already"},
			{"key": "wreck", "label": "Look at the ore crawler", "at": [0.60, 0.80], "model": "vx_gb_crab_wreck", "k": 1.0, "a": -0.2, "say": "Nipped in half, then showered with lava from above. The hole in its roof points straight back at the lake. It'll stay open longer than it wants to after that"}],
		"baits": [
			{"key": "columns", "label": "By the basalt columns: something to put in its way", "at": [0.42, 0.62], "say": ""},
			{"key": "open", "label": "Out in the open: room to run", "at": [0.56, 0.60], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.42, 0.84], "say": ""}],
		"bait": "vx_gb_crab_chill", "bait_say": "The canister is freezing the ground, and it will feel that. Get clear of it, and watch the lava",
		"parts": {"c0": "vc_crusher", "c1": "vc_cutter", "back": "vc_slab", "eyes": "vc_eye"}, "always": "vc_heart", "trophy": "vx_gb_crab_tip"},
	"stilt": {"name": "Stiltwalker", "biomes": ["woodland", "jungle"], "tier": 3, "cuts": [0.6, 0.25], "den": "wood", "zoom": 0.43, "pan": 390.0, "lair": [0.52, 0.34],
		"names": ["Old Rootfoot", "The Walking Oak", "Grandmother Stilts", "The Tall Quiet", "Hangman's Tree", "Six-Step Mary", "The Wrong Tree"],
		"desc": "%s, a Stiltwalker, walks the woods of %s on %s at night, and by day nobody can tell you where it goes. It is taller than the trees, and it stands among them. Track it, wake it and kill it",
		"slabs": [[0.13, 0.40], [0.30, 0.68], [0.355, 0.25], [0.68, 0.24], [0.70, 0.66], [0.88, 0.42]],
		"rumour": "Three logging crews have quit the woods of %s on %s. They say the biggest tree there isn't always in the same place. They call it %s, and they won't cut anything any more",
		"tip": "When a leg goes in deep it can't pull it out again, and the joint is right in front of you",
		"signs": [
			{"key": "holes", "label": "Look at the holes in the ground", "at": [0.235, 0.52], "model": "holes", "say": "Two rows of holes, straight down, each as deep as you are tall. You know what to watch for now: more warning before a leg comes down"},
			{"key": "wreck", "label": "Look at the logging crawler", "at": [0.79, 0.58], "model": "vx_gb_stilt_wreck", "k": 1.0, "a": 0.35, "say": "Run through from above, three times. But there is bark in its saw: one front leg is half cut through already"},
			{"key": "rub", "label": "Look at the scarred tree", "at": [0.17, 0.20], "model": "vx_gb_stilt_rub", "k": 1.0, "a": 0.0, "say": "It drove its front legs into this tree and tore one out again half broken. That joint won't take much more, and an old tree will hold them for longer than you'd think"}],
		"baits": [
			{"key": "trees", "label": "Between the great trees: something to put in its way", "at": [0.50, 0.60], "say": ""},
			{"key": "open", "label": "Out in the open: room to run", "at": [0.36, 0.48], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.46, 0.80], "say": ""}],
		"bait": "vx_gb_stilt_knock", "bait_say": "The knocker beats like another one walking. Get clear of it, and watch the trees",
		"parts": {"legs": "sw_shank", "points": "sw_point", "face": "sw_burl"}, "always": "sw_amber", "trophy": "vx_gb_stilt_point"},
	"stag": {"name": "Lantern stag", "biomes": ["glowwild"], "tier": 3, "cuts": [0.6, 0.25], "den": "meadow", "zoom": 0.55, "pan": 380.0, "lair": [0.5, 0.17],
		"names": ["The Pale Lantern", "Old Evensong", "The Meadow King", "Candlewick", "Grandfather Dusk", "The Last Light", "Long Vesper"],
		"desc": "%s, a Lantern stag, has run down everyone who set foot in the flowers at %s on %s. It is three times your height and faster than your buggy. Track it, call it out and kill it",
		"slabs": [[0.15, 0.48], [0.32, 0.74], [0.35, 0.36], [0.65, 0.40], [0.70, 0.76], [0.87, 0.50]],
		"rumour": "People go to %s on %s to see the flowers, and some of them come back in a hurry. They talk about a light between the trees that turns to look at you. They call it %s. It's a wide open field with nowhere to hide",
		"tip": "Its antlers light up before it runs, and a great old tree will catch them",
		"signs": [
			{"key": "run", "label": "Look at the hoofprints", "at": [0.24, 0.60], "model": "vx_gb_stag_tracks", "k": 1.0, "a": 0.1, "say": "Four strides between here and the trees, and dug in deep before the first. You know how it stands before it runs now: more warning"},
			{"key": "rub", "label": "Look at the scraped tree", "at": [0.80, 0.62], "model": "vx_gb_stag_rub", "k": 1.0, "a": 0.0, "say": "It has rubbed its brow on this until both of them bled. That brow is half open already"},
			{"key": "tree", "label": "Look at the broken trunk", "at": [0.5, 0.27], "model": "vx_gb_stag_snag", "k": 1.0, "a": 0.0, "say": "The end of an antler is still in it, and the ground is trodden to mud all round. It pulled for a long time: a tree will hold it for longer than you'd think"}],
		"baits": [
			{"key": "trees", "label": "Between the old trees: something to put behind you", "at": [0.5, 0.52], "say": ""},
			{"key": "open", "label": "Out in the flowers: room to run", "at": [0.24, 0.42], "say": ""},
			{"key": "camp", "label": "Close to the camp and its ammunition", "at": [0.46, 0.80], "say": ""}],
		"bait": "vx_gb_stag_rattle", "bait_say": "The antlers knock like a rival's. Get clear of them, and listen",
		"parts": {"brow": "gs_brow", "flank": "gs_hide", "ruff": "gs_ruff", "antler": "gs_palm"}, "always": "gs_light", "trophy": "vx_gb_stag_horn_out"},
}
## Cousins of a kind: what is not the same as in its row. A hunt says which it
## has in terms.form; about() is what to ask, never KINDS, once there is a hunt.
const FORMS := {
	"stone": {"name": "Stone stingray",
		"names": ["Old Millstone", "The Paving Ghost", "Mother Gravel", "Slate Annie", "The Doorstep", "Long Barb", "The Quarry King"],
		"desc": "%s, a Stone stingray, has flattened every rig put up at %s on %s. It is a Storm ray with rock grown over it: too heavy to stay up for long, and it doesn't need to. Track it, call a storm down and kill it",
		"rumour": "Three rigs at %s on %s were pressed flat into the ground, and each had one clean hole through the middle. The crew call it %s and say it falls out of the sky. It's hard country, all rock, under a storm that never moves",
		"tip": "When its barb goes into the ground it can't pull it out again at once",
		"parts": {"left": "sr_vein", "right": "sr_vein", "tail": "sr_sting", "back": "sr_scoop"}, "trophy": "vx_gb_ray_st_blade", "hints": [
			"Its shadow gets darker before it drops. Get out from under it", "Its tail hangs over you, then comes straight down. Keep moving sideways", "The barb sticks in the ground after the last stab. That's when to break it"]},
	"spotted": {"name": "Spotted eagle ray",
		"names": ["The Long Night", "Old Lanterns", "Mother Starlight", "The Quiet Sky", "Freckled Nan", "Hundred Eyes", "The Lamplighter"],
		"desc": "%s, a Spotted eagle ray, has the sky over %s on %s to itself. It is a Storm ray that carries its lightning in spots, and it can put out every one of them. Track it, call it down and kill it",
		"rumour": "The night crew at %s on %s say the stars there move. Two of them went out to look and saw every light in the sky go out at once. They call it %s. It's crystal country, where there is no weather and the sky is always black",
		"tip": "A star falls from every spot that is lit, so a wing you put out is a wing to stand under",
		"parts": {"left": "sr_vein", "right": "sr_vein", "tail": "sr_sting", "back": "sr_scoop"}, "hints": [
			"When it goes dark, look at the ground. Its shadow is still there", "It blinks once before it comes. Move then", "Put out one wing and stand on that side when the stars fall"]}}
const DATE := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var g
var store_key := "giants"
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.randomize()

func store_default() -> Dictionary:
	return {"kills": {}, "heads": [], "rest": {}, "seen": {}}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

## All there is to know of the beast in a hunt (or of a head on the wall): its
## row in KINDS, with what its cousin has of its own laid over it.
static func row(terms: Dictionary) -> Dictionary:
	var d: Dictionary = KINDS[str(terms.kind)]
	return d.merged(FORMS[str(terms.form)], true) if FORMS.has(str(terms.get("form", ""))) else d

func kills(kind: String) -> int:
	return int(st().kills.get(kind, 0))

func unlocked() -> bool:
	return int(g.S.stats.get("alphas", 0)) >= NEED

static func on(m: Dictionary) -> bool:
	return m.get("hunt") is Dictionary and str(m.hunt.get("mode", "")) == "giant"

# --------------------------------------------------------------- contracts

## Which of its cousins a kind is at a site ("" for the kind itself).
static func form_at(kind: String, s: Dictionary) -> String:
	return str((KINDS[kind].get("forms", {}) as Dictionary).get(Biomes.key_of(s), ""))

## It is this one's country, nobody has killed it yet (careers/once.gd), and it
## has no home of its own that it never leaves (careers/haunts.gd).
func lives(kind: String, s: Dictionary) -> bool:
	return Biomes.key_of(s) in KINDS[kind].biomes and not g.once.dead(id_at(kind, s)) and not g.haunts.HOMES.has(id_at(kind, s))

static func id_at(kind: String, s: Dictionary) -> String:
	var f := form_at(kind, s)
	return f if f != "" else kind

## The kind an id (once.gd) is one of: a cousin's id is its form.
static func kind_of(id: String) -> String:
	for k in KINDS:
		if id in (KINDS[k].get("forms", {}) as Dictionary).values():
			return k
	return id

## Wild sites in its country, the nearest system first; or its home, if it has one.
## A kind with cousins has the homes of them all, or of the `form` you ask for.
func places(kind: String, si: int, form := "") -> Array:
	var ids: Array = [form] if form != "" else [kind] + (KINDS[kind].get("forms", {}) as Dictionary).values()
	var homes: Array = g.haunts.HOMES.keys().filter(func(k): return k in ids)
	if not homes.is_empty():
		return homes.filter(func(k): return g.haunts.waits(k, si)).map(func(k): return g.haunts.site(k))
	var best := JUMPS + 1
	var out: Array = []
	for x in [si] + range(g.db.systems.size()).filter(func(i): return i != si):
		if x != si and g.galaxy.jump_lock(x) != "":
			continue
		var mine: Array = g.sites.sites_in_system(x).filter(func(s): return bool(s.get("wild", false)) and not s.get("story", false) \
			and g.progress.planet_open(g.sites.planet_of(s)) and lives(kind, s))
		if form != "":
			mine = mine.filter(func(s): return form_at(kind, s) == form)
		if mine.is_empty():
			continue
		var d: int = g.legacy.jumps_to(si, x)
		if d < best:
			best = d
			out = mine
		if d == 0:
			break
	return out

## A giant's contract for somebody in system si, or {}.
func offer(si: int) -> Dictionary:
	if not unlocked() or on(g.ground.active()):
		return {}
	var done := int(g.ground.st().done)
	var kinds: Array = KINDS.keys().filter(func(k): return done >= int(st().rest.get(k, 0)))
	kinds = kinds.filter(func(k): return not places(k, si).is_empty() and (kills(k) == 0 or rng.randf() < ODDS))
	if kinds.is_empty():
		return {}
	return make(kinds[rng.randi() % kinds.size()], si)

## The contract for one of them by its id (once.gd), or {} when it is dead or too far off.
func make_id(id: String, si: int) -> Dictionary:
	var l := places(kind_of(id), si, id if FORMS.has(id) else "")
	return {} if l.is_empty() else make(kind_of(id), si, l[rng.randi() % l.size()])

func make(kind: String, si: int, at := {}) -> Dictionary:
	var d: Dictionary = KINDS[kind]
	var picks: Array = [at] if not at.is_empty() else places(kind, si)
	if picks.is_empty():
		return {}
	var s: Dictionary = picks[rng.randi() % picks.size()]
	var form := form_at(kind, s)
	if form != "":
		d = row({"kind": kind, "form": form})
	var gr = g.ground
	var tier := mini(gr.MAX_TIER, int(d.tier))
	var heads: Array = st().heads.map(func(h): return str(h.name))
	var names: Array = (d.names as Array).filter(func(n): return not heads.has(n))
	if names.is_empty():
		names = d.names
	gr.st().seq = int(gr.st().seq) + 1
	var nm := str(names[rng.randi() % names.size()])
	var hunt := {"mode": "giant", "kind": kind, "name": nm, "read": [], "tries": 0, "broken": []}
	if form != "":
		hunt.form = form
	var m := {"id": "g%d" % int(gr.st().seq), "type": "hunt", "from": "averill", "illegal": false, "foe": str(s.get("foe", "bandit")) if str(s.get("foe", "")) != "" else "bandit", "tier": tier, "seed": rng.randi(),
		"wi": g.sites.planet_of(s), "site": str(s.name), "site_key": str(s.key), "reward": gr.surface_pay(tier, PAY),
		"hunt": hunt}
	if str(s.get("home", "")) == id_at(kind, s):
		g.haunts.terms(str(s.home), m)
	m.name = "Big hunt: %s" % str(hunt.name)
	m.desc = _brief(hunt, str(s.name), g.sites.body_name(s))
	return m

## What the contract says: the country and what people tell of it, until you
## have met one (big_hunts.gd knows()); then what it is, and what you learned.
func _brief(hunt: Dictionary, site: String, body: String) -> String:
	var d := row(hunt)
	var nm := str(hunt.name)
	if not g.bhunts.knows(str(hunt.kind)):
		return str(d.rumour) % [site, body, nm]
	return "%s. %s" % [str(d.desc) % [nm, site, body], str(d.tip)]

# --------------------------------------------------------------- the kill

func on_break(terms: Dictionary, _key: String):
	g.S.stats["giant_pieces"] = int(g.S.stats.get("giant_pieces", 0)) + 1
	terms.erase("lie")

func on_kill(m: Dictionary, terms: Dictionary):
	var k := str(terms.kind)
	if not m.has("story_job"):                               # a story's giant leaves the contracts as they were
		st().kills[k] = kills(k) + 1
		st().rest[k] = int(g.ground.st().done) + 1 + REST       # this one counts too (the rays: before a cousin)
		g.once.kill(g.once.giant(terms))
	g.bhunts.learn(k)
	st().heads.append({"kind": k, "name": str(terms.name), "t": Time.get_unix_time_from_system(), "tier": int(m.get("tier", 4)), "wi": int(m.get("wi", 0))})
	if terms.has("form"):
		st().heads[-1].form = str(terms.form)
	g.S.stats["giants"] = int(g.S.stats.get("giants", 0)) + 1
	var wi := int(m.get("wi", 0))
	g.legacy.on_giant(str(terms.name), wi)
	g.news.report("discovery", "%s is dead: one hunter brought the %s down at %s" % [str(terms.name), str(row(terms).name).to_lower(), str(m.get("site", ""))], [g.db.system_of(wi)], {"hist": true})

## All the parts its armour set takes: there is no second one to go back to.
func loot(terms: Dictionary) -> Array:
	return g.once.part_items(g.once.giant(terms))

static func date(t: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(t))
	return "%d %s %d" % [int(d.day), DATE[int(d.month) - 1], int(d.year)]

# ------------------------------------------------------------ on the wall

## Which toy figure a head has: the Spotted eagle ray has one of its own.
static func figure(h: Dictionary) -> String:
	return "spotted" if str(h.get("form", "")) == "spotted" else str(h.kind)

## What hangs in the armoury: the last of each kind you killed, newest first.
## all: with the last of each cousin that has a figure of its own (the museum).
func heads(all := false) -> Array:
	var out: Array = []
	for h in st().heads:
		out = out.filter(func(o): return (figure(o) != figure(h)) if all else str(o.kind) != str(h.kind))
		out.push_front(h)
	return out

## "Great worm, Veteran. Killed on 22 Dec 2026 at Terra"
func about(h: Dictionary) -> String:
	var wi := int(h.get("wi", 0))
	return "%s, %s. Killed on %s, %s" % [str(row(h).name), g.ground.tier_name({"tier": int(h.tier)}), date(float(h.t)), str(g.db.planets[wi].name)]

## The whole beast as a toy on its stand, standing at p. Figure and stand are
## models of their own (art/voxel/pipeline/trophies.py).
const TROPHY := "vx_gb_trophy_"
const TROPHY_K := 0.72
const STAND_H := 24.0             # how high the stand's top is, in its voxels
const TOY := "vx_gb_toy_"
func draw_figure(v, p: Vector2, lift: float, kind: String, order: float, lit := false, elite := false, t := 0.0):
	v.put(TROPHY + ("gold" if elite else "stand"), p, 0.0, TROPHY_K, Color(0, 0, 0, 1), lift, order)
	var u: float = v.VOXEL * TROPHY_K
	var top: float = lift + STAND_H * u
	v.put(TROPHY + kind, p, 0.0, TROPHY_K, Color(0, 0, 0.1 if lit else 0.0, 1), top, order + 0.02)
	v.add_light(p + Vector2(0, 30), top + 40.0, 100.0 if elite else 84.0, Color(1.0, 0.78, 0.45) if elite else Color(1.0, 0.9, 0.76), (1.4 if lit else 1.0) + (0.3 if elite else 0.0))
	_figure_air(v, p, top, u, kind, order, t)

## The weather in a figure's scene. Places are in the scene's own voxels, from
## the middle of the stand's top; k goes 0 to 1 over a bit's life.
func _figure_air(v, p: Vector2, top: float, u: float, kind: String, order: float, t: float):
	var bit := func(nm: String, at: Vector3, size := 1.0, hot := 0.0):
		v.put(TOY + nm, p + Vector2(at.x, at.y) * u, 0.0, TROPHY_K * size, Color(0, 0, hot, 1), top + at.z * u, order + (0.04 if at.y > 0.0 else 0.01))
	match kind:
		"kraken":                                          # snow
			for i in range(16):
				var k := fposmod(t * (0.07 + 0.02 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("snow", Vector3(-21 + 42 * _toss(i, 3) + 2.5 * sin(t * 0.8 + i), -14 + 28 * _toss(i, 4), lerpf(46, 8, k)), 0.6)
		"worm":                                            # sand off the crests, low and quick
			for i in range(16):
				var k := fposmod(t * (0.16 + 0.08 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("sand", Vector3(lerpf(-22, 22, k), -13 + 28 * _toss(i, 4) + 1.5 * sin(k * 9.0 + i), 9 + 7 * _toss(i, 5) + 3 * sin(k * PI)), 0.5)
		"hill":                                            # birds over its back, spray under the fall
			for i in range(3):
				var a := t * 0.5 + i * 0.55
				bit.call("bird%d" % (int(t * 5.0 + i * 1.7) % 2), Vector3(cos(a) * (15 + 2 * i), sin(a) * 9, 49 + 2 * i + sin(t * 0.7 + i) * 1.5))
			for i in range(3):
				var k := fposmod(t * 0.35 + i / 3.0, 1.0)
				bit.call("mist%d" % int(k * 2.99), Vector3(17.5 + 2.0 * sin(i * 2.4), -8.0, 5.5 + 5.0 * k), 0.7)
		"ray":                                             # cloud going by, and now and then a bolt into the rod
			for i in range(6):
				var k := fposmod(t * 0.03 + i / 6.0, 1.0)
				bit.call("mist%d" % [0, 1, 2, 2, 1, 0][int(k * 5.99)], Vector3(lerpf(-21, 21, k), [-9.0, 13.0, 4.0][i % 3], 7.0 + sin(t * 0.4 + i)), 1.2)
			var n := floori(t / 6.0)
			var s := t - n * 6.0 - 4.0 * _toss(n, 6)
			if s > 0.0 and s < 0.32:
				bit.call("bolt%d" % (n % 2), Vector3(19.8, 11, 20), 1.0, 0.3)
				v.add_light(p + Vector2(19.8, 14) * u, top + 24.0 * u, 70.0, Color(0.6, 0.85, 1.0), 1.6 * (1.0 - s / 0.32))
		"spotted":                                         # stars it has let go, sinking and going out
			for i in range(9):
				var k := fposmod(t * (0.06 + 0.03 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("firefly", Vector3(-20 + 40 * _toss(i, 3) + 1.2 * sin(t * 0.7 + i), -13 + 27 * _toss(i, 4), lerpf(30, 8, k)), 0.75 * sin(k * PI), 0.25)
		"crab":                                            # sparks off the lava, smoke from the vent
			for i in range(12):
				var k := fposmod(t * (0.22 + 0.1 * _toss(i, 1)) + _toss(i, 2), 1.0)
				var from: Vector3 = [Vector3(-18, -10, 16), Vector3(-19, 6, 8), Vector3(-6, 13.5, 8), Vector3(19, 11, 8)][i % 4]
				if k < 0.9:
					bit.call("ember", from + Vector3(3.0 * sin(i * 2.1 + t * 1.1) * k, 0, 20.0 * k), 0.6 if k < 0.6 else 0.4)
			for i in range(5):
				var k := fposmod(t * 0.16 + i / 5.0, 1.0)
				bit.call("smoke%d" % int(k * 2.99), Vector3(-18.5 - 3.0 * k, -11.5 + sin(i * 2.4) * k, 17 + 18 * k), 0.55)
			v.add_light(p + Vector2(-10, 13) * u, top + 12.0 * u, 46.0, Color(1.0, 0.45, 0.15), 0.8 + 0.15 * sin(t * 2.1) + 0.08 * sin(t * 5.3))
		"stilt":                                           # leaves coming down, fireflies over the pool
			for i in range(9):
				var k := fposmod(t * (0.07 + 0.03 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("leaf", Vector3(-19 + 38 * _toss(i, 3) + 3.0 * sin(t * 1.1 + i * 2.0), -13 + 27 * _toss(i, 4), lerpf(38, 8, k)), 0.8)
			for i in range(6):
				var a := t * (0.35 + 0.2 * _toss(i, 7)) + i * 1.9
				if sin(t * 1.3 + i * 2.3) > -0.35:
					bit.call("firefly", Vector3(8 + 10 * sin(a), 10 + 4 * cos(a * 1.3), 10 + 3 * sin(a * 0.7 + i)), 0.6)
		"stag":                                            # petals on the wind, and small lights among the flowers
			for i in range(9):
				var k := fposmod(t * (0.06 + 0.03 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("snow", Vector3(lerpf(-22, 22, k), -13 + 27 * _toss(i, 4), 12 + 16 * _toss(i, 5) + 3.0 * sin(t * 0.9 + i)), 0.55 * sin(k * PI))
			for i in range(6):
				var a := t * (0.25 + 0.15 * _toss(i, 7)) + i * 1.9
				if sin(t * 1.3 + i * 2.3) > -0.3:
					bit.call("firefly", Vector3(18 * sin(a), 11 * cos(a * 1.3), 11 + 3 * sin(a * 0.7 + i)), 0.6)
		"moon":                                            # dust off the plain, that takes its time to come down
			for i in range(12):
				var k := fposmod(t * (0.05 + 0.03 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("snow", Vector3(-20 + 40 * _toss(i, 3) + 3.0 * k, -12 + 27 * _toss(i, 4), 8.0 + 34.0 * k * (1.0 - k)), 0.4)
		"nebula":                                          # cloud going by, and the lamps of small things in it
			for i in range(5):
				var k := fposmod(t * 0.025 + i / 5.0, 1.0)
				bit.call("mist%d" % [0, 1, 2, 1, 0][int(k * 4.99)], Vector3(lerpf(-21, 21, k), [14.0, -10.0, 9.0][i % 3], 11.0 + sin(t * 0.4 + i)), 1.1)
			for i in range(6):
				var a := t * (0.2 + 0.15 * _toss(i, 7)) + i * 2.1
				if sin(t * 1.1 + i * 2.3) > -0.3:
					bit.call("firefly", Vector3(19 * sin(a), 13 * cos(a * 1.3), 13 + 4 * sin(a * 0.7 + i)), 0.6)
		"ring":                                            # chips of ice, all going round the same way
			for i in range(18):
				var a := t * (0.16 + 0.05 * _toss(i, 1)) + TAU * _toss(i, 2)
				var far := 0.75 + 0.35 * _toss(i, 3)
				bit.call("snow", Vector3(cos(a) * 21.0 * far, sin(a) * 14.5 * far, 11.0 + 10.0 * _toss(i, 4)), 0.4 + 0.5 * _toss(i, 5))
		"storm":                                           # the storm going round, and lightning up out of its eye
			for i in range(6):
				var a := t * 0.22 + TAU * i / 6.0
				bit.call("mist%d" % (i % 3), Vector3(cos(a) * 17.0, sin(a) * 11.5, 10.0 + sin(t * 0.5 + i)), 1.0)
			var n := floori(t / 5.0)
			var s := t - n * 5.0 - 3.6 * _toss(n, 6)
			if s > 0.0 and s < 0.32:
				bit.call("bolt%d" % (n % 2), Vector3(-8.0 + 16.0 * _toss(n, 7), 7.0, 6), 0.8, 0.3)
				v.add_light(p + Vector2(0, 8) * u, top + 14.0 * u, 80.0, Color(0.6, 0.85, 1.0), 1.7 * (1.0 - s / 0.32))
		"hole":                                            # what it pulls in, faster the nearer it gets
			for i in range(14):
				var k := fposmod(t * (0.10 + 0.04 * _toss(i, 1)) + _toss(i, 2), 1.0)
				var a := TAU * _toss(i, 3) + 7.0 * k * k
				var r := lerpf(16.0, 3.0, k * k)
				bit.call("snow", Vector3(cos(a) * r * 1.36, 1.0 + sin(a) * r, lerpf(9.0, 4.0, k * k)), 0.5 * (1.0 - 0.5 * k), 0.4)
			v.add_light(p + Vector2(0, 2) * u, top + 8.0 * u, 60.0, Color(0.3, 0.85, 1.0), 0.8 + 0.1 * sin(t * 1.7))
		"sun":                                             # sparks off the star, and its light
			for i in range(12):
				var k := fposmod(t * (0.16 + 0.08 * _toss(i, 1)) + _toss(i, 2), 1.0)
				bit.call("ember", Vector3(-20 + 40 * _toss(i, 3) + 3.0 * sin(t + i * 2.0) * k, -10 + 24 * _toss(i, 4), 9.0 + 24.0 * k), 0.6 if k < 0.6 else 0.4)
			v.add_light(p + Vector2(0, 8) * u, top + 10.0 * u, 90.0, Color(1.0, 0.6, 0.2), 1.0 + 0.1 * sin(t * 1.3) + 0.05 * sin(t * 4.1))
		"grave":                                           # smoke that still comes off a wreck, and a cable that shorts
			for i in range(4):
				var k := fposmod(t * 0.11 + i / 4.0, 1.0)
				bit.call("smoke%d" % int(k * 2.99), Vector3(17.0 + 3.0 * k, 1.0 + sin(i * 2.4) * k, 10 + 15 * k), 0.5)
			for i in range(5):
				var k := fposmod(t * 1.1 + _toss(i, 2) * 0.3, 1.0)
				if fposmod(t * 0.27, 1.0) < 0.35:
					bit.call("ember", Vector3(-13.0 + 7.0 * (_toss(i, 3) - 0.5) * k, 9.0 + 3.0 * k, 10.0 + 9.0 * k * (1.0 - k)), 0.4)
			v.add_light(p + Vector2(0, 4) * u, top + 26.0 * u, 60.0, Color(1.0, 0.25, 0.18), 0.7 + 0.15 * sin(t * 2.6))
		"squat":                                           # a power line that shorts under it, and its back that breathes
			for i in range(6):
				var k := fposmod(t * 1.2 + _toss(i, 2) * 0.3, 1.0)
				if fposmod(t * 0.23, 1.0) < 0.3:
					bit.call("ember", Vector3(11.0 + 8.0 * (_toss(i, 3) - 0.5) * k, 9.0 + 3.0 * k, 9.0 + 9.0 * k * (1.0 - k)), 0.4)
			v.add_light(p + Vector2(-8, 0) * u, top + 34.0 * u, 60.0, Color(1.0, 0.42, 0.2), 0.6 + 0.2 * sin(t * 1.5))
		"wound":                                           # sparks up out of the cracks
			for i in range(10):
				var k := fposmod(t * (0.2 + 0.1 * _toss(i, 1)) + _toss(i, 2), 1.0)
				if k < 0.9:
					bit.call("ember", Vector3(-15 + 30 * _toss(i, 3) + 2.0 * sin(i * 2.1 + t) * k, 4 + 11 * _toss(i, 4), 7.0 + 17.0 * k), 0.6 if k < 0.6 else 0.4)
			v.add_light(p + Vector2(0, 9) * u, top + 10.0 * u, 64.0, Color(1.0, 0.55, 0.16), 0.9 + 0.12 * sin(t * 1.9) + 0.06 * sin(t * 4.7))

## A number from 0 to 1 that is always the same for i and salt.
static func _toss(i: int, salt: int) -> float:
	return fposmod(sin(i * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
