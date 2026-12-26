# Brand art

The logo, loading screen and icons are built from the game's own art, so they can be
re-rendered whenever ships or planets change.

1. `python3 tools/brand_logo.py [ship] [words] [icon]` (logo and app icon: the Cruiser, drawn by
   `fine_cruiser.py`) and `python3 tools/brand_scenes.py [belt] [camp] [maw] [words]` (loading
   screens and their title) render the voxel scenes with Blender's Python module
   (`pip install bpy scipy`) from `art/voxel/source/*.vox` into `renders/`.
2. HD planets come from the game's planet renderer (needs a display; use `xvfb-run` on a server):
   `godot --rendering-driver opengl3 --resolution 2048x2048 --path godot -s tools/brand_planet.gd -- art/brand/renders/planet_gas.png 2048 gas 77 1.0 0.9,0.1,0.4 50 51 0 0.92`
   (also `frozen 303 0.7 0.9,0.2,0.4 50 51 0 0.92`).
3. `python3 tools/brand.py` puts everything together in `godot/assets/brand/`: `logo.png`,
   `boot.png` (the engine's first picture), `splash.json` (each loading screen's bar, colours and
   glowing spots), the icons, and `web/` (the loading screens, favicon and home-screen icons). It
   also updates the list of screens in `godot/web/shell.html`. `brand.py logo` leaves the loading
   screens alone.

To add a loading screen, add a scene to `brand_scenes.py` and a function to `SCREENS` in `brand.py`.
`tools/brand_cast.py` stands people in armour, animals, giants, space animals and ships in a scene. A
giant's pose is kept in `poses/`; a new one is taken from the game by `godot/tools/pose_dump.gd`.
Keep the title's corner free, and what matters above y 800: a wide phone shows only the top 880 and draws
the progress bar under that.

Names, factions and ships are our own. Never use other games' names or logos.
