"""Galaxy at Large PERSONAL WEAPONS: one voxel model per gun, built once as a
side profile and placed four ways.

Run from the repo root:
    python3 art/voxel/pipeline/guns.py [names...] [--fast]

Guns are built at twice the character's voxel resolution (FINE voxels of
0.75 world units) so a shotgun, an assault rifle and an SMG read as three
different guns at on-foot zoom: each manifest says "fine": 0.5 and the
game's voxel layer draws it at half scale. Each gun is a list of parts in gun-local cells: x runs from the butt
(0) to the muzzle, z from the bottom of the grip or magazine (0) up, and y
across the gun (odd widths, centred).

From that one shape:
  vx_gun_<key>           the gun lying on its side, profile up (shop
                         cards, loot panels, item thumbnails)
  vx_int_gun_<key>       standing on its butt, profile in the x-z plane,
                         for the weapon walls (ship, base, armoury)
  vx_chr_gun_<key>       in your hands, in the character layer box at
                         fine scale (body box 14 x 12 x 22 is 28 x 24 x 44
                         here): rifle hold at the right shoulder, or a
                         pistol held out in both hands
  vx_chr_gunback_<key>   a big gun slung diagonally across your back
  vx_chr_gunside_<key>   a big gun strapped upright to the left side of a pack
  vx_chr_gunside2_<key>  the second one, on its right side
  vx_chr_gunhip_<key>    a sidearm in the holster on your right thigh

Every model faces +x and shares the character pivot (model centre, feet at
z = 0), so the game draws them over the body at the same spot. Keep GUNS in
step with godot/src/onfoot/personal.gd WEAPONS.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
GW = 11                      # gun-local width (y) cells, centre index 5
GC = GW // 2

# Character layer boxes at fine scale (all even so pivots line up).
HOLD_BOX = (80, 24, 34)      # long guns reach well past the body
BACK_BOX = (32, 40, 52)
HIP_BOX = (32, 32, 30)


class Gun:
    """A gun's shape in gun-local cells."""

    def __init__(self, length, height, hold="rifle", grip=(9, 2), barrel_z=6):
        self.L, self.H = length, height
        self.g = np.zeros((length + 2, GW, height + 2), np.uint8)
        self.hold = hold
        self.grip = grip              # where the trigger hand holds (x, z)
        self.barrel_z = barrel_z      # bore height (z), for the hold line

    def box(self, x0, x1, z0, z1, w, mat, y=0, only_solid=False):
        """Cells x0..x1-1, z0..z1-1, w cells wide (odd) centred on y."""
        h = (w - 1) // 2
        sl = (slice(max(0, x0), x1), slice(GC + y - h, GC + y + h + 1), slice(max(0, z0), z1))
        if only_solid:
            sub = self.g[sl]
            sub[sub != 0] = M[mat]
        else:
            self.g[sl] = M[mat] if mat else 0
        return self

    def slant(self, x0, x1, z0, z1, w, mat, lean):
        """A box whose layers shift `lean` cells along x per cell of height
        (curved magazines, raked grips)."""
        for z in range(z0, z1):
            dx = int(round((z1 - 1 - z) * lean))
            self.box(x0 + dx, x1 + dx, z, z + 1, w, mat)
        return self

    def cut(self, x0, x1, z0, z1, w=GW):
        return self.box(x0, x1, z0, z1, w, None)

    def dots(self, x0, x1, step, z0, z1, w, mat):
        """Vent holes / ribs: every `step` cells along x."""
        for x in range(x0, x1, step):
            self.box(x, x + 1, z0, z1, w, mat)
        return self


# ---------------------------------------------------------------- the guns
#
# Each gun is drawn as its profile, one character a voxel: butt on the left,
# muzzle on the right, top row first. A character is a material and a width
# across the gun, so a wider part stands proud of the one next to it: that is
# where the depth comes from. INK holds the shared characters and a gun adds
# its own livery. A third and fourth value put a core through the middle (a
# bore, a lens).
#
# The look follows the pirate armour (suits.py): clean plates, one livery and
# one bright trim a maker, then something its owner did to it (teeth, a skull,
# horns, a rag tied on). Glowing materials bloom: a voxel or two is plenty.
# Hands close round x 10..13 (trigger) and x 18..22 (fore) of a rifle hold.

INK = {
    "k": ("dark", 3), "K": ("dark", 5), "g": ("gunmetal2", 3), "G": ("gunmetal", 5), "h": ("gunmetal", 3),
    "s": ("steel2", 3), "S": ("steel", 3), "t": ("steel", 1), "b": ("bare_metal", 1), "m": ("steel2", 3, "dark", 1),
    "M": ("gunmetal", 5, "dark", 3), "a": ("lamp_amber", 1), "e": ("gunmetal", 3, "glass", 1), "l": ("steel2", 3, "cyan_dim", 1),
    "w": ("wood_warm", 3), "W": ("wood_warm2", 3), "y": ("brass", 3), "Y": ("brass", 5), "i": ("ivory", 3), "I": ("ivory", 5),
    "j": ("ivory2", 3), "r": ("war_red", 3), "R": ("war_red", 5), "q": ("war_red2", 3), "Q": ("war_red2", 5),
    "u": ("gold", 3), "U": ("gold", 5),
}


def draw(art, hold, grip, barrel_z, **ink):
    """A Gun from its profile. grip: where the trigger hand holds (x, z);
    barrel_z: the bore's height; both from the bottom left."""
    rows = [r for r in art.strip("\n").split("\n")]
    legend = dict(INK, **ink)
    s = Gun(max(len(r) for r in rows), len(rows), hold, grip, barrel_z)
    for n, row in enumerate(rows):
        z = len(rows) - 1 - n
        for x, ch in enumerate(row):
            if ch in ". ":
                continue
            d = legend[ch]
            s.box(x, x + 1, z, z + 1, d[1], d[0])
            if len(d) > 2:
                s.box(x, x + 1, z, z + 1, d[3], d[2])
    return s


# ------------------------------------------------------------------ sidearms


def g_pistol():
    """Kessler P9: a service pistol somebody has carried for years. Steel
    slide with cut serrations, bone grips and a red band."""
    return draw("""
..t........a.
.sSsSsSSSSSS.
.hGGGGGRRGGm.
.ggGGGGRRGGm.
..gggggggggg.
.iig..g.g....
.iyi.gg......
iijy.........
iiji.........
kkkk.........
""", "pistol", (3, 3), 7)


def g_revolver():
    """Kessler Hammer .50: a long ribbed barrel, a fat fluted brass cylinder,
    a curled wooden grip with a bone cap and a red rag tied to the butt."""
    return draw("""
..g..............a
.gg..sSsSsSsSsSsSs
...hhYcYcYhSSSSSSm
.WhhhYcYcYhSSSSSSm
.WwuhYcYcYhggsss..
.wwWhYcYcYg.......
wwW.g.cYc.........
wwW..gg...........
WWW...............
iij...............
.r................
.rr...............
.q................
""", "pistol", (3, 5), 9, c=("copper", 3), Y=("brass", 5))


def g_machpistol():
    """Optimus Wasp: striped like one, with a taped double magazine and a
    needle of a muzzle."""
    return draw("""
......a........
.nnnnnnnnnnn...
iYYkkYYkkYYkhtt
iYkkYYkkYYkkhtt
.nnnnnnnnnnng..
..kgk.g..Yk....
..kk.gg..kY....
..kkk....Yk....
..nYn..........
..iii..........
..nYn..........
..nYn..........
..kkk..........
""", "pistol", (4, 6), 10, Y=("opt_yellow", 5), n=("opt_yellow2", 3), k=("dark", 5), i=("ivory2", 3))


def g_caromel():
    """Corvane Caromel: a duellist's ricochet pistol. Copper and gold, a row
    of swept deflector fins and a navy grip with a gold pommel."""
    return draw("""
......u..u..u..
.....uu.uu.uu..
.dcccuccuccucu.
.dCCCCNNCCCCCUl
.dcCCCNuNCCCCUl
..dcccccccccu..
.nnd..u.d......
.nun.uu........
nnun...........
nnn............
uuuu...........
""", "pistol", (3, 4), 7, c=("copper", 3), C=("copper", 5), d=("rust2", 3), n=("corv_navy", 3), N=("corv_navy", 5), u=("corv_gold", 3),
                U=("corv_gold", 5), l=("corv_gold2", 3, "lamp_amber", 1))


# ------------------------------------------------------------- primaries


def g_smg():
    """Hornet SMG: a wire stock, a compact receiver in hornet orange, a taped
    magazine and a shark's grin painted on the shroud."""
    return draw("""
.........kek.........
.........gg.a........
ktttttthhhhhhhhhh....
k.....GGoooGGGGRRRRm.
k.....GGooGGKGGRkRRm.
k.....GGGGGGGGGIkIkm.
kttt..ggggggggkkkkkg.
k.......kg.hsh..IkI..
k......kk..hhh.......
.......kk..iii.......
...........hsh.......
...........hhh.......
...........kkk.......
""", "rifle", (8, 4), 8, o=("orange", 5), t=("steel", 1))


def g_leech():
    """Umbra Leech: a black shell SMG with bone fangs round the muzzle, a
    ribbed spine and a glowing vial that fills as it drains."""
    return draw("""
..........p...p......
.....p...ppp.ppp.....
kkkvvvvvvvvvvvvv.j...
kNNNNNNNzzzzzNNNkjj..
kNNvvNNNzxzxzNNNkkkj.
kNNN.NNNzzzzzNNNkkkm.
kNN..vvvvvvvvvvvkkkj.
kk......kN.vNN..kjj..
.......kk..vNN...j...
.......kk...NN.......
............vNN......
.............NN......
""", "rifle", (8, 3), 7, N=("umbra_black", 5), v=("umbra_violet", 3), z=("umbra_violet", 7), x=("umbra_seam", 7), p=("ivory2", 1), k=("gunmetal2", 3),
                j=("ivory", 3))


def g_rifle():
    """Lancer assault rifle: green furniture with a cream stripe, a carry
    optic, a curved magazine, a red rag round the handguard and the bayonet
    it is named for."""
    return draw("""
.............kkkkk...................
............ekkkkkl..................
..............g..g...................
.oooooo.hhhhhhhhhhhhoooooo...........
kOOcOOOOGGGgGGGGGYGGOkOkOOhSSSSSmm...
kOOcOOOOGGGGGGGGGGGGOOOOOOh...SSmm...
kOOcOOo.GGGiGGGGGGGgRRoooog..g.......
kOOo......ggg.kkkk..RR...gbbbbbbbbbb.
kk........kk.g.kkk..rr....bbbbbbbbb..
.........kk....kksk.r................
.........kk.....kkk.q................
""", "rifle", (11, 2), 6, O=("atlas_green", 5), o=("atlas_green2", 3), c=("atlas_cream", 5))


def g_shotgun():
    """Breacher pump shotgun: two fat barrels over and under, a brass ribbed
    pump, red shells on the saddle, and teeth welded round the muzzle."""
    return draw("""
......................j..j..a
........hhhhhhh.sssssssssss..
.wwwwww.KKKKKKKsSSSSSSSSSSSMM
kWWWWWWWKRKRKRKSSSSSSSSSSSSMM
kWuuWWWWKYKYKYKsssssssssssss.
kWuuWWWWKKKKKKKhYyYyYyYhhhMM.
kWWWWW..ghhhhhhhYyYyYyYhhhMM.
kWWW......ww.g..YyYyYyY.j..j.
kk.......wW.gg...............
.........WW..................
""", "rifle", (10, 2), 6, W=("rusty", 5), w=("rusty", 3), u=("brass", 7), K=("gunmetal2", 5), R=("red", 7), Y=("brass", 5), y=("copper", 3), j=("ivory", 3),
                h=("gunmetal", 3), S=("steel", 5), M=("steel2", 5, "dark", 3))


def g_dmr():
    """Corvane Longshot: a slim navy marksman rifle with gold inlay, a raven's
    wing for a cheek rest, a long scope and a gold beak at the muzzle."""
    return draw("""
...........ukkkkkkkkku..................
..........ekkkkkkkkkkkl.................
..........ukkukkkkukkku.................
.nnn.........g....g.....................
nnnnnn.uuuuuuuuuuuu.....................
kNNNNNnNNNNNNNNNNNNnnnnn.........uuu....
kNuuuNNNNuNNNNNNNuNNuNuNsStStStStSuuukkm
kNNuu..NNNNNNNNNNNNnnnnntttttttttuuukkm.
kNNN..nnnnngnnnnnngs.s...........u......
kuu.......nn.g.nn.sssssss...............
.........nn....nn.......................
.........uu.............................
""", "rifle", (11, 2), 5, n=("corv_navy", 3), N=("corv_navy", 5), u=("corv_gold", 3), t=("steel2", 1), s=("steel", 3), S=("steel", 3),
                k=("gunmetal2", 3))


def g_lmg():
    """WarTech Mauler LMG: a slab of a receiver, a vented shroud, a deployed
    bipod, a brass belt and a red ammo box with the skull on it."""
    s = draw("""
...........qqqqqqq...............
...........h.....h...............
.ggggg.hhhhhhhhhhhh.hhhhhhqqh....
kFFFFFFGGGGGGGGGGGGGHkHkHkRRHs...
kFrrrFFGGGGrrrrrGGGGHkHkHkRRHSSmM
kFFFFFFGGGGGGGGGGGGGHHHHHHRRHs.mM
kFFFF..GGGFYFYFYFGFgggggggggg....
kFF....gggIIIIIIIg....g...g......
kk......kRRIIIIIRR....s...s......
.......kkRIKKIKKIR...s.....s.....
.......kkRIKKIKKIR...s.....s.....
.......k.RIIIKIIIR..k.......k....
.........RRIKIKIRR...............
.........QQQQQQQQQ...............
""", "rifle", (8, 3), 9, F=("war_gun2", 5), H=("gunmetal", 5), k=("dark", 5), R=("war_red", 7), Q=("war_red2", 7), I=("ivory", 7), K=("dark", 7), Y=("brass", 5),
             r=("war_red", 5), h=("gunmetal2", 3))
    return s


def g_launcher():
    """Optimus Thumper: a six-shot drum in safety yellow with its rounds
    showing, a hazard-taped tube and a howling mouth."""
    return draw("""
..........a.................
........nYYYYn..............
.......nYYYYYYn.............
.......YYrYYrYY...kk........
.iiiii.YrRrYrRrhhhhhhhhhoo..
kFFFFFhYYrYYrYYHHHHHHYkYkOO.
kFFFFFhkkkkkkkkHHHHHHkYkYOOM
kFFhhFhkkkkkkkkHHHHHHYkYkOOM
kFF....YYrYYrYYHHHHHHkYkYOO.
kk.....YrRrYrRriiiiiiiiioo..
.......YYrYYrYY..kk.........
.......nYYYYYYn..kk.........
........nYYYYnkk.kk.........
.........kk.k...............
.........kk.................
""", "rifle", (10, 2), 7, Y=("opt_yellow", 7), n=("opt_yellow2", 5), r=("dark", 7), R=("brass", 7), F=("opt_iron", 5), H=("opt_iron", 5), h=("opt_iron2", 3),
                i=("opt_iron2", 3), k=("dark", 7), O=("steel", 7), o=("steel2", 5), M=("opt_iron2", 7, "dark", 5))


# ------------------------------------------------------------ rare, crafted


def g_energy():
    """Voidcaster: a relic held together with bone. A black shell, violet
    coils round the core and four claws closing on the charge."""
    return draw("""
.....................jjj......
....v...v..v..v....jjJJJjj....
.vvvvv.NNNNNNNNNN.jJ....jjj...
kNNNNNNNNvvvvvNNNVkVkVk...jj..
kNvvvNNNvzxzxzvNNVkVkVkpx..j..
kNNNNNNNvxzxzxvNNVkVkVkxppx...
kNNNN.NNvzxzxzvNNVkVkVkpx..j..
kNN...NNNvvvvvNNNVkVkVk...jj..
kk......kNNNNNNNN.jJ....jjj...
.......kk.v..v.....jjJJJjj....
.......kk............jjj......
""", "rifle", (8, 2), 5, N=("umbra_black", 5), v=("umbra_violet", 5), V=("umbra_violet", 7), z=("umbra_violet", 7), x=("umbra_seam", 1), p=("umbra_violet", 3),
                k=("gunmetal2", 3), j=("ivory", 3), J=("ivory2", 3))


def g_arc9():
    """Helix Arc-9: a long white charge rifle, a red racing stripe, cyan
    capacitor rings and a forked muzzle."""
    return draw("""
............zzzzzz................
.wwwwwww...ZzZzZzZ................
WWWWWWWWWwwCWCWCWCwwwwwwwwwwwww...
WWrrrrWWWWWCWCWCWCWWWWWWWWWccxccc.
WWWWWWrrrWWCWCWCWCrrrrrrsSSS......
WWh.WWWWrrrCrCrCrCWWWWWWsSSS......
WW...WWWWWWCWCWCWCWWWWWWWWWccxccc.
hh......ww.CwCwCwCwwwwwwwwwwwww...
.........hh.g..ZZ....ww...........
........hh..g..zz.................
........hh........................
""", "rifle", (9, 2), 6, w=("helix_white2", 3), W=("helix_white", 3), C=("helix_cyan", 5), z=("cyan_dim", 1), Z=("helix_cyan", 3), c=("helix_cyan", 3),
                x=("helix_white", 3), r=("war_red", 3), h=("steel2", 3))


def g_scatterhawk():
    """WarTech Scatterhawk: a stubby red carbine with a hawk's head for a
    muzzle, wing plates on the stock and a fat flechette drum."""
    return draw("""
.................rrrrr....
ii.....hhhhhhh..RRRRRRr...
kiii..RRRRRRRRRhRRiiRRRy..
kFiiiiRRIRRRRRRhRRiKRRYYy.
kFFiiRRIIRRRRRRhRRiiRRYYYy
kFFFFRRRRRRRRRRhQQQQQQKKMy
kFFF..QQQQQQQQQhhQQQQQYYy.
kFF....kk..hhhhhh....yyy..
kk....kkg.hGSGSGh.........
......kk..hSGkGSh.........
......kk..hGkkkGh.........
..........hSGkGSh.........
..........hGSGSGh.........
...........hhhhh..........
""", "rifle", (8, 4), 8, F=("war_gun2", 5), G=("gunmetal", 7), S=("steel", 7), k=("dark", 5), h=("gunmetal2", 5), y=("corv_gold", 3), Y=("corv_gold", 5),
                i=("ivory", 7), K=("dark", 7), Q=("war_red2", 5), M=("dark", 3))


def g_maul():
    """Teague's Maul: the Warmaster's twin-drum shotgun. A skull on the
    drums, spikes down the spine and a horned hammer for a muzzle."""
    return draw("""
...................jj..........j.
..........j..j..j..ijj........ji.
j......uuuuuuuuuuu..ijjj...ijjji.
kq....RRRRRRRRRRRRRhhhiiFFFFii...
kQRRRRRRQRRRRQRRRRRHkHkHFRRRRFkk.
kQRRRRRRRRRRRRRRRRRHkHkHFRuuRFMMM
kQRRRRRRQRRRRQRRRRRHHHHHFRuuRFMMM
kQQQQQRRRRRRRRRRRRRhhhhhFRRRRFkk.
kq....uuuuuuuuuuuuu.hh..iFFFFii..
j.......kk.GIIIIIG.....ij..ijji..
.......kk.GIIIIIIIG...jj.....jj..
.......kk.GIKKIKKIG...........j..
.......kk.GIKKIKKIG..............
..........GIIIKIIIG..............
..........GGIKIKIGG..............
...........ggggggg...............
""", "rifle", (8, 5), 10, F=("war_gun", 7), R=("war_red", 5), Q=("war_red2", 5), H=("gunmetal", 5), h=("gunmetal2", 3), u=("corv_gold", 3), G=("corv_gold2", 7),
                g=("corv_gold2", 5), I=("ivory", 7), K=("dark", 7), k=("dark", 5), j=("ivory2", 3), i=("ivory", 3), M=("gunmetal2", 7, "dark", 5),
                q=("war_red2", 3))


def g_reliquary():
    """The Reliquary Lance: a cathedral of a rifle. Ivory and gold ribs round
    an open violet core, a gold wing over the breech and a halo at the tip."""
    return draw("""
.........uu...........................
......uuuUu..........................u
...uuuUUuu.uuuuuuuuuu...............uu
.uuUUuu....i.i.i.i.i...............uu.
uIIIIIIIIIIUzUzUzUzUIuiiuiiuiiuiiuuu..
uIUUUIIIIIIUzxzxzxzUIuiiuiiuiiuiiu....
uIIUIIIIIIIUxzxzxzxUzzzzzzzzzzzzzzzxx.
uIIIII.IIIIUzxzxzxzUIuiiuiiuiiuiiu....
uIIi....iiiUzUzUzUzUIuiiuiiuiiuiiuuu..
uuu......uu.uuuuuuuu...............uu.
.........ii.u.i..i..................uu
........ii...........................u
........uu............................
""", "rifle", (9, 3), 6, I=("helix_white", 5), i=("ivory", 3), u=("corv_gold", 3), U=("corv_gold", 7), z=("umbra_violet", 3), x=("umbra_seam", 1))


GUNS = {
    "maul": g_maul, "reliquary": g_reliquary,
    "pistol": g_pistol, "revolver": g_revolver, "machpistol": g_machpistol,
    "smg": g_smg, "rifle": g_rifle, "shotgun": g_shotgun, "dmr": g_dmr, "lmg": g_lmg, "launcher": g_launcher,
    "energy": g_energy, "caromel": g_caromel, "arc9": g_arc9, "scatterhawk": g_scatterhawk, "leech": g_leech,
}


# ------------------------------------------------------------ placement


def _place(gun, box, origin, ax, ay, az):
    """Sample the gun into a character-space model of size `box`. The gun
    cell (gx, gy, gz) sits at origin + gx*ax + gy*ay + gz*az (fine model
    coordinates, centred in x and y, z from the floor); ax, ay, az are
    orthonormal. Inverse-mapped, nearest cell, so rotations leave no holes."""
    m = V.Model(*box)
    x, y, z = m._grid()
    x, y, z = np.broadcast_arrays(x, y, z)
    d = np.stack([x - origin[0], y - origin[1], z - origin[2]], -1)
    gx = d @ np.array(ax, float)
    gy = d @ np.array(ay, float) + GC + 0.5
    gz = d @ np.array(az, float)
    i, j, k = np.floor(gx).astype(int), np.floor(gy).astype(int), np.floor(gz).astype(int)
    G = gun.g
    ok = (i >= 0) & (i < G.shape[0]) & (j >= 0) & (j < G.shape[1]) & (k >= 0) & (k < G.shape[2])
    out = np.zeros(m.g.shape, np.uint8)
    out[ok] = G[i[ok], j[ok], k[ok]]
    m.g[:] = out
    m.extra["facing"] = "+x"
    return m


def held(key):
    """In your hands. Rifle hold: the butt in the right shoulder pocket
    (body x -1, y -1.5, z 12 in body voxels), the bore along +x at chest
    height. Pistol hold: the grip in both hands held out at arm's length
    (body x 6, z 11)."""
    s = GUNS[key]()
    if s.hold == "pistol":
        origin = (12.0 - s.grip[0], -1.5 + 0.5 - 0.5, 21.0 - s.grip[1])
    else:
        origin = (-3.0, -3.0, 24.0 - s.barrel_z)
    return _place(s, HOLD_BOX, origin, (1, 0, 0), (0, 1, 0), (0, 0, 1))


def back(key):
    """Slung across the back, flat against it: muzzle up over one shoulder,
    butt down at the other hip, the profile facing backwards. The game
    moves it out to lie on what is under it (carry.py)."""
    s = GUNS[key]()
    a = math.radians(52.0)
    # length runs up the back towards the left shoulder (y+), height points
    # out of the back (-x) so the profile lies flat on it
    ax = np.array([0.0, math.cos(a), math.sin(a)])      # gun x (length)
    az = np.array([0.0, -math.sin(a), math.cos(a)])     # gun z (height), in the back plane
    ay = np.cross(az, ax)                                     # gun width out of the back
    centre = np.array([-8.0, 0.0, 22.0])
    mid = np.array([s.L / 2.0, 0.0, s.barrel_z])
    origin = centre - (mid[0] * ax + mid[2] * az)
    return _place(s, BACK_BOX, origin, ax, ay, az)


SIDE_BOX = (56, 46, 52)
SIDE_Y = 9                   # the widest a pack is to either side (suits.py pack())


def side(key, second=False):
    """Strapped upright to the side of a backpack, muzzle up, the sights
    towards the front: what you carry behind you stays in sight, and nothing
    runs through anything. The first gun goes on the left."""
    s = GUNS[key]()
    i, j, k = np.nonzero(s.g)
    sg = -1.0 if second else 1.0
    ax, az = (0.0, 0.0, 1.0), (1.0, 0.0, 0.0)
    ay = (0.0, -1.0, 0.0)
    y = SIDE_Y + (j.max() - GC + 0.5 if sg > 0 else GC - j.min() + 0.5)
    low = min(max(6, round(23 - (i.max() + 1) / 2.0)), 43 - i.max())
    m = _place(s, SIDE_BOX, (-6.0 - (k.max() + 1), sg * y, float(max(low, 4))), ax, ay, az)
    for z in (16, 25):                                          # two straps round it
        g = m.g[:, :, z] != 0
        if not g.any():
            continue
        fat = np.zeros_like(g)
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            fat |= np.roll(g, (dx, dy), (0, 1))
        m.g[:, :, z][fat & ~g & (np.abs(m._grid()[1].reshape(1, -1)) > SIDE_Y)] = M["wood_warm2"]
    return m


def hip(key):
    """A sidearm in the thigh holster: muzzle down along the outside of the
    right thigh, the grip up and forward by the belt."""
    s = GUNS[key]()
    ax = (0.0, 0.0, -1.0)          # muzzle down
    az = (1.0, 0.0, 0.0)           # top of the slide faces forward
    ay = tuple(np.cross(az, ax))
    origin = (-1.0 - s.barrel_z + 2.0, -8.5, 17.0)
    return _place(s, HIP_BOX, origin, ax, ay, az)


def display(key):
    """Lying on its side, profile up: shop cards and item thumbnails."""
    s = GUNS[key]()
    m = V.Model(s.L + 4 + (s.L % 2), s.H + 4 + (s.H % 2), GW + 1)
    x, y, z = m._grid()
    x, y, z = np.broadcast_arrays(x, y, z)
    gx = np.floor(x + s.L / 2.0).astype(int)
    gz = np.floor(y + s.H / 2.0).astype(int)
    gy = np.floor(z - 0.5).astype(int)
    G = s.g
    ok = (gx >= 0) & (gx < G.shape[0]) & (gy >= 0) & (gy < G.shape[1]) & (gz >= 0) & (gz < G.shape[2])
    m.g[ok] = G[gx[ok], gy[ok], gz[ok]]
    m.extra["facing"] = "+x"
    return m


def wall(key):
    """Standing on its butt for the weapon walls: barrel up, the profile in
    the x-z plane facing the room (drawn at scale 0.5)."""
    s = GUNS[key]()
    m = V.Model(s.H + 4 + (s.H % 2), GW + 1, s.L + 2)
    x, y, z = m._grid()
    x, y, z = np.broadcast_arrays(x, y, z)
    gx = np.floor(z).astype(int)
    gz = np.floor(-x + s.H / 2.0).astype(int)
    gy = np.floor(y + GC + 0.5).astype(int)
    G = s.g
    ok = (gx >= 0) & (gx < G.shape[0]) & (gy >= 0) & (gy < G.shape[1]) & (gz >= 0) & (gz < G.shape[2])
    m.g[ok] = G[gx[ok], gy[ok], gz[ok]]
    return m


def _finish(m, name):
    m.extra["fine"] = 0.5          # twice the body's resolution: the game draws it at half scale
    return KR.finish(m, seed=sum(map(ord, name)) % 9973, dapple=0.04, light=0.5, livery=0.0, shade=0.0,
                     keep=("dark", "glass", "ivory", "umbra_black", "war_red"), bump=0.0)


MODELS = {}
for _k, _f in GUNS.items():
    MODELS["vx_gun_" + _k] = (lambda k=_k: _finish(display(k), "d" + k))
    MODELS["vx_int_gun_" + _k] = (lambda k=_k: _finish(wall(k), "w" + k))
    MODELS["vx_chr_gun_" + _k] = (lambda k=_k: _finish(held(k), "h" + k))
    if _f().hold == "pistol":
        MODELS["vx_chr_gunhip_" + _k] = (lambda k=_k: _finish(hip(k), "p" + k))
    else:
        MODELS["vx_chr_gunback_" + _k] = (lambda k=_k: _finish(back(k), "b" + k))
        MODELS["vx_chr_gunside_" + _k] = (lambda k=_k: _finish(side(k), "s" + k))
        MODELS["vx_chr_gunside2_" + _k] = (lambda k=_k: _finish(side(k, True), "t" + k))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        for nn in ([n] if n in MODELS else [k for k in MODELS if k.startswith(n)]):
            m = MODELS[nn]()
            man = m.export(nn, blend=not fast, preview=not fast)
            print(nn, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
