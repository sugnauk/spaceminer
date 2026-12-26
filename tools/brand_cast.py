"""Who and what stands in the loading screens (brand_scenes.py): people in the
game's armour, its animals, giants and ships, built from the game's own models
in their own colours. Everything is measured in the scene's units: `high` from
floor to crown, `long` from nose to tail. yaw 0 faces the camera (-y) for
people and beasts; ships and fish keep the game's way, nose along +x.
"""
import json
import math
import os
import subprocess

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from PIL import Image

import brand_render as B
import voxlib as V

ROOT = B.ROOT
SRC = os.path.join(ROOT, "art", "voxel", "source")
POSES = os.path.join(ROOT, "art", "brand", "poses")
VOX = 1.5                        # limbs.gd: a voxel in the game's units
_mesh = {}
_book = {}


def clear():
    _mesh.clear()


def _lin(c):
    v = c / 255.0
    return v / 12.92 if v < 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def own_colours(ob, name):
    """The rows of a model's own book (voxlib.py BOOKS), if it has one: which
    book is in the first pixel of its atlas."""
    if name not in _book:
        p = os.path.join(ROOT, "godot", "assets", "voxel", "vx_%s.png" % name)
        n = int(np.asarray(Image.open(p).convert("RGBA"))[0, 0, 3]) if os.path.exists(p) else 0
        _book[name] = {b: k for k, b in V.BOOK_NO.items()}.get(n)
    if _book[name]:
        paint(ob, _book[name])


def paint(ob, book):
    for k, slot in enumerate(ob.data.materials):
        i = int(slot.name.split("_")[1]) - V.BOOK0 if slot.name.startswith("vox_") else -1
        if not 0 <= i < len(V.BOOKS[book]):
            continue
        _n, col, emit, metal = V.BOOKS[book][i]
        nm = "%s_%d" % (book, i)
        m = bpy.data.materials.get(nm)
        if m is None:
            m = slot.copy()
            m.name = nm
            p = m.node_tree.nodes["Principled BSDF"]
            rgb = (*[_lin(c) for c in V.hex_rgb(col)], 1)
            p.inputs["Base Color"].default_value = rgb
            p.inputs["Metallic"].default_value = metal * 0.6
            p.inputs["Emission Color"].default_value = rgb
            p.inputs["Emission Strength"].default_value = emit * 0.8
        ob.data.materials[k] = m


def model(name, repaint=None):
    """A model about its foot in cells, in its own colours, not placed yet.
    repaint(grid) may change its voxels."""
    if name not in _mesh:
        g = V.read_vox(os.path.join(SRC, "vx_%s.vox" % name))
        g[g == 239] = 0
        if repaint:
            g = repaint(g)
        ob = B.fast_mesh(g, name)
        ob.data.transform(Matrix.Translation((0, 0, g.shape[2] / 2)))
        own_colours(ob, name)
        _mesh[name] = (ob.data, g.shape, np.argwhere(g.any(axis=(0, 1))).ravel())
        return ob
    ob = bpy.data.objects.new(name, _mesh[name][0])
    bpy.context.scene.collection.objects.link(ob)
    return ob


def model_mesh(name):
    return _mesh[name][0]


def turn(yaw):
    return Matrix.Rotation(math.radians(yaw - 90), 4, "Z")


def prop(name, at, yaw=0, high=None, scale=1.0, sink=0.0):
    """Anything that stands on the ground."""
    ob = model(name)
    _me, _s, z = _mesh[name]
    k = high / (z.max() + 1 - z.min()) if high else scale * B.fine("vx_" + name)
    ob.matrix_world = Matrix.Translation((at[0], at[1], at[2] - sink)) @ turn(yaw) @ Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -float(z.min())))
    return ob


SEATED = 3.0                     # folk.gd DROP in cells: sitting, all but the legs and arms are this much lower


def layers(names, at, yaw, k, lean=0.0, low=()):
    base = Matrix.Translation(at) @ turn(yaw) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Scale(k, 4)
    for name in names:
        f = B.fine("vx_" + name)
        z = float(B.manifest("vx_" + name).get("base", 0)) * f - (SEATED if name in low else 0.0)
        model(name).matrix_world = base @ Matrix.Translation((0, 0, z)) @ Matrix.Scale(f, 4)


def has(name):
    return os.path.exists(os.path.join(SRC, "vx_%s.vox" % name))


def armoured(suit, at, yaw, high, legs="idle", arms="idle", gun=None, back=None, lean=0.0, helmet=True):
    """Somebody in a set of armour (suits.py). arms: idle, aim, rifle, low,
    sit, walk0..; gun in hand (guns.py), back a second one slung."""
    n = ["chr_legs_%s_%s" % (suit, legs), "chr_torso_" + suit, "chr_arms_%s_%s" % (suit, arms), "chr_helmet_" + suit]
    if not helmet:
        n.pop()
    if has("chr_cape_" + suit) and legs != "sit":
        n.append("chr_cape_" + suit)
    if gun:
        n.append(("chr_gunlow_" if arms.startswith("low") else "chr_gun_") + gun)
    layers(n, at, yaw, high / 26.0, lean, n[1:2] + n[3:] if legs == "sit" else ())


def kin(role, head, pose, at, yaw, high, hands=None):
    """One of the Oruun or Thessil (oruun_people.py, thessil_people.py): role
    oruun_singer, thessil_grower..; hands lilac, orchid, pale for an Oruun."""
    race = role.split("_")[0]
    n = ["chr_%s_%s" % (role, pose), "chr_%s_head_%s" % (race, head)]
    if hands:
        n.append("chr_%s_hands_%s_%s" % (race, hands, pose))
    layers(n, at, yaw, high / 26.0, low=n[1:2] if pose == "sit" else ())


def fermata(at, rot, long):
    """The Oruun and Thessil home ship, whole, her lamp lit and her garden in flower."""
    import home_ship as H
    s = H.Ship()
    for part in (s.body, s.crescent, s.prongs, s.engines, s.harbour, s.garden):
        part()
    s.beds(("oru_pale", "oru_orchid", "oru_orchid", "neon_pink"))
    s.roof()
    s.ring()
    s.lamp(True)
    ob = B.fast_mesh(s.g, "fermata")
    ob.matrix_world = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() @ Matrix.Scale(long / s.g.shape[0], 4)
    bpy.context.view_layer.update()
    return ob


def robot(kind, at, yaw, high):
    """One of the robots who staff a base (service_bots.py), its head on its neck."""
    b, h = "sb_" + kind, "sb_%s_head" % kind
    f, neck = B.fine("vx_" + b), float(B.manifest("vx_" + h)["neck"])
    k = high / (neck + 8)
    base = Matrix.Translation(at) @ turn(yaw) @ Matrix.Scale(k, 4)
    model(b).matrix_world = base @ Matrix.Scale(f, 4)
    model(h).matrix_world = base @ Matrix.Translation((0, 0, neck)) @ Matrix.Scale(B.fine("vx_" + h), 4)


def fish(kind, at, rot, long, bend=0.0):
    """An animal of space (space_fish.py), its three lengths bent as it swims:
    `bend` degrees at each joint. Jellies and crabs are whole."""
    d = [B.manifest("vx_fish_%s_%d" % (kind, i)) for i in range(3)]
    base = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
    if "at" not in d[0]:
        k = long / max(d[1]["w"], d[1]["h"])
        model("fish_%s_1" % kind).matrix_world = base @ Matrix.Scale(k, 4)
        return
    k = long / float(d[0]["long"])
    chain = Matrix.Identity(4)
    for i in range(3):
        if i:
            h = Matrix.Translation((d[i]["hinge"], 0, 0))
            chain = chain @ h @ Matrix.Rotation(math.radians(bend), 4, "Z") @ h.inverted()
        ax, ay = d[i]["at"]
        model("fish_%s_%d" % (kind, i)).matrix_world = base @ Matrix.Scale(k, 4) @ chain @ Matrix.Translation((ax, -ay, d[i]["base"]))


def craft(key, at, rot, long, trail=0.0, rgb=(0.35, 0.7, 1), wide=0.02, strength=3.0):
    """A ship about its own middle, `long` units from nose to tail."""
    nm = key if key.startswith(("ship_", "vharr_", "pirate_", "concord_")) else "ship_" + key
    ob = model(nm)
    _me, shape, _z = _mesh[nm]
    k = long / shape[0]
    ob.matrix_world = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() @ Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -shape[2] / 2))
    bpy.context.view_layer.update()
    if trail:
        back = (ob.matrix_world.to_3x3() @ Vector((-1, 0, 0))).normalized()
        for i, a in enumerate(B.anchors("vx_" + nm, "engine")):
            p = ob.matrix_world @ Vector((a[0], a[1], shape[2] / 2))
            r = long * wide
            B.streak(p, p + back * trail, r, r * 0.15, rgb, strength, "%s_trail%d" % (nm, i))
            B.light_point(p + back * r, r * r * 900, rgb, r, "glow")
    return ob


def _bent(ob, b):
    """A model bent across its y, as godot/src/art/bent.gd bends it."""
    ob.data = ob.data.copy()
    v = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    k = np.array(b["knots"])
    n = np.arange(len(k))
    y = -v[:, 1]                                       # the game's y runs the other way
    at = np.interp(y, k[:, 0], n)
    up, tilt, back = (np.interp(at, n, k[:, i]) for i in (1, 2, 3))
    v[:, 2] += up + tilt * v[:, 0]
    v[:, 0] += back
    v[:, 1] = -np.interp(at, n, b["from"] + b["step"] * n)
    ob.data.vertices.foreach_set("co", v.ravel())
    ob.data.update()


def beast(kind, pose, at, yaw, k):
    """A boss or a giant in one of its poses (godot/tools/pose_dump.gd), k of
    the scene's units to one of the game's."""
    os.makedirs(POSES, exist_ok=True)
    path = os.path.join(POSES, "%s_%s.json" % (kind, pose))
    if not os.path.exists(path):
        game = os.environ.get("GAME", os.path.join(ROOT, "godot"))      # an imported copy of the project
        subprocess.run(["godot", "--headless", "--path", game, "-s", "res://tools/pose_dump.gd", "--", path, kind, pose, "0"],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    flip = Matrix.Diagonal((1, -1, 1, 1))              # the game's y runs towards the camera
    base = Matrix.Translation(at) @ turn(yaw) @ Matrix.Scale(k, 4)
    for name, p, way, pivot, size, *bend in json.load(open(path)):
        name = name[3:]
        f = B.fine("vx_" + name)
        part = (Matrix.Translation(p) @ Matrix.Scale(size, 4) @ Matrix(way).transposed().to_4x4()
                @ Matrix.Translation(Vector(pivot) * -VOX) @ Matrix.Scale(VOX * f, 4))
        ob = model(name)
        if bend:
            _bent(ob, bend[0])
        ob.matrix_world = base @ flip @ part @ flip
    bpy.context.view_layer.update()
