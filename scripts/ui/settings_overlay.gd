class_name SettingsOverlay
extends CanvasLayer

## Екран налаштувань поверх будь-чого (головне меню, пауза): графіка, звук, керування, доступність.

signal closed

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")

## [ідентифікатор, піктограма, ключ тексту]
const TABS := [
	["graphics", "monitor", "tab_graphics"],
	["audio", "speaker", "tab_audio"],
	["controls", "keyboard", "tab_controls"],
	["access", "eye", "tab_access"],
]

var _locale: Node
var _tab := "graphics"
var _panel: Control
var _title: Label
var _content: VBoxContainer
var _footer: Label
var _tab_buttons := {}
var _listen_action := ""
var _listen_button: Button
var _notice := ""
var _scroll: ScrollContainer
var _advanced_button: Button
var _scroll_to_advanced := false
var _advanced := {}            ## вкладка → розгорнуті додаткові налаштування


## Створює оверлей поверх усього дерева (він сам зникне після закриття).
static func open(host: Node) -> SettingsOverlay:
	var overlay := SettingsOverlay.new()
	host.get_tree().root.add_child(overlay)
	return overlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_locale = get_node_or_null("/root/UILocale")
	_build()
	_show_tab("graphics")
	AudioManager.ui("ui_panel_open")
	WIDGETS.pop_in(_panel, 0.0, 0.22)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_close()


## Перехоплення клавіші/кнопки миші під час перепризначення
func _input(event: InputEvent) -> void:
	if _listen_action == "":
		return
	var key_event := event as InputEventKey
	var mouse_event := event as InputEventMouseButton
	var pressed_key: bool = key_event != null and key_event.pressed and not key_event.echo
	var pressed_mouse: bool = mouse_event != null and mouse_event.pressed
	if not pressed_key and not pressed_mouse:
		return
	get_viewport().set_input_as_handled()
	if pressed_key and key_event.physical_keycode == KEY_ESCAPE:
		_stop_listening()
		return
	var swapped := GameSettings.rebind(_listen_action, event)
	_notice = _t("set_swapped") % _t("act_" + swapped) if swapped != "" else ""
	_listen_action = ""
	_show_tab(_tab)


# ───────────────────────────────────────────── каркас

func _uk() -> bool:
	return _locale != null and str(_locale.get("locale_code")) == "uk"


func _t(key: String) -> String:
	return GAME_LOCALE.text(key, _locale)


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.05, 0.72)
	shade.theme = UI_THEME.build()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780.0, 0.0)
	var style := (shade.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.content_margin_top = 18.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	# заголовок: назад · НАЛАШТУВАННЯ · типові значення
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var back := WIDGETS.icon_button("back", _t("menu"), 52.0)
	back.tooltip_text = ""
	back.pressed.connect(_close)
	header.add_child(back)
	_title = WIDGETS.label("", 28, UI_THEME.INK, 900)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_title)
	var reset := WIDGETS.icon_button("retry", "", 52.0)
	reset.pressed.connect(_reset_all)
	header.add_child(reset)
	reset.set_meta("tooltip_key", "set_reset_all")

	# вкладки
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for tab in TABS:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = "ToggleButton"
		button.icon = WIDGETS.ICONS.tinted(str(tab[1]), UI_THEME.INK, 64)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, 52.0)
		button.add_theme_constant_override("icon_max_width", 26)
		var tab_id := str(tab[0])
		button.pressed.connect(func(): _show_tab(tab_id))
		WIDGETS.juice(button)
		tabs.add_child(button)
		_tab_buttons[tab_id] = button

	# вміст вкладки
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.custom_minimum_size = Vector2(0.0, 318.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)

	_footer = WIDGETS.label("", 15, UI_THEME.MUTED, 700)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_footer)
	_refresh_texts()
	reset.tooltip_text = _t("set_reset_all")


func _refresh_texts() -> void:
	_title.text = _t("settings")
	for tab in TABS:
		var button := _tab_buttons[str(tab[0])] as Button
		button.text = _t(str(tab[2]))
		# на вузьких екранах довгі назви скорочуємо до піктограми
		button.tooltip_text = _t("tab_access_full") if str(tab[0]) == "access" else _t(str(tab[2]))
	_footer.text = _notice if _notice != "" else _t("set_footer")


func _show_tab(tab: String) -> void:
	_tab = tab
	_stop_listening(false)
	for tab_id in _tab_buttons:
		(_tab_buttons[tab_id] as Button).set_pressed_no_signal(tab_id == tab)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	match tab:
		"graphics": _build_graphics()
		"audio": _build_audio()
		"controls": _build_controls()
		"access": _build_access()
	_refresh_texts()
	_notice = ""
	if _scroll_to_advanced:
		_scroll_to_advanced = false
		_reveal_advanced.call_deferred()


## Прокручує вкладку так, щоб розгорнуті «Додаткові» рядки було видно одразу
func _reveal_advanced() -> void:
	await get_tree().process_frame
	if _advanced_button != null and is_instance_valid(_advanced_button) and _scroll != null:
		_scroll.scroll_vertical = maxi(0, int(_advanced_button.position.y) - 6)


# ───────────────────────────────────────────── вкладки

func _build_graphics() -> void:
	_choice_row(_t("set_window_mode"), [_t("set_windowed"), _t("set_fullscreen")], int(GameSettings.get_value("window_mode")),
		func(i): GameSettings.set_value("window_mode", i))
	_toggle_row("vsync", _t("set_vsync"))
	_slider_row("fov", _t("set_fov"), 60.0, 100.0, 1.0, func(v): return "%d°" % roundi(v))
	if _advanced_section("graphics"):
		_slider_row("render_scale", _t("set_render_scale"), 0.5, 1.0, 0.05, func(v): return "%d%%" % roundi(v * 100.0))
		_choice_row(_t("set_aa"), [_t("set_aa_0"), _t("set_aa_1"), _t("set_aa_2"), _t("set_aa_3")], int(GameSettings.get_value("aa")),
			func(i): GameSettings.set_value("aa", i))
		_toggle_row("shadows", _t("set_shadows"))


func _build_audio() -> void:
	var percent := func(v): return "%d%%" % roundi(v * 100.0)
	_toggle_row("mute_all", _t("set_mute"))
	_slider_row("master_volume", _t("set_master"), 0.0, 1.0, 0.05, percent, "ui_confirm")
	_slider_row("music_volume", _t("set_music"), 0.0, 1.0, 0.05, percent)
	_slider_row("sfx_volume", _t("set_sfx"), 0.0, 1.0, 0.05, percent, "player_pickup_duck")
	_slider_row("duck_volume", _t("set_duck_volume"), 0.0, 1.0, 0.05, percent, "duck_idle")
	if _advanced_section("audio"):
		_slider_row("player_volume", _t("set_player_volume"), 0.0, 1.0, 0.05, percent, "player_jump")
		_slider_row("environment_volume", _t("set_env_volume"), 0.0, 1.0, 0.05, percent, "puddle_splash")
		_slider_row("ui_volume", _t("set_ui_volume"), 0.0, 1.0, 0.05, percent, "ui_confirm")


func _build_controls() -> void:
	_slider_row("mouse_sensitivity", _t("set_sensitivity"), 0.3, 3.0, 0.1, func(v): return "×%.1f" % v)
	_toggle_row("invert_y", _t("set_invert"))
	# «Додаткові» стоять над довгим списком клавіш, щоб їх було видно без прокрутки
	if _advanced_section("controls"):
		_toggle_row("toggle_sprint", _t("set_toggle_sprint"))
	for action in GameSettings.REBINDABLE:
		_bind_row(action)
	var reset := WIDGETS.menu_button("retry", _t("set_reset_controls"))
	reset.pressed.connect(func():
		GameSettings.reset_controls()
		_show_tab("controls"))
	_content.add_child(reset)


func _build_access() -> void:
	_toggle_row("reduce_motion", _t("set_reduce_motion"))
	_toggle_row("show_prompts", _t("set_prompts"))
	_toggle_row("show_crosshair", _t("set_crosshair"))
	_choice_row(_t("set_language"), [_t("set_lang_en"), _t("set_lang_uk")], 1 if _uk() else 0, func(i):
		_locale.call("set_language", "uk" if i == 1 else "en")
		_show_tab("access"))
	if _advanced_section("access"):
		_slider_row("ui_scale", _t("set_ui_scale"), 0.8, 1.2, 0.1, func(v): return "%d%%" % roundi(v * 100.0))


## Кнопка «Додаткові налаштування»: розгортає приховані рядки вкладки. Повертає true, якщо вони розгорнуті.
func _advanced_section(tab: String) -> bool:
	var expanded: bool = bool(_advanced.get(tab, false))
	var button := WIDGETS.menu_button("settings", "%s   %s" % [_t("set_advanced"), "−" if expanded else "+"])
	button.pressed.connect(func():
		_advanced[tab] = not expanded
		_scroll_to_advanced = not expanded      # після розгортання показуємо нові рядки
		_show_tab(tab))
	_content.add_child(button)
	_advanced_button = button
	return expanded


# ───────────────────────────────────────────── рядки

func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0.0, 42.0)
	var name_label := WIDGETS.label(text, 19, UI_THEME.INK, 700)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	_content.add_child(row)
	return row


func _toggle_row(key: String, text: String) -> void:
	var row := _row(text)
	var button := Button.new()
	button.toggle_mode = true
	button.theme_type_variation = "ToggleButton"
	button.custom_minimum_size = Vector2(130.0, 42.0)
	button.button_pressed = bool(GameSettings.get_value(key))
	button.text = _t("set_on") if button.button_pressed else _t("set_off")
	button.set_meta("click_sound", "")
	button.toggled.connect(func(on: bool):
		button.text = _t("set_on") if on else _t("set_off")
		AudioManager.ui("ui_toggle_on" if on else "ui_toggle_off")
		GameSettings.set_value(key, on))
	WIDGETS.juice(button)
	row.add_child(button)


func _slider_row(key: String, text: String, min_value: float, max_value: float, step: float, formatter: Callable, preview := "") -> void:
	var row := _row(text)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = float(GameSettings.get_value(key))
	slider.custom_minimum_size = Vector2(250.0, 30.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(slider)
	var value_label := WIDGETS.label(str(formatter.call(slider.value)), 19, UI_THEME.INK, 800)
	value_label.custom_minimum_size = Vector2(72.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float):
		value_label.text = str(formatter.call(v))
		GameSettings.set_value(key, v, false)
		AudioManager.ui("ui_slider_tick"))
	slider.drag_ended.connect(func(_changed: bool):
		GameSettings.save()
		if preview != "":
			AudioManager.sfx(preview))      # чути, як звучить налаштована група


func _choice_row(text: String, options: Array, current: int, on_change: Callable) -> void:
	var row := _row(text)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	row.add_child(box)
	var left := WIDGETS.icon_button("back", "", 46.0)
	var right := WIDGETS.icon_button("next", "", 46.0)
	var value_label := WIDGETS.label(str(options[current]), 19, UI_THEME.INK, 800)
	value_label.custom_minimum_size = Vector2(170.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(left)
	box.add_child(value_label)
	box.add_child(right)
	var state := {"index": current}
	var step := func(delta: int):
		state["index"] = posmod(int(state["index"]) + delta, options.size())
		value_label.text = str(options[state["index"]])
		on_change.call(state["index"])
	left.pressed.connect(func(): step.call(-1))
	right.pressed.connect(func(): step.call(1))


func _bind_row(action: String) -> void:
	var row := _row(_t("act_" + action))
	var button := Button.new()
	button.custom_minimum_size = Vector2(170.0, 42.0)
	button.text = GameSettings.binding_text(action, _uk())
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func(): _start_listening(action, button))
	WIDGETS.juice(button)
	row.add_child(button)


func _start_listening(action: String, button: Button) -> void:
	_stop_listening(false)
	if _listen_button != null and is_instance_valid(_listen_button):
		_listen_button.text = GameSettings.binding_text(_listen_action, _uk())
	_listen_action = action
	_listen_button = button
	button.text = _t("set_press_key")
	_footer.text = _t("set_esc_cancel")


func _stop_listening(refresh := true) -> void:
	if _listen_action != "" and _listen_button != null and is_instance_valid(_listen_button):
		_listen_button.text = GameSettings.binding_text(_listen_action, _uk())
	_listen_action = ""
	_listen_button = null
	if refresh and _footer != null:
		_footer.text = _t("set_footer")


# ───────────────────────────────────────────── дії

func _reset_all() -> void:
	GameSettings.reset_all()
	_show_tab(_tab)


func _close() -> void:
	AudioManager.ui("ui_panel_close")
	GameSettings.save()
	closed.emit()
	queue_free()
