#!/usr/bin/env python3
"""Reads logs of soak_probe.gd: each error once, how often, and where.
    python3 godot/tools/soak_top.py log1.txt [log2.txt ...]"""
import re
import sys

errors, slow, bad = {}, [], []
for path in sys.argv[1:]:
    place = "start-up"
    lines = open(path, errors="replace").read().split("\n")
    for i, line in enumerate(lines):
        line = re.sub(r"\x1b\[[0-9;]*m", "", line)
        if line.startswith("PLACE "):
            place = line[6:]
        elif re.match(r"(STUCK|REFUSED|BROKEN) ", line):
            bad.append(line)
        elif line.startswith("SLOW "):
            slow.append((int(re.search(r"took (\d+) ms", line)[1]), line))
        elif re.match(r"(SCRIPT ERROR|ERROR|WARNING|USER ERROR):", line):
            at = ""
            for later in lines[i + 1:i + 6]:
                m = re.search(r"at: (.*)|\[0\] (.*)", later)
                if m and ("res://" in later or not at):
                    at = m[1] or m[2]
                    if "res://" in later:
                        break
            row = errors.setdefault((line, at), [0, []])
            row[0] += 1
            if place not in row[1]:
                row[1].append(place)
for (line, at), (n, places) in sorted(errors.items(), key=lambda e: -len(e[1][1])):
    print(f"{n:6d}x in {len(places):3d} places  {line}\n        {at}\n        {', '.join(places[:4])}")
print(f"\n{len(bad)} not reached, or broken numbers in the save")
print("\n".join(bad))
print(f"\n{len(slow)} slow frames, the longest:")
for _ms, line in sorted(slow, reverse=True)[:40]:
    print(line)
