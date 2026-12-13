#!/usr/bin/env python3
"""Source of truth for Beltbreaker's data tables.

Run `python3 tools/content.py` to regenerate godot/content.json. The script
validates cross-references (recipes, costs, research, units) and fails if a
resource has no use. Indices of the first entries of RES, HULLS, UNITS,
STRUCTURES and the legacy equipment entries must never change: old saves
store them as integers.
"""
import json, os, sys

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
 dict(key="ti_alloy", building="refinery", time=4.5, inp=mats({"Titanium":3,"Aluminium":1}), out=mats({"Titanium alloy":1}), research="refining"),
 dict(key="coolant", building="refinery", time=3.0, inp=mats({"Ice":2,"Nitrogen ice":2}), out=mats({"Coolant":1}), research="refining"),
 dict(key="steel", building="factory", time=6.0, inp=mats({"Refined iron":2,"Nickel":2}), out=mats({"Steel":1}), research="steel"),
 dict(key="machinery", building="factory", time=9.0, inp=mats({"Steel":2,"Copper wire":2}), out=mats({"Machinery":1}), research="steel"),
 dict(key="electronics", building="factory", time=8.0, inp=mats({"Silicon wafer":2,"Copper wire":1,"Lithium":1}), out=mats({"Electronics":1}), research="electronics"),
 dict(key="fuel", building="factory", time=6.0, inp=mats({"Hydrogen":3,"Lithium":1,"Methane ice":2}), out=mats({"Fuel cells":1}), research="electronics"),
 dict(key="plating", building="factory", time=8.0, inp=mats({"Steel":2,"Titanium alloy":1,"Tungsten":2}), out=mats({"Hull plating":1}), research="steel"),
 dict(key="drone_parts", building="factory", time=10.0, inp=mats({"Electronics":1,"Machinery":1,"Cobalt":2}), out=mats({"Drone parts":1}), research="advanced_mfg"),
 dict(key="supercon", building="factory", time=12.0, inp=mats({"Crystal":2,"Electronics":1,"Iridium":1}), out=mats({"Superconductor":1}), research="advanced_mfg"),
 dict(key="adv_comp", building="factory", time=14.0, inp=mats({"Machinery":1,"Electronics":2,"Titanium alloy":2,"Crystal":1}), out=mats({"Advanced components":1}), research="advanced_mfg"),
 dict(key="quantum", building="factory", time=20.0, inp=mats({"Superconductor":2,"Advanced components":1,"Void matter":3}), out=mats({"Quantum core":1}), research="quantum_fab"),
 dict(key="exotic_alloy", building="factory", time=16.0, inp=mats({"Void matter":2,"Neutronium":1,"Titanium alloy":2}), out=mats({"Exotic alloy":1}), research="quantum_fab"),
 dict(key="relic_study", building="factory", time=30.0, inp=mats({"Ancient relic":1,"Electronics":2}), out=mats({"Quantum core":2}), research="xeno"),
]

# Upgrade tracks (legacy, kept and rebalanced).
UP = [
 dict(key="laser", name="Beam focusing", desc="+30% mining damage per level for every ship weapon.", base=60, grow=1.7, max=15),
 dict(key="engine", name="Thruster tuning", desc="+9% thrust and top speed per level.", base=80, grow=1.6, max=10),
 dict(key="cargo", name="Cargo compression", desc="+18 cargo capacity per level.", base=55, grow=1.6, max=12),
 dict(key="tractor", name="Tractor emitters", desc="+24 tractor reach and +15% pull throughput.", base=100, grow=1.65, max=10),
 dict(key="range", name="Beam optics", desc="+24 weapon range per level.", base=100, grow=1.65, max=10),
 dict(key="refine", name="Sales network", desc="+8% sale revenue per level, fleet-wide.", base=240, grow=1.85, max=12),
 dict(key="droneTech", name="Drone engineering", desc="+35% autonomous mining damage per level.", base=300, grow=1.6, max=15),
 dict(key="fleetPower", name="Fleet power routing", desc="-7% vehicle power draw per level.", base=500, grow=1.7, max=8),
 dict(key="fuel", name="Fuel tanks", desc="+40% fuel capacity per level. Refuel free at the station.", base=70, grow=1.6, max=10),
]

# Equipment. Slots: weapon engine cargo reactor scanner tractor bay cooling aux.
# Legacy index order inside weapon/engine/cargo/reactor/bay is preserved.
EQ = {
 "weapon": [
  dict(name="Mining laser", kind="beam", dmg=1.0, range=150, energy=3, heat=3, cost=0, mass=2, desc="Continuous beam. Efficient and reliable."),
  dict(name="Plasma cutter", kind="plasma", dmg=2.3, range=95, energy=8, heat=13, cost=420, mass=4, desc="Short range, very high output, +40% versus large rocks. Runs hot."),
  dict(name="Seismic charges", kind="charge", dmg=6.0, range=210, energy=14, heat=6, cost=950, mass=5, desc="Fires sticky charges that detonate after 1s, damaging every rock nearby. Best on clusters and fragments."),
  dict(name="Void lance", kind="lance", dmg=4.6, range=245, energy=16, heat=12, cost=4500, mass=6, research="void", mats=m(Void_matter=6), desc="Exotic beam that ignores rock hardness."),
  dict(name="Pulse laser", kind="pulse", dmg=1.45, range=175, energy=3.5, heat=4, cost=300, mass=2, desc="Rapid pulses. Each pulse may crack a weak point for double damage."),
  dict(name="Piercing beam", kind="pierce", dmg=1.0, range=300, energy=7, heat=6, cost=1400, mass=4, research="optics", mats=m(Refined_iron=8), desc="Long beam that cuts through every rock on its line."),
  dict(name="Chain laser", kind="chain", dmg=1.15, range=160, energy=9, heat=8, cost=2200, mass=4, research="chain", mats=m(Copper_wire=10), desc="Arcs to four nearby rocks at falling strength. Shreds fragments."),
  dict(name="Industrial cutter", kind="wide", dmg=0.85, range=135, energy=15, heat=11, cost=3600, mass=8, research="wide", mats=m(Steel=6), desc="Wide cutting arc that hits every rock in front of the ship."),
  dict(name="Heavy mining laser", kind="beam", dmg=2.2, range=185, energy=7, heat=6, cost=2600, mass=5, research="heavy_laser", mats=m(Steel=4, Crystal=2), desc="Upgraded continuous beam with crystal focusing optics."),
  dict(name="Thermal lance", kind="beam", dmg=4.0, range=210, energy=12, heat=11, cost=9000, mass=6, research="thermal_lance", mats=m(Superconductor=2, Iridium=3), craft=1, desc="Iridium-focused industrial beam."),
  dict(name="Graviton disruptor", kind="graviton", dmg=3.2, range=230, energy=13, heat=5, cost=15000, mass=7, research="graviton", mats=m(Quantum_core=1, Neutronium=4), craft=1, desc="Unique: shakes rocks apart from within. Ignores hardness and pulls loose ore inward."),
 ],
 "engine": [
  dict(name="Ion drive", thrust=1.0, speed=1.0, turn=1.0, energy=1, mass=2, cost=0, desc="Starter drive."),
  dict(name="Pulse thrusters", thrust=1.3, speed=1.3, turn=1.1, energy=2, mass=3, cost=300, desc="Stronger acceleration."),
  dict(name="Warp impulse", thrust=1.6, speed=1.75, turn=1.0, energy=4, mass=4, cost=1800, desc="High top speed, hungry for power."),
  dict(name="Vector thrusters", thrust=1.35, speed=1.2, turn=1.8, energy=2, mass=3, cost=900, research="vector", desc="Gimballed nozzles: superb turning and braking."),
  dict(name="Heavy fusion drive", thrust=2.4, speed=1.45, turn=0.9, energy=5, mass=9, cost=6000, research="heavy_drive", mats=m(Machinery=2, Fuel_cells=4), desc="Built for capital hulls: huge thrust, heavy."),
  dict(name="Cryo-hardened drive", thrust=1.4, speed=1.35, turn=1.1, energy=2, mass=4, cost=2400, research="cryo", mats=m(Coolant=6), desc="Ignores frozen-planet acceleration loss."),
  dict(name="Dark matter drive", thrust=2.6, speed=2.2, turn=1.4, energy=6, mass=4, cost=22000, research="dark_drive", mats=m(Dark_matter=2, Exotic_alloy=1), craft=1, desc="Exotic propulsion with almost no inertia penalty."),
 ],
 "cargo": [
  dict(name="Standard hold", cap=0, mass=0, energy=0, cost=0, desc="Basic hold."),
  dict(name="Compression bay", cap=40, mass=2, energy=1, cost=380, desc="+40 capacity."),
  dict(name="Quantum hold", cap=140, mass=2, energy=3, cost=2400, desc="+140 capacity with little mass."),
  dict(name="Bulk container racks", cap=220, mass=10, energy=0, cost=1600, mats=m(Steel=4), desc="+220 capacity, very heavy."),
  dict(name="Ore compactor", cap=90, mass=3, energy=2, cost=1100, desc="+90 capacity; cargo weighs half as much."),
  dict(name="Shielded hold", cap=60, mass=3, energy=1, cost=1900, research="prospecting", desc="+60 capacity; rare and better minerals sell for +10%."),
  dict(name="Dimensional hold", cap=520, mass=1, energy=6, cost=30000, research="zero_point", mats=m(Quantum_core=1), craft=1, desc="+520 capacity folded into subspace."),
 ],
 "reactor": [
  dict(name="Fission core", output=9, capacitor=60, heat=0, mass=3, cost=0, desc="Starter reactor."),
  dict(name="Fusion core", output=15, capacitor=90, heat=0, mass=4, cost=650, desc="Reliable output for mid-sized ships."),
  dict(name="Antimatter core", output=26, capacitor=140, heat=1, mass=4, cost=3000, desc="High output."),
  dict(name="Thorium breeder", output=34, capacitor=100, heat=5, mass=8, cost=5200, research="breeder", mats=m(Thorium=10, Uranium=4, Steel=4), desc="Huge output but adds heat."),
  dict(name="Supercapacitor stack", output=12, capacitor=420, heat=0, mass=5, cost=2600, research="capacitors", mats=m(Copper_wire=12), desc="Low output, enormous reserve for burst weapons."),
  dict(name="Helium-3 fusion core", output=48, capacitor=200, heat=1, mass=6, cost=12000, research="he3", mats=m(Helium_3=8, Superconductor=1), craft=1, desc="Clean, enormous output."),
  dict(name="Zero-point core", output=80, capacitor=320, heat=0, mass=3, cost=40000, research="zero_point", mats=m(Quantum_core=2, Chronite=1), craft=1, desc="Exotic energy tap."),
 ],
 "scanner": [
  dict(name="Basic sensor", range=320, rare=0.0, energy=0, mass=1, cost=0, desc="Short-range telemetry."),
  dict(name="Mineral scanner", range=420, rare=0.0, labels=1, energy=1, mass=1, cost=550, desc="Labels rocks with their composition."),
  dict(name="Deep-core scanner", range=520, rare=0.15, labels=2, energy=2, mass=2, cost=2000, research="prospecting", desc="Shows ore quantities and rare cores; +15% rare finds."),
  dict(name="Faraday scanner", range=480, rare=0.05, labels=1, shield=1, energy=1, mass=2, cost=1800, research="faraday", desc="Immune to magnetic interference."),
  dict(name="Prospector array", range=700, rare=0.35, labels=2, energy=3, mass=3, cost=6500, research="prospecting", mats=m(Electronics=2, Crystal=3, Iridium=2), desc="Wide sweep, +35% rare finds."),
  dict(name="Quantum surveyor", range=1100, rare=0.5, labels=2, shield=1, reveal=1, energy=4, mass=2, cost=24000, research="quantum_fab", mats=m(Quantum_core=1, Neutronium=3), craft=1, desc="Reveals all rare cores on the minimap."),
 ],
 "tractor": [
  dict(name="Tractor beam", reach=55, rate=14, streams=3, energy=1, mass=1, cost=0, desc="Basic ore retrieval."),
  dict(name="Magnetic field", reach=150, rate=18, streams=4, energy=2, mass=2, cost=250, desc="Much wider reach."),
  dict(name="Graviton tractor", reach=210, rate=34, streams=6, energy=3, mass=3, cost=1500, research="graviton_basics", desc="Fast, wide retrieval."),
  dict(name="Vortex collector", reach=110, rate=70, streams=10, energy=4, mass=4, cost=2800, research="logistics1", desc="Short reach, enormous throughput."),
  dict(name="Long-reach tether", reach=360, rate=16, streams=3, energy=2, mass=2, cost=1900, research="graviton_basics", desc="Pulls ore from very far away."),
  dict(name="Swarm tractor", reach=240, rate=55, streams=14, energy=4, mass=3, cost=7500, research="swarm", mats=m(Drone_parts=1), desc="Many parallel micro-beams."),
  dict(name="Singularity funnel", reach=420, rate=140, streams=20, energy=7, mass=3, cost=36000, research="singularity", mats=m(Dark_matter=2, Quantum_core=1), craft=1, desc="Exotic: drags whole ore fields in."),
 ],
 "bay": [
  dict(name="Empty bay", drones=[], energy=0, mass=0, cost=0, desc="No companions."),
  dict(name="Mining companion", drones=[0], energy=2, mass=2, cost=500, desc="One mining drone escorts you."),
  dict(name="Collector companion", drones=[1], energy=2, mass=2, cost=700, desc="One collector escorts you."),
  dict(name="Dual drone bay", drones=[0,1], energy=4, mass=4, cost=1800, desc="A miner and a collector."),
  dict(name="Robot cradle", drones=[2,0], energy=4, mass=5, cost=3200, research="deep_drill", desc="Carries a mining robot and a drone."),
  dict(name="Hauler dock", drones=[3,0], energy=4, mass=6, cost=4200, research="logistics1", desc="A companion shuttle you can unload into, plus a drone."),
  dict(name="Swarm hangar", drones=[0,0,0,1,1], energy=7, mass=7, cost=9000, research="swarm", mats=m(Drone_parts=2), desc="Five companions."),
 ],
 "cooling": [
  dict(name="Passive radiators", cool=6, buffer=100, energy=0, mass=1, cost=0, desc="Basic heat dissipation."),
  dict(name="Heat sinks", cool=8, buffer=170, energy=0, mass=3, cost=450, desc="Large thermal buffer for bursts."),
  dict(name="Active coolant loop", cool=15, buffer=110, energy=2, mass=2, cost=1200, desc="Pumped coolant for sustained mining."),
  dict(name="Cryogenic chiller", cool=30, buffer=120, energy=6, mass=5, cost=4800, research="cryo", mats=m(Coolant=10), desc="Industrial cooling for continuous plasma work."),
  dict(name="Thermal recycler", cool=12, buffer=130, recycle=0.5, energy=0, mass=3, cost=3400, research="thermal_reg", desc="Turns half of removed heat back into energy."),
  dict(name="Phase-change sink", cool=40, buffer=300, energy=3, mass=2, cost=26000, research="singularity", mats=m(Exotic_alloy=1, Coolant=20), craft=1, desc="Exotic heat sink."),
 ],
 "aux": [
  dict(name="None", energy=0, mass=0, cost=0, desc="Empty auxiliary mount."),
  dict(name="Afterburner", boost=1.8, energy=0, mass=2, cost=600, desc="Hold Shift to boost, draining 25 energy/s."),
  dict(name="Thermal jacket", frost=1, energy=1, mass=1, cost=900, desc="Cancels frozen-planet acceleration loss; +15% cooling in heat."),
  dict(name="Drone uplink", drone_boost=0.3, energy=2, mass=1, cost=1600, research="swarm_coord", desc="+30% damage for every unit on this planet."),
  dict(name="Market uplink", sale=0.05, energy=1, mass=1, cost=2200, research="trade", desc="+5% on your own deliveries."),
  dict(name="Cargo transfer pump", pump=1, energy=1, mass=2, cost=1300, research="logistics1", desc="Transfer cargo to haulers from 160 units away at triple speed."),
  dict(name="Survey beacon", rare_bonus=0.2, energy=1, mass=1, cost=2600, research="prospecting", desc="+20% rare finds; shows formations on the minimap."),
  dict(name="Overclock module", overclock=0.3, energy=2, mass=1, cost=3800, research="overclock", desc="+30% weapon damage, +50% weapon heat."),
 ],
}

# Hulls. tier 1..5. The first six entries are legacy.
HULLS = [
 dict(key="prospector", name="Prospector", tier=1, role="Starter all-rounder", price=0, hp=1.0, cap=0, spd=1.0, mass=10, thrust=1.0, turn=4.0, mounts=1, drones=0, cool=1.0, energy=1.0, color="#77e1cf", desc="Light starter vessel"),
 dict(key="mule", name="Mule", tier=1, role="Cargo hauler", price=450, hp=1.15, cap=30, spd=0.95, mass=14, thrust=1.15, turn=3.2, mounts=1, drones=0, cool=1.0, energy=1.0, color="#e1b56a", desc="Heavy cargo conversion"),
 dict(key="cutter", name="Cutter", tier=2, role="Manual extraction", price=1300, hp=1.9, cap=10, spd=1.05, mass=13, thrust=1.35, turn=4.2, mounts=2, drones=0, cool=1.15, energy=1.1, color="#f58e70", desc="Dedicated mining vessel with twin mandible emitters"),
 dict(key="nomad", name="Nomad", tier=2, role="Long-range industrial", price=3800, hp=2.7, cap=65, spd=1.15, mass=20, thrust=1.7, turn=3.4, mounts=2, drones=1, cool=1.1, energy=1.25, color="#a5a4ff", desc="Deep-space industrial ship"),
 dict(key="dreadminer", name="Dreadminer", tier=4, role="Capital extraction", price=14500, hp=4.5, cap=150, spd=1.0, mass=48, thrust=2.6, turn=1.8, mounts=3, drones=2, cool=1.4, energy=1.6, color="#f6d779", desc="Capital-class extraction platform"),
 dict(key="wraith", name="Wraith", tier=5, role="Exotic agile miner", price=6500, hp=5.5, cap=90, spd=1.4, mass=18, thrust=2.6, turn=5.0, mounts=2, drones=1, cool=1.3, energy=1.6, color="#e49eff", desc="Rare alien blueprint hull", research="void"),
 dict(key="sparrow", name="Sparrow", tier=1, role="Fast scout", price=320, hp=0.9, cap=-5, spd=1.35, mass=7, thrust=1.1, turn=5.5, mounts=1, drones=0, cool=1.0, energy=0.9, color="#8fe8ff", desc="Featherweight scout, the most agile civilian frame"),
 dict(key="pilgrim", name="Pilgrim", tier=1, role="Drone tender", price=700, hp=1.05, cap=15, spd=1.0, mass=12, thrust=1.1, turn=3.8, mounts=1, drones=1, cool=1.0, energy=1.15, color="#c8f08a", desc="Civilian tender with a spare drone cradle"),
 dict(key="packhorse", name="Packhorse", tier=2, role="Bulk hauling", price=2200, hp=1.3, cap=110, spd=0.95, mass=26, thrust=1.6, turn=2.6, mounts=1, drones=0, cool=1.0, energy=1.1, color="#f0c36b", desc="Commercial freighter frame with external container racks", research="hulls2"),
 dict(key="kestrel", name="Kestrel", tier=2, role="Pulse specialist", price=2600, hp=2.1, cap=20, spd=1.25, mass=12, thrust=1.6, turn=5.2, mounts=2, drones=0, cool=1.25, energy=1.3, color="#7cf2c0", desc="Agile commercial miner; pulse weapons fire 20% faster", special="pulse", research="hulls2"),
 dict(key="forge", name="Forge", tier=3, role="Heat specialist", price=7800, hp=3.2, cap=60, spd=1.0, mass=30, thrust=2.0, turn=2.8, mounts=2, drones=1, cool=2.0, energy=1.4, color="#ff9a5c", desc="Radiator-wrapped cutter built for plasma and volcanic work", research="hulls3"),
 dict(key="tender", name="Tender", tier=3, role="Fleet command", price=8400, hp=2.2, cap=70, spd=1.05, mass=28, thrust=1.9, turn=2.9, mounts=1, drones=3, cool=1.2, energy=1.5, color="#9fd0ff", desc="Command ship: +20% damage for units on the same planet", special="command", research="hulls3"),
 dict(key="lodestar", name="Lodestar", tier=3, role="Collection", price=7200, hp=2.0, cap=160, spd=1.1, mass=27, thrust=1.9, turn=3.0, mounts=1, drones=1, cool=1.1, energy=1.4, color="#b4ffa8", desc="Giant tractor ring: +60% tractor reach and throughput", special="tractor", research="hulls3"),
 dict(key="seeker", name="Seeker", tier=3, role="Rare mineral hunter", price=9100, hp=2.6, cap=55, spd=1.3, mass=16, thrust=1.9, turn=4.6, mounts=1, drones=0, cool=1.2, energy=1.4, color="#ffd6f5", desc="Long-range sensor frame: +40% rare finds", special="rare", research="hulls3"),
 dict(key="leviathan", name="Leviathan", tier=4, role="Capital hauler", price=26000, hp=3.2, cap=600, spd=0.85, mass=80, thrust=3.2, turn=1.2, mounts=2, drones=2, cool=1.3, energy=1.8, color="#e8c890", desc="Capital bulk carrier; haulers dock with it in the field", special="hub", research="hulls4", mats=m(Hull_plating=10)),
 dict(key="bastion", name="Bastion", tier=4, role="Mining platform", price=32000, hp=6.5, cap=200, spd=0.8, mass=70, thrust=2.8, turn=1.3, mounts=4, drones=2, cool=1.8, energy=2.0, color="#ff8c7a", desc="Four weapon mounts on a fortress keel", research="hulls4", mats=m(Hull_plating=12, Machinery=4)),
 dict(key="monarch", name="Monarch", tier=4, role="Carrier command", price=38000, hp=4.0, cap=260, spd=0.9, mass=74, thrust=3.2, turn=1.3, mounts=2, drones=6, cool=1.5, energy=2.2, color="#ffe28f", desc="Flagship hangar for six companions", special="command", research="hulls4", mats=m(Hull_plating=10, Drone_parts=2)),
 dict(key="eclipse", name="Eclipse", tier=5, role="Phase explorer", price=60000, hp=7.0, cap=180, spd=1.8, mass=22, thrust=4.6, turn=5.2, mounts=2, drones=1, cool=1.8, energy=2.6, color="#b38cff", desc="Phase-lattice hull: no inertia penalty from cargo", special="phase", research="phase_hull", mats=m(Exotic_alloy=2)),
 dict(key="paragon", name="Paragon", tier=5, role="Flagship all-rounder", price=95000, hp=9.0, cap=400, spd=1.35, mass=50, thrust=5.8, turn=2.6, mounts=3, drones=4, cool=2.2, energy=3.0, color="#9ff7ff", desc="The corporation's finest: no weaknesses", research="exotic_frames", mats=m(Exotic_alloy=3, Quantum_core=2)),
 dict(key="worldbreaker", name="Worldbreaker", tier=5, role="Formation breaker", price=140000, hp=14.0, cap=500, spd=0.75, mass=140, thrust=5.0, turn=0.9, mounts=5, drones=4, cool=2.6, energy=3.4, color="#ff6f9f", desc="Colossal frame: x2 damage against formations", special="formation", research="worldbreaker", mats=m(Exotic_alloy=4, Hull_plating=30, Neutronium=10)),
]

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
 dict(key="excavator", name="Planetary excavator", role="capital", desc="Wide-area extraction arm with immense storage.", price=18000, grow=1.75, power=6, spd=85, dmg=1200, cap=700, color="#eaa3ff", research="industrial", needs="shipyard", pref="large"),
 dict(key="deeprobot", name="Deep-core driller", role="robot", desc="Drills deep: works through hard rocks and formation cores.", price=900, grow=1.5, power=1, spd=120, dmg=70, cap=0, color="#ffcf6a", robot="deep", research="deep_drill", needs="dronefab"),
 dict(key="titan", name="Titan processor", role="robot", desc="Clamps onto large rocks only and processes them in bulk.", price=2600, grow=1.55, power=2, spd=95, dmg=210, cap=0, color="#ff8a6a", robot="heavy", research="titan", needs="dronefab"),
 dict(key="platform", name="Extraction platform", role="platform", desc="Colossal stationary installation: anchors in the densest field and mines everything around it.", price=42000, grow=1.8, power=10, spd=40, dmg=900, cap=900, color="#b8f0ff", research="platforms", needs="shipyard", mats=m(Machinery=8, Hull_plating=8)),
 dict(key="hauler", name="Bulk hauler", role="transport", desc="Pure logistics: shuttles stock between field transports and drop-offs.", price=1600, grow=1.5, power=1.2, spd=170, dmg=0, cap=360, color="#d8e6a0", research="logistics1", needs="dronefab", hauler=1),
 dict(key="tanker", name="Refuelling drone", role="tanker", desc="Escorts your ship and tops up its fuel. Carries 120 fuel, then must fly home to refill.", price=1800, grow=1.6, power=0.4, spd=260, dmg=0, cap=0, color="#9be37a", research="refuel", tank=120),
]

STRUCTURES = [
 dict(key="depot", name="Storage depot", cost=650, power=1, storage=600, dropoff=1, field=1, color="#6cd8c3", desc="Field drop-off in the belt. +600 storage."),
 dict(key="refinery", name="Refinery", cost=1800, power=3, dropoff=1, field=1, color="#f0bf6f", desc="Field drop-off that runs refining recipes; +6% local sale value."),
 dict(key="factory", name="Manufacturing plant", cost=3200, power=5, color="#be9ef8", desc="Runs manufacturing recipes. Each plant cuts vehicle prices 10% (max 40%)."),
 dict(key="dronefab", name="Drone factory", cost=2400, power=4, color="#8ff0c8", desc="Required for advanced vehicles. Cuts vehicle prices 10% (max 40% with plants)."),
 dict(key="power", name="Power station", cost=1500, power=-20, color="#ffe46b", desc="Supplies 20 power to this planet's installations."),
 dict(key="lab", name="Research laboratory", cost=2000, power=3, rp=1.2, color="#a6c8ff", desc="Generates 1.2 research points per second."),
 dict(key="shipyard", name="Shipyard", cost=6000, power=6, color="#ffb08a", desc="Builds tier 3+ hulls and capital vehicles; -10% hull prices.", research="hulls3"),
 dict(key="terminal", name="Logistics terminal", cost=2800, power=2, storage=300, dropoff=1, field=1, color="#c8f08a", desc="Field drop-off with fast docking; transports here unload instantly.", research="logistics1"),
 dict(key="tradeport", name="Orbital trade port", cost=5200, power=2, color="#ffd08a", desc="+8% sale prices on this planet; doubles contract offers.", research="trade"),
]

# Technology tree. cost in research points (rp) and blueprints (bp).
TECH = [
 # mining
 dict(key="optics", branch="Mining", name="Beam optics", rp=40, req=[], desc="Unlocks the Piercing beam."),
 dict(key="chain", branch="Mining", name="Arc modulation", rp=120, req=["optics"], desc="Unlocks the Chain laser."),
 dict(key="heavy_laser", branch="Mining", name="Ruby focusing", rp=160, req=["optics"], desc="Unlocks the Heavy mining laser."),
 dict(key="wide", branch="Mining", name="Industrial cutting", rp=320, req=["heavy_laser"], desc="Unlocks the Industrial cutter."),
 dict(key="fracture", branch="Mining", name="Fracture mechanics", rp=260, req=["optics"], desc="Damaged rocks shed 50% more ore while being cut."),
 dict(key="thermal_lance", branch="Mining", name="Thermal lance", rp=1200, req=["wide","electronics"], desc="Unlocks the Thermal lance."),
 dict(key="overclock", branch="Mining", name="Overclocking", rp=500, req=["heavy_laser"], desc="Unlocks the Overclock module."),
 # spacecraft engineering
 dict(key="vector", branch="Engineering", name="Vector control", rp=60, req=[], desc="Unlocks Vector thrusters."),
 dict(key="hulls2", branch="Engineering", name="Commercial frames", rp=90, req=[], desc="Unlocks Packhorse and Kestrel hulls."),
 dict(key="hulls3", branch="Engineering", name="Specialist frames", rp=420, req=["hulls2"], desc="Unlocks the Shipyard and tier 3 hulls."),
 dict(key="hulls4", branch="Engineering", name="Capital keels", rp=1600, req=["hulls3","steel"], desc="Unlocks tier 4 capital hulls."),
 dict(key="heavy_drive", branch="Engineering", name="Heavy fusion drives", rp=900, req=["hulls3"], desc="Unlocks the Heavy fusion drive."),
 dict(key="cryo", branch="Engineering", name="Cryogenics", rp=300, req=["refining"], desc="Unlocks the Cryo-hardened drive and Cryogenic chiller."),
 # robotics
 dict(key="swarm_coord", branch="Robotics", name="Swarm coordination", rp=80, req=[], desc="Units share targets: +15% fleet damage; unlocks Drone uplink."),
 dict(key="deep_drill", branch="Robotics", name="Deep drilling", rp=220, req=["swarm_coord"], desc="Unlocks the Deep-core driller and Robot cradle."),
 dict(key="titan", branch="Robotics", name="Titan processors", rp=700, req=["deep_drill"], desc="Unlocks the Titan processor."),
 dict(key="carrier", branch="Robotics", name="Advanced carrier doctrine", rp=600, bp=2, req=["swarm_coord"], desc="Carriers launch four drones instead of two."),
 dict(key="industrial", branch="Robotics", name="Excavator technology", rp=1400, bp=3, req=["titan"], desc="Unlocks the Planetary excavator."),
 dict(key="swarm", branch="Robotics", name="Swarm engineering", rp=1500, req=["carrier","advanced_mfg"], desc="Unlocks the Swarm hangar and Swarm tractor."),
 dict(key="platforms", branch="Robotics", name="Extraction platforms", rp=4000, bp=4, req=["industrial","hulls4"], desc="Unlocks orbital extraction platforms."),
 # logistics
 dict(key="logistics1", branch="Logistics", name="Transfer protocols", rp=140, req=[], desc="Logistics terminals, bulk haulers, Vortex collector, Hauler dock and Cargo transfer pump."),
 dict(key="graviton_basics", branch="Logistics", name="Graviton basics", rp=200, req=["logistics1"], desc="Unlocks the Graviton tractor and Long-reach tether."),
 dict(key="refuel", branch="Logistics", name="Orbital refuelling", rp=320, req=["logistics1"], desc="Unlocks the Refuelling drone."),
 dict(key="bulk", branch="Logistics", name="Bulk freight", rp=500, req=["logistics1"], desc="+35% cargo for every transport vehicle."),
 dict(key="trade", branch="Logistics", name="Trade networks", rp=380, req=["logistics1"], desc="Unlocks the Orbital trade port and Market uplink."),
 dict(key="gate", branch="Logistics", name="Gate theory", rp=5000, bp=3, req=["bulk","zero_point"], desc="Unlocks the Interplanetary logistics gate megastructure."),
 # manufacturing
 dict(key="refining", branch="Manufacturing", name="Advanced refining", rp=100, req=[], desc="Titanium alloy and coolant recipes."),
 dict(key="steel", branch="Manufacturing", name="Steelworks", rp=240, req=["refining"], desc="Steel, machinery and hull plating recipes."),
 dict(key="electronics", branch="Manufacturing", name="Electronics fabrication", rp=420, req=["steel"], desc="Electronics and fuel cell recipes."),
 dict(key="advanced_mfg", branch="Manufacturing", name="Advanced manufacturing", rp=1100, req=["electronics"], desc="Superconductors, drone parts and advanced components."),
 dict(key="quantum_fab", branch="Manufacturing", name="Quantum fabrication", rp=3600, bp=2, req=["advanced_mfg"], desc="Quantum cores and exotic alloy."),
 dict(key="megastructures", branch="Manufacturing", name="Megastructure engineering", rp=3000, req=["advanced_mfg","hulls4"], desc="Unlocks megastructure projects."),
 # energy
 dict(key="capacitors", branch="Energy", name="Capacitor banks", rp=70, req=[], desc="+30% capacitor; unlocks the Supercapacitor stack."),
 dict(key="thermal_reg", branch="Energy", name="Thermal regulation", rp=180, req=["capacitors"], desc="+20% cooling; unlocks the Thermal recycler."),
 dict(key="breeder", branch="Energy", name="Breeder reactors", rp=520, req=["thermal_reg"], desc="Unlocks the Thorium breeder."),
 dict(key="he3", branch="Energy", name="Helium-3 fusion", rp=1500, req=["breeder","electronics"], desc="Unlocks the Helium-3 fusion core."),
 dict(key="faraday", branch="Energy", name="Faraday shielding", rp=260, req=["capacitors"], desc="Unlocks the Faraday scanner."),
 # exotic
 dict(key="prospecting", branch="Exotic", name="Deep prospecting", rp=150, req=[], desc="Deep-core scanner, Prospector array, Shielded hold and Survey beacon."),
 dict(key="void", branch="Exotic", name="Void lance & Wraith hull", rp=300, bp=2, req=["prospecting"], desc="Unlocks the Void lance and Wraith hull."),
 dict(key="xeno", branch="Exotic", name="Xenoarchaeology", rp=900, bp=2, req=["void"], desc="Study ancient relics into quantum cores."),
 dict(key="dark_drive", branch="Exotic", name="Dark matter propulsion", rp=4200, bp=3, req=["xeno","heavy_drive"], desc="Unlocks the Dark matter drive."),
 dict(key="zero_point", branch="Exotic", name="Zero-point energy", rp=5200, bp=3, req=["he3","quantum_fab"], desc="Zero-point core and Dimensional hold."),
 dict(key="exotic_frames", branch="Exotic", name="Exotic frames", rp=6500, bp=4, req=["zero_point","hulls4"], desc="Unlocks the Paragon hull."),
 dict(key="singularity", branch="Exotic", name="Singularity physics", rp=8000, bp=5, req=["zero_point"], desc="Singularity funnel and Phase-change sink."),
 # blueprint-only (unique finds)
 dict(key="graviton", branch="Exotic", name="Graviton disruptor", rp=2500, req=["graviton_basics"], blueprint="graviton", desc="Unique blueprint: a weapon that ignores hardness and drags ore inward."),
 dict(key="phase_hull", branch="Exotic", name="Phase lattice", rp=3500, req=["void"], blueprint="phase", desc="Unique blueprint: the Eclipse hull."),
 dict(key="worldbreaker", branch="Exotic", name="Worldbreaker keel", rp=9000, req=["hulls4"], blueprint="keel", desc="Unique blueprint: the Worldbreaker hull."),
 dict(key="seed_swarm", branch="Robotics", name="Seed swarm protocol", rp=1800, req=["swarm_coord"], blueprint="seed", desc="Unique blueprint: drone factories assemble a free mining drone every 90 s (up to 12 per planet)."),
 dict(key="resonance", branch="Mining", name="Resonant fracturing", rp=2200, req=["fracture"], blueprint="resonance", desc="Unique blueprint: rocks you break split into one extra fragment and formation layers take double damage."),
 dict(key="chrono", branch="Logistics", name="Chronite resonance", rp=6000, req=["bulk"], blueprint="chrono", desc="Unique blueprint: every vehicle moves 20% faster."),
]

UNIQUE_BLUEPRINTS = [
 dict(key="graviton", name="Graviton disruptor schematics", min_planet=4),
 dict(key="phase", name="Phase lattice fragments", min_planet=8),
 dict(key="keel", name="Worldbreaker keel plans", min_planet=14),
 dict(key="seed", name="Seed swarm protocol", min_planet=2),
 dict(key="resonance", name="Resonant fracture codex", min_planet=3),
 dict(key="chrono", name="Chronite resonance lattice", min_planet=10),
]

MEGA = [
 dict(key="orbital_shipyard", name="Orbital shipyard", desc="Hull prices -25% and capital vehicles -20%.", research="megastructures", stages=[
  dict(name="Keel frame", credits=40000, mats=m(Steel=40, Hull_plating=10), time=60),
  dict(name="Dry docks", credits=60000, mats=m(Machinery=20, Hull_plating=20), time=90),
  dict(name="Gantry cranes", credits=80000, mats=m(Advanced_components=8, Electronics=20), time=120),
  dict(name="Commissioning", credits=120000, mats=m(Quantum_core=2, Superconductor=10), time=150)]),
 dict(key="refinery_complex", name="Grand refinery complex", desc="Every refinery and plant runs twice as fast.", research="megastructures", stages=[
  dict(name="Smelter foundations", credits=50000, mats=m(Steel=50, Refined_iron=80), time=60),
  dict(name="Furnace array", credits=70000, mats=m(Machinery=24, Coolant=60), time=90),
  dict(name="Process towers", credits=100000, mats=m(Superconductor=8, Electronics=24), time=120)]),
 dict(key="logistics_gate", name="Interplanetary logistics gate", desc="Fleet relocation is instant and every planet's vehicles move 15% faster.", research="gate", stages=[
  dict(name="Anchor ring", credits=90000, mats=m(Hull_plating=40, Steel=80), time=90),
  dict(name="Field coils", credits=140000, mats=m(Superconductor=20, Fuel_cells=60), time=120),
  dict(name="Gate lattice", credits=200000, mats=m(Exotic_alloy=6, Quantum_core=4), time=180),
  dict(name="Ignition", credits=260000, mats=m(Quantum_core=6, Dark_matter=6), time=200)]),
 dict(key="industrial_ring", name="Planetary industrial ring", desc="A ring around the planet: royalties from it x3 and +25% sale prices there.", research="megastructures", stages=[
  dict(name="Ring segments", credits=120000, mats=m(Steel=120, Hull_plating=40), time=120),
  dict(name="Habitat modules", credits=160000, mats=m(Machinery=40, Electronics=40), time=150),
  dict(name="Mass drivers", credits=220000, mats=m(Advanced_components=20, Superconductor=16), time=180),
  dict(name="Closing the ring", credits=300000, mats=m(Exotic_alloy=8, Quantum_core=6), time=240)]),
]

# Solar systems. Planet lists are generated from these templates at runtime
# (see godot/src/galaxy/galaxy.gd): each planet entry is type + optional overrides.
# Environment types: temperate volcanic frozen crystalline gas rogue metallic
# anomalous desert ocean toxic magnetic.
SYSTEMS = [
 dict(key="kepler", name="Kepler Reach", star="#ffe9a8", nebula=["#1b2d4f","#3a2f6b","#16485a"], desc="Home system. Gentle belts for a new corporation.", planets=[
  dict(name="Terra", type="temperate", color="#3f92a7", shade="#244b6a", land="#61977c", count=84, hard=1, resources=[0,0,1,1,2,14,15,19], radius=1150),
  dict(name="Vulcan", type="volcanic", color="#c26b42", shade="#643849", land="#f3a34d", count=115, hard=1.45, resources=[1,2,2,3,8,14,22,19,18], radius=1430),
  dict(name="Cryos", type="frozen", color="#84d3df", shade="#3b6597", land="#d4e4f3", count=150, hard=2.1, resources=[9,9,10,4,3,25,23,19,26], radius=1650),
  dict(name="Amethyst", type="crystalline", color="#9860bd", shade="#4b346f", land="#d791d0", count=190, hard=3, resources=[3,4,4,5,15,26,18], radius=1850),
  dict(name="Hyperion", type="gas", color="#d4af70", shade="#76545a", land="#ead9a6", count=230, hard=4.3, resources=[4,5,6,11,10,24,27], radius=2100),
  dict(name="Nyx", type="rogue", color="#717f9f", shade="#303753", land="#a2b2c4", count=280, hard=6, resources=[4,5,6,6,19,21], radius=2350),
  dict(name="Helios", type="metallic", color="#c7a55f", shade="#766042", land="#f3dba3", count=330, hard=8, resources=[5,6,11,7,18,20], radius=2600),
  dict(name="Oblivion", type="anomalous", color="#704a96", shade="#28213d", land="#e875a9", count=390, hard=11, resources=[6,7,7,12,29], radius=2850),
 ]),
 dict(key="ember", name="Ember Verge", star="#ff9a5c", nebula=["#3d1a1a","#5a2a14","#2a1430"], desc="A furnace system. Mining runs hot; rich metals and radioactives.", planets=[
  dict(name="Cinder", type="volcanic", count=300, hard=13, resources=[1,8,8,14,22,16], radius=2300),
  dict(name="Brimstone", type="toxic", count=330, hard=15, resources=[15,21,22,17,8], radius=2450),
  dict(name="Forgeheart", type="metallic", count=360, hard=17, resources=[8,3,16,18,19,4], radius=2600),
  dict(name="Ashfall", type="desert", count=340, hard=19, resources=[0,15,18,20,26], radius=2500),
  dict(name="Pyre", type="volcanic", count=400, hard=22, resources=[21,22,28,26,8], radius=2750),
  dict(name="Kiln Prime", type="gas", count=440, hard=24, resources=[10,24,20,6], radius=2900, rings=1),
 ]),
 dict(key="glacier", name="Glacier Drift", star="#a8dcff", nebula=["#10304a","#1d4a6b","#203060"], desc="Frozen worlds. Engines struggle; cryogenic gases are everywhere.", planets=[
  dict(name="Rime", type="frozen", count=380, hard=26, resources=[9,25,23,17,3], radius=2600),
  dict(name="Glasswater", type="ocean", count=400, hard=28, resources=[9,10,23,19,27], radius=2700),
  dict(name="Hoarfrost", type="frozen", count=430, hard=31, resources=[25,24,28,4,17], radius=2850),
  dict(name="Boreal", type="temperate", count=420, hard=33, resources=[14,16,15,18,27], radius=2800),
  dict(name="Whiteout", type="gas", count=520, hard=36, resources=[10,24,9,25,23], radius=3100, rings=1),
 ]),
 dict(key="aurora", name="Aurora Expanse", star="#d0a8ff", nebula=["#2a1850","#123c40","#40205a"], desc="Magnetic storms and ringed giants with dense, high-volume belts.", planets=[
  dict(name="Halo", type="magnetic", count=460, hard=40, resources=[4,11,21,20,29], radius=2900),
  dict(name="Corona", type="gas", count=600, hard=42, resources=[10,24,9,11,6], radius=3200, rings=1),
  dict(name="Lumen", type="crystalline", count=480, hard=46, resources=[5,26,27,28,12], radius=3000),
  dict(name="Tempest", type="magnetic", count=500, hard=50, resources=[29,21,20,18,6], radius=3050),
  dict(name="Borealis", type="gas", count=640, hard=54, resources=[24,10,28,29,11], radius=3300, rings=1),
  dict(name="Vesper", type="toxic", count=520, hard=58, resources=[7,20,21,29,26], radius=3100),
 ]),
 dict(key="eidolon", name="Eidolon Rift", star="#ff7ad9", nebula=["#301040","#401030","#102040"], desc="Where space folds. Exotic matter and impossible formations.", planets=[
  dict(name="Shard", type="anomalous", count=520, hard=64, resources=[7,12,29,30,28], radius=3100),
  dict(name="Echo", type="crystalline", count=540, hard=70, resources=[12,27,28,30,5], radius=3200),
  dict(name="Null", type="rogue", count=560, hard=76, resources=[29,30,7,31], radius=3300),
  dict(name="Paradox", type="anomalous", count=600, hard=84, resources=[30,31,12,29,13], radius=3400),
  dict(name="Terminus", type="anomalous", count=660, hard=92, resources=[31,30,13,12,29], radius=3500, rings=1),
 ]),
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

FACTIONS = [
 dict(key="gov", name="Kepler Mining Authority", kind="Planetary government"),
 dict(key="corp", name="Halvorsen Heavy Industries", kind="Corporation"),
 dict(key="sci", name="Meridian Research Institute", kind="Research organisation"),
 dict(key="guild", name="Free Haulers Guild", kind="Logistics corporation"),
]

ACHIEVEMENTS = [
 dict(key="first_rock", name="Breaking ground", desc="Destroy your first asteroid."),
 dict(key="first_sale", name="Open for business", desc="Deliver your first cargo."),
 dict(key="first_drone", name="Not alone", desc="Build your first autonomous vehicle."),
 dict(key="fleet25", name="Swarm", desc="Operate 25 vehicles."),
 dict(key="fleet100", name="Armada", desc="Operate 100 vehicles."),
 dict(key="fleet300", name="Industrial horizon", desc="Operate 300 vehicles."),
 dict(key="rare", name="Glitter", desc="Discover a rare mineral."),
 dict(key="epic", name="Motherlode", desc="Discover an epic mineral."),
 dict(key="legendary", name="Legend of the belt", desc="Discover a legendary mineral."),
 dict(key="mythic", name="Mythic find", desc="Discover a mythic mineral."),
 dict(key="clear1", name="Clean sweep", desc="Clear a planetary belt."),
 dict(key="clear_system", name="System secured", desc="Clear every planet in a system."),
 dict(key="system2", name="Beyond Kepler", desc="Reach a second solar system."),
 dict(key="refine", name="Value added", desc="Produce a refined material."),
 dict(key="component", name="Assembly line", desc="Manufacture a component."),
 dict(key="quantum", name="Quantum leap", desc="Manufacture a quantum core."),
 dict(key="million", name="Millionaire", desc="Earn 1,000,000 credits in total."),
 dict(key="billion", name="Conglomerate", desc="Earn 1,000,000,000 credits in total."),
 dict(key="logistics", name="Just in time", desc="Transfer 1,000 units between vehicles in the field."),
 dict(key="formation", name="Giant slayer", desc="Break a unique asteroid formation."),
 dict(key="mega_stage", name="Ground breaking", desc="Complete a megastructure stage."),
 dict(key="mega", name="Wonder of industry", desc="Complete a megastructure."),
 dict(key="contracts10", name="Reliable partner", desc="Complete 10 contracts."),
 dict(key="mastery", name="One with the ship", desc="Reach mastery 5 with a hull."),
 dict(key="tier5", name="Exotic engineering", desc="Own a tier 5 hull."),
 dict(key="research20", name="Think tank", desc="Complete 20 technologies."),
]

MASTERY = [
 dict(key="extraction", name="Extraction", desc="Manual mining", ranks=["+15% weapon damage","-20% weapon heat","+25% weapon damage, beams crit"]),
 dict(key="hauling", name="Hauling", desc="Cargo work", ranks=["+20% cargo","Cargo weighs 30% less","+40% cargo, instant docking"]),
 dict(key="command", name="Fleet command", desc="Leading units", ranks=["+10% unit damage here","+15% unit speed here","+25% unit damage, +2 companions"]),
 dict(key="hunting", name="Rare hunting", desc="Rare minerals", ranks=["+15% rare finds","Rare ore shows on minimap","+35% rare finds, rarer veins"]),
 dict(key="exploration", name="Exploration", desc="High-speed travel", ranks=["+10% top speed","+20% thrust, -30% engine energy","+20% top speed, afterburner free"]),
]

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

def build_craft():
    out = []
    for r in RECIPES:
        o = dict(key="r_" + r["key"], recipe=r["key"], grid=auto_grid(r["inp"]), out=r["out"])
        if "research" in r:
            o["research"] = r["research"]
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
                if "research" in e:
                    o["research"] = e["research"]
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
    tech_keys = {t["key"] for t in TECH}
    for t in TECH:
        for q in t["req"]:
            assert q in tech_keys, ("bad req", t["key"], q)
    def need(k, where):
        if k:
            assert k in tech_keys, ("unknown research", k, where)
    for s, items in EQ.items():
        for e in items:
            need(e.get("research"), e["name"])
    for h in HULLS: need(h.get("research"), h["name"])
    for u in UNITS: need(u.get("research"), u["name"])
    for b in STRUCTURES: need(b.get("research"), b["name"])
    for r in RECIPES: need(r.get("research"), r["key"])
    for mg in MEGA: need(mg.get("research"), mg["key"])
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

def main():
    # Early-game pacing (objective 37): tier-1 equipment is a 3-5 minute goal.
    for _slot, _items in EQ.items():
        for _e in _items:
            if 0 < _e["cost"] < 1000:
                _e["cost"] = int(round(_e["cost"] * 2.4 / 50.0) * 50)
            elif 1000 <= _e["cost"] < 5000:
                _e["cost"] = int(round(_e["cost"] * 1.5 / 50.0) * 50)
    unused, eq_total = validate()
    out = dict(
        RES=[dict(name=r[0], color=r[1], value=r[2], rarity=r[3], cat=r[4], source=r[5],
                  use="money" if r[0] in MONEY else "craft", tier=res_tier(i)) for i, r in enumerate(RES)],
        CRAFT=build_craft(), TIER_NAMES=TIER_NAMES,
        RARITY=R, RECIPES=RECIPES, UP=UP, EQUIPMENT=EQ, HULLS=HULLS, UNITS=UNITS,
        STRUCTURES=STRUCTURES, TECH=TECH, UNIQUE=UNIQUE_BLUEPRINTS, MEGA=MEGA,
        SYSTEMS=SYSTEMS, ENV=ENV, FACTIONS=FACTIONS, ACHIEVEMENTS=ACHIEVEMENTS, MASTERY=MASTERY,
    )
    path = os.path.join(os.path.dirname(__file__), "..", "godot", "content.json")
    with open(path, "w") as f:
        json.dump(out, f, indent=1)
    print(f"wrote {path}: {len(RES)} resources, {eq_total} equipment, {len(HULLS)} hulls, {len(UNITS)} units, "
          f"{len(STRUCTURES)} structures, {len(TECH)} technologies, {sum(len(s['planets']) for s in SYSTEMS)} planets")
    if unused:
        print("resources only sold, never consumed:", ", ".join(unused))

if __name__ == "__main__":
    main()
