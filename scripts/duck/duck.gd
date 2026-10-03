class_name Duck
extends CharacterBody3D

enum State { IDLE, FOLLOW, DISTRACTED, FLEE, CHASE, CARRIED, THROWN }

signal state_changed(old_state: State, new_state: State)

@export_group("References")
@export var follow_target: Node3D            ## Гравець
@export var debug_interest: Node3D           ## Тестова «цікава» точка (клавіша G)
@export var outline_material: Material       ## Порожньо = біла за замовчуванням

@export_group("Speed")
@export var walk_speed := 2.2
@export var run_speed := 4.5
@export var catchup_speed := 7.5
@export var flee_speed := 5.5
@export var chase_speed := 5.0
@export var distract_speed := 2.8
@export var acceleration := 10.0
@export var turn_speed := 8.0
@export var max_step_height := 0.25

@export_group("Follow")
@export var follow_offset := Vector3(0.9, 0.0, 1.2)  ## x вправо, z назад від гравця
@export var stop_distance := 1.5
@export var stop_hysteresis := 0.3
@export var walk_distance := 4.0
@export var run_distance := 8.0

@export_group("Idle")
@export var idle_after_seconds := 1.5
@export var idle_wake_distance := 0.6

@export_group("Distracted")
@export var distract_arrive_distance := 0.6

@export_group("Flee")
@export var flee_distance := 8.0
@export var flee_safe_distance := 7.0
@export var flee_max_time := 4.0

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var visual: Node3D = $Visual
@onready var detection_area: Area3D = $DetectionArea
@onready var audio_idle: AudioStreamPlayer3D = $DuckAudio/Idle
@onready var audio_interact: AudioStreamPlayer3D = $DuckAudio/Interact
@onready var audio_scared: AudioStreamPlayer3D = $DuckAudio/Scared
@onready var debug_label := get_node_or_null("DebugLabel") as Label3D

var state: State = State.FOLLOW
var interesting_object: Node3D
var chase_target: Node3D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _nav_ready := false
var _repath_timer := 0.0
var _snapped_to_stairs_last_frame := false
var _look_yaw_override := NAN

var _prev_target_pos := Vector3.ZERO
var _target_speed := 0.0
var _holding := false
var _still_time := 0.0
var _idle_look_timer := 0.0
var _arrived_at_object := false
var _distract_linger := 3.0
var _danger_position := Vector3.ZERO
var _danger_source: Node3D
var _flee_time_left := 0.0
var _flee_repick_timer := 0.0


func _ready() -> void:
	detection_area.body_entered.connect(_on_detection_body_entered)
	if follow_target != null:
		_prev_target_pos = follow_target.global_position
	_update_debug_label()
	# Навігаційна карта синхронізується лише після першого physics-кадру
	await get_tree().physics_frame
	if follow_target == null:	
		push_warning("Duck: Follow Target не призначено і гравця в групі 'player' не знайдено")
	_nav_ready = true


# ───────────────────────── Публічний інтерфейс ─────────────────────────

func change_state(new_state: State) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	_repath_timer = 0.0
	_look_yaw_override = NAN
	match new_state:
		State.FOLLOW:
			_holding = false
			_still_time = 0.0
		State.IDLE:
			_idle_look_timer = 0.5
		State.DISTRACTED:
			_arrived_at_object = false
	_update_debug_label()
	state_changed.emit(old, new_state)


## Качка зацікавилась об'єктом. linger < 0 = чекати, поки хтось викличе release_distraction()
func distract(object: Node3D, linger := 3.0) -> void:
	interesting_object = object
	_distract_linger = linger
	_arrived_at_object = false
	change_state(State.DISTRACTED)


func release_distraction() -> void:
	interesting_object = null
	change_state(State.FOLLOW)


## Небезпека в точці danger_position. source (необов'язково): об'єкт, за яким стежимо (машина).
func flee_from(danger_position: Vector3, source: Node3D = null) -> void:
	var was_fleeing := state == State.FLEE
	_danger_position = danger_position
	_danger_source = source
	_flee_time_left = flee_max_time
	_flee_repick_timer = 0.5
	change_state(State.FLEE)
	if _nav_ready:
		_pick_flee_goal()
	if not was_fleeing:
		_play(audio_scared)


func start_chase(target: Node3D) -> void:   # stub для Level 5
	chase_target = target
	change_state(State.CHASE)


# Інтерфейс для гравця (outline + E). Pickup допишемо в 2.6
func set_focused(value: bool) -> void:
	Outline.apply(visual, value, outline_material if outline_material else Outline.DEFAULT_MATERIAL)


func interact(_player: Node) -> void:
	print("Quack!")
	_play(audio_interact)


# ───────────────────────────── Основний цикл ─────────────────────────────

func _physics_process(delta: float) -> void:
	# CARRIED / THROWN реалізуємо в 2.6, поки AI в них вимкнений
	if state == State.CARRIED or state == State.THROWN:
		return
		
	if follow_target == null:
		follow_target = get_tree().get_first_node_in_group("player") as Node3D

	if follow_target != null:
		_target_speed = follow_target.global_position.distance_to(_prev_target_pos) / delta
		_prev_target_pos = follow_target.global_position

	if not is_on_floor():
		velocity.y -= gravity * delta

	var desired := Vector3.ZERO
	if _nav_ready:
		match state:
			State.IDLE: desired = _state_idle(delta)
			State.FOLLOW: desired = _state_follow(delta)
			State.DISTRACTED: desired = _state_distracted(delta)
			State.FLEE: desired = _state_flee(delta)
			State.CHASE: desired = _state_chase(delta)
	_debug_print(delta)
	_move(desired, delta)

	# Візуал «наздоганяє» різкий підйом на сходинку плавно
	visual.position.y = lerpf(visual.position.y, 0.0, 1.0 - exp(-12.0 * delta))


func _move(desired: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)

	var step := StepClimber.try_step_up(self, delta, max_step_height, _snapped_to_stairs_last_frame)
	if step > 0.0:
		visual.position.y -= step
		_snapped_to_stairs_last_frame = true
	else:
		move_and_slide()
		_snapped_to_stairs_last_frame = false

	_face(delta)


func _face(delta: float) -> void:
	var yaw := NAN
	if Vector2(velocity.x, velocity.z).length() > 0.2:
		yaw = atan2(-velocity.x, -velocity.z)   # качка «дивиться» в -Z
		_look_yaw_override = NAN
	elif not is_nan(_look_yaw_override):
		yaw = _look_yaw_override
	if is_nan(yaw):
		return
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


# ──────────────────────────────── Стани ────────────────────────────────

func _state_follow(delta: float) -> Vector3:
	if follow_target == null:
		return Vector3.ZERO

	var player_pos := follow_target.global_position
	var dist := _flat_distance_to(player_pos)

	# Зупинка з гістерезисом, щоб качка не смикалась на межі
	if _holding:
		if dist > stop_distance + stop_hysteresis:
			_holding = false
	elif dist < stop_distance:
		_holding = true

	if _holding:
		_look_at_point(player_pos)
		# Гравець стоїть, качка поруч: переходимо в IDLE
		if _target_speed < 0.3:
			_still_time += delta
			if _still_time >= idle_after_seconds:
				change_state(State.IDLE)
		else:
			_still_time = 0.0
		return Vector3.ZERO

	_still_time = 0.0
	_update_goal(follow_target.global_transform * follow_offset, delta)

	var speed := walk_speed                 # 1.5-4 м: іде
	if dist > run_distance:
		speed = catchup_speed               # > 8 м: наздоганяє
	elif dist > walk_distance:
		speed = run_speed                   # 4-8 м: біжить
	return _path_direction() * speed


func _state_idle(delta: float) -> Vector3:
	if follow_target != null \
			and _flat_distance_to(follow_target.global_position) > stop_distance + idle_wake_distance:
		change_state(State.FOLLOW)
		return Vector3.ZERO

	_idle_look_timer -= delta
	if _idle_look_timer <= 0.0:
		_idle_look_timer = randf_range(1.5, 3.5)
		_look_yaw_override = rotation.y + randf_range(-1.2, 1.2)   # «дивиться навколо»
		if randf() < 0.3:
			_play(audio_idle)
	return Vector3.ZERO


func _state_distracted(delta: float) -> Vector3:
	if not is_instance_valid(interesting_object):
		change_state(State.FOLLOW)
		return Vector3.ZERO

	var object_pos := interesting_object.global_position
	if _flat_distance_to(object_pos) <= distract_arrive_distance:
		_arrived_at_object = true

	if _arrived_at_object:
		_look_at_point(object_pos)
		if _distract_linger >= 0.0:
			_distract_linger -= delta
			if _distract_linger <= 0.0:
				release_distraction()
		return Vector3.ZERO

	_update_goal(object_pos, delta)
	return _path_direction() * distract_speed


func _state_flee(delta: float) -> Vector3:
	if is_instance_valid(_danger_source):
		_danger_position = _danger_source.global_position

	_flee_time_left -= delta
	if _flat_distance_to(_danger_position) >= flee_safe_distance or _flee_time_left <= 0.0:
		change_state(State.FOLLOW)
		return Vector3.ZERO

	# Періодично вибираємо ціль наново (небезпека може рухатись)
	_flee_repick_timer -= delta
	if _flee_repick_timer <= 0.0 or nav.is_navigation_finished():
		_flee_repick_timer = 0.5
		_pick_flee_goal()

	return _path_direction() * flee_speed


func _state_chase(delta: float) -> Vector3:   # stub
	if not is_instance_valid(chase_target):
		change_state(State.FOLLOW)
		return Vector3.ZERO
	if _flat_distance_to(chase_target.global_position) < 0.8:
		return Vector3.ZERO
	_update_goal(chase_target.global_position, delta)
	return _path_direction() * chase_speed


# ───────────────────────────── Допоміжне ─────────────────────────────

func _pick_flee_goal() -> void:
	var away := global_position - _danger_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -global_transform.basis.z   # небезпека «під ногами»: біжимо вперед
	away = away.normalized()

	var map := nav.get_navigation_map()
	var best_goal := global_position
	var best_score := -INF
	for angle_deg in [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0]:
		var dir := away.rotated(Vector3.UP, deg_to_rad(angle_deg))
		var wanted := global_position + dir * flee_distance
		var candidate := NavigationServer3D.map_get_closest_point(map, wanted)
		if candidate.distance_to(wanted) > 1.5:
			continue   # там немає навмеша (стіна / за межами карти)
		var score := candidate.distance_to(_danger_position) - absf(angle_deg) * 0.02
		if score > best_score:
			best_score = score
			best_goal = candidate
	nav.target_position = best_goal


func _path_direction() -> Vector3:
	if nav.is_navigation_finished():
		return Vector3.ZERO
	var to_next := nav.get_next_path_position() - global_position
	to_next.y = 0.0
	if to_next.length_squared() < 0.0001:
		return Vector3.ZERO
	return to_next.normalized()


# Перераховуємо маршрут не щокадру, а раз на interval секунд
func _update_goal(pos: Vector3, delta: float, interval := 0.2) -> void:
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = interval
		nav.target_position = pos


func _flat_distance_to(point: Vector3) -> float:
	var d := point - global_position
	d.y = 0.0
	return d.length()


func _look_at_point(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		_look_yaw_override = atan2(-d.x, -d.z)


func _play(player: AudioStreamPlayer3D) -> void:
	if player.stream != null:   # звуки ще не призначені = мовчимо без помилок
		player.play()


func _update_debug_label() -> void:
	if debug_label != null:
		debug_label.text = State.keys()[state]


func _on_detection_body_entered(body: Node3D) -> void:
	if state == State.CARRIED or state == State.THROWN:
		return
	if body.is_in_group("danger"):
		flee_from(body.global_position, body)


# ──────────────── Тільки для налагодження (у релізі вимкнено) ────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_F:   # втекти від гравця
			if follow_target != null:
				flee_from(follow_target.global_position, follow_target)
		KEY_G:   # зацікавитись debug-точкою
			if debug_interest != null:
				distract(debug_interest)
		KEY_C:   # погнатись за гравцем (stub)
			if follow_target != null:
				start_chase(follow_target)
		KEY_X:   # скинути в FOLLOW
			change_state(State.FOLLOW)
var _dbg_timer := 0.0

func _debug_print(delta: float) -> void:
	_dbg_timer -= delta
	if _dbg_timer > 0.0:
		return
	_dbg_timer = 1.0
	print("state=", State.keys()[state],
		" nav_ready=", _nav_ready,
		" target=", follow_target,
		" regions=", NavigationServer3D.map_get_regions(nav.get_navigation_map()).size(),
		" finished=", nav.is_navigation_finished(),
		" pos=", global_position,
		" next=", nav.get_next_path_position())
