"""What is on the underside of every ship, a row each, for belly_plan.py.

A row says what the ship does for a living: a bomber has bomb doors, a hauler
its freight lift, a miner its ore doors, a carrier its drone wells. Lengths
are hull units from the middle, x forward, y to both sides. GEAR (the feet of
the landing gear, from landing_gear.gd) is in belly_gear.json; tools/belly_gear.gd
writes it again when a hull or its legs change.
"""
from belly_plan import text as T

RED = dict(mark="war_red")
HOT = dict(hot=True)
SHUT = dict(shut=True)

SHIPS = {
    # ------------------------------------------------------------ Optimus
    "prospector": dict(style="opt", cuts=(-22, -2, 18), put=[
        ("hopper", -12, 0, 8, 8), ("lens", 5, 0, 3, 3), ("belt", 24, 0, 8, 2), ("grille", -29, 0, 3.4, 7, HOT), ("nozzle", 26, 8, 2.4, 2.4), ("pipe", -2, 11, 20, 1), T("16", 13, 6.5, 0.8, up=True)]),
    "skiff": dict(style="opt", cuts=(-14, 4), put=[
        ("hopper", -8, 0, 5.4, 5.4), ("lens", 3.4, 0, 2.2, 2.2), ("belt", 13, 0, 5, 1.4), ("grille", -19, 0, 2.2, 4.6, HOT), ("hatch", 12, 5, 2, 1.4)]),
    "cutter": dict(style="opt", cuts=(-28, -8, 12, 28), put=[
        ("belt", 12, 0, 10, 2.4), ("lens", -5, 0, 3.2, 3.2), ("hopper", -20, 0, 7, 5), ("grille", -37, 0, 4, 4.4, HOT), ("chute", -8, 16, 6, 3.4, dict(n=2)), ("nozzle", 24, 15, 2.8, 2.8),
        ("nozzle", -38, 16, 2.8, 2.8), T("40", 2, 13, 0.8, up=True)]),
    "forge": dict(style="opt", cuts=(-34, -12, 10), put=[
        ("chute", -28, 0, 9, 7, dict(n=4)), ("hopper", -8, 0, 7, 7), ("lens", 6, 0, 3.4, 3.4), ("belt", 20, 0, 8, 2), ("pipe", -10, 9.8, 26, 1.1), ("nozzle", 26, 7, 2.2, 2.2), ("grille", -40, 0, 3, 5, HOT)]),
    "badger": dict(style="opt", cuts=(-20, 0), put=[
        ("hopper", -14, 0, 8, 6), ("lens", 1, 0, 3, 3), ("belt", 11, 0, 6, 1.8), ("pipe", -8, 9, 16, 1), ("grille", -28, 0, 3, 5, HOT), ("hatch", 6, 6, 2.2, 1.6)]),
    "quarryman": dict(style="opt", cuts=(-26, -6, 14), put=[
        ("hopper", -27, 0, 8, 8), ("cells", -7, 0, 8, 8, dict(n=3, rows=3, mat="opt_iron", mark="hazard")), ("lens", 9, 0, 3.6, 3.6), ("belt", 23, 0, 8, 2.2), ("nozzle", 12, 22, 3, 3),
        ("grille", -40, 0, 3, 8, HOT), ("hatch", 32, 19, 4, 2)]),
    "mattock": dict(style="opt", cuts=(-24, 0, 24), two=("opt_iron", 1), put=[
        ("cells", -30, 0, 8, 4.6, dict(n=4, rows=2, mat="opt_iron")), ("lens", -14, 0, 3.8, 3.8), ("pipe", 10, 4.6, 16, 1), ("belt", 10, 0, 14, 1.6), ("hopper", -8, 17, 9, 6, dict(mat="opt_iron")),
        ("nozzle", 30, 14, 3.4, 3.4), ("nozzle", -30, 18, 3.4, 3.4), ("hatch", 14, 14, 3, 2)]),
    "dragline": dict(style="opt", cuts=(-44, -22, 0), put=[
        ("hopper", -30, 7.4, 9, 6), ("hopper", -10, 7.4, 8, 6), ("belt", 7, 0, 11, 2.6), ("lens", -48, 0, 4.4, 4.4), ("chute", -57, 0, 4, 9, dict(n=2)), ("pipe", -24, 18, 28, 1.1),
        ("nozzle", 8, 14, 3.6, 3.6), T("190", -36, 28, 1.0)]),
    "cauldron": dict(style="opt", cuts=(-30, -4, 22), two=("opt_iron", 1), put=[
        ("coil", 3, 0, 12, 12, dict(glow="ember", core="furnace", n=4)), ("chute", -36, 0, 7, 12, dict(n=3)), ("lens", 24, 0, 4, 4), ("pipe", 0, 15, 20, 1.2), ("hopper", -6, 27, 9, 6, dict(mat="opt_iron")),
        ("nozzle", 32, 27, 4.4, 4.4), ("nozzle", -39, 27, 4.4, 4.4)]),
    "derrick": dict(style="opt", cuts=(-46, -28, -10, 8), put=[
        ("hopper", -40, 8, 7, 6), ("hopper", -20, 8, 7, 6), ("coil", 2, 0, 8, 8, dict(glow="ember", n=3)), ("cargo", -4, 14, 5, 4), ("grille", -54, 0, 4, 10, HOT),
        ("pipe", -26, 17.6, 28, 1.2), ("nozzle", 12, 13, 3.4, 3.4)]),
    "bastion": dict(style="opt", cuts=(-34, -12, 10, 30), put=[
        ("hopper", -22, 7.6, 8, 5.6), ("hopper", -2, 7.6, 8, 5.6), ("lens", 14, 0, 4.4, 4.4), ("belt", 31, 0, 11, 2.4), ("grille", -42, 0, 4, 11, HOT), ("coil", 30, 30, 8, 8, dict(glow="lamp_amber", core="steel2")),
        ("coil", -31, 30, 8, 8, dict(glow="lamp_amber", core="steel2")), ("nozzle", 24, 11, 3.6, 3.6), ("cells", 12, 13, 5, 3, dict(n=4, rows=2, mat="opt_iron", mark="war_red"))]),
    "scrapjaw": dict(style="opt", cuts=(-34, -10, 12), put=[
        ("hopper", -24, 0, 11, 10), ("lens", 1, 0, 5, 5), ("winch", 14, 0, 6, 4), ("cells", -24, 17, 9, 4.6, dict(n=4, rows=2, mat="opt_iron")), ("grille", -44, 0, 3.6, 10, HOT), ("nozzle", 3, 17, 3.2, 3.2),
        ("hatch", -8, 14, 2.6, 2), ("pipe", -20, 11.8, 14, 0.9)]),
    "worldbreaker": dict(style="opt", cuts=(-48, -28, -8, 12, 28), put=[
        ("hopper", -38, 9, 7.6, 7), ("hopper", -18, 9, 7.6, 7), ("hopper", 2, 9, 7.6, 7), ("belt", 24, 0, 13, 3.4), ("lens", -56, 0, 4.4, 4.4), ("chute", 22, 14, 7, 5, dict(n=3)), ("pipe", -14, 20, 38, 1.3),
        ("nozzle", 36, 17, 4, 4), ("nozzle", -55, 18, 5, 5)]),
    # -------------------------------------------------------------- Atlas
    "mule": dict(style="atlas", cuts=(-34, -12, 12, 30), put=[
        ("cargo", -12, 0, 14, 9), ("lens", 10, 0, 3.4, 3.4), ("cells", 22, 0, 6, 5, dict(n=3, rows=2)), ("grille", -35, 0, 4, 7), ("nozzle", 34, 7, 2, 2), T("ATLAS", -10, 13, 0.6)]),
    "packhorse": dict(style="atlas", cuts=(-38, -18, 2, 22), put=[
        ("cargo", -28, 10, 8.4, 7), ("cargo", -8, 10, 8.4, 7), ("cargo", 12, 10, 8.4, 7), ("lens", 26, 0, 4, 4), ("pipe", -12, 0, 30, 1.2), ("grille", -44, 0, 4, 9), ("nozzle", 32, 9, 2.8, 2.8), T("160", 38, 0, 0.8, up=True)]),
    "leviathan": dict(style="atlas", cuts=(-44, -22, 0, 22, 42), put=[
        ("cargo", -33, 12, 9.4, 9), ("cargo", -11, 12, 9.4, 9), ("cargo", 11, 12, 9.4, 9), ("cargo", 32, 11, 9, 8), ("lens", 48, 0, 5, 5), ("grille", -55, 0, 5, 12), ("nozzle", 52, 18, 4.6, 4.6), ("nozzle", -54, 22, 4.6, 4.6),
        T("LEVIATHAN", 0, 0, 0.7)]),
    "lodestar": dict(style="atlas", cuts=(-50, -30, -12), put=[
        ("coil", -18, 0, 9, 9, dict(glow="tractor_dim", core="tractor")), ("hopper", -39, 0, 9, 9), ("grille", -56, 0, 3.4, 8), ("nozzle", -30, 16, 3, 3), ("pipe", -34, 12.6, 14, 0.9), ("beacon", 36, 0, 1.6, 1.6)]),
    "drover": dict(style="atlas", cuts=(-32, 24), put=[
        ("cargo", -31, 0, 7, 8), ("lens", 24, 0, 3, 3), ("ramp", 33, 0, 5, 3), ("hatch", -31, 11, 3, 1.4), ("nozzle", 24, 7, 1.8, 1.8), T("46", 41, 0, 0.6, up=True)]),
    "bullock": dict(style="atlas", cuts=(-26, -4, 20), put=[
        ("winch", -14, 0, 10, 6), ("coil", 8, 0, 7.6, 7.6, dict(glow="tractor_dim", core="tractor")), ("cargo", 27, 0, 7, 7), ("grille", -32, 0, 3.6, 9), ("nozzle", 20, 14, 3, 3), ("nozzle", -28, 15, 3, 3),
        ("tanks", -4, 14, 10, 3.4, dict(n=4)), ("grille", -20, 34, 5, 4)]),
    "percheron": dict(style="atlas", cuts=(-30, -8, 14, 34), put=[
        ("cells", -19, 0, 10, 8, dict(n=5, rows=4, mat="gunmetal", mark="war_red")), ("lens", -2, 0, 4, 4), ("cells", 13, 0, 9, 7, dict(n=4, rows=3, mat="gunmetal", mark="war_red")), ("cargo", 32, 0, 6.6, 5),
        ("nozzle", 24, 14, 3.4, 3.4), ("nozzle", -32, 16, 3.4, 3.4), ("grille", -38, 0, 3.4, 10), ("pipe", -8, 14, 16, 1), T("80", 44, 0, 0.8, up=True)]),
    "dray": dict(style="atlas", cuts=(-40, -20, 0, 20, 38), put=[
        ("cargo", -30, 11, 8.4, 8.4), ("cargo", -9, 11, 8.4, 8.4), ("cargo", 11, 11, 8.4, 8.4), ("cargo", 32, 0, 9, 8), ("lens", 48, 0, 4.4, 4.4), ("pipe", -10, 0, 28, 1.4), ("grille", -46, 0, 4, 11),
        ("nozzle", 32, 19, 4, 4), ("nozzle", 48, 12, 3, 3), T("360", 0, 24, 1.0)]),
    "teamster": dict(style="atlas", cuts=(-54, -18, 36, 52), put=[
        ("lens", 44, 0, 4, 4), ("winch", 24, 0, 5, 4), ("ramp", 54, 0, 5, 3.4), ("grille", 26, 28, 4, 4), ("nozzle", 34, 9, 2.4, 2.4)]),
    "clydesdale": dict(style="atlas", cuts=(-52, 52), put=[
        ("cargo", 50, 0, 7, 11), ("lens", 60, 0, 3.4, 3.4), ("lens", -51, 0, 5, 5), ("grille", -52, 15, 4, 7), ("nozzle", 50, 17, 3.4, 3.4), ("hatch", -51, 26, 3, 2), T("820", 41.6, 0, 0.7, up=True)]),
    # ------------------------------------------------------------ WarTech
    "hound": dict(style="war", cuts=(-24, -6, 14), slash=[(12, 0, 8, "war_red")], put=[
        ("bay", -21, 0, 8, 5, dict(mat="steel2", mark="lamp_amber")), ("lens", -2, 0, 3, 3), ("eye", 18, 0, 3, 3), ("grille", 8, 0, 3.4, 4), ("tubes", -12, 16.6, 8, 2, dict(n=4)), T("71", -9, 4, 0.5, up=True)]),
    "talon": dict(style="war", cuts=(-24, -8, 12), put=[
        ("grille", -31, 0, 4.4, 6, HOT), ("bay", -14, 0, 7, 3.6), ("lens", 1, 0, 2.4, 2.4), ("eye", 24, 0, 2, 2), ("hatch", 10, 0, 3, 1.6), ("hatch", -8, 10, 2.4, 1.2)]),
    "gemini": dict(style="war", cuts=(-24, -4, 14), slope=0.0, put=[
        ("bay", -12, 14, 8, 2.8), ("lens", -14, 0, 2.6, 2.6), ("eye", 10, 0, 2.2, 2.2), ("grille", -29, 14, 4, 2.8, HOT), ("hatch", 20, 14, 3, 1.6), ("windows", -2, 0, 4, 1)]),
    "lancer": dict(style="war", cuts=(-26, -8, 10, 24), slash=[(16, 0, 8, "war_red")], put=[
        ("bay", -18, 0, 9, 5.4, dict(n=2)), ("lens", -2, 0, 3.4, 3.4), ("cells", 9, 0, 5, 4, dict(n=3, rows=2, mat="steel2")), ("eye", 26, 0, 2.2, 2.2), ("grille", -22, 16, 6, 2.6, HOT), ("nozzle", 2, 16, 2.4, 2.4),
        ("grille", -36, 0, 3, 5)]),
    "halberd": dict(style="war", cuts=(-28, -8, 12, 28), slash=[(20, 0, 10, "war_red")], put=[
        ("ramp", -31, 0, 7, 5), ("bay", -12, 0, 8, 6), ("lens", 3, 0, 3.6, 3.6), ("cells", 14, 0, 5, 4.4, dict(n=3, rows=3, mat="steel2", mark="war_red")), ("eye", 30, 0, 2.8, 2.8), ("pipe", 6, 9, 12, 0.9),
        ("grille", 10, 30, 6, 2.4), ("nozzle", -18, 10, 2.2, 2.2)]),
    "harrow": dict(style="war", cuts=(-28, -8, 12, 28), put=[
        ("ramp", -33, 0, 10, 7), ("bay", -8, 0, 10, 7.4, dict(n=2, mat="steel2", mark="hazard")), ("lens", 9, 0, 3.6, 3.6), ("windows", 20, 0, 6, 1.2), ("eye", 32, 0, 2.6, 2.6), ("nozzle", 18, 7, 2.4, 2.4),
        ("grille", -26, 22, 8, 3, HOT), ("nozzle", -6, 21, 3, 3)]),
    "paragon": dict(style="war", cuts=(-46, -26, -6, 14, 32), put=[
        ("cells", -36, 0, 9, 8, dict(n=4, rows=4, mat="steel2", mark="war_red")), ("bay", -14, 0, 10, 7, dict(n=2)), ("lens", 5, 0, 4.4, 4.4), ("cargo", 18, 0, 6, 6), ("tubes", -28, 17, 14, 2.6, dict(n=7)),
        ("nozzle", 8, 17, 4, 4), ("nozzle", -52, 17, 4.4, 4.4), ("grille", -53, 0, 4, 10, HOT), ("eye", 50, 13, 2.4, 2.4), T("PARAGON", -4, 11, 0.62)]),
    "stiletto": dict(style="war", cuts=(-26, -10, 8, 22), put=[
        ("grille", -32, 0, 5, 3, HOT), ("lens", -3, 0, 2, 2), ("bay", -16, 0, 6, 2.6), ("eye", 18, 0, 1.6, 1.6), ("hatch", 8, 0, 3, 1.4)]),
    "partisan": dict(style="war", cuts=(-10, 6, 20), put=[("lens", 0, 0, 2.4, 2.4), ("eye", 22, 0, 1.6, 1.6), ("bay", -12, 0, 6, 2.2), ("grille", -30, 12, 4, 2, HOT), ("hatch", 11, 0, 3, 1.4)]),
    "tusker": dict(style="war", cuts=(-16, 2, 18), put=[
        ("tanks", 9, 0, 8, 4, dict(n=6, mat="brass", lit="copper")), ("lens", -5, 0, 2.6, 2.6), ("bay", -15, 0, 6, 3.4), ("pipe", 24, 0, 7, 1.4), ("hatch", -27, 0, 3, 1.6), ("grille", -2, 11.6, 6, 1.6)]),
    "broadsword": dict(style="war", cuts=(-40, -18, 2, 26), put=[
        ("bay", -28, 0, 10, 3.4), ("grille", -44, 11, 6, 3, HOT), ("lens", 14, 0, 3, 3), ("tubes", -14, 11, 10, 2.4, dict(n=5)), ("eye", 40, 0, 2, 2), ("cells", 27, 0, 5, 3, dict(n=3, rows=2, mat="steel2")),
        ("nozzle", 8, 11, 2.6, 2.6)]),
    "cataphract": dict(style="war", cuts=(-20, 0, 18), put=[
        ("fan", -5, 30, 11.5, 11.5), ("ramp", -20, 0, 8, 5.4), ("bay", -1, 0, 7, 5), ("lens", 12, 0, 3.2, 3.2), ("eye", 26, 0, 3, 3), ("cells", 19, 0, 2.6, 3, dict(n=1, rows=2))]),
    "warhammer": dict(style="war", cuts=(-46, -22, 2, 26, 48), slope=0.0, put=[
        ("bay", -18, 0, 15, 4.4, dict(n=3, mark="war_red")), ("bay", 20, 0, 14, 4.4, dict(n=3, mark="war_red")), ("lens", 1, 0, 2.8, 2.8), ("eye", 46, 0, 3, 3), ("windows", 56, 0, 5, 1.2), ("grille", -44, 0, 5, 3.6),
        ("cells", -22, 14, 5, 3, dict(n=3, rows=2, mat="war_gun"))]),
    "bombard": dict(style="war", cuts=(-34, -12, 10, 32), slash=[(-12, 14, 40, "war_red")], put=[
        ("tubes", -10, 21, 10, 7, dict(n=3, rows=2, tip="war_red")), ("bay", -14, 0, 12, 4.6, dict(n=2)), ("lens", 5, 0, 3.6, 3.6), ("cells", 20, 0, 9, 4, dict(n=5, rows=2, mat="steel2", mark="war_red")), ("eye", 40, 0, 2.6, 2.6),
        ("grille", -36, 0, 6, 4), ("nozzle", 4, 14, 3.4, 3.4), T("6", -24, 30, 1.4, up=True)]),
    "poleaxe": dict(style="war", cuts=(30, 46), slope=0.0, put=[
        ("cells", 44, 14, 8, 8, dict(n=4, rows=4, mat="war_gun", mark="war_red")), ("lens", 41, 0, 4, 4), ("tubes", 56, 26, 5, 2.4, dict(n=2)), ("grille", -46, 14, 4, 8, HOT), ("lens", -51, 0, 4, 4, dict(glow=("ember", "furnace"))),
        ("nozzle", 34, 26, 3.4, 3.4), T("50", -52, 23, 0.8)]),
    "culverin": dict(style="war", cuts=(-42, -30, -6, 20), slope=0.0, put=[
        ("cells", -34, 0, 5, 12, dict(n=2, rows=6, mat="steel2")), ("bay", 2, -29, 14, 4.4, dict(one=True, n=2)), ("lens", -56, 0, 4, 4), ("grille", -52, 30, 5, 4, HOT), ("eye", 26, -28, 3, 3, dict(one=True)),
        ("hatch", -14, -29, 3, 2, dict(one=True))]),
    "buckler": dict(style="war", tone="dark", wipe=True, cuts=(-16, 2, 14), put=[
        ("coil", -8, 0, 8, 8, dict(glow="engine_dim", core="engine", n=4)), ("bay", 7, 0, 5.4, 3.6), ("eye", 18, 0, 2, 2), ("grille", -20, 0, 2.4, 6), ("hatch", 0, 11, 2.6, 1.6), ("nozzle", -14, 9, 2.2, 2.2)]),
    "mace": dict(style="war", tone="dark", wipe=True, cuts=(-24, -2, 20, 36), put=[
        ("bay", -22, 0, 10, 7, dict(n=2, mark="war_red")), ("lens", -5, 0, 4.4, 4.4), ("cells", 9, 0, 7, 7, dict(n=3, rows=3, mat="war_gun", mark="war_red")), ("eye", 32, 0, 3.4, 3.4), ("tubes", -8, 17, 12, 3, dict(n=5)),
        ("nozzle", 24, 14, 3.4, 3.4), ("nozzle", -30, 15, 3.4, 3.4), T("4", 24, 0, 1.4, up=True)]),
    "claymore": dict(style="war", tone="dark", wipe=True, cuts=(-50, -30, -10, 10, 30, 50), slash=[(56, 0, 14, "war_red2"), (51, 0, 14, "war_red2")], put=[
        ("cells", -44, 0, 9, 11, dict(n=4, rows=6, mat="war_gun", mark="war_red")), ("bay", -20, 0, 11, 8, dict(n=2)), ("lens", 0, 0, 5, 5), ("tubes", 20, 0, 12, 5, dict(n=6, rows=2)), ("cargo", -20, 13.6, 8, 3.6),
        ("eye", 44, 0, 3.4, 3.4), ("nozzle", 6, 12, 4, 4), ("nozzle", -58, 14, 4.6, 4.6), ("grille", -58, 0, 3.6, 8, HOT)]),
    "katar": dict(style="war", cuts=(-22, -4, 14), put=[
        ("grille", -16, 24, 9, 3, HOT), ("bay", -16, 0, 7, 3.6), ("lens", -2, 0, 2.8, 2.8), ("eye", 24, 0, 2, 2), ("cells", 9, 0, 4.6, 3, dict(n=3, rows=2, mat="steel2")), ("hatch", 4, 23, 3, 1.6), ("grille", -29, 0, 3, 3.6)]),
    "glaive": dict(style="war", cuts=(-26, -8, 8, 24), put=[
        ("coil", -4, 15, 5.4, 5.4, dict(glow="lamp_amber", core="steel2")), ("bay", -18, 0, 7, 3.6), ("lens", -4, 0, 2.8, 2.8), ("eye", 26, 0, 2, 2), ("cells", 8, 0, 4.6, 3, dict(n=3, rows=2, mat="steel")), ("grille", -28, 11, 4, 3, HOT)]),
    # -------------------------------------------------------------- Helix
    "sparrow": dict(style="helix", cuts=(-18, -4, 10), put=[
        ("eye", 14, 0, 2.2, 2.2), ("lens", 0, 0, 2.6, 2.6), ("grille", -20, 0, 4, 3), ("collar", -10, 0, 3, 3), ("grille", -11, 10, 3.6, 2.2), ("hatch", -4, 9, 2, 1.4), T("SP-4", -15, 14, 0.5, "helix_white2")]),
    "swift": dict(style="helix", cuts=(-24, -10, 6), put=[
        ("grille", -27, 0, 5, 3, HOT), ("lens", -8, 0, 2.6, 2.6), ("eye", 10, 0, 2, 2), ("hatch", 0, 0, 2.6, 1.6), ("grille", -20, 9.4, 5, 1.8), T("9", -18, 16, 1.2, "helix_white2", up=True), ("nozzle", -8, 7, 1.8, 1.8)]),
    "petrel": dict(style="helix", cuts=(-22, -6, 10), put=[
        ("cells", -13, 0, 7, 4, dict(n=5, rows=3, mat="solar")), ("lens", 0, 0, 2.8, 2.8), ("eye", 15, 0, 2.6, 2.6), ("grille", -26, 0, 4, 3), ("eye", 9, 0, 2, 2), ("hatch", -4, 10, 2.4, 1.2)]),
    "tern": dict(style="helix", cuts=(-26, -10, 6), slash=[(-2, 0, 7, "war_red")], put=[
        ("coil", 9, 0, 3.6, 3.6, dict(glow="helix_glow", core="helix_glow")), ("bay", -20, 0, 7, 4), ("lens", -6, 0, 3, 3), ("tubes", 28, 5, 4, 1.4, dict(n=3)), ("hatch", 2, 0, 1.8, 1.6), ("grille", -30, 0, 2.6, 3.6)]),
    "cruiser": dict(style="helix", cuts=(-26, -6, 12), keel=0, put=[
        ("cargo", -20, 0, 9, 6), ("lens", -4, 0, 3.4, 3.4), ("eye", 17, 0, 2.6, 2.6), ("collar", 7, 0, 3.4, 3.4), ("nozzle", -30, 7, 2.4, 2.4), ("grille", -10, 9, 5, 1.8), T("01", -30, 19, 0.8, "helix_white2", up=True)]),
    "seeker": dict(style="helix", cuts=(-26, -10, 8, 22), put=[
        ("eye", 24, 0, 2.6, 2.6), ("eye", 16, 0, 3, 3), ("eye", 8, 0, 3, 3), ("lens", -1, 0, 3, 3), ("cargo", -15, 0, 6, 5), ("grille", -31, 0, 5, 5), ("grille", -13, 15, 5, 2.4), ("hatch", -8, 21, 2.4, 1.6), ("nozzle", -6, 8, 1.8, 1.8)]),
    "lifeline": dict(style="helix", cuts=(-30, -10, 10), put=[
        ("cross", -34, 0, 5.6, 5.6), ("ramp", -20, 0, 7, 6, dict(mat="helix_white2")), ("lens", -7, 0, 3.8, 3.8), ("collar", 4, 0, 4, 4), ("eye", 18, 0, 2.6, 2.6), ("cross", -8, 18.6, 3, 3), ("grille", -24, 18.6, 6, 2.4),
        ("nozzle", 24, 18.6, 2, 2), ("beacon", 11, 7, 1.2, 1.2, dict(mat="lamp_red"))]),
    "eclipse": dict(style="umbra", cuts=(-26, -4, 18), line=False, put=[
        ("bay", -22, 0, 9, 4), ("lens", -7, 0, 3, 3), ("eye", 6, 0, 3, 3, dict(glow="helix_glow")), ("eye", 16, 0, 2.6, 2.6, dict(glow="helix_glow")), ("collar", 28, 0, 2.4, 2.4), ("grille", -22, 13, 5, 2.4), ("nozzle", -6, 13, 2.4, 2.4)]),
    "heron": dict(style="helix", cuts=(-40, -20, 4, 18), put=[
        ("collar", -36, 0, 5, 5), ("lens", -11, 0, 4, 4), ("cargo", -23, 0, 4.6, 4.6), ("eye", 6, 0, 3, 3), ("eye", 14, 0, 2.6, 2.6), ("windows", 26, 0, 5, 1.2), ("grille", -44, 0, 3, 5), ("cells", -9, 24, 5, 3, dict(n=4, rows=2, mat="solar")),
        ("cells", -9, 40, 6, 6, dict(n=4, rows=4, mat="solar")), ("cells", -9, 14, 6, 3, dict(n=4, rows=2, mat="solar"))]),
    "albatross": dict(style="helix", cuts=(-46, -28, 14, 30, 46), put=[
        ("cargo", -30, 0, 8, 5.6), ("lens", -52, 0, 4, 4), ("collar", 20, 0, 4.4, 4.4), ("eye", 36, 0, 4, 4), ("eye", 48, 0, 3.4, 3.4), ("cells", -43, 23, 6, 7, dict(n=4, rows=5, mat="solar")), ("grille", -58, 0, 2.6, 6), ("tubes", 28, 7, 4, 1.4, dict(n=3))]),
    "condor": dict(style="helix", cuts=(-36, -14, 10, 32), slope=0.0, put=[
        ("eye", 14, 0, 5.4, 5.4, dict(glow="helix_glow")), ("collar", 0, 0, 4.4, 4.4), ("lens", -13, 0, 4.4, 4.4), ("cargo", -28, 0, 7, 5.4), ("cells", -46, 12, 4, 7, dict(n=3, rows=5, mat="solar")), ("eye", 34, 25, 2.8, 2.8),
        ("eye", 26, 25, 2.8, 2.8), ("grille", -36, 25, 7, 3), ("tubes", 4, 25, 8, 1.8, dict(n=5)), ("nozzle", -20, 25, 2.8, 2.8), T("CONDOR", -14, 25, 0.6)]),
    "kingfisher": dict(style="helix", cuts=(-32, -10, 12, 32), put=[
        ("cross", -30, 0, 6, 6), ("ramp", -14, 0, 8, 6, dict(mat="helix_white2")), ("lens", 3, 0, 5, 5), ("winch", 17, 0, 6, 3.6), ("eye", 31, 0, 3.4, 3.4), ("collar", 41, 0, 2.8, 2.8), ("nozzle", -20, 11, 2.4, 2.4),
        ("beacon", 26, 7, 1.4, 1.4, dict(mat="lamp_red")), ("cross", -12, 25, 3.4, 3.4), ("grille", -20, 40, 6, 3)]),
    # ------------------------------------------------------------ Corvane
    "pilgrim": dict(style="corv", cuts=(-26, -8, 12, 28), keel=3.2, keel_x=(6, 40), put=[
        ("cargo", -30, 0, 6, 5), ("drone", -17, 0, 5.6, 5.4), ("lens", -4, 0, 3.2, 3.2), ("coil", -8.6, 21, 5, 5, dict(glow="teal_glow_dim", core="teal_glow")), ("eye", 14, 0, 2.2, 2.2), ("nozzle", 20, 6, 2, 2), ("windows", 28, 0, 5, 1)]),
    "tender": dict(style="corv", cuts=(-34, -14, 6, 26), keel=4, keel_x=(20, 48), put=[
        ("drone", -23, 27, 7, 7), ("drone", 2, 27, 7, 7, SHUT), ("drone", 28, 27, 7, 7), ("cargo", -30, 0, 8, 7), ("lens", -8, 0, 4.6, 4.6), ("cells", 10, 0, 7, 5, dict(n=4, rows=3, mark="teal_glow_dim")), ("eye", 32, 0, 3, 3),
        ("grille", -48, 0, 4, 8), ("nozzle", 24, 9, 3, 3), ("nozzle", -36, 11, 2.6, 2.6)]),
    "halyard": dict(style="corv", cuts=(-24, -4, 16, 32), put=[
        ("drone", -29, 0, 5, 4), ("belt", 12, 0, 26, 2.4), ("lens", -18, 0, 2.8, 2.8), ("tubes", -8, 9, 8, 1.8, dict(n=5)), ("nozzle", 24, 8.6, 1.8, 1.8), ("grille", -20, 9.6, 3, 2)]),
    "castellan": dict(style="corv", cuts=(-32, -10, 12, 32), keel=4.4, keel_x=(18, 46), put=[
        ("coil", -6, 0, 11, 11, dict(glow="corv_gold2", core="lamp_amber", n=4)), ("lens", 11, 0, 4, 4), ("bay", -30, 0, 8, 6), ("cells", -10, 19, 9, 4.4, dict(n=6, rows=3, mark="corv_gold")), ("nozzle", 24, 12, 3.4, 3.4),
        ("nozzle", -32, 15, 3.4, 3.4), ("eye", 30, 0, 2.6, 2.6)]),
    "consul": dict(style="corv", cuts=(-24, -4, 16, 34), put=[
        ("cargo", -18, 0, 8, 5), ("lens", -3, 0, 3.8, 3.8), ("coil", 9, 0, 5, 5, dict(glow="teal_glow_dim", core="teal_glow")), ("eye", 24, 0, 2.8, 2.8), ("windows", 34, 0, 5, 1), ("cells", 6, 15.6, 7, 2.8, dict(n=5, rows=2)),
        ("nozzle", -8, 15.6, 2.8, 2.8), ("grille", -32, 0, 4, 4)]),
    "chamberlain": dict(style="corv", cuts=(-38, -20, 4), put=[
        ("drone", 7, 0, 8, 6.4), ("drone", -30, 9, 6, 6), ("drone", 0, 22, 6.4, 6.4, SHUT), ("lens", -30, 0, 3.6, 2.8), ("cargo", -5, 0, 4, 5), ("cross", -18, 18, 3.4, 3.4), ("nozzle", 18, 22, 3.4, 3.4), ("grille", -42, 0, 3, 8), ("pipe", -20, 0, 6, 1)]),
    "seneschal": dict(style="corv", cuts=(-36, -14, 8, 30, 46), slope=0.0, put=[
        ("drone", -36, 0, 7, 7), ("drone", -18, 0, 7, 7), ("drone", 0, 0, 7, 7, SHUT), ("belt", 24, 0, 13, 3), ("lens", 46, 0, 4.4, 4.4), ("cargo", -30, 23, 9, 6), ("tubes", -8, 23, 9, 4, dict(n=5, rows=2)), ("nozzle", 14, 23, 4, 4),
        ("grille", 28, 23, 5, 4), T("90", 38, 20, 1.0, up=True)]),
    "palatine": dict(style="corv", cuts=(-46, -26, -4, 18, 38), put=[
        ("cargo", -44, 0, 7, 6), ("bay", -26, 0, 8, 5), ("coil", -7, 0, 7, 7, dict(glow="corv_gold2", core="lamp_amber", n=4)), ("lens", 8, 0, 4, 4), ("cells", 20, 0, 6, 4.6, dict(n=4, rows=3, mark="corv_gold")), ("eye", 36, 0, 3, 3),
        ("tubes", -22, 20, 8, 5, dict(n=4, rows=3)), ("nozzle", -4, 17, 3.6, 3.6), ("windows", 46, 0, 5, 1.2)]),
    "margrave": dict(style="corv", cuts=(-46, -28, -10, 8, 26, 44, 60), slope=0.15, keel=4.6, keel_x=(-8, 68), put=[
        ("cells", -38, 18, 10, 8, dict(n=5, rows=4, mark="corv_gold")), ("cargo", -40, 0, 10, 7), ("bay", -18, 0, 9, 6, dict(n=2)), ("lens", 0, 0, 4.4, 4.4), ("tubes", -12, 18, 10, 4, dict(n=5, rows=2)), ("nozzle", 12, 14, 4.4, 4.4),
        ("nozzle", -52, 11, 3.4, 3.4), ("eye", 40, 0, 3.4, 3.4), T("MARGRAVE", 20, 0, 0.88)]),
    # -------------------------------------------------------------- Umbra
    "vesper": dict(style="umbra", cuts=(-20, 2), put=[("bay", -13, 0, 8, 4.6), ("lens", 2, 0, 2.4, 2.4), ("eye", 14, 0, 1.8, 1.8), ("grille", -30, 0, 3, 7), ("grille", -20, 15, 3, 2.4), ("hatch", -8, 10, 2.4, 1.4)]),
    "starling": dict(style="umbra", cuts=(-20, -4, 12), put=[("bay", -12, 0, 7, 3), ("lens", 2, 0, 2, 2), ("eye", 18, 0, 1.6, 1.6), ("grille", -29, 0, 4, 3, HOT), ("grille", -26, 12, 3.6, 2)]),
    "flint": dict(style="umbra", cuts=(-22, 0, 18), put=[("bay", -8, 0, 11, 5, dict(mark="umbra_violet")), ("lens", 9, 0, 2.6, 2.6), ("eye", 20, 0, 2, 2), ("grille", -26, 0, 3, 8), ("nozzle", -4, 11, 2, 2)]),
    "nightjar": dict(style="umbra", cuts=(-26, -4, 22), slope=0.62, put=[
        ("bay", -14, 0, 13, 6, dict(n=2)), ("bay", -8, 14, 8, 3.4), ("lens", 5, 0, 3.2, 3.2), ("eye", 20, 0, 2.6, 2.6), ("grille", -26, 20, 4, 3), ("nozzle", -2, 27, 2.6, 2.6), ("hatch", 32, 0, 3, 2)]),
    "ghostrunner": dict(style="umbra", cuts=(-24, -6, 12), put=[
        ("hatch", -14, 0, 9, 5, dict(mat="umbra_black")), ("lens", 0, 0, 2.8, 2.8), ("eye", 24, 0, 1.8, 1.8), ("nozzle", 12, 0, 2.4, 2.4), ("grille", -34, 0, 3.4, 4), ("grille", -3, 14, 4, 2)]),
    "wraith": dict(style="umbra", cuts=(-26, -6, 12), put=[
        ("hopper", -20, 0, 8, 7, dict(mat="gunmetal2")), ("lens", -4, 0, 3.6, 3.6), ("belt", 12, 0, 9, 1.8), ("grille", -34, 0, 3, 8), ("nozzle", -10, 16, 2.8, 2.8), ("grille", -26, 11.4, 4, 2)]),
    "blackcap": dict(style="umbra", cuts=(-40, -14, 12, 36), put=[
        ("grille", -26, 22, 8, 3.4, HOT), ("bay", -22, 0, 10, 2.6), ("lens", -4, 0, 2.4, 2.4), ("eye", 32, 0, 2, 2), ("eye", 26, 0, 2, 2), ("eye", 38, 0, 1.8, 1.8), ("nozzle", -6, 22, 2.8, 2.8), ("bay", 8, 0, 6, 2.2)]),
    "hawkmoth": dict(style="umbra", cuts=(-30, -8, 16), put=[
        ("bay", -14, 5.6, 11, 3, dict(mark="umbra_violet")), ("eye", 24, 0, 2.2, 2.2), ("grille", -34, 0, 3.4, 7), ("nozzle", -12, 14, 2, 2)]),
    "duskwing": dict(style="umbra", cuts=(-44, -18, 8, 30), put=[
        ("tanks", -22, 13, 9, 3.4, dict(n=3, mat="war_gun", lit="gunmetal")), ("grille", -40, 13, 4, 3, HOT), ("bay", -26, 0, 11, 2.8), ("lens", -4, 0, 3, 3), ("bay", 10, 0, 7, 2.6), ("eye", 34, 0, 2.2, 2.2)]),
    "strix": dict(style="umbra", cuts=(-42, -20, 2, 24), put=[
        ("bay", -28, 0, 11, 3.4, dict(n=2)), ("bay", -8, 0, 7, 3.4), ("eye", 30, 0, 2.4, 2.4), ("grille", -44, 11, 4, 3, HOT), ("grille", -14, 12, 5, 2.4), ("nozzle", -22, 24, 2.6, 2.6)]),
    "nocturne": dict(style="umbra", cuts=(-14, 4, 22), slope=0.95, put=[
        ("bay", 1, 7.4, 8, 3), ("lens", -13, 0, 3, 3), ("eye", 24, 0, 2.4, 2.4), ("windows", 16, 0, 4, 1, dict(mat="umbra_seam")), ("grille", -4, 27, 4, 2.4), ("nozzle", 2, 14, 2.2, 2.2)]),
    "cormorant": dict(style="umbra", cuts=(-58, -38, -18, 2), slope=0.35, put=[
        ("bay", -28, 6, 14, 4, dict(n=2, mark="umbra_violet")), ("lens", -5, 0, 3.6, 3.6), ("grille", -62, 0, 5, 10, HOT), ("cargo", -48, 0, 6, 5), ("eye", 10, 0, 2, 2), ("eye", 44, 0, 1.6, 1.6), ("grille", -44, 24, 7, 3)]),
    "merlin": dict(style="umbra", cuts=(-14, 4), slope=1.1, put=[("lens", -2, 0, 2.6, 2.6), ("bay", -12, 0, 6, 3.4, dict(bend=3.5)), ("eye", 10, 0, 2, 2), ("grille", -22, 0, 2.6, 4)]),
    "goshawk": dict(style="umbra", cuts=(-20, 2, 24), slope=1.0, put=[
        ("collar", 2, 0, 6.4, 6.4, dict(bend=3.5)), ("bay", -17, 0, 8, 5, dict(bend=3.5)), ("lens", 15, 0, 3, 3, dict(bend=3.5)), ("eye", 26, 0, 2.2, 2.2, dict(bend=3.5)), ("grille", -30, 0, 3, 4, dict(bend=3.5)), ("nozzle", -4, 16, 2.6, 2.6, dict(bend=3.5))]),
    "gyrfalcon": dict(style="umbra", wipe=True, cuts=(-50, -30, -10, 10, 30, 50), slope=0.8, put=[
        ("cells", 4, 0, 14, 7, dict(n=4, rows=2, mat="umbra_black", mark="umbra_violet", bend=4)), ("bay", -28, 0, 12, 8, dict(n=2, bend=4)), ("lens", 26, 0, 4.6, 4.6, dict(bend=4)), ("eye", 40, 0, 3.4, 3.4, dict(bend=4)),
        ("cargo", -50, 0, 7, 7, dict(bend=4)), ("nozzle", -28, 13, 3.6, 3.6, dict(bend=4)), ("nozzle", 24, 11, 3.4, 3.4, dict(bend=4))]),
    "scythe": dict(style="bone", cuts=(-34, -14, 6), put=[
        ("bay", -26, 0, 9, 6, dict(mark="war_red")), ("lens", -8, 0, 4, 4), ("cells", 5, 0, 6, 5, dict(n=3, rows=3, mat="gunmetal", mark="war_red")), ("grille", -40, 0, 4, 7, HOT), ("eye", 44, 0, 3.4, 3.4, dict(glow="ember")), ("grille", -14, 26, 5, 3)]),
    # --------------------------------------------------------- Tidewright
    "barnacle": dict(style="tide", cuts=(-20, -4, 12), put=[
        ("cargo", -14, 0, 8, 6), ("winch", 5, 0, 6, 4), ("lens", 16, 0, 3, 3), ("grille", -26, 0, 3, 5), ("eye", 0, 9, 2, 2), ("eye", -8, 10, 2, 2), ("eye", 8, 9, 2, 2)]),
    "stevedore": dict(style="tide", cuts=(-50, 38), slope=0.0, put=[
        ("lens", 36, 0, 5, 5), ("winch", -49, 0, 6, 6), ("cargo", 36, 17, 6, 8), ("grille", -50, 13, 4, 4), ("nozzle", 50, 29, 3, 3), ("pipe", -10, 0, 30, 1.6), ("hatch", 30, 9, 2, 2)]),
    "limpet": dict(style="tide", cuts=(-9, 9), slope=0.0, put=[
        ("coil", 0, 0, 9, 9, dict(glow="tractor_dim", core="tractor", n=3)), ("hatch", 13, 0, 2, 2.4), ("hatch", -13, 0, 2, 2.4), ("eye", 0, 13, 2, 2), ("eye", 9, 9.6, 1.8, 1.8), ("eye", -9, 9.6, 1.8, 1.8)]),
    "cuttle": dict(style="tide", cuts=(-26, -8, 10, 26), put=[
        ("cargo", -16, 0, 8, 5), ("lens", 0, 0, 3.6, 3.6), ("eye", 12, 0, 3, 3), ("eye", 22, 0, 2.6, 2.6), ("eye", 31, 0, 2.2, 2.2), ("grille", -32, 0, 4, 5), ("windows", 5, 8, 6, 1)]),
    "trawler": dict(style="tide", cuts=(-32, -12, 10, 30), put=[
        ("cargo", -22, 0, 11, 8), ("coil", 3, 0, 8, 8, dict(glow="tractor_dim", core="tractor")), ("winch", 21, 0, 7, 5), ("eye", 38, 0, 3, 3), ("grille", -40, 0, 4, 10), ("eye", -16, 14, 2.4, 2.4), ("eye", -8, 14, 2.4, 2.4), ("eye", 0, 14, 2.4, 2.4),
        ("nozzle", 18, 12, 2.6, 2.6), ("nozzle", -30, 14, 2.6, 2.6)]),
    "floe": dict(style="tide", cuts=(-34, -12, 10, 30), put=[
        ("winch", -26, 0, 9, 6), ("tubes", -8, 0, 7, 6, dict(n=3, rows=2, tip="steel")), ("lens", 9, 0, 4.4, 4.4), ("cargo", 24, 0, 7, 6), ("eye", 40, 0, 3, 3), ("grille", -40, 0, 4, 9), ("nozzle", 14, 13, 3, 3), ("nozzle", -30, 14, 3, 3), ("eye", -8, 14, 2.2, 2.2)]),
    "dredger": dict(style="tide", cuts=(-34, -10, 14, 36), slope=0.0, put=[
        ("hopper", -10, 0, 9, 9, dict(mat="ochre")), ("hopper", 10, 0, 9, 9, dict(mat="ochre")), ("lens", -36, 0, 6, 6), ("winch", 30, 0, 6, 7), ("cargo", -22, 26, 8, 5), ("eye", 0, 26, 2.8, 2.8), ("eye", 9, 26, 2.8, 2.8), ("nozzle", 30, 26, 3.4, 3.4),
        ("grille", -40, 26, 5, 4)]),
    "capstan": dict(style="tide", cuts=(-22, -4, 14), slope=0.0, put=[
        ("lens", 30, 0, 3.6, 3.6), ("cargo", -14, 31, 7, 3.6), ("grille", -30, 31, 4, 3), ("nozzle", 20, 24, 3, 3), ("eye", 3, 31, 2.4, 2.4), ("eye", 27, 13, 2.2, 2.2)]),
    "turbot": dict(style="tide", cuts=(-18, 0, 18), slope=0.0, line="ok", put=[
        ("lens", 0, 0, 4.6, 4.6), ("cargo", -12, 0, 5.4, 6), ("hatch", 12, 0, 4, 5, dict(mat="ivory2")), ("hatch", 28, 20, 4, 1.8), ("nozzle", -20, 15, 3.4, 3.4), ("nozzle", 12, 14, 2.8, 2.8), ("grille", -25, 0, 2.8, 9), ("pipe", 0, 9.4, 11, 0.9)]),
    # ----------------------------------------------------------- Halcyon
    "sojourn": dict(style="hal", cuts=(-34, -14, 8, 28), put=[
        ("blister", 6, 0, 11, 5), ("lens", -11, 0, 4, 4), ("cross", -22, 0, 3.6, 3.6), ("cargo", -34, 0, 6, 5), ("eye", 26, 0, 2.8, 2.8), ("grille", -45, 0, 3.6, 4), ("windows", 6, 7.8, 9, 0.9), ("nozzle", -14, 20, 3.4, 3.4), ("nozzle", -26, 36, 2.4, 2.4)]),
    "mistral": dict(style="hal", cuts=(-22, -4, 14), put=[("blister", 5, 0, 7, 2.8), ("lens", -8, 0, 2.6, 2.6), ("grille", -24, 0, 4, 3, HOT), ("eye", 19, 0, 1.8, 1.8), ("hatch", -15, 0, 2.6, 1.6)]),
    "sirocco": dict(style="hal", cuts=(-24, -6, 12, 28), put=[("blister", 8, 0, 8, 2.8), ("lens", -6, 0, 2.6, 2.6), ("grille", -28, 0, 4, 2.6), ("grille", -28, 9.6, 4, 2.4, HOT), ("eye", 24, 0, 1.8, 1.8), ("hatch", -16, 0, 3, 1.6), T("7", -14, 19, 1.0, "ivory", up=True)]),
    "aurelia": dict(style="hal", cuts=(-26, -10), put=[("cargo", -16, 0, 6, 4.4), ("lens", -4, 0, 3, 3), ("grille", -30, 0, 3, 3.4)]),
    # ---------------------------------------------- police, pirates, aliens
    "outrider": dict(style="police", cuts=(-26, -8, 10, 26), put=[
        ("bay", -20, 0, 8, 4.4, dict(mark="blue")), ("lens", -4, 0, 3, 3), ("chequer", 6, 0, 3, 5), ("eye", 17, 0, 2.6, 2.6), ("beacon", 25, 3.4, 1.4, 1, dict(mat="lamp_red", other="lamp_blue")), ("grille", -31, 0, 3, 4),
        ("chequer", -20, 14, 8, 1.6), T("POLICE", -20, 19, 0.5, "stencil")]),
    "gaff": dict(style="raider", cuts=(-22, -4, 14), put=[
        ("cargo", -16, 0, 8, 6), ("winch", 1, 0, 6, 4), ("lens", 13, 0, 2.6, 2.6), ("cells", -14, 18, 6, 4, dict(one=True, n=3, rows=2, mat="rusty")), ("grille", -27, 0, 3, 5, HOT), ("hatch", 0, -17, 3, 2, dict(one=True)), ("eye", 21, 0, 1.8, 1.8)]),
    "cantor": dict(style="oruun", cuts=(-24, -8, 8), put=[
        ("coil", -6, 0, 5, 5, dict(glow="gold2", core="lamp_amber")), ("lens", 6, 0, 2.6, 2.6, dict(glow=("oru_lilac", "lamp_amber"))), ("grille", -20, 12, 4, 2.6), ("eye", 14, 0, 1.8, 1.8), ("nozzle", 0, 13, 2.6, 2.6)]),
    "chorale": dict(style="oruun", cuts=(-24, 4, 16, 30), put=[
        ("coil", 5, 12, 5.6, 5.6, dict(glow="gold2", core="lamp_amber")), ("lens", 13, 0, 3, 3, dict(glow=("oru_lilac", "lamp_amber"))), ("eye", 24, 0, 2, 2), ("grille", -36, 0, 4, 4)]),
    "samara": dict(style="thess", wipe=True, cuts=(-24, -6, 12), put=[
        ("garden", 4, 0, 9, 4, dict(bend=6)), ("lens", -8, 0, 3, 3, dict(glow=("oru_lilac", "helix_glow"), bend=6)), ("eye", 20, 0, 2.2, 2.2), ("cargo", -18, 0, 6, 4, dict(bend=6)), ("grille", -30, 0, 4, 3.6, dict(bend=6)), ("nozzle", 0, 20, 2.8, 2.8), ("eye", 10, 18, 2, 2)]),
    "arbour": dict(style="thess", cuts=(-36, -14, 12, 32), put=[
        ("garden", 0, 0, 13, 6.4), ("cargo", -26, 0, 9, 6.6), ("cargo", 24, 0, 8, 6), ("lens", -40, 0, 4, 4, dict(glow=("oru_lilac", "helix_glow"))), ("eye", 38, 0, 2.6, 2.6), ("grille", -47, 0, 3, 5), ("nozzle", -28, 30, 3.2, 3.2), ("eye", 48, 0, 2, 2)]),
}
