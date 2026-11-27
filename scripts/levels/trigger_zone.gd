@tool
class_name TriggerZone
extends Area3D

## Універсальна зона-тригер (Area3D). Рівні підписуються на сигнали й вмикають зону через set_active().
signal player_entered(player: Player)
signal duck_entered(duck: Duck)

@export var watch_player := false
@export var watch_duck := false
@export var active := true
@export var one_shot := false

var _fired := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = (2 if watch_player else 0) | (4 if watch_duck else 0)   # 2 = Player, 4 = Duck
	body_entered.connect(_on_body_entered)
	add_to_group("trigger_zones")


func set_active(value: bool) -> void:
	active = value
	_fired = false


func _on_body_entered(body: Node3D) -> void:
	if not active or (one_shot and _fired):
		return
	if watch_player and body is Player:
		_fired = true
		player_entered.emit(body)
	elif watch_duck and body is Duck:
		_fired = true
		duck_entered.emit(body)
	else:
		return
