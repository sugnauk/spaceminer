"""Station / industrial kit for the HD-2D pipeline: plating materials, greebles,
windows, pipes, trusses, grilles and lamps, built on common.py.

All helpers work in Blender units (= sprite px), XY = top-down plane, Z = up
toward the camera. Used by refinery.py; reusable for other station modules.
"""
import math
import random

import bpy  # noqa: F401  (bpy must load before bmesh)
import bmesh
from mathutils import Vector

import common as C

# ------------------------------------------------------------------ materials


def plate_builder(base, plate=(9.0, 6.0), variation=0.10, seam=0.10, seam_dark=0.55,
                  stagger=True):
    """Hull plating: staggered rectangular plates (plate = size in px), each with
    its own tone, separated by dark 1 px seams. Object-space."""
    def build(nt, coord):
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(coord.outputs["Object"], sep.inputs[0])

        def mathn(op, a, b=None):
            n = nt.nodes.new("ShaderNodeMath")
            n.operation = op
            for i, v in enumerate((a, b)):
                if v is None:
                    continue
                if isinstance(v, (int, float)):
                    n.inputs[i].default_value = v
                else:
                    nt.links.new(v, n.inputs[i])
            return n.outputs[0]

        u = mathn("DIVIDE", sep.outputs["X"], plate[0])
        v = mathn("DIVIDE", sep.outputs["Y"], plate[1])
        if stagger:
            row = mathn("FLOOR", v)
            off = mathn("MULTIPLY", mathn("FRACT", mathn("MULTIPLY", row, 0.5)), 1.0)
            u = mathn("ADD", u, off)
        fu = mathn("FRACT", u)
        fv = mathn("FRACT", v)
        su = seam / plate[0] * 6.0
        sv = seam / plate[1] * 6.0
        # seam mask: 1 inside plates, seam_dark on the seams
        eu = mathn("LESS_THAN", fu, su)
        ev = mathn("LESS_THAN", fv, sv)
        e = mathn("MAXIMUM", eu, ev)
        k = mathn("MULTIPLY_ADD", e, -(1.0 - seam_dark))
        nt.nodes[-1].inputs[2].default_value = 1.0
        # per-plate tone
        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(mathn("FLOOR", u), comb.inputs[0])
        nt.links.new(mathn("FLOOR", v), comb.inputs[1])
        wn = nt.nodes.new("ShaderNodeTexWhiteNoise")
        wn.noise_dimensions = "3D"
        nt.links.new(comb.outputs[0], wn.inputs["Vector"])
        tone = mathn("MULTIPLY_ADD", wn.outputs["Value"], variation)
        nt.nodes[-1].inputs[2].default_value = 1.0 - variation * 0.5
        sc = nt.nodes.new("ShaderNodeVectorMath")
        sc.operation = "SCALE"
        sc.inputs[0].default_value = base
        nt.links.new(mathn("MULTIPLY", tone, k), sc.inputs["Scale"])
        return sc.outputs[0]
    return build


def stripes_builder(a, b, period=2.0, axis="X", duty=0.5):
    """Straight stripes (grilles, solar cell rows, radiator fins)."""
    def build(nt, coord):
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(coord.outputs["Object"], sep.inputs[0])
        d = nt.nodes.new("ShaderNodeMath")
        d.operation = "DIVIDE"
        nt.links.new(sep.outputs[axis], d.inputs[0])
        d.inputs[1].default_value = period
        f = nt.nodes.new("ShaderNodeMath")
        f.operation = "FRACT"
        nt.links.new(d.outputs[0], f.inputs[0])
        g = nt.nodes.new("ShaderNodeMath")
        g.operation = "LESS_THAN"
        g.inputs[1].default_value = duty
        nt.links.new(f.outputs[0], g.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (*b, 1)
        mix.inputs["B"].default_value = (*a, 1)
        nt.links.new(g.outputs[0], mix.inputs["Factor"])
        return mix.outputs["Result"]
    return build


def grid_builder(a, b, cell=(3.0, 3.0), line=0.22):
    """Cells of colour a separated by lines of colour b (solar panels)."""
    def build(nt, coord):
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(coord.outputs["Object"], sep.inputs[0])
        outs = []
        for ax, c in (("X", cell[0]), ("Y", cell[1])):
            d = nt.nodes.new("ShaderNodeMath")
            d.operation = "DIVIDE"
            nt.links.new(sep.outputs[ax], d.inputs[0])
            d.inputs[1].default_value = c
            f = nt.nodes.new("ShaderNodeMath")
            f.operation = "FRACT"
            nt.links.new(d.outputs[0], f.inputs[0])
            g = nt.nodes.new("ShaderNodeMath")
            g.operation = "LESS_THAN"
            g.inputs[1].default_value = line
            nt.links.new(f.outputs[0], g.inputs[0])
            outs.append(g.outputs[0])
        mx = nt.nodes.new("ShaderNodeMath")
        mx.operation = "MAXIMUM"
        nt.links.new(outs[0], mx.inputs[0])
        nt.links.new(outs[1], mx.inputs[1])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (*a, 1)
        mix.inputs["B"].default_value = (*b, 1)
        nt.links.new(mx.outputs[0], mix.inputs["Factor"])
        return mix.outputs["Result"]
    return build


def station_materials():
    """Register the shared station materials; returns a dict name -> material."""
    P = C.PAL
    M = {}
    M["white"] = C.mat("st_white", builder=plate_builder(P["hull_white"], (8, 5), 0.12), rough=0.5)
    M["white_s"] = C.mat("st_white_s", base=P["hull_white"], rough=0.5)
    M["orange"] = C.mat("st_orange", builder=plate_builder(P["hull_orange"], (7, 5), 0.14), rough=0.5)
    M["orange_s"] = C.mat("st_orange_s", base=P["hull_orange"], rough=0.5)
    M["gun"] = C.mat("st_gun", builder=plate_builder((0.15, 0.16, 0.18), (10, 7), 0.25, seam_dark=0.45),
                     metal=0.8, rough=0.4)
    M["gun_s"] = C.mat("st_gun_s", base=P["gunmetal"], metal=0.8, rough=0.4)
    M["steel"] = C.mat("st_steel", builder=plate_builder(P["steel"], (6, 6), 0.16), metal=0.9, rough=0.35)
    M["deck_steel"] = C.mat("st_deck_steel", builder=plate_builder((0.25, 0.265, 0.29), (8, 6), 0.2), metal=0.9, rough=0.35)
    M["steel_s"] = C.mat("st_steel_s", base=P["steel"], metal=0.9, rough=0.35)
    M["light_steel"] = C.mat("st_lsteel", base=(0.55, 0.57, 0.6), metal=0.9, rough=0.3)
    M["dark"] = C.mat("st_dark", base=P["dark"], rough=0.8, wear=0.1)
    M["pit"] = C.mat("st_pit", base=(0.015, 0.015, 0.02), rough=0.9, wear=0.0)
    M["hazard"] = C.mat("st_hazard", builder=C.hazard_builder(scale=0.22), rough=0.6)
    M["hazard_s"] = C.mat("st_hazard_s", builder=C.hazard_builder(scale=0.45), rough=0.6)
    M["brass"] = C.mat("st_brass", base=P["brass"], metal=1.0, rough=0.3)
    M["grille"] = C.mat("st_grille", builder=stripes_builder((0.30, 0.31, 0.33), (0.02, 0.02, 0.025), 1.6),
                        metal=0.8, rough=0.4, wear=0.1)
    M["solar"] = C.mat("st_solar", builder=grid_builder((0.04, 0.09, 0.22), (0.45, 0.47, 0.5), (3.0, 2.5), 0.2),
                       metal=0.3, rough=0.15, wear=0.0)
    M["radiator"] = C.mat("st_radiator", builder=stripes_builder((0.62, 0.62, 0.6), (0.28, 0.29, 0.3), 2.0, "Y", 0.6),
                          rough=0.6, wear=0.1)
    M["window"] = C.mat("st_window", base=(0.85, 0.55, 0.22), emit=(1.0, 0.6, 0.16), emit_strength=0.9, wear=0.0)
    M["window_dim"] = C.mat("st_window_dim", base=(0.6, 0.38, 0.15), emit=(0.65, 0.33, 0.07), emit_strength=1.0, wear=0.0)
    M["glass"] = C.mat("st_glass", base=P["glass"], rough=0.1, wear=0.0)
    M["furnace"] = C.mat("st_furnace", base=(1.0, 0.45, 0.1), emit=(1.0, 0.42, 0.05), emit_strength=1.0, wear=0.0)
    M["furnace_hot"] = C.mat("st_furnace_hot", base=(1.0, 0.8, 0.4), emit=(1.0, 0.85, 0.45), emit_strength=1.0, wear=0.0)
    M["vent_glow"] = C.mat("st_vent", base=(0.8, 0.3, 0.06), emit=(0.9, 0.28, 0.03), emit_strength=1.0, wear=0.0)
    M["lamp_amber"] = C.mat("st_lamp_a", base=(1.0, 0.7, 0.3), emit=(1.0, 0.65, 0.2), emit_strength=1.0, wear=0.0)
    M["lamp_red"] = C.mat("st_lamp_r", base=(1.0, 0.25, 0.2), emit=(1.0, 0.12, 0.08), emit_strength=1.0, wear=0.0)
    M["lamp_green"] = C.mat("st_lamp_g", base=(0.4, 1.0, 0.5), emit=(0.2, 1.0, 0.4), emit_strength=1.0, wear=0.0)
    M["lamp_blue"] = C.mat("st_lamp_b", base=(0.5, 0.8, 1.0), emit=P["engine_blue"], emit_strength=1.0, wear=0.0)
    M["ore"] = C.mat("st_ore", base=(0.30, 0.22, 0.16), rough=0.9, wear=0.5)
    M["ore2"] = C.mat("st_ore2", base=(0.42, 0.36, 0.30), rough=0.9, wear=0.5)
    M["ore_light"] = C.mat("st_ore_light", base=(0.55, 0.45, 0.34), rough=0.9, wear=0.5)
    M["ore_hot"] = C.mat("st_ore_hot", base=(0.7, 0.4, 0.15), emit=(0.8, 0.3, 0.04), emit_strength=1.0, wear=0.2)
    M["rubber"] = C.mat("st_rubber", base=(0.08, 0.08, 0.09), rough=0.9, wear=0.25)
    return M


# ------------------------------------------------------------------- geometry

_N = [0]


def uid(prefix):
    _N[0] += 1
    return f"{prefix}{_N[0]}"


def bar(p0, p1, r, z, material, verts=8, bevel=0.0):
    """Cylinder (pipe, strut) from p0 to p1 in the XY plane at height z."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy)
    a = math.atan2(dy, dx)
    return C.cyl(uid("bar"), r, L, loc=((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, z),
                 material=material, verts=verts, bevel=bevel, rot=(0, math.pi / 2, a))


def pipe(points, r, z, material, joint_material=None, flange=True):
    """Pipe run along a polyline with ball joints and flanges."""
    objs = []
    for p0, p1 in zip(points[:-1], points[1:]):
        objs.append(bar(p0, p1, r, z, material, verts=10))
        if flange:
            mx, my = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
            dx, dy = p1[0] - p0[0], p1[1] - p0[1]
            L = math.hypot(dx, dy) or 1
            for t in (-0.25, 0.25):
                q = (mx + dx * t, my + dy * t)
                objs.append(bar((q[0] - dx / L * 0.5, q[1] - dy / L * 0.5),
                                (q[0] + dx / L * 0.5, q[1] + dy / L * 0.5),
                                r * 1.45, z, joint_material or material, verts=10))
    for p in points:
        objs.append(C.sphere(uid("joint"), r * 1.25, loc=(p[0], p[1], z),
                             material=joint_material or material, seg=12))
    return objs


def truss(p0, p1, width, z, material, step=4.0, r=0.45):
    """Flat lattice truss: two rails with zig-zag diagonals (seen from above)."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy * width / 2, ux * width / 2
    objs = [bar((p0[0] + nx, p0[1] + ny), (p1[0] + nx, p1[1] + ny), r, z, material, 6),
            bar((p0[0] - nx, p0[1] - ny), (p1[0] - nx, p1[1] - ny), r, z, material, 6)]
    n = max(1, int(L / step))
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        a = (p0[0] + dx * t0 + (nx if i % 2 else -nx), p0[1] + dy * t0 + (ny if i % 2 else -ny))
        b = (p0[0] + dx * t1 + (-nx if i % 2 else nx), p0[1] + dy * t1 + (-ny if i % 2 else ny))
        objs.append(bar(a, b, r * 0.75, z - 0.3, material, 6))
    for t in (0.0, 1.0):
        c = (p0[0] + dx * t, p0[1] + dy * t)
        objs.append(bar((c[0] - nx, c[1] - ny), (c[0] + nx, c[1] + ny), r, z, material, 6))
    return objs


def window_row(start, n, step, size, z, frame_mat, glass_mat, dim_mat=None, seed=0,
               frame_pad=0.8):
    """A row of inset lit windows on a roof edge: a dark frame strip with lit
    panes. step = (dx, dy) between panes, size = (sx, sy) of each pane."""
    rnd = random.Random(seed)
    objs = []
    dx, dy = step
    L = (n - 1)
    cx = start[0] + dx * L / 2
    cy = start[1] + dy * L / 2
    fw = abs(dx) * L + size[0] + frame_pad * 2
    fh = abs(dy) * L + size[1] + frame_pad * 2
    objs.append(C.box(uid("wframe"), (fw, fh, 1.0), loc=(cx, cy, z), material=frame_mat, bevel=0.25))
    for i in range(n):
        m = glass_mat if (dim_mat is None or rnd.random() > 0.2) else dim_mat
        objs.append(C.box(uid("win"), (size[0], size[1], 1.0),
                          loc=(start[0] + dx * i, start[1] + dy * i, z + 0.25), material=m, bevel=0.15))
    return objs


def lamp(loc, r, material, base_mat=None):
    objs = []
    if base_mat is not None:
        objs.append(C.cyl(uid("lampb"), r * 1.6, 0.8, loc=(loc[0], loc[1], loc[2] - 0.4),
                          material=base_mat, verts=12, bevel=0.2))
    objs.append(C.sphere(uid("lamp"), r, loc=loc, material=material, seg=12))
    return objs


def greebles(rect, z, n, mats, seed=1, size=(1.2, 3.5), hmax=2.5, avoid=()):
    """Scatter small boxes/cylinders on a rectangle (x0, y0, x1, y1) whose top is at z.
    avoid = list of rects to keep clear."""
    rnd = random.Random(seed)
    objs = []
    x0, y0, x1, y1 = rect
    tries = 0
    while len(objs) < n and tries < n * 20:
        tries += 1
        sx = rnd.uniform(*size)
        sy = rnd.uniform(*size)
        x = rnd.uniform(x0 + sx / 2, x1 - sx / 2)
        y = rnd.uniform(y0 + sy / 2, y1 - sy / 2)
        if any(a[0] - sx / 2 < x < a[2] + sx / 2 and a[1] - sy / 2 < y < a[3] + sy / 2 for a in avoid):
            continue
        h = rnd.uniform(0.6, hmax)
        m = rnd.choice(mats)
        if rnd.random() < 0.3:
            objs.append(C.cyl(uid("gc"), min(sx, sy) / 2, h, loc=(x, y, z + h / 2), material=m,
                              verts=12, bevel=0.2))
        else:
            objs.append(C.box(uid("gb"), (sx, sy, h), loc=(x, y, z + h / 2), material=m,
                              bevel=min(0.35, min(sx, sy) * 0.2)))
    return objs


def vent_slats(center, size, n, z, frame_mat, glow_mat, slat_mat, axis="X"):
    """Recessed vent with n glowing slots between slats (heat vents)."""
    cx, cy = center
    sx, sy = size
    objs = [C.box(uid("vframe"), (sx + 1.6, sy + 1.6, 1.0), loc=(cx, cy, z - 0.3), material=frame_mat, bevel=0.3),
            C.box(uid("vglow"), (sx, sy, 0.6), loc=(cx, cy, z), material=glow_mat, bevel=0.0)]
    for i in range(n + 1):
        t = -0.5 + i / n
        if axis == "X":
            objs.append(C.box(uid("slat"), (0.7, sy, 0.8), loc=(cx + t * sx, cy, z + 0.45),
                              material=slat_mat, bevel=0.2))
        else:
            objs.append(C.box(uid("slat"), (sx, 0.7, 0.8), loc=(cx, cy + t * sy, z + 0.45),
                              material=slat_mat, bevel=0.2))
    return objs


def boolean_cut(target, cutter, solver="EXACT"):
    cutter.hide_render = True
    cutter["cutter"] = True
    cutter.hide_viewport = True
    m = target.modifiers.new("cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.solver = solver
    m.object = cutter
    # cut before bevel/weighted normals so the hole edges get bevelled too
    i = target.modifiers.find("cut")
    if i > 0:
        target.modifiers.move(i, 0)
    return m


def rock(name, r, loc, material, seed=0, squash=0.6):
    """Small faceted ore chunk."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in bm.verts:
        v.co = v.co * rnd.uniform(0.75, 1.15)
        v.co.z *= squash
    ob = C.mesh_obj(name, bm, material)
    ob.location = loc
    ob.rotation_euler = (0, 0, rnd.uniform(0, math.tau))
    return ob


def ngon(n, r, rot=0.0, c=(0, 0)):
    return [(c[0] + r * math.cos(rot + math.tau * i / n), c[1] + r * math.sin(rot + math.tau * i / n))
            for i in range(n)]


def move_all(objs, offset):
    for o in objs:
        if o.parent is None:
            o.location = Vector(o.location) + Vector(offset)


def machine_block(name, center, size, z, h, body_mat, mats, seed=0, vent=True):
    """A bevelled machinery block with organised roof detail (vent grille,
    valve caps, pipe stub, cable tray): a readable greeble, not a random box."""
    rnd = random.Random(seed)
    cx, cy = center
    sx, sy = size
    objs = [C.box(name, (sx, sy, h), loc=(cx, cy, z + h / 2), material=body_mat, bevel=min(0.6, min(sx, sy) * 0.15))]
    top = z + h
    long_x = sx >= sy
    if vent and min(sx, sy) >= 4:
        vs = (sx * 0.5, sy * 0.55) if long_x else (sx * 0.55, sy * 0.5)
        vc = (cx - sx * 0.18, cy) if long_x else (cx, cy - sy * 0.18)
        objs.append(C.box(name + "_v", (vs[0], vs[1], 0.5), loc=(vc[0], vc[1], top + 0.1), material=mats["grille"], bevel=0.1))
    n = 2 if max(sx, sy) > 6 else 1
    for i in range(n):
        t = 0.3 + 0.12 * i
        px = cx + sx * t if long_x else cx + rnd.uniform(-0.25, 0.25) * sx
        py = cy + rnd.uniform(-0.25, 0.25) * sy if long_x else cy + sy * t
        r = min(sx, sy) * rnd.uniform(0.14, 0.2)
        objs.append(C.cyl(name + f"_c{i}", r, 1.4, loc=(px, py, top + 0.7), material=mats["light_steel"], verts=12, bevel=0.2))
        objs.append(C.cyl(name + f"_cc{i}", r * 0.45, 1.6, loc=(px, py, top + 0.9), material=rnd.choice([mats["orange_s"], mats["gun_s"]]), verts=8, bevel=0.1))
    return objs
