class_name Vehicle
extends CharacterBody3D

## Транспорт. Контрольований рух по маршруту (без фізики аварій). Гальмує перед машиною попереду
## й перед світлофором. Мультяшно збиває качку й гравця. Вузли створюються кодом (див. _build_*).

const TYPES := {
	"car": {"size": Vector3(1.8, 1.5, 4.3), "speed": 9.0},
	"van": {"size": Vector3(2.0, 2.2, 4.8), "speed": 8.0},
	"truck": {"size": Vector3(2.4, 3.0, 7.2), "speed": 6.5},
}
const ACCELERATION := 3.5
const BRAKING := 7.0
const ROAD_Y := 0.05

static var _material_cache := {}

var _pending_hits: Array[Node3D] = []
var type_name := "car"
var color := Color(0.8, 0.2, 0.2)
var speed_scale := 1.0
var speed := 0.0
var polite := false      ## гальмує перед гравцем і качкою, не збиває; качка її не боїться
var headlights := false
var _route := PackedVector3Array()
var _segment := 0
var _size := Vector3(1.8, 1.5, 4.3)
var _half_length := 2.15
var _half_width := 0.9
var _max_speed := 9.0
var _stun := 0.0
var _hit_times := {}
var _lights_cache: Array = []
var _lights_timer := 0.0
var _tail_materials: Array[StandardMaterial3D] = []
var _horn: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D
var _audio_check := 0.0
var _braking_sound_ready := true


func _ready() -> void:
	var spec: Dictionary = TYPES.get(type_name, TYPES["car"])
	_size = spec["size"]
	_half_length = _size.z * 0.5
	_half_width = _size.x * 0.5
	_max_speed = float(spec["speed"]) * speed_scale
	collision_layer = 8   # шар 4 (Vehicles)
	collision_mask = 0    # рух контрольований, фізичних зіткнень немає
	if not polite:
		add_to_group("danger")
	add_to_group("vehicles")

	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = _size
	shape.shape = box
	shape.position = Vector3(0.0, _size.y * 0.5, 0.0)
	add_child(shape)

	_build_visual()
	if headlights:
		_build_headlights()
	if not polite:
		_build_hit_area()
	_horn = AudioStreamPlayer3D.new()
	_horn.name = "Horn"
	_horn.max_distance = 40.0
	add_child(_horn)


## Ставить машину на маршрут на відстані along (метри від початку) і «розганяє»
func setup(points: PackedVector3Array, along: float) -> void:
	_route = points
	_segment = 0
	var remaining := along
	while _segment < _route.size() - 2:
		var length := _route[_segment].distance_to(_route[_segment + 1])
		if remaining <= length:
			break
		remaining -= length
		_segment += 1
	var a := _route[_segment]
	var b := _route[_segment + 1]
	var dir := b - a
	dir.y = 0.0
	dir = dir.normalized()
	global_position = Vector3(a.x, ROAD_Y, a.z) + dir * remaining
	rotation.y = atan2(dir.x, dir.z)
	speed = _max_speed * 0.8


func _physics_process(delta: float) -> void:
	_process_hits()
	if _route.size() < 2:
		return
	_stun = maxf(_stun - delta, 0.0)

	var target := minf(_max_speed, minf(_limit_for_obstacle(), minf(_limit_for_lights(delta), _limit_for_pedestrians())))
	if _stun > 0.0:
		target = 0.0
	var braking := target < speed - 0.1
	speed = move_toward(speed, target, (BRAKING if braking else ACCELERATION) * delta)
	_update_audio(delta, braking)
	_update_tail_lights(braking or speed < 0.5)

	# Рух уздовж маршруту
	var remaining := speed * delta
	while remaining > 0.0 and _segment < _route.size() - 1:
		var next_point := _route[_segment + 1]
		var to_next := next_point - global_position
		to_next.y = 0.0
		var dist := to_next.length()
		if dist <= remaining:
			global_position = Vector3(next_point.x, ROAD_Y, next_point.z)
			remaining -= dist
			_segment += 1
		else:
			global_position += to_next.normalized() * remaining
			remaining = 0.0
	if _segment >= _route.size() - 1:
		queue_free()   # доїхала до кінця маршруту (за межею видимості)
		return

	var heading := _heading()
	rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), 1.0 - exp(-8.0 * delta))
	velocity = heading * speed


func _heading() -> Vector3:
	if _route.size() < 2:
		return Vector3(0.0, 0.0, 1.0)
	var i := mini(_segment, _route.size() - 2)
	var d := _route[i + 1] - _route[i]
	d.y = 0.0
	return d.normalized()


## Оцінка загрози для точки (качка). 0 = безпечно, 1 = зараз зіб'є.
## Враховує лише об'єкти на траєкторії машини, а час до зіткнення вирішує, наскільки це терміново.
func threat_level_for(point: Vector3) -> float:
	if polite or not is_inside_tree():
		return 0.0
	var to_point := point - global_position
	to_point.y = 0.0
	if to_point.length() < 2.5:
		return 1.0 if speed > 1.0 else 0.0
	var heading := _heading()
	var along := to_point.dot(heading)
	var lateral := absf(to_point.x * heading.z - to_point.z * heading.x)
	if speed < 1.0 or along < -1.0 or lateral > _half_width + 1.4:
		return 0.0   # стоїть, проїхала повз або об'єкт збоку від смуги
	var time_to_reach := maxf(along - _half_length, 0.0) / speed
	return clampf(1.0 - time_to_reach / 3.0, 0.0, 1.0)


# ───────────────────────────────── Гальмування ─────────────────────────────────

## Не наїжджаємо на машину попереду (промінь вперед по шару Vehicles)
func _limit_for_obstacle() -> float:
	var heading := _heading()
	var from := global_position + Vector3.UP * 0.7 + heading * (_half_length - 0.2)
	var query := PhysicsRayQueryParameters3D.create(from, from + heading * (4.0 + speed), 8)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return INF
	var d := from.distance_to(hit["position"])
	return sqrt(2.0 * BRAKING * maxf(d - 1.8, 0.0))


## Зупиняємось перед стоп-лінією, якщо світлофор не зелений
func _limit_for_lights(delta: float) -> float:
	_lights_timer -= delta
	if _lights_timer <= 0.0:
		_lights_timer = 0.5
		_lights_cache = get_tree().get_nodes_in_group("traffic_signals")
	var heading := _heading()
	var limit := INF
	for traffic_light in _lights_cache:
		if not is_instance_valid(traffic_light):
			continue
		var d: float = traffic_light.stop_distance_for(global_position, heading, speed, BRAKING)
		if d == INF:
			continue
		var front := d - _half_length   # відстань від бампера до стоп-лінії
		limit = minf(limit, sqrt(2.0 * BRAKING * maxf(front - 0.3, 0.0)))
	return limit


# ──────────────────────────────────── Удар ────────────────────────────────────

func _build_hit_area() -> void:
	var area := Area3D.new()
	area.name = "HitArea"
	area.collision_layer = 0
	area.collision_mask = 6   # Player (2) + Duck (4)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_size.x + 0.5, _size.y, _size.z + 0.4)
	shape.shape = box
	shape.position = Vector3(0.0, _size.y * 0.5, 0.0)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_hit_body)


## Сигнал фізики: тут не можна міняти дерево сцени й фізичні об'єкти, тож лише запам'ятовуємо
func _on_hit_body(body: Node3D) -> void:
	if not _pending_hits.has(body):
		_pending_hits.append(body)


## Реальна обробка ударів: на початку фізичного кадру, де це безпечно
func _process_hits() -> void:
	if _pending_hits.is_empty():
		return
	var bodies := _pending_hits.duplicate()
	_pending_hits.clear()
	for body in bodies:
		if not is_instance_valid(body) or speed < 1.0:
			continue   # стоїть: не збиває
		var key: int = body.get_instance_id()
		var now := Time.get_ticks_msec()
		if now - int(_hit_times.get(key, -100000)) < 1200:
			continue
		var heading := _heading()
		if body is Duck:
			(body as Duck).hit_by_vehicle(heading)
		elif body is Player:
			(body as Player).hit_by_vehicle(heading)
		else:
			continue
		_hit_times[key] = now
		_stun = 0.9   # скрип гальм і невелика пауза
		_sfx_horn()


func _sfx_horn() -> void:
	# удар: мультяшний «бумц» і гудок
	AudioManager.sfx3d("car_impact", global_position)
	AudioManager.sfx3d("car_horn", global_position)


## Двигун: петля з висотою й гучністю за швидкістю; вимикається, коли авто далеко від камери
func _update_audio(delta: float, braking: bool) -> void:
	if _engine == null:
		_engine = AudioManager.loop3d("car_engine_loop", self)
		if _engine == null:
			return
	_audio_check -= delta
	if _audio_check <= 0.0:
		_audio_check = 0.3
		var camera := get_viewport().get_camera_3d()
		var near := camera != null and camera.global_position.distance_to(global_position) < 55.0
		if near and not _engine.playing:
			_engine.play(randf() * 2.0)
		elif not near and _engine.playing:
			_engine.stop()
	var ratio := clampf(speed / maxf(_max_speed, 0.1), 0.0, 1.0)
	_engine.pitch_scale = 0.7 + ratio * 0.9
	_engine.volume_db = float(AudioLibrary.def("car_engine_loop").get("vol", -9.0)) + lerpf(-12.0, 0.0, ratio)
	# різке гальмування з великої швидкості: скрип
	if braking and speed > 4.5 and _braking_sound_ready:
		_braking_sound_ready = false
		AudioManager.sfx3d("car_brake", global_position)
	elif not braking:
		_braking_sound_ready = true


# ─────────────────────────────────── Візуал ───────────────────────────────────

func _build_visual() -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var dark := Color(0.08, 0.08, 0.1)
	var glass := Color(0.2, 0.3, 0.4)
	var wheel_x := _half_width - 0.1
	match type_name:
		"van":
			_box(visual, "Body", Vector3(2.0, 1.7, 4.8), Vector3(0, 1.1, 0), color)
			_box(visual, "Stripe", Vector3(2.04, 0.3, 4.84), Vector3(0, 0.75, 0), color.lightened(0.5))
			_box(visual, "Windshield", Vector3(1.8, 0.7, 0.06), Vector3(0, 1.6, 2.41), glass)
			for z in [-1.6, 1.6]:
				_wheel(visual, Vector3(-wheel_x, 0.4, z), 0.4)
				_wheel(visual, Vector3(wheel_x, 0.4, z), 0.4)
		"truck":
			_box(visual, "Chassis", Vector3(2.2, 0.35, 7.2), Vector3(0, 0.6, 0), dark)
			_box(visual, "Cab", Vector3(2.3, 1.9, 1.9), Vector3(0, 1.55, 2.6), color)
			_box(visual, "Windshield", Vector3(2.1, 0.8, 0.06), Vector3(0, 1.95, 3.56), glass)
			_box(visual, "Cargo", Vector3(2.4, 2.6, 4.9), Vector3(0, 2.1, -1.0), Color(0.92, 0.92, 0.9))
			for z in [-2.6, -1.3, 2.6]:
				_wheel(visual, Vector3(-wheel_x - 0.1, 0.5, z), 0.5)
				_wheel(visual, Vector3(wheel_x + 0.1, 0.5, z), 0.5)
		_:
			_box(visual, "Body", Vector3(1.8, 0.9, 4.3), Vector3(0, 0.6, 0), color)
			_box(visual, "Cabin", Vector3(1.6, 0.6, 2.2), Vector3(0, 1.35, -0.2), color.lightened(0.15))
			_box(visual, "Glass", Vector3(1.64, 0.42, 2.0), Vector3(0, 1.38, -0.2), glass)
			for z in [-1.4, 1.4]:
				_wheel(visual, Vector3(-wheel_x, 0.35, z), 0.35)
				_wheel(visual, Vector3(wheel_x, 0.35, z), 0.35)

	# Фари: передні білі, задні червоні (світяться сильніше під час гальмування)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (_half_width - 0.35)
		_light(visual, Vector3(x, 0.75, _half_length), Color(1.0, 0.95, 0.7), false)
		_light(visual, Vector3(x, 0.75, -_half_length), Color(1.0, 0.1, 0.05), true)


func _cached_material(c: Color) -> StandardMaterial3D:
	if not _material_cache.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		_material_cache[c] = m
	return _material_cache[c]


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _cached_material(c)
	parent.add_child(mi)
	mi.position = pos


func _wheel(parent: Node3D, pos: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Wheel"
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.3
	cyl.radial_segments = 10
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = _cached_material(Color(0.07, 0.07, 0.09))
	parent.add_child(mi)
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)


func _light(parent: Node3D, pos: Vector3, c: Color, is_tail: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "TailLight" if is_tail else "Headlight"
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 0.2, 0.08)
	mi.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.6 if is_tail else (4.0 if headlights else 1.5)
	mi.material_override = m
	parent.add_child(mi)
	mi.position = pos
	if is_tail:
		_tail_materials.append(m)


func _update_tail_lights(braking: bool) -> void:
	for m in _tail_materials:
		m.emission_energy_multiplier = 3.0 if braking else 0.6
		
## Ввічливий режим: гальмуємо перед гравцем і качкою в смузі попереду
func _limit_for_pedestrians() -> float:
	if not polite:
		return INF
	var heading := _heading()
	var look := 5.0 + speed * 1.2
	var params := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(_size.x + 1.2, 1.6, look)
	params.shape = shape
	var center := global_position + heading * (_half_length + look * 0.5) + Vector3.UP * 0.9
	params.transform = Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), center)
	params.collision_mask = 6   # Player (2) + Duck (4)
	var limit := INF
	for hit in get_world_3d().direct_space_state.intersect_shape(params, 4):
		var body := hit["collider"] as Node3D
		if body == null:
			continue
		var along := (body.global_position - global_position).dot(heading) - _half_length
		limit = minf(limit, sqrt(2.0 * BRAKING * maxf(along - 1.8, 0.0)))
	return limit


func _build_headlights() -> void:
	for sx in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.name = "Headlight"
		light.position = Vector3(sx * (_half_width - 0.35), 0.8, _half_length)
		light.rotation_degrees = Vector3(-6.0, 180.0, 0.0)   # світить уперед (+Z) і трохи вниз
		light.spot_range = 22.0
		light.spot_angle = 32.0
		light.light_energy = 3.0
		light.light_color = Color(1.0, 0.95, 0.75)
		light.shadow_enabled = false
		add_child(light)
