class_name PedestrianCrossing
extends Node3D

## Пішохідний перехід зі світлофором і кнопкою. Дорога йде вздовж Z на road_center_x,
## перехід на висоті crossing_z. Усі вузли створюються кодом.

signal phase_changed(new_phase: Phase)

enum Phase { VEHICLE_GREEN, VEHICLE_YELLOW, ALL_RED_BEFORE, WALK, WALK_FLASH, ALL_RED_AFTER }

const RED := Color(1.0, 0.15, 0.1)
const YELLOW := Color(1.0, 0.8, 0.1)
const GREEN := Color(0.1, 1.0, 0.3)
const DARK := Color(0.12, 0.12, 0.15)

@export var road_center_x := -27.0
@export var crossing_z := -17.5
@export var road_half := 8.0
@export var median_half := 1.0
@export_group("Тривалість, с")
@export var request_delay := 2.0
@export var yellow_time := 2.5
@export var all_red_time := 2.0
@export var walk_time := 12.0
@export var flash_time := 4.0
@export var all_red_end_time := 1.5

var phase := Phase.VEHICLE_GREEN

var _time_left := 0.0
var _pending := false
var _approaches: Array[Dictionary] = []
var _veh_red: Array[StandardMaterial3D] = []
var _veh_yellow: Array[StandardMaterial3D] = []
var _veh_green: Array[StandardMaterial3D] = []
var _ped_red: Array[StandardMaterial3D] = []
var _ped_green: Array[StandardMaterial3D] = []
var _ped_labels: Array[Label3D] = []
var _buttons: Array[ButtonBody] = []


## Кнопка переходу: звичайний «інтерактивний» об'єкт для променя гравця
class ButtonBody extends StaticBody3D:
	var crossing: PedestrianCrossing
	var prompt: Label3D

	func interact(_player: Node) -> void:
		if crossing != null:
			AudioManager.sfx3d("crossing_button", global_position)
			crossing.request_crossing()

	func can_interact() -> bool:
		return crossing != null and crossing.can_request()

	func set_focused(value: bool) -> void:
		Outline.apply(self, value and can_interact())


var _tick_timer := 0.0


func _ready() -> void:
	add_to_group("traffic_signals")
	# Для кожного напрямку руху: куди їдуть і де стоп-лінія
	_approaches = [
		{"dir": Vector2(0.0, 1.0), "line": Vector2(road_center_x, crossing_z - 3.0)},    # на південь (з півночі)
		{"dir": Vector2(0.0, -1.0), "line": Vector2(road_center_x, crossing_z + 3.0)},   # на північ (з півдня)
	]
	_build_markings()
	_build_pole(-1)
	_build_pole(1)
	_update_visuals()


func _physics_process(delta: float) -> void:
	match phase:
		Phase.VEHICLE_GREEN:
			if _pending:
				_time_left -= delta
				if _time_left <= 0.0:
					_pending = false
					_set_phase(Phase.VEHICLE_YELLOW)
		_:
			_time_left -= delta
			if _time_left <= 0.0:
				_advance()


func _process(delta: float) -> void:
	_update_ped_visuals()
	# пішохідний сигнал: «тік» під час зеленого й частіший, коли мигає
	if phase == Phase.WALK or phase == Phase.WALK_FLASH:
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 0.55 if phase == Phase.WALK else 0.25
			AudioManager.sfx3d("traffic_light_tick", global_position)
	else:
		_tick_timer = 0.0


# ─────────────────────────────── Публічний інтерфейс ───────────────────────────────

func can_request() -> bool:
	return phase == Phase.VEHICLE_GREEN and not _pending


func request_crossing() -> void:
	if not can_request():
		return
	_pending = true
	_time_left = request_delay


func reset() -> void:
	_pending = false
	_set_phase(Phase.VEHICLE_GREEN)


func is_vehicle_green() -> bool:
	return phase == Phase.VEHICLE_GREEN


## Для транспорту: відстань до стоп-лінії вздовж руху, якщо треба зупинитись; INF, якщо їхати можна
func stop_distance_for(pos: Vector3, dir: Vector3, speed: float, decel: float) -> float:
	if phase == Phase.VEHICLE_GREEN:
		return INF
	var d2 := Vector2(dir.x, dir.z)
	if d2.length() < 0.01:
		return INF
	d2 = d2.normalized()
	var p2 := Vector2(pos.x, pos.z)
	for approach in _approaches:
		var approach_dir: Vector2 = approach["dir"]
		if approach_dir.dot(d2) < 0.7:
			continue
		var d := ((approach["line"] as Vector2) - p2).dot(approach_dir)
		if d < -0.5 or d > 50.0:
			continue   # стоп-лінію вже проїхали або вона далеко
		if phase == Phase.VEHICLE_YELLOW and d < speed * speed / (2.0 * decel) + 1.0:
			return INF   # на жовтий, якщо вже не встигаємо зупинитись, проїжджаємо
		return maxf(d, 0.0)
	return INF


# ─────────────────────────────────── Цикл фаз ───────────────────────────────────

func _advance() -> void:
	match phase:
		Phase.VEHICLE_YELLOW:
			_set_phase(Phase.ALL_RED_BEFORE)
		Phase.ALL_RED_BEFORE:
			_set_phase(Phase.WALK)
		Phase.WALK:
			_set_phase(Phase.WALK_FLASH)
		Phase.WALK_FLASH:
			_set_phase(Phase.ALL_RED_AFTER)
		Phase.ALL_RED_AFTER:
			_set_phase(Phase.VEHICLE_GREEN)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_time_left = _duration(new_phase)
	_update_visuals()
	phase_changed.emit(new_phase)


func _duration(p: Phase) -> float:
	match p:
		Phase.VEHICLE_YELLOW:
			return yellow_time
		Phase.ALL_RED_BEFORE:
			return all_red_time
		Phase.WALK:
			return walk_time
		Phase.WALK_FLASH:
			return flash_time
		Phase.ALL_RED_AFTER:
			return all_red_end_time
	return 0.0


# ─────────────────────────────────── Візуал ───────────────────────────────────

func _update_visuals() -> void:
	var green := phase == Phase.VEHICLE_GREEN
	var yellow := phase == Phase.VEHICLE_YELLOW
	for m in _veh_red:
		_set_lamp(m, RED, not green and not yellow)
	for m in _veh_yellow:
		_set_lamp(m, YELLOW, yellow)
	for m in _veh_green:
		_set_lamp(m, GREEN, green)
	_update_ped_visuals()


## Пішохідні голівки: блимають і показують відлік, тому оновлюються щокадру
func _update_ped_visuals() -> void:
	var walk := phase == Phase.WALK
	var flash := phase == Phase.WALK_FLASH
	var blink_on := floori(Time.get_ticks_msec() / 400.0) % 2 == 0
	var red_on := not walk and (not flash or blink_on)
	for m in _ped_red:
		_set_lamp(m, RED, red_on)
	for m in _ped_green:
		_set_lamp(m, GREEN, walk)
	var text := "WAIT"
	var text_color := RED
	if walk:
		text = "WALK"
		text_color = GREEN
	elif flash:
		text = str(ceili(_time_left))
		text_color = RED if blink_on else Color.WHITE
	for label in _ped_labels:
		label.text = text
		label.modulate = text_color
	var prompt_visible := can_request()
	for button in _buttons:
		button.prompt.visible = prompt_visible


func _set_lamp(m: StandardMaterial3D, c: Color, on: bool) -> void:
	m.albedo_color = c if on else c.darkened(0.8)
	m.emission_enabled = on
	m.emission = c
	m.emission_energy_multiplier = 2.5


func _build_markings() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.07
	# Зебра: смуги вздовж дороги, з обох боків від розділювача
	for side in [-1.0, 1.0]:
		var x: float = road_center_x + side * (median_half + 0.4)
		while absf(x - road_center_x) < road_half - 0.3:
			_quad(st, Vector3(x, y, crossing_z), 0.6, 4.0)
			x += side * 1.2
	# Стоп-лінії: на південь західними смугами, на північ східними
	var lane_width := road_half - median_half
	for side in [-1.0, 1.0]:
		var line_x: float = road_center_x + side * (median_half + road_half) * 0.5
		var line_z := crossing_z - 3.0 if side < 0.0 else crossing_z + 3.0
		_quad(st, Vector3(line_x, y, line_z), lane_width, 0.4)
	var mi := MeshInstance3D.new()
	mi.name = "Markings"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.95, 0.95)
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _quad(st: SurfaceTool, center: Vector3, size_x: float, size_z: float) -> void:
	var x0 := center.x - size_x * 0.5
	var x1 := center.x + size_x * 0.5
	var z0 := center.z - size_z * 0.5
	var z1 := center.z + size_z * 0.5
	st.set_normal(Vector3.UP)
	for v in [Vector3(x0, center.y, z0), Vector3(x1, center.y, z0), Vector3(x1, center.y, z1),
			Vector3(x0, center.y, z0), Vector3(x1, center.y, z1), Vector3(x0, center.y, z1)]:
		st.add_vertex(v)


## side: -1 = західний стовп (північніше переходу), +1 = східний (південніше)
func _build_pole(side: int) -> void:
	var x := road_center_x + float(side) * (road_half + 1.5)
	var z := crossing_z - 2.9 if side < 0 else crossing_z + 2.9
	var pole := Node3D.new()
	pole.name = "Pole_West" if side < 0 else "Pole_East"
	add_child(pole)
	pole.position = Vector3(x, CityLayout.CURB_HEIGHT, z)

	_mesh(pole, "Post", _cyl_mesh(0.08, 3.9), Vector3(0.0, 1.95, 0.0), DARK)

	# Пішохідна голівка дивиться через дорогу (на тих, хто чекає на протилежному боці)
	var ped := Node3D.new()
	ped.name = "PedHead"
	pole.add_child(ped)
	ped.position = Vector3(0.0, 2.7, 0.0)
	ped.rotation.y = PI * 0.5 if side < 0 else -PI * 0.5
	_mesh(ped, "Housing", _box_mesh(Vector3(0.4, 0.8, 0.22)), Vector3.ZERO, DARK)
	_ped_red.append(_lamp(ped, "Red", Vector3(0.0, 0.2, 0.13)))
	_ped_green.append(_lamp(ped, "Green", Vector3(0.0, -0.2, 0.13)))
	var label := Label3D.new()
	label.name = "State"
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 10
	ped.add_child(label)
	label.position = Vector3(0.0, 0.62, 0.13)
	_ped_labels.append(label)

	# Автомобільна голівка дивиться вздовж дороги на тих, хто під'їжджає
	var veh := Node3D.new()
	veh.name = "VehicleHead"
	pole.add_child(veh)
	veh.position = Vector3(0.0, 3.55, 0.0)
	veh.rotation.y = PI if side < 0 else 0.0
	_mesh(veh, "Housing", _box_mesh(Vector3(0.36, 1.1, 0.22)), Vector3.ZERO, DARK)
	_veh_red.append(_lamp(veh, "Red", Vector3(0.0, 0.35, 0.13)))
	_veh_yellow.append(_lamp(veh, "Yellow", Vector3(0.0, 0.0, 0.13)))
	_veh_green.append(_lamp(veh, "Green", Vector3(0.0, -0.35, 0.13)))

	# Кнопка на стовпі, обличчям до дороги
	var button := ButtonBody.new()
	button.name = "Button"
	button.crossing = self
	button.collision_layer = 16   # шар 5 (Interactable): його бачить промінь гравця
	button.collision_mask = 0
	pole.add_child(button)
	button.position = Vector3(-float(side) * 0.16, 1.1, 0.0)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.3, 0.45, 0.4)
	shape.shape = box_shape
	button.add_child(shape)
	_mesh(button, "Mesh", _box_mesh(Vector3(0.14, 0.34, 0.22)), Vector3.ZERO, Color(0.95, 0.5, 0.1))
	var prompt := Label3D.new()
	prompt.name = "Prompt"
	prompt.text = "PRESS [%s]" % GameSettings.binding_text("interact")
	prompt.font_size = 40
	prompt.pixel_size = 0.005
	prompt.outline_size = 8
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	button.add_child(prompt)
	prompt.position = Vector3(0.0, 0.45, 0.0)
	button.prompt = prompt
	_buttons.append(button)


func _lamp(parent: Node3D, node_name: String, pos: Vector3) -> StandardMaterial3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	sphere.radial_segments = 8
	sphere.rings = 4
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = sphere
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.1, 0.1)
	mi.material_override = m
	parent.add_child(mi)
	mi.position = pos
	return m


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cyl_mesh(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


func _mesh(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	mi.material_override = m
	parent.add_child(mi)
	mi.position = pos
