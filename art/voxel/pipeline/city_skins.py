"""Galaxy at Large: the regular houses in other cities' clothes. A design of
the neon capitals (city_houses.py n_*, nl_*) is built again with another
city's colours, walls and weather: same kind of house, small differences.
Which designs a city takes besides the homes of city_plain.py: TAKES. Its colours for theirs: COLOURS.
"""
from buildkit import Build
import city_ice
import city_sand

ROLES = "plum plum2 plum3 slate slate2 slate3 sea sea2 sea3 ink ink2 conc conc2 conc3 milk milk2 rose rose2 patina patina2 roof roof2 blue blue2 grout warm warm2 pink cyan lilac felt felt2".split()
COLOURS = {
    "sand": ("hs", "mud mud2 mud3 rock rock2 rock3 tile tile2 tile3 wood2 dark mud3 mud mud4 lime lime2 red red2 tile tile2 rock rock2 blue tile2 mud4 lamp lamp2 glow neon hot mud4 mud2"),
    "rust": ("hr", "brick brick2 brick3 slate slate2 iron3 verdi verdi2 verdi soot soot2 stone stone2 stone3 cream cream2 ochre ochre2 verdi verdi2 rust rust2 iron iron2 mortar lamp lamp2 glow cold hot iron2 iron"),
    "ice": ("hi", "red red2 red blue blue2 stone steel steel2 ice2 steel3 dark white steel stone2 snow2 white2 must must2 ice2 ice3 blue2 steel3 blue blue2 dark lamp lamp2 glow cyan hot steel3 steel2"),
    "glass": ("hg", "stone2 slate stone vio2 slate vio sea2 slate sea slate2 dark stone stone2 slate white stone3 rose2 slate sea sea2 vio2 vio ice2 slate dark lamp lamp2 pink cyan pink slate stone2"),
    "hive": ("vn", "flesh flesh2 flesh3 edge shell2 tendon2 slime bone2 egg2 shell char edge shell2 shell bone bone2 heart heart2 slime resin2 rim flesh2 edge shell2 deep yolk resin2 vein vat2 acid shell2 edge"),
}
TAKES = ("tenement", "steps", "low_garage", "low_gables")
on = [None]                               # the city being dressed, for city_houses.start()


class Skinned(Build):
    """A Build that swaps colours, and lays walls the way this city does."""

    def __init__(self, look, *size):
        sx, sy, sz, seed = size
        pre, cols = COLOURS[look]
        super().__init__(sx, sy, sz, "nest" if look == "hive" else "h_" + look, seed + 400 + len(look), {"hn_" + r: pre + "_" + c for r, c in zip(ROLES, cols.split())})
        self.look = look

    def brick(self, a, b, c, mortar, bw=9, bh=4):
        if self.look == "sand":
            return city_sand.mud(self, a, b, c)
        if self.look == "ice":
            return super().lap(a, b, mortar, 5)
        if self.look == "hive":
            return super().scales(a, b, mortar, 10, c)
        return super().brick(a, b, c, mortar, *((13, 7) if self.look == "glass" else (bw, bh)))

    def lap(self, a, b, dark, p=5):
        if self.look == "sand":
            return super().brick(a, b, a, dark, 11, 6)
        if self.look == "glass":
            return super().scales(a, b, dark, 8)
        return super().lap(a, b, dark, p)


def dress(look, design):
    """`design` as they build it in `look`."""
    def f():
        on[0] = look
        try:
            b = design()
        finally:
            on[0] = None
        if look == "ice":
            city_ice.snow(b, 24, 0.68, 2)
        return b
    return f
