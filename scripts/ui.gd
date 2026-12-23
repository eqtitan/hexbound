class_name UI
## The look of every menu: violet glass, gold edges and gothic lettering.
## Frames and icons are painted by tools/ui_art; gear icons come from tools/render_icons.gd.

const COL_PANEL := Color(0.1, 0.06, 0.2, 0.97)
const COL_TEXT := Color("f4ecff")
const COL_DIM := Color("b9a6e0")
const COL_CYAN := Color("3de1ff")
const COL_PINK := Color("ff3df2")
const COL_ORANGE := Color("ff9f1c")
const COL_GOLD := Color("f2cf8a")
const COL_DEEP := Color("1a0f33")
const COL_TRACK := Color(1, 1, 1, 0.12)
## The lettering is small for its size, so sizes given in the menus are scaled up.
const TYPE_SCALE := 1.12

static var _tex := {}
static var _boxes := {}
static var _display: FontVariation


# --- Art -----------------------------------------------------------------------

static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://ui/%s.png" % name)
	return _tex[name]


static func icon(name: String) -> Texture2D:
	return tex("ic_" + name)


## The rendered picture of a piece of gear.
static func item_icon(item: Dictionary) -> Texture2D:
	return tex("item_%s_%d" % [item["slot"], int(item["rarity"])])


static func display_font() -> Font:
	if _display == null:
		_display = FontVariation.new()
		_display.base_font = load("res://fonts/GrenzeGotisch.ttf")
		_display.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	return _display


static func font_bold() -> Font:
	return load("res://fonts/bold.tres")


## A frame that stretches without bending its corners.
static func box(name: String, margin: float, content: float, tint := Color.WHITE) -> StyleBoxTexture:
	var key := "%s|%s|%s|%s" % [name, margin, content, tint.to_html()]
	if not _boxes.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = tex(name)
		sb.set_texture_margin_all(margin)
		sb.set_content_margin_all(content)
		sb.modulate_color = tint
		_boxes[key] = sb
	return _boxes[key]


# Buttons are pointed at both ends; only their middle stretches sideways.
static func _blade(name: String) -> StyleBoxTexture:
	var key := "blade|" + name
	if not _boxes.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = tex(name)
		sb.texture_margin_left = 44
		sb.texture_margin_right = 44
		sb.content_margin_left = 34
		sb.content_margin_right = 34
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		_boxes[key] = sb
	return _boxes[key]


# --- Parts ---------------------------------------------------------------------

static func panel(_radius := 18, margin := 20, soft := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box("panel_soft", 34, margin + 10) if soft else box("panel", 62, margin + 16))
	return p


static func label(text: String, size := 20, color := COL_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", int(round(size * TYPE_SCALE)))
	l.add_theme_constant_override("line_spacing", -1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Outlined text for use straight over the game world.
static func floating(text: String, size := 18, color := COL_TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_color_override("font_outline_color", Color(COL_DEEP, 0.95))
	l.add_theme_constant_override("outline_size", 7)
	return l


static func title(text: String, size := 52) -> Label:
	var l := label(text, size, COL_GOLD)
	l.add_theme_font_override("font", display_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", COL_DEEP)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_shadow_color", Color(COL_PINK, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 22)
	return l


## A heading with its ornament underneath.
static func heading(text: String, size := 40) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.add_child(title(text, size))
	v.add_child(divider())
	return v


static func divider(width := 420.0) -> TextureRect:
	var d := picture(tex("divider"), Vector2(width, width / 16.0))
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return d


static func picture(t: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, width := 280, height := 64, font := 24, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.add_theme_font_override("font", font_bold())
	b.add_theme_font_size_override("font_size", int(round(font * 1.06)))
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _blade("btn_" + state))
	b.add_theme_stylebox_override("focus", _blade("btn_hover"))
	b.add_theme_stylebox_override("hover_pressed", _blade("btn_pressed"))
	_ink(b)
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(height * 0.62))
		b.add_theme_constant_override("h_separation", 12)
	b.pressed.connect(func(): Sfx.play("click", 0.0))
	return b


static func _ink(b: Button) -> void:
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, COL_TEXT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(COL_TEXT, 0.4))
	b.add_theme_color_override("font_outline_color", Color(COL_DEEP, 0.85))
	b.add_theme_constant_override("outline_size", 4)


## A toggle that stays lit in cyan while it is picked.
static func toggle(text: String, width := 130, height := 52, font := 20) -> Button:
	var b := button(text, width, height, font)
	b.toggle_mode = true
	b.add_theme_stylebox_override("pressed", _blade("btn_selected"))
	b.add_theme_stylebox_override("hover_pressed", _blade("btn_selected"))
	return b


## A round gold-rimmed button with a picture on it.
static func round_button(icon_name: String, size := 60) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	for state in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, box("round", 0, size * 0.27))
	b.add_theme_stylebox_override("pressed", box("round_on", 0, size * 0.27))
	b.icon = icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func(): Sfx.play("click", 0.0))
	return b


## A square cell for one piece of gear (or an empty one), edged in its rarity colour.
static func item_cell(item: Dictionary, size := 74, selected := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	dress_cell(b, item, selected)
	b.pressed.connect(func(): Sfx.play("tab", 0.0))
	return b


static func dress_cell(b: Button, item: Dictionary, selected := false, empty_icon := "") -> void:
	var size := b.custom_minimum_size.x
	var c := Loot.color(item) if not item.is_empty() else Color(0.55, 0.45, 0.75, 0.55)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, box("slot_sel" if selected else "slot", 22, size * 0.12, c))
	for old in b.get_children():
		old.queue_free()
	if item.is_empty() and empty_icon == "":
		return
	var pic := picture(item_icon(item) if not item.is_empty() else tex(empty_icon), Vector2.ZERO)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(size * 0.12))
	if item.is_empty():
		pic.modulate = Color(0.35, 0.25, 0.55, 0.45)
	b.add_child(pic)


## Small sign in the corner of a cell: this piece beats what is worn.
static func upgrade_mark(b: Button) -> void:
	var m := picture(icon("jump"), Vector2(26, 26))
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	m.modulate = Color("8affb0")
	b.add_child(m)


static func bar(color: Color, width := 200.0, height := 14.0) -> OrnateBar:
	return OrnateBar.make(color, width, height)


## A row of small gems, lit up to `lit`.
static func pips(lit: int, total: int, size := 26) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in total:
		row.add_child(picture(icon("pip_on" if i < lit else "pip_off"), Vector2(size, size)))
	return row


## A picture and a number, such as the gold count. The label is the second child.
static func counter(icon_name: String, text: String, size := 22, color := COL_GOLD) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture(icon(icon_name), Vector2(size * 1.35, size * 1.35)))
	var l := floating(text, size, color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


## A labelled slider row. Big grabber so it is easy to drag on a phone.
static func slider(text: String, min_v: float, max_v: float, step: float, value: float, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := label(text, 21)
	l.custom_minimum_size.x = 230
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(340, 48)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := box("bar_frame", 14, 0).duplicate()
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	var fill := box("bar_fill", 14, 0, COL_PINK).duplicate()
	fill.content_margin_top = 9
	fill.content_margin_bottom = 9
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", tex("knob_small"))
	s.add_theme_icon_override("grabber_highlight", tex("knob_small"))
	row.add_child(s)
	var val := label("", 20, COL_GOLD)
	val.custom_minimum_size.x = 64
	row.add_child(val)
	var show := func(v: float):
		val.text = "%d%%" % int(round(v * 100.0)) if max_v <= 2.0 else str(v)
	show.call(value)
	s.value_changed.connect(func(v):
		show.call(v)
		on_change.call(v))
	s.gui_input.connect(_slide_by_finger.bind(s))
	return row


## Godot's own slider only follows a mouse, and the game keeps fingers and mouse apart
## (emulate_mouse_from_touch is off), so fingers are handled here.
static func _slide_by_finger(event: InputEvent, s: HSlider) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null and not event is InputEventScreenDrag:
		return
	if touch and not touch.pressed:
		Sfx.play("click", 0.0) # lets the new volume be heard
	else:
		var knob := float(s.get_theme_icon("grabber").get_width())
		s.ratio = clampf((event.position.x - knob * 0.5) / maxf(s.size.x - knob, 1.0), 0.0, 1.0)
	s.accept_event()


## Row of toggle buttons where one is picked (e.g. Low / Medium / High).
static func choice(text: String, options: Array, picked: int, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := label(text, 21)
	l.custom_minimum_size.x = 230
	row.add_child(l)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := toggle(options[i], 138, 52, 19)
		b.button_group = group
		b.button_pressed = i == picked
		b.pressed.connect(func(): on_pick.call(i))
		row.add_child(b)
	return row


# --- Screens -------------------------------------------------------------------

## Turns a full-screen ColorRect into dark glass over the game.
static func veil(r: ColorRect, dim := 0.62) -> void:
	r.color = Color.WHITE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/veil.gdshader")
	m.set_shader_parameter("dim", dim)
	r.material = m


## Full-screen dimmer with a centred column; returns the shade (hide/show it).
static func overlay(parent: Control) -> ColorRect:
	var shade := ColorRect.new()
	veil(shade)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	return shade


## Shows a screen with a short fade and a sound. Closing is instant.
static func reveal(c: Control, sound := "open") -> void:
	c.visible = true
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.16)
	if sound != "":
		Sfx.play(sound, 0.0)
