class_name DuckCrosshair
extends Control

@export var size_px := 12.0
@export var gap_px := 4.0
@export var line_width := 2.0
@export var accent_color := Color(1.0, 0.82, 0.28, 0.95)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var outer_color := Color(0.04, 0.06, 0.09, 0.82)
	var inner_color := accent_color
	var arm := size_px * 0.5
	var gap := gap_px * 0.5
	var endpoints := [
		[Vector2(center.x - arm, center.y), Vector2(center.x - gap, center.y)],
		[Vector2(center.x + gap, center.y), Vector2(center.x + arm, center.y)],
		[Vector2(center.x, center.y - arm), Vector2(center.x, center.y - gap)],
		[Vector2(center.x, center.y + gap), Vector2(center.x, center.y + arm)],
	]
	for segment in endpoints:
		draw_line(segment[0], segment[1], outer_color, line_width + 2.0, true)
		draw_line(segment[0], segment[1], inner_color, line_width, true)
	draw_circle(center, 1.35, outer_color, true, -1.0, true)
	draw_circle(center, 0.65, inner_color, true, -1.0, true)
