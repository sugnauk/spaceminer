"""What the bosses you have to learn are drawn with (boss_ivy.py, boss_dax.py,
boss_keeper.py, boss_vale.py, boss_green.py, boss_marshal.py, boss_king.py,
boss_vesna.py, boss_malo.py, boss_thorn.py, boss_warden.py): limbs along a bone, cloth, stone, and the export. The game
strings the parts together: godot/src/onfoot/duels/body.gd, one SPEC a boss.

Coordinates are world voxels. A limb runs along x, its joint L/2 left of the
model's middle and its axis W/2 above the model's foot, which is where the
SPEC puts the pivot.
"""
import sys

import numpy as np

from boss_tinman import Model, rr
from finer import V, noise3

__all__ = ["Model", "rr", "V", "np", "noise3", "limb", "rub", "speck", "cloth", "main", "arc"]


def limb(l, w, prof, mat, joint, tall=None):
    """prof: [(u along the bone 0..1, half width y, half depth z)]. Returns
    the model and its grids, x counted from the joint and z from the axis."""
    m = Model(l + 7, w, tall or w)
    X, Y, Z = m._grid()
    x, z = X + l / 2.0, Z - (tall or w) / 2.0
    u = [p[0] * l for p in prof]
    ry, rz = np.interp(x, u, [p[1] for p in prof]), np.interp(x, u, [p[2] for p in prof])
    r0 = min(prof[0][1], prof[0][2])
    m.fill(np.sqrt(x ** 2 + Y ** 2 + z ** 2) < r0 * 1.02, joint)
    q = (np.abs(Y) / ry) ** 2.4 + (np.abs(z) / rz) ** 2.4
    m.fill((q < 1) & (x > 0) & (x < l), mat)
    return m, x, Y, z, q


def rub(m, mats, edge, seed=1, odds=0.5):
    """Edges worn bright: cells of `mats` with few neighbours."""
    solid = m.g > 0
    p = np.pad(solid, 1)
    near = sum(p[1 + a:p.shape[0] - 1 + a, 1 + b:p.shape[1] - 1 + b, 1 + c:p.shape[2] - 1 + c].astype(np.int8)
               for a, b, c in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
    m.fill(np.isin(m.g, [V.M[k] for k in mats]) & (near <= 3) & (noise3(m.g.shape, 5, seed) > odds), edge)
    return m


def speck(m, frm, to, seed=1, odds=0.62, scale=4):
    m.fill((m.g == V.M[frm]) & (noise3(m.g.shape, scale, seed) > odds), to)
    return m


def cloth(l, w, w2, mat, line, trim=None, rag=0.0, seed=1, thick=1.4):
    """One length of a hanging coat, along x from its joint: outside up (+z)."""
    m = Model(l + 4, max(w, w2) + 2, 4)
    X, Y, Z = m._grid()
    x, z = X + l / 2.0, Z - 2.0
    half = np.interp(x, (0, l), (w / 2.0, w2 / 2.0))
    end = l + 0.8 - rag * noise3(m.g.shape, 2.2, seed)
    fold = 0.35 * np.sin(Y * 1.5 + seed)
    on = (np.abs(Y) < half) & (x > -1.2) & (x < end) & (np.abs(z - fold) < thick / 2.0)
    m.fill(on, mat)
    m.fill(on & (z < fold), line)
    if trim:
        m.fill(on & ((np.abs(Y) > half - 0.7) | ((x > end - 0.8) & (rag == 0))), trim)
    m.soft = False
    return m


def arc(m, pts, r0, r1, mat):
    """A horn or a hook: a bar through points, thinner towards its tip."""
    n = len(pts) - 1
    for i in range(n):
        a, b = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        m.bar(pts[i], pts[i + 1], a, mat, b)


def _make(job):
    n, fn, pre, book = job
    m = fn()
    m.book = m.book or book
    m.export(pre + n, blend=False, preview=False)
    return "%s %s" % (n, m.g.shape)


def main(parts, pre, book="bosses"):
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in parts:
        if not want or n in want:
            print(_make((n, parts[n], pre, book)), flush=True)
