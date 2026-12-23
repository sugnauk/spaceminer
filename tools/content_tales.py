"""Small stories you find in places (godot/src/stations/site_tale.gd).

Imported by content.py. One row a story:
  key     its name in the code, the models (vx_tl_<key>_*) and the save
  title   shown when you have seen all of it, and in Records
  where   the kinds of site it can turn up in (site_layout.gd themes)
  hint    shown in Records while it is still to be found
  clues   [short name, close-up model, what you see], three or four of them.
          They read in any order, and together they say what happened.

House rules: say what is there and never what it means. Nobody in them is in
the main story, and no faction is named unless the story needs it.
Every story gets a Codex entry by itself (codex_rows).
"""

TALES = [
    dict(key="late", title="The fourth place", where=["derelict"], hint="Somebody left a table laid in a deserted station.", clues=[
        ["The table", "vx_tc_late_bowl",
         "Three bowls of stew, left half eaten, and the chairs shoved back in a hurry. The fourth place was never touched. Its napkin is still folded."],
        ["The duty board", "vx_tc_late_board",
         "\"Ilse's shuttle: 18:10.\" Crossed out. \"19:00.\" Crossed out. \"20:30.\" Crossed out. Then, across all of it, in red: \"HULL ALARM. EVERYBODY GO.\""],
        ["The cake", "vx_tc_late_cake",
         "One slice is gone. The note beside it is in a different hand: \"Got in at nine and nobody home. Lovely banner. I'm coming after you. I.\""],
    ]),
    dict(key="biscuit", title="One bag each", where=["derelict"], hint="A child lived in a station that is empty now.", clues=[
        ["The drawings", "vx_tc_biscuit_picture",
         "Crayon, taped up low. Two grown-ups, two children, a ship, a sun. The orange cat is in every single one. In the last it has its own space helmet."],
        ["The food", "vx_tc_biscuit_sack",
         "Eight tins, every one opened and put down in a row where something small could reach. The sack has been clawed open from the bottom. There's hardly any left."],
        ["The note on the bed", "vx_tc_biscuit_note",
         "\"BISCUIT. They said one bag each and no animals. Dad cut you a door. Be good. I will come back when I am big.\" There's a hollow in the blanket about the size of a cat. It's warm."],
    ]),
    dict(key="signal", title="Talking them in", where=["derelict"], hint="Somebody stayed behind at a radio.", clues=[
        ["The marks on the wall", "vx_tc_signal_tally",
         "Forty-one strokes, in fives. Beside the first: \"Everyone's off but me.\" Beside the second: \"Heard the Marigold. No engines, drifting this way. Somebody should talk to them.\""],
        ["The radio", "vx_tc_signal_radio",
         "It still plays the last thing it sent. \"Morning, Marigold. Day forty-one. I can see your lights! Come in slowly, all nineteen of you. I'll be at the door.\""],
        ["The air bottles", "vx_tc_signal_bottle",
         "Forty empties, stacked as neatly as firewood. One a day. The last one is full, with a tag on it: \"For whoever's worst off.\""],
        ["The cups", "vx_tc_signal_cups",
         "Twenty cups round a cold kettle, borrowed from every cabin by the look of them. All twenty have been used."],
    ]),
    dict(key="truce", title="Your move", where=["bunker"], hint="Two people kept meeting in a bunker.", clues=[
        ["The game", "vx_tc_truce_board",
         "A board scratched into an ammunition crate, with a game half played. The pieces are spent cartridges, brass on one side and steel on the other."],
        ["The helmets", "vx_tc_truce_helmets",
         "One grey, one green, hung on the same nail. Those two sides fought over this rock for a whole winter."],
        ["The score", "vx_tc_truce_score",
         "Grey has won 31, green 29. Under it, in one hand: \"Your move. Not Thursday, though. We're shelling here on Thursday.\" And in another: \"Friday, then.\""],
    ]),
]


def codex_rows():
    """Records keeps every story you have seen all of, in what you read."""
    return [dict(key="tale_" + t["key"], cat="tales", title=t["title"], text="\n\n".join("%s. %s" % (c[0], c[2]) for c in t["clues"]), hint=t["hint"]) for t in TALES]


def validate_tales():
    themes = {"derelict", "bunker", "facility", "outpost", "cave"}
    keys = [t["key"] for t in TALES]
    assert len(set(keys)) == len(keys), "tale keys repeat"
    for t in TALES:
        assert 3 <= len(t["clues"]) <= 4, "%s: three or four clues" % t["key"]
        assert t["where"] and set(t["where"]) <= themes, "%s: unknown place" % t["key"]
        for c in t["clues"]:
            assert len(c) == 3 and c[1].startswith("vx_tc_") and 40 < len(c[2]) < 260, "%s: %s" % (t["key"], c[0])
