#!/usr/bin/env python3
"""Render the Beltbreaker brand art scenes from the game's own voxel models.

This is the Blender half of the brand pipeline. It loads the real .vox models
(art/voxel/source), builds them as bevelled voxel meshes with the game palette
(art/voxel/pipeline/vox_blender.py), lights them like key art and renders HD
layers with Cycles into art/brand/renders/. tools/brand.py then composites
those layers with the starfield, bloom and the wordmark into the logo,
loading screen and icons.

Needs Blender's Python module: `pip install bpy` (Python 3.13 -> bpy 5.x).

    python3 tools/brand_render.py               # every scene, full size
    python3 tools/brand_render.py hero --quick  # one scene, small and fast

Scenes: hero (16:9 loading screen), icon (square app icon), word (the
voxel-built BELTBREAKER wordmark), emblem (ship and rock badge for the logo).
Re-run it after ship, station or rock models change to refresh the art.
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
NAME = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--name=")), "BELTBREAKER").upper()

# metres per voxel by hull class (art/voxel/pipeline/BRANDS.md)
SCALE = {"prospector": 0.18, "sparrow": 0.18, "kestrel": 0.18, "swift": 0.18, "cutter": 0.18,
         "dreadminer": 0.45, "forge": 0.45, "paragon": 0.45, "worldbreaker": 1.08,
         "leviathan": 0.72, "monarch": 0.72, "bastion": 0.72}


# ------------------------------------------------------------------ scene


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


def material_boost():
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
        if p.inputs["Emission Strength"].default_value > 0:
            # tinted crystals and ore cores are big glowing areas: keep them softer
            p.inputs["Emission Strength"].default_value *= 1.0 if idx >= 240 else 2.0


def load(name, loc=(0, 0, 0), rot=(0, 0, 0), scale=None, centre=True):
    g = V.read_vox(os.path.join(SRC, name + ".vox"))
    ob = VB.build_mesh(g, name)
    if centre:
        # build_mesh centres x/y; centre z too so rotations pivot on the middle
        ob.data.transform(__import__("mathutils").Matrix.Translation((0, 0, -g.shape[2] / 2.0)))
    key = name.replace("vx_ship_", "")
    s = scale if scale is not None else SCALE.get(key, 0.5)
    ob.scale = (s, s, s)
    ob.location = loc
    ob.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
    for mod in ob.modifiers:
        if mod.type == "BEVEL":
            mod.width = 0.14
    bpy.context.view_layer.update()   # so matrix_world is current for anchors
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


def lasers(ship, muzzles, hit, radius=0.3):
    """Twin mining beams from the ship's hardpoints converging on hit."""
    tips = [ship.matrix_world @ Vector(m) for m in muzzles]
    for k, t in enumerate(tips):
        beam(t, hit, radius, rgb=(1.0, 0.5, 0.12), strength=25, name="beam%d" % k)
        light_point(t, 1500, (1.0, 0.6, 0.25), 0.5, "emit%d" % k)
    return tips


def to_px(p):
    """World point -> pixel in the full-size render (top-left origin)."""
    from bpy_extras.object_utils import world_to_camera_view
    bpy.context.view_layer.update()
    s = bpy.context.scene
    v = world_to_camera_view(s, s.camera, Vector(p))
    return [round(v.x * s.render.resolution_x, 1), round((1 - v.y) * s.render.resolution_y, 1)]


def voxel_planet(radius, seed, kind="ocean", face=None):
    """A voxel planet shell (hollow, 3 voxels thick) with continents, ice caps
    and cloud bands, coloured from the game palette."""
    rng = np.random.default_rng(seed)
    R = radius
    n = 2 * R + 3
    ax = np.arange(n) - (n - 1) / 2.0
    X, Y, Z = np.meshgrid(ax, ax, ax, indexing="ij")
    D = np.sqrt(X ** 2 + Y ** 2 + Z ** 2)
    shell = (D <= R) & (D > R - 5)
    # value noise on the unit sphere from a few random waves
    U = np.stack([X, Y, Z]) / np.maximum(D, 1e-6)
    h = np.zeros_like(D)
    for octave in range(5):
        for _ in range(6):
            k = rng.normal(size=3)
            k = k / np.linalg.norm(k) * (1.6 * 2 ** octave)
            ph = rng.uniform(0, 6.28)
            h += np.sin(k[0] * U[0] + k[1] * U[1] + k[2] * U[2] + ph) / (2 ** octave)
    if face is not None:
        # only the hemisphere facing the camera is ever seen: skip the rest
        f = np.asarray(face, float) / np.linalg.norm(face)
        shell &= (U[0] * f[0] + U[1] * f[1] + U[2] * f[2]) > -0.1
    lat = np.abs(U[0])       # poles along x, so the camera sees the equator
    M = V.M
    g = np.zeros(D.shape, np.uint8)
    if kind == "ocean":
        sea, deep, land, land2, sand, ice = M["blue"], M["blue2"], M["atlas_green"], M["olive"], M["ochre"], M["white"]
    else:  # rust desert mining world
        sea, deep, land, land2, sand, ice = M["rusty"], M["rust2"], M["ochre"], M["ochre2"], M["rust"], M["white2"]
    g[shell] = deep
    g[shell & (h > -0.6)] = sea
    g[shell & (h > 0.25)] = sand
    g[shell & (h > 0.45)] = land
    g[shell & (h > 1.1)] = land2
    g[shell & (lat > 0.82 - 0.06 * h)] = ice
    # land rises one voxel: carve sea down a step for relief
    low = shell & (D > R - 1) & (h <= 0.25)
    g[low] = 0
    ob = VB.build_mesh(g, "planet_" + kind)
    ob.data.transform(__import__("mathutils").Matrix.Translation((0, 0, -n / 2.0)))
    return ob


def atmosphere(ob, radius_world, rgb, strength=2.0):
    """Thin glowing rim shell around a planet (fresnel-weighted emission)."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=radius_world * 1.04, location=ob.location)
    sh = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    m = bpy.data.materials.new("atmo")
    m.use_nodes = True
    nt = m.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs[0].default_value = 0.35
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 3.0
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (*rgb, 1)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    nt.links.new(lw.outputs["Facing"], pw.inputs[0])
    nt.links.new(pw.outputs[0], mix.inputs[0])
    nt.links.new(pw.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], e.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(e.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], o.inputs[0])
    sh.data.materials.append(m)
    sh.visible_shadow = False
    return sh


def render(name, meta=None):
    os.makedirs(OUT, exist_ok=True)
    s = bpy.context.scene
    if meta is not None:
        meta["size"] = [s.render.resolution_x, s.render.resolution_y]
    material_boost()
    p = os.path.join(OUT, name + ".png")
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    if meta is not None:
        with open(os.path.join(OUT, name + ".json"), "w") as f:
            json.dump(meta, f, indent=1)
    print("rendered", p)


# ----------------------------------------------------------------- scenes


def scene_hero():
    """Loading screen: an Optimus Dreadminer cuts into a crystal asteroid in a
    belt, a ring habitat and an escort fighter behind, a voxel world below.
    The top third stays clear for the wordmark."""
    reset((1920, 1080), 160)
    # foreground: the miner (nose +x) and its target rock
    ship = load("vx_ship_dreadminer", loc=(-16, -6, -4), rot=(4, -6, 18))
    rock = load("vx_rock_03", loc=(62, 30, -12), rot=(18, 10, 40), scale=0.42)
    load("vx_rock_00", loc=(-48, 50, -26), rot=(40, 20, 10), scale=0.30)
    load("vx_rock_08", loc=(84, -30, -40), rot=(10, 60, 0), scale=0.22)
    load("vx_rock_05", loc=(-70, -10, 16), rot=(30, -20, 70), scale=0.16)
    load("vx_rock_01", loc=(110, 20, -46), rot=(60, 10, 20), scale=0.14)
    # escort fighter and a scout crossing
    load("vx_ship_kestrel", loc=(-2, -34, 14), rot=(-8, 10, 24), scale=0.10)
    load("vx_ship_sparrow", loc=(-40, 22, 30), rot=(6, -10, 10), scale=0.08)
    # a faction capital ship cruising far off, and belt debris for depth
    load("vx_concord_capital", loc=(-150, 330, -30), rot=(6, 0, -20), scale=0.9)
    rng = np.random.default_rng(4)
    for k in range(9):
        nm = "vx_rock_0%d" % (k % 10)
        load(nm, loc=(rng.uniform(-260, 320), rng.uniform(120, 700), rng.uniform(-120, 40)),
             rot=tuple(rng.uniform(0, 360, 3)), scale=rng.uniform(0.08, 0.2))
    # ring habitat in the distance, tilted toward camera
    load("vx_lm_habring", loc=(215, 300, -48), rot=(34, 0, 20), scale=0.9)
    # a voxel world's limb curving across the bottom of the frame, far behind
    pl = voxel_planet(130, 11, "ocean", face=(0, -0.5, 1))
    pl.scale = (6.5, 6.5, 6.5)
    pl.location = (40, 1600, -1800)
    atmosphere(pl, 130 * 6.5, (0.35, 0.65, 1.0), 1.6)
    # mining laser from the ship's nose (+x tip) to the rock face
    hit = rock.location + Vector((-15, -12, 4))
    tips = lasers(ship, DREAD_MUZZLES, hit)
    nose = (tips[0] + tips[1]) / 2
    light_point(hit + Vector((-4, -4, 0)), 5000, (1.0, 0.55, 0.2), 3, "impact")
    light_sun((48, 0, -128), 5.5, (1.0, 0.95, 0.88), 2.5, "key")
    light_sun((70, 0, 70), 2.0, (0.45, 0.65, 1.0), 8, "rim")
    light_sun((120, 0, -40), 0.35, (0.6, 0.7, 1.0), 20, "bounce")
    camera((-10, -200, 64), (30, 40, -6), lens=38)
    render("hero", {"emitter": to_px(nose), "impact": to_px(hit), "planet": to_px(pl.location)})


def scene_icon():
    """App icon: the miner big in frame, three-quarter front, its twin lasers
    biting a crystal rock at the right edge."""
    reset((1024, 1024), 160)
    ship = load("vx_ship_dreadminer", loc=(0, 0, 0), rot=(6, -6, -28))
    rock = load("vx_rock_03", loc=(46, -22, 14), rot=(18, 10, 160), scale=0.36)
    hit = rock.location + Vector((-12, 2, -4))
    lasers(ship, DREAD_MUZZLES, hit, 0.35)
    light_point(hit + Vector((-4, -4, 0)), 4000, (1.0, 0.55, 0.2), 3, "impact")
    light_sun((48, 0, -128), 5.0, (1.0, 0.95, 0.88), 2.5, "key")
    light_sun((70, 0, 70), 2.0, (0.45, 0.65, 1.0), 8, "rim")
    camera((-46, -84, 84), (12, -4, -4), lens=58)
    render("icon", {"impact": to_px(hit)})


def word_grid(text, height_vox, depth):
    """Rasterise text with the game's heavy italic face into a voxel slab."""
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype(os.path.join(FONTS, "Exo2-Italic.ttf"), height_vox * 4)
    try:
        f.set_variation_by_axes([900])
    except Exception:
        pass
    bb = f.getbbox(text)
    W, H = bb[2] - bb[0] + 8, bb[3] - bb[1] + 8
    im = Image.new("L", (W, H), 0)
    ImageDraw.Draw(im).text((4 - bb[0], 4 - bb[1]), text, font=f, fill=255)
    im = im.resize((max(1, W // 4), max(1, H // 4)), Image.BOX)
    a = np.asarray(im) > 110
    a = a[::-1, :].T          # x right, y up
    sx, sy = a.shape
    g = np.zeros((sx, sy, depth), np.uint8)
    return a, g


def scene_word(style):
    """Voxel wordmark. style 'armour': white armour face, orange bevel band,
    gunmetal back plate. style 'ore': belt rock with glowing ore veins."""
    reset((2400, 720), 160)
    a, g = word_grid(NAME, 40, 14)
    M = V.M
    sx, sy, sz = g.shape
    from scipy.ndimage import binary_dilation  # noqa
    if style == "armour":
        back = binary_dilation(a, iterations=2)
        g[back, 0:4] = M["gunmetal2"]
        g[a, 4:14] = M["white2"]
        g[a, 13] = M["white"]
        # orange safety band through the lower third of the letters
        band = np.zeros_like(a)
        band[:, int(sy * 0.24):int(sy * 0.36)] = True
        g[a & band, 4:14] = M["orange"]
        # panel seams: a dark groove across the upper letters
        seam = np.zeros_like(a)
        seam[:, int(sy * 0.62)] = True
        g[a & seam, 13] = M["steel2"]
        # cyan seam light along the backplate edge
        edge = back & ~binary_dilation(a, iterations=1)
        g[edge, 3] = M["cyan"]
    else:
        rng = np.random.default_rng(3)
        rocks = [M["rock1"], M["rock2"], M["rock3"], M["rock4"]]
        noise = np.kron(rng.integers(0, 4, (sx // 3 + 1, sy // 3 + 1)), np.ones((3, 3), int))[:sx, :sy]
        for k in range(4):
            g[a & (noise == k), 0:14] = rocks[k]
        # ore veins: diagonal sine bands, glowing crystals poking out
        X, Y = np.meshgrid(np.arange(sx), np.arange(sy), indexing="ij")
        vein = np.abs(np.sin(X * 0.13 + Y * 0.21) + 0.6 * np.sin(X * 0.05 - Y * 0.3)) < 0.18
        g[a & vein, 9:14] = M["ochre"]
        g[a & vein, 13] = M["window"]
        cry = a & (rng.random(a.shape) < 0.0035)
        for x, y in zip(*np.nonzero(cry)):
            g[max(0, x - 1):x + 2, max(0, y - 1):y + 2, 13] = M["teal_glow"]
        # chipped top edge: knock random voxels off the face
        chip = a & (rng.random(a.shape) < 0.05)
        g[chip, 13] = 0
    ob = VB.build_mesh(g, "word")
    for mod in ob.modifiers:
        if mod.type == "BEVEL":
            mod.width = 0.16
    # stand the slab up facing the camera (-y), letters read left to right
    ob.rotation_euler = Euler((math.radians(90), 0, 0))
    ob.location = (0, 0, 0)
    # key from above-front-left, so letter faces read bright and tops catch it
    light_area((-sx * 0.4, -sx * 0.9, sx * 0.6), (0, 0, 0), sx * 0.8, 9e5, (1.0, 0.96, 0.9), "key")
    light_area((sx * 0.6, sx * 0.5, sx * 0.2), (0, 0, 0), sx * 0.5, 4e5, (0.45, 0.65, 1.0), "rim")
    light_area((0, -sx * 0.6, -sx * 0.5), (0, 0, 0), sx * 0.6, 1.2e5, (1.0, 0.6, 0.3), "under")
    # frame the whole word: fit its width with a little margin
    span = sx * 1.08
    dist = span / (2 * math.tan(math.atan(36 / (2 * 70)))) 
    camera((-dist * 0.06, -dist, -dist * 0.10), (0, 0, 0), lens=70)
    render("word_" + style)


def scene_emblem():
    """Square emblem for the logo lockup: Prospector over a split asteroid."""
    reset((1024, 1024), 160)
    rock = load("vx_rock_03", loc=(8, 10, -2), rot=(18, 10, 40), scale=0.42)
    ship = load("vx_ship_prospector", loc=(-24, -22, -8), rot=(6, -10, 36), scale=0.2)
    nose = ship.matrix_world @ Vector((42, 0, -4))
    hit = rock.location + Vector((-14, -12, -2))
    beam(nose, hit, 0.3, rgb=(1.0, 0.5, 0.12), strength=25)
    light_point(hit + Vector((-4, -4, 0)), 4000, (1.0, 0.55, 0.2), 3, "impact")
    light_sun((48, 0, -128), 4.2, (1.0, 0.95, 0.88), 2.5, "key")
    light_sun((70, 0, 70), 1.6, (0.45, 0.65, 1.0), 8, "rim")
    camera((-14, -96, 30), (-4, 0, 0), lens=50)
    render("emblem", {"impact": to_px(hit)})


SCENES = {"hero": scene_hero, "icon": scene_icon, "emblem": scene_emblem,
          "word_armour": lambda: scene_word("armour"), "word_ore": lambda: scene_word("ore")}

if __name__ == "__main__":
    picks = [a for a in sys.argv[1:] if not a.startswith("--")] or list(SCENES)
    for k in picks:
        SCENES[k]()
