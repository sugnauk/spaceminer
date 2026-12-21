"""Commodities and station inventories (galaxy redesign task 8.1).

COMMODITIES  twelve legal trade goods in three tiers: four raw, four
             processed, four manufactured. `base` is the list price in CR a
             unit. careers/merchant.gd reads them as GOODS (key order is the
             trade terminal's order). Contraband stays in careers/contraband.gd.
MAKES        (8.2) what each processed and manufactured good is made from.
             A station uses the inputs it trades (buys or makes itself);
             one unit of each per unit made. Raw goods are extracted.
LOCAL_WORKS  (8.2) economies whose goods come from what is lying about
             (salvage yards strip wrecks), so they need no inputs.
ECONOMY_TRADE  what a system's economy adds to its station market on top of
             its identity's three exports and three imports
             (content_identity.py): the raw and processed goods the identity
             data predates. `sells` are stocked high and sold cheap, `buys`
             are wanted and bought dear. careers/market.gd keeps the stock.
MATERIAL_GOODS  (one economy, stage 1) the station commodity each crafting
             material trades as. Buying a material at an exchange takes
             value/base units of its good out of the local station's store
             (only where the station makes it); selling one puts them into a
             store that uses it. Rare finds (crystals, exotics, radioactives)
             and the top of the industry chain are not listed: they keep the
             old exchange price. Names are content.json RES names.
"""

# key: name, cat, base (CR a unit)
COMMODITIES = {
    "water": dict(name="Water ice", cat="raw", base=14),
    "bulkore": dict(name="Bulk ore", cat="raw", base=18),
    "volatiles": dict(name="Volatile gas", cat="raw", base=20),
    "biomass": dict(name="Biomass", cat="raw", base=12),
    "food": dict(name="Hydroponic food", cat="processed", base=22),
    "coolant": dict(name="Reactor coolant", cat="processed", base=38),
    "alloys": dict(name="Refined alloys", cat="processed", base=44),
    "plating": dict(name="Hull plating", cat="processed", base=56),
    "parts": dict(name="Machine parts", cat="manufactured", base=48),
    "meds": dict(name="Medical supplies", cat="manufactured", base=64),
    "textiles": dict(name="Luxury textiles", cat="manufactured", base=90),
    "cores": dict(name="Data cores", cat="manufactured", base=120),
}
CATS = ["raw", "processed", "manufactured"]

# good: inputs (a station uses those it trades; at least one must be)
MAKES = {
    "food": ["biomass", "water"],
    "coolant": ["volatiles", "water"],
    "alloys": ["bulkore"],
    "plating": ["alloys", "bulkore"],
    "parts": ["alloys", "plating"],
    "meds": ["biomass", "volatiles"],
    "textiles": ["biomass"],
    "cores": ["parts", "coolant"],
}
LOCAL_WORKS = ["salvage"]

MATERIAL_GOODS = {
    "bulkore": ["Iron", "Copper", "Titanium", "Cobalt", "Tungsten", "Nickel", "Silicon", "Aluminium", "Lithium"],
    "water": ["Ice", "Methane ice", "Nitrogen ice"],
    "volatiles": ["Hydrogen", "Helium-3"],
    "alloys": ["Refined iron", "Steel", "Copper wire", "Titanium alloy"],
    "plating": ["Hull plating"],
    "parts": ["Silicon wafer", "Electronics", "Machinery"],
    "coolant": ["Coolant", "Fuel cells"],
    "cores": ["Superconductor"],
}

# economy (content_identity.py ECONOMIES key): extra goods its station trades
ECONOMY_TRADE = {
    "settled": dict(sells=[], buys=["volatiles", "alloys"]),
    "mining": dict(sells=["bulkore"], buys=["volatiles"]),
    "ice": dict(sells=["volatiles"], buys=["alloys"]),
    "resort": dict(sells=["biomass"], buys=["alloys"]),
    "relic": dict(sells=[], buys=["volatiles"]),
    "capital": dict(sells=[], buys=["biomass", "coolant"]),
    "trade": dict(sells=["alloys"], buys=["bulkore", "biomass"]),
    "finance": dict(sells=[], buys=["biomass"]),
    "military": dict(sells=[], buys=["alloys", "water"]),
    "industry": dict(sells=[], buys=["alloys", "bulkore"]),
    "refining": dict(sells=["alloys"], buys=["bulkore"]),
    "shipyard": dict(sells=[], buys=["alloys"]),
    "hive": dict(sells=["volatiles"], buys=["biomass"]),
    "brood": dict(sells=["biomass"], buys=["bulkore"]),
    "electronics": dict(sells=[], buys=["volatiles"]),
    "customs": dict(sells=["biomass"], buys=["alloys"]),
    "transit": dict(sells=[], buys=["volatiles"]),
    "salvage": dict(sells=["alloys"], buys=[]),
    "listening": dict(sells=[], buys=["volatiles"]),
}


def material_goods(res):
    """{RES index (as str): good key} from MATERIAL_GOODS, checked."""
    names = {r["name"]: i for i, r in enumerate(res)}
    out = {}
    for k, mats in MATERIAL_GOODS.items():
        assert k in COMMODITIES, f"material good {k} is a commodity"
        for m in mats:
            assert m in names, f"material {m} is a RES name"
            i = names[m]
            assert res[i].get("use", "craft") != "money", f"{m}: money ores sell on delivery"
            assert str(i) not in out, f"{m} listed twice"
            assert 0.2 <= res[i]["value"] / COMMODITIES[k]["base"] <= 12, f"{m}: value too far from {k}"
            out[str(i)] = k
    return out


def validate_market(identity, economies, old_goods):
    """Twelve goods, four per tier; the identity's goods all exist; every
    economy is covered; nothing is both sold and bought at one station; and
    every good is sold somewhere and bought somewhere."""
    assert len(COMMODITIES) == 12, "twelve commodities"
    for c in CATS:
        assert sum(1 for v in COMMODITIES.values() if v["cat"] == c) == 4, f"four {c} goods"
    for k in old_goods:
        assert k in COMMODITIES, f"identity good {k} is a commodity"
    assert set(ECONOMY_TRADE) == set(economies), "every economy has a trade entry"
    sold, bought = set(), set()
    for key, idn in identity.items():
        ex = ECONOMY_TRADE[idn["economy"]]
        sells = list(idn["exports"]) + ex["sells"]
        buys = list(idn["imports"]) + ex["buys"]
        assert not set(sells) & set(buys), f"{key} both sells and buys {set(sells) & set(buys)}"
        assert len(set(sells)) == len(sells) and len(set(buys)) == len(buys), f"{key} lists a good twice"
        for k in sells + buys:
            assert k in COMMODITIES, f"{key}: unknown good {k}"
        sold.update(sells)
        bought.update(buys)
    for k in COMMODITIES:
        assert k in sold and k in bought, f"{k} is sold and bought somewhere"
    # 8.2: every made good has a recipe, and every station that makes one
    # trades at least one of its inputs (so cutting supply stops it)
    for k, v in COMMODITIES.items():
        assert (k in MAKES) == (v["cat"] != "raw"), f"{k}: recipe only for made goods"
    for k, ins in MAKES.items():
        for i in ins:
            assert i in COMMODITIES and i != k, f"{k}: bad input {i}"
    for key, idn in identity.items():
        if idn["economy"] in LOCAL_WORKS:
            continue
        ex = ECONOMY_TRADE[idn["economy"]]
        trades = set(idn["exports"]) | set(idn["imports"]) | set(ex["sells"]) | set(ex["buys"])
        for k in list(idn["exports"]) + ex["sells"]:
            if k in MAKES:
                assert set(MAKES[k]) & trades, f"{key} makes {k} with none of {MAKES[k]}"
