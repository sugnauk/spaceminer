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
  vx_chr_gunback2_<key>  the second big gun, slung the other way (crossed)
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


# ------------------------------------------------------------------ sidearms


def g_pistol():
    """Kessler P9: compact service pistol, gunmetal slide, cyan sight."""
    s = Gun(11, 8, "pistol", grip=(3, 2), barrel_z=6)
    s.box(2, 10, 4, 7, 3, "gunmetal")          # slide
    s.box(2, 10, 6, 7, 1, "steel")             # top strap
    s.box(3, 9, 3, 4, 3, "gunmetal2")          # frame
    s.slant(1, 4, 0, 4, 3, "dark", 0.3)        # grip
    s.box(5, 7, 2, 3, 1, "gunmetal2")          # trigger guard
    s.box(9, 10, 7, 8, 1, "cyan")              # sight
    s.box(10, 11, 5, 6, 1, "dark")             # muzzle
    return s


def g_revolver():
    """Kessler Hammer .50: long-barrelled revolver, brass cylinder, wooden
    grip. Fat in the middle where the cylinder bulges."""
    s = Gun(15, 9, "pistol", grip=(2, 2), barrel_z=6)
    s.box(7, 15, 5, 8, 3, "steel")             # barrel
    s.box(7, 15, 7, 8, 1, "steel2")            # top rib
    s.box(4, 8, 3, 8, 5, "brass")              # cylinder
    s.dots(4, 8, 2, 4, 7, 5, "copper")         # flutes
    s.box(2, 5, 4, 8, 3, "gunmetal")           # frame
    s.slant(0, 3, 0, 5, 3, "rusty", 0.35)      # wooden grip
    s.box(1, 2, 8, 9, 1, "gunmetal2")          # hammer
    s.box(14, 15, 8, 9, 1, "lamp_amber")       # front bead
    return s


def g_machpistol():
    """Optimus Wasp: boxy burst machine pistol in safety yellow, long mag
    under the grip and a stub fore-grip."""
    s = Gun(13, 11, "pistol", grip=(4, 4), barrel_z=8)
    s.box(2, 12, 6, 10, 3, "opt_yellow")       # body
    s.box(2, 12, 9, 10, 1, "hazard_k")         # top stripe
    s.box(12, 13, 7, 9, 1, "dark")             # muzzle
    s.box(3, 6, 0, 6, 3, "hazard_k")           # long mag (also the grip)
    s.box(3, 6, 0, 1, 3, "opt_yellow")
    s.box(8, 10, 3, 6, 1, "opt_iron")          # stub fore-grip
    s.box(0, 2, 7, 9, 1, "opt_iron")           # rear cap
    s.box(6, 7, 10, 11, 1, "lamp_amber")       # sight
    return s


# ------------------------------------------------------------- primaries


def g_smg():
    """Hornet SMG: skeletal folding stock, compact receiver with an orange
    band, vented shroud, straight mag, red-dot sight."""
    s = Gun(19, 10, "rifle", grip=(6, 2), barrel_z=6)
    s.box(0, 5, 7, 8, 1, "steel")              # wire stock, top bar
    s.box(0, 5, 4, 5, 1, "steel")              # bottom bar
    s.box(0, 1, 4, 8, 3, "dark")               # butt plate
    s.box(5, 14, 4, 8, 3, "gunmetal2")         # receiver
    s.box(9, 13, 7, 8, 3, "orange")            # livery band
    s.box(14, 19, 5, 7, 3, "dark")             # shroud
    s.dots(15, 19, 2, 5, 7, 3, "gunmetal")
    s.box(18, 19, 5, 6, 1, "steel")            # muzzle
    s.box(10, 12, 0, 4, 3, "gunmetal")         # straight mag
    s.slant(5, 7, 1, 4, 3, "dark", 0.3)        # grip
    s.box(9, 11, 8, 9, 3, "dark")              # red-dot housing
    s.box(9, 10, 9, 10, 1, "lamp_red")
    return s


def g_rifle():
    """Lancer assault rifle: olive furniture, gunmetal receiver, curved
    magazine, carry optic, muzzle brake. The long all-rounder."""
    s = Gun(29, 11, "rifle", grip=(9, 2), barrel_z=6)
    s.box(0, 7, 4, 8, 3, "olive")              # stock
    s.box(0, 1, 3, 8, 3, "dark")               # butt pad
    s.box(2, 6, 4, 5, 3, "olive2")
    s.box(7, 17, 4, 9, 3, "gunmetal")          # receiver
    s.box(17, 24, 5, 8, 3, "olive")            # handguard
    s.dots(18, 24, 2, 7, 8, 3, "olive2")       # rail slots
    s.box(24, 29, 6, 7, 1, "steel")            # barrel
    s.box(27, 29, 5, 8, 3, "gunmetal2")        # muzzle brake
    s.slant(12, 15, 0, 4, 3, "dark", 0.55)     # curved mag
    s.slant(8, 10, 1, 4, 3, "gunmetal2", 0.3)  # grip
    s.box(10, 15, 9, 11, 3, "dark")            # optic
    s.box(14, 15, 9, 11, 1, "glass")
    s.box(10, 11, 10, 11, 1, "lamp_amber")
    return s


def g_shotgun():
    """Breacher pump shotgun: chunky dark receiver, a fat bore over the
    tube magazine, a ribbed brass pump and red shells on the side saddle.
    Shorter, much thicker than the rifle."""
    s = Gun(26, 10, "rifle", grip=(9, 2), barrel_z=7)
    s.box(0, 7, 3, 8, 3, "rusty")              # wooden stock
    s.box(0, 1, 2, 8, 3, "dark")
    s.box(7, 14, 4, 9, 5, "dark")              # receiver (wide)
    s.dots(8, 13, 2, 5, 6, 5, "red")           # side-saddle shells
    s.box(14, 26, 6, 9, 3, "steel2")           # fat barrel
    s.box(25, 26, 7, 8, 1, "dark")             # bore
    s.box(14, 24, 3, 6, 3, "gunmetal")         # tube magazine
    s.box(15, 21, 2, 7, 5, "brass")            # pump
    s.dots(15, 21, 2, 2, 7, 5, "copper")       # ribs
    s.slant(8, 10, 1, 4, 3, "rusty", 0.3)      # grip
    s.box(24, 25, 9, 10, 1, "lamp_amber")      # bead
    return s


def g_dmr():
    """Corvane Longshot marksman rifle: navy thumbhole stock, long fluted
    barrel with a suppressor, a big scope and a folded bipod. The longest,
    slimmest gun."""
    s = Gun(37, 12, "rifle", grip=(10, 2), barrel_z=6)
    s.box(0, 9, 3, 8, 3, "corv_navy")          # thumbhole stock
    s.cut(3, 6, 5, 6)
    s.box(0, 1, 2, 8, 3, "dark")
    s.box(9, 18, 4, 8, 3, "corv_navy2")        # receiver
    s.box(9, 18, 7, 8, 1, "corv_gold")
    s.box(18, 37, 6, 7, 1, "steel")            # barrel
    s.dots(19, 30, 3, 6, 7, 1, "steel2")       # fluting
    s.box(31, 37, 5, 8, 3, "dark")             # suppressor
    s.box(10, 21, 9, 11, 3, "dark")            # scope
    s.box(9, 11, 9, 12, 3, "gunmetal2")        # eyepiece
    s.box(20, 22, 9, 12, 3, "gunmetal2")       # objective bell
    s.box(21, 22, 10, 11, 1, "glass")
    s.box(13, 16, 1, 4, 3, "corv_navy2")       # small box mag
    s.slant(10, 12, 1, 4, 3, "gunmetal2", 0.3)
    s.box(22, 29, 5, 6, 3, "steel2")           # folded bipod
    return s


def g_lmg():
    """WarTech Mauler LMG: a heavy receiver with a carry handle, a red ammo
    box hanging off the left side, a brass belt, a vented heat shroud and a
    deployed bipod. The bulkiest gun."""
    s = Gun(31, 13, "rifle", grip=(8, 2), barrel_z=7)
    s.box(0, 6, 4, 9, 3, "war_gun2")           # stock
    s.box(0, 1, 3, 9, 3, "dark")
    s.box(6, 18, 4, 11, 5, "war_gun")          # receiver
    s.box(10, 16, 12, 13, 1, "war_gun2")       # carry handle
    s.box(10, 11, 11, 12, 1, "war_gun2")
    s.box(15, 16, 11, 12, 1, "war_gun2")
    s.box(10, 16, 0, 6, 7, "war_red", y=1)     # ammo box (sticks out left)
    s.box(11, 15, 5, 6, 7, "war_red2", y=1)
    s.box(16, 17, 4, 7, 3, "brass")            # belt
    s.box(18, 27, 5, 10, 5, "gunmetal2")       # heat shroud
    s.dots(19, 27, 2, 6, 9, 5, "dark")
    s.box(18, 31, 7, 8, 1, "steel")            # barrel
    s.box(29, 31, 6, 9, 3, "gunmetal")         # flash hider
    s.box(24, 25, 0, 6, 5, "steel2")           # bipod legs
    s.slant(7, 9, 1, 4, 3, "dark", 0.3)        # grip
    return s


def g_launcher():
    """Optimus Thumper grenade launcher: a big six-round revolving drum in
    safety yellow, a fat tube with a hazard band, two grips."""
    s = Gun(25, 13, "rifle", grip=(8, 0), barrel_z=7)
    s.box(0, 7, 5, 9, 3, "opt_iron")           # stock
    s.box(0, 1, 4, 9, 3, "dark")
    s.box(7, 14, 2, 12, 9, "opt_yellow")       # drum
    s.dots(7, 14, 2, 2, 12, 9, "opt_yellow2")
    s.box(7, 14, 6, 8, 9, "hazard_k")          # drum band
    s.box(13, 25, 4, 10, 5, "opt_iron")        # tube
    s.box(13, 25, 5, 9, 7, "opt_iron2")
    s.box(21, 23, 4, 10, 7, "hazard")          # hazard band
    s.box(21, 23, 4, 10, 7, "hazard", only_solid=True)
    s.box(24, 25, 6, 8, 3, "dark")             # bore
    s.box(8, 10, 0, 3, 3, "dark")              # grip
    s.box(16, 18, 0, 4, 3, "dark")             # fore-grip
    s.box(10, 12, 12, 13, 1, "lamp_amber")     # sight
    return s


# ------------------------------------------------------------ rare, crafted


def g_energy():
    """Voidcaster: a relic plasma gun, black and sleek, violet coils round
    the barrel and two emitter prongs at the muzzle."""
    s = Gun(27, 11, "rifle", grip=(9, 2), barrel_z=6)
    s.box(0, 8, 4, 8, 3, "umbra_black")        # stock
    s.box(8, 17, 4, 9, 3, "umbra_black2")      # body
    s.box(10, 16, 6, 7, 5, "umbra_violet")     # power cell
    s.box(17, 23, 5, 8, 3, "dark")             # barrel core
    s.dots(17, 23, 2, 4, 9, 5, "umbra_seam")   # coils
    s.box(23, 27, 8, 9, 1, "steel")            # emitter prongs
    s.box(23, 27, 4, 5, 1, "steel")
    s.box(24, 26, 6, 7, 1, "plasma")
    s.slant(9, 11, 1, 4, 3, "dark", 0.3)
    s.box(11, 15, 9, 10, 1, "umbra_violet")    # spine glow
    return s


def g_caromel():
    """Corvane Caromel ricochet pistol: copper-plated, angled deflector fins
    over the barrel."""
    s = Gun(13, 9, "pistol", grip=(3, 2), barrel_z=6)
    s.box(2, 12, 4, 7, 3, "copper")
    s.box(2, 12, 6, 7, 1, "corv_gold")
    s.slant(1, 4, 0, 4, 3, "corv_navy", 0.3)
    s.dots(6, 12, 2, 7, 9, 3, "corv_gold2")    # deflector fins
    s.box(12, 13, 5, 6, 1, "lamp_amber")
    return s


def g_arc9():
    """Helix Arc-9 charge rifle: long white body, cyan capacitor rings that
    glow when charged, a forked muzzle."""
    s = Gun(33, 11, "rifle", grip=(10, 2), barrel_z=6)
    s.box(0, 9, 4, 8, 3, "helix_white")
    s.box(0, 1, 3, 8, 3, "steel2")
    s.box(9, 20, 4, 9, 3, "helix_white2")
    s.dots(11, 19, 2, 4, 9, 5, "helix_cyan")   # capacitor rings
    s.box(20, 33, 6, 7, 1, "steel")
    s.box(20, 29, 5, 8, 3, "helix_white")
    s.box(29, 33, 8, 9, 1, "helix_glow")       # forked muzzle
    s.box(29, 33, 4, 5, 1, "helix_glow")
    s.slant(10, 12, 1, 4, 3, "steel2", 0.3)
    s.box(12, 18, 9, 10, 1, "helix_glow")
    return s


def g_scatterhawk():
    """WarTech Scatterhawk flechette carbine: stubby, red, a fat flechette
    drum under the receiver."""
    s = Gun(23, 11, "rifle", grip=(8, 2), barrel_z=7)
    s.box(0, 6, 4, 9, 3, "war_gun2")
    s.box(6, 16, 5, 10, 5, "war_red")
    s.box(6, 16, 9, 10, 1, "war_gun")
    s.box(10, 16, 0, 5, 7, "gunmetal2")        # flechette drum
    s.box(11, 15, 1, 4, 9, "war_red2")
    s.box(16, 23, 6, 9, 3, "gunmetal")
    s.box(21, 23, 5, 10, 5, "war_red2")        # flared muzzle
    s.slant(7, 9, 1, 5, 3, "dark", 0.3)
    return s


def g_leech():
    """Umbra Leech: a black SMG with violet seams and a glowing vial on the
    side that fills as it drains."""
    s = Gun(19, 10, "rifle", grip=(6, 2), barrel_z=6)
    s.box(0, 5, 4, 8, 3, "umbra_black2")
    s.box(5, 14, 4, 8, 3, "umbra_black")
    s.box(5, 14, 7, 8, 1, "umbra_seam")
    s.box(8, 12, 5, 7, 5, "umbra_violet")      # vial
    s.box(14, 19, 5, 7, 3, "dark")
    s.box(10, 12, 0, 4, 3, "umbra_black2")
    s.slant(5, 7, 1, 4, 3, "dark", 0.3)
    return s


def g_maul():
    """Teague's Maul: a brutal twin-drum shotgun in clan red and brass, with a
    hammer head for a muzzle brake."""
    s = Gun(31, 14, "rifle", grip=(9, 3), barrel_z=9)
    s.box(0, 7, 6, 11, 3, "war_gun2")
    s.box(0, 2, 5, 12, 5, "war_red2")          # butt plate
    s.box(7, 19, 7, 12, 5, "war_red")
    s.box(7, 19, 11, 12, 3, "war_gun")
    s.box(9, 17, 12, 13, 1, "corv_gold")       # brass rib
    s.box(11, 17, 1, 7, 9, "gunmetal2")        # twin drums, side by side
    s.box(12, 16, 2, 6, 11, "corv_gold2")
    s.box(12, 16, 0, 1, 7, "dark")
    s.box(19, 28, 8, 11, 5, "gunmetal")
    s.dots(20, 27, 2, 10, 11, 3, "lamp_amber") # heat slots
    s.box(26, 31, 6, 13, 7, "war_gun")         # the hammer head
    s.box(27, 30, 7, 12, 9, "war_red2")
    s.box(30, 31, 8, 11, 5, "dark")
    s.slant(8, 10, 2, 7, 3, "dark", 0.3)
    return s


def g_reliquary():
    """The Reliquary Lance: a long ivory and gold relic rifle around an open
    violet core."""
    s = Gun(37, 13, "rifle", grip=(10, 3), barrel_z=8)
    s.box(0, 9, 5, 10, 3, "helix_white")
    s.box(0, 1, 4, 11, 3, "corv_gold")
    s.box(3, 7, 7, 8, 5, "corv_gold2")
    s.box(9, 21, 5, 11, 3, "helix_white2")
    s.box(12, 20, 7, 10, 5, "umbra_violet")    # the core, open on both sides
    s.dots(12, 21, 4, 5, 11, 5, "corv_gold")   # ribs that hold it
    s.box(13, 19, 11, 12, 1, "umbra_violet")
    s.box(21, 37, 8, 9, 1, "umbra_violet")     # the beam channel
    s.box(21, 35, 9, 10, 3, "helix_white")     # two rails
    s.box(21, 33, 7, 8, 3, "helix_white")
    s.dots(24, 34, 4, 7, 10, 5, "corv_gold2")
    s.box(35, 37, 10, 12, 1, "corv_gold")
    s.slant(10, 12, 1, 5, 3, "steel2", 0.3)
    return s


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


def back(key, second=False):
    """Slung across the back, flat against it: muzzle up over one shoulder,
    butt down at the other hip, the profile facing backwards. A second big
    gun crosses it the other way."""
    s = GUNS[key]()
    a = math.radians(52.0)
    sgn = -1.0 if second else 1.0
    # length runs up the back towards the left shoulder (y+), height points
    # out of the back (-x) so the profile lies flat on it
    ax = np.array([0.0, sgn * math.cos(a), math.sin(a)])      # gun x (length)
    az = np.array([0.0, -sgn * math.sin(a), math.cos(a)])     # gun z (height), in the back plane
    ay = np.cross(az, ax)                                     # gun width out of the back
    centre = np.array([-8.0 - (2.0 if second else 0.0), 0.0, 22.0])
    mid = np.array([s.L / 2.0, 0.0, s.barrel_z])
    origin = centre - (mid[0] * ax + mid[2] * az)
    return _place(s, BACK_BOX, origin, ax, ay, az)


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
    return KR.finish(m, seed=sum(map(ord, name)) % 9973, dapple=0.12, light=0.45, livery=0.2, shade=0.4,
                     keep=("dark", "glass"), bump=0.0)


MODELS = {}
for _k, _f in GUNS.items():
    MODELS["vx_gun_" + _k] = (lambda k=_k: _finish(display(k), "d" + k))
    MODELS["vx_int_gun_" + _k] = (lambda k=_k: _finish(wall(k), "w" + k))
    MODELS["vx_chr_gun_" + _k] = (lambda k=_k: _finish(held(k), "h" + k))
    if _f().hold == "pistol":
        MODELS["vx_chr_gunhip_" + _k] = (lambda k=_k: _finish(hip(k), "p" + k))
    else:
        MODELS["vx_chr_gunback_" + _k] = (lambda k=_k: _finish(back(k), "b" + k))
        MODELS["vx_chr_gunback2_" + _k] = (lambda k=_k: _finish(back(k, True), "c" + k))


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
