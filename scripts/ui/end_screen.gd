class_name EndScreen
extends CanvasLayer

## Фінал кампанії: статистика → кінотитри (CreditsRoll) → подяка → головне меню.

const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")
const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@export var level_manager: LevelManager

var _root: ColorRect
var _title: Label
var _stats_card: PanelContainer
var _rows: VBoxContainer
var _star_row: HBoxContainer
var _footer: Label
var _page := 0          ## 0 = статистика, 1 = титри (CreditsRoll), 2 = подяка
var _opened_ms := 0
var _locale: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # працює на паузі (екран результатів)
	layer = 12
	_locale = get_node("/root/UILocale")
	if level_manager == null:
		level_manager = get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager == null:
		push_error("EndScreen: LevelManager не знайдено")
		return
	_build()
	level_manager.game_completed.connect(_show)
	level_manager.level_loading.connect(func(_level): _root.visible = false)
	if _locale != null and _locale.has_signal("language_changed"):
		_locale.language_changed.connect(_refresh_language)


func _unhandled_input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if Time.get_ticks_msec() - _opened_ms < 500:
		return   # щоб відкладена натиснута клавіша не пролистала екран одразу
	var is_escape := event.is_action_pressed("ui_cancel")
	var pressed: bool = is_escape or (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if is_escape and _page == 0:
		return   # Esc на статистиці нічого не робить
	_next_page()


func _build() -> void:
	_root = ColorRect.new()
	_root.color = Color(0.02, 0.03, 0.05, 0.94)
	_root.visible = false
	_root.theme = UI_THEME.build()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	_title = WIDGETS.label("", 44, UI_THEME.DUCK, 900)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	_star_row = WIDGETS.star_row(56.0)
	box.add_child(_star_row)
	_stats_card = PanelContainer.new()
	var card_style := StyleBoxFlat.new()          # на темному фоні картка непрозора, щоб текст читався
	card_style.bg_color = UI_THEME.PAPER
	card_style.set_corner_radius_all(20)
	card_style.content_margin_left = 24.0
	card_style.content_margin_right = 24.0
	card_style.content_margin_top = 16.0
	card_style.content_margin_bottom = 16.0
	card_style.anti_aliasing = true
	_stats_card.add_theme_stylebox_override("panel", card_style)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	_stats_card.add_child(_rows)
	box.add_child(_stats_card)
	_footer = WIDGETS.label("", 18, Color(UI_THEME.PAPER, 0.7), 700)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_footer)


func _show() -> void:
	_page = 0
	_opened_ms = Time.get_ticks_msec()
	_render()
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _next_page() -> void:
	match _page:
		0:
			_page = 1
			_root.visible = false
			_start_credits()
		2:
			_leave()


func _start_credits() -> void:
	AudioManager.play_music("music_credits", 2.0)
	var roll := CreditsRoll.new()
	roll.entries = _credit_entries()
	roll.skip_hint = GAME_LOCALE.text("credits_skip", _locale)
	add_child(roll)
	roll.finished.connect(func():
		roll.queue_free()
		_show_thanks())


func _credit_entries() -> Array:
	return CreditsRoll.final_entries(_locale)


func _show_thanks() -> void:
	AudioManager.play_music("music_ending", 2.0)
	_page = 2
	_opened_ms = Time.get_ticks_msec()
	_render()
	_root.visible = true


func _leave() -> void:
	_root.visible = false
	get_node("/root/SceneFlow").call("go_to_menu", MENU_SCENE)


func _refresh_language(_language_code := "") -> void:
	if _root != null and _root.visible:
		_render()


func _render() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	if _page == 0:
		var ids: Array = []
		for level in level_manager.levels:
			ids.append(level.level_id)
		var total_stars := GameSession.total_stars(ids)
		_title.text = GAME_LOCALE.text("all_complete", _locale)
		_star_row.visible = true
		_stats_card.visible = true
		# середня кількість зірок за доставку — для «підсумкової» оцінки
		var average := clampi(roundi(float(total_stars) / maxf(1.0, float(ids.size()))), 0, 5)
		WIDGETS.reveal_stars(_star_row, average)
		_add_row("check", "deliveries", "%d / %d" % [GameSession.completed_count(ids), ids.size()])
		_add_row("duck", "quality", "%d%%" % GameSession.average_quality(ids), false)
		_add_row("star_full", "stars", "%d / %d" % [total_stars, ids.size() * 5], false)
		_add_row("bread", "bread", str(GameSession.stat("bread_consumed")), false)
		_add_row("drop", "puddles", str(GameSession.stat("puddles_splashed")))
		_add_row("car", "hits", str(GameSession.stat("duck_hits")))
		_footer.text = GAME_LOCALE.text("press_credits", _locale)
	else:
		_title.text = GAME_LOCALE.text("thank_you", _locale)
		_star_row.visible = false
		_stats_card.visible = false
		_footer.text = GAME_LOCALE.text("thanks_you", _locale)


func _add_row(icon_key: String, text_key: String, value: String, mono := true) -> void:
	_rows.add_child(WIDGETS.stat_row(icon_key, GAME_LOCALE.text(text_key, _locale).to_upper(), value, UI_THEME.INK, mono))
