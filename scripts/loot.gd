class_name Loot
## Gear: random items for four slots, in four rarities, with stats that scale
## with item level. Items are plain Dictionaries so they save straight to JSON:
## {id, slot, rarity, ilvl, name, stats: {stat: value}}

const SLOTS := ["hat", "robe", "staff", "charm"]
const SLOT_NAMES := {"hat": "Hat", "robe": "Robe", "staff": "Staff", "charm": "Charm"}
const RARITY_NAMES := ["Common", "Magic", "Rare", "Legendary"]
const RARITY_COLORS := [Color("e6dcff"), Color("3de1ff"), Color("ff3df2"), Color("ff9f1c")]
const RARITY_WEIGHTS := [60.0, 28.0, 10.0, 2.0]
const RARITY_POWER := [1.0, 1.15, 1.3, 1.5]

## Stat -> [label, base, per item level, shown as percent?]
const STATS := {
	"power": ["Spell power", 3.0, 1.5, true],
	"vitality": ["Max health", 8.0, 4.0, false],
	"focus": ["Max mana", 5.0, 3.0, false],
	"regen": ["Mana regen", 5.0, 2.0, true],
	"haste": ["Cooldowns", 2.0, 0.8, true],
	"swift": ["Move speed", 2.0, 0.6, true],
}
## Each slot always rolls its main stat first.
const MAIN_STAT := {"hat": "focus", "robe": "vitality", "staff": "power", "charm": ""}
## Caps on totals so stacking gear never breaks the game.
const CAPS := {"haste": 40.0, "swift": 35.0}

const BASES := {
	"hat": ["Pointed Hat", "Moonbrim", "Witch's Cowl", "Star Hood"],
	"robe": ["Robe", "Shroud", "Mantle", "Vestments"],
	"staff": ["Staff", "Wand", "Rod", "Crook"],
	"charm": ["Charm", "Amulet", "Talisman", "Locket"],
}
const PREFIX := {
	"power": "Hexed", "vitality": "Sturdy", "focus": "Lucid",
	"regen": "Brimming", "haste": "Quickened", "swift": "Fleet",
}
const LEGEND_NAMES := ["of the Hollow Moon", "of Nine Covens", "of the Last Warlock", "of Starfall"]


static func roll_rarity(bias := 0) -> int:
	var total := 0.0
	for w in RARITY_WEIGHTS:
		total += w
	var r := randf() * total
	var rarity := 0
	for i in RARITY_WEIGHTS.size():
		r -= RARITY_WEIGHTS[i]
		if r <= 0.0:
			rarity = i
			break
	return clampi(maxi(rarity, bias), 0, 3)


static func generate(ilvl: int, rarity := -1, slot := "") -> Dictionary:
	if rarity < 0:
		rarity = roll_rarity()
	if slot == "":
		slot = SLOTS[randi() % SLOTS.size()]
	var stats := {}
	var pool: Array = STATS.keys()
	var count := rarity + 1
	var main: String = MAIN_STAT[slot]
	if main != "":
		stats[main] = _roll_value(main, ilvl, rarity)
		pool.erase(main)
	pool.shuffle()
	while stats.size() < count and not pool.is_empty():
		var s: String = pool.pop_back()
		stats[s] = _roll_value(s, ilvl, rarity)
	var item := {
		"id": randi(),
		"slot": slot,
		"rarity": rarity,
		"ilvl": ilvl,
		"stats": stats,
	}
	item["name"] = _make_name(item)
	return item


static func _roll_value(stat: String, ilvl: int, rarity: int) -> float:
	var info: Array = STATS[stat]
	var v: float = (info[1] + info[2] * ilvl) * randf_range(0.7, 1.0) * RARITY_POWER[rarity]
	return float(roundi(v))


static func _make_name(item: Dictionary) -> String:
	var bases: Array = BASES[item["slot"]]
	var base: String = bases[mini(int(item["ilvl"]) / 4, bases.size() - 1)]
	var stats: Dictionary = item["stats"]
	var top := ""
	var best := -1.0
	for s in stats:
		var rel: float = stats[s] / (STATS[s][1] + STATS[s][2])
		if rel > best:
			best = rel
			top = s
	match int(item["rarity"]):
		0:
			return base
		3:
			return "%s %s" % [base, LEGEND_NAMES[absi(int(item["id"])) % LEGEND_NAMES.size()]]
		_:
			return "%s %s" % [PREFIX.get(top, "Odd"), base]


static func color(item: Dictionary) -> Color:
	return RARITY_COLORS[clampi(int(item.get("rarity", 0)), 0, 3)]


static func stat_line(stat: String, value: float) -> String:
	var info: Array = STATS[stat]
	if stat == "haste":
		return "-%d%% %s" % [int(value), info[0]]
	return ("+%d%% %s" if info[3] else "+%d %s") % [int(value), info[0]]


static func describe(item: Dictionary) -> String:
	var lines := ["%s %s  ·  item level %d" % [RARITY_NAMES[int(item["rarity"])], SLOT_NAMES[item["slot"]], int(item["ilvl"])]]
	var stats: Dictionary = item["stats"]
	for s in stats:
		lines.append(stat_line(s, stats[s]))
	return "\n".join(lines)


## Rough overall strength, for comparing and sorting.
static func score(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	var total := 0.0
	var stats: Dictionary = item["stats"]
	for s in stats:
		total += stats[s] / (STATS[s][1] + STATS[s][2] * 10.0)
	return total


static func salvage_value(item: Dictionary) -> int:
	return (int(item["rarity"]) + 1) * 5 * maxi(1, int(item["ilvl"]))


## JSON turns ints into floats: tidy an item read back from the save file.
static func sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.has("slot") or not raw["slot"] in SLOTS:
		return {}
	var item := {
		"id": int(raw.get("id", randi())),
		"slot": str(raw["slot"]),
		"rarity": clampi(int(raw.get("rarity", 0)), 0, 3),
		"ilvl": maxi(1, int(raw.get("ilvl", 1))),
		"stats": {},
	}
	var st: Variant = raw.get("stats", {})
	if st is Dictionary:
		for s in st:
			if STATS.has(s):
				item["stats"][s] = float(st[s])
	item["name"] = str(raw.get("name", _make_name(item)))
	return item
