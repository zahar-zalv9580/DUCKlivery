class_name Duck
extends CharacterBody3D

enum State { IDLE, FOLLOW, DISTRACTED, FLEE, CHASE, CARRIED, THROWN, DELIVERED }

const TRANSITIONS := {
	State.IDLE: [State.FOLLOW, State.DISTRACTED, State.FLEE, State.CHASE, State.CARRIED, State.THROWN, State.DELIVERED],
	State.FOLLOW: [State.IDLE, State.DISTRACTED, State.FLEE, State.CHASE, State.CARRIED, State.THROWN, State.DELIVERED],
	State.DISTRACTED: [State.IDLE, State.FOLLOW, State.FLEE, State.CHASE, State.CARRIED, State.THROWN, State.DELIVERED],
	State.FLEE: [State.IDLE, State.FOLLOW, State.CHASE, State.CARRIED, State.THROWN, State.DELIVERED],
	State.CHASE: [State.IDLE, State.FOLLOW, State.CARRIED, State.THROWN, State.DELIVERED],
	State.CARRIED: [State.THROWN],
	State.THROWN: [State.FOLLOW, State.CHASE, State.DELIVERED],
	State.DELIVERED: [],
}

signal state_changed(old_state: State, new_state: State)
signal quality_changed(new_value: float, change: float)
signal quality_depleted
signal chase_finished(caught: bool)
signal rescued
signal fell_out_of_world

@export_group("Interests")
@export var interest_radius := 14.0
@export var interest_check_interval := 0.4
@export var distract_timeout := 12.0     ## якщо за цей час не дійшла, забуває ціль

@export_group("References")
@export var follow_target: Node3D            ## Гравець
@export var outline_material: Material       ## Порожньо = біла за замовчуванням

@onready var audio_steps: AudioStreamPlayer3D = $DuckAudio/Steps
var _voice: DuckAudio

@export_group("Hazards")
@export var hazard_detection_radius := 24.0   ## Радіус «зору» качки на небезпеку (машини їдуть ~9 м/с)
@export var hazard_check_interval := 0.15
@export var hazard_reaction_time := 0.25      ## Затримка між «побачила» й «побігла»
@export var hazard_close_radius := 3.0        ## У період спокою після втечі реагуємо лише на небезпеку ближче цього
@export var hazard_cooldown := 1.5
@export var vehicle_hit_damage := 25.0

@export_group("Safety nets")
@export var kill_height := -15.0            ## Нижче цієї висоти качка «випала зі світу»
@export var respawn_on_fall := true
@export var rescue_after := 12.0            ## Секунд «застрягання» до порятунку (0 = вимкнено)
@export var rescue_quality_penalty := 0.0   ## Штраф до Quality за порятунок (0 = без штрафу)

@export_group("Speed")
@export var walk_speed := 2.2
@export var run_speed := 4.5
@export var catchup_speed := 7.5
@export var flee_speed := 5.5
@export var distract_speed := 2.8
@export var acceleration := 10.0
@export var turn_speed := 8.0
@export var max_step_height := 0.25

@export_group("Chase (Level 5)")
@export var chase_speed := 5.5
@export var chase_panic_speed := 6.5        ## Коли гравець ближче за chase_panic_distance (< sprint гравця!)
@export var chase_panic_distance := 6.0
@export var chase_slow_speed := 3.5         ## Коли гравець надто далеко: качка «чекає» (гумова стрічка)
@export var chase_slow_distance := 14.0
@export var chase_waypoint_reach := 0.8
@export var chase_avoid_radius := 0.4      ## радіус тіла качки в перевірці рухомих авто
@export var chase_brake_distance := 3.2    ## гарантована зупинка перед рухомим транспортом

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
@export var flee_min_distance := 6.0     ## Випадкова ціль втечі: від ... до ... метрів
@export var flee_max_distance := 14.0
@export var flee_safe_distance := 7.0    ## Дісталась цілі й небезпека далі за це: заспокоюється
@export var flee_max_time := 6.0

@export_group("Carry & Throw")
@export var carry_blend_time := 0.12     # за скільки секунд качка «влітає» в руки
@export var bounce_damping := 0.45
@export var floor_friction := 0.7
@export var landing_recover_time := 0.6
@export var thrown_max_time := 6.0         # запобіжник: після цього часу качка приземляється примусово
@export var impact_damage_speed := 0.0     # 0 = удар об стіну Quality не знижує
@export var impact_damage_per_speed := 1.5

@export_group("Quality")
@export var max_quality := 100.0

@export_group("Navigation")
@export var waypoint_reach := 0.35      ## Горизонтальна відстань, на якій точка шляху вважається досягнутою

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var visual: Node3D = $Visual
@onready var detection_area: Area3D = $DetectionArea
@onready var audio_idle: AudioStreamPlayer3D = $DuckAudio/Idle
@onready var audio_interact: AudioStreamPlayer3D = $DuckAudio/Interact
@onready var audio_scared: AudioStreamPlayer3D = $DuckAudio/Scared

var state: State = State.FOLLOW
var interesting_object: Node3D

var _chase_route: Array[Node3D] = []
var _chase_idx := 0
var _pending_interest: Node3D

var _stuck_time := 0.0
var _chase_block_time := 0.0
var _chase_unstick_left := 0.0
var _chase_unstick_dir := Vector3.ZERO
var _chase_unstick_count := 0
var _chase_unstick_window := 0.0
var _spawn_position := Vector3.ZERO
var _step_distance := 0.0

var follow_enabled := true    # до початку доставки качка стоїть і не йде за гравцем
var _delivered := false

var _hazard_timer := 0.0
var _hazard_react_left := -1.0
var _hazard_cooldown_left := 0.0
var _resume_chase := false
var _last_vehicle_hit_ms := -100000

var _interest_timer := 0.0
var _ignored := {}                  # id об'єкта → мс, до яких його ігноруємо
var _distract_elapsed := 0.0
var _flee_fixed := false
var _has_pending_flee := false
var _pending_flee_goal := Vector3.ZERO

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _nav_ready := false
var _repath_timer := 0.0
var _snapped_to_stairs_last_frame := false
var _look_yaw_override := NAN
var _world_parent: Node
var _carry_blend := 1.0
var _carry_start_pos := Vector3.ZERO
var _carry_start_quat := Quaternion.IDENTITY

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

var _path := PackedVector3Array()
var _path_idx := 0

const BODY_CENTER := Vector3(0.0, 0.275, 0.0)   # центр качки (для обертання при кидку)

var quality := 100.0

var _hold_point: Node3D
var _default_layer := 0
var _default_mask := 0
var _landed := false
var _recover_timer := 0.0
var _air_time := 0.0
var _spin_axis := Vector3.RIGHT
var _spin_speed := 0.0

func _ready() -> void:
	add_to_group("duck")
	_voice = DuckAudio.new()
	_voice.name = "DuckVoice"
	add_child(_voice)
	quality = max_quality
	_default_layer = collision_layer
	_default_mask = collision_mask
	var detection_shape := detection_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if detection_shape != null and detection_shape.shape is SphereShape3D:
		(detection_shape.shape as SphereShape3D).radius = hazard_detection_radius
	# Навігаційна карта синхронізується лише після першого physics-кадру
	await get_tree().physics_frame

	if follow_target == null:
		follow_target = get_tree().get_first_node_in_group("player") as Node3D
	if follow_target == null:
		push_warning("Duck: Follow Target не призначено і гравця в групі 'player' не знайдено")
	else:
		_prev_target_pos = follow_target.global_position

	_nav_ready = true


# ───────────────────────── Публічний інтерфейс ─────────────────────────

func change_state(new_state: State, force := false) -> bool:
	if new_state == state and not force:
		return false
	if not force and not (new_state in TRANSITIONS[state]):
		return false
	var old := state
	state = new_state
	_repath_timer = 0.0
	_look_yaw_override = NAN
	if old == State.FLEE:
		_hazard_cooldown_left = hazard_cooldown   # після втечі коротка «перерва»
	match new_state:
		State.FOLLOW:
			_holding = false
			_still_time = 0.0
			_stuck_time = 0.0
		State.IDLE:
			_idle_look_timer = 0.5
		State.DISTRACTED:
			_distract_elapsed = 0.0
			_arrived_at_object = false
	state_changed.emit(old, new_state)
	return true





func release_distraction() -> void:
	interesting_object = null
	change_state(State.FOLLOW)


## Небезпека в точці danger_position. Повертає false, якщо поточний стан важливіший за втечу
func flee_from(danger_position: Vector3, source: Node3D = null) -> bool:
	if state in [State.CHASE, State.CARRIED, State.THROWN, State.DELIVERED]:
		return false
	var was_fleeing := state == State.FLEE
	_danger_position = danger_position
	_danger_source = source
	_flee_time_left = flee_max_time
	_flee_repick_timer = 0.4
	if not was_fleeing and not change_state(State.FLEE):
		return false
	if _nav_map_ready():
		_pick_flee_goal()
	if not was_fleeing:
		_play(audio_scared)
	return true


## Качка зацікавилась об'єктом. linger < 0: чекати, поки хтось викличе release_distraction()
func distract(object: Node3D, linger := 3.0) -> bool:
	if state in [State.CHASE, State.FLEE, State.CARRIED, State.THROWN, State.DELIVERED]:
		return false
	interesting_object = object
	_distract_linger = linger
	_arrived_at_object = false
	_distract_elapsed = 0.0
	return change_state(State.DISTRACTED) or state == State.DISTRACTED


## Level 5: погоня. З CARRIED прямого переходу немає (потрібна подія, що випустить качку з рук)
func start_chase(route: Array[Node3D] = []) -> bool:
	if state == State.DELIVERED:
		return false
	_chase_route = route
	_chase_idx = 0
	_repath_timer = 0.0
	_path = PackedVector3Array()
	if state == State.THROWN:
		_resume_chase = true   # погоня почнеться після приземлення
		return true
	return change_state(State.CHASE)


# Інтерфейс для гравця (outline + E). Pickup допишемо в 2.6
func set_focused(value: bool) -> void:
	Outline.apply(visual, value, outline_material if outline_material else Outline.DEFAULT_MATERIAL)


func interact(player: Node) -> void:
	if not can_be_picked_up():
		return
	if player.has_method("pick_up_duck"):
		player.pick_up_duck(self)


# ───────────────────────────── Основний цикл ─────────────────────────────

func _physics_process(delta: float) -> void:
	if global_position.y < kill_height:
		fell_out_of_world.emit()
		if respawn_on_fall:
			rescue_to_player()
		return
	if state == State.CARRIED:
		return   # качка в руках: рухом займається батьківський HoldPoint
	if state == State.THROWN:
		_physics_thrown(delta)
		return
	if state == State.DELIVERED:
		_physics_delivered(delta)
		return
		
	if follow_target == null:
		follow_target = get_tree().get_first_node_in_group("player") as Node3D

	if follow_target != null and _nav_map_ready():
		_target_speed = follow_target.global_position.distance_to(_prev_target_pos) / delta
		_prev_target_pos = follow_target.global_position

	if not is_on_floor():
		velocity.y -= gravity * delta

	var desired := Vector3.ZERO
	if _nav_map_ready():
		if state == State.IDLE or state == State.FOLLOW or state == State.DISTRACTED:
			_check_hazards(delta)
		if state == State.IDLE or state == State.FOLLOW:
			_check_interests(delta)
		match state:
			State.IDLE: desired = _state_idle(delta)
			State.FOLLOW: desired = _state_follow(delta)
			State.DISTRACTED: desired = _state_distracted(delta)
			State.FLEE: desired = _state_flee(delta)
			State.CHASE: desired = _state_chase(delta)
	_move(desired, delta)
	_update_steps(delta)
	# Візуал «наздоганяє» різкий підйом на сходинку плавно
	visual.position.y = lerpf(visual.position.y, 0.0, 1.0 - exp(-12.0 * delta))


func _move(desired: Vector3, delta: float) -> void:
	if state == State.CHASE:
		desired = _chase_safe_velocity(desired)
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
	if not follow_enabled:
		change_state(State.IDLE)   # до початку доставки качка стоїть (також після втечі)
		return Vector3.ZERO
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
	var goal := follow_target.global_transform * follow_offset
	_update_goal(goal, delta)
	if dist > stop_distance + 1.0:
		_check_stuck(delta, goal)
	else:
		_stuck_time = 0.0

	var speed := walk_speed                 # 1.5-4 м: іде
	if dist > run_distance:
		speed = catchup_speed               # > 8 м: наздоганяє
	elif dist > walk_distance:
		speed = run_speed                   # 4-8 м: біжить
	return _path_direction() * speed


func _state_idle(delta: float) -> Vector3:
	if follow_enabled and follow_target != null \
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
		change_state(State.FOLLOW)   # хліб з'їдено або зник
		return Vector3.ZERO
	_distract_elapsed += delta
	var object_pos := interesting_object.global_position

	# Не дійшла за відведений час: ціль недосяжна, забуваємо її на 15 с
	if not _arrived_at_object and _distract_elapsed > distract_timeout:
		_ignored[interesting_object.get_instance_id()] = Time.get_ticks_msec() + 15000
		release_distraction()
		return Vector3.ZERO

	if not _arrived_at_object and _flat_distance_to(object_pos) <= distract_arrive_distance:
		_arrived_at_object = true
		if interesting_object.has_method("on_duck_arrived"):
			interesting_object.on_duck_arrived(self)   # їсть хліб, хлюпається в калюжі...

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
	if _flee_time_left <= 0.0:
		_flee_fixed = false
		change_state(State.FOLLOW)
		return Vector3.ZERO

	if _flee_fixed:
		# Тікаємо до заданої точки і там зупиняємось
		if _path.size() > 0 and _path_finished():
			_flee_fixed = false
			change_state(State.FOLLOW)
			return Vector3.ZERO
		return _path_direction() * flee_speed

	_flee_repick_timer -= delta
	if _path_finished() and _flee_repick_timer <= 0.0:
		if _flat_distance_to(_danger_position) >= flee_safe_distance:
			change_state(State.FOLLOW)
			return Vector3.ZERO
		_flee_repick_timer = 0.4
		_pick_flee_goal()
	return _path_direction() * flee_speed

func _state_chase(delta: float) -> Vector3:
	var speed := _chase_speed_now()

	# Режим маршруту: качка біжить по точках, поки не добіжить (втекла) або її не піймають
	if not _chase_route.is_empty():
		if _chase_idx >= _chase_route.size():
			_finish_chase(false)
			return Vector3.ZERO
		var waypoint := _chase_route[_chase_idx]
		if not is_instance_valid(waypoint):
			_chase_idx += 1
			return Vector3.ZERO
		_update_goal(waypoint.global_position, delta)
		var reached := _flat_distance_to(waypoint.global_position) < chase_waypoint_reach \
				or (_path.size() > 0 and _path_finished())
		if reached:
			_chase_idx += 1
			if _chase_idx >= _chase_route.size():
				_finish_chase(false)
				return Vector3.ZERO
			var next := _chase_route[_chase_idx]
			if is_instance_valid(next):
				_set_goal(next.global_position)   # одразу наступна точка, без паузи
		var route_dir := _path_direction()
		var unstick := _chase_unstick(route_dir, speed, delta)
		if unstick != Vector3.ZERO:
			return unstick
		return _chase_avoid(route_dir) * speed

	# Режим без маршруту: качка просто тікає від гравця
	if follow_target == null:
		return Vector3.ZERO
	_danger_position = follow_target.global_position
	_flee_repick_timer -= delta
	var player_close := _flat_distance_to(_danger_position) < chase_panic_distance
	if _flee_repick_timer <= 0.0 and (_path_finished() or player_close):
		_flee_repick_timer = 1.0
		_pick_flee_goal()
	return _chase_avoid(_path_direction()) * speed


## Захист від застрягання на погоні: якщо качка впирається в перешкоду (кут авто, клумба),
## вона на мить відступає вбік по нормалі стіни. Якщо це не допомагає кілька разів поспіль,
## її переносить уздовж навмеша на 2,5 м уперед, щоб погоня не застрягла назавжди.
func _chase_unstick(direction: Vector3, speed: float, delta: float) -> Vector3:
	_chase_unstick_window = maxf(_chase_unstick_window - delta, 0.0)
	if _chase_unstick_window <= 0.0:
		_chase_unstick_count = 0
	if _chase_unstick_left > 0.0:
		_chase_unstick_left -= delta
		return _chase_unstick_dir * speed
	if is_on_wall() and get_real_velocity().length() < speed * 0.35:
		_chase_block_time += delta
	else:
		_chase_block_time = maxf(_chase_block_time - delta * 2.0, 0.0)
	if _chase_block_time < 0.35:
		return Vector3.ZERO
	_chase_block_time = 0.0
	_chase_unstick_count += 1
	_chase_unstick_window = 6.0
	if _chase_unstick_count >= 4:
		_chase_unstick_count = 0
		var ahead := global_position + direction * 2.5
		global_position = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), ahead) + Vector3.UP * 0.1
		velocity = Vector3.ZERO
		return Vector3.ZERO
	var normal := get_wall_normal()
	normal.y = 0.0
	if normal.length_squared() < 0.01:
		normal = -direction
	normal = normal.normalized()
	var lateral := Vector3(-direction.z, 0.0, direction.x)
	var side := lateral if lateral.dot(normal) >= 0.0 else -lateral
	_chase_unstick_dir = (side * 0.9 + normal * 0.5 + direction * 0.2).normalized()
	_chase_unstick_left = 0.45
	return _chase_unstick_dir * speed


## Маршрут у погоні вже прокладено з урахуванням вільного проходу.
## Не зміщуємо качку вбік від курсу: це могло затягнути її на бордюр/тротуар.
func _chase_avoid(dir: Vector3) -> Vector3:
	return dir


## Перевіряємо лише об'єм над землею: дорожній настил і тротуари не є перешкодами.
## Якщо попереду рухоме авто — пригальмовуємо, не змінюючи напрямок навігації.
func _chase_safe_velocity(desired: Vector3) -> Vector3:
	if desired.length_squared() < 0.001:
		return desired
	var direction := Vector3(desired.x, 0.0, desired.z).normalized()
	var speed := Vector2(desired.x, desired.z).length()
	var capsule := CapsuleShape3D.new()
	capsule.radius = chase_avoid_radius
	capsule.height = 0.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.85)
	query.motion = direction * maxf(chase_brake_distance, speed * 0.65)
	query.collision_mask = 8   # Лише рухомі транспортні засоби; статичні об'єкти вже враховані навмешем.
	query.exclude = [get_rid()]
	var cast := get_world_3d().direct_space_state.cast_motion(query)
	if cast.is_empty() or cast[0] >= 0.98:
		return desired
	var safe_distance := float(cast[0]) * query.motion.length()
	var safe_speed := sqrt(maxf(0.0, 2.0 * acceleration * maxf(safe_distance - 0.12, 0.0)))
	return direction * minf(speed, safe_speed)


func _chase_speed_now() -> float:
	if follow_target == null:
		return chase_speed
	var d := _flat_distance_to(follow_target.global_position)
	if d < chase_panic_distance:
		return chase_panic_speed
	if d > chase_slow_distance:
		return chase_slow_speed
	return chase_speed


func _finish_chase(caught: bool) -> void:
	if state != State.CHASE:
		return
	chase_finished.emit(caught)
	if not caught:
		change_state(State.IDLE)   # втекла; що далі (fail / restart), вирішує рівень


# ───────────────────────────── Допоміжне ─────────────────────────────

func _pick_flee_goal() -> void:
	var map := nav.get_navigation_map()
	var current_danger_dist := _flat_distance_to(_danger_position)

	# Випадкова точка навколо, але не ближче до небезпеки, ніж ми зараз
	for i in 12:
		var angle := randf() * TAU
		var dist := randf_range(flee_min_distance, flee_max_distance)
		var wanted := global_position + Vector3(sin(angle), 0.0, cos(angle)) * dist
		var candidate := NavigationServer3D.map_get_closest_point(map, wanted)
		if Vector2(candidate.x - wanted.x, candidate.z - wanted.z).length() > 1.5:
			continue   # там немає навмеша (стіна / за межами карти)
		var to_danger := Vector2(candidate.x - _danger_position.x, candidate.z - _danger_position.z)
		if to_danger.length() < current_danger_dist + 1.0:
			continue   # не біжимо до небезпеки
		_set_goal(candidate)
		return

	# Запасний варіант: просто від небезпеки
	var away := global_position - _danger_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -global_transform.basis.z
	_set_goal(NavigationServer3D.map_get_closest_point(
		map, global_position + away.normalized() * flee_min_distance))

# Карта готова, коли пройшла хоча б одну ітерацію синхронізації
func _nav_map_ready() -> bool:
	return _nav_ready and NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) > 0
# Перераховуємо маршрут не щокадру, а раз на interval секунд
func _update_goal(pos: Vector3, delta: float, interval := 0.2) -> void:
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = interval
		_set_goal(pos)


func _set_goal(pos: Vector3) -> void:
	_path = NavigationServer3D.map_get_path(nav.get_navigation_map(), global_position, pos, true)
	_path_idx = 1   # _path[0] це точка старту (під качкою), її пропускаємо


func _path_finished() -> bool:
	return _path_idx >= _path.size()


func _path_direction() -> Vector3:
	# Досягнуті точки пропускаємо, рахуючи ТІЛЬКИ по горизонталі
	# (навмеш висить над землею, тому 3D-відстань обманює)
	while _path_idx < _path.size() and _flat_distance_to(_path[_path_idx]) < waypoint_reach:
		_path_idx += 1
	if _path_idx >= _path.size():
		return Vector3.ZERO   # дійшли
	var to_waypoint := _path[_path_idx] - global_position
	to_waypoint.y = 0.0
	return to_waypoint.normalized()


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










		




	


# ───────────────────── Carry / Drop / Throw ─────────────────────

func can_be_picked_up() -> bool:
	return state != State.CARRIED and state != State.THROWN and state != State.DELIVERED


# Гравець питає це перед підсвічуванням і взаємодією
func can_interact() -> bool:
	return can_be_picked_up()

# Качка в руках гравця: AI і навігація вимкнені
func pick_up(hold_point: Node3D) -> void:
	if state == State.CHASE:
		chase_finished.emit(true)   # піймали!
	interesting_object = null
	_pending_interest = null
	_flee_fixed = false
	velocity = Vector3.ZERO
	set_focused(false)
	_set_collision_enabled(false)
	_world_parent = get_parent()
	_hold_point = hold_point
	reparent(hold_point, true)      # качка стає «дитиною» рук: рухається РІВНО разом із ними
	_carry_start_pos = position
	_carry_start_quat = quaternion
	_carry_blend = 0.0
	change_state(State.CARRIED)
	_play(audio_interact)

# is_throw = true: кидок, false: «обережно опустити»
func release(launch_velocity: Vector3, is_throw: bool) -> void:
	# Напрямок рахуємо до повернення у світ (у руках качка нахилялась разом з камерою)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	var yaw := global_rotation.y
	if forward.length_squared() > 0.01:
		yaw = atan2(-forward.x, -forward.z)

	# Повертаємо качку у світ зі збереженням позиції
	var world_parent := _world_parent if is_instance_valid(_world_parent) else get_tree().current_scene
	reparent(world_parent, true)
	_hold_point = null
	global_rotation = Vector3(0.0, yaw, 0.0)

	_set_collision_enabled(true)
	velocity = launch_velocity
	_landed = false
	_air_time = 0.0
	if is_throw:
		_spin_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.3),
			randf_range(-1.0, 1.0)).normalized()
		_spin_speed = randf_range(9.0, 15.0)
		_play(audio_scared)
	else:
		_spin_axis = Vector3.RIGHT
		_spin_speed = 0.0
	change_state(State.THROWN)


# Поки качка в руках, плавно летить до HoldPoint
func _process(delta: float) -> void:
	if state != State.CARRIED:
		return
	# Плавно «влітаємо» на місце, далі качка жорстко прив'язана до HoldPoint
	if _carry_blend < 1.0:
		_carry_blend = minf(_carry_blend + delta / carry_blend_time, 1.0)
		var t := smoothstep(0.0, 1.0, _carry_blend)
		position = _carry_start_pos.lerp(Vector3.ZERO, t)
		quaternion = _carry_start_quat.slerp(Quaternion.IDENTITY, t)


# Контрольована фізика: власна гравітація, відскок, тертя, без RigidBody і «молитов»
func _physics_thrown(delta: float) -> void:
	if _landed:
		# Коротка пауза «оговтуюсь»: нерухома, візуал вирівнюється
		visual.quaternion = visual.quaternion.slerp(Quaternion.IDENTITY, 1.0 - exp(-12.0 * delta))
		visual.position = BODY_CENTER - visual.basis * BODY_CENTER
		_recover_timer -= delta
		if _recover_timer <= 0.0:
			visual.quaternion = Quaternion.IDENTITY
			visual.position = Vector3.ZERO
			_leave_thrown()
		return

	_air_time += delta
	velocity.y -= gravity * delta

	# Кульбіт візуалу навколо центру качки (капсула колізії не обертається)
	visual.rotate_object_local(_spin_axis, _spin_speed * delta)
	visual.position = BODY_CENTER - visual.basis * BODY_CENTER

	var collision := move_and_collide(velocity * delta)
	if collision == null:
		if _air_time > thrown_max_time:
			_land()
		return

	var normal := collision.get_normal()
	var impact_speed := -velocity.dot(normal)
	if impact_damage_speed > 0.0 and impact_speed > impact_damage_speed:
		damage_quality((impact_speed - impact_damage_speed) * impact_damage_per_speed)

	velocity = velocity.bounce(normal) * bounce_damping
	if normal.angle_to(Vector3.UP) <= floor_max_angle:   # це підлога
		velocity.x *= floor_friction
		velocity.z *= floor_friction
		if absf(velocity.y) < 1.2 and Vector2(velocity.x, velocity.z).length() < 1.5:
			_land()


func _land() -> void:
	_landed = true
	velocity = Vector3.ZERO
	_recover_timer = landing_recover_time


func _set_collision_enabled(enabled: bool) -> void:
	collision_layer = _default_layer if enabled else 0
	collision_mask = _default_mask if enabled else 0
	detection_area.set_deferred("monitoring", enabled)


# ──────────────────────────── Quality ────────────────────────────

func damage_quality(amount: float) -> void:
	if amount <= 0.0 or quality <= 0.0:
		return
	var before := quality
	quality = maxf(quality - amount, 0.0)
	quality_changed.emit(quality, quality - before)
	_hit_reaction()
	if quality <= 0.0:
		quality_depleted.emit()   # «Delivery Failed» обробить система доставки (Фаза 5)


func restore_quality(amount: float) -> void:
	if amount <= 0.0 or quality >= max_quality:
		return
	var before := quality
	quality = minf(quality + amount, max_quality)
	quality_changed.emit(quality, quality - before)


func reset_quality() -> void:
	var before := quality
	quality = max_quality
	quality_changed.emit(quality, quality - before)


# Мультяшне «пласк»: качка сплющується й повертається пружиною
func _hit_reaction() -> void:
	_play(audio_scared)
	visual.scale = Vector3(1.25, 0.75, 1.25)
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
# «Застрягла»: стоїть поза навмешем (дах, огорожа) або шлях до гравця не веде туди, куди треба
func _check_stuck(delta: float, goal: Vector3) -> void:
	var map := nav.get_navigation_map()
	var on_mesh := NavigationServer3D.map_get_closest_point(map, global_position) \
		.distance_to(global_position) < 1.5

	var reachable := true
	if _path.size() > 1:
		var path_end := _path[_path.size() - 1]
		reachable = Vector2(path_end.x - goal.x, path_end.z - goal.z).length() < 3.0

	if on_mesh and reachable:
		_stuck_time = 0.0
		return
	_stuck_time += delta
	if rescue_after > 0.0 and _stuck_time >= rescue_after:
		rescue_to_player()


# Повертає качку до гравця (з мультяшним «пласком»)
func rescue_to_player() -> void:
	var spot := _spawn_position
	if follow_target != null:
		var wanted := follow_target.global_transform * follow_offset
		spot = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), wanted)
	global_position = spot + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_stuck_time = 0.0
	visual.position = Vector3.ZERO
	visual.quaternion = Quaternion.IDENTITY
	change_state(State.FOLLOW)
	if rescue_quality_penalty > 0.0:
		damage_quality(rescue_quality_penalty)
	else:
		_hit_reaction()
	rescued.emit()
	
# Крок звучить кожні ~0.8 м шляху, тому темп збігається зі швидкістю
func _update_steps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.3 or not is_on_floor():
		_step_distance = 0.0
		return
	_step_distance += speed * delta
	if _step_distance >= 0.8:
		_step_distance = 0.0
		if _voice != null:
			_voice.footstep(speed)           # звук кроку (пітч і гучність варіюються в DuckAudio)

# ───────────────────────── Інтеграція з системою доставки ─────────────────────────

func mark_delivered() -> void:
	_delivered = true
	set_focused(false)
	match state:
		State.CARRIED:
			release(Vector3.ZERO, false)   # якщо гравець не випустив її сам
		State.THROWN:
			pass   # дочекаємось приземлення: далі _physics_thrown переведе в DELIVERED
		_:
			velocity = Vector3.ZERO
			change_state(State.DELIVERED)


# Повертає качку на стартову позицію у початковий стан (без створення нової!)
func reset_to(xf: Transform3D, start_state: State = State.IDLE) -> void:
	# Якщо качка була в руках, повертаємо її у світ
	if is_instance_valid(_hold_point) and get_parent() == _hold_point:
		var world_parent := _world_parent if is_instance_valid(_world_parent) else get_tree().current_scene
		reparent(world_parent, true)
	_hazard_react_left = -1.0
	_hazard_cooldown_left = 0.0
	_resume_chase = false
	_pending_interest = null
	_flee_fixed = false
	_has_pending_flee = false
	_ignored.clear()
	_distract_elapsed = 0.0
	_hold_point = null
	_delivered = false
	_landed = false
	_set_collision_enabled(true)
	set_focused(false)
	global_transform = xf
	velocity = Vector3.ZERO
	visual.position = Vector3.ZERO
	visual.quaternion = Quaternion.IDENTITY
	visual.scale = Vector3.ONE
	_chase_route = []
	_path = PackedVector3Array()
	_stuck_time = 0.0
	_spawn_position = xf.origin
	reset_quality()
	change_state(start_state, true)


func _physics_delivered(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
	move_and_slide()
	if follow_target != null:
		_look_at_point(follow_target.global_position)   # задоволена качка дивиться на гравця
	_face(delta)


# ─────────────────────────────── Небезпеки (Phase 6.3) ───────────────────────────────

## Опитування замість одноразового сигналу: небезпеку оцінюємо щоразу, поки вона поруч
func _check_hazards(delta: float) -> void:
	_hazard_cooldown_left = maxf(_hazard_cooldown_left - delta, 0.0)
	_hazard_timer -= delta
	if _hazard_timer > 0.0:
		return
	_hazard_timer = hazard_check_interval
	var threat := _find_threat()
	if threat == null:
		_hazard_react_left = -1.0
		return
	if _hazard_react_left < 0.0:
		_hazard_react_left = hazard_reaction_time   # щойно побачила: реакція не миттєва
		return
	_hazard_react_left -= hazard_check_interval
	if _hazard_react_left <= 0.0:
		_hazard_react_left = -1.0
		flee_from(threat.global_position, threat)


## Найнебезпечніший об'єкт групи "danger" у полі зору. Об'єкти з методом threat_level_for самі оцінюють загрозу
func _find_threat() -> Node3D:
	var best: Node3D = null
	var best_level := 0.15
	for body in detection_area.get_overlapping_bodies():
		if not is_instance_valid(body) or not body.is_inside_tree() or not body.is_in_group("danger"):
			continue
		if _hazard_cooldown_left > 0.0 and _flat_distance_to(body.global_position) > hazard_close_radius:
			continue
		var level := 0.6   # статична небезпека без власної оцінки
		if body.has_method("threat_level_for"):
			level = body.threat_level_for(global_position)
		if level > best_level:
			best = body
			best_level = level
	return best


## Мультяшний відкид (удар машини тощо). Після приземлення качка повертається до справ
func knock_back(launch_velocity: Vector3) -> void:
	if state == State.DELIVERED or state == State.CARRIED:
		return
	_resume_chase = _resume_chase or state == State.CHASE
	velocity = launch_velocity
	_landed = false
	_air_time = 0.0
	_spin_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.3), randf_range(-1.0, 1.0)).normalized()
	_spin_speed = randf_range(9.0, 15.0)
	_play(audio_scared)
	change_state(State.THROWN)   # якщо вже в польоті, змінилась лише швидкість


## Удар машини: знижує Quality, відкидає. direction: напрямок руху машини
func hit_by_vehicle(direction: Vector3) -> void:
	if state == State.DELIVERED or state == State.CARRIED:
		return
	var now := Time.get_ticks_msec()
	if now - _last_vehicle_hit_ms < 1200:
		return   # не б'ємо двічі за один проїзд
	_last_vehicle_hit_ms = now
	GameSession.add_stat("duck_hits")
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	damage_quality(vehicle_hit_damage)
	knock_back(flat * 7.0 + Vector3.UP * 6.0 + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)))


func _leave_thrown() -> void:
	if _delivered:
		change_state(State.DELIVERED)
		return
	if _resume_chase:
		_resume_chase = false
		change_state(State.CHASE)
		return
	change_state(State.FOLLOW)
	if _has_pending_flee:
		_has_pending_flee = false
		flee_to(_pending_flee_goal)   # відмова зони, що сталась у польоті або в руках
		return
	if is_instance_valid(_pending_interest):
		var target := _pending_interest
		_pending_interest = null
		if not target.has_method("is_attractive_to") or target.is_attractive_to(self):
			var linger := 1.5
			if target.has_method("get_linger_time"):
				linger = target.get_linger_time()
			if distract(target, linger):
				return
	_pending_interest = null
	_hazard_timer = 0.0
	_hazard_cooldown_left = 0.0
	_hazard_react_left = -1.0
	
	# ─────────────────────── Інтереси (хліб, калюжі...) і відмова зони ───────────────────────

## Раз на interest_check_interval шукає найближчий привабливий і досяжний об'єкт групи duck_interests
func _check_interests(delta: float) -> void:
	if not follow_enabled:
		return
	_interest_timer -= delta
	if _interest_timer > 0.0:
		return
	_interest_timer = interest_check_interval
	var now := Time.get_ticks_msec()
	var best: Node3D = null
	var best_distance := interest_radius
	for node in get_tree().get_nodes_in_group("duck_interests"):
		var candidate := node as Node3D
		if candidate == null or not is_instance_valid(candidate):
			continue
		if now < int(_ignored.get(candidate.get_instance_id(), 0)):
			continue
		if candidate.has_method("is_attractive_to") and not candidate.is_attractive_to(self):
			continue
		var distance := _flat_distance_to(candidate.global_position)
		if distance < best_distance and _is_reachable(candidate.global_position):
			best = candidate
			best_distance = distance
	if best != null:
		var linger := 1.5
		if best.has_method("get_linger_time"):
			linger = best.get_linger_time()
		distract(best, linger)


func _is_reachable(point: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(nav.get_navigation_map(), global_position, point, true)
	if path.is_empty():
		return false
	var last := path[path.size() - 1]
	return Vector2(last.x - point.x, last.z - point.z).length() < 2.5


## Тікає до заданої точки й там зупиняється (відмова зони, втеча до виходу)
func flee_to(goal: Vector3, source: Node3D = null) -> bool:
	if state in [State.CHASE, State.CARRIED, State.DELIVERED]:
		return false
	if state == State.THROWN:
		_has_pending_flee = true   # почнемо після приземлення
		_pending_flee_goal = goal
		return true
	_danger_source = source
	_flee_time_left = flee_max_time + 6.0
	_flee_fixed = true
	if state != State.FLEE and not change_state(State.FLEE):
		_flee_fixed = false
		return false
	if _nav_map_ready():
		_set_goal(goal)
	_play(audio_scared)
	return true


## Зона відмови (Eye Street): качка тікає до безпечної точки
func refuse_zone(goal: Vector3) -> bool:
	return flee_to(goal)
## Весела «танцювальна» анімація візуалу (калюжа): гойдається з боку в бік
func play_splash(duration := 2.0) -> void:
	var tween := create_tween()
	var steps := 6
	for i in steps:
		var dir := 1.0 if i % 2 == 0 else -1.0
		tween.tween_property(visual, "rotation:z", dir * 0.28, duration / float(steps) * 0.5)
	tween.tween_property(visual, "rotation:z", 0.0, 0.2)

## Качка вистрибнула з рук до цікавого об'єкта (калюжа): після приземлення знову відволікається на нього
func hop_out_for(interest: Node3D) -> void:
	_pending_interest = interest
	_play(audio_interact)   # писк
