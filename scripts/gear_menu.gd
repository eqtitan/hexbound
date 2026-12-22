extends ColorRect
## Gear screen: what the witch wears, the bag, item details with a comparison
## to the worn piece, and Equip / Unequip / Salvage.

signal closed

var _gold_label: Label
var _totals_label: Label
var _slot_buttons := {}
var _view: SubViewport
var _doll: WitchRig
var _pic: TextureRect
var _grid: GridContainer
var _bag_label: Label
var _name_label: Label
var _desc_label: Label
var _cmp_label: Label
var _equip_btn: Button
var _salvage_btn: Button
## Selected item: {"item": Dictionary, "worn": bool}
var _sel := {}


func _ready() -> void:
	UI.veil(self, 0.72)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(18, 16)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var top := Control.new()
	top.custom_minimum_size.y = 66
	col.add_child(top)
	var head := UI.heading("Gear", 38)
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.add_child(head)
	var purse := UI.counter("gold", "", 24)
	purse.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	purse.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_gold_label = purse.get_child(1)
	top.add_child(purse)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	col.add_child(body)

	# The witch herself, wearing it all, with her four slots beside her.
	var worn := VBoxContainer.new()
	worn.add_theme_constant_override("separation", 6)
	body.add_child(worn)
	var stage := HBoxContainer.new()
	stage.add_theme_constant_override("separation", 4)
	worn.add_child(stage)
	var slots := VBoxContainer.new()
	slots.add_theme_constant_override("separation", 6)
	stage.add_child(slots)
	for slot in Loot.SLOTS:
		var b := UI.item_cell({}, 96)
		b.pressed.connect(func(): _select_worn(slot))
		slots.add_child(b)
		_slot_buttons[slot] = b
	stage.add_child(_mirror())
	_totals_label = UI.label("", 15, UI.COL_DIM)
	_totals_label.custom_minimum_size.x = 300
	worn.add_child(_totals_label)

	# Bag.
	var bag := VBoxContainer.new()
	bag.add_theme_constant_override("separation", 6)
	body.add_child(bag)
	_bag_label = UI.label("", 18, UI.COL_GOLD)
	bag.add_child(_bag_label)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	bag.add_child(_grid)
	var weak := UI.button("Salvage weaker items", 320, 54, 19)
	weak.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	weak.pressed.connect(func():
		var g := GameState.salvage_weaker()
		if g > 0:
			Sfx.play("salvage", 0.03)
		_sel = {}
		_refresh())
	bag.add_child(weak)

	# Details.
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.custom_minimum_size.x = 290
	body.add_child(info)
	_pic = UI.picture(null, Vector2(112, 112))
	info.add_child(_pic)
	_name_label = UI.label("", 21)
	_name_label.add_theme_font_override("font", UI.font_bold())
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.custom_minimum_size.x = 290
	info.add_child(_name_label)
	info.add_child(UI.divider(280))
	_desc_label = UI.label("", 16)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size.x = 290
	info.add_child(_desc_label)
	_cmp_label = UI.label("", 15, UI.COL_DIM)
	_cmp_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cmp_label.custom_minimum_size.x = 290
	info.add_child(_cmp_label)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(fill)
	_equip_btn = UI.button("Equip", 290, 54, 20)
	_equip_btn.pressed.connect(_on_equip)
	info.add_child(_equip_btn)
	_salvage_btn = UI.button("Salvage", 290, 54, 20)
	_salvage_btn.pressed.connect(_on_salvage)
	info.add_child(_salvage_btn)
	var done := UI.button("Done", 290, 54, 20)
	done.pressed.connect(close)
	info.add_child(done)

	GameState.gear_changed.connect(func(): if visible: _refresh())
	GameState.item_found.connect(func(_i, _k): if visible: _refresh())


## A small stage where the witch turns slowly. It is only drawn while the screen is open.
func _mirror() -> Control:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(244, 402)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	frame.add_child(_view)
	return frame


## The witch is built the first time the screen opens, so the game starts faster.
func _build_doll() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("a890d8")
	we.environment.ambient_light_energy = 0.7
	we.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_view.add_child(we)
	for l in [[Vector3(-0.6, 0.6, 0), Color("ffe6d6"), 1.1], [Vector3(-0.3, 3.6, 0), Color("ff3df2"), 1.5]]:
		var light := DirectionalLight3D.new()
		light.rotation = l[0]
		light.light_color = l[1]
		light.light_energy = l[2]
		_view.add_child(light)
	var cam := Camera3D.new()
	cam.fov = 26
	_view.add_child(cam)
	cam.position = Vector3(0, 1.12, 5.3)
	_doll = WitchRig.create()
	_view.add_child(_doll)


func _process(delta: float) -> void:
	if visible and _doll:
		_doll.rotation.y = sin(Time.get_ticks_msec() * 0.0005) * 0.7
		_doll.motion(0.0, false, delta)


func open() -> void:
	_sel = {}
	if _doll == null:
		_build_doll()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_refresh()
	UI.reveal(self)


func close() -> void:
	visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	Sfx.play("close", 0.0)
	GameState.save_game()
	closed.emit()


func _select_worn(slot: String) -> void:
	if GameState.equipped.has(slot):
		_sel = {"item": GameState.equipped[slot], "worn": true}
	else:
		_sel = {}
	_refresh()


func _select_bag(item: Dictionary) -> void:
	_sel = {"item": item, "worn": false}
	_refresh()


func _on_equip() -> void:
	if _sel.is_empty():
		return
	var item: Dictionary = _sel["item"]
	if _sel["worn"]:
		GameState.unequip(item["slot"])
		_sel = {"item": item, "worn": false}
	else:
		GameState.equip(int(item["id"]))
		_sel = {"item": item, "worn": true}
	Sfx.play("equip", 0.03)
	_refresh()


func _on_salvage() -> void:
	if _sel.is_empty() or _sel["worn"]:
		return
	GameState.salvage(int(_sel["item"]["id"]))
	Sfx.play("salvage", 0.03)
	_sel = {}
	_refresh()


func _refresh() -> void:
	_gold_label.text = str(GameState.gold)
	for slot in Loot.SLOTS:
		var b: Button = _slot_buttons[slot]
		var item: Dictionary = GameState.equipped.get(slot, {})
		UI.dress_cell(b, item, not _sel.is_empty() and _sel["worn"] and _sel["item"] == item, "item_%s_0" % slot)
	if _doll:
		var gem := func(slot: String, plain: Color) -> Color:
			return Loot.color(GameState.equipped[slot]) if GameState.equipped.has(slot) else plain
		_doll.set_gear(gem.call("staff", UI.COL_PINK), gem.call("hat", UI.COL_PINK), gem.call("robe", UI.COL_PINK))
	var totals := []
	for s in Loot.STATS:
		var v := GameState.stat(s)
		if v > 0.0:
			totals.append(Loot.stat_line(s, v))
	_totals_label.text = "\n".join(totals) if not totals.is_empty() else "No bonuses yet"

	_bag_label.text = "Bag  %d / %d" % [GameState.inventory.size(), GameState.INVENTORY_SIZE]
	for c in _grid.get_children():
		c.queue_free()
	for i in GameState.INVENTORY_SIZE:
		var item: Dictionary = GameState.inventory[i] if i < GameState.inventory.size() else {}
		var b := UI.item_cell(item, 84, not _sel.is_empty() and not _sel["worn"] and _sel["item"] == item)
		if item.is_empty():
			b.disabled = true
		else:
			if Loot.score(item) > Loot.score(GameState.equipped.get(item["slot"], {})):
				UI.upgrade_mark(b)
			b.pressed.connect(func(): _select_bag(item))
		_grid.add_child(b)

	if _sel.is_empty():
		_pic.texture = UI.icon("gear")
		_pic.modulate = Color(1, 1, 1, 0.35)
		_name_label.text = "Tap an item"
		_name_label.add_theme_color_override("font_color", UI.COL_DIM)
		_desc_label.text = "Enemies drop gear. Better pieces glow cyan, pink or orange."
		_cmp_label.text = ""
		_equip_btn.disabled = true
		_salvage_btn.disabled = true
		_equip_btn.text = "Equip"
		_salvage_btn.text = "Salvage"
		return
	var it: Dictionary = _sel["item"]
	_pic.texture = UI.item_icon(it)
	_pic.modulate = Color.WHITE
	_name_label.text = it["name"]
	_name_label.add_theme_color_override("font_color", Loot.color(it))
	_desc_label.text = Loot.describe(it)
	_equip_btn.disabled = _sel["worn"] and GameState.inventory.size() >= GameState.INVENTORY_SIZE
	_equip_btn.text = "Take off" if _sel["worn"] else "Equip"
	_salvage_btn.disabled = _sel["worn"]
	_salvage_btn.text = "Salvage  +%d gold" % Loot.salvage_value(it)
	_cmp_label.text = "" if _sel["worn"] else compare_text(it)


static func compare_text(item: Dictionary) -> String:
	var worn: Dictionary = GameState.equipped.get(item["slot"], {})
	if worn.is_empty():
		return "Nothing worn in this slot."
	var lines := ["Compared with %s:" % worn["name"]]
	var keys := {}
	for s in item["stats"]:
		keys[s] = true
	for s in worn["stats"]:
		keys[s] = true
	for s in keys:
		var diff: float = float(item["stats"].get(s, 0.0)) - float(worn["stats"].get(s, 0.0))
		if absf(diff) >= 1.0:
			lines.append(("better: " if diff > 0 else "worse: ") + Loot.stat_line(s, absf(diff)).substr(1))
	return "\n".join(lines)

