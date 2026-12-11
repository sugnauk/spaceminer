# Native Beltbreaker — Godot 4.8 RC3
Open project.godot in Godot 4.8 and press F6/F5 (main scene). GitHub Actions imports, tests and exports Windows and Linux executables. The original browser game remains at the repository root.

Native saves use user://beltbreaker.save, separate from browser local storage. This migration has not yet been browser-save tested and is not a drop-in save migration.

WASD/arrow keys fly; Space or mouse mines; E opens command; M opens planets; R returns to the nearest depot; wheel zooms; Escape closes command. Asteroids orbit at 14–23 world units per second, rotating on their axes. The art library contains individually authored pixel grids for ships and asteroid shapes with nearest-neighbour sampling. Planet backgrounds and station geometry remain basic. The native port needs compile, device and campaign playtesting.

Run native smoke: godot --headless --path godot -- --smoke
