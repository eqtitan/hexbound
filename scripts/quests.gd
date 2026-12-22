class_name Quests
## Quest definitions. Progress lives in GameState.quests.
## goal types:
##   kill:   {"kind": "imp"/"brute"/"wisp"/"any", "count": n}
##   boss:   {"region": id}           beat that region's boss
##   petals: {"count": n}             hand in Moonpetals (they are used up)
##   equip:  {"rarity": r}            wear an item of rarity r or better
##   level:  {"level": n}             reach a witch level
## reward: {"xp", "gold", "item": [rarity, slot], "potions": max potion charges}

const NPCS := {
	"morwen": {"name": "Elder Morwen", "pal": {"robe": Color("4a2d7a"), "robe_dark": Color("1a0f33"), "trim": Color("3de1ff"), "hair": Color("f4ecff")},
		"idle": ["The covens have stood for nine hundred years, child. They will stand a while longer.",
			"Your magic grows stronger. I can feel it from here.",
			"Mind the wisps. Clever little things, and spiteful."]},
	"pip": {"name": "Pip", "pal": {"robe": Color("2fbf71"), "robe_dark": Color("1d6b45"), "trim": Color("ff9f1c"), "hair": Color("ff7a3d")},
		"idle": ["I've read every book in the library. Twice! Well, most of them. Some of them.",
			"One day I'll cast a Hex Chain that jumps TEN times. You'll see.",
			"Did you know imps can't swim? I didn't either, until yesterday."]},
	"mirelle": {"name": "Mirelle", "pal": {"robe": Color("7a1fa2"), "robe_dark": Color("3d1a78"), "trim": Color("ff9f1c"), "hair": Color("e6dcff")},
		"idle": ["Business is booming, dearie. Warlocks are good for trade.",
			"Everything's for sale. Except my hat. Don't ask about the hat."]},
}

const LIST := [
	# --- Story: Elder Morwen ---
	{"id": "story1", "giver": "morwen", "title": "The Hollow Moon",
		"desc": "Defeat the Hollow Warlock in Moonfall Hollow.",
		"goal": {"type": "boss", "region": "moonfall"},
		"offer": "So you're the witch the moon chose. Good. A warlock has nested in Moonfall Hollow and his imps are spilling into our woods. Step through the first portal and end him.",
		"active": "The Hollow Warlock still haunts Moonfall Hollow. The portal is just north of the fountain.",
		"done": "You did it! The moon shines clean over the Hollow again. But that warlock carried a sigil I haven't seen in a hundred years. Take this staff. You'll need it.",
		"reward": {"xp": 150, "gold": 100, "item": [1, "staff"]}},
	{"id": "story2", "giver": "morwen", "title": "Embers of Betrayal", "requires": ["story1"],
		"desc": "Defeat the Bog Hag in Ember Marsh.",
		"goal": {"type": "boss", "region": "ember"},
		"offer": "The sigil belongs to the Bog Hag of Ember Marsh. She was one of us once. Now she feeds the warlocks fire and secrets. Go to the marsh, and do not let her pools catch you.",
		"active": "The Bog Hag waits in Ember Marsh. Keep moving when the ground glows green.",
		"done": "So she's gone. I'm sorry it came to that. She was my friend once. Before she died she named their master: the Frost Warlock of Frostspire. Wear this robe; the cold up there bites.",
		"reward": {"xp": 300, "gold": 200, "item": [2, "robe"]}},
	{"id": "story3", "giver": "morwen", "title": "Heart of Winter", "requires": ["story2"],
		"desc": "Defeat the Frost Warlock in Frostspire.",
		"goal": {"type": "boss", "region": "frost"},
		"offer": "The Frost Warlock means to freeze every coven's heart and rule what's left. Frostspire is the last portal. His ice slows the body, so dodge early and keep your mana up. Come back to me alive.",
		"active": "The Frost Warlock sits on his Frozen Throne in Frostspire.",
		"done": "It's over. Hexbound no more: the covens are free. You've earned this. It belonged to the first witch of Hexhaven, and now it's yours. Rest, then hunt what's left out there.",
		"reward": {"xp": 600, "gold": 500, "item": [3, "charm"]}},
	# --- Side quests: Pip ---
	{"id": "pip1", "giver": "pip", "title": "Imp Trouble",
		"desc": "Defeat 15 imps anywhere.",
		"goal": {"type": "kill", "kind": "imp", "count": 15},
		"offer": "Hi! I'm Pip, Morwen's apprentice. The imps keep eating my homework. Literally! Could you thin them out? Fifteen should teach them a lesson.",
		"active": "Still imps everywhere. My homework isn't safe!",
		"done": "Fifteen! You're amazing. Here, I saved up some gold. And I'll tell everyone you did it.",
		"reward": {"xp": 80, "gold": 60}},
	{"id": "pip2", "giver": "pip", "title": "Rock Breaker", "requires": ["pip1"],
		"desc": "Defeat 4 brutes.",
		"goal": {"type": "kill", "kind": "brute", "count": 4},
		"offer": "The brutes are made of old rune-stone. If you break four, I can study the pieces! Please?",
		"active": "Four brutes, please! For science!",
		"done": "These runes are incredible! I made you a hat from the notes. It's, um, mostly a hat.",
		"reward": {"xp": 120, "gold": 80, "item": [1, "hat"]}},
	{"id": "pip3", "giver": "pip", "title": "Wisp Hunt", "requires": ["pip2"], "unlock": "ember",
		"desc": "Defeat 8 wisps in Ember Marsh or Frostspire.",
		"goal": {"type": "kill", "kind": "wisp", "count": 8},
		"offer": "Wisps! Little fire spirits that throw fireballs! Morwen says they're dangerous. Can you get eight? From a safe distance?",
		"active": "Eight wisps. They hide in the marsh. Watch out for their fireballs!",
		"done": "Eight wisps! I'm going to write a book about you. Chapter one: the time you didn't get set on fire.",
		"reward": {"xp": 200, "gold": 150, "item": [2, "charm"]}},
	{"id": "pip4", "giver": "pip", "title": "Dress for Success", "requires": ["pip1"],
		"desc": "Wear a Rare (pink) item or better.",
		"goal": {"type": "equip", "rarity": 2},
		"offer": "Morwen says a proper witch should look the part. Find something rare. Pink glow, you know? Then show me!",
		"active": "Rare items glow pink. Bosses always drop one!",
		"done": "Ooh, shiny! Now you look like a real hero. Here's a little something for your next outfit.",
		"reward": {"xp": 100, "gold": 120}},
	# --- Errands: Mirelle ---
	{"id": "mirelle1", "giver": "mirelle", "title": "Petals for a Tonic",
		"desc": "Bring Mirelle 5 Moonpetals. They glow on the ground in every region.",
		"goal": {"type": "petals", "count": 5},
		"offer": "You look like someone who gets hurt a lot, dearie. Bring me five Moonpetals (those little glowing flowers out in the wilds) and I'll brew you a healing tonic. Free refills, every time you come home.",
		"active": "Five Moonpetals. Look along the edges of each area, they like to hide.",
		"done": "Lovely, fresh ones. There: two healing tonics, refilled whenever you're back in Hexhaven. Tap the Potion button when things get hairy.",
		"reward": {"xp": 100, "potions": 2}},
	{"id": "mirelle2", "giver": "mirelle", "title": "A Bigger Cauldron", "requires": ["mirelle1"],
		"desc": "Bring Mirelle 10 more Moonpetals.",
		"goal": {"type": "petals", "count": 10},
		"offer": "Business is good and my cauldron is small. Ten more petals and I can brew you a third tonic.",
		"active": "Ten petals for the big cauldron, dearie.",
		"done": "Ten! My, you are thorough. Three tonics per trip from now on.",
		"reward": {"xp": 200, "gold": 100, "potions": 3}},
]


static func get_def(id: String) -> Dictionary:
	for q in LIST:
		if q["id"] == id:
			return q
	return {}


static func for_npc(npc: String) -> Array:
	return LIST.filter(func(q): return q["giver"] == npc)


static func goal_count(def: Dictionary) -> int:
	var g: Dictionary = def["goal"]
	match g["type"]:
		"kill", "petals":
			return int(g["count"])
		_:
			return 1


static func reward_text(def: Dictionary) -> String:
	var r: Dictionary = def.get("reward", {})
	var parts := []
	if r.has("xp"):
		parts.append("%d XP" % r["xp"])
	if r.has("gold"):
		parts.append("%d gold" % r["gold"])
	if r.has("item"):
		parts.append("a %s %s" % [Loot.RARITY_NAMES[r["item"][0]], Loot.SLOT_NAMES[r["item"][1]]])
	if r.has("potions"):
		parts.append("%d healing tonics" % r["potions"])
	return ", ".join(parts)
