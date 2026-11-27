class_name ChaseDirector
extends LevelSystem

## Погоня Level 5: тригер (раз), втеча качки маршрутом, ловля, межа карти.
## Дані беремо з City: маркери Chase_L5_* та тригери L5_BeakApproach / L5_Escape.

enum State { OFF, ARMED, CHASING, CAUGHT, ESCAPED }

signal chase_started
signal chase_caught
signal chase_escaped
signal music_event(event_name: String)   ## CHASE_START, DUCK_CAUGHT, CHASE_FAILED: для майбутньої аудіосистеми

@export var route_prefix := "Chase_L5_"
@export var exit_warning_distance := 30.0

var state := State.OFF

var _player: Player
var _duck: Duck
var _city: City
var _delivery: DeliveryManager
var _exit_point := Vector3.ZERO
var _warned := false


func _ready() -> void:
	add_to_group("chase_director")
	set_physics_process(false)


func configure_level(data: DeliveryLevelData) -> void:
	state = State.OFF
	_warned = false
	set_physics_process(false)
	if not data.chase_enabled:
		return
	_player = get_tree().get_first_node_in_group("player") as Player
	_duck = get_tree().get_first_node_in_group("duck") as Duck
	_city = get_tree().get_first_node_in_group("city") as City
	_delivery = get_tree().get_first_node_in_group("delivery_manager") as DeliveryManager
	if _player == null or _duck == null or _city == null or _delivery == null:
		push_error("ChaseDirector: потрібні Player, Duck, City і DeliveryManager")
		return
	var approach := _city.get_trigger("L5_BeakApproach")
	if approach != null and not approach.player_entered.is_connected(_on_player_approach):
		approach.player_entered.connect(_on_player_approach)
	var escape := _city.get_trigger("L5_Escape")
	if escape != null and not escape.duck_entered.is_connected(_on_escape_zone):
		escape.duck_entered.connect(_on_escape_zone)
	if not _duck.chase_finished.is_connected(_on_chase_finished):
		_duck.chase_finished.connect(_on_chase_finished)
	state = State.ARMED
	set_physics_process(true)
	if OS.is_debug_build():
		for problem in validate_route():
			push_warning("ChaseDirector: " + problem)


func clear_level() -> void:
	state = State.OFF
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if state != State.CHASING or _duck == null:
		return
	_request_crossing_on_route()
	# Попередження, коли качка наближається до краю карти (один раз)
	if _warned:
		return
	var flat := Vector2(_duck.global_position.x - _exit_point.x, _duck.global_position.z - _exit_point.z)
	if flat.length() < exit_warning_distance:
		_warned = true
		get_tree().call_group("level_manager", "show_hint", "THE DUCK IS HEADING FOR THE EDGE OF THE CITY!", 3.5)


## Качка наближається до світлофорного переходу — тиснемо кнопку, щоб машини зупинились
func _request_crossing_on_route() -> void:
	var duck_xz := Vector2(_duck.global_position.x, _duck.global_position.z)
	for node in get_tree().get_nodes_in_group("traffic_signals"):
		if node is PedestrianCrossing:
			var crossing := node as PedestrianCrossing
			var at := Vector2(crossing.road_center_x, crossing.crossing_z)
			if duck_xz.distance_to(at) < 12.0 and crossing.can_request():
				crossing.request_crossing()


## Запускає погоню (раз). Повертає false, якщо умови не виконано
func start_chase() -> bool:
	if state != State.ARMED or _delivery == null or _delivery.phase != DeliveryManager.Phase.ACTIVE:
		return false   #доставка ще не почалась або погоня вже була
	return _begin()


func _begin() -> bool:
	var route := _build_route()
	if route.is_empty():
		push_error("ChaseDirector: немає маркерів маршруту '%s*' (CityBuilder → Build Terrain And Roads)" % route_prefix)
		return false
	if _duck.state == Duck.State.DELIVERED:
		return false
	state = State.CHASING   # раніше за зміну стану качки, щоб не пропустити її сигнали
	_exit_point = route[route.size() - 1].global_position
	_warned = false
	if _duck.state == Duck.State.CARRIED:
		# Качка вирвалась з рук: прямий перехід CARRIED → CHASE заборонений, тож випускаємо її спершу
		_player.eject_duck(_player.global_transform.basis.z * 2.0 + Vector3.UP * 5.0)
	if not _duck.start_chase(route):
		state = State.ARMED
		return false
	chase_started.emit()
	music_event.emit("CHASE_START")
	AudioManager.on_chase_event("CHASE_START")
	get_tree().call_group("level_manager", "show_hint", "THE DUCK BOLTED! Catch it [E]!", 4.0)
	return true


## Маршрут беремо з CityLayout.CHASE_ROUTES (його можна правити без перебудови міста);
## якщо там нічого немає, лишається старий варіант: маркери City/SpawnPoints
func _build_route() -> Array[Node3D]:
	var points: Array = CityLayout.CHASE_ROUTES.get(route_prefix, [])
	if points.is_empty():
		return _city.get_route(route_prefix)
	var holder := get_node_or_null("RouteMarkers") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "RouteMarkers"
		add_child(holder)
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	var route: Array[Node3D] = []
	for i in points.size():
		var marker := Marker3D.new()
		marker.name = "%s%d" % [route_prefix, i + 1]
		holder.add_child(marker)
		marker.global_position = points[i]
		route.append(marker)
	return route


## Налагодження (лише debug): маршрут не повинен проходити крізь двори. Викликається при налаштуванні рівня.
func validate_route() -> Array[String]:
	var problems: Array[String] = []
	var points: Array = CityLayout.CHASE_ROUTES.get(route_prefix, [])
	if points.size() < 2 or _city == null:
		return problems
	var yards := YardRegistry.polygons(_city)
	var map: RID = _duck.get_world_3d().navigation_map
	for i in range(1, points.size()):
		var path := NavigationServer3D.map_get_path(map, points[i - 1], points[i], true)
		for point in path:
			var yard := YardRegistry.yard_at(yards, point)
			if yard != "":
				problems.append("відрізок %d→%d проходить крізь двір #%s біля (%.1f, %.1f)" % [i, i + 1, yard, point.x, point.z])
				break
	return problems


func _on_player_approach(_who: Player) -> void:
	start_chase()


func _on_chase_finished(caught: bool) -> void:
	if state != State.CHASING:
		return
	if caught:
		state = State.CAUGHT
		GameSession.add_stat("ducks_caught")
		chase_caught.emit()
		music_event.emit("DUCK_CAUGHT")   # музика зупиняється: тиша
		AudioManager.on_chase_event("DUCK_CAUGHT")
		get_tree().call_group("level_manager", "show_hint", "Gotcha! Now finish the delivery.", 4.0)
	else:
		_escape()   # качка дібігла до кінця маршруту


func _on_escape_zone(_who: Duck) -> void:
	if state == State.CHASING:
		_escape()


func _escape() -> void:
	state = State.ESCAPED
	chase_escaped.emit()
	music_event.emit("CHASE_FAILED")
	AudioManager.on_chase_event("CHASE_FAILED")
	_delivery.fail_delivery("The duck escaped!")
