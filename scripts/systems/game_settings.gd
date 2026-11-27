class_name GameSettings
extends RefCounted

## Налаштування гри: графіка, звук, керування, доступність.
## Статичний клас: нічого реєструвати в автолоадах не треба. Значення читаються через get_value(),
## змінюються через set_value() (застосовуються одразу) і зберігаються в user://settings.cfg.

const PATH := "user://settings.cfg"

## Дії, які гравець може перепризначити
const REBINDABLE: Array[String] = [
	"move_forward", "move_backward", "move_left", "move_right",
	"sprint", "jump", "interact", "throw", "map", "toggle_hands", "restart_delivery",
]

const DEFAULTS := {
	# графіка
	"window_mode": 0,            # 0 — вікно, 1 — повний екран
	"vsync": true,
	"render_scale": 1.0,         # масштаб 3D-зображення
	"aa": 1,                     # 0 вимк., 1 FXAA, 2 MSAA 2x, 3 MSAA 4x
	"shadows": true,
	"fov": 75.0,
	# звук
	"mute_all": false,
	"master_volume": 1.0,
	"music_volume": 0.8,
	"sfx_volume": 1.0,
	"duck_volume": 1.0,
	"player_volume": 1.0,
	"environment_volume": 1.0,
	"ui_volume": 1.0,
	# керування
	"mouse_sensitivity": 1.0,    # множник до Player.mouse_sensitivity
	"invert_y": false,
	"toggle_sprint": false,
	# доступність
	"reduce_motion": false,
	"ui_scale": 1.0,
	"show_prompts": true,
	"show_crosshair": true,
}

static var _values := {}
static var _loaded := false
static var _default_events := {}     ## дія → [InputEvent] з Input Map проєкту (для скидання)


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values.get(key, DEFAULTS.get(key))


## Змінює значення, одразу застосовує його й зберігає файл.
static func set_value(key: String, value: Variant, save_now := true) -> void:
	_ensure_loaded()
	_values[key] = value
	_apply_key(key)
	if save_now:
		save()


static func reset_all() -> void:
	_ensure_loaded()
	_values = DEFAULTS.duplicate()
	reset_controls(false)
	apply_all()
	save()


# ───────────────────────────────────────────── збереження

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values = DEFAULTS.duplicate()
	for action in REBINDABLE:
		if InputMap.has_action(action):
			_default_events[action] = InputMap.action_get_events(action).duplicate()
	var config := ConfigFile.new()
	if config.load(PATH) != OK:
		return
	for key in DEFAULTS:
		var section := _section(key)
		if config.has_section_key(section, key):
			var loaded: Variant = config.get_value(section, key)
			# тип збереженого значення має збігатися з типом за замовчуванням
			if typeof(loaded) == typeof(DEFAULTS[key]) or (typeof(loaded) in [TYPE_INT, TYPE_FLOAT] and typeof(DEFAULTS[key]) in [TYPE_INT, TYPE_FLOAT]):
				_values[key] = loaded
	for action in REBINDABLE:
		if config.has_section_key("controls", action):
			var event := _decode_event(config.get_value("controls", action))
			if event != null and InputMap.has_action(action):
				InputMap.action_erase_events(action)
				InputMap.action_add_event(action, event)


static func save() -> void:
	_ensure_loaded()
	var config := ConfigFile.new()
	for key in DEFAULTS:
		config.set_value(_section(key), key, _values.get(key, DEFAULTS[key]))
	for action in REBINDABLE:
		var events := InputMap.action_get_events(action)
		if events.size() > 0:
			var encoded: Variant = _encode_event(events[0])
			if encoded != null:
				config.set_value("controls", action, encoded)
	config.save(PATH)


static func _section(key: String) -> String:
	if key in ["window_mode", "vsync", "render_scale", "aa", "shadows", "fov"]:
		return "graphics"
	if key.ends_with("_volume") or key == "mute_all":
		return "audio"
	if key in ["mouse_sensitivity", "invert_y", "toggle_sprint"]:
		return "controls_misc"
	return "accessibility"


# ───────────────────────────────────────────── застосування

## Усе одразу: на старті гри і після «типових значень».
static func apply_all() -> void:
	_ensure_loaded()
	for key in DEFAULTS:
		_apply_key(key)


static func _apply_key(key: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var window := tree.root
	var headless := DisplayServer.get_name() == "headless"
	match key:
		"window_mode":
			if not headless:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if int(get_value(key)) == 1 else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			if not headless:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value(key)) else DisplayServer.VSYNC_DISABLED)
		"render_scale":
			window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			window.scaling_3d_scale = clampf(float(get_value(key)), 0.5, 1.0)
		"aa":
			var mode := int(get_value(key))
			window.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if mode == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
			window.msaa_3d = Viewport.MSAA_2X if mode == 2 else (Viewport.MSAA_4X if mode == 3 else Viewport.MSAA_DISABLED)
		"shadows":
			apply_scene(tree)
		"fov":
			tree.call_group("player", "apply_settings")
		"mute_all", "master_volume", "music_volume", "sfx_volume", "duck_volume", "player_volume", "environment_volume", "ui_volume":
			AudioBuses.ensure()
			if key == "mute_all":
				AudioBuses.apply_mute()
			else:
				AudioBuses.apply_key(key)
		"ui_scale":
			window.content_scale_factor = clampf(float(get_value(key)), 0.8, 1.2)
		"show_crosshair":
			apply_scene(tree)


## Налаштування, що чіпають вузли поточної сцени (тіні, приціл, гравець). Викликається при старті рівня.
static func apply_scene(tree: SceneTree) -> void:
	_ensure_loaded()
	for light in tree.root.find_children("*", "DirectionalLight3D", true, false):
		(light as DirectionalLight3D).shadow_enabled = bool(get_value("shadows"))
	for crosshair in tree.root.find_children("*", "DuckCrosshair", true, false):
		(crosshair as Control).visible = bool(get_value("show_crosshair"))
	tree.call_group("player", "apply_settings")


# ───────────────────────────────────────────── керування

static func reset_controls(save_now := true) -> void:
	_ensure_loaded()
	for action in REBINDABLE:
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		for event in _default_events.get(action, []):
			InputMap.action_add_event(action, event)
	if save_now:
		save()


## Призначає клавішу/кнопку миші дії. Якщо вона вже була в іншої дії, дії міняються місцями.
## Повертає назву дії, з якою помінялись (або "").
static func rebind(action: String, event: InputEvent) -> String:
	_ensure_loaded()
	var swapped := ""
	var previous := InputMap.action_get_events(action)
	var old_event: InputEvent = previous[0] if previous.size() > 0 else null
	for other in REBINDABLE:
		if other == action or not InputMap.has_action(other):
			continue
		for other_event in InputMap.action_get_events(other):
			if _same_input(other_event, event):
				InputMap.action_erase_events(other)
				if old_event != null:
					InputMap.action_add_event(other, old_event)
				swapped = other
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	save()
	return swapped


static func binding_text(action: String, uk := false) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "—"
	return event_text(events[0], uk)


static func event_text(event: InputEvent, uk := false) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var label: Key = DisplayServer.keyboard_get_keycode_from_physical(code) if DisplayServer.get_name() != "headless" else code
		var text := OS.get_keycode_string(label)
		return text if text != "" else OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "ЛКМ" if uk else "LMB"
			MOUSE_BUTTON_RIGHT: return "ПКМ" if uk else "RMB"
			MOUSE_BUTTON_MIDDLE: return "СКМ" if uk else "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "↑" if uk else "Wheel ↑"
			MOUSE_BUTTON_WHEEL_DOWN: return "↓" if uk else "Wheel ↓"
			var other: return "M%d" % other
	return event.as_text()


static func _same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := a as InputEventKey
		var kb := b as InputEventKey
		var ca: Key = ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var cb: Key = kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return ca == cb
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


static func _encode_event(event: InputEvent) -> Variant:
	if event is InputEventKey:
		var key := event as InputEventKey
		return ["key", int(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)]
	if event is InputEventMouseButton:
		return ["mouse", int((event as InputEventMouseButton).button_index)]
	return null


static func _decode_event(data: Variant) -> InputEvent:
	if not (data is Array) or (data as Array).size() != 2:
		return null
	var kind := str(data[0])
	var code := int(data[1])
	if kind == "key":
		var key := InputEventKey.new()
		key.physical_keycode = code as Key
		return key
	if kind == "mouse":
		var button := InputEventMouseButton.new()
		button.button_index = code as MouseButton
		return button
	return null
