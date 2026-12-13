extends RefCounted
## One difficulty scale for every mission (v0.48): five tiers from Easy to
## Elite, shared by the space mission board (jobs.gd), on-foot and surface
## contracts (ground.gd), merc contracts (merc.gd) and cargo contracts
## (merchant.gd). Each tier says which ship it expects, which personal gear
## an on-foot job expects, and what it pays: a tier's pay rank is its
## payscale.gd rank, so a Hard job pays the rate of a medium-hull pilot
## whatever the career.
##
##   tier  name      ship it expects              on-foot gear it expects
##   1     Easy      the starter ship             starter pistol, no armour
##   2     Standard  a bought small ship          light rig and an SMG
##   3     Hard      a medium (M) hull            marine plate and a rifle
##   4     Veteran   a large (L) hull             juggernaut plate, epic rifle
##   5     Elite     a large hull, proven         juggernaut plus relic/crafted
##
## Elite needs a large hull and something more: top reputation with the
## poster on the mission board, Veteran jobs finished on foot.
## What a tier means inside a fight (enemy counts, health, accuracy) lives
## with each fight: jobs.gd for ships, derelict.gd and surface.gd on foot.
## Code passes a 0-based index (0 = Easy .. 4 = Elite); on-foot contracts
## store tier 1-5 and convert with idx_of().

const COUNT := 5
const NAMES := ["Easy", "Standard", "Hard", "Veteran", "Elite"]
const COLS := ["#8fe07a", "#9fd3ff", "#ffd27a", "#ff8a5c", "#ff5ad0"]
## payscale.gd rank of the ship each tier expects (and the pay rank)
const SHIP_RANK := [0, 1, 2, 3, 3]
const PAY_RANK := [0, 1, 2, 3, 4]
const SHIP_TEXT := ["The starter ship", "A bought small ship", "A medium (M) hull", "A large (L) hull", "A large (L) hull or a capital"]
const GEAR_TEXT := ["Starter pistol, no armour", "Light rig and an SMG", "Marine plate and a rifle", "Juggernaut plate and an epic rifle", "Juggernaut plate with relic or crafted gear"]
## Reward multiplier for things not priced by minutes (research, ore orders)
const MULT := [1.0, 1.6, 2.4, 3.4, 4.6]

static func clamp_idx(i: int) -> int:
	return clampi(i, 0, COUNT - 1)

## On-foot contracts store 1-5.
static func idx_of(tier1: int) -> int:
	return clamp_idx(tier1 - 1)

static func name_of(i: int) -> String:
	return str(NAMES[clamp_idx(i)])

static func col_of(i: int) -> Color:
	return Color(COLS[clamp_idx(i)])

## "Hard · a medium (M) hull" for cards.
static func label(i: int) -> String:
	return "%s  ·  %s" % [name_of(i), str(SHIP_TEXT[clamp_idx(i)]).to_lower()]

## The tier that matches a progression rank (0-4): your level.
static func for_rank(rank: int) -> int:
	return clamp_idx(rank)

## Why a ship rank is too low for a tier ("" when it isn't).
static func ship_lock(i: int, rank: int) -> String:
	var need := int(SHIP_RANK[clamp_idx(i)])
	if rank >= need:
		return ""
	return ["", "Needs a ship you bought", "Needs a medium (M) hull or bigger", "Needs a large (L) hull or bigger", "Needs a large (L) hull or bigger"][need]

## Roll a tier for a new offer: mostly your level, sometimes easier, now
## and then one above it to aim for.
static func roll(rank: int, r := -1.0) -> int:
	var at := for_rank(rank)
	var x := randf() if r < 0.0 else r
	if x < 0.18 and at < COUNT - 1:
		return at + 1
	if x < 0.68:
		return at
	return randi() % (at + 1)
