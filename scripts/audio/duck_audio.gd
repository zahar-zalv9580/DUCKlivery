class_name DuckAudio
extends Node

## Голос і рух качки. Звуки залежать від СТАНУ, але запускаються лише при зміні стану
## або за окремими таймерами. AI-оновлення кожного кадру звук не запускають.

## стан → [мін. пауза, макс. пауза, id] для періодичного крякання
const PERIODIC := {
	Duck.State.IDLE: [7.0, 13.0, "duck_idle"],
	Duck.State.FOLLOW: [8.0, 15.0, "duck_follow"],
	Duck.State.CARRIED: [7.0, 12.0, "duck_carried"],
	Duck.State.CHASE: [1.8, 3.2, "duck_chase"],
	Duck.State.FLEE: [1.5, 2.6, "duck_flee"],
}

const MIN_VOCAL_GAP_MS := 650

var _duck: Duck
var _timer := 3.0
var _last_vocal_ms := -100000
var vocal_count := 0          ## для тестів


func _ready() -> void:
	_duck = get_parent() as Duck
	if _duck == null:
		return
	_duck.state_changed.connect(_on_state_changed)
	_duck.quality_changed.connect(_on_quality_changed)
	_reset_timer(_duck.state)


func _process(delta: float) -> void:
	if _duck == null or not PERIODIC.has(_duck.state):
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_vocal(str(PERIODIC[_duck.state][2]))
	_reset_timer(_duck.state)


func _on_state_changed(_old: int, new_state: int) -> void:
	match new_state:
		Duck.State.FOLLOW:
			_vocal("duck_follow")
		Duck.State.DISTRACTED:
			_vocal("duck_distracted")
		Duck.State.FLEE:
			_vocal("duck_flee", true)
		Duck.State.CHASE:
			_vocal("duck_chase", true)
		Duck.State.CARRIED:
			_vocal("duck_carried", true)
		Duck.State.THROWN:
			_vocal("duck_thrown", true)
			AudioManager.sfx3d("duck_wing", _duck.global_position)
	_reset_timer(new_state)


func _on_quality_changed(_value: float, change: float) -> void:
	if change < -1.0:
		_vocal("duck_hurt", true)


func _reset_timer(state: int) -> void:
	if PERIODIC.has(state):
		_timer = randf_range(float(PERIODIC[state][0]), float(PERIODIC[state][1]))


## Спокійне крякання не частіше ніж раз на MIN_VOCAL_GAP_MS. Важливі події (піймали, тікає, погоня, удар)
## форсуються, а від спаму їх захищає ліміт частоти кожного звуку в AudioLibrary (cooldown).
func _vocal(id: String, force := false) -> void:
	if _duck == null or get_tree().paused:
		return
	var now := Time.get_ticks_msec()
	if not force and now - _last_vocal_ms < MIN_VOCAL_GAP_MS:
		return
	if AudioManager.sfx3d(id, _duck.global_position) != null:
		_last_vocal_ms = now
		vocal_count += 1


## Крок качки (викликає Duck, коли пройдено певну відстань)
func footstep(speed: float) -> void:
	if _duck == null:
		return
	AudioManager.sfx3d("duck_step", _duck.global_position, 3.0 if speed > 3.0 else 0.0, 1.15 if speed > 3.0 else 1.0)
