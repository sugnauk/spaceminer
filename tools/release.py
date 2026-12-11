#!/usr/bin/env python3
"""Cut a release from the patch-note fragments in changes/.

Each merged change adds one file, changes/<topic>.md:

    bump: patch            (patch = small change or fix, minor = a stage or feature)
    - One short line per player-visible change.

On every push to main, CI runs this script. It takes the largest bump,
raises application/config/version in godot/project.godot, adds a section
to CHANGELOG.md, deletes the fragments and prints the new version.
Unique fragment names mean parallel pull requests never conflict.
"""
import datetime, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHANGES = ROOT / "changes"
PROJECT = ROOT / "godot" / "project.godot"
LOG = ROOT / "CHANGELOG.md"
ORDER = {"patch": 0, "minor": 1, "major": 2}

def main() -> int:
    frags = sorted(p for p in CHANGES.glob("*.md") if p.name.lower() != "readme.md")
    if not frags:
        print("no changes")
        return 0
    bump, notes = "patch", []
    for f in frags:
        text = f.read_text(encoding="utf-8")
        m = re.search(r"^bump:\s*(patch|minor|major)\s*$", text, re.M)
        if m and ORDER[m.group(1)] > ORDER[bump]:
            bump = m.group(1)
        notes += [ln.rstrip() for ln in text.splitlines() if ln.strip().startswith("- ")]
    proj = PROJECT.read_text(encoding="utf-8")
    cur = re.search(r'config/version="(\d+)\.(\d+)\.(\d+)"', proj)
    major, minor, patch = (int(x) for x in cur.groups())
    if bump == "major":
        major, minor, patch = major + 1, 0, 0
    elif bump == "minor":
        minor, patch = minor + 1, 0
    else:
        patch += 1
    ver = f"{major}.{minor}.{patch}"
    PROJECT.write_text(proj.replace(cur.group(0), f'config/version="{ver}"'), encoding="utf-8")
    today = datetime.date.today().isoformat()
    section = f"## v{ver} ({today})\n\n" + "\n".join(notes or ["- Maintenance."]) + "\n\n"
    log = LOG.read_text(encoding="utf-8") if LOG.exists() else "# Changelog\n\n"
    head, _, rest = log.partition("\n## ")
    log = head.rstrip() + "\n\n" + section + ("## " + rest if rest else "")
    LOG.write_text(log, encoding="utf-8")
    (ROOT / "release_notes.md").write_text("\n".join(notes) + "\n", encoding="utf-8")
    for f in frags:
        f.unlink()
    print(ver)
    return 0

if __name__ == "__main__":
    sys.exit(main())
