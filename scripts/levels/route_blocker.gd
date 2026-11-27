@tool
class_name RouteBlocker
extends Node3D

## Перекриття шляху на час рівня. Вимкнене = невидиме й без колізії.
## Вмикає рівень: get_tree().call_group("blockers_level_5", "set_active", true)
@export var level := 0
@export var active := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return   # у редакторі бар'єр завжди видно
	add_to_group("route_blockers")
	add_to_group("blockers_level_%d" % level)
	_apply()


func set_active(value: bool) -> void:
	active = value
	_apply()


func _apply() -> void:
	visible = active
	for body in find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).collision_layer = 1 if active else 0
