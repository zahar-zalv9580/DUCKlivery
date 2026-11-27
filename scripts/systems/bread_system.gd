class_name BreadSystem
extends LevelSystem

## Хліб рівня: розкладає буханки за level.bread_group, створює кинутий хліб, веде лічильник.

signal bread_consumed(total: int)

var consumed := 0

var _container: Node3D


func _ready() -> void:
	add_to_group("bread_system")
	_container = Node3D.new()
	_container.name = "Bread"
	add_child(_container)


func configure_level(data: DeliveryLevelData) -> void:
	consumed = 0
	if data.bread_group == "":
		return
	for spot in CityLayout.BREAD_SPOTS.get(data.bread_group, []):
		spawn_bread(spot)



func clear_level() -> void:
	consumed = 0
	if _container == null:
		return
	for bread in _container.get_children():
		_container.remove_child(bread)
		bread.queue_free()


func spawn_bread(pos: Vector3, launch_velocity := Vector3.ZERO, attracts_duck := false) -> Bread:
	var bread := Bread.new()
	bread.attracts_duck = attracts_duck
	bread.eaten.connect(_on_eaten)
	_container.add_child(bread)
	bread.global_position = pos
	bread.rotation.y = randf() * TAU
	bread.linear_velocity = launch_velocity
	return bread


func _on_eaten(_bread: Bread, _duck: Node3D) -> void:
	consumed += 1
	GameSession.add_stat("bread_consumed")
	bread_consumed.emit(consumed)
