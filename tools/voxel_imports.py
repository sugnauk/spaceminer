#!/usr/bin/env python3
"""Turns off "fix alpha border" in the import settings of every voxel model.

With it on, Godot paints the empty texels of a model's sheet in the colours next
to them: nothing shows that, the file is half as big again, and the browser build
(godot/src/art/packed_tex.gd) would take the paint for solid voxels.
New models get the right setting from voxlib.py. CI runs this before importing,
for models made before that.
  python3 tools/voxel_imports.py
"""
import glob
import os

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "voxel")
ON, OFF = "process/fix_alpha_border=true", "process/fix_alpha_border=false"

n = 0
for path in glob.glob(os.path.join(HERE, "vx_*.png.import")):
    if path.endswith("_vol.png.import"):
        continue               # the rocks: only read by tools/bake_volumes.gd, never shipped
    with open(path) as f:
        text = f.read()
    if ON in text:
        with open(path, "w") as f:
            f.write(text.replace(ON, OFF))
        n += 1
print("voxel_imports: %d changed" % n)
