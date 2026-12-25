"""The rectangular doors over a home base's hangar bays. One pattern for both
models: the roof seen from space (base_hull.py) and the door that opens over
your ship inside (docking.py, vx_bd_roof_*)."""
import numpy as np


def leaves(x, y, hw, hh, f):
    """The door's two leaves over an opening hw x hh (half sizes), f open (0
    to 1). They part to the east and west along a seam of small teeth, each
    sitting in a slot of the other leaf. Returns the mask they cover and
    [(mask, role)] to paint in order."""
    k = max(0.6, min(hw / 34, 1.6))
    amp = max(1.0, round(2.0 * k))                       # how far a tooth reaches past the middle
    n = 2 * round(hh / (5.5 * k)) + 1                    # an odd number, so both ends match
    tooth = np.where(np.floor((y + hh) / (2 * hh) * n) % 2 < 1, amp, -amp)
    back = f * (hw + amp)
    u = np.abs(x - tooth) - back                         # in from a leaf's own toothed edge
    w = np.where(x > tooth, x, -x) - back                # in from the straight line of the seam
    q = (np.abs(x) < hw) & (np.abs(y) < hh) & (u >= 0)
    a, b = 13 * k, 15 * k
    v = y + 400 * b + b / 2
    e = 2.2 * k + 0.4 + amp                              # the teeth are bare metal, the stripes run straight behind them
    paint = [(q & ((np.floor(w / a) * 2 + np.floor(v / b)) % 3 < 1), "alt"),
             (q & (np.abs(w - hw * 0.62) < 1.8 * k), "trim"),
             (q & ((np.mod(w, a) < 1) | (np.mod(v, b) < 1)), "seam"),
             (q & (w < amp), "alt"),
             (q & (w >= amp) & (w < e), "hazard"),
             (q & (w >= amp) & (w < e) & (np.floor((y + w + 400) / (3.2 * k + 0.8)) % 2 < 1), "hazard_k")]
    if f == 0:                                           # one dark line where they meet, in and out of the teeth
        side = x > tooth
        line = side & ~np.roll(side, 1, 0)
        line[:, 1:] |= side[:, 1:] ^ side[:, :-1]
        paint.append((q & line & (np.abs(x) < amp + 1), "seam"))
    return q, paint
