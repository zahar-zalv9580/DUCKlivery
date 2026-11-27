class_name TrafficManager
extends LevelSystem

## Транспорт рівня: створює пішохідні переходи, наповнює маршрути машинами й підтримує рух.
## Вмикається, коли в даних рівня traffic_density > 0.

const CAR_COLORS := [
	Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.9, 0.9, 0.9),
	Color(0.15, 0.15, 0.18), Color(0.2, 0.6, 0.35), Color(0.9, 0.7, 0.2),
]

@export var max_vehicles := 16
@export var base_spawn_interval := 5.0
@export var min_spawn_gap := 14.0

var density := 0.0

var _vehicles: Node3D
var _crossings: Array[PedestrianCrossing] = []
var _timers := {}
var _rng := RandomNumberGenerator.new()
var _polite := false
var _headlights := false

func _ready() -> void:
	_rng.randomize()
	_vehicles = Node3D.new()
	_vehicles.name = "Vehicles"
	add_child(_vehicles)
	# Перехід із світлофором стоїть завжди (на рівнях без транспорту просто «працює вхолосту»)
	for data in CityLayout.CROSSINGS:
		var crossing := PedestrianCrossing.new()
		crossing.name = str(data["name"])
		crossing.road_center_x = data["road_x"]
		crossing.crossing_z = data["z"]
		crossing.road_half = data["road_half"]
		add_child(crossing)
		_crossings.append(crossing)
	set_physics_process(false)


func configure_level(data: DeliveryLevelData) -> void:
	density = data.traffic_density
	_polite = data.traffic_polite
	_headlights = data.vehicle_headlights
	for crossing in _crossings:
		crossing.reset()
	if density <= 0.0:
		set_physics_process(false)
		return
	_populate()
	set_physics_process(true)


func clear_level() -> void:
	set_physics_process(false)
	density = 0.0
	_clear_vehicles()
	for crossing in _crossings:
		crossing.reset()


func _physics_process(delta: float) -> void:
	for route in CityLayout.TRAFFIC_ROUTES:
		var key: String = route["name"]
		_timers[key] = float(_timers.get(key, 0.0)) - delta
		if float(_timers[key]) <= 0.0:
			_timers[key] = _rng.randf_range(0.7, 1.4) * base_spawn_interval / maxf(density, 0.2)
			_spawn(route, 0.0)





# ───────────────────────────────── Створення ─────────────────────────────────

## Початкові машини, щоб рух був одразу, а не через хвилину
func _populate() -> void:
	for route in CityLayout.TRAFFIC_ROUTES:
		var length := _route_length(route)
		var count := roundi(3.0 * density)
		for i in count:
			var along := (float(i) + _rng.randf_range(0.1, 0.9)) * length / maxf(float(count), 1.0)
			_spawn(route, along)


func _spawn(route: Dictionary, along: float) -> bool:
	if _vehicles.get_child_count() >= max_vehicles:
		return false
	var points := _route_points(route)
	var spot := _point_on_route(points, along)
	for other in _vehicles.get_children():
		if (other as Node3D).global_position.distance_to(spot) < min_spawn_gap:
			return false   # місце зайняте
	var vehicle := Vehicle.new()
	vehicle.type_name = _pick_type()
	vehicle.color = CAR_COLORS[_rng.randi() % CAR_COLORS.size()]
	vehicle.speed_scale = float(route.get("speed_scale", 1.0))
	vehicle.polite = _polite
	vehicle.headlights = _headlights
	_vehicles.add_child(vehicle)
	vehicle.setup(points, along)
	return true


func _clear_vehicles() -> void:
	if _vehicles == null:
		return
	for vehicle in _vehicles.get_children():
		_vehicles.remove_child(vehicle)
		vehicle.queue_free()


func _pick_type() -> String:
	var roll := _rng.randf()
	if roll < 0.6:
		return "car"
	if roll < 0.85:
		return "van"
	return "truck"


func _route_points(route: Dictionary) -> PackedVector3Array:
	var result := PackedVector3Array()
	for p in route["points"]:
		result.append(Vector3(p.x, Vehicle.ROAD_Y, p.y))
	return result


func _route_length(route: Dictionary) -> float:
	var points := _route_points(route)
	var length := 0.0
	for i in range(points.size() - 1):
		length += points[i].distance_to(points[i + 1])
	return length


func _point_on_route(points: PackedVector3Array, along: float) -> Vector3:
	var remaining := along
	for i in range(points.size() - 1):
		var length := points[i].distance_to(points[i + 1])
		if remaining <= length:
			return points[i].lerp(points[i + 1], remaining / maxf(length, 0.001))
		remaining -= length
	return points[points.size() - 1]
