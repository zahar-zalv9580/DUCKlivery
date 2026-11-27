class_name LevelManager
extends Node

## Керує прогресом: який рівень активний, завантаження (адреса, точки появи, правила),
## життєвий цикл, спроби, результати, перехід далі. Саму доставку веде DeliveryManager.

enum State { LOADING, READY, DELIVERY_ACTIVE, COMPLETED, FAILED, RESULTS }

signal state_changed(new_state: State)
signal level_loading(level: DeliveryLevelData)
signal level_ready(level: DeliveryLevelData)
signal results_ready(payload: Dictionary)
signal hint_requested(text: String, seconds: float)
signal game_completed

## Підказка внизу екрана. Системи викликають її через get_tree().call_group("level_manager", "show_hint", ...)
func show_hint(text: String, seconds := 4.0) -> void:
	hint_requested.emit(text, seconds)
	
## Дозволені переходи. Усе інше ігнорується: це захист від дублів і запізнілих сигналів.
const ALLOWED := {
	State.LOADING: [State.READY],
	State.READY: [State.DELIVERY_ACTIVE, State.LOADING],
	State.DELIVERY_ACTIVE: [State.COMPLETED, State.FAILED, State.LOADING],
	State.COMPLETED: [State.RESULTS, State.LOADING],
	State.FAILED: [State.RESULTS, State.LOADING],
	State.RESULTS: [State.LOADING],
}

@export var levels: Array[DeliveryLevelData] = []
@export var start_level := 0

@export_group("Scene references")
@export var city: City
@export var player: Player
@export var duck: Duck
@export var delivery: DeliveryManager
@export var destination: DeliveryDestination
@export var world_environment: WorldEnvironment

@export_group("Timing")
@export var results_delay := 1.2    ## пауза між доставкою й екраном результатів
@export var fail_delay := 1.0

var state: State = State.LOADING
var level_index := 0
var attempts := 1
var registry: AddressRegistry
var current_address := ""
var factory_position := Vector3.ZERO
var last_outcome := ""           ## "", "completed", "failed", "error"

var _load_token := 0
var _nav_checked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # працює й на паузі (екран результатів)
	add_to_group("level_manager")
	if city == null:
		city = get_tree().get_first_node_in_group("city") as City
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if duck == null:
		duck = get_tree().get_first_node_in_group("duck") as Duck
	if delivery == null:
		delivery = get_tree().get_first_node_in_group("delivery_manager") as DeliveryManager
	if levels.is_empty() or city == null or player == null or duck == null or delivery == null or destination == null:
		push_error("LevelManager: перевір Levels, City, Player, Duck, Delivery, Destination")
		return
	registry = city.address_registry
	delivery.delivery_started.connect(_on_delivery_started)
	delivery.delivery_completed.connect(_on_delivery_completed)
	delivery.delivery_failed.connect(_on_delivery_failed)
	var requested_level := int(get_tree().get_meta("start_level", start_level))
	get_tree().set_meta("start_level", 0)
	load_level.call_deferred(clampi(requested_level, 0, levels.size() - 1))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart_delivery"):
		# Перезапуск лише з екрана результатів (крім помилки завантаження)
		var allowed := state == State.RESULTS
		if state == State.LOADING and last_outcome != "error":
			allowed = false
		if allowed:
			get_viewport().set_input_as_handled()
			restart_level()


# ───────────────────────────── Публічний інтерфейс ─────────────────────────────

func current_level() -> DeliveryLevelData:
	return levels[level_index]


func is_level_unlocked(index: int) -> bool:
	if index == 0:
		return true
	if index < 0 or index >= levels.size():
		return false
	return GameSession.is_completed(levels[index - 1].level_id)


func get_stars(level_id: String) -> int:
	return GameSession.stars(level_id)


## «COMPLETED — ★★★★★», «UNLOCKED» або «LOCKED»
func level_status(index: int) -> String:
	var level_id := levels[index].level_id
	if GameSession.is_completed(level_id):
		var stars := GameSession.stars(level_id)
		return "COMPLETED — " + "★".repeat(stars) + "☆".repeat(5 - stars)
	return "UNLOCKED" if is_level_unlocked(index) else "LOCKED"


func progress_text() -> String:
	var lines: Array[String] = []
	for i in levels.size():
		lines.append("Level %d: %s" % [i + 1, level_status(i)])
	return "\n".join(lines)


## Записує результат у прогрес сесії. Повертає true, якщо це новий рекорд зірок
func _record_result(result: Dictionary) -> bool:
	return GameSession.record(levels[level_index].level_id, result)

## Той самий рівень спочатку. Спроба рахується, якщо попередню провалили чи кинули
func restart_level() -> void:
	match state:
		State.DELIVERY_ACTIVE, State.FAILED:
			attempts += 1
		State.RESULTS:
			if last_outcome == "failed":
				attempts += 1
			elif last_outcome == "completed":
				attempts = 1
		State.COMPLETED:
			attempts = 1
	get_node("/root/SceneFlow").call("quick_transition", Callable(self, "load_level").bind(level_index, true, true))


func next_level() -> void:
	if last_outcome != "completed" or level_index + 1 >= levels.size():
		return
	if not is_level_unlocked(level_index + 1):
		return
	var target := level_index + 1
	get_node("/root/SceneFlow").call("level_transition", "LEVEL %d" % (target + 1), levels[target].level_name, Callable(self, "load_level").bind(target))


## LOADING → READY. Кожне завантаження налаштовує ті самі вузли Player/Duck/Destination заново
func load_level(index: int, keep_attempts := false, force := false) -> void:
	if index < 0 or index >= levels.size():
		push_error("LevelManager: немає рівня з індексом %d" % index)
		return
	if not force and not is_level_unlocked(index):
		push_warning("LevelManager: рівень %d ще заблоковано" % (index + 1))
		return
	_load_token += 1
	var token := _load_token
	_set_state(State.LOADING)
	get_tree().paused = false
	player.controls_enabled = false
	# Екран закриває SceneFlow (wipe + завантаження); тут лише даємо дереву кадр
	await get_tree().process_frame
	if token != _load_token:
		return
	level_index = index
	if not keep_attempts:
		attempts = 1
	last_outcome = ""
	var data := levels[index]
	level_loading.emit(data)
	get_tree().call_group("level_systems", "clear_level")
	
	# 1) Чекаємо, поки навігаційна карта отримає полігони й фізика стане готовою
	var map := player.get_world_3d().navigation_map
	var nav_ready := await _wait_for_navmesh(map)
	await get_tree().physics_frame
	if token != _load_token:
		return   # за цей час запросили інше завантаження
	if not nav_ready:
		_fail_to_load("Навмеш міста порожній. Відкрий city.tscn → CityBuilder → Bake Navigation (у «Виході» має з'явитися кількість полігонів) → Ctrl+S.")
		return
	# 2) Адреса з реєстру
	var entry := registry.get_entry(data.destination_id)
	if entry == null or not entry.problems.is_empty():
		var reason := "невідома адреса '%s'" % data.destination_id if entry == null else "; ".join(entry.problems)
		_fail_to_load("Адресу %s не можна завантажити: %s" % [data.destination_id, reason])
		return
	if not _nav_checked:
		_nav_checked = true
		var start_marker := city.get_spawn(data.player_spawn_id)
		if start_marker != null:
			registry.validate_navigation(map, start_marker.global_position)
		print(registry.report())

	# 3) Точки появи (перевіряємо, що не всередині будинку, і зсуваємо за потреби)
	var factory := city.get_spawn(data.factory_id)
	factory_position = factory.global_position if factory != null else Vector3.ZERO
	var player_xf := _spawn_transform(data.player_spawn_id, 0.4)
	var duck_xf := _spawn_transform(data.duck_spawn_id, 0.35)

	# 4) Правила рівня, середовище, пункт доставки
	_apply_rules(data)
	if data.environment != null and world_environment != null:
		world_environment.environment = data.environment
	var marker_pos := entry.marker.global_position
	destination.global_position = Vector3(marker_pos.x, CityLayout.CURB_HEIGHT, marker_pos.z)
	destination.set_address(entry.display)
	current_address = entry.display

	# 5) Скидаємо доставку на нові точки
	delivery.begin_level(data, attempts, player_xf, duck_xf)
	get_tree().call_group("level_systems", "configure_level", data)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_state(State.READY)
	level_ready.emit(data)
	if data.briefing != "":
		show_hint(data.briefing, 6.0)


# ─────────────────────────────── Життєвий цикл ───────────────────────────────

func _set_state(new_state: State) -> bool:
	if new_state == state:
		return false
	if not (new_state in ALLOWED[state]):
		return false
	state = new_state
	state_changed.emit(new_state)
	return true


func _on_delivery_started() -> void:
	_set_state(State.DELIVERY_ACTIVE)


func _on_delivery_completed(result: Dictionary) -> void:
	if state != State.DELIVERY_ACTIVE:
		return   # дубль або запізнілий сигнал: результат уже записано або доставки немає
	_set_state(State.COMPLETED)
	last_outcome = "completed"
	var new_best := _record_result(result)   # рівно один раз
	var token := _load_token
	await get_tree().create_timer(results_delay).timeout
	if state != State.COMPLETED or token != _load_token:
		return   # встигли перезапустити
	var data := levels[level_index]
	var has_next := level_index + 1 < levels.size()
	_show_results({
		"kind": "completed",
		"level_name": data.level_name,
		"level_number": level_index + 1,
		"result": result,
		"new_best": new_best,
		"has_next": has_next,
		"next_name": levels[level_index + 1].level_name if has_next else "",
		"final": not has_next,	
	})


func _on_delivery_failed(reason: String) -> void:
	if state != State.DELIVERY_ACTIVE:
		return
	_set_state(State.FAILED)
	last_outcome = "failed"
	var token := _load_token
	await get_tree().create_timer(fail_delay).timeout
	if state != State.FAILED or token != _load_token:
		return
	_show_results({
		"kind": "failed",
		"level_name": levels[level_index].level_name,
		"level_number": level_index + 1,
		"reason": reason,
		"attempts": attempts,
	})


func _show_results(payload: Dictionary) -> void:
	if not _set_state(State.RESULTS):
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	results_ready.emit(payload)


func _fail_to_load(message: String) -> void:
	push_error("LevelManager: " + message)
	last_outcome = "error"
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	results_ready.emit({"kind": "error", "message": message})





# ─────────────────────────────── Правила рівня ───────────────────────────────

func _apply_rules(data: DeliveryLevelData) -> void:
	# Спочатку вимикаємо все, що вмикав попередній рівень
	get_tree().call_group("route_blockers", "set_active", false)
	get_tree().call_group("trigger_zones", "set_active", false)
	for group_name in data.enabled_blockers:
		get_tree().call_group(group_name, "set_active", true)
	for trigger_name in data.active_triggers:
		var zone := city.get_trigger(trigger_name)
		if zone != null:
			zone.set_active(true)
		else:
			push_warning("LevelManager: немає тригера '%s' (LandmarksBuilder → Build Level5 Setup)" % trigger_name)


# ───────────────────────────── Безпечні точки появи ─────────────────────────────

func _spawn_transform(marker_id: String, radius: float) -> Transform3D:
	var marker := city.get_spawn(marker_id)
	if marker == null:
		push_error("LevelManager: немає точки появи '%s' у City/SpawnPoints" % marker_id)
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0))
	var yaw := marker.global_transform.basis.get_euler().y
	var origin := marker.global_position
	var found: Variant = _find_free_spot(origin, radius)
	if found == null:
		push_warning("LevelManager: біля '%s' не знайшов вільного місця, використовую точку як є" % marker_id)
	else:
		if Vector2(found.x - origin.x, found.z - origin.z).length() > 0.1:
			push_warning("LevelManager: точку '%s' зсунуто до найближчого вільного місця" % marker_id)
		origin = found
	return Transform3D(Basis(Vector3.UP, yaw), origin)


## Шукає вільне місце: спочатку сама точка, потім кільця навколо. Повертає Vector3 або null
func _find_free_spot(origin: Vector3, radius: float) -> Variant:
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for ring in [0.8, 1.6, 2.6, 3.6]:
		for i in 8:
			var angle := TAU * float(i) / 8.0
			offsets.append(Vector2(cos(angle), sin(angle)) * ring)

	var fails := {"земля": 0, "перетин": 0, "навмеш": 0}
	var without_navmesh: Variant = null   # перше місце, що пройшло землю й перетин, але не навмеш
	for offset in offsets:
		var p := Vector3(origin.x + offset.x, origin.y, origin.z + offset.y)
		var ground := _ground_height(p)
		if is_nan(ground):
			fails["земля"] += 1
			continue
		if _overlaps_solid(Vector3(p.x, ground + 0.6, p.z), radius):
			fails["перетин"] += 1
			continue
		if not _on_navmesh(Vector3(p.x, ground, p.z)):
			fails["навмеш"] += 1
			if without_navmesh == null:
				without_navmesh = Vector3(p.x, ground + 0.05, p.z)
			continue
		return Vector3(p.x, ground + 0.05, p.z)

	print("[Spawn] жодне з %d місць не пройшло всі перевірки. Відмови: %s" % [offsets.size(), str(fails)])
	print("[Spawn] діагностика центру: ", _diagnose(origin))
	return without_navmesh   # якщо проблема лише в навмеші, все одно ставимо на землю


## Що саме бачать перевірки в точці p (для діагностики)
func _diagnose(p: Vector3) -> String:
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 30.0, p.z), Vector3(p.x, -5.0, p.z), 1)
	var hit := space.intersect_ray(query)
	var ray_text := "промінь згори вниз нічого не зачепив"
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"]
		var collider: Object = hit["collider"]
		var path_text := str((collider as Node).get_path()) if collider is Node else "?"
		ray_text = "промінь влучив у %s на висоті %.2f м" % [path_text, hit_pos.y]
	var map := player.get_world_3d().navigation_map
	var closest := NavigationServer3D.map_get_closest_point(map, p)
	var gap := Vector2(closest.x - p.x, closest.z - p.z).length()
	return "%s; навмеш: найближча точка за %.2f м по горизонталі, регіонів на карті: %d" % [
		ray_text, gap, NavigationServer3D.map_get_regions(map).size()]

## Висота землі під точкою. NAN, якщо там дах, паркан, стіна чи нічого немає
func _ground_height(p: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 30.0, p.z), Vector3(p.x, -5.0, p.z), 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return NAN
	var hit_pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	if hit_pos.y > 1.0 or normal.y < 0.7:
		return NAN
	return hit_pos.y


func _overlaps_solid(center: Vector3, radius: float) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = radius
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, center)
	params.collision_mask = 1
	return not player.get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func _on_navmesh(p: Vector3) -> bool:
	var map := player.get_world_3d().navigation_map
	var closest := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(closest.x - p.x, closest.z - p.z).length() < 1.5

## Порожній навмеш: сервер навігації для будь-якої точки повертає (0, 0, 0)
func _navmesh_is_empty(map: RID) -> bool:
	return NavigationServer3D.map_get_closest_point(map, Vector3(900.0, 0.0, 900.0)).is_zero_approx()

## Чекає, поки навігаційна карта отримає полігони. На старті вони з'являються на кілька кадрів пізніше
func _wait_for_navmesh(map: RID) -> bool:
	for i in 300:   # до ~5 секунд
		if NavigationServer3D.map_get_iteration_id(map) > 0 and not _navmesh_is_empty(map):
			return true
		await get_tree().physics_frame
	return false

## З екрана результатів останнього рівня: відкрити фінальний екран
func finish_game() -> void:
	if state != State.RESULTS or last_outcome != "completed" or level_index + 1 < levels.size():
		return
	game_completed.emit()


## З фінального екрана: назад до Duck Factory (перший рівень). Прогрес лишається
func return_to_start() -> void:
	get_node("/root/SceneFlow").call("go_to_menu", "res://scenes/ui/main_menu.tscn")
