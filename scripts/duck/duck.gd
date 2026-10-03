class_name Duck
extends CharacterBody3D

enum State { IDLE, FOLLOW, DISTRACTED, FLEE, CHASE, CARRIED, THROWN }

signal state_changed(old_state: State, new_state: State)
signal quality_changed(new_value: float, change: float)
signal quality_depleted
signal chase_finished(caught: bool)
signal rescued
signal fell_out_of_world

@export_group("References")
@export var follow_target: Node3D            ## Гравець
@export var debug_interest: Node3D           ## Тестова «цікава» точка (клавіша G)
@export var outline_material: Material       ## Порожньо = біла за замовчуванням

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
@export var debug_chase_route: Array[Node3D] = []   ## Тестовий маршрут (клавіша C)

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
@export var debug_draw_path := true     ## Червона лінія маршруту (можна вимкнути)

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var visual: Node3D = $Visual
@onready var detection_area: Area3D = $DetectionArea
@onready var audio_idle: AudioStreamPlayer3D = $DuckAudio/Idle
@onready var audio_interact: AudioStreamPlayer3D = $DuckAudio/Interact
@onready var audio_scared: AudioStreamPlayer3D = $DuckAudio/Scared
@onready var debug_label := get_node_or_null("DebugLabel") as Label3D

var state: State = State.FOLLOW
var interesting_object: Node3D

var _chase_route: Array[Node3D] = []
var _chase_idx := 0

var _stuck_time := 0.0
var _spawn_position := Vector3.ZERO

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
var _path_mesh: ImmediateMesh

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
	quality = max_quality
	_default_layer = collision_layer
	_default_mask = collision_mask
	detection_area.body_entered.connect(_on_detection_body_entered)
	_update_debug_label()
	if debug_draw_path:
		_setup_path_debug()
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


## Level 5: гравець ганяється за качкою. route: маршрут (Marker3D-и по порядку).
## Без маршруту качка просто тікає від гравця.
func start_chase(route: Array[Node3D] = []) -> void:
	_chase_route = route
	_chase_idx = 0
	_repath_timer = 0.0
	_path = PackedVector3Array()
	change_state(State.CHASE)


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
		return   # качка в руках: рухом займається _process
	if state == State.THROWN:
		_physics_thrown(delta)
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
	if _flee_time_left <= 0.0:
		change_state(State.FOLLOW)
		return Vector3.ZERO

	_flee_repick_timer -= delta
	if _path_finished() and _flee_repick_timer <= 0.0:
		# Дісталась обраної точки
		if _flat_distance_to(_danger_position) >= flee_safe_distance:
			change_state(State.FOLLOW)
			return Vector3.ZERO
		_flee_repick_timer = 0.4
		_pick_flee_goal()   # небезпека ще поряд: біжимо в іншу випадкову точку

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
		return _path_direction() * speed

	# Режим без маршруту: качка просто тікає від гравця
	if follow_target == null:
		return Vector3.ZERO
	_danger_position = follow_target.global_position
	_flee_repick_timer -= delta
	var player_close := _flat_distance_to(_danger_position) < chase_panic_distance
	if _flee_repick_timer <= 0.0 and (_path_finished() or player_close):
		_flee_repick_timer = 1.0
		_pick_flee_goal()
	return _path_direction() * speed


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


# Перераховуємо маршрут не щокадру, а раз на interval секунд
func _update_goal(pos: Vector3, delta: float, interval := 0.2) -> void:
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = interval
		_set_goal(pos)


func _set_goal(pos: Vector3) -> void:
	_path = NavigationServer3D.map_get_path(nav.get_navigation_map(), global_position, pos, true)
	_path_idx = 1   # _path[0] це точка старту (під качкою), її пропускаємо
	if debug_draw_path:
		_draw_path_debug()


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


func _update_debug_label() -> void:
	if debug_label != null:
		debug_label.text = "%s  Q:%d" % [State.keys()[state], roundi(quality)]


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
		KEY_C:   # Level 5: гравець ганяється за качкою
			start_chase(debug_chase_route)
		KEY_X:   # скинути в FOLLOW
			change_state(State.FOLLOW)
		KEY_K: damage_quality(25.0)    # як удар машини
		KEY_L: restore_quality(25.0)
		KEY_Z: reset_quality()
var _dbg_timer := 0.0

func _debug_print(delta: float) -> void:
	_dbg_timer -= delta
	if _dbg_timer > 0.0:
		return
	_dbg_timer = 1.0
	print("state=", State.keys()[state], " pos=", global_position,
		" wp=", _path_idx, "/", _path.size(), " speed=", snappedf(velocity.length(), 0.01))
		
func _setup_path_debug() -> void:
	_path_mesh = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _path_mesh
	mi.top_level = true   # малюємо у світових координатах, не їздимо разом із качкою
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.RED
	mat.no_depth_test = true
	mi.material_override = mat
	add_child(mi)


func _draw_path_debug() -> void:
	_path_mesh.clear_surfaces()
	if _path.size() < 2:
		return
	_path_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point in _path:
		_path_mesh.surface_add_vertex(point)
	_path_mesh.surface_end()

# ───────────────────── Carry / Drop / Throw ─────────────────────

func can_be_picked_up() -> bool:
	return state != State.CARRIED and state != State.THROWN


# Качка в руках гравця: AI і навігація вимкнені
func pick_up(hold_point: Node3D) -> void:
	if state == State.CHASE:
		chase_finished.emit(true)   # піймали!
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
			change_state(State.FOLLOW)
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
	_update_debug_label()
	if quality <= 0.0:
		quality_depleted.emit()   # «Delivery Failed» обробить система доставки (Фаза 5)


func restore_quality(amount: float) -> void:
	if amount <= 0.0 or quality >= max_quality:
		return
	var before := quality
	quality = minf(quality + amount, max_quality)
	quality_changed.emit(quality, quality - before)
	_update_debug_label()


func reset_quality() -> void:
	var before := quality
	quality = max_quality
	quality_changed.emit(quality, quality - before)
	_update_debug_label()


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
