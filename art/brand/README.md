# Brand art

The logo, loading screen and icons are built from the game's own art, so they can be
re-rendered whenever ships or planets change.

1. `python3 tools/brand_render.py` renders the voxel scenes with Blender's Python module
   (`pip install bpy`) from `art/voxel/source/*.vox` into `renders/` (`battle`, `icon`,
   `word_armour`, `word_neon`; `--quick` for fast previews).
2. HD planets come from the game's planet renderer (needs a display; use `xvfb-run` on a server):
   `godot --rendering-driver opengl3 --resolution 2048x2048 --path godot -s tools/brand_planet.gd -- art/brand/renders/planet_temperate.png 2048 temperate 1041 0.9 0.9,0.15,0.45 50 51 0.9 0.92`
   (also `gas 77 1.0 0.9,0.1,0.4 50 51 0 0.92` and `frozen 303 0.7 0.9,0.2,0.4 50 51 0 0.92`).
3. `python3 tools/brand.py` composites everything into `godot/assets/brand/` (logo, splash,
   splash.json with the animated spots, icons) and `godot/assets/brand/web/` (favicon and
   home-screen icons), and updates the overlay positions in `godot/web/shell.html`.
   `python3 tools/brand.py --options` writes the logo candidates to `options/`.

Names, factions and ships are our own. Never use other games' names or logos.
