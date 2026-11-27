class_name CompassHUD
extends CanvasLayer

@export var compass_size := 240.0
@export var margin := Vector2(32.0, 28.0)
@export var disc_inset := 0.86
@export var radius_m := 45.0
@export var marker_size := 30.0
@export var show_distance := true
@export var border_texture: Texture2D

const DISC_SHADER := """
shader_type canvas_item;

uniform sampler2D map_tex : filter_linear, repeat_disable;
uniform bool has_map = false;
uniform vec4 world_rect = vec4(-125.0, -125.0, 250.0, 250.0);
uniform vec2 player_xz = vec2(0.0);
uniform float yaw = 0.0;
uniform float radius_m = 45.0;
uniform vec4 disc_color : source_color = vec4(0.17, 0.18, 0.2, 0.9);
uniform float map_strength = 0.6;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 local = p * radius_m;
		vec2 right = vec2(cos(yaw), -sin(yaw));
		vec2 back = vec2(sin(yaw), cos(yaw));
		vec2 world = player_xz + right * local.x + back * local.y;
		vec3 col = disc_color.rgb;
		if (has_map) {
			vec2 uv = (world - world_rect.xy) / world_rect.zw;
			if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
				col = mix(col, texture(map_tex, uv).rgb, map_strength);
			}
		}
		col *= 1.0 - 0.35 * smoothstep(0.7, 1.0, r);
		COLOR = vec4(col, disc_color.a);
	}
}
"""


class MarkerLayer extends Control:
	var items: Array[Dictionary] = []
	var marker_size := 30.0

	func _draw() -> void:
		var center := size * 0.5
		for item in items:
			var pos: Vector2 = center + (item["offset"] as Vector2)
			var tex: Texture2D = item["icon"]
			var s: float = marker_size * float(item["scale"])
			if item["clamped"]:
				var r := s * 0.72
				var pts := PackedVector2Array([
					pos + Vector2(0, -r), pos + Vector2(r, 0),
					pos + Vector2(0, r), pos + Vector2(-r, 0)])
				draw_colored_polygon(pts, Color(1, 1, 1, 0.92))
				var outline := PackedVector2Array(pts)
				outline.append(pts[0])
				draw_polyline(outline, Color(0.1, 0.1, 0.12), 2.0)
			if tex != null:
				draw_texture_rect(tex, Rect2(pos - Vector2(s, s) * 0.5, Vector2(s, s)), false)
			else:
				draw_circle(pos, s * 0.35, Color(1.0, 0.3, 0.3))


var _root: Control
var _disc_material: ShaderMaterial
var _markers: MarkerLayer
var _north: Label
var _distance: Label
var _player: Node3D
var _map_ui: Node
var _gameplay := false
var _map_open := false
var _shown := false
var _tween: Tween


func _ready() -> void:
	layer = 5
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_build()
	_connect_signals.call_deferred()


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_root.offset_left = -margin.x - compass_size
	_root.offset_top = -margin.y - compass_size
	_root.offset_right = -margin.x
	_root.offset_bottom = -margin.y
	_root.modulate.a = 0.0
	_root.visible = false

	var disc := ColorRect.new()
	var d := compass_size * disc_inset
	disc.size = Vector2(d, d)
	disc.position = Vector2.ONE * (compass_size - d) * 0.5
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = DISC_SHADER
	_disc_material = ShaderMaterial.new()
	_disc_material.shader = shader
	disc.material = _disc_material
	_root.add_child(disc)

	var border := TextureRect.new()
	border.texture = border_texture if border_texture != null else load("res://assets/ui/icons/borders_compass.png")
	border.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	border.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_markers = MarkerLayer.new()
	_markers.marker_size = marker_size
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_markers)
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_north = _make_label("N", 22)
	_north.size = Vector2(28, 28)
	_root.add_child(_north)

	_distance = _make_label("", 20)
	_distance.size = Vector2(160, 26)
	_distance.position = Vector2(compass_size * 0.5 - 80.0, -30.0)
	_distance.visible = false
	_root.add_child(_distance)


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _connect_signals() -> void:
	var level_manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if level_manager != null:
		level_manager.state_changed.connect(_on_level_state)
		_on_level_state(level_manager.state)
	_map_ui = get_tree().get_first_node_in_group("map_ui")
	if _map_ui != null:
		if _map_ui.has_signal("map_opened"):
			_map_ui.map_opened.connect(func(): _map_open = true; _refresh())
		if _map_ui.has_signal("map_closed"):
			_map_ui.map_closed.connect(func(): _map_open = false; _refresh())


func _on_level_state(new_state: int) -> void:
	_gameplay = new_state == LevelManager.State.READY or new_state == LevelManager.State.DELIVERY_ACTIVE
	_refresh()


func _refresh() -> void:
	var want := _gameplay and not _map_open
	if want == _shown:
		return
	_shown = want
	if _tween != null:
		_tween.kill()
	if want:
		_root.visible = true
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0 if want else 0.0, 0.25)
	if not want:
		_tween.tween_callback(func(): _root.visible = false)


func _process(_delta: float) -> void:
	if not _shown or _player == null or not is_instance_valid(_player):
		return
	var yaw := _player.global_transform.basis.get_euler().y
	var player_xz := Vector2(_player.global_position.x, _player.global_position.z)
	var right := Vector2(cos(yaw), -sin(yaw))
	var back := Vector2(sin(yaw), cos(yaw))
	var disc_r := compass_size * disc_inset * 0.5
	var ring_r := disc_r * 0.94

	_update_disc(player_xz, yaw)
	_update_markers(player_xz, right, back, disc_r, ring_r)

	var north := Vector2(Vector2(0, -1).dot(right), Vector2(0, -1).dot(back))
	_north.position = Vector2.ONE * compass_size * 0.5 + north * (disc_r + 10.0) - _north.size * 0.5


func _update_disc(player_xz: Vector2, yaw: float) -> void:
	_disc_material.set_shader_parameter("player_xz", player_xz)
	_disc_material.set_shader_parameter("yaw", yaw)
	_disc_material.set_shader_parameter("radius_m", radius_m)
	if _map_ui != null and _map_ui.has_method("get_capture_texture"):
		var tex: Texture2D = _map_ui.get_capture_texture()
		if tex != null:
			var rect: Rect2 = _map_ui.get_world_rect()
			_disc_material.set_shader_parameter("map_tex", tex)
			_disc_material.set_shader_parameter("world_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
			_disc_material.set_shader_parameter("has_map", true)


func _update_markers(player_xz: Vector2, right: Vector2, back: Vector2, disc_r: float, ring_r: float) -> void:
	var items: Array[Dictionary] = []
	var has_destination := false
	for m in MapMarkers.gather(get_tree()):
		var pos: Vector3 = m["pos"]
		var offset := Vector2(pos.x, pos.z) - player_xz
		var px := Vector2(offset.dot(right), offset.dot(back)) / radius_m * disc_r
		var clamped := false
		if px.length() > ring_r:
			if not m["always"]:
				continue
			px = px.normalized() * ring_r
			clamped = true
		var s := 1.0
		if m["pulse"]:
			s += 0.15 * sin(Time.get_ticks_msec() * 0.008)
		if clamped:
			s *= 0.85
		items.append({"offset": px, "icon": m["icon"], "scale": s, "clamped": clamped})
		if show_distance and m["kind"] == "destination":
			has_destination = true
			_distance.text = "%d m" % roundi(offset.length())
	_distance.visible = has_destination
	_markers.items = items
	_markers.queue_redraw()
