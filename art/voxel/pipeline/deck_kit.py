"""Small helpers for deck pieces in whole voxels, shared by the criminal bases,
the freight line and the war base raid (lair_*.py, line_decks.py, war_raid.py).
The motherships' own pieces are finer now: mother_decks.py, mother_hive.py.
"""
import kit_lm as KL
import kit_rough as KR

line3 = KL.line3


def done(m, seed, dapple=0.14, light=0.4, **kw):
    return KR.finish(m, seed=seed, dapple=dapple, light=light, **kw)


def tube(m, pts, mat, r=1.0):
    """A pipe, cable or limb through 3D points."""
    for a, b in zip(pts, pts[1:]):
        line3(m, a, b, mat, r=r)


def crate(m, x, y, z, w, d, h, mat, trim):
    m.box(x, y, z, x + w, y + d, z + h, mat)
    m.box(x, y, z + h - 1, x + w, y + 1, z + h, trim)
    m.box(x, y, z, x + 1, y + 1, z + h, trim)
    m.box(x + w - 1, y, z, x + w, y + 1, z + h, trim)
