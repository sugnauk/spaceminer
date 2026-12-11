"""Blender side of the voxel pipeline: build a bevelled voxel mesh from a grid,
save it as an editable .blend and render a beauty preview (3/4 view plus a
top-down view, as in the game) with Cycles."""
import math
import os

import bpy  # noqa: I001  (bpy must load before bmesh)
import bmesh
import numpy as np

import voxlib as V


def _srgb_to_lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _material(idx):
    name = "vox_%d" % idx
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    if idx < len(V.MATERIALS):
        _n, col, emit, metal = V.MATERIALS[idx]
        rgb = [_srgb_to_lin(v) for v in V.hex_rgb(col)]
    else:
        emit, metal = (1.2, 0) if idx in (V.TINT_CRYSTAL, V.TINT_CORE) else (0.3, 0.3)
        rgb = [_srgb_to_lin(v) for v in ((80, 230, 220) if emit > 1 else (220, 160, 70))]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Metallic"].default_value = metal * 0.6
    p.inputs["Roughness"].default_value = 0.55 - metal * 0.2
    if emit > 0:
        p.inputs["Emission Color"].default_value = (*rgb, 1)
        p.inputs["Emission Strength"].default_value = emit * 2.0
    return m


def build_mesh(grid, name):
    sx, sy, sz = grid.shape
    bm = bmesh.new()
    mats = {}
    occ = np.pad(grid != 0, 1)
    ii, jj, kk = np.nonzero(grid)
    faces = [((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
             ((-1, 0, 0), [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)]),
             ((0, 1, 0), [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)]),
             ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
             ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
             ((0, 0, -1), [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)])]
    vcache = {}

    def vert(p):
        v = vcache.get(p)
        if v is None:
            v = bm.verts.new((p[0] - sx / 2.0, p[1] - sy / 2.0, p[2]))
            vcache[p] = v
        return v

    for i, j, k in zip(ii, jj, kk):
        m = int(grid[i, j, k])
        slot = mats.setdefault(m, len(mats))
        for (dx, dy, dz), quad in faces:
            if occ[i + 1 + dx, j + 1 + dy, k + 1 + dz]:
                continue
            f = bm.faces.new([vert((i + a, j + b, k + c)) for a, b, c in quad])
            f.material_index = slot
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    for m, slot in sorted(mats.items(), key=lambda t: t[1]):
        me.materials.append(_material(m))
    bpy.context.scene.collection.objects.link(ob)
    bev = ob.modifiers.new("bevel", "BEVEL")
    bev.width = 0.12
    bev.segments = 1
    bev.limit_method = "ANGLE"
    return ob


def build_and_render(grid, name, save=True, render=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 48
    s.cycles.use_denoising = True
    s.render.film_transparent = False
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Punchy"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.004, 0.008, 0.02, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    s.world = w
    ob = build_mesh(grid, name)
    sx, sy, sz = grid.shape
    span = max(sx, sy)
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.0
    sun.angle = math.radians(4)
    sun_ob = bpy.data.objects.new("sun", sun)
    # top-left sun, as in the game: from -x, +y (up the image), above
    sun_ob.rotation_euler = (math.radians(42), 0, math.radians(-135))
    s.collection.objects.link(sun_ob)
    fill = bpy.data.lights.new("fill", "SUN")
    fill.energy = 0.6
    fill.color = (0.45, 0.6, 1.0)
    fill_ob = bpy.data.objects.new("fill", fill)
    fill_ob.rotation_euler = (math.radians(60), 0, math.radians(60))
    s.collection.objects.link(fill_ob)
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_d)
    s.collection.objects.link(cam)
    s.camera = cam
    if save:
        os.makedirs(V.SOURCE, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(V.SOURCE, name + ".blend"), compress=True)
    if not render:
        return
    os.makedirs(V.PREVIEW, exist_ok=True)
    from PIL import Image
    shots = []
    # 3/4 beauty view and the in-game top-down view
    for label, rot, dist in (("34", (math.radians(55), 0, math.radians(-35)), 1.0),
                             ("top", (0, 0, 0), 1.0)):
        cam.rotation_euler = rot
        d = rot_dir(rot)
        cam.location = (d[0] * span * 3, d[1] * span * 3, sz * 0.4 + d[2] * span * 3)
        cam_d.ortho_scale = span * (1.35 if label == "34" else 1.12)
        cam_d.clip_end = span * 10
        s.render.resolution_x = 640
        s.render.resolution_y = 480
        p = os.path.join(V.PREVIEW, "_%s_%s.png" % (name, label))
        s.render.filepath = p
        bpy.ops.render.render(write_still=True)
        shots.append(Image.open(p).convert("RGB"))
        os.remove(p)
    sheet = Image.new("RGB", (1280, 480))
    sheet.paste(shots[0], (0, 0))
    sheet.paste(shots[1], (640, 0))
    sheet.save(os.path.join(V.PREVIEW, name + ".png"))


def rot_dir(rot):
    """Unit vector the camera looks back along (its local +Z) for an XYZ Euler."""
    from mathutils import Euler, Vector
    return Euler(rot, "XYZ").to_matrix() @ Vector((0, 0, 1))
