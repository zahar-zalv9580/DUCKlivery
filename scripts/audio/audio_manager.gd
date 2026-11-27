class_name AudioManager
extends Node

## Центральний менеджер: пул плеєрів для одноразових звуків (2D і 3D), обмеження частоти, музика,
## реакція на рівні й погоню. Створюється сам (AudioManager.ensure) і не вимагає реєстрації в автолоадах.
## Прості локальні звуки (петлі, двигуни) можуть жити як AudioStreamPlayer прямо у своїх сценах.

const POOL_2D := 14
const POOL_3D := 22

static var instance: AudioManager
static var _pending_music := []      ## [id, fade_in], якщо музику попросили до готовності менеджера

var music: MusicController
var play_log: Array = []         ## [[мс, id]] для тестів
var log_enabled := false

var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _last_play := {}
var _level_manager: LevelManager
var _bind_timer := 0.0
var _chase_token := 0


static func ensure(tree: SceneTree) -> void:
	if instance != null and is_instance_valid(instance):
		return
	AudioBuses.ensure()
	AudioBuses.apply_all()
	instance = AudioManager.new()
	instance.name = "AudioManager"
	tree.root.add_child.call_deferred(instance)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = MusicController.new()
	music.name = "Music"
	add_child(music)
	if not _pending_music.is_empty():
		music.play(str(_pending_music[0]), float(_pending_music[1]), 1.0)
		_pending_music = []


func _exit_tree() -> void:
	if instance == self:
		instance = null


# ───────────────────────────────────────────── одноразові звуки

static func _ready_instance() -> bool:
	return instance != null and is_instance_valid(instance) and instance.is_inside_tree()


## 2D-звук (UI, звуки гравця, що не потребують позиції)
static func sfx(id: String, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	if not _ready_instance():
		return null
	return instance._play_2d(id, volume_db, pitch)


static func ui(id: String, volume_db := 0.0) -> AudioStreamPlayer:
	return sfx(id, volume_db)


## Звук з порядковим номером варіанту (ui_star_01 … ui_star_05)
static func ui_indexed(id: String, index: int, volume_db := 0.0) -> AudioStreamPlayer:
	if not _ready_instance():
		return null
	return instance._play_2d(id, volume_db, 1.0, index)


## 3D-звук у світі: гучність і фільтр залежать від відстані до камери
static func sfx3d(id: String, position: Vector3, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	if not _ready_instance():
		return null
	return instance._play_3d(id, position, volume_db, pitch)


## Постійна 3D-петля, що живе в сцені (двигун авто тощо)
static func loop3d(id: String, parent: Node3D, volume_db := 0.0) -> AudioStreamPlayer3D:
	var stream := AudioLibrary.pick(id)
	if stream == null:
		return null
	var definition := AudioLibrary.def(id)
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = str(definition.get("bus", "Environment"))
	player.volume_db = float(definition.get("vol", 0.0)) + volume_db
	player.max_distance = float(definition.get("range", 40.0))
	player.unit_size = float(definition.get("unit", 5.0))
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	if bool(definition.get("loop", false)):
		player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP   # авто «пролітає» з доплер-ефектом
	parent.add_child(player)
	return player


func _cooldown_ok(id: String, definition: Dictionary) -> bool:
	var cooldown_ms := int(float(definition.get("cooldown", 0.0)) * 1000.0)
	if cooldown_ms <= 0:
		return true
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(id, -1000000)) < cooldown_ms:
		return false
	_last_play[id] = now
	return true


func _play_2d(id: String, volume_db: float, pitch: float, index := -1) -> AudioStreamPlayer:
	var definition := AudioLibrary.def(id)
	if definition.is_empty():
		return null
	var stream := AudioLibrary.pick(id) if index < 0 else AudioLibrary.pick_index(id, index)
	if stream == null:
		return null                     # файлу ще немає: мовчимо без помилок
	if not _cooldown_ok(id, definition):
		return null
	var player := _free_2d()
	if player == null:
		return null
	player.stream = stream
	player.bus = str(definition.get("bus", "SFX"))
	player.volume_db = float(definition.get("vol", 0.0)) + volume_db
	var jitter := float(definition.get("pitch", 0.0))
	player.pitch_scale = maxf(0.1, pitch * (1.0 + randf_range(-jitter, jitter)))
	player.play()
	_log(id)
	return player


func _play_3d(id: String, position: Vector3, volume_db: float, pitch: float) -> AudioStreamPlayer3D:
	var definition := AudioLibrary.def(id)
	if definition.is_empty():
		return null
	var stream := AudioLibrary.pick(id)
	if stream == null:
		return null
	if not _cooldown_ok(id, definition):
		return null
	var player := _free_3d()
	if player == null:
		return null
	player.stream = stream
	player.bus = str(definition.get("bus", "SFX"))
	player.volume_db = float(definition.get("vol", 0.0)) + volume_db
	player.max_distance = float(definition.get("range", 40.0))
	player.unit_size = float(definition.get("unit", 5.0))
	var jitter := float(definition.get("pitch", 0.0))
	player.pitch_scale = maxf(0.1, pitch * (1.0 + randf_range(-jitter, jitter)))
	player.global_position = position
	player.play()
	_log(id)
	return player


func _free_2d() -> AudioStreamPlayer:
	for player in _pool_2d:
		if not player.playing:
			return player
	if _pool_2d.size() < POOL_2D:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool_2d.append(player)
		return player
	return null


func _free_3d() -> AudioStreamPlayer3D:
	for player in _pool_3d:
		if not player.playing:
			return player
	if _pool_3d.size() < POOL_3D:
		var player := AudioStreamPlayer3D.new()
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		_pool_3d.append(player)
		return player
	return null


func _log(id: String) -> void:
	if log_enabled:
		play_log.append([Time.get_ticks_msec(), id])


## Зупинити всі одноразові звуки (перехід між сценами). Музика керується окремо.
func stop_all_sfx() -> void:
	for player in _pool_2d:
		player.stop()
	for player in _pool_3d:
		player.stop()


## Викликає SceneFlow перед зміною сцени
static func on_scene_transition(music_fade := 0.7) -> void:
	if not _ready_instance():
		return
	instance.stop_all_sfx()
	instance._chase_token += 1          # скасовує відкладені музичні події погоні
	instance.music.stop(music_fade)


# ───────────────────────────────────────────── музика

static func play_music(id: String, fade_in := 1.5, fade_out := 1.0) -> void:
	if _ready_instance():
		instance.music.set_ducked(false, 0.0, 0.0)
		instance.music.play(id, fade_in, fade_out)
	else:
		_pending_music = [id, fade_in]


static func stop_music(fade := 1.0) -> void:
	if _ready_instance():
		instance.music.stop(fade)


func _process(delta: float) -> void:
	_bind_timer -= delta
	if _bind_timer > 0.0:
		return
	_bind_timer = 0.4
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager != _level_manager:
		_unbind_level_manager()
		_level_manager = level_manager
		if _level_manager != null:
			_level_manager.level_ready.connect(_on_level_ready)
			_level_manager.level_loading.connect(_on_level_loading)
			_level_manager.results_ready.connect(_on_results_ready)
			_level_manager.game_completed.connect(_on_game_completed)
			if _level_manager.state == LevelManager.State.READY or _level_manager.state == LevelManager.State.DELIVERY_ACTIVE:
				_on_level_ready(_level_manager.current_level())


func _unbind_level_manager() -> void:
	if _level_manager != null and is_instance_valid(_level_manager):
		_level_manager.level_ready.disconnect(_on_level_ready)
		_level_manager.level_loading.disconnect(_on_level_loading)
		_level_manager.results_ready.disconnect(_on_results_ready)
		_level_manager.game_completed.disconnect(_on_game_completed)
	_level_manager = null


func _on_level_ready(_data: DeliveryLevelData) -> void:
	_chase_token += 1
	music.set_ducked(false, 0.0, 0.0)
	var number := _level_manager.level_index + 1 if _level_manager != null else 1
	music.play(AudioLibrary.music_for_level(number), 1.8, 0.8)


func _on_level_loading(_data: DeliveryLevelData) -> void:
	_chase_token += 1
	stop_all_sfx()
	music.stop(0.4)


func _on_results_ready(_payload: Dictionary) -> void:
	music.set_ducked(true, -7.0, 0.6)


func _on_game_completed() -> void:
	music.set_ducked(false, 0.0, 0.0)
	music.play("music_ending", 2.0, 1.0)


# ───────────────────────────────────────────── Level 5: динамічна музика

## CALM → ESCAPE → CHASE → CAUGHT → SILENCE → DELIVERY (події надсилає ChaseDirector)
static func on_chase_event(event_name: String) -> void:
	if _ready_instance():
		instance._handle_chase_event(event_name)


func _handle_chase_event(event_name: String) -> void:
	_chase_token += 1
	var token := _chase_token
	match event_name:
		"CHASE_START":
			# качка раптом тікає: спокійна тема затихає, швидкий джаз плавно наростає
			music.play("music_chase", 1.4, 0.7)
		"DUCK_CAUGHT":
			# різкий обрив, коротка тиша, одне крякання, потім повернення до спокою
			music.cut()
			await get_tree().create_timer(1.1, true).timeout
			if token != _chase_token:
				return
			var duck := get_tree().get_first_node_in_group("duck") as Node3D
			if duck != null:
				AudioManager.sfx3d("duck_idle", duck.global_position)
			await get_tree().create_timer(1.7, true).timeout
			if token != _chase_token:
				return
			music.play("music_delivery", 2.5, 0.5)
		"CHASE_FAILED":
			music.stop(0.6)


## Звук результату доставки: фанфари/сумний мотив і голос качки
static func on_delivery_result(success: bool) -> void:
	if not _ready_instance():
		return
	AudioManager.ui("ui_delivery_complete" if success else "ui_delivery_failed")
	if success:
		var duck := instance.get_tree().get_first_node_in_group("duck") as Node3D
		if duck != null:
			AudioManager.sfx3d("duck_delivery", duck.global_position)
