#!/usr/bin/env python3
"""Source of truth for Beltbreaker's data tables.

Run `python3 tools/content.py` to regenerate godot/content.json. The script
validates cross-references (recipes, costs, plans, units) and fails if a
resource has no use. Indices of the first entries of RES, HULLS, UNITS,
STRUCTURES and the legacy equipment entries must never change: old saves
store them as integers.
"""
import json, os, sys
from content_codex import ACHIEVEMENTS_V27, CODEX, CODEX_CATS, validate as validate_codex
from content_atlas import ATLAS, validate_atlas
from content_identity import AUTHORITIES as IDENTITY_AUTHORITIES
from content_law import table as law_table, validate_law, POSTS as SEC_POSTS, CONTACTS, TRUST_MAX, ORGS
from content_identity import IDENTITY, ECONOMIES, GOODS as IDENTITY_GOODS
from content_people import PEOPLE, SUCCESSORS, validate_people
from content_story import STORIES, validate_stories
from content_market import COMMODITIES, ECONOMY_TRADE, MAKES, LOCAL_WORKS, validate_market, material_goods

R = ["common", "uncommon", "rare", "epic", "legendary", "mythic"]

# name, colour, base value, rarity, category, source ("rock" or "made")
RES = [
 ("Stone","#a4a5ae",3,0,"mineral","rock"),          # 0  (legacy indices 0-13)
 ("Iron","#b8d0db",7,0,"metal","rock"),
 ("Copper","#dc915e",12,0,"metal","rock"),
 ("Titanium","#6cb6f7",24,1,"metal","rock"),
 ("Cobalt","#8d8dfc",40,1,"metal","rock"),
 ("Crystal","#db86f7",65,2,"crystal","rock"),       # 5
 ("Iridium","#f6d774",110,2,"precious","rock"),
 ("Void matter","#ff829f",180,3,"exotic","rock"),
 ("Tungsten","#9caeb6",32,1,"metal","rock"),
 ("Ice","#b5edff",18,0,"ice","rock"),
 ("Hydrogen","#79e8e8",30,1,"gas","rock"),          # 10
 ("Platinum","#eee5ff",100,2,"precious","rock"),
 ("Void crystal","#f3a8ff",1000,4,"exotic","rock"),
 ("Ancient relic","#ffce69",10000,5,"exotic","rock"),
 ("Nickel","#c9c3a2",9,0,"metal","rock"),
 ("Silicon","#8f9cc0",8,0,"mineral","rock"),        # 15
 ("Aluminium","#d7dde4",10,0,"metal","rock"),
 ("Lithium","#e7a3c4",22,1,"metal","rock"),
 ("Gold","#ffc94a",85,2,"precious","rock"),
 ("Silver","#d9e3ea",45,1,"precious","rock"),
 ("Palladium","#b5f0d0",140,3,"precious","rock"),   # 20
 ("Uranium","#9df25c",95,2,"radioactive","rock"),
 ("Thorium","#c2e870",60,1,"radioactive","rock"),
 ("Methane ice","#8fd6b4",20,0,"ice","rock"),
 ("Helium-3","#ffe3a8",160,3,"gas","rock"),
 ("Nitrogen ice","#a9c4ff",16,0,"ice","rock"),      # 25
 ("Ruby","#ff5a6e",120,2,"crystal","rock"),
 ("Emerald","#4fe39a",150,3,"crystal","rock"),
 ("Diamond","#f2fbff",260,3,"crystal","rock"),
 ("Neutronium","#7e8cff",600,4,"exotic","rock"),
 ("Dark matter","#6a3cff",1400,4,"exotic","rock"),  # 30
 ("Chronite","#39f0ff",3000,5,"exotic","rock"),
 ("Refined iron","#d0dde6",40,0,"refined","made"),
 ("Steel","#9fb3c8",130,1,"refined","made"),
 ("Copper wire","#ffb07a",50,0,"refined","made"),
 ("Titanium alloy","#8fd0ff",120,1,"refined","made"), # 35
 ("Silicon wafer","#b8c4ff",45,0,"refined","made"),
 ("Electronics","#7dffb0",320,2,"component","made"),
 ("Machinery","#e0b980",480,2,"component","made"),
 ("Fuel cells","#ffe46b",170,1,"component","made"),
 ("Superconductor","#c79bff",800,3,"component","made"), # 40
 ("Advanced components","#ff9df0",1900,3,"component","made"),
 ("Quantum core","#5dfff4",5600,4,"component","made"),
 ("Hull plating","#b9c9d6",520,2,"component","made"),
 ("Drone parts","#8af0d0",1150,3,"component","made"),
 ("Coolant","#7fe6ff",90,1,"refined","made"),       # 45
 ("Exotic alloy","#ff7ad9",1800,4,"component","made"),
]
RI = {r[0]: i for i, r in enumerate(RES)}

def m(**kw):
    """Material cost dictionary keyed by resource index string."""
    return {str(RI[k.replace("_", " ").replace("Helium 3", "Helium-3")]): v for k, v in kw.items()}

def mats(d):
    return {str(RI[k]): v for k, v in d.items()}

# Processing recipes. building: refinery or factory. time: seconds per cycle.
RECIPES = [
 dict(key="ref_iron", building="refinery", time=3.0, inp=mats({"Iron":4}), out=mats({"Refined iron":1})),
 dict(key="wire", building="refinery", time=3.0, inp=mats({"Copper":3}), out=mats({"Copper wire":1})),
 dict(key="wafer", building="refinery", time=3.5, inp=mats({"Silicon":4}), out=mats({"Silicon wafer":1})),
 dict(key="ti_alloy", building="refinery", time=4.5, inp=mats({"Titanium":3,"Aluminium":1}), out=mats({"Titanium alloy":1}), plan="refining"),
 dict(key="coolant", building="refinery", time=3.0, inp=mats({"Ice":2,"Nitrogen ice":2}), out=mats({"Coolant":1}), plan="refining"),
 dict(key="steel", building="factory", time=6.0, inp=mats({"Refined iron":2,"Nickel":2}), out=mats({"Steel":1}), plan="steel"),
 dict(key="machinery", building="factory", time=9.0, inp=mats({"Steel":2,"Copper wire":2}), out=mats({"Machinery":1}), plan="steel"),
 dict(key="electronics", building="factory", time=8.0, inp=mats({"Silicon wafer":2,"Copper wire":1,"Lithium":1}), out=mats({"Electronics":1}), plan="electronics"),
 dict(key="fuel", building="factory", time=6.0, inp=mats({"Hydrogen":3,"Lithium":1,"Methane ice":2}), out=mats({"Fuel cells":1}), plan="electronics"),
 dict(key="plating", building="factory", time=8.0, inp=mats({"Steel":2,"Titanium alloy":1,"Tungsten":2}), out=mats({"Hull plating":1}), plan="steel"),
 dict(key="drone_parts", building="factory", time=10.0, inp=mats({"Electronics":1,"Machinery":1,"Cobalt":2}), out=mats({"Drone parts":1}), plan="advanced_mfg"),
 dict(key="supercon", building="factory", time=12.0, inp=mats({"Crystal":2,"Electronics":1,"Iridium":1}), out=mats({"Superconductor":1}), plan="advanced_mfg"),
 dict(key="adv_comp", building="factory", time=14.0, inp=mats({"Machinery":1,"Electronics":2,"Titanium alloy":2,"Crystal":1}), out=mats({"Advanced components":1}), plan="advanced_mfg"),
 dict(key="quantum", building="factory", time=20.0, inp=mats({"Superconductor":2,"Advanced components":1,"Void matter":3}), out=mats({"Quantum core":1}), plan="quantum_fab"),
 dict(key="exotic_alloy", building="factory", time=16.0, inp=mats({"Void matter":2,"Neutronium":1,"Titanium alloy":2}), out=mats({"Exotic alloy":1}), plan="quantum_fab"),
 dict(key="relic_study", building="factory", time=30.0, inp=mats({"Ancient relic":1,"Electronics":2}), out=mats({"Quantum core":2}), plan="xeno"),
]

# Upgrade tracks. ship=1: five marks fitted to one ship at a time, priced by
# its hull class (UP_PRICE), marks 3-5 with materials (UP_MATS), 4-5 earned
# with whoever runs the station (godot/src/core/upgrades.gd). The rest belong
# to the whole company: base x grow^level, or a fixed `cost` list.
UP = [
 dict(key="laser", name="Beam focusing", desc="+30% mining damage per mark.", ship=1, max=5),
 dict(key="engine", name="Thruster tuning", desc="+6% thrust and top speed per mark.", ship=1, max=5),
 dict(key="cargo", name="Cargo compression", desc="+15% of this ship's own hold per mark.", ship=1, max=5),
 dict(key="tractor", name="Tractor emitters", desc="+24 tractor reach and +15% pull per mark.", ship=1, max=5),
 dict(key="range", name="Beam optics", desc="+24 mining range per mark, or +10% digging speed on a ship that drills. Ship guns keep their own range.", ship=1, max=5),
 dict(key="refine", name="Sales network", desc="+4% sale revenue per level, for the whole company.", cost=[5000, 15000, 40000, 90000, 150000], max=5),
 dict(key="droneTech", name="Drone engineering", desc="+35% drone mining damage and room for one more escort drone per level.", base=300, grow=1.6, max=15),
 dict(key="fleetPower", name="Fleet power routing", desc="-7% vehicle power draw per level.", base=500, grow=1.7, max=8),
 dict(key="fuel", name="Fuel tanks", desc="+20% fuel capacity per mark. Refuel free at the station.", ship=1, max=5),
 dict(key="guns", name="Gun calibration", desc="+10% damage from this ship's guns and turrets per mark.", ship=1, max=5),
]
UP_PRICE = {
 "S": [1000, 2000, 4000, 7000, 11000],
 "M": [5000, 10000, 20000, 35000, 55000],
 "L": [15000, 30000, 60000, 105000, 165000],
 "XL": [40000, 80000, 160000, 280000, 440000],
 "X": [40000, 80000, 160000, 280000, 440000],
}
# materials for marks 1-5 on a small ship, and how many times that a class takes
UP_MATS = [{}, {}, mats({"Refined iron": 8}), mats({"Steel": 6}), mats({"Titanium alloy": 6})]
UP_MAT_SCALE = {"S": 1, "M": 2, "L": 3, "XL": 5, "X": 6}

# Equipment. Slots: weapon engine cargo reactor scanner tractor bay cooling aux.
# Legacy index order inside weapon/engine/cargo/reactor/bay is preserved.
EQ = {
 "weapon": [
  dict(name="Mining laser", kind="beam", dmg=1.0, range=150, energy=3, heat=3, cost=0, mass=2, desc="Continuous beam. Efficient and reliable."),
  dict(name="Plasma cutter", kind="plasma", dmg=2.3, range=95, energy=8, heat=13, cost=420, mass=4, desc="Short range, very high output, +40% versus large rocks. Runs hot."),
  dict(name="Seismic charges", kind="charge", dmg=6.0, range=210, energy=14, heat=6, cost=950, mass=5, desc="Fires sticky charges that detonate after 1s, damaging every rock nearby. Best on clusters and fragments."),
  dict(name="Void lance", kind="lance", dmg=4.6, range=245, energy=16, heat=12, cost=4500, mass=6, sold="vharr", mats=m(Void_matter=6), desc="Exotic beam that ignores rock hardness."),
  dict(name="Pulse laser", kind="pulse", dmg=1.45, range=175, energy=3.5, heat=4, cost=300, mass=2, desc="Rapid pulses. Each pulse may crack a weak point for double damage."),
  dict(name="Piercing beam", kind="pierce", dmg=1.0, range=300, energy=7, heat=6, cost=1400, mass=4, mats=m(Refined_iron=8), desc="Long beam that cuts through every rock on its line."),
  dict(name="Chain laser", kind="chain", dmg=1.15, range=160, energy=9, heat=8, cost=2200, mass=4, mats=m(Copper_wire=10), desc="Arcs to four nearby rocks at falling strength. Shreds fragments."),
  dict(name="Industrial cutter", kind="wide", dmg=0.85, range=135, energy=15, heat=11, cost=3600, mass=8, sold="capital", mats=m(Steel=6), desc="Wide cutting arc that hits every rock in front of the ship."),
  dict(name="Heavy mining laser", kind="beam", dmg=2.2, range=185, energy=7, heat=6, cost=2600, mass=5, mats=m(Steel=4, Crystal=2), desc="Upgraded continuous beam with crystal focusing optics."),
  dict(name="Thermal lance", kind="beam", dmg=4.0, range=210, energy=12, heat=11, cost=9000, mass=6, plan="thermal_lance", mats=m(Superconductor=2, Iridium=3), craft=1, desc="Iridium-focused industrial beam."),
  dict(name="Graviton disruptor", kind="graviton", dmg=3.2, range=230, energy=13, heat=5, cost=15000, mass=7, plan="graviton", mats=m(Quantum_core=1, Neutronium=4), craft=1, desc="Unique: shakes rocks apart from within. Ignores hardness and pulls loose ore inward."),
 ],
 "engine": [
  dict(name="Ion drive", thrust=1.0, speed=1.0, turn=1.0, energy=1, mass=2, cost=0, desc="Starter drive."),
  dict(name="Pulse thrusters", thrust=1.3, speed=1.3, turn=1.1, energy=2, mass=3, cost=300, desc="Stronger acceleration."),
  dict(name="Warp impulse", thrust=1.6, speed=1.75, turn=1.0, energy=4, mass=4, cost=1800, desc="High top speed, hungry for power."),
  dict(name="Vector thrusters", thrust=1.35, speed=1.2, turn=1.8, energy=2, mass=3, cost=900, desc="Gimballed nozzles: superb turning and braking."),
  dict(name="Heavy fusion drive", thrust=2.4, speed=1.45, turn=0.9, energy=5, mass=9, cost=6000, sold="concord", mats=m(Machinery=2, Fuel_cells=4), desc="Built for capital hulls: huge thrust, heavy."),
  dict(name="Cryo-hardened drive", thrust=1.4, speed=1.35, turn=1.1, energy=2, mass=4, cost=2400, sold="capital", mats=m(Coolant=6), desc="Ignores frozen-planet acceleration loss."),
  dict(name="Dark matter drive", thrust=2.6, speed=2.2, turn=1.4, energy=6, mass=4, cost=22000, plan="dark_drive", mats=m(Dark_matter=2, Exotic_alloy=1), craft=1, desc="Exotic propulsion with almost no inertia penalty."),
 ],
 "cargo": [
  dict(name="Standard hold", cap=0, mass=0, energy=0, cost=0, desc="Basic hold."),
  dict(name="Compression bay", cap=40, mass=2, energy=1, cost=380, desc="+40 capacity, at most the ship's own hold again."),
  dict(name="Quantum hold", cap=140, mass=2, energy=3, cost=2400, desc="+140 capacity with little mass, at most the ship's own hold again."),
  dict(name="Bulk container racks", cap=220, mass=10, energy=0, cost=1600, mats=m(Steel=4), desc="+220 capacity, at most the ship's own hold again. Very heavy."),
  dict(name="Ore compactor", cap=90, mass=3, energy=2, cost=1100, desc="+90 capacity, at most the ship's own hold again; cargo weighs half as much."),
  dict(name="Shielded hold", cap=60, mass=3, energy=1, cost=1900, desc="+60 capacity, at most the ship's own hold again; uncommon and better minerals sell for +10%."),
  dict(name="Dimensional hold", cap=520, mass=1, energy=6, cost=30000, plan="zero_point", mats=m(Quantum_core=1), craft=1, desc="+520 capacity folded into subspace, at most the ship's own hold again."),
 ],
 "reactor": [
  dict(name="Fission core", output=9, capacitor=60, heat=0, mass=3, cost=0, desc="Starter reactor."),
  dict(name="Fusion core", output=15, capacitor=90, heat=0, mass=4, cost=650, desc="Reliable output for mid-sized ships."),
  dict(name="Antimatter core", output=26, capacitor=140, heat=1, mass=4, cost=3000, desc="High output."),
  dict(name="Thorium breeder", output=34, capacitor=100, heat=5, mass=8, cost=5200, sold="concord", mats=m(Thorium=10, Uranium=4, Steel=4), desc="Huge output but adds heat."),
  dict(name="Supercapacitor stack", output=12, capacitor=420, heat=0, mass=5, cost=2600, mats=m(Copper_wire=12), desc="Low output, enormous reserve for burst weapons."),
  dict(name="Helium-3 fusion core", output=48, capacitor=200, heat=1, mass=6, cost=12000, plan="he3", mats=m(Helium_3=8, Superconductor=1), craft=1, desc="Clean, enormous output."),
  dict(name="Zero-point core", output=80, capacitor=320, heat=0, mass=3, cost=40000, plan="zero_point", mats=m(Quantum_core=2, Chronite=1), craft=1, desc="Exotic energy tap."),
 ],
 "scanner": [
  dict(name="Basic sensor", range=320, rare=0.0, energy=0, mass=1, cost=0, desc="Short-range telemetry."),
  dict(name="Mineral scanner", range=420, rare=0.0, labels=1, energy=1, mass=1, cost=550, desc="Labels rocks with their composition."),
  dict(name="Deep-core scanner", range=520, rare=0.15, labels=2, energy=2, mass=2, cost=2000, desc="Shows ore quantities and rare cores; +15% rare finds."),
  dict(name="Faraday scanner", range=480, rare=0.05, labels=1, shield=1, energy=1, mass=2, cost=1800, sold="capital", desc="Immune to magnetic interference."),
  dict(name="Prospector array", range=700, rare=0.35, labels=2, energy=3, mass=3, cost=6500, sold="concord", mats=m(Electronics=2, Crystal=3, Iridium=2), desc="Wide sweep, +35% rare finds."),
  dict(name="Quantum surveyor", range=1100, rare=0.5, labels=2, shield=1, reveal=1, energy=4, mass=2, cost=24000, plan="quantum_fab", mats=m(Quantum_core=1, Neutronium=3), craft=1, desc="Reveals all rare cores on the minimap."),
  # galaxy task 3.4: region counters (flight/region_fx.gd). fog = share of a
  # region's scanner-range loss this scanner cancels.
  dict(name="Sensor booster", range=460, rare=0.05, labels=1, fog=0.75, energy=2, mass=1, cost=3600, desc="Cuts through sensor fog and dust: cancels three quarters of a region's scanner-range loss."),
 ],
 "tractor": [
  dict(name="Tractor beam", reach=55, rate=14, streams=3, energy=1, mass=1, cost=0, desc="Basic ore retrieval."),
  dict(name="Magnetic field", reach=150, rate=18, streams=4, energy=2, mass=2, cost=250, desc="Much wider reach."),
  dict(name="Graviton tractor", reach=210, rate=34, streams=6, energy=3, mass=3, cost=1500, sold="capital", desc="Fast, wide retrieval."),
  dict(name="Vortex collector", reach=110, rate=70, streams=10, energy=4, mass=4, cost=2800, desc="Short reach, enormous throughput."),
  dict(name="Long-reach tether", reach=360, rate=16, streams=3, energy=2, mass=2, cost=1900, sold="capital", desc="Pulls ore from very far away."),
  dict(name="Swarm tractor", reach=240, rate=55, streams=14, energy=4, mass=3, cost=7500, sold="rust", mats=m(Drone_parts=1), desc="Many parallel micro-beams."),
  dict(name="Singularity funnel", reach=420, rate=140, streams=20, energy=7, mass=3, cost=36000, plan="singularity", mats=m(Dark_matter=2, Quantum_core=1), craft=1, desc="Exotic: drags whole ore fields in."),
 ],
 "bay": [
  dict(name="Empty bay", drones=[], energy=0, mass=0, cost=0, desc="No companions."),
  dict(name="Mining companion", drones=[0], energy=2, mass=2, cost=500, desc="One mining drone escorts you."),
  dict(name="Collector companion", drones=[1], energy=2, mass=2, cost=700, desc="One collector escorts you."),
  dict(name="Dual drone bay", drones=[0,1], energy=4, mass=4, cost=1800, desc="A miner and a collector."),
  dict(name="Robot cradle", drones=[2,0], energy=4, mass=5, cost=3200, sold="capital", desc="Carries a mining robot and a drone."),
  dict(name="Hauler dock", drones=[3,0], energy=4, mass=6, cost=4200, desc="A companion shuttle you can unload into, plus a drone."),
  dict(name="Swarm hangar", drones=[0,0,0,1,1], energy=7, mass=7, cost=9000, sold="rust", mats=m(Drone_parts=2), desc="Five companions."),
 ],
 "cooling": [
  dict(name="Passive radiators", cool=6, buffer=100, energy=0, mass=1, cost=0, desc="Basic heat dissipation."),
  dict(name="Heat sinks", cool=8, buffer=170, energy=0, mass=3, cost=450, desc="Large thermal buffer for bursts."),
  dict(name="Active coolant loop", cool=15, buffer=110, energy=2, mass=2, cost=1200, desc="Pumped coolant for sustained mining."),
  dict(name="Cryogenic chiller", cool=30, buffer=120, energy=6, mass=5, cost=4800, sold="capital", mats=m(Coolant=10), desc="Industrial cooling for continuous plasma work."),
  dict(name="Thermal recycler", cool=12, buffer=130, recycle=0.5, energy=0, mass=3, cost=3400, desc="Turns half of removed heat back into energy."),
  dict(name="Phase-change sink", cool=40, buffer=300, energy=3, mass=2, cost=26000, plan="singularity", mats=m(Exotic_alloy=1, Coolant=20), craft=1, desc="Exotic heat sink."),
 ],
 "aux": [
  dict(name="None", energy=0, mass=0, cost=0, desc="Empty auxiliary mount."),
  dict(name="Afterburner", boost=1.8, energy=0, mass=2, cost=600, desc="Hold Shift to boost, draining 25 energy/s."),
  dict(name="Thermal jacket", frost=1, energy=1, mass=1, cost=900, desc="Cancels frozen-planet acceleration loss; +15% cooling in heat."),
  dict(name="Drone uplink", drone_boost=0.3, energy=2, mass=1, cost=1600, desc="+30% damage for every unit on this planet."),
  dict(name="Market uplink", sale=0.05, energy=1, mass=1, cost=2200, sold="traders", desc="+5% on your own deliveries."),
  dict(name="Cargo transfer pump", pump=1, energy=1, mass=2, cost=1300, desc="Transfer cargo to haulers from 160 units away at triple speed."),
  dict(name="Survey beacon", rare_bonus=0.2, energy=1, mass=1, cost=2600, desc="Marks rare cores within scanner range on the minimap; +20% better odds of relics and blueprints from them."),
  dict(name="Overclock module", overclock=0.3, energy=2, mass=1, cost=3800, sold="rust", desc="+30% mining damage, +50% mining heat. Ship guns are unchanged."),
  # galaxy task 4.3: off-lane jumps (galaxy/routes.gd). range is in galaxy
  # units (a typical lane is about 0.2), spool in seconds.
  dict(name="Jump drive", jump=1, jrange=0.26, spool=8, energy=2, mass=2, cost=4800, desc="Jumps straight to a system up to one lane away, no route needed. Spools for 8 s."),
  dict(name="Long-range jump drive", jump=2, jrange=0.5, spool=14, energy=3, mass=3, cost=11000, sold="capital", mats=m(Electronics=2, Crystal=4), desc="Jumps up to two lanes away, far enough to cross the Eastern Gulf. Spools for 14 s."),
  dict(name="Gravity stabiliser", stabiliser=1, energy=2, mass=2, cost=4200, sold="vharr", desc="Holds the hull steady in gravity shear: needed to jump into or out of the Maelstrom."),
  # galaxy task 3.4: shielding = share of region hull wear it stops (and half
  # that share of the dense-rock and dust speed loss).
  dict(name="Hull shielding", shielding=0.7, energy=2, mass=3, cost=3900, desc="Deflector plating turns rock and dust aside: 70% less region hull wear and a third less speed loss in rock fields and dust banks."),
 ],
}

# Hulls (v0.24 ship rework: 32 branded ships). cls S/M/L/XL/X; cargo is
# hold cells; guns/turrets list gun sizes ("m" suffix = mining mount);
# dig: a miner with a drill or wheel and no laser: px from its middle to the
# tip of it (ship.gd digs with it up close).
# The first twenty entries keep their legacy indices.
HULLS = [
 dict(key="prospector", name="Prospector", brand="Optimus Heavy Industries", cls="S", tier=1, role="Small all-rounder", price=10000, hp=1.1, shield=1.1, regen=1.0, cargo=16, spd=1.0, mass=10, thrust=1.0, turn=4.0, mining=1.0, tractor=1.0, scan=1.0, fuel=1.0, guns=["S", "Sm"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, color="#f2c230", desc="Optimus ore ferry: a bubble cab, a laser, a gun and an open ore skip. The usual first ship to buy after the Cruiser."),
 dict(key="mule", name="Mule", brand="Atlas Haulage", cls="S", tier=1, role="Small hauler", price=10000, hp=1.3, shield=1.2, regen=0.9, cargo=40, spd=0.95, mass=14, thrust=1.15, turn=3.2, mining=0.6, tractor=1.1, scan=1.0, fuel=1.0, guns=["S"], turrets=[], mounts=1, drones=0, cool=1.0, energy=1.0, color="#6fae5a", desc="Atlas box truck with a tall cargo box. Cheap space for small hauls."),
 dict(key="cutter", name="Cutter", brand="Optimus Heavy Industries", cls="S", tier=1, role="Small miner", price=15000, hp=1.6, shield=1.2, regen=1.0, cargo=16, spd=1.0, mass=13, thrust=1.35, turn=4.0, mining=1.4, tractor=1.0, scan=1.0, fuel=1.0, guns=["Sm", "Sm", "S"], turrets=[], mounts=3, dig=75, drones=0, cool=1.15, energy=1.1, color="#f2c230", desc="Optimus drill-jawed miner with an ore intake and hopper."),
 dict(key="nomad", name="Nomad", brand="Helix Dynamics", cls="M", tier=2, role="Long-range explorer", price=70000, hp=2.6, shield=2.0, regen=1.1, cargo=60, spd=1.15, mass=20, thrust=1.7, turn=3.4, mining=0.8, tractor=1.0, scan=1.4, fuel=1.5, guns=["M", "M"], turrets=[], mounts=2, drones=1, cool=1.1, energy=1.25, gear="Kitchen and quarters", color="#7fe6ff", desc="Helix lifting-body explorer with a habitat module and long tanks."),
 dict(key="dreadminer", name="Dreadminer", brand="Optimus Heavy Industries", cls="L", tier=3, role="Capital miner", price=450000, hp=5.0, shield=4.0, regen=1.0, cargo=150, spd=0.9, mass=48, thrust=2.6, turn=1.8, mining=2.8, tractor=1.2, scan=1.0, fuel=1.0, guns=["Lm", "Lm", "M", "M"], turrets=[], mounts=4, dig=104, drones=2, cool=1.4, energy=1.6, color="#f2c230", desc="Optimus stag-beetle capital miner: a great digging wheel between two drill jaws."),
 dict(key="wraith", name="Wraith", brand="Umbra Works", cls="M", tier=2, role="Stealth miner", price=140000, hp=2.4, shield=1.8, regen=1.1, cargo=50, spd=1.3, mass=18, thrust=2.6, turn=4.6, mining=1.6, tractor=1.0, scan=1.0, fuel=1.1, guns=["Mm", "Mm", "S"], turrets=[], mounts=3, drones=0, cool=1.3, energy=1.6, gear="Low signature", stealth=True, color="#9a6cff", desc="Umbra flat-black manta that mines quietly."),
 dict(key="sparrow", name="Sparrow", brand="Helix Dynamics", cls="S", tier=1, role="Scout and interceptor", price=12000, hp=0.8, shield=0.8, regen=1.3, cargo=4, spd=1.45, mass=7, thrust=1.1, turn=5.8, mining=0.6, tractor=0.7, scan=1.3, fuel=0.8, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=0.9, color="#7fe6ff", desc="Helix teardrop interceptor: the fastest, most agile ship."),
 dict(key="pilgrim", name="Pilgrim", brand="Corvane Systems", cls="S", tier=1, role="Drone tender, 2 seats", price=20000, hp=1.2, shield=1.2, regen=1.0, cargo=15, spd=1.0, mass=12, thrust=1.1, turn=3.8, mining=0.6, tractor=1.0, scan=1.0, fuel=1.0, guns=["S"], turrets=[], mounts=1, drones=2, cool=1.0, energy=1.15, gear="2 drone cradles", color="#d8b25a", desc="Corvane two-seat drone tender with two cradles."),
 dict(key="packhorse", name="Packhorse", brand="Atlas Haulage", cls="M", tier=2, role="Cheapest bulk hauler", price=60000, hp=2.4, shield=2.0, regen=0.9, cargo=160, spd=0.9, mass=26, thrust=1.6, turn=2.6, mining=0.6, tractor=1.0, scan=1.0, fuel=1.1, guns=[], turrets=["M"], mounts=1, drones=0, cool=1.0, energy=1.1, color="#6fae5a", desc="Atlas open-frame freighter with container racks. Most cargo per credit."),
 dict(key="kestrel", name="Kestrel", brand="WarTech Arms", cls="S", tier=1, role="Fighter", price=35000, hp=1.5, shield=1.4, regen=1.2, cargo=6, spd=1.3, mass=12, thrust=1.6, turn=5.4, mining=0.6, tractor=0.7, scan=1.0, fuel=0.8, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.25, energy=1.3, gear="2 missile racks", color="#c8323a", desc="WarTech delta fighter with twin M cannons and missile rails."),
 dict(key="forge", name="Forge", brand="Optimus Heavy Industries", cls="L", tier=3, role="Heat miner", price=260000, hp=4.0, shield=3.2, regen=1.0, cargo=90, spd=0.95, mass=30, thrust=2.0, turn=2.4, mining=2.2, tractor=1.0, scan=1.0, fuel=1.0, guns=["Lm", "M", "M"], turrets=[], mounts=3, drones=0, cool=2.0, energy=1.4, heat_proof=True, gear="Heat shielding for plasma and volcanic rock", color="#f2c230", desc="Optimus radiator-wrapped heat miner for plasma and volcanic rock."),
 dict(key="tender", name="Tender", brand="Corvane Systems", cls="L", tier=3, role="Fleet command", price=300000, hp=3.6, shield=3.4, regen=1.1, cargo=70, spd=1.0, mass=28, thrust=1.9, turn=2.4, mining=0.6, tractor=1.0, scan=1.2, fuel=1.1, guns=[], turrets=["M", "M"], mounts=1, drones=6, cool=1.2, energy=1.5, gear="6 drone cradles", color="#d8b25a", desc="Corvane fleet command ship with six drone cradles."),
 dict(key="lodestar", name="Lodestar", brand="Atlas Haulage", cls="M", tier=2, role="Ore collector", price=115000, hp=2.2, shield=2.0, regen=1.0, cargo=90, spd=1.0, mass=27, thrust=1.9, turn=2.8, mining=0.8, tractor=1.6, scan=1.0, fuel=1.0, guns=["M"], turrets=[], mounts=1, drones=0, cool=1.1, energy=1.4, color="#6fae5a", desc="Atlas collector with a giant tractor ring."),
 dict(key="seeker", name="Seeker", brand="Helix Dynamics", cls="M", tier=2, role="Long-range scanner", price=85000, hp=2.0, shield=1.6, regen=1.1, cargo=30, spd=1.3, mass=16, thrust=1.9, turn=4.4, mining=0.8, tractor=1.0, scan=2.0, fuel=1.3, guns=["M"], turrets=[], mounts=1, drones=0, cool=1.2, energy=1.4, color="#7fe6ff", desc="Helix long-range scanner bristling with dishes."),
 dict(key="leviathan", name="Leviathan", brand="Atlas Haulage", cls="XL", tier=4, role="Capital transport", price=750000, hp=6.0, shield=5.0, regen=0.9, cargo=600, spd=0.85, mass=80, thrust=3.2, turn=1.2, mining=0.6, tractor=1.2, scan=1.0, fuel=1.3, guns=[], turrets=["S", "S", "S", "S"], mounts=1, drones=2, cool=1.3, energy=1.8, gear="Docking collars for your haulers", special="hub", color="#6fae5a", desc="Atlas capital container ship; your haulers dock with it in the field."),
 dict(key="bastion", name="Bastion", brand="Optimus Heavy Industries x WarTech Arms", cls="XL", tier=4, role="Mining fortress", price=1100000, hp=8.0, shield=7.0, regen=1.4, cargo=200, spd=0.8, mass=70, thrust=2.8, turn=1.3, mining=3.2, tractor=1.0, scan=1.0, fuel=1.0, guns=["Lm", "Lm"], turrets=["L", "L", "L", "L"], mounts=2, dig=90, drones=2, cool=1.8, energy=2.0, color="#f2c230", desc="Optimus x WarTech star-fort: four L turrets round a pair of drills."),
 dict(key="monarch", name="Monarch", brand="Corvane Systems", cls="XL", tier=4, role="Carrier", price=1400000, hp=6.5, shield=6.5, regen=1.1, cargo=260, spd=0.9, mass=74, thrust=3.2, turn=1.3, mining=0.6, tractor=1.0, scan=1.2, fuel=1.2, guns=[], turrets=["L", "L", "M", "M"], mounts=1, drones=10, cool=1.5, energy=2.2, gear="10 drone cradles, launch bays", color="#d8b25a", desc="Corvane carrier with launch bays for ten drones."),
 dict(key="eclipse", name="Eclipse", brand="Helix Dynamics x Umbra Works", cls="M", tier=2, role="Stealth explorer", price=320000, hp=3.0, shield=2.6, regen=1.2, cargo=40, spd=1.6, mass=22, thrust=4.6, turn=4.6, mining=0.8, tractor=1.0, scan=1.5, fuel=1.4, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.8, energy=2.6, gear="Low signature", stealth=True, color="#b38cff", desc="Helix x Umbra stealth flying wing."),
 dict(key="paragon", name="Paragon", brand="WarTech Arms x Corvane Systems", cls="L", tier=3, role="Flagship", price=1600000, hp=7.0, shield=6.0, regen=1.2, cargo=120, spd=1.1, mass=50, thrust=5.8, turn=2.0, mining=0.8, tractor=1.0, scan=1.3, fuel=1.2, guns=["XL", "XL"], turrets=["L", "L"], mounts=2, drones=4, cool=2.2, energy=3.0, color="#c8323a", desc="WarTech x Corvane flagship: two XL guns and two L turrets."),
 dict(key="worldbreaker", name="Worldbreaker", brand="Optimus Heavy Industries", cls="X", tier=5, role="Formation breaker", price=3500000, hp=14.0, shield=10.0, regen=1.0, cargo=500, spd=0.75, mass=140, thrust=5.0, turn=0.9, mining=5.0, tractor=1.2, scan=1.0, fuel=1.0, guns=["XL", "XL", "Lm"], turrets=["XL", "XL"], mounts=3, dig=114, drones=4, cool=2.6, energy=3.4, color="#f2c230", desc="Colossal Optimus formation breaker; docks outside stations."),
 dict(key="hound", name="Hound", brand="WarTech Arms", cls="S", tier=1, role="Bounty hunter", price=28000, hp=1.2, shield=1.2, regen=1.2, cargo=6, spd=1.3, mass=9, thrust=1.3, turn=5.2, mining=0.6, tractor=0.8, scan=1.5, fuel=1.0, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, gear="1 prisoner cell, 1 missile rack", cells=1, color="#c8323a", desc="WarTech twin-boom bounty hunter with a tracking dish and prisoner cell."),
 dict(key="halberd", name="Halberd", brand="WarTech Arms", cls="M", tier=2, role="Gunship", price=180000, hp=3.2, shield=3.0, regen=1.1, cargo=15, spd=1.1, mass=24, thrust=2.2, turn=3.6, mining=0.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["L", "L"], turrets=["M"], mounts=2, drones=0, cool=1.4, energy=1.25, gear="Missile racks", color="#c8323a", desc="WarTech gunship with two L cannons and a dorsal turret."),
 dict(key="harrow", name="Harrow", brand="WarTech Arms x Corvane Systems", cls="L", tier=3, role="Dropship", price=340000, hp=4.0, shield=3.6, regen=1.1, cargo=30, spd=1.05, mass=40, thrust=2.3, turn=2.6, mining=0.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["L"], turrets=["M"], mounts=1, drones=0, cool=1.6, energy=1.5, gear="Crew bay with 4 seats for landing with your crew", crew=4, color="#c8323a", desc="WarTech x Corvane dropship with a rear ramp and a crew bay."),
 dict(key="scrapjaw", name="Scrapjaw", brand="Optimus x Atlas Haulage", cls="M", tier=2, role="Salvager", price=150000, hp=3.4, shield=2.4, regen=1.0, cargo=90, spd=0.95, mass=30, thrust=1.9, turn=2.8, mining=1.0, tractor=1.3, scan=1.0, fuel=1.0, guns=["Mm", "S"], turrets=[], mounts=2, drones=0, cool=1.4, energy=1.25, gear="Salvage claws", salvage=2.0, color="#d9b13a", desc="Optimus x Atlas salvager with grabbing claws and a strip beam."),
 dict(key="ghostrunner", name="Ghostrunner", brand="Umbra Works", cls="M", tier=2, role="Smuggler", price=110000, hp=1.8, shield=1.4, regen=1.2, cargo=40, spd=1.35, mass=17, thrust=2.4, turn=4.8, mining=0.6, tractor=0.9, scan=1.1, fuel=1.2, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.4, energy=1.25, gear="Hidden hold (16) that scans can't see; low signature", stealth=True, hidden=16, color="#9a6cff", desc="Umbra smuggler with a hidden hold and quiet engines."),
 dict(key="lifeline", name="Lifeline", brand="Helix Dynamics", cls="M", tier=2, role="Medical and rescue", price=95000, hp=2.4, shield=2.4, regen=1.3, cargo=30, spd=1.15, mass=22, thrust=1.9, turn=3.4, mining=0.6, tractor=1.2, scan=1.3, fuel=1.1, guns=["M"], turrets=[], mounts=1, drones=0, cool=1.4, energy=1.25, gear="Med bay heals you on board; rescue stretchers", medbay=True, color="#7fe6ff", desc="Helix medical ship with a med bay and rescue light bars."),
 dict(key="talon", name="Talon", brand="WarTech Arms", cls="S", tier=1, role="Forward-swept interceptor", price=30000, hp=1.1, shield=1.0, regen=1.3, cargo=4, spd=1.5, mass=8, thrust=1.4, turn=6.0, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, gear="Wingtip missile rails", color="#c8323a", desc="WarTech forward-swept interceptor with big canards and a single huge engine."),
 dict(key="swift", name="Swift", brand="Helix Dynamics", cls="S", tier=1, role="Canard racer and interceptor", price=26000, hp=0.9, shield=0.9, regen=1.4, cargo=4, spd=1.55, mass=7, thrust=1.3, turn=6.2, mining=0.6, tractor=1.1, scan=1.0, fuel=0.9, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, color="#7fe6ff", desc="Helix white-and-cyan canard delta built for raw speed."),
 dict(key="vesper", name="Vesper", brand="Umbra Works", cls="S", tier=1, role="Stealth fighter", price=48000, hp=1.2, shield=1.1, regen=1.2, cargo=4, spd=1.35, mass=8, thrust=1.4, turn=5.4, mining=0.6, tractor=1.0, scan=1.0, fuel=1.0, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, gear="Low signature", stealth=True, color="#9a6cff", desc="Umbra faceted black arrowhead with canted tails and violet seams."),
 dict(key="gemini", name="Gemini", brand="WarTech Arms x Corvane Systems", cls="S", tier=1, role="Twin-fuselage heavy escort", price=55000, hp=1.7, shield=1.6, regen=1.1, cargo=8, spd=1.25, mass=11, thrust=1.7, turn=4.8, mining=0.6, tractor=1.0, scan=1.0, fuel=1.0, guns=["M", "M", "S"], turrets=[], mounts=3, drones=0, cool=1.0, energy=1.0, color="#c8323a", desc="Twin gun fuselages joined by a Corvane centre wing and cockpit pod."),
 dict(key="lancer", name="Lancer", brand="WarTech Arms", cls="M", tier=2, role="Heavy fighter", price=120000, hp=2.6, shield=2.4, regen=1.1, cargo=10, spd=1.2, mass=18, thrust=2.2, turn=4.2, mining=0.6, tractor=1.0, scan=0.9, fuel=0.9, guns=["L", "M", "M"], turrets=[], mounts=3, drones=0, cool=1.2, energy=1.25, gear="Missile racks and rocket pods", color="#c8323a", desc="WarTech armoured heavy fighter with a nose cannon and twin nacelles."),
 dict(key="nightjar", name="Nightjar", brand="Umbra Works", cls="M", tier=2, role="Stealth bomber", price=210000, hp=2.6, shield=2.2, regen=1.1, cargo=12, spd=1.15, mass=22, thrust=2.3, turn=3.4, mining=0.6, tractor=1.0, scan=1.1, fuel=1.2, guns=["M", "M", "L"], turrets=[], mounts=3, drones=0, cool=1.2, energy=1.25, gear="Bomb bay; low signature", stealth=True, color="#9a6cff", desc="Umbra flying-wing stealth bomber with buried engines and a bomb bay."),
 dict(key="skiff", name="Skiff", brand="Optimus Heavy Industries", cls="S", tier=1, role="Ore runabout", price=0, rebuy=5000, hp=0.85, shield=0.85, regen=1.0, cargo=12, spd=1.05, mass=8, thrust=1.0, turn=4.6, mining=1.0, tractor=1.0, scan=1.0, fuel=0.9, guns=["S", "Sm"], turrets=[], mounts=2, drones=0, cool=1.0, energy=0.9, color="#f2c230", desc="Little Optimus ore runabout: a laser, a gun and a pocket-sized skip. Long ago every new freelancer was handed one."),
 # v0.249 two small yards, and two hulls no yard sells: earned=(what the pilot
 # is told) hands them out through careers/laurels.gd; `price` is their
 # insured value. Values stay inside each class's old range (price_hulls).
 dict(key="barnacle", name="Barnacle", brand="Tidewright Yards", cls="S", tier=1, role="Small salvager", price=23500, hp=1.5, shield=1.1, regen=1.0, cargo=26, spd=0.95, mass=14, thrust=1.3, turn=3.6, mining=0.8, tractor=1.3, scan=1.1, fuel=1.1, guns=["Sm"], turrets=[], mounts=1, drones=0, cool=1.1, energy=1.1, gear="Salvage claws", salvage=1.5, color="#2fa392", desc="Tidewright salvage boat with grabbing arms and a winch. The cheapest way into the wreck trade."),
 dict(key="stevedore", name="Stevedore", brand="Tidewright Yards", cls="L", tier=3, role="Heavy hauler", price=371000, hp=4.6, shield=3.4, regen=0.9, cargo=320, spd=0.85, mass=52, thrust=2.7, turn=1.7, mining=0.6, tractor=1.3, scan=1.0, fuel=1.2, guns=["M", "M"], turrets=["M"], mounts=2, drones=0, cool=1.3, energy=1.5, gear="Six clamped freight drums", color="#2fa392", desc="Tidewright freighter: a bare spine whose ribs clutch six drums. The biggest hold short of a Leviathan."),
 dict(key="sojourn", name="Sojourn", brand="Halcyon Coachworks", cls="L", tier=3, role="Luxury explorer", price=628500, hp=4.2, shield=4.4, regen=1.3, cargo=80, spd=1.2, mass=42, thrust=4.2, turn=2.4, mining=0.6, tractor=1.0, scan=1.7, fuel=2.2, guns=["M", "M"], turrets=["M"], mounts=2, drones=2, cool=1.6, energy=2.0, gear="Med bay and staterooms", medbay=True, color="#c23a3e", desc="Halcyon liner for one captain and a few guests: the longest legs of any ship, and a med bay on board."),
 dict(key="outrider", name="Outrider", brand="System Security", cls="S", tier=1, role="Police interceptor", price=36000, earned="Finish 10 bounties, escorts or outlaw hunts", hp=1.4, shield=1.6, regen=1.3, cargo=6, spd=1.45, mass=10, thrust=1.6, turn=5.4, mining=0.6, tractor=0.9, scan=1.4, fuel=1.0, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.15, gear="1 prisoner cell", cells=1, color="#4f8fe0", desc="A retired patrol interceptor, signed over by System Security to pilots who bring people in. Never sold."),
 dict(key="gaff", name="Gaff", brand="Unregistered", cls="S", tier=1, role="Raider", price=33000, earned="Finish 10 raids, heists, prizes or smuggling runs", hp=1.7, shield=1.0, regen=1.0, cargo=18, spd=1.35, mass=11, thrust=1.7, turn=5.0, mining=0.6, tractor=1.4, scan=1.1, fuel=1.0, guns=["M", "S"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.15, gear="Boarding hook", color="#d8842c", desc="A pirate raider built from three wrecks and a grudge. Nobody sells one; the crews give it to their own."),
 # Umbra bombers and fast raiders, shaped after real stealth bombers and spy
 # planes (art/voxel/pipeline/fine_umbra.py); values inside each class's range.
 dict(key="starling", name="Starling", brand="Umbra Works", cls="S", tier=1, role="Stealth interceptor", price=44000, hp=0.9, shield=0.9, regen=1.2, cargo=3, spd=1.6, mass=7, thrust=1.6, turn=5.2, mining=0.6, tractor=1.0, scan=1.1, fuel=0.9, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.0, gear="Ramjet; low signature", stealth=True, color="#9a6cff", desc="One Umbra ramjet with a seat on top: a spiked intake, a ragged little delta and nothing to spare."),
 dict(key="flint", name="Flint", brand="Umbra Works", cls="S", tier=1, role="Stealth strike bomber", price=50000, hp=1.4, shield=1.2, regen=1.1, cargo=6, spd=1.15, mass=10, thrust=1.4, turn=4.4, mining=0.6, tractor=1.0, scan=1.1, fuel=1.2, guns=["L", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.1, gear="Bomb bay; low signature", stealth=True, color="#9a6cff", desc="Umbra strike bomber of flat black panes with a vee tail: one heavy gun, one bomb bay and a quiet way home."),
 dict(key="blackcap", name="Blackcap", brand="Umbra Works", cls="M", tier=2, role="Stealth spy bomber", price=300000, hp=2.0, shield=2.0, regen=1.2, cargo=16, spd=1.65, mass=20, thrust=4.8, turn=3.2, mining=0.6, tractor=1.0, scan=1.5, fuel=1.6, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.7, energy=1.6, gear="Twin spiked ramjets; low signature", deck_w=0.58, stealth=True, color="#9a6cff", desc="Umbra needle with two huge spiked engines. It outruns whatever it can't hide from."),
 dict(key="hawkmoth", name="Hawkmoth", brand="Umbra Works", cls="M", tier=2, role="Stealth bomber", price=225000, hp=2.8, shield=2.2, regen=1.1, cargo=20, spd=1.1, mass=22, thrust=2.2, turn=3.6, mining=0.6, tractor=1.0, scan=1.1, fuel=1.2, guns=["M", "M", "M"], turrets=[], mounts=4, drones=0, cool=1.3, energy=1.35, gear="Twin bomb bays; low signature", deck_w=0.5, stealth=True, color="#9a6cff", desc="Umbra gull-winged bomber with a broad smooth back, no tail and two long bomb bays."),
 dict(key="duskwing", name="Duskwing", brand="Umbra Works", cls="M", tier=2, role="Long-range stealth bomber", price=250000, hp=3.0, shield=2.4, regen=1.1, cargo=24, spd=1.3, mass=24, thrust=3.2, turn=3.0, mining=0.6, tractor=1.0, scan=1.2, fuel=1.9, guns=["M", "M", "L"], turrets=[], mounts=3, drones=0, cool=1.4, energy=1.4, gear="Three bomb bays; low signature", deck_w=0.42, stealth=True, color="#8a90a8", desc="Umbra raider in slate grey: a slim body, long narrow wings and the tanks to come home from deep space."),
 dict(key="strix", name="Strix", brand="Umbra Works", cls="M", tier=2, role="Fast stealth bomber", price=265000, hp=2.4, shield=2.2, regen=1.2, cargo=10, spd=1.45, mass=21, thrust=3.6, turn=4.2, mining=0.6, tractor=1.0, scan=1.1, fuel=1.1, guns=["L", "M"], turrets=[], mounts=3, drones=0, cool=1.4, energy=1.5, gear="Tandem bomb bays; low signature", deck_w=0.5, stealth=True, color="#9a6cff", desc="Umbra fast bomber with diamond wings and leaning tails. In, drop, and gone."),
 dict(key="nocturne", name="Nocturne", brand="Umbra Works", cls="L", tier=3, role="Heavy stealth bomber", price=850000, hp=4.8, shield=4.6, regen=1.1, cargo=60, spd=1.05, mass=42, thrust=3.6, turn=2.2, mining=0.6, tractor=1.0, scan=1.3, fuel=1.7, guns=["L", "L", "M"], turrets=[], mounts=4, drones=0, cool=1.8, energy=2.2, gear="Twin bomb bays; low signature", deck_w=0.42, stealth=True, color="#9a6cff", desc="Umbra's great black flying wing: a crew bridge, two heavy guns and a double sawtooth behind."),
 dict(key="cormorant", name="Cormorant", brand="Umbra Works", cls="L", tier=3, role="Fast heavy bomber", price=1050000, hp=4.2, shield=4.2, regen=1.2, cargo=50, spd=1.4, mass=44, thrust=6.2, turn=1.8, mining=0.6, tractor=1.0, scan=1.4, fuel=2.0, guns=["XL", "M", "M"], turrets=[], mounts=3, drones=0, cool=2.0, energy=2.4, gear="Six engines; low signature", deck_w=0.42, stealth=True, color="#9a6cff", desc="Umbra's fastest big ship: a swan neck, a folded delta and six engines side by side."),
 # WarTech's wider range: every one has a part that works (fine_wartech.py).
 dict(key="tusker", name="Tusker", brand="WarTech Arms", cls="S", tier=1, role="Tank-busting fighter", price=46000, hp=2.0, shield=1.2, regen=1.1, cargo=6, spd=1.05, mass=15, thrust=1.6, turn=3.8, mining=0.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["L", "S"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.2, gear="Six wing missiles", deck_w=0.4, color="#c8323a", desc="WarTech ground-attack ship: a rotary L cannon with an armoured tub, two engines and a pilot bolted to it."),
 dict(key="stiletto", name="Stiletto", brand="WarTech Arms", cls="S", tier=1, role="Dash interceptor", price=31500, hp=0.8, shield=0.9, regen=1.3, cargo=3, spd=1.6, mass=8, thrust=1.7, turn=4.4, mining=0.6, tractor=0.8, scan=1.0, fuel=0.8, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.0, gear="Two long missiles", deck_w=0.45, color="#c8323a", desc="WarTech needle with one enormous engine. Nothing in its class is faster in a straight line."),
 dict(key="partisan", name="Partisan", brand="WarTech Arms", cls="S", tier=1, role="Lance fighter", price=52000, hp=1.1, shield=1.3, regen=1.3, cargo=4, spd=1.45, mass=10, thrust=1.8, turn=6.0, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.35, gear="Charged tines", deck_w=0.3, color="#c8323a", desc="WarTech duellist: a needle cabin between two charged tines that reach forward as they load, and four burners."),
 dict(key="broadsword", name="Broadsword", brand="WarTech Arms", cls="M", tier=2, role="Heavy interceptor", price=240000, hp=2.8, shield=2.6, regen=1.2, cargo=10, spd=1.45, mass=22, thrust=3.6, turn=3.8, mining=0.6, tractor=0.8, scan=1.3, fuel=1.1, guns=["L", "M", "M"], turrets=[], mounts=3, drones=0, cool=1.4, energy=1.4, gear="Wings that sweep back at speed, four long missiles", deck_w=0.42, color="#c8323a", desc="WarTech fleet interceptor. The wings swing back as it runs, and it runs a long way from home."),
 dict(key="cataphract", name="Cataphract", brand="WarTech Arms", cls="M", tier=2, role="Assault gunship", price=165000, hp=3.6, shield=2.4, regen=1.0, cargo=20, spd=1.0, mass=26, thrust=2.2, turn=3.8, mining=0.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["M", "M"], turrets=["S"], mounts=2, drones=0, cool=1.3, energy=1.2, gear="Lift fans, rocket pods, 2 seats for landing with your crew", crew=2, deck_w=0.32, color="#c8323a", desc="WarTech gunship with two lift fans, a chin gun and room for a boarding party."),
 dict(key="warhammer", name="Warhammer", brand="WarTech Arms", cls="L", tier=3, role="Heavy bomber", price=520000, hp=5.0, shield=4.2, regen=1.0, cargo=60, spd=1.05, mass=48, thrust=3.4, turn=1.8, mining=0.6, tractor=0.8, scan=1.0, fuel=1.6, guns=["M", "M"], turrets=["M", "M"], mounts=2, drones=0, cool=1.5, energy=1.8, gear="Two bomb bays with opening doors", deck_w=0.24, color="#c8323a", desc="WarTech heavy bomber: eight engines, two bays of bombs and wings like barn doors."),
 dict(key="bombard", name="Bombard", brand="WarTech Arms", cls="L", tier=3, role="Missile ship", price=460000, hp=4.8, shield=3.8, regen=1.0, cargo=70, spd=0.95, mass=46, thrust=2.8, turn=1.9, mining=0.6, tractor=0.8, scan=1.4, fuel=1.2, guns=["M", "M"], turrets=["M"], mounts=2, drones=0, cool=1.4, energy=1.7, gear="Six launch tubes", deck_w=0.34, color="#c8323a", desc="WarTech missile ship: six tubes on its back, each with a warhead the size of a Sparrow."),
 dict(key="poleaxe", name="Poleaxe", brand="WarTech Arms", cls="L", tier=3, role="Assault bomber", price=780000, hp=5.6, shield=4.4, regen=1.1, cargo=50, spd=1.15, mass=46, thrust=4.6, turn=2.0, mining=0.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["L", "L"], turrets=["M"], mounts=2, drones=0, cool=1.8, energy=2.2, gear="Eight launch cells, three open reactors", deck_w=0.3, color="#c8323a", desc="WarTech assault bomber: a hammerhead of launch cells driven by three bare reactors that spin faster the harder it burns."),
 dict(key="culverin", name="Culverin", brand="WarTech Arms", cls="L", tier=3, role="Siege ship", price=1080000, hp=5.4, shield=5.0, regen=1.0, cargo=40, spd=0.9, mass=52, thrust=3.0, turn=1.6, mining=0.6, tractor=0.8, scan=1.3, fuel=1.1, guns=["XL"], turrets=["M", "M"], mounts=1, drones=0, cool=2.0, energy=2.6, gear="Coil gun the length of the hull", deck_w=0.36, color="#c8323a", desc="WarTech siege ship: one coil gun as long as the hull, six spinning coils, and a ship hung on it wherever it would fit."),
 # Corvane's wider range (art/voxel/pipeline/fine_corvane.py). The Castellan's
 # and the Palatine's turrets are the ring of guns itself: only the one facing
 # the target fires, and the firepower is that of the turrets listed here.
 dict(key="halyard", name="Halyard", brand="Corvane Systems", cls="S", tier=1, role="Courier interceptor", price=30000, hp=1.1, shield=1.4, regen=1.1, cargo=22, spd=1.35, mass=11, thrust=1.5, turn=4.4, mining=0.6, tractor=1.0, scan=1.2, fuel=1.2, guns=["S", "S"], turrets=[], mounts=2, drones=3, cool=1.0, energy=1.2, gear="Drone catapult", deck_w=0.4, color="#d8b25a", desc="Corvane courier built round a catapult: the sled runs out between the prongs and throws a drone ahead of the ship."),
 dict(key="castellan", name="Castellan", brand="Corvane Systems", cls="M", tier=2, role="Point-defence escort", price=160000, hp=3.4, shield=3.6, regen=1.2, cargo=18, spd=1.0, mass=28, thrust=2.3, turn=3.2, mining=0.6, tractor=0.8, scan=1.2, fuel=1.0, guns=["M"], turrets=["S", "S"], mounts=1, drones=1, cool=1.3, energy=1.4, gear="Turning ring of guns", deck_w=0.4, color="#d8b25a", desc="Corvane escort with a ring of guns round its dome. The ring turns until one faces the trouble, and that one fires."),
 dict(key="consul", name="Consul", brand="Corvane Systems", cls="M", tier=2, role="Command gunship", price=235000, hp=2.8, shield=3.0, regen=1.2, cargo=14, spd=1.15, mass=24, thrust=2.9, turn=3.4, mining=0.6, tractor=0.8, scan=1.6, fuel=1.1, guns=["L", "L"], turrets=[], mounts=2, drones=2, cool=1.5, energy=1.6, gear="Sensor vanes that fan out", deck_w=0.34, color="#d8b25a", desc="Corvane command gunship. Its tail of gold vanes opens to listen or to charge, and closes when it has somewhere to be."),
 dict(key="chamberlain", name="Chamberlain", brand="Corvane Systems", cls="M", tier=2, role="Drone repair ship", price=120000, hp=2.8, shield=2.6, regen=1.2, cargo=36, spd=1.0, mass=26, thrust=2.0, turn=2.9, mining=0.6, tractor=1.8, scan=1.1, fuel=1.1, guns=["M"], turrets=[], mounts=1, drones=5, cool=1.1, energy=1.4, gear="Repair dock with two arms, 5 drone cradles", deck_w=0.45, color="#d8b25a", desc="Corvane drone hospital: an open dock in its lap and two long arms to bring the patients in."),
 dict(key="seneschal", name="Seneschal", brand="Corvane Systems", cls="L", tier=3, role="Light carrier", price=620000, hp=5.0, shield=5.0, regen=1.1, cargo=90, spd=1.0, mass=46, thrust=2.9, turn=1.9, mining=0.6, tractor=1.0, scan=1.3, fuel=1.2, guns=["M", "M"], turrets=["S", "S"], mounts=2, drones=8, cool=1.5, energy=2.1, gear="Six-chamber drone revolver", deck_w=0.4, color="#d8b25a", desc="Corvane light carrier: a revolver the size of a house turns a fresh drone into the launch trough each time one leaves."),
 dict(key="palatine", name="Palatine", brand="Corvane Systems", cls="L", tier=3, role="Battlecruiser", price=1100000, hp=5.8, shield=6.0, regen=1.2, cargo=60, spd=1.0, mass=54, thrust=3.6, turn=1.7, mining=0.6, tractor=0.8, scan=1.3, fuel=1.1, guns=["L"], turrets=["M", "M", "M"], mounts=1, drones=2, cool=2.0, energy=2.6, gear="Halo of guns", deck_w=0.3, color="#d8b25a", desc="Corvane battlecruiser: a halo of guns turns round the citadel and answers whoever is nearest, one battery at a time."),
 # Optimus's wider range (art/voxel/pipeline/fine_optimus.py): each digs with a
 # machine of its own, so none has a mining laser on the hull.
 # v0.291 Helix's wider range (fine_helix.py): each has one moving part that does its job
 dict(key="petrel", name="Petrel", brand="Helix Dynamics", cls="S", tier=1, role="Scout interceptor", price=24000, hp=0.9, shield=1.0, regen=1.3, cargo=10, spd=1.5, mass=8, thrust=1.3, turn=5.0, mining=0.6, tractor=1.0, scan=1.7, fuel=1.5, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.0, energy=1.2, gear="Swing wings", deck_w=0.4, color="#7fe6ff", desc="Helix long-range scout. The wings gather sunlight at a cruise and sweep back out of the way when you boost."),
 dict(key="tern", name="Tern", brand="Helix Dynamics", cls="S", tier=2, role="Lance fighter", price=39000, hp=1.1, shield=1.4, regen=1.2, cargo=4, spd=1.4, mass=10, thrust=1.6, turn=5.0, mining=0.6, tractor=0.8, scan=1.2, fuel=1.0, guns=["S", "S", "M"], turrets=[], mounts=3, drones=0, cool=1.2, energy=1.4, gear="Split-prong lance", deck_w=0.4, color="#7fe6ff", desc="The only ship Helix will admit is a warship. The nose opens, the nose glows, and then it is somebody else's problem."),
 dict(key="heron", name="Heron", brand="Helix Dynamics", cls="M", tier=2, role="Deep surveyor", price=150000, hp=2.0, shield=2.4, regen=1.2, cargo=36, spd=1.1, mass=20, thrust=2.0, turn=3.4, mining=0.6, tractor=1.0, scan=2.6, fuel=1.7, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.3, energy=1.6, gear="Four-petal survey dish", deck_w=0.4, color="#7fe6ff", desc="Helix surveyor on a long neck. The dish opens like a flower and hears a rock turn over three belts away."),
 dict(key="albatross", name="Albatross", brand="Helix Dynamics", cls="L", tier=3, role="Deep-range explorer", price=560000, hp=4.4, shield=4.2, regen=1.2, cargo=120, spd=1.1, mass=46, thrust=3.4, turn=1.9, mining=0.6, tractor=1.0, scan=1.9, fuel=2.6, guns=["M", "M"], turrets=[], mounts=2, drones=2, cool=1.6, energy=1.9, gear="Med bay and a turning wheel of cabins", medbay=True, deck_w=0.4, color="#7fe6ff", desc="Helix explorer for journeys counted in years. The crew live in the wheel, where soup stays in the bowl."),
 dict(key="condor", name="Condor", brand="Helix Dynamics", cls="L", tier=3, role="Survey observatory", price=600000, hp=4.2, shield=4.6, regen=1.2, cargo=70, spd=1.15, mass=44, thrust=3.6, turn=2.1, mining=0.6, tractor=1.0, scan=3.0, fuel=1.9, guns=["L", "L"], turrets=[], mounts=2, drones=2, cool=1.6, energy=2.1, gear="Turning telescope", deck_w=0.4, color="#7fe6ff", desc="Helix observatory: two hulls holding up one very good telescope. It looks at whatever you look at, only better."),
 # Optimus's wider range (fine_optimus.py): four mine with one great laser, two dig
 dict(key="badger", name="Badger", brand="Optimus Heavy Industries", cls="S", tier=1, role="Small laser miner", price=26000, hp=1.9, shield=1.0, regen=1.0, cargo=20, spd=0.92, mass=16, thrust=1.4, turn=3.4, mining=1.6, tractor=1.0, scan=1.0, fuel=1.0, guns=["Sm", "Sm", "S"], turrets=[], mounts=3, drones=0, cool=1.25, energy=1.1, gear="Ring of six mining lasers", deck_w=0.6, color="#f2c230", desc="Optimus miner with the laser for a nose. Six beams turn together, meet at one point, and the rock is at that point."),
 dict(key="quarryman", name="Quarryman", brand="Optimus Heavy Industries", cls="M", tier=2, role="Stone-cutting miner", price=145000, hp=3.0, shield=2.0, regen=1.0, cargo=70, spd=0.95, mass=28, thrust=2.0, turn=2.8, mining=2.0, tractor=1.1, scan=1.0, fuel=1.0, guns=["Mm", "Mm", "S"], turrets=[], mounts=3, drones=0, cool=1.4, energy=1.3, gear="Two swinging laser arms", deck_w=0.45, color="#f2c230", desc="Optimus stone cutter with a laser in each arm. It takes rock home in slices."),
 dict(key="mattock", name="Mattock", brand="Optimus Heavy Industries", cls="M", tier=2, role="War miner", price=190000, hp=4.0, shield=2.6, regen=1.1, cargo=40, spd=0.95, mass=32, thrust=2.3, turn=2.8, mining=1.6, tractor=0.8, scan=1.0, fuel=1.0, guns=["Mm", "L", "M"], turrets=[], mounts=3, drones=0, cool=1.5, energy=1.4, gear="Sliding laser lance", deck_w=0.4, color="#f2c230", desc="Optimus war miner: a laser lance between two armoured cheeks. Built for rock, and nobody has told it about hulls."),
 dict(key="dragline", name="Dragline", brand="Optimus Heavy Industries", cls="L", tier=3, role="Open-cast miner", price=420000, hp=4.6, shield=3.4, regen=1.0, cargo=190, spd=0.85, mass=54, thrust=2.5, turn=1.6, mining=2.7, tractor=1.0, scan=1.0, fuel=1.1, guns=["Lm", "Lm", "M"], turrets=["S"], mounts=3, drones=1, cool=1.5, energy=1.6, gear="Bucket wheel and conveyor", deck_w=0.5, dig=108, color="#f2c230", desc="Optimus open-cast digger. The wheel digs, the belt carries, the hopper fills, and the crew argue about the radio."),
 dict(key="cauldron", name="Cauldron", brand="Optimus Heavy Industries", cls="L", tier=3, role="Smelting miner", price=540000, hp=4.8, shield=3.6, regen=1.0, cargo=120, spd=0.9, mass=52, thrust=2.6, turn=1.7, mining=3.0, tractor=1.0, scan=1.0, fuel=1.1, guns=["Lm", "M", "M"], turrets=[], mounts=3, drones=0, cool=2.2, energy=1.7, gear="Crucible-fed mining laser", deck_w=0.42, color="#f2c230", desc="Optimus smelter: fire down the sides and a crucible in the middle that turns its heat on the rock. Do not brake hard."),
 dict(key="derrick", name="Derrick", brand="Optimus Heavy Industries", cls="XL", tier=4, role="Core-drilling miner", price=1000000, hp=7.0, shield=5.6, regen=1.1, cargo=320, spd=0.75, mass=84, thrust=3.0, turn=1.1, mining=3.6, tractor=1.4, scan=1.2, fuel=1.2, guns=["Lm", "Lm"], turrets=["M", "M"], mounts=2, drones=3, cool=2.0, energy=2.2, gear="Rock claws and a core drill", deck_w=0.55, dig=85, color="#f2c230", desc="Optimus drill rig. It takes hold of an asteroid with both arms and does not let go until the middle is gone."),
 dict(key="kingfisher", name="Kingfisher", brand="Helix Dynamics", cls="M", tier=2, role="Rescue and recovery", price=130000, hp=2.9, shield=2.8, regen=1.3, cargo=40, spd=1.15, mass=26, thrust=2.3, turn=3.2, mining=0.6, tractor=2.0, scan=1.4, fuel=1.3, guns=["M", "M"], turrets=[], mounts=2, drones=1, cool=1.4, energy=1.3, gear="Med bay and a stretcher pod in its side", medbay=True, deck_w=0.4, color="#7fe6ff", desc="Helix rescue ship. A stretcher pod slides out of its side to meet a lifepod, and slides back in twice as fast."),
 # Atlas's wider range (fine_atlas.py).
 dict(key="drover", name="Drover", brand="Atlas Haulage", cls="S", tier=1, role="Parcel courier", price=21000, hp=1.4, shield=1.2, regen=0.9, cargo=46, spd=1.15, mass=13, thrust=1.4, turn=3.6, mining=0.6, tractor=1.3, scan=1.0, fuel=1.2, guns=["S"], turrets=[], mounts=1, drones=0, cool=1.0, energy=1.0, gear="Turning drum of canisters", deck_w=0.7, color="#7fc268", desc="Atlas courier with six canisters on a turning drum. The one you want is always the sixth."),
 dict(key="bullock", name="Bullock", brand="Atlas Haulage", cls="M", tier=2, role="Tug", price=98000, hp=3.2, shield=2.2, regen=0.9, cargo=70, spd=1.0, mass=34, thrust=3.4, turn=2.6, mining=0.6, tractor=2.4, scan=1.0, fuel=1.2, guns=["M"], turrets=[], mounts=1, drones=0, cool=1.3, energy=1.4, gear="Cable reel as wide as the hull", deck_w=0.4, color="#7fc268", desc="Atlas tug: two engines, one reel of cable and nothing to prove. It pulls things far bigger than itself."),
 dict(key="percheron", name="Percheron", brand="Atlas Haulage", cls="M", tier=2, role="Armed freighter", price=205000, hp=4.2, shield=2.6, regen=0.9, cargo=80, spd=0.95, mass=36, thrust=2.4, turn=2.4, mining=0.6, tractor=1.0, scan=1.1, fuel=1.1, guns=["M", "M"], turrets=["M"], mounts=2, drones=0, cool=1.5, energy=1.4, gear="Missile cells under sliding cargo lids", deck_w=0.4, color="#7fc268", desc="Atlas freighter that got tired of pirates. The cargo lids slide back, and it isn't cargo."),
 dict(key="dray", name="Dray", brand="Atlas Haulage", cls="L", tier=3, role="Flatbed hauler", price=330000, hp=4.4, shield=3.2, regen=0.9, cargo=360, spd=0.85, mass=54, thrust=2.7, turn=1.6, mining=0.6, tractor=1.8, scan=1.0, fuel=1.1, guns=["M", "M"], turrets=["M"], mounts=2, drones=0, cool=1.3, energy=1.5, gear="Crane that rolls along the deck", deck_w=0.4, color="#7fc268", desc="Atlas flatbed. The whole back is cargo, and a crane rolls up and down it so nobody has to."),
 dict(key="teamster", name="Teamster", brand="Atlas Haulage", cls="L", tier=3, role="Space train", price=420000, hp=4.8, shield=3.4, regen=0.9, cargo=440, spd=0.8, mass=60, thrust=3.2, turn=1.4, mining=0.6, tractor=1.2, scan=1.0, fuel=1.4, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.3, energy=1.6, gear="Two wagons that swing behind it", deck_w=0.4, color="#7fc268", desc="Atlas tractor with two wagons on behind. They follow it round every corner, a moment late."),
 dict(key="clydesdale", name="Clydesdale", brand="Atlas Haulage", cls="XL", tier=4, role="Heavy lifter", price=920000, hp=7.0, shield=5.4, regen=0.9, cargo=820, spd=0.75, mass=92, thrust=3.6, turn=1.0, mining=0.6, tractor=2.6, scan=1.0, fuel=1.4, guns=["L", "L"], turrets=["L"], mounts=2, drones=2, cool=1.6, energy=2.0, gear="Four pairs of arms round its tanks", deck_w=0.5, color="#7fc268", desc="Atlas heavy lifter: eight tanks the size of houses, held on by arms the size of ships."),
 # Tidewright's wider range (fine_tidewright.py).
 dict(key="limpet", name="Limpet", brand="Tidewright Yards", cls="S", tier=1, role="Hull cutter", price=29000, hp=1.8, shield=1.2, regen=0.9, cargo=24, spd=0.9, mass=15, thrust=1.3, turn=3.4, mining=0.6, tractor=1.4, scan=1.1, fuel=1.0, guns=["S"], turrets=[], mounts=1, drones=0, cool=1.2, energy=1.1, gear="Ring of cutters", salvage=1.8, deck_w=0.55, color="#2fc3ae", desc="Tidewright wrecker: a domed shell with a ring of cutters running round the rim. It settles on a wreck and leaves a smaller one."),
 dict(key="cuttle", name="Cuttle", brand="Tidewright Yards", cls="S", tier=1, role="Coastal courier", price=26000, hp=1.1, shield=1.3, regen=1.1, cargo=34, spd=1.3, mass=11, thrust=1.5, turn=4.2, mining=0.6, tractor=1.0, scan=1.2, fuel=1.3, guns=["S"], turrets=[], mounts=1, drones=0, cool=1.0, energy=1.1, gear="Rippling fins", deck_w=0.55, color="#2fc3ae", desc="Tidewright courier that swims. The fins ripple when it moves, and nobody at the yard will say what they do."),
 dict(key="trawler", name="Trawler", brand="Tidewright Yards", cls="M", tier=2, role="Salvage trawler", price=125000, hp=3.0, shield=2.2, regen=0.9, cargo=130, spd=0.95, mass=30, thrust=2.0, turn=2.7, mining=0.6, tractor=1.9, scan=1.1, fuel=1.1, guns=["M", "M"], turrets=[], mounts=2, drones=1, cool=1.3, energy=1.3, gear="Two booms with magnets", salvage=2.2, deck_w=0.4, color="#2fc3ae", desc="Tidewright salvager. Two booms swing out with a magnet on each, and the hold fills itself."),
 dict(key="floe", name="Floe", brand="Tidewright Yards", cls="M", tier=2, role="Harpoon gunship", price=215000, hp=4.0, shield=2.4, regen=0.9, cargo=30, spd=1.0, mass=34, thrust=2.6, turn=2.8, mining=0.6, tractor=1.4, scan=1.1, fuel=1.1, guns=["M", "M", "L"], turrets=["S", "S"], mounts=3, drones=0, cool=1.6, energy=1.6, gear="Harpoon gun down the middle", deck_w=0.4, color="#2fc3ae", desc="Tidewright icebreaker built round one harpoon gun. The gun kicks back half its own length every time."),
 dict(key="dredger", name="Dredger", brand="Tidewright Yards", cls="L", tier=3, role="Shipbreaker", price=460000, hp=5.0, shield=3.2, regen=0.9, cargo=260, spd=0.8, mass=56, thrust=2.7, turn=1.5, mining=0.6, tractor=2.2, scan=1.1, fuel=1.1, guns=["M", "M"], turrets=["M", "M"], mounts=2, drones=1, cool=1.5, energy=1.7, gear="Crane and claw on a turntable", salvage=3.0, deck_w=0.4, color="#2fc3ae", desc="Tidewright shipbreaker: two hulls, a bin between them, and a crane that turns its claw to whatever is left."),
 dict(key="capstan", name="Capstan", brand="Tidewright Yards", cls="L", tier=3, role="Salvage tug", price=520000, hp=5.2, shield=3.6, regen=0.9, cargo=300, spd=0.85, mass=60, thrust=3.8, turn=1.6, mining=0.6, tractor=3.0, scan=1.0, fuel=1.2, guns=["M", "M"], turrets=["M", "M"], mounts=2, drones=1, cool=1.5, energy=1.8, gear="Winch in the middle of the hull", deck_w=0.4, color="#2fc3ae", desc="Tidewright tug: a horseshoe of hull round one enormous winch. If it can be pulled, it has been."),
 # Halcyon's wider range (fine_halcyon.py).
 dict(key="mistral", name="Mistral", brand="Halcyon Coachworks", cls="S", tier=2, role="Grand touring racer", price=36000, hp=1.0, shield=1.5, regen=1.4, cargo=8, spd=1.6, mass=9, thrust=1.6, turn=5.4, mining=0.6, tractor=1.0, scan=1.2, fuel=1.3, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.2, gear="Wing fans that spread on boost", deck_w=0.55, color="#d8464f", desc="Halcyon racer with a folded fan on each shoulder. Open the throttle and both spread wide, mostly for the photographs."),
 dict(key="aurelia", name="Aurelia", brand="Halcyon Coachworks", cls="M", tier=2, role="Long-range explorer", price=215000, hp=2.4, shield=3.0, regen=1.3, cargo=44, spd=1.25, mass=24, thrust=2.6, turn=3.2, mining=0.6, tractor=1.0, scan=2.0, fuel=2.0, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.4, energy=1.6, gear="Glass bell and trailing sensor ribbons", deck_w=0.4, color="#d8464f", desc="Halcyon cruiser shaped like something from a deep sea: a lit glass bell, and four long ribbons that taste the space behind it."),
 # The Oruun's two ships (fine_oruun.py): tuned, never sold. `earned` is what
 # the pilot is told; they come with their trust level Kin.
 dict(key="cantor", name="Cantor", brand="The Oruun", cls="S", tier=1, role="Courier", price=36000, earned="Become Kin of the Oruun", hp=0.9, shield=2.0, regen=1.6, cargo=12, spd=1.55, mass=8, thrust=1.6, turn=5.4, mining=0.6, tractor=1.0, scan=1.4, fuel=1.3, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.3, gear="Two tines that hold its shield's note", deck_w=0.45, color="#8a5cc8", desc="An Oruun courier built like a tuning fork: two long tines either side of the pilot, humming one note between them. Never sold."),
 dict(key="chorale", name="Chorale", brand="The Oruun", cls="M", tier=2, role="Shield ship", price=175000, earned="Become Kin of the Oruun", hp=2.2, shield=4.2, regen=1.7, cargo=48, spd=1.1, mass=24, thrust=2.1, turn=3.3, mining=0.6, tractor=1.1, scan=1.4, fuel=1.6, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.7, gear="A standing ring that carries its shield", deck_w=0.45, color="#8a5cc8", desc="An Oruun ship that carries freight and keeps its neighbours safe: a great ring round a slim hull, and a strong shield. Never sold."),
 # The Thessil's two ships (fine_thessil.py): earned, never sold. `earned` is
 # what the pilot is told; they come with their trust level Kin.
 dict(key="samara", name="Samara", brand="The Thessil", cls="S", tier=1, role="Scout", price=34000, earned="Become Kin of the Thessil", hp=1.0, shield=1.5, regen=1.5, cargo=14, spd=1.45, mass=8, thrust=1.5, turn=5.2, mining=0.6, tractor=1.0, scan=1.7, fuel=1.4, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.1, gear="Crescent wing with folding tips", deck_w=0.45, color="#2f6b47", desc="A Thessil scout named for a winged seed: a round dark green hull in one smooth crescent of a wing, edged in copper. Never sold."),
 dict(key="arbour", name="Arbour", brand="The Thessil", cls="M", tier=2, role="Garden freighter", price=165000, earned="Become Kin of the Thessil", hp=2.8, shield=2.8, regen=1.5, cargo=90, spd=1.05, mass=26, thrust=2.0, turn=3.2, mining=0.6, tractor=1.2, scan=1.2, fuel=1.6, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.3, gear="Garden under glass between two cargo bays", deck_w=0.45, color="#2f6b47", desc="A Thessil freighter that carries its own weather: a long dark green hull with a garden under glass between two cargo bays. Never sold."),
 # Umbra's and WarTech's cut stones, after Umbra's Black Diamond
 # (art/voxel/pipeline/fine_cut.py). The Goshawk's turret comes up out of its
 # doors only to fight (art/hull_fit.gd FOLDS).
 dict(key="merlin", name="Merlin", brand="Umbra Works", cls="S", tier=1, role="Stealth duellist", price=55000, hp=1.0, shield=1.2, regen=1.3, cargo=4, spd=1.45, mass=9, thrust=1.7, turn=6.0, mining=0.6, tractor=1.0, scan=1.1, fuel=1.0, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.2, gear="Raised wing tips; low signature", deck_w=0.4, stealth=True, color="#9a6cff", desc="Umbra duellist drawn in one line from nose to wing tip. Two M guns, no patience, and gone before the echo."),
 dict(key="goshawk", name="Goshawk", brand="Umbra Works", cls="M", tier=2, role="Stealth gunship", price=290000, hp=3.0, shield=2.6, regen=1.2, cargo=14, spd=1.2, mass=24, thrust=2.8, turn=4.0, mining=0.6, tractor=1.0, scan=1.1, fuel=1.1, guns=["L", "L"], turrets=["M"], mounts=2, drones=0, cool=1.5, energy=1.5, gear="Folding turret; low signature", deck_w=0.4, stealth=True, color="#9a6cff", desc="Umbra's black diamond with claws: two L guns on its faces and a turret that stays under the floor until it is wanted."),
 dict(key="gyrfalcon", name="Gyrfalcon", brand="Umbra Works", cls="XL", tier=4, role="Stealth battleship", price=1400000, hp=6.4, shield=6.2, regen=1.2, cargo=120, spd=0.95, mass=72, thrust=3.8, turn=1.3, mining=0.6, tractor=1.0, scan=1.5, fuel=1.6, guns=["L", "L", "L", "L"], turrets=[], mounts=4, drones=0, cool=2.2, energy=3.0, gear="Eight weapon hatches; low signature", deck_w=0.4, stealth=True, color="#9a6cff", desc="The largest ship Umbra will not confirm. Four L guns, eight flush hatches and a hold of silence."),
 dict(key="buckler", name="Buckler", brand="WarTech Arms", cls="S", tier=1, role="Shield fighter", price=50000, hp=1.6, shield=2.2, regen=1.5, cargo=6, spd=1.15, mass=13, thrust=1.6, turn=4.8, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.2, energy=1.4, gear="Oversized shield emitter", deck_w=0.4, color="#c8323a", desc="WarTech shield fighter with a point at the front and an emitter two sizes too big behind the seat. It goes in first."),
 dict(key="mace", name="Mace", brand="WarTech Arms", cls="M", tier=2, role="Brawler", price=255000, hp=3.4, shield=2.8, regen=1.1, cargo=16, spd=1.15, mass=27, thrust=2.9, turn=3.6, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["M", "M", "M", "M"], turrets=[], mounts=4, drones=0, cool=1.5, energy=1.5, gear="Four guns in the bow", deck_w=0.4, color="#c8323a", desc="WarTech brawler: four M guns, forward wings and a bow made to be the first thing anyone meets."),
 dict(key="claymore", name="Claymore", brand="WarTech Arms", cls="XL", tier=4, role="Battleship", price=1350000, hp=8.2, shield=6.0, regen=1.1, cargo=140, spd=0.9, mass=80, thrust=3.6, turn=1.2, mining=0.6, tractor=0.8, scan=1.2, fuel=1.2, guns=["XL", "XL"], turrets=["L", "L", "M", "M"], mounts=2, drones=0, cool=2.3, energy=3.0, gear="Command deck on its back", deck_w=0.4, color="#c8323a", desc="WarTech battleship shaped like the thing it is named after: a long blade, two XL guns and a bridge where the hand would go."),
 # Two after the films everyone knows (art/voxel/pipeline/fine_classics.py)
 dict(key="margrave", name="Margrave", brand="Corvane Systems", cls="XL", tier=4, role="Dreadnought", price=1650000, hp=7.6, shield=7.4, regen=1.1, cargo=150, spd=0.85, mass=86, thrust=3.7, turn=1.1, mining=0.6, tractor=0.8, scan=1.3, fuel=1.3, guns=["XL"], turrets=["L", "L", "M", "M"], mounts=3, drones=4, cool=2.4, energy=3.2, gear="Long gun down the keel; two drone bays", deck_w=0.4, color="#d8b25a", desc="Corvane dreadnought: a dagger of stacked decks built round one gun as long as most ships. Four turrets see to everything the gun is not pointed at."),
 dict(key="turbot", name="Turbot", brand="Tidewright Yards", cls="M", tier=2, role="Smuggler", price=185000, hp=2.6, shield=2.2, regen=1.1, cargo=95, spd=1.3, mass=26, thrust=2.9, turn=4.0, mining=0.6, tractor=1.1, scan=1.1, fuel=1.3, guns=["M", "M"], turrets=["M"], mounts=2, drones=0, cool=1.3, energy=1.35, gear="Hidden hold (14) that scans can't see; three containers on the rim", hidden=14, deck_w=0.4, color="#2fc3ae", desc="Tidewright runabout with too much engine: a flat round hull, two stubby prongs, a cockpit hung out on the side and a hold the paperwork leaves out."),
 # Four that are all wing (art/voxel/pipeline/fine_wings.py). The Katar's and
 # the Glaive's wings open in a fight (drive "fight" in art/ship_parts.gd).
 dict(key="scythe", name="Scythe", brand="Umbra Works x WarTech Arms", cls="M", tier=2, role="Raider", price=225000, hp=3.2, shield=2.0, regen=1.0, cargo=40, spd=1.3, mass=25, thrust=3.1, turn=3.9, mining=0.6, tractor=1.5, scan=1.2, fuel=1.1, guns=["L", "M", "M"], turrets=[], mounts=3, drones=0, cool=1.4, energy=1.4, gear="Armoured wings; boarding hooks", deck_w=0.4, color="#d8d2c0", desc="A black raider with bone on every edge and two lit eyes over a beak. Umbra says WarTech built it. WarTech says Umbra did. Both will sell you one."),
 dict(key="sirocco", name="Sirocco", brand="Halcyon Coachworks", cls="S", tier=2, role="Luxury racer", price=42000, hp=1.0, shield=1.6, regen=1.5, cargo=6, spd=1.58, mass=9, thrust=1.7, turn=5.6, mining=0.6, tractor=1.0, scan=1.2, fuel=1.3, guns=["S", "S"], turrets=[], mounts=2, drones=0, cool=1.1, energy=1.2, gear="Long tanks in the wing tips", deck_w=0.4, color="#d8464f", desc="Halcyon racer drawn as one crescent of crimson wing round a slim ivory hull. It wins often, and is late to the prize giving on purpose."),
 dict(key="katar", name="Katar", brand="WarTech Arms", cls="S", tier=1, role="Strike fighter", price=51000, hp=1.4, shield=1.4, regen=1.2, cargo=4, spd=1.35, mass=11, thrust=1.8, turn=5.2, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["M", "M"], turrets=[], mounts=2, drones=0, cool=1.35, energy=1.3, gear="Wings that slide open in a fight", deck_w=0.4, color="#c8323a", desc="WarTech strike fighter, shut like a fist until somebody shoots. Then both wings slide out on their rails and let the heat go."),
 dict(key="glaive", name="Glaive", brand="WarTech Arms", cls="S", tier=1, role="Dogfighter", price=52000, hp=1.1, shield=1.2, regen=1.3, cargo=4, spd=1.45, mass=10, thrust=1.7, turn=6.4, mining=0.6, tractor=0.8, scan=1.0, fuel=0.9, guns=["S", "S", "S", "S"], turrets=[], mounts=4, drones=0, cool=1.2, energy=1.25, gear="Wings that scissor apart in a fight", deck_w=0.4, color="#c8323a", desc="WarTech dogfighter with two blades a side stacked on one great pivot. In a fight they scissor apart, a gun on the end of each."),
 # The first ship of every new pilot, the one on the game's logo. She is built up
 # over the opening missions (godot/src/progression/first_ship.gd): `stages` says
 # what differs before each of her five parts is on (art: fine_cruiser.py). Only
 # as good as the Skiff was, plus a second gun, so the first ship you buy counts.
 dict(key="cruiser", name="Cruiser", brand="Helix Dynamics", cls="S", tier=1, role="Your first ship", price=0, rebuy=5000, starter=True, hp=0.9, shield=0.9, regen=1.0, cargo=12, spd=1.08, mass=9, thrust=1.1, turn=4.6, mining=1.0, tractor=1.0, scan=1.0, fuel=1.0, guns=["S", "S", "Sm"], turrets=[], mounts=3, drones=0, cool=1.0, energy=0.95, deck_w=0.5, color="#7fe6ff", desc="The Helix every pilot starts in, one part at a time: scanner, mining laser, guns, cargo holds, main engine. It does a little of everything.", stages=[
  dict(role="First ship: she just flies", cargo=6, spd=0.95, thrust=0.9, guns=[], mounts=1),
  dict(role="First ship, with a scanner", cargo=6, spd=0.95, thrust=0.9, guns=[], mounts=1),
  dict(role="First ship, with a scanner and a mining laser", cargo=6, spd=0.95, thrust=0.9, guns=["Sm"], mounts=1),
  dict(role="First ship, with everything but holds and main engine", cargo=6, spd=0.95, thrust=0.9),
  dict(role="First ship, with only the main engine to come", spd=0.95, thrust=0.9)]),
]

# Fleet battles stage 1 (v0.196): ships are a long-term goal, priced by hours
# of play at the rank you would buy them from (careers/payscale.gd RATE, at the
# 60% paid-work duty the balance probe's career path assumes): a small ship
# from the starter rank, a medium from a small, a large from a medium, an XL
# capital from a large, the X Worldbreaker from a capital. Within a class the
# old order holds: the cheapest old hull gets the low end of the hours, the
# dearest the high end. The old price stays as `value`: running costs that
# grow with the ship (repairs, drive fuel: payscale.cost_mult) keep using it.
RANK_RATE = {"S": 800, "M": 1800, "L": 3500, "XL": 5500, "X": 8000}   # CR a minute at the buyer's rank
DUTY = 0.6
HOURS = {"S": (1.0, 2.0), "M": (3.0, 5.0), "L": (8.0, 12.0), "XL": (20.0, 30.0), "X": (40.0, 40.0)}


def price_hulls(hulls):
    for c, (lo, hi) in HOURS.items():
        group = [h for h in hulls if h["cls"] == c and h["price"] > 0]
        if not group:
            continue
        p0 = min(h["price"] for h in group)
        p1 = max(h["price"] for h in group)
        per_h = RANK_RATE[c] * 60 * DUTY
        for h in group:
            k = 0.0 if p1 == p0 else (h["price"] - p0) / (p1 - p0)
            hours = round(lo + (hi - lo) * k, 1)
            step = 1000 if c == "S" else 5000 if c == "M" else 50000
            h["value"] = h["price"]
            h["hours"] = hours
            h["price"] = int(round(hours * per_h / step) * step)


price_hulls(HULLS)

# Autonomous vehicles. Legacy indices 0-9 preserved. size = sprite length in world units.
UNITS = [
 dict(key="drone", name="Mining drone", role="miner", desc="Cuts small and medium rocks into loose ore.", price=420, grow=1.38, power=0.4, spd=205, dmg=17, cap=0, color="#76e4ca", pref="small"),
 dict(key="collector", name="Collector drone", role="collector", desc="Collects floating ore and returns it to a drop-off.", price=340, grow=1.38, power=0.3, spd=225, dmg=0, cap=16, color="#6fbcff"),
 dict(key="robot", name="Surface robot", role="robot", desc="Lands on a rock and strips its surface, spilling ore.", price=1100, grow=1.45, power=0.8, spd=137, dmg=40, cap=0, color="#f6a573", robot="surface"),
 dict(key="shuttle", name="Cargo shuttle", role="transport", desc="Collects ore and accepts transfers from miners in the field.", price=950, grow=1.42, power=0.6, spd=185, dmg=0, cap=60, color="#e1cf82"),
 dict(key="barge", name="Mining barge", role="minehauler", desc="Mines and carries its own ore; unloads into transports.", price=1200, grow=1.52, power=1.2, spd=112, dmg=120, cap=75, color="#bc9ef9", pref="medium"),
 dict(key="freighter", name="Heavy freighter", role="transport", desc="Huge field transport and collector.", price=2200, grow=1.52, power=1.5, spd=145, dmg=0, cap=220, color="#82c6b3", needs="dronefab"),
 dict(key="crusher", name="Asteroid crusher", role="capital", desc="Swallows fragments whole and grinds large rocks with drum cutters.", price=5400, grow=1.6, power=3, spd=100, dmg=350, cap=180, color="#f48389", needs="shipyard", pref="large"),
 dict(key="carrier", name="Drone carrier", role="capital", desc="Launches its own drone wing and mines large rocks.", price=11000, grow=1.65, power=5, spd=125, dmg=650, cap=320, color="#f4d894", needs="shipyard", pref="large"),
 dict(key="refinery", name="Refinery ship", role="refiner", desc="Collects ore and refines it in place; no return trips.", price=3800, grow=1.55, power=2.5, spd=125, dmg=0, cap=90, color="#f3b778", needs="dronefab"),
 dict(key="excavator", name="Planetary excavator", role="capital", desc="Wide-area extraction arm with immense storage.", price=18000, grow=1.75, power=6, spd=85, dmg=1200, cap=700, color="#eaa3ff", sold="rust", needs="shipyard", pref="large"),
 dict(key="deeprobot", name="Deep-core driller", role="robot", desc="Drills deep: works through hard rocks and formation cores.", price=900, grow=1.5, power=1, spd=120, dmg=70, cap=0, color="#ffcf6a", robot="deep", sold="capital", needs="dronefab"),
 dict(key="titan", name="Titan processor", role="robot", desc="Clamps onto large rocks only and processes them in bulk.", price=2600, grow=1.55, power=2, spd=95, dmg=210, cap=0, color="#ff8a6a", robot="heavy", sold="capital", needs="dronefab"),
 dict(key="platform", name="Extraction platform", role="platform", desc="Colossal stationary installation: anchors in the densest field and mines everything around it.", price=42000, grow=1.8, power=10, spd=40, dmg=900, cap=900, color="#b8f0ff", sold="rust", needs="shipyard", mats=m(Machinery=8, Hull_plating=8)),
 dict(key="hauler", name="Bulk hauler", role="transport", desc="Pure logistics: shuttles stock between field transports and drop-offs.", price=1600, grow=1.5, power=1.2, spd=170, dmg=0, cap=360, color="#d8e6a0", needs="dronefab", hauler=1),
 dict(key="tanker", name="Refuelling drone", role="tanker", desc="Escorts your ship and tops up its fuel. Carries 120 fuel, then must fly home to refill.", price=1800, grow=1.6, power=0.4, spd=260, dmg=0, cap=0, color="#9be37a", sold="traders", tank=120),
]

STRUCTURES = [
 dict(key="depot", name="Storage depot", cost=650, power=1, storage=600, dropoff=1, field=1, color="#6cd8c3", desc="Field drop-off in the belt. +600 storage."),
 dict(key="refinery", name="Refinery", cost=1800, power=3, dropoff=1, field=1, color="#f0bf6f", desc="Field drop-off that runs refining recipes; +6% local sale value."),
 dict(key="factory", name="Manufacturing plant", cost=3200, power=5, color="#be9ef8", desc="Runs manufacturing recipes. Each plant cuts vehicle prices 10% (max 40%)."),
 dict(key="dronefab", name="Drone factory", cost=2400, power=4, color="#8ff0c8", desc="Required for advanced vehicles. Cuts vehicle prices 10% (max 40% with plants)."),
 dict(key="power", name="Power station", cost=1500, power=-20, color="#ffe46b", desc="Supplies 20 power to this planet's installations."),
 dict(key="lab", name="Assay laboratory", cost=2000, power=3, cr=6.0, color="#a6c8ff", desc="Runs ore assays for clients: 6 credits a second while powered, paid into your station account (collect in person, holds 10 minutes)."),
 dict(key="shipyard", name="Shipyard", cost=6000, power=6, color="#ffb08a", desc="Builds tier 3+ hulls and capital vehicles; -10% hull prices."),
 dict(key="terminal", name="Logistics terminal", cost=2800, power=2, storage=300, dropoff=1, field=1, color="#c8f08a", desc="Field drop-off with fast docking; transports here unload instantly."),
 dict(key="tradeport", name="Orbital trade port", cost=5200, power=2, color="#ffd08a", desc="+8% sale prices on this planet; doubles contract offers."),
]

# Plans (v0.66, replaces the research tree): one-time purchases sold in
# shops. A schematic unlocks factory recipes or crafting gear, a retrofit is a
# lasting bonus. (v0.77: charters are gone; megastructures crown your Great
# stations instead.) zone: the shop
# that sells it (src/stations/shop_items.gd ZONES); sold: where (see SOLD_AT
# below); unique: a field blueprint that grants the plan instead (never
# sold). Keys keep the old technology keys so older saves carry over.
#
# Gear, vehicles and base kits are sold directly. Their sold= tag says where:
# missing = every station, "capital" = capitals (and your home system),
# a culture key = any station in that culture's space.
SOLD_AT = ["", "capital", "rust", "concord", "traders", "vharr"]
PLANS = [
 # --- schematics: factory recipes (Habitat Works)
 dict(key="refining", kind="schematic", zone="modules", sold="", price=1500, name="Refinery blueprints", desc="Titanium alloy and coolant recipes for your refineries."),
 dict(key="steel", kind="schematic", zone="modules", sold="", price=4000, name="Steelworks blueprints", desc="Steel, machinery and hull plating recipes for your plants."),
 dict(key="electronics", kind="schematic", zone="modules", sold="capital", price=8000, name="Electronics blueprints", desc="Electronics and fuel cell recipes for your plants."),
 dict(key="advanced_mfg", kind="schematic", zone="modules", sold="capital", price=20000, name="Advanced manufacturing blueprints", desc="Superconductor, drone part and advanced component recipes."),
 dict(key="quantum_fab", kind="schematic", zone="modules", sold="concord", price=60000, name="Quantum fabrication blueprints", desc="Quantum core and exotic alloy recipes, and the Quantum surveyor at the bench."),
 dict(key="xeno", kind="schematic", zone="modules", sold="vharr", price=18000, name="Relic study blueprints", desc="Study ancient relics into quantum cores."),
 # --- schematics: crafting gear (bench)
 dict(key="thermal_lance", kind="schematic", zone="gear", sold="rust", price=25000, name="Thermal lance blueprint", desc="Craft the Thermal lance at any bench."),
 dict(key="he3", kind="schematic", zone="systems", sold="concord", price=30000, name="Helium-3 core blueprint", desc="Craft the Helium-3 fusion core at any bench."),
 dict(key="zero_point", kind="schematic", zone="systems", sold="concord", price=100000, name="Zero-point blueprints", desc="Craft the Zero-point core and Dimensional hold at any bench."),
 dict(key="dark_drive", kind="schematic", zone="systems", sold="vharr", price=80000, name="Dark matter drive blueprint", desc="Craft the Dark matter drive at any bench."),
 dict(key="singularity", kind="schematic", zone="systems", sold="vharr", price=140000, name="Singularity blueprints", desc="Craft the Singularity funnel and Phase-change sink at any bench."),
 # --- retrofits: lasting bonuses
 dict(key="capacitors", kind="retrofit", zone="outfit", sold="", price=1500, name="Capacitor bank retrofit", desc="+30% capacitor on every ship you fly."),
 dict(key="thermal_reg", kind="retrofit", zone="outfit", sold="", price=3000, name="Thermal regulation retrofit", desc="+20% cooling on every ship you fly."),
 dict(key="fracture", kind="retrofit", zone="outfit2", sold="", price=3000, name="Fracture mechanics retrofit", desc="Damaged rocks shed 50% more ore while being cut."),
 dict(key="swarm_coord", kind="retrofit", zone="fleet", sold="", price=2000, name="Swarm coordination suite", desc="Your units share targets: +15% fleet damage."),
 dict(key="logistics1", kind="retrofit", zone="fleet", sold="", price=2500, name="Transfer protocols", desc="Collectors hand their ore to nearby transports instead of flying home."),
 dict(key="carrier", kind="retrofit", zone="fleet", sold="capital", price=15000, name="Carrier doctrine", desc="Drone carriers launch four drones instead of two."),
 dict(key="bulk", kind="retrofit", zone="fleet", sold="traders", price=12000, name="Bulk freight racks", desc="+35% cargo for every transport vehicle."),
 # --- found in the field only: a unique blueprint grants these
 dict(key="graviton", kind="schematic", unique="graviton", name="Graviton disruptor blueprints", desc="Craft the Graviton disruptor: ignores hardness and drags ore inward."),
 dict(key="seed_swarm", kind="retrofit", unique="seed", name="Seed swarm protocol", desc="Drone factories assemble a free mining drone every 90 s (up to 12 per planet)."),
 dict(key="resonance", kind="retrofit", unique="resonance", name="Resonant fracturing", desc="Rocks you break split into one extra fragment and formation layers take double damage."),
 dict(key="chrono", kind="retrofit", unique="chrono", name="Chronite resonance", desc="Every vehicle moves 20% faster."),
]

# Research points a pre-v0.66 save had spent or banked are refunded at this
# rate (credits per point; blueprint points at BP_CREDITS each).
RP_CREDITS = 5
BP_CREDITS = 1500
# Old technology costs, kept only to refund older saves.
OLD_TECH_RP = dict(optics=40, chain=120, heavy_laser=160, wide=320, fracture=260, thermal_lance=1200, overclock=500,
 vector=60, hulls2=90, hulls3=420, hulls4=1600, heavy_drive=900, cryo=300, swarm_coord=80, deep_drill=220, titan=700,
 carrier=600, industrial=1400, swarm=1500, platforms=4000, logistics1=140, graviton_basics=200, refuel=320, bulk=500,
 trade=380, gate=5000, refining=100, steel=240, electronics=420, advanced_mfg=1100, quantum_fab=3600, megastructures=3000,
 capacitors=70, thermal_reg=180, breeder=520, he3=1500, faraday=260, prospecting=150, void=300, xeno=900, dark_drive=4200,
 zero_point=5200, exotic_frames=6500, singularity=8000, graviton=2500, phase_hull=3500, worldbreaker=9000, seed_swarm=1800,
 resonance=2200, chrono=6000)

UNIQUE_BLUEPRINTS = [
 dict(key="graviton", name="Graviton disruptor schematics", min_planet=4),
 dict(key="phase", name="Phase lattice fragments", min_planet=8),
 dict(key="keel", name="Worldbreaker keel plans", min_planet=14),
 dict(key="seed", name="Seed swarm protocol", min_planet=2),
 dict(key="resonance", name="Resonant fracture codex", min_planet=3),
 dict(key="chrono", name="Chronite resonance lattice", min_planet=10),
]

# Megastructures (v0.77): no longer built on their own. A Great station is
# crowned with its speciality's megastructure (colonies.gd MEGA_OF), which
# brings the effect; the stages only set how the voxel model is drawn.
MEGA = [
 dict(key="orbital_shipyard", name="Orbital shipyard", desc="Hull prices -25% and capital vehicles -20%.", stages=[
  dict(name="Keel frame", credits=40000, mats=m(Steel=40, Hull_plating=10), time=60),
  dict(name="Dry docks", credits=60000, mats=m(Machinery=20, Hull_plating=20), time=90),
  dict(name="Gantry cranes", credits=80000, mats=m(Advanced_components=8, Electronics=20), time=120),
  dict(name="Commissioning", credits=120000, mats=m(Quantum_core=2, Superconductor=10), time=150)]),
 dict(key="refinery_complex", name="Grand refinery complex", desc="Every refinery and plant runs twice as fast.", stages=[
  dict(name="Smelter foundations", credits=50000, mats=m(Steel=50, Refined_iron=80), time=60),
  dict(name="Furnace array", credits=70000, mats=m(Machinery=24, Coolant=60), time=90),
  dict(name="Process towers", credits=100000, mats=m(Superconductor=8, Electronics=24), time=120)]),
 dict(key="logistics_gate", name="Interplanetary logistics gate", desc="Fleet relocation is instant and every planet's vehicles move 15% faster.", stages=[
  dict(name="Anchor ring", credits=90000, mats=m(Hull_plating=40, Steel=80), time=90),
  dict(name="Field coils", credits=140000, mats=m(Superconductor=20, Fuel_cells=60), time=120),
  dict(name="Gate lattice", credits=200000, mats=m(Exotic_alloy=6, Quantum_core=4), time=180),
  dict(name="Ignition", credits=260000, mats=m(Quantum_core=6, Dark_matter=6), time=200)]),
 dict(key="industrial_ring", name="Planetary industrial ring", desc="A ring around the planet: +25% sale prices and +50% station taxes there.", stages=[
  dict(name="Ring segments", credits=120000, mats=m(Steel=120, Hull_plating=40), time=120),
  dict(name="Habitat modules", credits=160000, mats=m(Machinery=40, Electronics=40), time=150),
  dict(name="Mass drivers", credits=220000, mats=m(Advanced_components=20, Superconductor=16), time=180),
  dict(name="Closing the ring", credits=300000, mats=m(Exotic_alloy=8, Quantum_core=6), time=240)]),
]

# Solar systems. Planet lists are generated from these templates at runtime
# (see godot/src/galaxy/galaxy.gd): each planet entry is type + optional overrides.
# capital=True marks the system's capital planet (v0.48): the main station
# orbits it and its capital city is the system's big landing zone
# (godot/src/planets/capitals.gd). Generated systems pick their most
# livable world instead.
# Environment types: temperate volcanic frozen crystalline gas rogue metallic
# anomalous desert ocean toxic magnetic.
SYSTEMS = [
 dict(key="kepler", name="Kepler Reach", star="#ffe9a8", nebula=["#1b2d4f","#3a2f6b","#16485a"], desc="Where most careers start: the Ring Docks sign on new pilots, the lanes are friendly and the belts gentle.", planets=[
  dict(name="Terra", capital=True, type="temperate", color="#3f92a7", shade="#244b6a", land="#61977c", count=84, hard=1, resources=[0,0,1,1,2,14,15,19], radius=1150),
  dict(name="Vulcan", type="volcanic", color="#c26b42", shade="#643849", land="#f3a34d", count=115, hard=1.45, resources=[1,2,2,3,8,14,22,19,18], radius=1430),
  dict(name="Cryos", type="frozen", color="#84d3df", shade="#3b6597", land="#d4e4f3", count=150, hard=2.1, resources=[9,9,10,4,3,25,23,19,26], radius=1650),
  dict(name="Amethyst", type="crystalline", color="#9860bd", shade="#4b346f", land="#d791d0", count=190, hard=3, resources=[3,4,4,5,15,26,18], radius=1850),
  dict(name="Hyperion", type="gas", color="#d4af70", shade="#76545a", land="#ead9a6", count=230, hard=4.3, resources=[4,5,6,11,10,24,27], radius=2100),
  dict(name="Nyx", type="rogue", color="#717f9f", shade="#303753", land="#a2b2c4", count=280, hard=6, resources=[4,5,6,6,19,21], radius=2350),
  dict(name="Helios", type="metallic", color="#c7a55f", shade="#766042", land="#f3dba3", count=330, hard=8, resources=[5,6,11,7,18,20], radius=2600),
  dict(name="Oblivion", type="anomalous", color="#704a96", shade="#28213d", land="#e875a9", count=390, hard=11, resources=[6,7,7,12,29], radius=2850),
 ]),
 dict(key="ember", name="Ember Verge", star="#ff9a5c", nebula=["#3d1a1a","#5a2a14","#2a1430"], desc="Rough Concord border space settled by Clan miners: the Ember Cut still glows, and mining runs hot.", planets=[
  dict(name="Scoria", type="volcanic", count=300, hard=13, resources=[1,8,8,14,22,16], radius=2300),
  dict(name="Brimstone", type="toxic", count=330, hard=15, resources=[15,21,22,17,8], radius=2450),
  dict(name="Forgeheart", capital=True, type="metallic", count=360, hard=17, resources=[8,3,16,18,19,4], radius=2600),
  dict(name="Ashfall", type="desert", count=340, hard=19, resources=[0,15,18,20,26], radius=2500),
  dict(name="Pyre", type="volcanic", count=400, hard=22, resources=[21,22,28,26,8], radius=2750),
  dict(name="Kiln Prime", type="gas", count=440, hard=24, resources=[10,24,20,6], radius=2900, rings=1),
 ]),
 dict(key="glacier", name="Glacier Drift", star="#a8dcff", nebula=["#10304a","#1d4a6b","#203060"], desc="Ice worlds that fuel the Concord: the Shelf is cut into the cheapest drive fuel in charted space.", planets=[
  dict(name="Rime", type="frozen", count=380, hard=26, resources=[9,25,23,17,3], radius=2600),
  dict(name="Glasswater", type="ocean", count=400, hard=28, resources=[9,10,23,19,27], radius=2700),
  dict(name="Hoarfrost", type="frozen", count=430, hard=31, resources=[25,24,28,4,17], radius=2850),
  dict(name="Boreal", capital=True, type="temperate", count=420, hard=33, resources=[14,16,15,18,27], radius=2800),
  dict(name="Whiteout", type="gas", count=520, hard=36, resources=[10,24,9,25,23], radius=3100, rings=1),
 ]),
 dict(key="aurora", name="Aurora Expanse", star="#d0a8ff", nebula=["#2a1850","#123c40","#40205a"], desc="Resorts and clinics on the edge of the Veil, over magnetic storms and dense ringed giants.", planets=[
  dict(name="Halo", type="magnetic", count=460, hard=40, resources=[4,11,21,20,29], radius=2900),
  dict(name="Corona", type="gas", count=600, hard=42, resources=[10,24,9,11,6], radius=3200, rings=1),
  dict(name="Lumen", capital=True, type="crystalline", count=480, hard=46, resources=[5,26,27,28,12], radius=3000),
  dict(name="Tempest", type="magnetic", count=500, hard=50, resources=[29,21,20,18,6], radius=3050),
  dict(name="Borealis", type="gas", count=640, hard=54, resources=[24,10,28,29,11], radius=3300, rings=1),
  dict(name="Vesper", type="toxic", count=520, hard=58, resources=[7,20,21,29,26], radius=3100),
 ]),
 dict(key="eidolon", name="Eidolon Rift", star="#ff7ad9", nebula=["#301040","#401030","#102040"], desc="Where space folds. Exotic matter and impossible formations.", planets=[
  dict(name="Shard", type="anomalous", count=520, hard=64, resources=[7,12,29,30,28], radius=3100),
  dict(name="Echo", type="crystalline", count=540, hard=70, resources=[12,27,28,30,5], radius=3200),
  dict(name="Null", type="rogue", count=560, hard=76, resources=[29,30,7,31], radius=3300),
  dict(name="Paradox", type="anomalous", count=600, hard=84, resources=[30,31,12,29,13], radius=3400),
  dict(name="Terminus", capital=True, type="anomalous", count=660, hard=92, resources=[31,30,13,12,29], radius=3500, rings=1),
 ]),
]

# ---- v0.29 planet landings, phase 1 (issue #110): moons --------------------
# Landable moons in space. A moon orbits its planet's world outside the
# asteroid ring (angle: radians round the ring centre, 0 = right, pi/2 = down,
# the station side; orbit: distance past the ring's outer edge). It is drawn
# by the voxel shader from art/voxel/pipeline/moons.py (model). Its landing
# sites are the SITES entries whose "body" is the moon's key.
MOONS = [
 dict(key="selka", name="Selka", planet="Terra", model="vx_moon_selka", scale=3.2, orbit=760, angle=2.25,
      airless=True, gravity=0.17,
      desc="Terra's grey moon: airless regolith plains, old craters and a few mining and survey camps."),
]

# Environment rules applied by type.
ENV = {
 "temperate": dict(label="Temperate", desc="Calm space. No special conditions."),
 "volcanic": dict(label="Volcanic", heat=1.5, value=1.1, desc="Mining heat +50%. Ore sells for +10%."),
 "frozen": dict(label="Frozen", accel=0.7, cool=1.5, desc="Thrust -30% (thermal jacket or cryo drive cancels). Cooling +50%."),
 "crystalline": dict(label="Crystalline", shatter=1, desc="Rocks shatter into an extra fragment."),
 "gas": dict(label="Gas giant", dense=1, desc="Dense, high-volume rings of small rocks and gases."),
 "rogue": dict(label="Rogue world", dark=1, desc="Dim starlight: sensor range -25%."),
 "metallic": dict(label="Metallic", hard=1, desc="Rocks are 25% harder but hold 20% more ore."),
 "anomalous": dict(label="Anomalous", formations=2, desc="Extra formations; rocks drift unpredictably."),
 "desert": dict(label="Dust belt", heat=1.2, desc="Abrasive dust: heat +20%; rocks are large."),
 "ocean": dict(label="Ocean world", cool=1.3, desc="Moist ice belts: cooling +30%, more ice."),
 "toxic": dict(label="Toxic", energy=1.25, desc="Corrosive clouds: energy use +25%."),
 "magnetic": dict(label="Magnetic storm", magnetic=1, desc="Sensors scrambled: minimap and labels jitter without a Faraday scanner."),
}

ACHIEVEMENTS = [   # v0.79: the pre-v0.27 ones have a category and tier too
 dict(key="first_rock", name="Breaking ground", desc="Destroy your first asteroid.", cat="Mining", tier="bronze"),
 dict(key="first_sale", name="Open for business", desc="Deliver your first cargo.", cat="Trade & hauling", tier="bronze"),
 dict(key="first_drone", name="Not alone", desc="Build your first autonomous vehicle.", cat="Crafting & home", tier="bronze"),
 dict(key="fleet25", name="Swarm", desc="Operate 25 vehicles.", cat="Mining", tier="silver"),
 dict(key="fleet100", name="Armada", desc="Operate 100 vehicles.", cat="Mining", tier="gold"),
 dict(key="rare", name="Glitter", desc="Discover a rare mineral.", cat="Mining", tier="bronze"),
 dict(key="epic", name="Motherlode", desc="Discover an epic mineral.", cat="Mining", tier="silver"),
 dict(key="legendary", name="Legend of the belt", desc="Discover a legendary mineral.", cat="Mining", tier="gold"),
 dict(key="mythic", name="Mythic find", desc="Discover a mythic mineral.", cat="Mining", tier="gold"),
 dict(key="system2", name="Beyond Kepler", desc="Reach a second solar system.", cat="Travel", tier="bronze"),
 dict(key="refine", name="Value added", desc="Produce a refined material.", cat="Crafting & home", tier="bronze"),
 dict(key="component", name="Assembly line", desc="Manufacture a component.", cat="Crafting & home", tier="bronze"),
 dict(key="quantum", name="Quantum leap", desc="Manufacture a quantum core.", cat="Crafting & home", tier="gold"),
 dict(key="million", name="Millionaire", desc="Earn 1,000,000 credits in total.", cat="Trade & hauling", tier="silver"),
 dict(key="billion", name="Conglomerate", desc="Earn 1,000,000,000 credits in total.", cat="Trade & hauling", tier="gold"),
 dict(key="formation", name="Giant slayer", desc="Break a unique asteroid formation.", cat="Mining", tier="silver"),
 dict(key="contracts10", name="Reliable partner", desc="Complete 10 contracts.", cat="Trade & hauling", tier="silver"),
 dict(key="mastery", name="One with the ship", desc="Reach mastery 5 with a hull.", cat="Ships", tier="gold"),
 dict(key="tier5", name="Exotic engineering", desc="Own a tier 5 hull.", cat="Ships", tier="gold"),
]

ACHIEVEMENTS += ACHIEVEMENTS_V27   # v0.27 expanded achievements (content_codex.py)

MASTERY = [
 dict(key="extraction", name="Extraction", desc="Manual mining", ranks=["+15% mining damage","-20% mining heat","+44% mining damage"]),
 dict(key="hauling", name="Hauling", desc="Cargo work", ranks=["+20% cargo","Cargo weighs 30% less","+40% cargo"]),
 dict(key="command", name="Fleet command", desc="Leading units", ranks=["+10% unit damage here","+15% unit speed here","+25% unit damage, +2 companions"]),
 dict(key="hunting", name="Rare hunting", desc="Rare minerals", ranks=["+15% rare finds","Rare ore shows on minimap","+35% rare finds"]),
 dict(key="gunnery", name="Gunnery", desc="Fighting", ranks=["+10% gun damage","Shields recharge 25% faster","+20% gun damage, +15% shields"]),
 dict(key="exploration", name="Exploration", desc="High-speed travel", ranks=["+10% top speed","+20% thrust, -30% engine energy","+32% top speed, afterburner free"]),
]

# The mastery paths each hull offers, best fit first: only miners get the mining
# ones, only ships with drones fleet command. FIT names what the numbers miss.
ROOMY = dict(S=20, M=60, L=100, XL=300, X=300)      # hold cells that make a hauler
FIT = dict(
 gunnery=("ighter", "nterceptor", "unship", "omber", "escort", "ounty", "Raider", "Brawler", "attle", "Dreadnought", "Flagship", "Siege", "Missile", "duellist", "Police", "War miner", "Dropship", "fortress", "breaker"),
 hauling=("haul", "Haul", "ourier", "reighter", "ransport", "Smuggler", "lifter", "tug", "Tug", "train", "alvage", "Shipbreaker", "Ore collector", "cutter"),
 exploration=("xplorer", "Scout", "scout", "urvey", "scanner", "racer", "ourier", "escue", "spy", "Long-range", "Smuggler", "Shield ship"),
)

def mastery_paths(h):
    mines = "dig" in h or any(s.endswith("m") for s in h["guns"])
    score = dict(
        extraction=4 if mines else 0,
        hunting=3 if mines else 0,
        command=min(3.5, h["drones"] * 0.7) if h["drones"] else 0,
        gunnery=1 + 0.1 * len([s for s in h["guns"] + h["turrets"] if not s.endswith("m")]),
        hauling=2 if h["cargo"] >= ROOMY[h["cls"]] else 0.5,
        exploration=2 if h["spd"] >= 1.3 or h["fuel"] >= 1.5 or h["scan"] >= 1.5 else 0.8)
    for k, words in FIT.items():
        if any(w in h["role"] for w in words):
            score[k] += 3
    # a hold too small to matter is no reason to offer hauling
    best = sorted((k for k in score if score[k] >= 0.7), key=lambda k: -score[k])
    return best[:4 if h["key"] in ("prospector", "cruiser", "skiff") else 3]

for _h in HULLS:
    _h["paths"] = mastery_paths(_h)

# ---------------------------------------------------------------- crafting
# Every raw ore is either a money ore (always sold for credits, never used in
# a recipe) or a crafting ore (kept as a material; the exchange buys it back
# at half price). Tiers follow rarity: 1 Iron, 2 Titanium, 3 Cobalt,
# 4 Iridium, 5 Exotic. A manufactured good takes the tier of its rarest input.
MONEY = {"Stone", "Silver", "Gold", "Platinum", "Palladium", "Ruby", "Emerald", "Diamond", "Void crystal"}
ORE_TIER = {
 "Iron":1, "Copper":1, "Nickel":1, "Silicon":1, "Aluminium":1, "Ice":1, "Methane ice":1, "Nitrogen ice":1,
 "Titanium":2, "Lithium":2, "Hydrogen":2, "Tungsten":2, "Thorium":2,
 "Cobalt":3, "Crystal":3, "Uranium":3, "Helium-3":3,
 "Iridium":4, "Void matter":4,
 "Neutronium":5, "Dark matter":5, "Chronite":5, "Ancient relic":5,
}
TIER_NAMES = ["", "Iron", "Titanium", "Cobalt", "Iridium", "Exotic"]

# New craft-only gear, appended so older equipment indices never move.
EQ["weapon"].append(dict(name="Iron drill head", kind="beam", dmg=1.6, range=135, energy=4, heat=4, cost=0, mass=3, craft=1, desc="Hand-made drill head. Tough, simple and cheap to build."))
EQ["weapon"].append(dict(name="Cobalt drill head", kind="beam", dmg=2.9, range=170, energy=7, heat=6, cost=0, mass=4, craft=1, desc="Cobalt-edged beam head: cuts hard rock fast."))
EQ["cargo"].append(dict(name="Titanium cargo pod", cap=110, mass=3, energy=1, cost=0, craft=1, desc="+110 capacity in a light titanium shell."))
EQ["engine"].append(dict(name="Cobalt thrusters", thrust=1.9, speed=1.6, turn=1.3, energy=3, mass=4, cost=0, craft=1, desc="Cobalt-lined nozzles: strong and quick."))
EQ["reactor"].append(dict(name="Iridium core", output=30, capacitor=170, heat=0, mass=4, cost=0, craft=1, desc="Iridium-shielded core: strong, cool output."))

# Hand-drawn 3x3 patterns: rows of three characters, legend maps a character
# to a resource name (one unit per cell unless the legend gives [name, n]).
SHAPED = [
 dict(eq=["weapon", "Iron drill head"], rows=[" R ", "RWR", " N "], legend={"R":"Refined iron", "W":"Copper wire", "N":"Nickel"}),
 dict(eq=["cargo", "Titanium cargo pod"], rows=["TTT", "T T", "TTT"], legend={"T":"Titanium alloy"}),
 dict(eq=["weapon", "Cobalt drill head"], rows=[" C ", "CSC", " W "], legend={"C":["Cobalt", 2], "S":"Steel", "W":"Copper wire"}),
 dict(eq=["engine", "Cobalt thrusters"], rows=["S S", "CMC", "C C"], legend={"S":"Steel", "C":["Cobalt", 2], "M":"Machinery"}),
 dict(eq=["reactor", "Iridium core"], rows=["IXI", "XQX", "IXI"], legend={"I":["Iridium", 2], "X":"Titanium alloy", "Q":"Superconductor"}),
]
FILL = [4, 1, 7, 3, 5, 0, 2, 6, 8]

def auto_grid(inp):
    """Lay out an input dict {res index str: n} on the 3x3 grid."""
    grid = [None] * 9
    items = sorted(inp.items(), key=lambda kv: (-kv[1], int(kv[0])))
    free = list(FILL)
    left = len(items)
    for k, n in items:
        share = max(1, (len(free) - (left - 1)))
        cells = 1
        for c in range(min(share, n, 4), 0, -1):
            if n % c == 0:
                cells = c
                break
        for _ in range(cells):
            grid[free.pop(0)] = [int(k), n // cells]
        left -= 1
    return grid

# ---------------------------------------------------------------------------
# Crafting v0.26 (issue #63): blueprints you own (dropped by vaults, bosses,
# derelicts and high-tier missions; a few sold at station fabricators) for
# ship mods, special munitions and galley meals.
# Balance rule: materials at base value plus bench time (TIME_VALUE CR a
# second) lands at 60-90% of the shop price where a shop equivalent exists.
# Unique items (weapons, special munitions, meals) are craft-only.
CRAFT_TIME_VALUE = 8.0
# Nobody sells mods: MOD_REF is what a mod's own grade is worth on a hull class
# (each Mk is built onto the one below, so a Mk III takes all three), and the
# finish metal (refit.gd FINISHES) comes on top. Keep MISSILE_REF in step with
# pilot.gd MISSILE_PRICE and MOD_GRADE_K with refit.gd CRAFT_GRADES.
MOD_REF = {"S": 3000, "M": 8000, "L": 20000, "XL": 45000, "X": 90000}
MOD_GRADE_K = [0.05, 0.08, 0.12]          # Mk I, II, III
MOD_GRADE_REF = [0.75, 1.0, 1.35]         # share of MOD_REF each grade is worth
MOD_SLOTS = {"S": 2, "M": 2, "L": 3, "XL": 3, "X": 4}
# a mod for a bigger hull takes this many times the class-S materials; the
# bench time grows with the square root of the price step (MOD_REF ratio)
MOD_MAT_SCALE = {"S": 1.0, "M": 2.8, "L": 7.5, "XL": 18.0, "X": 36.0}
MISSILE_REF = 350
MOD_STATS = [
 # stat, name, what it does, materials for Mk I / Mk II / Mk III (class S)
 ("rate", "Fire-control tune", "gun fire rate",
  [{"Steel":4, "Copper wire":6, "Electronics":1, "Silicon wafer":4},
   {"Machinery":1, "Steel":4, "Electronics":2},
   {"Superconductor":1, "Machinery":1, "Electronics":3}]),
 ("speed", "Thruster tune", "top speed",
  [{"Steel":4, "Copper wire":6, "Fuel cells":3},
   {"Machinery":1, "Steel":4, "Fuel cells":4},
   {"Superconductor":1, "Machinery":1, "Fuel cells":3, "Helium-3":2}]),
 ("turn", "Gyro tune", "agility",
  [{"Steel":4, "Copper wire":6, "Machinery":1},
   {"Machinery":2, "Steel":4, "Copper wire":4},
   {"Superconductor":1, "Machinery":2, "Electronics":1, "Cobalt":2}]),
 ("regen", "Shield cycler", "shield regeneration",
  [{"Steel":4, "Copper wire":6, "Coolant":3, "Electronics":1},
   {"Machinery":1, "Steel":4, "Coolant":4, "Electronics":1},
   {"Superconductor":1, "Machinery":1, "Coolant":6, "Electronics":1}]),
 ("cargo", "Hold baffles", "cargo capacity",
  [{"Steel":4, "Copper wire":6, "Titanium alloy":4},
   {"Machinery":1, "Steel":4, "Titanium alloy":6},
   {"Superconductor":1, "Machinery":1, "Titanium alloy":8}]),
 ("mining", "Beam focus", "mining power",
  [{"Steel":4, "Copper wire":6, "Coolant":2, "Silicon wafer":6},
   {"Machinery":1, "Steel":4, "Crystal":6, "Electronics":1},
   {"Superconductor":1, "Machinery":1, "Crystal":6, "Iridium":4}]),
 ("hull", "Frame bracing", "hull strength",
  [{"Steel":4, "Copper wire":6, "Refined iron":12},
   {"Machinery":1, "Steel":4, "Hull plating":1, "Tungsten":6},
   {"Superconductor":1, "Machinery":1, "Hull plating":2}]),
]
MOD_TIME = [45, 75, 120]
CRAFT_WEAPONS = [
 dict(gun="caromel", name="Corvane Caromel ricochet pistol", tier=2, time=60, mats={"Titanium alloy":4, "Electronics":1, "Copper wire":4},
      desc="Rounds bounce off walls twice: hit guards behind cover."),
 dict(gun="arc9", name="Helix Arc-9 charge rifle", tier=3, time=90, mats={"Superconductor":1, "Titanium alloy":4, "Electronics":2},
      desc="Charges between shots: after 1.2 s of quiet a shot hits 2.2x harder. Every slug punches through two targets."),
 dict(gun="scatterhawk", name="WarTech Scatterhawk carbine", tier=2, time=75, mats={"Steel":6, "Machinery":1, "Tungsten":8},
      desc="Fires a flechette slug that bursts into six fragments a short way out."),
 dict(gun="leech", name="Umbra Leech SMG", tier=3, time=75, mats={"Electronics":2, "Void matter":2, "Steel":4},
      desc="Every hit draws back 15% of its damage as health."),
]
CRAFT_MUNITIONS = [
 dict(mun="missile", name="Missile pair", n=2, ref=2 * MISSILE_REF, tier=1, time=20, mats={"Steel":2, "Fuel cells":1},
      desc="Two standard missiles for your racks, made at the bench instead of bought."),
 dict(mun="emp", name="EMP missile pair", n=2, ref=0, tier=2, time=25, mats={"Electronics":2, "Fuel cells":1, "Steel":2},
      desc="Knocks the target's shields out completely, then 40 damage."),
 dict(mun="cluster", name="Cluster missile pair", n=2, ref=0, tier=2, time=30, mats={"Steel":4, "Fuel cells":2, "Machinery":1},
      desc="Splits on impact: 90 to the target and 60 to every hostile near it."),
 dict(mun="ap", name="Armour-piercing rounds", n=60, ref=0, tier=1, time=30, mats={"Tungsten":10, "Steel":3},
      desc="60 seconds of gunfire at +25% damage once the target's shields are down."),
 dict(mun="incendiary", name="Incendiary rounds", n=60, ref=0, tier=2, time=30, mats={"Hydrogen":6, "Methane ice":6, "Fuel cells":2},
      desc="60 seconds of gunfire that sets hulls burning: 12 damage a second for 4 seconds."),
]
# Meals: ingredients are food packs from your pouch and the ship's fridge
# (garden greens, food-court takeaways): only staples sold in every region. Effects live in personal.gd FOODS.
CRAFT_MEALS = [
 dict(food="stirfry", name="Garden stir-fry", tier=1, time=10, ing={"greens":2, "noodles":1}),
 dict(food="powerbowl", name="Spacer's power bowl", tier=1, time=12, ing={"greens":1, "skewers":1, "coffee":1}),
 dict(food="habstew", name="Hab stew", tier=2, time=15, ing={"greens":1, "noodles":1, "skewers":1}),
 dict(food="navbreakfast", name="Navigator's breakfast", tier=1, time=10, ing={"greens":1, "coffee":2}),
 dict(food="brawler", name="Brawler's feast", tier=2, time=15, ing={"greens":1, "skewers":2}),
]
# Animal parts (src/onfoot/loadout.gd LOOT; from src/planets/hunting.gd).
# HUNT_VALUE has the same values and is checked against it by the tests.
HUNT_VALUE = {"hide":60, "pelt":110, "chitin":90, "horn":80, "gland":120, "meat":25, "prime":420, "lumen":600, "scute":240, "rimepelt":260, "barkhide":240, "wingskin":250, "trophy":1500,
              "gw_collar":2600, "gw_belly":2600, "gw_spine":2600, "gw_fang":3400, "gw_ember":1800,
              "hb_brow":1900, "hb_knee":1900, "hb_horn":2400, "hb_shell":1900, "hb_amber":1300,
              "kr_hook":3200, "kr_crown":2600, "kr_fin":2400, "kr_eye":3400, "kr_ink":1800,
              "sr_vein":3000, "sr_sting":3200, "sr_scoop":2600, "sr_spark":1900,
              "vc_crusher":2900, "vc_cutter":2700, "vc_slab":3000, "vc_eye":2400, "vc_heart":1800,
              "sw_shank":2700, "sw_point":2600, "sw_burl":2900, "sw_amber":1700,
              "gs_brow":2300, "gs_hide":2500, "gs_ruff":2100, "gs_palm":3100, "gs_light":1700}
# Everyone knows these. item: suit:<slot>:<set> (suits.gd, personal.gd) or
# medpen; ref: its shop price, 0 when it is never sold.
CRAFT_HIDES = [
 dict(key="med", item="medpen", n=2, name="Field medpens", ref=240, tier=1, time=8, loot={"gland":1},
      desc="Two medpens, drawn from a bio gland."),
 dict(key="pack", item="suit:pack:fieldpack", name="Field pack", ref=1800, tier=1, time=20, loot={"hide":10, "pelt":3, "horn":2},
      desc="The same ten-slot pack the shops sell, sewn from hide."),
 dict(key="ram_helmet", item="suit:helmet:ram", name="Ramhead helmet", ref=1440, tier=2, time=20, loot={"horn":6, "pelt":3},
      desc="Medium helmet with great curled horns."),
 dict(key="ram_torso", item="suit:torso:ram", name="Ramhead core", ref=3360, tier=2, time=30, loot={"pelt":8, "hide":8, "horn":4, "prime":1},
      desc="Medium boarding mail under a thick fur ruff."),
 dict(key="ram_legs", item="suit:legs:ram", name="Ramhead legs", ref=2160, tier=2, time=25, loot={"pelt":6, "hide":6, "horn":2},
      desc="Medium leg mail lined with pelt."),
 dict(key="stag_helmet", item="suit:helmet:stag", name="Wild Hunt helmet", ref=1380, tier=3, time=20, loot={"horn":3, "pelt":2, "prime":1},
      desc="A light Mk III helmet under a stag skull and antlers."),
 dict(key="stag_torso", item="suit:torso:stag", name="Wild Hunt core", ref=2750, tier=3, time=30, loot={"pelt":6, "hide":4, "prime":2},
      desc="A light Mk III coat of pelts with a hunter's cape."),
 dict(key="stag_legs", item="suit:legs:stag", name="Wild Hunt legs", ref=1930, tier=3, time=25, loot={"hide":6, "pelt":3, "prime":1},
      desc="Light Mk III leg wraps."),
 dict(key="hive_helmet", item="suit:helmet:carapace", name="Hive carapace helmet", ref=6600, tier=3, time=30, loot={"chitin":16, "horn":10, "lumen":2, "gland":4, "prime":1},
      desc="A heavy Mk III helm of plated chitin."),
 dict(key="worm_helmet", item="suit:helmet:greatworm", name="Great worm helmet", ref=0, tier=3, time=60, loot={"gw_collar":1, "gw_ember":1, "horn":4},
      desc="Never sold. A heavy Mk III helm cut from the worm's collar, lit by its own ember."),
 dict(key="worm_torso", item="suit:torso:greatworm", name="Great worm core", ref=0, tier=3, time=90, loot={"gw_fang":1, "gw_belly":1, "gw_ember":1, "scute":4},
      desc="Never sold. Heavy Mk III shell, the worm's teeth stood round your neck."),
 dict(key="worm_legs", item="suit:legs:greatworm", name="Great worm legs", ref=0, tier=3, time=60, loot={"gw_spine":1, "scute":3},
      desc="Never sold. Heavy Mk III greaves cut from the worm's tail."),
 dict(key="hill_helmet", item="suit:helmet:hillback", name="Hillback helmet", ref=0, tier=3, time=60, loot={"hb_brow":1, "hb_amber":1, "horn":4},
      desc="Never sold. A heavy Mk III helm cut from a Hillback's brow, horns and all."),
 dict(key="hill_torso", item="suit:torso:hillback", name="Hillback core", ref=0, tier=3, time=90, loot={"hb_shell":1, "hb_horn":1, "hb_amber":1, "hide":10},
      desc="Never sold. Heavy Mk III plate of shell stone, the grass still on it."),
 dict(key="hill_legs", item="suit:legs:hillback", name="Hillback legs", ref=0, tier=3, time=60, loot={"hb_knee":1, "pelt":4},
      desc="Never sold. Heavy Mk III greaves, capped with a Hillback's own knees."),
 dict(key="kraken_helmet", item="suit:helmet:kraken", name="Ice kraken helmet", ref=0, tier=3, time=60, loot={"kr_crown":1, "kr_ink":1, "rimepelt":2},
      desc="Never sold. A medium Mk III helm under a crown of the kraken's own ice."),
 dict(key="kraken_torso", item="suit:torso:kraken", name="Ice kraken core", ref=0, tier=3, time=90, loot={"kr_hook":1, "kr_eye":1, "kr_ink":1, "rimepelt":3},
      desc="Never sold. Medium Mk III hide lit from inside, four of its arms down your back."),
 dict(key="kraken_legs", item="suit:legs:kraken", name="Ice kraken legs", ref=0, tier=3, time=60, loot={"kr_fin":1, "rimepelt":2},
      desc="Never sold. Medium Mk III leggings cut from a kraken's fin."),
 dict(key="ray_helmet", item="suit:helmet:stormray", name="Storm ray helmet", ref=0, tier=3, time=60, loot={"sr_scoop":1, "sr_spark":1, "wingskin":2},
      desc="Never sold. A light Mk III helm with a Storm ray's horns, still sparking."),
 dict(key="ray_torso", item="suit:torso:stormray", name="Storm ray core", ref=0, tier=3, time=90, loot={"sr_vein":2, "sr_spark":1, "wingskin":4},
      desc="Never sold. A light Mk III coat with the ray's wings for a cloak."),
 dict(key="ray_legs", item="suit:legs:stormray", name="Storm ray legs", ref=0, tier=3, time=60, loot={"sr_sting":1, "wingskin":2},
      desc="Never sold. Light Mk III leggings, strung with a Storm ray's sting."),
 dict(key="crab_helmet", item="suit:helmet:crab", name="Volcano crab helmet", ref=0, tier=3, time=60, loot={"vc_eye":1, "vc_heart":1, "chitin":6},
      desc="Never sold. A heavy Mk III helm of basalt columns with a fire in the middle."),
 dict(key="crab_torso", item="suit:torso:crab", name="Volcano crab core", ref=0, tier=3, time=90, loot={"vc_slab":1, "vc_crusher":1, "vc_heart":1, "chitin":10},
      desc="Never sold. Heavy Mk III plate of living basalt, the crab's claw on your shoulder."),
 dict(key="crab_legs", item="suit:legs:crab", name="Volcano crab legs", ref=0, tier=3, time=60, loot={"vc_cutter":1, "chitin":6},
      desc="Never sold. Heavy Mk III greaves shod with a Volcano crab's cutter."),
 dict(key="stilt_helmet", item="suit:helmet:stilt", name="Stiltwalker helmet", ref=0, tier=3, time=60, loot={"sw_burl":1, "sw_amber":1, "barkhide":2},
      desc="Never sold. A medium Mk III helm grown round six amber eyes."),
 dict(key="stilt_torso", item="suit:torso:stilt", name="Stiltwalker core", ref=0, tier=3, time=90, loot={"sw_shank":1, "sw_point":1, "sw_amber":1, "barkhide":3},
      desc="Never sold. Medium Mk III bark under a cloak of leaves."),
 dict(key="stilt_legs", item="suit:legs:stilt", name="Stiltwalker legs", ref=0, tier=3, time=60, loot={"sw_shank":1, "barkhide":2},
      desc="Never sold. Medium Mk III leggings of root and bark."),
 dict(key="hunter", item="suit:helmet:bounty", name="Hunter's helm", ref=0, tier=3, time=60, loot={"trophy":1, "prime":1, "horn":4},
      desc="Never sold. The strongest shield of any helmet you can make, built round an alpha's skull."),
 dict(key="weave", item="suit:torso:stealth", name="Shade weave", ref=0, tier=3, time=60, loot={"lumen":2, "prime":2, "gland":4},
      desc="Never sold. A cloth that drinks light, spun from luminous organs: light, tough and quick on its feet."),
 # the Storm ray's armour in its cousins' colours, from the same parts
 dict(key="stone_helmet", item="suit:helmet:stoneray", name="Stone stingray helmet", ref=0, tier=3, time=60, loot={"sr_scoop":1, "sr_spark":1, "wingskin":2},
      desc="Never sold. A light Mk III helm, grey as the rock a Stone stingray lies under."),
 dict(key="stone_torso", item="suit:torso:stoneray", name="Stone stingray core", ref=0, tier=3, time=90, loot={"sr_vein":2, "sr_spark":1, "wingskin":4},
      desc="Never sold. A light Mk III coat with a Stone stingray's wings for a cloak."),
 dict(key="stone_legs", item="suit:legs:stoneray", name="Stone stingray legs", ref=0, tier=3, time=60, loot={"sr_sting":1, "wingskin":2},
      desc="Never sold. Light Mk III leggings, strung with a Stone stingray's sting."),
 dict(key="eagle_helmet", item="suit:helmet:eagleray", name="Spotted eagle ray helmet", ref=0, tier=3, time=60, loot={"sr_scoop":1, "sr_spark":1, "wingskin":2},
      desc="Never sold. A light Mk III helm, near black, with a pale edge to it."),
 dict(key="eagle_torso", item="suit:torso:eagleray", name="Spotted eagle ray core", ref=0, tier=3, time=90, loot={"sr_vein":2, "sr_spark":1, "wingskin":4},
      desc="Never sold. A light Mk III coat with a Spotted eagle ray's wings for a cloak."),
 dict(key="eagle_legs", item="suit:legs:eagleray", name="Spotted eagle ray legs", ref=0, tier=3, time=60, loot={"sr_sting":1, "wingskin":2},
      desc="Never sold. Light Mk III leggings, strung with a Spotted eagle ray's sting."),
]
CRAFT_ROASTS = [
 dict(food="huntroast", name="Hunter's roast", tier=1, time=12, loot={"meat":3}, ing={}),
 dict(food="gamestew", name="Trapper's stew", tier=1, time=15, loot={"meat":2}, ing={"greens":1}),
]
CRAFT_STARTER = ["mod_speed_1", "mod_mining_1", "mun_missile", "meal_stirfry"]

# Gun attachments (godot/src/onfoot/gun_mods.gd MODS: ref is the price there).
# Everyone can make the plain ones; the rest need a blueprint.
CRAFT_GUNMODS = [
 dict(mod="post", name="Post grip", tier=1, ref=500, time=12, known=True, mats={"Steel":2},
      desc="Something to hold on to. 30% less kick."),
 dict(mod="spark", name="Spark sight", tier=1, ref=900, time=18, known=True, mats={"Electronics":1, "Steel":1, "Crystal":1},
      desc="One red dot in a hooded pane. Quick to use. Steadier from the hip and aimed."),
 dict(mod="claw", name="Talon grip", tier=1, ref=900, time=18, known=True, mats={"Steel":2, "Titanium alloy":2},
      desc="A hooked grip with a spare magazine clip. 15% quicker reload."),
 dict(mod="lamp", name="Lamp and laser", tier=1, ref=1200, time=20, known=True, mats={"Electronics":2, "Copper wire":2},
      desc="A torch and a laser in one box. Lights further ahead, shows your line of fire."),
 dict(mod="bipod", name="Bipod", tier=2, ref=1400, time=25, mats={"Steel":4, "Titanium alloy":3},
      desc="Two legs that fold down when you stop. Twice as steady when you stand still."),
 dict(mod="bell", name="Bell mouth", tier=2, ref=1500, time=25, mats={"Steel":5, "Copper wire":5},
      desc="A flared mouth for close work. 15% more damage, 25% less range."),
 dict(mod="hush", name="Hush", tier=2, ref=1600, time=30, mats={"Titanium alloy":4, "Hull plating":1},
      desc="A silencer wrapped in ribs. Heard from a third as far, 8% less damage."),
 dict(mod="hunter", name="Hunter scope", tier=2, ref=1800, time=30, mats={"Electronics":2, "Crystal":4, "Steel":2},
      desc="Short, fat and hard to break. 30% tighter aim, 10% more range."),
 dict(mod="howler", name="Howler brake", tier=2, ref=2000, time=30, mats={"Titanium alloy":6, "Hull plating":1},
      desc="Slots that throw the blast sideways. 45% less kick, louder."),
 dict(mod="longbarrel", name="Long barrel", tier=3, ref=2200, time=35, mats={"Steel":4, "Titanium alloy":8},
      desc="A fluted barrel with a ringed end. 20% more range, 8% more damage, slower reload."),
 dict(mod="farglass", name="Farglass", tier=3, ref=3200, time=45, mats={"Electronics":4, "Crystal":8, "Titanium alloy":3},
      desc="A scope as long as your forearm. 30% more range, very tight aim, slow to settle."),
 dict(mod="owl", name="Owl eye", tier=3, ref=3800, time=50, mats={"Superconductor":1, "Electronics":5, "Crystal":3},
      desc="Two green eyes that see warm things. Enemies glow in the dark while you aim."),
]

def build_crafting():
    bps = []
    for stat, nm, what, grades in MOD_STATS:
        for g, md in enumerate(grades):
            mk = g + 1
            src = ["shop", "derelict", "mission"] if mk == 1 else (["derelict", "mission", "vault", "boss"] if mk == 2 else ["vault", "boss", "mission"])
            bps.append(dict(key="mod_%s_%d" % (stat, mk), kind="mod", stat=stat, mk=mk, name="%s Mk %s" % (nm, "I" * mk if mk < 4 else str(mk)),
                            desc="+%d%% %s on the ship it is fitted to." % (round(MOD_GRADE_K[g] * 100), what),
                            tier=mk, sources=src, price=1500 if mk == 1 else 0, mats=mats(md), time=MOD_TIME[g]))
    for w in CRAFT_WEAPONS:
        # these guns are won from named bosses now (godot/src/onfoot/bosses.gd):
        # nothing drops the blueprints, the ones pilots already own still work
        bps.append(dict(key="gun_" + w["gun"], kind="weapon", gun=w["gun"], name=w["name"], desc=w["desc"], tier=w["tier"],
                        sources=[], price=0, mats=mats(w["mats"]), time=w["time"]))
    for mu in CRAFT_MUNITIONS:
        sold = mu["mun"] in ("missile", "ap")
        bps.append(dict(key="mun_" + mu["mun"], kind="munition", mun=mu["mun"], n=mu["n"], ref=mu["ref"], name=mu["name"], desc=mu["desc"],
                        tier=mu["tier"], sources=(["shop", "derelict", "mission"] if sold else ["derelict", "mission", "vault", "boss"]),
                        price=(1200 if sold else 0), mats=mats(mu["mats"]), time=mu["time"]))
    for gm in CRAFT_GUNMODS:
        src = [] if gm.get("known") else (["shop", "derelict", "mission"] if gm["tier"] == 2 else ["derelict", "mission", "vault", "boss"])
        bps.append(dict(key="gunmod_" + gm["mod"], kind="gunmod", mod=gm["mod"], ref=gm["ref"], name=gm["name"], desc=gm["desc"], tier=gm["tier"],
                        sources=src, price=900 if gm["tier"] == 2 else 0, known=bool(gm.get("known")), mats=mats(gm["mats"]), time=gm["time"]))
    for ml in CRAFT_MEALS:
        bps.append(dict(key="meal_" + ml["food"], kind="meal", food=ml["food"], name=ml["name"], desc="", tier=ml["tier"],
                        sources=["shop", "derelict", "mission"], price=400, mats={}, ing=ml["ing"], time=ml["time"]))
    for h in CRAFT_HIDES:
        bps.append(dict(key="hide_" + h["key"], kind="hide", item=h["item"], n=h.get("n", 1), ref=h["ref"], name=h["name"], desc=h["desc"], tier=h["tier"],
                        sources=[], price=0, known=True, mats={}, loot=h["loot"], time=h["time"]))
    for ml in CRAFT_ROASTS:
        bps.append(dict(key="meal_" + ml["food"], kind="meal", food=ml["food"], name=ml["name"], desc="", tier=ml["tier"],
                        sources=[], price=0, known=True, mats={}, loot=ml["loot"], ing=ml["ing"], time=ml["time"]))
    return dict(bps=bps, time_value=CRAFT_TIME_VALUE, mod_ref=MOD_REF, grade_k=MOD_GRADE_K, grade_ref=MOD_GRADE_REF,
                slots=MOD_SLOTS, mat_scale=MOD_MAT_SCALE, starter=CRAFT_STARTER)

def class_factor(cls):
    return MOD_REF[cls] / MOD_REF["S"]

def craft_cost(bp, cls="S"):
    """Materials at base value plus bench time, for a hull class (mods scale)."""
    f = class_factor(cls) if bp["kind"] == "mod" else 1.0
    ms = MOD_MAT_SCALE[cls] if bp["kind"] == "mod" else 1.0
    v = sum(RES[int(k)][2] * -(-n * ms // 1) for k, n in bp["mats"].items())
    v += sum(HUNT_VALUE[k] * n for k, n in bp.get("loot", {}).items())
    return v + bp["time"] * (f ** 0.5) * CRAFT_TIME_VALUE

def shop_ref(bp, cls="S"):
    if bp["kind"] == "mod":
        return MOD_REF[cls] * MOD_GRADE_REF[bp["mk"] - 1]
    return bp.get("ref", 0)

def validate_crafting():
    c = build_crafting()
    keys = {b["key"] for b in c["bps"]}
    assert len(keys) == len(c["bps"])
    for k in c["starter"]:
        assert k in keys, k
    for b in c["bps"]:
        for k in b["mats"]:
            assert RES[int(k)][0] not in MONEY, ("money ore in a crafting blueprint", b["key"])
        for cls in (MOD_REF if b["kind"] == "mod" else ["S"]):
            ref = shop_ref(b, cls)
            if ref:
                r = craft_cost(b, cls) / ref
                assert 0.6 <= r <= 0.9, ("crafting cost out of range", b["key"], cls, round(r, 3))
    return c

def build_craft():
    out = []
    for r in RECIPES:
        o = dict(key="r_" + r["key"], recipe=r["key"], grid=auto_grid(r["inp"]), out=r["out"])
        if "plan" in r:
            o["plan"] = r["plan"]
        out.append(o)
    for sp in SHAPED:
        grid = []
        for row in sp["rows"]:
            for ch in row:
                if ch == " ":
                    grid.append(None)
                else:
                    v = sp["legend"][ch]
                    name, n = (v, 1) if isinstance(v, str) else v
                    grid.append([RI[name], n])
        slot, name = sp["eq"]
        idx = [e["name"] for e in EQ[slot]].index(name)
        out.append(dict(key="g_%s_%d" % (slot, idx), grid=grid, eq=[slot, idx]))
    shaped = {tuple(sp["eq"]) for sp in SHAPED}
    for slot, items in EQ.items():
        for i, e in enumerate(items):
            if e.get("craft") and (slot, e["name"]) not in shaped:
                o = dict(key="g_%s_%d" % (slot, i), grid=auto_grid(e["mats"]), eq=[slot, i])
                if "plan" in e:
                    o["plan"] = e["plan"]
                out.append(o)
    return out

def res_tier(i, seen=()):
    name = RES[i][0]
    if name in ORE_TIER:
        return ORE_TIER[name]
    if RES[i][5] == "rock":
        return 0
    best = 1
    for r in RECIPES:
        if str(i) in r["out"] and r["key"] != "relic_study":
            for k in r["inp"]:
                if int(k) not in seen:
                    best = max(best, res_tier(int(k), seen + (i,)))
            return best
    return best

def validate():
    used = set()
    for r in RECIPES:
        used.update(int(k) for k in r["inp"])
    for slot in EQ.values():
        for e in slot:
            used.update(int(k) for k in e.get("mats", {}))
    for h in HULLS:
        used.update(int(k) for k in h.get("mats", {}))
    for u in UNITS:
        used.update(int(k) for k in u.get("mats", {}))
    for mg in MEGA:
        for s in mg["stages"]:
            used.update(int(k) for k in s["mats"])
    for sysd in SYSTEMS:
        for p in sysd["planets"]:
            for idx in p["resources"]:
                assert RES[idx][5] == "rock", ("non-rock resource in planet", p["name"], idx)
    # Every raw resource is sellable; manufactured goods must be consumed somewhere or sell high.
    unused = [RES[i][0] for i in range(len(RES)) if i not in used and RES[i][4] not in ("mineral",) and RES[i][3] < 4]
    plan_keys = {p["key"] for p in PLANS}
    zones = {"modules", "gear", "systems", "outfit", "outfit2", "fleet"}
    uniques = {u["key"] for u in UNIQUE_BLUEPRINTS}
    for p in PLANS:
        assert p["kind"] in ("schematic", "retrofit", "charter"), p["key"]
        if "unique" in p:
            assert p["unique"] in uniques and "price" not in p, p["key"]
        else:
            assert p["zone"] in zones and p["sold"] in SOLD_AT and p["price"] > 0, p["key"]
    def need(k, where):
        if k:
            assert k in plan_keys, ("unknown plan", k, where)
    def where(t, name):
        assert t in SOLD_AT, ("bad sold tag", t, name)
    for s, items in EQ.items():
        for e in items:
            assert "research" not in e, e["name"]
            need(e.get("plan"), e["name"])
            where(e.get("sold", ""), e["name"])
            assert not (e.get("plan") and not e.get("craft")), ("plans only gate crafted gear", e["name"])
    for u in UNITS:
        assert "research" not in u, u["key"]
        where(u.get("sold", ""), u["key"])
    for b in STRUCTURES: assert "research" not in b, b["key"]
    for r in RECIPES: need(r.get("plan"), r["key"])
    for mg in MEGA: need(mg.get("plan"), mg["key"])
    for k in used:
        assert RES[k][0] not in MONEY, ("money ore used in a recipe", RES[k][0])
    for r in RES:
        if r[5] == "rock" and r[0] not in MONEY:
            assert r[0] in ORE_TIER, ("crafting ore without a tier", r[0])
    for c in build_craft():
        assert sum(1 for x in c["grid"] if x) <= 9 and any(c["grid"]), c["key"]
    eq_total = sum(len(v) for v in EQ.values())
    assert eq_total >= 60, eq_total
    assert len(HULLS) >= 20
    assert len(RES) >= 40
    assert len(SYSTEMS) >= 5
    return unused, eq_total

# v0.26 economy (issues #91, #66): rewards now follow the ship you fly (see
# godot/src/careers/payscale.gd: 800 CR/min with the starter up to 14,000 with
# capital hulls), so mid and top equipment costs rise with them. Starter gear
# (under 1,000 CR base) keeps the objective-37 price so the first upgrade is
# still a few minutes away.
EQ_MID_SCALE = 2.0     # 1,000-4,999 CR base (was 1.5)
EQ_TOP_SCALE = 3.0     # 5,000 CR base and up (was unscaled)
# Parts are bought once and fit every ship you own, so a shop part costs 2.5
# times that again. Travel gear is left alone, and so is craft-only gear.
EQ_SHOP_SCALE = 2.5
EQ_SHOP_SCALE_SKIP = ("Jump drive", "Long-range jump drive", "Gravity stabiliser")

# ---------------------------------------------------------------- v0.29 SITES
# Planet landing sites, phase 1 (issue #110; owned by the surface code:
# godot/src/planets/sites.gd, surface_gen.gd, surface.gd). key, name, body
# (planet or moon key), planet (the planet whose space you land from), kind
# ("lz" | "outpost" | "camp" | "crash" | "ore"), seed (the generator's), pads,
# max_cls (biggest hull class that can land: S, M or L), law ("nofire" |
# "system" | "lawless"), biome ("temperate" | "lunar"), ore (resource index
# for hand mining), foe (who holds it, src/onfoot/ground.gd FOES), faction
# (who runs it) and desc.
SITES = [
    dict(key="greenfall", name="Greenfall", body="terra", planet="terra", kind="lz", seed=41017, pads=4, max_cls="L",
         law="nofire", biome="temperate", ore=0, foe="", faction="Kepler Mining Authority",
         desc="Terra's landing zone: four pads under the tower, shops round the plaza, contracts and a med bay. No-fire zone."),
    dict(key="redcut", name="Redcut Camp", body="terra", planet="terra", kind="camp", seed=52331, pads=1, max_cls="M",
         law="lawless", biome="temperate", ore=0, foe="rust", faction="Outcasts",
         desc="An outcast camp dug into the terraces east of Greenfall. Turrets, cover and a loot cache."),
    dict(key="hollow_fall", name="Hollow Fall crash site", body="terra", planet="terra", kind="crash", seed=60887, pads=1, max_cls="M",
         law="system", biome="temperate", ore=0, foe="bandit", faction="",
         desc="A freighter came down hard in the hills. Cut salvage from the wreck before the scavengers strip it."),
    dict(key="drywell", name="Drywell", body="selka", planet="terra", kind="outpost", seed=71219, pads=1, max_cls="M",
         law="system", biome="lunar", ore=3, foe="", faction="Halvorsen Heavy Industries",
         desc="A Halvorsen mining outpost on Selka: a fuel pump, an ore buyer and a terminal with local jobs."),
    dict(key="glassfield", name="Glassfield", body="selka", planet="terra", kind="ore", seed=83003, pads=0, max_cls="S",
         law="system", biome="lunar", ore=5, foe="bandit", faction="",
         desc="Crystal outcrops across a crater basin on Selka. Hand-mine them, but watch for claim jumpers."),
    # the main story, act 1 (content_story.py "dead_air")
    # (`story`: on top of the world's own wild sites, and no random contract uses it)
    dict(key="choir_fall", story=True, name="Choir Fall", body="glasswater", planet="glasswater", kind="crash", seed=94421, pads=1, max_cls="L",
         law="lawless", biome="temperate", ore=0, foe="bandit", faction="",
         desc="Something came down in Glasswater's jungle twenty years ago. On still nights the wreck hums."),
    # the side stories (content_side_stories.py)
    dict(key="jackdaw_landing", story=True, name="Jackdaw Landing", body="vulcan", planet="vulcan", kind="camp", seed=70231, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="ash", ptype="volcanic", ore=1, foe="bandit", faction="",
         desc="A pirate landing among Vulcan's lava flows. It is on nobody's chart."),
    dict(key="quittance", story=True, name="Quittance", body="tollgate", planet="tollgate", kind="camp", seed=81177, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="sand", ptype="metallic", ore=0, foe="bandit", faction="",
         desc="Brannick Shaw's camp in the badlands of Tollgate, built out of other people's farms."),
    dict(key="cold_shaft", story=True, name="Cold Shaft", body="whitewake", planet="whitewake", kind="camp", seed=66012, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="Halvorsen Heavy Industries",
         desc="A mine head on the ice of Whitewake. The crew left in a hurry."),
    dict(key="stormbreak", story=True, name="Stormbreak", body="whitewake", planet="whitewake", kind="crash", seed=66931, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="",
         desc="A hunting party's ship lies on its back in the snow pines. The beacon is still going."),
    dict(key="high_den", story=True, name="The High Den", body="whitewake", planet="whitewake", kind="cave", seed=67418, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="",
         desc="High snowfields under the glacier. Nothing else hunts here."),
    dict(key="stillwater", story=True, name="The Stillwater", body="whitewake", planet="whitewake", kind="camp", seed=66540, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="",
         desc="A frozen lake high on Whitewake, with an old den on its shore. Nobody in Pale Reach will say why they don't fish it."),
    dict(key="peg_nine", story=True, name="Peg Nine", body="mercato", planet="mercato", kind="camp", seed=52119, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="temperate", ore=0, foe="bandit", faction="",
         desc="Open grassland on Mercato. The old charts show a hill here."),
    dict(key="barrow_hill", story=True, name="Barrow Hill", body="mercato", planet="mercato", kind="camp", seed=52640, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="temperate", ore=0, foe="bandit", faction="Free Colonies Compact",
         desc="A settlers' village round a green hill on Mercato. The ground is warm, and the plaster keeps cracking."),
    # the main story, act 2 (content_act2.py "the_hunt")
    dict(key="singing_relay", story=True, name="The Singing Relay", body="pithead", planet="pithead", kind="camp", seed=70417, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="sand", ptype="desert", ore=0, foe="husk", faction="",
         desc="A mast in the deep sand of Pithead, bound in Vharr growth. It sings to nobody, all day, in forty stolen voices."),
    # the peaceful races' own stories (content_kin.py). house: what stands in the
    # middle of a camp; props: more, as surface_gen.gd _story_props() reads them
    dict(key="cold_frame", story=True, name="Cold Frame", body="cutpurse", planet="cutpurse", kind="camp", seed=61204, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="ash", ptype="volcanic", ore=1, foe="bandit", faction="",
         house="vx_lm_greenhouse", props=[["vx_dec_greenhouse", -9.5, -4.5, 1.2, 50, 40], ["vx_dec_greenhouse", 9.5, -4.5, 1.2, 50, 40],
                                          ["vx_fm_bed_green", -5.0, 5.5, 1.0, 100, 24], ["vx_fm_bed_green_v2", 6.5, 5.5, 1.0, 100, 24]],
         desc="Pirate greenhouses in the ash of Cutpurse. The heat is free, and so, as far as the pirates are concerned, are the growers."),
    dict(key="first_garden", story=True, name="The First Garden", body="maw", planet="maw", kind="crash", seed=77310, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="sand", ptype="metallic", ore=0, foe="husk", faction="",
         props=[["vx_fm_sick", -8.0, 7.5, 1.0, 100, 24], ["vx_fm_sick", 1.0, 9.0, 1.0, 100, 24], ["vx_fm_shoot", 9.0, 5.5, 1.0, 24, 14]],
         desc="A Thessil garden ship that never got off the ground, on the bare plain of the world the Vharr call Maw."),
    # where bosses live (godot/src/careers/haunts.gd, HOMES). home: its row there
    dict(key="old_stand", story=True, home="stilt", name="The Old Stand", body="terra", planet="terra", kind="camp", seed=41902, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="temperate", ore=0, foe="bandit", faction="",
         desc="The oldest wood on Terra. Three crews have come here to cut it, and three have walked out."),
    # canyon: ground of its own (godot/src/planets/canyon_gen.gd)
    dict(key="kettle", story=True, home="doukas", canyon="kettle", name="The Kettle", body="steadfast", planet="steadfast", kind="camp", seed=52811, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="metallic", ore=0, foe="bandit", faction="",
         desc="The deepest canyon on Steadfast. The miners call it the Kettle, for the mist that never stops coming off the river. The only road to the mine runs along its edge."),
    # lair: an outlaw's own ground (godot/src/planets/lair_gen.gd), his while he lives
    dict(key="twocoat", story=True, home="malo", lair="malo", name="Two-Coat Camp", body="ashfall", planet="ashfall", kind="camp", seed=60931, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="sand", ptype="desert", ore=0, foe="rust", faction="",
         desc="A camp across the only road between the Concord side of Ashfall and the Clan side. It flies both flags, and takes a toll for each."),
    dict(key="last_marker", story=True, home="vesna", lair="vesna", name="Last Marker", body="vigil", planet="vigil", kind="camp", seed=61277, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="",
         desc="The end of a road on Vigil that goes nowhere. Every marker on the way here says it is the road to town."),
    dict(key="motherwood", story=True, home="thorn", lair="thorn", name="The Motherwood", body="cradle", planet="cradle", kind="camp", seed=61913, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="temperate", ore=0, foe="husk", faction="",
         desc="Old woods on Cradle where the Swarm's hunters used to run. They stopped coming back out."),
    dict(key="barefoot_sands", story=True, home="worm", name="The Barefoot Sands", body="shale", planet="shale", kind="camp", seed=61127, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="sand", ptype="desert", ore=0, foe="bandit", faction="",
         desc="Dunes on the old herding road across Shale. The herds have started going the long way round."),
    dict(key="cold_road", story=True, home="kraken", name="The Cold Road", body="hoarfrost", planet="hoarfrost", kind="camp", seed=52081, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="snow", ptype="frozen", ore=0, foe="bandit", faction="",
         desc="The ice road over Hoarfrost's biggest lake. The lamps go half way."),
    dict(key="press_floor", story=True, home="stone", name="The Pressing Ground", body="redmarch", planet="redmarch", kind="camp", seed=77313, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="ash", ptype="volcanic", ore=0, foe="bandit", faction="",
         desc="A shelf of black slate on Redmarch where it never stops raining. Two drilling rigs stood here."),
    dict(key="quiet_glass", story=True, home="spotted", name="The Quiet Glass", body="lyceum", planet="lyceum", kind="camp", seed=88461, pads=1, max_cls="L",
         law="lawless", biome="lunar", ground="crystal", ptype="crystalline", ore=0, foe="bandit", faction="",
         desc="An observatory among the crystal drifts of Lyceum. Its dome has been shut for weeks."),
    dict(key="long_bend", story=True, home="hill", name="The Long Bend", body="waymark", planet="waymark", kind="camp", seed=33719, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="meadow", ptype="temperate", ore=0, foe="bandit", faction="",
         desc="Open plains on Waymark, and the road across them. On the map it's a straight one."),
    dict(key="last_survey", story=True, home="crab", name="The Last Survey", body="emberlode", planet="emberlode", kind="camp", seed=70463, pads=1, max_cls="L",
         law="lawless", biome="temperate", ground="ash", ptype="volcanic", ore=0, foe="bandit", faction="",
         desc="A lava lake on Emberlode. It has been surveyed nine times, and no two of the maps agree."),
    dict(key="tally_meadow", story=True, home="stag", name="The Tally Meadow", body="lattice", planet="lattice", kind="camp", seed=18257, pads=1, max_cls="L",
         law="lawless", biome="lunar", ground="glass", ptype="anomalous", ore=0, foe="bandit", faction="",
         desc="The glowing wilds of Lattice, where the rangers count the herds. There is nothing left to count."),
]

def main():
    # Early-game pacing (objective 37): tier-1 equipment is a 3-5 minute goal.
    for _slot, _items in EQ.items():
        for _e in _items:
            if 0 < _e["cost"] < 1000:
                _e["cost"] = int(round(_e["cost"] * 2.4 / 50.0) * 50)
            elif 1000 <= _e["cost"] < 5000:
                _e["cost"] = int(round(_e["cost"] * EQ_MID_SCALE / 50.0) * 50)
            elif _e["cost"] >= 5000:
                _e["cost"] = int(round(_e["cost"] * EQ_TOP_SCALE / 250.0) * 250)
            if not _e.get("craft") and _e["name"] not in EQ_SHOP_SCALE_SKIP:
                _e["cost"] = int(round(_e["cost"] * EQ_SHOP_SCALE / 50.0) * 50)
    unused, eq_total = validate()
    crafting = validate_crafting()
    validate_codex()
    validate_atlas(SYSTEMS)
    validate_law(IDENTITY_AUTHORITIES)
    validate_people(ORGS, CONTACTS, ["crossroads", "outlaw_port", "free_port", "anvil", "vharr_gate", "farwatch"])
    validate_stories(PEOPLE, ORGS, CONTACTS, COMMODITIES, {s["key"] for s in SITES})
    validate_market(IDENTITY, ECONOMIES, IDENTITY_GOODS)
    out = dict(
        RES=[dict(name=r[0], color=r[1], value=r[2], rarity=r[3], cat=r[4], source=r[5],
                  use="money" if r[0] in MONEY else "craft", tier=res_tier(i)) for i, r in enumerate(RES)],
        CRAFT=build_craft(), TIER_NAMES=TIER_NAMES, CRAFTING=crafting,
        RARITY=R, RECIPES=RECIPES, UP=UP, UP_PRICE=UP_PRICE, UP_MATS=UP_MATS, UP_MAT_SCALE=UP_MAT_SCALE, EQUIPMENT=EQ, HULLS=HULLS, UNITS=UNITS,
        STRUCTURES=STRUCTURES, PLANS=PLANS, UNIQUE=UNIQUE_BLUEPRINTS, MEGA=MEGA,
        REFUND=dict(rp=RP_CREDITS, bp=BP_CREDITS, tech=OLD_TECH_RP),
        SYSTEMS=SYSTEMS, ENV=ENV, ACHIEVEMENTS=ACHIEVEMENTS, MASTERY=MASTERY,
        CODEX=CODEX, CODEX_CATS=CODEX_CATS,
    )
    out["SITES"] = SITES        # v0.29 planet landing sites (surface)
    out["MOONS"] = MOONS  # v0.29 planet landings: moons (LAND)
    out["ATLAS"] = ATLAS  # galaxy redesign 1.1: the fixed 25-system map (content_atlas.py)
    out["AUTHORITIES"] = law_table()  # galaxy redesign 6.1: laws per authority (content_law.py)
    out["SEC_POSTS"] = {k: dict(v) for k, v in SEC_POSTS.items()}  # 6.2: police posts per system
    out["CONTACTS"] = {k: dict(v, goods=list(v["goods"])) for k, v in CONTACTS.items()}  # 6.5: smuggler contacts
    out["TRUST_MAX"] = TRUST_MAX
    out["ORGS"] = {k: dict(v) for k, v in ORGS.items()}  # 6.6: organisations below faction level
    out["PEOPLE"] = {k: dict(v) for k, v in PEOPLE.items()}  # 10.3: named characters (content_people.py)
    out["STORIES"] = STORIES  # 9.5b: story chains told by the named characters (content_story.py)
    out["SUCCESSORS"] = {k: list(v) for k, v in SUCCESSORS.items()}
    out["COMMODITIES"] = [dict(v, key=k) for k, v in COMMODITIES.items()]  # 8.1: trade goods (content_market.py)
    out["ECONOMY_TRADE"] = {k: dict(sells=list(v["sells"]), buys=list(v["buys"])) for k, v in ECONOMY_TRADE.items()}
    out["MAKES"] = {k: list(v) for k, v in MAKES.items()}  # 8.2: what made goods are made from
    out["LOCAL_WORKS"] = list(LOCAL_WORKS)
    out["MATERIAL_GOODS"] = material_goods(out["RES"])  # one economy: the commodity each crafting material trades as
    path = os.path.join(os.path.dirname(__file__), "..", "godot", "content.json")
    with open(path, "w") as f:
        json.dump(out, f, indent=1)
    print(f"wrote {path}: {len(RES)} resources, {eq_total} equipment, {len(HULLS)} hulls, {len(UNITS)} units, "
          f"{len(STRUCTURES)} structures, {len(PLANS)} plans, {sum(len(s['planets']) for s in SYSTEMS)} planets")
    if unused:
        print("resources only sold, never consumed:", ", ".join(unused))

if __name__ == "__main__":
    main()
