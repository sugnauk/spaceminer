"""Commodities and station inventories (galaxy redesign task 8.1).

COMMODITIES  twelve legal trade goods in three tiers: four raw, four
             processed, four manufactured. `base` is the list price in CR a
             unit. careers/merchant.gd reads them as GOODS (key order is the
             trade terminal's order). Contraband stays in careers/contraband.gd.
ECONOMY_TRADE  what a system's economy adds to its station market on top of
             its identity's three exports and three imports
             (content_identity.py): the raw and processed goods the identity
             data predates. `sells` are stocked high and sold cheap, `buys`
             are wanted and bought dear. careers/market.gd keeps the stock.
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

# economy (content_identity.py ECONOMIES key): extra goods its station trades
ECONOMY_TRADE = {
    "settled": dict(sells=[], buys=["volatiles"]),
    "mining": dict(sells=["bulkore"], buys=["volatiles"]),
    "ice": dict(sells=["volatiles"], buys=["alloys"]),
    "resort": dict(sells=["biomass"], buys=["alloys"]),
    "relic": dict(sells=[], buys=["volatiles"]),
    "capital": dict(sells=[], buys=["biomass"]),
    "trade": dict(sells=["alloys"], buys=["bulkore"]),
    "finance": dict(sells=[], buys=["biomass"]),
    "military": dict(sells=[], buys=["alloys"]),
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
