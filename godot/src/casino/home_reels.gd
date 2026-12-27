extends "res://src/casino/casino.gd"
## The house behind the small reel machine you can put in your base or ship
## (stations/decor.gd reel_home): the casino's reels with tokens for money. Nothing
## goes in or comes out, and nothing is saved: a drawer of tokens every time you
## sit down, and a new one when it is empty.

const DRAWER := 1000.0

var tokens := DRAWER
var mine := {}

func _init(game):
	super(game)
	mine = store_default()

func st() -> Dictionary:
	return mine

func purse() -> float:
	if tokens < 1.0:
		tokens = DRAWER
	return tokens

func take(id: String, n: float) -> bool:
	n = floorf(n)
	if n <= 0.0 or n > purse():
		return false
	tokens -= n
	return true

func pay(_id: String, n: float):
	tokens += floorf(n)

func money(n: float) -> String:
	return "%s tokens" % full(n)

static func table(game) -> Control:
	var m: Control = load(str(GAMES.reels.script)).new(game, "reels")
	m.house = load("res://src/casino/home_reels.gd").new(game)
	m.chips = m.house.chips()
	return m
