extends Node3D

@export_group("Hands feel")
@export var smooth := 10.0
@export var lag_from_move := 0.012      # руки відстають від руху гравця
@export var lag_from_mouse := 0.00004   # ...і від повороту миші
@export var bob_amount := 0.012
@export var max_offset := 0.12          # ліміт зсуву, щоб руки не «тікали»

@onready var player: Player = owner as Player

var _base_pos: Vector3


func _ready() -> void:
	_base_pos = position


func _process(delta: float) -> void:
	if not visible or player == null:
		return

	var local_vel := player.global_transform.basis.inverse() * player.velocity

	var mouse_vel := Vector2.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mouse_vel = Input.get_last_mouse_velocity()

	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var intensity := clampf(speed / player.sprint_speed, 0.0, 1.0)

	var offset := Vector3(
		-local_vel.x * lag_from_move - mouse_vel.x * lag_from_mouse,
		-local_vel.y * lag_from_move * 0.5 + mouse_vel.y * lag_from_mouse
			+ sin(player.bob_time - 0.5) * bob_amount * intensity,
		-local_vel.z * lag_from_move)
	offset = offset.limit_length(max_offset)

	position = position.lerp(_base_pos + offset, 1.0 - exp(-smooth * delta))
