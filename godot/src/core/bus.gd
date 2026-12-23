extends Node
## Event bus: systems announce what happened here instead of calling each
## other through game.gd. Combat, mining and salvage emit crimes without
## knowing the law system exists; the law system listens. New systems from
## the rework talk through this; older modules are wired in where the
## rework touches them.
##
## Payloads are plain dictionaries so tests can emit and inspect them.

## A possible crime: {kind, wi, p (Vector2), victim (faction key or ""),
## amount, witnessed (bool, optional)}. The law system decides whether anyone
## saw it and what it costs.
signal crime(info: Dictionary)
## Cargo sold at a station: {wi, station, res, amount, credits, illegal}.
signal cargo_sold(info: Dictionary)
## Something was destroyed: {who ("player" or a faction key), cls, p, wi, by}.
signal ship_destroyed(info: Dictionary)
## The player arrived somewhere: {wi, site (key or ""), how ("lightspeed",
## "jump", "launch", "respawn")}.
signal location_entered(info: Dictionary)
## A scan of the player's hold: {by, wi, found (Dictionary res -> amount)}.
signal scanned(info: Dictionary)
## A lightspeed hop inside a planet's space set off: {wi, from, to,
## interdicted (bool: an ambush drops you out partway)}.
signal lightspeed(info: Dictionary)
## A contract changed state: {id, kind, state ("accepted", "done", "failed")}.
signal contract(info: Dictionary)
## A hidden jump passage became known: {id} (galaxy/routes.gd).
signal route_discovered(info: Dictionary)
## A stored intel record was learned or refreshed: {id, kind, si, src} (careers/intel.gd).
signal intel_learned(info: Dictionary)
## A jump gate fired: {route, from, to (systems), toll} (galaxy/gates.gd).
signal gate_jump(info: Dictionary)
## A gate jump crossed into another territory: {from, to (territory keys), si}.
signal border_crossed(info: Dictionary)
## A system's landmark was visited for the first time: {si, name} (galaxy/landmarks.gd).
signal landmark_seen(info: Dictionary)
## A mining licence was bought for a faction-held plot: {wi, k, fac, fee} (careers/plots.gd).
signal licence(info: Dictionary)
## A mothership or war base was destroyed: {id, name, fac, by, wi, you, tag} (galaxy/mother_siege.gd).
signal mothership_lost(info: Dictionary)
## A battle a story started with g.msiege.begin() ended: {tag, win, won, wi, ev}.
signal siege_over(info: Dictionary)
## You learned where a criminal base is: {id, si} (galaxy/dens.gd).
signal den_found(info: Dictionary)

var log_enabled := false
var history: Array = []          # recent events (tests and debugging)
const HISTORY := 64

func _init():
	name = "Bus"

## Emit through here so every event is also kept in a short history.
func emit_event(sig: String, info: Dictionary):
	if log_enabled:
		history.append([sig, info])
		if history.size() > HISTORY:
			history.pop_front()
	emit_signal(sig, info)

func clear_history():
	history.clear()
