extends Control

@export var player: Player
@export var destination: DeliveryDestination
@export var world_rect := Rect2(-280.0, -280.0, 560.0, 560.0)
@export var radius := 92.0

const PAPER := Color("#F4EBD8")
const INK := Color("#292D2B")
const SAGE := Color("#719B78")
const DUCK := Color("#F2C84B")

func _ready() -> void:
	custom_minimum_size = Vector2(210.0, 210.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if player == null:
		return
	var center := size * 0.5
	draw_circle(center, radius, PAPER)
	draw_arc(center, radius, 0.0, TAU, 64, INK, 4.0, true)
	var rotation := -player.global_rotation.y
	var player_pos := Vector2(player.global_position.x, player.global_position.z)
	_draw_roads(center, rotation, player_pos)
	_draw_target(center, rotation, player_pos)
	var facing := Vector2.UP.rotated(rotation)
	var triangle := PackedVector2Array([center + facing * 13.0, center + facing.rotated(2.45) * 10.0, center + facing.rotated(-2.45) * 10.0])
	draw_colored_polygon(triangle, DUCK)
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 7.0, center.y - radius - 7.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_string(ThemeDB.fallback_font, Vector2(0.0, size.y - 2.0), "M  ·  MAP", HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, INK)

func _draw_roads(center: Vector2, rotation: float, player_pos: Vector2) -> void:
	for road in CityLayout.ROADS:
		if road.has("points"):
			var samples: PackedVector2Array = PackedVector2Array()
			for point in road["points"]:
				var world_point := Vector2(point.x, point.y)
				samples.append(center + (world_point - player_pos).rotated(rotation) * 2.0)
			if samples.size() > 1:
				draw_polyline(samples, Color(SAGE, 0.85), 5.0, true)
		else:
			var horizontal := str(road["axis"]) == "x"
			var position := float(road["pos"])
			var from_value := float(road["from"])
			var to_value := float(road["to"])
			var a := Vector2(from_value, position) if horizontal else Vector2(position, from_value)
			var b := Vector2(to_value, position) if horizontal else Vector2(position, to_value)
			draw_line(center + (a - player_pos).rotated(rotation) * 2.0, center + (b - player_pos).rotated(rotation) * 2.0, Color(SAGE, 0.85), 5.0, true)

func _draw_target(center: Vector2, rotation: float, player_pos: Vector2) -> void:
	if not is_instance_valid(destination) or not destination.active:
		return
	var target_world := Vector2(destination.global_position.x, destination.global_position.z)
	var delta := (target_world - player_pos).rotated(rotation) * 2.0
	var point := center + delta
	if delta.length() > radius - 12.0:
		point = center + delta.normalized() * (radius - 12.0)
		draw_arc(point, 9.0, 0.0, TAU, 24, DUCK, 3.0, true)
	else:
		draw_circle(point, 7.0, DUCK)
		draw_arc(point, 7.0, 0.0, TAU, 24, INK, 2.0, true)
