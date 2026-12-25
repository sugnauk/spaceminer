# Mobile controls: where this stands (2026-12-25)

Paused at Angus's request, to be continued by anyone. Delete this file before merging.

**The ask:** "Rework the mobile controls"; what is wrong: "Just outdated in general".
**The pick:** B, "square tiles in a block" (over A, round buttons in an arc), chosen from still pictures.
Angus's standing rule: approved work merges once checks are green. They play the web version on an iPhone.

## Done
- `godot/src/ui/touch_pad.gd` (new): look and places of the buttons. `godot/src/ui/touch.gd`: what shows when, fingers, both layouts (flight, and `Foot` on foot).
- 14 new voxel icons (`art/voxel/pipeline/icons.py`, `godot/assets/ui/icons.*`).
- Flight: ability buttons, missiles and flares only with a hostile near, SCAN / UNLOAD / HOME otherwise, a gold bar for dock/land/board, drag off FIRE to aim, a tap on the radar opens the map.
- On foot: the same places; AIM (tap on/off) or BLOCK (held), CELL, STIM, two buttons to answer an offer, drag off FIRE to aim. The old Wristlink bar is gone: Wristlink, map, console and menu are the small buttons at the top.
- HUD moved from under the thumbs on touch: `hud.gd _touch_gauges()`, `suit_hud.gd _touch_layout()`, `foot_map.gd`, `visor.gd` (`tiles`).
- `game.gd fit_window()`: no rounding down on touch when it would shrink the buttons (Safari with its bars at 2 pixels a point). Worked out from the numbers, not seen on a phone.
- Tests: new `rework.test_touch_flight`; `test_touch_foot_v28`, `test_foot_zoom` and group `puzzles` pass with this code.

## Left
1. Take final stills of B and look at them: the last pictures are from before the final tile order, AIM, the offer buttons and the fourth small button. `godot/tools/touch_shot.gd` (usage in its header) does it at iPhone size.
   Check by eye: offer buttons, a shop, the home base, a relay chamber, a small screen (`size=1500x662`), switching touch on and off.
2. Run again on the final code: `tools/test.sh ui rework core missions`. `test_kiosk_v28`, `test_hub_reachability`, `test_hud_v028`, `test_controls_v26` and `test_interact_v058` passed before the last edits. The rest has not been run.
3. An entry for `touch_pad` in `docs/SYSTEMS.md` (the `touch` one there still holds).
4. Merge main, open the pull request (patch notes are in `changes/mobile-controls.md`), merge when green.
5. Nobody has tried it on a real iPhone.
