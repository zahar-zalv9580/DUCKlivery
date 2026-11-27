class_name LoadingOverlay
extends CanvasLayer

const PAPER := Color("#F4EBD8")
const INK := Color("#292D2B")
const DUCK_ICON_PATH := "res://assets/generated/duck_throbber.png"

var _background: ColorRect
var _icon: TextureRect
var _spinner: Control
var _animation_time := 0.0
var _fade_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_background = ColorRect.new()
	_background.color = Color(0.015, 0.018, 0.02, 1.0)
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_background)
	var corner := Control.new()
	corner.anchor_left = 1.0
	corner.anchor_top = 1.0
	corner.anchor_right = 1.0
	corner.anchor_bottom = 1.0
	corner.offset_left = -96.0
	corner.offset_top = -96.0
	corner.offset_right = -18.0
	corner.offset_bottom = -18.0
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.position = Vector2(15.0, 15.0)
	_icon.size = Vector2(48.0, 48.0)
	_icon.texture = load(DUCK_ICON_PATH) as Texture2D if ResourceLoader.exists(DUCK_ICON_PATH) else null
	if _icon.texture == null:
		var library := preload("res://scripts/ui/icon_library.gd")
		var sheet := library.get_icon("duck")
		if sheet != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = library.get_atlas_rect("duck")
			_icon.texture = atlas
	corner.add_child(_icon)
	_spinner = Control.new()
	_spinner.position = Vector2(5.0, 5.0)
	_spinner.size = Vector2(78.0, 78.0)
	_spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spinner.draw.connect(_draw_spinner)
	corner.add_child(_spinner)
	add_to_group("loading_overlay")
	visible = false

func _process(delta: float) -> void:
	if not visible:
		return
	_animation_time += delta
	if _icon.texture != null:
		_icon.rotation = _animation_time * 4.0
	_spinner.queue_redraw()

func begin_loading() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	visible = true
	_background.modulate.a = 1.0
	if _icon.texture != null:
		_icon.rotation = 0.0

func finish_loading() -> void:
	if not visible:
		return
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_background, "modulate:a", 0.0, 0.24)
	_fade_tween.tween_callback(func(): visible = false)

func _draw_spinner() -> void:
	var center := _spinner.size * 0.5
	var spin_angle := _animation_time * 4.0
	for i in 8:
		var angle := spin_angle + TAU * float(i) / 8.0
		var alpha := 0.25 + 0.75 * float(i + 1) / 8.0
		var point := center + Vector2(cos(angle), sin(angle)) * 37.0
		_spinner.draw_circle(point, 2.5, Color(PAPER, alpha))
	_spinner.draw_circle(center, 1.5, Color(PAPER, 0.7))
