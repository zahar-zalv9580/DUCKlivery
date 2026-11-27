class_name City
extends Node3D

## Межі карти (читає MapUI)
var map_rect := CityLayout.map_rect()
var address_registry := AddressRegistry.new()


var layout_problems: Array[String] = []


func _ready() -> void:
	add_to_group("city")
	address_registry.build(self)
	_check_layout()


## Чи збудоване місто в сцені з поточних даних city_layout.gd
func _check_layout() -> void:
	layout_problems.clear()
	if not has_meta("roads_hash") or int(get_meta("roads_hash")) != CityLayout.roads_hash():
		layout_problems.append("дороги в сцені не збігаються з city_layout.gd (CityBuilder → Build Terrain And Roads)")
	if not has_meta("buildings_hash") or int(get_meta("buildings_hash")) != CityLayout.buildings_hash():
		layout_problems.append("будинки в сцені не збігаються з даними (Build Fences → Build Buildings)")
	for problem in layout_problems:
		push_warning("City: " + problem)


## Ключова точка за іменем: City.get_spawn("Dest_L1")
func get_spawn(marker_name: String) -> Marker3D:
	var points := get_node_or_null("SpawnPoints")
	if points == null:
		return null
	return points.get_node_or_null(marker_name) as Marker3D


## Маршрут із маркерів за префіксом, у природному порядку (Chase_L5_1, Chase_L5_2, ... Chase_L5_10)
func get_route(prefix: String) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var spawn_points := get_node_or_null("SpawnPoints")
	if spawn_points == null:
		return result
	var names: Array[String] = []
	for child in spawn_points.get_children():
		if str(child.name).begins_with(prefix):
			names.append(str(child.name))
	names.sort_custom(func(a: String, b: String): return a.naturalnocasecmp_to(b) < 0)
	for marker_name in names:
		var marker := spawn_points.get_node_or_null(marker_name) as Node3D
		if marker != null:
			result.append(marker)
	return result


func get_trigger(trigger_name: String) -> TriggerZone:
	return get_node_or_null("Triggers/" + trigger_name) as TriggerZone
