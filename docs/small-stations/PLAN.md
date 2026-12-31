# The small stations: layouts and plan

The last part of job 5: Farwatch, Pale Reach, Abandoned Works, Broodfall and Ironwake. No ride: you walk everywhere.
**Layouts only. Nothing is built, and nothing should be until Angus says yes to the pictures here.**

## What changes from today
- Today each has the shared deck: a tower hall with five streets and trams out to five docks, and wide empty floor.
- Now: all five lifts in one place, one to four small places joined by short streets, homes and gardens round them. No trams.
- Same hull outline, same landmark, and the same shops that are open there today (`closed` in `faction_style.gd`).

| Station | Hull | Idea | Farthest shop on foot | Today, from two docks |
|---|---|---|---|---|
| Farwatch | colony | One street with the great dish at its end | 26 s | 29 s, 29 s |
| Pale Reach | colony_b | A camp round an open dig, the Relic in the middle | 25 s | 29 s, 40 s |
| Abandoned Works | colony | One long factory hall, lifts in the middle | 19 s | 26 s, 41 s |
| Broodfall | swarm | Burrows round one warm pool with the resin falls | 30 s | 27 s, 30 s |
| Ironwake | clans | A street along the old ore rails, from the bow to the shaft | 31 s | 38 s, 33 s |

Times are worked out from the plans at 104 units a second (`exchange.gd SPEED`), no sprinting: from the middle lift in the new layouts, from the main hangar and the shuttle pads today. Not measured in the game.

## Files
- `<station>.jpg` the picture, `<station>.json` the same plan as data, in the field names of `tube_plans.py` (`line` is empty; street tiles are `r` in `rows`). No `court` path, `at`, `docks` or `kinds` yet.
- `source/small.py` holds the layouts (`ST`) and checks hull, overlaps, tight shop rows and that every shop can be reached. Copy `source/` to `/tmp/w`, run `hulls.py` there, then `small.py [names]`.
- Scale: K 4.4, half that of the medium stations (2.2).

## How to build it (a suggestion, not tried)
1. Let `tube_plans.py` take a layout with no line: `ways` in place of `stops`, K 4.4, each area laid out by `tube_medium.py`'s strips.
2. `tube_deck.gd` with no line: no train, no picker, areas joined on foot. Check `plan_of()` users (map, routes, festivals, cups, `exchange_dock.hall_scene()`), which may expect a line.
3. Streets use what is there: `tube_courts`, `tube_hold`, `tube_burrows`.
4. New models, each needing stills: the dish and radio masts, the open dig and pale stones, dead presses and cooling tower homes, the pool, ore rails, shaft and winding gear. Look at what `station_marks`, `station_towers.py` and `tube_sights_own` already have first.
5. One PR a faction (independents, Broodfall, Ironwake), stills and a yes for each, one live before the next. Each needs a `changes/` fragment.
6. Phone graphics memory: measure one before building the rest.
