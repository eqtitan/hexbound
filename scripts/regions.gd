class_name Regions
## Data for every region the witch can travel to from Hexhaven.
## The level script (main.gd) builds whichever region GameState.region names.
## Each region: three areas (two wave areas, then a boss arena), its own look,
## enemy mix, boss and difficulty tier.

const ORDER := ["moonfall", "ember", "frost"]

const DATA := {
	"moonfall": {
		"name": "Moonfall Hollow",
		"blurb": "A moonlit valley where imps gather around a broken rune circle.",
		"tier": 1,
		"palette": {
			"grass": Color("3d1a78"), "grass_dark": Color("25105a"),
			"tree": Color("140834"), "trunk": Color("2b0f5c"),
			"rock": Color("3de1ff"), "stone": Color("4a2d7a"),
			"sky_top": Color("1a0f33"), "sky_horizon": Color("7a1fa2"),
			"moon": Color("ff7ad9"), "barrier": Color("ff3df2"), "accent": Color("ff9f1c"),
			"ambient": Color("5a6ad0"), "sun": Color("d6c8ff"),
		},
		"trees": "pine",
		"outline": [
			Vector2(-9, 9), Vector2(-9, -1), Vector2(-13, -4), Vector2(-13, -22),
			Vector2(-5, -26), Vector2(-5, -40), Vector2(-13, -44), Vector2(-13, -64),
			Vector2(-5, -68), Vector2(-5, -81), Vector2(-15, -86), Vector2(-15, -110),
			Vector2(-6, -116), Vector2(0, -116),
		],
		"zones": [
			{"name": "The Glade", "waves": [[["imp", 4]], [["imp", 6]]]},
			{"name": "The Broken Circle", "waves": [[["imp", 4], ["brute", 1]], [["imp", 5], ["brute", 2]]]},
			{"name": "The Hollow"},
		],
		"boss": {"name": "The Hollow Warlock", "voice": "moonfall", "special": "runes", "minion": "imp"},
		"enemy_pal": {},
	},
	"ember": {
		"name": "Ember Marsh",
		"blurb": "A smouldering bog. Fire wisps strike from range, so keep moving.",
		"tier": 2,
		"palette": {
			"grass": Color("4a1a2e"), "grass_dark": Color("2e0f1d"),
			"tree": Color("1f0a12"), "trunk": Color("2b1420"),
			"rock": Color("ff9f1c"), "stone": Color("5a2d3a"),
			"sky_top": Color("1f0610"), "sky_horizon": Color("9a3412"),
			"moon": Color("ffb347"), "barrier": Color("ff9f1c"), "accent": Color("ff3df2"),
			"ambient": Color("8a5a6a"), "sun": Color("ffc8a0"),
		},
		"trees": "dead",
		"outline": [
			Vector2(-10, 9), Vector2(-10, 0), Vector2(-15, -6), Vector2(-12, -20),
			Vector2(-5, -26), Vector2(-7, -34), Vector2(-4, -40), Vector2(-14, -46), Vector2(-12, -62),
			Vector2(-5, -68), Vector2(-7, -76), Vector2(-5, -81), Vector2(-16, -90), Vector2(-14, -108),
			Vector2(-6, -116), Vector2(0, -116),
		],
		"zones": [
			{"name": "Cinder Fen", "waves": [[["imp", 4], ["wisp", 1]], [["imp", 4], ["wisp", 2]]]},
			{"name": "The Smouldering Ring", "waves": [[["imp", 3], ["brute", 1], ["wisp", 2]], [["imp", 4], ["brute", 2], ["wisp", 2]]]},
			{"name": "The Hag's Hearth"},
		],
		"boss": {"name": "The Bog Hag", "voice": "ember", "special": "pools", "minion": "wisp",
			"pal": {"robe": Color("3b2a12"), "robe_light": Color("5e7a1e"), "trim": Color("ff9f1c"), "ember": Color("b6ff3d")},
			"bolt": Color("b6ff3d")},
		"enemy_pal": {
			"imp": {"skin": Color("ff5a3d"), "belly": Color("ffc07a"), "wing": Color("3b0f1a")},
			"brute": {"stone": Color("5a2d2a"), "stone_dark": Color("2e1416"), "rune": Color("ff9f1c")},
			"wisp": {"core": Color("ff9f1c"), "flame": Color("ff3d3d")},
		},
	},
	"frost": {
		"name": "Frostspire",
		"blurb": "Frozen peaks. Ice magic slows you down; dodge the blue orbs.",
		"tier": 3,
		"palette": {
			"grass": Color("8fa8d6"), "grass_dark": Color("6d86b8"),
			"tree": Color("1d2f55"), "trunk": Color("2a2340"),
			"rock": Color("3de1ff"), "stone": Color("5f7aa8"),
			"sky_top": Color("0a1430"), "sky_horizon": Color("3d7ab8"),
			"moon": Color("e0f4ff"), "barrier": Color("3de1ff"), "accent": Color("ff3df2"),
			"ambient": Color("8aa0d0"), "sun": Color("e8f0ff"),
		},
		"trees": "snow",
		"outline": [
			Vector2(-8, 9), Vector2(-8, -2), Vector2(-14, -5), Vector2(-14, -21),
			Vector2(-5, -26), Vector2(-5, -32), Vector2(-9, -36), Vector2(-5, -40), Vector2(-13, -45), Vector2(-14, -63),
			Vector2(-5, -68), Vector2(-5, -81), Vector2(-15, -85), Vector2(-16, -100), Vector2(-13, -111),
			Vector2(-6, -116), Vector2(0, -116),
		],
		"zones": [
			{"name": "Rimewood", "waves": [[["imp", 5], ["wisp", 1]], [["imp", 5], ["brute", 1], ["wisp", 1]]]},
			{"name": "The Shattered Spire", "waves": [[["imp", 4], ["brute", 2], ["wisp", 2]], [["imp", 5], ["brute", 2], ["wisp", 3]]]},
			{"name": "The Frozen Throne"},
		],
		"boss": {"name": "The Frost Warlock", "voice": "frost", "special": "ice", "minion": "brute",
			"pal": {"robe": Color("1d2f55"), "robe_light": Color("5f7aa8"), "trim": Color("e0f4ff"), "ember": Color("3de1ff")},
			"bolt": Color("3de1ff")},
		"enemy_pal": {
			"imp": {"skin": Color("9fd8ff"), "belly": Color("e8f6ff"), "wing": Color("2a4a8a"), "horn": Color("1d2f55")},
			"brute": {"stone": Color("8fb4e0"), "stone_dark": Color("5f7aa8"), "rune": Color("3de1ff")},
			"wisp": {"core": Color("e0f4ff"), "flame": Color("3de1ff")},
		},
	},
}

## Every region shares the same skeleton of areas along the valley.
const ZONE_CENTERS := [Vector3(0, 0, -13), Vector3(0, 0, -54), Vector3(0, 0, -98)]
const ZONE_RADII := [11.0, 12.0, 14.0]
const CHECKPOINTS := [Vector3(0, 0.1, 4), Vector3(0, 0.1, -32), Vector3(0, 0.1, -76)]
const BARRIER_Z := [-26.0, -68.0]


static func get_region(id: String) -> Dictionary:
	return DATA.get(id, DATA["moonfall"])


## Enemy health and damage multiplier for a region's tier.
static func power(id: String) -> float:
	return [1.0, 1.0, 1.7, 2.6][int(get_region(id)["tier"])]


## XP, score and gold multiplier for a region's tier.
static func reward(id: String) -> float:
	return [1.0, 1.0, 1.6, 2.4][int(get_region(id)["tier"])]


## Lowest item level that drops in a region.
static func min_ilvl(id: String) -> int:
	return [1, 1, 6, 12][int(get_region(id)["tier"])]
