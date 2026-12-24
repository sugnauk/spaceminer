extends RefCounted
## The colours people wear and are, the same in every scene. A scene's own
## tint slots (voxel.gd set_tint) are nearly all spoken for, so these have two
## rows of their own in the tints texture and need no slot: a put() tinted
## with cloth() or skin() paints a model's orange / orange2 with one of them.
## Keep each list to its share of the 64 columns (HAIR_AT and up is hair, SKIN_AT
## and up are skins).

const SKIN_AT := 40

## [cloth, its shade or trim]
const CLOTH := [
	["#8c3b32", "#642620"], ["#b5653a", "#874626"], ["#c98a2e", "#94621c"], ["#7d7440", "#57502b"], ["#4f6b45", "#374d30"], ["#2f7a6c", "#20564c"],
	["#33708c", "#234e63"], ["#3d5a94", "#2a3f6b"], ["#4b4a7c", "#343358"], ["#6b4a80", "#4b335a"], ["#93506f", "#69374e"], ["#7a5a44", "#553d2d"],
	["#a89a80", "#7d715b"], ["#5d6670", "#424951"], ["#3d434c", "#2a2e35"], ["#c4bcab", "#968f80"], ["#2a5a4a", "#1c3f33"], ["#5a2f3a", "#3d1e27"],
	["#e07a2c", "#a8551a"], ["#d9a522", "#a07816"],
]
## [skin, its shade]
const SKIN := [
	["#f1d0b4", "#d49a78"], ["#eac0a0", "#cd8a68"], ["#e0b08a", "#bf7c58"], ["#d49a70", "#b06a48"], ["#c98e62", "#a4643f"], ["#b57a50", "#905233"],
	["#9a6440", "#774228"], ["#7f4f33", "#5f331f"], ["#6e4428", "#502c18"], ["#573420", "#3e2114"], ["#4a2c1a", "#341c10"],
]
const ORANGE := 18              # a prisoner's jumpsuit
## [hair, its shaded locks], for heads put together from the player's own hair
## styles (crew_look.gd): columns HAIR_AT and up.
const HAIR_AT := 27
const HAIR := [
	["#1a1410", "#0d0a08"], ["#3a2416", "#24150c"], ["#6a4220", "#482b13"], ["#b07a3a", "#835726"], ["#e0c070", "#b3934a"], ["#d8d8d8", "#a6a8ae"],
	["#a8301c", "#7a2013"], ["#74787e", "#53565b"], ["#3a8fd8", "#27659b"], ["#d03a8a", "#952862"], ["#8a4ad0", "#613294"], ["#2ab8a0", "#1d8472"],
]
const HAIR_NATURAL := 8         # the first of them; the rest is dye

const WORN := 0.9               # green of a tint that means "r is a wardrobe column"
const ROW := 3                  # first of the two rows (voxel.gd _init)

static func cloth(i: int, flash := 0.0) -> Color:
	return Color(float(posmod(i, CLOTH.size())) / 255.0, WORN, flash, 1.0)

static func skin(i: int, flash := 0.0) -> Color:
	return Color(float(SKIN_AT + posmod(i, SKIN.size())) / 255.0, WORN, flash, 1.0)

static func hair(i: int, flash := 0.0) -> Color:
	return Color(float(HAIR_AT + posmod(i, HAIR.size())) / 255.0, WORN, flash, 1.0)

## Fill the two rows of a voxel layer's tints image.
static func fill(img: Image):
	for y in range(2):
		for i in range(CLOTH.size()):
			img.set_pixel(i, ROW + y, Color(CLOTH[i][y]))
		for i in range(HAIR.size()):
			img.set_pixel(HAIR_AT + i, ROW + y, Color(HAIR[i][y]))
		for i in range(SKIN.size()):
			img.set_pixel(SKIN_AT + i, ROW + y, Color(SKIN[i][y]))
