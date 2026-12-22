extends Node
## Autoload "GameState": everything that outlives a scene. Checkpoint, witch
## level and XP, spell ranks, best time and player settings. Saved to
## user://save.json (on Android that is the app's private storage).

signal xp_changed(xp: int, needed: int, level: int)
signal leveled_up(level: int)
signal ranks_changed
signal settings_changed
signal gear_changed
signal gold_changed(gold: int)
## An item was picked up. kept is false when the bag was full and it was salvaged.
signal item_found(item: Dictionary, kept: bool)
signal quest_changed
## Short progress message for the HUD, e.g. "Imp Trouble 7/15".
signal quest_progress(text: String)
signal potions_changed(count: int, maximum: int)

var save_path := "user://save.json"
const SAVE_VERSION := 1
const MAX_RANK := 5
const SPELLS := ["firebolt", "nova", "chain"]
const INVENTORY_SIZE := 24
const SPELL_INFO := {
	"firebolt": {"name": "Firebolt", "desc": "+20% damage per rank"},
	"nova": {"name": "Frost Nova", "desc": "+25% damage and a wider ring per rank"},
	"chain": {"name": "Hex Chain", "desc": "+20% damage, shorter cooldown, extra jumps"},
}
const DEFAULT_SETTINGS := {
	"master": 0.8,
	"sfx": 0.8,
	"music": 0.6,
	"vibration": true,
	"sensitivity": 1.0,
	"quality": 1, # 0 low, 1 medium, 2 high
	"button_scale": 1.0,
	"camera": 0, # see CameraRig
	"camera_distance": 1.0,
	"shake": true,
}

## 0 = start of the level, 1 = after the Glade, 2 = boss arena gate.
var checkpoint := 0
var best_time := 0.0
var level := 1
var xp := 0
var skill_points := 0
var ranks := {"firebolt": 0, "nova": 0, "chain": 0}
var kills := 0
var wins := 0
var settings := DEFAULT_SETTINGS.duplicate()
var gold := 0
## Region being played (see regions.gd). checkpoint belongs to this region.
var region := "moonfall"
var checkpoints := {}
## Regions whose boss has been beaten.
var cleared_regions: Array = []
var best_times := {}
## Items for sale in Hexhaven.
var shop_stock: Array = []
## quest id -> {"state": "active"/"ready"/"done", "n": progress}
var quests := {}
## Pip's current repeatable bounty (a generated quest definition), if any.
var bounty := {}
var bounties_done := 0
var petals := 0
var potions := 0
var potion_max := 0
## Items in the bag (not worn).
var inventory: Array = []
## slot -> item worn in it.
var equipped := {}
## True once a save file exists (the title screen shows Continue).
var has_save := false
## Tests turn this off so they never touch the real save file.
var saving_enabled := true

## Beta cheats that are switched on. Never saved, ignored in public builds.
var cheats := {}

var _sfx_bus := -1
var _music_bus := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_bus = AudioServer.get_bus_index("SFX")
	if _sfx_bus == -1:
		AudioServer.add_bus()
		_sfx_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_sfx_bus, "SFX")
		AudioServer.set_bus_send(_sfx_bus, "Master")
	_music_bus = AudioServer.get_bus_index("Music")
	if _music_bus == -1:
		AudioServer.add_bus()
		_music_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_music_bus, "Music")
		AudioServer.set_bus_send(_music_bus, "Master")
	load_game()
	apply_audio()


func _notification(what: int) -> void:
	# Android can kill a backgrounded app without warning: save on the way out.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# --- Progress ----------------------------------------------------------------

## Back to the start of the level (keeps level, XP and spells).
func reset() -> void:
	checkpoint = 0


## Wipe everything except settings.
func new_game() -> void:
	quests = {}
	bounty = {}
	bounties_done = 0
	petals = 0
	potions = 0
	potion_max = 0
	region = "moonfall"
	checkpoints = {}
	cleared_regions = []
	best_times = {}
	shop_stock = []
	gold = 0
	inventory = []
	equipped = {}
	checkpoint = 0
	best_time = 0.0
	level = 1
	xp = 0
	skill_points = 0
	kills = 0
	wins = 0
	for s in SPELLS:
		ranks[s] = 0
	has_save = true
	save_game()
	xp_changed.emit(xp, xp_needed(), level)
	ranks_changed.emit()


func cheat(key: String) -> bool:
	return cheats.get(key, false) and Beta.on()


func xp_needed(for_level := -1) -> int:
	var l := level if for_level < 0 else for_level
	return int(round(80.0 * pow(l, 1.5)))


func add_xp(amount: int) -> void:
	xp += amount
	var gained := false
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		skill_points += 1
		gained = true
		leveled_up.emit(level)
		_check_quests()
	xp_changed.emit(xp, xp_needed(), level)
	if gained:
		save_game()


# --- Regions -----------------------------------------------------------------

## Switch region, keeping each region's checkpoint.
func set_region(id: String) -> void:
	checkpoints[region] = checkpoint
	region = id
	checkpoint = int(checkpoints.get(id, 0))


func is_unlocked(id: String) -> bool:
	var i := Regions.ORDER.find(id)
	return i == 0 or (i > 0 and Regions.ORDER[i - 1] in cleared_regions)


## Boss beaten: mark the region, keep the best time, restock the shop.
func record_win(time: float) -> void:
	if not region in cleared_regions:
		cleared_regions.append(region)
	var best := float(best_times.get(region, 0.0))
	if best <= 0.0 or time < best:
		best_times[region] = time
	best_time = float(best_times[region])
	wins += 1
	checkpoint = 0
	restock_shop()
	_check_quests()


func best_time_for(id: String) -> float:
	return float(best_times.get(id, 0.0))


## Item level of drops in the current region.
func drop_ilvl() -> int:
	return maxi(level, Regions.min_ilvl(region))


# --- Quests ------------------------------------------------------------------

func quest_def(id: String) -> Dictionary:
	if id == "bounty":
		return bounty
	return Quests.get_def(id)


func quest_state(id: String) -> String:
	return str(quests.get(id, {}).get("state", ""))


func quest_n(id: String) -> int:
	var def := quest_def(id)
	if def.is_empty():
		return 0
	if def["goal"]["type"] == "petals":
		return mini(petals, Quests.goal_count(def))
	if quest_state(id) in ["ready", "done"]:
		return Quests.goal_count(def)
	return int(quests.get(id, {}).get("n", 0))


func is_available(id: String) -> bool:
	var def := quest_def(id)
	if def.is_empty() or quest_state(id) != "":
		return false
	for r in def.get("requires", []):
		if quest_state(r) != "done":
			return false
	if def.has("unlock") and not is_unlocked(def["unlock"]):
		return false
	return true


func accept_quest(id: String) -> bool:
	if not is_available(id):
		return false
	quests[id] = {"state": "active", "n": 0}
	_check_quests()
	quest_changed.emit()
	save_game()
	return true


## Hand in a finished quest and collect the reward.
func turn_in(id: String) -> bool:
	if quest_state(id) != "ready":
		return false
	var def := quest_def(id)
	var g: Dictionary = def["goal"]
	if g["type"] == "petals":
		petals -= int(g["count"])
	var r: Dictionary = def.get("reward", {})
	if r.has("gold"):
		add_gold(int(r["gold"]))
	if r.has("item"):
		add_item(Loot.generate(maxi(shop_ilvl(), drop_ilvl()), int(r["item"][0]), str(r["item"][1])))
	if r.has("potions"):
		potion_max = maxi(potion_max, int(r["potions"]))
		refill_potions()
	quests[id]["state"] = "done"
	if id == "bounty":
		bounties_done += 1
		quests.erase("bounty")
		bounty = {}
	if r.has("xp"):
		add_xp(int(r["xp"]))
	quest_changed.emit()
	save_game()
	return true


## An enemy died somewhere: count it for kill quests.
func notify_kill(kind: String) -> void:
	for id in quests.keys():
		if quest_state(id) != "active":
			continue
		var g: Dictionary = quest_def(id).get("goal", {})
		if g.get("type", "") == "kill" and (g["kind"] == kind or g["kind"] == "any"):
			quests[id]["n"] = int(quests[id]["n"]) + 1
			var count := int(g["count"])
			var title: String = quest_def(id)["title"]
			if int(quests[id]["n"]) >= count:
				quests[id]["state"] = "ready"
				quest_progress.emit("%s complete! Return to %s" % [title, Quests.NPCS[quest_def(id)["giver"]]["name"]])
				quest_changed.emit()
			else:
				quest_progress.emit("%s  %d/%d" % [title, int(quests[id]["n"]), count])


func add_petal() -> void:
	petals += 1
	_check_quests()
	var text := "Moonpetal (%d)" % petals
	for id in quests:
		var def := quest_def(id)
		if quest_state(id) in ["active", "ready"] and def["goal"]["type"] == "petals":
			text = "%s  %d/%d" % [def["title"], mini(petals, int(def["goal"]["count"])), int(def["goal"]["count"])]
	quest_progress.emit(text)


## Re-check goals that depend on state, not events (bosses, gear, level, petals).
func _check_quests() -> void:
	var changed := false
	for id in quests.keys():
		var st := quest_state(id)
		if st != "active" and not (st == "ready" and quest_def(id)["goal"]["type"] == "petals"):
			continue
		var g: Dictionary = quest_def(id)["goal"]
		var met := false
		match g["type"]:
			"boss":
				met = g["region"] in cleared_regions
			"equip":
				for slot in equipped:
					met = met or int(equipped[slot]["rarity"]) >= int(g["rarity"])
			"level":
				met = level >= int(g["level"])
			"petals":
				met = petals >= int(g["count"])
		if g["type"] == "kill":
			continue
		var new_state := "ready" if met else "active"
		if new_state != st:
			quests[id]["state"] = new_state
			changed = true
			if met:
				quest_progress.emit("%s complete! Return to %s" % [quest_def(id)["title"], Quests.NPCS[quest_def(id)["giver"]]["name"]])
	if changed:
		quest_changed.emit()


## "!" when an NPC has a new quest, "?" when one is ready to hand in.
func npc_marker(npc: String) -> String:
	for id in quests:
		if quest_state(id) == "ready" and quest_def(id).get("giver", "") == npc:
			return "?"
	if next_offer(npc) != "":
		return "!"
	return ""


## Id of the next quest this NPC can offer ("" if none).
func next_offer(npc: String) -> String:
	for def in Quests.for_npc(npc):
		if is_available(def["id"]):
			return def["id"]
	if npc == "pip" and quest_state("bounty") == "":
		var all_done := true
		for def in Quests.for_npc("pip"):
			all_done = all_done and quest_state(def["id"]) == "done"
		if all_done:
			if bounty.is_empty():
				bounty = make_bounty()
			return "bounty"
	return ""


## Quests the witch has taken that are not finished.
func open_quests() -> Array:
	var out := []
	for id in quests:
		if quest_state(id) in ["active", "ready"]:
			out.append(id)
	return out


## One line for the HUD tracker.
func tracked_text() -> String:
	for id in open_quests():
		if quest_state(id) == "ready":
			return "%s: return to %s" % [quest_def(id)["title"], Quests.NPCS[quest_def(id)["giver"]]["name"]]
	for id in open_quests():
		var def := quest_def(id)
		var c := Quests.goal_count(def)
		return ("%s  %d/%d" % [def["title"], quest_n(id), c]) if c > 1 else "%s: %s" % [def["title"], def["desc"]]
	return ""


func make_bounty() -> Dictionary:
	var kinds := [["imp", 12, "Imp"], ["brute", 4, "Brute"]]
	if is_unlocked("ember"):
		kinds.append(["wisp", 6, "Wisp"])
	var k: Array = kinds[randi() % kinds.size()]
	var count := int(k[1]) + bounties_done
	return {"id": "bounty", "giver": "pip", "title": "Bounty: %ss" % k[2],
		"desc": "Defeat %d %ss in any region." % [count, str(k[2]).to_lower()],
		"goal": {"type": "kill", "kind": k[0], "count": count},
		"offer": "The village board has a new bounty! %d %ss. Morwen says I can't go myself, so... you?" % [count, str(k[2]).to_lower()],
		"active": "The bounty's still up. %d %ss!" % [count, str(k[2]).to_lower()],
		"done": "Bounty claimed! I'll pin up another one for you.",
		"reward": {"xp": 60 + 15 * level, "gold": 40 + 10 * level + 20 * cleared_regions.size()}}


# --- Potions -------------------------------------------------------------------

func refill_potions() -> void:
	potions = potion_max
	potions_changed.emit(potions, potion_max)


func use_potion() -> bool:
	if potions <= 0:
		return false
	potions -= 1
	potions_changed.emit(potions, potion_max)
	return true


# --- Shop --------------------------------------------------------------------

const SHOP_SIZE := 6


## Item level the shop stocks: your level, or the best region you've unlocked.
func shop_ilvl() -> int:
	var best := 1
	for id in Regions.ORDER:
		if is_unlocked(id):
			best = maxi(best, Regions.min_ilvl(id))
	return maxi(level, best)


func restock_shop() -> void:
	shop_stock = []
	for i in SHOP_SIZE:
		var rarity := 1 if i < 3 else (2 if i < 5 else Loot.roll_rarity(2))
		shop_stock.append(Loot.generate(shop_ilvl(), rarity, Loot.SLOTS[i % Loot.SLOTS.size()]))


func price(item: Dictionary) -> int:
	return Loot.salvage_value(item) * 4


func reroll_cost() -> int:
	return 20 + 10 * cleared_regions.size()


func reroll_shop() -> bool:
	if gold < reroll_cost():
		return false
	add_gold(-reroll_cost())
	restock_shop()
	save_game()
	return true


func buy(index: int) -> bool:
	if index < 0 or index >= shop_stock.size():
		return false
	var item: Dictionary = shop_stock[index]
	if gold < price(item) or inventory.size() >= INVENTORY_SIZE:
		return false
	add_gold(-price(item))
	shop_stock.remove_at(index)
	inventory.append(item)
	gear_changed.emit()
	save_game()
	return true


func max_health() -> float:
	return 100.0 + 10.0 * (level - 1) + stat("vitality")


func max_mana() -> float:
	return 100.0 + 5.0 * (level - 1) + stat("focus")


# --- Gear --------------------------------------------------------------------

## Total of one stat over worn gear, capped where needed.
func stat(name: String) -> float:
	var total := 0.0
	for slot in equipped:
		total += float(equipped[slot]["stats"].get(name, 0.0))
	if Loot.CAPS.has(name):
		total = minf(total, Loot.CAPS[name])
	return total


func spell_power() -> float:
	return 1.0 + stat("power") / 100.0


func cooldown_mult() -> float:
	return 1.0 - stat("haste") / 100.0


func speed_mult() -> float:
	return 1.0 + stat("swift") / 100.0


func regen_mult() -> float:
	return 1.0 + stat("regen") / 100.0


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


## Put a found item in the bag; if the bag is full it is salvaged for gold.
func add_item(item: Dictionary) -> bool:
	if inventory.size() >= INVENTORY_SIZE:
		add_gold(Loot.salvage_value(item))
		item_found.emit(item, false)
		return false
	inventory.append(item)
	item_found.emit(item, true)
	return true


func find_item(id: int) -> Dictionary:
	for it in inventory:
		if int(it["id"]) == id:
			return it
	return {}


func equip(id: int) -> bool:
	var item := find_item(id)
	if item.is_empty():
		return false
	inventory.erase(item)
	var slot: String = item["slot"]
	if equipped.has(slot):
		inventory.append(equipped[slot])
	equipped[slot] = item
	gear_changed.emit()
	_check_quests()
	save_game()
	return true


func unequip(slot: String) -> bool:
	if not equipped.has(slot) or inventory.size() >= INVENTORY_SIZE:
		return false
	inventory.append(equipped[slot])
	equipped.erase(slot)
	gear_changed.emit()
	save_game()
	return true


func salvage(id: int) -> int:
	var item := find_item(id)
	if item.is_empty():
		return 0
	inventory.erase(item)
	var value := Loot.salvage_value(item)
	add_gold(value)
	gear_changed.emit()
	save_game()
	return value


## Salvage every bag item weaker than what is worn in its slot.
func salvage_weaker() -> int:
	var total := 0
	for item in inventory.duplicate():
		var worn: Dictionary = equipped.get(item["slot"], {})
		if not worn.is_empty() and Loot.score(item) < Loot.score(worn) and int(item["rarity"]) < 3:
			total += salvage(int(item["id"]))
	return total


func rank(spell: String) -> int:
	return int(ranks.get(spell, 0))


func can_upgrade(spell: String) -> bool:
	return skill_points > 0 and rank(spell) < MAX_RANK


func upgrade(spell: String) -> bool:
	if not can_upgrade(spell):
		return false
	ranks[spell] = rank(spell) + 1
	skill_points -= 1
	ranks_changed.emit()
	save_game()
	return true


# --- Settings ----------------------------------------------------------------

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key in ["master", "sfx", "music"]:
		apply_audio()
	settings_changed.emit()


func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings["master"]), 0.0001)))
	AudioServer.set_bus_volume_db(_sfx_bus, linear_to_db(maxf(float(settings["sfx"]), 0.0001)))
	AudioServer.set_bus_volume_db(_music_bus, linear_to_db(maxf(float(settings["music"]), 0.0001)))


## Graphics presets for phones of different strength.
func apply_graphics(viewport: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	var q := int(settings["quality"])
	viewport.scaling_3d_scale = [0.7, 0.85, 1.0][q]
	viewport.msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	if env:
		env.glow_enabled = q >= 1
	if sun:
		sun.shadow_enabled = q >= 1


# --- Save file ---------------------------------------------------------------

func save_game() -> void:
	if not saving_enabled:
		return
	var data := {
		"version": SAVE_VERSION,
		"checkpoint": checkpoint,
		"best_time": best_time,
		"level": level,
		"xp": xp,
		"skill_points": skill_points,
		"ranks": ranks,
		"kills": kills,
		"wins": wins,
		"settings": settings,
		"gold": gold,
		"region": region,
		"checkpoints": checkpoints,
		"cleared_regions": cleared_regions,
		"best_times": best_times,
		"shop_stock": shop_stock,
		"quests": quests,
		"bounty": bounty,
		"bounties_done": bounties_done,
		"petals": petals,
		"potions": potions,
		"potion_max": potion_max,
		"inventory": inventory,
		"equipped": equipped,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data, "\t"))
	has_save = true


func load_game() -> void:
	if not saving_enabled or not FileAccess.file_exists(save_path):
		return
	var text := FileAccess.get_file_as_string(save_path)
	var json := JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting fresh")
		return
	checkpoint = clampi(int(data.get("checkpoint", 0)), 0, 2)
	best_time = float(data.get("best_time", 0.0))
	level = maxi(1, int(data.get("level", 1)))
	xp = maxi(0, int(data.get("xp", 0)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	kills = int(data.get("kills", 0))
	wins = int(data.get("wins", 0))
	var r: Variant = data.get("ranks", {})
	if r is Dictionary:
		for s in SPELLS:
			ranks[s] = clampi(int(r.get(s, 0)), 0, MAX_RANK)
	var st: Variant = data.get("settings", {})
	if st is Dictionary:
		for k in DEFAULT_SETTINGS:
			if st.has(k):
				settings[k] = st[k]
	settings["quality"] = clampi(int(settings["quality"]), 0, 2)
	gold = maxi(0, int(data.get("gold", 0)))
	region = str(data.get("region", "moonfall"))
	if not Regions.DATA.has(region):
		region = "moonfall"
	checkpoints = {}
	var cps: Variant = data.get("checkpoints", {})
	if cps is Dictionary:
		for k in cps:
			if Regions.DATA.has(k):
				checkpoints[k] = clampi(int(cps[k]), 0, 2)
	checkpoints[region] = checkpoint
	cleared_regions = []
	var cr: Variant = data.get("cleared_regions", [])
	if cr is Array:
		for k in cr:
			if Regions.DATA.has(str(k)) and not str(k) in cleared_regions:
				cleared_regions.append(str(k))
	# Saves from before regions existed: a win means Moonfall is cleared.
	if wins > 0 and not "moonfall" in cleared_regions:
		cleared_regions.append("moonfall")
	best_times = {}
	var bt: Variant = data.get("best_times", {})
	if bt is Dictionary:
		for k in bt:
			best_times[str(k)] = float(bt[k])
	if best_time > 0.0 and not best_times.has("moonfall"):
		best_times["moonfall"] = best_time
	quests = {}
	var qs: Variant = data.get("quests", {})
	if qs is Dictionary:
		for id in qs:
			var q: Variant = qs[id]
			if q is Dictionary and str(q.get("state", "")) in ["active", "ready", "done"]:
				quests[str(id)] = {"state": str(q["state"]), "n": int(q.get("n", 0))}
	var b: Variant = data.get("bounty", {})
	bounty = b if b is Dictionary and b.has("goal") else {}
	if bounty.is_empty():
		quests.erase("bounty")
	elif bounty["goal"] is Dictionary:
		bounty["goal"]["count"] = int(bounty["goal"].get("count", 10))
	bounties_done = int(data.get("bounties_done", 0))
	petals = maxi(0, int(data.get("petals", 0)))
	potion_max = clampi(int(data.get("potion_max", 0)), 0, 5)
	potions = clampi(int(data.get("potions", 0)), 0, potion_max)
	shop_stock = []
	var ss: Variant = data.get("shop_stock", [])
	if ss is Array:
		for raw in ss:
			var it := Loot.sanitize(raw)
			if not it.is_empty():
				shop_stock.append(it)
	inventory = []
	var inv: Variant = data.get("inventory", [])
	if inv is Array:
		for raw in inv:
			var it := Loot.sanitize(raw)
			if not it.is_empty() and inventory.size() < INVENTORY_SIZE:
				inventory.append(it)
	equipped = {}
	var eq: Variant = data.get("equipped", {})
	if eq is Dictionary:
		for slot in eq:
			var it := Loot.sanitize(eq[slot])
			if not it.is_empty() and it["slot"] == slot:
				equipped[slot] = it
	has_save = true


## For tests: forget everything without touching the disk.
func wipe_memory() -> void:
	checkpoint = 0
	best_time = 0.0
	level = 1
	xp = 0
	skill_points = 0
	kills = 0
	wins = 0
	for s in SPELLS:
		ranks[s] = 0
	settings = DEFAULT_SETTINGS.duplicate()
	gold = 0
	inventory = []
	equipped = {}
	region = "moonfall"
	checkpoints = {}
	cleared_regions = []
	best_times = {}
	shop_stock = []
	quests = {}
	bounty = {}
	bounties_done = 0
	petals = 0
	potions = 0
	potion_max = 0
	cheats = {}
	has_save = false
