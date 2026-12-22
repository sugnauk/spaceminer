#!/usr/bin/env python3
"""Render brand art from the game's own voxel models.

This is the Blender half of the brand pipeline: the helpers that load the real
.vox models (art/voxel/source) as bevelled voxel meshes, light them and render
HD layers with Cycles into art/brand/renders/, and the app icon scene. The
loading screens and the title are in tools/brand_scenes.py, and tools/brand.py
puts the layers together. Needs `pip install bpy scipy`.

    python3 tools/brand_render.py               # the icon, full size
    python3 tools/brand_render.py --quick       # small and fast
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
sys.path.insert(0, os.path.join(ROOT, "art", "voxel", "pipeline"))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Vector  # noqa: E402

import voxlib as V  # noqa: E402
import vox_blender as VB  # noqa: E402

SRC = os.path.join(ROOT, "art", "voxel", "source")
OUT = os.path.join(ROOT, "art", "brand", "renders")
FONTS = os.path.join(ROOT, "godot", "assets", "fonts")
QUICK = "--quick" in sys.argv


# metres per voxel by hull class (art/voxel/pipeline/BRANDS.md)
SCALE = {"prospector": 0.18, "sparrow": 0.18, "kestrel": 0.18, "swift": 0.18, "cutter": 0.18,
         "dreadminer": 0.45, "forge": 0.45, "paragon": 0.45, "worldbreaker": 1.08,
         "leviathan": 0.72, "monarch": 0.72, "bastion": 0.72}


# ------------------------------------------------------------------ scene


def manifest(name):
    p = os.path.join(ROOT, "godot", "assets", "voxel", name + ".json")
    return json.load(open(p)) if os.path.exists(p) else {}


def fine(name):
    """Fine models have more, smaller voxels: this shrinks them back, so a
    scene's scales mean the same thing whatever a model is built from."""
    return float(manifest(name).get("fine", 1.0))


def reset(res, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = max(8, samples // 4) if QUICK else samples
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 4
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = res
    s.render.resolution_percentage = 50 if QUICK else 100
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.012, 0.02, 0.045, 1)
    bg.inputs[1].default_value = 1.0
    s.world = w
    return s


def material_boost(glow=2.0):
    """Key-art tweaks on the game palette: brighter rock so asteroids read,
    stronger glows so emissives bloom after compositing."""
    for m in bpy.data.materials:
        p = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
        if p is None:
            continue
        idx = int(m.name.split("_")[1]) if m.name.startswith("vox_") else -1
        if 0 <= idx < len(V.MATERIALS):
            name = V.MATERIALS[idx][0]
            if name.startswith("rock"):
                c = p.inputs["Base Color"].default_value
                p.inputs["Base Color"].default_value = (c[0] * 1.25, c[1] * 1.22, c[2] * 1.2, 1)
                p.inputs["Roughness"].default_value = 0.85
        if 0 <= idx < len(V.MATERIALS) and V.MATERIALS[idx][0].startswith("fire"):
            p.inputs["Emission Strength"].default_value *= 0.55    # keep the fire's colours
        elif p.inputs["Emission Strength"].default_value > 0:
            # tinted crystals and ore cores are big glowing areas: keep them softer
            p.inputs["Emission Strength"].default_value *= 1.0 if idx >= 240 else glow


def load(name, loc=(0, 0, 0), rot=(0, 0, 0), scale=None, centre=True):
    g = V.read_vox(os.path.join(SRC, name + ".vox"))
    ob = VB.build_mesh(g, name)
    if centre:
        # build_mesh centres x/y; centre z too so rotations pivot on the middle
        ob.data.transform(__import__("mathutils").Matrix.Translation((0, 0, -g.shape[2] / 2.0)))
    key = name.replace("vx_ship_", "")
    s = scale if scale is not None else SCALE.get(key, 0.5)
    s *= fine(name)
    ob.scale = (s, s, s)
    ob.location = loc
    ob.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    for mod in ob.modifiers:
        if mod.type == "BEVEL":
            mod.width = 0.14
    bpy.context.view_layer.update()   # so matrix_world is current for anchors
    return ob


def fast_mesh(g, name):
    """VB.build_mesh for models of a million voxels: numpy faces, no bevel."""
    occ = np.pad(g != 0, 1)
    verts, mats = [], []
    for ax in range(3):
        for way in (1, -1):
            open_ = ~np.roll(occ, -way, ax)[1:-1, 1:-1, 1:-1] & (g != 0)
            p = np.argwhere(open_)
            q = np.zeros((len(p), 4, 3))
            u, v = (ax + 1) % 3, (ax + 2) % 3
            ring = [(0, 0), (1, 0), (1, 1), (0, 1)]
            for k, (a, b) in enumerate(ring if way > 0 else ring[::-1]):
                q[:, k] = p
                q[:, k, ax] += way > 0
                q[:, k, u] += a
                q[:, k, v] += b
            verts.append(q)
            mats.append(g[open_])
    q = np.concatenate(verts).reshape(-1, 3) - np.array(g.shape) / 2.0
    mats = np.concatenate(mats)
    n = len(mats)
    me = bpy.data.meshes.new(name)
    me.vertices.add(n * 4)
    me.vertices.foreach_set("co", q.astype(np.float32).ravel())
    me.loops.add(n * 4)
    me.loops.foreach_set("vertex_index", np.arange(n * 4, dtype=np.int32))
    me.polygons.add(n)
    me.polygons.foreach_set("loop_start", np.arange(0, n * 4, 4, dtype=np.int32))
    used, slot = np.unique(mats, return_inverse=True)
    for m in used:
        me.materials.append(VB._material(int(m)))
    me.polygons.foreach_set("material_index", slot.astype(np.int32))
    me.update(calc_edges=True)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def mothership(fleet, loc, rot, scale):
    """A faction's mothership (art/voxel/pipeline/motherships.py), built fresh:
    its voxels are never saved as .vox."""
    import motherships as MS
    got = {}
    keep = MS.Mother.write
    MS.Mother.write = lambda b, name, harbour: got.update(g=b.g.copy())
    try:
        getattr(MS, fleet)()
    finally:
        MS.Mother.write = keep
    ob = fast_mesh(got["g"], "mother_" + fleet)
    ob.scale = (scale,) * 3
    ob.location = loc
    ob.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.context.view_layer.update()
    return ob


def blast(k, loc, scale, rot=(0, 0, 0)):
    """A frame of the game's voxel ship explosion, lighting what is round it."""
    ob = load("vx_fx_blast_%d" % k, loc=loc, rot=rot, scale=scale)
    ob.visible_shadow = False
    light_point(loc, scale * scale * 6e4, (1.0, 0.5, 0.18), scale * 12, "blast")
    return ob


def emissive(name, rgb, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (*rgb, 1)
    e.inputs[1].default_value = strength
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(e.outputs[0], o.inputs[0])
    return m


def beam(a, b, radius, rgb=(1.0, 0.45, 0.08), strength=30.0, name="beam"):
    """Mining laser: an emissive core cylinder from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.name = name
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    ob.data.materials.append(emissive(name + "_m", rgb, strength))
    ob.visible_shadow = False
    return ob


def light_sun(rot, energy, color=(1, 1, 1), angle=3.0, name="sun"):
    L = bpy.data.lights.new(name, "SUN")
    L.energy = energy
    L.color = color
    L.angle = math.radians(angle)
    ob = bpy.data.objects.new(name, L)
    ob.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    bpy.context.scene.collection.objects.link(ob)
    return ob


def light_point(loc, energy, color, radius=2.0, name="pt"):
    L = bpy.data.lights.new(name, "POINT")
    L.energy = energy
    L.color = color
    L.shadow_soft_size = radius
    ob = bpy.data.objects.new(name, L)
    ob.location = loc
    bpy.context.scene.collection.objects.link(ob)
    return ob


def light_area(loc, target, size, energy, color, name="area"):
    L = bpy.data.lights.new(name, "AREA")
    L.energy = energy
    L.color = color
    L.size = size
    ob = bpy.data.objects.new(name, L)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)
    return ob


def camera(loc, target, lens=50, ortho=None):
    cd = bpy.data.cameras.new("cam")
    cd.lens = lens
    cd.clip_end = 100000
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    cam = bpy.data.objects.new("cam", cd)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


# Dreadminer mining hardpoints (vx_ship_dreadminer.json "muzzle" anchors / 1.5,
# at the laser heads' height), in mesh coordinates centred on the model
DREAD_MUZZLES = [(63, -4.5, -11.5), (63, 4.5, -11.5)]


def anchors(name, key):
    """A model's anchors from its game manifest, in mesh coordinates (voxels,
    centred: game px / voxel size, y flipped)."""
    d = manifest(name)
    v = float(d.get("voxel", 1.5)) * fine(name)
    return [(a[0] / v, -a[1] / v, 0.0) for a in d["anchors"].get(key, [])]


def fade_material(name, rgb, strength):
    """Emission that fades out along the object's generated Z (base to tip)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 1.6
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (*rgb, 1)
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], inv.inputs[1])
    nt.links.new(inv.outputs[0], pw.inputs[0])
    nt.links.new(pw.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], e.inputs[1])
    nt.links.new(pw.outputs[0], mix.inputs[0])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(e.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], o.inputs[0])
    return m


def streak(a, b, r0, r1, rgb, strength, name="streak"):
    """Tapered glowing streak from a (bright, radius r0) to b (faded, r1)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=r0, radius2=r1, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.name = name
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    ob.data.materials.append(fade_material(name + "_m", rgb, strength))
    ob.visible_shadow = False
    return ob


def engines(ship, name, length, radius, rgb=(0.35, 0.7, 1.0), strength=12.0):
    """Engine trails streaming back (-x) from the model's engine anchors."""
    out = []
    back = (ship.matrix_world.to_3x3() @ Vector((-1, 0, 0))).normalized()
    for k, a in enumerate(anchors(name, "engine")):
        p = ship.matrix_world @ Vector(a)
        out.append(streak(p, p + back * length, radius, radius * 0.15, rgb, strength, "%s_trail%d" % (name, k)))
        light_point(p, radius * 400, rgb, radius, "%s_glow%d" % (name, k))
    return out


def bolt(a, direction, length, radius, rgb, strength=30.0, name="bolt"):
    """A plasma / cannon bolt: short streak, bright head at a."""
    a = Vector(a)
    return streak(a, a - Vector(direction).normalized() * length, radius, radius * 0.3, rgb, strength, name)


def to_px(p):
    """World point -> pixel in the full-size render (top-left origin)."""
    from bpy_extras.object_utils import world_to_camera_view
    bpy.context.view_layer.update()
    s = bpy.context.scene
    v = world_to_camera_view(s, s.camera, Vector(p))
    return [round(v.x * s.render.resolution_x, 1), round((1 - v.y) * s.render.resolution_y, 1)]


def render(name, meta=None, glow=2.0):
    os.makedirs(OUT, exist_ok=True)
    s = bpy.context.scene
    if meta is not None:
        meta["size"] = [s.render.resolution_x, s.render.resolution_y]
    material_boost(glow)
    p = os.path.join(OUT, name + ".png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    if meta is not None:
        with open(os.path.join(OUT, name + ".json"), "w") as f:
            json.dump(meta, f, indent=1)
    print("rendered", p)


# ----------------------------------------------------------------- scenes


def scene_icon():
    """The app icon: the Kestrel from above, nose down, lit cool blue and
    violet from the sides."""
    reset((1024, 1024), 96)
    w = bpy.context.scene.world.node_tree.nodes["Background"]
    w.inputs[0].default_value = (0.1, 0.1, 0.2, 1)
    w.inputs[1].default_value = 1.0
    s = load("vx_ship_kestrel", rot=(0, 34, -90), scale=0.8)
    light_area((-40, -60, 60), (0, 0, 0), 40, 2.6e5, (1, 0.97, 0.93))
    light_area((60, 30, 30), (0, 0, 0), 40, 3e5, (0.2, 0.6, 1))
    light_area((-60, 40, 0), (0, 0, 0), 40, 2.4e5, (0.8, 0.25, 1))
    engines(s, "vx_ship_kestrel", 40, 1.2, (0.08, 0.5, 1), 2.6)
    camera((0, -150, 6), (0, 0, -2), lens=71)
    render("icon", glow=0.5)


def word_grid(main_height_vox, depth):
    """Rasterise the two-line title (tools/brand.py title_mask: heavy italic
    main word, tracked line beneath) into a voxel slab. Returns
    (main-word mask, sub-line mask, empty grid), x right, y up."""
    sys.path.insert(0, HERE)
    import brand
    from PIL import Image
    mask, mb, sbx, size = brand.title_mask(1600)
    k = main_height_vox / float(mb[3] - mb[1])
    W, H = mask.size
    small = mask.resize((max(1, int(W * k)), max(1, int(H * k))), Image.BOX)
    a = np.asarray(small) > 110
    split = int((mb[3] + (sbx[1] if sbx else H)) / 2 * k)
    main = a.copy()
    main[split:, :] = False
    sub = a & ~main
    flip = lambda m: m[::-1, :].T
    main, sub = flip(main), flip(sub)
    return main, sub, np.zeros(main.shape + (depth,), np.uint8)


if __name__ == "__main__":
    scene_icon()
