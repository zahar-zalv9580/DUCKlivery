class_name PromptHud
extends CanvasLayer

## Контекстні підказки: клавіша + дія біля центру екрана (взаємодія, кидок/опускання качки, кидок хліба)
## і короткі події (качка відволіклась / тікає / ловіть, заборонена зона).
## Назви клавіш беруться з Input Map, тож підказки відповідають перепризначенню.

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")

const EVENT_COOLDOWN_MS := 2000

var _player: Player
var _duck: Duck
var _locale: Node
var _row: HBoxContainer
var _signature := ""
var _alpha := 0.0
var _bread_hint := 0.0
var _had_entries := false
var _last_event_ms := {}


func _ready() -> void:
	layer = 6
	add_to_group("prompt_hud")
	_locale = get_node_or_null("/root/UILocale")
	_build()
	_connect_signals.call_deferred()


func _connect_signals() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	_duck = get_tree().get_first_node_in_group("duck") as Duck
	if _player != null:
		_player.bread_picked_up.connect(func(): _bread_hint = 5.0)
	if _duck != null:
		_duck.state_changed.connect(_on_duck_state)


func _build() -> void:
	var holder := Control.new()
	holder.theme = UI_THEME.build()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.anchor_left = 0.5
	_row.anchor_right = 0.5
	_row.anchor_top = 0.64
	_row.anchor_bottom = 0.64
	_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_row.modulate.a = 0.0
	holder.add_child(_row)


func _process(delta: float) -> void:
	_bread_hint = maxf(_bread_hint - delta, 0.0)
	var entries := _collect()
	var signature := ""
	for entry in entries:
		signature += "%s|%s;" % [entry[1], entry[2]]
	signature += _language()
	if signature != _signature:
		if not entries.is_empty() and not _had_entries:
			AudioManager.ui("ui_prompt")
		_had_entries = not entries.is_empty()
		_signature = signature
		_rebuild(entries)
	_alpha = move_toward(_alpha, 1.0 if not entries.is_empty() else 0.0, delta * 6.0)
	_row.modulate.a = _alpha


## [[дія, текст клавіші, текст підказки], …] — що показати прямо зараз
func _collect() -> Array:
	if _player == null or not is_instance_valid(_player) or not bool(GameSettings.get_value("show_prompts")):
		return []
	if get_tree().paused or not _player.controls_enabled:
		return []
	var uk := _language() == "uk"
	# качка тікає й вона поруч: E її ловить
	if _duck != null and is_instance_valid(_duck) and _duck.state == Duck.State.CHASE \
			and not is_instance_valid(_player.held_duck) \
			and _player.global_position.distance_to(_duck.global_position) < 3.5:
		return [_entry("interact", "prompt_catch_duck", uk)]
	var focused := _player.get_focused()
	if focused != null:
		return [_entry("interact", _focus_key(focused), uk)]
	if is_instance_valid(_player.held_duck):
		return [_entry("throw", "prompt_throw_duck", uk), _entry("interact", "prompt_drop_duck", uk)]
	if _bread_hint > 0.0 and _player.bread_count > 0:
		return [_entry("throw", "prompt_throw_bread", uk)]
	return []


func _entry(action: String, text_key: String, uk: bool) -> Array:
	return [action, GameSettings.binding_text(action, uk), GAME_LOCALE.text(text_key, _locale)]


func _focus_key(focused: Node) -> String:
	if focused is Duck:
		return "prompt_catch_duck" if (focused as Duck).state == Duck.State.CHASE else "prompt_pickup_duck"
	if focused is Bread:
		return "prompt_pickup_bread"
	return "prompt_interact"


func _rebuild(entries: Array) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for entry in entries:
		_row.add_child(_chip(str(entry[1]), str(entry[2])))


## «Клавіша + дія» на темній плашці
func _chip(key_text: String, action_text: String) -> Control:
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(UI_THEME.INK, 0.78)
	plate_style.set_corner_radius_all(16)
	plate_style.content_margin_left = 10.0
	plate_style.content_margin_right = 16.0
	plate_style.content_margin_top = 7.0
	plate_style.content_margin_bottom = 7.0
	plate_style.anti_aliasing = true
	plate.add_theme_stylebox_override("panel", plate_style)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	plate.add_child(box)

	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap_style := StyleBoxFlat.new()
	cap_style.bg_color = UI_THEME.PAPER
	cap_style.border_color = UI_THEME.DUCK
	cap_style.border_width_bottom = 4
	cap_style.set_corner_radius_all(9)
	cap_style.content_margin_left = 10.0
	cap_style.content_margin_right = 10.0
	cap_style.content_margin_top = 2.0
	cap_style.content_margin_bottom = 2.0
	cap_style.anti_aliasing = true
	cap.add_theme_stylebox_override("panel", cap_style)
	cap.custom_minimum_size = Vector2(38.0, 0.0)
	var key_label := WIDGETS.label(key_text, 19, UI_THEME.INK, 900)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(key_label)
	box.add_child(cap)
	var text := WIDGETS.label(action_text, 20, UI_THEME.PAPER, 800)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(text)
	return plate


# ───────────────────────────────────────────── події

func _on_duck_state(_old: int, new_state: int) -> void:
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager == null or (level_manager.state != LevelManager.State.READY and level_manager.state != LevelManager.State.DELIVERY_ACTIVE):
		return
	match new_state:
		Duck.State.DISTRACTED:
			_event("ev_distracted", new_state, 2.2, false)
		Duck.State.FLEE:
			_event("ev_fleeing", new_state, 2.6, true)
		Duck.State.CHASE:
			_event("ev_catch", new_state, 3.0, true)


## Викликається Eye Street, коли гравець заходить у зону
func show_restricted() -> void:
	_event("ev_restricted", -1, 3.0, true, "eye")


func _event(text_key: String, bucket: int, seconds: float, alert: bool, icon_key := "duck") -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_event_ms.get(text_key, -100000)) < EVENT_COOLDOWN_MS:
		return
	_last_event_ms[text_key] = now
	get_tree().call_group("delivery_ui", "show_event", GAME_LOCALE.text(text_key, _locale), seconds, icon_key, alert)


func _language() -> String:
	return "en" if _locale == null else str(_locale.get("locale_code"))
