class_name Player
extends CharacterBody3D

@export_group("Movement")
@export var walk_speed := 4.0
@export var sprint_speed := 7.0
@export var acceleration := 12.0
@export var deceleration := 16.0
@export_range(0.0, 1.0) var air_control := 0.35
@export var jump_velocity := 4.5

@export_group("Stairs")
@export var max_step_height := 0.45

@export_group("Look")
@export var mouse_sensitivity := 0.0025
@export var pitch_limit_deg := 85.0

@export_group("Camera feel")
@export var bob_amount := 0.035
@export var bob_frequency := 0.7
@export var sway_roll_deg := 1.2
@export var camera_smooth := 12.0

@export_group("Duck carrying")
@export var throw_force := 12.0
@export var throw_up_bias := 0.2          # трохи вгору, щоб політ мав дугу
@export var inherit_velocity := 0.5       # частка власної швидкості, що додається до кидка
@export var drop_forward_speed := 1.5

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var hands: PlayerHands = $Head/Camera3D/Hands
@onready var hold_point: Node3D = $Head/Camera3D/Hands/HoldPoint

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var bob_time := 0.0
var _snapped_to_stairs_last_frame := false
var _focused: Node = null
var held_duck: Duck = null

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_snap_length = max_step_height
	add_to_group("player")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(
			head.rotation.x,
			deg_to_rad(-pitch_limit_deg),
			deg_to_rad(pitch_limit_deg))

	if event.is_action_pressed("interact"):
		_try_interact()

	if event.is_action_pressed("toggle_hands"):
		hands.toggle_blobs()
		
	if event.is_action_pressed("throw") and is_instance_valid(held_duck):
		throw_duck()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var target_speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var target_velocity := direction * target_speed

	var rate := acceleration if direction != Vector3.ZERO else deceleration
	if not is_on_floor():
		rate *= air_control

	velocity.x = move_toward(velocity.x, target_velocity.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, rate * delta)

	var step := StepClimber.try_step_up(self, delta, max_step_height, _snapped_to_stairs_last_frame)
	if step > 0.0:
		camera.position.y -= step   # камера плавно наздожене в _update_camera_feel
		_snapped_to_stairs_last_frame = true
	else:
		move_and_slide()
		_snapped_to_stairs_last_frame = false
	_update_focus()


func _process(delta: float) -> void:
	_update_camera_feel(delta)


func _update_camera_feel(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var intensity := clampf(horizontal_speed / sprint_speed, 0.0, 1.0)

	if is_on_floor() and horizontal_speed > 0.1:
		bob_time += delta * horizontal_speed * bob_frequency * TAU

	var target_pos := Vector3(
		cos(bob_time * 0.5) * bob_amount * 0.5 * intensity,
		sin(bob_time) * bob_amount * intensity,
		0.0)

	var local_vel := global_transform.basis.inverse() * velocity
	var target_roll := -(local_vel.x / sprint_speed) * deg_to_rad(sway_roll_deg)

	var t := 1.0 - exp(-camera_smooth * delta)
	camera.position = camera.position.lerp(target_pos, t)
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, t)


func _update_focus() -> void:
	var target: Node = null
	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider() as Node
		if collider != null and collider.has_method("interact"):
			target = collider

	if target == _focused:
		return
	if is_instance_valid(_focused) and _focused.has_method("set_focused"):
		_focused.set_focused(false)
	_focused = target
	if _focused != null and _focused.has_method("set_focused"):
		_focused.set_focused(true)


func _try_interact() -> void:
	if is_instance_valid(_focused):
		_focused.interact(self)       # кнопки, двері, нова качка...
	elif is_instance_valid(held_duck):
		drop_duck()                   # нікуди не дивимось: опускаємо качку

func pick_up_duck(duck: Duck) -> void:
	if is_instance_valid(held_duck):
		return
	held_duck = duck
	duck.pick_up(hold_point)
	hands.set_holding(true)


func drop_duck() -> void:
	if not is_instance_valid(held_duck):
		return
	var forward := -camera.global_transform.basis.z
	_release_duck(forward * drop_forward_speed + velocity * 0.5, false)


func throw_duck() -> void:
	if not is_instance_valid(held_duck):
		return
	var dir := (-camera.global_transform.basis.z + Vector3.UP * throw_up_bias).normalized()
	_release_duck(dir * throw_force + velocity * inherit_velocity, true)
	hands.play_throw()


func _release_duck(launch_velocity: Vector3, is_throw: bool) -> void:
	var duck := held_duck
	held_duck = null
	duck.global_position = _safe_release_position()
	duck.release(launch_velocity, is_throw)
	hands.set_holding(false)


# Якщо між камерою і руками стіна або підлога, качку ставимо перед нею, а не всередину
func _safe_release_position() -> Vector3:
	var from := camera.global_position
	var to := hold_point.global_position
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)   # маска: World
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return to
	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = hit["normal"]
	return hit_pos + hit_normal * 0.35
