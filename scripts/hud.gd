extends CanvasLayer
## HUD: health and mana bars, wave and score, banners, pause and game-over menus,
## plus multi-touch controls for Android.
## Touch layout: left side is a floating joystick, right side drags the camera,
## and the round buttons cast, frost nova, jump and dodge.

const COL_TEXT := Color("f4ecff")
const COL_HP := Color("ff4f7a")
const COL_MP := Color("3de1ff")
const COL_ACCENT := Color("ff3df2")

var player: Node = null
var main: Node = null
var _hp_bar: OrnateBar
var _mp_bar: OrnateBar
var _wave_label: Label
var _objective: Label
var _nova_label: Label
var _chain_label: Label
var _boss_panel: Control
var _boss_bar: OrnateBar
var _boss_name: Label
var _win_menu: Control
var _win_text: Label
var _xp_bar: OrnateBar
var _lvl_label: Label
var _settings: Control
var _spellbook: Control

const SettingsMenu := preload("res://scripts/settings_menu.gd")
const Spellbook := preload("res://scripts/spellbook.gd")
const GearMenu := preload("res://scripts/gear_menu.gd")
const QuestLog := preload("res://scripts/quest_log.gd")
var _gear: Control
var _quest_log: Control
var _tracker: Label
var _toasts: VBoxContainer
var _banner: Label
var _pause_menu: Control
var _over_menu: Control
var _over_text: Label
var _touch: Control
var _beta: Control
var _fps: Label
var _status: Control
var _gold: Label
var _tonic_box: Control
var _tonics: Label
var _banner_box: Control
var _vignette: TextureRect
var _portrait: TextureRect
var _heart := 0.0
var _root: Control
var _banner_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	var root := _root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Blood at the edges of the screen when health is low.
	_vignette = UI.picture(UI.tex("vignette"), Vector2.ZERO)
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.modulate.a = 0.0
	root.add_child(_vignette)

	# Portrait with health, mana and experience, top-left.
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.position = Vector2(14, 8)
	root.add_child(plate)
	_hp_bar = OrnateBar.make(COL_HP, 262, 26, true)
	_mp_bar = OrnateBar.make(COL_MP, 226, 20, true)
	_xp_bar = OrnateBar.make(UI.COL_ORANGE, 186, 11)
	for q in [[_hp_bar, Vector2(84, 14)], [_mp_bar, Vector2(94, 42)], [_xp_bar, Vector2(92, 65)]]:
		q[0].position = q[1]
		q[0].size = q[0].custom_minimum_size
		plate.add_child(q[0])
	plate.add_child(_portrait_medal())
	var badge := UI.picture(UI.tex("badge"), Vector2(38, 38))
	badge.position = Vector2(62, 62)
	badge.size = Vector2(38, 38)
	plate.add_child(badge)
	_lvl_label = UI.label("", 17, UI.COL_GOLD)
	_lvl_label.add_theme_font_override("font", UI.font_bold())
	_lvl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lvl_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.add_child(_lvl_label)

	var touch_ui := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
			or "--touch-ui" in OS.get_cmdline_user_args()

	# Gold, tonics and the wave, top-right (left of the round buttons on touch).
	_status = VBoxContainer.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_constant_override("separation", -2)
	_status.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var corner := 160 if touch_ui else 0
	_status.offset_left = -22 - corner
	_status.offset_right = -22 - corner
	_status.offset_top = 12
	root.add_child(_status)
	var purse := HBoxContainer.new()
	purse.alignment = BoxContainer.ALIGNMENT_END
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse.add_theme_constant_override("separation", 18)
	_status.add_child(purse)
	_tonic_box = UI.counter("potion", "0/0", 20, Color("ffc0cc"))
	_tonics = _tonic_box.get_child(1)
	purse.add_child(_tonic_box)
	var gold := UI.counter("gold", "0", 22)
	_gold = gold.get_child(1)
	purse.add_child(gold)
	_wave_label = UI.floating("", 17)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_child(_wave_label)

	# Current objective, under the bars.
	var goal := HBoxContainer.new()
	goal.position = Vector2(20, 112 if touch_ui else 164)
	goal.add_theme_constant_override("separation", 6)
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(goal)
	var goal_gem := UI.picture(UI.icon("pip_on"), Vector2(22, 22))
	goal.add_child(goal_gem)
	_objective = UI.floating("", 18, UI.COL_GOLD)
	goal.add_child(_objective)
	_tracker = UI.floating("", 16, UI.COL_CYAN)
	_tracker.position = Vector2(48, (112 if touch_ui else 164) + 25)
	root.add_child(_tracker)

	# Boss health bar, top centre, hidden until the boss wakes.
	_boss_panel = Control.new()
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -260
	_boss_panel.offset_right = 260
	_boss_panel.offset_top = 4
	_boss_panel.offset_bottom = 82
	_boss_panel.visible = false
	root.add_child(_boss_panel)
	var horns := UI.picture(UI.tex("boss_frame"), Vector2.ZERO)
	horns.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_panel.add_child(horns)
	_boss_bar = OrnateBar.make(Color("ff5a2c"), 0, 0)
	_boss_bar.framed = false
	_boss_bar.position = Vector2(38, 39.5)
	_boss_bar.size = Vector2(444, 23)
	_boss_panel.add_child(_boss_bar)
	_boss_name = UI.title("The Hollow Warlock", 25)
	_boss_name.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_name.offset_top = -2
	_boss_panel.add_child(_boss_name)

	# Big centred banner for "Wave 3" / "Wave cleared".
	_banner_box = Control.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_box.offset_left = -400
	_banner_box.offset_right = 400
	_banner_box.offset_top = 106
	_banner_box.offset_bottom = 231
	_banner_box.pivot_offset = Vector2(400, 62)
	_banner_box.modulate.a = 0.0
	root.add_child(_banner_box)
	var ribbon := UI.picture(UI.tex("banner"), Vector2.ZERO)
	ribbon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_box.add_child(ribbon)
	_banner = UI.title("", 50)
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_box.add_child(_banner)

	if touch_ui:
		_touch = TouchControls.new()
		_touch.player = player
		_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
		_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_touch)
		var pause_btn := _corner_button(root, "pause", -78, 12)
		pause_btn.pressed.connect(_toggle_pause)
		var view_btn := _corner_button(root, "view", -148, 12)
		view_btn.pressed.connect(_next_view)
	else:
		var hint := UI.floating("WASD move  ·  Click, then mouse to look  ·  Left click / F cast  ·  R frost nova  ·  T hex chain  ·  H tonic  ·  G talk  ·  Tab lock on  ·  V view  ·  Space jump  ·  Shift dodge  ·  Esc pause", 14)
		hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		hint.offset_top = -44
		hint.offset_bottom = -20
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(hint)
		_nova_label = UI.floating("Frost Nova ready (R)", 15, COL_MP)
		_nova_label.position = Vector2(24, 110)
		root.add_child(_nova_label)
		_chain_label = UI.floating("Hex Chain ready (T)", 15, COL_ACCENT)
		_chain_label.position = Vector2(24, 132)
		root.add_child(_chain_label)

	_fps = UI.floating("", 18)
	_fps.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_fps.offset_top = -34
	_fps.offset_left = -40
	root.add_child(_fps)

	_pause_menu = _menu(root, "Paused", "", [["Resume", _toggle_pause, "play"], ["Quests", _open_quests, "quest"], ["Gear", _open_gear, "gear"], ["Spellbook", _open_spellbook, "book"],
			["Settings", _open_settings, "settings"], ["Return to village", _to_village, "village"], ["Main menu", _quit, "exit"]])
	_over_menu = _menu(root, "You fell", "skull", [["Try again", _restart, "fire"], ["Return to village", _to_village, "village"]])
	_over_text = _over_menu.get_meta("note")
	_win_menu = _menu(root, "Victory!", "moon", [["Return to village", _to_village, "village"], ["Gear", _open_gear, "gear"], ["Spellbook", _open_spellbook, "book"]])
	_win_text = _win_menu.get_meta("note")
	_toasts = VBoxContainer.new()
	_toasts.position = Vector2(24, (112 if touch_ui else 164) + 58)
	_toasts.add_theme_constant_override("separation", 4)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)
	root.move_child(_toasts, 0)
	GameState.item_found.connect(_on_item_found)
	GameState.gold_changed.connect(func(_g): _refresh_wave_label())
	_refresh_wave_label.call_deferred()
	_gear = GearMenu.new()
	root.add_child(_gear)
	_spellbook = Spellbook.new()
	root.add_child(_spellbook)
	_settings = SettingsMenu.new()
	root.add_child(_settings)
	_quest_log = QuestLog.new()
	root.add_child(_quest_log)
	_beta = Beta.menu()
	if _beta:
		_beta.hud = self
		root.add_child(_beta)
		_beta.closed.connect(_on_beta_closed)
		var admin := UI.button("BETA", 96, 44, 16)
		admin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		admin.offset_left = -112
		admin.offset_right = -16
		admin.offset_top = 88
		admin.offset_bottom = 132
		root.add_child(admin)
		admin.pressed.connect(_open_beta)
		root.move_child(admin, _pause_menu.get_index())
	GameState.quest_changed.connect(_refresh_tracker)
	GameState.quest_progress.connect(_on_quest_progress)
	GameState.potions_changed.connect(func(_c, _m): _refresh_wave_label())
	_refresh_tracker()
	GameState.xp_changed.connect(func(_x, _n, _l): _refresh_xp())
	GameState.ranks_changed.connect(_refresh_xp)
	GameState.leveled_up.connect(_on_level_up)
	_refresh_xp()

	if player:
		player.health_changed.connect(func(c, m): _set_bar(_hp_bar, c, m))
		player.mana_changed.connect(func(c, m): _set_bar(_mp_bar, c, m))
		player.nova_cooldown_changed.connect(_on_nova_cooldown)
		player.chain_cooldown_changed.connect(_on_chain_cooldown)
		player.died.connect(_on_player_died)
		_set_bar(_hp_bar, player.health, player.max_health)
		_set_bar(_mp_bar, player.mana, player.max_mana)
	if main:
		main.wave_started.connect(_on_wave_started)
		main.wave_cleared.connect(func(_w): _show_banner("Wave cleared!"))
		main.score_changed.connect(func(_s): _refresh_wave_label())
		main.enemies_left_changed.connect(func(_n): _refresh_wave_label())
		main.objective_changed.connect(func(t): _objective.text = t)
		main.boss_appeared.connect(_on_boss_appeared)
		main.victory.connect(_on_victory)


func _process(delta: float) -> void:
	_fps.visible = GameState.cheat("fps")
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()
	_low_health(delta)


## Below a third of her health the edges of the screen pulse with her heartbeat.
func _low_health(delta: float) -> void:
	var fear := 0.0
	if player and player.is_alive():
		fear = clampf((0.35 - player.health / maxf(player.max_health, 1.0)) / 0.30, 0.0, 1.0)
	if fear > 0.0 and not get_tree().paused:
		_heart -= delta
		if _heart <= 0.0:
			_heart = lerpf(1.15, 0.72, fear)
			Sfx.play("heartbeat", 0.0, lerpf(-9.0, -3.0, fear))
	var beat := exp(-3.5 * fmod(maxf(0.0, lerpf(1.15, 0.72, fear) - _heart), 2.0))
	_vignette.modulate.a = move_toward(_vignette.modulate.a, fear * (0.45 + 0.45 * beat), delta * 3.0)
	_portrait.modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.5), fear * 0.8)


## Hides everything on screen, for conversations.
func set_shown(on: bool) -> void:
	_root.visible = on


func _portrait_medal() -> Control:
	var medal := Control.new()
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.size = Vector2(100, 100)
	_portrait = UI.picture(UI.tex("portrait_round"), Vector2(100, 100))
	_portrait.size = Vector2(100, 100)
	medal.add_child(_portrait)
	var ring := UI.picture(UI.tex("portrait_ring"), Vector2(100, 100))
	ring.size = Vector2(100, 100)
	medal.add_child(ring)
	return medal


func _corner_button(root: Control, icon_name: String, x: float, y: float) -> Button:
	var b := UI.round_button(icon_name, 64)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = x
	b.offset_right = x + 64
	b.offset_top = y
	b.offset_bottom = y + 64
	root.add_child(b)
	return b


## View button: try the next camera.
func _next_view() -> void:
	if get_tree().paused:
		return
	var m: int = player.cam.cycle_mode()
	toast("Camera: %s. %s" % [CameraRig.NAMES[m], CameraRig.HINTS[m]], UI.COL_CYAN)
	GameState.save_game()


func _open_beta() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_beta.open()


func _on_beta_closed() -> void:
	get_tree().paused = false
	_refresh_wave_label()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("admin") and _beta and not _beta.visible:
		_open_beta()
	elif event.is_action_pressed("view"):
		_next_view()
	elif event.is_action_pressed("lock") and not get_tree().paused:
		player.cam.press_lock()
	if event.is_action_pressed("pause"):
		_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android back button / gesture.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


## Esc / back: close an open panel first, otherwise toggle pause.
func _back() -> void:
	if _beta and _beta.visible:
		_beta.close()
	elif _settings.visible:
		_settings.close()
	elif _gear.visible:
		_gear.close()
	elif _spellbook.visible:
		_spellbook.close()
	elif _quest_log.visible:
		_quest_log.close()
	elif not _over_menu.visible and not _win_menu.visible:
		_toggle_pause()


func _open_gear() -> void:
	_gear.open()


func _on_item_found(item: Dictionary, kept: bool) -> void:
	var text: String = ("Found: " + item["name"]) if kept else \
			"Bag full: %s salvaged (+%d gold)" % [item["name"], Loot.salvage_value(item)]
	toast(text, Loot.color(item))
	if kept and int(item["rarity"]) >= 2:
		_show_banner(Loot.RARITY_NAMES[int(item["rarity"])] + " loot!")


## Small message that fades away (loot pickups and similar).
func toast(text: String, color := COL_TEXT) -> void:
	var l := UI.floating(text, 18, color)
	_toasts.add_child(l)
	while _toasts.get_child_count() > 4:
		_toasts.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _open_quests() -> void:
	_quest_log.open()


func _refresh_tracker() -> void:
	_tracker.text = GameState.tracked_text()


func _on_quest_progress(text: String) -> void:
	toast(text, UI.COL_CYAN)
	_refresh_tracker()
	if "complete!" in text:
		_show_banner("Quest complete!")


func _open_spellbook() -> void:
	_spellbook.open()


func _open_settings() -> void:
	_settings.open()


func _refresh_xp() -> void:
	_set_bar(_xp_bar, GameState.xp, GameState.xp_needed())
	_lvl_label.text = str(GameState.level)
	_lvl_label.add_theme_color_override("font_color", UI.COL_PINK if GameState.skill_points > 0 else UI.COL_GOLD)


func _on_level_up(lvl: int) -> void:
	_show_banner("Level %d!" % lvl)
	_objective_flash("New skill point: open the Spellbook from the pause menu")


func _objective_flash(text: String) -> void:
	var old := _objective.text
	_objective.text = text
	await get_tree().create_timer(4.0).timeout
	if _objective.text == text:
		_objective.text = old


# --- Reactions ---------------------------------------------------------------

func _on_wave_started(w: int) -> void:
	_show_banner("Wave %d" % w)
	_refresh_wave_label()


func _refresh_wave_label() -> void:
	if main:
		_wave_label.text = main.status_text()
	_gold.text = str(GameState.gold)
	_tonic_box.visible = GameState.potion_max > 0
	_tonics.text = "%d/%d" % [GameState.potions, GameState.potion_max]


func _show_banner(text: String) -> void:
	_banner.text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner_box.scale = Vector2(1.18, 1.18)
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_box, "modulate:a", 1.0, 0.18)
	_banner_tween.parallel().tween_property(_banner_box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(1.3)
	_banner_tween.tween_property(_banner_box, "modulate:a", 0.0, 0.5)


func _on_nova_cooldown(remaining: float, total: float) -> void:
	if _nova_label:
		_nova_label.text = "Frost Nova ready (R)" if remaining <= 0.0 else "Frost Nova %.1fs" % remaining
		_nova_label.modulate.a = 1.0 if remaining <= 0.0 else 0.6
	if _touch:
		_touch.nova_cooldown = remaining / total if total > 0.0 else 0.0
		_touch.seconds["Nova"] = remaining


func _on_chain_cooldown(remaining: float, total: float) -> void:
	if _chain_label:
		_chain_label.text = "Hex Chain ready (T)" if remaining <= 0.0 else "Hex Chain %.1fs" % remaining
		_chain_label.modulate.a = 1.0 if remaining <= 0.0 else 0.6
	if _touch:
		_touch.chain_cooldown = remaining / total if total > 0.0 else 0.0
		_touch.seconds["Chain"] = remaining


func _on_boss_appeared(boss: Node) -> void:
	Music.play("boss")
	_boss_panel.visible = true
	_boss_name.text = main.boss_name()
	_show_banner(main.boss_name())
	boss.health_changed.connect(func(c, m): _set_bar(_boss_bar, c, m))
	boss.phase_changed.connect(_on_boss_phase)
	boss.died.connect(func(_b): _boss_panel.visible = false)
	_set_bar(_boss_bar, boss.health, boss.max_health)


func _on_boss_phase(p: int) -> void:
	_boss_name.text = main.boss_name() + ("" if p <= 1 else "  ·  phase %d" % p)
	if p > 1:
		_show_banner("It grows angry!" if p == 2 else "Final phase!")


func _on_victory(final_score: int, time: float) -> void:
	Music.play("village")
	await get_tree().create_timer(2.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var best: float = GameState.best_time
	var text := "Score %d  ·  Time %s\nBest time %s" % [final_score, _fmt_time(time), _fmt_time(best)]
	var i := Regions.ORDER.find(GameState.region)
	if i >= 0 and i + 1 < Regions.ORDER.size():
		text += "\nNew portal open in Hexhaven: %s" % Regions.get_region(Regions.ORDER[i + 1])["name"]
	text += "\nMirelle has new stock."
	_win_text.text = text
	UI.reveal(_win_menu, "")
	get_tree().paused = true


func _fmt_time(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _on_player_died() -> void:
	Music.play("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(1.2).timeout
	if main:
		_over_text.text = "Score %d  ·  You'll return to the last checkpoint" % main.score
	UI.reveal(_over_menu, "")


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	_pause_menu.visible = paused
	if paused:
		UI.reveal(_pause_menu)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Sfx.play("close", 0.0)


func is_game_over() -> bool:
	return _over_menu.visible


func is_victory_shown() -> bool:
	return _win_menu.visible


## Start the whole level again from the beginning.
func _restart_level() -> void:
	GameState.reset()
	_restart()


func _restart() -> void:
	get_tree().paused = false
	Fade.go("")


## Back to Hexhaven. The region's checkpoint is kept.
func _to_village() -> void:
	GameState.save_game()
	get_tree().paused = false
	Fade.go("res://village.tscn")


func _quit() -> void:
	GameState.save_game()
	get_tree().paused = false
	Fade.go("res://title.tscn")


# --- Builders ----------------------------------------------------------------

## A framed menu of big buttons. Items are [text, action, icon].
func _menu(root: Control, title: String, sign_name: String, items: Array) -> Control:
	var shade := UI.overlay(root)
	var panel := UI.panel(18, 18)
	shade.get_child(0).add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(col)
	if sign_name != "":
		var pic := UI.picture(UI.icon(sign_name), Vector2(88, 88))
		col.add_child(pic)
	col.add_child(UI.heading(title, 46 if sign_name == "" else 58))
	var note := UI.label("", 20)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.visible = sign_name != ""
	col.add_child(note)
	shade.set_meta("note", note)
	for item in items:
		var b := UI.button(item[0], 380, 62, 23, item[2])
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(item[1])
		col.add_child(b)
	return shade


func _set_bar(bar: OrnateBar, current: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = current


class TouchControls extends Control:
	const COL_COOLDOWN := Color(0.02, 0.0, 0.06, 0.72)
	const JOY_RADIUS := 90.0
	const KNOB_RADIUS := 38.0
	const ICONS := {"Cast": "fire", "Nova": "nova", "Chain": "chain", "Jump": "jump", "Dodge": "dodge", "Lock": "lock", "Potion": "potion"}

	var player: Node = null
	## 0..1 share of the Frost Nova cooldown still remaining.
	var nova_cooldown := 0.0
	var chain_cooldown := 0.0
	## Seconds left, written over the spell while it recharges.
	var seconds := {}
	var _was := {}
	var _spark := {}
	var _joy_index := -1
	var _joy_origin := Vector2.ZERO
	var _joy_pos := Vector2.ZERO
	var _cam_index := -1
	var _cam_last := Vector2.ZERO
	## name -> offset from the bottom-right corner, radius, and the touch holding it.
	var _buttons := {
		"Cast": {"off": Vector2(-120, -120), "r": 62.0, "index": -1},
		"Nova": {"off": Vector2(-260, -100), "r": 46.0, "index": -1},
		"Chain": {"off": Vector2(-250, -225), "r": 46.0, "index": -1},
		"Jump": {"off": Vector2(-370, -95), "r": 38.0, "index": -1},
		"Dodge": {"off": Vector2(-110, -265), "r": 44.0, "index": -1},
		"Lock": {"off": Vector2(-240, -335), "r": 36.0, "index": -1},
		"Potion": {"off": Vector2(-375, -210), "r": 38.0, "index": -1},
	}

	func _shown(key: String) -> bool:
		return key != "Potion" or GameState.potion_max > 0

	func _process(_delta: float) -> void:
		if player and _buttons["Cast"]["index"] != -1:
			player.request_cast() # hold to keep casting
		queue_redraw()

	func _scale() -> float:
		return float(GameState.settings["button_scale"])

	func _btn_center(b: Dictionary) -> Vector2:
		return get_viewport_rect().size + b["off"] * _scale()

	func _button_at(pos: Vector2) -> String:
		for key in _buttons:
			var b: Dictionary = _buttons[key]
			if not _shown(key):
				continue
			if pos.distance_to(_btn_center(b)) <= b["r"] * _scale() + 12.0:
				return key
		return ""

	func _input(event: InputEvent) -> void:
		if get_tree().paused:
			return
		if event is InputEventScreenTouch:
			_on_touch(event)
		elif event is InputEventScreenDrag:
			_on_drag(event)

	func _on_touch(e: InputEventScreenTouch) -> void:
		var size := get_viewport_rect().size
		if e.pressed:
			if e.position.x > size.x - (155 if e.position.y < 84 else 118) and e.position.y < (138 if Beta.on() else 84):
				return # leave the corner buttons alone
			var btn := _button_at(e.position)
			if btn != "":
				_buttons[btn]["index"] = e.index
				_press(btn)
			elif e.position.x < size.x * 0.45 and _joy_index == -1:
				_joy_index = e.index
				_joy_origin = e.position
				_joy_pos = e.position
			elif _cam_index == -1:
				_cam_index = e.index
				_cam_last = e.position
		else:
			for key in _buttons:
				if _buttons[key]["index"] == e.index:
					_buttons[key]["index"] = -1
			if e.index == _joy_index:
				_joy_index = -1
				if player:
					player.touch_move = Vector2.ZERO
			if e.index == _cam_index:
				_cam_index = -1
				if player:
					player.cam.touch_end()

	func _on_drag(e: InputEventScreenDrag) -> void:
		if e.index == _joy_index:
			_joy_pos = e.position
			var v := (_joy_pos - _joy_origin) / JOY_RADIUS
			if player:
				player.touch_move = v.limit_length(1.0)
		elif e.index == _cam_index:
			if player:
				player.cam.touch_drag(e.position - _cam_last)
			_cam_last = e.position

	func _press(btn: String) -> void:
		if not player:
			return
		match btn:
			"Jump":
				player.jump()
			"Dodge":
				player.dodge()
			"Nova":
				player.frost_nova()
			"Chain":
				player.hex_chain()
			"Lock":
				player.cam.press_lock()
			"Potion":
				player.drink_potion()

	func _pic(t: Texture2D, c: Vector2, r: float, tint := Color.WHITE) -> void:
		draw_texture_rect(t, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, tint)

	func _draw() -> void:
		var size := get_viewport_rect().size
		# Joystick: a resting hint when idle, a live stick while held.
		var held_stick := _joy_index != -1
		var base := _joy_origin if held_stick else Vector2(150, size.y - 150)
		_pic(UI.tex("stick"), base, JOY_RADIUS * 1.17, Color(1, 1, 1, 0.95 if held_stick else 0.6))
		var knob := base
		if held_stick:
			knob = base + (_joy_pos - _joy_origin).limit_length(JOY_RADIUS)
		_pic(UI.tex("knob"), knob, KNOB_RADIUS * 1.19, Color(1, 1, 1, 1.0 if held_stick else 0.75))

		var font := UI.font_bold()
		for key in _buttons:
			if not _shown(key):
				continue
			var b: Dictionary = _buttons[key]
			var c := _btn_center(b)
			var r: float = b["r"] * _scale()
			var held: bool = key == "Lock" and player != null and player.cam.locked != null
			var pressed: bool = b["index"] != -1 or held
			var cd := nova_cooldown if key == "Nova" else (chain_cooldown if key == "Chain" else 0.0)
			var empty: bool = key == "Potion" and GameState.potions == 0
			# A flash of light when a spell is ready again.
			if cd <= 0.0 and _was.get(key, 0.0) > 0.0:
				_spark[key] = 1.0
			_was[key] = cd
			var spark: float = _spark.get(key, 0.0)
			if spark > 0.0:
				_spark[key] = maxf(0.0, spark - 0.05)
				draw_arc(c, r * (1.35 - 0.25 * spark), 0, TAU, 48, Color(UI.COL_CYAN, spark), 5.0, true)
			_pic(UI.tex("round_on" if pressed else "round"), c, r * 1.19, Color(1, 1, 1, 0.94))
			var dull := cd > 0.0 or empty
			_pic(UI.icon(ICONS[key]), c, r * (0.70 if not pressed else 0.64), Color(0.5, 0.45, 0.6, 0.8) if dull else Color.WHITE)
			if cd > 0.0:
				# Cooldown sweep: a dark pie that shrinks as the spell recharges.
				var pts := PackedVector2Array([c])
				var steps := 32
				for i in steps + 1:
					var a := -PI / 2.0 + TAU * cd * i / steps
					pts.append(c + Vector2(cos(a), sin(a)) * r * 0.93)
				if pts.size() > 2 and cd > 0.01:
					draw_colored_polygon(pts, COL_COOLDOWN)
				_text(font, "%d" % ceili(seconds.get(key, 0.0)), c, int(r * 0.85))
			elif key == "Potion":
				_text(font, str(GameState.potions), c + Vector2(r * 0.72, r * 0.72), 22)

	func _text(font: Font, txt: String, at: Vector2, fs: int) -> void:
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var o := at + Vector2(-w / 2.0, fs * 0.33)
		draw_string_outline(font, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.05, 0.01, 0.12, 0.95))
		draw_string(font, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.COL_TEXT)
