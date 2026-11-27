class_name MapUI
extends CanvasLayer

signal map_opened
signal map_closed

const UI_THEME := preload("res://scripts/ui/ui_theme.gd")
const ICONS := preload("res://scripts/ui/icon_library.gd")
const GAME_LOCALE := preload("res://scripts/ui/game_locale.gd")

@export var manager: DeliveryManager

@export_group("Межі карти у світі")
@export var world_top_left: Node3D        ## Необов'язково: два Marker3D у кутах карти
@export var world_bottom_right: Node3D
@export var fallback_rect := Rect2(-50, -50, 100, 100)   ## x, z, ширина, глибина (якщо маркерів немає)
@export_group("Фон")
@export var map_texture: Texture2D        ## Своя картинка (вирівняна по межах); порожньо = знімок зверху
@export var capture_width := 1600

var is_open := false

var _canvas: Control
var _viewport: SubViewport
var _world_rect := Rect2()
var _map_rect := Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11      # над HUD: карта закриває весь екран
	add_to_group("map_ui")
	if manager == null and get_parent().has_node("DeliveryManager"):
		manager = get_parent().get_node("DeliveryManager") as DeliveryManager
	visible = false
	if manager == null:
		manager = get_tree().get_first_node_in_group("delivery_manager") as DeliveryManager
	_world_rect = _compute_world_rect()

	_canvas = Control.new()
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)

	if map_texture == null:
		_setup_capture()
		refresh_map.call_deferred()

	_connect_level_manager.call_deferred()


func _connect_level_manager() -> void:
	# відкладено: у _ready MapUI вузол LevelManager ще не додано до групи
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager != null:
		level_manager.level_loading.connect(func(_level): close_map())
		level_manager.results_ready.connect(func(_payload): close_map())


## Для компаса: та сама знімка міста зверху, що й на повній мапі
func get_capture_texture() -> Texture2D:
	if map_texture != null:
		return map_texture
	if _viewport != null:
		return _viewport.get_texture()
	return null


func get_world_rect() -> Rect2:
	return _world_rect

func _process(_delta: float) -> void:
	if is_open:
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not is_open:
		return
	if get_tree().get_first_node_in_group("delivery_ui") != null:
		var ui := get_tree().get_first_node_in_group("delivery_ui") as Node
		var results: Control = ui.get("_results")
		if results != null and results.visible:
			return
	if event.is_action_pressed("map"):
		if is_open:
			close_map()
		else:
			open_map()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close_map()


func open_map() -> void:
	if is_open:
		return
	if get_tree().paused:
		return
	# Під час екрана результатів/провалу карту не відкриваємо
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager != null and level_manager.state != LevelManager.State.READY \
			and level_manager.state != LevelManager.State.DELIVERY_ACTIVE:
		return
	is_open = true
	visible = true
	if manager != null and manager.player != null:
		manager.player.controls_enabled = false
		get_tree().paused = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.ui("ui_map_open")
	map_opened.emit()


func close_map() -> void:
	if not is_open:
		return
	AudioManager.ui("ui_map_close")
	is_open = false
	visible = false
	if manager != null and manager.player != null:
		manager.player.controls_enabled = true
	var results_open := false
	var ui := get_tree().get_first_node_in_group("delivery_ui") as Node
	if ui != null:
		var overlay: Control = ui.get("_results")
		results_open = overlay != null and overlay.visible
	var pause_open := false
	var pause_node := get_tree().get_first_node_in_group("pause_overlay") as CanvasLayer
	if pause_node != null:
		pause_open = pause_node.visible
	get_tree().paused = results_open or pause_open
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager != null and not results_open and not pause_open \
			and (level_manager.state == LevelManager.State.READY or level_manager.state == LevelManager.State.DELIVERY_ACTIVE):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	map_closed.emit()


## Перезнімає карту (наприклад, після зміни міста)
func refresh_map() -> void:
	if _viewport == null:
		return
	await get_tree().process_frame
	# На час знімка ховаємо рухомі об'єкти, щоб їх не було «намальовано» на карті
	var hidden: Array[Node3D] = []
	if manager != null:
		for node: Node3D in [manager.player, manager.duck, manager.destination]:
			if node != null and node.visible:
				node.visible = false
				hidden.append(node)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for node in hidden:
		node.visible = true


# ─────────────────────────── Знімок зверху ───────────────────────────

func _setup_capture() -> void:
	var aspect := _world_rect.size.x / _world_rect.size.y
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(capture_width, maxi(1, roundi(capture_width / aspect)))
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = _world_rect.size.y
	cam.far = 300.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.11, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	cam.environment = env
	_viewport.add_child(cam)

	var center := _world_rect.get_center()
	cam.global_position = Vector3(center.x, 120.0, center.y)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)   # дивимось униз, верх карти = -Z


func _compute_world_rect() -> Rect2:
	if world_top_left != null and world_bottom_right != null:
		var a := Vector2(world_top_left.global_position.x, world_top_left.global_position.z)
		var b := Vector2(world_bottom_right.global_position.x, world_bottom_right.global_position.z)
		return Rect2(a, b - a).abs()
	var city := get_tree().get_first_node_in_group("city") as City
	if city != null:
		return city.map_rect	
	return fallback_rect


# ───────────────────────────── Малювання ─────────────────────────────

func _to_map(world_pos: Vector3) -> Vector2:
	var uv := (Vector2(world_pos.x, world_pos.z) - _world_rect.position) / _world_rect.size
	uv = uv.clamp(Vector2.ZERO, Vector2.ONE)
	return _map_rect.position + uv * _map_rect.size


func _on_canvas_draw() -> void:
	var view_size := _canvas.size
	_canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.03, 0.04, 0.05, 0.92))

	# Прямокутник карти: вписуємо зі збереженням пропорцій
	var aspect := _world_rect.size.x / _world_rect.size.y
	var avail := view_size - Vector2(160.0, 240.0)
	var w := minf(avail.x, avail.y * aspect)
	var h := w / aspect
	_map_rect = Rect2((view_size - Vector2(w, h)) * 0.5 + Vector2(0.0, -4.0), Vector2(w, h))

	var tex: Texture2D = map_texture
	if tex == null and _viewport != null:
		tex = _viewport.get_texture()
	if tex != null:
		_canvas.draw_texture_rect(tex, _map_rect, false)
	_canvas.draw_rect(_map_rect, Color(1, 1, 1, 0.9), false, 3.0)

	var font: Font = UI_THEME.font(800)
	_draw_chrome(font, view_size)
	_draw_street_names(font)
	if manager == null:
		return
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	# Duck Factory
	if level_manager != null and level_manager.factory_position != Vector3.ZERO:
		var f := _to_map(level_manager.factory_position)
		_canvas.draw_rect(Rect2(f - Vector2(9, 9), Vector2(18, 18)), Color(1.0, 0.8, 0.2))
		_canvas.draw_rect(Rect2(f - Vector2(9, 9), Vector2(18, 18)), Color.BLACK, false, 2.0)
		_label_at(font, f + Vector2(14, -12), "DUCK FACTORY")

	_draw_icon_markers(font, level_manager)

	# Гравець: стрілка в напрямку погляду
	if manager.player != null:
		var fwd := -manager.player.global_transform.basis.z
		var dir := Vector2(fwd.x, fwd.z).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var c := _to_map(manager.player.global_position)
		var pts := PackedVector2Array([c + dir * 16.0, c - dir * 9.0 + perp * 9.0, c - dir * 9.0 - perp * 9.0])
		_canvas.draw_colored_polygon(pts, Color.WHITE)
		pts.append(pts[0])
		_canvas.draw_polyline(pts, Color.BLACK, 2.0)
		_label_at(font, c + Vector2(14, 22), "YOU")


## Заголовок і легенда (піктограми ті самі, що на компасі й у HUD)
func _draw_chrome(font: Font, view_size: Vector2) -> void:
	var locale := get_node_or_null("/root/UILocale")
	var title := GAME_LOCALE.text("map_title", locale)
	var title_size := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 38)
	var map_icon := ICONS.tinted("map", UI_THEME.PAPER, 96)
	var group_width := 44.0 + 12.0 + title_size.x
	var x0 := (view_size.x - group_width) * 0.5
	if map_icon != null:
		_canvas.draw_texture_rect(map_icon, Rect2(Vector2(x0, 26.0), Vector2(44.0, 44.0)), false)
	_canvas.draw_string(font, Vector2(x0 + 56.0, 62.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, UI_THEME.PAPER)

	# легенда — «паперова» плашка знизу по центру
	var entries: Array = [
		["destination", GAME_LOCALE.text("map_destination", locale)],
		["duck", GAME_LOCALE.text("map_duck", locale)],
		["bread", GAME_LOCALE.text("map_bread", locale)],
		["you", GAME_LOCALE.text("map_you", locale)],
	]
	var icon_px := 30.0
	var gap := 8.0
	var spacing := 26.0
	var widths: Array[float] = []
	var total := 0.0
	for entry in entries:
		var w := icon_px + gap + font.get_string_size(str(entry[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		widths.append(w)
		total += w
	total += spacing * float(entries.size() - 1)
	var panel_rect := Rect2(Vector2((view_size.x - total) * 0.5 - 24.0, view_size.y - 96.0), Vector2(total + 48.0, 52.0))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(UI_THEME.PAPER, 0.96)
	panel.set_corner_radius_all(18)
	panel.anti_aliasing = true
	_canvas.draw_style_box(panel, panel_rect)
	var x := panel_rect.position.x + 24.0
	var cy := panel_rect.position.y + panel_rect.size.y * 0.5
	for i in entries.size():
		var key := str(entries[i][0])
		var icon_rect := Rect2(Vector2(x, cy - icon_px * 0.5), Vector2(icon_px, icon_px))
		if key == "you":
			var c := icon_rect.get_center()
			var pts := PackedVector2Array([c + Vector2(0, -12), c + Vector2(10, 11), c + Vector2(-10, 11)])
			_canvas.draw_colored_polygon(pts, Color.WHITE)
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			_canvas.draw_polyline(outline, UI_THEME.INK, 2.5)
		else:
			var texture := ICONS.get_icon(key)
			if texture != null:
				_canvas.draw_texture_rect(texture, icon_rect, false)
		_canvas.draw_string(font, Vector2(x + icon_px + gap, cy + 7.0), str(entries[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI_THEME.INK)
		x += widths[i] + spacing
	_canvas.draw_string(font, Vector2(0.0, view_size.y - 20.0), GAME_LOCALE.text("map_close", locale) % GameSettings.binding_text("map", str(locale.get("locale_code")) == "uk" if locale != null else false),
		HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 17, Color(UI_THEME.PAPER, 0.65))


## Іконки destination / duck / bread (ті самі, що на компасі) + підказка й курсор-«рука» при наведенні
func _draw_icon_markers(font: Font, level_manager: LevelManager) -> void:
	var mouse := _canvas.get_local_mouse_position()
	var hover_label := ""
	var hover_pos := Vector2.ZERO
	var phase := fmod(Time.get_ticks_msec() * 0.0012, 1.0)
	for m in MapMarkers.gather(get_tree()):
		var p := _to_map(m["pos"])
		var size_px := 26.0 if m["kind"] == "bread" else 40.0
		if m["pulse"]:
			_canvas.draw_arc(p, size_px * (0.7 + 0.6 * phase), 0.0, TAU, 32, Color(1.0, 0.85, 0.2, 1.0 - phase), 3.0)
		var tex: Texture2D = m["icon"]
		if tex != null:
			_canvas.draw_texture_rect(tex, Rect2(p - Vector2(size_px, size_px) * 0.5, Vector2(size_px, size_px)), false)
		else:
			_canvas.draw_circle(p, size_px * 0.3, Color(1.0, 0.3, 0.3))
		if mouse.distance_to(p) < size_px * 0.7:
			hover_label = str(m["label"])
			hover_pos = p
	_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover_label != "" else Control.CURSOR_ARROW
	if hover_label != "":
		_label_at(font, hover_pos + Vector2(24, -24), hover_label)


func _label_at(font: Font, pos: Vector2, text: String) -> void:
	_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color.BLACK)
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

## Підписи вулиць на карті (безіменні вулиці й алею не підписуємо)
func _draw_street_names(font: Font) -> void:
	for road in CityLayout.ROADS:
		var road_name: String = road["name"]
		if road_name.begins_with("Street ") or road_name.begins_with("West Exit") \
				or road_name.begins_with("Level 5") or road_name.ends_with(" East"):
			continue
		var text := road_name.to_upper()
		var world := Vector3.ZERO
		var angle := 0.0
		if road.has("points"):
			var points: Array = road["points"]
			var mid: Vector2 = points[points.size() >> 1]
			world = Vector3(mid.x + 4.0, 0.0, mid.y - 6.0)
		else:
			var along := lerpf(float(road["from"]), float(road["to"]), 0.2)
			var half := CityLayout.carriageway(road["type"]) * 0.5 + CityLayout.sidewalk_width(road["type"]) + 3.0
			if road["axis"] == "x":
				world = Vector3(along, 0.0, float(road["pos"]) - half)
			else:
				world = Vector3(float(road["pos"]) + half, 0.0, along)
				angle = -PI * 0.5   # вертикальні вулиці читаються знизу вгору
		_canvas.draw_set_transform(_to_map(world), angle, Vector2.ONE)
		_label_at(font, Vector2.ZERO, text)
		_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
