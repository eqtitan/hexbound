extends ColorRect
## Mirelle's shop in Hexhaven: six items for sale, restocked after each boss
## win or for a small fee. Sell gear from the Gear screen (Salvage).

signal closed

var _gold_label: Label
var _list: VBoxContainer
var _name_label: Label
var _desc_label: Label
var _cmp_label: Label
var _buy_btn: Button
var _reroll_btn: Button
var _sel := -1
var _pic: TextureRect
const GearMenu := preload("res://scripts/gear_menu.gd")


func _ready() -> void:
	# Mirelle stays in view on the left; the wares are laid out on the right.
	color = Color(0.04, 0.01, 0.1, 0.25)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var side := CenterContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.anchor_left = 0.36
	add_child(side)
	var panel := UI.panel(18, 16)
	side.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	var t := UI.title("Mirelle's Curios", 36)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var purse := UI.counter("gold", "", 24)
	_gold_label = purse.get_child(1)
	top.add_child(purse)
	col.add_child(UI.label("\"Fresh from the covens. No refunds, dearie.\"", 16, UI.COL_DIM))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	col.add_child(body)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	_list.custom_minimum_size.x = 396
	body.add_child(_list)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.custom_minimum_size = Vector2(290, 420)
	body.add_child(info)
	_pic = UI.picture(null, Vector2(104, 104))
	info.add_child(_pic)
	_name_label = UI.label("", 21)
	_name_label.add_theme_font_override("font", UI.font_bold())
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(_name_label)
	info.add_child(UI.divider(280))
	_desc_label = UI.label("", 16)
	info.add_child(_desc_label)
	_cmp_label = UI.label("", 15, UI.COL_DIM)
	info.add_child(_cmp_label)
	for l in [_name_label, _desc_label, _cmp_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 296
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(fill)
	_buy_btn = UI.button("Buy", 296, 58, 21)
	_buy_btn.pressed.connect(_on_buy)
	info.add_child(_buy_btn)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	col.add_child(bottom)
	_reroll_btn = UI.button("", 330, 54, 19)
	_reroll_btn.pressed.connect(func():
		if GameState.reroll_shop():
			Sfx.play("buy", 0.02)
			_sel = -1
			_refresh())
	bottom.add_child(_reroll_btn)
	var done := UI.button("Done", 220, 54, 20)
	done.pressed.connect(close)
	bottom.add_child(done)


func open() -> void:
	if GameState.shop_stock.is_empty():
		GameState.restock_shop()
	_sel = -1
	_refresh()
	UI.reveal(self)


func close() -> void:
	visible = false
	Sfx.play("close", 0.0)
	GameState.save_game()
	closed.emit()


func _on_buy() -> void:
	if GameState.buy(_sel):
		Sfx.play("buy", 0.02)
		_sel = -1
	else:
		Sfx.play("denied", 0.0)
	_refresh()


func _refresh() -> void:
	_gold_label.text = str(GameState.gold)
	_reroll_btn.text = "New stock  (%d gold)" % GameState.reroll_cost()
	_reroll_btn.disabled = GameState.gold < GameState.reroll_cost()
	for c in _list.get_children():
		c.queue_free()
	for i in GameState.shop_stock.size():
		var item: Dictionary = GameState.shop_stock[i]
		_list.add_child(_ware(item, i))
	if GameState.shop_stock.is_empty():
		_list.add_child(UI.label("Sold out. Come back after your next victory.", 18, UI.COL_DIM))

	if _sel < 0 or _sel >= GameState.shop_stock.size():
		_pic.texture = UI.icon("gold")
		_pic.modulate = Color(1, 1, 1, 0.4)
		_name_label.text = "Pick something"
		_name_label.add_theme_color_override("font_color", UI.COL_DIM)
		_desc_label.text = "Stock improves as you unlock new regions. Sell old gear with Salvage on the Gear screen."
		_cmp_label.text = ""
		_buy_btn.disabled = true
		_buy_btn.text = "Buy"
		return
	var it: Dictionary = GameState.shop_stock[_sel]
	_pic.texture = UI.item_icon(it)
	_pic.modulate = Color.WHITE
	_name_label.text = it["name"]
	_name_label.add_theme_color_override("font_color", Loot.color(it))
	_desc_label.text = Loot.describe(it)
	_cmp_label.text = GearMenu.compare_text(it)
	var p := GameState.price(it)
	var full := GameState.inventory.size() >= GameState.INVENTORY_SIZE
	_buy_btn.disabled = GameState.gold < p or full
	_buy_btn.text = "Bag full" if full else ("Buy for %d gold" % p if GameState.gold >= p else "Need %d gold" % p)



## One row of the shop: picture, name and price.
func _ware(item: Dictionary, i: int) -> Button:
	var c := Loot.color(item)
	var b := Button.new()
	b.custom_minimum_size = Vector2(396, 66)
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, UI.box("slot_sel" if i == _sel else "slot", 22, 6, Color(c, 1.0 if i == _sel else 0.8)))
	b.pressed.connect(func():
		Sfx.play("tab", 0.0)
		_sel = i
		_refresh())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	row.offset_right = -18
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	b.add_child(row)
	row.add_child(UI.picture(UI.item_icon(item), Vector2(54, 52)))
	var n := UI.label(item["name"], 18, c)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(n)
	var price := UI.counter("gold", str(GameState.price(item)), 19, UI.COL_GOLD if GameState.gold >= GameState.price(item) else Color("ff7a8a"))
	row.add_child(price)
	return b
