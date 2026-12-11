"""Ship and drone kit: extra geometry helpers for ships.py, built on common.py.

Everything is authored in Blender units (= sprite pixels), seen from directly
above. Detail that must read from the top is built as stacked, bevelled plates
(prism outlines), recessed vents, pipes and small emissive lamps; heights show
up through the normal map (bevels) and baked AO.
"""
import math
import random

import common as C  # noqa: I001  (imports bpy before bmesh)
import bpy
import bmesh
from mathutils import Vector

# ------------------------------------------------------------------ polygons


def mirror_half(half):
    """half: points with y >= 0 from the nose (max x) round to the tail, listed
    counter-clockwise for the +y side (i.e. from front to back). Returns the full
    closed outline mirrored across the X axis, counter-clockwise."""
    top = list(half)
    bottom = [(x, -y) for x, y in reversed(half) if abs(y) > 1e-6]
    pts = top + bottom
    # make sure the winding is counter-clockwise
    if _area(pts) < 0:
        pts.reverse()
    return pts


def _area(pts):
    a = 0.0
    for i in range(len(pts)):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % len(pts)]
        a += x0 * y1 - x1 * y0
    return a * 0.5


def ccw(pts):
    return pts if _area(pts) > 0 else list(reversed(pts))


def _clip(pts, axis, value, keep_greater):
    out = []
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        ia = (a[axis] >= value) == keep_greater
        ib = (b[axis] >= value) == keep_greater
        if ia:
            out.append(a)
        if ia != ib:
            t = (value - a[axis]) / (b[axis] - a[axis])
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def clip_rect(pts, x0=-1e9, x1=1e9, y0=-1e9, y1=1e9):
    """Clip a convex polygon to an axis-aligned rectangle."""
    p = list(pts)
    for axis, v, g in ((0, x0, True), (0, x1, False), (1, y0, True), (1, y1, False)):
        if not p:
            break
        p = _clip(p, axis, v, g)
    # drop near-duplicate points
    clean = []
    for q in p:
        if not clean or (abs(q[0] - clean[-1][0]) > 1e-3 or abs(q[1] - clean[-1][1]) > 1e-3):
            clean.append(q)
    if len(clean) > 2 and abs(clean[0][0] - clean[-1][0]) < 1e-3 and abs(clean[0][1] - clean[-1][1]) < 1e-3:
        clean.pop()
    return clean if len(clean) >= 3 and abs(_area(clean)) > 0.3 else []


def inset(pts, d):
    """Shrink a convex ccw polygon by d (offset every edge inward)."""
    pts = ccw(pts)
    n = len(pts)
    lines = []
    for i in range(n):
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % n])
        e = (b - a).normalized()
        nrm = Vector((-e.y, e.x))       # inward for ccw
        lines.append((a + nrm * d, e))
    out = []
    for i in range(n):
        p0, d0 = lines[i - 1]
        p1, d1 = lines[i]
        den = d0.x * d1.y - d0.y * d1.x
        if abs(den) < 1e-6:
            out.append(tuple(p1))
            continue
        t = ((p1.x - p0.x) * d1.y - (p1.y - p0.y) * d1.x) / den
        q = p0 + d0 * t
        out.append((q.x, q.y))
    return out


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def chamfer_rect(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
            (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


# ------------------------------------------------------------------ geometry

_N = [0]


def _nm(prefix):
    _N[0] += 1
    return f"{prefix}{_N[0]}"


def plate(pts, z, depth, material, bevel=0.7, name="plate"):
    """A bevelled slab from an outline. Smooth shaded so the bevel reads as a
    soft rim in the normal map."""
    ob = C.prism(_nm(name), ccw(pts), depth, z=z, material=material, bevel=bevel)
    smooth(ob)
    return ob


def smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def panelled(outline, z, depth, mats, cuts_x=(), cuts_y=(), gap=0.55, bevel=0.6,
             rng=None, jitter=0.35, inset_d=0.0):
    """Split a convex outline into plates along x and y cuts with gaps (dark
    panel lines show through to the layer below). mats: list or callable(i, j)
    -> material. Returns the plate objects."""
    rng = rng or random.Random(1)
    xs = [-1e9] + list(cuts_x) + [1e9]
    ys = [-1e9] + list(cuts_y) + [1e9]
    out = []
    src = inset(outline, inset_d) if inset_d else outline
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            x0 = xs[i] + (gap / 2 if i > 0 else 0)
            x1 = xs[i + 1] - (gap / 2 if i < len(xs) - 2 else 0)
            y0 = ys[j] + (gap / 2 if j > 0 else 0)
            y1 = ys[j + 1] - (gap / 2 if j < len(ys) - 2 else 0)
            p = clip_rect(src, x0, x1, y0, y1)
            if not p:
                continue
            m = mats(i, j) if callable(mats) else mats[(i + j) % len(mats)]
            d = depth + rng.uniform(-jitter, jitter) * 0.5
            out.append(plate(p, z, d, m, bevel=bevel))
    return out


def hbar(x0, x1, y, z, r, material, verts=12, bevel=0.15, r2=None):
    """Cylinder lying along X from x0 to x1 (axis height z)."""
    L = x1 - x0
    ob = C.cyl(_nm("hbar"), r, L, loc=((x0 + x1) / 2, y, z), material=material, verts=verts,
               bevel=bevel, rot=(0, math.radians(90), 0), r2=r2)
    return smooth(ob)


def vbar(y0, y1, x, z, r, material, verts=12, bevel=0.15):
    L = y1 - y0
    ob = C.cyl(_nm("vbar"), r, L, loc=(x, (y0 + y1) / 2, z), material=material, verts=verts,
               bevel=bevel, rot=(math.radians(90), 0, 0))
    return smooth(ob)


def pipe(points, r, material, name="pipe"):
    """A round pipe through 3D points (poly curve, converted to a mesh)."""
    cu = bpy.data.curves.new(_nm(name), "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 3
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, q in zip(sp.points, points):
        p.co = (q[0], q[1], q[2], 1)
    ob = bpy.data.objects.new(cu.name, cu)
    ob.data.materials.append(material)
    C.link(ob)
    return ob


def lamp(x, y, z, r, material, seg=12):
    return C.sphere(_nm("lamp"), r, loc=(x, y, z), material=material, seg=seg)


def vent(x0, y0, x1, y1, z, n, mat_frame, mat_slat, mat_hole, axis="x", depth=1.0):
    """Recessed vent: a frame plate with a dark pit and n raised slats."""
    objs = [plate(rect(x0, y0, x1, y1), z, depth, mat_frame, bevel=0.35)]
    objs.append(C.box(_nm("pit"), (x1 - x0 - 0.9, y1 - y0 - 0.9, 0.3),
                      loc=((x0 + x1) / 2, (y0 + y1) / 2, z + depth + 0.02), material=mat_hole, bevel=0))
    if axis == "x":     # slats run along y, stacked in x
        step = (x1 - x0 - 0.9) / n
        for k in range(n):
            cx = x0 + 0.45 + step * (k + 0.5)
            objs.append(smooth(C.box(_nm("slat"), (step * 0.5, y1 - y0 - 1.0, 0.5),
                                     loc=(cx, (y0 + y1) / 2, z + depth - 0.05), material=mat_slat, bevel=0.15)))
    else:
        step = (y1 - y0 - 0.9) / n
        for k in range(n):
            cy = y0 + 0.45 + step * (k + 0.5)
            objs.append(smooth(C.box(_nm("slat"), (x1 - x0 - 1.0, step * 0.5, 0.5),
                                     loc=((x0 + x1) / 2, cy, z + depth - 0.05), material=mat_slat, bevel=0.15)))
    return objs


def greebles(rng, x0, y0, x1, y1, z, count, mats, smin=0.8, smax=2.2, hmin=0.3, hmax=1.2):
    """Scatter small bevelled boxes and caps over a rectangle (machinery)."""
    out = []
    for _ in range(count):
        sx = rng.uniform(smin, smax)
        sy = rng.uniform(smin, smax)
        h = rng.uniform(hmin, hmax)
        x = rng.uniform(x0 + sx / 2, x1 - sx / 2)
        y = rng.uniform(y0 + sy / 2, y1 - sy / 2)
        m = rng.choice(mats)
        if rng.random() < 0.25:
            r = min(sx, sy) / 2
            out.append(smooth(C.cyl(_nm("gc"), r, h, loc=(x, y, z + h / 2), material=m, verts=12, bevel=0.15)))
        else:
            out.append(smooth(C.box(_nm("gb"), (sx, sy, h), loc=(x, y, z + h / 2), material=m, bevel=0.2)))
    return out


def ring(x, y, z, r_major, r_minor, material, rot=(0, 0, 0)):
    """Torus (emitter rings, docking collars)."""
    bm = bmesh.new()
    seg, sides = 24, 10
    verts = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        row = []
        for j in range(sides):
            b = 2 * math.pi * j / sides
            rr = r_major + r_minor * math.cos(b)
            row.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), r_minor * math.sin(b))))
        verts.append(row)
    for i in range(seg):
        for j in range(sides):
            bm.faces.new((verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % sides],
                          verts[i][(j + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = C.mesh_obj(_nm("ring"), bm, material)
    ob.location = (x, y, z)
    ob.rotation_euler = rot
    return smooth(ob)


def dome(x, y, z, r, material, sx=1.0, sy=1.0, sz=0.6):
    """Half-buried flattened sphere (sensor domes, canopies)."""
    ob = C.sphere(_nm("dome"), r, loc=(x, y, z), material=material, seg=20, scale=(sx, sy, sz))
    return ob


def engine(x_exit, y, z, r, length, m_shell, m_ring, m_glow, m_dark):
    """Engine assembly lying along X with the nozzle exit at x_exit (rear,
    facing -X). From the top: a ribbed housing, a flared bell and a glowing
    plasma core peeking out of the bell."""
    objs = []
    # housing
    objs.append(hbar(x_exit + length * 0.35, x_exit + length, y, z, r * 0.92, m_shell, verts=20, bevel=0.3))
    # cooling ribs
    for k in range(3):
        xx = x_exit + length * (0.45 + 0.17 * k)
        objs.append(hbar(xx - 0.35, xx + 0.35, y, z, r * 1.02, m_ring, verts=20, bevel=0.12))
    # bell (frustum, wide end at the exit)
    objs.append(hbar(x_exit + 0.2, x_exit + length * 0.4, y, z, r * 1.06, m_dark, verts=20, bevel=0.25, r2=r * 0.75))
    # glowing exit lip (electric-blue bell rim)
    objs.append(hbar(x_exit, x_exit + 0.9, y, z, r * 1.12, m_glow, verts=20, bevel=0.2))
    # plasma core: glowing ellipsoid bulging out of the exit, visible from above
    objs.append(C.sphere(_nm("core"), 1.0, loc=(x_exit - 0.1, y, z), material=m_glow, seg=16,
                         scale=(r * 0.45, r * 0.8, r * 0.8)))
    return objs


def accent_mats(prefix, accent, emit_strength=2.2):
    """Paint + emissive materials for a drone accent colour (linear RGB)."""
    paint = C.mat(prefix + "_paint", builder=C.panel_builder(accent, 0.06, 0.2), rough=0.5, wear=0.25)
    glow = C.mat(prefix + "_glow", base=tuple(min(1, c * 1.1 + 0.1) for c in accent), emit=accent,
                 emit_strength=emit_strength, wear=0)
    return paint, glow


def srgb(hexstr):
    """'#76e4ca' -> linear RGB tuple."""
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def fleet_mats():
    """The shared industrial palette used by the ship and every drone."""
    P = C.PAL
    m = {}
    m["white"] = C.mat("hull_white", builder=C.panel_builder(P["hull_white"], 0.07, 0.15), rough=0.45, wear=0.2)
    m["white2"] = C.mat("hull_white2", builder=C.panel_builder((0.62, 0.63, 0.63), 0.06, 0.2), rough=0.45, wear=0.2)
    m["orange"] = C.mat("hull_orange", builder=C.panel_builder(P["hull_orange"], 0.08, 0.15), rough=0.5, wear=0.3)
    m["gun"] = C.mat("gunmetal", base=P["gunmetal"], metal=1, rough=0.4, wear=0.9)
    m["gun2"] = C.mat("gunmetal2", base=(0.17, 0.18, 0.2), metal=1, rough=0.4, wear=0.7)
    m["steel"] = C.mat("steel", base=P["steel"], metal=1, rough=0.35, wear=0.45)
    m["dark"] = C.mat("dark", base=P["dark"], wear=0.6)
    m["brass"] = C.mat("brass", base=P["brass"], metal=1, rough=0.35, wear=0.4)
    m["hazard"] = C.mat("hazard", builder=C.hazard_builder(scale=0.55), wear=0.2)
    m["amber"] = C.mat("amber_lamp", base=(1.0, 0.7, 0.3), emit=P["amber"], emit_strength=2.5, wear=0)
    m["engine"] = C.mat("engine_glow", base=(0.35, 0.7, 1.0), emit=P["engine_blue"], emit_strength=3.0, wear=0)
    m["bell"] = C.mat("engine_bell", base=(0.16, 0.32, 0.6), emit=(0.1, 0.35, 1.0), emit_strength=1.1, wear=0.3)
    m["laser"] = C.mat("laser_glow", base=(1.0, 0.75, 0.4), emit=(1.0, 0.45, 0.08), emit_strength=3.0, wear=0)
    m["tractor"] = C.mat("tractor_glow", base=(0.55, 1.0, 0.95), emit=P["tractor"], emit_strength=2.5, wear=0)
    m["window"] = C.mat("window_glow", base=(0.35, 0.6, 0.75), emit=(0.35, 0.75, 1.0), emit_strength=1.3, wear=0)
    m["glass"] = C.mat("glass", base=P["glass"], wear=0.3)
    m["red"] = C.mat("red_lamp", base=(1.0, 0.3, 0.25), emit=(1.0, 0.12, 0.08), emit_strength=2.5, wear=0)
    m["green"] = C.mat("green_lamp", base=(0.4, 1.0, 0.5), emit=(0.15, 1.0, 0.3), emit_strength=2.5, wear=0)
    return m
