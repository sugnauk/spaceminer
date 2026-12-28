extends Node
## The clans' music (g.audio.score): a theme each for you, the Concord, the
## Vharr, the Clans, the Oruun and the outlaws, composed by
## tools/score_epic.py. A theme is three loops locked together (calm, war,
## peak) that swell with `heat`, how much is going on around you:
##   0 nothing   1 trouble in sight   2 a fight   3 the biggest moments
## cast() picks whose theme it is: a fight plays your enemy's, a place its
## owner's, and yours takes over when a giant is about to go. In peace a
## theme plays PLAYS times and then rests, and audio.gd's older layered beds
## fill the gap; they duck by lead().
## Missions, planets and cities have music of their own (tools/score_places.py):
##   * site_piece() picks a job's (MISSIONS, three loops like a clan's) or the
##     ground's (LANDS, city_<shape>). A job's leads while you sneak and wait;
##     clan soldiers bring their own theme once they fight, everyone else
##     leaves it playing and it swells.
##   * A named boss plays "named_<key>" over anything else.
##   * A contract can ask for a piece with `music`, and a scene can raise the
##     heat with `music_heat` (derelict.gd).
##   * Planets and cities take turns with their owner's theme, as space does.
## sting() plays one of the short calls over everything.
## The state is plain numbers, so tests read it with no sound device.

const DIR := "res://assets/music/score/"
const THEMES := ["you", "concord", "vharr", "rust", "oruun", "outlaw"]
const PARTS := ["calm", "war", "peak"]
const STINGS := ["concord", "vharr", "rust", "oruun", "outlaw", "you", "city", "victory", "defeat", "titan", "war_vharr", "war_concord", "war_rust", "boss", "offer", "done", "lost"]
## Pieces of the story, beside the clans' themes: the files of each one's
## parts, the first always heard. cue() says when they play.
const STORY := {
	"song": ["song_calm"],                                        # the sixth ship's forty voices
	"hunters": ["vharr_calm", "vharr_war", "song_voices"],        # the song trapped in the Vharr's
	"moot": ["moot_calm"],
	"brood": ["brood_calm", "brood_war"],                         # inside a war base, asleep and awake
	"escape": ["escape"],                                         # as long as the charges burn
	"choice": ["choice"],
	# Act 3: its scenes start these themselves with stage()
	"lanes": ["lanes_0", "lanes_concord", "lanes_rust", "lanes_oruun"],      # a fleet more each stage
	"eve": ["eve"],
	"crown": ["crown_war", "crown_turn"],                         # stage 1: her shields are down
	"heart": ["heart_0", "heart_1", "heart_2", "heart_3"],        # more voices with each binding cut
	"sketh": ["sketh_war", "sketh_peak"],
	"held": ["held"],
	"home": ["home"],
	"trap": ["trap"],
	"breakaway": ["breakaway"],                                   # the 90 seconds she takes to die
	"homecoming": ["homecoming"],
	# the same chapter against the Concord
	"lanes_light": ["lanes_0", "lanes_vharr", "lanes_lantern", "lanes_oruun"],
	"accord": ["accord_war", "accord_turn"],
	"vault": ["vault_0", "vault_1", "vault_2"],                   # a lock each
	"holt": ["holt_war", "holt_doors", "holt_light"],             # her three phases
	"file": ["file"],
	"beacon": ["beacon"],
	# and against the Clans
	"lanes_hands": ["lanes_0", "lanes_lantern", "lanes_vharr", "lanes_oruun"],
	"round": ["round"],
	"thunder": ["thunder_war", "thunder_turn"],
	"dock": ["dock_0", "dock_1", "dock_2"],                       # a chain each
	"kell": ["kell_hammer", "kell_pour", "kell_names"],           # her three phases
	"helm": ["helm"],
	"shares": ["shares"],
	"house": ["house_0", "house_1"],                              # the casino's band; stage 1: you won big (casino_deck.gd)
}
const ADD := ["lanes", "heart", "sketh", "lanes_light", "vault", "holt", "lanes_hands", "dock", "kell", "house"]      # stage n plays parts 0 to n together; the others change from one to the next
const STAGED := ["lanes", "eve", "crown", "heart", "sketh", "held", "home", "trap", "breakaway", "homecoming", "lanes_light", "accord", "vault", "holt", "file", "beacon", "lanes_hands", "round", "thunder", "dock", "kell", "helm", "shares", "house"]
const ONCE := ["home", "trap", "breakaway", "homecoming", "beacon", "shares"]     # played through once, then silence
const NO_REST := ["brood", "escape", "choice", "hunters"]
## Three locked loops each, like THEMES.
const MISSIONS := ["followed", "runner", "rooflines", "cold", "pressure", "line", "game"]
## The bosses' tune: the same three loops, with one more on their own instrument (bosses.gd TABLE).
const BOSSES := ["ivy", "dax", "tinman", "vesna", "king", "keeper", "malo", "vale", "marshal", "greenwing", "thorn", "warden", "doukas"]
## A bed from audio.gd that also plays as a record: its file, and how loud.
const BEDS := {"lounge": ["res://assets/music/theme_station.ogg", -3.5]}
## A calm loop for each family of biomes (biomes.gd LANDS).
const LANDS := {
	"green": ["meadow", "woodland", "savanna", "marsh", "beach", "jungle", "oasis"], "desert": ["desert", "badlands", "ironwood", "crags"],
	"fire": ["ashland", "emberwood", "fungal", "mire"], "ice": ["snowfield", "taiga", "tundra"], "glass": ["crystal", "glowwild"], "airless": ["barrens", "hollows"]}
## Whose job plays what: by contract type first, then by the kind of place
## (site_layout.gd themes, wilds.gd kinds). A safe chamber has no music.
const JOB_MUSIC := {"tail": "followed", "witness": "followed", "chase": "runner", "rooftop": "rooflines", "afterhours": "rooflines", "defend": "line", "raid_defend": "line", "settle": "line", "convoy": "line", "ride": "line", "assault": "line", "fallen": "line", "icebreak": "line", "hunt": "game", "beam": ""}
const SITE_MUSIC := {"derelict": "cold", "cave": "cold", "prison": "cold", "hulk": "cold", "refinery": "pressure", "nest": "cold", "facility": "pressure", "bunker": "pressure", "outpost": "line"}
const OVER := ["you", "escape", "hunters", "runner", "line", "game"]     # these take over a fight that is already playing
const LAST_LEGS := 0.35        # a boss's health when their music goes to full force
const BIG_GAME := 240.0        # health of an animal that gets the full force
const GAME_R := 620.0          # one this close, and hunting you
const CityForm := preload("res://src/planets/city_form.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const MusicFiles := preload("res://src/core/music_files.gd")
const DB := -1.5
const OFF := -60.0
const UP := 1.4                # heat gained a second
const DOWN := 0.35             # ... and lost
const HOLD := 6.0              # s a fight's music lasts after the last threat
const FADE := 2.5              # s from one theme to the next in peace
const FADE_WAR := 0.8          # ... and into a fight
const PLAYS := 2               # times a theme plays in peace before it rests
const REST := 70.0             # s of rest
const FAR_R := 1700.0          # hostiles this close are trouble (COMBAT_R is a fight)
const FOOT_R := 520.0          # ... on foot, one who has not seen you
const POLL := 0.25
const FOES := {"rust": "rust", "husk": "vharr", "guard": "concord"}      # ground.gd FOES

var g
var au
var players := {}              # theme -> AudioStreamPlayer
var mix := {}                  # theme -> 0..1
var theme := ""                # the one leading ("" = the beds)
var heat := 0.0
var want := 0.0
var hold := 0.0
var foe := ""                  # whose fight it is, kept through a lull
var rest := 0.0
var played := 0.0              # s of peace this theme has had
var home := ""                 # whose place you are in
var turn := 0                  # in open space your theme and the owner's take turns
var poll := 0.0
var calls := {}                # sting -> stream
var files                      # music_files.gd: the web build fetches its music as you play
var late := ""                 # a sting whose file is still on its way
var late_t := 0.0
var caller: AudioStreamPlayer
var call_t := 0.0              # s left of the sting
var last_call := ""
var on_stage := ""             # a scene has the music (stage())
var stage_n := 0.0             # which of its parts, gliding to stage_to
var stage_to := 0
var stage_at := 0.0            # where in it to start
var stage_in: Array = []       # the game, place and rooms it belongs to
var disc := {}                 # what your record player or a bar's jukebox plays (discs.gd DISCS), or {}
var duck := 1.0                # the themes stand back for a sting

func _init(audio):
	au = audio
	g = audio.g
	for k in THEMES + STORY.keys() + MISSIONS + BOSSES.map(func(b): return "named_" + b) + LANDS.keys().map(func(l): return "land_" + l) + CityForm.FORMS.keys().map(func(c): return "city_" + c):
		mix[k] = 0.0
	for k in BEDS:
		mix[k] = 0.0

## The files of a piece's parts.
static func files_of(k: String) -> Array:
	if BEDS.has(k):
		return []                 # not one of the score's: always in the game
	if STORY.has(k):
		return STORY[k]
	if k.begins_with("named_"):
		return ["named_calm", "named_war", "named_peak", k]
	if ground_piece(k):
		return [k]
	return PARTS.map(func(q): return "%s_%s" % [k, q])

static func ground_piece(k: String) -> bool:
	return k.begins_with("land_") or k.begins_with("city_")

func _ready():
	caller = player()
	if g.get("bus") != null:
		g.bus.contract.connect(on_contract)
	files = MusicFiles.new()
	add_child(files)
	files.start(all_files())
	if not files.away:
		for k in STINGS:
			if ResourceLoader.exists(DIR + "sting_%s.ogg" % k):
				_call(k)

## Every file of the score, the ones you hear first or most at the front.
func all_files() -> Array:
	var out: Array = files_of("you") + STINGS.map(func(k): return "sting_" + k)
	for k in mix:
		for f in files_of(k):
			if not f in out:
				out.append(f)
	return out

## The stream of a sting, or null while it is on its way.
func _call(k: String) -> AudioStream:
	if not calls.has(k) and files.ready(["sting_" + k]):
		calls[k] = files.stream("sting_" + k)
	return calls.get(k)

## Can this theme play? (asks for it if its files have not come yet)
func here(k: String) -> bool:
	return players.has(k) or files.ready(files_of(k))

## A music player. Streamed, never a web "sample": those would unpack every
## track into memory, and can't be locked together or filtered.
static func voice() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	return p

func player() -> AudioStreamPlayer:
	var p := voice()
	add_child(p)
	return p

## The player of a theme, loaded the first time it is wanted. Ask here() first.
func theme_player(k: String) -> AudioStreamPlayer:
	if not players.has(k):
		var s := AudioStreamSynchronized.new()
		var names := files_of(k)
		s.stream_count = names.size()
		if BEDS.has(k):
			s.stream_count = 1
			var bed = load(BEDS[k][0])
			bed.loop = true
			s.set_sync_stream(0, bed)
		for i in range(names.size()):
			var o = files.stream(names[i])
			o.loop = not k in ONCE
			s.set_sync_stream(i, o)
		var p := player()
		p.stream = s
		players[k] = p
	return players[k]

func reset():
	theme = ""
	heat = 0.0
	want = 0.0
	hold = 0.0
	foe = ""
	rest = 0.0
	played = 0.0
	home = ""
	turn = 0
	poll = 0.0
	call_t = 0.0
	duck = 1.0
	on_stage = ""
	disc = {}
	for k in mix:
		mix[k] = 0.0
	for k in players:
		players[k].stop()

# ------------------------------------------------------ what is happening

## Whose music a warship brings.
static func theme_of(s: Dictionary) -> String:
	if s.get("police", false):
		return "concord"
	if s.get("outlaw", false) or str(s.get("crew", "")) in ["pirate", "hunter"]:
		return "outlaw"
	return faction_theme(str(s.get("fac", "")))

static func faction_theme(f: String) -> String:
	return f if f in ["concord", "vharr", "rust", "oruun"] else ("outlaw" if f in ["outlaw", "pirate", "syndicate"] else "")

## {heat, foe}: how hot it is where you are and whose fight it is.
func read() -> Dictionary:
	if g.S.is_empty():
		return {"heat": 0.0, "foe": ""}
	if g.exchange.inside():
		# aboard a mothership that is coming apart
		return {"heat": 3.0, "foe": "you"} if g.msiege.countdown() >= 0.0 else {"heat": 0.0, "foe": ""}
	if g.scenes.in_mode():
		return on_foot(g.scenes.get("mode_node"))
	return in_space()

func in_space() -> Dictionary:
	var out := {"heat": 0.0, "foe": ""}
	if g.deep.inside():                                        # a giant fought in your ship
		var b = g.deep.w
		if b.on_way():
			return {"heat": 1.0, "foe": "cold"}
		if b.stage != "fight":
			return {"heat": 0.0, "foe": ""}
		return {"heat": 3.0 if b.p == 2 else 2.0, "foe": "game"}
	var wi := int(g.S.current)
	var c := cue_space(wi)
	var near := 1.0e18
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("disabled", false) or not g.combat.foe_of_player(o):
			continue
		var d := (o.p as Vector2).distance_squared_to(g.S.player)
		if d < near:
			near = d
			out.foe = theme_of(o)
	if au.combat_now():
		out.heat = 2.0
	elif near < FAR_R * FAR_R:
		out.heat = 1.0
	else:
		out.foe = ""
	if c != "" and float(out.heat) >= 2.0:
		return {"heat": 3.0, "foe": c}
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or int(e.wi) != wi or str(e.bt.over) != "":
		return out
	out.heat = maxf(1.0, float(out.heat))
	out.foe = faction_theme(str(e.foe)) if e.joined else str(out.foe)
	if float(out.heat) >= 2.0 and int(e.bt.ph) >= 2:
		out.heat = 3.0
	for side in [str(e.att), str(e.def)]:
		if g.titans.bare(e, side) or g.msiege.failing(e, side):
			out.heat = 3.0
			if e.joined and side == str(e.foe):
				out.foe = "you"             # one more run and it is yours
	return out

## Any scene with enemies on foot (derelict.gd and what extends it). Someone
## lying in wait is not given away.
func on_foot(room) -> Dictionary:
	var out := {"heat": 0.0, "foe": ""}
	if room == null or not is_instance_valid(room) or not "enemies" in room:
		return out
	if "bout" in room and "rivals" in room:                    # pit_fight.gd
		return {"heat": 3.0 if str(room.bout) == "fight" else 1.0, "foe": "outlaw"}
	if "fuse" in room and "squads" in room and not "way_out" in room:      # warbase_raid.gd
		if float(room.fuse) >= 0.0:
			return {"heat": 3.0, "foe": "escape"}
		return {"heat": 2.0 if room.alarm else 0.0, "foe": "brood" if room.alarm else ""}
	var me: Vector2 = room.player.p
	var piece := site_piece(room)
	var boss := {}
	var runs := false
	for e in room.enemies:
		if e.dead:
			continue
		var h := 0.0
		if str(e.state) == "fight":
			h = 2.0
			if str(e.get("named", "")) in BOSSES and not e.get("surrendered", false):
				boss = e
			runs = runs or e.get("vip", false) or e.get("runner", false)
		elif str(e.state) == "patrol" and me.distance_to(e.p) < FOOT_R:
			h = 1.0
		out.heat = maxf(float(out.heat), h)
	if not boss.is_empty():
		var h: float = room.duel.heat() if boss.has("duel") and "duel" in room else (3.0 if float(boss.hp) < float(boss.max_hp) * LAST_LEGS else 2.0)
		return {"heat": h, "foe": "named_" + str(boss.named)}
	if "fin" in room and not (room.fin as Dictionary).is_empty():
		out.heat = 3.0
	var fight := float(out.heat) >= 2.0
	if float(out.heat) > 0.0:
		var m = room.get("mission")
		if m is Dictionary:
			out.foe = faction_theme(str(m.get("fac", "")))
			if str(out.foe) == "":
				out.foe = str(FOES.get(str(m.get("foe", "")), "outlaw"))
		else:
			out.foe = "outlaw"
	if runs:
		return {"heat": 3.0, "foe": "runner"}       # someone is making for the way out
	if last_wave(room):
		return {"heat": 3.0, "foe": "line"}
	if not fight:
		var beast := stalked(room)
		if beast > 0.0:
			return {"heat": beast, "foe": "game"}
	if piece in MISSIONS:
		var raised := float(room.get("music_heat")) if "music_heat" in room else 0.0
		if "sec" in room and bool(room.sec.get("alarm", false)):
			raised = maxf(raised, 2.0)
		if raised > float(out.heat):
			out.heat = raised
		if float(out.heat) > 0.0 and (not fight or str(out.foe) == "outlaw"):
			out.foe = piece
			if fight and piece == "cold":
				out.heat = 3.0          # its middle part is only a drum a long way off
	return out

## The last wave of a defence is on you.
static func last_wave(room) -> bool:
	var o = room.get("objective")
	return o is Dictionary and str(o.get("kind", "")) == "defend" and int(o.get("wave", 0)) > 0 and int(o.wave) >= int(o.get("waves", 99)) and not bool(o.get("done", false)) and room.enemies.any(func(e): return not e.dead)

## An animal is hunting you on a planet: 2, or 3 for a big one.
static func stalked(room) -> float:
	var fa = room.get("fauna")
	if fa == null or fa.get("hunt") == null:
		return 0.0
	var h := 0.0
	for a in fa.beasts:
		if a.has("hp") and a.temper == "hunter" and not a.st in ["calm", "leave"] and (a.p as Vector2).distance_to(room.player.p) < GAME_R:
			h = maxf(h, 3.0 if a.get("alpha", false) or float(a.max) >= BIG_GAME else 2.0)
	return h

## The music of an on-foot scene: its job's, else the ground's ("" for none).
static func site_piece(room) -> String:
	if not "enemies" in room or bool(room.get("ship_mode")):
		return ""
	var land: bool = "contract" in room and "site" in room
	if land and room.get("giant") != null and room.giant.has_method("piece"):
		return room.giant.piece()     # a story's scene round a giant beast
	var m = room.get("contract") if land else room.get("mission")
	if m is Dictionary:
		var k := str(m.get("music", JOB_MUSIC.get(str(m.get("type", "")), "-")))
		if k != "-":
			return k
	if not land:
		var p = room.get("plan")
		return str(SITE_MUSIC.get(str(p.get("theme", "")), "")) if p is Dictionary else ""
	var o = room.get("objective")
	if o is Dictionary and bool(o.get("raid", false)):
		return "line"                 # they came for your land
	var kind := str(room.map.get("kind", room.site.get("kind", "")))
	if kind == "city":
		return "city_" + CityForm.form_of(room.site)
	if kind in ["cave", "bunker"]:
		return str(SITE_MUSIC[kind])
	return land_piece(Biomes.key_of(room.site))

static func land_piece(biome: String) -> String:
	for k in LANDS:
		if biome in LANDS[k]:
			return "land_" + k
	return ""

## A fight of the story's with music of its own: running shells in to the
## Steadfast Accord, and the pack that came for the song.
func cue_space(wi: int) -> String:
	for s in g.S.worlds[wi].get("warships", []):
		if s.has("wjob"):
			for o in g.S.contracts.active:
				if int(o.id) == int(s.wjob) and g.story.is_story(o) and str(o.kind) == "supply":
					return faction_theme(str(o.faction))
	for o in g.S.contracts.active:
		if str(o.get("story", "")) == "the_hunt" and str(o.get("kind", "")) == "jumpers" and int(o.get("planet", -1)) == wi and not g.jobs.target_ship(o).is_empty():
			return "hunters"
	return ""

## A quiet moment of the story's: the war you are about to choose, and the
## rounds of The Hunt aboard the motherships.
func cue() -> String:
	if g.ui != null and g.ui.modal.visible and choosing():
		return "choice"
	var id: String = g.msiege.on_deck()
	if id == "":
		return ""
	var o: Dictionary = g.story.round_at(id)
	if o.is_empty() or str(o.get("story", "")) != "the_hunt":
		return ""
	return str({"ship:concord": "song", "ship:rust": "moot", "base:vharr": "brood"}.get(id, ""))

## The card that is up asks who you go to war with.
func choosing() -> bool:
	var q: Dictionary = g.story.waiting()
	return not q.is_empty() and (q.options as Array).any(func(b): return b.has("war"))

## Whose place this is: "" where the beds play alone.
func place_theme() -> String:
	if g.S.is_empty():
		return ""
	var c := cue()
	if c != "":
		return c
	var si: int = g.db.system_of(int(g.S.current))
	var ex = g.exchange
	if ex.inside():
		if ex.node == null:
			return home
		var chosen: Dictionary = g.discs.on_air()
		if not chosen.is_empty():
			return str(chosen.piece)      # your record player, or a bar's jukebox
		var o: Dictionary = ex.node.opts if "opts" in ex.node else {}
		if str(o.get("mother", "")) != "":
			return faction_theme(g.reputation.aboard())
		if str(o.get("lair", "")) != "":
			return "outlaw"
		if ex.node.scene_file_path in [ex.QUARTER, ex.FERMATA]:
			return "oruun"
		if bool(o.get("home", false)):
			return "you"
		if si == g.universe.outlaw_si():
			return "outlaw"
		var f := faction_theme(g.reputation.station_faction(si))
		return f if f != "" else "you"
	if g.scenes.in_mode():
		if str(g.scenes.mode) == "sales_hall":
			return faction_theme(g.reputation.station_faction(si))
		var room = g.scenes.get("mode_node")
		if room != null and is_instance_valid(room) and "fuse" in room and "squads" in room and not "way_out" in room:
			return "brood"
		return site_piece(room) if room != null and is_instance_valid(room) else ""
	return "space"

## The theme for now: a fight's first, then the place's.
func cast() -> String:
	if heat > 0.0 and foe != "":
		return foe
	if home == "space":
		return space_theme()
	if ground_piece(home) and turn % 2 == 1:
		var room = g.sites.scene()
		var own := faction_theme(str(room.site.get("faction", ""))) if room != null and is_instance_valid(room) else ""
		return own if own != "" else home
	return home

## In open space: near a mothership hers, else yours and the owner's by turns.
func space_theme() -> String:
	var wi := int(g.S.current)
	for m in g.mothers.here(wi):
		if (m.p as Vector2).distance_to(g.S.player) < g.mothers.REACH * 2.0:
			return faction_theme(str(m.fac))
	if g.fermata.here(wi) and g.fermata.pos().distance_to(g.S.player) < g.fermata.REACH * 2.0:
		return "oruun"
	if g.dens.gloom() > 0.3:
		return "outlaw"
	var si: int = g.db.system_of(wi)
	var own := "outlaw" if si == g.universe.outlaw_si() else faction_theme(g.galaxy.owner(si))
	return "you" if turn % 2 == 0 or own == "" else own

# --------------------------------------------------------------- running

## How far the beds stand back, 0..1.
func lead() -> float:
	var m := 0.0
	for k in mix:
		m = maxf(m, float(mix[k]))
	return maxf(m, 1.0 - duck)

## How loud each part is at a heat: [calm, war, peak].
static func parts(h: float) -> Array:
	return [1.0 - 0.75 * clampf(h - 1.0, 0.0, 1.0), 0.3 * clampf(h, 0.0, 1.0) + 0.7 * clampf(h - 1.0, 0.0, 1.0), clampf(h - 2.0, 0.0, 1.0)]

## A scene takes the music: piece k of STORY, at stage n of its parts. Call it
## again with another n to move on, and with "" to give the music back (leaving
## the place does that too). from:
## seconds into it, for one that keeps time with a countdown.
func stage(k: String, n := 0, from := 0.0):
	if k != on_stage:
		on_stage = k if STORY.has(k) else ""
		stage_n = float(n)
		stage_at = from
		rest = 0.0
		if on_stage != "" and float(mix[on_stage]) > 0.0:
			mix[on_stage] = 0.0
			_sound(on_stage)          # from the top
	stage_to = n
	stage_in = _where()

func _where() -> Array:
	return [g.S, int(g.S.current), g.scenes.get("mode_node"), g.exchange.node]

## Whoever staged it is gone (you left, died or loaded a save), or it is over.
func _left() -> bool:
	var now := _where()
	if not is_same(now[0], stage_in[0]) or now[1] != stage_in[1] or not is_same(now[2], stage_in[2]) or not is_same(now[3], stage_in[3]):
		return true
	return on_stage in ONCE and players.has(on_stage) and players[on_stage].has_meta("done") and not players[on_stage].playing

## How loud each of a staged piece's parts is.
static func layers(k: String, n: float, count: int) -> Array:
	return range(count).map(func(i): return clampf(n - i + 1.0, 0.0, 1.0) if k in ADD else clampf(1.0 - absf(n - i), 0.0, 1.0))

func step(dt: float):
	late_t -= dt
	if late != "" and (late_t <= 0.0 or _call(late) != null):
		if late_t > 0.0:
			sting(late)
		late = ""
	if on_stage != "" and _left():
		stage("")
	if on_stage != "":
		call_t = maxf(0.0, call_t - dt)
		duck = move_toward(duck, 0.25 if call_t > 1.5 else 1.0, dt * 3.0)
		stage_n = move_toward(stage_n, float(stage_to), dt / 1.5)
		theme = on_stage
		heat = 0.0
		hold = 0.0
		var come := here(on_stage)
		if not come and on_stage in ONCE:
			stage_at += dt          # it keeps time with the scene, so it comes in where it should be by then
		for k in mix:
			mix[k] = move_toward(float(mix[k]), 1.0 if come and k == on_stage else 0.0, dt / FADE_WAR)
			_sound(k)
		return
	call_t = maxf(0.0, call_t - dt)
	duck = move_toward(duck, 0.25 if call_t > 1.5 else 1.0, dt * 3.0)
	poll -= dt
	if poll <= 0.0:
		poll = POLL
		look(read(), place_theme())
	hold = maxf(0.0, hold - dt)
	var to := maxf(want, minf(heat, 1.0) if hold > 0.0 else 0.0)
	if hold > 0.0 and heat >= 2.0:
		to = maxf(to, 2.0)
	heat = move_toward(heat, to, dt * (UP if to > heat else DOWN))
	if heat <= 0.0:
		foe = ""
	rest = maxf(0.0, rest - dt)
	var now := cast()
	if now != theme and (heat > 0.0 or rest <= 0.0 or now == ""):
		theme = now
		played = 0.0
	if heat > 0.0:
		rest = 0.0
		played = 0.0
	elif theme != "" and theme == str(disc.get("piece", "")):
		rest = 0.0                # a record plays on, and is told when it is over
		if here(theme):
			played += dt
			if played >= length(theme) - FADE:
				played = 0.0
				g.discs.ended()
	elif theme != "" and rest <= 0.0 and not theme in NO_REST and not theme in MISSIONS and here(theme):
		played += dt
		if played >= length(theme) * PLAYS - FADE:
			rest = REST
			played = 0.0
			turn += 1
	var on := theme if rest <= 0.0 else ""
	if on != "" and not here(on):
		on = ""                   # the beds play on until it comes
	var war := heat >= 1.0
	for k in mix:
		mix[k] = move_toward(float(mix[k]), 1.0 if k == on else 0.0, dt / (FADE_WAR if war else FADE))
		_sound(k)

## New facts, a few times a second.
func look(r: Dictionary, place: String):
	want = float(r.heat)
	if want >= 1.0:
		# one fight, one theme: a mixed crowd doesn't make it jump about
		if str(r.foe) != "" and (foe == "" or str(r.foe) in OVER or str(r.foe).begins_with("named_") or (want >= 2.0 and hold <= 0.0)):
			if str(r.foe).begins_with("named_") and foe != str(r.foe):
				sting("boss")
			foe = str(r.foe)
		if want >= 2.0:
			hold = HOLD
	disc = g.discs.on_air()
	if place != home:
		home = place
		rest = 0.0                # somewhere new: its music starts at once
		turn = 0

func length(k: String) -> float:
	return theme_player(k).stream.get_length()

func _sound(k: String):
	var m := float(mix[k])
	if m <= 0.0:
		if players.has(k):
			if players[k].has_meta("done"):
				players[k].remove_meta("done")
			if players[k].playing:
				players[k].stop()
		return
	var p := theme_player(k)
	if k == on_stage:
		if not p.playing and not (k in ONCE and p.has_meta("done")):
			p.play(clampf(stage_at, 0.0, length(k) - 0.1))
			p.set_meta("done", true)
	elif not p.playing and not k in ONCE:
		# the escape ends when the charges do, however late you hear it
		var room = g.scenes.get("mode_node") if k == "escape" else null
		p.play(clampf(length(k) - float(room.fuse), 0.0, length(k) - 1.0) if room != null and "fuse" in room and float(room.fuse) >= 0.0 else 0.0)
	p.volume_db = (float(BEDS[k][1]) if BEDS.has(k) else DB) + au.lin(sin(m * PI * 0.5) * duck)
	var spun := k == str(disc.get("piece", "")) and k != on_stage
	if k in STAGED and k != on_stage and not spun:
		return                    # on its way out, as it was
	var v := layers(k, stage_n, p.stream.stream_count) if k == on_stage else parts(heat)
	if spun:
		v = layers(k, float(disc.loud), p.stream.stream_count) if STORY.has(k) else parts(float(disc.loud))
	for i in range(p.stream.stream_count):
		p.stream.set_sync_stream_volume(i, maxf(OFF, au.lin(float(v[i]) if p.stream.stream_count > 1 and i < v.size() else 1.0)))

## One of STINGS over the music, which stands back for it.
func sting(k: String):
	if _call(k) == null:
		if files.away and k in STINGS:
			late = k
			late_t = 3.0
		return
	if (call_t > 3.0 and last_call == k):
		return
	last_call = k
	call_t = calls[k].get_length()
	caller.stream = calls[k]
	caller.play()

## A job ended: a short call, unless another is playing or a scene has the music.
func job(ok: bool):
	if call_t <= 0.0 and on_stage == "":
		sting("done" if ok else "lost")

func on_contract(info: Dictionary):
	if str(info.get("state", "")) in ["done", "failed"] and not info.get("hidden", false):
		job(str(info.state) == "done" or bool(info.get("paid", false)))
