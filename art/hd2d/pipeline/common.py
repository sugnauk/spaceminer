"""Beltbreaker HD-2D Blender pipeline: shared scene, material and render code.

Every sprite is rendered top-down with an orthographic camera and written as
a set of maps that the game lights in real time (see
godot/shaders/hd2d_lit.gdshader):

  <name>_albedo.png  base colour with ambient occlusion and edge wear baked in,
                     hard alpha, 1 px dark outline. NO direct lighting: the
                     game lights it from the normal map, so it can rotate.
  <name>_normal.png  surface normal in camera space, encoded 0.5 + 0.5 * n
                     (R = +x right, G = +y up the image, B = toward the camera).
  <name>_emit.png    emissive colour (windows, engine glow, hazard lamps).
  <name>_mask.png    optional extra channels (asteroids: R vein, G crystal,
                     B fracture). Written only when a mask mode is rendered.
  <name>.json        size, anchors (engines, muzzles, lights) and pivots.

Conventions
  * 1 Blender unit = 1 final sprite pixel = 1 game world unit.
  * The camera looks down -Z. Blender +X is game +X (a ship faces +X),
    Blender +Y is up the image, which is game -Y.
  * Anchors are written in game sprite-local coordinates: (x, -y) relative to
    the sprite centre, in pixels.
  * Renders are supersampled (SS x) and box-filtered down, alpha is cut hard
    and a dark 1 px outline is added, so the result reads as pixel art.

Run a generator with:  python3 art/hd2d/pipeline/<script>.py
(bpy is the pip "bpy" module, Blender 5.3; Cycles on the CPU.)
"""
import json
import math
import os

import bpy  # noqa: I001  (bpy must load before bmesh)
import bmesh
import numpy as np
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art/hd2d
REPO = os.path.dirname(os.path.dirname(ROOT))
OUT = os.path.join(REPO, "godot", "assets", "hd2d")     # sprites the game loads
SOURCE = os.path.join(ROOT, "source")                    # .blend files (editable)
PREVIEW = os.path.join(ROOT, "previews")                 # lit previews for review
TMP = os.path.join(ROOT, "tmp")                          # raw renders (ignored)
SS = 3            # supersampling factor
OUTLINE = (0.035, 0.04, 0.06)

# --------------------------------------------------------------------- scene


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 24
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 4
    s.render.film_transparent = True
    s.render.filter_size = 0.6
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.render.image_settings.color_depth = "16"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0, 0, 0, 1)
    bg.inputs[1].default_value = 0.0
    s.world = world
    MATS.clear()
    return s


def camera(w, h, z=500.0):
    s = bpy.context.scene
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(w, h)
    cam_data.clip_start = 0.1
    cam_data.clip_end = z * 2
    cam = bpy.data.objects.new("cam", cam_data)
    cam.location = (0, 0, z)
    s.collection.objects.link(cam)
    s.camera = cam
    s.render.resolution_x = int(w * SS)
    s.render.resolution_y = int(h * SS)
    s.render.pixel_aspect_x = 1
    s.render.pixel_aspect_y = 1
    return cam


# ----------------------------------------------------------------- materials
#
# A material is described once (base colour builder, metal, roughness,
# emission) and rebuilt for each render mode by set_mode().

MATS = {}


def mat(name, base=(0.8, 0.8, 0.8), metal=0.0, rough=0.5, emit=None, emit_strength=1.0,
        builder=None, mask=None, wear=0.35):
    """Register a material. `base` is linear RGB or `builder(nt, coord) -> colour socket`
    may be given (coord = object-space Texture Coordinate). `emit` is an RGB colour.
    `mask` is an optional RGB tuple (or builder) used by the "mask" render mode.
    `wear` brightens convex edges (pointiness) in the albedo."""
    if name in MATS:
        return MATS[name]["mat"]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    MATS[name] = dict(mat=m, base=base, metal=metal, rough=rough, emit=emit,
                      emit_strength=emit_strength, builder=builder, mask=mask, wear=wear)
    _build(name, "albedo")
    return m


def _rgb(nt, value):
    n = nt.nodes.new("ShaderNodeRGB")
    n.outputs[0].default_value = (value[0], value[1], value[2], 1)
    return n.outputs[0]


def _build(name, mode):
    d = MATS[name]
    m = d["mat"]
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    coord = nt.nodes.new("ShaderNodeTexCoord")
    if mode == "albedo":
        col = d["builder"](nt, coord) if d["builder"] else _rgb(nt, d["base"])
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 12
        ao.inputs["Distance"].default_value = 6.0
        # AO darkens crevices: mix(0.35, 1, ao)
        ao_m = nt.nodes.new("ShaderNodeMath")
        ao_m.operation = "MULTIPLY_ADD"
        ao_m.inputs[1].default_value = 0.65
        ao_m.inputs[2].default_value = 0.35
        nt.links.new(ao.outputs["AO"], ao_m.inputs[0])
        # edge wear from pointiness: brighten convex edges
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        ramp = nt.nodes.new("ShaderNodeMapRange")
        ramp.inputs["From Min"].default_value = 0.52
        ramp.inputs["From Max"].default_value = 0.62
        ramp.inputs["To Min"].default_value = 1.0
        ramp.inputs["To Max"].default_value = 1.0 + d["wear"]
        nt.links.new(geo.outputs["Pointiness"], ramp.inputs["Value"])
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        nt.links.new(ao_m.outputs[0], mul.inputs[0])
        nt.links.new(ramp.outputs[0], mul.inputs[1])
        mix = nt.nodes.new("ShaderNodeVectorMath")
        mix.operation = "SCALE"
        nt.links.new(col, mix.inputs[0])
        nt.links.new(mul.outputs[0], mix.inputs["Scale"])
        nt.links.new(mix.outputs[0], em.inputs[0])
    elif mode == "normal":
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sc = nt.nodes.new("ShaderNodeVectorMath")
        sc.operation = "MULTIPLY_ADD"
        sc.inputs[1].default_value = (0.5, 0.5, 0.5)
        sc.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(geo.outputs["Normal"], sc.inputs[0])
        nt.links.new(sc.outputs[0], em.inputs[0])
    elif mode == "emit":
        if d["emit"] is None:
            em.inputs[0].default_value = (0, 0, 0, 1)
        else:
            e = d["emit"]
            em.inputs[0].default_value = (e[0], e[1], e[2], 1)
            em.inputs[1].default_value = d["emit_strength"]
    elif mode == "mask":
        mk = d["mask"]
        if mk is None:
            em.inputs[0].default_value = (0, 0, 0, 1)
        elif callable(mk):
            nt.links.new(mk(nt, coord), em.inputs[0])
        else:
            em.inputs[0].default_value = (mk[0], mk[1], mk[2], 1)
    elif mode == "metal":
        v = d["metal"] * 0.6 + (1.0 - d["rough"]) * 0.4
        em.inputs[0].default_value = (v, v, v, 1)


def set_mode(mode):
    for name in MATS:
        _build(name, mode)


# common palette (linear RGB) matching the art direction
PAL = {
    "hull_white": (0.78, 0.78, 0.76),
    "hull_orange": (0.86, 0.30, 0.04),
    "gunmetal": (0.11, 0.12, 0.14),
    "steel": (0.36, 0.38, 0.41),
    "dark": (0.035, 0.04, 0.05),
    "brass": (0.55, 0.36, 0.12),
    "amber": (1.0, 0.55, 0.12),
    "engine_blue": (0.25, 0.6, 1.0),
    "tractor": (0.2, 0.95, 0.85),
    "glass": (0.05, 0.12, 0.18),
    "hazard_yellow": (0.85, 0.6, 0.02),
}


def hazard_builder(a=(0.85, 0.6, 0.02), b=(0.03, 0.03, 0.035), scale=0.35):
    """Diagonal hazard stripes in object space."""
    def build(nt, coord):
        wave = nt.nodes.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "DIAGONAL"
        wave.wave_profile = "SAW"
        wave.inputs["Scale"].default_value = scale
        nt.links.new(coord.outputs["Object"], wave.inputs["Vector"])
        st = nt.nodes.new("ShaderNodeMath")
        st.operation = "GREATER_THAN"
        st.inputs[1].default_value = 0.5
        nt.links.new(wave.outputs["Fac"], st.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (*b, 1)
        mix.inputs["B"].default_value = (*a, 1)
        nt.links.new(st.outputs[0], mix.inputs["Factor"])
        return mix.outputs["Result"]
    return build


def panel_builder(base, variation=0.08, scale=0.12):
    """Base colour with subtle per-panel tone variation (Voronoi cells), the
    hull-plating look of the concept art."""
    def build(nt, coord):
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "F1"
        vor.distance = "CHEBYCHEV"
        vor.inputs["Scale"].default_value = scale
        nt.links.new(coord.outputs["Object"], vor.inputs["Vector"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(vor.outputs["Color"], sep.inputs[0])
        k = nt.nodes.new("ShaderNodeMath")
        k.operation = "MULTIPLY_ADD"
        k.inputs[1].default_value = variation
        k.inputs[2].default_value = 1.0 - variation * 0.5
        nt.links.new(sep.outputs[0], k.inputs[0])
        sc = nt.nodes.new("ShaderNodeVectorMath")
        sc.operation = "SCALE"
        sc.inputs[0].default_value = base
        nt.links.new(k.outputs[0], sc.inputs["Scale"])
        return sc.outputs[0]
    return build


# --------------------------------------------------------------- geometry kit


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def mesh_obj(name, bm, material=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    if material is not None:
        ob.data.materials.append(material)
    return link(ob)


def box(name, size, loc=(0, 0, 0), material=None, bevel=0.6, segments=2, rot=(0, 0, 0)):
    """Bevelled box. size = full extents (x, y, z)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    ob = mesh_obj(name, bm, material)
    ob.location = loc
    ob.rotation_euler = rot
    if bevel > 0:
        bevel_mod(ob, bevel, segments)
    return ob


def cyl(name, r, depth, loc=(0, 0, 0), material=None, verts=24, bevel=0.4, rot=(0, 0, 0), r2=None):
    """Bevelled cylinder (or cone frustum when r2 is given) along local Z."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts,
                          radius1=r, radius2=r if r2 is None else r2, depth=depth)
    ob = mesh_obj(name, bm, material)
    ob.location = loc
    ob.rotation_euler = rot
    if bevel > 0:
        bevel_mod(ob, bevel, 2)
    return ob


def sphere(name, r, loc=(0, 0, 0), material=None, seg=24, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    ob = mesh_obj(name, bm, material)
    ob.location = loc
    ob.scale = scale
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def prism(name, pts, depth, z=0.0, material=None, bevel=0.6):
    """Extrude a 2D outline (list of (x, y), counter-clockwise) to a slab with
    its bottom at z. Good for hull plates with deliberate silhouettes."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, z)) for x, y in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.z += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_obj(name, bm, material)
    if bevel > 0:
        bevel_mod(ob, bevel, 2)
    return ob


def bevel_mod(ob, width, segments=2):
    m = ob.modifiers.new("bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(35)
    m.harden_normals = True
    try:
        wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        wn.keep_sharp = True
    except Exception:
        pass
    return m


def array_along(fn, n, start, step):
    """Call fn(i, position) for n positions from start by step (tuples)."""
    out = []
    for i in range(n):
        p = tuple(start[k] + step[k] * i for k in range(3))
        out.append(fn(i, p))
    return out


def mirror_y(ob):
    m = ob.modifiers.new("mirror", "MIRROR")
    m.use_axis = (False, True, False)
    return ob


def parent_all(objs, parent):
    for o in objs:
        o.parent = parent


def empty(name, loc=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    return link(e)


# ----------------------------------------------------------------- rendering


def _load(path):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = "Non-Color"     # keep the stored (encoded) values
    w, h = img.size
    a = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1].copy()     # top row first


def _down(a, ss):
    h, w, c = a.shape
    return a.reshape(h // ss, ss, w // ss, ss, c).mean(axis=(1, 3))


def _render(mode, path):
    set_mode(mode)
    s = bpy.context.scene
    s.cycles.samples = 24 if mode == "albedo" else 4
    # colour maps go through the Standard (sRGB) transform; data maps are raw
    s.view_settings.view_transform = "Standard" if mode in ("albedo", "emit") else "Raw"
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return _load(path)


def _save(arr, path):
    from PIL import Image
    a = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(path)


def _outline(alpha):
    """Pixels just outside the silhouette (4-neighbourhood)."""
    a = alpha > 0
    out = np.zeros_like(a)
    out[1:, :] |= a[:-1, :]
    out[:-1, :] |= a[1:, :]
    out[:, 1:] |= a[:, :-1]
    out[:, :-1] |= a[:, 1:]
    return out & ~a


def blur(a, r):
    """Separable box blur repeated 3x (close to gaussian) on an HxWxC array."""
    out = a.copy()
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0)] * out.ndim
            pad[axis] = (r, r)
            p = np.pad(out, pad, mode="constant")
            c = np.cumsum(p, axis=axis)
            c = np.concatenate([np.zeros_like(np.take(c, [0], axis=axis)), c], axis=axis)
            n = out.shape[axis]
            out = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=axis) - np.take(c, range(0, n), axis=axis)) / (2 * r + 1)
    return out


def render_sprite(name, w, h, anchors=None, extra=None, modes=("albedo", "normal", "emit"),
                  outdir=None, outline=True, glow_radius=0, quantize=48):
    """Render the current scene as a sprite set. w, h are the final sprite size
    in pixels (= Blender units, the camera covers exactly w x h around the
    origin). anchors: {name: [(x, y), ...]} in Blender XY. Returns the manifest."""
    outdir = outdir or OUT
    os.makedirs(outdir, exist_ok=True)
    tmp = TMP
    os.makedirs(tmp, exist_ok=True)
    camera(w, h)
    res = {}
    for mode in modes:
        res[mode] = _down(_render(mode, os.path.join(tmp, name + "_" + mode + ".png")), SS)
    alb = res["albedo"]
    alpha = (alb[..., 3] > 0.45).astype(np.float32)
    # un-premultiply the box-filtered colour along soft edges
    for k, arr in res.items():
        cov = np.maximum(arr[..., 3:4], 1e-4)
        arr[..., :3] = np.where(arr[..., 3:4] > 0, arr[..., :3] / cov, 0)
        arr[..., 3] = alpha
    # albedo: gentle colour quantisation keeps the pixel-art feel
    if quantize:
        alb[..., :3] = np.round(alb[..., :3] * quantize) / quantize
    if outline:
        ol = _outline(alpha)
        alb[ol, :3] = OUTLINE
        alb[ol, 3] = 1.0
        for k in res:
            if k != "albedo":
                res[k][ol, 3] = 1.0
                if k == "normal":
                    res[k][ol, :3] = (0.5, 0.5, 1.0)
                else:
                    res[k][ol, :3] = 0.0
    if "normal" in res:
        n = res["normal"][..., :3] * 2.0 - 1.0
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-4)
        res["normal"][..., :3] = np.where(res["normal"][..., 3:4] > 0, n * 0.5 + 0.5, (0.5, 0.5, 1.0))
    files = {}
    for k, arr in res.items():
        p = os.path.join(outdir, f"{name}_{k}.png")
        _save(arr, p)
        files[k] = os.path.basename(p)
    man = {"name": name, "w": w, "h": h, "files": files, "anchors": {}, "pivots": {}}
    if glow_radius and "emit" in res:
        e = res["emit"].copy()
        e[..., :3] *= e[..., 3:4]
        pad = glow_radius * 3
        e = np.pad(e, ((pad, pad), (pad, pad), (0, 0)))
        g = blur(e[..., :3], glow_radius)
        lum = g.max(axis=-1, keepdims=True)
        glow = np.concatenate([g / np.maximum(lum, 1e-4), np.clip(lum * 2.5, 0, 1)], axis=-1)
        p = os.path.join(outdir, f"{name}_glow.png")
        _save(glow, p)
        files["glow"] = os.path.basename(p)
        man["glow_pad"] = pad
    for k, pts in (anchors or {}).items():
        man["anchors"][k] = [[round(x, 2), round(-y, 2)] for x, y in pts]
    if extra:
        man.update(extra)
    with open(os.path.join(outdir, name + ".json"), "w") as f:
        json.dump(man, f, indent=1)
    return man


def save_blend(name):
    os.makedirs(SOURCE, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE, name + ".blend"), compress=True)


def preview(name, outdir=None, light=(-0.55, 0.6, 0.58), bg=(0.02, 0.03, 0.06)):
    """Composite a lit preview of a rendered sprite set (top-left sun, like the
    game) for visual review. Writes <name>_preview.png at 4x scale."""
    from PIL import Image
    outdir = outdir or OUT
    def ld(k):
        return np.asarray(Image.open(os.path.join(outdir, f"{name}_{k}.png")).convert("RGBA")).astype(np.float32) / 255.0
    alb = ld("albedo")
    nrm = ld("normal")[..., :3] * 2 - 1
    L = np.array(light) / np.linalg.norm(light)
    d = np.clip((nrm * L).sum(-1, keepdims=True), 0, 1)
    d = np.floor(d * 6) / 6
    col = alb[..., :3] * (0.22 + 1.1 * d)
    if os.path.exists(os.path.join(outdir, f"{name}_emit.png")):
        col += ld("emit")[..., :3] * 1.2
    a = alb[..., 3:4]
    img = col * a + np.array(bg) * (1 - a)
    img = np.clip(img, 0, 1) ** (1 / 1.0)
    im = Image.fromarray((img * 255).astype(np.uint8), "RGB")
    im = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
    os.makedirs(PREVIEW, exist_ok=True)
    p = os.path.join(PREVIEW, f"{name}_preview.png")
    im.save(p)
    return p
