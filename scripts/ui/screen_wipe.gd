class_name ScreenWipe
extends CanvasLayer

signal covered
signal revealed

const INK := Color("#292D2B")

var _overlay: ColorRect
var _wipe_shader: Shader = preload("res://scripts/ui/screen_wipe.gdshader")
var _tween: Tween
var _is_covering := false
var _on_covered: Callable
var _duration := 0.48
var _progress := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = INK
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = _wipe_shader
	_overlay.material = material
	add_child(_overlay)
	_overlay.material.set_shader_parameter("wipe_progress", 0.0)
	_overlay.material.set_shader_parameter("wipe_color", INK)
	add_to_group("screen_wipe")
	visible = false

func play_transition(action: Callable, duration: float = 0.48) -> void:
	if _is_covering:
		return
	_on_covered = action
	_duration = maxf(duration, 0.1)
	_progress = 0.0
	_is_covering = true
	visible = true
	_overlay.material.set_shader_parameter("wipe_progress", 0.0)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, _duration * 0.5)
	_tween.tween_callback(_run_covered_action)
	_tween.tween_method(_set_progress, 1.0, 0.0, _duration * 0.5)
	_tween.tween_callback(_finish_transition)

func _set_progress(value: float) -> void:
	_progress = value
	_overlay.material.set_shader_parameter("wipe_progress", value)

func _run_covered_action() -> void:
	covered.emit()
	if _on_covered.is_valid():
		_on_covered.call()

func _finish_transition() -> void:
	_is_covering = false
	visible = false
	revealed.emit()
