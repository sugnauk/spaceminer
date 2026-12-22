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
## sting() plays one of the seven-second calls over everything.
## The state is plain numbers, so tests read it with no sound device.

const DIR := "res://assets/music/score/"
const THEMES := ["you", "concord", "vharr", "rust", "oruun", "outlaw"]
const PARTS := ["calm", "war", "peak"]
const STINGS := ["concord", "vharr", "rust", "oruun", "outlaw", "you", "city", "victory", "defeat", "titan", "war_vharr", "war_concord", "war_rust"]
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
}
const ADD := ["lanes", "heart", "sketh"]      # stage n plays parts 0 to n together; the others change from one to the next
const STAGED := ["lanes", "eve", "crown", "heart", "sketh", "held", "home", "trap", "breakaway", "homecoming"]
const ONCE := ["home", "trap", "breakaway", "homecoming"]     # played through once, then silence
const NO_REST := ["brood", "escape", "choice", "hunters"]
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
var caller: AudioStreamPlayer
var call_t := 0.0              # s left of the sting
var last_call := ""
var on_stage := ""             # a scene has the music (stage())
var stage_n := 0.0             # which of its parts, gliding to stage_to
var stage_to := 0
var stage_at := 0.0            # where in it to start
var stage_in: Array = []       # the game, place and rooms it belongs to
var duck := 1.0                # the themes stand back for a sting

func _init(audio):
	au = audio
	g = audio.g
	for k in THEMES + STORY.keys():
		mix[k] = 0.0

func _ready():
	caller = player()
	for k in STINGS:
		var path := DIR + "sting_%s.ogg" % k
		if ResourceLoader.exists(path):
			calls[k] = load(path)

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

## The player of a theme, loaded the first time it is wanted.
func theme_player(k: String) -> AudioStreamPlayer:
	if not players.has(k):
		var s := AudioStreamSynchronized.new()
		var files: Array = STORY.get(k, PARTS.map(func(q): return "%s_%s" % [k, q]))
		s.stream_count = files.size()
		for i in range(files.size()):
			var o = load(DIR + "%s.ogg" % files[i])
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
	if "fuse" in room and "squads" in room:      # warbase_raid.gd
		if float(room.fuse) >= 0.0:
			return {"heat": 3.0, "foe": "escape"}
		return {"heat": 2.0 if room.alarm else 0.0, "foe": "brood" if room.alarm else ""}
	var me: Vector2 = room.player.p
	for e in room.enemies:
		if e.dead:
			continue
		var h := 0.0
		if str(e.state) == "fight":
			h = 2.0
		elif str(e.state) == "patrol" and me.distance_to(e.p) < FOOT_R:
			h = 1.0
		out.heat = maxf(float(out.heat), h)
	if "fin" in room and not (room.fin as Dictionary).is_empty():
		out.heat = 3.0
	if float(out.heat) > 0.0:
		var m = room.get("mission")
		if m is Dictionary:
			out.foe = faction_theme(str(m.get("fac", "")))
			if str(out.foe) == "":
				out.foe = str(FOES.get(str(m.get("foe", "")), "outlaw"))
		else:
			out.foe = "outlaw"
	return out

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

## Whose place this is: "" where the beds play alone (derelicts, bunkers and
## other sites that are meant to be lonely).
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
		var o: Dictionary = ex.node.opts if "opts" in ex.node else {}
		if str(o.get("mother", "")) != "":
			return faction_theme(g.reputation.aboard())
		if ex.node.scene_file_path == ex.QUARTER:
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
		if room != null and is_instance_valid(room) and "fuse" in room and "squads" in room:
			return "brood"
		room = g.sites.scene()
		if room != null and is_instance_valid(room):
			return faction_theme(str(room.site.get("faction", "")))
		return ""
	return "space"

## The theme for now: a fight's first, then the place's.
func cast() -> String:
	if heat > 0.0 and foe != "":
		return foe
	if home == "space":
		return space_theme()
	return home

## In open space: near a mothership hers, else yours and the owner's by turns.
func space_theme() -> String:
	var wi := int(g.S.current)
	for m in g.mothers.here(wi):
		if (m.p as Vector2).distance_to(g.S.player) < g.mothers.REACH * 2.0:
			return faction_theme(str(m.fac))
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
	if on_stage != "" and _left():
		stage("")
	if on_stage != "":
		call_t = maxf(0.0, call_t - dt)
		duck = move_toward(duck, 0.25 if call_t > 1.5 else 1.0, dt * 3.0)
		stage_n = move_toward(stage_n, float(stage_to), dt / 1.5)
		theme = on_stage
		heat = 0.0
		hold = 0.0
		for k in mix:
			mix[k] = move_toward(float(mix[k]), 1.0 if k == on_stage else 0.0, dt / FADE_WAR)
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
	elif theme != "" and rest <= 0.0 and not theme in NO_REST:
		played += dt
		if played >= length(theme) * PLAYS - FADE:
			rest = REST
			played = 0.0
			turn += 1
	var on := theme if rest <= 0.0 else ""
	var war := heat >= 1.0
	for k in mix:
		mix[k] = move_toward(float(mix[k]), 1.0 if k == on else 0.0, dt / (FADE_WAR if war else FADE))
		_sound(k)

## New facts, a few times a second.
func look(r: Dictionary, place: String):
	want = float(r.heat)
	if want >= 1.0:
		# one fight, one theme: a mixed crowd doesn't make it jump about
		if str(r.foe) != "" and (foe == "" or str(r.foe) in ["you", "escape", "hunters"] or (want >= 2.0 and hold <= 0.0)):
			foe = str(r.foe)
		if want >= 2.0:
			hold = HOLD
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
	p.volume_db = DB + au.lin(sin(m * PI * 0.5) * duck)
	if k in STAGED and k != on_stage:
		return                    # on its way out, as it was
	var v := layers(k, stage_n, p.stream.stream_count) if k == on_stage else parts(heat)
	for i in range(p.stream.stream_count):
		p.stream.set_sync_stream_volume(i, maxf(OFF, au.lin(float(v[i]) if p.stream.stream_count > 1 else 1.0)))

## One of STINGS over the music, which stands back for it.
func sting(k: String):
	if not calls.has(k) or (call_t > 3.0 and last_call == k):
		return
	last_call = k
	call_t = calls[k].get_length()
	caller.stream = calls[k]
	caller.play()
