#!/usr/bin/env python3
"""Reads what `yes c | godot -d ... --funcs` (lag_probe.gd) or --perf-funcs
(src/core/perf.gd) printed and lists, per place, the functions that cost most.
  python3 godot/tools/lag_top.py log.txt [place,place] [rows]"""
import re
import sys

place, cur, places = None, None, {}
for line in open(sys.argv[1], errors="ignore"):
    m = re.search(r"FUNCS (\S+)", line)
    if m:
        place, cur = m[1], None
    elif "ACCUMULATED" in line:
        cur = places.setdefault(place, [])
    elif line.startswith("FRAME:"):
        cur = None
    elif cur is not None:
        m = re.match(r"\d+:(\S+?)::(\d+)::(.*)", line)
        if m:
            cur.append([m[1].replace("res://src/", "") + ":" + m[2] + " " + m[3], 0.0, 0.0, 0])
            continue
        m = re.search(r"total: ([\d.e+-]+)/\d+ %\s+self: ([\d.e+-]+)/\d+ % tcalls: (\d+)", line)
        if m and cur:
            # a function that is still running when the profiler stops wraps round
            t, s = (float(x) * 1000 if float(x) < 1e9 else 0.0 for x in m.group(1, 2))
            cur[-1][1:] = [t, s, int(m[3])]
want = sys.argv[2].split(",") if len(sys.argv) > 2 and sys.argv[2] else list(places)
rows = int(sys.argv[3]) if len(sys.argv) > 3 else 25
for w in want:
    fns = places.get(w, [])
    n = max([f[3] for f in fns if "game.gd" in f[0] and "_process" in f[0]] or [1])
    print(f"===== {w}: {n} frames; ms a frame in the function itself, with what it calls, calls a frame")
    for f in sorted(fns, key=lambda f: -f[2])[:rows]:
        print(f"{f[2] / n:7.2f} {f[1] / n:7.2f} {f[3] / n:8.1f}  {f[0]}")
