extends CanvasLayer

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const WIDGETS := preload("res://scripts/ui/ui_widgets.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

const TEXTS := {
	"hud_brand": {"en": "DUCKlivery™  ·  DELIVERY", "uk": "DUCKlivery™  ·  ДОСТАВКА"},
	"pickup": {"en": "PICK UP THE DUCK", "uk": "ЗАБЕРІТЬ КАЧКУ"},
	"attempt": {"en": "ATTEMPT", "uk": "СПРОБА"},
	"complete": {"en": "DELIVERY COMPLETE", "uk": "ДОСТАВКУ ВИКОНАНО"},
	"failed": {"en": "DELIVERY FAILED", "uk": "ДОСТАВКА НЕ ВДАЛАСЯ"},
	"quality": {"en": "DUCK QUALITY", "uk": "СТАН КАЧКИ"},
	"time": {"en": "DELIVERY TIME", "uk": "ЧАС ДОСТАВКИ"},
	"attempts": {"en": "ATTEMPTS", "uk": "СПРОБИ"},
	"new_best": {"en": "NEW PERSONAL BEST", "uk": "НОВИЙ ОСОБИСТИЙ РЕКОРД"},
	"bread_label": {"en": "BREAD EATEN", "uk": "ХЛІБА З'ЇДЕНО"},
	"puddles_label": {"en": "PUDDLES SPLASHED", "uk": "КАЛЮЖ ПОДОЛАНО"},
	"hits_label": {"en": "CAR INCIDENTS", "uk": "НАЇЗДИ МАШИН"},
	"no_hits": {"en": "NO CAR INCIDENTS", "uk": "БЕЗ НАЇЗДІВ"},
	"perfect": {"en": "PERFECT CONDITION", "uk": "ІДЕАЛЬНИЙ СТАН"},
	"level": {"en": "LEVEL", "uk": "РІВЕНЬ"},
	"unavailable": {"en": "ROUTE UNAVAILABLE", "uk": "МАРШРУТ НЕДОСТУПНИЙ"},
}

## Жарти за результатом: тон завжди відповідає оцінці, випадковий лише варіант.
const QUIPS := {
	5: {"en": ["THE DUCK TRUSTS YOU.", "THE DUCK WOULD LIKE TO WORK WITH YOU AGAIN.", "FIVE STARS. THE DUCK IS TELLING ITS FRIENDS."],
		"uk": ["КАЧКА ТОБІ ДОВІРЯЄ.", "КАЧКА ХОЧЕ ПРАЦЮВАТИ З ТОБОЮ ЗНОВУ.", "П'ЯТЬ ЗІРОК. КАЧКА РОЗПОВІДАЄ ДРУЗЯМ."]},
	4: {"en": ["THE DUCK IS REASONABLY IMPRESSED.", "SOLID WORK. THE DUCK NODS SLOWLY.", "THE DUCK HAS NO COMPLAINTS. YET."],
		"uk": ["КАЧКА ПОМІРНО ВРАЖЕНА.", "СОЛІДНО. КАЧКА ПОВІЛЬНО КИВАЄ.", "У КАЧКИ НЕМАЄ СКАРГ. ПОКИ ЩО."]},
	3: {"en": ["THE DUCK HAS MIXED FEELINGS.", "ACCEPTABLE. THE DUCK SIGHS.", "THE DUCK ARRIVED. THAT IS THE NICEST THING WE CAN SAY."],
		"uk": ["КАЧКА НЕ ВИЗНАЧИЛАСЯ.", "ПРИЙНЯТНО. КАЧКА ВИДИХАЄ.", "КАЧКА ДОБРАЛАСЯ. ЦЕ НАЙПРИЄМНІШЕ, ЩО МИ МОЖЕМО СКАЗАТИ."]},
	2: {"en": ["THE DUCK HAS FILED A NOTE.", "THE DUCK WOULD LIKE TO SPEAK TO A MANAGER.", "A FORM HAS BEEN SUBMITTED. IN TRIPLICATE."],
		"uk": ["КАЧКА ПОДАЛА СКАРГУ.", "КАЧКА ХОЧЕ ПОГОВОРИТИ З КЕРІВНИКОМ.", "ПОДАНО ФОРМУ. У ТРЬОХ ПРИМІРНИКАХ."]},
	1: {"en": ["WE WILL REVIEW YOUR EMPLOYMENT CONTRACT.", "THE DUCK SURVIVED. BARELY. HR HAS BEEN INFORMED.", "THE DUCK ARRIVED. THE DUCK REMEMBERS."],
		"uk": ["МИ ПЕРЕГЛЯНЕМО ТВОЮ УГОДУ.", "КАЧКА ВИЖИЛА. ЛЕДВЕ. HR ПОВІДОМЛЕНО.", "КАЧКА ДОБРАЛАСЯ. КАЧКА ЦЕ ЗАПАМ'ЯТАЄ."]},
	0: {"en": ["THE DUCK REQUESTS A RE-DELIVERY.", "THE DUCK IS STILL WAITING.", "PLEASE TRY AGAIN. THE DUCK IS PATIENT. MOSTLY."],
		"uk": ["КАЧКА ПРОСИТЬ ПОВТОРНУ ДОСТАВКУ.", "КАЧКА ДОСІ ЧЕКАЄ.", "СПРОБУЙ ЩЕ. КАЧКА ТЕРПЛЯЧА. ПЕРЕВАЖНО."]},
}

@export var manager: DeliveryManager

var _hud: Control
var _timer: Label
var _address: Label
var _quality: Label
var _bar: ProgressBar
var _attempt: Label
var _bread_box: HBoxContainer
var _bread_count: Label
var _toast_panel: PanelContainer
var _toast_icon: TextureRect
var _toast: Label
var _toast_time := 0.0
var _bar_tier := -1

var _results: ColorRect
var _card: Control
var _kicker: Label
var _title: Label
var _star_row: HBoxContainer
var _stats: VBoxContainer
var _badges: HFlowContainer
var _quip: Label
var _caption: Label
var _btn_home: Button
var _btn_retry: Button
var _btn_next: Button
var _final := false
var _quip_text := ""
var _stat_base := {}
var _level_manager: LevelManager
var _map: MapUI
var _locale: Node
var _player: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	add_to_group("delivery_ui")
	_locale = get_node_or_null("/root/UILocale")
	if manager == null and get_parent().has_node("DeliveryManager"):
		manager = get_parent().get_node("DeliveryManager") as DeliveryManager
	if manager == null:
		manager = get_tree().get_first_node_in_group("delivery_manager") as DeliveryManager
	if manager == null:
		push_error("DeliveryUI: DeliveryManager not found")
		return
	_build_hud()
	_build_results()
	_level_manager = get_tree().get_first_node_in_group("level_manager") as LevelManager
	_map = get_tree().get_first_node_in_group("map_ui") as MapUI
	if _level_manager == null:
		_level_manager = get_parent().get_node_or_null("LevelManager") as LevelManager
	_player = get_tree().get_first_node_in_group("player")
	manager.phase_changed.connect(_on_phase)
	manager.delivery_started.connect(func():
		_set_active_address()
		_snapshot_stats())
	# Панель результатів з'являється лише по results_ready (після паузи results_delay),
	# а до того показуємо короткий тост
	manager.delivery_completed.connect(func(_result): _hint(_t("complete"), 1.2, "check"))
	manager.delivery_failed.connect(func(_reason): _hint(_t("failed"), 1.0, "", true))
	if manager.phase == DeliveryManager.Phase.WAITING:
		_address.text = _t("pickup")
	if manager.duck != null:
		manager.duck.quality_changed.connect(_on_quality_changed)
	if _level_manager != null:
		_level_manager.results_ready.connect(_on_results_ready)
		_level_manager.level_loading.connect(func(_level):
			_results.visible = false
			_snapshot_stats())
		_level_manager.hint_requested.connect(_hint)
	else:
		push_warning("DeliveryUI: LevelManager is not in the scene tree")
	if _locale != null and _locale.has_signal("language_changed"):
		_locale.language_changed.connect(_refresh_language)
	_snapshot_stats()


func _process(delta: float) -> void:
	if manager == null:
		return
	_timer.text = _time(manager.delivery_time)
	var duck_quality := manager.duck.quality if manager.duck != null else 100.0
	_bar.value = duck_quality
	_quality.text = "%d%%" % roundi(duck_quality)
	_set_bar_tier(duck_quality)
	_attempt.visible = manager.attempts > 1
	_attempt.text = "%s %d" % [_t("attempt"), manager.attempts]
	_update_bread()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_panel.modulate.a = minf(1.0, _toast_time / 0.5)
	else:
		_toast_panel.visible = false


# ───────────────────────────────────────────── HUD

func _hud_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UI_THEME.PAPER, 0.93)
	style.border_color = Color(UI_THEME.INK, 0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 14.0
	style.content_margin_right = 16.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	style.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


func _build_hud() -> void:
	_hud = Control.new()
	_hud.theme = UI_THEME.build()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ліворуч угорі: адреса доставки
	var left := _hud_panel()
	left.position = Vector2(22.0, 20.0)
	left.custom_minimum_size = Vector2(330.0, 0.0)
	_hud.add_child(left)
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 12)
	left.add_child(left_row)
	left_row.add_child(WIDGETS.icon_rect("destination", 38.0))
	var left_text := VBoxContainer.new()
	left_text.add_theme_constant_override("separation", -2)
	left_row.add_child(left_text)
	left_text.add_child(WIDGETS.label(_t("hud_brand"), 13, UI_THEME.SAGE_DARK, 800))
	_address = WIDGETS.label("FEATHERS ST. 12A", 25, UI_THEME.INK, 900)
	left_text.add_child(_address)
	_attempt = WIDGETS.label("", 15, UI_THEME.ALERT, 800)
	left_text.add_child(_attempt)

	# праворуч угорі: таймер
	var right := _hud_panel()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -176.0
	right.offset_right = -22.0
	right.offset_top = 20.0
	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 10)
	right_row.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(right_row)
	right_row.add_child(WIDGETS.icon_rect("clock", 28.0, UI_THEME.INK))
	_timer = WIDGETS.label("00:00", 26, UI_THEME.INK, 900)
	right_row.add_child(_timer)
	_hud.add_child(right)

	# ліворуч унизу: стан качки + хліб
	var bottom := _hud_panel()
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 22.0
	bottom.offset_top = -84.0
	bottom.offset_bottom = -20.0
	_hud.add_child(bottom)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)
	row.add_child(WIDGETS.icon_rect("duck", 40.0))
	_bar = ProgressBar.new()
	_bar.max_value = 100.0
	_bar.value = 100.0
	_bar.custom_minimum_size = Vector2(150.0, 18.0)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.show_percentage = false
	row.add_child(_bar)
	_quality = WIDGETS.label("100%", 19, UI_THEME.INK, 800)
	_quality.custom_minimum_size = Vector2(52.0, 0.0)
	row.add_child(_quality)
	_bread_box = HBoxContainer.new()
	_bread_box.add_theme_constant_override("separation", 6)
	_bread_box.add_child(WIDGETS.icon_rect("bread", 34.0))
	_bread_count = WIDGETS.label("0/5", 19, UI_THEME.INK, 800)
	_bread_box.add_child(_bread_count)
	_bread_box.visible = false
	row.add_child(_bread_box)

	# повідомлення подій: угорі по центру, 2–3 с
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_top = 96.0
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.add_child(_toast_panel)
	var toast_row := HBoxContainer.new()
	toast_row.add_theme_constant_override("separation", 12)
	_toast_panel.add_child(toast_row)
	_toast_icon = WIDGETS.icon_rect("check", 30.0, UI_THEME.PAPER)
	toast_row.add_child(_toast_icon)
	_toast = WIDGETS.label("", 20, UI_THEME.PAPER, 800)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.custom_minimum_size = Vector2(380.0, 0.0)
	toast_row.add_child(_toast)
	_style_toast(false)


func _style_toast(alert: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UI_THEME.ALERT if alert else UI_THEME.INK, 0.94)
	style.set_corner_radius_all(16)
	style.content_margin_left = 16.0
	style.content_margin_right = 20.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	style.anti_aliasing = true
	_toast_panel.add_theme_stylebox_override("panel", style)


func _set_bar_tier(value: float) -> void:
	var tier := 0 if value > 60.0 else (1 if value > 30.0 else 2)
	if tier == _bar_tier:
		return
	_bar_tier = tier
	var colors := [UI_THEME.SAGE, UI_THEME.DUCK, UI_THEME.ALERT]
	var fill := StyleBoxFlat.new()
	fill.bg_color = colors[tier]
	fill.set_corner_radius_all(9)
	_bar.add_theme_stylebox_override("fill", fill)


func _update_bread() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var carried := int(_player.get("bread_count"))
	var limit := int(_player.get("max_bread"))
	var level_has_bread := false
	if _level_manager != null and _level_manager.current_level() != null:
		level_has_bread = str(_level_manager.current_level().get("bread_group")) != ""
	_bread_box.visible = carried > 0 or level_has_bread
	_bread_count.text = "%d/%d" % [carried, limit]


func _hint(text: String, seconds: float = 2.5, icon_key := "", alert := false, sound := "auto") -> void:
	var sound_id := ("ui_warning" if alert else "ui_prompt") if sound == "auto" else sound
	if sound_id != "":
		AudioManager.ui(sound_id)
	_toast.text = _with_bindings(text)
	_toast_icon.visible = icon_key != ""
	if icon_key != "":
		_toast_icon.texture = WIDGETS.ICONS.tinted(icon_key, UI_THEME.PAPER, 96)
	_style_toast(alert)
	_toast_time = seconds
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0


## Підставляє поточні клавіші замість [E] / [LMB] / [M] у текстах підказок (після перепризначення теж правдиво)
func _with_bindings(text: String) -> String:
	var uk := _language() == "uk"
	var result := text
	for pair in [["[E]", "interact"], ["[LMB]", "throw"], ["[M]", "map"]]:
		result = result.replace(str(pair[0]), "[%s]" % GameSettings.binding_text(str(pair[1]), uk))
	return result


## Коротка подія з іконкою (її викликають PromptHud та інші системи через групу delivery_ui)
func show_event(text: String, seconds: float = 2.5, icon_key := "", alert := false) -> void:
	_hint(text, seconds, icon_key, alert)


func _on_quality_changed(_value: float, change: float) -> void:
	if change < 0.0:
		_hint("%s %d" % [_t("quality"), roundi(change)], 2.5, "duck", true, "ui_quality_down")


# ───────────────────────────────────────────── результати

func _build_results() -> void:
	_results = ColorRect.new()
	_results.color = Color(UI_THEME.INK, 0.66)
	_results.visible = false
	_results.theme = UI_THEME.build()
	add_child(_results)
	_results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_results.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	var panel_style := (_results.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	panel_style.content_margin_top = 16.0
	panel_style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	_card = panel
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	_kicker = WIDGETS.label("", 16, UI_THEME.SAGE_DARK, 800)
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_kicker)
	_title = WIDGETS.label("", 36, UI_THEME.INK, 900)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_star_row = WIDGETS.star_row(64.0)
	box.add_child(_star_row)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 8)
	var stats_card := PanelContainer.new()
	stats_card.theme_type_variation = "Card"
	stats_card.add_child(_stats)
	box.add_child(stats_card)
	_badges = HFlowContainer.new()
	_badges.alignment = FlowContainer.ALIGNMENT_CENTER
	_badges.add_theme_constant_override("h_separation", 18)
	_badges.add_theme_constant_override("v_separation", 4)
	box.add_child(_badges)
	_quip = WIDGETS.label("", 19, UI_THEME.INK, 800)
	_quip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_quip)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	_btn_home = _result_button(buttons, "home", "home", _go_home)
	_btn_retry = _result_button(buttons, "retry", "replay", _restart_level)
	_btn_next = _result_button(buttons, "next", "next_delivery", _next_delivery, true)
	_caption = WIDGETS.label("", 20, UI_THEME.MUTED, 800)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.custom_minimum_size = Vector2(0.0, 28.0)
	box.add_child(_caption)


func _result_button(parent: Control, icon_key: String, caption_key: String, action: Callable, primary := false) -> Button:
	var button := WIDGETS.icon_button(icon_key, "", 92.0 if primary else 80.0, primary)
	button.pressed.connect(action)
	button.set_meta("caption_key", caption_key)
	button.mouse_entered.connect(func(): _show_caption(button))
	button.focus_entered.connect(func(): _show_caption(button))
	parent.add_child(button)
	return button


func _show_caption(button: Button) -> void:
	var key := str(button.get_meta("caption_key"))
	if button == _btn_next and _final:
		key = "finish_campaign"
	_caption.text = GAME_LOCALE.text(key, _locale)
	button.tooltip_text = _caption.text


func _snapshot_stats() -> void:
	_stat_base = {
		"bread": GameSession.stat("bread_consumed"),
		"puddles": GameSession.stat("puddles_splashed"),
		"hits": GameSession.stat("duck_hits"),
	}


func _stat_delta(key: String, stat_name: String) -> int:
	return maxi(0, GameSession.stat(stat_name) - int(_stat_base.get(key, 0)))


func _clear_stats() -> void:
	for container in [_stats, _badges]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func _add_badge(icon_key: String, text: String, color: Color = UI_THEME.SAGE_DARK, mono := true) -> void:
	var badge := HBoxContainer.new()
	badge.add_theme_constant_override("separation", 6)
	badge.add_child(WIDGETS.icon_rect(icon_key, 22.0, color if mono else null))
	badge.add_child(WIDGETS.label(text, 16, color, 800))
	_badges.add_child(badge)


func _on_results_ready(payload: Dictionary) -> void:
	var kind := str(payload.get("kind", "error"))
	if kind == "completed":
		_final = bool(payload.get("final", false))
		_on_complete(payload.get("result", {}) as Dictionary)
		var has_next := bool(payload.get("has_next", false))
		_btn_next.visible = has_next or _final
		_kicker.text = "%s %d  ·  %s" % [_t("level"), int(payload.get("level_number", 1)), str(payload.get("level_name", ""))]
		if bool(payload.get("new_best", false)):
			_add_badge("star_full", _t("new_best"), UI_THEME.DUCK_DARK, false)
		get_tree().paused = true
		_focus_primary()
	elif kind == "failed":
		_on_failed(str(payload.get("reason", "Delivery failed")))
		get_tree().paused = true
		_focus_primary()
	else:
		_present_card()
		_kicker.text = ""
		_title.text = _t("unavailable")
		_star_row.visible = false
		_clear_stats()
		_stats.add_child(WIDGETS.label(str(payload.get("message", "Unable to load the level.")), 18, UI_THEME.INK, 700))
		_quip.text = ""
		_btn_next.visible = false
		_btn_retry.visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _focus_primary() -> void:
	if _btn_next.visible:
		_btn_next.grab_focus()
	else:
		_btn_retry.grab_focus()


func _present_card() -> void:
	if not _results.visible:
		_results.visible = true
		AudioManager.ui("ui_panel_open")
		WIDGETS.pop_in(_card, 0.0, 0.3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_complete(result: Dictionary) -> void:
	_present_card()
	_title.text = _t("complete")
	_star_row.visible = true
	_clear_stats()
	var quality := int(result.get("quality", 100))
	_stats.add_child(WIDGETS.stat_row("clock", _t("time"), _time(float(result.get("time", 0.0)))))
	_stats.add_child(WIDGETS.stat_row("duck", _t("quality"), "%d%%" % quality, UI_THEME.INK, false))
	_stats.add_child(WIDGETS.stat_row("retry", _t("attempts"), str(int(result.get("attempts", 1)))))
	# додаткові показники — лише якщо механіка рівня справді відпрацювала
	var bread := _stat_delta("bread", "bread_consumed")
	var puddles := _stat_delta("puddles", "puddles_splashed")
	var hits := _stat_delta("hits", "duck_hits")
	if bread > 0:
		_stats.add_child(WIDGETS.stat_row("bread", _t("bread_label"), str(bread), UI_THEME.INK, false))
	if puddles > 0:
		_stats.add_child(WIDGETS.stat_row("drop", _t("puddles_label"), str(puddles)))
	if hits > 0:
		_stats.add_child(WIDGETS.stat_row("car", _t("hits_label"), str(hits), UI_THEME.ALERT))
	elif _level_has_traffic():
		_add_badge("check", _t("no_hits"))
	if quality >= 100:
		_add_badge("check", _t("perfect"))
	var count := int(result.get("stars", 1))
	_quip_text = _pick_quip(count)
	_quip.text = _quip_text
	_btn_next.visible = false
	_btn_retry.visible = true
	_caption.text = ""
	WIDGETS.reveal_stars(_star_row, count, func(i): AudioManager.ui_indexed("ui_star", i))


func _on_failed(reason: String) -> void:
	_present_card()
	_kicker.text = ""
	_title.text = _t("failed")
	_star_row.visible = false
	_clear_stats()
	_stats.add_child(WIDGETS.stat_row("duck", reason, "", UI_THEME.ALERT))
	_quip_text = _pick_quip(0)
	_quip.text = _quip_text
	_btn_next.visible = false
	_btn_retry.visible = true
	_caption.text = ""


func _level_has_traffic() -> bool:
	if _level_manager == null or _level_manager.current_level() == null:
		return false
	var data := _level_manager.current_level()
	return float(data.get("traffic_density")) > 0.0 and not bool(data.get("traffic_polite"))


func _pick_quip(stars: int) -> String:
	var options: Array = (QUIPS[clampi(stars, 0, 5)] as Dictionary).get(_language(), [])
	if options.is_empty():
		return ""
	return str(options[randi() % options.size()])


func _restart_level() -> void:
	get_tree().paused = false
	if _level_manager != null:
		_level_manager.restart_level()


func _go_home() -> void:
	_results.visible = false
	get_node("/root/SceneFlow").call("go_to_menu", MENU_SCENE)


func _next_delivery() -> void:
	if _final:
		if _level_manager != null:
			_results.visible = false      # світ лишається на паузі під фінальним екраном
			_level_manager.finish_game()
	elif _level_manager != null:
		_level_manager.next_level()


# ───────────────────────────────────────────── службове

func _set_active_address() -> void:
	if _level_manager != null:
		_address.text = _level_manager.current_address
	else:
		_address.text = "DELIVERY IN PROGRESS"


func _on_phase(phase: DeliveryManager.Phase) -> void:
	if phase == DeliveryManager.Phase.WAITING:
		_address.text = _t("pickup")
	elif manager.destination != null:
		var display_address := str(manager.destination.get("_address"))
		if display_address.is_empty() and _level_manager != null:
			display_address = _level_manager.current_address
		_address.text = display_address if not display_address.is_empty() else "DELIVERY IN PROGRESS"


func _time(seconds: float) -> String:
	var total := int(seconds)
	return "%02d:%02d" % [floori(float(total) / 60.0), total % 60]


func _refresh_language(_language_code := "") -> void:
	# мову не можна змінити на екрані результатів, тож оновлюємо лише HUD
	if _address != null and manager != null and manager.phase == DeliveryManager.Phase.WAITING:
		_address.text = _t("pickup")
	if _attempt != null and manager != null:
		_attempt.text = "%s %d" % [_t("attempt"), manager.attempts]


func _language() -> String:
	return "en" if _locale == null else str(_locale.get("locale_code"))


func _t(key: String) -> String:
	var entry: Dictionary = TEXTS.get(key, {})
	return str(entry.get(_language(), entry.get("en", key)))
