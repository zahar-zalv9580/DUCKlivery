extends RefCounted

## Піктограми UI. Одноколірні (home, next, play, settings…) можна перефарбувати під палітру
## через tinted(); кольорові (duck, bread, destination, star_full…) беруться як є.

const ICON_ROOT := "res://assets/ui/icons/"

static var _cache := {}


static func path(key: String) -> String:
	return ICON_ROOT + key + ".png"


static func get_icon(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var p := path(key)
	var texture: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_cache[key] = texture
	return texture


## Силует піктограми в одному кольорі (береться лише альфа-канал). size_px > 0 = перемасштабувати.
static func tinted(key: String, color: Color, size_px := 0) -> Texture2D:
	var cache_key := "%s|%s|%d" % [key, color.to_html(), size_px]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var source := get_icon(key)
	if source == null:
		return null
	var image := source.get_image()
	if image == null:
		return source
	image.convert(Image.FORMAT_RGBA8)
	if size_px > 0 and image.get_width() != size_px:
		image.resize(size_px, size_px, Image.INTERPOLATE_LANCZOS)
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a
			image.set_pixel(x, y, Color(color.r, color.g, color.b, alpha * color.a))
	var texture := ImageTexture.create_from_image(image)
	_cache[cache_key] = texture
	return texture


## Лишилось для старого loading_overlay.gd (його вже замінив SceneFlow).
static func get_atlas_rect(key: String) -> Rect2:
	var cells := {
		"duck": Vector2i(0, 0), "map": Vector2i(1, 0), "compass": Vector2i(2, 0), "bread": Vector2i(3, 0),
		"rain": Vector2i(0, 1), "puddle": Vector2i(1, 1), "traffic": Vector2i(2, 1), "eye_street": Vector2i(3, 1),
	}
	var cell: Vector2i = cells.get(key, Vector2i.ZERO)
	return Rect2(Vector2(cell) * 128.0, Vector2(128.0, 128.0))
