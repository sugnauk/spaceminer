"""Story chains (galaxy plan 9.5b, part a): short mission chains told by the
named characters of content_people.py. careers/story.gd (`g.story`) reads
this table from content.json STORIES.

A chain opens once your standing with its side is high enough (`need`, the
faction standing -100..100), and after any chain named in `after`. It then
posts one step at a time on the space mission board, at the step's system,
until the finale, which posts two offers: take one and the other leaves the
board. The branch you finish applies its outcome once.

Each step is an existing board field mission (jobs.gd), moved to the step's
system, so it plays the way the board already does:
  kind   jumpers (hunt a leader and escorts), convoy (escort freighters
         out to the rim), blockade (run supplies through a cordon)
  at     atlas key of the system it happens in
  flagship.renegade  what the foe's fleet is called when its captain answers to
         no faction any more: fighting them costs that faction nothing
  foe    who you fight: concord, rust, vharr or pirates (Gallows Rock gangs)
  tier   0-4 on the shared tier scale (tiers.gd); the board still asks for
         the ship that tier needs
  name   the card title
  text   the card line (what you do)
  brief  what the character says when it is posted, in their own voice

A finale branch adds:
  label    the choice in a few words
  poster   who pays for it, when not the chain's side (a faction or ORGS key)
  The finale happens at the last step's system.
  push     extra mission-influence pushes on top of the job's own
  stand    {faction or ORGS key: standing points}
  trust    {CONTACTS key: trust levels}
  stock    [[atlas key, commodity, units]] added to that station's store
  credits  bonus credits on top of the job's pay
  deeds    {person: line kept on their record (Home > People)}
  news     the story the news carries (from you, so no delay)
  flag     a saved flag later content can read (story.flag())
  result   the one line the chain shows once it is closed

Act 2 of the main story is in content_act2.py, with the fields it adds.

Steps and choices of the main story (The Sixth Ship):
  gate     "guided": opens once the guided start is over, whatever your standing
  start    [[who, where, line]] said over the radio as you take the step
  done     the same, as you finish it
  board    jumpers only: the target can't be destroyed. You disable the ship,
           board it on foot and beat the captain (`captain`, their name)
  cls, escorts   jumpers only: that ship and its company, over the tier's own
  kind land   a job at a landing site (`site`, a SITES key): `job` is one of
           ground.gd SURFACE_TYPES, `box` renames the black box, `beasts` puts
           that many of the biome's hunters round it in place of people (fewer
           with a flag in `easier`), `people` neutral people who stand about, with
           `crew_says` for lines; `wild` puts hunters there as well as the people
  kind salvage   a debris field to cut up (orbit_junk.gd)
  kind talk   meet someone on foot: `npc` is an oruun_quarter.gd TALK key
  ask      a decision that comes up once the step is done, before the next one
           posts: {who, frm, line, side, when, options} (`side` dresses the
           portrait of anyone not in PEOPLE). `when` ("alive") only asks
           if the boarded captain lived; otherwise `other` applies, unasked.
           Two options, each with label, text (what you do) and any of stand,
           trust, credits, deeds, flag, as a finale branch, plus help: the
           faction that flies with you on the next space step

The peaceful races' stories (content_kin.py) use all of that, and:
  kith     opens once you are a Partner of that race (factions/kith.gd)
  kinds attune, vigil   careers/kin_jobs.gd, round the Fermata; `text` has one %s
  mother   may be "home:fermata" (galaxy/home_ship.gd)
  stops[].look ["tend", ""]   something on the deck to stand still beside
  kind aboard, land   `race`: whose people are held there (`names`)
  kind land   `quiet`: nobody holds the place; `parts`: what you take there
           in place of the wreck's own parts

Side stories (content_side_stories.py) use all of that, and:
  side     may be an ORGS key; `need` then counts on that group's own scale
  charted, did   more gates: a system you must have charted, and [[mission
           record key, times done, what the lock says]]
  kinds patrol, plunder, repair, satheft   careers/side_jobs.gd; `text` has one %s
  kind aboard   a contract inside a derelict called `place`: `job` is one of
           ground.gd TYPES, `held` who is in it; `wild` hunters have a den
           there too (`wild_kind`: stations/site_beasts.gd DENS)
  kind land   also takes `boss` (a name), `survey` (planets/survey.gd terms) and
           `hunt` (planets/hunting.gd terms; `weaker` {flag: share of its health})
  crew     jumpers only: whose ships they fly (police)
  ally     {"customs" | "lantern" | "marr": True or False}: a police ship, a pirate
           ship or Marr flies with you from now on (story.ally_for), or stops
  dead     finale of a boarding: the outcome instead when the captain died;
           `oust` {person: why} hands a dead person's part to a successor
  A finale job may name its own `at`, and use start and done.

A chain with `ending` ({who, frm, line, side}) closes on its two finale branches as
such a decision, with no last job. With `when` "alive" and `other`, that
decision only comes if the captain you last boarded lived; `other` closes the
chain otherwise.

A chain with a `flagship` ends in a fleet battle instead of a board job
(galaxy/story_finale.gd): you board the enemy flagship and take down
`target`. Its two finale branches are the outcomes, in order: the target
taken prisoner, the target killed. They carry no board fields, only the
outcome. `flagship` holds:
  target   who is aboard (a PEOPLE key, any character: not only admirals)
  foe      whose fleet it is; the chain's side flies the other one
  ship     the flagship's name
  model    its hull, for the deck you fight through (an L hull model)
  special  what the target does in the fight: slam (blasts at your feet)
           or lance (beams across the bridge)
  fleet    [their strength, your side's]
  gun, paint, title   the unique rewards (personal.gd WEAPONS and refit.gd
           PAINTS keys, and what people call you)
  lines    what the target says over the comms, by moment (LINES)
  side     the same for your side's voice (SIDE_LINES)

Names are our own. Never reuse Star Citizen names. Tone: grounded, dry.
"""

LINES = ["hail", "forward", "open", "aboard", "vent", "bridge", "phase2", "phase3", "beaten", "destruct"]
SIDE_LINES = ["brief", "launch", "aboard", "support", "late", "escape", "clear"]
KINDS = ["jumpers", "convoy", "blockade", "salvage", "land", "talk", "patrol", "plunder", "repair", "satheft", "aboard", "supply", "warbase", "muster", "attune", "vigil"]
FOES = ["concord", "rust", "vharr", "pirates", "hunter"]
SIDES = ("concord", "rust", "vharr")
MOTHERS = tuple("%s:%s" % (a, b) for a in ("ship", "base") for b in SIDES) + ("home:fermata",)
HELPERS = SIDES + ("customs", "lantern", "marr", "oruun", "line")

STORIES = {
    # Act 1 of the main story. Act 2 reads the flags its decisions leave.
    "dead_air": dict(
        name="Dead Air", who="talbot", side="concord", org="", need=-100, gate="guided",
        pitch="A satellite nobody launched has been singing over Terra. Archivist Talbot wants to know who it sings to.",
        steps=[
            dict(kind="salvage", at="kepler", foe="", tier=0, name="The singing satellite",
                 text="Cut a dead satellite out of the debris off %s and find what has been singing inside it",
                 brief="I listen to old signals for a living. One of them is a song, and it comes from a dead satellite in your own backyard. Cut it open. Gently.",
                 start=[["talbot", "Farwatch", "It has no owner, no registry and no power. It should not be able to make a sound. Bring me whatever is inside."]],
                 done=[["talbot", "Farwatch", "A recorder. Half of one. Play it... forty voices, holding one chord. That is not a human machine, pilot."],
                       ["talbot", "Farwatch", "The other half was thrown clear years ago. And somebody else has just heard this one play."]],
                 ask=dict(who="talbot", frm="Farwatch",
                          line="Two people are calling about it already. Customs wants the recorder logged. A Rustbanner scrapper wants the first listen and pays for it. You can only be first with one of them.",
                          options=[
                              dict(label="Log it with customs", text="Commissioner Okafor files it, and sends a police ship with you on the next job.",
                                   stand={"concord": 5, "customs": 45}, help="concord", flag="air_logged"),
                              dict(label="Let the Clans listen", text="The scrapper pays you, and her friends fly with you on the next job. Customs hears about it.",
                                   stand={"rust": 6, "concord": -3}, credits=1500, help="rust", flag="air_clans"),
                          ])),
            dict(kind="jumpers", at="kepler", foe="pirates", tier=0, name="Finders, keepers", board=True, captain="Sela Roake",
                 cls="corvette", escorts=1,
                 text="Pirates have your recorder's trail. Cripple Sela Roake's ship off %s, board it and take her chart",
                 brief="A pirate called Sela Roake has been collecting the same song. She has a chart of where the other half fell. Do not blow up the chart.",
                 start=[["Sela Roake", "Open channel", "That's my song you've got there, digger. Hand it over and I'll let you keep the ship."]],
                 done=[["talbot", "Farwatch", "Her chart puts the crash on Glasswater, in the jungle. The Clans call the place Choir Fall. Now we know why."]],
                 ask=dict(who="Sela Roake", frm="Her own bridge", side="lantern", when="alive",
                          line="You've got the chart. So what am I worth to you now? Customs will pay you. I'll owe you. Out here one of those lasts longer.",
                          options=[
                              dict(label="Hand her to the police", text="Customs collects her and her ship. Gallows Rock remembers who made the call.",
                                   stand={"concord": 5, "customs": 45, "lantern": -60}, credits=2500, flag="roake_jailed"),
                              dict(label="Let her go", text="She limps home and owes you one. Customs finds the empty bridge.",
                                   stand={"lantern": 60, "customs": -40}, flag="roake_free"),
                          ],
                          other=dict(label="Roake is dead", text="", stand={"concord": 2, "lantern": -40}, flag="roake_dead"))),
            dict(kind="land", at="glacier", foe="", tier=0, name="Choir Fall", site="choir_fall", job="salvage", box="the other half of the recorder",
                 beasts=4, easier={"air_clans": 2}, people=3,
                 crew_says=["Dagny Brack, Rustbanner salvage. No guns, no quarrel. We don't fight the Concord. We just don't ask it first.",
                            "Two nights we've sat on this wreck. The stalkers come out of the bamboo in a pack. Keep something solid at your back.",
                            "By our law the first hands on a wreck own it. I'd sooner share it than argue. Cut your box out and we'll talk."],
                 text="Land at Choir Fall on Glasswater, get past the stalkers in the jungle and cut the other half of the recorder out of the wreck",
                 brief="The jungle has had it for twenty years, so expect company with teeth. There is a Clan salvage crew there as well. They are not your enemies. Try to keep it that way.",
                 start=[["talbot", "Farwatch", "Land south of the wreck and walk in. Something hunts there. The Clan crew lost a man to it."]],
                 done=[["talbot", "Farwatch", "Both halves. They fit. It is a distress call, pilot. And it is not old at all."]],
                 ask=dict(who="Dagny Brack", frm="Choir Fall", side="rust",
                          line="You've got your box. That leaves a whole wreck, and two nights of my crew's blood on the ground around it. Whose is it?",
                          options=[
                              dict(label="Split it with her crew", text="Clan law, and a fair share each. Brack tells it well at Bannerhold.",
                                   stand={"rust": 8}, credits=2000, flag="fall_shared"),
                              dict(label="Claim it for the Concord", text="Glasswater is Concord ground and you hold the contract. You get paid for all of it.",
                                   stand={"concord": 5, "rust": -8}, credits=6000, flag="fall_claimed"),
                          ])),
            dict(kind="talk", at="crossroads", foe="", tier=0, name="Forty voices", npc="story", npc_name="Singer Auren",
                 text="Take both halves to Singer Auren in the Listening Room of the Oruun quarter, on the top deck at Crossroads",
                 brief="There are people who would know that chord. They live on the top deck at Crossroads. Go gently. I think this is about someone they lost.",
                 done=[["Singer Auren", "Listening Room", "Play it again. Please. ...That is the sixth ship. Nine left, five arrived. We sang for the other four and we stopped."],
                       ["Singer Auren", "Listening Room", "They are alive. They are singing from inside something. Hear it, under the chord? That is a Vharr heart."]]),
        ],
        ending=dict(who="Singer Auren", frm="Listening Room", side="oruun",
                    line="The Vharr steer their mothership by my people's voices. If we sing this aloud, every friend we have will come, and the Swarm will know that we know. Or we keep it in this room. You found them. What do we do?"),
        finale=[
            dict(label="Sing it to everyone", text="The whole station hears it. Friends start gathering, and the Swarm starts watching you.",
                 stand={"concord": 8, "rust": 5, "vharr": -10},
                 deeds={"talbot": "Heard the sixth ship, with your help, and told the galaxy"},
                 news="THE SIXTH SHIP IS ALIVE. Oruun singers at Crossroads play a distress call from a ship lost to the Vharr a generation ago.",
                 flag="song_shared", result="You let the Oruun sing it to everyone. Friends are gathering, and so is the Swarm."),
            dict(label="Keep it in this room", text="Only Auren, Talbot and you know. Talbot pays for your silence, and the Swarm suspects nothing.",
                 stand={"concord": 3}, credits=8000,
                 deeds={"talbot": "Keeps a secret about the Oruun, and you are the only other human who knows it"},
                 news="Archivist Talbot closes the Earshot archive for a week. No reason given.",
                 flag="song_secret", result="You kept the song secret. The Swarm does not know what you know."),
        ]),
    "leaky_lane": dict(
        name="The Leaky Lane", who="okafor", side="concord", org="customs", need=35,
        pitch="Someone is selling Concord inspection schedules. Commissioner Okafor wants to know who.",
        steps=[
            dict(kind="jumpers", at="kepler", foe="pirates", tier=0, name="Smugglers on schedule",
                 text="Hunt the smuggler escort that keeps turning up off %s exactly when the inspectors don't",
                 brief="Three runs this month, each one where my people weren't. That is not luck. Shake them and see who they call."),
            dict(kind="convoy", at="highbank", foe="pirates", tier=1, name="Sealed records",
                 text="Escort a %d-ship customs convoy with the seized ledgers out of %s (%d must get through)",
                 brief="The ledgers you shook loose go to Highbank under seal. Someone will try to stop that. Let them try."),
            dict(kind="jumpers", at="crossroads", foe="pirates", tier=1, name="The courier",
                 text="Catch the courier who carries the schedules, flying with an escort off %s",
                 brief="The ledgers point to the Crossroads lanes. Find the courier. Bring me the name he carries."),
        ],
        finale=[
            dict(kind="jumpers", foe="pirates", tier=2, label="Turn Morrow in", name="Arrest the lane warden",
                 text="Break Dace Morrow's bodyguard off %s so customs can take him in",
                 brief="Dace Morrow. Lane warden, twenty years, and on the take for most of them. Take his guards apart. I will do the rest.",
                 push=2, stand={"customs": 100, "concord": 6}, trust={"morrow": -3},
                 deeds={"okafor": "Exposed Dace Morrow's schedule racket at Crossroads, with your help",
                        "morrow": "Arrested for selling customs schedules, on your evidence"},
                 news="Crossroads lane warden Dace Morrow taken in for selling customs inspection schedules.",
                 flag="morrow_exposed", result="You turned Dace Morrow in. Customs remembers it."),
            dict(kind="blockade", foe="concord", tier=2, label="Take Morrow's deal", name="Morrow's offer", poster="lantern",
                 text="Run Morrow's last cargo past the customs cordon to the outpost off %s",
                 brief="(Morrow, on a private channel) Okafor pays in thanks. I pay in cash. One run past her cordon and we both forget your name.",
                 stand={"customs": -110, "lantern": 80}, trust={"morrow": 2}, credits=6000,
                 deeds={"okafor": "Lost the Morrow case when her pilot sold out",
                        "morrow": "Kept his post and his racket, thanks to you"},
                 news="Customs inquiry at Crossroads collapses. Commissioner Okafor declines to comment.",
                 flag="morrow_bought", result="You took Morrow's money. Okafor will not ask you again."),
        ]),
    "cold_forges": dict(
        name="Cold Forges", who="kell", side="rust", org="", need=25,
        pitch="Swarm raids have starved the Keelyard at Foundry. Forgemistress Kell needs it fed.",
        steps=[
            dict(kind="convoy", at="anvil", foe="vharr", tier=0, name="Ore for the Keelyard",
                 text="Escort a %d-ship ore train out of %s towards the Keelyard (%d must get through)",
                 brief="My forges are cold and the Warmaster wants hulls. Get the ore trains moving out of Smeltgate. That is the start."),
            dict(kind="jumpers", at="cinder", foe="vharr", tier=1, name="Belt strippers",
                 text="Hunt the Swarm stripper pack eating the plating belts off %s",
                 brief="The Swarm strips the Cinder belts before my haulers get there. Kill the pack leader. The rest scatter."),
            dict(kind="blockade", at="foundry", foe="vharr", tier=1, name="Coolant run",
                 text="Run coolant through the Swarm cordon to the Keelyard outpost off %s",
                 brief="Without coolant the big presses crack. The Swarm knows that. Their cordon is thin. Thin enough for you."),
        ],
        finale=[
            dict(kind="jumpers", foe="vharr", tier=2, label="Light the forges", name="Clear the Keelyard",
                 text="Drive the last Swarm picket off %s so the Keelyard can fire up",
                 brief="One picket left over my yard. Clear it, and every Clan hull plate for a year carries your mark.",
                 push=2, stand={"rust": 10}, stock=[["foundry", "plating", 60], ["foundry", "parts", 40]],
                 deeds={"kell": "Relit the Keelyard forges after the Swarm siege, with your help"},
                 news="The Keelyard at Foundry is back at full heat. Forgemistress Kell thanks an outside pilot.",
                 flag="keelyard_lit", result="The Keelyard burns again. Kell owes you."),
            dict(kind="convoy", foe="rust", tier=2, label="Sell her plans", name="Keelyard plans", poster="concord",
                 text="Escort the Concord buyers' %d-ship party out of %s with Kell's press plans (%d must get through)",
                 brief="(Archivist Sorrel's agent) The Concord pays well for Clan press designs. The Forgemistress need never know who copied them.",
                 stand={"rust": -12, "concord": 6}, credits=8000,
                 deeds={"kell": "Lost the Keelyard press plans to a pilot she trusted",
                        "sorrel": "Bought the Keelyard press plans from an outside pilot"},
                 news="Clan press designs turn up in Concord yards. Foundry hunts for the leak.",
                 flag="keelyard_sold", result="You sold Kell's plans. The Clans want a word."),
        ]),
    "warmaster": dict(
        name="The Red Anvil", who="holt", side="concord", org="", need=30,
        pitch="The Clans threw Halvard Teague out for wanting a war. He stole a fleet and came to start one anyway. Admiral Holt means to end it on his own bridge.",
        steps=[
            dict(kind="jumpers", at="highbank", foe="rust", tier=1, name="Eyes of the outcast",
                 text="Hunt the outcast scout leader counting hulls off %s",
                 brief="The Clans have no quarrel with us. Halvard Teague does, and they cast him out for it. His scouts have been counting my hulls for a month. Take their leader before the numbers get home."),
            dict(kind="convoy", at="kepler", foe="rust", tier=2, name="Shells for the line",
                 text="Escort a %d-ship munitions convoy out of %s to the fleet (%d must get through)",
                 brief="A fleet without shells is a parade. Teague knows this convoy's route. I would like it to arrive anyway."),
            dict(kind="jumpers", at="crossroads", foe="rust", tier=2, name="The outcast's courier",
                 text="Run down the outcast courier carrying Teague's battle orders off %s",
                 brief="One courier carries his battle orders. Bring me those and I will know where the Red Anvil stands in the line."),
        ],
        flagship=dict(
            target="teague", foe="rust", renegade="Outcast", ship="Red Anvil", model="vx_rust_capital", special="slam", fleet=[84, 92],
            gun="maul", paint="war_anvil", title="Anvilbreaker",
            lines=dict(
                hail="This is Teague, aboard the Red Anvil. Holt, you brought a miner to a war. I'll have the wreck made into a chair.",
                forward="Bring her forward! Let them see what kills them.",
                open="Pylons, who needs pylons? Come and knock on the hull, then!",
                aboard="Boarders? On MY ship? Seal the decks. I want their helmets.",
                vent="Mind the draught, little miner.",
                bridge="So you're the one. Good. I was bored of Holt.",
                phase2="Ha! You hit like a clansman. Hammers, to me!",
                phase3="If the Anvil breaks, we all go out the window with her!",
                beaten="Hah... done. Finish it, or put me in irons. I'll not beg.",
                destruct="Hear that? My crew just lit the reactor. Run, miner. Run!"),
            side=dict(
                brief="Teague has brought his stolen fleet to Crossroads and so are we. Break the Red Anvil's pylons and I will put you through her hull.",
                launch="Boarding pod away. All guns, cover them!",
                aboard="Three marines with you, and a breach we can hold six minutes. Find Teague. End this.",
                support="Broadside! Hold on to something in there!",
                late="We can't hold the breach much longer. They're coming in behind you!",
                escape="Her reactor is going critical. Get back to that pod, now!",
                clear="We have you. Look back, pilot. You don't see that twice.")),
        finale=[
            dict(label="Teague in irons", stand={"concord": 14, "rust": 6}, credits=60000,
                 deeds={"holt": "Took Warmaster Teague's surrender after the Red Anvil was boarded", "teague": "Taken in irons off his own bridge"},
                 news="THE RED ANVIL IS GONE. The outcast Halvard Teague taken alive on his own bridge by a single pilot and three marines. His stolen fleet has scattered, and Bannerhold wants its hulls back.",
                 flag="teague_captured", result="You brought Teague back in irons. The Clans are quietly glad to see the back of him."),
            dict(label="Teague dead", stand={"concord": 8, "rust": 2}, credits=20000,
                 deeds={"holt": "Broke the outcast fleet the day the Red Anvil burned", "teague": "Died on the bridge of the Red Anvil"},
                 news="THE RED ANVIL IS GONE. The outcast Halvard Teague killed on his own bridge as his flagship burned. His stolen fleet has scattered.",
                 flag="teague_killed", result="Teague died with the Red Anvil. The Clans drank to him once, and hung no banner."),
        ]),
    "archivist": dict(
        name="The Reliquary", who="vosk", side="rust", org="", need=30, after=["cold_forges"],
        pitch="Archivist Sorrel stole the Clans' oldest banner for his vaults, and the Senate says it never gave the order. High Banner Vosk wants it back, and him with it.",
        steps=[
            dict(kind="convoy", at="clan_hold", foe="concord", tier=1, name="Hide the relics",
                 text="Escort a %d-ship reliquary train out of %s before the Archivist's people find it (%d must get through)",
                 brief="I have no fight with the Concord. I have one with Sorrel, who robs our dead and calls it study. Get what is left out of Bannerhold before his ships come back."),
            dict(kind="blockade", at="foundry", foe="concord", tier=2, name="Shield keys",
                 text="Run Kell's shield breakers past the Archivist's cordon to the outpost off %s",
                 brief="His ship wears relic shields. Kell has built something that cracks them. It has to get past his picket first."),
            dict(kind="jumpers", at="foundry", foe="concord", tier=2, name="The vault guard",
                 text="Break the Archivist's vault guard off %s",
                 brief="His vault guard flies ahead of him, always. Kill the guard and he has to come himself."),
        ],
        flagship=dict(
            target="sorrel", foe="concord", renegade="Relic Guard", ship="Reliquary", model="vx_concord_capital", special="lance", fleet=[84, 92],
            gun="reliquary", paint="war_relic", title="Vaultbreaker",
            lines=dict(
                hail="Archivist Sorrel, aboard the Reliquary. You are about to damage things you cannot possibly understand.",
                forward="Take us forward. Some lessons need to be given in person.",
                open="The shields are... no matter. Nobody has ever set foot in here uninvited.",
                aboard="There are vermin in the archive. Seal every section.",
                vent="Forgive me. I am airing the room.",
                bridge="Four thousand years of relics in my hands, and you bring a rifle.",
                phase2="Enough. Curators, attend me. I will show you what the lightkeepers built.",
                phase3="You have cracked the glass! Do you know what is out there? NOTHING. That is what is out there!",
                beaten="Stop. Please. The knowledge goes with me. You would have to be a barbarian.",
                destruct="The core was never meant to be left alone. You have about a minute, I should think."),
            side=dict(
                brief="Sorrel has come for Foundry in his flying tomb. Crack her pylons and I will throw you through her side myself.",
                launch="Pod's away! Banners up! Every gun on that ship!",
                aboard="Three of my own go with you. The hole stays open six minutes. Bring me the grave robber.",
                support="Clan guns! Brace yourselves in there!",
                late="They are closing on the hole. You will have company behind you!",
                escape="She's going to blow! Leave the trinkets. RUN!",
                clear="Ha! Look at her burn. Drinks at Bannerhold, for as long as you live.")),
        finale=[
            dict(label="Sorrel in chains", stand={"rust": 14, "concord": 4}, credits=60000,
                 deeds={"vosk": "Took back the first banner, and the Archivist with it", "sorrel": "Taken in chains off the Reliquary"},
                 news="THE RELIQUARY IS LOST. Archivist Benedek Sorrel taken alive from his own bridge by a Clan boarding party of four. The Senate says he acted alone, and his Relic Guard has left Foundry.",
                 flag="sorrel_captured", result="You brought Sorrel back in chains. The Relic Order has a new Archivist, and the Clans have their banner."),
            dict(label="Sorrel dead", stand={"rust": 8, "concord": -4}, credits=20000,
                 deeds={"vosk": "Took back the first banner from the wreck of the Reliquary", "sorrel": "Died on the bridge of the Reliquary"},
                 news="THE RELIQUARY IS LOST. Archivist Benedek Sorrel killed on his own bridge as his flagship broke apart. The Senate says he acted alone, and his Relic Guard has left Foundry.",
                 flag="sorrel_killed", result="Sorrel died with his relics. The Relic Order will not forget who did it."),
        ]),
}


from content_act2 import ACT2  # noqa: E402
from content_act3 import ACT3, MORE_LINES, WAR_LINES  # noqa: E402
from content_kin import KIN  # noqa: E402
from content_old_line import OLD_LINE  # noqa: E402
from content_side_stories import SIDE_STORIES  # noqa: E402

for more in (ACT2, ACT3, SIDE_STORIES, KIN, OLD_LINE):
    assert not set(more) & set(STORIES)
    STORIES.update(more)


def validate_stories(people, orgs, contacts, commodities, sites):
    def check_outcome(k, b):
        for f in b.get("stand", {}):
            assert f in SIDES or f in orgs, (k, f)
        for c in b.get("trust", {}):
            assert c in contacts, (k, c)
        for p in b.get("deeds", {}):
            assert p in people, (k, p)
        for a in b.get("ally", {}):
            assert a in HELPERS, (k, a)
        assert b.get("help", "") in ("",) + HELPERS, (k, b)
        for p in b.get("oust", {}):
            assert p in people, (k, p)
    import content_atlas
    keys = {r[0] for r in content_atlas._S}
    flags = set()
    for s in STORIES.values():
        asks = [st["ask"] for st in s["steps"] if "ask" in st]
        flags |= {b["flag"] for b in s["finale"] + [o for a in asks for o in a["options"] + ([a["other"]] if "other" in a else [])]}
        flags |= {o["flag"] for st in s["steps"] for sp in st.get("stops", []) for o in sp.get("ask", {}).get("options", []) if "flag" in o}
        flags |= {w["flag"] for st in s["steps"] for w in st.get("ways", {}).values()}
        flags |= {b["flag"] for st in s["steps"] if "moot" in st for b in (st["moot"]["won"], st["moot"]["lost"])}
    for k, s in list(STORIES.items()) + [(k, m["chain"]) for k, s in STORIES.items() for m in s.get("later", [])]:
        assert s["name"] and s["pitch"], k
        assert all(a in STORIES and why for a, why in s.get("unless", [])), k
        assert all(set(m["if"]) <= flags for m in s.get("later", [])), k
        assert s["who"] in people, (k, s["who"])
        assert s["side"] in SIDES or s["side"] in orgs, k
        assert s.get("org", "") == "" or s["org"] in orgs, k
        assert -100 <= s["need"] <= 100, k
        assert s.get("kith", "") in ("", "oruun", "thessil"), k
        assert not s.get("charted") or s["charted"] in keys, k
        for a in s.get("after", []):
            assert a in STORIES and a != k, (k, a)
        assert 2 <= len(s["steps"]) <= 6, k
        wars = [b["war"] for b in s["finale"] if "war" in b]
        assert len(s["finale"]) in ((3,) if wars else (2, 3) if "ending" in s else (2,)) and len(wars) in (0, 3) and set(wars) <= set(SIDES), k
        fs = s.get("flagship")
        if fs:
            assert fs["target"] in people and fs["foe"] in ("concord", "rust") and fs["foe"] != s["side"], k
            assert fs["ship"] and fs["model"] and fs["gun"] and fs["paint"] and fs["title"], k
            assert fs["special"] in ("slam", "lance") and len(fs["fleet"]) == 2, k
            assert set(fs["lines"]) == set(LINES) and set(fs["side"]) == set(SIDE_LINES), k
        end = s.get("ending")
        lw = s.get("lastwar")
        if lw:
            assert s["war"] == lw["foe"] and lw["foe"] in SIDES and lw["ally"] in SIDES and lw["at"] in keys, k
            assert set(WAR_LINES) <= set(lw["lines"]) <= set(WAR_LINES + MORE_LINES) and all(len(ln) == 3 and all(ln) for ln in lw["lines"].values()), k
            assert set(lw["friends"]) <= set(HELPERS) and lw["captain"] in people and lw["paint"] and lw["title"] and lw["ship"], k
            assert lw["ask"]["who"] and lw["ask"]["frm"] and lw["ask"]["line"], k
            assert set(lw["swing"]) | {lw["early"]} <= flags and len(lw["cut"]) == len(lw["ends"]) == 2, k
            for b in s["finale"]:
                assert b["text"] and set(b["kept"]) <= flags, (k, b["label"])
                for v in b["kept"].values():
                    check_outcome(k, {"stand": v})
        assert not lw or not (fs or end), k
        assert not (fs and end), k
        assert s.get("gate", "") in ("", "guided"), k
        steps = list(s["steps"])
        for st in s["steps"]:
            for f, other in st.get("alt", {}).items():
                assert f in flags, (k, f)
                steps.append({**st, **other})
        for st in steps + ([] if fs or end or lw else s["finale"]):
            assert st["kind"] in KINDS, (k, st["kind"])
            peaceful = st["kind"] in ("salvage", "land", "talk", "aboard", "attune")
            assert (st["foe"] == "") if peaceful else st["foe"] in FOES and (st["foe"] != st.get("poster", s["side"]) or st["foe"] == "pirates"), (k, st)
            assert 0 <= st["tier"] <= 4, k
            assert st["name"] and st["text"] and st["brief"], k
            n = st["text"].count("%")
            assert n == {"convoy": 3, "land": 0, "talk": 0}.get(st["kind"], 1), (k, st["name"], n)
            assert st["kind"] != "land" or (st["site"] in sites and st["job"]), (k, st["name"])
            assert st["kind"] != "aboard" or (st["place"] and st["job"]), (k, st["name"])
            assert st["kind"] != "talk" or (st["npc"] and st["npc_name"]), (k, st["name"])
            assert st["kind"] not in ("supply", "warbase") or st["mother"] in MOTHERS, (k, st["name"])
            assert st["kind"] != "warbase" or st["job"] == "sabotage" or len(st["hears"]) == 3, (k, st["name"])
            assert not st.get("stops") or st["mother"] in MOTHERS, (k, st["name"])
            if st["kind"] == "muster":
                who = [ln[0] for ln in st["lanes"]]
                assert set(st["more"]) | set(st["guard"]) | set(st["thin"]) <= flags and set(st["more"].values()) <= set(who) | {"all"}, (k, st["name"])
                assert len(who) == 3 and set(who) <= set(HELPERS) and set(st["came"]) == set(who) == set(st["alone"]), (k, st["name"])
            if "bring" in st:
                assert st["bring"][0] in MOTHERS and st["bring"][1] in keys, (k, st["name"])
            for sp in st.get("stops", []):
                assert sp["key"] and sp["name"] and sp["where"] and sp["lines"] and sp["fl"] in (0, 1) and len(sp["look"]) == 2, (k, sp)
                assert set(sp.get("lines_if", {})) <= flags, (k, sp["key"])
                for b in sp.get("ask", {}).get("options", []):
                    assert b["label"] and b["text"] and b["say"] and b["vote"] in (0, 1), (k, sp["key"])
                    check_outcome(k, b)
            if "moot" in st:
                assert set(st["moot"]["base"]) <= flags, k
                for b in (st["moot"]["won"], st["moot"]["lost"]):
                    assert b["flag"] and len(b["say"]) == 3, k
                    check_outcome(k, b)
            assert set(st.get("easier", {})) <= flags, (k, st["name"])
            for w in st.get("ways", {}).values():
                assert st["kind"] == "land" and w["flag"] and w["done"] and all(len(ln) == 3 and all(ln) for ln in w["done"]), (k, st["name"])
                check_outcome(k, w)
            assert not st.get("board") or (st["kind"] == "jumpers" and st["captain"]), (k, st["name"])
            for ln in st.get("start", []) + st.get("done", []) + st.get("beats", []) + st.get("after", []):
                assert len(ln) == 3 and all(ln), (k, ln)
            ask = st.get("ask")
            if ask:
                assert ask["who"] and ask["frm"] and ask["line"] and len(ask["options"]) == 2, (k, st["name"])
                assert ask.get("when", "") in ("", "alive") and (not ask.get("when") or ask["other"]), (k, st["name"])
                for b in ask["options"] + ([ask["other"]] if "other" in ask else []):
                    assert b["label"] and b["flag"], (k, b)
                    check_outcome(k, b)
        for st in s["steps"] + [b for b in s["finale"] if "at" in b]:
            assert "mother" in st or st["at"] in keys or st["at"] == "home", (k, st["name"])
        for b in s["finale"]:
            assert b["label"] and b["result"] and b["news"] and b["flag"], k
            assert not end or end.get("when", "") == "" or end["other"]["result"], k
            assert not fs or not set(b) & {"kind", "foe", "tier", "poster"}, (k, b["label"])
            assert b.get("poster", s["side"]) in SIDES or b.get("poster", s["side"]) in orgs, k
            assert not end or b["text"], (k, b["label"])
            check_outcome(k, b)
            if b.get("dead"):
                assert b["board"] and b["dead"]["news"] and b["dead"]["result"] and b["dead"]["flag"], k
                check_outcome(k, b["dead"])
            for at, good, n in b.get("stock", []):
                assert at in keys and good in commodities and n > 0, (k, at, good)
