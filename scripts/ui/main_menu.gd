extends Control

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const ICONS := preload("res://scripts/ui/icon_library.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")
const BIG_LOGO := preload("res://assets/ui/icons/big_logo.png")
const DUCK_TEXTURE := preload("res://assets/ui/icons/duck.png")
const GAME_SCENE := "res://scenes/levels/level_01.tscn"
const LEVEL_IDS: Array[String] = ["level_1", "level_2", "level_3", "level_4", "level_5"]
const VERSION_TEXT := "v1.0.0 — DUCKrelease!"

var _locale: Node
var _stack: VBoxContainer
var _tagline: Label
var _footer: Label
var _duck: TextureRect
var _language_button: Button
var _page := "main"
var _time := 0.0
var _backdrop_container: SubViewportContainer
var _backdrop_shown := false


func _ready() -> void:
	_locale = get_node("/root/UILocale")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UI_THEME.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_backdrop()
	_build()
	_show_main()
	AudioManager.play_music("music_menu", 2.5)


func _process(delta: float) -> void:
	_time += delta
	if _duck != null:
		_duck.position.y = sin(_time * 1.7) * 5.0            # качка легко погойдується
		_duck.rotation = sin(_time * 0.9) * 0.025
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _page != "main":
		get_viewport().set_input_as_handled()
		_show_main()


## 3D-фон у SubViewport під усім інтерфейсом; з'являється плавно, щойно місто завантажилось
func _build_backdrop() -> void:
	_backdrop_container = SubViewportContainer.new()
	_backdrop_container.stretch = true
	_backdrop_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_container.modulate.a = 0.0
	add_child(_backdrop_container)
	move_child(_backdrop_container, 0)
	_backdrop_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.scaling_3d_scale = clampf(float(GameSettings.get_value("render_scale")), 0.5, 1.0)
	_backdrop_container.add_child(viewport)
	var backdrop := MenuBackdrop.new()
	viewport.add_child(backdrop)
	backdrop.ready_to_show.connect(func():
		_backdrop_shown = true
		if _duck != null:
			_duck.visible = false
		var tween := create_tween()
		tween.tween_property(_backdrop_container, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE))


func _draw() -> void:
	if _backdrop_shown:
		return
	var view := size
	draw_rect(Rect2(Vector2.ZERO, view), Color("#D9E7D1"))
	# хмари
	for i in 4:
		var cx := fposmod(float(i) * view.x * 0.31 + _time * (10.0 + i * 3.0), view.x + 240.0) - 120.0
		var cy := view.y * (0.12 + 0.08 * float(i % 3))
		draw_circle(Vector2(cx, cy), 26.0, Color(1, 1, 1, 0.55))
		draw_circle(Vector2(cx + 30.0, cy + 6.0), 22.0, Color(1, 1, 1, 0.55))
		draw_circle(Vector2(cx - 28.0, cy + 8.0), 20.0, Color(1, 1, 1, 0.55))
	var horizon := view.y * 0.68
	draw_rect(Rect2(0.0, horizon, view.x, view.y - horizon), Color("#C5D3B7"))
	for i in 10:
		var x := float(i) * view.x / 8.5 - 30.0
		var height := view.y * (0.12 + float((i * 7) % 5) * 0.035)
		var building_color := Color("#A8BDA5") if i % 2 == 0 else Color("#B7C5AA")
		draw_rect(Rect2(x, horizon - height, view.x * 0.085, height), building_color)
		for row in 3:
			for col in 2:
				draw_rect(Rect2(x + 14.0 + col * 27.0, horizon - height + 18.0 + row * 26.0, 8.0, 10.0), Color(UI_THEME.PAPER, 0.8))
	var sun := Vector2(view.x * 0.47, view.y * 0.17)
	draw_circle(sun, 42.0 + sin(_time * 0.6) * 2.0, Color(UI_THEME.DUCK, 0.9))
	draw_arc(sun, 56.0, _time * 0.12, _time * 0.12 + PI * 1.65, 64, Color(UI_THEME.SAGE, 0.7), 3.0, true)
	# тінь під качкою
	if _duck != null:
		var feet := _duck.get_global_rect()
		draw_ellipse_shadow(Vector2(feet.position.x + feet.size.x * 0.5, feet.position.y + feet.size.y * 0.97), feet.size.x * 0.34)


func draw_ellipse_shadow(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var angle := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.16))
	draw_colored_polygon(points, Color(UI_THEME.INK, 0.16))


# ───────────────────────────────────────────── каркас

func _build() -> void:
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 44)
	margin.add_theme_constant_override("margin_bottom", 54)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 40)
	margin.add_child(split)

	# ліворуч: логотип, гасло, качка
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	split.add_child(left)
	var logo := TextureRect.new()
	logo.texture = BIG_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	var logo_width := 540.0
	logo.custom_minimum_size = Vector2(logo_width, logo_width * float(BIG_LOGO.get_height()) / float(BIG_LOGO.get_width()))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(logo)
	_tagline = WIDGETS.label("", 24, UI_THEME.INK, 800)
	var tagline_plate := PanelContainer.new()          # паперова плашка, щоб гасло читалось на 3D-фоні
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(UI_THEME.PAPER, 0.86)
	plate_style.set_corner_radius_all(14)
	plate_style.content_margin_left = 16.0
	plate_style.content_margin_right = 16.0
	plate_style.content_margin_top = 6.0
	plate_style.content_margin_bottom = 7.0
	plate_style.anti_aliasing = true
	tagline_plate.add_theme_stylebox_override("panel", plate_style)
	tagline_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tagline_plate.add_child(_tagline)
	left.add_child(tagline_plate)
	var duck_area := Control.new()
	duck_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	duck_area.custom_minimum_size = Vector2(0.0, 110.0)    # 3D-качка живе у фоні, тут місце потрібне лише 2D-запасному варіанту
	left.add_child(duck_area)
	_duck = TextureRect.new()
	_duck.texture = DUCK_TEXTURE
	_duck.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_duck.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_duck.custom_minimum_size = Vector2(250.0, 250.0)
	_duck.size = Vector2(250.0, 250.0)
	_duck.pivot_offset = Vector2(125.0, 230.0)
	_duck.modulate = UI_THEME.DUCK      # пласка жовта качка з файлу → тепле золото палітри
	duck_area.add_child(_duck)
	_duck.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_duck.offset_left = 30.0
	_duck.offset_right = 280.0
	_duck.offset_top = -250.0
	_duck.offset_bottom = 0.0

	# праворуч: меню
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470.0, 0.0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	split.add_child(panel)
	_stack = VBoxContainer.new()
	_stack.add_theme_constant_override("separation", 10)
	panel.add_child(_stack)

	# мова — у правому верхньому куті
	_language_button = WIDGETS.menu_button("globe", "", false)
	_language_button.custom_minimum_size = Vector2(0.0, 48.0)
	_language_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_language_button.pressed.connect(_toggle_language)
	add_child(_language_button)
	_language_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_language_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # росте ліворуч, не за край екрана
	_language_button.offset_right = -24.0
	_language_button.offset_left = -24.0
	_language_button.offset_top = 20.0
	_language_button.offset_bottom = 68.0

	_footer = WIDGETS.label("", 16, UI_THEME.INK, 700)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_footer)
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_footer.offset_top = -38.0
	_footer.offset_bottom = -10.0
	var version := WIDGETS.label(VERSION_TEXT, 14, Color(UI_THEME.INK, 0.55), 800)
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)   # у куті, але вище за © рядок
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -22.0
	version.offset_left = -22.0
	version.offset_top = -32.0
	version.offset_bottom = -10.0
	_apply_texts()


func _text(key: String) -> String:
	return str(_locale.call("text", key))


func _gt(key: String) -> String:
	return GAME_LOCALE.text(key, _locale)


func _apply_texts() -> void:
	_tagline.text = _text("tagline")
	_footer.text = _text("footer")
	_language_button.text = _text("language")


# ───────────────────────────────────────────── сторінки

func _begin_page(page: String, title_key := "") -> void:
	_page = page
	for child in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	if title_key != "":
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 14)
		var back := WIDGETS.icon_button("back", _text("back"), 54.0)
		back.pressed.connect(_show_main)
		header.add_child(back)
		var title := WIDGETS.label(_text(title_key), 26, UI_THEME.INK, 900)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		header.add_child(title)
		_stack.add_child(header)
		WIDGETS.pop_in(header, 0.0, 0.2)


func _add(control: Control) -> void:
	_stack.add_child(control)
	WIDGETS.pop_in(control, 0.04 * float(_stack.get_child_count() - 1))


func _menu_button(icon_key: String, text: String, action: Callable, primary := false) -> Button:
	var button := WIDGETS.menu_button(icon_key, text, primary)
	button.pressed.connect(action)
	_add(button)
	return button


func _show_main() -> void:
	_begin_page("main")
	var first := _menu_button("play", _text("new_delivery"), _start_game, true)
	_menu_button("levels", _text("select_level"), _show_levels)
	_menu_button("stats", _text("statistics"), _show_statistics)
	_menu_button("settings", _text("settings"), _open_settings)
	_menu_button("credits", _text("credits"), _show_credits)
	var quit_button := _menu_button("quit", _text("quit"), func(): get_tree().quit())
	quit_button.set_meta("click_sound", "ui_quit")
	first.grab_focus.call_deferred()


func _show_levels() -> void:
	_begin_page("levels", "select_level")
	for i in LEVEL_IDS.size():
		_add(_level_card(i))


func _level_card(index: int) -> Button:
	var level_id := LEVEL_IDS[index]
	var unlocked := index == 0 or GameSession.is_completed(LEVEL_IDS[index - 1])
	var stars := int(GameSession.stars(level_id))
	var card := Button.new()
	card.custom_minimum_size = Vector2(0.0, 72.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.disabled = not unlocked
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.pressed.connect(func(): _start_level(index))
	card.set_meta("click_sound", "ui_level_select")
	WIDGETS.juice(card)

	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right"]:
		inner.add_theme_constant_override("margin_" + edge, 12)
	for edge in ["top", "bottom"]:
		inner.add_theme_constant_override("margin_" + edge, 8)
	card.add_child(inner)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)

	var badge := PanelContainer.new()
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = UI_THEME.DUCK if unlocked else Color(UI_THEME.MUTED, 0.35)
	badge_style.set_corner_radius_all(22)
	badge_style.content_margin_left = 0.0
	badge_style.content_margin_right = 0.0
	badge_style.content_margin_top = 0.0
	badge_style.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.custom_minimum_size = Vector2(44.0, 44.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := WIDGETS.label(str(index + 1), 22, UI_THEME.INK, 900)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(number)
	row.add_child(badge)

	var title := WIDGETS.label(_text("level_%d" % (index + 1)), 17, UI_THEME.INK, 800)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(title)

	if unlocked:
		var star_row := WIDGETS.star_row(20.0, 5, 1)
		star_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		WIDGETS.set_stars(star_row, stars)
		row.add_child(star_row)
	else:
		row.add_child(WIDGETS.icon_rect("lock", 28.0, Color(UI_THEME.MUTED, 0.9)))
	if not unlocked:
		inner.modulate = Color(1, 1, 1, 0.7)
	return card


func _show_statistics() -> void:
	_begin_page("stats", "statistics")
	var ids: Array[String] = LEVEL_IDS.duplicate()
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	card.add_child(rows)
	rows.add_child(WIDGETS.stat_row("check", _text("deliveries"), "%d / 5" % GameSession.completed_count(ids)))
	rows.add_child(WIDGETS.stat_row("duck", _text("average_quality"), "%d%%" % GameSession.average_quality(ids), UI_THEME.INK, false))
	rows.add_child(WIDGETS.stat_row("star_full", _text("stars"), "%d / 25" % GameSession.total_stars(ids), UI_THEME.INK, false))
	rows.add_child(WIDGETS.stat_row("bread", _gt("bread").to_upper(), str(GameSession.stat("bread_consumed")), UI_THEME.INK, false))
	rows.add_child(WIDGETS.stat_row("drop", _gt("puddles").to_upper(), str(GameSession.stat("puddles_splashed"))))
	rows.add_child(WIDGETS.stat_row("car", _gt("hits").to_upper(), str(GameSession.stat("duck_hits"))))
	_add(card)


func _open_settings() -> void:
	var overlay := SettingsOverlay.open(self)
	overlay.closed.connect(func():
		_apply_texts()          # мову могли змінити в налаштуваннях
		_refresh_page())


func _show_credits() -> void:
	_begin_page("credits", "credits")
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	card.add_child(rows)
	for key in ["design", "duck_ai", "quacks", "no_ducks_harmed"]:
		var lines := _gt(key).split("\n")
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 0)
		block.add_child(WIDGETS.label(lines[0], 14, UI_THEME.MUTED, 800))
		for i in range(1, lines.size()):
			var line := WIDGETS.label(lines[i], 19, UI_THEME.INK, 800)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			block.add_child(line)
		rows.add_child(block)
	_add(card)


# ───────────────────────────────────────────── дії

func _toggle_language() -> void:
	var next_language := "uk" if str(_locale.get("locale_code")) == "en" else "en"
	_locale.call("set_language", next_language)
	_apply_texts()
	_refresh_page()


func _refresh_page() -> void:
	match _page:
		"levels": _show_levels()
		"stats": _show_statistics()
		"credits": _show_credits()
		_: _show_main()


func _start_game() -> void:
	_start_level(0)


func _start_level(index: int) -> void:
	get_tree().set_meta("start_level", index)
	# wipe → екран завантаження → гра (SceneFlow сам вантажить сцену у фоні)
	get_node("/root/SceneFlow").call("start_game", GAME_SCENE)
