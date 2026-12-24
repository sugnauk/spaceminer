"""The rectangular doors over a home base's hangar bays. One pattern for both
models: the roof seen from space (base_hull.py) and the door that opens over
your ship inside (docking.py, vx_bd_roof_*)."""
import numpy as np


def leaves(x, y, hw, hh, f, look="split"):
    """The door's leaves over an opening hw x hh (half sizes), f open (0 to 1).
    Returns the mask they cover and [(mask, role)] to paint in order."""
    k = max(0.6, min(hw / 34, 1.6))
    if look == "slats":                                  # part to the north and south
        run, wide = hh, hw
        c, v = y, x
    else:                                                # part to the east and west
        run, wide = hw, hh
        c, v = x, y
    amp = 0.0
    if look == "teeth":                                  # wide teeth, each in the other leaf's slot
        amp = 7 * k
        n = 5
        c = c - np.where(np.floor((v + wide) / (2 * wide) * n) % 2 < 1, amp, -amp)
    u = np.abs(c) - f * (run + amp)                      # in from a leaf's own closing edge
    q = (np.abs(x) < hw) & (np.abs(y) < hh) & (u >= 0)
    paint = []
    if look == "slats":
        s = 9 * k
        paint += [(q & (np.floor(u / s) % 2 < 1), "alt"), (q & (np.mod(u, s) < 1), "seam")]
        paint.append((q & (np.abs(u - run * 0.18 - np.abs(v) * 0.62) < 4 * k), "trim"))
        paint.append((q & (np.mod(u, s) < 1), "seam"))
    else:
        a, b = 13 * k, 15 * k
        w = np.abs(v if look == "slats" else x) - f * (run + amp)      # the plates run straight on past the teeth
        cu, cv = np.floor(w / a), np.floor((v + 400 * b + b / 2) / b)
        paint.append((q & ((cu * 2 + cv) % 3 < 1), "alt"))
        paint.append((q & (np.abs(w - run * 0.62) < 1.8 * k), "trim"))
        paint.append((q & ((np.mod(w, a) < 1) | (np.mod(v + 400 * b + b / 2, b) < 1)), "seam"))
    e = 2.6 * k + 0.4
    paint.append((q & (u < e), "hazard"))
    paint.append((q & (u < e) & (np.floor((v + u + 400) / (3.2 * k + 0.8)) % 2 < 1), "hazard_k"))
    if f == 0:
        paint.append((q & (u < 0.7), "seam"))
    return q, paint
