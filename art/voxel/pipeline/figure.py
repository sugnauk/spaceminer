"""Galaxy at Large: THE FIGURE. One shared human shape that every person,
suit, outfit and on-foot enemy is built on, so clothes and armour always sit
on the same shoulders, waist, arms and boots.

Fine voxels (half a body voxel; the manifest's "fine": 0.5), feet at z = 0,
facing +x, y left. Standing landmarks:
  boots  z 0..4, shins to 8, knees 8..10, thighs to 14
  hips   z 13..16 (y +-5), waist to 20 (y +-5), chest 20..27 (y +-6)
  arms   y +-6..9 from the shoulder (z 26) past the elbow (19) to the
         glove (10..13)
  head   x, y -4..4, z 28..38 (heads.py, twice as fine again)

Limbs carry their own coordinates, so one rule paints a boot cuff or a
gauntlet in every pose:
  Q  height along the limb as if standing (legs 0..14, arms 10..26)
  U  forward of the limb's middle (the knee side, the back of the hand)
  W  outward, away from the body

    f = figure("walk0")
    for l in f.legs:
        m.g[l.band(6, 8, g=1)] = M["rust"]         # a cuff round the shin
        m.g[l.band(8, 11, g=1, u0=1)] = M["steel"] # a knee cap

suits.py (armour), looks.py (clothes) and characters.py (body, enemies) all
draw on it.
"""
import functools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

M = V.M
SX, SY, SZ = 36, 32, 52
FAR = 99.0

LEG_POSES = ("idle", "walk0", "walk0h", "walk1", "walk1h", "climb0", "climb1", "sit")
# A gun in your hands: a pistol out in both, a long gun at the shoulder; then
# the same two lowered, the muzzle down, for when you aren't aiming.
GUN_ARMS = ("aim", "rifle", "lowp", "low")
ARM_POSES = LEG_POSES + GUN_ARMS
# Down a flight of stairs, two treads a step (onfoot/gait.gd plays them).
# 0 is the left foot's step, 1 the right's: p, that leg swings past the one
# you stand on; r, it reaches down as the other knee bends; then it lands,
# the other heel still up on the tread behind. The arms are the walk's.
DOWN_POSES = tuple("down%d%s" % (s, k) for s in (0, 1) for k in ("p", "r", ""))
DOWN_LEGS = {                                    # (leading leg, the other)
    "p": ([(14, 0, 14), (9, 3.5, 10.5), (8, 3.5, 9.5), (0, 1, 4)], [(14, 0, 14), (9, 0.5, 9), (4, 0, 4), (0, 0, 0)]),
    "r": ([(14, 0, 14), (9, 4, 10.5), (4, 5, 6), (0, 5, 2)], [(14, 0, 14), (9, 4, 10.5), (8, 4, 9.5), (0, -1, 4)]),
    "": ([(14, 0, 14), (9, 3, 9.5), (4, 4.5, 4), (0, 5, 0)], [(14, 0, 14), (9, 4, 11.5), (8, 4, 10.5), (0, -2, 6)]),
}
# What people do with their hands (actions.py builds them, onfoot/acts.gd
# plays them). On one knee: working at something low, hands tied behind,
# hands on the head. On your feet: at a panel, a strike or a throw (drawn
# back, then through), something to the neck or mouth, a hand at the belt for
# a magazine (a long gun, then a pistol).
ACT_LEGS = ("kneel", "slide")
LOW_ARMS = ("work0", "work1", "bound", "up")
# Arm wrestling: the right hand from pinned (0) over level (2) to pinning them (4).
WREST = ("wrest0", "wrest1", "wrest2", "wrest3", "wrest4")
ACT_ARMS = LOW_ARMS + ("type0", "type1", "swing0", "swing1", "heal", "load", "loadp") + WREST
# How people who aren't fighting stand about (folk.py builds them,
# onfoot/folk.gd plays them): talking with the hands, arms folded, hands on
# hips, a mug in the right hand, a slate in the left, a wave, showing you
# something, a box in both arms, hands clasped, elbows on a rail, food from a
# box, a bag in one hand; a broom pushed left and right, a torch held out, and
# the two wands that bring a ship in (up, and in towards you); a spade lifted
# and driven in, a hammer up and down, hands at something overhead; a cloth rubbed to
# and fro, a watering can, a hand of cards (held, and one laid down); a lute
# strummed down and up, slow exercise (hands before you, out wide, overhead), a
# slate held up to take a picture, a brush at an easel.
FOLK_ARMS = ("talk0", "talk1", "fold", "hips", "drink0", "drink1", "slate0", "slate1", "wave0", "wave1", "point", "carry", "clasp", "lean",
             "eat0", "eat1", "bag", "sweep0", "sweep1", "torch", "sign0", "sign1",
             # a shopkeeper's moods (folk.py MOOD) and what they do at the counter (CRAFT)
             "cheer", "hup", "clap0", "clap1", "pump0", "pump1", "thump", "shrug", "salute",
             "clean0", "clean1", "polish0", "polish1", "stir0", "stir1", "wipe0", "wipe1", "tinker0", "tinker1", "mix0", "mix1",
             "dig0", "dig1", "hammer0", "hammer1", "reach0", "reach1",
             # chores and cards (folk.py CHORES)
             "rub0", "rub1", "water", "cards0", "cards1",
             # pastimes (folk.py PASTIMES)
             "strum0", "strum1", "ease0", "ease1", "ease2", "photo", "brush0", "brush1")
CRAFT_ARMS = ("clean", "polish", "stir", "wipe", "tinker", "mix")
CRAFT_UP = 3                     # how much higher than drawn below (folk.py _held too)
LOW = ("sit",) + ACT_LEGS + LOW_ARMS             # everything above the hips is lower
SIT_DROP = 6                     # seated, everything above the hips sits lower

_x = np.arange(SX) + 0.5 - SX / 2.0
_y = np.arange(SY) + 0.5 - SY / 2.0
_z = np.arange(SZ) + 0.5
X, Y, Z = np.meshgrid(_x, _y, _z, indexing="ij")


def model():
    m = V.Model(SX, SY, SZ)
    m.extra["facing"] = "+x"
    m.extra["fine"] = 0.5
    return m


def _snap(c, hw):
    """The middle nearest c that puts the edges c +- hw on whole voxels."""
    return np.floor(c - hw + 0.5) + hw


class Limb:
    """A chain of joints [(q, x, y, z, hu, hw)]: q the standing height at
    the joint, hu / hw the half depth and half width there."""

    def __init__(self, side, joints, front_up=False):
        self.side = side
        best = np.full(X.shape, FAR)
        self.Q, self.U, self.W = (np.full(X.shape, FAR) for _ in range(3))
        self.hu, self.hw = np.ones(X.shape), np.ones(X.shape)
        n = len(joints) - 1
        for i in range(n):
            q0, x0, y0, z0, u0, w0 = joints[i]
            q1, x1, y1, z1, u1, w1 = joints[i + 1]
            up = abs(z1 - z0) >= abs(x1 - x0)
            t = (Z - z0) / (z1 - z0) if up else (X - x0) / (x1 - x0)
            slack = 1.6 / max(abs(z1 - z0) if up else abs(x1 - x0), 1.0)
            lo, hi = (-0.01 if i == 0 else -slack), (1.01 if i == n - 1 else 1 + slack)
            tc = np.clip(t, 0.0, 1.0)
            hu = np.where(tc < 0.5, u0, u1)
            hw = np.where(tc < 0.5, w0, w1)
            cy = _snap(y0 + (y1 - y0) * tc, hw)
            if up:
                U = X - _snap(x0 + (x1 - x0) * tc, hu)
            else:
                U = Z - _snap(z0 + (z1 - z0) * tc, hu)
            W = (Y - cy) * side
            over = np.maximum(np.maximum(-t, t - 1.0), 0.0) * 4.0
            d = np.maximum(np.abs(U) - hu, np.abs(W) - hw) + over
            sel = (t >= lo) & (t <= hi) & (d < best)
            best[sel] = d[sel]
            for (a, b) in ((self.Q, q0 + (q1 - q0) * tc), (self.U, U), (self.W, W), (self.hu, hu), (self.hw, hw)):
                a[sel] = b[sel]
        self.toe = None

    def band(self, q0, q1, g=0, u0=-FAR, u1=FAR, w0=-FAR, w1=FAR, corner=True):
        """Cells of the limb between standing heights q0 and q1, grown by g
        voxels all round, limited to a side (u: front, w: outward).
        corner: knock the long edges off, so limbs read round."""
        a, b = np.abs(self.U) - self.hu, np.abs(self.W) - self.hw
        s = (self.Q > q0) & (self.Q < q1) & (a < g) & (b < g)
        if corner:
            s &= ~((a > g - 1) & (b > g - 1))
        return s & (self.U > u0) & (self.U < u1) & (self.W > w0) & (self.W < w1)


class Figure:
    def __init__(self, pose):
        self.pose = pose
        self.sit = pose in LOW
        self.drop = SIT_DROP if self.sit else 0
        self.legs = self._legs(pose)
        self.arms = self._arms(pose)

    # ---------------------------------------------------------- legs
    def _legs(self, pose):
        out = []
        if pose in LOW_ARMS:
            pose = "kneel"
        for side in (1, -1):
            y = 3.5 * side
            raised = pose == ("climb0" if side > 0 else "climb1")
            if pose == "sit":
                j = [(14, -1, y, 8, 2, 2.5), (9, 8, y, 8, 2, 2.5), (8, 9, y, 7, 2, 2.5), (0, 9, y, 0, 2, 2.5)]
            elif pose == "kneel" and side > 0:
                j = [(14, -1, y, 8, 2, 2.5), (9, 6, y, 8, 2, 2.5), (8, 7, y, 7, 2, 2.5), (0, 7, y, 0, 2, 2.5)]
            elif pose == "kneel":
                j = [(14, 0, y, 9, 3, 2.5), (9, 0, y, 3, 2, 2.5), (8, -1, y, 2, 2, 2.5), (0, -9, y, 2, 2, 2.5)]
            elif pose == "slide" and side > 0:        # drawn upright; tumble.gd leans all of it back until the leading leg lies along the floor
                j = [(14, -1, y, 8, 2.5, 2.5), (9, 4, y, 6, 2, 2.5), (8, 5, y, 5.5, 2, 2.5), (0, 12, y, 1, 2, 2.5)]
            elif pose == "slide":                     # and the other with its knee up
                j = [(14, -1, y, 8, 2.5, 2.5), (9, 7, y, 9, 2, 2.5), (8, 8, y, 8, 2, 2.5), (0, 5, y, 1, 2, 2.5)]
            elif pose in DOWN_POSES:
                lead = (side > 0) == (pose[4] == "0")
                j = [(q, x, y, z, 3 if q == 14 else 2, 2.5) for (q, x, z) in DOWN_LEGS[pose[5:]][0 if lead else 1]]
            elif raised:
                j = [(14, 0, y, 15, 2, 2.5), (9, 6, y, 16, 2, 2.5), (8, 6, y, 15, 2, 2.5), (0, 6, y, 6, 2, 2.5)]
            else:
                f = {"walk0": 1.0, "walk0h": 0.5, "walk1": -1.0, "walk1h": -0.5}.get(pose, 0.0) * side
                lift = 1.0 if f < -0.4 else 0.0
                j = [(14, 0, y, 14, 3, 2.5), (9, 1.8 * f + 0.5 * abs(f), y, 9, 2, 2.5), (4, 3.4 * f, y, 4, 2, 2.5), (0, 4.0 * f, y, lift, 2, 2.5)]
            l = Limb(side, j)
            fx, fz = j[-1][1], (0 if pose in ACT_LEGS else j[-1][3])
            l.foot = (_snap(fx, 2), y, fz)
            out.append(l)
        return out

    def boot(self, l, g=0, toe=2, h=4):
        """The foot: a block round the ankle with a toe out in front."""
        x, y, z = l.foot
        a = (X > x - 2 - g) & (X < x + 2 + toe + (g > 0)) & (np.abs(Y - y) < 2.5 + g) & (Z > z)
        s = a & (Z < z + h) & ~((X > x + 2 + g) & (Z > z + 2 + (g > 0)))
        s &= ~((X > x + 1 + toe + (g > 0)) & (np.abs(Y - y) > 1.5 + g))
        s &= ~((X < x - 1 - g) & (np.abs(Y - y) > 1.5 + g))
        return s & self.gap()

    def gap(self):
        """Keep daylight between the legs."""
        return np.abs(Y) > (0.0 if self.pose.startswith(("climb", "down")) else 1.0)

    # ---------------------------------------------------------- arms
    def _arms(self, pose):
        out = []
        for side in (1, -1):
            y = 7.5 * side
            dz = -float(self.drop)
            if pose in ACT_ARMS + FOLK_ARMS:
                j = self._act_arm(pose, side)
            elif pose == "sit" or pose in ACT_LEGS:
                j = [(26, 0, y, 20, 2, 1.5), (19, 0, y, 13, 2, 1.5), (10, 9, y, 11, 1.5, 1.5)]
            elif pose == "aim":
                j = [(26, 0, y, 25, 2, 1.5), (19, 4, 6.5 * side, 22, 2, 1.5), (10, 14, 1.5 * side, 22, 1.5, 1.5)]
            elif pose == "lowp":
                j = [(26, 0, y, 26, 2, 1.5), (19, 1, 7.5 * side, 18, 2, 1.5), (10, 11, 1.5 * side, 16, 1.5, 1.5)]
            elif pose == "rifle" and side < 0:
                j = [(26, 0, y, 26, 2, 1.5), (19, 0.5, -8.5, 18.5, 2, 1.5), (10, 11, -5.5, 20.5, 1.5, 1.5)]
            elif pose == "rifle":
                j = [(26, 0, y, 26, 2, 1.5), (19, 5, 6.5, 19.5, 2, 1.5), (10, 18, -4.5, 21.5, 1.5, 1.5)]
            elif pose == "low" and side < 0:
                j = [(26, 0, y, 26, 2, 1.5), (19, -0.5, -8.5, 18.5, 2, 1.5), (10, 9, -5.5, 17.5, 1.5, 1.5)]
            elif pose == "low":
                j = [(26, 0, y, 26, 2, 1.5), (19, 4, 7.5, 18, 2, 1.5), (10, 16, -1.5, 14.5, 1.5, 1.5)]
            else:
                a = {"walk0": -3.0, "walk0h": -1.5, "walk1": 3.0, "walk1h": 1.5, "climb0": -3.0, "climb1": 3.0,
                     "down0r": -1.5, "down0": -3.0, "down1r": 1.5, "down1": 3.0}.get(pose, 0.0) * side
                j = [(26, 0, y, 26, 2, 1.5), (19, a * 0.45 - 0.4, y, 19, 2, 1.5), (10, a * 1.25 + 1.0, y, 10 + abs(a) * 0.2, 2, 1.5)]
            l = Limb(side, j)
            l.up = pose in GUN_ARMS + ("type0", "type1", "heal", "load", "loadp")
            out.append(l)
        return out

    @staticmethod
    def _act_arm(pose, side):
        """Shoulder, elbow and hand of one arm (side 1 is the left)."""
        def arm(elbow, hand, z=26):
            return [(26, 0, 7.5 * side, z, 2, 1.5), (19, elbow[0], elbow[1] * side, elbow[2], 2, 1.5),
                    (10, hand[0], hand[1] * side, hand[2], 1.5, 1.5)]
        beat = (side > 0) == pose.endswith("0")           # the hand that is up this beat
        if pose in ("work0", "work1"):
            return arm((3, 7.5, 14), (12, 3, 11) if beat else (10, 3, 7), 20)
        if pose == "bound":
            return arm((-3, 7.5, 14), (-6, 1.5, 9), 20)
        if pose == "up":
            return arm((1, 10.5, 24), (-1, 5.5, 31), 20)
        if pose in ("type0", "type1"):
            return arm((3, 7.5, 19), (12, 3, 23) if beat else (12, 3.5, 20))
        if pose == "swing0":
            return arm((4, 8, 20), (11, 3, 23)) if side > 0 else arm((-4, 9.5, 29), (-3, 8.5, 38))
        if pose == "swing1":
            return arm((-3, 8, 19), (-5, 7.5, 12)) if side > 0 else arm((5, 6.5, 24), (15, 1.5, 21))
        if pose in WREST:                                  # elbow on the table, the hand over its middle
            if side > 0:
                return arm((1, 10, 19.5), (6.5, 11, 25))
            y, z = {"0": (8, 22.5), "1": (4.5, 26.5), "2": (0, 28.5), "3": (-4.5, 26.5), "4": (-8, 22.5)}[pose[-1]]
            return arm((10, 4, 20.5), (15, y, z))
        if pose == "heal":
            return arm((0, 7.5, 19), (2, 7.5, 10)) if side > 0 else arm((4, 9.5, 21), (6, 3.5, 28))
        rest = arm((-0.4, 7.5, 19), (1.0, 7.5, 10))
        if pose == "talk0":
            return arm((1, 8, 18), (8, 6, 17)) if side > 0 else arm((3, 8.5, 19), (9, 7.5, 24))
        if pose == "talk1":
            return arm((3, 9, 19), (8, 10, 23)) if side > 0 else arm((2, 8.5, 18), (9, 6, 19))
        if pose == "fold":
            return arm((3, 8.5, 18), (6, -2.5, 21)) if side > 0 else arm((3, 8.5, 18), (7, -2.5, 18.5))
        if pose == "hips":
            return arm((-2, 12, 19), (1.5, 7, 15))
        if pose in ("drink0", "drink1"):
            return rest if side > 0 else (arm((2, 8, 18), (9, 4.5, 19)) if pose == "drink0" else arm((4, 9.5, 21), (7, 3.5, 27)))
        if pose in ("slate0", "slate1"):
            return arm((2, 7.5, 18), (9, 3.5, 18)) if side > 0 else arm((2, 8, 19), (9, 0.5, 23) if pose == "slate0" else (10, 2.5, 21))
        if pose in ("wave0", "wave1"):
            return rest if side > 0 else arm((1, 11, 27), (1.5, 9 if pose == "wave0" else 14, 36))
        if pose == "point":
            return rest if side > 0 else arm((6, 8, 25), (15, 7.5, 24))
        if pose == "carry":
            return arm((2, 8.5, 17), (9, 6, 16))
        if pose == "clasp":
            return arm((1, 8, 18), (7, 1, 16))
        if pose == "lean":
            return arm((4, 8.5, 20), (12, 5, 19))
        if pose in ("eat0", "eat1"):
            return arm((2, 7.5, 18), (8, 2.5, 19)) if side > 0 else (arm((2, 8, 19), (9, 1.5, 23)) if pose == "eat0" else arm((4, 9.5, 21), (7, 2.5, 28)))
        if pose == "bag":
            return rest if side > 0 else arm((-0.4, 8.5, 19), (1.0, 9, 10.5))
        if pose in ("sweep0", "sweep1"):
            s = 1.5 if pose == "sweep0" else -1.5                  # the lower hand follows the broom across
            return arm((1, 9, 20), (6, 2, 22)) if side > 0 else arm((3, 8, 17.5), (10, 1.5 - s, 14))
        if pose == "dig0":                                         # the spade comes up with its load
            return arm((1, 8.5, 19), (4, 2.5, 22)) if side > 0 else arm((3, 8, 18), (11, 1, 17))
        if pose == "dig1":
            return arm((2, 8.5, 19), (8, 2, 20)) if side > 0 else arm((4, 7.5, 17), (10, 0.5, 12.5))
        if pose == "hammer0":
            return arm((2, 8, 17), (9, 4, 14)) if side > 0 else arm((0, 11, 27), (0, 8, 35.5))
        if pose == "hammer1":
            return arm((2, 8, 17), (9, 4, 14)) if side > 0 else arm((5, 8, 21), (12, 3.5, 18))
        if pose in ("reach0", "reach1"):
            return arm((4, 9, 26), (8, 5, 34) if beat else (10, 6.5, 30))
        if pose in ("rub0", "rub1"):
            return arm((1, 9, 18.5), (5, 7, 16)) if side > 0 else arm((5, 8, 20), (12, 5.5 if pose == "rub0" else -1.5, 17))
        if pose == "water":
            return rest if side > 0 else arm((4, 8.5, 20), (11, 3.5, 21))
        if pose in ("cards0", "cards1"):
            return arm((2, 8, 18), (8, 3, 20)) if side > 0 else (arm((2, 8.5, 18), (8.5, 1, 18.5)) if pose == "cards0" else arm((5, 7, 19), (14, 1, 17.5)))
        if pose in ("strum0", "strum1"):
            return arm((3, 10, 20), (8, 11.5, 23)) if side > 0 else arm((1, 9.5, 19), (8, 2.5, 20 if pose == "strum0" else 15.5))
        if pose == "ease0":
            return arm((3, 9.5, 21), (10, 2.5, 21))
        if pose == "ease1":
            return arm((1, 12, 24.5), (2, 14.4, 25))
        if pose == "ease2":
            return arm((0, 11, 30), (1, 4, 39))
        if pose == "photo":
            return arm((5, 8.5, 22), (11, 4.5, 29))
        if pose in ("brush0", "brush1"):
            return arm((2, 8, 18), (8, 6, 17)) if side > 0 else arm((4, 8.5, 21), (11, 5 if pose == "brush0" else 0.5, 26 if pose == "brush0" else 21))
        if pose == "torch":
            return rest if side > 0 else arm((1, 9, 19), (9, 7, 19))
        if pose == "sign0":
            return arm((1, 12, 26), (2, 11.5, 34))
        if pose == "sign1":
            return arm((4, 9.5, 25), (8, 3.5, 30))
        if pose == "cheer":
            return arm((0, 11.5, 29), (1, 13, 40))
        if pose == "hup":
            return arm((2, 12, 23), (4, 11, 32))
        if pose in ("clap0", "clap1"):
            return arm((2, 9, 18.5), (9, 1 if pose == "clap0" else 6, 22))
        if pose in ("pump0", "pump1"):
            return rest if side > 0 else (arm((-1, 10, 19), (6, 8, 23)) if pose == "pump0" else arm((1, 11.5, 29), (3, 12.5, 39.5)))
        if pose == "thump":
            return rest if side > 0 else arm((4, 9, 20), (11, 6, 16))
        if pose == "shrug":
            return arm((0, 11, 19), (6, 15, 22), 27)
        if pose == "salute":
            return rest if side > 0 else arm((2, 14.5, 28), (6, 7.5, 38.5))
        beat = pose.endswith("0")
        if pose[:-1] in CRAFT_ARMS:                       # held up, to show over a counter
            low = arm
            arm = lambda elbow, hand: low((elbow[0], elbow[1], elbow[2] + 1.5), (hand[0], hand[1], hand[2] + CRAFT_UP))  # noqa: E731
        if pose in ("clean0", "clean1"):                  # a cloth along a rifle held across
            return arm((3, 8.5, 18), (10, 7, 17)) if side > 0 else arm((3, 8.5, 19), (11, 5 if beat else -1.5, 20))
        if pose in ("polish0", "polish1"):                # a cloth over a helmet in the other hand
            return arm((2, 8, 18), (9, 4.5, 16.5)) if side > 0 else arm((3, 9.5, 21), (11, 3 if beat else -2, 25 if beat else 26))
        if pose in ("stir0", "stir1"):
            return arm((2, 8, 18), (9, 6, 17)) if side > 0 else arm((3, 9.5, 20), (11, 3.5 if beat else 0.5, 26))
        if pose in ("wipe0", "wipe1"):
            return arm((2, 7.5, 18), (9, 2, 19)) if side > 0 else arm((2, 8.5, 19), (9.5, 1.5, 24.5 if beat else 22))
        if pose in ("tinker0", "tinker1"):
            return arm((2, 8, 18), (10, 4, 18)) if side > 0 else arm((3, 9, 20), (10, 6, 24) if beat else (11, 7, 18))
        if pose in ("mix0", "mix1"):
            return arm((2, 8, 18), (9, 3.5, 18)) if side > 0 else arm((3, 9, 21), (9, 4, 25 if beat else 29))
        if side > 0:                                      # load, loadp: at the belt
            return arm((-1, 8.5, 19), (3, 6.5, 13))
        if pose == "loadp":
            return arm((4, 6.5, 22), (14, 1.5, 22))
        return [(26, 0, -7.5, 26, 2, 1.5), (19, 0.5, -8.5, 18.5, 2, 1.5), (10, 11, -5.5, 20.5, 1.5, 1.5)]

    # --------------------------------------------------------- torso
    def torso(self, z0, z1, g=0, x0=-FAR, x1=FAR, y0=-FAR, y1=FAR, gy=None, corner=True):
        """The trunk between two heights grown by g (gy: a different growth
        sideways): hips, a narrower waist, a broad chest, sloped shoulders."""
        z = Z + self.drop
        gy = g if gy is None else gy
        hx = np.select([z < 16, z < 20, z < 27], [3, 3, 4], 3)
        hy = np.select([z < 20, z < 22, z < 26], [5, 5, 6], 5)
        a, b = np.abs(X) - hx, np.abs(Y) - hy
        s = (z > z0) & (z < z1) & (a < g) & (b < gy)
        if corner:
            s &= ~((a > g - 1) & (b > gy - 1))
        return s & (X > x0) & (X < x1) & (Y > y0) & (Y < y1)

    def neck(self):
        z = Z + self.drop
        return (np.abs(X) < 2) & (np.abs(Y) < 2) & (z > 26) & (z < 29)


@functools.lru_cache(maxsize=None)
def figure(pose):
    return Figure(pose)


def put(m, sel, mat, only_solid=False, only_empty=False):
    if only_solid:
        sel = sel & (m.g != 0)
    if only_empty:
        sel = sel & (m.g == 0)
    m.g[sel] = 0 if mat in (0, None) else (M[mat] if isinstance(mat, str) else mat)


def solid(pose, legs=True, arms=True, torso=True):
    """The bare figure's volume (for masks)."""
    f = figure(pose)
    s = np.zeros(X.shape, bool)
    if torso:
        s |= f.torso(13, 27) | f.neck()
    if legs:
        for l in f.legs:
            s |= (l.band(0, 14.5) & f.gap()) | f.boot(l)
    if arms:
        for l in f.arms:
            s |= l.band(9.9, 26.1)
    return s


# the pirate mark, 8 x 7 (rows top down): # bone, o sockets and teeth gaps
SKULL = (".######.", "########", "#oo##oo#", "#oo##oo#", "###oo###", ".######.", ".#o##o#.")


def emblem(m, z, mat="ivory", face="front", eyes="dark", y=0, rows=SKULL):
    """Paint a skull on the outermost voxels of the chest or back, its top
    row at height z."""
    n = len(rows[0])
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            j = int(SY / 2 + y - n // 2 + c)
            k = z - r - 1
            col = np.nonzero(m.g[:, j, k])[0]
            if len(col) and ch != ".":
                i = col[-1] if face == "front" else col[0]
                m.g[i, j, k] = M[mat if ch == "#" else eyes]
