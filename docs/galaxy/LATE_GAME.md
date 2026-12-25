# Late game: the old line, the harbour, the ship collection

Roadmap step 9.5b (b) and (c). Angus approved the plan and the ring harbour ("A, the ring") on 2026-12-25. Each part is its own pull request, with still pictures from the game shown before it merges.

**The idea.** The dead blue-stripe freight company from the story Clean Skies (Tarrant, Posy Lund, Abandoned Works; gone 30 years, its guard machines still on) left eight stations. You find each one shut, take it back on foot and open it. Robots staff it, one person runs it.

## Part 1: ring harbour and ship collection (built)
`careers/harbour.gd`, `stations/harbour_view.gd`, `ui/fleet_book.gd`, `art/voxel/pipeline/harbour.py`, tests in the group `harbour`, pictures with `godot/tools/harbour_shot.gd`. How it works: `docs/SYSTEMS.md`.

## Part 2: The Works and the first lane (built)
`galaxy/old_line.gd`, `galaxy/line_yards.gd`, `stations/line_deck.gd`, `tools/content_old_line.py`, tests in the group `line`. How it works: `docs/SYSTEMS.md`. Left for later: its first mission still goes through a derelict's rooms, not its own.

The Works (Abandoned Works) repairs any ship and fits it the usual upgrade marks (no upgrades of its own: Angus, 2026-12-25, "too many different types of ship upgrades"). A lane home between open neighbours: no fuel used, your freighters on it.

## Part 3: the other seven, two or three at a time (not started)
| Station | Where | What it does |
|---|---|---|
| The Deep Cut | Ember Verge | hauls ore home free |
| The Trade House | Central Free Port | sells where it pays best |
| The Rest Ring | Aurora Expanse | heals, keeps gear safe |
| The Gatehouse | The Narrows | sends help |
| The Long Shed | Crossroads | brings any ship to you |
| The Listening Post | Farwatch | tips on rare things |
| The Back Door | Haven | contraband |

Three missions each, the last with a choice. At most one asks for help at a time, nothing is lost while you are away, and income collects at home. Stations you already own (`factions/colonies.gd`) stay and can join.

## Part 4: the first full run (not started)
With all eight open and 40 ships, the whole line flies in one convoy.

## Keep to
Still pictures, not videos. No human staff in the home base, robots instead. Stay off outposts, landmarks, the Clan war ending and the Oruun relic ships. Ordinary ore prices stay as they are.
