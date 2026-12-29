"""Beltbreaker voxel pipeline: model, export and preview voxel art.

Models are built procedurally in Python as 3D grids of material ids and
exported three ways:

  godot/assets/voxel/<name>.png    game data map, one texel per voxel column
                                   (seen from above), followed by the voxel
                                   layers as slices (see volume_atlas):
                                     R = height of the top voxel (voxels, 0..255)
                                     G = material id of the top voxel (palette row)
                                     B = baked ambient occlusion (255 = open)
                                     A = 255 where a column exists, 0 = empty
  godot/assets/voxel/<name>.json   size, voxel size, anchors (game px), parts
  art/voxel/source/<name>.vox      MagicaVoxel file (editable)
  art/voxel/source/<name>.blend    Blender scene of the bevelled voxel mesh
  art/voxel/previews/<name>.png    Blender beauty render for review (3/4 view)

The game (godot/shaders/voxel.gdshader) draws the data map with per-voxel
bevels, height shading, cast shadows from the top-left sun, emissive
materials and local lights, rotated freely. One shared palette
(godot/assets/voxel/palette.png) holds every material.

Axes: x = forward (ships face +x), y = left (up the image), z = up toward the
camera. Game sprite-local coordinates: gx = x, gy = -y, centred, scaled by
VOXEL world units per voxel.
"""
import json
import math
import os
import struct

import numpy as np

VOXEL = 1.5                                   # world units per voxel (finer cuboids for PC quality)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # art/voxel
REPO = os.path.dirname(os.path.dirname(ROOT))
OUT = os.path.join(REPO, "godot", "assets", "voxel")
SOURCE = os.path.join(ROOT, "source")
PREVIEW = os.path.join(ROOT, "previews")

# ------------------------------------------------------------------ palette
# name: (sRGB hex, emissive strength, metal 0..1)
# Ids are stable: append new materials at the end; 240+ are reserved for
# per-object tints (asteroid minerals) resolved by the shader.
MATERIALS = [
    ("empty", "#000000", 0, 0),
    ("white", "#d9dbd6", 0, 0.1),
    ("white2", "#c3c6c3", 0, 0.1),
    ("orange", "#e0631c", 0, 0.1),
    ("orange2", "#b84a16", 0, 0.1),
    ("gunmetal", "#3b4049", 0, 0.7),
    ("gunmetal2", "#2b2f37", 0, 0.7),
    ("steel", "#727b86", 0, 0.8),
    ("steel2", "#5a626d", 0, 0.8),
    ("dark", "#16191f", 0, 0.3),
    ("glass", "#1d3a4f", 0, 0.9),
    ("window", "#ffb547", 1.6, 0),          # glowing amber window
    ("engine", "#57b8ff", 2.2, 0),          # electric-blue engine core
    ("engine_rim", "#2f6fae", 0.6, 0.6),
    ("tractor", "#3ff2d6", 1.8, 0),         # turquoise tractor emitter
    ("laser", "#ff8a2a", 2.0, 0),           # orange mining laser tip
    ("lamp_red", "#ff3b3b", 2.0, 0),
    ("lamp_green", "#47ff7a", 2.0, 0),
    ("lamp_amber", "#ffc04a", 2.0, 0),
    ("hazard", "#e8b21c", 0, 0.1),
    ("hazard_k", "#1c1d20", 0, 0.1),
    ("brass", "#a87a3a", 0, 0.8),
    ("copper", "#b5653a", 0, 0.8),
    ("solar", "#1f3d7a", 0.15, 0.9),
    ("solar_line", "#8fa6c8", 0, 0.9),
    ("radiator", "#9aa3ab", 0, 0.6),
    ("pipe", "#868e97", 0, 0.8),
    ("teal", "#3fbfa8", 0, 0.2),            # drone accents
    ("blue", "#3d8fdc", 0, 0.2),
    ("rust", "#d07a45", 0, 0.2),
    ("furnace", "#ff7a1a", 2.6, 0),         # molten furnace mouth
    ("molten", "#ffd24a", 3.0, 0),
    ("ore_grey", "#8a8378", 0, 0.1),        # conveyor ore
    ("rock1", "#6e6358", 0, 0),             # asteroid rock tones (tinted per planet)
    ("rock2", "#5b5149", 0, 0),
    ("rock3", "#4a423b", 0, 0),
    ("rock4", "#857a6d", 0, 0),
    ("rock_ice", "#a9c3d6", 0, 0.2),
    ("rock_metal", "#4a4c52", 0, 0.6),
    ("deck", "#4c535d", 0, 0.6),
    ("deck2", "#434951", 0, 0.6),
    ("lamp_white", "#e8f4ff", 2.0, 0),
    ("lamp_blue", "#4aa8ff", 2.0, 0),
    ("teal2", "#2a8576", 0, 0.3),           # darker drone accents (trim, seams)
    ("blue2", "#2a5f99", 0, 0.3),
    ("rust2", "#93502c", 0, 0.3),
    ("window_dim", "#96601e", 1.0, 0),      # softer glows for larger lit areas
    ("engine_dim", "#2a5c88", 1.3, 0),      # (stay saturated in the game shader)
    ("tractor_dim", "#2a9682", 1.0, 0),
    ("ember", "#b8441a", 1.1, 0),           # refinery heat-vent slats (dimmer than furnace)
    ("lamp_red_dim", "#8a2226", 1.0, 0),    # halos around hot nav-lamp cores
    ("lamp_green_dim", "#1f8a48", 1.0, 0),
    # --- factions (concept sheets factions_a..d) ---
    ("cyan", "#5ce8ff", 2.0, 0),            # player utility glow (true cyan)
    ("cyan_dim", "#2a8fa8", 1.1, 0),
    ("red", "#b3122a", 0, 0.3),             # Vharr armour
    ("red2", "#7a0c1e", 0, 0.4),
    ("red_dark", "#2a0a10", 0, 0.5),
    ("red_glow", "#ff2a3a", 2.4, 0),        # Vharr emissive
    ("red_glow_dim", "#9a1424", 1.2, 0),
    ("ivory", "#e6dcc4", 0, 0.1),           # Concord armour
    ("ivory2", "#c9bc9e", 0, 0.15),
    ("gold", "#d6a03a", 0, 0.85),
    ("gold2", "#9c6f24", 0, 0.85),
    ("teal_glow", "#3cf0e0", 2.2, 0),       # Concord emissive
    ("teal_glow_dim", "#1f9a92", 1.1, 0),
    ("olive", "#5d6236", 0, 0.3),           # Rustbanner armour
    ("olive2", "#40452a", 0, 0.35),
    ("ochre", "#b9822e", 0, 0.4),
    ("ochre2", "#7f5620", 0, 0.45),
    ("rusty", "#7a4128", 0, 0.5),
    ("banner", "#3f6b3a", 0, 0.05),         # cloth banners
    ("green_glow", "#3cff8a", 2.2, 0),      # Rustbanner emissive
    ("green_glow_dim", "#1f9a52", 1.1, 0),
    ("plasma", "#ffd9a0", 2.8, 0),          # muzzle flash / plasma cores
    # v0.24 ship brands (see art/voxel/pipeline/BRANDS.md)
    ("opt_yellow", "#f2b705", 0, 0.2),      # Optimus Heavy Industries: hazard yellow
    ("opt_yellow2", "#b88a04", 0, 0.2),
    ("opt_iron", "#4a4d52", 0, 0.8),        # worn industrial iron
    ("opt_iron2", "#35383c", 0, 0.8),
    ("war_gun", "#3a3f45", 0, 0.75),        # WarTech Arms: gunmetal
    ("war_gun2", "#262a2f", 0, 0.75),
    ("war_red", "#c42a2a", 0, 0.2),
    ("war_red2", "#8e1d1d", 0, 0.2),
    ("helix_white", "#eef3f6", 0, 0.1),     # Helix Dynamics: gloss white and cyan
    ("helix_white2", "#cfd8de", 0, 0.1),
    ("helix_cyan", "#2fd3e8", 0, 0.3),
    ("helix_glow", "#7ff3ff", 1.6, 0),
    ("atlas_green", "#3f7d4f", 0, 0.2),     # Atlas Haulage: freight green and cream
    ("atlas_green2", "#2e5e3b", 0, 0.2),
    ("atlas_cream", "#e8dfc4", 0, 0.1),
    ("atlas_cream2", "#c9bfa3", 0, 0.1),
    ("corv_navy", "#1f2f5c", 0, 0.5),       # Corvane Systems: navy and gold
    ("corv_navy2", "#16224a", 0, 0.5),
    ("corv_gold", "#d4a93a", 0, 0.85),
    ("corv_gold2", "#9c7a26", 0, 0.85),
    ("umbra_black", "#141218", 0, 0.4),     # Umbra Works: matte black, violet seams
    ("umbra_black2", "#0c0b0f", 0, 0.4),
    ("umbra_violet", "#5b3a8a", 0, 0.5),
    ("umbra_seam", "#b46cff", 2.0, 0),
    # v0.28 engines and wear (lived_in.py). The engine_* glows dim to an idle
    # pilot light when a ship is parked (voxel.gd ENGINES_IDLE).
    ("engine_hot", "#eafcff", 2.8, 0),      # white-hot nozzle core
    ("engine_ring", "#3a9cff", 1.0, 0),     # bright injector ring inside the bell
    ("engine_halo", "#1d4a7a", 0.8, 0),     # dimmer glow at the edge of the bore
    ("soot", "#1b1816", 0, 0.25),           # carbon soot around nozzles and vents
    ("heat_blue", "#3d4c7e", 0, 0.9),       # heat-blued metal on nozzle lips
    ("heat_gold", "#8c6c3c", 0, 0.9),       # straw heat tint further up the bell
    ("grime", "#3b362f", 0, 0.2),           # dirt and oil streaks
    ("rust_streak", "#6e3c24", 0, 0.3),     # weeping rust under bolts and seams
    ("stencil", "#e6e4da", 0, 0.1),         # painted markings and hull numbers
    ("bare_metal", "#9097a0", 0, 0.95),     # paint chipped back to the metal
    # faction engine glows (kit_hulls.bell glow=...): idle like engine_halo / engine_ring
    ("rust_halo", "#1c6a3a", 0.8, 0),       # Rustbanner green
    ("rust_ring", "#3cff8a", 1.0, 0),
    ("vharr_halo", "#7a1220", 0.8, 0),      # Vharr red
    ("vharr_ring", "#ff3a48", 1.0, 0),
    ("concord_halo", "#16706a", 0.8, 0),    # Concord teal
    ("concord_ring", "#3cf0e0", 1.0, 0),
    # v0.29 interior floor plating: matte (low metal) so lit voxel tops keep
    # the dark station mood; kit_rough.floor_tile() maps deck tones onto them
    ("floor", "#2c3036", 0, 0.2),
    ("floor2", "#24272c", 0, 0.2),
    ("floor3", "#363a41", 0, 0.25),
    # v0.37 hangar deck: lighter, matte industrial plating (not the ship decks)
    ("hdeck", "#5d6269", 0, 0.25),
    ("hdeck2", "#4d5259", 0, 0.25),
    ("hdeck3", "#656a71", 0, 0.25),
    # v0.29 planet surfaces (terrain.py; godot/shaders/terrain_gen.gdshader).
    # Keep these together: the voxel shader shows rock strata on the side
    # faces of ter_grass1 .. ter_sand (its strata_lo / strata_hi range).
    ("ter_grass1", "#5b7f43", 0, 0),
    ("ter_grass2", "#678a49", 0, 0),
    ("ter_grass3", "#4b7040", 0, 0),
    ("ter_tip", "#98b068", 0, 0),
    ("ter_dirt", "#7a5c3d", 0, 0),
    ("ter_dirt2", "#5f4630", 0, 0),
    ("ter_gravel", "#898277", 0, 0),
    ("ter_soil", "#3e3125", 0, 0),
    ("ter_conc", "#a4a6a1", 0, 0.1),
    ("ter_conc2", "#878b87", 0, 0.1),
    ("ter_paint", "#dcb43a", 0, 0.1),
    ("ter_path", "#9c815e", 0, 0),
    ("ter_rego1", "#8f8e89", 0, 0),
    ("ter_rego2", "#7a7974", 0, 0),
    ("ter_rego3", "#a5a49e", 0, 0),
    ("ter_basalt", "#4e4d4b", 0, 0.1),
    ("ter_dust", "#c6c4bb", 0, 0),
    ("ter_scorch", "#2b2623", 0, 0.2),
    ("ter_moss", "#7d8a4a", 0, 0),
    ("ter_flower", "#e9d46b", 0, 0),
    ("ter_sand", "#c2a878", 0, 0),
    # surface props (terrain.py)
    ("bark", "#5a4330", 0, 0),
    ("bark2", "#3f2f22", 0, 0),
    ("leaf1", "#3f7a36", 0, 0),
    ("leaf2", "#2f6430", 0, 0),
    ("leaf3", "#5a9440", 0, 0),
    ("pine1", "#2c5a3a", 0, 0),
    ("pine2", "#21472f", 0, 0),
    # v0.178 cosy base furniture (atelier.py): fabrics and warm wood
    ("fabric_oat", "#d9c6a5", 0, 0),
    ("fabric_oat2", "#b9a483", 0, 0),
    ("fabric_rust", "#b4623f", 0, 0),
    ("fabric_sage", "#7f9c7e", 0, 0),
    ("wood_warm", "#a8714a", 0, 0.05),
    ("wood_warm2", "#7c5034", 0, 0.05),
    # explosions and fires (wreckage.py): a fire ramp that keeps its own
    # colours lit, where the machine glows above burn out to flat yellow
    ("fire_white", "#ffe9b0", 0.95, 0),
    ("fire_yellow", "#ffb83a", 0.8, 0),
    ("fire_orange", "#f47a1c", 0.75, 0),
    ("fire_deep", "#cf4210", 0.7, 0),
    ("fire_red", "#8e2209", 0.6, 0),
    ("fire_dark", "#471309", 0.35, 0),
    ("smoke_dark", "#2a2422", 0, 0),
    ("smoke", "#443a36", 0, 0),
    # thrusters (docking.py): the fire ramp's blue sister, and cold gas
    ("jet_white", "#e4f6ff", 0.95, 0),
    ("jet_pale", "#9adcff", 0.85, 0),
    ("jet_blue", "#45a4ff", 0.75, 0),
    ("jet_deep", "#1f62cc", 0.7, 0),
    ("jet_dark", "#122c66", 0.35, 0),
    ("vapour", "#d3dbe0", 0.42, 0),
    ("vapour2", "#98a4ae", 0.34, 0),       # these two take a livery tint (dust)
    # the Oruun (oruun.py): their skin, cloth, stone and soft gold light
    ("oru_plum", "#6b3fa0", 0, 0.1),
    ("oru_plum2", "#4a2a78", 0, 0.1),
    ("oru_plum3", "#2c1a4a", 0, 0.1),
    ("oru_lilac", "#a583d6", 0, 0),
    ("oru_lilac2", "#8562bb", 0, 0),
    ("oru_pale", "#d8c6f0", 0, 0),
    ("oru_orchid", "#c05fb8", 0, 0),
    ("oru_indigo", "#33306b", 0, 0),
    ("oru_indigo2", "#24224d", 0, 0),
    ("oru_stone", "#5c5068", 0, 0),
    ("oru_stone2", "#4c4157", 0, 0),
    ("oru_stone3", "#6d617a", 0, 0),
    ("oru_glow", "#ffd873", 0.95, 0),      # low emission, so it stays gold instead of burning out to white
    ("oru_glow2", "#b8842a", 0.6, 0),
    # neon tube for the contract hub (contract_hub.py); low emission keeps the colour
    ("neon_pink", "#ff3f9e", 1.0, 0),
    ("neon_pink2", "#8c2260", 0.7, 0),
    ("neon_cyan", "#2fd0ff", 1.0, 0),
    ("neon_cyan2", "#175f86", 0.7, 0),
    ("neon_red", "#ff3038", 1.0, 0),
    ("neon_red2", "#8a1a26", 0.7, 0),
    ("neon_amber", "#ffae2e", 0.9, 0),
    ("neon_amber2", "#855016", 0.6, 0),
    ("neon_violet", "#9a5cff", 1.0, 0),
    # stealth suits (stealth.py): matte darks blue enough to stay cold in warm light
    ("st_ink", "#161d30", 0, 0),
    ("st_ink2", "#0d1120", 0, 0),
    ("st_ash", "#2b364f", 0, 0.05),
    ("st_haze", "#6f84a2", 0, 0.1),        # the Mirage's plate
    ("st_haze2", "#9fb4ce", 0, 0.1),
    ("st_beetle", "#12332c", 0, 0.2),      # the Mantis's shell
    ("st_beetle2", "#1f5443", 0, 0.2),
    ("st_acid", "#9ad62c", 0.1, 0),
    ("st_violet", "#7a34ff", 0.6, 0),
    ("st_slate", "#202941", 0, 0),
    ("st_moss", "#1d271c", 0, 0),
    ("st_moss2", "#2b3725", 0, 0),
    ("st_moss3", "#4c5530", 0, 0),
    ("st_wine", "#5c1420", 0, 0),
    ("st_teal", "#17555c", 0, 0),
    ("st_teal2", "#0f3a42", 0, 0),
    ("st_belly", "#7587a2", 0, 0),
    ("st_belly2", "#50607a", 0, 0),
    ("st_tooth", "#c9bfa4", 0.12, 0),      # keeps a hint of light, so teeth read in the shade of a snout
    # the giant beasts (giant_worm.py): a few deep tones each, bone, one glow
    ("gb_hide", "#54382c", 0, 0),
    ("gb_hide2", "#402a23", 0, 0),
    ("gb_rim", "#271a18", 0, 0),
    ("gb_skin", "#b98a68", 0.06, 0),        # soft and pale: where it can be hurt
    ("gb_gum", "#5c211d", 0.05, 0),
    ("hb_hide", "#453d33", 0, 0),            # the Hillback (giant_hill.py)
    ("hb_hide2", "#332d27", 0, 0),
    ("hb_rim", "#1f1c1a", 0, 0),
    ("hb_skin", "#6d6a3c", 0.05, 0),
    ("hb_sap", "#d9ff5a", 0.95, 0),         # its sap: the one thing about it that glows
    ("hb_sap2", "#7d9a26", 0.6, 0),
    ("hb_turf", "#557d3c", 0, 0),            # what grows on it, green in every country
    ("hb_tip", "#8fb35c", 0, 0),
    # Full: up to the liquids. A kit's own colours go in a book (BOOKS below),
    # which has 32 rows to itself.
]
TINT_VEIN = 240        # tinted by the rock's primary mineral
TINT_CRYSTAL = 241     # tinted by the rock's mineral, glowing
TINT_VEIN2 = 242       # secondary mineral
TINT_CORE = 243        # rich ore core (revealed when mined), glowing
M = {name: i for i, (name, *_r) in enumerate(MATERIALS)}
# Liquids (godot/shaders/liquid.gdshaderinc, src/art/liquid.gd): these move,
# ripple and mirror what is round them; the colour here is only the still one
# (a floor channel's own). Tops ripple, sides fall; liq_lit sides only shimmer
# (tanks). They sit at fixed rows, so appending materials never moves them.
LIQ0 = 224
LIQUIDS = [
    ("liq_water", "#2a6c94", 0, 0),
    ("liq_river", "#14243c", 0, 0),
    ("liq_murk", "#4c5228", 0, 0),
    ("liq_acid", "#7fae24", 0.4, 0),
    ("liq_lit", "#2196b8", 0.5, 0),        # lit from within: tanks, glowing streams
    ("liq_lava", "#e8661c", 0.8, 0),
    ("liq_ice", "#9cc4dc", 0, 0),
    ("liq_violet", "#6a3cb0", 0.4, 0),
    ("liq_coolant", "#1c7f98", 0.4, 0),
    ("liq_puddle", "#141822", 0, 0),
]
M.update({name: LIQ0 + i for i, (name, *_r) in enumerate(LIQUIDS)})
# See-through water in a glass tank (fish_tank.py, voxel.gdshader): takes the
# colour of the draw's tint slot. No row in the palette of its own.
M["aqua"] = 234
M.update({"vein": TINT_VEIN, "crystal": TINT_CRYSTAL, "vein2": TINT_VEIN2, "core": TINT_CORE})
AD_COLOURS = [
    ("black", "#07080f"), ("night", "#141a35"), ("coal", "#2b2f3c"), ("grey", "#5d6577"), ("silver", "#a3adbd"), ("white", "#f4f7fb"),
    ("cream", "#ecdcb4"), ("sand", "#b99a68"), ("brown", "#6e4a30"), ("bark", "#38241c"), ("maroon", "#4d1020"), ("red", "#d8232f"),
    ("coral", "#ff6b57"), ("rust", "#a8481f"), ("orange", "#ff8a1f"), ("yellow", "#ffd23c"), ("olive", "#5f6b2c"), ("green", "#2f9a4a"),
    ("lime", "#a6ea4e"), ("pine", "#103d33"), ("teal", "#14808a"), ("cyan", "#3fe6f5"), ("ice", "#b5f0ff"), ("blue", "#2360d8"),
    ("navy", "#0f2b63"), ("sky", "#5aa6ff"), ("violet", "#7a3bea"), ("plum", "#35145e"), ("pink", "#ff4fae"), ("lilac", "#c9a0ff"),
    ("skin", "#d99a72"), ("void", "#0d0e16"),        # void: where art/adverts.gd puts the picture
]


def _ad_book(pre, emit):
    return [(pre + n, c, emit, 0) for n, c in AD_COLOURS]


def _calm(h, keep=0.70, dim=0.92):
    """A colour with some of its strength taken out."""
    c = [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    g = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
    return "#%02x%02x%02x" % tuple(int(round((g + (q - g) * keep) * dim)) for q in c)


# Books: colours that belong to one kit alone. A model that says
# `m.book = "kraken"` reads rows BOOK0 .. BOOK0 + 31 from its book instead of
# from MATERIALS; everything below BOOK0, the liquids and the tints stay
# common to all. So a new kit takes a new book and the shared palette never
# fills up. Books are numbered by their order here: append new ones at the
# end, and within a book too. The number travels in the alpha of a model's
# first texel, always an empty corner (voxel.gdshader reads it there).
BOOK0 = 192
BOOK_N = 32
BOOKS = {
    # the Ice kraken (giant_kraken.py): near-black hide with a cold sheen,
    # pale ice-bone, one glow; and the ice of its lake
    "kraken": [
        ("kr_hide", "#1c2338", 0, 0.12),
        ("kr_hide2", "#131829", 0, 0.12),
        ("kr_rim", "#0b0e19", 0, 0),
        ("kr_line", "#35425f", 0, 0.15),       # the long pale streaks in its hide
        ("kr_belly", "#77829c", 0, 0),         # the soft side of an arm
        ("kr_belly2", "#566080", 0, 0),
        ("kr_cup", "#aab6c8", 0, 0),           # suckers
        ("kr_bone", "#c9d3d8", 0.10, 0),
        ("kr_bone2", "#8b9aa8", 0.05, 0),
        ("kr_raw", "#4c1f3a", 0.05, 0),        # inside of it
        ("kr_raw2", "#2d1126", 0, 0),
        ("kr_glow", "#54f0ff", 1.0, 0),        # its light: eyes, spots, blood
        ("kr_glow2", "#1d8fa8", 0.65, 0),
        ("kr_pupil", "#04070d", 0, 0.2),
        ("kr_beak", "#2b2a30", 0, 0.35),
        ("ice_top", "#dbe8f0", 0, 0),          # snow-dusted
        ("ice_white", "#b7d0e0", 0, 0.05),
        ("ice_blue", "#7fabc8", 0, 0.12),
        ("ice_deep", "#477a9f", 0, 0.18),
        ("ice_dark", "#24506f", 0, 0.2),
        ("ice_spray", "#d6eef8", 0.25, 0),
        ("ice_water", "#0d2838", 0, 0),
        ("kr_suit", "#14285a", 0, 0.12),       # the armour cut from it: the same hide, bluer
        ("kr_suit2", "#0c1838", 0, 0.12),
        ("kr_suit3", "#2f4a80", 0, 0.15),
    ],
    # food (food.py, food_regions.py): warm and a little lit from inside, so a
    # dish looks fresh on a dim counter
    "food": [
        ("f_rice", "#f6efdf", 0.17, 0),
        ("f_cream", "#fbe6bd", 0.19, 0),
        ("f_cream2", "#e6c48e", 0.17, 0),
        ("f_crust", "#dc8f3c", 0.19, 0),       # golden baked
        ("f_crust2", "#b8642a", 0.17, 0),
        ("f_toast", "#7d3f1c", 0.13, 0),
        ("f_crumb", "#f2cf8c", 0.19, 0),       # inside of bread and cake
        ("f_butter", "#ffd75a", 0.23, 0),
        ("f_yolk", "#ffb52a", 0.25, 0),
        ("f_honey", "#f59a1e", 0.29, 0),
        ("f_choc", "#5a2c18", 0.13, 0),
        ("f_choc2", "#3b1a10", 0.11, 0),
        ("f_meat", "#c2603c", 0.17, 0),
        ("f_roast", "#8c3f22", 0.15, 0),
        ("f_rare", "#d8474a", 0.19, 0),        # pink in the middle
        ("f_fat", "#f7cdb0", 0.17, 0),
        ("f_char", "#3a2018", 0.09, 0),        # grill marks
        ("f_sauce", "#a3261a", 0.19, 0),
        ("f_chili", "#e8321f", 0.23, 0),
        ("f_tomato", "#e04a32", 0.21, 0),
        ("f_carrot", "#f7832a", 0.21, 0),
        ("f_noodle", "#f6c35a", 0.20, 0),
        ("f_broth", "#d98a2e", 0.19, 0),
        ("f_herb", "#6fbf3c", 0.19, 0),
        ("f_herb2", "#3f8f33", 0.15, 0),
        ("f_prawn", "#ff8a5c", 0.21, 0),
        ("f_prawn2", "#ffd9c4", 0.19, 0),
        ("f_berry", "#b0265e", 0.21, 0),
        ("f_berry2", "#6b1a58", 0.17, 0),
        ("f_mint", "#8fe6b8", 0.21, 0),
        ("f_ube", "#a974dc", 0.21, 0),
        ("f_gloss", "#fff6e0", 0.42, 0),       # a wet highlight
    ],
    # the Great worm (giant_worm.py): dark shell with the desert ground into
    # it, old bone that pales to its points, soft skin, and fire inside
    "worm": [
        ("wm_hide", "#4e3227", 0, 0.08),
        ("wm_hide2", "#39241d", 0, 0.08),
        ("wm_rim", "#1f1412", 0, 0),
        ("wm_sheen", "#74492f", 0, 0.12),      # where a plate is worn bright
        ("wm_crust", "#a06b3d", 0, 0),         # sand packed in the grooves
        ("wm_skin", "#c08c69", 0.06, 0),       # soft and pale: where it can be hurt
        ("wm_skin2", "#8f5c45", 0.04, 0),
        ("wm_gum", "#74201d", 0.06, 0),
        ("wm_gum2", "#421015", 0, 0),
        ("wm_bone", "#e2d6b8", 0.12, 0),
        ("wm_bone2", "#b39d75", 0.05, 0),
        ("wm_bone3", "#725840", 0, 0),
        ("wm_glow", "#ffb545", 1.0, 0),
        ("wm_hot", "#ff6d1c", 0.85, 0),
        ("wm_dim", "#a5300e", 0.5, 0),
        ("wm_web", "#8e3524", 0.09, 0),        # the skin of its crown
        ("wm_web2", "#5f2019", 0.04, 0),
        ("wm_iron", "#6b7078", 0, 0.7),        # what hunters left in it
        ("wm_rust", "#7d4427", 0, 0.3),
    ],
    # the Tinman and his smelter (boss_tinman.py): plate dulled by smoke, warm
    # where the shared irons are blue, so his fire is what shines
    "tinman": [
        ("tn_iron", "#5d564e", 0, 0.25),
        ("tn_iron2", "#403a35", 0, 0.25),
        ("tn_edge", "#978a78", 0, 0.45),       # rubbed bright
        ("tn_rust", "#70432c", 0, 0),
        ("tn_rust2", "#532f21", 0, 0),
        ("tn_yel", "#d99a1c", 0, 0.1),
        ("tn_yel2", "#a87217", 0, 0.1),
        ("tn_black", "#211d1b", 0, 0.1),
        ("tn_cop", "#a3603c", 0, 0.4),
        ("tn_cop2", "#7c452d", 0, 0.3),
        ("tn_brass", "#c39a4c", 0, 0.5),
        ("tn_red", "#a32d22", 0, 0.1),
        ("tn_pipe", "#2f2b2a", 0, 0.3),
    ],
    # three bosses you have to learn (boss_ivy.py, boss_dax.py, boss_keeper.py)
    # and what stands in their arenas: dark cloth and plate, one light each
    "bosses": [
        ("iv_lac", "#232a47", 0, 0.35),        # Ivy: lacquered plate
        ("iv_lac2", "#13172a", 0, 0.30),
        ("iv_gold", "#c0923f", 0, 0.55),
        ("iv_red", "#b0262a", 0.10, 0.10),     # her mask
        ("iv_red2", "#6e1519", 0.04, 0.05),
        ("iv_hair", "#ddd8cb", 0.04, 0),
        ("iv_hair2", "#a39b8d", 0, 0),
        ("iv_blood", "#ff2f45", 1.0, 0),
        ("iv_cloth", "#2b2338", 0, 0),
        ("iv_steel", "#939ba8", 0, 0.55),
        ("dx_white", "#b4bfcc", 0, 0.18),      # Dax
        ("dx_grey", "#828e9d", 0, 0.30),
        ("dx_dark", "#262e3a", 0, 0.25),
        ("dx_black", "#12161e", 0, 0.30),
        ("dx_cyan", "#4fe6ff", 1.0, 0),
        ("dx_cyan2", "#1c7f9e", 0.5, 0),
        ("gk_cloth", "#1a1920", 0, 0),         # the Gravekeeper
        ("gk_cloth2", "#2a2833", 0, 0),
        ("gk_bone", "#d9d0b9", 0.04, 0),
        ("gk_bone2", "#988d76", 0, 0),
        ("gk_iron", "#474952", 0, 0.35),
        ("gk_iron2", "#2b2c33", 0, 0.30),
        ("gk_wood", "#49321f", 0, 0),
        ("gk_wood2", "#2f2015", 0, 0),
        ("gk_soul", "#8dffd0", 1.0, 0),
        ("gk_soul2", "#2d9a78", 0.6, 0),
        ("gv_stone", "#74727a", 0, 0),         # graves
        ("gv_stone2", "#504e57", 0, 0),
        ("gv_earth", "#4a3529", 0, 0),
        ("gv_earth2", "#30221b", 0, 0),
        ("gv_moss", "#4d5a34", 0, 0),
    ],
    # the second four bosses to learn (boss_vale.py, boss_green.py,
    # boss_marshal.py, boss_king.py)
    "bosses2": [
        ("vl_coat", "#3a3152", 0, 0.05),       # Orrin Vale: silk and money
        ("vl_coat2", "#201a33", 0, 0),
        ("vl_vest", "#6d2f63", 0, 0.10),
        ("vl_shirt", "#cfc6b4", 0.03, 0),
        ("vl_gold", "#d9a43c", 0.04, 0.55),
        ("vl_violet", "#b57bff", 1.0, 0),
        ("vl_violet2", "#5a2f9c", 0.5, 0),
        ("vl_note", "#7f9c78", 0, 0),
        ("gw_shell", "#4a9a3c", 0, 0.22),      # Greenwing
        ("gw_shell2", "#235230", 0, 0.18),
        ("gw_acid", "#b8ff45", 0.9, 0),
        ("gw_eye", "#ff4fae", 1.0, 0),
        ("gw_wing", "#86e8d2", 0.45, 0),
        ("gw_bone", "#d3d6a2", 0.03, 0.10),
        ("gw_dark", "#18221c", 0, 0.10),
        ("gw_amber", "#ffb53a", 1.0, 0),
        ("gm_steel", "#5e6c88", 0, 0.15),      # the Glass Marshal
        ("gm_steel2", "#38445e", 0, 0.12),
        ("gm_dark", "#182033", 0, 0.10),
        ("gm_glass", "#6cc4ee", 0.22, 0.05),
        ("gm_glass2", "#2f86bd", 0.25, 0.05),
        ("gm_lit", "#dcfbff", 1.0, 0),
        ("gm_cloth", "#26365a", 0, 0),
        ("gm_badge", "#e0b852", 0.06, 0.55),
        ("ck_iron", "#38353c", 0, 0.12),       # the Crownless King
        ("ck_iron2", "#1f1d24", 0, 0.08),
        ("ck_edge", "#6c646b", 0, 0.22),
        ("ck_ember", "#ff7d2a", 1.0, 0),
        ("ck_ember2", "#a83a14", 0.55, 0),
        ("ck_horn", "#5c473c", 0, 0),
        ("ck_cape", "#5a131a", 0, 0),
        ("ck_void", "#9558ff", 1.0, 0),
    ],
    # a Vharr nest from inside (vharr_nest.py): wet red flesh with black shell
    # growing over it in rows, and one light to each kind of chamber
    "nest": [
        ("vn_flesh", "#5c2430", 0, 0.10),
        ("vn_flesh2", "#451a26", 0, 0.08),
        ("vn_flesh3", "#79323d", 0, 0.14),     # where it is stretched
        ("vn_ridge", "#99474c", 0, 0.18),
        ("vn_deep", "#26101a", 0, 0),
        ("vn_shell", "#1c1a26", 0, 0.30),
        ("vn_shell2", "#2b2838", 0, 0.32),
        ("vn_edge", "#4b455e", 0, 0.38),       # a scale's worn rim
        ("vn_rim", "#7c2836", 0.06, 0.1),      # the red between scales
        ("vn_vein", "#ff4433", 0.9, 0),
        ("vn_vein2", "#a3252b", 0.35, 0),
        ("vn_tendon", "#c99a8c", 0.02, 0.1),
        ("vn_tendon2", "#94655f", 0, 0.05),
        ("vn_bone", "#cdc1a6", 0.02, 0),
        ("vn_bone2", "#8f8069", 0, 0),
        ("vn_egg", "#d6a274", 0.22, 0.2),      # a shell you can nearly see through
        ("vn_egg2", "#a86d4b", 0.12, 0.15),
        ("vn_yolk", "#ffb25a", 0.9, 0),
        ("vn_young", "#4a2320", 0.05, 0),      # what lies curled in it
        ("vn_resin", "#c47a22", 0.22, 0.35),
        ("vn_resin2", "#7f4714", 0.08, 0.3),
        ("vn_resin3", "#f0b04a", 0.5, 0.3),
        ("vn_slime", "#8a6124", 0.10, 0.4),
        ("vn_acid", "#ffc53d", 0.9, 0.2),
        ("vn_heart", "#a8222f", 0.16, 0.22),
        ("vn_heart2", "#6d1624", 0.06, 0.15),
        ("vn_heart3", "#e0453f", 0.45, 0.2),
        ("vn_vat", "#7a5bc4", 0.35, 0.3),
        ("vn_vat2", "#b99cff", 0.8, 0.3),
        ("vn_char", "#1a1514", 0, 0),
        ("vn_ember", "#ff7a2a", 0.8, 0),
    ],
    # the last four bosses to learn (boss_malo.py, boss_vesna.py,
    # boss_thorn.py, boss_warden.py)
    "bosses3": [
        ("rm_rust", "#a34f27", 0, 0.04),       # Malo: the clans' coat
        ("rm_rust2", "#5d2c1a", 0, 0),
        ("rm_white", "#c9ced4", 0.02, 0.05),   # ... and the Concord's
        ("rm_blue", "#2f63b4", 0.04, 0.05),
        ("rm_plate", "#b08440", 0, 0.24),      # bull plate under both
        ("rm_plate2", "#64472a", 0, 0.16),
        ("rm_horn", "#e2d8c0", 0.03, 0),
        ("rm_eye", "#ffb02e", 1.0, 0),
        ("rm_saw", "#a9b3bb", 0.03, 0.40),
        ("vk_navy", "#33427c", 0, 0.08),       # Vesna Kroll
        ("vk_navy2", "#1a2145", 0, 0.05),
        ("vk_gold", "#dba83c", 0.04, 0.35),
        ("vk_visor", "#6ff0ff", 1.0, 0),
        ("vk_steel", "#7b879f", 0, 0.18),
        ("vk_wing", "#ffcf5c", 0.55, 0),
        ("vk_hot", "#fff0b0", 1.0, 0),
        ("vk_conc", "#83878d", 0, 0),
        ("tt_hide", "#96283a", 0, 0.05),       # Thornmother
        ("tt_hide2", "#551826", 0, 0),
        ("tt_bone", "#e8dfcb", 0.03, 0),
        ("tt_thorn", "#5a4636", 0, 0),
        ("tt_leaf", "#56733a", 0, 0),
        ("tt_acid", "#76e82a", 0.75, 0),
        ("tt_eye", "#ffdf4a", 1.0, 0),
        ("hw_shell", "#241d26", 0, 0.08),      # the Brood Warden
        ("hw_shell2", "#40333f", 0, 0.08),
        ("hw_flesh", "#a3262f", 0.03, 0),
        ("hw_rim", "#ff4a3c", 0.5, 0),
        ("hw_bone", "#ddd0b4", 0.03, 0),
        ("hw_egg", "#dca38c", 0.18, 0),
        ("hw_glow", "#b472ff", 1.0, 0),
        ("hw_gum", "#74418f", 0.05, 0),
    ],
    # the Concord war's last chapter: Admiral Holt and her vault (boss_holt.py),
    # and the Patient Light (patient_light.py)
    "holt": [
        ("ho_plate", "#c9d2dd", 0, 0.12),      # command armour, white enamel
        ("ho_plate2", "#8f9bab", 0, 0.15),
        ("ho_navy", "#24386a", 0, 0.05),
        ("ho_navy2", "#172344", 0, 0.05),
        ("ho_gold", "#d8a83c", 0.05, 0.25),
        ("ho_gold2", "#97701f", 0, 0.2),
        ("ho_dark", "#1b2029", 0, 0.1),
        ("ho_steel", "#7c8794", 0, 0.3),
        ("ho_steel2", "#4c5561", 0, 0.25),
        ("ho_blade", "#e3edf5", 0.12, 0.35),
        ("ho_lit", "#6fd0ff", 1.3, 0),         # the ship's own lights
        ("ho_skin", "#cf9f80", 0, 0),
        ("ho_skin2", "#ad7c60", 0, 0),
        ("ho_eye", "#2f5488", 0.1, 0),
        ("ho_hair", "#9aa1a9", 0, 0.05),
        ("ho_hair2", "#6d747d", 0, 0.05),
        ("ho_red", "#b5303a", 0, 0),
        ("ho_haz", "#dcb02e", 0, 0),           # stripes on a blast door
        ("ho_door", "#66717d", 0, 0.2),
        ("ho_door2", "#414a55", 0, 0.2),
        ("ho_stone", "#cbbf9f", 0, 0),         # the elder kind's: warm, worn smooth
        ("ho_stone2", "#998d70", 0, 0),
        ("ho_stone3", "#675d49", 0, 0),
        ("ho_rune", "#ffc560", 0.9, 0),
        ("ho_light", "#fff0c4", 3.0, 0),       # the Light
        ("ho_light2", "#ffce6e", 1.8, 0),
        ("ho_glass", "#9fc8d6", 0.15, 0.1),
        ("ho_warn", "#ff5a3c", 1.2, 0),
    ],
    # the Storm ray (giant_ray.py): deep blue hide, one light. The first six
    # are its three veins, a core and a halo each: the game turns every one up,
    # down or off by itself, a wing at a time (voxel.gdshader, skins)
    "ray": [
        ("ry_vein1", "#b4f2ff", 1.0, 0),
        ("ry_halo1", "#2aa9e0", 0.62, 0),
        ("ry_vein2", "#b4f2ff", 1.0, 0),
        ("ry_halo2", "#2aa9e0", 0.62, 0),
        ("ry_vein3", "#b4f2ff", 1.0, 0),
        ("ry_halo3", "#2aa9e0", 0.62, 0),
        ("ry_hide", "#2b3959", 0, 0.12),
        ("ry_hide2", "#1e2841", 0, 0.12),
        ("ry_hide3", "#121829", 0, 0.10),
        ("ry_rim", "#080b14", 0, 0),
        ("ry_line", "#4d6186", 0, 0.15),
        ("ry_edge", "#8494b0", 0.04, 0.2),     # the long bright edges
        ("ry_belly", "#93a1ba", 0.03, 0),
        ("ry_belly2", "#66758f", 0.02, 0),
        ("ry_glow", "#d8fbff", 1.0, 0),        # its light everywhere else
        ("ry_glow2", "#36bdea", 0.7, 0),
        ("ry_glow3", "#1b6fa6", 0.35, 0),
        ("ry_bone", "#e8e0cc", 0.08, 0),
        ("ry_bone2", "#a8a18f", 0.03, 0),
        ("ry_raw", "#3b2a5c", 0.04, 0),
        ("ry_raw2", "#241a3d", 0, 0),
        ("ry_rock", "#55505a", 0, 0),          # its country: iron rock and storm glass
        ("ry_rock2", "#403c47", 0, 0),
        ("ry_rock3", "#2c2932", 0, 0.05),
        ("ry_rock4", "#746d75", 0, 0),
        ("ry_glass", "#4d6f86", 0.05, 0.35),
        ("ry_glass2", "#2f4558", 0, 0.35),
        ("ry_char", "#17151a", 0, 0),
        ("ry_copper", "#b8703c", 0.02, 0.5),
        ("ry_copper2", "#7d4a2a", 0, 0.4),
        ("ry_blue", "#1e3364", 0, 0.12),       # the armour cut from it (giant_suits.py): the same hide, bluer
        ("ry_blue2", "#142247", 0, 0.12),
    ],
    # Adverts, posters and news screens (adverts.py). One set of colours twice,
    # in the same order: lit from behind, and printed on paper or sprayed on
    # a wall. art/adverts.gd paints with their numbers.
    "ads": _ad_book("ad_", 0.62),
    "prints": _ad_book("pr_", 0.0),
    # the Volcano crab (giant_crab.py): basalt over dark hide, bone at its
    # points, and lava for its light
    "crab": [
        ("cr_rock", "#4a4243", 0, 0),
        ("cr_rock2", "#363032", 0, 0),
        ("cr_rock3", "#61575a", 0, 0),
        ("cr_rock4", "#82756f", 0, 0),
        ("cr_rim", "#1f1a1b", 0, 0),
        ("cr_hide", "#6e2c22", 0, 0),
        ("cr_hide2", "#4c1e1a", 0, 0),
        ("cr_hide3", "#8d3f2a", 0, 0),
        ("cr_hide4", "#b0603c", 0, 0),
        ("cr_bone", "#e2d2b4", 0.06, 0),
        ("cr_bone2", "#b09a7e", 0.02, 0),
        ("cr_bone3", "#7b6656", 0, 0),
        ("cr_glow", "#ffdf70", 1.1, 0),        # its light: throat, joints, core
        ("cr_glow2", "#ff9422", 0.9, 0),
        ("cr_glow3", "#dc4a10", 0.6, 0),
        ("cr_glow4", "#7c200c", 0.22, 0),
        ("cr_pupil", "#140805", 0, 0.2),
        ("cr_gum", "#a83c1c", 0.2, 0),
        ("cr_gum2", "#5c1a10", 0.05, 0),
        ("cr_ash", "#5c5452", 0, 0),           # its country: ash, slag, black glass, sulphur
        ("cr_ash2", "#494341", 0, 0),
        ("cr_ash3", "#746a66", 0, 0),
        ("cr_glass", "#2a2733", 0, 0.45),
        ("cr_glass2", "#4a4658", 0.03, 0.45),
        ("cr_sulph", "#c8ab48", 0.03, 0),
        ("cr_sulph2", "#8d7a3c", 0, 0),
        ("cr_char", "#120f0f", 0, 0),
        ("cr_iron", "#6b6f78", 0, 0.5),
        ("cr_iron2", "#454952", 0, 0.5),
    ],
    # the Moon worm (giant_moonworm.py): hide like a night sky, old bone and
    # one light, and the crystal it eats
    "moonworm": [
        ("mo_hide", "#2f2c3b", 0, 0.10),
        ("mo_hide2", "#23212d", 0, 0.10),
        ("mo_hide3", "#403c50", 0, 0.12),
        ("mo_edge", "#6f6985", 0, 0.05),       # where a plate is worn
        ("mo_rim", "#15131c", 0, 0),
        ("mo_dust", "#8b8a96", 0, 0),          # moon dust in its folds
        ("mo_bone", "#dcd4c6", 0.06, 0),
        ("mo_bone2", "#b2a798", 0.03, 0),
        ("mo_bone3", "#7d7268", 0, 0),
        ("mo_skin", "#5d2549", 0.05, 0),
        ("mo_skin2", "#421a37", 0.03, 0),
        ("mo_maw", "#2b0c1f", 0, 0),
        ("mo_glow", "#f03f96", 1.0, 0),
        ("mo_hot", "#ffb0da", 1.5, 0),
        ("mo_dim", "#9c2264", 0.55, 0),
        ("mo_dead", "#3a2433", 0, 0),          # a band that has gone out
        ("mo_dead2", "#251822", 0, 0),
        ("cx_a", "#4fb4e6", 0.35, 0.2),
        ("cx_b", "#256fb4", 0.18, 0.2),
        ("cx_c", "#8adcff", 0.55, 0.2),
        ("cx_d", "#d8f8ff", 1.3, 0),
        ("cx_e", "#173a63", 0.05, 0.2),        # sucked dry
        ("cx_f", "#2a4a6e", 0.05, 0.2),
        ("mr_a", "#4a4c58", 0, 0),             # its rock
        ("mr_b", "#3f414c", 0, 0),
        ("mr_c", "#565866", 0, 0),
        ("mr_d", "#8d8f98", 0, 0),
        ("mr_e", "#a3a5ad", 0, 0),
        ("mr_f", "#24252e", 0, 0),
    ],
    # the Stiltwalker (giant_stilt.py): old bark, bone where it bends, moss on
    # its back, and amber for its light. Its own greens in every country
    "stilt": [
        ("sw_bark", "#5f452f", 0, 0),
        ("sw_bark2", "#493324", 0, 0),
        ("sw_bark3", "#76583b", 0, 0),
        ("sw_rim", "#2a1c13", 0, 0),
        ("sw_ridge", "#967350", 0, 0),
        ("sw_bone", "#cfc49c", 0.05, 0),
        ("sw_bone2", "#a69871", 0.02, 0),
        ("sw_bone3", "#75684a", 0, 0),
        ("sw_moss", "#3f7a33", 0, 0),
        ("sw_moss2", "#2b5b2b", 0, 0),
        ("sw_moss3", "#6ba23e", 0, 0),
        ("sw_leaf", "#357f36", 0, 0),
        ("sw_leaf2", "#225f30", 0, 0),
        ("sw_leaf3", "#5fab3c", 0, 0),
        ("sw_leaf4", "#174525", 0, 0),
        ("sw_glow", "#ffe27a", 1.0, 0),        # its light: eyes, joints, blood
        ("sw_glow2", "#f0a21e", 0.75, 0),
        ("sw_glow3", "#9a5a14", 0.35, 0),
        ("sw_pupil", "#170d06", 0, 0.2),
        ("sw_gum", "#96303a", 0.05, 0),
        ("sw_gum2", "#541a24", 0, 0),
        ("sw_wood", "#d0a766", 0.03, 0),       # inside: fresh split timber
        ("sw_wood2", "#9a7241", 0, 0),
        ("sw_soil", "#4a3524", 0, 0),
        ("sw_soil2", "#33241a", 0, 0),
        ("sw_fungus", "#d99a56", 0.05, 0),
        ("sw_rope", "#b59a66", 0, 0),
        ("sw_deep", "#120c08", 0, 0),
        ("sw_bloom", "#f06aa0", 0.06, 0),
        ("sw_bloom2", "#ffb3cf", 0.06, 0),
    ],
    # city houses (city_houses.py): cool glazed brick, tile, cast panels and
    # dark metal of the neon capitals; soft lights that keep their colour
    "h_neon": [
        ("hn_plum", "#5b3d63", 0, 0),
        ("hn_plum2", "#472e50", 0, 0),
        ("hn_plum3", "#76557c", 0, 0),
        ("hn_slate", "#46587a", 0, 0),
        ("hn_slate2", "#354461", 0, 0),
        ("hn_slate3", "#6379a0", 0, 0),
        ("hn_sea", "#2b7b86", 0, 0.1),
        ("hn_sea2", "#1f5c68", 0, 0.1),
        ("hn_sea3", "#58aeb0", 0, 0.1),
        ("hn_ink", "#22253a", 0, 0.1),
        ("hn_ink2", "#171927", 0, 0.1),
        ("hn_conc", "#8b8c9c", 0, 0),
        ("hn_conc2", "#6e7084", 0, 0),
        ("hn_conc3", "#545769", 0, 0),
        ("hn_milk", "#cbc3cf", 0, 0.1),
        ("hn_milk2", "#a59db0", 0, 0.1),
        ("hn_rose", "#a4406f", 0, 0.1),
        ("hn_rose2", "#7a2c55", 0, 0.1),
        ("hn_patina", "#54a08a", 0, 0.1),
        ("hn_patina2", "#3c7b6c", 0, 0.1),
        ("hn_roof", "#7e3a58", 0, 0),
        ("hn_roof2", "#612a47", 0, 0),
        ("hn_blue", "#34639f", 0, 0.1),
        ("hn_blue2", "#264a7c", 0, 0.1),
        ("hn_grout", "#2a2838", 0, 0),
        ("hn_warm", "#e09a45", 0.55, 0),
        ("hn_warm2", "#8d5528", 0.35, 0),
        ("hn_pink", "#e8589c", 0.6, 0),
        ("hn_cyan", "#3fc3dc", 0.6, 0),
        ("hn_lilac", "#9068e8", 0.6, 0),
        ("hn_felt", "#4b4e60", 0, 0),
        ("hn_felt2", "#5e6276", 0, 0),
    ],
    # the Thessil (thessil_people.py): leaf greens, the pink at the tips of
    # their fronds, grown cloth, bark and copper
    "thessil": [
        ("th_deep", "#3c8f57", 0, 0.05),
        ("th_deep2", "#2a6b42", 0, 0.05),
        ("th_dark", "#23573a", 0, 0.05),
        ("th_dark2", "#163c29", 0, 0.05),
        ("th_lime", "#8dbb4a", 0, 0.05),
        ("th_lime2", "#678f36", 0, 0.05),
        ("th_sage", "#a9c08a", 0, 0.05),
        ("th_sage2", "#7f9a66", 0, 0.05),
        ("th_teal", "#3f9189", 0, 0.05),
        ("th_teal2", "#2a6a68", 0, 0.05),
        ("th_cream", "#e4dcb6", 0.03, 0),      # throats and jaws
        ("th_cream2", "#bfb58c", 0, 0),
        ("th_petal", "#e8799a", 0.12, 0),
        ("th_petal2", "#b04a70", 0.05, 0),
        ("th_bloom", "#ff8fb0", 0.9, 0),       # what glows in the things they grow
        ("th_eye", "#e2a83a", 0.25, 0.1),
        ("th_eye2", "#8a5a1c", 0.1, 0.1),
        ("th_oat", "#d6c39a", 0, 0),
        ("th_oat2", "#a99470", 0, 0),
        ("th_terra", "#a9603a", 0, 0),
        ("th_terra2", "#7c442a", 0, 0),
        ("th_bark", "#6b4c36", 0, 0),
        ("th_bark2", "#493323", 0, 0),
        ("th_copper", "#c67c48", 0, 0.45),
        ("th_copper2", "#8d5432", 0, 0.45),
    ],
    # The same inks for graffiti (art/wall_paint.gd): matt, a touch bright.
    "spray": _ad_book("sp_", 0.32),
    "leviathan": [
        ("le_hide", "#17323d", 0, 0.12),
        ("le_hide2", "#10252f", 0, 0.12),
        ("le_hide3", "#21444f", 0, 0.14),
        ("le_edge", "#5b98a3", 0, 0.05),       # where a scale laps the next
        ("le_belly", "#6f8f90", 0, 0),
        ("le_belly2", "#516f73", 0, 0),
        ("le_gold", "#ffa726", 0.85, 0),
        ("le_hot", "#ffe59a", 1.15, 0),
        ("le_dim", "#b56a18", 0.5, 0),
        ("le_dead", "#33302c", 0, 0),          # a lamp that has gone out
        ("le_dead2", "#211f1e", 0, 0),
        ("le_veil0", "#1a3f4a", 0, 0),
        ("le_veil1", "#1f5760", 0, 0),
        ("le_veil2", "#28716f", 0, 0),
        ("le_veil3", "#3f8a7b", 0.03, 0),
        ("le_veil4", "#84905a", 0.06, 0),
        ("le_veil5", "#c9983f", 0.14, 0),
        ("le_veil6", "#f0b244", 0.35, 0),
        ("le_bone", "#e2d8be", 0.05, 0),
        ("le_bone2", "#bcaf90", 0.02, 0),
        ("le_bone3", "#81765f", 0, 0),
        ("le_dark", "#0a1419", 0, 0),
        ("le_gum", "#7a2436", 0.06, 0),
        ("le_gum2", "#571a2b", 0.03, 0),
        ("le_gum3", "#a23c49", 0.08, 0),
        ("le_heart", "#ff8a2a", 0.85, 0),
        ("le_heart2", "#d24f1a", 0.55, 0),
        ("le_heart3", "#ffc860", 1.1, 0),
        ("le_heart4", "#7d2a18", 0.2, 0),
        ("le_cloud", "#34335f", 0.05, 0),
        ("le_cloud2", "#20234a", 0.03, 0),
        ("le_cloud3", "#5d5490", 0.06, 0),
    ],
    # the Ring eel and the ice it lives in
    "ringeel": [
        ("re_hide", "#1f2733", 0, 0.12),
        ("re_hide2", "#171c28", 0, 0.12),
        ("re_hide3", "#2b3542", 0, 0.14),
        ("re_edge", "#566880", 0, 0.05),       # the pale line where one band of muscle laps the next
        ("re_groove", "#0d1018", 0, 0),
        ("re_belly", "#4a3a40", 0, 0),
        ("re_belly2", "#382c34", 0, 0),
        ("re_bone", "#e4dfd2", 0.05, 0),
        ("re_bone2", "#b9b0a2", 0.02, 0),
        ("re_bone3", "#857c72", 0, 0),
        ("re_dim", "#8e1a10", 0.45, 0),
        ("re_glow", "#ff4122", 0.9, 0),
        ("re_hot", "#ffc49a", 1.2, 0),
        ("re_maw", "#3a0d10", 0.02, 0),
        ("re_maw2", "#5c1718", 0.05, 0),
        ("re_ash", "#2f2b2c", 0, 0),           # a vent that has burnt out
        ("re_ash2", "#1b191b", 0, 0),
        ("re_ice", "#7ba6c6", 0, 0.05),
        ("re_ice2", "#5f8bb0", 0, 0.05),
        ("re_ice3", "#9cc4dc", 0, 0.05),
        ("re_ice4", "#c8e2f0", 0.03, 0),
        ("re_ice5", "#446f94", 0, 0.05),
        ("re_fin1", "#2a1c26", 0, 0),
        ("re_fin2", "#4c1a1c", 0.08, 0),
        ("re_fin3", "#8e2214", 0.28, 0),
        ("re_fin4", "#d8361a", 0.6, 0),
        ("re_fin5", "#ff5a2c", 0.9, 0),
        ("re_cfin1", "#1f2f40", 0, 0),
        ("re_cfin2", "#2f4e68", 0, 0),
        ("re_cfin3", "#5685a6", 0, 0),
        ("re_cfin4", "#9ccbe2", 0.04, 0),
    ],
    # houses of the capitals, a book a look
    "h_rust": [
        ("hr_brick", "#8a4334", 0, 0),
        ("hr_brick2", "#6e3229", 0, 0),
        ("hr_brick3", "#a65a42", 0, 0),
        ("hr_mortar", "#3a2523", 0, 0),
        ("hr_iron", "#4a4c55", 0, 0.25),
        ("hr_iron2", "#363841", 0, 0.25),
        ("hr_iron3", "#686b76", 0, 0.3),
        ("hr_rust", "#9a5228", 0, 0.1),
        ("hr_rust2", "#74391d", 0, 0.1),
        ("hr_rust3", "#c07636", 0, 0.1),
        ("hr_soot", "#25222a", 0, 0.05),
        ("hr_soot2", "#18161c", 0, 0),
        ("hr_stone", "#a08d78", 0, 0),
        ("hr_stone2", "#82715f", 0, 0),
        ("hr_stone3", "#64564a", 0, 0),
        ("hr_copper", "#b56a45", 0, 0.35),
        ("hr_copper2", "#86472f", 0, 0.35),
        ("hr_verdi", "#4f9180", 0, 0.15),
        ("hr_verdi2", "#386b61", 0, 0.15),
        ("hr_cream", "#d8c4a0", 0, 0),
        ("hr_cream2", "#b09b7a", 0, 0),
        ("hr_ochre", "#c4912f", 0, 0.1),
        ("hr_ochre2", "#90671f", 0, 0.1),
        ("hr_slate", "#55606f", 0, 0),
        ("hr_slate2", "#3f4856", 0, 0),
        ("hr_glow", "#ff7a26", 0.8, 0),
        ("hr_hot", "#ffd27a", 0.9, 0),
        ("hr_ember", "#a63c18", 0.4, 0),
        ("hr_lamp", "#f0a850", 0.55, 0),
        ("hr_lamp2", "#8f5a2a", 0.3, 0),
        ("hr_cold", "#66b4c4", 0.45, 0),
        ("hr_bolt", "#8d8f98", 0, 0.4),
    ],
    "h_ice": [
        ("hi_snow", "#ccd7e2", 0.05, 0),
        ("hi_snow2", "#b4c5d6", 0.05, 0),
        ("hi_snow3", "#90a6be", 0.03, 0),
        ("hi_ice", "#8cc8dc", 0.08, 0.3),
        ("hi_ice2", "#5c9dbb", 0.06, 0.3),
        ("hi_ice3", "#386f92", 0.04, 0.3),
        ("hi_ice4", "#b9e6ee", 0.12, 0.3),
        ("hi_white", "#c3c9d1", 0.03, 0.15),
        ("hi_white2", "#a5aebb", 0, 0.15),
        ("hi_steel", "#6f7c8d", 0, 0.3),
        ("hi_steel2", "#4c5767", 0, 0.3),
        ("hi_steel3", "#323b49", 0, 0.2),
        ("hi_dark", "#1f2632", 0, 0),
        ("hi_dark2", "#161b25", 0, 0),
        ("hi_red", "#a53f38", 0, 0),
        ("hi_red2", "#7b2d2c", 0, 0),
        ("hi_blue", "#3f6b94", 0, 0),
        ("hi_blue2", "#2d4d70", 0, 0),
        ("hi_must", "#c4913c", 0, 0),
        ("hi_must2", "#946a2c", 0, 0),
        ("hi_pine", "#8a6242", 0, 0),
        ("hi_pine2", "#694831", 0, 0),
        ("hi_pine3", "#4a3224", 0, 0),
        ("hi_stone", "#76808c", 0, 0),
        ("hi_stone2", "#5a636f", 0, 0),
        ("hi_gold", "#c9a45e", 0, 0.4),
        ("hi_lamp", "#ffbe66", 0.6, 0),
        ("hi_lamp2", "#a8713a", 0.35, 0),
        ("hi_hot", "#ffe2a4", 0.85, 0),
        ("hi_glow", "#ff8d42", 0.7, 0),
        ("hi_cyan", "#5fdcea", 0.6, 0),
        ("hi_moss", "#4f7a4a", 0, 0),
    ],
    "h_sand": [
        ("hs_mud", "#b58150", 0.02, 0),
        ("hs_mud2", "#a87246", 0.03, 0),
        ("hs_mud3", "#c39360", 0.02, 0),
        ("hs_mud4", "#7d5235", 0, 0),
        ("hs_lime", "#c9b48e", 0, 0),
        ("hs_lime2", "#ab9472", 0, 0),
        ("hs_rock", "#b0603e", 0.03, 0),
        ("hs_rock2", "#8f4830", 0.02, 0),
        ("hs_rock3", "#bf7850", 0.02, 0),
        ("hs_sand", "#c39b64", 0.02, 0),
        ("hs_sand2", "#ad8450", 0.02, 0),
        ("hs_wood", "#6e4a30", 0, 0),
        ("hs_wood2", "#4b3223", 0, 0),
        ("hs_dark", "#2a1f1d", 0, 0),
        ("hs_iron", "#6b6a70", 0, 0.3),
        ("hs_iron2", "#45444c", 0, 0.3),
        ("hs_tile", "#2f8f96", 0.04, 0.3),
        ("hs_tile2", "#1f6674", 0.02, 0.3),
        ("hs_tile3", "#5fc0b4", 0.06, 0.3),
        ("hs_blue", "#355a9c", 0.03, 0.2),
        ("hs_red", "#b0402f", 0.02, 0),
        ("hs_red2", "#7e2c27", 0, 0),
        ("hs_saf", "#dd9a30", 0.05, 0),
        ("hs_plum", "#6f3d62", 0.02, 0),
        ("hs_bone", "#c9ba96", 0, 0),
        ("hs_brass", "#c79a48", 0, 0.5),
        ("hs_mirror", "#8fb6d8", 0.15, 0.6),
        ("hs_lamp", "#ffb858", 0.6, 0),
        ("hs_lamp2", "#a8662e", 0.35, 0),
        ("hs_hot", "#ffdf9c", 0.85, 0),
        ("hs_glow", "#ff7c3a", 0.7, 0),
        ("hs_neon", "#46e0cc", 0.7, 0),
    ],
    "h_glass": [
        ("hg_stone", "#8f8aa3", 0, 0),
        ("hg_stone2", "#726d88", 0, 0),
        ("hg_stone3", "#a9a4b8", 0, 0),
        ("hg_slate", "#454158", 0, 0),
        ("hg_slate2", "#322f43", 0, 0),
        ("hg_dark", "#1d1b2a", 0, 0),
        ("hg_white", "#b9b8c9", 0.02, 0.15),
        ("hg_vio", "#8a62c4", 0.14, 0.35),
        ("hg_vio2", "#64429c", 0.1, 0.35),
        ("hg_vio3", "#b795e2", 0.2, 0.35),
        ("hg_rose", "#c4669c", 0.14, 0.35),
        ("hg_rose2", "#8f4275", 0.1, 0.35),
        ("hg_rose3", "#e6a0c6", 0.2, 0.35),
        ("hg_sea", "#4aa8a8", 0.14, 0.35),
        ("hg_sea2", "#2d7580", 0.1, 0.35),
        ("hg_sea3", "#92dccf", 0.2, 0.35),
        ("hg_amb", "#cf9440", 0.14, 0.35),
        ("hg_amb2", "#965f2c", 0.1, 0.35),
        ("hg_amb3", "#edc77c", 0.2, 0.35),
        ("hg_ice", "#7fa3cf", 0.14, 0.35),
        ("hg_ice2", "#54739f", 0.1, 0.35),
        ("hg_ice3", "#b9d2ea", 0.2, 0.35),
        ("hg_brass", "#bd9450", 0, 0.5),
        ("hg_brass2", "#85653a", 0, 0.4),
        ("hg_iron", "#5b5b6a", 0, 0.3),
        ("hg_moss", "#5a8258", 0, 0),
        ("hg_lamp", "#ffc070", 0.6, 0),
        ("hg_lamp2", "#a0683f", 0.35, 0),
        ("hg_hot", "#ffe6b4", 0.85, 0),
        ("hg_glow", "#ff8a4a", 0.7, 0),
        ("hg_pink", "#f58ad2", 0.6, 0),
        ("hg_cyan", "#74e4ea", 0.6, 0),
    ],
    "wonders": [                                # Hearthmoor's rink (wonders.py): ice lit from inside, or their violet turns it to mud;
        ("ri_ice", "#b4dcf2", 0.1, 0),
        ("ri_ice2", "#c6e7f7", 0.11, 0),
        ("ri_ice3", "#9fcfe9", 0.09, 0),
        ("ri_line", "#dff3fd", 0.13, 0),
        ("ri_edge", "#5b93bd", 0.06, 0),
        ("ri_snow", "#c9e2f6", 0.13, 0),
        ("ri_snow2", "#a6cbe8", 0.1, 0),
        ("ri_snow3", "#9dbdd8", 0.05, 0),
        ("ri_stag", "#a9d6ee", 0.05, 0.1),
        ("ri_stag2", "#d6f0fb", 0.08, 0.1),
        ("ri_stag3", "#7fbbe0", 0.05, 0.1),
        ("ri_glow", "#8fe2ff", 0.8, 0),
    ],
    # Forgemistress Kell in her loader suit, her foundry, and the chained ship
    # of the Clan war's last chapter (boss_kell.py, first_hands.py)
    "kell": [
        ("ke_red", "#8c2f26", 0, 0.05),        # clan paint, worn
        ("ke_red2", "#5d1f1c", 0, 0.05),
        ("ke_worn", "#b9765a", 0, 0.12),       # where it has rubbed through
        ("ke_iron", "#45464e", 0, 0.2),
        ("ke_iron2", "#2b2c33", 0, 0.15),
        ("ke_dark", "#18191d", 0, 0.05),
        ("ke_steel", "#9a9ea6", 0, 0.3),
        ("ke_steel2", "#666a73", 0, 0.25),
        ("ke_brass", "#c2923e", 0, 0.25),
        ("ke_brass2", "#81602b", 0, 0.2),
        ("ke_hide", "#7d5a3a", 0, 0),
        ("ke_hide2", "#573d28", 0, 0),
        ("ke_skin", "#c48d68", 0.06, 0),
        ("ke_skin2", "#96664a", 0, 0),
        ("ke_hair", "#1d1a1c", 0, 0),
        ("ke_eye", "#e0a040", 0.3, 0),
        ("ke_lamp", "#ffe4ac", 1.6, 0),
        ("ke_warn", "#ff5a30", 1.2, 0),
        ("ke_melt", "#ffc044", 2.0, 0),        # poured metal, and what it has just touched
        ("ke_melt2", "#ff7420", 1.2, 0),
        ("ke_ember", "#b23a18", 0.5, 0),
        ("ke_crust", "#3d241c", 0.05, 0),
        ("ke_haz", "#d6a42c", 0, 0),
        ("ke_brick", "#70402f", 0, 0),
        ("ke_brick2", "#4c2c23", 0, 0),
        ("ke_sand", "#7d6a4b", 0, 0),          # the casting beds
        ("ke_sand2", "#5f4f38", 0, 0),
        ("ke_tank", "#3b6a70", 0, 0.15),       # quench water, and what it stands in
        ("ke_tank2", "#264a50", 0, 0.15),
        ("ke_water", "#6cc4d8", 0.35, 0),
        ("ke_cream", "#d8ccb0", 0, 0),         # painted letters
    ],
    # Space fish (space_fish.py): the cold waters, ice rings and dead ships
    "fish1": [
        ("f1_silver", "#b9cfdd", 0, 0.35),
        ("f1_silver2", "#7e9db4", 0, 0.3),
        ("f1_blue", "#3f6d92", 0, 0.25),
        ("f1_blue2", "#284a6b", 0, 0.2),
        ("f1_night", "#172c45", 0, 0.15),
        ("f1_belly", "#dfe9ea", 0, 0.1),
        ("f1_frost", "#cfeafa", 0.12, 0.1),
        ("f1_frost2", "#96c6e4", 0.08, 0.1),
        ("f1_glass", "#8fb9c6", 0.1, 0.3),
        ("f1_glass2", "#5f8c9e", 0.06, 0.3),
        ("f1_bone", "#f0f0e2", 0.1, 0),
        ("f1_roe", "#ff8a3c", 0.9, 0),
        ("f1_roe2", "#d9582a", 0.45, 0),
        ("f1_glow", "#9fe9ff", 1.1, 0),
        ("f1_fin", "#6f9dbb", 0.06, 0),
        ("f1_fin2", "#a9d4ea", 0.12, 0),
        ("f1_rust", "#9a5230", 0, 0.15),
        ("f1_rust2", "#6d3621", 0, 0.12),
        ("f1_rust3", "#c47a48", 0, 0.15),
        ("f1_iron", "#585c62", 0, 0.3),
        ("f1_iron2", "#3a3d43", 0, 0.25),
        ("f1_dark", "#1d1c22", 0, 0.1),
        ("f1_dark2", "#121117", 0, 0.08),
        ("f1_mud", "#6b5c48", 0, 0.05),
        ("f1_mud2", "#4a3f36", 0, 0.05),
        ("f1_mud3", "#94805f", 0, 0.05),
        ("f1_copper", "#c9793f", 0, 0.35),
        ("f1_lamp", "#8dffb0", 1.6, 0),
        ("f1_lamp2", "#3f9c62", 0.6, 0),
        ("f1_warm", "#ffcf7a", 1.5, 0),
        ("f1_eye", "#0c0d12", 0, 0.4),
        ("f1_tooth", "#e4dcc4", 0.05, 0),
    ],
    # Space fish: gas giants and hot worlds
    "fish2": [
        ("f2_cream", "#ecdcbc", 0, 0.08),
        ("f2_peach", "#d9a273", 0, 0.08),
        ("f2_clay", "#b06c48", 0, 0.08),
        ("f2_brick", "#7d4234", 0, 0.08),
        ("f2_white", "#f4ede0", 0.04, 0.08),
        ("f2_storm", "#2d3563", 0, 0.2),
        ("f2_storm2", "#1d2346", 0, 0.2),
        ("f2_storm3", "#4a5a98", 0, 0.2),
        ("f2_bolt", "#ffe27a", 1.2, 0),
        ("f2_bolt2", "#c79a3a", 0.4, 0),
        ("f2_sail", "#5a6fd0", 0.1, 0.05),
        ("f2_sail2", "#8fa8f2", 0.16, 0.05),
        ("f2_copper", "#d98a4e", 0, 0.3),
        ("f2_teal", "#2f7f86", 0, 0.1),
        ("f2_teal2", "#58b3ad", 0.08, 0.1),
        ("f2_rose", "#c2607a", 0.05, 0.05),
        ("f2_rose2", "#e79aa0", 0.08, 0.05),
        ("f2_crust", "#3a2a2a", 0, 0.05),
        ("f2_crust2", "#271c1e", 0, 0.05),
        ("f2_crust3", "#56403a", 0, 0.05),
        ("f2_lava", "#ff7a24", 1.1, 0),
        ("f2_lava2", "#ffc558", 1.6, 0),
        ("f2_ember", "#b2391a", 0.5, 0),
        ("f2_fire", "#ff9a3c", 0.5, 0),
        ("f2_fire2", "#e2602a", 0.3, 0),
        ("f2_fire3", "#96301f", 0.15, 0),
        ("f2_gold", "#d9a83e", 0, 0.35),
        ("f2_gold2", "#9c722a", 0, 0.3),
        ("f2_ash", "#837872", 0, 0.05),
        ("f2_ash2", "#5e5552", 0, 0.05),
        ("f2_eye", "#0d0a0c", 0, 0.4),
        ("f2_pale", "#ffd9a8", 0.1, 0),
    ],
    # Space fish: the nebulae
    "fish3": [
        ("f3_pearl", "#f0e6ee", 0.05, 0.15),
        ("f3_pearl2", "#cdbfd6", 0.04, 0.15),
        ("f3_plum", "#6a3a78", 0, 0.15),
        ("f3_plum2", "#45265a", 0, 0.15),
        ("f3_night", "#221538", 0, 0.1),
        ("f3_pink", "#e676b2", 0.14, 0),
        ("f3_pink2", "#b94a96", 0.08, 0),
        ("f3_pink3", "#ffb4d2", 0.24, 0),
        ("f3_violet", "#8a5ae0", 0.16, 0),
        ("f3_violet2", "#5c3aa8", 0.08, 0),
        ("f3_lilac", "#bda2f6", 0.24, 0),
        ("f3_teal", "#38c8c0", 0.3, 0),
        ("f3_teal2", "#1e8088", 0.15, 0),
        ("f3_mint", "#a8ffe8", 1.0, 0),
        ("f3_glow", "#ff9ae0", 1.1, 0),
        ("f3_gold", "#f0c060", 0.1, 0.3),
        ("f3_gold2", "#b88434", 0.05, 0.3),
        ("f3_white", "#fffaf4", 0.2, 0.05),
        ("f3_bell", "#7f9fe8", 0.2, 0),
        ("f3_bell2", "#5672c4", 0.12, 0),
        ("f3_bell3", "#b8d0ff", 0.3, 0),
        ("f3_eye", "#100a18", 0, 0.4),
    ],
    # the stone stingray (giant_ray_stone.py): the first six are its cracks and the twelfth its
    # crust, as in "ray"
    "raystone": [
        ("rs_vein1", "#d6f6ff", 1.0, 0),
        ("rs_halo1", "#3fa8dc", 0.6, 0),
        ("rs_vein2", "#d6f6ff", 1.0, 0),
        ("rs_halo2", "#3fa8dc", 0.6, 0),
        ("rs_vein3", "#d6f6ff", 1.0, 0),
        ("rs_halo3", "#3fa8dc", 0.6, 0),
        ("rs_stone", "#6f716c", 0, 0),
        ("rs_hide", "#585b59", 0, 0),
        ("rs_hide2", "#434749", 0, 0),
        ("rs_pale", "#8d8c82", 0, 0),
        ("rs_dark", "#2b2f33", 0, 0),
        ("rs_crust", "#7b7d76", 0, 0),
        ("rs_belly", "#b7b1a0", 0, 0),
        ("rs_raw", "#6a5560", 0, 0),
        ("rs_raw2", "#4c3d48", 0, 0),
        ("rs_eye", "#e8fbff", 1.2, 0),
        ("rs_eye2", "#49b8e6", 0.7, 0),
        ("rs_bone", "#e6dcc4", 0.03, 0),
        ("rs_bone2", "#a99f8a", 0, 0),
    ],
    # the spotted eagle ray (giant_ray_spotted.py): the first six are its spots and the twelfth
    # the rings round those on its back, as in "ray"
    "rayspotted": [
        ("rp_spot1", "#d6f6ff", 1.0, 0),
        ("rp_halo1", "#3fa8dc", 0.6, 0),
        ("rp_spot2", "#d6f6ff", 1.0, 0),
        ("rp_halo2", "#3fa8dc", 0.6, 0),
        ("rp_spot3", "#d6f6ff", 1.0, 0),
        ("rp_halo3", "#3fa8dc", 0.6, 0),
        ("rp_hide", "#223447", 0, 0.1),
        ("rp_hide2", "#192737", 0, 0.1),
        ("rp_dark", "#101a27", 0, 0.1),
        ("rp_snout", "#35506a", 0, 0.1),
        ("rp_pale2", "#a9bcc6", 0.03, 0),
        ("rp_ring", "#1d2d3f", 0, 0.1),
        ("rp_pale", "#e6ecec", 0.05, 0),
        ("rp_black", "#07090d", 0, 0.3),
        ("rp_eye", "#49b8e6", 0.7, 0),
        ("rp_raw", "#6a4a5a", 0, 0),
        ("rp_star", "#e8fbff", 1.2, 0),
        ("rp_star2", "#5cc8f0", 0.8, 0),
    ],
    # the storm cloud ray (giant_ray_cloud.py): the first six are its lightning and the twelfth
    # its dark heart, as in "ray"
    "raycloud": [
        ("rc_vein1", "#d6f6ff", 1.0, 0),
        ("rc_halo1", "#3fa8dc", 0.6, 0),
        ("rc_vein2", "#d6f6ff", 1.0, 0),
        ("rc_halo2", "#3fa8dc", 0.6, 0),
        ("rc_vein3", "#d6f6ff", 1.0, 0),
        ("rc_halo3", "#3fa8dc", 0.6, 0),
        ("rc_dark", "#2c2a40", 0, 0),
        ("rc_cloud", "#3e3c58", 0, 0),
        ("rc_cloud2", "#56567a", 0, 0),
        ("rc_pale", "#7c80a6", 0.02, 0),
        ("rc_hem", "#a9b2d2", 0.05, 0),
        ("rc_heart", "#1c1a2a", 0, 0),
        ("rc_eye", "#e8fbff", 1.2, 0),
        ("rc_eye2", "#49b8e6", 0.7, 0),
        ("rc_black", "#030306", 0, 0),
    ],
    # the Black hole nautilus
    "nautilus": [
        ("nt_shell", "#d8c8a8", 0.02, 0.05),
        ("nt_shell2", "#bfab88", 0, 0.05),
        ("nt_shell3", "#eadfc6", 0.03, 0.06),
        ("nt_rust", "#7c3323", 0, 0.05),
        ("nt_rust2", "#5b241c", 0, 0.05),
        ("nt_seam", "#4a3b34", 0, 0),
        ("nt_seam2", "#6a574a", 0, 0),
        ("nt_old", "#8b7a66", 0, 0),
        ("nt_dead", "#1a2630", 0, 0.1),
        ("nt_dead2", "#111a22", 0, 0),
        ("nt_dim", "#0f5a76", 0.35, 0),
        ("nt_dim2", "#1787a8", 0.5, 0),
        ("nt_glow", "#16b0d6", 0.9, 0),
        ("nt_hot", "#7cecff", 1.3, 0),
        ("nt_flesh", "#7d3858", 0, 0.1),
        ("nt_flesh2", "#4a1d37", 0, 0.1),
        ("nt_flesh3", "#b8627c", 0, 0.1),
        ("nt_tip", "#f0b3a4", 0.06, 0),
        ("nt_hood", "#6b3a34", 0, 0),
        ("nt_hood2", "#4f2826", 0, 0),
        ("nt_hood3", "#8a5442", 0, 0),
        ("nt_eye", "#070a10", 0, 0.3),
        ("nt_beak", "#1c1518", 0, 0.3),
        ("nt_rock", "#4a4148", 0, 0),
        ("nt_rock2", "#332c33", 0, 0),
        ("nt_crust", "#6a5c66", 0, 0),
        ("nt_crust2", "#4b414e", 0, 0),
        ("nt_band", "#8f6c55", 0, 0),
        ("nt_deep", "#3a1f1c", 0, 0),
        ("nt_lava", "#ff5a16", 0.9, 0),
        ("nt_lava2", "#ffb850", 1.2, 0),
    ],
    # the Sun moth, and the butterflies that look for the same light
    "sunmoth": [
        # (the shader takes a bent model's first six for the Storm ray's veins: none of these is on a wing)
        ("sm_fur3", "#e4d7c3", 0.02, 0),
        ("sm_hot", "#ffc27a", 1.6, 0),
        ("sm_eye", "#070405", 0, 0.2),
        ("sb_fur", "#5a5068", 0, 0),
        ("sm_spare", "#000000", 0, 0),
        ("sm_spare2", "#000000", 0, 0),
        ("sm_a", "#2b2129", 0, 0),
        ("sm_b", "#1f171e", 0, 0),
        ("sm_c", "#3d2e38", 0, 0),
        ("sm_vein", "#0f0a10", 0, 0),
        ("sm_band", "#6b4540", 0, 0),
        ("sm_band2", "#96705a", 0, 0),
        ("sm_bone", "#dccbb0", 0, 0),
        ("sm_bone2", "#b39c80", 0, 0),
        ("sm_fur", "#c4b09a", 0, 0),
        ("sm_fur2", "#927d6e", 0, 0),
        ("sm_dim", "#a5301a", 0.6, 0),
        ("sm_glow", "#ff5a1e", 1.1, 0),
        ("sm_dead", "#171013", 0, 0.25),
        ("sb_dark", "#17121f", 0, 0),
        ("sb_dark2", "#2a2434", 0, 0),
        ("sb_vein", "#0c0912", 0, 0),
        ("sb_deep", "#0d4f8c", 0.35, 0),
        ("sb_blue", "#1488cc", 0.55, 0),
        ("sb_sky", "#3cc0ee", 0.8, 0),
        ("sb_pale", "#a4efff", 1.05, 0),
        ("sb_amber", "#e8742c", 0.5, 0),
        ("su_pale", "#ffc458", 0.55, 0),
        ("su_gold", "#f0841a", 0.38, 0),
        ("su_ember", "#c4360e", 0.30, 0),
        ("su_rose", "#86142a", 0.20, 0),
        ("su_plum", "#3d1230", 0.10, 0),
    ],
    # the Ship eater. The last number is also how solid its bell is where it is that colour (voxel.gd `glass`)
    "shipeater": [
        # (the shader takes a bent model's first six for the Storm ray's veins: none of these is on an arm)
        ("je_hot", "#ffc09a", 1.6, 0.9),
        ("je_glow", "#ff3420", 1.05, 0.7),
        ("je_fire", "#ff5a30", 1.2, 0.7),
        ("je_dead", "#1d0c12", 0, 0.3),
        ("je_dead2", "#38161e", 0, 0.3),
        ("je_gut", "#a8161a", 0.55, 0.4),
        ("je_gut2", "#e02a1c", 0.85, 0.4),
        ("je_skin", "#b42a30", 0.10, 0.16),
        ("je_skin2", "#8c1e28", 0.07, 0.12),
        ("je_skin3", "#641420", 0.05, 0.12),
        ("je_skin4", "#460f1a", 0.04, 0.2),
        ("je_rib", "#d0705f", 0.06, 0.55),
        ("je_rib2", "#94302f", 0.05, 0.6),
        ("je_bead", "#ff6a4a", 0.9, 1.0),
        ("je_lamp", "#ff2618", 1.1, 0.9),
        ("je_arm", "#40131b", 0, 0.15),
        ("je_arm2", "#23090f", 0, 0.15),
        ("je_arm3", "#5e1c25", 0, 0.15),
        ("je_flesh", "#7e1e28", 0.03, 0.1),
        ("je_flesh2", "#a02e33", 0.04, 0.1),
        ("je_flesh3", "#57131d", 0.02, 0.1),
        ("je_frill", "#d88f80", 0.06, 0.1),
        ("je_frill2", "#a83c3a", 0.05, 0.1),
        ("je_thread", "#e6b0a4", 0.10, 0),
        ("je_thread2", "#b84a4c", 0.08, 0),
    ],
    # the Moon drinker, and the moon it sits on. The last number as in "shipeater"
    "moondrinker": [
        # (as there: none of the first six on a bent model)
        ("md_hot", "#ffdf9a", 1.7, 0.9),
        ("md_glow", "#ff8f1a", 1.15, 0.8),
        ("md_fire", "#f4560c", 1.05, 0.7),
        ("md_dim", "#b03c0a", 0.5, 0.5),
        ("md_crust", "#4c1f12", 0.10, 0.3),
        ("md_dead", "#15110f", 0, 0.2),
        ("md_dead2", "#2a2220", 0, 0.2),
        ("md_skin", "#d09a62", 0.05, 0.06),
        ("md_skin2", "#a07050", 0.03, 0.05),
        ("md_skin3", "#6e5046", 0.02, 0.08),
        ("md_rib", "#f6dcae", 0.10, 0.6),
        ("md_rib2", "#8c7a68", 0.03, 0.6),
        ("md_bead", "#ffb84c", 1.2, 0.9),
        ("md_lamp", "#ff8210", 1.15, 0.9),
        ("md_vein", "#ffd078", 1.5, 0.9),
        ("md_blk", "#26262e", 0, 0.12),
        ("md_blk2", "#1a1a21", 0, 0.12),
        ("md_blk3", "#383843", 0, 0.12),
        ("md_edge", "#7d7780", 0, 0.1),
        ("md_edge2", "#565260", 0, 0.1),
        ("md_arm", "#2e272d", 0, 0.12),
        ("md_arm2", "#1c181d", 0, 0.12),
        ("md_arm3", "#473d45", 0, 0.12),
        ("md_gill", "#85746c", 0.02, 0.05),
        ("md_gill2", "#594c4e", 0, 0.05),
        ("mg_a", "#6a6d78", 0, 0),
        ("mg_b", "#565964", 0, 0),
        ("mg_c", "#7d808a", 0, 0),
        ("mg_d", "#3d3f49", 0, 0),
        ("mg_e", "#282a33", 0, 0),
    ],
    # the Chain. The last number as in "shipeater"
    "chain": [
        # (as there: none of the first six on a bent model)
        ("ch_hot", "#ffd6f4", 1.45, 0.9),
        ("ch_glow", "#e07cf0", 1.05, 0.8),
        ("ch_gut", "#f03c98", 0.95, 0.7),
        ("ch_gut2", "#ae2478", 0.6, 0.5),
        ("ch_dead", "#1c1430", 0, 0.3),
        ("ch_dead2", "#33264e", 0, 0.3),
        ("ch_skin", "#8a78e0", 0.20, 0.10),
        ("ch_skin2", "#6c54c8", 0.17, 0.08),
        ("ch_skin3", "#8250cc", 0.17, 0.08),
        ("ch_skin4", "#b48cf0", 0.22, 0.16),
        ("ch_rib", "#cbb0ff", 0.18, 0.5),
        ("ch_rib2", "#7f68d8", 0.06, 0.5),
        ("ch_pale", "#cfc6da", 0.12, 0.8),
        ("ch_bead", "#f0409c", 0.9, 0.9),
        ("ch_tip", "#ffe6fb", 1.6, 0.9),
        ("ch_stem", "#7a50c4", 0.22, 0.15),
        ("ch_stem2", "#957ade", 0.30, 0.15),
        ("ch_stem3", "#5d3aa2", 0.14, 0.15),
        ("ch_th", "#5636a4", 0.12, 0.3),
        ("ch_th2", "#a080ee", 0.24, 0.3),
        ("ch_leaf", "#3c2c78", 0, 0.1),
        ("ch_leaf2", "#53409c", 0.03, 0.1),
        ("ch_gold", "#ffb43a", 1.35, 0.9),
        ("ch_gold2", "#d8741c", 0.95, 0.7),
        ("ch_gold3", "#fff0b8", 1.7, 0.9),
    ],
    # the drug labs (lab_rooms.py)
    "labs": [
        ("ox", "#5c1220", 0, 0),
        ("ox2", "#7a1a2a", 0, 0),
        ("vel", "#3c1a5e", 0, 0),
        ("vel2", "#54267e", 0, 0),
        ("grn2", "#2c6446", 0, 0),
        ("n_grn", "#4dff7a", 0.8, 0),
        ("n_pink", "#ff4fa8", 0.8, 0),
        ("n_blue", "#4fc8ff", 0.8, 0),
        ("n_org", "#ff8a2a", 0.8, 0),
        ("n_red", "#ff3040", 0.8, 0),
        ("n_vio", "#b45cff", 0.8, 0),
        ("brine", "#3fc4ea", 0.55, 0),
        ("brine2", "#7fe0f8", 0.7, 0),
        ("slt", "#f4f8fc", 0, 0),
        ("slt2", "#d6e4f0", 0, 0),
        ("slt3", "#a8d4ee", 0.12, 0),
        ("pow", "#ff8f2e", 0.22, 0),
        ("pow2", "#e8741c", 0.12, 0),
        ("pow3", "#ffb050", 0.3, 0),
        ("m1", "#3e8a3a", 0, 0),
        ("m2", "#5fae42", 0, 0),
        ("m3", "#2c6b38", 0, 0),
        ("m4", "#86c850", 0, 0),
        ("bud", "#c8f070", 0.5, 0),
        ("pod", "#9affc8", 1.1, 0),
        ("purp", "#8a4fae", 0, 0),
        ("emb", "#ff5a1c", 1.6, 0),
        ("glassy", "#8fd8e8", 0.2, 0),
        ("oreb", "#5b7f9c", 0, 0),
        ("ored", "#3e566c", 0, 0),
        ("rug3", "#2a1030", 0, 0),
        ("night", "#3a1f5c", 0.35, 0),
    ],
    # the "ads" colours row for row, for things that stand among houses (wonder_kit.py
    # finish()): quieter, and lit by the street more than from inside
    "calm": [("ca_" + n, _calm(c), 0.42 if n in ("green", "lime", "pine") else 0.24, 0) for n, c in AD_COLOURS[:30]]
        + [("ca_brass", "#a07a3a", 0.05, 0.3), ("ca_brass2", "#86632f", 0.03, 0.2)],
    # the gentle animals of open space (space_gentle.py): whales, a turtle, leaf dragons, cuttlefish
    "gentle": [
        ("gn_back", "#1f2c3d", 0, 0.12),
        ("gn_back2", "#2f4256", 0, 0.12),
        ("gn_back3", "#435a70", 0, 0.12),
        ("gn_dark", "#141b27", 0, 0.1),
        ("gn_pale", "#d3dcd4", 0, 0),
        ("gn_pale2", "#93adb2", 0, 0),
        ("gn_star", "#7fe9ff", 1.2, 0),
        ("gn_barn", "#b9b3a0", 0, 0),
        ("gt_skin", "#3b4a2e", 0, 0.05),
        ("gt_skin2", "#59623a", 0, 0.05),
        ("gt_seam", "#c0a566", 0, 0),
        ("gt_rock", "#6f5b48", 0, 0),
        ("gt_rock2", "#8d745b", 0, 0),
        ("gt_dark", "#33291f", 0, 0),
        ("gt_rim", "#c9a05a", 0, 0.05),
        ("gt_moss", "#4c6b30", 0, 0),
        ("gt_moss2", "#6f8f3c", 0, 0),
        ("gt_leaf", "#dd9440", 0, 0),
        ("gt_leaf2", "#b5652a", 0, 0),
        ("gt_cx", "#6cc8f8", 0.5, 0.2),
        ("gt_cx2", "#2d7cc0", 0.25, 0.2),
        ("gd_hide", "#4f4c26", 0, 0.05),
        ("gd_hide2", "#7d6c30", 0, 0.05),
        ("gd_band", "#d0a650", 0.05, 0.1),
        ("gd_leaf", "#26603c", 0, 0),
        ("gd_leaf2", "#5f863a", 0, 0),
        ("gd_vein", "#e9ffb0", 0.6, 0),
        ("gc_dark", "#5a3030", 0, 0.08),
        ("gc_mid", "#94603f", 0, 0.08),
        ("gc_tan", "#cda873", 0, 0.08),
        ("gc_rim", "#4fe0ff", 1.1, 0),
        ("g_eye", "#0a0c12", 0, 0.4),
    ],
    # your own cat or dog (own_pets.py): coats in two tones each, noses, eyes
    "pets": [
        ("pt_white", "#ece6da", 0.03, 0),
        ("pt_white2", "#d3cabb", 0.02, 0),
        ("pt_cream", "#e6cfa6", 0.02, 0),
        ("pt_cream2", "#cfb185", 0.01, 0),
        ("pt_ginger", "#c9762f", 0.02, 0),
        ("pt_ginger2", "#b56425", 0.01, 0),
        ("pt_ginger3", "#8a4117", 0, 0),
        ("pt_silver", "#a3a6a8", 0.02, 0),
        ("pt_silver2", "#8e9296", 0.01, 0),
        ("pt_slate", "#53585f", 0, 0),
        ("pt_slate2", "#666f7b", 0.01, 0),
        ("pt_tan", "#b98d5c", 0.01, 0),
        ("pt_tan3", "#a2784a", 0, 0),
        ("pt_tan2", "#9c6433", 0.01, 0),
        ("pt_tan4", "#854f25", 0, 0),
        ("pt_brown", "#6d472c", 0, 0),
        ("pt_brown2", "#4a3020", 0, 0),
        ("pt_ink", "#26242a", 0, 0.05),
        ("pt_ink2", "#1a181d", 0, 0.05),
        ("pt_choc", "#5e3a27", 0, 0),
        ("pt_choc3", "#4e2f20", 0, 0),
        ("pt_gold", "#d2a05a", 0.02, 0),
        ("pt_gold3", "#c08c46", 0.01, 0),
        ("pt_red", "#a4501f", 0.01, 0),
        ("pt_pink", "#c97f74", 0.04, 0),
        ("pt_pink2", "#a8675e", 0.03, 0),
        ("pt_nose", "#141215", 0, 0.3),
        ("pt_eye_amber", "#e8a52a", 0.25, 0),
        ("pt_eye_green", "#9cc24a", 0.22, 0),
        ("pt_eye_blue", "#6fb4e6", 0.25, 0),
        ("pt_eye_brown", "#6e3f1e", 0.03, 0),
        ("pt_pupil", "#060507", 0, 0.3),
    ],
}
def recoloured(book, mark, other):
    """A book line for line, some of its colours changed: the same models in another coat (ray_colours.py)."""
    out = []
    for name, *rest in BOOKS[book]:
        new = other.get(name, tuple(rest))
        out.append((mark + name[2:], *(new if isinstance(new, tuple) else (new, *rest[1:]))))
    return out


# the Storm ray's armour for its two cousins: grey stone, and near-black with a pale edge
# (the cousins themselves have books of their own above)
assert not {"suitstone", "suitspotted"} & BOOKS.keys()
BOOKS["suitstone"] = recoloured("ray", "ut", dict(
    ry_blue="#6f716c", ry_blue2="#4a4e4f", ry_hide="#585b59", ry_hide2="#434749", ry_hide3="#2b2f33", ry_rim="#17191b", ry_line="#8d8c82",
    ry_edge="#b7b1a0", ry_belly="#b7b1a0", ry_belly2="#8d8c82", ry_glow="#e8fbff", ry_glow2="#49b8e6", ry_glow3="#2d6f8c"))
BOOKS["suitspotted"] = recoloured("ray", "up", dict(
    ry_blue="#192737", ry_blue2="#101a27", ry_hide="#223447", ry_hide2="#192737", ry_hide3="#0b1119", ry_rim="#07090d", ry_line="#35506a",
    ry_edge="#5f7a92", ry_belly="#a9bcc6", ry_belly2="#a9bcc6", ry_glow=("#f2fdff", 1.2, 0), ry_glow2=("#5cc8f0", 0.8, 0), ry_glow3="#35506a"))
BOOKS["gentle"] = BOOKS.pop("gentle")      # after those, so that no other book changes its number
# the Old Ram (giant_oldram.py): scarred blue-black hide, old bone, its cold
# light, and what whalers left in it. New books go below: their order is saved in every model.
BOOKS["oldram"] = [
    ("om_hide", "#26354a", 0, 0.10),
    ("om_hide2", "#1b2738", 0, 0.10),
    ("om_hide3", "#33465e", 0, 0.12),
    ("om_hide4", "#121a28", 0, 0.05),      # the bottom of a fold
    ("om_pale", "#587087", 0, 0.10),
    ("om_belly", "#7f909c", 0, 0),
    ("om_belly2", "#5d6e7c", 0, 0),
    ("om_scar", "#9fb0bc", 0, 0),
    ("om_scar2", "#74879a", 0, 0),
    ("om_bone", "#d6cdb6", 0.05, 0),
    ("om_bone2", "#b1a78e", 0.03, 0),
    ("om_bone3", "#81785f", 0, 0),
    ("om_bone4", "#4b4538", 0, 0),         # down its cracks
    ("om_barn", "#c4bda9", 0, 0),
    ("om_glow", "#22e6c8", 1.05, 0.2),
    ("om_hot", "#d2fff2", 1.6, 0.2),
    ("om_dim", "#0f7f76", 0.55, 0.1),
    ("om_dead", "#16232a", 0, 0.2),
    ("om_dead2", "#2c3a40", 0, 0.1),
    ("om_raw", "#5a2a38", 0.05, 0),
    ("om_raw2", "#3a1a28", 0, 0),
    ("om_iron", "#7b828c", 0, 0.5),
    ("om_iron2", "#4c525c", 0, 0.5),
    ("om_rust", "#8a4a2a", 0, 0.1),
    ("om_rust2", "#5f3220", 0, 0.1),
    ("om_paint", "#c8642a", 0, 0.1),
    ("om_paint2", "#d8cdb8", 0, 0.1),
    ("om_lamp", "#ffb347", 1.5, 0.2),
    ("om_star", "#f4f8ff", 1.7, 0.2),      # the stars on its back
    ("om_star2", "#a9c8ff", 1.2, 0.2),
    ("om_star3", "#4f74c8", 0.7, 0.1),
    ("om_night", "#131f3a", 0, 0.25),      # its back: stars under a clear skin (NIGHT)
]
# seen into, on a limb: starry.gdshader
NIGHT = {"om_night"}
BOOKS["stag"] = [      # the giant stag (giant_stag.py): coat, clouds in it, a star, bone, its light, its spots
    ("st_c0", "#141944", 0.03, 0), ("st_c1", "#1f266a", 0.03, 0), ("st_c2", "#2e3a8c", 0.03, 0), ("st_c3", "#3f51aa", 0.03, 0),
    ("st_c4", "#5468c6", 0.03, 0), ("st_c5", "#6b82dc", 0.03, 0), ("st_c6", "#8699ec", 0.03, 0), ("st_c7", "#a7b0f6", 0.03, 0),
    ("st_c8", "#cfc8ff", 0.03, 0), ("st_v0", "#2a2468", 0.06, 0), ("st_v1", "#3f378e", 0.06, 0), ("st_v2", "#5a4eb2", 0.06, 0),
    ("st_v3", "#7a6acc", 0.06, 0), ("st_rose", "#7a52b0", 0.08, 0), ("st_star", "#eceaff", 0.9, 0), ("st_b0", "#5a5cb8", 0.06, 0),
    ("st_b1", "#7f7cd6", 0.06, 0), ("st_b2", "#a99cec", 0.06, 0), ("st_b3", "#cfc0fb", 0.06, 0), ("st_b4", "#ece4ff", 0.06, 0),
    ("st_g0", "#8090ec", 0.03, 0), ("st_g1", "#a2a2f4", 0.08, 0), ("st_g2", "#c2bafc", 0.15, 0), ("st_g3", "#ded4ff", 0.24, 0),
    ("st_g4", "#f1eaff", 0.34, 0), ("st_g5", "#fcf8fc", 0.46, 0), ("st_g6", "#fffaf0", 0.62, 0), ("st_p0", "#6478dc", 0.05, 0),
    ("st_p1", "#93a6f4", 0.16, 0), ("st_p2", "#cfd6ff", 0.42, 0), ("st_p3", "#fff9f0", 0.85, 0), ("st_eye", "#06060c", 0, 0),
]
BOOKS["meadow"] = [      # the flowers it lives among (stag_meadow.py)
    ("mg1", "#2f6f8a", 0, 0), ("mg2", "#3d8a9c", 0, 0), ("mg3", "#2a5278", 0, 0), ("mg4", "#74b8c8", 0, 0),
    ("mg5", "#35305a", 0, 0), ("ml1", "#fbf7ff", 0.26, 0), ("ml2", "#dccfff", 0.14, 0), ("ml3", "#9d86dc", 0, 0),
    ("ml4", "#ffd98c", 0.55, 0), ("mr1", "#ff86bd", 0.12, 0), ("mr2", "#ea4f96", 0.03, 0), ("mr3", "#ffd3e4", 0.28, 0),
    ("mr4", "#7e2a5c", 0, 0), ("mb1", "#7f9cf5", 0.1, 0), ("mb2", "#5671d8", 0, 0), ("mb3", "#c9dcff", 0.45, 0),
    ("mv1", "#7a55c8", 0, 0), ("mv2", "#9f7ce6", 0, 0), ("mv3", "#5c3da2", 0, 0), ("mv4", "#c6aef6", 0.05, 0),
    ("mw1", "#f7f4ec", 0.06, 0), ("mw2", "#d9d6e4", 0, 0), ("mw3", "#ffe9a8", 0.3, 0), ("ms1", "#e9e6ff", 0.25, 0),
    ("ms2", "#b9b2e0", 0.08, 0),
    ("mk1", "#5a4a78", 0, 0), ("mk2", "#443860", 0, 0), ("mk3", "#776596", 0, 0), ("mk4", "#2b2444", 0, 0),       # its old trees (stag_ground.py)
    ("mk5", "#9c8cba", 0, 0), ("mk6", "#e0cdb8", 0, 0), ("mk7", "#b3949c", 0, 0),
]
BOOKS["pets"] = BOOKS.pop("pets")
BOOKS["greek"] = [      # the Hoplite armour (greek_suits.py): old bronze, its red cloth
    ("gk_bronze", "#6e4d27", 0, 0.6), ("gk_bronze2", "#432f1e", 0, 0.5), ("gk_bronze3", "#9a7034", 0, 0.7),
    ("gk_wine", "#5c1420", 0, 0), ("gk_ink", "#0d1120", 0, 0),
]
BOOKS["span"] = [      # the miners by the canyon in Haven (kettle.py) and the lookout over it (lookout.py)
    ("mb_slab1", "#8b8478", 0, 0), ("mb_slab2", "#7f786d", 0, 0), ("mb_slab3", "#92897b", 0, 0), ("mb_slab4", "#77716a", 0, 0), ("mb_slab5", "#857c6e", 0, 0),
    ("mb_joint", "#4d4843", 0, 0), ("mb_moss", "#6b6f55", 0, 0),
    ("mb_iron", "#4a4f57", 0, 0.35), ("mb_iron2", "#5b626b", 0, 0.35), ("mb_iron3", "#3b4048", 0, 0.3), ("mb_iron4", "#6d747d", 0, 0.45),
    ("mb_rust", "#6e4733", 0, 0.1),
    ("mb_wood", "#6b5a3a", 0, 0), ("mb_wood2", "#8a744a", 0, 0), ("mb_wood3", "#4c3f2a", 0, 0),
    ("mb_ore", "#4e6f86", 0.05, 0.15), ("mb_ore2", "#7fa9bf", 0.12, 0.3), ("mb_ore3", "#3a5265", 0, 0.1),
    ("mb_lamp", "#ffb54a", 2.0, 0), ("mb_lamp2", "#ffe0a0", 2.4, 0),
    ("kt_st1", "#5f5855", 0, 0), ("kt_st2", "#756c66", 0, 0), ("kt_st3", "#857a72", 0, 0), ("kt_st4", "#968a7f", 0, 0), ("kt_st5", "#a89b8c", 0, 0),      # the lookout's stone
    ("kt_dk", "#37332f", 0, 0), ("kt_red", "#7a1622", 0, 0), ("kt_red2", "#5a101b", 0, 0),
    ("kt_gold", "#b08a3c", 0, 0.45), ("kt_bronze", "#6f5a34", 0, 0.35), ("kt_fire", "#e8601e", 0.9, 0),
]
BOOKS["doukas"] = [    # Theron Doukas, his chariot and the woolbacks that pull it (boss_doukas.py)
    ("dk_black", "#1f1c26", 0, 0.45), ("dk_black2", "#121016", 0, 0.35), ("dk_edge", "#3d3947", 0, 0.5),
    ("dk_gold", "#8a6426", 0, 0.8), ("dk_gold2", "#5e4219", 0, 0.7),          # dull, so that a part that glows stands out
    ("dk_wine", "#7a1626", 0, 0), ("dk_wine2", "#4d0f1a", 0, 0), ("dk_wine3", "#982436", 0, 0),
    ("dk_hair", "#d8ccb0", 0, 0), ("dk_hair2", "#a8997a", 0, 0),
    ("dk_core", "#ff8a2c", 1.6, 0), ("dk_core2", "#ffc46a", 2.4, 0), ("dk_core3", "#c2481a", 0.8, 0),
    ("dk_wood", "#4a3526", 0, 0), ("dk_wood2", "#30221a", 0, 0), ("dk_wood3", "#6d5138", 0, 0),
    ("dk_tyre", "#2c2a2e", 0, 0.2), ("dk_tyre2", "#403d42", 0, 0.3), ("dk_skin", "#9a6a4c", 0, 0),
]
# the Squatter (giant_squatter.py): a hermit crab's reds, its soft back and the light
# in it, and the old warship it lives in; and the breakers' yard it walks on
BOOKS["squatter"] = [
    ("sq_red", "#7e1c1e", 0, 0.05),
    ("sq_red2", "#5a1218", 0, 0.05),
    ("sq_red3", "#a02c28", 0, 0.05),
    ("sq_red4", "#2c0a10", 0, 0),          # the bottom of a groove
    ("sq_red5", "#bd4634", 0, 0.05),       # where it is worn
    ("sq_peach", "#d98f68", 0, 0),         # its joints
    ("sq_peach2", "#b06a4c", 0, 0),
    ("sq_knob", "#cf9a70", 0, 0),
    ("sq_knob2", "#ecd2a8", 0, 0),
    ("sq_soft", "#c08468", 0, 0),          # its back, that never sees the light
    ("sq_soft2", "#a0654f", 0, 0),
    ("sq_soft3", "#dba98a", 0, 0),
    ("sq_soft4", "#6e3a34", 0, 0),
    ("sq_eye", "#120a0d", 0, 0.4),
    ("sq_iris", "#ffb04a", 1.3, 0),
    ("sq_lit", "#f2702c", 0.60, 0),        # light in the thin of its skin
    ("sq_lit2", "#ffa548", 0.95, 0),
    ("sq_lit3", "#b8401f", 0.36, 0),
    ("sq_dead", "#2a1d20", 0, 0),
    ("sq_dead2", "#4b3437", 0, 0),
    ("sq_hull", "#a7afb4", 0, 0.25),       # the ship
    ("sq_hull2", "#868f96", 0, 0.3),
    ("sq_hull3", "#656d75", 0, 0.35),
    ("sq_steel", "#474e57", 0, 0.5),
    ("sq_steel2", "#30363e", 0, 0.5),
    ("sq_dark", "#171a20", 0, 0.1),
    ("sq_rust", "#91502c", 0, 0.1),
    ("sq_rust2", "#633420", 0, 0.1),
    ("sq_stripe", "#c9652a", 0, 0.1),
    ("sq_win", "#ffb85a", 1.2, 0),
    ("sq_arc", "#8fdcff", 1.2, 0),         # power, in the yard's old lines
    ("sq_arc2", "#2f7cc0", 0.6, 0),
]
# the outlaw base in a rock it lives in (dead_base.py)
BOOKS["dead_base"] = [
    ("ds_deck", "#35343a", 0, 0.3),
    ("ds_deck2", "#2c2b31", 0, 0.3),
    ("ds_deck3", "#403e44", 0, 0.3),
    ("ds_seam", "#19181c", 0, 0),
    ("ds_dark", "#0d0c0f", 0, 0),
    ("ds_steel", "#565862", 0, 0.45),
    ("ds_wall", "#4a4b55", 0, 0.25),       # black iron
    ("ds_wall2", "#3c3d47", 0, 0.25),
    ("ds_wall3", "#2f3038", 0, 0.25),
    ("ds_top", "#7d7470", 0, 0.3),         # the cut edge of a wall
    ("ds_cream", "#7d705c", 0, 0),
    ("ds_cream2", "#574e43", 0, 0),
    ("ds_rust", "#64361f", 0, 0.1),
    ("ds_rust2", "#38261f", 0, 0.05),
    ("ds_line", "#a06c24", 0, 0.05),       # paint on the deck
    ("ds_white", "#8f8c88", 0, 0.05),
    ("ds_red", "#7c2a24", 0, 0),
    ("ds_blue", "#2f4468", 0, 0),
    ("ds_teal", "#4a5632", 0, 0.1),
    ("ds_wood", "#4d3828", 0, 0),
    ("ds_glass", "#1b2228", 0, 0.5),
    ("ds_win", "#ff9440", 1.1, 0),         # somebody left it on
    ("ds_neon", "#ff2f36", 1.15, 0),       # the strips that every outlaw base has
    ("ds_neon2", "#5e1a1e", 0, 0),         # ... and what is left of most of them
    ("ds_rock", "#4a4140", 0, 0),
    ("ds_rock2", "#393233", 0, 0),
    ("ds_rock3", "#5c504b", 0, 0),
    ("ds_rock4", "#272224", 0, 0),
    ("ds_rock5", "#70615a", 0, 0),
    ("ds_bone", "#a3947a", 0, 0),
    ("ds_arc", "#8fdcff", 1.2, 0),         # power in its old lines
    ("ds_arc2", "#2f7cc0", 0.6, 0),
]
BOOKS["places"] = [      # where the planet giants are fought (boss_cover.py, boss_plants.py): sandstone and dry grass, ice, slate
    ("pl_r1", "#c98a63", 0, 0), ("pl_r2", "#a8684a", 0, 0), ("pl_r3", "#8a4f3b", 0, 0), ("pl_r4", "#e0ab7e", 0, 0), ("pl_r5", "#5f3530", 0, 0),
    ("pl_w1", "#e79a58", 0, 0), ("pl_w3", "#c96a35", 0, 0), ("pl_g1", "#d8b665", 0, 0), ("pl_g2", "#a98a45", 0, 0), ("pl_g3", "#74713f", 0, 0),
    ("pl_b1", "#9fdcec", 0.03, 0), ("pl_b2", "#5fb2cd", 0.02, 0), ("pl_b3", "#3a87a9", 0, 0), ("pl_b4", "#cdeff6", 0.05, 0),
    ("pl_s1", "#d3e0ee", 0, 0), ("pl_s2", "#a9bfd6", 0, 0), ("pl_f1", "#e8fafc", 0.22, 0), ("pl_f2", "#b9e2ea", 0.14, 0),
    ("pl_k1", "#6d6a70", 0, 0), ("pl_k2", "#58565e", 0, 0), ("pl_k3", "#46454e", 0, 0), ("pl_k4", "#827b7b", 0, 0), ("pl_k5", "#2b2a32", 0, 0),
    ("pl_u1", "#75493d", 0, 0), ("pl_u2", "#5f4039", 0, 0), ("pl_m1", "#4a5546", 0, 0), ("pl_m2", "#626f50", 0, 0), ("pl_m3", "#8b8462", 0, 0),
    ("pl_gl", "#a9f3ff", 1.0, 0), ("pl_gd", "#3a7f95", 0.15, 0), ("pl_bn", "#f0dcb0", 0.04, 0), ("pl_bd", "#b99866", 0, 0),
]
BOOKS["crystals"] = [      # ... and crystal country, a colour at a time, light to dark
    ("cy_c1", "#e9f4ff", 0.20, 0), ("cy_c2", "#93b4e4", 0.08, 0.1), ("cy_c3", "#6a8dcc", 0.02, 0.1), ("cy_c4", "#4f6bb5", 0, 0.1),
    ("cy_t1", "#b8fff2", 0.26, 0), ("cy_t2", "#3fbfb6", 0.12, 0.1), ("cy_t3", "#258590", 0.03, 0.1), ("cy_t4", "#1f6a7d", 0, 0.1),
    ("cy_p1", "#ffd6f2", 0.24, 0), ("cy_p2", "#cf5fa6", 0.10, 0.1), ("cy_p3", "#983f80", 0.02, 0.1), ("cy_p4", "#70387a", 0, 0.1),
    ("cy_v1", "#d9c6ff", 0.22, 0), ("cy_v2", "#8a5fdf", 0.09, 0.1), ("cy_v3", "#6241b4", 0.02, 0.1), ("cy_v4", "#4c358f", 0, 0.1),
    ("cy_a1", "#fff0c2", 0.34, 0), ("cy_a2", "#e09a3a", 0.14, 0.1), ("cy_a3", "#a8662a", 0.02, 0.1), ("cy_a4", "#7c4f2c", 0, 0.1),
    ("cy_h", "#f4feff", 1.0, 0), ("cy_e1", "#d8d4ec", 0, 0), ("cy_e2", "#8a84b5", 0, 0), ("cy_g1", "#37356b", 0, 0),
    ("cy_wh", "#e8e6ee", 0, 0), ("cy_wd", "#5a5870", 0, 0.3), ("cy_br", "#b98f4e", 0, 0.5), ("cy_am", "#ffb54a", 1.0, 0),
]
BOOK_NO = {name: i + 1 for i, name in enumerate(BOOKS)}
for _rows in BOOKS.values():
    assert len(_rows) <= BOOK_N and not any(q[0] in M for q in _rows)
    M.update({name: BOOK0 + i for i, (name, *_r) in enumerate(_rows)})
assert len(MATERIALS) <= LIQ0


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def write_palette():
    """palette.png, 256 wide: row 0 = sRGB colour, row 1 = (emissive/4, metal, 0),
    then two rows like them for every book, filled in from BOOK0 on."""
    from PIL import Image
    img = np.zeros((2 + 2 * len(BOOKS), 256, 4), np.uint8)
    rows = [(0, i, q) for i, q in enumerate(MATERIALS)] + [(0, LIQ0 + k, q) for k, q in enumerate(LIQUIDS)]
    for b, own in BOOKS.items():
        rows += [(BOOK_NO[b] * 2, BOOK0 + k, q) for k, q in enumerate(own)]
    for y, i, (name, col, emit, metal) in rows:
        img[y, i, :3] = hex_rgb(col)
        img[y, i, 3] = 255
        img[y + 1, i] = (int(min(emit / 4.0, 1) * 255), int(metal * 255), 255 if name in NIGHT else 0, 255)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "palette.png"))


# ------------------------------------------------------------------- model


class Model:
    """A voxel grid. Coordinates are integer voxel indices; helpers accept
    centred coordinates (origin at the grid centre in x and y, z from 0)."""

    def __init__(self, sx, sy, sz):
        self.g = np.zeros((sx, sy, sz), np.uint8)
        self.sx, self.sy, self.sz = sx, sy, sz
        self.cx, self.cy = sx / 2.0, sy / 2.0
        self.anchors = {}
        self.parts = {}
        self.extra = {}
        self.book = None                     # whose colours rows BOOK0.. are (BOOKS)

    # centred float coords -> index arrays
    def _grid(self):
        x = np.arange(self.sx)[:, None, None] + 0.5 - self.cx
        y = np.arange(self.sy)[None, :, None] + 0.5 - self.cy
        z = np.arange(self.sz)[None, None, :] + 0.5
        return x, y, z

    def fill(self, mask, mat, only_empty=False, only_solid=False):
        m = M[mat] if isinstance(mat, str) else mat
        if only_empty:
            mask = mask & (self.g == 0)
        if only_solid:
            mask = mask & (self.g != 0)
        self.g[mask] = m
        return self

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        """Solid box between centred corners (inclusive of x0..x1 cells)."""
        x, y, z = self._grid()
        mask = (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1) & (z >= z0) & (z <= z1)
        return self.fill(mask, mat, **kw)

    def ellipsoid(self, c, r, mat, **kw):
        x, y, z = self._grid()
        d = ((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2
        return self.fill(d <= 1.0, mat, **kw)

    def cylinder(self, c, r, length, axis, mat, r2=None, **kw):
        """Cylinder (or cone frustum r -> r2) from centre c along axis 'x','y','z'
        for `length` voxels in the positive direction."""
        x, y, z = self._grid()
        p = {"x": x - c[0], "y": y - c[1], "z": z - c[2]}
        a = p[axis]
        o = [p[k] for k in "xyz" if k != axis]
        t = np.clip(a / max(length, 1e-6), 0, 1)
        rr = r if r2 is None else r + (r2 - r) * t
        mask = (a >= 0) & (a <= length) & (o[0] ** 2 + o[1] ** 2 <= rr ** 2)
        return self.fill(mask, mat, **kw)

    def polygon(self, pts, z0, z1, mat, **kw):
        """Extrude a 2D polygon (centred x, y points) between z0 and z1."""
        x, y, z = self._grid()
        xs = x[:, :, 0]
        ys = y[:, :, 0]
        inside = np.zeros((self.sx, self.sy), bool)
        n = len(pts)
        for i in range(n):
            x1, y1 = pts[i]
            x2, y2 = pts[(i + 1) % n]
            cond = ((y1 > ys) != (y2 > ys)) & (xs < (x2 - x1) * (ys - y1) / (y2 - y1 + 1e-9) + x1)
            inside ^= cond
        zz = z[0, 0, :]
        zm = (zz >= z0) & (zz <= z1)
        mask = inside[:, :, None] & zm[None, None, :]
        return self.fill(mask, mat, **kw)

    def paint_top(self, mask2d, mat, depth=1):
        """Repaint the top `depth` voxels of columns where mask2d is true."""
        h = self.heights()
        m = M[mat] if isinstance(mat, str) else mat
        for (i, j) in zip(*np.nonzero(mask2d & (h > 0))):
            for k in range(depth):
                z = h[i, j] - 1 - k
                if z >= 0 and self.g[i, j, z]:
                    self.g[i, j, z] = m
        return self

    def xy(self):
        x, y, _ = self._grid()
        return x[:, :, 0], y[:, :, 0]

    def mirror_y(self):
        """Mirror the +y half onto the -y half (symmetric hulls)."""
        half = self.sy // 2
        self.g[:, :half, :] = self.g[:, ::-1, :][:, :half, :]
        return self

    def carve(self, mask):
        self.g[mask] = 0
        return self

    def heights(self):
        occ = self.g != 0
        top = np.where(occ.any(axis=2), self.sz - np.argmax(occ[:, :, ::-1], axis=2), 0)
        return top

    def anchor(self, name, x, y, z=0):
        """Record an anchor at centred voxel coords (x, y): stored in game px."""
        self.anchors.setdefault(name, []).append([round(x * VOXEL, 2), round(-y * VOXEL, 2)])

    # ------------------------------------------------------------ export

    def ao(self):
        """Ambient occlusion for each column's top face: fraction of open sky
        in a hemisphere of rays, 0..1."""
        h = self.heights()
        occ = self.g != 0
        dirs = []
        for k in range(16):
            a = k * math.tau / 16
            for el in (0.35, 0.8):
                dirs.append((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)))
        res = np.ones(h.shape, np.float32)
        ii, jj = np.nonzero(h)
        if len(ii) == 0:
            return res
        hits = np.zeros(len(ii), np.float32)
        for d in dirs:
            blocked = np.zeros(len(ii), bool)
            for s in range(1, 7):
                px = np.round(ii + 0.5 + d[0] * s * 1.2 - 0.5).astype(int)
                py = np.round(jj + 0.5 + d[1] * s * 1.2 - 0.5).astype(int)
                pz = np.round(h[ii, jj] + d[2] * s * 1.2 - 0.5).astype(int)
                ok = (px >= 0) & (px < self.sx) & (py >= 0) & (py < self.sy) & (pz >= 0) & (pz < self.sz)
                b = np.zeros(len(ii), bool)
                b[ok] = occ[px[ok], py[ok], pz[ok]]
                blocked |= b
            hits += blocked
        res[ii, jj] = 1.0 - hits / len(dirs)
        return res

    def data_map(self, pad=1):
        """RGBA uint8 image (rows = -y, top row = max y), padded by `pad`."""
        h = self.heights()
        occ = self.g != 0
        top = np.zeros(h.shape, np.uint8)
        ii, jj = np.nonzero(h)
        top[ii, jj] = self.g[ii, jj, h[ii, jj] - 1]
        ao = self.ao()
        img = np.zeros((self.sy + 2 * pad, self.sx + 2 * pad, 4), np.uint8)
        # image row r corresponds to y index sy-1-r ; column c to x index c
        body = np.stack([h, top, np.clip(ao * 255, 0, 255), np.where(h > 0, 255, 0)], axis=-1).astype(np.uint8)
        body = body.transpose(1, 0, 2)[::-1]
        img[pad:pad + self.sy, pad:pad + self.sx] = body
        return img

    def volume_atlas(self, pad=1):
        """Data map followed by one slice per voxel layer (z = 0 .. depth-1),
        side by side: the game's angled camera reads side faces from them.
        Slice texels: R = material id, A = 255 where solid."""
        top = self.data_map(pad)
        H, W = top.shape[:2]
        out = np.zeros((H, W * (1 + self.sz), 4), np.uint8)
        out[:, :W] = top
        for z in range(self.sz):
            sl = self.g[:, :, z].T[::-1]                    # rows = -y
            blk = np.zeros((H, W, 4), np.uint8)
            blk[pad:pad + self.sy, pad:pad + self.sx, 0] = sl
            blk[pad:pad + self.sy, pad:pad + self.sx, 3] = np.where(sl > 0, 255, 0)
            out[:, W * (1 + z):W * (2 + z)] = blk
        if self.extra.get("true_shade") and pad:
            out[0, 0] = (255, 0, 0, 0)       # voxel.gdshader: shadows test real voxels
        if self.book:
            assert pad, "a model with a book needs its empty corner"
            out[0, 0, 3] = BOOK_NO[self.book]
        return out

    def export(self, name, blend=True, preview=True, pad=1):
        from PIL import Image
        os.makedirs(OUT, exist_ok=True)
        os.makedirs(SOURCE, exist_ok=True)
        write_palette()
        img = self.volume_atlas(pad)
        path = os.path.join(OUT, name + ".png")
        Image.fromarray(img, "RGBA").save(path)
        if not os.path.exists(path + ".import"):
            # Godot fills in the rest. Without this it paints the empty texels
            # in the colours next to them, and the file is half as big again.
            with open(path + ".import", "w") as f:
                f.write(IMPORT)
        w = int(img.shape[1]) // (1 + self.sz)
        man = {"name": name, "voxel": VOXEL, "w": w, "h": int(img.shape[0]),
               "pad": pad, "depth": int(self.sz), "volume_atlas": True,
               "anchors": self.anchors, "parts": self.parts}
        man.update(self.extra)
        if name.startswith("vx_fx_"):
            man.update(disc(img[:, :w, 3] > 127))
        with open(os.path.join(OUT, name + ".json"), "w") as f:
            json.dump(man, f, indent=1)
        write_vox(self.g, os.path.join(SOURCE, name + ".vox"), self.book)
        if blend or preview:
            try:
                import vox_blender
                vox_blender.build_and_render(self.g, name, save=blend, render=preview)
            except ImportError:
                pass
        return man


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

process/fix_alpha_border=false
"""


def disc(solid):
    """The ring (inner, outer radius in texels) a big effect fills, seen from
    above. The game draws just that ring instead of the whole square
    (voxel.gd), so the empty middle of a shockwave costs nothing."""
    if min(solid.shape) < 50 or not solid.any():
        return {}
    y, x = np.nonzero(solid)
    r = np.hypot(x + 0.5 - solid.shape[1] / 2, y + 0.5 - solid.shape[0] / 2)
    return {"disc": [round(max(0.0, float(r.min()) - 1), 1), round(float(r.max()) + 1, 1)]}


# --------------------------------------------------------------- .vox file


def write_vox(grid, path, book=None):
    """MagicaVoxel .vox (version 150) with this pipeline's palette."""
    sx, sy, sz = grid.shape
    ii, jj, kk = np.nonzero(grid)
    vox = np.stack([np.minimum(ii, 255), np.minimum(jj, 255), np.minimum(kk, 255), grid[ii, jj, kk]], 1).astype(np.uint8).tobytes()
    size = struct.pack("<iii", min(sx, 256), min(sy, 256), min(sz, 256))
    xyzi = struct.pack("<i", len(ii)) + vox
    rgba = bytearray()
    own = BOOKS[book] if book else []
    for idx in range(1, 257):
        if BOOK0 <= idx < BOOK0 + len(own):
            r, g, b = hex_rgb(own[idx - BOOK0][1])
        elif idx < len(MATERIALS):
            r, g, b = hex_rgb(MATERIALS[idx][1])
        elif idx in (TINT_VEIN, TINT_VEIN2):
            r, g, b = (220, 160, 70)
        elif idx in (TINT_CRYSTAL, TINT_CORE):
            r, g, b = (80, 230, 220)
        else:
            r, g, b = (255, 0, 255)
        rgba += struct.pack("<BBBB", r, g, b, 255)

    def chunk(cid, content, children=b""):
        return cid + struct.pack("<ii", len(content), len(children)) + content + children

    body = chunk(b"SIZE", size) + chunk(b"XYZI", xyzi) + chunk(b"RGBA", bytes(rgba))
    data = b"VOX " + struct.pack("<i", 150) + chunk(b"MAIN", b"", body)
    with open(path, "wb") as f:
        f.write(data)


def read_vox(path):
    """Load a MagicaVoxel file back into a grid (round-trip editing)."""
    data = open(path, "rb").read()
    pos = 8
    size = None
    grid = None
    while pos < len(data):
        cid = data[pos:pos + 4]
        n, m = struct.unpack("<ii", data[pos + 4:pos + 12])
        content = data[pos + 12:pos + 12 + n]
        if cid == b"MAIN":
            pos += 12
            continue
        if cid == b"SIZE":
            size = struct.unpack("<iii", content)
            grid = np.zeros(size, np.uint8)
        elif cid == b"XYZI":
            cnt = struct.unpack("<i", content[:4])[0]
            arr = np.frombuffer(content[4:4 + cnt * 4], np.uint8).reshape(-1, 4)
            grid[arr[:, 0], arr[:, 1], arr[:, 2]] = arr[:, 3]
        pos += 12 + n + m
    return grid
