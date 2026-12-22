extends ColorRect
## Admin menu for beta testers: cheats and shortcuts to any part of the game.
## Never shipped to the public (see beta.gd). Switches last until the game is
## closed. The save from before the first cheat is kept so it can be put back.

signal closed

const BACKUP := "user://save_before_cheats.json"
const LEVEL_SCENE := "res://main.tscn"
const VILLAGE_SCENE := "res://village.tscn"
const SWITCHES := [
	["god", "Can't be hurt"], ["onehit", "One-hit kills"], ["mana", "Endless mana"],
	["cooldowns", "No cooldowns"], ["speed", "Double speed"], ["fps", "Show frame rate"],
]
const AREAS := ["Start", "Area 2", "Boss"]

var hud: CanvasLayer
var _note: Label
var _restore: Button


func _ready() -> void:
	UI.veil(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	col.add_child(UI.title("Beta admin menu", 34))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 32)
	col.add_child(sides)

	var left := _column(sides, "Cheats")
	var grid := _grid(left, 2)
	for s in SWITCHES:
		var b := UI.toggle(s[1], 220, 54, 18)
		b.button_pressed = GameState.cheat(s[0])
		b.toggled.connect(_on_switch.bind(s[0], s[1]))
		grid.add_child(b)
	left.add_child(UI.label("Give me", 20, UI.COL_CYAN))
	var gifts := _grid(left, 2)
	_add(gifts, "Heal and refill", _heal)
	_add(gifts, "+5 levels", _levels)
	_add(gifts, "Max all spells", _spells)
	_add(gifts, "+1000 gold", _gold)
	_add(gifts, "Legendary gear", _gear)
	_add(gifts, "5 tonics", _tonics)

	var right := _column(sides, "Go to")
	var maps := _grid(right, 3)
	for id in Regions.ORDER:
		for i in AREAS.size():
			var name: String = Regions.get_region(id)["name"]
			_add(maps, "%s\n%s" % [name, AREAS[i]], _go.bind(id, i), 184, 66, 16)
	_add(right, "Hexhaven village", _village, 564)
	right.add_child(UI.label("Progress", 20, UI.COL_CYAN))
	var prog := _grid(right, 2)
	_add(prog, "Open all portals", _unlock, 276)
	_add(prog, "Win this area", _win, 276)
	_restore = _add(right, "Put back my save from before cheating", _put_back, 564)

	_note = UI.label("", 18, UI.COL_ORANGE)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.custom_minimum_size.y = 26
	col.add_child(_note)
	var done := UI.button("Done", 240, 56)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	col.add_child(done)


func open() -> void:
	_note.text = "Only in beta builds. The Play Store version won't have this."
	_restore.disabled = not FileAccess.file_exists(BACKUP)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _column(parent: Control, heading: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 10)
	parent.add_child(c)
	c.add_child(UI.label(heading, 20, UI.COL_CYAN))
	return c


func _grid(parent: Control, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	parent.add_child(g)
	return g


func _add(parent: Control, text: String, action: Callable, width := 220, height := 54, font := 19) -> Button:
	var b := UI.button(text, width, height, font)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Keep one copy of the honest save before anything changes it.
func _keep_save() -> void:
	if GameState.saving_enabled and not FileAccess.file_exists(BACKUP):
		GameState.save_game()
		DirAccess.copy_absolute(GameState.save_path, BACKUP)
	_restore.disabled = not FileAccess.file_exists(BACKUP)


func _done(text: String) -> void:
	_note.text = text
	GameState.save_game()


func _on_switch(on: bool, key: String, text: String) -> void:
	if key != "fps":
		_keep_save()
	GameState.cheats[key] = on
	_note.text = "%s: %s" % [text, "on" if on else "off"]


func _heal() -> void:
	var p: Node = hud.player
	if not p.is_alive():
		_note.text = "Too late, she has fallen"
		return
	p.health = p.max_health
	p.mana = p.max_mana
	p.health_changed.emit(p.health, p.max_health)
	p.mana_changed.emit(p.mana, p.max_mana)
	_note.text = "Health and mana are full"


func _levels() -> void:
	_keep_save()
	for i in 5:
		GameState.add_xp(GameState.xp_needed() - GameState.xp)
	_done("You are level %d" % GameState.level)


func _spells() -> void:
	_keep_save()
	for s in GameState.SPELLS:
		GameState.ranks[s] = GameState.MAX_RANK
	GameState.ranks_changed.emit()
	_done("Every spell is at rank %d" % GameState.MAX_RANK)


func _gold() -> void:
	_keep_save()
	GameState.add_gold(1000)
	_done("You have %d gold" % GameState.gold)


## A full Legendary set, worn at once. What it replaces goes to the bag.
func _gear() -> void:
	_keep_save()
	for slot in Loot.SLOTS:
		var old: Dictionary = GameState.equipped.get(slot, {})
		GameState.equipped[slot] = Loot.generate(GameState.shop_ilvl(), 3, slot)
		if not old.is_empty():
			GameState.add_item(old)
	GameState.gear_changed.emit()
	GameState._check_quests()
	_done("Wearing a full Legendary set")


func _tonics() -> void:
	_keep_save()
	GameState.potion_max = 5
	GameState.refill_potions()
	_done("5 tonics ready")


func _unlock() -> void:
	_keep_save()
	for id in Regions.ORDER.slice(0, -1):
		if not id in GameState.cleared_regions:
			GameState.cleared_regions.append(id)
	GameState._check_quests()
	GameState.quest_changed.emit()
	_done("Every portal is open")
	if not hud.main.has_method("beta_win_area"):
		_leave(VILLAGE_SCENE) # rebuild the village so its portals light up


func _win() -> void:
	if not hud.main.has_method("beta_win_area"):
		_note.text = "Go to a region first"
		return
	_keep_save()
	if hud.main.beta_win_area():
		close()
	else:
		_note.text = "Walk into the next fight first"


func _go(id: String, area: int) -> void:
	_keep_save()
	GameState.set_region(id)
	GameState.checkpoint = area
	GameState.save_game()
	_leave(LEVEL_SCENE)


func _village() -> void:
	GameState.save_game()
	_leave(VILLAGE_SCENE)


func _put_back() -> void:
	if not FileAccess.file_exists(BACKUP):
		return
	DirAccess.copy_absolute(BACKUP, GameState.save_path)
	DirAccess.remove_absolute(BACKUP)
	GameState.cheats = {}
	GameState.load_game()
	_leave(VILLAGE_SCENE)


func _leave(scene: String) -> void:
	close()
	get_tree().paused = false
	Fade.go(scene)
