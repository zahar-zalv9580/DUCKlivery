class_name PlayerAudio
extends Node

## Звуки гравця: кроки (за пройденою відстанню й типом поверхні), біг, стрибок, приземлення,
## взаємодія, підняття/опускання/кидок качки, хліб. Додається до Player сам.

var _player: Player
var _distance := 0.0
var _was_on_floor := true
var _air_time := 0.0


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		return
	_player.duck_picked_up.connect(func():
		AudioManager.sfx("player_pickup_duck")
		AudioManager.sfx("player_duck_carry"))
	_player.duck_dropped.connect(func(): AudioManager.sfx("player_drop_duck"))
	_player.duck_thrown.connect(func(): AudioManager.sfx("player_throw_duck"))
	_player.bread_picked_up.connect(func(): AudioManager.sfx("player_pickup_bread"))
	_player.bread_thrown.connect(func(): AudioManager.sfx("player_throw_bread"))


func _physics_process(delta: float) -> void:
	if _player == null or not _player.controls_enabled:
		_distance = 0.0
		_was_on_floor = _player == null or _player.is_on_floor()
		return
	var on_floor := _player.is_on_floor()
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()

	# стрибок і приземлення
	if _was_on_floor and not on_floor and _player.velocity.y > 1.5:
		AudioManager.sfx("player_jump")
	if not on_floor:
		_air_time += delta
	elif not _was_on_floor and _air_time > 0.2:
		AudioManager.sfx("player_land", clampf(_air_time * 4.0 - 4.0, -4.0, 3.0))
	if on_floor:
		_air_time = 0.0
	_was_on_floor = on_floor

	# кроки: чим швидше, тим коротший крок за часом
	if on_floor and speed > 0.7:
		var sprinting := speed > _player.walk_speed * 1.2
		_distance += speed * delta
		if _distance >= (1.05 if sprinting else 1.35):
			_distance = 0.0
			_step(sprinting)
	else:
		_distance = minf(_distance, 0.5)

	if Input.is_action_just_pressed("interact") and _player.get_focused() != null:
		AudioManager.sfx("player_interact")


func _step(sprinting: bool) -> void:
	var surface := SurfaceProbe.surface_at(_player.global_position, _player.get_world_3d(), get_tree())
	AudioManager.sfx("player_footstep_" + surface, 2.0 if sprinting else 0.0)
