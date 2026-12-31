extends RefCounted
## Mission briefings, objectives, bonus objectives and debriefs (missions
## pass 1, Dec 2026). Reached as g.brief. Star Citizen style: every space
## board job (jobs.gd kinds, conflict and story work built on them, and the
## old ore orders) reads as a contract from someone, with a short briefing,
## a live checklist of objectives and one optional bonus objective that pays
## extra. Finishing shows a debrief card: what you did, the pay and the
## bonus. Nothing here changes how a job is won or lost; the bonus only adds.
##
##   briefing(o)    the contractor's paragraph and sign-off
##   objectives(o)  [{text, state}] state: done, now, todo, or for the bonus
##                  line bonus (still open), met, missed
##   now_text(o)    the current step, for the HUD tracker
##   bonus          rolled by jobs.make() into o.bonus ("fast", "hull",
##                  "all", "unseen"); par time set on accept (o.t0, o.par);
##                  jobs.step() keeps o.hull_min; economy.complete() pays it
##
## State lives on the contract dicts, so old saves need nothing: a job
## taken before this has no bonus and reads the same otherwise.

var g

const BONUS_PAY := 0.25         # a met bonus objective adds this share of the pay
const HULL_LINE := 0.5          # "keep your hull above half"
const PAR_SLACK := 1.6          # par time = the job's minutes x travel x this
## Bonus objectives each kind can roll.
const POOLS := {
	"extract": ["fast", "hull"], "jumpers": ["hull", "fast"], "salvage": ["fast", "hull"],
	"prospect": ["fast"], "combat": ["hull", "fast"], "convoy": ["all", "hull"], "blockade": ["unseen", "hull"],
	"patrol": ["fast", "hull"], "plunder": ["hull", "fast"], "repair": ["fast", "hull"], "satheft": ["ghost", "fast"], "rivallab": ["hull", "fast"], "prize": ["fast", "hull"], "lift": ["ghost", "fast"],
	"bells": ["fast"], "choir": ["hull"], "hush": ["fast", "hull"], "tune": ["fast", "hull"],
	"sow": ["fast"], "rounds": ["hull"], "herd": ["fast", "hull"], "blight": ["hull"],
	"freight": ["hull", "train"],
	"cradle": ["hull"], "pitch": ["hull"], "verse": ["hull"], "iron": ["fast", "hull"], "feed": ["fast", "hull"], "proof": ["hull"],
	"attune": ["fast"], "vigil": ["hull"],
	"fguests": ["fast"], "ffetch": ["fast"], "flights": ["fast"], "farrive": ["hull"],
}
const BONUS_TEXT := {
	"fast": "Bonus: finish within %d min", "hull": "Bonus: keep your hull above half",
	"all": "Bonus: every freighter gets through", "unseen": "Bonus: reach the outpost unseen",
	"train": "Bonus: bring in every container",
	"ghost": "Bonus: finish before the patrol sees you",
}

## Contractor lines per kind; %s fields are filled by _fields().
const LINES := {
	"extract": [
		"Our survey drones flagged a prize rock of {ore} out in {place}. We need {n} units of it cut and handed in before somebody else stakes it.",
		"There's a fat seam of {ore} in a loose rock at {place}. Break it, haul {n} units home, and the contract's yours.",
	],
	"jumpers": [
		"{target} and their claim-jumpers are camped off {place}, preying on anyone who mines there. Drive them off: disabled or destroyed, we don't mind which.",
		"We've a price on {target}. Last seen on the rim of {place} with a {cls}. Put them down and the bounty's paid on the spot.",
	],
	"salvage": [
		"A wrecked {hull} is drifting at {place}. Hold over it long enough to strip what's worth saving. Watch for anyone else with the same idea.",
		"We lost a {hull} out at {place}. The crew got out; the parts didn't. Strip the wreck and keep a share.",
	],
	"sweep": [
		"There's a dead satellite and {sweep} loose pieces of wreckage in the lanes off {place}, and our haulers keep dodging them. Take a ship with a hold, cut the lot up with your salvage beam and keep what you reclaim.",
		"Something broke up off the rim of {place} and nobody's cleaned it up. Hold fire near each piece until it's gone. The scrap's yours on top of the pay.",
	],
	"prospect": [
		"Long-range scans picked up a signal at {place} we can't make sense of. Fly out and get a proper reading.",
		"There's something at {place} worth charting. Get close enough for a clean scan and send it back to us.",
	],
	"combat": [
		"A raider band has set up camp at {place}. They hit our haulers twice this week. Clear the whole group out.",
		"Raiders at {place}, led by {target}. We want every one of them gone, not just chased off.",
	],
	"patrol": [
		"Two of ours are going out to {place} to check ships, and they're short a third. {n} on the list. Pull up beside each one, let the scanner read its hold, and stop anything that runs.",
		"Somebody is moving contraband past {place} in honest-looking hulls. Fly with our patrol and have a look inside {n} of them. Most people have nothing to hide.",
	],
	"freight": [
		"We have containers of {cargo} standing in the yard at {place} and no tug to pull them. Hook up as many as your ship can tow. You're paid for each one that gets there.",
		"Long train, short trip: {cargo}, out of {place}. Take the turns wide and mind your tail. Pirates like the last container best.",
	],
	"plunder": [
		"Convoy off {place}, {n} fat freighters and an escort that thinks it's enough. We need one more gun. Stop {need} of them before they jump. We split the haul.",
		"No names on the radio. {place}, {n} freighters. Shoot the engines, not the cargo. Your share's waiting at the Rock.",
	],
	"deep": [
		"There's a moon off {place} with a split in its side, and something in there eats light. The tunnels are narrow, so go in something small. Shoot where it glows, and don't be in front of it.",
		"Off {place}: a moon that breathes. It chewed those tunnels itself, so it knows them better than you do. Go in small, find the hollow, and don't let it get at the crystal.",
	],
	"fguests_song": [
		"{n} small ships, each with singers on it, each lost in a different way. They will sing at you while you help them aboard. Please do not join in until you have landed.",
	],
	"fguests_bloom": [
		"People have come a very long way for this, on {n} very small ships, and none of them will fit in our dock. Would you fetch them? They're lovely. They'll want to sit by the window.",
	],
	"ffetch_song": [
		"The boat with our bells was hit on the way in. The crew is safe and the bells are not. They are drifting by {place}. Catch them as you would catch something asleep.",
	],
	"ffetch_bloom": [
		"We've lost the seedlings! Not lost, exactly, they're right there off {place}, floating about in their trays. Go slowly, would you? They bruise.",
	],
	"flights_song": [
		"A lantern on every mark of the way in, so that the late ones can find us. Do not stop between them. A lantern left alone thinks that nobody is coming.",
	],
	"flights_bloom": [
		"I'd like flowers all the way in from the rim. They light up when somebody flies by, and they stay lit if they've got company. So, quickly, one after another. You'll see.",
	],
	"farrive_song": [
		"The rest of the choir is coming in by {place}, {n} ships of them, singing on an open channel. I asked them to stop. They sang louder. Pirates can hear it too.",
	],
	"farrive_bloom": [
		"{n} ships of growers, coming in by {place} with everything they own that's in flower. They've never been shot at. I'd like it to stay that way.",
	],
	"bells": [
		"Six glass bells for one of our ships off {place}. They were blown on this deck, and they do not travel well. Fly as if somebody were asleep in your hold.",
		"A crew off {place} has been singing without bells for a month, and it shows. Take them these. If one cracks you will hear it, and so will they.",
	],
	"choir": [
		"{n} of our skiffs are leaving from {place}. Pirates know what we carry and that we do not shoot first. Fly inside the song: it holds your hull together as well as it holds ours.",
		"The young ones want to go by {place} because the echo is good there. The pirates like the echo too. Stay close to them, please.",
	],
	"hush": [
		"One of our ships stopped singing off {place}. An Oruun ship does not stop singing. We have no beacon to give you, only this: go there, and listen.",
		"We lost their note off {place}, in the middle of a word. If they can still move their hands they will be dropping lamps behind them. Look for those.",
	],
	"tune": [
		"The lane chimes off {place} have gone flat. {n} of them. Ships drift when the lanes are out of tune, and then we are asked to find the ships.",
		"Chimes are simple. Each has one distance where it can hear you. Sit there, breathe with it, and it remembers its note. {n} of them, off {place}.",
	],
	"sow": [
		"{n} dead rocks off {place}. The seeds have wings, but they need a push: fly past close and fast and they do the rest. Come at it like you're late for something.",
		"There was a forest where you came from, I expect. Give these {n} a chance at one. Off {place}, close by, no slowing down.",
	],
	"rounds": [
		"{n} ships with sick aboard, off {place}, and one of me. Take the medicine round. I've put a clock on each, and I've been honest about them, so choose with your head.",
		"There's a fever on {n} ships off {place}. It isn't a bad one if you're quick. Hold beside each while the doses go over. Nobody dies of this, but some of them lose the season.",
	],
	"herd": [
		"{n} seed pods have got out of the nursery off {place}. They aren't clever and they aren't tame. They'll run from your ship, so be where you don't want them to go.",
		"Somebody left the nursery open off {place}. I'm not saying who. {n} pods. Get round behind them and walk them home, gently.",
	],
	"blight": [
		"There's blight drifting in on a garden off {place}. Shoot it before it lands. If you're out of time, fly into it: your shield burns it, and shields grow back.",
		"Five beds off {place}, eleven years in the ground, and a cloud of rot coming. {n} clots. Every bed you save is a bed.",
	],
	"cradle": [
		"A Corvane command ship died off {place} with one drone core still running in her. Pirates are cutting her up for the gold trim. We need the heart, and quickly.",
	],
	"pitch": [
		"Corvane has sent {n} drones to {place}, and one of ours will sit in the middle and listen. A drone only finds its note when somebody flies beside it as if they meant it. That is you.",
	],
	"verse": [
		"The first projector is on your ship. It has never been sung in anger. Two of theirs and two of ours are leaving from {place}, and there will be pirates. Do not be shy.",
	],
	"iron": [
		"Tidewright lost track of an old tug somewhere off {place}. Nobody wrote down where, they never thought anyone would ask. Find her, and keep the scavengers off while the graft goes in.",
	],
	"feed": [
		"The graft wants warmth, and there are {n} patches of good light off {place}. The tug will follow you like a calf. Go slowly, let it eat, and mind who's watching.",
	],
	"proof": [
		"They know. Of course they know, everybody knows, a tug that heals. She's off {place} and so are they. Don't mend her. Just buy her the time.",
	],
	"deep_nebula": [
		"There's a cloud off {place} with the bones of something in it, and another of the same swimming underneath. Go in along the ribs, in something small. Shoot the gold lamps on its sides when it's out of the cloud. They're all it has.",
		"Off {place}: old bones, bad lightning, and gold lights moving where nothing should be. Don't boost near the eels. When the cloud glows under you, move.",
	],
	"deep_ring": [
		"There's a black gap in the ice rings off {place}, and the thing that wore it clear is still going round. It never stops, so you fight it at full speed. Get into its wake, wait until it runs hot, and shoot the red vents while they're open.",
		"Off {place}: rings, ice, and something the length of a station doing laps. When it dives into a mountain, follow it down the hole before the hole freezes. When it turns round, find a gap you fit through and it doesn't.",
	],
	"deep_storm": [
		"There's a storm off {place} that has never moved, and something lives in the eye of it. It flies under you, so watch for its veil coming up. Shoot the gold veins in its wings, then its ribbons, then the heart.",
		"Off {place}: a wall of lightning, and clear air in the middle with a wing in it as wide as a dock. When it blows, fly into the wind. When light swells in the cloud under you, move, and then shoot it while it lies there.",
	],
	"deep_hole": [
		"There's a black hole off {place}, a small one, and something with a shell floating at the edge of it. The lights in that shell hold it up. Shoot the gold rooms until they go dark, and the hole does the rest. Stay out of the bright part yourself.",
		"Off {place}: a black hole, and blue lights next to it. When it pulls its head in, get out of its way. When the hole spits fire, dash through it. It lies over to fill its lamps, and that's your moment.",
	],
	"deep_sun": [
		"There's a lost star off {place}, no bigger than a moon, and something with four wings sitting in its light. The light will cook you, so fly in its shadow. That puts you right in front of its eyes, so shoot them out. Each one you put out tears a wing.",
		"Off {place}: a small star with something living in front of it. When it shuts its wings, the star is about to flare: get behind it. When it opens them again it's basking, and that's your moment. When it goes up before the star, watch its shadow: that's where it lands.",
	],
	"deep_grave": [
		"There's a fog bank off {place} full of dead ships, and the thing that killed them is still in it. It's a jellyfish, a very big one, and it fights with the wrecks it holds. Shoot the glowing lights on its arms and it drops them. Then use them: a dead ship stops a thrown one.",
		"Off {place}: wrecks, fog, and red lights that aren't a ship's. Every so often it opens its mouth and swallows all it can reach. Fly away from it as hard as you can. After that it's too full to move, and that's your moment.",
	],
	"deep_wound": [
		"There's a small moon off {place} with its crust split open, and a jellyfish sitting in the hole, drinking what's inside. Cut its glowing arms before its dome is full. If it does fill up, it runs over, and then the only safe place is right in under it.",
		"Off {place}: a moon that's coming apart. The thing on top of it does all its fighting with the ground, so when a crack runs at you, get off the line before it blows. When it settles down to drink it can't do much else, and that's when you cut.",
	],
	"deep_ram": [
		"There's an old whaling ground off {place}, and the one they never got is still in it. Bring something big, L class at least: it goes through anything smaller. Your nose guns won't reach what matters. Hold fire and your ship turns her side to it, and then every gun goes off at once. Shoot the stars that turn gold, one cluster on each side of it.",
		"Off {place}: whalers, all of them holed from the side, and what holed them. It charges straight, so be beside it when it does. Get a wreck between you and that brow and it will knock itself silly. That's your moment.",
	],
	"deep_squat": [
		"There's an old outlaw base dug into a rock off {place}, and the warship in its dock gets up and walks. A hermit crab wears it, a very big one. Bring L class or bigger. Its claws always face you, so go round to its side, hold fire, and put your guns into the holes in the deck where its back shows. There are two on each side.",
		"Off {place}: an outlaw base nobody runs any more, and something in the cave behind its dock, inside a warship. It backs in there and strikes out of the dark, so don't wait in front of it. When its big claw comes at you, be off the line, and it gets stuck in the deck. When it digs its legs in, get well away, because it's about to swing that ship.",
	],
	"rivallab": [
		"Somebody is cooking our recipes off {place}, badly, and calling it ours. {n} labs, a few hired guns. Burn all of it.",
		"There's a kitchen off {place} that isn't mine. {n} rigs tied to a tank. I would like it to stop existing.",
	],
	"prize": [
		"There's a ship called the {ship} going past {place}. I want it. Not the pieces, I can make pieces. Shoot the engines out and keep people off the tug.",
		"The {ship}, off {place}. Somebody's paid me for that exact hull. Put a hole through the bridge and I'll take the hole out of your money.",
	],
	"lift": [
		"The {ship} sits at a company mooring off {place} with four clamps on it and nobody aboard. Cut the clamps, wait for my tug, and nobody follows it home.",
		"They park the {ship} off {place} and think a patrol is a lock. Go in quiet. When the last clamp goes it gets loud, so have the engines warm.",
	],
	"repair": [
		"{n} of our satellites went quiet off {place}. Park beside each one and your repair drone will do the rest. Scavengers listen for that drone, so keep a gun warm.",
		"Haulers are flying blind past {place} because the relay's dead. Get it talking again before somebody sells it for parts.",
	],
	"convoy": [
		"We've {n} freighters of {cargo} forming up off the station. Take them out to the rim of {place}: at least {need} must get through. Raiders know they're coming.",
		"Our {cargo} run leaves now: {n} ships, rim of {place}. Stay close; they only move with you. Lose more than {lost} and the deal's off.",
	],
	"blockade": [
		"An outpost on the rim of {place} is under blockade and running short. Get our relief cargo through the cordon and dock. Fight if you must, but slipping past is cleaner.",
		"The {foe} have the outpost at {place} boxed in. We need a pilot quiet enough to slip their cordon and land the supplies.",
	],
	"deliver": ["We're short of {ore}. Get {n} units into your station stores and we'll take them off your hands."],
	"rare": ["A buyer wants {n} units of {ore}, and they're paying well for it. Stock it and we'll collect."],
	"clear": ["Sector {sector} at {place} is cluttered with loose rock. Clear it out so our crews can work."],
	"build": ["We need a {build} up and running at {place}. Build it and the contract pays out."],
}
const SIGN := ["Dispatch", "Contracts desk", "Operations", "Field office"]

func _init(game):
	g = game

## A new pilot's first jobs (progression/first_job.gd): nobody to fight, and
## what the ship has to have by then.
const STARTER := {
	"repair": "One of our satellites went quiet off {place}. Fly out, park beside it and your repair drone does the rest. Nobody else is out there.",
	"find": "We've lost a satellite off {place}, and I do mean lost. Your scanner will hear it before you see it. Then park beside it and let the drone work.",
	"dock": "Scavengers have moved into the old loading dock off {place}, and they're holding one of our dockhands. There's a lone drone on watch. Shoot it down, go aboard, clear them out and bring our dockhand home.",
	"haul": "A container came loose off {place}. It's drifting, nobody wants it but us, and your hold is just the right size now.",
}

# ------------------------------------------------------------- briefing

## The contractor's paragraph: {from, text, sign}.
func briefing(o: Dictionary) -> Dictionary:
	var from: String = g.economy.poster_name(o) if g.get("economy") != null else str(o.get("faction", ""))
	# story work: the named character speaks for themselves
	if (o.has("story") or o.has("run") or o.has("mate")) and str(o.get("brief", "")) != "":
		var who: String = g.people.name_of(str(o.who)) if g.get("people") != null else str(o.get("who", ""))
		return {"from": from, "text": str(o.brief), "sign": who}
	var kind := str(o.get("kind", ""))
	if o.has("fkind"):
		kind += "_" + str(o.fkind)      # each festival asks in its own words
	var opts: Array = LINES.get("sweep" if o.has("sweep") else "deep_" + str(o.beast) if LINES.has("deep_" + str(o.get("beast", ""))) else kind, [])
	if opts.is_empty():
		return {"from": from, "text": "", "sign": ""}
	var id := int(o.get("id", 0))
	var text := str(STARTER.get(str(o.get("starter", "")), opts[absi(id) % opts.size()])).format(_fields(o))
	# conflict work: say what it's for
	if str(o.get("why", "")) != "":
		text += " " + _sentence(str(o.why))
	return {"from": from, "text": text, "sign": "%s, %s" % [SIGN[absi(id / 7) % SIGN.size()], from]}

func _sentence(s: String) -> String:
	s = s.strip_edges()
	if s == "":
		return s
	s = s.left(1).to_upper() + s.substr(1)
	return s if s.ends_with(".") or s.ends_with("!") or s.ends_with("?") else s + "."

func _fields(o: Dictionary) -> Dictionary:
	var jb = g.jobs
	var wi := int(o.get("planet", -1))
	var place := "your sectors"
	if wi >= 0 and wi < g.db.planets.size():
		place = jb.place_name(wi)
	var ore := "ore"
	if int(o.get("res", -1)) >= 0:
		ore = str(g.db.res(int(o.res)).name)
	var cls := "raider"
	if o.has("cls") and g.get("combat") != null:
		cls = str(g.combat.cls(str(o.cls)).name).to_lower()
	var foe := str(o.get("foe", ""))
	var foe_name := "raiders"
	if foe != "" and g.get("factions") != null and g.factions.has_method("def"):
		foe_name = str(g.factions.def(foe).get("short", foe.capitalize()))
	return {"ship": str(o.get("ship", "ship")), "place": place, "ore": ore, "n": int(o.get("n", 0)), "need": int(o.get("need", 0)),
		"lost": maxi(0, int(o.get("n", 0)) - int(o.get("need", 0))), "target": str(o.get("target", "the raider chief")),
		"cls": cls, "hull": str(o.get("hull", "ship")), "sweep": int(o.get("sweep", 1)) - 1, "cargo": str(o.get("cargo", "supplies")), "foe": foe_name,
		"sector": int(o.get("sector", 0)) + 1, "build": str(o.get("key", "structure")).replace("_", " ")}

# ----------------------------------------------------------- objectives

func _o(text: String, state: String) -> Dictionary:
	return {"text": text, "state": state}

## Steps in order: the first not done is "now". Travel counts as done once
## you're at the job's planet or any later step has begun.
func objectives(o: Dictionary) -> Array:
	var jb = g.jobs
	var wi := int(o.get("planet", -1))
	var here: bool = wi == int(g.S.current)
	var place := ""
	if wi >= 0 and wi < g.db.planets.size():
		place = str(g.db.planets[wi].name)
	var steps: Array = []      # [text, done]
	var go := "Fly to " + place
	match str(o.get("kind", "")):
		"extract":
			var cut: bool = int(o.get("rock_id", -1)) >= 0 and (jb.prize_rock(o).is_empty() or int(o.get("got", 0)) > 0)
			var ore := str(g.db.res(int(o.res)).name) if int(o.get("res", -1)) >= 0 else "ore"
			steps = [[go, here or cut], ["Break the prize rock" + ("" if cut or g.ship.can_mine() else " (%s)" % g.ship.mine_hint().trim_suffix(".").to_lower().replace("your ", "the ")), cut],
				["Hand in %s  %d/%d" % [ore, int(o.get("got", 0)), int(o.n)], int(o.get("got", 0)) >= int(o.n)]]
		"jumpers", "bounty":
			var seen: bool = not jb.target_ship(o).is_empty()
			steps = [[go, here], ["Find %s" % str(o.get("target", "the target")), seen and here],
				["Disable or destroy them", false]] if not o.get("board", false) else [[go, here], ["Disable %s's ship" % str(o.target), bool(jb.target_ship(o).get("disabled", false))],
				["Dock, go aboard and take the bridge", false]]
		"salvage":
			if o.has("sweep"):
				var gone: int = int(o.sweep) - g.junk.job_left(o).size()
				steps = [[go, here or gone > 0], ["Cut up the debris  %d/%d" % [gone, int(o.sweep)], false]]
			else:
				var t := float(o.get("t", 0.0))
				steps = [[go, here or t > 0.0], ["Hold over the wreck  %d%%" % int(jb.progress_of(o) * 100.0), false]]
		"prospect":
			steps = [[go, here], ["Scan the signal up close", false]]
		"combat":
			var left: int = jb.group(o).size() if here else 0
			var up := int(o.get("ship_id", -1)) >= 0
			steps = [[go, here], [("Destroy the raiders  %d left" % left) if up and here else "Destroy the raiders", false]]
		"convoy":
			var sp := bool(o.get("spawned", false))
			var moving: int = jb.convoy(o).size() if sp else 0
			if o.has("lone"):
				steps = [[go, here], ["Find %s" % str(o.lone.name), sp], ["Stay beside her, all the way in  %d%%" % int(jb.progress_of(o) * 100.0), false]]
			else:
				steps = [["Meet the convoy at %s" % place, sp], [("Bring it in to your base" if o.has("train") else "Escort it to the rim") + "  %d%%" % int(jb.progress_of(o) * 100.0), false],
				["Get %d of %d through  (%d so far)" % [int(o.get("need", 0)), int(o.get("n", 0)), int(o.get("got", 0))], int(o.get("got", 0)) >= int(o.get("need", 0)) and moving == 0]]
		"blockade":
			var close: bool = here and bool(o.get("spawned", false)) and g.S.player.distance_to(o.site) < jb.CORDON_R
			steps = [[go, here], ["Get past the cordon", close], ["Dock at the outpost", false]]
		"patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift":
			steps = g.sjobs.steps(o, here, go)
		"bells", "choir", "hush", "tune":
			steps = g.ojobs.steps(o, here, go)
		"sow", "rounds", "herd", "blight":
			steps = g.tjobs.steps(o, here, go)
		"cradle", "pitch", "verse", "iron", "feed", "proof":
			steps = g.jjobs.steps(o, here, go)
		"attune", "vigil":
			steps = g.kjobs.steps(o, here, go)
		"shadow":
			steps = g.mjobs.steps(o, here, go)
		"fguests", "ffetch", "flights", "farrive":
			steps = g.fjobs.steps(o, here, go)
		"freight":
			steps = g.freight.steps(o, here, go)
		"supply", "scout", "warbase", "muster":
			steps = g.wjobs.steps(o, here, go)
		"deep":
			steps = g.dhunts.steps(o, here, go)
		"talk" when o.has("mother"):
			steps = [[go, here], ["Dock with %s" % str(o.mname), not (o.get("seen", []) as Array).is_empty()]]
			var left: Array = g.story.stops_aboard(str(o.mother))
			for sp in g.story.step_def(o).get("stops", []):
				steps.append(["%s, %s" % [str(sp.name), str(sp.where)], not left.any(func(x): return str(x.key) == str(sp.key))])
		"aboard":
			steps = [[go, here], ["Fly to %s and go aboard" % str(o.place), false], ["Do the job and get back to your ship", false]]
		"land":
			steps = [[go, here], ["Land at %s" % str(g.sites.site(str(o.site_key)).get("name", "the site")), false], ["Do the job and take off again", false]]
		"talk" when o.has("mate"):
			steps = [[go, here], ["Dock and find %s by the lift to the hangars" % str(o.npc_name), false]]
		"talk":
			steps = [[go, here], ["Dock and meet %s in the Oruun quarter, up the tower lift" % str(o.npc_name), false]]
		"deliver", "rare":
			var have: int = g.industry.have(int(o.res)) if int(o.get("res", -1)) >= 0 else 0
			steps = [["Stock %s  %d/%d" % [str(g.db.res(int(o.res)).name), mini(have, int(o.n)), int(o.n)], have >= int(o.n)], ["Hand in at your station", false]]
		"clear":
			steps = [[go, here], ["Clear sector %d" % (int(o.get("sector", 0)) + 1), false]]
		"build":
			steps = [[go, here], ["Build a %s" % str(o.get("key", "structure")).replace("_", " "), false]]
		_:
			return []
	var out: Array = []
	var now_set := false
	for s in steps:
		var st := "done" if bool(s[1]) else ("todo" if now_set else "now")
		if st == "now":
			now_set = true
		out.append(_o(str(s[0]), st))
	# a twist that has happened (twists.gd) gets its own line
	var tw: Dictionary = g.twists.line(o) if g.get("twists") != null else {}
	if not tw.is_empty():
		if str(tw.state) == "now":
			# it comes first: reinforcements or a runner are the job now
			for x in out:
				if str(x.state) == "now":
					x.state = "todo"
		out.append(_o(str(tw.text), str(tw.state)))
	var b := bonus_line(o)
	if not b.is_empty():
		out.append(b)
	return out

## The current step's text ("" when none).
func now_text(o: Dictionary) -> String:
	for x in objectives(o):
		if str(x.state) == "now":
			return str(x.text)
	return ""

## The current step for a Contracts app key ("job:12"), "" for other boards.
func now_text_for(key: String) -> String:
	if not key.begins_with("job:") or g.get("jobs") == null or not g.S.has("contracts"):
		return ""
	var id := int(key.get_slice(":", 1))
	for o in g.S.contracts.active:
		if int(o.id) == id:
			return now_text(o)
	return ""

# -------------------------------------------------------------- bonuses

## jobs.make() calls this: one optional objective from the kind's pool.
func roll(o: Dictionary):
	var pool: Array = POOLS.get(str(o.get("kind", "")), [])
	if pool.is_empty():
		return
	var k := str(pool[randi() % pool.size()])
	# a starter-tier extraction has no guards: nothing to keep the hull from
	if k == "hull" and str(o.kind) == "extract" and int(o.get("tier", 0)) == 0:
		k = "fast"
	o.bonus = k

## Par time in minutes for a "fast" bonus, from where the job is now.
func par_min(o: Dictionary) -> int:
	if o.has("par"):
		return int(o.par)
	var jb = g.jobs
	var wi := int(o.get("planet", -1))
	var m: float = float(jb.MINUTES.get(str(o.get("kind", "")), 5.0))
	var tm: float = jb.travel_mult(wi) if wi >= 0 and wi < g.db.planets.size() else 1.0
	return int(ceil(m * tm * PAR_SLACK))

## jobs.on_accept() calls this: the clock starts, par is fixed.
func on_accept(o: Dictionary):
	if not o.has("bonus"):
		return
	o.t0 = float(g.S.get("play_time", 0.0))
	o.par = par_min(o)
	o.hull_min = 1.0

## jobs.step() calls this for active jobs at the current planet.
func watch(o: Dictionary):
	if str(o.get("bonus", "")) == "hull" and g.get("damage") != null:
		o.hull_min = minf(float(o.get("hull_min", 1.0)), g.damage.hull_frac())

## "bonus" (still possible), "missed", or "met" (only once done).
func bonus_state(o: Dictionary, done := false) -> String:
	var k := str(o.get("bonus", ""))
	var missed := false
	match k:
		"fast":
			if o.has("t0"):
				missed = (float(g.S.get("play_time", 0.0)) - float(o.t0)) / 60.0 > float(o.get("par", par_min(o)))
		"hull":
			missed = float(o.get("hull_min", 1.0)) < HULL_LINE
		"all":
			if bool(o.get("spawned", false)):
				missed = int(o.get("got", 0)) + g.jobs.convoy(o).size() < int(o.get("n", 0))
		"train":
			missed = g.freight.cars(o, "gone").size() > 0 or (done and g.freight.cars(o, "loose").size() > 0)
		"unseen", "ghost":
			missed = bool(o.get("spotted", false))
		_:
			return ""
	if missed:
		return "missed"
	return "met" if done else "bonus"

func bonus_text(o: Dictionary) -> String:
	var k := str(o.get("bonus", ""))
	if not BONUS_TEXT.has(k):
		return ""
	var t := str(BONUS_TEXT[k])
	return t % par_min(o) if k == "fast" else t

func bonus_line(o: Dictionary) -> Dictionary:
	var t := bonus_text(o)
	if t == "":
		return {}
	var st := bonus_state(o)
	if str(o.get("bonus", "")) == "fast" and st == "bonus" and o.has("t0"):
		var left := float(o.par) * 60.0 - (float(g.S.get("play_time", 0.0)) - float(o.t0))
		t += "  (%d:%02d left)" % [int(left) / 60, int(left) % 60]
	return _o("%s  +%d%% pay" % [t, roundi(BONUS_PAY * 100.0)], st)

## The extra credits a met bonus pays.
func bonus_pay(o: Dictionary) -> float:
	return float(o.get("reward", {}).get("credits", 0.0)) * BONUS_PAY

# -------------------------------------------------------------- debrief

## economy.complete() calls this before paying: returns the bonus credits
## (0 when none) and queues the debrief card.
func on_complete(o: Dictionary) -> float:
	var st := bonus_state(o, true)
	var extra := 0.0
	if st == "met":
		extra = g.pay.tidy(bonus_pay(o)) if g.get("pay") != null else roundf(bonus_pay(o))
	var lines: Array = []
	var tw_text := str(g.twists.line(o).get("text", "")) if g.get("twists") != null else ""
	for x in objectives(o):
		if str(x.state) in ["bonus", "met", "missed"] or (tw_text != "" and str(x.text) == tw_text):
			continue
		lines.append("✓ " + str(x.text).get_slice("  ", 0))
	var twl: String = g.twists.debrief(o) if g.get("twists") != null else ""
	if twl != "":
		lines.append(twl)
	var bt := bonus_text(o).trim_prefix("Bonus: ")
	if st == "met":
		lines.append("★ %s%s: +₢%s" % [bt.left(1).to_upper(), bt.substr(1), g.fmt(extra)])
	elif st == "missed":
		lines.append("✗ Bonus missed: " + bt)
	var b := briefing(o)
	var title := str(o.get("cname", g.jobs.KIND_NAMES.get(str(o.get("kind", "")), "Mission")))
	if g.get("goals") != null:
		g.goals.push_card({"kind": "debrief", "title": title, "from": str(b.from),
			"credits": float(o.reward.get("credits", 0.0)), "bonus": extra, "lines": lines,
			"thanks": THANKS[absi(int(o.get("id", 0))) % THANKS.size()]})
	return extra

const THANKS := ["Good work. We'll have more for you.", "Clean job. Payment's sent.", "That's what we pay for. Come back soon.",
	"Nicely done, pilot. Your name's going round the desk."]

## jobs.fail() calls this: a short failure card.
func on_fail(o: Dictionary, why: String):
	if g.get("goals") == null:
		return
	g.goals.push_card({"kind": "failed", "title": str(o.get("cname", g.jobs.KIND_NAMES.get(str(o.get("kind", "")), "Mission"))),
		"from": g.economy.poster_name(o), "why": why})

# ------------------------------------------------------ on-foot bonuses

## Missions play item 1: on-foot contracts (ground.gd) roll one optional
## bonus objective too, paid like the space ones (+BONUS_PAY). The site
## scene (src/stations/site_twist.gd) keeps the record on the contract:
## m.site_s (seconds on site, all visits), m.hp_min (lowest health share),
## m.vip_min (the engineer's), m.left (hostiles still standing).
const FOOT_POOLS := {
	"clear": ["fast", "unhurt"], "rescue": ["fast", "unhurt", "sweep"], "bounty": ["unhurt", "sweep", "fast"],
	"core": ["fast", "unhurt"], "rob": ["fast", "unhurt"], "store": ["fast", "unhurt"], "vault": ["fast", "unhurt"], "raid": ["fast", "unhurt", "sweep"],
	"strike": ["fast", "unhurt"], "defend": ["unhurt"], "hostage": ["fast", "unhurt", "sweep"],
	"escort": ["vip", "unhurt"], "assassin": ["fast", "unhurt"],
	"hulk": ["fast", "unhurt"], "refinery": ["fast", "unhurt"], "nest": ["fast", "unhurt"],
}
## Surface jobs (a landing site, m.site_key) pick from these.
const SURFACE_POOLS := {"clear": ["fast", "unhurt"], "bounty": ["unhurt", "sweep"], "rescue": ["fast", "unhurt"], "salvage": ["fast", "unhurt", "sweep"],
	"hunt": ["fast", "unhurt"], "survey": ["fast", "unhurt"], "tail": ["fast", "unhurt"], "chase": ["fast"], "witness": ["vip", "unhurt"],
	"rooftop": ["fast", "unhurt"], "afterhours": ["fast", "unhurt"],
	"settle": ["all", "all", "unhurt"], "convoy": ["fast", "unhurt"], "ride": ["all", "unhurt"],
	"assault": ["fast", "unhurt"], "fallen": ["unhurt"]}
const FOOT_TEXT := {
	"fast": "Bonus: finish inside %d min on site", "unhurt": "Bonus: keep your health above half",
	"sweep": "Bonus: take down every hostile", "vip": "Bonus: keep the engineer above half health",
	"all": "Bonus: every settler lives",
}
const FOOT_PAR := 1.25          # par = the tier's paid minutes x this

## ground.gd calls this for each offer it makes (not the tutorial job).
func roll_foot(m: Dictionary, rng: RandomNumberGenerator):
	var pools: Dictionary = SURFACE_POOLS if m.has("site_key") else FOOT_POOLS
	var pool: Array = pools.get(str(m.get("type", "")), [])
	if pool.is_empty():
		return
	m.bonus = str(pool[rng.randi() % pool.size()])
	var gr = g.ground
	var mins: float = float(gr.MINUTES[clampi(int(m.get("tier", 1)), 1, gr.MAX_TIER)]) + (gr.SURFACE_MINUTES if m.has("site_key") else 0.0)
	m.par = int(ceil(mins * FOOT_PAR))

## "bonus" (still possible), "missed", or "met" (only once done); "" none.
func foot_state(m: Dictionary, done := false) -> String:
	var missed := int(m.get("stray", 0)) > 0      # you hit a bystander (planets/street_jobs.gd)
	match str(m.get("bonus", "")):
		"fast":
			missed = missed or float(m.get("site_s", 0.0)) / 60.0 > float(m.get("par", 10))
		"unhurt":
			missed = missed or float(m.get("hp_min", 1.0)) < HULL_LINE
		"vip":
			missed = missed or float(m.get("vip_min", 1.0)) < HULL_LINE
		"all":
			missed = missed or int(m.get("gone", 0)) > 0      # people or crawlers lost (planets/field_jobs.gd)
		"sweep":
			if done:
				missed = missed or int(m.get("left", 1)) > 0
		_:
			return ""
	if missed:
		return "missed"
	return "met" if done else "bonus"

func foot_text(m: Dictionary) -> String:
	var k := str(m.get("bonus", ""))
	if not FOOT_TEXT.has(k):
		return ""
	if k == "vip" and str(m.get("type", "")) == "witness":
		return "Bonus: keep the witness above half health"
	if k == "all" and str(m.get("type", "")) == "ride":
		return "Bonus: every crawler gets through"
	return str(FOOT_TEXT[k]) % int(m.get("par", 10)) if k == "fast" else str(FOOT_TEXT[k])

## {text, state} for the Contracts app and the Suit HUD ({} when none).
func foot_line(m: Dictionary) -> Dictionary:
	var t := foot_text(m)
	if t == "":
		return {}
	var st := foot_state(m)
	if str(m.bonus) == "fast" and st == "bonus" and m.has("site_s"):
		var left := float(m.par) * 60.0 - float(m.site_s)
		t += "  (%d:%02d left)" % [int(left) / 60, int(left) % 60]
	elif str(m.bonus) == "sweep" and m.has("left"):
		t += "  (%d left)" % int(m.left)
	return _o("%s  +%d%% pay" % [t, roundi(BONUS_PAY * 100.0)], st)

## ground.complete() calls this before paying: the bonus credits (0 when
## none), and the debrief card.
func foot_complete(m: Dictionary) -> float:
	var st := foot_state(m, true)
	var extra := 0.0
	if st == "met":
		var c := float(m.get("reward", 0.0)) * BONUS_PAY
		extra = g.pay.tidy(c) if g.get("pay") != null else roundf(c)
	var lines: Array = ["✓ " + str(m.get("name", "Contract")).get_slice(":", 0)]
	var twl: String = g.twists.foot_debrief(m) if g.get("twists") != null else ""
	if twl != "":
		lines.append(twl)
	var dl: String = g.dilemmas.debrief(m)
	if dl != "":
		lines.append(dl)
	var bt := foot_text(m).trim_prefix("Bonus: ")
	if st == "met":
		lines.append("★ %s%s: +₢%s" % [bt.left(1).to_upper(), bt.substr(1), g.fmt(extra)])
	elif st == "missed":
		lines.append("✗ Bonus missed: " + bt)
	if g.get("goals") != null and not bool(m.get("tutorial", false)):
		g.goals.push_card({"kind": "debrief", "title": str(m.get("name", "Contract")), "from": "Black Market" if bool(m.get("illegal", false)) else "Contract Hub",
			"credits": g.dilemmas.pay(m), "bonus": extra, "lines": lines,
			"thanks": THANKS[absi(str(m.get("id", "")).hash()) % THANKS.size()]})
	return extra

## ground.fail() calls this: the failure card.
func foot_fail(m: Dictionary, why: String):
	if g.get("goals") == null:
		return
	g.goals.push_card({"kind": "failed", "title": str(m.get("name", "Contract")),
		"from": "Black Market" if bool(m.get("illegal", false)) else "Contract Hub", "why": why})
