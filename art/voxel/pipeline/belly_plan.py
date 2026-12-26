"""Lays out the underside of a ship from a short list of what is on it.

lay(b, spec, feet) takes a hull on its back (belly_kit.Belly) and a row of
belly_ships.py:

  style   the maker: a key of STYLES
  cuts    x of the seams across the hull; slope: how far they lean back
  keel    half the width of a plate down the middle (left out: none)
  tone    "dark" or "light": the plates a shade off the maker's usual
  put     what is let into the hull: (kind, x, y, half length, half width),
          and a dict of more. y > 0 is mirrored; one=True puts it on one side

Each piece goes to the nearest place to x, y where the hull is even enough and
nothing else stands, a little smaller if it must. The doors of the landing
gear go first, where landing_gear.gd puts the feet. Then the plating is cut
into plates round all of it, each part of the hull in its own colour.
"""
import numpy as np

import fine_wear
import voxlib as V

M = V.M
HZ = ("hazard", "hazard_k")

# dominant colour of a part of the hull -> its plates, their trim
STYLES = {
    "war": dict(plates={"war_gun2": ("steel2", "steel"), "war_gun": ("steel2", "steel"), "steel2": ("steel", "radiator"), "corv_navy": ("corv_navy", "blue2")},
                dark={"war_gun2": ("war_gun", "steel2")}, seam="dark", slope=0.6, line="war_red", frame="war_red2", leaf="steel", rib="steel2", hz=HZ,
                gear=("steel2", "radiator"), pipe=("gunmetal", "steel"), slat="steel", ink="stencil", keel=("war_gun", "steel2"), age=(0.6, 0.45, 0.5)),
    "helix": dict(plates={"helix_white": ("helix_white2", "helix_white"), "helix_white2": ("helix_white2", "helix_white"), "corv_navy": ("corv_navy", "blue2"),
                          "umbra_black": ("umbra_black", "umbra_violet")},
                  seam="corv_navy", slope=0.25, line="helix_cyan", frame="steel2", leaf="helix_white2", rib="steel", hz=("stencil", "helix_cyan"),
                  gear=("radiator", "steel2"), pipe=("pipe", "helix_cyan"), slat="steel", ink="blue2", keel=("radiator", "steel"), age=(0.4, 0.25, 0.2)),
    "opt": dict(plates={"opt_iron2": ("opt_iron", "steel2"), "opt_iron": ("opt_iron", "steel2"), "opt_yellow": ("opt_yellow", "opt_yellow2"), "atlas_green": ("atlas_green", "atlas_green2")},
                seam="dark", slope=0.0, line="opt_yellow", frame="opt_iron2", leaf="opt_yellow", rib="opt_iron2", hz=HZ, gear=("opt_iron", "steel2"),
                pipe=("copper", "steel"), slat="steel2", ink="stencil", keel=("opt_iron2", "steel2"), age=(0.6, 0.5, 0.7)),
    "atlas": dict(plates={"atlas_green": ("atlas_green", "atlas_green2"), "atlas_green2": ("atlas_green", "atlas_green2"), "gunmetal2": ("gunmetal", "steel2"),
                          "atlas_cream": ("atlas_cream2", "atlas_cream"), "steel2": ("steel2", "steel")},
                  seam="dark", slope=0.0, line="atlas_cream", frame="steel2", leaf="atlas_cream2", rib="steel2", hz=HZ, gear=("steel2", "atlas_cream2"),
                  pipe=("pipe", "gunmetal2"), slat="steel", ink="stencil", keel=("gunmetal", "steel"), age=(0.6, 0.4, 0.5)),
    "corv": dict(plates={"corv_navy": ("corv_navy", "blue2"), "corv_navy2": ("corv_navy", "blue2"), "gunmetal2": ("gunmetal", "steel2")},
                 seam="dark", slope=0.35, line="corv_gold2", frame="corv_gold", leaf="steel2", rib="steel", hz=HZ, gear=("steel2", "corv_gold2"),
                 pipe=("steel", "corv_gold2"), slat="corv_gold2", ink="corv_gold", keel=("corv_navy2", "corv_gold"), age=(0.45, 0.3, 0.2)),
    "umbra": dict(plates={"umbra_black": ("umbra_black", "gunmetal2"), "umbra_black2": ("umbra_black", "gunmetal2"), "gunmetal2": ("gunmetal2", "gunmetal"),
                          "war_gun": ("war_gun", "gunmetal"), "helix_white": ("helix_white2", "helix_white")},
                  seam="umbra_black2", slope=0.9, line="umbra_violet", frame="umbra_violet", leaf="gunmetal2", rib="umbra_black2", hz=("umbra_violet", "umbra_black2"),
                  gear=("gunmetal2", "umbra_violet"), pipe=("gunmetal2", "umbra_violet"), slat="gunmetal2", ink="umbra_violet", keel=("gunmetal2", "gunmetal"),
                  saw=True, age=(0.35, 0.2, 0.0)),
    "tide": dict(plates={"teal2": ("teal2", "teal"), "teal": ("teal2", "teal"), "gunmetal2": ("gunmetal", "steel2"), "ivory": ("ivory2", "ivory"), "ivory2": ("ivory2", "ivory"),
                         "ochre": ("ochre", "ochre2")},
                 seam="dark", slope=-0.15, line="copper", frame="copper", leaf="steel2", rib="gunmetal", hz=HZ, gear=("steel2", "copper"), pipe=("copper", "gunmetal2"),
                 slat="steel", ink="stencil", keel=("gunmetal", "copper"), age=(0.6, 0.45, 0.7)),
    "hal": dict(plates={"red2": ("red2", "red"), "ivory": ("ivory", "ivory2"), "brass": ("brass", "gold2")},
                seam="red_dark", slope=0.4, line="brass", frame="brass", leaf="ivory2", rib="brass", hz=("brass", "red2"), gear=("ivory2", "brass"), pipe=("brass", "ivory2"),
                slat="brass", ink="brass", keel=("ivory2", "brass"), age=(0.3, 0.2, 0.0)),
    "police": dict(plates={"helix_white": ("helix_white2", "helix_white"), "corv_navy": ("corv_navy", "blue2")},
                   seam="corv_navy2", slope=0.4, line="blue", frame="blue2", leaf="steel", rib="steel2", hz=("stencil", "blue"), gear=("steel2", "helix_white2"),
                   pipe=("steel", "steel2"), slat="steel", ink="blue2", keel=("corv_navy", "blue"), age=(0.4, 0.3, 0.2)),
    "raider": dict(plates={"war_gun2": ("war_gun", "steel2"), "gunmetal": ("gunmetal", "rust2"), "helix_white2": ("helix_white2", "steel2"), "steel2": ("steel2", "rusty")},
                   seam="soot", slope=0.3, line="war_red", frame="rusty", leaf="rusty", rib="steel2", hz=("ivory2", "war_red2"), gear=("rusty", "steel2"), pipe=("copper", "gunmetal2"),
                   slat="steel2", ink="ivory", keel=("rusty", "rust2"), age=(1.1, 1.0, 1.5)),
    "oruun": dict(plates={"oru_plum": ("oru_plum", "oru_lilac2"), "oru_plum2": ("oru_plum2", "oru_plum"), "gold2": ("gold2", "gold")},
                  seam="oru_plum3", slope=0.8, line="gold2", frame="gold", leaf="oru_lilac2", rib="gold2", hz=("gold", "oru_plum3"), gear=("oru_plum2", "gold"), pipe=("gold2", "gold"),
                  slat="gold2", ink="gold", keel=("oru_plum2", "gold2"), age=(0.25, 0.15, 0.0)),
    "thess": dict(plates={}, seam="soot", slope=-0.6, line="copper", frame="copper", leaf="gunmetal", rib="copper", hz=("copper", "soot"), gear=("gunmetal", "copper"),
                  pipe=("copper", "brass"), slat="copper", ink="copper", keel=("gunmetal", "copper"), age=(0.2, 0.15, 0.0)),
}
STYLES["bone"] = dict(STYLES["umbra"], plates={"war_gun2": ("war_gun", "gunmetal"), "gunmetal": ("gunmetal", "steel2")}, seam="soot", line="ivory2", frame="ivory2", hz=("ivory2", "war_gun2"),
                      gear=("gunmetal", "ivory2"), ink="ivory2", leaf="gunmetal")
DIRTY = [M[k] for k in ("soot", "grime", "rust_streak", "dark", "bare_metal", "heat_gold")]
PLAIN = fine_wear.KNOWN.copy()
for _k in ("brass", "copper", "pipe", "dark", "soot", "grime", "rust_streak", "bare_metal", "heat_gold", "red2", "red_dark", "teal", "teal2", "blue", "rust"):
    PLAIN[M[_k]] = True
PLAIN[V.BOOK0:] = True
BIG = 60.0                # square hull units: smaller pieces of hull stay plain


def shrink(m):
    p = np.pad(m, 1)
    return m & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]


def grow(m, n=1):
    for _ in range(n):
        p = np.pad(m, 1)
        m = m | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]
    return m


def parts(b):
    """Every even stretch of plating on the belly, as masks, the biggest first."""
    h = b.heights()
    ii, jj = np.indices(h.shape)
    t = b.g[ii, jj, np.maximum(h - 1, 0)]
    ok = (h > 0) & PLAIN[t] & (b.depth() >= 3)
    lab = np.where(ok, np.arange(h.size).reshape(h.shape) + 1, 0)
    joins = []
    for ax in (0, 1):
        a = [slice(None)] * 2
        c = [slice(None)] * 2
        a[ax], c[ax] = slice(None, -1), slice(1, None)
        a, c = tuple(a), tuple(c)
        joins.append((a, c, ok[a] & ok[c] & (np.abs(h[a] - h[c]) <= 2)))
    while True:
        was = lab.copy()
        for a, c, j in joins:
            lo = np.where(j, np.minimum(lab[a], lab[c]), 0)
            lab[a] = np.where(j, lo, lab[a])
            lab[c] = np.where(j, lo, lab[c])
        # jump along the labels: a label's own cell knows a lower one
        flat = np.append(0, lab.reshape(-1))
        lab = flat[lab]
        if (lab == was).all():
            break
    n = np.bincount(lab.reshape(-1))
    n[0] = 0
    big = [i for i in np.argsort(-n) if n[i] * b.f ** 2 >= BIG]
    return [lab == i for i in big], t


def sums(m):
    s = np.zeros((m.shape[0] + 1, m.shape[1] + 1), int)
    s[1:, 1:] = np.cumsum(np.cumsum(m, 0), 1)
    return s


class Plan:
    def __init__(self, b, spec, feet, book=False):
        self.b, self.spec = b, spec
        self.S = STYLES[spec["style"]]
        self.areas, self.skin = parts(b)
        if spec.get("wipe"):                 # studs and flecks standing on the plates count as plate
            taken = np.zeros(b.x2.shape, bool)
            for i, a in enumerate(self.areas):
                for step in (grow,) * 5 + (shrink,) * 5:
                    a = step(a)
                self.areas[i] = a & ~taken & (b.depth() >= 2)
                taken |= a
        self.free = np.zeros(b.x2.shape, bool)
        self.which = np.zeros(b.x2.shape, int)
        for i, a in enumerate(self.areas):
            self.free |= a
            self.which[a] = i + 1
        self.h = b.heights()
        self.used = np.zeros(b.x2.shape, bool)
        self.todo = []
        self.missed = []
        self.feet = feet

    # ------------------------------------------------------------ places

    def spot(self, x, y, l, w, one, bend=2.6, cover=1.0, far=16.0):
        """Middle of the l x w place (half sizes) nearest to x, y."""
        b, f = self.b, self.b.f
        both = not one and y > 0.01
        ok = self.free & ~self.used
        if both or not one:
            ok = ok & ok[:, ::-1]
        a, c = max(1, int(round(2 * l / f))), max(1, int(round(2 * w / f)))
        if a >= ok.shape[0] or c >= ok.shape[1]:
            return None
        s = sums(ok)
        n = s[a:, c:] - s[:-a, c:] - s[a:, :-c] + s[:-a, :-c]
        i, j = np.indices(n.shape)
        cx, cy = (i + a / 2.0 - b.cx) * f, (j + c / 2.0 - b.cy) * f
        d = np.hypot(cx - x, (cy - y) * 1.3)
        good = (n >= cover * a * c) & (d < far)
        if both:
            good &= cy >= w + f * 1.5
        elif not one:
            good &= np.abs(cy) < f * 0.75
        ii, jj = np.nonzero(good)
        for k in np.argsort(d[ii, jj], kind="stable")[:1500:3]:
            p, q = ii[k], jj[k]
            m = (slice(p, p + a), slice(q, q + c))
            hh = self.h[m][ok[m]]
            if (hh.max() - hh.min()) * f <= bend and (cover < 1.0 or len(np.unique(self.which[m])) == 1):
                return float(cx[p, q]), float(cy[p, q]) if both or one else 0.0
        return None

    def take(self, kind, x, y, l, w, how, keep=0.55, **kw):
        k = 1.0
        while k >= keep:
            at = self.spot(x, y, l * k, w * k, how.get("one"), **kw)
            if at:
                l, w = l * k, w * k
                d = self.b.box(at[0] - l, at[0] + l, at[1] - w, at[1] + w, not how.get("one"))
                if at[1] == 0.0:
                    d = self.b.box(at[0] - l, at[0] + l, -w, w, False)
                self.used |= d > -1.6
                self.todo.append((kind, at[0], at[1], l, w, how))
                return True
            k -= 0.09
        self.missed.append((kind, x, y))
        return False

    # ------------------------------------------------------------ plating

    def plating(self):
        b, S, sp = self.b, self.S, self.spec
        f = b.f
        clear = grow(self.used, 1)
        cuts = sp.get("cuts", ())
        slope = sp.get("slope", S["slope"])
        near = np.full(b.x2.shape, 1e9)
        for x in cuts:
            near = np.minimum(near, np.abs(b.x2 + slope * b.a2 - x))
        near = near / np.hypot(1, slope)
        count = sum(((b.x2 + slope * b.a2) > x).astype(int) for x in cuts) if cuts else np.zeros(b.x2.shape, int)
        table = {M[k]: v for k, v in S["plates"].items()}
        if sp.get("tone") == "dark":
            table.update({M[k]: v for k, v in S.get("dark", {}).items()})
        for n, a in enumerate(self.areas):
            t = self.skin[a]
            t = t[~np.isin(t, DIRTY)]
            if not len(t):
                continue
            main = int(np.bincount(t).argmax())
            if main in table:
                mat, trim = table[main]
            elif main >= V.BOOK0 or main in [M[k] for k in ("st_haze",) if k in M]:
                mat, trim = None, None
            else:
                mat, trim = V.MATERIALS[main][0], None
            e = np.zeros(a.shape)
            m = a.copy()
            while m.any():
                e += m
                m = shrink(m)
            e *= f
            deep = e.max()
            rim = min(2.4, max(0.8, deep * 0.16)) if deep > 3 else 0.8
            d = np.minimum(e - rim, near - 0.5)
            keel = sp.get("keel", 0)
            if n == 0 and keel:
                kd = np.minimum(keel - b.a2, e - rim)
                x0, x1 = sp.get("keel_x", (-999, 999))
                kd = np.minimum(kd, np.minimum(b.x2 - x0, x1 - b.x2))
                kd = np.minimum(kd, keel * 1.2 - np.abs(b.a2) + (x1 - b.x2) * 0.0)
                d = np.minimum(d, np.maximum(b.a2 - keel - 0.9, np.maximum(x0 - 0.9 - b.x2, b.x2 - x1 - 0.9)))
                kd[clear] = -1
            else:
                kd = np.full(a.shape, -1.0)
            body = a & (d > 0)
            seam = a & (d <= 0) & (e > rim - 0.9) & ~clear & (kd <= 0)
            if mat:
                two = sp.get("two")
                b.ink(body, mat)
                if two:
                    b.ink(body & (np.mod(count, 2) == two[1]), two[0])
            if deep > 2.2:
                b.dig(seam, 1 if deep < 5 else 2, S["seam"])
                if trim:
                    b.ink(body & (d < 0.8) & ~clear, trim)
                if deep > 6 and S.get("line") and sp.get("line", True):
                    b.ink(a & (e > rim * 0.25) & (e < rim * 0.25 + 0.8) & ~clear, S["line"])
            if (kd > 0).any():
                b.ink(kd > 0, S["keel"][0])
                b.ink((kd > 0) & (kd < 0.9), S["keel"][1])

    # ----------------------------------------------------------- the lot

    def lay(self):
        b, S, sp = self.b, self.S, self.spec
        L, W, feet = self.feet
        done = []
        for x, y in feet:
            if any(abs(x - p) < 3 and abs(abs(y) - abs(q)) < 5 for p, q in done):
                continue
            done.append((x, y))
            l, w = L * 1.04, W * 0.95
            if not self.take("gear", x, abs(y), l, w, {}, bend=3.4, cover=0.93, far=6.0, keep=0.5):
                self.missed.pop()
                self.take("gear", x, abs(y), l * 0.8, w * 0.8, {}, bend=5, cover=0.72, far=7.0, keep=0.6)
        for it in sp["put"]:
            kind, x, y, l, w = it[:5]
            how = dict(it[5]) if len(it) > 5 else {}
            bend, far = how.get("bend", 2.6), how.get("far", 14.0)
            if kind == "text":                                              # whole and readable, or not at all
                if not self.take(kind, x, y, l, w, how, bend=bend, far=far, keep=0.95):
                    self.missed.pop()
                continue
            if not self.take(kind, x, y, l, w, how, bend=bend, far=far):   # over a crease or a small fitting, then
                self.missed.pop()
                self.take(kind, x, y, l, w, how, bend=bend + 1.6, far=far, cover=0.82)
        self.plating()
        for kind, x, y, l, w, how in self.todo:
            getattr(self, "do_" + kind)(x, y, l, w, how)
        for x, y0, y1, mat in sp.get("slash", ()):           # a slanted stripe of paint across the plates
            s = np.abs(b.x2 + b.a2 * 0.9 - x)
            b.ink(self.free & ~self.used & (s < 1.3) & (b.a2 > y0) & (b.a2 < y1) & self.flat(), mat)

    def flat(self):
        """Not down in a seam."""
        h = self.b.heights()
        return h >= self.h

    def dist(self, x, y, l, w, how):
        one = how.get("one") or y == 0.0
        if y == 0.0:
            return self.b.box(x - l, x + l, -w, w, False)
        return self.b.box(x - l, x + l, y - w, y + w, not one)

    def c(self, y, how):
        """Across a piece, from its own middle, + outboard."""
        b = self.b
        return b.y2 if y == 0.0 else (b.y2 if how.get("one") else b.a2) - y

    # ------------------------------------------------------------- pieces

    def saw(self, d, x, l):
        """Stealth doors: the ends cut like a saw, so that they send nothing back."""
        b = self.b
        tooth = np.abs(np.mod(b.y2, 2.8) - 1.4)
        return np.minimum(d, l - np.abs(b.x2 - x) - tooth * 0.9)

    def do_gear(self, x, y, l, w, how):
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        if S.get("saw"):
            d = self.saw(d, x, l)
        d = np.where(self.free, d, -9)
        c = self.c(y, how)
        b.ink((d > -2.2 * b.f) & (d <= 0) & self.free, S["gear"][1])
        b.doors(d, S["gear"][0], np.abs(c) < b.f * 0.6)
        if S.get("saw"):
            return
        b.ink((d > b.f * 1.1) & (np.abs(np.abs(b.x2 - x) - l * 0.55) < b.f * 1.1) & (np.abs(c) > w * 0.5), S["gear"][1])
        b.ink((d > b.f * 1.1) & (np.abs(b.x2 - x) > l - 1.7), S["line"])

    def do_bay(self, x, y, l, w, how):
        """Long doors in pairs: bombs, missiles, a drone, whatever drops."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        if S.get("saw"):
            d = self.saw(d, x, l)
        c = self.c(y, how)
        n = how.get("n", 1)                              # doors one after the other
        u = np.mod((b.x2 - x + l) / (2 * l) * n, 1.0) * (2 * l / n)
        across = (n > 1) & (np.minimum(u, 2 * l / n - u) < 0.5) & (np.abs(b.x2 - x) < l - 1)
        rib = None if S.get("saw") else b.every(max(2.4, 2 * l / n / 6), 0.6, at=x - l)
        leaf = b.doors(d, how.get("mat", S["leaf"]), (np.abs(c) < b.f * 0.7) | across, rib=rib, frame=how.get("frame", S["frame"]))
        if not S.get("saw"):
            b.ink(leaf & (np.minimum(u, 2 * l / n - u) < 1.9) & (np.minimum(u, 2 * l / n - u) > 0.6) & (np.abs(c) > 0.5), S["hz"][0])
            b.ink(leaf & (np.minimum(u, 2 * l / n - u) < 1.9) & (np.minimum(u, 2 * l / n - u) > 0.6) & (np.abs(c) > 0.5) & (np.mod(np.floor((b.x2 + b.y2) / 1.2), 2) == 0), S["hz"][1])
        if how.get("mark"):                              # a painted band says what is inside
            b.ink(leaf & (np.abs(b.x2 - x) < 1.0), how["mark"])

    def do_cargo(self, x, y, l, w, how):
        """A freight lift: four leaves, rails, lamps at the corners."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        c = self.c(y, how)
        leaf = b.doors(d, how.get("mat", S["leaf"]), (np.abs(c) < b.f * 0.7) | (np.abs(b.x2 - x) < b.f * 0.7), rib=b.every(max(2.6, l / 4), 0.7, at=x - l), frame=S["frame"])
        e = l - np.abs(b.x2 - x)
        b.ink(leaf & (e < 2.4) & (e > 0.6), S["hz"][0])
        b.ink(leaf & (e < 2.4) & (e > 0.6) & (np.mod(np.floor((b.x2 + b.a2) / 1.4), 2) == 0), S["hz"][1])
        b.ink((d <= 0) & (d > -2.0 * b.f) & (e < 1.4) & (np.abs(c) > w - 1.4), "lamp_amber")

    def do_ramp(self, x, y, l, w, how):
        """A boarding ramp: treads across it, hinged at the front."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        b.doors(d, how.get("mat", "gunmetal"), np.zeros(d.shape, bool), rib=b.every(1.5, 0.6), frame=S["frame"])
        b.ink((d > 0.7) & (d < 1.5), S["hz"][0])
        b.ink((d > -1.0) & (b.x2 - x > l - 1.6), "steel")
        c = np.abs(self.c(y, how))
        b.ink((d > 1.7) & (np.abs(b.x2 - x - l * 0.2 + c) < 0.8), S["ink"])

    def do_lens(self, x, y, l, w, how):
        b, S = self.b, self.S
        glow = how.get("glow", ("tractor_dim", "tractor"))
        b.lens(x, y, min(l, w), glow[0], glow[1], ring=S["rib"], rim=how.get("rim", S["frame"]))

    def do_eye(self, x, y, l, w, how):
        """A sensor behind glass."""
        b, S = self.b, self.S
        b.lens(x, y, min(l, w), "glass", how.get("glow", "engine_dim"), ring=S["gear"][1], rim="gunmetal2", n=2)

    def do_nozzle(self, x, y, l, w, how):
        self.b.nozzle(x, y, min(l, w), rim="gunmetal" if self.S.get("saw") else "steel")

    def do_fan(self, x, y, l, w, how):
        """A lift fan: blades in a ring."""
        b = self.b
        r = min(l, w)
        d = b.disc(x, y, r)
        a = np.arctan2(b.y2 - np.where(b.y2 > 0, y, -y), b.x2 - x)
        b.ink((d > -1.2) & (d <= 0), self.S["frame"])
        b.dig(d > 0, 3, "dark")
        n = how.get("n", 9)
        blade = (d > 0.6) & (r - d > r * 0.2) & (np.mod(a * n / (2 * np.pi) + (r - d) / r * 0.7, 1.0) < 0.5)
        b.sheet(blade, "gunmetal", 1)
        b.ink(blade & (np.mod(a * n / (2 * np.pi) + (r - d) / r * 0.7, 1.0) < 0.16), "steel")
        b.sheet((r - d) < r * 0.24, "steel2", 3)
        b.ink((r - d) < r * 0.12, self.S["line"])

    def do_grille(self, x, y, l, w, how):
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        b.grille(d, S["slat"], S["seam"], step=max(0.75, b.f * 1.5) if not S.get("saw") else b.f * 2, axis=how.get("axis", "x"), n=3, frame=S["frame"] if how.get("frame") else "steel2" if not S.get("saw") else None)
        if how.get("hot"):
            b.ink((d > min(l, w) * 0.35) & (b.heights() < self.h - 1), "ember")

    def do_tubes(self, x, y, l, w, how):
        """Launch tubes in a row, or rows."""
        b, S = self.b, self.S
        n, m = how.get("n", 4), how.get("rows", 1)
        d = self.dist(x, y, l, w, how)
        b.dig(d > 0, 1, how.get("bed", S["seam"]))
        px, py = 2 * l / n, 2 * w / m
        u = np.mod(b.x2 - x + l, px) - px / 2
        v = np.mod(self.c(y, how) + w, py) - py / 2
        r = min(px, py) * 0.42
        q = np.where(d > 0, r - np.hypot(u, v), -9)
        b.ink(q > 0, how.get("lid", S["gear"][1]))
        b.dig(q > r * 0.4, 2, "dark")
        b.ink(q > r * 0.62, how.get("tip", S["line"]))
        b.ink((d <= 0) & (d > -b.f * 2), S["frame"])

    def do_cells(self, x, y, l, w, how):
        """Square hatches in a block: missile cells, crates, batteries."""
        b, S = self.b, self.S
        n, m = how.get("n", 4), how.get("rows", 2)
        d = self.dist(x, y, l, w, how)
        px, py = 2 * l / n, 2 * w / m
        c = self.c(y, how)
        u = px / 2 - np.abs(np.mod(b.x2 - x + l, px) - px / 2)
        v = py / 2 - np.abs(np.mod(c + w, py) - py / 2)
        q = np.where(d > 0, np.minimum(u, v), -9)
        b.dig((d > 0) & (q <= 0.6), 2, "dark")
        b.ink(q > 0.6, how.get("mat", S["leaf"]))
        b.ink((q > 0.6) & (q < 1.1), S["rib"])
        k = np.floor((b.x2 - x + l) / px) + np.floor((c + w) / py)
        if how.get("mark"):
            b.ink((q > min(px, py) * 0.3) & (np.mod(k, 2) == 0), how["mark"])
        b.ink((d <= 0) & (d > -b.f * 2), S["frame"])

    def do_drone(self, x, y, l, w, how):
        """A drone well, open and lit with its drone in it, or shut."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        c = self.c(y, how)
        d = np.minimum(d, (l + w - 1.6 - np.abs(b.x2 - x) - np.abs(c)) * 0.71)
        b.ink((d > -1.2) & (d <= 0), S["frame"])
        if how.get("shut"):
            b.dig(d > 0, 1, "gunmetal")
            b.ink((d > 0.6) & (np.mod(c, 2.4) < 0.6), "steel2")
            b.dig((d > 0) & ((np.abs(c) < 0.4) | (d < 0.7)), 2, "dark")
            return
        b.dig(d > 0, 6, "dark")
        b.ink((d > 0) & (d < 0.9), "teal_glow")
        k = min(l, w) / 5.6
        X, Y = (b.x2 - x) / k, c / k
        body = (np.abs(Y) < 2.0 - np.clip(X - 1.4, 0, 4) * 0.45) & (np.abs(X) < 3.8)
        arm = (np.abs(Y) < 3.6) & (np.abs(X + 1.2 + np.abs(Y) * 0.3) < 0.9)
        b.sheet(arm, "steel2", 2)
        b.sheet(body, "white2", 3)
        b.ink(body & (np.abs(X - 1.0) < 0.5), "teal")
        b.ink(body & (np.abs(Y) < 0.7) & (X > 2.0), "teal_glow")

    def do_collar(self, x, y, l, w, how):
        """A docking collar: a round door in three leaves."""
        b, S = self.b, self.S
        r = min(l, w)
        d = b.disc(x, y, r)
        a = np.arctan2(b.y2 - np.where(b.y2 > 0, y, -y), b.x2 - x)
        b.ink(d > 0, S["gear"][0])
        b.ink((d > 0) & (d < r * 0.26), S["frame"])
        b.dig((d > r * 0.26) & (d < r * 0.26 + max(0.5, b.f)), 2, "dark")
        b.dig((d > r * 0.26 + 0.5) & (np.mod(a + 0.5, np.pi * 2 / 3) * (r - d) < 0.7), 2, "dark")
        b.ink((np.abs(d - r * 0.13) < 0.4) & (np.mod(a, np.pi / 2) < 0.22), "lamp_amber")

    def do_hatch(self, x, y, l, w, how):
        self.b.hatch(x, y, l, w, self.S["gear"][0] if how.get("mat") is None else how["mat"], not how.get("one"))

    def do_hopper(self, x, y, l, w, how):
        """Ore doors: two leaves, straps in line with the rams that shut them."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        c = self.c(y, how)
        b.doors(d, how.get("mat", S["leaf"]), np.abs(c) < 0.4, frame="steel2")
        b.ink((d > 0.6) & (np.abs(c) > 0.4) & (np.abs(c) < 1.3), "hazard_k")
        for s in (-0.6, 0.6):
            b.ink((d > 0.6) & (np.abs(b.x2 - x - s * l) < 0.7) & (np.abs(c) > 0.4), S["rib"])

    def do_chute(self, x, y, l, w, how):
        """Slag chutes, still hot, behind bars."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        n = how.get("n", 2)
        px = 2 * l / n
        u = np.abs(np.mod(b.x2 - x + l, px) - px / 2)
        s = np.where(d > 0, np.minimum(px * 0.38 - u, d), -9)
        b.ink((d > 0) & (s <= 0), S["rib"])
        b.dig(s > 0, 4, "ember")
        b.ink(s > 0.8, "furnace")
        b.sheet((s > 0) & (np.mod(self.c(y, how), 1.7) < 0.6), S["rib"], 2)

    def do_belt(self, x, y, l, w, how):
        """The ore belt, seen through a slot."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        b.ink((d <= 0) & (d > -1.1), S["line"])
        b.dig(d > 0, 4, "dark")
        b.ink((d > 0.5) & b.every(1.66, 0.9), "steel2")
        b.ink((d > 0.9) & b.every(6.6, 1.2), "ore_grey")

    def do_tanks(self, x, y, l, w, how):
        """Round tanks lying side by side, half sunk, a cap on each."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        n = how.get("n", 3)
        px = 2 * l / n
        u = np.abs(np.mod(b.x2 - x + l, px) - px / 2) / (px / 2)
        c = self.c(y, how)
        mat, lit = how.get("mat", S["pipe"][0]), how.get("lit", S["pipe"][1])
        b.dig((d > 0) & (u > 0.86), 3, "dark")
        b.dig((d > 0) & (u > 0.6) & (u <= 0.86), 1, None)
        b.ink((d > 0) & (u <= 0.86), mat)
        b.ink((d > 0) & (u < 0.22), lit)
        b.ink((d > 0) & (u <= 0.86) & (np.abs(np.abs(c) - w * 0.62) < 0.5), "gunmetal2")
        b.ink((d <= 0) & (d > -b.f * 2), S["frame"])

    def do_blister(self, x, y, l, w, how):
        """A long glazed blister with lit cabins behind it."""
        b, S = self.b, self.S
        c = self.c(y, how)
        q = 1 - np.sqrt(((b.x2 - x) / l) ** 2 + (c / w) ** 2)
        b.ink(q > 0, S["frame"])
        b.dig(q > 0.12, 1, how.get("mat", "glass"))
        g = q > 0.2
        b.ink(g & (np.mod(np.floor(b.x2 / 1.5), 3) == 0) & (np.abs(c) < w * 0.45), how.get("lit", "window"))
        b.ink(g & (np.abs(b.x2 + c * 0.9 - x - l * 0.4) < 0.8), "engine_dim")
        b.ink((q > 0.12) & ((np.abs(np.mod(b.x2 - x, l * 0.5) - l * 0.25) < 0.4) | (np.abs(c) < 0.3)), S["frame"])

    def do_windows(self, x, y, l, w, how):
        """A row of lit windows."""
        b = self.b
        d = self.dist(x, y, l, w, how)
        b.dig(d > 0, 1, "dark")
        b.ink((d > b.f * 0.9) & b.every(2.0, 1.2), how.get("mat", "window"))

    def do_cross(self, x, y, l, w, how):
        """The rescue mark."""
        b = self.b
        r = min(l, w)
        c = self.c(y, how)
        b.ink(b.disc(x, y, r) > 0, "white")
        b.ink((b.disc(x, y, r) > 0) & (b.disc(x, y, r) < 0.7), "red")
        b.ink((np.maximum(np.abs(b.x2 - x), np.abs(c)) < r * 0.62) & (np.minimum(np.abs(b.x2 - x), np.abs(c)) < r * 0.2), "red")

    def do_winch(self, x, y, l, w, how):
        """A drum of cable in a well, the hook at the front."""
        b, S = self.b, self.S
        d = self.dist(x, y, l, w, how)
        c = self.c(y, how)
        b.ink((d <= 0) & (d > -1.0), S["frame"])
        b.dig(d > 0, 4, "dark")
        drum = (d > 0.6) & (np.abs(b.x2 - x + l * 0.35) < l * 0.42)
        b.sheet(drum, "copper", 3)
        b.ink(drum & (np.mod(c, 1.5) < 0.6), "rust2")
        b.ink(drum & (np.abs(c) > w - 1.5), "steel")
        line = (np.abs(c) < 0.5) & (b.x2 > x) & (d > 0)
        b.sheet(line, "steel", 2)
        hook = (np.abs(np.hypot(b.x2 - x - l * 0.68, c) - min(w * 0.45, 1.8)) < 0.6) & (d > 0)
        b.sheet(hook, "hazard", 3)

    def do_coil(self, x, y, l, w, how):
        """Rings of a field emitter."""
        b, S = self.b, self.S
        r = min(l, w)
        d = b.disc(x, y, r)
        glow = how.get("glow", "engine_dim")
        n = how.get("n", 3)
        u = np.mod((r - d) / r * n, 1.0)
        b.ink((d > -1.0) & (d <= 0), S["frame"])
        b.dig((d > 0) & (u < 0.45), 2, glow)
        b.ink((d > 0) & (u >= 0.45), S["rib"])
        b.ink((r - d) < r / n * 0.45, how.get("core", glow))

    def do_garden(self, x, y, l, w, how):
        """Green under glass."""
        b, S = self.b, self.S
        c = self.c(y, how)
        q = 1 - np.sqrt(((b.x2 - x) / l) ** 2 + (c / w) ** 2)
        rng = np.random.default_rng(3)
        n = rng.random((b.sx // 3 + 2, b.sy // 3 + 2)).repeat(3, 0).repeat(3, 1)[:b.sx, :b.sy]
        b.ink(q > 0, S["frame"])
        b.dig(q > 0.12, 2, "leaf2")
        b.ink((q > 0.12) & (n > 0.5), "leaf1")
        b.ink((q > 0.12) & (n > 0.86), "leaf3")
        b.ink((q > 0.12) & ((np.abs(np.mod(b.x2 - x, l * 0.4) - l * 0.2) < 0.4) | (np.abs(c) < 0.35)), S["frame"])

    def do_chequer(self, x, y, l, w, how):
        b = self.b
        d = self.dist(x, y, l, w, how)
        s = max(w * 0.66, b.f * 2)
        k = np.mod(np.floor((b.x2 - x) / s) + np.floor((self.c(y, how) + w) / s), 2)
        b.ink(d > 0, "stencil")
        b.ink((d > 0) & (k == 0), "blue2")

    def do_beacon(self, x, y, l, w, how):
        b = self.b
        d = self.dist(x, y, l, w, how)
        b.ink((d > -1.0) & (d <= 0), "gunmetal2")
        b.dig(d > 0, 1, how.get("mat", "lamp_amber"))
        if "other" in how:
            b.ink((d > 0) & (b.y2 < 0), how["other"])

    def do_pipe(self, x, y, l, w, how):
        """A straight run of pipe along the hull."""
        S = self.S
        self.b.run([(x - l + w, y), (x + l - w, y)], w * 0.62, how.get("mat", S["pipe"][0]), clamp=S["pipe"][1], step=how.get("step", 5.0), both=not how.get("one"))

    def do_text(self, x, y, l, w, how):
        """Letters as big as the place; along the hull unless it is wider than long."""
        b, s = self.b, how["s"]
        px = 2 * w / 5.0 if l >= w else 2 * l / 5.0
        px = max(b.f, np.floor(px / b.f + 0.01) * b.f)
        b.text(s, x, y if how.get("one") or y == 0 else -y, px, how.get("mat", self.S["ink"]), along=l >= w)


def text(s, x, y, px, mat=None, up=False):
    """A piece for `put`: lettering with dots of px, on the port side if y > 0."""
    long = (4 * len(s) - 1) * px / 2 + 0.6
    how = dict(s=s, one=True, bend=3.5)
    if mat:
        how["mat"] = mat
    return ("text", x, y, 2.5 * px + 0.1, long, how) if up else ("text", x, y, long, 2.5 * px + 0.1, how)


def lay(b, spec, feet, seed):
    p = Plan(b, spec, feet)
    p.lay()
    d, c, r = p.S["age"]
    b.age(seed, d, c, r, 9.0)
    return p.missed
