extends RefCounted

## Дизайн-система DUCKlivery™: папір, чорнило, шавлія, качка, сигнал.

const PAPER := Color("#F4EBD8")
const PAPER_DARK := Color("#E4D7BA")
const BUTTON_FILL := Color("#EADFC4")
const BUTTON_EDGE := Color("#CDBE9C")
const INK := Color("#292D2B")
const SAGE := Color("#719B78")
const SAGE_DARK := Color("#4C7053")
const DUCK := Color("#E8B94F")
const DUCK_DARK := Color("#B98A25")
const ALERT := Color("#D87551")
const ALERT_DARK := Color("#A94F31")
const MUTED := Color("#6D7169")

const FONT_PATH := "res://assets/fonts/Nunito.ttf"
const RADIUS := 16
const DEPTH := 5        ## «товщина» кнопки знизу, у натиснутому стані зменшується

static var _fonts := {}


## Nunito (округлий) потрібної товщини: 600 — текст, 800 — заголовки й кнопки.
static func font(weight := 600) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var result: Font = null
	if ResourceLoader.exists(FONT_PATH):
		var base := load(FONT_PATH) as Font
		var interface := TextServerManager.get_primary_interface()
		if base != null and interface != null:
			var variation := FontVariation.new()
			variation.base_font = base
			variation.variation_opentype = {interface.name_to_tag("wght"): weight}
			result = variation
		else:
			result = base
	_fonts[weight] = result
	return result


static func build() -> Theme:
	var theme := Theme.new()
	var body := font(600)
	var bold := font(800)
	if body != null:
		theme.default_font = body
	theme.default_font_size = 20

	theme.set_color("font_color", "Label", INK)
	if body != null:
		theme.set_font("font", "Label", body)

	# ── кнопки ──
	if bold != null:
		theme.set_font("font", "Button", bold)
	theme.set_font_size("font_size", "Button", 21)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color(MUTED, 0.8))
	theme.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.45))
	theme.set_constant("h_separation", "Button", 14)
	theme.set_constant("icon_max_width", "Button", 30)
	theme.set_stylebox("normal", "Button", _button(BUTTON_FILL, BUTTON_EDGE, DEPTH))
	theme.set_stylebox("hover", "Button", _button(DUCK, DUCK_DARK, DEPTH))
	theme.set_stylebox("pressed", "Button", _button(Color("#D9A93E"), DUCK_DARK, 1))
	theme.set_stylebox("focus", "Button", _focus_ring())
	theme.set_stylebox("disabled", "Button", _button(Color(PAPER, 0.55), Color(PAPER_DARK, 0.55), 2))

	# первинна кнопка (NEW DELIVERY, NEXT): завжди жовта
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", _button(DUCK, DUCK_DARK, DEPTH))
	theme.set_stylebox("hover", "PrimaryButton", _button(Color("#F2C966"), DUCK_DARK, DEPTH))
	theme.set_stylebox("pressed", "PrimaryButton", _button(Color("#D9A93E"), DUCK_DARK, 1))

	# квадратна кнопка-піктограма
	theme.set_type_variation("IconButton", "Button")
	theme.set_stylebox("normal", "IconButton", _button(BUTTON_FILL, BUTTON_EDGE, DEPTH, 22, 8, 8))
	theme.set_stylebox("hover", "IconButton", _button(DUCK, DUCK_DARK, DEPTH, 22, 8, 8))
	theme.set_stylebox("pressed", "IconButton", _button(Color("#D9A93E"), DUCK_DARK, 1, 22, 8, 8))
	theme.set_stylebox("focus", "IconButton", _focus_ring(22))
	theme.set_type_variation("PrimaryIconButton", "IconButton")
	theme.set_stylebox("normal", "PrimaryIconButton", _button(DUCK, DUCK_DARK, DEPTH, 22, 8, 8))
	theme.set_stylebox("hover", "PrimaryIconButton", _button(Color("#F2C966"), DUCK_DARK, DEPTH, 22, 8, 8))
	theme.set_stylebox("pressed", "PrimaryIconButton", _button(Color("#D9A93E"), DUCK_DARK, 1, 22, 8, 8))

	# перемикач ON/OFF: увімкнений = шавлієвий
	theme.set_type_variation("ToggleButton", "Button")
	theme.set_stylebox("pressed", "ToggleButton", _button(SAGE, SAGE_DARK, DEPTH))
	theme.set_stylebox("hover_pressed", "ToggleButton", _button(Color("#82AD89"), SAGE_DARK, DEPTH))
	theme.set_color("font_pressed_color", "ToggleButton", PAPER)
	theme.set_color("font_hover_pressed_color", "ToggleButton", PAPER)

	# ── повзунки й прокрутка ──
	theme.set_stylebox("slider", "HSlider", _track(Color(INK, 0.2)))
	theme.set_stylebox("grabber_area", "HSlider", _track(SAGE))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _track(SAGE_DARK))
	theme.set_icon("grabber", "HSlider", _grabber(DUCK))
	theme.set_icon("grabber_highlight", "HSlider", _grabber(Color("#F2C966")))
	theme.set_icon("grabber_disabled", "HSlider", _grabber(Color(MUTED, 0.6)))
	theme.set_stylebox("scroll", "VScrollBar", _rounded(Color(INK, 0.1), 6))
	theme.set_stylebox("scroll_focus", "VScrollBar", _rounded(Color(INK, 0.1), 6))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _rounded(Color(INK, 0.35 if state == "grabber" else 0.55), 6))

	# ── панелі ──
	theme.set_stylebox("panel", "PanelContainer", _panel())
	theme.set_type_variation("Card", "PanelContainer")
	theme.set_stylebox("panel", "Card", _card())

	# ── індикатори ──
	theme.set_stylebox("background", "ProgressBar", _rounded(Color(INK, 0.16), 9))
	theme.set_stylebox("fill", "ProgressBar", _rounded(SAGE, 9))

	# ── підказки ──
	theme.set_stylebox("panel", "TooltipPanel", _tooltip())
	theme.set_color("font_color", "TooltipLabel", PAPER)
	theme.set_font_size("font_size", "TooltipLabel", 18)
	return theme


static func _button(fill: Color, border: Color, depth: int, radius := RADIUS, pad := 11, pad_x := 22) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(0)
	box.border_width_bottom = depth
	box.set_corner_radius_all(radius)
	box.content_margin_left = float(pad_x)
	box.content_margin_right = float(pad_x)
	# загальна висота стала: коли кнопку «втиснули», текст опускається
	box.content_margin_top = float(pad + (DEPTH - depth))
	box.content_margin_bottom = float(pad - 2 + depth)
	box.anti_aliasing = true
	return box


static func _track(color: Color) -> StyleBoxFlat:
	var box := _rounded(color, 6)
	box.content_margin_top = 5.0
	box.content_margin_bottom = 5.0
	return box


## Кругла «ручка» повзунка: золота з чорним обідком (малюється піксель за пікселем із згладжуванням)
static func _grabber(fill: Color) -> Texture2D:
	var size_px := 32
	var image := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var center := Vector2(size_px, size_px) * 0.5 - Vector2(0.5, 0.5)
	for y in size_px:
		for x in size_px:
			var distance := Vector2(x, y).distance_to(center)
			var outer := clampf(15.0 - distance, 0.0, 1.0)                  # зовнішнє коло
			var inner := clampf(12.0 - distance, 0.0, 1.0)                  # заливка
			var color := INK.lerp(fill, inner)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, outer))
	return ImageTexture.create_from_image(image)


static func _focus_ring(radius := RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	box.expand_margin_left = 3.0
	box.expand_margin_right = 3.0
	box.expand_margin_top = 3.0
	box.expand_margin_bottom = 3.0
	return box


static func _rounded(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


static func _panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(24)
	box.content_margin_left = 30.0
	box.content_margin_right = 30.0
	box.content_margin_top = 24.0
	box.content_margin_bottom = 24.0
	box.shadow_color = Color(0, 0, 0, 0.28)
	box.shadow_size = 14
	box.shadow_offset = Vector2(0, 7)
	box.anti_aliasing = true
	return box


static func _card() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.5)
	box.border_color = Color(INK, 0.18)
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	box.anti_aliasing = true
	return box


static func _tooltip() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.set_corner_radius_all(10)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 7.0
	box.content_margin_bottom = 7.0
	return box
