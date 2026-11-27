class_name AmbienceController
extends LevelSystem

## Атмосфера рівня: шари вітру/міста, пташки на спокійних рівнях, дощ на рівні 4 (разом із WeatherController).

## номер рівня → [[id петлі, гучність дБ], …]
const LAYERS := {
	1: [["ambience_wind_loop", -4.0], ["ambience_city_loop", -14.0]],       # спокійний район
	2: [["ambience_city_loop", 0.0], ["ambience_wind_loop", -10.0]],        # жвавий транспорт
	3: [["ambience_tension_loop", 0.0], ["ambience_wind_loop", -8.0]],      # напружена тиша
	4: [["ambience_wind_loop", -6.0], ["ambience_city_loop", -6.0]],        # дощ, приглушене місто
	5: [["ambience_wind_loop", -2.0], ["ambience_city_loop", -8.0]],
}
const BIRD_LEVELS: Array[int] = [1, 5]
const MUFFLE_AT_FULL_RAIN := 0.55

var _level := 0
var _layers: Array[AudioStreamPlayer] = []
var _rain: AudioStreamPlayer
var _rain_base_db := -10.0
var _rain_amount := 0.0
var _weather: Node
var _bird_timer := 5.0
var _fade_tween: Tween


func configure_level(data: DeliveryLevelData) -> void:
	clear_level()
	_level = int(str(data.level_id).trim_prefix("level_"))
	for entry in LAYERS.get(_level, []):
		var stream := AudioLibrary.pick(str(entry[0]))
		if stream == null:
			continue
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = "Environment"
		player.volume_db = -60.0
		add_child(player)
		player.play(randf() * 3.0)
		_layers.append(player)
		_fade(player, float(AudioLibrary.def(str(entry[0])).get("vol", -16.0)) + float(entry[1]), 2.5)
	_rain_amount = data.rain_intensity if data.weather != "" and data.rain_intensity > 0.0 else 0.0
	if _rain_amount > 0.0:
		var rain_stream := AudioLibrary.pick("weather_rain_loop")
		if rain_stream != null:
			_rain = AudioStreamPlayer.new()
			_rain.stream = rain_stream
			_rain.bus = "Environment"
			_rain.volume_db = -60.0
			add_child(_rain)
			_rain.play(randf() * 2.0)
			_rain_base_db = float(AudioLibrary.def("weather_rain_loop").get("vol", -14.0)) + lerpf(-6.0, 3.0, clampf(_rain_amount, 0.0, 1.0))
	_weather = get_parent().get_node_or_null("WeatherController") if get_parent() != null else null
	_bird_timer = randf_range(4.0, 8.0)
	set_process(true)


func clear_level() -> void:
	set_process(false)
	for player in _layers:
		if is_instance_valid(player):
			player.queue_free()
	_layers.clear()
	if _rain != null and is_instance_valid(_rain):
		_rain.queue_free()
	_rain = null
	_rain_amount = 0.0
	AudioBuses.set_muffle(0.0)


func _process(delta: float) -> void:
	# дощ: гучність і приглушення міста слідують за вологістю від WeatherController
	if _rain != null and _weather != null:
		var wet := clampf(float(_weather.get("wetness")), 0.0, 1.0)
		_rain.volume_db = lerpf(_rain.volume_db, _rain_base_db + linear_to_db(maxf(wet, 0.001)), 1.0 - exp(-3.0 * delta))
		AudioBuses.set_muffle(wet * MUFFLE_AT_FULL_RAIN * clampf(_rain_amount, 0.3, 1.0))
	# пташки: випадкове цвірінькання навколо гравця на спокійних рівнях
	if BIRD_LEVELS.has(_level):
		_bird_timer -= delta
		if _bird_timer <= 0.0:
			_bird_timer = randf_range(5.0, 11.0)
			_chirp()


func _chirp() -> void:
	var music := AudioManager.instance.music if AudioManager.instance != null else null
	if music != null and music.current == "music_chase":
		return                                   # під час погоні пташкам не місце
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var angle := randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(8.0, 16.0) + Vector3.UP * randf_range(3.0, 7.0)
	AudioManager.sfx3d("ambience_birds", player.global_position + offset)


func _fade(player: AudioStreamPlayer, target_db: float, time: float) -> void:
	var tween := create_tween()
	tween.tween_property(player, "volume_db", target_db, time).set_trans(Tween.TRANS_SINE)
