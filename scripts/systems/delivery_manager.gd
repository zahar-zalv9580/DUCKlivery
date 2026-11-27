class_name DeliveryManager
extends Node

## Керує ОДНІЄЮ доставкою: фази, таймер, перевірка зони, рейтинг.
## Нічого не знає про номер рівня: налаштовується викликом begin_level().

enum Phase { WAITING, ACTIVE, COMPLETE, FAILED }

signal phase_changed(new_phase: Phase)
signal delivery_started
signal delivery_completed(result: Dictionary)
signal delivery_failed(reason: String)

@export var player: Player
@export var duck: Duck
@export var destination: DeliveryDestination

var data: DeliveryLevelData
var phase := Phase.WAITING
var delivery_time := 0.0
var attempts := 1
var last_result := {}

var _player_spawn_xf := Transform3D.IDENTITY
var _duck_spawn_xf := Transform3D.IDENTITY
var _ok := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("delivery_manager")
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if duck == null:
		duck = get_tree().get_first_node_in_group("duck") as Duck
	if player == null or duck == null or destination == null:
		push_error("DeliveryManager: потрібні Player, Duck і Destination")
		return
	destination.setup(duck, player)
	duck.state_changed.connect(_on_duck_state_changed)
	duck.quality_depleted.connect(_on_quality_depleted)
	destination.delivered.connect(_on_destination_delivered)
	_ok = true


func _process(delta: float) -> void:
	if phase != Phase.ACTIVE:
		return
	delivery_time += delta
	if data != null and data.time_limit > 0.0 and delivery_time >= data.time_limit:
		fail_delivery("Time is up")


## Налаштовує доставку (викликає LevelManager при кожному завантаженні й перезапуску)
func begin_level(level: DeliveryLevelData, level_attempts: int, player_xf: Transform3D, duck_xf: Transform3D) -> void:
	if not _ok:
		return
	data = level
	attempts = level_attempts
	_player_spawn_xf = player_xf
	_duck_spawn_xf = duck_xf
	_reset_world()


# ───────────────────────────── Потік доставки ─────────────────────────────

func _on_duck_state_changed(_old_state, new_state) -> void:
	# Доставка починається, коли гравець уперше бере качку
	if phase == Phase.WAITING and new_state == Duck.State.CARRIED:
		start_delivery()


func start_delivery() -> void:
	if phase != Phase.WAITING:
		return
	delivery_time = 0.0
	duck.follow_enabled = true
	destination.set_active(true)
	_set_phase(Phase.ACTIVE)
	delivery_started.emit()


func _on_destination_delivered() -> void:
	complete_delivery()


func complete_delivery() -> void:
	if phase != Phase.ACTIVE or data == null:
		return   # повторний або запізнілий сигнал нічого не робить
	_set_phase(Phase.COMPLETE)               # таймер зупинено
	destination.set_active(false)
	player.release_held_duck_gently()        # качка залишається в зоні, а не в руках
	duck.mark_delivered()                    # більше не інтерактивна
	last_result = RatingCalculator.calculate(data, delivery_time, duck.quality, attempts)
	_sfx_delivery_complete()
	delivery_completed.emit(last_result)


func _on_quality_depleted() -> void:
	fail_delivery("Duck quality depleted")


func fail_delivery(reason: String) -> void:
	if phase != Phase.ACTIVE:
		return
	_set_phase(Phase.FAILED)
	destination.set_active(false)
	_sfx_delivery_failed()
	delivery_failed.emit(reason)


# М'який скид: переставляємо існуючих гравця й качку, нових не створюємо
func _reset_world() -> void:
	delivery_time = 0.0
	last_result = {}
	destination.set_active(false)
	player.reset_to(_player_spawn_xf)                  # спочатку гравець (відпускає качку)
	duck.reset_to(_duck_spawn_xf, Duck.State.IDLE)     # потім качка
	duck.follow_enabled = false
	_set_phase(Phase.WAITING)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	phase_changed.emit(new_phase)


# ───── Audio hooks: реальні звуки підключимо в Phase 9 ─────
func _sfx_delivery_complete() -> void:
	AudioManager.on_delivery_result(true)


func _sfx_delivery_failed() -> void:
	AudioManager.on_delivery_result(false)
