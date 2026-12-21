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

Names are our own. Never reuse Star Citizen names. Tone: grounded, dry.
"""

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
        for st in s["steps"] + s["finale"]:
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
            assert b.get("poster", s["side"]) in ("concord", "rust", "vharr") or b["poster"] in orgs, k
            for f in b.get("stand", {}):
                assert f in ("concord", "rust", "vharr") or f in orgs, (k, f)
            for c in b.get("trust", {}):
                assert c in contacts, (k, c)
            for at, good, n in b.get("stock", []):
                assert at in keys and good in commodities and n > 0, (k, at, good)
            for p in b.get("deeds", {}):
                assert p in people, (k, p)
