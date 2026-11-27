extends Node

signal language_changed(language: String)

const SAVE_PATH := "user://settings.cfg"
const EN := "en"
const UK := "uk"
var locale_code: String = EN

const STRINGS := {
	"tagline": {EN: "A very serious delivery service.", UK: "Дуже серйозна служба доставки."},
	"new_delivery": {EN: "NEW DELIVERY", UK: "НОВА ДОСТАВКА"},
	"select_level": {EN: "SELECT LEVEL", UK: "ОБРАТИ РІВЕНЬ"},
	"statistics": {EN: "STATISTICS", UK: "СТАТИСТИКА"},
	"settings": {EN: "SETTINGS", UK: "НАЛАШТУВАННЯ"},
	"credits": {EN: "CREDITS", UK: "ТИТРИ"},
	"quit": {EN: "QUIT", UK: "ВИХІД"},
	"back": {EN: "BACK", UK: "НАЗАД"},
	"deliveries": {EN: "DELIVERIES", UK: "ДОСТАВКИ"},
	"quality": {EN: "AVERAGE DUCK QUALITY", UK: "СЕРЕДНЯ ЯКІСТЬ КАЧОК"},
	"select_title": {EN: "CHOOSE YOUR ROUTE", UK: "ОБЕРІТЬ МАРШРУТ"},
	"level_1": {EN: "JUST A DUCK", UK: "ПРОСТО КАЧКА"},
	"level_2": {EN: "WHY DID THE DUCK CROSS THE ROAD?", UK: "НАВІЩО КАЧКА ПЕРЕЙШЛА ДОРОГУ?"},
	"level_3": {EN: "NO DUCKS DELIVERY!", UK: "ДОСТАВКА БЕЗ КАЧОК!"},
	"level_4": {EN: "RAINY DAY", UK: "ДОЩОВИЙ ДЕНЬ"},
	"level_5": {EN: "THE DUCKSCAPE", UK: "КАЧКОПАГІН"},
	"unlocked": {EN: "UNLOCKED", UK: "ВІДКРИТО"},
	"locked": {EN: "LOCKED", UK: "ЗАБЛОКОВАНО"},
	"stars": {EN: "STARS", UK: "ЗІРКИ"},
	"settings_hint": {EN: "Audio and accessibility options are coming soon.", UK: "Налаштування звуку й доступності з’являться тут."},
	"design_credit": {EN: "Created by  ·  kitplay / SuperCat", UK: "Створено  ·  kitplay / SuperCat"},
	"duck_credit": {EN: "Music by  ·  Kevin MacLeod, Matt Dusk, Planet Ridilucon", UK: "Музика від  ·  Kevin MacLeod, Matt Dusk, Planet Ridilucon"},
	"quacks_credit": {EN: "Extra thanks to everyone associated with le project", UK: "Особлива подяка всім тестувальникам, друзям, учителям та авторам використаних ресурсів."},
	"harm_credit": {EN: "No ducks were harmed. Some were thrown.", UK: "Жодна качка не постраждала. Деяких підкидали."},
	"footer": {EN: "© DUCKlivery™  ·  No ducks were harmed. Probably.", UK: "© DUCKlivery™  ·  Качки не постраждали. Напевно."},
	"language": {EN: "EN / УКР", UK: "ENG / УКР"},
	"average_quality": {EN: "AVERAGE DUCK QUALITY", UK: "СЕРЕДНЯ ЯКІСТЬ КАЧОК"},
}

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		locale_code = str(config.get_value("ui", "language", EN))
	set_language(locale_code, false)

func set_language(language: String, save: bool = true) -> void:
	var next_locale := UK if language == UK else EN
	var changed := next_locale != locale_code
	locale_code = next_locale
	TranslationServer.set_locale(locale_code)
	if changed:
		language_changed.emit(locale_code)
	if save:
		var config := ConfigFile.new()
		config.set_value("ui", "language", locale_code)
		config.save(SAVE_PATH)

func text(key: String) -> String:
	var entry: Dictionary = STRINGS.get(key, {})
	return str(entry.get(locale_code, entry.get(EN, key)))
