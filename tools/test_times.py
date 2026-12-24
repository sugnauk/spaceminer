#!/usr/bin/env python3
"""Write godot/src/tests/times.json, which CI uses to split the tests evenly.

    python3 tools/test_times.py log.txt [log2.txt ...]

Give it the output of test runs with --timings (CI job logs work too). Only
suites in those logs change; run it when the parts have drifted far apart.
"""
import json
import pathlib
import re
import sys

OUT = pathlib.Path(__file__).parent.parent / "godot/src/tests/times.json"
times = json.loads(OUT.read_text()) if OUT.exists() else {}
for name in sys.argv[1:]:
    for m in re.finditer(r"  suite (\w+\.\w+): (\d+) ms", pathlib.Path(name).read_text(errors="replace")):
        times[m[1]] = int(m[2])
OUT.write_text(json.dumps(times, indent=0, sort_keys=True) + "\n")
print(f"{len(times)} suites, {sum(times.values()) / 60000:.1f} minutes")
