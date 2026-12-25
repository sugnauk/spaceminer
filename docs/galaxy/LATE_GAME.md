# Late game: the old line, the harbour, the ship collection

Roadmap step 9.5b (b) and (c). Angus approved the plan and the ring harbour ("A, the ring") on 2026-12-25. Each part is its own pull request, with still pictures from the game shown before it merges.

**The idea.** The dead blue-stripe freight company from the story Clean Skies (Tarrant, Posy Lund, Abandoned Works; gone 30 years, its guard machines still on) left three big stations (first planned as eight; Angus, 2026-12-25: "why so many outposts"). You find each one shut, take it back on foot and open it. Robots staff it, one person runs it.

## Part 1: ring harbour and ship collection (built)
`careers/harbour.gd`, `stations/harbour_view.gd`, `ui/fleet_book.gd`, `art/voxel/pipeline/harbour.py`, tests in the group `harbour`, pictures with `godot/tools/harbour_shot.gd`. How it works: `docs/SYSTEMS.md`.

## Part 2: The Works and the first lane (built)
`galaxy/old_line.gd`, `galaxy/line_yards.gd`, `stations/line_deck.gd`, `tools/content_old_line.py`, tests in the group `line`. How it works: `docs/SYSTEMS.md`. Each station's first mission plays on its own deck, shut and dark (`stations/line_dead.gd`).

The Works (Abandoned Works) repairs any ship and fits it the usual upgrade marks (no upgrades of its own: Angus, 2026-12-25, "too many different types of ship upgrades"). A lane home between open neighbours: no fuel used, your freighters on it.

## Part 3: The Trade House (built)
Central Free Port, shape "Ore terminal" (Angus's pick of three, 2026-12-25). Ida Penrose runs it. It hauls the ore you leave at other stations home, free; you still sell it yourself at ordinary prices. Angus: "the trade house sounds too op, the rest is fine", so it doesn't sell for you and takes no contraband. Same files as part 2.

## Part 4: The Gatehouse (built)
The Narrows, shape "Harbour light" (Angus's pick of three, 2026-12-25). Dr. Winifred Sloane runs it. Its boats come when you are losing a fight, its hospital heals you and your crew for nothing, and she passes on where something rare lies, one find at a time. Same files as part 2.

(The Works was also going to bring any ship of yours to you. Not needed: Ship > Fly this hull already does that anywhere.)

Three missions each, the last with a choice. At most one asks for help at a time, nothing is lost while you are away, and income collects at home. Stations you already own (`factions/colonies.gd`) stay and can join.

## Part 5: the first full run (built)
Chain `line_run`, two missions once all three are open: get the stolen timetable back, then bring eight ships home in one convoy, up to four of them your own haulers, with two boats from the Gatehouse. The choice at the end: the line's own freighters earn twice as much (for everybody), or your haulers do.

## Keep to
Still pictures, not videos. No human staff in the home base, robots instead. Stay off outposts, landmarks, the Clan war ending and the Oruun relic ships. Ordinary ore prices stay as they are.
