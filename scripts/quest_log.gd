extends ColorRect
## Quest log: every quest the witch has taken, with progress.

signal closed

var _list: VBoxContainer
var _footer: Label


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
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size.x = 720
	panel.add_child(col)
	col.add_child(UI.heading("Quests", 44))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	col.add_child(_list)
	_footer = UI.label("", 16, UI.COL_DIM)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_footer)
	var back := UI.button("Back", 240)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	col.add_child(back)


func open() -> void:
	_refresh()
	UI.reveal(self)


func close() -> void:
	visible = false
	Sfx.play("close", 0.0)
	closed.emit()


func _refresh() -> void:
	for c in _list.get_children():
		c.free()
	var open := GameState.open_quests()
	if open.is_empty():
		_list.add_child(UI.label("No quests right now. Look for ! over villagers in Hexhaven.", 20, UI.COL_DIM))
	for id in open:
		var def := GameState.quest_def(id)
		var ready := GameState.quest_state(id) == "ready"
		var who: String = Quests.NPCS[def["giver"]]["name"]
		var card := UI.panel(18, 9, true)
		_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)
		row.add_child(UI.picture(UI.icon("moon" if ready else "quest"), Vector2(56, 56)))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		row.add_child(box)
		var head := UI.label(def["title"] + ("  ·  done, return to %s" % who if ready else "  ·  %s" % who), 21,
				UI.COL_CYAN if ready else UI.COL_GOLD)
		head.add_theme_font_override("font", UI.font_bold())
		box.add_child(head)
		var c := Quests.goal_count(def)
		var prog := "  %d/%d" % [GameState.quest_n(id), c] if c > 1 else ""
		var desc := UI.label(def["desc"] + prog, 17)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 620
		box.add_child(desc)
		box.add_child(UI.label("Reward: " + Quests.reward_text(def), 15, UI.COL_DIM))
	var done := 0
	for id in GameState.quests:
		if GameState.quest_state(id) == "done":
			done += 1
	done += GameState.bounties_done
	_footer.text = "Completed: %d   ·   Moonpetals: %d   ·   Healing tonics: %d/%d" % [done, GameState.petals, GameState.potions, GameState.potion_max]
