extends RefCounted

## Спільні будівельні блоки UI: кнопки з піктограмами, зірки, рядки статистики, «соковиті» анімації.

const ICONS := preload("res://scripts/ui/icon_library.gd")
const THEME := preload("res://scripts/ui/ui_theme.gd")


# ───────────────────────────────────────────── кнопки

## Кнопка «піктограма + текст зліва» (головне меню).
static func menu_button(icon_key: String, text: String, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = ICONS.tinted(icon_key, THEME.INK, 64)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 58.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		button.theme_type_variation = "PrimaryButton"
		button.set_meta("click_sound", "ui_confirm")
	juice(button)
	return button


## Квадратна кнопка лише з піктограмою. Назва — у tooltip (і в підписі, якщо екран його показує).
static func icon_button(icon_key: String, tooltip: String, size_px := 84.0, primary := false) -> Button:
	var button := Button.new()
	button.icon = ICONS.tinted(icon_key, THEME.INK, 96)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(size_px, size_px)
	button.tooltip_text = tooltip
	button.add_theme_constant_override("icon_max_width", int(size_px * 0.62))
	button.theme_type_variation = "PrimaryIconButton" if primary else "IconButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if icon_key == "back":
		button.set_meta("click_sound", "ui_back")
	elif primary:
		button.set_meta("click_sound", "ui_confirm")
	juice(button)
	return button


## Короткі анімації: наведення — трохи збільшується, натискання — стискається.
static func juice(button: BaseButton) -> void:
	button.resized.connect(func(): button.pivot_offset = button.size * 0.5)
	button.pivot_offset = button.size * 0.5
	var animate := func(target: float, time: float) -> void:
		if button.disabled:
			target = 1.0
		if button.has_meta("juice_tween"):
			var old: Variant = button.get_meta("juice_tween")
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
		var tween := button.create_tween()
		tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2.ONE * target, time)
		button.set_meta("juice_tween", tween)
	button.mouse_entered.connect(func():
		animate.call(1.04, 0.14)
		if not button.disabled:
			AudioManager.ui("ui_hover"))
	button.pressed.connect(func(): AudioManager.ui(str(button.get_meta("click_sound", "ui_click"))))
	button.mouse_exited.connect(func(): animate.call(1.0, 0.14))
	button.focus_entered.connect(func(): animate.call(1.04, 0.14))
	button.focus_exited.connect(func(): animate.call(1.0, 0.14))
	button.button_down.connect(func(): animate.call(0.94, 0.07))
	button.button_up.connect(func(): animate.call(1.04 if button.is_hovered() else 1.0, 0.12))


# ───────────────────────────────────────────── підписи

static func label(text: String, font_size := 20, color := THEME.INK, weight := 600) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	var font := THEME.font(weight)
	if font != null:
		node.add_theme_font_override("font", font)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func icon_rect(icon_key: String, size_px: float, color: Variant = null) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = ICONS.get_icon(icon_key) if color == null else ICONS.tinted(icon_key, color, 96)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size_px, size_px)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


## Рядок «піктограма · назва ........ значення»
static func stat_row(icon_key: String, text: String, value: String, tint: Color = THEME.INK, mono := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_rect(icon_key, 30.0, tint if mono else null))
	var name_label := label(text, 19, THEME.MUTED if tint == THEME.INK else tint, 700)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(label(value, 22, tint, 800))
	return row


# ───────────────────────────────────────────── зірки

## Ряд із n зірок (порожніх). Заповнення — reveal_stars().
static func star_row(size_px := 64.0, total := 5, gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in total:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(size_px, size_px)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var empty := icon_rect("star_empty", size_px)
		empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(empty)
		var full := icon_rect("star_full", size_px)
		full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		full.pivot_offset = Vector2(size_px, size_px) * 0.5
		full.visible = false
		full.name = "Full"
		holder.add_child(full)
		row.add_child(holder)
	return row


## Миттєво виставити кількість зірок (без анімації).
static func set_stars(row: HBoxContainer, filled: int) -> void:
	for i in row.get_child_count():
		var full := row.get_child(i).get_node("Full") as Control
		full.visible = i < filled
		full.scale = Vector2.ONE
		full.rotation = 0.0


## Зірки з'являються по черзі, кожна «вистрибує». on_star(i) — гачок для звуку.
static func reveal_stars(row: HBoxContainer, filled: int, on_star: Callable = Callable()) -> void:
	set_stars(row, 0)
	for i in filled:
		await row.get_tree().create_timer(1.1, true).timeout
		if not is_instance_valid(row) or not row.is_visible_in_tree():
			return
		var full := row.get_child(i).get_node("Full") as Control
		full.visible = true
		full.scale = Vector2.ONE * 0.2
		full.rotation = -0.5
		var tween := full.create_tween().set_parallel(true)
		tween.tween_property(full, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(full, "rotation", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if on_star.is_valid():
			on_star.call(i)


# ───────────────────────────────────────────── анімація появи

## М'яка поява: прозорість + невелике збільшення (не конфліктує з контейнерами).
static func pop_in(control: Control, delay := 0.0, duration := 0.26) -> void:
	control.modulate.a = 0.0
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func():
		control.pivot_offset = control.size * 0.5
		control.scale = Vector2.ONE * 0.94)
	tween.set_parallel(true)
	tween.tween_property(control, "modulate:a", 1.0, duration)
	tween.tween_property(control, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
