class_name PuddleSystem
extends LevelSystem

## Калюжі рівня: розставляє за level.puddle_group, проявляє їх разом із дощем, ловить бризки від гравця й качки.

var _container: Node3D
var _player: Player
var _duck: Duck
var _weather: WeatherController
var _puddles: Array[Puddle] = []
var _player_inside := {}

func _ready() -> void:
	add_to_group("puddle_system")
	_container = Node3D.new()
	_container.name = "Puddles"
	add_child(_container)
	_player = get_tree().get_first_node_in_group("player") as Player
	_duck = get_tree().get_first_node_in_group("duck") as Duck
	set_physics_process(false)


func configure_level(data: DeliveryLevelData) -> void:
	_weather = get_tree().get_first_node_in_group("weather") as WeatherController
	if data.puddle_group == "":
		return
	for spot in CityLayout.PUDDLE_SPOTS.get(data.puddle_group, []):
		_spawn(spot)
	set_physics_process(not _puddles.is_empty())


func clear_level() -> void:
	set_physics_process(false)
	_puddles.clear()
	_player_inside.clear()
	if _container == null:
		return
	for puddle in _container.get_children():
		_container.remove_child(puddle)
		puddle.queue_free()


func _physics_process(_delta: float) -> void:
	var wet := _weather.wetness if _weather != null else 1.0
	for puddle in _puddles:
		if not is_instance_valid(puddle):
			continue
		puddle.set_wetness(wet)
		_check_player_step(puddle)
		_try_splash(puddle, _player)
		_try_splash(puddle, _duck)


## Гравець щойно наступив на калюжу з качкою в руках: качка вистрибує й потім знову відволікається
func _check_player_step(puddle: Puddle) -> void:
	if _player == null:
		return
	var inside := puddle.active and puddle.contains_flat(_player.global_position) \
		and _player.global_position.y < puddle.global_position.y + 1.2
	var was_inside: bool = _player_inside.get(puddle, false)
	_player_inside[puddle] = inside
	if not inside or was_inside:
		return   # реагуємо лише на момент вступу
	if _duck == null or not is_instance_valid(_player.held_duck):
		return
	if puddle.hop_used or not puddle.is_attractive_to(_duck):
		return
	puddle.hop_used = true
	puddle.splash(_player.global_position, 0.8)
	var to_puddle := puddle.global_position - _duck.global_position
	to_puddle.y = 0.0
	_player.eject_duck(to_puddle.normalized() * 2.0 + Vector3.UP * 4.5)
	_duck.hop_out_for(puddle)
	get_tree().call_group("level_manager", "show_hint", "The duck jumped out to splash in the puddle!", 3.5)


## Бризки, коли хтось біжить калюжею (швидкість визначає силу)
func _try_splash(puddle: Puddle, body: CharacterBody3D) -> void:
	if body == null or not puddle.active or not body.is_on_floor():
		return
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	if speed < 1.2 or not puddle.contains_flat(body.global_position):
		return
	puddle.splash(body.global_position, clampf(speed / 6.0, 0.35, 1.0))


func _spawn(spot: Dictionary) -> void:
	var xz: Vector2 = spot["pos"]
	var puddle := Puddle.new()
	puddle.radius = float(spot.get("radius", 1.2))
	puddle.duck_splashed.connect(_on_duck_splashed)
	_container.add_child(puddle)
	puddle.global_position = Vector3(xz.x, _ground_y(xz) + 0.012, xz.y)
	_puddles.append(puddle)


func _on_duck_splashed(_puddle: Puddle) -> void:
	GameSession.add_stat("puddles_splashed")


## Висота землі під точкою (тротуар чи дорога)
func _ground_y(xz: Vector2) -> float:
	if _player == null:
		return 0.05
	var query := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 5.0, xz.y), Vector3(xz.x, -1.0, xz.y), 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 0.05
	return (hit["position"] as Vector3).y
