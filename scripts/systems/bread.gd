class_name Bread
extends RigidBody3D

## Хліб: лежить у світі, його можна взяти (E), кинути (ЛКМ) і з'їсти. Кинутий хліб приваблює качку.

signal eaten(bread: Bread, duck: Node3D)

@export var eat_time := 0.8
var attracts_duck := false   ## лежачий хліб рівня качку не цікавить, лише кинутий

var _eaten := false
var _visual: Node3D


func _ready() -> void:
	collision_layer = 16   # шар 5 (Interactable): його бачить промінь гравця
	collision_mask = 1     # лежить на землі
	mass = 0.3
	linear_damp = 0.4
	angular_damp = 1.0
	var material := PhysicsMaterial.new()
	material.bounce = 0.2
	material.friction = 0.8
	physics_material_override = material
	add_to_group("duck_interests")

	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 0.18, 0.18)
	shape.shape = box
	add_child(shape)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_add_box("Loaf", Vector3(0.36, 0.16, 0.16), Vector3.ZERO, Color(0.78, 0.52, 0.22))
	_add_box("Crust", Vector3(0.34, 0.07, 0.15), Vector3(0.0, 0.1, 0.0), Color(0.88, 0.62, 0.3))


# ─────────────────────────── Інтерфейс для гравця ───────────────────────────

func can_interact() -> bool:
	return not _eaten


func interact(player: Node) -> void:
	if _eaten or not player.has_method("add_bread"):
		return
	if player.add_bread():
		set_focused(false)
		queue_free()


func set_focused(value: bool) -> void:
	Outline.apply(_visual, value and can_interact())


# ─────────────────────────── Інтерфейс для качки ───────────────────────────

func is_attractive_to(_duck: Node) -> bool:
	return attracts_duck and not _eaten and linear_velocity.length() < 2.5


func get_linger_time() -> float:
	return eat_time + 0.2


## Качка дійшла: їсть
func on_duck_arrived(duck: Node3D) -> void:
	if _eaten:
		return
	_eaten = true
	remove_from_group("duck_interests")
	collision_layer = 0
	freeze = true
	AudioManager.sfx3d("bread_eat", global_position)
	eaten.emit(self, duck)
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3(0.05, 0.05, 0.05), eat_time * 0.9)
	tween.tween_callback(queue_free)


func _add_box(box_name: String, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	mi.material_override = m
	_visual.add_child(mi)
	mi.position = pos
