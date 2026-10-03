class_name PlayerHands
extends Node3D

@export_group("Hands feel")
@export var smooth := 10.0
@export var lag_from_move := 0.012
@export var lag_from_mouse := 0.00004
@export var bob_amount := 0.012
@export var max_offset := 0.12

@export_group("Holding")
@export var hold_left := Vector3(-0.28, -0.42, -0.72)
@export var hold_right := Vector3(0.28, -0.42, -0.72)
@export var pose_smooth := 14.0

@onready var player: Player = owner as Player
@onready var left_blob: Node3D = $LeftBlob
@onready var right_blob: Node3D = $RightBlob

var kick := 0.0   # «поштовх» вперед під час кидка (анімується твіном)

var _base_pos: Vector3
var _left_rest: Vector3
var _right_rest: Vector3
var _holding := false


func _ready() -> void:
	_base_pos = position
	_left_rest = left_blob.position
	_right_rest = right_blob.position


func _process(delta: float) -> void:
	if player == null:
		return

	# Пози блобів: звичайна / «тримаю качку»
	var t_pose := 1.0 - exp(-pose_smooth * delta)
	left_blob.position = left_blob.position.lerp(hold_left if _holding else _left_rest, t_pose)
	right_blob.position = right_blob.position.lerp(hold_right if _holding else _right_rest, t_pose)

	# Відставання від руху й миші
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
	offset.z -= kick   # поштовх додаємо після ліміту, щоб його не обрізало

	position = position.lerp(_base_pos + offset, 1.0 - exp(-smooth * delta))


func set_holding(value: bool) -> void:
	_holding = value


func play_throw() -> void:
	var tween := create_tween()
	tween.tween_property(self, "kick", 0.0, 0.3) \
		.from(0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func toggle_blobs() -> void:
	left_blob.visible = not left_blob.visible
	right_blob.visible = left_blob.visible
