extends ColorRect
## Spellbook overlay: spend skill points (one per witch level) on spell ranks.

signal closed

var _points_label: Label
var _level_label: Label
var _rows := {}

const ICONS := {"firebolt": "fire", "nova": "nova", "chain": "chain"}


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
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	col.add_child(UI.heading("Spellbook", 44))
	_level_label = UI.label("", 20, UI.COL_DIM)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_level_label)
	_points_label = UI.label("", 22, UI.COL_ORANGE)
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_points_label)

	for spell in GameState.SPELLS:
		var info: Dictionary = GameState.SPELL_INFO[spell]
		var card := UI.panel(18, 2, true)
		col.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		card.add_child(row)
		var medal := UI.picture(UI.tex("round"), Vector2(84, 84))
		var pic := UI.picture(UI.icon(ICONS[spell]), Vector2.ZERO)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
		medal.add_child(pic)
		row.add_child(medal)
		var text := VBoxContainer.new()
		text.custom_minimum_size.x = 400
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_theme_constant_override("separation", 0)
		var name_l := UI.label(info["name"], 23, UI.COL_GOLD)
		name_l.add_theme_font_override("font", UI.font_bold())
		text.add_child(name_l)
		text.add_child(UI.label(info["desc"], 16, UI.COL_DIM))
		row.add_child(text)
		var gems := HBoxContainer.new()
		gems.custom_minimum_size.x = 150
		row.add_child(gems)
		var up := UI.button("Learn", 150, 58, 20)
		up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		up.pressed.connect(func(): _upgrade(spell))
		row.add_child(up)
		_rows[spell] = {"gems": gems, "button": up}

	var done := UI.button("Done")
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	col.add_child(done)
	GameState.ranks_changed.connect(_refresh)
	GameState.leveled_up.connect(func(_l): _refresh())


func _upgrade(spell: String) -> void:
	if GameState.upgrade(spell):
		Sfx.play("learn", 0.0)


func _refresh() -> void:
	_level_label.text = "Witch level %d" % GameState.level
	var pts := GameState.skill_points
	_points_label.text = "%d skill point%s to spend" % [pts, "" if pts == 1 else "s"] if pts > 0 \
			else "Level up to earn skill points"
	for spell in _rows:
		var r := GameState.rank(spell)
		var gems: HBoxContainer = _rows[spell]["gems"]
		for c in gems.get_children():
			c.queue_free()
		gems.add_child(UI.pips(r, GameState.MAX_RANK, 28))
		_rows[spell]["button"].text = "Mastered" if r >= GameState.MAX_RANK else "Learn"
		_rows[spell]["button"].disabled = not GameState.can_upgrade(spell)


func open() -> void:
	_refresh()
	UI.reveal(self)


func close() -> void:
	visible = false
	Sfx.play("close", 0.0)
	closed.emit()
