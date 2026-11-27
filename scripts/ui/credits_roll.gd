class_name CreditsRoll
extends CanvasLayer

signal finished
signal music_event(event: String)

@export var scroll_speed := 72.0
@export var fast_multiplier := 5.0

## Записи екрана титрів. Типи:
##   image:     {"type": "image", "path": "res://assets/ui/icons/big_logo.png", "width": 560.0}
##   text:      {"type": "text", "text": "...", "font_size": 34, "color": Color, "weight": 800, "align": "center", "autowrap": true}
##   gap:       {"type": "gap", "size": 55.0}
##   separator: {"type": "separator", "size": 2.0}
var entries: Array = []
var skip_hint := "Hold SPACE to speed up  ·  ESC to skip"

var _root: Control
var _content: VBoxContainer
var _content_height := 0.0
var _scrolling := false
var _done := false


static func final_entries(locale: Node) -> Array:
	var entries: Array = []
	var language := "en"
	if locale != null:
		language = str(locale.get("locale_code"))
	var the_end: String = "THE END" if language == "en" else "КІНЕЦЬ"
	var deliveries_complete: String = ""
	if language == "en":
		deliveries_complete = """ALL DELIVERIES COMPLETE.
Five deliveries.
Five destinations.
One freaky ahh duck.
(seriously, look at its eyes lmao)
Thank you for playing!"""
	else:
		deliveries_complete = """УСІ ДОСТАВКИ ЗАВЕРШЕНО.
П'ять доставок.
П'ять адрес.
Одна дуже дурна качка.
(подивіться їй в душу)
Дякуємо за гру!"""
	var credits_title: String = "CREDITS" if language == "en" else "ТИТРИ"
	var game_dev: String = "GAME DEVELOPMENT" if language == "en" else "РОЗРОБКА ГРИ"
	var credit_design: String = ""
	if language == "en":
		credit_design = """Game Design & Direction
SuperCat / Kitplay """
	else:
		credit_design = """Дизайн і керівництво проєктом
SuperCat / Kitplay (Кітплей)"""
	var credit_programming: String = ""
	if language == "en":
		credit_programming = """Programming & Game Systems
SuperCat, aka Kitplay"""
	else:
		credit_programming = """Програмування та системи гри
SuperCat, тобто kitplay"""
	var credit_gameplay: String = ""
	if language == "en":
		credit_gameplay = """Gameplay Mechanics & AI
mister SuperCat, or in other words - kitplay"""
	else:
		credit_gameplay = """Ігрові механіки та штучний інтелект
містер Захар (ну, або ж як завжди – SuperCat)"""
	var credit_level: String = ""
	if language == "en":
		credit_level = """Level Design & Procedural City Generation
SuperCat (actually, Claude)"""
	else:
		credit_level = """Дизайн рівнів та процедурна генерація міста
SuperCat (признаюся, допомагав Claude)"""
	var credit_modeling: String = ""
	if language == "en":
		credit_modeling = """3D Modeling & Art Direction
uhh… supercat"""
	else:
		credit_modeling = """3D-моделювання та художній напрям
… я"""
	var credit_ui: String = ""
	if language == "en":
		credit_ui = """UI / UX Design
hey, its me"""
	else:
		credit_ui = """Дизайн інтерфейсу (UI / UX)
петрик, капусточка"""
	var credit_animation: String = ""
	if language == "en":
		credit_animation = """Animation & Visual Effects
alright, that is claude"""
	else:
		credit_animation = """Анімації та візуальні ефекти
точно не Claude"""
	var credit_testing: String = ""
	if language == "en":
		credit_testing = """Testing & Quality Assurance
verity"""
	else:
		credit_testing = """Тестування та контроль якості
веріті"""
	var credit_project: String = ""
	if language == "en":
		credit_project = """Project Management
me"""
	else:
		credit_project = """Керування проєктом
я"""
	var original_soundtrack: String = "ORIGINAL SOUNDTRACK" if language == "en" else "ОРИГІНАЛЬНИЙ САУНДТРЕК"
	var soundtrack_note: String = ""
	if language == "en":
		soundtrack_note = """Music is an important part of the DUCKlivery™ experience.
A special thank you to the composers and musicians who brought this little city to life."""
	else:
		soundtrack_note = """Музика — важлива частина атмосфери DUCKlivery™.
Особлива подяка композиторам та музикантам, які допомогли оживити це маленьке місто."""
	var main_menu_theme: String = "MAIN MENU THEME" if language == "en" else "MAIN MENU THEME"
	var duckscape_theme: String = "THE DUCKSCAPE — LEVEL 5 THEME" if language == "en" else "THE DUCKSCAPE — LEVEL 5 THEME"
	var credits_theme: String = "CREDITS THEME" if language == "en" else "CREDITS THEME"
	var composed_by1: String = "Vibing Over Venus. Composed by: Kevin MacLeod" if language == "en" else "Vibing Over Venus. Автор музики: Kevin MacLeod"
	var composed_by2: String = "Charlie's Inferno (60's Version) - Jazz Cover. Composed by: Matt Dusk (sorry if I don’t have all artist names, theres a lot)" if language == "en" else "Charlie's Inferno (60's Version) - Jazz Cover. Автор музики: Matt Dusk (сорян, не знаю всіх причетних, я просто ларпер)"
	var composed_by3: String = "So High. Composed by: Planet Ridiculon" if language == "en" else "So High . Автор музики: Planet Ridiculon"
	var additional_music: String = ""
	if language == "en":
		additional_music = """Additional Music
claude"""
	else:
		additional_music = """Додаткова музика
claude"""
	var sound_design: String = "SOUND DESIGN" if language == "en" else "ЗВУКОВИЙ ДИЗАЙН"
	var sound_impl: String = ""
	if language == "en":
		sound_impl = """Sound Effects & Audio Implementation
Me
Claude
Sources (look down)
"""
	else:
		sound_impl = """Звукові ефекти та інтеграція аудіо
Я
можливо Claude
Джерела (нижче)
"""
	var sound_sources: String = ""
	if language == "en":
		sound_sources = """Sound Effects Sources
Pixabay.com"""
	else:
		sound_sources = """Джерела звукових ефектів
Pixabay.com"""
	var sound_special: String = "Special Thanks to All Sound Contributors" if language == "en" else "Щира подяка всім творцям використаних звуків!"
	var special_thanks: String = "SPECIAL THANKS" if language == "en" else "ОСОБЛИВА ПОДЯКА"
	var special_thanks_body: String = ""
	if language == "en":
		special_thanks_body = """To everyone who helped make DUCKlivery™ possible.
To my IT club, my classmates, my teacher(s) and our great great manager – for helping me learn and for helping me create this masterpiece! Love yall, Logika School!!! 
To our friends and playtesters - thank you for testing the game, finding bugs, and occasionally making things worse.
To my best online friend (nofear) for helping me, when I was at my lowest! A quote from him:
“First of all Tyyy for even including me in the credits
One small quack can change the world”
be for real, he cookin’
To the creators of the tools and resources used throughout development - thank you for making game development more accessible.
To my bestie (can’t say more in credits, sorry qwq) wonder – you are the best thing that ever happened to me during the heavy times lately. Hope we can come back to how we used to. Miss you! Oh, and ofc – ilysm :)
And to everyone who supported this project:
THANK YOU.
"""
	else:
		special_thanks_body = """Усім, хто допоміг зробити DUCKlivery™ можливою.
До мого гуртку	з програмування, моїм однокласникам там, вчителю (вчителям, цей проєкт пережив 3!), і нашу супер над-прекрасну мененжер Дарину – за те, що навчили мене, і допомогли створити цей гранд проєкт. Люблю вас, Логіка!!!
Друзям і тестувальникам — за тестування гри, пошук багів і періодичне створення нових.
До мого онлайн-друга (nofear), за те, що допомагав коли був не в настрої. Його цитата:
“First of all Tyyy for even including me in the credits
One small quack can change the world”
Чесно скажу, Шекспір такого й не написав би.
Творцям інструментів та ресурсів, використаних під час розробки, — за те, що зробили створення ігор доступнішим.
До моєї пооодружки (wonder) – ти найкраща! Сподіваюся, все буде ок в майбутньому. Нудьгую без тебе! І звісно, “ilysm” :3.
І кожному, хто підтримував цей проєкт:
ЩИРО ДЯКУЮ!
"""
	var made_with: String = "MADE WITH" if language == "en" else "СТВОРЕНО ЗА ДОПОМОГОЮ"
	var made_with_godot: String = ""
	if language == "en":
		made_with_godot = """Godot Engine
For making this game possible."""
	else:
		made_with_godot = """Godot Engine
За можливість створити цю гру."""
	var made_with_blender: String = ""
	if language == "en":
		made_with_blender = """Blender
For bringing the world to life."""
	else:
		made_with_blender = """Blender
За можливість оживити її світ."""
	var made_with_extra: String = "some ai tools, cuz why not" if language == "en" else "трохи ШІ"
	var final_message: String = "A FINAL MESSAGE" if language == "en" else "НАОСТАНОК"
	var final_message_body: String = ""
	if language == "en":
		final_message_body = """DUCKlivery™ was made with curiosity, creativity, and a questionable amount of time spent debugging duck behavior.
We hope you enjoyed the journey as much as we enjoyed making it.
Remember:
WE MAKE DUCKS. YOU DELIVER THEM."""
	else:
		final_message_body = """DUCKlivery™ створювалася з цікавістю, творчістю та підозрілою кількістю часу, витраченого на налагодження поведінки качки.
Сподіваємося, вам сподобалася ця пригода так само, як нам сподобалося її створювати.
Пам'ятайте:
WE MAKE DUCKS. YOU DELIVER THEM."""
	var legal: String = "LEGAL & ATTRIBUTION" if language == "en" else "ЛІЦЕНЗІЇ ТА АВТОРСТВО"
	var legal_body: String = ""
	if language == "en":
		legal_body = """DUCKlivery™ uses third-party assets and resources under their respective licenses.
All third-party materials remain the property of their respective creators.
Full asset attribution and licensing information: idk
Godot Engine is used under its applicable open-source license."""
	else:
		legal_body = """У DUCKlivery™ використовуються сторонні ресурси та матеріали відповідно до умов їхніх ліцензій.
Усі сторонні матеріали залишаються власністю відповідних авторів та правовласників.
Повний перелік використаних ресурсів, їхніх авторів та умов ліцензування: хз
Godot Engine використовується відповідно до умов своєї відкритої ліцензії."""
	var thank_you_playing: String = "THANK YOU FOR PLAYING." if language == "en" else "ДЯКУЄМО ЗА ГРУ!"
	var press_any_key: String = "Press any key to return to the Duck Factory." if language == "en" else "Натисніть будь-яку клавішу, щоб повернутися до Качиної Фабрики."
	var copyright: String = "© 2026 SuperCat/Kitplay. All rights reserved by Gun (if you know ball)." if language == "en" else "© 2026 Захар (SuperCat/Kitplay). Усі права захищено котом, що був зверху."

	entries.append({"type": "image", "path": "res://assets/ui/icons/big_logo.png", "width": 560.0})
	entries.append({"type": "gap", "size": 30.0})
	entries.append({"type": "text", "text": the_end, "font_size": 64, "color": Color(1.0, 0.85, 0.2), "weight": 900, "align": "center"})
	entries.append({"type": "text", "text": deliveries_complete, "font_size": 26, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "gap", "size": 70.0})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": credits_title, "font_size": 42, "color": Color(1, 1, 1, 0.75), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": game_dev, "font_size": 26, "color": Color(1.0, 0.85, 0.2), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": credit_design, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_programming, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_gameplay, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_level, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_modeling, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_ui, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_animation, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_testing, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credit_project, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": original_soundtrack, "font_size": 40, "color": Color(1.0, 0.85, 0.2), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": soundtrack_note, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": main_menu_theme, "font_size": 24, "color": Color(1, 1, 1, 0.85), "weight": 700, "align": "center"})
	entries.append({"type": "text", "text": composed_by1, "font_size": 20, "color": Color(1, 1, 1, 0.6), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": duckscape_theme, "font_size": 24, "color": Color(1, 1, 1, 0.85), "weight": 700, "align": "center"})
	entries.append({"type": "text", "text": composed_by2, "font_size": 20, "color": Color(1, 1, 1, 0.6), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": credits_theme, "font_size": 24, "color": Color(1, 1, 1, 0.85), "weight": 700, "align": "center"})
	entries.append({"type": "text", "text": composed_by3, "font_size": 20, "color": Color(1, 1, 1, 0.6), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": additional_music, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": sound_design, "font_size": 34, "color": Color(1.0, 0.85, 0.2), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": sound_impl, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": sound_sources, "font_size": 22, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": sound_special, "font_size": 20, "color": Color(1, 1, 1, 0.7), "weight": 600, "align": "center"})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": special_thanks, "font_size": 34, "color": Color(1.0, 0.85, 0.2), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": special_thanks_body, "font_size": 20, "color": Color(1, 1, 1, 0.85), "weight": 500, "align": "center", "autowrap": true})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": made_with, "font_size": 34, "color": Color(1, 1, 1, 0.75), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": made_with_godot, "font_size": 20, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": made_with_blender, "font_size": 20, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": made_with_extra, "font_size": 20, "color": Color(1, 1, 1, 0.85), "weight": 600, "align": "center"})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "text", "text": final_message, "font_size": 40, "color": Color(1.0, 0.85, 0.2), "weight": 900, "align": "center"})
	entries.append({"type": "text", "text": final_message_body, "font_size": 20, "color": Color(1, 1, 1, 0.9), "weight": 500, "align": "center", "autowrap": true})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "image", "path": "res://assets/textures/easter_egg.png", "width": 220.0})
	entries.append({"type": "text", "text": legal, "font_size": 34, "color": Color(1, 1, 1, 0.75), "weight": 800, "align": "center"})
	entries.append({"type": "text", "text": legal_body, "font_size": 18, "color": Color(1, 1, 1, 0.7), "weight": 500, "align": "center", "autowrap": true})
	entries.append({"type": "separator", "size": 2.0})
	entries.append({"type": "image", "path": "res://assets/ui/icons/big_logo.png", "width": 560.0})
	entries.append({"type": "text", "text": thank_you_playing, "font_size": 40, "color": Color(1.0, 0.85, 0.2), "weight": 900, "align": "center"})
	entries.append({"type": "text", "text": press_any_key, "font_size": 22, "color": Color(1, 1, 1, 0.7), "weight": 600, "align": "center"})
	entries.append({"type": "text", "text": copyright, "font_size": 18, "color": Color(1, 1, 1, 0.5), "weight": 600, "align": "center"})
	return entries


func _ready() -> void:
	layer = 13
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_start.call_deferred()


func _build() -> void:
	_root = Control.new()
	_root.clip_contents = true
	_root.modulate.a = 0.0
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = Color(0.02, 0.03, 0.05, 0.96)
	_root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_root.add_child(_content)
	if entries.is_empty():
		entries = final_entries(null)
	for entry in entries:
		_content.add_child(_make_entry(entry))

	_root.add_child(_make_fade(true))
	_root.add_child(_make_fade(false))

	var hint := Label.new()
	hint.text = skip_hint
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.4))
	_root.add_child(hint)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -360.0
	hint.offset_top = -40.0
	hint.offset_right = -24.0
	hint.offset_bottom = -12.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _make_entry(entry: Dictionary) -> Control:
	var kind: String = String(entry.get("type", "text"))
	if kind == "image":
		return _make_image(entry)
	if kind == "text":
		return _make_text(entry)
	if kind == "gap":
		return _make_gap(entry)
	if kind == "separator":
		return _make_separator(entry)
	push_warning("CreditsRoll: unknown entry type '" + kind + "'")
	return _make_gap(entry)


func _make_text(entry: Dictionary) -> Control:
	var label := Label.new()
	label.text = str(entry.get("text", ""))
	label.size_flags_horizontal = Control.SIZE_FILL
	var autowrap: bool = bool(entry.get("autowrap", true))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if autowrap else TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = _h_alignment(str(entry.get("align", "center")))
	var font_size: float = float(entry.get("font_size", 34))
	label.add_theme_font_size_override("font_size", int(font_size))
	var color: Color = entry.get("color", Color.WHITE) as Color
	label.add_theme_color_override("font_color", color)
	var font: Font = preload("res://scripts/ui/ui_theme.gd").font(int(entry.get("weight", 800)))
	if font != null:
		label.add_theme_font_override("font", font)
	return label


func _h_alignment(value: String) -> HorizontalAlignment:
	if value == "left":
		return HORIZONTAL_ALIGNMENT_LEFT
	if value == "right":
		return HORIZONTAL_ALIGNMENT_RIGHT
	return HORIZONTAL_ALIGNMENT_CENTER


func _make_image(entry: Dictionary) -> Control:
	var control := Control.new()
	control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var width: float = float(entry.get("width", 0.0))
	if width <= 0.0:
		width = get_viewport().get_visible_rect().size.x * 0.5
	var height: float = float(entry.get("height", 0.0))
	var texture: Texture2D = null
	var path: String = str(entry.get("path", ""))
	if path != "" and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture != null and height <= 0.0:
		height = width * float(texture.get_height()) / maxf(float(texture.get_width()), 0.001)
	control.custom_minimum_size = Vector2(width, maxf(height, 1.0))
	var texture_rect := TextureRect.new()
	texture_rect.texture = texture
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.add_child(texture_rect)
	return control


func _make_gap(entry: Dictionary) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, float(entry.get("size", 20.0)))
	return gap


func _make_separator(entry: Dictionary) -> Control:
	var control := Control.new()
	control.custom_minimum_size = Vector2(0.0, float(entry.get("size", 30.0)))
	control.size_flags_horizontal = Control.SIZE_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var line := ColorRect.new()
	line.color = Color(1.0, 1.0, 1.0, 0.35)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.add_child(line)
	return control


func _make_fade(from_top: bool) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 1), Color(0.02, 0.03, 0.05, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 256
	texture.fill_from = Vector2(0.5, 0.0 if from_top else 1.0)
	texture.fill_to = Vector2(0.5, 1.0 if from_top else 0.0)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_right = 1.0
	if from_top:
		rect.offset_bottom = 170.0
	else:
		rect.anchor_top = 1.0
		rect.anchor_bottom = 1.0
		rect.offset_top = -170.0
	return rect


func _start() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var view := get_viewport().get_visible_rect().size
	_content.size.x = view.x
	_content.position = Vector2(0.0, view.y + 40.0)
	_content_height = _content.get_combined_minimum_size().y
	music_event.emit("CREDITS_START")
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.8)
	await tween.finished
	_scrolling = true


func _process(delta: float) -> void:
	if not _scrolling or _done:
		return
	var speed := scroll_speed * get_viewport().get_visible_rect().size.y / 1080.0
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		speed *= fast_multiplier
	_content.position.y -= speed * delta
	if _content.position.y + _content_height < -40.0:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, 0.6)
	await tween.finished
	finished.emit()
