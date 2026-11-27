extends CanvasLayer

## Автолоад SceneFlow: iris-wipe із силуетом качки + простий екран завантаження
## (чорний екран, качка-throbber у правому нижньому куті).

signal closed
signal opened

const BG := Color.BLACK
const THROBBER_PATH := "res://assets/ui/icons/throbber.png"
## Суцільний білий силует на прозорому тлі. Нема файлу → звичайне коло.
const WIPE_SHAPE_PATH := "res://assets/ui/icons/wipe_shape.png"
## Де на силуеті «центр» iris (UV) і радіус вписаного в тіло кола (UV).
## Якщо замінюєш wipe_shape.png — онови ці дві константи.
const WIPE_SHAPE_ORIGIN := Vector2(0.641, 0.613)
const WIPE_SHAPE_CORE := 0.2

const THROBBER_SIZE := 100.0
const THROBBER_MARGIN := 56.0
const THROBBER_TURN_TIME := 1.1

const WIPE_SHADER := """
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;   // 0 = видно гру, 1 = чорний екран
uniform vec2 center = vec2(0.5, 0.5);                  // фокус iris в UV екрана
uniform float aspect = 1.7778;
uniform float rotation_amount = 0.0;
uniform float start_scale = 4.0;
uniform float end_scale = 0.004;
uniform bool use_texture = false;
uniform sampler2D shape_tex : filter_linear, repeat_disable;
uniform vec2 shape_origin = vec2(0.5, 0.5);
uniform float shape_core = 0.2;
uniform vec4 wipe_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	if (progress <= 0.001) {
		COLOR = vec4(0.0);
	} else if (progress >= 0.999) {
		COLOR = wipe_color;
	} else {
		float s = start_scale * pow(end_scale / start_scale, progress);
		vec2 p = (UV - center) * vec2(aspect, 1.0);
		float a = rotation_amount * progress;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		p = rot * p;
		float inside = 0.0;
		if (use_texture) {
			vec2 q = p / s;
			vec2 uv = q + shape_origin;
			float m = 0.0;
			if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
				m = smoothstep(0.35, 0.65, texture(shape_tex, uv).a);
			}
			// вписане коло гарантує, що на старті екран відкритий повністю
			float core = 1.0 - smoothstep(0.97, 1.0, length(q) / shape_core);
			inside = max(m, core);
		} else {
			inside = 1.0 - smoothstep(0.97, 1.0, length(p) / (s * 0.5));
		}
		COLOR = vec4(wipe_color.rgb, wipe_color.a * (1.0 - inside));
	}
}
"""

## true = без анімацій (для автотестів)
var instant := false

var _busy := false
var _wipe: ColorRect
var _wipe_material: ShaderMaterial
var _loading: Control
var _throbber: TextureRect
var _spin: Tween


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	# 1) wipe (нижній шар)
	_wipe = ColorRect.new()
	_wipe.color = Color.WHITE
	_wipe.visible = false
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = WIPE_SHADER
	_wipe_material = ShaderMaterial.new()
	_wipe_material.shader = shader
	_wipe.material = _wipe_material
	add_child(_wipe)
	_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe_material.set_shader_parameter("wipe_color", BG)
	var use_shape := ResourceLoader.exists(WIPE_SHAPE_PATH)
	if use_shape:
		_wipe_material.set_shader_parameter("shape_tex", load(WIPE_SHAPE_PATH))
		_wipe_material.set_shader_parameter("shape_origin", WIPE_SHAPE_ORIGIN)
		_wipe_material.set_shader_parameter("shape_core", WIPE_SHAPE_CORE)
	_wipe_material.set_shader_parameter("use_texture", use_shape)
	# силует має накрити екран навіть при фокусі збоку; для кола вистачає 4
	_wipe_material.set_shader_parameter("start_scale", 11.0 if use_shape else 4.0)

	# 2) екран завантаження (над wipe): чорний фон + качка в правому нижньому куті
	_loading = Control.new()
	_loading.visible = false
	_loading.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loading)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_throbber = TextureRect.new()
	_throbber.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_throbber.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_throbber.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(THROBBER_PATH):
		_throbber.texture = load(THROBBER_PATH)
	_loading.add_child(_throbber)
	_throbber.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_throbber.offset_left = -(THROBBER_MARGIN + THROBBER_SIZE)
	_throbber.offset_top = -(THROBBER_MARGIN + THROBBER_SIZE)
	_throbber.offset_right = -THROBBER_MARGIN
	_throbber.offset_bottom = -THROBBER_MARGIN
	_throbber.pivot_offset = Vector2(THROBBER_SIZE, THROBBER_SIZE) * 0.5


func _input(_event: InputEvent) -> void:
	if _busy:
		get_viewport().set_input_as_handled()   # під час переходу гра не реагує


# ---------------------------------------------------------------- WIPE

func cover() -> void:
	## Миттєво закрити екран (на старті гри, щоб потім красиво відкрити)
	_wipe.visible = true
	_wipe.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_progress(1.0)


func close(duration := 0.55, focus := Vector2(0.5, 0.5)) -> void:
	if not instant:
		AudioManager.ui("transition_close")
	_prepare(focus)
	_wipe.visible = true
	_wipe.mouse_filter = Control.MOUSE_FILTER_STOP
	await _animate(0.0, 1.0, duration)
	closed.emit()


func open(duration := 0.6, focus := Vector2(0.5, 0.5)) -> void:
	if not instant:
		AudioManager.ui("transition_open")
	_prepare(focus)
	_wipe.visible = true
	await _animate(1.0, 0.0, duration)
	_wipe.visible = false
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opened.emit()


func _prepare(focus: Vector2) -> void:
	var size := get_viewport().get_visible_rect().size
	_wipe_material.set_shader_parameter("aspect", size.x / size.y)
	_wipe_material.set_shader_parameter("center", focus)


func _animate(from: float, to: float, duration: float) -> void:
	if instant or duration <= 0.0:
		_set_progress(to)
		return
	_set_progress(from)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_set_progress, from, to, duration)
	await tween.finished


func _set_progress(value: float) -> void:
	_wipe_material.set_shader_parameter("progress", value)


# ------------------------------------------------------------ LOADING

func _show_loading() -> void:
	if instant:
		return
	AudioManager.ui("transition_loading")
	_loading.modulate.a = 0.0
	_loading.visible = true
	_throbber.rotation = 0.0
	if _spin != null:
		_spin.kill()
	# безкінечне обертання: один оберт за ~1.1 с, з плавним розгоном і гальмуванням
	_spin = create_tween().set_loops()
	_spin.tween_property(_throbber, "rotation", TAU, THROBBER_TURN_TIME) \
		.from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var fade := create_tween()
	fade.tween_property(_loading, "modulate:a", 1.0, 0.2)
	await fade.finished


func _hide_loading() -> void:
	if instant or not _loading.visible:
		return
	var fade := create_tween()
	fade.tween_property(_loading, "modulate:a", 0.0, 0.2)
	await fade.finished
	if _spin != null:
		_spin.kill()
		_spin = null
	_loading.visible = false
	_loading.modulate.a = 1.0


func _wait_min(started_msec: int, seconds: float) -> void:
	if instant:
		return
	var remaining := seconds - float(Time.get_ticks_msec() - started_msec) / 1000.0
	if remaining > 0.0:
		await get_tree().create_timer(remaining, true).timeout


func _wait_for_level_ready(timeout: float) -> void:
	var waited := 0.0
	while waited < timeout:
		var lm := get_tree().get_first_node_in_group("level_manager") as LevelManager
		if lm != null and lm.state == LevelManager.State.READY:
			return
		await get_tree().process_frame
		waited += get_process_delta_time()
	push_warning("[SceneFlow] level did not become READY in %.1fs" % timeout)


func _duck_focus() -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var duck := get_tree().get_first_node_in_group("duck") as Node3D
	if camera == null or duck == null or camera.is_position_behind(duck.global_position):
		return Vector2(0.5, 0.5)
	var p := camera.unproject_position(duck.global_position + Vector3.UP * 0.3)
	var size := get_viewport().get_visible_rect().size
	return Vector2(clampf(p.x / size.x, 0.1, 0.9), clampf(p.y / size.y, 0.1, 0.9))


# --------------------------------------------------------- ВХІДНІ ТОЧКИ

## Головне меню → гра. Сцена вантажиться у фоні (threaded).
func start_game(game_scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	AudioManager.on_scene_transition()
	await close(0.55)
	await _show_loading()
	var started := Time.get_ticks_msec()
	ResourceLoader.load_threaded_request(game_scene_path)
	while true:
		var status := ResourceLoader.load_threaded_get_status(game_scene_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("[SceneFlow] failed to load " + game_scene_path)
			break
		await get_tree().process_frame
	await _wait_min(started, 2.2)
	var packed := ResourceLoader.load_threaded_get(game_scene_path) as PackedScene
	get_tree().paused = false
	get_tree().change_scene_to_packed(packed)
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for_level_ready(8.0)
	await _hide_loading()
	await open(0.6)
	_busy = false


## Перехід усередині гри (наступний рівень). title/subtitle лишено для сумісності з LevelManager.
func level_transition(_title: String, _subtitle: String, loader: Callable) -> void:
	if _busy:
		return
	_busy = true
	AudioManager.on_scene_transition()
	await close(0.5, _duck_focus())
	await _show_loading()
	var started := Time.get_ticks_msec()
	loader.call()
	await get_tree().process_frame
	await _wait_for_level_ready(8.0)
	await _wait_min(started, 1.4)
	await _hide_loading()
	await open(0.6)
	_busy = false


## Швидкий перехід для рестарту: без екрана завантаження
func quick_transition(loader: Callable) -> void:
	if _busy:
		return
	_busy = true
	await close(0.3, _duck_focus())
	var started := Time.get_ticks_msec()
	loader.call()
	await get_tree().process_frame
	await _wait_for_level_ready(8.0)
	await _wait_min(started, 0.25)
	await open(0.4)
	_busy = false


## У головне меню (з паузи або після титрів)
func go_to_menu(menu_scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	AudioManager.on_scene_transition()
	await close(0.5)
	await _show_loading()
	var started := Time.get_ticks_msec()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(menu_scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_min(started, 1.0)
	await _hide_loading()
	await open(0.6)
	_busy = false
