class_name MiniCompass
extends Control

@export var player: Player
@export var destination: DeliveryDestination
@export var scale_meters := 1.15
@export var radius := 68.0

const PAPER := Color("#F4EBD8")
const INK := Color("#292D2B")
const SAGE := Color("#719B78")
const DUCK := Color("#F2C84B")
const MAP_TEXTURE := preload("res://assets/ui/icons/borders_compass.png")
const MAP_SIZE := Vector2(120.0, 120.0)
const MINI_M := preload("res://assets/ui/icons/duck.png")

var _panel_style: StyleBoxFlat
var _frame: PanelContainer
var _map_tex: TextureRect
var _marker: TextureRect
var _target_label: Label
var _time := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(176.0, 176.0)
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(PAPER, 0.92)
	_panel_style.border_color = Color(INK, 0.28)
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(18)
	_frame = PanelContainer.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_theme_stylebox_override("panel", _panel_style)
	add_child(_frame)
	
	# Fixed compass frame - stays still, shows the borders/compass art
	_map_tex = TextureRect.new()
	_map_tex.texture = MAP_TEXTURE
	_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_tex.position = Vector2(28.0, 16.0)
	_map_tex.size = MAP_SIZE
	_map_tex.pivot_offset = _map_tex.size * 0.5
	_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_map_tex)
	
	# Player marker "M" - centred on player position within the map, uses duck icon
	_marker = TextureRect.new()
	_marker.texture = MINI_M
	_marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Position marker at centre of the map frame (within bounds)
	_marker.position = Vector2(MAP_SIZE.x / 2 - 8.0, MAP_SIZE.y / 2 - 8.0)  
	_marker.size = Vector2(16.0, 16.0)
	_marker.pivot_offset = _marker.size * 0.5
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_marker)
	
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -196.0
	offset_right = -20.0
	offset_top = -200.0
	offset_bottom = -24.0
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if destination == null:
		var delivery := get_tree().get_first_node_in_group("delivery_manager") as DeliveryManager
		if delivery != null:
			destination = delivery.destination
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_label = Label.new()
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.add_theme_color_override("font_color", INK)
	_target_label.add_theme_font_size_override("font_size", 12)
	_target_label.position = Vector2(8.0, 148.0)
	_target_label.size = Vector2(160.0, 16.0)
	_target_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_target_label)
	queue_redraw()

func _process(delta: float) -> void:
	if not visible or not is_visible_in_tree():
		return
	_time += delta
	if _target_label != null:
		_target_label.text = "DELIVERY" if destination != null and destination.active else "FACTORY"
	if player != null:
		# Map marker stays centred - player is always at "M" in the mini-map
		_marker.position = Vector2(_frame.size.x / 2 - 8.0, _frame.size.y / 2 - 8.0)
		queue_redraw()


func _draw_factory(player_position: Vector2, yaw: float, center: Vector2) -> void:
	var factory_position := Vector2.ZERO
	var city := get_tree().get_first_node_in_group("city") as City
	if city != null:
		var marker := city.get_spawn("Factory")
		if marker != null:
			factory_position = Vector2(marker.global_position.x, marker.global_position.z)
	if factory_position == Vector2.ZERO:
		return
	var delta := (factory_position - player_position).rotated(-yaw) / scale_meters
	_draw_direction(delta, center)

func _draw_direction(delta: Vector2, center: Vector2) -> void:
	if delta.length() < 5.0:
		draw_circle(center + delta, 6.0 + sin(_time * 4.0) * 1.5, DUCK)
		return
	var point := center + delta
	if delta.length() > radius - 18.0:
		point = center + delta.normalized() * (radius - 18.0)
		var angle := (point - center).angle()
		var tip := point + Vector2(cos(angle), sin(angle)) * 8.0
		var side := Vector2(-sin(angle), cos(angle)) * 6.0
		draw_colored_polygon(PackedVector2Array([tip, point - Vector2(cos(angle), sin(angle)) * 6.0 + side, point - Vector2(cos(angle), sin(angle)) * 6.0 - side]), DUCK)
	else:
		draw_circle(point, 5.0, DUCK)
		draw_arc(point, 5.0, 0.0, TAU, 24, INK, 1.5, true)

func _draw_compass_ticks(center: Vector2) -> void:
	for i in 8:
		var angle := float(i) * TAU / 8.0
		var outer := center + Vector2.UP.rotated(angle) * (radius - 8.0)
		var inner := center + Vector2.UP.rotated(angle) * (radius - (15.0 if i % 2 == 0 else 12.0))
		draw_line(inner, outer, Color(INK, 0.42), 1.0, true)

func _draw_player_arrow(center: Vector2) -> void:
	var points := PackedVector2Array([center + Vector2(0.0, -9.0), center + Vector2(7.0, 8.0), center, center + Vector2(-7.0, 8.0)])
	draw_colored_polygon(points, SAGE)
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), INK, 1.5, true)
