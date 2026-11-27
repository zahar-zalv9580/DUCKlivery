class_name EyeStreetSystem
extends LevelSystem

## Eye Street: заборонена зона з камерами. На рівнях з eye_street_rules качка відмовляється йти цією вулицею.
## Камери та позначки існують завжди, а правила діють лише коли рівень їх увімкнув.

@export var zone_margin := 4.0
@export var fear_time := 1.5
@export var refuse_cooldown := 3.0
@export var camera_distances: Array[float] = [8.0, 22.0, 38.0, 52.0, 66.0, 78.0]

var rules_active := false
var player: Player
var duck: Duck

var _points: Array[Vector2] = []
const GameLocale := preload("res://scripts/ui/game_locale.gd")

var _zone: Area3D
var _built: Node3D
var _entry_end := 0
var _was_inside := false
var _was_player_inside := false
var _fear := 0.0
var _grace := 0.0
var _cooldown := 0.0
var _refusals := 0


func _ready() -> void:
	add_to_group("eye_street")
	player = get_tree().get_first_node_in_group("player") as Player
	duck = get_tree().get_first_node_in_group("duck") as Duck
	for road in CityLayout.ROADS:
		if road["name"] == "Eye St." and road.has("points"):
			for p in road["points"]:
				_points.append(p)
	if _points.size() < 2:
		push_warning("EyeStreetSystem: у CityLayout.ROADS немає вулиці 'Eye St.' з точками")
		set_physics_process(false)
		return
	_built = Node3D.new()
	_built.name = "EyeStreet"
	add_child(_built)
	_build_zone()
	_build_entrance_markings()
	_build_cameras()


func configure_level(data: DeliveryLevelData) -> void:
	_reset_state()
	rules_active = data.eye_street_rules


func clear_level() -> void:
	rules_active = false
	_reset_state()


func _reset_state() -> void:
	_was_inside = false
	_was_player_inside = false
	_fear = 0.0
	_grace = 0.0
	_cooldown = 0.0
	_refusals = 0


func _physics_process(delta: float) -> void:
	if not rules_active or player == null or duck == null:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var bodies := _zone.get_overlapping_bodies()
	var player_inside := bodies.has(player)
	var duck_inside := bodies.has(duck)
	var inside := player_inside or duck_inside
	if inside and not _was_inside:
		var who: Node3D = duck
		if player_inside:
			who = player
		_entry_end = _nearest_end(who.global_position)   # звідки зайшли: туди й тікатиме качка
		_fear = 0.0
		_grace = 0.0
	if player_inside and not _was_player_inside:
		get_tree().call_group("prompt_hud", "show_restricted")
	_was_player_inside = player_inside
	_was_inside = inside
	if _cooldown > 0.0 or not inside:
		return

	# 1) Гравець несе качку через зону
	if player_inside and is_instance_valid(player.held_duck):
		_grace += delta
		if _grace >= 0.6:
			_refuse(true)
		return
	_grace = 0.0

	# 2) Качка йде сама: боїться, якщо не відволікається на хліб
	if duck_inside and (duck.state == Duck.State.FOLLOW or duck.state == Duck.State.IDLE):
		_fear += delta
		if _fear >= fear_time:
			_refuse(false)
	else:
		_fear = 0.0


func _refuse(carried: bool) -> void:
	_cooldown = refuse_cooldown
	_fear = 0.0
	_grace = 0.0
	_refusals += 1
	var goal := _exit_goal(_entry_end)
	if carried:
		# Качка вирвалась: відлітає назад (за спину гравця) і потім тікає до виходу
		player.eject_duck(player.global_transform.basis.z * 3.0 + Vector3.UP * 4.5)
	if duck.refuse_zone(goal):
		var locale := get_node_or_null("/root/UILocale")
		var text := GameLocale.text("eye_refuses_first" if _refusals == 1 else "eye_refuses_again", locale)
		get_tree().call_group("level_manager", "show_hint", text, 4.5)


## Чи точка всередині зони (для камер)
func is_in_zone(point: Vector3) -> bool:
	var p := Vector2(point.x, point.z)
	var half := CityLayout.carriageway("lane") * 0.5 + zone_margin
	for i in range(_points.size() - 1):
		var closest := Geometry2D.get_closest_point_to_segment(p, _points[i], _points[i + 1])
		if p.distance_to(closest) < half:
			return true
	return false


# ───────────────────────────────── Геометрія ─────────────────────────────────

func _end_info(end: int) -> Dictionary:
	if end == 0:
		return {"point": _points[0], "inward": (_points[1] - _points[0]).normalized()}
	var last := _points.size() - 1
	return {"point": _points[last], "inward": (_points[last - 1] - _points[last]).normalized()}


func _nearest_end(pos: Vector3) -> int:
	var p := Vector2(pos.x, pos.z)
	return 0 if p.distance_to(_points[0]) <= p.distance_to(_points[_points.size() - 1]) else 1


## Точка за межами зони біля вказаного входу (качка тікає туди)
func _exit_goal(end: int) -> Vector3:
	var info := _end_info(end)
	var point: Vector2 = info["point"]
	var inward: Vector2 = info["inward"]
	var goal := point - inward * 7.0
	return Vector3(goal.x, 0.2, goal.y)


func _point_along(distance: float) -> Dictionary:
	var remaining := distance
	for i in range(_points.size() - 1):
		var length := _points[i].distance_to(_points[i + 1])
		if remaining <= length:
			return {"pos": _points[i].lerp(_points[i + 1], remaining / maxf(length, 0.001)),
				"dir": (_points[i + 1] - _points[i]).normalized()}
		remaining -= length
	var last := _points.size() - 1
	return {"pos": _points[last], "dir": (_points[last] - _points[last - 1]).normalized()}


## Нормаль до алеї в точці на відстані distance: усереднена між сусідніми сегментами,
## тож на поворотах камера не «зісковзує» на проїзну частину.
func _normal_at(distance: float) -> Vector2:
	var remaining := distance
	for i in range(_points.size() - 1):
		var length := _points[i].distance_to(_points[i + 1])
		if remaining <= length:
			var n_prev := _segment_normal(_points[i], _points[i + 1])
			var n_next := n_prev
			if i + 2 < _points.size():
				n_next = _segment_normal(_points[i + 1], _points[i + 2])
			var n := (n_prev + n_next).normalized()
			return n if n.length_squared() > 0.001 else n_prev
		remaining -= length
	return _segment_normal(_points[_points.size() - 2], _points[_points.size() - 1])


func _segment_normal(a: Vector2, b: Vector2) -> Vector2:
	var dir := (b - a).normalized()
	return Vector2(-dir.y, dir.x)


func _build_zone() -> void:
	_zone = Area3D.new()
	_zone.name = "Zone"
	_zone.collision_layer = 0
	_zone.collision_mask = 6   # Player (2) + Duck (4)
	_built.add_child(_zone)
	var width := CityLayout.carriageway("lane") + zone_margin * 2.0
	for i in range(_points.size() - 1):
		var p0 := _points[i]
		var p1 := _points[i + 1]
		var mid := (p0 + p1) * 0.5
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 6.0, p0.distance_to(p1) + 4.0)
		shape.shape = box
		_zone.add_child(shape)
		shape.position = Vector3(mid.x, 3.0, mid.y)
		shape.rotation.y = atan2(p1.x - p0.x, p1.y - p0.y)


func _build_entrance_markings() -> void:
	var lane_width := CityLayout.carriageway("lane")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end in [0, 1]:
		var info := _end_info(end)
		var point: Vector2 = info["point"]
		var inward: Vector2 = info["inward"]
		var across := Vector2(-inward.y, inward.x)
		var center := point + inward * 4.0
		var half_w := across * (lane_width * 0.5)
		var half_t := inward * 0.4
		var a := Vector3(center.x - half_w.x - half_t.x, 0.09, center.y - half_w.y - half_t.y)
		var b := Vector3(center.x + half_w.x - half_t.x, 0.09, center.y + half_w.y - half_t.y)
		var c := Vector3(center.x + half_w.x + half_t.x, 0.09, center.y + half_w.y + half_t.y)
		var d := Vector3(center.x - half_w.x + half_t.x, 0.09, center.y - half_w.y + half_t.y)
		_add_triangle(st, a, b, c)
		_add_triangle(st, a, c, d)
		_make_warning_sign(center + across * (lane_width * 0.5 + 0.4), -inward)   # дивиться на тих, хто заходить
	var mi := MeshInstance3D.new()
	mi.name = "EntranceStripes"
	mi.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.1, 0.1)
	material.roughness = 1.0
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_built.add_child(mi)


func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal(Vector3.UP)
	if (b - a).cross(c - a).y > 0.0:   # лицьова сторона в Godot за годинниковою стрілкою
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


func _make_warning_sign(pos: Vector2, facing: Vector2) -> void:
	var holder := Node3D.new()
	holder.name = "WarningSign"
	_built.add_child(holder)
	holder.position = Vector3(pos.x, 0.06, pos.y)
	holder.rotation.y = atan2(facing.x, facing.y)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.06
	pole.height = 3.2
	pole.radial_segments = 8
	pole.rings = 1
	_add_mesh(holder, "Pole", pole, Vector3(0.0, 1.6, 0.0), Color(0.15, 0.16, 0.2))
	var plate := BoxMesh.new()
	plate.size = Vector3(2.8, 1.0, 0.08)
	_add_mesh(holder, "Plate", plate, Vector3(0.0, 2.7, 0.0), Color(0.5, 0.08, 0.08))
	var label := Label3D.new()
	label.name = "Text"
	label.text = "EYE STREET\nSURVEILLANCE ZONE"
	label.font_size = 48
	label.pixel_size = 0.0055
	label.outline_size = 8
	label.double_sided = false
	holder.add_child(label)
	label.position = Vector3(0.0, 2.7, 0.06)


func _add_mesh(parent: Node3D, mesh_name: String, mesh: Mesh, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mi.material_override = material
	parent.add_child(mi)
	mi.position = pos


func _build_cameras() -> void:
	var lane_half := CityLayout.carriageway("lane") * 0.5
	for i in camera_distances.size():
		var info := _point_along(camera_distances[i])
		var pos: Vector2 = info["pos"]
		var dir: Vector2 = info["dir"]
		var side := 1.0 if i % 2 == 0 else -1.0
		var normal := _normal_at(camera_distances[i]) * side
		var spot := pos + normal * (lane_half + 1.1)   # стовп стоїть збоку від дороги, за низькою стіною
		var look := dir if i % 2 == 0 else -dir   # камери по черзі дивляться в обидва боки вулиці
		var camera := SurveillanceCamera.new()
		camera.name = "Camera_%d" % i
		camera.system = self
		camera.base_yaw = atan2(look.x, look.y)
		camera.phase = float(i) * 1.3
		_built.add_child(camera)
		camera.position = Vector3(spot.x, 0.0, spot.y)
