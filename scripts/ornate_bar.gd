class_name OrnateBar
extends Control
## A gold-edged bar for health, mana and experience. It slides to its new value,
## and a pale trail shows how much was just lost.

var max_value := 100.0
var value := 100.0:
	set(v):
		if v < value - 0.01:
			_hold = 0.35
			_flash = 1.0
		value = v
		queue_redraw()
var color := Color.WHITE
var show_numbers := false
var framed := true
## Room the fill keeps from the edge of the bar, when the frame is drawn elsewhere.
var _shown := -1.0
var _trail := -1.0
var _hold := 0.0
var _flash := 0.0


static func make(col: Color, width: float, height: float, numbers := false) -> OrnateBar:
	var b := OrnateBar.new()
	b.color = col
	b.show_numbers = numbers
	b.custom_minimum_size = Vector2(width, height)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func share() -> float:
	return clampf(value / maxf(max_value, 0.001), 0.0, 1.0)


func _process(delta: float) -> void:
	var want := share()
	if _shown < 0.0:
		_shown = want
		_trail = want
	elif is_equal_approx(_shown, want) and is_equal_approx(_trail, want) and _flash <= 0.0:
		return
	_shown = lerpf(_shown, want, minf(1.0, delta * 16.0))
	if absf(_shown - want) < 0.002:
		_shown = want
	_hold -= delta
	if _trail < _shown:
		_trail = _shown
	elif _hold <= 0.0:
		_trail = maxf(_shown, move_toward(_trail, _shown, delta * 0.7))
	_flash = maxf(0.0, _flash - delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if framed:
		draw_style_box(UI.box("bar_frame", 14, 0), box)
	if _trail > _shown + 0.002:
		_fill(_trail, Color(1.0, 0.85, 0.75, 0.75))
	_fill(maxf(_shown, 0.0), color.lerp(Color.WHITE, _flash * 0.55))
	if show_numbers:
		var fs := int(size.y * 0.72)
		var txt := "%d / %d" % [ceili(value), roundi(max_value)]
		var f := UI.font_bold()
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((size.x - w) / 2.0, size.y * 0.5 + fs * 0.33)
		draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.04, 0.01, 0.1, 0.9))
		draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.COL_TEXT)


## Draws part of the bar's fill, cut off cleanly at the given share.
func _fill(part: float, col: Color) -> void:
	if part <= 0.004:
		return
	var t := UI.tex("bar_fill")
	var k := size.y / t.get_height()        # one scale for the pointed ends
	var cap := 20.0 * k
	var tw := float(t.get_width())
	var th := float(t.get_height())
	var end := lerpf(size.y * 0.15, size.x - size.y * 0.15, part)
	for seg in [[0.0, cap, 0.0, 20.0], [cap, size.x - cap, 20.0, tw - 20.0], [size.x - cap, size.x, tw - 20.0, tw]]:
		var a: float = seg[0]
		var b: float = minf(seg[1], end)
		if b <= a:
			break
		var u: float = lerpf(seg[2], seg[3], (b - a) / (float(seg[1]) - a))
		draw_texture_rect_region(t, Rect2(a, 0, b - a, size.y), Rect2(seg[2], 0, u - float(seg[2]), th), col)
	if part < 0.995: # a bright edge where the bar ends
		draw_rect(Rect2(end - 2.0, size.y * 0.24, 2.0, size.y * 0.52), Color(1, 1, 1, 0.65))
