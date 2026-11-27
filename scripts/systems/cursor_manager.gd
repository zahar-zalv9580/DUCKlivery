extends Node

const ARROW_PATH := "res://assets/ui/icons/cursor.png"
const HOVER_PATH := "res://assets/ui/icons/cursor_hover.png"
const CURSOR_SIZE := 40
const ARROW_HOTSPOT := Vector2(19, 5)    # кінчик стрілки на cursor.png (64×64)
const HOVER_HOTSPOT := Vector2(12, 9)    # дзьоб качки на cursor_hover.png (64×64)


func _ready() -> void:
	GameSettings.apply_all()       # графіка, звук, клавіші, розмір інтерфейсу — з user://settings.cfg
	AudioManager.ensure(get_tree())  # шини, пул звуків і музика
	_apply(ARROW_PATH, ARROW_HOTSPOT, Input.CURSOR_ARROW)
	_apply(HOVER_PATH, HOVER_HOTSPOT, Input.CURSOR_POINTING_HAND)


func _apply(path: String, hotspot: Vector2, shape: Input.CursorShape) -> void:
	if not ResourceLoader.exists(path):
		push_warning("[Cursor] not found: " + path)
		return
	var tex := load(path) as Texture2D
	var scale := 1.0
	if CURSOR_SIZE > 0 and tex.get_width() != CURSOR_SIZE:
		var image := tex.get_image()
		scale = float(CURSOR_SIZE) / float(image.get_width())
		image.resize(CURSOR_SIZE, roundi(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
		tex = ImageTexture.create_from_image(image)
	Input.set_custom_mouse_cursor(tex, shape, hotspot * scale)
