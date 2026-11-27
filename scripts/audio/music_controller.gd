class_name MusicController
extends Node

## Музика: два плеєри для кросфейдів. Підтримує плавні переходи, різке обривання (cut) для комедійного
## моменту після спійманої качки, приглушення під час екрана результатів.

const SILENT_DB := -70.0
const BASE_DB := -4.0          ## музика сидить під ефектами; повзунок Music усе одно регулює її окремо

var current := ""            ## id треку, що грає зараз ("" = тиша)
var history: Array = []      ## [[мс, дія, id]] для тестів і налагодження

var _players: Array[AudioStreamPlayer] = []
var _front := 0
var _tweens := {}
var _duck_db := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


func is_playing() -> bool:
	return _players.size() > 0 and _players[_front].playing


func front_volume_db() -> float:
	return _players[_front].volume_db if _players.size() > 0 else SILENT_DB


## Плавно перейти на трек: старий затихає fade_out секунд, новий наростає fade_in
func play(id: String, fade_in := 1.5, fade_out := 1.0, restart := false) -> void:
	if _players.is_empty():
		return
	if id == current and _players[_front].playing and not restart:
		return
	_log("play", id)
	var old := _players[_front]
	if old.playing:
		_fade(old, SILENT_DB, fade_out, true)
	var stream := AudioLibrary.music(id)
	if stream == null:
		current = ""
		return
	_front = 1 - _front
	var player := _players[_front]
	_kill_tween(player)
	player.stream = stream
	player.volume_db = SILENT_DB
	player.play()
	current = id
	_fade(player, BASE_DB + _duck_db, fade_in)


func stop(fade := 1.0) -> void:
	_log("stop", current)
	current = ""
	for player in _players:
		if player.playing:
			_fade(player, SILENT_DB, fade, true)


## Миттєва тиша (без затухання)
func cut() -> void:
	_log("cut", current)
	current = ""
	for player in _players:
		_kill_tween(player)
		player.stop()
		player.volume_db = SILENT_DB


## Приглушити музику (екран результатів) або повернути гучність
func set_ducked(on: bool, db := -7.0, time := 0.6) -> void:
	_duck_db = db if on else 0.0
	var player := _players[_front]
	if player.playing:
		_fade(player, BASE_DB + _duck_db, time)


func _fade(player: AudioStreamPlayer, target_db: float, time: float, stop_after := false) -> void:
	_kill_tween(player)
	if time <= 0.0:
		player.volume_db = target_db
		if stop_after:
			player.stop()
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", target_db, time).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tween.tween_callback(player.stop)
	_tweens[player] = tween


func _kill_tween(player: AudioStreamPlayer) -> void:
	if _tweens.has(player):
		var tween: Tween = _tweens[player]
		if tween != null and tween.is_valid():
			tween.kill()
		_tweens.erase(player)


func _log(action: String, id: String) -> void:
	history.append([Time.get_ticks_msec(), action, id])
	if history.size() > 200:
		history.pop_front()
