"""The old freight line (docs/galaxy/LATE_GAME.md): a chain for each of its
stations, three missions that take the station back, the last with a choice.
content_story.py joins them to STORIES and documents the fields.

Either ending opens the station: galaxy/old_line.gd STATIONS names the two
flags, `public` first. Somebody runs it afterwards, robots do the rest.
"""

OLD_LINE = {
    "line_works": dict(
        name="The Works", who="tarrant", side="wreckwrights", org="", need=0, gate="guided", charted="abandoned_works",
        pitch="There is a repair yard adrift at Abandoned Works, big enough for any ship. It has been shut for thirty years, and something inside keeps it swept.",
        steps=[
            dict(kind="aboard", at="abandoned_works", foe="", tier=2, name="Still on shift", job="clear", place="The Works", held="machine",
                 text="Go aboard the shut repair yard off %s and stop the guard machines that still patrol it",
                 brief="That freight company with the blue stripe had a yard out here. The company's gone. Nobody told the guards. Three of my best went in for the copper and came out faster than they went in.",
                 start=[["Posy Lund", "Private channel", "Hi! Posy Lund, engineer. I'd like the yard in one piece, please, so do shoot the guards and don't shoot the cranes."]],
                 done=[["Posy Lund", "The Works", "It's all here. Every tool on its hook. They went home one evening and meant to come back."]]),
            dict(kind="repair", at="abandoned_works", foe="pirates", tier=2, name="First light",
                 text="Mend the yard's old power relays off %s and keep the scavengers off them while your drone works",
                 brief="(Posy Lund) The yard gets its power from relays outside, and they're nearly fine. Nearly! Park beside one and let your drone at it. Somebody else has seen the lights flicker, so you'll have company.",
                 start=[["Posy Lund", "The Works", "I'll call out what comes on. So far that's one kettle."]],
                 done=[["Posy Lund", "The Works", "Cranes. Doors. Heating! There's a board here with three lamps on it, one for each station on the line. Ours just went green."]]),
            dict(kind="jumpers", at="abandoned_works", foe="pirates", tier=2, name="Finders keepers",
                 text="Break up the scavenger crew coming for the yard off %s",
                 brief="You lit it up, so now the whole Graveyard can see it. There's a crew on its way who say an empty yard belongs to whoever is parked in it. I'd be parked in it first.",
                 start=[["Posy Lund", "The Works", "I've locked the doors and I'm holding a very big spanner. Please hurry."]],
                 done=[["Posy Lund", "The Works", "They've gone! You can let go of the trigger. I can let go of the spanner."]]),
        ],
        ending=dict(who="Posy Lund", frm="The Works", side="wreckwrights",
                    line="So it's ours. Yours, I mean. I'd like to stay and run it, if you'll have me. One question before I paint the sign. Do we mend anybody who limps in, or only your ships?"),
        finale=[
            dict(label="Anybody who limps in", text="Haulers from all over bring their ships. A share of every bill waits for you at home.",
                 stand={"haulers": 70, "wreckwrights": 40}, credits=6000,
                 deeds={"tarrant": "Lost a yard full of copper, and gained somewhere to get his tug mended"},
                 news="A repair yard dead for thirty years opens its doors at Abandoned Works. The sign says all ships, any hour, and somebody has repainted the blue stripe.",
                 flag="works_public", result="The Works is open to everybody. Posy Lund runs it, and a share of every bill waits at your base."),
            dict(label="Only my ships", text="No queue and no strangers. Every upgrade there costs you half the credits.",
                 stand={"wreckwrights": 60, "haulers": -40}, credits=6000,
                 deeds={"tarrant": "Lost a yard full of copper to a pilot who wanted it all to themselves"},
                 news="The lights are back on in the old repair yard at Abandoned Works. The doors are not open. Whoever owns it now is not taking customers.",
                 flag="works_private", result="The Works is yours alone. Posy Lund runs it, and upgrades there cost you half the credits."),
        ]),
    "line_trade": dict(
        name="The Trade House", who="tarrant", side="haulers", org="", need=0, gate="guided", after=["line_works"], charted="free_port",
        pitch="The second lamp on Posy's board belongs to an ore terminal off the Central Free Port. It is dark, and somebody aboard still answers the radio.",
        steps=[
            dict(kind="aboard", at="free_port", foe="", tier=2, name="Closed for counting", job="clear", place="The Trade House", held="machine",
                 text="Go aboard the shut ore terminal off %s and stop the guard machines that keep its clerk indoors",
                 brief="Posy rang the next station down the line, for a laugh. A woman picked up and asked if we had an appointment. She's been in there thirty years, on and off. The guards let her in every morning. They won't let anybody else.",
                 start=[["Ida Penrose", "The Trade House", "Ida Penrose, accounts. The guards are very strict about visitors. I have written to somebody about it. Several times."]],
                 done=[["Ida Penrose", "The Trade House", "Oh, that's much quieter. Do wipe your feet. Eight silos, all full, all counted. I did them again on Tuesday."]]),
            dict(kind="salvage", at="free_port", foe="", tier=1, name="Thirty-one boxes",
                 text="Cut the line's lost ore boxes out of the wreckage off %s before somebody melts them down",
                 brief="(Ida Penrose) The last train out was hit two hours from here. Thirty-one boxes, never delivered. The customers have been very patient. Would you cut them loose, please? They have a blue stripe and a number.",
                 start=[["Ida Penrose", "The Trade House", "I shall tick them off as you go. I have had the page ready for some time."]],
                 done=[["Ida Penrose", "The Trade House", "Thirty-one. Thirty-one! I'm sorry. I have something in my eye. It's the dust, in here."]]),
            dict(kind="convoy", at="free_port", foe="pirates", tier=2, name="The first train out",
                 text="Escort a %d-ship ore train out of %s, the line's first in thirty years (%d must get through)",
                 brief="(Ida Penrose) The Works sent three haulers and the silos are open. It is the 6:40, and it is thirty years late. I should like it not to be any later. There are people out there who used to rob it, and I believe they have children now.",
                 start=[["Ida Penrose", "The Trade House", "The 6:40 is leaving. I have always wanted to say that again."],
                        ["Posy Lund", "The Works", "I've got the kettle on for them at this end. Bring them all, please!"]],
                 done=[["Ida Penrose", "The Trade House", "Delivered, signed for and entered. The second lamp is green. I can see it from my desk."]]),
        ],
        ending=dict(who="Ida Penrose", frm="The Trade House", side="haulers",
                    line="I've written your name at the top of the page. I hope that's all right. I shall stay, if there's a chair. One thing for the new book. Do we carry anybody's ore, or only yours?"),
        finale=[
            dict(label="Anybody's ore", text="Small miners ship with you too. A share of every load waits for you at home, and your own ore comes back six crates a trip.",
                 stand={"haulers": 70, "colonies": 40}, credits=6000,
                 deeds={"tarrant": "Asked for the copper in the old ore terminal, and was given a receipt"},
                 news="The ore terminal off the Central Free Port opens after thirty years. The first customer in the queue has kept his ticket the whole time.",
                 flag="trade_public", result="The Trade House is open to everybody. Ida Penrose runs it, brings your ore home from any station, and a share of every load waits at your base."),
            dict(label="Only mine", text="The boats fly for you alone. Your ore comes back twelve crates a trip.",
                 stand={"wreckwrights": 40, "haulers": -40}, credits=6000,
                 deeds={"tarrant": "Asked for the copper in the old ore terminal, and was shown the door by an accountant"},
                 news="The old ore terminal off the Central Free Port is lit again, and its boats fly full. They all fly to the same place, and the owner is not taking calls.",
                 flag="trade_private", result="The Trade House is yours alone. Ida Penrose runs it, and brings your ore home from any station, twice as much each trip."),
        ]),
}
