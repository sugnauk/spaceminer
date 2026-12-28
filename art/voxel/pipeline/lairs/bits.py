"""What flies up when somebody treads on what lies loose in an outlaw's place (kit.py, duel_place.gd): vx_dl_*."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from finer import Model, save

KINDS = {"petal": ("red", 3, 1.4), "weed": ("blue", 2.4, 1.4), "leaf": ("red2", 3, 2), "page": ("white2", 4.4, 3.2)}
for name, (mat, a, b) in KINDS.items():
    m = Model(a + 2, b + 2, 3)
    X, Y, Z = m._grid()
    m.fill((abs(X) < a / 2) & (abs(Y) < b / 2) & (Z > 0.5 + 0.12 * X * X) & (Z < 1.0 + 0.12 * X * X), mat)
    save(m, "vx_dl_" + name)
