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
KINDS = ["jumpers", "convoy", "blockade"]
FOES = ["concord", "rust", "vharr", "pirates"]

STORIES = {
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
                 push=2, stand={"customs": 12, "concord": 6}, trust={"morrow": -3},
                 deeds={"okafor": "Exposed Dace Morrow's schedule racket at Crossroads, with your help",
                        "morrow": "Arrested for selling customs schedules, on your evidence"},
                 news="Crossroads lane warden Dace Morrow taken in for selling customs inspection schedules.",
                 flag="morrow_exposed", result="You turned Dace Morrow in. Customs remembers it."),
            dict(kind="blockade", foe="concord", tier=2, label="Take Morrow's deal", name="Morrow's offer", poster="lantern",
                 text="Run Morrow's last cargo past the customs cordon to the outpost off %s",
                 brief="(Morrow, on a private channel) Okafor pays in thanks. I pay in cash. One run past her cordon and we both forget your name.",
                 stand={"customs": -15}, trust={"morrow": 2}, credits=6000,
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
        pitch="Warmaster Teague is massing the Clan fleet for one big push. Admiral Holt means to end it on his own bridge.",
        steps=[
            dict(kind="jumpers", at="highbank", foe="rust", tier=1, name="Eyes of the Clan",
                 text="Hunt the Clan scout leader counting hulls off %s",
                 brief="Teague's scouts have been counting my hulls for a month. Take their leader before the numbers get home."),
            dict(kind="convoy", at="kepler", foe="rust", tier=2, name="Shells for the line",
                 text="Escort a %d-ship munitions convoy out of %s to the fleet (%d must get through)",
                 brief="A fleet without shells is a parade. The Clans know this convoy's route. I would like it to arrive anyway."),
            dict(kind="jumpers", at="crossroads", foe="rust", tier=2, name="The Warmaster's courier",
                 text="Run down the Clan courier carrying Teague's battle orders off %s",
                 brief="One courier carries his battle orders. Bring me those and I will know where the Red Anvil stands in the line."),
        ],
        flagship=dict(
            target="teague", foe="rust", ship="Red Anvil", model="vx_rust_capital", special="slam", fleet=[84, 92],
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
                brief="The Clan fleet is at Crossroads and so are we. Break the Red Anvil's pylons and I will put you through her hull.",
                launch="Boarding pod away. All guns, cover them!",
                aboard="Three marines with you, and a breach we can hold six minutes. Find Teague. End this.",
                support="Broadside! Hold on to something in there!",
                late="We can't hold the breach much longer. They're coming in behind you!",
                escape="Her reactor is going critical. Get back to that pod, now!",
                clear="We have you. Look back, pilot. You don't see that twice.")),
        finale=[
            dict(label="Teague in irons", stand={"concord": 14, "rust": -8}, credits=60000,
                 deeds={"holt": "Took Warmaster Teague's surrender after the Red Anvil was boarded", "teague": "Taken in irons off his own bridge"},
                 news="THE RED ANVIL IS GONE. Warmaster Halvard Teague taken alive on his own bridge by a single pilot and three marines. The Clan fleet is in full retreat.",
                 flag="teague_captured", result="You brought Teague back in irons. The Clans have a new Warmaster and a smaller fleet."),
            dict(label="Teague dead", stand={"concord": 8, "rust": -16}, credits=20000,
                 deeds={"holt": "Broke the Clan fleet the day the Red Anvil burned", "teague": "Died on the bridge of the Red Anvil"},
                 news="THE RED ANVIL IS GONE. Warmaster Halvard Teague killed on his own bridge as his flagship burned. The Clan fleet is in full retreat.",
                 flag="teague_killed", result="Teague died with the Red Anvil. The Clans have a new Warmaster and a long memory."),
        ]),
    "archivist": dict(
        name="The Reliquary", who="vosk", side="rust", org="", need=30, after=["cold_forges"],
        pitch="The Concord's Archivist stole the Clans' oldest banner for his vaults. High Banner Vosk wants it back, and him with it.",
        steps=[
            dict(kind="convoy", at="clan_hold", foe="concord", tier=1, name="Hide the relics",
                 text="Escort a %d-ship reliquary train out of %s before the Archivist's people find it (%d must get through)",
                 brief="Sorrel robs our dead and calls it study. Get what is left out of Bannerhold before his ships come back."),
            dict(kind="blockade", at="foundry", foe="concord", tier=2, name="Shield keys",
                 text="Run Kell's shield breakers past the Concord cordon to the outpost off %s",
                 brief="His ship wears relic shields. Kell has built something that cracks them. It has to get past his picket first."),
            dict(kind="jumpers", at="foundry", foe="concord", tier=2, name="The vault guard",
                 text="Break the Archivist's vault guard off %s",
                 brief="His vault guard flies ahead of him, always. Kill the guard and he has to come himself."),
        ],
        flagship=dict(
            target="sorrel", foe="concord", ship="Reliquary", model="vx_concord_capital", special="lance", fleet=[84, 92],
            gun="reliquary", paint="war_relic", title="Vaultbreaker",
            lines=dict(
                hail="Archivist Sorrel, aboard the Reliquary. You are about to damage things you cannot possibly understand.",
                forward="Take us forward. Some lessons need to be given in person.",
                open="The shields are... no matter. Nobody has ever set foot in here uninvited.",
                aboard="There are vermin in the archive. Seal every section.",
                vent="Forgive me. I am airing the room.",
                bridge="Four thousand years of relics in my hands, and you bring a rifle.",
                phase2="Enough. Curators, attend me. I will show you what the makers built.",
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
            dict(label="Sorrel in chains", stand={"rust": 14, "concord": -8}, credits=60000,
                 deeds={"vosk": "Took back the first banner, and the Archivist with it", "sorrel": "Taken in chains off the Reliquary"},
                 news="THE RELIQUARY IS LOST. Archivist Benedek Sorrel taken alive from his own bridge by a Clan boarding party of four. The Concord fleet has fallen back from Foundry.",
                 flag="sorrel_captured", result="You brought Sorrel back in chains. The Relic Order has a new Archivist, and the Clans have their banner."),
            dict(label="Sorrel dead", stand={"rust": 8, "concord": -16}, credits=20000,
                 deeds={"vosk": "Took back the first banner from the wreck of the Reliquary", "sorrel": "Died on the bridge of the Reliquary"},
                 news="THE RELIQUARY IS LOST. Archivist Benedek Sorrel killed on his own bridge as his flagship broke apart. The Concord fleet has fallen back from Foundry.",
                 flag="sorrel_killed", result="Sorrel died with his relics. The Relic Order will not forget who did it."),
        ]),
}


def validate_stories(people, orgs, contacts, commodities):
    import content_atlas
    keys = {r[0] for r in content_atlas._S}
    for k, s in STORIES.items():
        assert s["name"] and s["pitch"], k
        assert s["who"] in people, (k, s["who"])
        assert s["side"] in ("concord", "rust", "vharr"), k
        assert s.get("org", "") == "" or s["org"] in orgs, k
        assert -100 <= s["need"] <= 100, k
        for a in s.get("after", []):
            assert a in STORIES and a != k, (k, a)
        assert 2 <= len(s["steps"]) <= 6, k
        assert len(s["finale"]) == 2, k
        fs = s.get("flagship")
        if fs:
            assert fs["target"] in people and fs["foe"] in ("concord", "rust") and fs["foe"] != s["side"], k
            assert fs["ship"] and fs["model"] and fs["gun"] and fs["paint"] and fs["title"], k
            assert fs["special"] in ("slam", "lance") and len(fs["fleet"]) == 2, k
            assert set(fs["lines"]) == set(LINES) and set(fs["side"]) == set(SIDE_LINES), k
        for st in s["steps"] + ([] if fs else s["finale"]):
            assert st["kind"] in KINDS, (k, st["kind"])
            assert st["foe"] in FOES and st["foe"] != st.get("poster", s["side"]) or st["foe"] == "pirates", (k, st)
            assert 0 <= st["tier"] <= 4, k
            assert st["name"] and st["text"] and st["brief"], k
            n = st["text"].count("%")
            assert n == (3 if st["kind"] == "convoy" else 1), (k, st["name"], n)
        for st in s["steps"]:
            assert st["at"] in keys, (k, st["at"])
        for b in s["finale"]:
            assert b["label"] and b["result"] and b["news"] and b["flag"], k
            assert not fs or not set(b) & {"kind", "foe", "tier", "poster"}, (k, b["label"])
            assert b.get("poster", s["side"]) in ("concord", "rust", "vharr") or b["poster"] in orgs, k
            for f in b.get("stand", {}):
                assert f in ("concord", "rust", "vharr") or f in orgs, (k, f)
            for c in b.get("trust", {}):
                assert c in contacts, (k, c)
            for at, good, n in b.get("stock", []):
                assert at in keys and good in commodities and n > 0, (k, at, good)
            for p in b.get("deeds", {}):
                assert p in people, (k, p)
