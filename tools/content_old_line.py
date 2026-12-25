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
                 done=[["Posy Lund", "The Works", "Cranes. Doors. Heating! There's a board here with eight lamps on it, one for each station on the line. Ours just went green."]]),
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
}
