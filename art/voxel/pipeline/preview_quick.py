"""Quick review render of exported voxel models, no Blender needed.

    python3 art/voxel/pipeline/preview_quick.py vx_ship_kestrel [more ...] [--px 3]

Reads art/voxel/source/<name>.vox and writes art/voxel/previews/quick/<name>.png:
a top view (as the game sees it from above, nose to the right) beside a 3/4
side view, flat-shaded with the shared palette, plus a 1.8 m pilot marker
for scale (scale = metres per voxel, default 0.18; pass --m 0.27 etc.).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxlib as V  # noqa: E402

OUT = os.path.join(V.ROOT, "previews", "quick")


def colours():
    pal = np.zeros((256, 3), dtype=np.float32)
    for i, (_n, hexc, emit, _m) in enumerate(V.MATERIALS):
        pal[i] = V.hex_rgb(hexc)
    pal[V.TINT_VEIN] = (220, 160, 70)
    pal[V.TINT_CRYSTAL] = (80, 230, 220)
    return pal


def render(name, px=3, m_per_vox=0.18):
    grid = V.read_vox(os.path.join(V.SOURCE, name + ".vox"))
    sx, sy, sz = grid.shape
    pal = colours()
    idx = np.argwhere(grid > 0)
    mats = grid[idx[:, 0], idx[:, 1], idx[:, 2]]
    # --- top view: highest voxel per column, shaded by height
    top = np.zeros((sy, sx, 3), dtype=np.float32)
    hmap = np.full((sx, sy), -1)
    order = np.argsort(idx[:, 2])
    for (x, y, z), mt in zip(idx[order], mats[order]):
        hmap[x, y] = z
        top[sy - 1 - y, x] = pal[mt] * (0.55 + 0.45 * z / max(1, sz - 1))
    # --- 3/4 view from the port side, slightly above: x right, z up, y depth
    W = sx + sy // 2 + 2
    H = sz + sy // 2 + 2
    side = np.zeros((H, W, 3), dtype=np.float32)
    zbuf = np.full((H, W), -1e9)
    for (x, y, z), mt in zip(idx, mats):
        u = x + (sy - 1 - y) // 2
        v = H - 1 - (z + (sy - 1 - y) // 2)
        d = -y + z * 0.01
        if 0 <= u < W and 0 <= v < H and d > zbuf[v, u]:
            zbuf[v, u] = d
            shade = 1.0 if (z + 1 >= sz or grid[x, y, z + 1] == 0) else 0.72
            side[v, u] = pal[mt] * shade
    img_top = Image.fromarray(np.clip(top, 0, 255).astype(np.uint8)).resize((sx * px, sy * px), Image.NEAREST)
    img_side = Image.fromarray(np.clip(side, 0, 255).astype(np.uint8)).resize((W * px, H * px), Image.NEAREST)
    pad = 16
    out = Image.new("RGB", (img_top.width + img_side.width + pad * 3, max(img_top.height, img_side.height) + pad * 2 + 20), (24, 26, 32))
    out.paste(img_top, (pad, pad + 20))
    out.paste(img_side, (img_top.width + pad * 2, pad + 20))
    d = ImageDraw.Draw(out)
    length_m = sx * m_per_vox
    d.text((pad, 4), "%s  %dx%dx%d vox  ~%.0f m long at %.2f m/vox" % (name, sx, sy, sz, length_m, m_per_vox), fill=(230, 230, 230))
    # 1.8 m pilot marker beside the side view
    ph = max(1, int(round(1.8 / m_per_vox))) * px
    x0 = img_top.width + pad * 2 + img_side.width - 6
    d.rectangle([x0, pad + 20 + img_side.height - ph, x0 + max(2, px), pad + 20 + img_side.height], fill=(255, 80, 200))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".png")
    out.save(path)
    return path


if __name__ == "__main__":
    args = sys.argv[1:]
    px = 3
    mpv = 0.18
    if "--px" in args:
        px = int(args[args.index("--px") + 1])
    if "--m" in args:
        mpv = float(args[args.index("--m") + 1])
    names = [a for i, a in enumerate(args) if not a.startswith("--") and (i == 0 or args[i - 1] not in ("--px", "--m"))]
    for n in names:
        print(render(n, px, mpv))
