"""Named characters (galaxy redesign task 10.3): about thirty persistent
people who live in the save and act through the sim. galaxy/people.gd
(`g.people`) reads this table from content.json PEOPLE.

Names are our own. Never reuse Star Citizen names.

Each person:
  name    full name with any title
  role    leader (heads a faction or an independent seat), admiral (a
          faction's fleet commander), boss (runs an organisation in ORGS),
          dealer (a smuggler contact: `contact` names the CONTACTS key),
          broker (runs an information desk: `broker` names the brokers.gd
          BROKERS key), rival (a pilot who competes with you: `rival` names
          what they do), guide (someone who finds you work of one kind and
          rings when they have it; careers/big_hunts.gd)
  side    the faction (concord, rust, vharr) or ORGS key they answer to,
          "" for nobody
  home    atlas key of the system they work from; you meet them by docking
          there
  title   their post, kept when a successor takes the seat
  line    who they are, in one line
  hello   what they say over the radio the first time you dock at their home
  seat    leaders of independent places only: true when the seat can fall.
          If an outside faction takes control of their home, they go into
          exile and come back when it is free again.
Admirals answer for their faction's fleet: a run of lost systems costs them
the command and a successor is named (SUCCESSORS, by side).
"""

ROLES = ["leader", "admiral", "boss", "dealer", "broker", "rival", "guide"]
RIVAL_KINDS = ["hunter", "trader"]

PEOPLE = {
    # --- the Aurelian Concord
    "marchetti": dict(name="Chancellor Odile Marchetti", role="leader", side="concord", home="concord_prime", title="Chancellor of the Concord",
                      line="Forty years in the Senate Spires. Speaks softly, signs slowly, never forgets a slight."),
    "holt": dict(name="Fleet Admiral Saskia Holt", role="admiral", side="concord", home="highbank", title="Fleet Admiral",
                 line="Commands the Concord line from Highbank. Wins by supply, not by daring."),
    "sorrel": dict(name="Archivist Benedek Sorrel", role="leader", side="concord", home="aurora", title="Archivist of the Relic Order",
                   line="Keeper of the relic vaults. Trades exotic tech for refined goods and asks where you found things."),
    "okafor": dict(name="Commissioner Lune Okafor", role="boss", side="customs", home="kepler", title="Customs Commissioner",
                   line="Runs every Concord inspector. Honest declarations buy her goodwill; lies are remembered."),
    # --- the peaceful races (factions/kith.gd has their work)
    "solune": dict(name="Envoy Solune", role="guide", side="oruun", home="crossroads", title="Envoy of the Oruun",
                   line="Speaks for five ships that arrived. Hums between sentences and does not notice."),
    "imbry": dict(name="Envoy Imbry", role="guide", side="thessil", home="crossroads", title="Envoy of the Thessil",
                  line="Forty years a healer, then an envoy. Will ask if you have eaten before asking why you came."),
    # --- the Rustbanner Clans
    "vosk": dict(name="High Banner Grenna Vosk", role="leader", side="rust", home="clan_hold", title="High Banner of the Clans",
                 line="Won the banner in a duel at Bannerhold. Pays debts, collects them, and enjoys both."),
    "haldane": dict(name="Warmaster Bryn Haldane", role="admiral", side="rust", home="anvil", title="Warmaster",
                    line="Commands the Clan fleets out of Smeltgate and points them at the Swarm. Took the post when the war council threw Teague out of it."),
    "kell": dict(name="Forgemistress Ada Kell", role="leader", side="rust", home="foundry", title="Forgemistress of the Keelyard",
                 line="Every Clan hull plate passes her inspection. Cut her supply and she sends the Warmaster."),
    # an outcast: he answers to nobody, so his standing with you is his own
    "teague": dict(name="Halvard Teague", role="leader", side="", home="ember", title="Captain of the outcasts",
                   line="Was Warmaster until he asked the clans for a war with the Concord. They struck his banner; he took the Red Anvil and forty hulls and left."),
    # --- the Vharr Swarm
    "voice": dict(name="The Thousandth Voice", role="leader", side="vharr", home="vharr_hive", title="Voice of the Hive",
                  line="A thousand makers in one vat, speaking as one. It designs everything the Swarm hatches. Heard only in intercepts, and never twice the same."),
    "sketh": dict(name="Brood-Marshal Sketh", role="admiral", side="vharr", home="broodfall", title="Brood-Marshal",
                  line="Bred to think alone, far from the Hive, so that it could command. It has been wondering about things ever since."),
    "ilith": dict(name="Envoy Ilith-of-the-Gate", role="leader", side="vharr", home="vharr_gate", title="Envoy at the Gate",
                  line="The one Vharr who trades with outsiders, at Vharr Gate only, in long careful silences.",
                  hello=["You smell of outside. It is not an insult. It is how we know you are not one of ours.",
                         "You will ask what we want. They all ask. We made six billion mouths, trader. What would you want?"]),
    # --- independent seats
    "breck": dict(name="Chair Ottoline Breck", role="boss", side="charter", home="free_port", title="Chair of the Charter Board", seat=True,
                  line="The merchant houses' chair. Keeps the free port free by keeping everyone in debt to it."),
    "dunne": dict(name="Warden-General Casimir Dunne", role="boss", side="toll_line", home="narrows", title="Warden-General", seat=True,
                  line="Holds the Narrows highway and charges every ship that uses it. Neutral for a fee."),
    "abara": dict(name="Speaker Nell Abara", role="boss", side="colonies", home="haven", title="Speaker of the Compact", seat=True,
                  line="Settler councils elected her to keep the factions out. So far it has worked."),
    "merriweather": dict(name="Elder Joss Merriweather", role="boss", side="frontier", home="pale_reach", title="Elder of the Gulf Pact", seat=True,
                         line="Oldest settler past the Gulf. Trades favours for fuel and remembers every rescue."),
    "garside": dict(name="Pell Garside", role="boss", side="prospectors", home="ember", title="Union boss",
                    line="Runs the Prospectors' Union hall. Fights for every claim, and every claim pays dues."),
    "tarrant": dict(name="Guildmaster Hobb Tarrant", role="boss", side="wreckwrights", home="abandoned_works", title="Guildmaster", seat=True,
                    line="Strips the dead company's yards by guild rules. Breaks the rules for the right price."),
    # --- syndicates
    "lamplighter": dict(name="The Lamplighter", role="boss", side="lantern", home="outlaw_port", title="Head of the Lantern Syndicate",
                        line="Nobody at Gallows Rock admits to having seen the Lamplighter. Everyone pays."),
    "slake": dict(name="Mother Slake", role="boss", side="cinder_hand", home="abandoned_works", title="Mother of the Cinder Hand",
                  line="Cooks for half the Clans and sells the rest, out of three dead freighters nobody will admit to having seen."),
    "cutler": dict(name="Greta Cutler", role="boss", side="shears", home="ironwake", title="Foreman of the Shears",
                 line="Built ships for thirty years until the yard threw her out. Now she takes them apart, and she is faster at it."),
    # --- dealers: the smuggler contacts of task 6.5, as people
    "crowe": dict(name="Vesna Crowe", role="dealer", side="lantern", home="outlaw_port", title="Fixer", contact="crowe",
                  line="Runs the Lantern Market's back stalls. Moves anything, to anywhere, for a cut."),
    "harrow": dict(name="Old Harrow", role="dealer", side="cinder_hand", home="clan_hold", title="Fixer", contact="harrow",
                   line="Clan cook with more product than the Clans can use. Wants it in Concord hands."),
    "tensho": dict(name="Mira Tensho", role="dealer", side="lantern", home="free_port", title="Fixer", contact="tensho",
                   line="Free-port broker. Legal on her dock, banned one jump away: that is her margin."),
    "quill": dict(name="Quill", role="dealer", side="cinder_hand", home="abandoned_works", title="Fixer", contact="quill",
                  line="Strips the dead company's vaults for cindrite and stims. Pays in cash, asks nothing."),
    "morrow": dict(name="Dace Morrow", role="dealer", side="lantern", home="crossroads", title="Fixer", contact="morrow",
                   line="Lane warden on the take. Knows which inspectors look away and when."),
    "listener": dict(name="The Listener", role="dealer", side="lantern", home="farwatch", title="Fixer", contact="listener",
                     line="Hears every ship that crosses the Gulf. Buys Vharr glass and sells it west."),
    "tallow": dict(name="Sim Tallow", role="dealer", side="shears", home="ironwake", title="Fixer", contact="tallow",
                   line="Weighs ore for the Clans by day and other people's ships by night. Never asks whose."),
    "fairweather": dict(name="Lucan Fairweather", role="boss", side="evening_set", home="aurora", title="Host of the Last Call",
                        line="Was the liner's purser the night she hit the rock. Everyone else left. He kept the keys, the guest list and the bar."),
    "lisle": dict(name="Percy Lisle", role="dealer", side="evening_set", home="narrows", title="Fixer", contact="lisle",
                  line="Runs the first-class lounge at the Narrows. Reads every passenger list, so he knows who isn't at home."),
    # --- brokers: the information desks of task 7.3, as people
    "ash": dict(name="Corvin Ash", role="broker", side="", home="crossroads", title="Data House keeper", broker="crossroads",
                line="Keeps the Four Lanes Data House. Pays for charts in silence and sells them in whispers."),
    "mott": dict(name="Sister Mott", role="broker", side="lantern", home="outlaw_port", title="Whisper stall keeper", broker="outlaw_port",
                 line="Sells rumours at the Lantern Market. Half are true, and she knows which half."),
    "okoro": dict(name="Delphine Okoro", role="broker", side="charter", home="free_port", title="Chart Room master", broker="free_port",
                  line="Runs the Mercato Chart Room for the merchant houses. Prices by the hour."),
    "faulk": dict(name="Tallyman Edric Faulk", role="broker", side="rust", home="anvil", title="Tallyman", broker="anvil",
                  line="Counts every Clan cargo through Smeltgate. Sells the count to anyone."),
    "hessil": dict(name="Hessil the Echo", role="broker", side="vharr", home="vharr_gate", title="Keeper of the echo chamber", broker="vharr_gate",
                   line="A Vharr who repeats what the Swarm hears, for outsiders who pay in charts.",
                   hello=["I was grown to repeat. Nobody asked if I would also listen. Bring me charts. We are always, always lost."]),
    "talbot": dict(name="Archivist Yun Talbot", role="broker", side="frontier", home="farwatch", title="Listening archivist", broker="farwatch",
                   line="Keeps the Earshot listening archive. Buys any signal the Dish has not heard."),
    # --- rivals
    "averill": dict(name="Hedda Averill", role="guide", side="", home="pale_reach", title="Hunter of giants",
                    line="Forty years on the trail of the biggest things alive, until one took her knee and an eye. Now she finds them, and somebody younger does the rest."),
    "marr": dict(name="Ysolde Marr", role="rival", side="", home="crossroads", title="Bounty hunter", rival="hunter",
                 line="The best hunter on the lanes, and she wants your warrants. Leave an outlaw too long and she takes them."),
    "haddon": dict(name="Felix Haddon", role="rival", side="", home="free_port", title="Haddon Freight", rival="trader",
                   line="Runs a fleet of fast haulers that fill shortages before the contracts do. Always one cargo ahead."),
}

# New names for a seat whose holder is ousted (by side). Our own.
# A person's own list (by their PEOPLE key) comes before their side's.
SUCCESSORS = {
    "marchetti": ["Chancellor Amadi Wren", "Chancellor Iva Sorensen"],
    "sorrel": ["Archivist Maren Holloway", "Archivist Tobias Renn"],
    "concord": ["Admiral Petra Lindqvist", "Admiral Matthias Ober", "Admiral Celine Darrow", "Admiral Ruben Achterberg"],
    "teague": ["Osk Rennick", "Hild Corrow"],
    "rust": ["Warmaster Ragna Thole", "Warmaster Eskil Varn", "Warmaster Tova Grieve", "Warmaster Jory Blackmoor"],
    "vharr": ["Brood-Marshal Thexa", "Brood-Marshal Ussk", "Brood-Marshal Kiriv", "Brood-Marshal Vael"],
    "marr": ["Corso Lund", "Petra Vane", "Hollis Grey"],
}


def validate_people(orgs, contacts, brokers_keys):
    import content_atlas
    keys = {r[0] for r in content_atlas._S}
    names = set()
    admirals = {}
    for k, p in PEOPLE.items():
        assert p["name"] and p["line"] and p["title"], k
        assert p["name"] not in names, (k, p["name"])
        names.add(p["name"])
        assert p["role"] in ROLES, (k, p["role"])
        assert p["home"] in keys, (k, p["home"])
        assert p["side"] in ("", "concord", "rust", "vharr") or p["side"] in orgs, (k, p["side"])
        if p["role"] == "dealer":
            assert p.get("contact") in contacts and contacts[p["contact"]]["system"] == p["home"], k
            assert contacts[p["contact"]]["name"] == p["name"], k
        if p["role"] == "broker":
            assert p.get("broker") in brokers_keys and p["broker"] == p["home"], k
        if p["role"] == "rival":
            assert p.get("rival") in RIVAL_KINDS, k
        if p["role"] == "admiral":
            assert p["side"] in SUCCESSORS and p["side"] not in admirals, k
            admirals[p["side"]] = k
        if p.get("seat"):
            assert p["role"] in ("leader", "boss"), k
    assert set(admirals) == {"concord", "rust", "vharr"}, admirals
    for c in contacts:
        assert any(p.get("contact") == c for p in PEOPLE.values()), c
    for b in brokers_keys:
        assert any(p.get("broker") == b for p in PEOPLE.values()), b
    for side, pool in SUCCESSORS.items():
        assert pool and not set(pool) & names, side
    assert 25 <= len(PEOPLE) <= 40, len(PEOPLE)
