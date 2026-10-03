class_name Interactable
extends StaticBody3D

signal interacted(player: Node)

@export var prompt_text := "Interact"
## Порожньо = біла за замовчуванням. Для кутастих об'єктів став outline_white_blocky.
@export var outline_material: Material

func interact(player: Node) -> void:
	interacted.emit(player)
	_on_interact(player)

func set_focused(value: bool) -> void:
	Outline.apply(self, value, outline_material if outline_material else Outline.DEFAULT_MATERIAL)

func _on_interact(_player: Node) -> void:
	pass
