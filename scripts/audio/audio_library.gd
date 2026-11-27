class_name AudioLibrary
extends RefCounted

## Бібліотека звуків. Файли шукаються за конвенцією імен, тож справжні записи підміняють плейсхолдери
## простим копіюванням: assets/audio/sfx/duck/duck_idle_01.wav, duck_idle_02.wav … (до 12 варіантів)
## або одним файлом без номера (player_jump.wav). Якщо файлу немає, звук мовчки пропускається.

const ROOT := "res://assets/audio/"
const EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]
const MAX_VARIANTS := 12

## id → {dir, bus, vol (дБ), pitch (випадковий розкид ±), cooldown (с), loop, range (макс. дистанція 3D), unit (3D)}
const DEFS := {
	# ── гравець ──
	"player_footstep_asphalt": {"dir": "sfx/player/", "bus": "Player", "vol": -4.0, "pitch": 0.06, "cooldown": 0.08},
	"player_footstep_sidewalk": {"dir": "sfx/player/", "bus": "Player", "vol": -4.0, "pitch": 0.06, "cooldown": 0.08},
	"player_footstep_grass": {"dir": "sfx/player/", "bus": "Player", "vol": -5.0, "pitch": 0.07, "cooldown": 0.08},
	"player_footstep_puddle": {"dir": "sfx/player/", "bus": "Player", "vol": -3.0, "pitch": 0.08, "cooldown": 0.08},
	"player_jump": {"dir": "sfx/player/", "bus": "Player", "vol": -6.0, "pitch": 0.04, "cooldown": 0.15},
	"player_land": {"dir": "sfx/player/", "bus": "Player", "vol": -5.0, "pitch": 0.05, "cooldown": 0.15},
	"player_interact": {"dir": "sfx/interactions/", "bus": "Player", "vol": -9.0, "pitch": 0.03, "cooldown": 0.12},
	"player_pickup_duck": {"dir": "sfx/interactions/", "bus": "Player", "vol": -6.0, "pitch": 0.04, "cooldown": 0.2},
	"player_drop_duck": {"dir": "sfx/interactions/", "bus": "Player", "vol": -6.0, "pitch": 0.04, "cooldown": 0.2},
	"player_throw_duck": {"dir": "sfx/interactions/", "bus": "Player", "vol": -5.0, "pitch": 0.04, "cooldown": 0.2},
	"player_pickup_bread": {"dir": "sfx/interactions/", "bus": "Player", "vol": -7.0, "pitch": 0.05, "cooldown": 0.12},
	"player_throw_bread": {"dir": "sfx/interactions/", "bus": "Player", "vol": -7.0, "pitch": 0.05, "cooldown": 0.12},
	"player_duck_carry": {"dir": "sfx/interactions/", "bus": "Player", "vol": -14.0, "pitch": 0.06, "cooldown": 1.5},
	# ── качка ──
	"duck_idle": {"dir": "sfx/duck/", "bus": "Duck", "vol": -3.0, "pitch": 0.08, "cooldown": 0.6, "range": 40.0, "unit": 5.0},
	"duck_follow": {"dir": "sfx/duck/", "bus": "Duck", "vol": -5.0, "pitch": 0.08, "cooldown": 0.6, "range": 40.0, "unit": 5.0},
	"duck_distracted": {"dir": "sfx/duck/", "bus": "Duck", "vol": -3.0, "pitch": 0.07, "cooldown": 0.6, "range": 40.0, "unit": 5.0},
	"duck_flee": {"dir": "sfx/duck/", "bus": "Duck", "vol": -2.0, "pitch": 0.06, "cooldown": 0.6, "range": 48.0, "unit": 6.0},
	"duck_chase": {"dir": "sfx/duck/", "bus": "Duck", "vol": -2.0, "pitch": 0.06, "cooldown": 0.6, "range": 48.0, "unit": 6.0},
	"duck_carried": {"dir": "sfx/duck/", "bus": "Duck", "vol": -8.0, "pitch": 0.07, "cooldown": 0.6, "range": 20.0, "unit": 3.0},
	"duck_thrown": {"dir": "sfx/duck/", "bus": "Duck", "vol": -2.0, "pitch": 0.05, "cooldown": 0.6, "range": 40.0, "unit": 5.0},
	"duck_delivery": {"dir": "sfx/duck/", "bus": "Duck", "vol": -2.0, "pitch": 0.04, "cooldown": 0.6, "range": 40.0, "unit": 5.0},
	"duck_hurt": {"dir": "sfx/duck/", "bus": "Duck", "vol": -2.0, "pitch": 0.05, "cooldown": 0.5, "range": 40.0, "unit": 5.0},
	"duck_step": {"dir": "sfx/duck/", "bus": "Duck", "vol": -14.0, "pitch": 0.1, "cooldown": 0.12, "range": 18.0, "unit": 2.5},
	"duck_wing": {"dir": "sfx/duck/", "bus": "Duck", "vol": -9.0, "pitch": 0.08, "cooldown": 0.3, "range": 24.0, "unit": 3.0},
	"duck_jump": {"dir": "sfx/duck/", "bus": "Duck", "vol": -9.0, "pitch": 0.06, "cooldown": 0.3, "range": 24.0, "unit": 3.0},
	"duck_land": {"dir": "sfx/duck/", "bus": "Duck", "vol": -10.0, "pitch": 0.06, "cooldown": 0.3, "range": 24.0, "unit": 3.0},
	"bread_eat": {"dir": "sfx/interactions/", "bus": "Duck", "vol": -6.0, "pitch": 0.06, "cooldown": 0.3, "range": 24.0, "unit": 3.0},
	# ── інтерактивні об'єкти ──
	"crossing_button": {"dir": "sfx/interactions/", "bus": "Environment", "vol": -4.0, "pitch": 0.02, "cooldown": 0.3, "range": 30.0, "unit": 4.0},
	"traffic_light_tick": {"dir": "sfx/interactions/", "bus": "Environment", "vol": -10.0, "pitch": 0.0, "cooldown": 0.1, "range": 22.0, "unit": 3.0},
	"camera_servo": {"dir": "sfx/interactions/", "bus": "Environment", "vol": -12.0, "pitch": 0.05, "cooldown": 0.6, "range": 26.0, "unit": 3.0},
	"camera_alert": {"dir": "sfx/interactions/", "bus": "Environment", "vol": -6.0, "pitch": 0.0, "cooldown": 0.8, "range": 34.0, "unit": 4.0},
	# ── транспорт ──
	"car_engine_loop": {"dir": "sfx/traffic/", "bus": "Environment", "vol": -9.0, "loop": true, "range": 42.0, "unit": 6.0},
	"car_horn": {"dir": "sfx/traffic/", "bus": "Environment", "vol": -5.0, "pitch": 0.05, "cooldown": 1.2, "range": 60.0, "unit": 8.0},
	"car_impact": {"dir": "sfx/traffic/", "bus": "Environment", "vol": -2.0, "pitch": 0.05, "cooldown": 0.3, "range": 50.0, "unit": 8.0},
	"car_brake": {"dir": "sfx/traffic/", "bus": "Environment", "vol": -9.0, "pitch": 0.06, "cooldown": 1.0, "range": 40.0, "unit": 6.0},
	# ── середовище ──
	"ambience_wind_loop": {"dir": "sfx/environment/", "bus": "Environment", "vol": -13.0, "loop": true},
	"ambience_city_loop": {"dir": "sfx/environment/", "bus": "Environment", "vol": -13.0, "loop": true},
	"ambience_tension_loop": {"dir": "sfx/environment/", "bus": "Environment", "vol": -18.0, "loop": true},
	"weather_rain_loop": {"dir": "sfx/environment/", "bus": "Environment", "vol": -10.0, "loop": true},
	"ambience_birds": {"dir": "sfx/environment/", "bus": "Environment", "vol": -10.0, "pitch": 0.1, "cooldown": 1.0, "range": 45.0, "unit": 6.0},
	"puddle_splash": {"dir": "sfx/environment/", "bus": "Environment", "vol": -4.0, "pitch": 0.07, "cooldown": 0.15, "range": 30.0, "unit": 4.0},
	# ── інтерфейс ──
	"ui_hover": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.04},
	"ui_click": {"dir": "sfx/ui/", "bus": "UI", "vol": -2.0, "cooldown": 0.05},
	"ui_confirm": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.1},
	"ui_back": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.1},
	"ui_error": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.2},
	"ui_toggle_on": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.05},
	"ui_toggle_off": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.05},
	"ui_slider_tick": {"dir": "sfx/ui/", "bus": "UI", "vol": -9.0, "cooldown": 0.05},
	"ui_panel_open": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.2},
	"ui_panel_close": {"dir": "sfx/ui/", "bus": "UI", "vol": -5.0, "cooldown": 0.2},
	"ui_map_open": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.2},
	"ui_map_close": {"dir": "sfx/ui/", "bus": "UI", "vol": -5.0, "cooldown": 0.2},
	"ui_warning": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.6},
	"ui_prompt": {"dir": "sfx/ui/", "bus": "UI", "vol": -10.0, "cooldown": 0.5},
	"ui_quality_down": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.6},
	"ui_star": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.1, "ordered": true},
	"ui_result_stat": {"dir": "sfx/ui/", "bus": "UI", "vol": -8.0, "cooldown": 0.05},
	"ui_delivery_complete": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.5},
	"ui_delivery_failed": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.5},
	"ui_level_select": {"dir": "sfx/ui/", "bus": "UI", "vol": -3.0, "cooldown": 0.1},
	"ui_quit": {"dir": "sfx/ui/", "bus": "UI", "vol": -4.0, "cooldown": 0.3},
	"transition_close": {"dir": "sfx/transitions/", "bus": "UI", "vol": -6.0, "cooldown": 0.3},
	"transition_open": {"dir": "sfx/transitions/", "bus": "UI", "vol": -6.0, "cooldown": 0.3},
	"transition_loading": {"dir": "sfx/transitions/", "bus": "UI", "vol": -10.0, "cooldown": 0.3},
}

## Музика: id → папка. Для рівнів: music_level_<N> у music/level_<N>/ (необов'язково),
## інакше загальна тема music_level.
const MUSIC_DIRS := {
	"music_menu": "music/menu/",
	"music_level": "music/level_1/",
	"music_chase": "music/level_5/",
	"music_delivery": "music/level_5/",
	"music_ending": "music/ending/",
	"music_credits": "music/ending/",
}

## Автори й ліцензії звуків для титрів. Додавайте записи, коли підміняєте плейсхолдери справжніми файлами:
##   {"author": "Ім'я", "work": "що саме", "license": "CC0 / CC-BY 4.0 / власний запис"}
## Порожній список = у титрах нічого зайвого не з'явиться. Усі записи показуються у блоці «Sound & music».
const CREDITS: Array[Dictionary] = []

static var _cache := {}       ## id → Array[AudioStream]
static var _last_pick := {}   ## id → індекс останнього варіанту


static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})


## Усі знайдені варіанти звуку
static func streams(id: String) -> Array:
	if _cache.has(id):
		return _cache[id]
	var result: Array = []
	var definition := def(id)
	var dir := str(definition.get("dir", ""))
	if dir != "":
		var is_loop := bool(definition.get("loop", false))
		for ext in EXTENSIONS:
			var single := ROOT + dir + id + "." + ext
			if ResourceLoader.exists(single):
				result.append(_prepare(load(single), is_loop))
		if result.is_empty():
			for i in range(1, MAX_VARIANTS + 1):
				var path := ""
				for ext in EXTENSIONS:
					var candidate := ROOT + dir + id + "_%02d." % i + ext
					if ResourceLoader.exists(candidate):
						path = candidate
						break
				if path == "":
					break
				result.append(_prepare(load(path), is_loop))
	_cache[id] = result
	return result


static func has(id: String) -> bool:
	return not streams(id).is_empty()


## Випадковий варіант, який не повторює попередній
static func pick(id: String) -> AudioStream:
	var list := streams(id)
	if list.is_empty():
		return null
	if list.size() == 1:
		return list[0]
	var index := randi() % list.size()
	if index == int(_last_pick.get(id, -1)):
		index = (index + 1 + randi() % (list.size() - 1)) % list.size()
	_last_pick[id] = index
	return list[index]


## Варіант за номером (для зірок: ui_star_01 … ui_star_05)
static func pick_index(id: String, index: int) -> AudioStream:
	var list := streams(id)
	if list.is_empty():
		return null
	return list[clampi(index, 0, list.size() - 1)]


static func music(id: String) -> AudioStream:
	var key := "music|" + id
	if _cache.has(key):
		return (_cache[key] as Array)[0] if not (_cache[key] as Array).is_empty() else null
	var found: Array = []
	var folders: Array[String] = []
	if id.begins_with("music_level_"):
		folders.append("music/level_%s/" % id.trim_prefix("music_level_"))
	elif MUSIC_DIRS.has(id):
		folders.append(str(MUSIC_DIRS[id]))
	for folder in folders:
		for ext in EXTENSIONS:
			var path: String = ROOT + folder + id + "." + ext
			if ResourceLoader.exists(path):
				var stream := load(path) as AudioStream
				found.append(_prepare(stream, true))
				break
		if not found.is_empty():
			break
	_cache[key] = found
	return found[0] if not found.is_empty() else null


## Музика для рівня N (1…5): власний файл, якщо є, інакше загальна тема
static func music_for_level(level_number: int) -> String:
	var specific := "music_level_%d" % level_number
	return specific if music(specific) != null else "music_level"


## Додає зациклення (на копії, щоб не міняти імпортований ресурс)
static func _prepare(stream: Resource, loop: bool) -> AudioStream:
	var audio := stream as AudioStream
	if audio == null or not loop:
		return audio
	var copy := audio.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		var wav := copy as AudioStreamWAV
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / (bytes_per_sample * channels)
	elif copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = true
	return copy


## Для тестів і гарячого перезавантаження файлів
static func clear_cache() -> void:
	_cache.clear()
	_last_pick.clear()
