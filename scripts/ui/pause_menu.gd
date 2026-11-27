extends CanvasLayer

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

var _panel: Control
var _menu_active := false
var _manager: Node
var _locale: Node
var _title: Label
var _caption: Label
var _buttons := {}       ## ключ → Button
var _captions := {}      ## ключ → ключ локалізації підпису


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_manager = get_parent().get_node_or_null("LevelManager")
	_locale = get_node_or_null("/root/UILocale")
	add_to_group("pause_overlay")
	_build()
	visible = false
	if _locale != null and _locale.has_signal("language_changed"):
		_locale.language_changed.connect(_refresh_language)


func _unhandled_input(event: InputEvent) -> void:
	if _menu_active and event.is_action_pressed("ui_cancel") and not event.is_echo():
		_resume()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.05, 0.62)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.theme = UI_THEME.build()
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	_panel.add_child(column)

	_title = WIDGETS.label("", 30, UI_THEME.INK, 900)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_add_button(row, "resume", "play", _resume, true)
	_add_button(row, "restart", "retry", _restart)
	_add_button(row, "settings", "settings", _open_settings)
	_add_button(row, "menu", "home", _main_menu)

	_caption = WIDGETS.label("", 22, UI_THEME.MUTED, 800)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.custom_minimum_size = Vector2(0.0, 30.0)
	column.add_child(_caption)
	column.add_child(WIDGETS.label("ESC", 15, Color(UI_THEME.MUTED, 0.7), 800))
	(column.get_child(column.get_child_count() - 1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh_language()


func _add_button(parent: Control, key: String, icon_key: String, action: Callable, primary := false) -> void:
	var button := WIDGETS.icon_button(icon_key, "", 96.0, primary)
	button.pressed.connect(action)
	# підпис кнопки під рядком змінюється при наведенні/фокусі
	button.mouse_entered.connect(func(): _show_caption(key))
	button.focus_entered.connect(func(): _show_caption(key))
	button.mouse_exited.connect(func(): _show_caption("resume"))
	parent.add_child(button)
	_buttons[key] = button
	_captions[key] = key


func _show_caption(key: String) -> void:
	_caption.text = GAME_LOCALE.text(_captions.get(key, key), _locale)


func _refresh_language(_language_code := "") -> void:
	_title.text = GAME_LOCALE.text("pause_title", _locale)
	for key in _buttons:
		(_buttons[key] as Button).tooltip_text = GAME_LOCALE.text(_captions[key], _locale)
	_show_caption("resume")


func open_pause() -> void:
	if _menu_active or _manager == null:
		return
	# Пауза лише під час гри: не в завантаженні, не між «доставлено» й екраном результатів
	var state: int = _manager.get("state")
	if state != LevelManager.State.READY and state != LevelManager.State.DELIVERY_ACTIVE:
		return
	_open()


func _open() -> void:
	var map_node := get_tree().get_first_node_in_group("map_ui") as MapUI
	if map_node != null and map_node.is_open:
		return
	_menu_active = true
	visible = true
	AudioManager.ui("ui_panel_open")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_caption("resume")
	WIDGETS.pop_in(_panel, 0.0, 0.22)
	(_buttons["resume"] as Button).grab_focus()


func _resume() -> void:
	if _menu_active:
		AudioManager.ui("ui_panel_close")
	_menu_active = false
	visible = false
	var state: int = _manager.get("state") if _manager != null else LevelManager.State.READY
	if state == LevelManager.State.READY or state == LevelManager.State.DELIVERY_ACTIVE:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _restart() -> void:
	_menu_active = false
	visible = false
	get_tree().paused = false
	_manager.call("restart_level")


## Налаштування відкриваються поверх паузи; після закриття повертаємось до чотирьох кнопок
func _open_settings() -> void:
	_panel.visible = false
	var overlay := SettingsOverlay.open(self)
	overlay.closed.connect(func():
		_panel.visible = true
		WIDGETS.pop_in(_panel, 0.0, 0.18)
		_refresh_language()
		(_buttons["settings"] as Button).grab_focus())


func _main_menu() -> void:
	_menu_active = false
	visible = false
	# Світ лишається на паузі, поки wipe закривається; SceneFlow сам зніме паузу
	get_node("/root/SceneFlow").call("go_to_menu", MENU_SCENE)
