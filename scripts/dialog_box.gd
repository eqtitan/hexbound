extends ColorRect
## Talk to a Hexhaven NPC: offer, reminder, hand-in, or small talk.
## open(npc, extra_label, extra_action) shows whatever the NPC has to say.

signal closed
## Someone starts to speak, for about this many seconds.
signal spoke(npc: String, seconds: float, mode: String)

const PACE := 46.0 # letters per second

var npc := ""
var quest_id := ""
var mode := ""   # "turn_in", "offer", "active", "idle"
var _name: Label
var _text: Label
var _sub: Label
var _buttons: HBoxContainer
var _extra_label := ""
var _extra_action := Callable()


func _ready() -> void:
	color = Color(0, 0, 0, 0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	# Cinema bars above and below while someone is talking.
	for top in [true, false]:
		var strip := ColorRect.new()
		strip.color = Color(0.02, 0.0, 0.05, 0.92)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			strip.offset_bottom = 46
		else:
			strip.offset_top = -46
		add_child(strip)
	var side := MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	side.anchor_left = 0.37
	side.grow_vertical = Control.GROW_DIRECTION_BEGIN
	side.add_theme_constant_override("margin_right", 44)
	side.add_theme_constant_override("margin_bottom", 26)
	add_child(side)
	var panel := UI.panel(18, 18)
	side.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	_name = UI.title("", 38)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_name)
	var rule := UI.divider(520)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	_text = UI.label("", 20)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(600, 104)
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	col.add_child(_text)
	_sub = UI.label("", 17, UI.COL_CYAN)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sub)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	_buttons.add_theme_constant_override("separation", 10)
	col.add_child(_buttons)


## A tap anywhere shows the whole line at once.
func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_text.visible_ratio = 1.0


func _process(delta: float) -> void:
	if visible and _text.visible_ratio < 1.0:
		_text.visible_ratio = minf(1.0, _text.visible_ratio + delta * PACE / maxf(_text.text.length(), 1.0))


## Show what this NPC has to say right now.
func open(who: String, extra_label := "", extra_action := Callable()) -> void:
	npc = who
	_extra_label = extra_label
	_extra_action = extra_action
	_name.text = Quests.NPCS[npc]["name"]
	for c in _buttons.get_children():
		c.queue_free()
	quest_id = ""
	_sub.text = ""
	# 1. A finished quest to hand in.
	for id in GameState.open_quests():
		if GameState.quest_state(id) == "ready" and GameState.quest_def(id)["giver"] == npc:
			quest_id = id
	if quest_id != "":
		mode = "turn_in"
		var def := GameState.quest_def(quest_id)
		_text.text = def["done"]
		_sub.text = "%s complete. Reward: %s" % [def["title"], Quests.reward_text(def)]
		_add_button("Claim reward", _claim)
	else:
		quest_id = GameState.next_offer(npc)
		if quest_id != "":
			mode = "offer"
			var def := GameState.quest_def(quest_id)
			_text.text = def["offer"]
			_sub.text = "%s: %s  Reward: %s" % [def["title"], def["desc"], Quests.reward_text(def)]
			_add_button("Accept", _accept)
			_add_button("Not now", close)
		else:
			for id in GameState.open_quests():
				if GameState.quest_def(id)["giver"] == npc:
					quest_id = id
			if quest_id != "":
				mode = "active"
				var def := GameState.quest_def(quest_id)
				_text.text = def["active"]
				var c := Quests.goal_count(def)
				_sub.text = "%s  %d/%d" % [def["title"], GameState.quest_n(quest_id), c] if c > 1 else def["title"] + ": " + def["desc"]
			else:
				mode = "idle"
				var lines: Array = Quests.NPCS[npc]["idle"]
				_text.text = lines[randi() % lines.size()]
	if _extra_label != "":
		_add_button(_extra_label, _extra)
	if mode in ["active", "idle"]:
		_add_button("Goodbye", close)
	_text.visible_ratio = 0.0
	Sfx.play("talk", 0.0)
	spoke.emit(npc, _text.text.length() / PACE + 0.8, mode)
	if not visible:
		UI.reveal(self, "")


func _add_button(text: String, cb: Callable) -> Button:
	var b := UI.button(text, 212, 58, 20)
	b.pressed.connect(cb)
	_buttons.add_child(b)
	return b


func _accept() -> void:
	if GameState.accept_quest(quest_id):
		Sfx.play("quest_new", 0.0)
	close()


func _claim() -> void:
	if GameState.turn_in(quest_id):
		Sfx.play("quest_done", 0.0)
	# Keep talking: the NPC may have a follow-up offer.
	open(npc, _extra_label, _extra_action)


func _extra() -> void:
	visible = false
	_extra_action.call()


func close() -> void:
	visible = false
	closed.emit()
