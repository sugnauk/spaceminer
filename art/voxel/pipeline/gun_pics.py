"""Pictures of every gun for the inventory, loadout and loot screens.

The models carried on foot (guns.py) are small, so here each is rebuilt at
four times the resolution first: stair steps smoothed, outer edges rounded
off and a seam cut wherever two materials meet. Blender (pip install bpy
scipy) then lights it like the menu icons.

    python3 art/voxel/pipeline/gun_pics.py [key ...]

Writes godot/assets/ui/guns.png and guns.json (names in cell order). Naming
some guns redraws or adds only those.
"""
import glob
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools"))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

OUT = os.path.join(V.REPO, "godot", "assets", "ui")
W, H = 480, 192            # px of one picture
COLS = 4


def smooth2(g):
    """Twice the size in x and z, stair steps cut (Scale2x on every y slice)."""
    p = np.pad(g, ((1, 1), (0, 0), (1, 1)))
    c, l, r, d, u = p[1:-1, :, 1:-1], p[:-2, :, 1:-1], p[2:, :, 1:-1], p[1:-1, :, :-2], p[1:-1, :, 2:]
    ok = (l != r) & (d != u)
    out = np.empty((g.shape[0] * 2, g.shape[1], g.shape[2] * 2), np.uint8)
    out[0::2, :, 0::2] = np.where(ok & (l == d), l, c)
    out[1::2, :, 0::2] = np.where(ok & (r == d), r, c)
    out[0::2, :, 1::2] = np.where(ok & (l == u), l, c)
    out[1::2, :, 1::2] = np.where(ok & (r == u), r, c)
    return out


def finer(g):
    g = g.transpose(0, 2, 1)[:, ::-1]          # carried lying flat: stand it up, grip down
    i = np.nonzero(g)
    g = g[tuple(slice(a.min(), a.max() + 1) for a in i)]
    g = np.repeat(smooth2(smooth2(g)), 4, axis=1)
    g = np.pad(g, 2)
    solid = g > 0
    # seams: the skin sinks one voxel along every change of material
    for y, step in ((np.argmax(solid, axis=1), 1), (g.shape[1] - 1 - np.argmax(solid[:, ::-1], axis=1), -1)):
        X, Z = np.nonzero(solid.any(axis=1))
        skin = np.zeros(solid.any(axis=1).shape, int)
        skin[X, Z] = g[X, y[X, Z], Z]
        seam = np.zeros(skin.shape, bool)
        seam[1:] |= (skin[1:] != skin[:-1]) & (skin[1:] > 0) & (skin[:-1] > 0)
        seam[:, 1:] |= (skin[:, 1:] != skin[:, :-1]) & (skin[:, 1:] > 0) & (skin[:, :-1] > 0)
        X, Z = np.nonzero(seam)
        g[X, y[X, Z], Z] = 0
    # round the edges: drop any voxel open on two or more different axes
    for _ in range(2):
        s = g > 0
        op = sum(((~np.roll(s, 1, a)) | (~np.roll(s, -1, a))).astype(int) for a in range(3))
        g[s & (op >= 2)] = 0
    return g


def render(key):
    import bpy
    from mathutils import Matrix, Vector
    from PIL import Image
    import brand_render as R
    s = R.reset((W * 2, H * 2), 40)
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.cycles.max_bounces = 3
    b = s.world.node_tree.nodes["Background"]
    b.inputs[0].default_value = (0.5, 0.6, 0.8, 1)
    b.inputs[1].default_value = 0.6
    ob = R.fast_mesh(finer(V.read_vox(os.path.join(V.SOURCE, "vx_gun_%s.vox" % key))), "gun")
    pts = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", pts)
    pts = pts.reshape(-1, 3)
    el, yaw = math.radians(16), math.radians(-24)
    back = np.array([math.sin(yaw) * math.cos(el), -math.cos(yaw) * math.cos(el), math.sin(el)])
    right = np.array([math.cos(yaw), math.sin(yaw), 0])
    up = np.cross(back, right)
    u, v = pts @ right, pts @ up
    # short guns are not blown up to the width of a rifle
    span = max(np.ptp(u), np.ptp(v) * W / H, 105) * 1.08
    mid = right * (u.max() + u.min()) / 2 + up * (v.max() + v.min()) / 2 + back * (pts @ back).mean()
    cam = R.camera(mid + back * span * 4, mid, ortho=span)
    cam.rotation_euler = Matrix((right, up, back)).transposed().to_euler()
    for d, e, col, ang in ((-right * 0.8 + up * 1.1 + back * 0.9, 3.8, (1, 0.96, 0.9), 8), (right + back * 0.5, 0.8, (0.6, 0.75, 1), 40),
                           (up * 0.8 - back + right * 0.6, 2.0, (0.6, 0.8, 1), 20)):
        L = R.light_sun((0, 0, 0), e, col, ang)
        L.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()
    for m in bpy.data.materials:
        p = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
        if p:
            p.inputs["Roughness"].default_value = 0.55
            p.inputs["Metallic"].default_value *= 0.35
            if p.inputs["Emission Strength"].default_value > 0:
                p.inputs["Emission Strength"].default_value = 0.9
    f = "/tmp/_gun_%s.png" % key
    s.render.filepath = f
    bpy.ops.render.render(write_still=True)
    im = Image.open(f).convert("RGBA").resize((W, H), Image.LANCZOS)
    os.remove(f)
    return im


def main():
    from PIL import Image
    built = sorted(os.path.basename(f)[7:-4] for f in glob.glob(os.path.join(V.SOURCE, "vx_gun_*.vox")))
    want = [a for a in sys.argv[1:] if a in built]
    path = os.path.join(OUT, "guns.png")
    old = json.load(open(os.path.join(OUT, "guns.json")))["names"] if want else []
    names = sorted(set(old) | set(want or built))
    want = want or names
    sheet = Image.new("RGBA", (COLS * W, (len(names) + COLS - 1) // COLS * H), (0, 0, 0, 0))
    if old:                                      # the others keep their pictures, wherever they move to
        was = Image.open(path).convert("RGBA")
        for i, n in enumerate(old):
            k = names.index(n)
            x, y = i % COLS * W, i // COLS * H
            sheet.paste(was.crop((x, y, x + W, y + H)), (k % COLS * W, k // COLS * H))
    for n in want:
        k = names.index(n)
        sheet.paste(render(n), (k % COLS * W, k // COLS * H))
    sheet.save(path)
    with open(os.path.join(OUT, "guns.json"), "w") as f:
        json.dump({"w": W, "h": H, "cols": COLS, "names": names}, f)


if __name__ == "__main__":
    main()
