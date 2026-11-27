@tool
extends Node3D

## Модульні будинки: стіни, дах, двері, вікна, гараж, деталі. Кожна частина окремий вузол.
## Цей вузол має бути прямою дитиною кореня City (поряд із CityBuilder).
const GLASS := Color(0.25, 0.4, 0.55)
const GATE_WIDTH := 1.6      ## ширина хвіртки у дворі (м)
const BACK_MARGIN := 0.8     ## скільки місця за будинком усередині двору (м)

# Грані куба: [нормаль, «вправо», «вгору»] так, що вправо × вгору = нормаль (вигляд ззовні)
const FACES := [
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
	[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
]

@export var seed_value := 7
@export var build_buildings := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_buildings()
		build_buildings = false
		
		
var _materials := {}
var _serial := 0


func _root() -> Node:
	return get_tree().edited_scene_root


# ───────────────────────────── Збірка будинку ─────────────────────────────

func place_building(parent: Node, type_name: String, pos: Vector3, yaw: float,
		rng: RandomNumberGenerator, number := "") -> Node3D:
	var spec: Dictionary = CityLayout.BUILDING_TYPES[type_name]
	var size: Vector3 = spec["size"]
	var wall_color: Color = CityLayout.WALL_COLORS[rng.randi() % CityLayout.WALL_COLORS.size()]
	var roof_color: Color = CityLayout.ROOF_COLORS[rng.randi() % CityLayout.ROOF_COLORS.size()]
	var door_color: Color = CityLayout.DOOR_COLORS[rng.randi() % CityLayout.DOOR_COLORS.size()]

	var building := Node3D.new()
	building.name = "%s_%d" % [type_name, parent.get_child_count()]
	parent.add_child(building)
	building.owner = _root()
	building.position = pos
	building.rotation.y = yaw

	_make_walls(building, size, wall_color)
	_make_base(building, size, wall_color)
	_make_roof(building, spec, size, roof_color)
	_make_door(building, spec, size, door_color)
	_make_windows(building, spec, size)
	if spec.has("garage_width"):
		_make_garage(building, spec, size, wall_color, roof_color)
	_make_details(building, spec, size, number)
	return building


## Стіни: єдина частина з колізією (разом із гаражем), тому лише вона впливає на навмеш
func _make_walls(building: Node3D, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = "Walls"
	building.add_child(body)
	body.owner = _root()
	body.position = Vector3(0.0, size.y * 0.5, 0.0)
	_attach_box(body, size, color)


## Цоколь: трохи ширший за стіни темний блок унизу
func _make_base(building: Node3D, size: Vector3, color: Color) -> void:
	_decor_box(building, "Base", Vector3(size.x + 0.36, 0.6, size.z + 0.36),
		Vector3(0.0, 0.3, 0.0), color.darkened(0.28))
	_decor_box(building, "BaseCap", Vector3(size.x + 0.44, 0.12, size.z + 0.44),
		Vector3(0.0, 0.62, 0.0), color.darkened(0.15))


func _make_roof(building: Node3D, spec: Dictionary, size: Vector3, color: Color) -> void:
	var roof := Node3D.new()
	roof.name = "Roof"
	building.add_child(roof)
	roof.owner = _root()
	var style: String = spec["roof"]
	if style == "flat":
		_decor_box(roof, "Slab", Vector3(size.x + 0.6, 0.4, size.z + 0.6), Vector3(0.0, size.y + 0.2, 0.0), color)
		# Парапет по периметру плоскої покрівлі
		var top := size.y + 0.4
		var ph := 0.42
		var edge := color.darkened(0.12)
		_decor_box(roof, "Parapet_F", Vector3(size.x + 0.6, ph, 0.22), Vector3(0.0, top + ph * 0.5, (size.z + 0.6) * 0.5), edge)
		_decor_box(roof, "Parapet_B", Vector3(size.x + 0.6, ph, 0.22), Vector3(0.0, top + ph * 0.5, -(size.z + 0.6) * 0.5), edge)
		_decor_box(roof, "Parapet_L", Vector3(0.22, ph, size.z + 0.6), Vector3(-(size.x + 0.6) * 0.5, top + ph * 0.5, 0.0), edge)
		_decor_box(roof, "Parapet_R", Vector3(0.22, ph, size.z + 0.6), Vector3((size.x + 0.6) * 0.5, top + ph * 0.5, 0.0), edge)
		return
	var h: float = spec["roof_height"]
	var prism := PrismMesh.new()
	prism.left_to_right = 0.5
	var gable := MeshInstance3D.new()
	gable.name = "Gable"
	if style == "gable_depth":
		prism.size = Vector3(size.x + 0.8, h, size.z + 0.8)
	else:
		prism.size = Vector3(size.z + 0.8, h, size.x + 0.8)
		gable.rotation.y = PI * 0.5
	gable.mesh = prism
	gable.material_override = _mat(color)
	roof.add_child(gable)
	gable.owner = _root()
	gable.position = Vector3(0.0, size.y + h * 0.5, 0.0)
	# Коник даху вздовж конька
	if style == "gable_depth":
		_decor_box(roof, "Ridge", Vector3(0.28, 0.28, size.z + 0.9), Vector3(0.0, size.y + h, 0.0), color.darkened(0.22))
	else:
		_decor_box(roof, "Ridge", Vector3(size.x + 0.9, 0.28, 0.28), Vector3(0.0, size.y + h, 0.0), color.darkened(0.22))


func _door_x(spec: Dictionary, size: Vector3) -> float:
	match spec["door"]:
		"A":
			return -size.x * 0.22
		"B":
			return size.x * 0.22
	return size.x * 0.3   # "shop"


func _make_door(building: Node3D, spec: Dictionary, size: Vector3, color: Color) -> void:
	var door := Node3D.new()
	door.name = "Door"
	building.add_child(door)
	door.owner = _root()
	var x := _door_x(spec, size)
	var z := size.z * 0.5
	var trim := Color(0.93, 0.91, 0.86)
	match spec["door"]:
		"A":
			_decor_box(door, "Frame", Vector3(1.62, 2.62, 0.1), Vector3(x, 1.31, z + 0.02), trim)
			_decor_box(door, "Leaf", Vector3(1.3, 2.3, 0.16), Vector3(x, 1.15, z + 0.09), color)
			_decor_box(door, "Knob", Vector3(0.09, 0.09, 0.09), Vector3(x + 0.46, 1.1, z + 0.18), Color(0.9, 0.8, 0.3))
			_decor_box(door, "Awning", Vector3(2.3, 0.14, 1.0), Vector3(x, 2.72, z + 0.5), color.darkened(0.35))
		"B":
			_decor_box(door, "Frame", Vector3(1.52, 2.52, 0.1), Vector3(x, 1.26, z + 0.02), trim)
			_decor_box(door, "Leaf", Vector3(1.2, 2.2, 0.16), Vector3(x, 1.1, z + 0.09), color)
			_decor_box(door, "Knob", Vector3(0.09, 0.09, 0.09), Vector3(x + 0.42, 1.05, z + 0.18), Color(0.9, 0.8, 0.3))
			_decor_box(door, "Step", Vector3(1.8, 0.2, 0.9), Vector3(x, 0.1, z + 0.45), Color(0.6, 0.6, 0.58))
		_:
			_decor_box(door, "Frame", Vector3(2.0, 2.7, 0.1), Vector3(x, 1.35, z + 0.02), trim)
			_decor_box(door, "Leaf", Vector3(1.6, 2.4, 0.16), Vector3(x, 1.2, z + 0.09), color)
			_decor_box(door, "Step", Vector3(2.4, 0.2, 0.9), Vector3(x, 0.1, z + 0.45), Color(0.62, 0.62, 0.6))


## Вікна будинку: скло + рами з підвіконнями (кожен шар зливається одним SurfaceTool)
func _make_windows(building: Node3D, spec: Dictionary, size: Vector3) -> void:
	var floors: int = spec["floors"]
	var floor_h := size.y / float(floors)
	var win := Vector2(1.2, 1.3)   # ширина, висота
	match spec["windows"]:
		"B":
			win = Vector2(1.8, 1.1)
		"wide":
			win = Vector2(2.4, 1.6)
	var z_front := size.z * 0.5
	var door_x := _door_x(spec, size)
	var has_shopfront: bool = spec["door"] == "shop"
	var frame_color := Color(0.93, 0.91, 0.86)

	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames := SurfaceTool.new()
	frames.begin(Mesh.PRIMITIVE_TRIANGLES)

	for f in floors:
		var y := f * floor_h + floor_h * 0.55
		if f == 0 and has_shopfront:
			# Велика вітрина на першому поверсі, збоку від дверей
			var shop_x := -size.x * 0.17
			_add_box(frames, Vector3(shop_x, 1.35, z_front + 0.03), Vector3(size.x * 0.5 + 0.26, 1.9 + 0.26, 0.14))
			_add_box(glass, Vector3(shop_x, 1.35, z_front + 0.07), Vector3(size.x * 0.5, 1.9, 0.12))
		else:
			var count := maxi(1, int((size.x - 1.5) / (win.x + 1.4)))
			for i in count:
				var x := -size.x * 0.5 + (i + 0.5) * size.x / float(count)
				if f == 0 and absf(x - door_x) < win.x * 0.5 + 0.9:
					continue   # не налізати на двері
				_add_window(frames, glass, Vector3(x, y, z_front), win)
				# Підвіконня
				_add_box(frames, Vector3(x, y - win.y * 0.5 - 0.2, z_front + 0.06), Vector3(win.x + 0.5, 0.1, 0.26))
		# Бічні стіни
		var side_count := maxi(1, int((size.z - 1.5) / (win.x + 1.8)))
		for side in [-1.0, 1.0]:
			for j in side_count:
				var zz := -size.z * 0.5 + (j + 0.5) * size.z / float(side_count)
				_add_window(frames, glass, Vector3(side * (size.x * 0.5), y, zz), win, true)

	_flush_mesh(building, "Windows", glass, _mat(GLASS))
	_flush_mesh(building, "WindowFrames", frames, _mat(frame_color))


## Рама (більший прямокутник) + скло (менший) для одного вікна. side = вікно на бічній стіні (нормаль по X)
func _add_window(frames: SurfaceTool, glass: SurfaceTool, center: Vector3, win: Vector2, side := false) -> void:
	if side:
		var out := signf(center.x)
		_add_box(frames, center, Vector3(0.14, win.y + 0.26, win.x + 0.26))
		_add_box(glass, Vector3(center.x + out * 0.05, center.y, center.z), Vector3(0.12, win.y, win.x))
	else:
		_add_box(frames, Vector3(center.x, center.y, center.z + 0.03), Vector3(win.x + 0.26, win.y + 0.26, 0.14))
		_add_box(glass, Vector3(center.x, center.y, center.z + 0.07), Vector3(win.x, win.y, 0.12))


func _flush_mesh(parent: Node, node_name: String, st: SurfaceTool, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = material
	parent.add_child(mi)
	mi.owner = _root()


func _make_garage(building: Node3D, spec: Dictionary, size: Vector3, wall_color: Color, roof_color: Color) -> void:
	var gw: float = spec["garage_width"]
	var gsize := Vector3(gw, 3.2, size.z - 1.0)
	var garage := StaticBody3D.new()
	garage.name = "Garage"
	building.add_child(garage)
	garage.owner = _root()
	garage.position = Vector3(size.x * 0.5 + gw * 0.5, gsize.y * 0.5, -0.5)   # фасад гаража трохи глибше за фасад будинку
	_attach_box(garage, gsize, wall_color)
	_decor_box(garage, "Door", Vector3(gw - 1.0, 2.4, 0.12), Vector3(0.0, -gsize.y * 0.5 + 1.2, gsize.z * 0.5 + 0.06), Color(0.7, 0.7, 0.72))
	_decor_box(garage, "Roof", Vector3(gw + 0.4, 0.3, gsize.z + 0.4), Vector3(0.0, gsize.y * 0.5 + 0.15, 0.0), roof_color)


func _make_details(building: Node3D, spec: Dictionary, size: Vector3, number: String) -> void:
	var details := Node3D.new()
	details.name = "Details"
	building.add_child(details)
	details.owner = _root()
	var floor_h := size.y / float(spec["floors"])

	if spec.get("chimney", false):
		var h: float = spec.get("roof_height", 2.0)
		var cx := size.x * 0.25
		var cy := size.y + h * 0.5 + 0.6
		var cz := -size.z * 0.15
		_decor_box(details, "Chimney", Vector3(0.8, 1.8, 0.8), Vector3(cx, cy, cz), Color(0.5, 0.3, 0.25))
		_decor_box(details, "ChimneyCap", Vector3(1.04, 0.22, 1.04), Vector3(cx, cy + 0.9, cz), Color(0.4, 0.26, 0.2))

	# Балкон на другому поверсі (фасад)
	if spec["floors"] >= 2:
		var bx := _door_x(spec, size) * 0.5
		var by := floor_h - 0.05
		var bz := size.z * 0.5
		_decor_box(details, "Balcony", Vector3(2.6, 0.16, 1.1), Vector3(bx, by, bz + 0.55), Color(0.72, 0.7, 0.66))
		_decor_box(details, "BalconyRail", Vector3(2.6, 0.5, 0.08), Vector3(bx, by + 0.33, bz + 1.05), Color(0.5, 0.5, 0.52))
		for sx in [-1.0, 1.0]:
			_decor_box(details, "BalconySide_%d" % int(sx), Vector3(0.08, 0.5, 1.1),
				Vector3(bx + sx * 1.3, by + 0.33, bz + 0.55), Color(0.5, 0.5, 0.52))

	if spec.has("shop_sign"):
		var sign_y := 3.4 if size.y < 6.0 else 3.6
		var sign_pos := Vector3(-size.x * 0.17, sign_y, size.z * 0.5 + 0.1)
		_decor_box(details, "Sign", Vector3(size.x * 0.5, 0.8, 0.15), sign_pos, Color(0.15, 0.2, 0.35))
		var label := Label3D.new()
		label.name = "SignText"
		label.text = spec["shop_sign"]
		label.font_size = 64
		label.pixel_size = 0.01
		label.outline_size = 12
		details.add_child(label)
		label.owner = _root()
		label.position = sign_pos + Vector3(0.0, 0.0, 0.1)

	if spec.get("rooftop", false):
		for sx in [-1.0, 1.0]:
			_decor_box(details, "RoofUnit_%d" % int(sx), Vector3(1.8, 1.1, 1.4),
				Vector3(sx * size.x * 0.22, size.y + 0.4 + 0.55, -size.z * 0.2), Color(0.6, 0.62, 0.65))
		_decor_box(details, "RoofVent", Vector3(0.6, 0.9, 0.6), Vector3(0.0, size.y + 0.85, size.z * 0.25), Color(0.55, 0.57, 0.6))

	# Кондиціонер на глухій стіні (протилежній до гаража)
	_decor_box(details, "AC", Vector3(0.9, 0.6, 0.5), Vector3(-(size.x * 0.5 + 0.25), floor_h * 0.7, size.z * 0.15), Color(0.8, 0.8, 0.82))

	# Номер будинку над дверима (для будинків рівнів)
	if number != "":
		var plate := Label3D.new()
		plate.name = "Number"
		plate.text = number
		plate.font_size = 96
		plate.pixel_size = 0.006
		plate.outline_size = 16
		details.add_child(plate)
		plate.owner = _root()
		plate.position = Vector3(_door_x(spec, size), 3.2, size.z * 0.5 + 0.12)


# ───────────────────────────── Допоміжні функції ─────────────────────────────

func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		_materials[color] = m
	return _materials[color]


## Колізія + візуал як діти body (використовується для стін і гаража)
func _attach_box(body: StaticBody3D, size: Vector3, color: Color) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	shape.owner = _root()
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _mat(color)
	body.add_child(mesh)
	mesh.owner = _root()


## Декоративний блок без колізії
func _decor_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _mat(color)
	parent.add_child(mi)
	mi.owner = _root()
	mi.position = pos
	return mi


## Додає куб (5 граней, без низу) до SurfaceTool
func _add_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var half := size * 0.5
	for face in FACES:
		var n: Vector3 = face[0]
		var r: Vector3 = face[1]
		var u: Vector3 = face[2]
		var hn := absf(n.x) * half.x + absf(n.y) * half.y + absf(n.z) * half.z
		var hr := absf(r.x) * half.x + absf(r.y) * half.y + absf(r.z) * half.z
		var hu := absf(u.x) * half.x + absf(u.y) * half.y + absf(u.z) * half.z
		var base := center + n * hn
		var top_left := base - r * hr + u * hu
		var top_right := base + r * hr + u * hu
		var bottom_right := base + r * hr - u * hu
		var bottom_left := base - r * hr - u * hu
		st.set_normal(n)
		for v in [top_left, top_right, bottom_right, top_left, bottom_right, bottom_left]:
			st.add_vertex(v)

# ──────────────────────────── Розстановка по вулицях ────────────────────────────

func _build_buildings() -> void:
	_materials.clear()
	var city := get_parent()
	var buildings := city.get_node_or_null("Buildings") as Node3D
	if buildings == null:
		push_warning("BuildingsBuilder: спочатку у CityBuilder ввімкни Build Terrain And Roads")
		return
	for child in buildings.get_children():
		buildings.remove_child(child)
		child.free()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# Межі дворів: лінії за тротуарами кожної прямої вулиці
	var frontages := CityLayout.frontages()
	if frontages.is_empty():
		push_warning("BuildingsBuilder: немає меж дворів (перевір CityLayout.ROADS)")
		return
	var obstacles := []
	for i in frontages.size():
		frontages[i]["idx"] = i
		obstacles.append([frontages[i]["a"], frontages[i]["b"]])

	var blockers := _collect_blockers()
	var placed: Array = []
	var houses: Array = []
	_place_level_houses(buildings, rng, frontages, obstacles, blockers, placed, houses)
	var level_count := placed.size()
	for frontage in frontages:
		_fill_frontage(buildings, rng, frontage, obstacles, blockers, placed, houses)
	_build_walls(city, frontages, houses)
	get_parent().set_meta("buildings_hash", CityLayout.buildings_hash())	
	print("Buildings: %d будинків (з них %d для рівнів), %d дворів. Далі: Bake Navigation і Ctrl+S."
		% [placed.size(), level_count, houses.size()])


## Будинки рівнів: навпроти своєї точки Dest_Lx, першими
func _place_level_houses(parent: Node, rng: RandomNumberGenerator, frontages: Array,
		fences: Array, blockers: Array, placed: Array, houses: Array) -> void:
	for marker_name in CityLayout.LEVEL_HOUSES:
		var cfg: Dictionary = CityLayout.LEVEL_HOUSES[marker_name]
		var marker: Vector3 = CityLayout.MARKERS[marker_name]
		var target := Vector2(marker.x, marker.z)

		# Найближча межа дворів до точки доставки
		var best_frontage: Dictionary = {}
		var best_point := Vector2.ZERO
		var best_dist := INF
		for frontage in frontages:
			var closest := Geometry2D.get_closest_point_to_segment(target, frontage["a"], frontage["b"])
			var dist := target.distance_to(closest)
			if dist < best_dist:
				best_dist = dist
				best_point = closest
				best_frontage = frontage
		if best_frontage.is_empty():
			continue
		var to_road: Vector2 = best_frontage["to_road"]

		var type_name: String = cfg["type"]
		var spec: Dictionary = CityLayout.BUILDING_TYPES[type_name]
		var size: Vector3 = spec["size"]
		var garage_w := float(spec.get("garage_width", 0.0))
		var width := size.x + garage_w
		var setback := float(cfg.get("setback", 2.0))
		var front_offset := CityLayout.FENCE_THICKNESS * 0.5 + setback + size.z * 0.5
		var center := best_point - to_road * front_offset
		var poly := _footprint_polygon(center, to_road, width, size.z, 0.4)
		if not _fits(poly, fences, blockers, placed):
			push_warning("Будинок рівня %s накладається на щось. Подивись на нього вручну." % marker_name)
		var house := _place_at(parent, type_name, center, to_road, garage_w, rng, str(cfg.get("number", "")))
		house.set_meta("address_marker", marker_name)   # реєстр шукає будинок саме за цією міткою
		placed.append(poly)
		houses.append(_house_info(center, to_road, spec, garage_w, setback, best_frontage))


## Заповнює один відрізок межі будинками, крок за кроком уздовж нього
func _fill_frontage(parent: Node, rng: RandomNumberGenerator, frontage: Dictionary,
		fences: Array, blockers: Array, placed: Array, houses: Array) -> void:
	var a: Vector2 = frontage["a"]
	var b: Vector2 = frontage["b"]
	var to_road: Vector2 = frontage["to_road"]
	var length := a.distance_to(b)
	if length < 5.0:
		return
	var along := (b - a) / length

	var cursor := 1.0
	var guard := 0
	while cursor < length - 3.0 and guard < 300:
		guard += 1
		# Яка зона за межею (дивимось на 6 м углиб)
		var probe := a + along * minf(cursor + 4.0, length) - to_road * 6.0
		var zone := _zone_at(probe)
		if zone.is_empty() or (zone["pool"] as Dictionary).is_empty():
			cursor += 4.0
			continue
		if rng.randf() < float(zone.get("skip", 0.0)):
			cursor += rng.randf_range(6.0, 10.0)   # лишаємо пустир
			continue

		var gap: Vector2 = zone.get("gap", Vector2(2.0, 5.0))
		var setback := float(zone.get("setback", 2.0))
		var done := false
		for attempt in 4:
			var type_name := _pick_type(zone["pool"], rng)
			var spec: Dictionary = CityLayout.BUILDING_TYPES[type_name]
			var size: Vector3 = spec["size"]
			var garage_w := float(spec.get("garage_width", 0.0))
			var width := size.x + garage_w
			if cursor + width > length - 1.0:
				continue   # цей тип не влазить у залишок
			var fence_point := a + along * (cursor + width * 0.5)
			var front_offset := CityLayout.FENCE_THICKNESS * 0.5 + setback + size.z * 0.5
			var center := fence_point - to_road * front_offset
			var poly := _footprint_polygon(center, to_road, width, size.z, 0.4)
			if not _fits(poly, fences, blockers, placed):
				continue
			_place_at(parent, type_name, center, to_road, garage_w, rng)
			placed.append(poly)
			houses.append(_house_info(center, to_road, spec, garage_w, setback, frontage))
			cursor += width + rng.randf_range(gap.x, gap.y)
			done = true
			break
		if not done:
			cursor += 3.0


## Дані одного двору для побудови стін (центр футпринта, напрямок на вулицю тощо)
func _house_info(center: Vector2, front: Vector2, spec: Dictionary, garage_w: float,
		setback: float, frontage: Dictionary) -> Dictionary:
	var size: Vector3 = spec["size"]
	return {
		"center": center,
		"front": front,
		"width": size.x + garage_w,
		"depth": size.z,
		"door_x": _door_x(spec, size) - garage_w * 0.5,
		"front_offset": CityLayout.FENCE_THICKNESS * 0.5 + setback + size.z * 0.5,
		"frontage": frontage["idx"],
		"type": frontage["type"],
	}


## Ставить будинок так, щоб центр його футпринта (разом з гаражем) був у точці center, а фасад дивився в бік front
func _place_at(parent: Node, type_name: String, center: Vector2, front: Vector2,
		garage_w: float, rng: RandomNumberGenerator, number := "") -> Node3D:
	var local_x := Vector2(front.y, -front.x)
	var origin := center - local_x * (garage_w * 0.5)
	var yaw := atan2(front.x, front.y)
	return place_building(parent, type_name, Vector3(origin.x, 0.0, origin.y), yaw, rng, number)


func _pick_type(pool: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for key in pool:
		total += float(pool[key])
	var roll := rng.randf() * total
	for key in pool:
		roll -= float(pool[key])
		if roll <= 0.0:
			return key
	return pool.keys()[0]


func _zone_at(point: Vector2) -> Dictionary:
	for zone in CityLayout.ZONES:
		var rect: Rect2 = zone["rect"]
		if rect.has_point(point):
			return zone
	return {}


# ───────────────────────────── Стіни й двори ─────────────────────────────

func _build_walls(city: Node, frontages: Array, houses: Array) -> void:
	var props := city.get_node_or_null("Props") as Node3D
	if props == null:
		props = Node3D.new()
		props.name = "Props"
		city.add_child(props)
		props.owner = _root()
	if not props.is_in_group("navmesh_source"):
		props.add_to_group(&"navmesh_source", true)
	var walls := props.get_node_or_null("Fences") as Node3D
	if walls == null:
		walls = Node3D.new()
		walls.name = "Fences"
		props.add_child(walls)
		walls.owner = _root()
	for child in walls.get_children():
		walls.remove_child(child)
		child.free()

	_build_boundary_walls(walls, frontages, houses)
	for house in houses:
		_build_courtyard(walls, house)
	_build_polyline_walls(walls)
	_build_roundabout_walls(walls)


## Суцільна межа вздовж ліній дворів там, де дворів немає (парк, двір фабрики, алеї)
func _build_boundary_walls(parent: Node, frontages: Array, houses: Array) -> void:
	for frontage in frontages:
		var a: Vector2 = frontage["a"]
		var b: Vector2 = frontage["b"]
		var to_road: Vector2 = frontage["to_road"]
		var type: String = frontage["type"]
		var length := a.distance_to(b)
		if length < 0.3:
			continue
		var along := (b - a) / length
		var taken := []
		for house in houses:
			if house["frontage"] != frontage["idx"]:
				continue
			var s := clampf((house["center"] - a).dot(along), 0.0, length)
			taken.append(Vector2(s - house["width"] * 0.5, s + house["width"] * 0.5))
		# Проходи в живоплоті парку (там, де межа проходить через точку входу)
		for gate in CityLayout.PARK_GATES:
			var gp: Vector2 = gate["pos"]
			var closest_gate := Geometry2D.get_closest_point_to_segment(gp, a, b)
			if gp.distance_to(closest_gate) > 0.6:
				continue
			var gs := clampf((closest_gate - a).dot(along), 0.0, length)
			taken.append(Vector2(gs - float(gate["radius"]), gs + float(gate["radius"])))
		var free := CityLayout.subtract(0.0, length, taken)
		for i in free.size():
			var seg: Vector2 = free[i]
			if seg.y - seg.x < 0.3:
				continue
			var p0 := a + along * seg.x
			var p1 := a + along * seg.y
			_wall_segment(parent, "Wall_%d_%d" % [frontage["idx"], i], p0, p1,
				_fence_style(type, (p0 + p1) * 0.5), to_road)


## Двір одного будинку: передня стінка з хвірткою навпроти дверей, бічні та задня стінки
func _build_courtyard(parent: Node, house: Dictionary) -> void:
	var center: Vector2 = house["center"]
	var front: Vector2 = house["front"]
	var half := float(house["width"]) * 0.5
	var local_x := Vector2(front.y, -front.x)
	var front_center := center + front * float(house["front_offset"])
	var back := center - front * (float(house["depth"]) * 0.5 + BACK_MARGIN)
	var style := _fence_style(str(house["type"]), center)
	var edge_a := front_center - local_x * half
	var edge_b := front_center + local_x * half
	var gate := front_center + local_x * float(house["door_x"])
	var gate_lo := gate - local_x * (GATE_WIDTH * 0.5)
	var gate_hi := gate + local_x * (GATE_WIDTH * 0.5)

	_wall_segment(parent, "Yard_%d_FrontL" % _serial, edge_a, gate_lo, style)
	_wall_segment(parent, "Yard_%d_FrontR" % _serial, gate_hi, edge_b, style)
	_wall_segment(parent, "Yard_%d_SideL" % _serial, edge_a, back - local_x * half, style)
	_wall_segment(parent, "Yard_%d_SideR" % _serial, edge_b, back + local_x * half, style)
	_wall_segment(parent, "Yard_%d_Back" % _serial, back - local_x * half, back + local_x * half, style)
	_serial += 1


## Стінка довільної довжини між двома точками (x, z); to_road — напрямок на вулицю
func _wall_segment(parent: Node, node_name: String, p0: Vector2, p1: Vector2, style: Dictionary,
		to_road := Vector2.ZERO) -> void:
	var length := p0.distance_to(p1)
	if length < 0.3:
		return
	var mid := (p0 + p1) * 0.5
	var height: float = style["height"]
	var wall := _solid_block(parent, node_name, Vector3(CityLayout.FENCE_THICKNESS, height, length + 0.1),
		Vector3(mid.x, height * 0.5, mid.y), style["color"], atan2(p1.x - p0.x, p1.y - p0.y))
	if to_road != Vector2.ZERO:
		wall.set_meta("to_road", to_road)


func _solid_block(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color,
		rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	parent.add_child(body)
	body.owner = _root()
	body.position = pos
	body.rotation.y = rot_y
	_attach_box(body, size, color)
	return body


func _fence_style(road_type: String, center: Vector2) -> Dictionary:
	for zone in CityLayout.FENCE_ZONES:
		var rect: Rect2 = zone["rect"]
		if rect.grow(1.0).has_point(center):
			return CityLayout.FENCE_STYLES[zone["style"]]
	if road_type == "alley":
		return CityLayout.FENCE_STYLES["wall"]
	return CityLayout.FENCE_STYLES["picket"]


## Огорожі вздовж звивистої Eye St. (без дворів)
func _build_polyline_walls(parent: Node) -> void:
	var footprints := _footprints()
	for road in CityLayout.ROADS:
		if not road.has("points"):
			continue
		var points: Array = road["points"]
		var type: String = road["type"]
		var t := CityLayout.FENCE_THICKNESS
		var d := CityLayout.carriageway(type) * 0.5 + t * 0.5
		var style: Dictionary = CityLayout.FENCE_STYLES[road.get("fence", "picket")]
		for side in [-1.0, 1.0]:
			# Зміщена ламана з «міттер»-стиками: огорожа суцільна на поворотах
			var offset_points: Array = []
			for i in points.size():
				var p: Vector2 = points[i]
				var normal := Vector2.ZERO
				var offset_len := d
				if i == 0:
					normal = _segment_normal(p, points[1])
				elif i == points.size() - 1:
					normal = _segment_normal(points[i - 1], p)
				else:
					var n_prev := _segment_normal(points[i - 1], p)
					var n_next := _segment_normal(p, points[i + 1])
					normal = (n_prev + n_next).normalized()
					offset_len = d / maxf(normal.dot(n_prev), 0.5)
				offset_points.append(p + normal * side * offset_len)
			var index := 0
			for i in range(offset_points.size() - 1):
				# Відрізаємо частини, що заходять у тротуари/дороги сусідніх вулиць
				var pieces: Array = [[offset_points[i], offset_points[i + 1]]]
				for rect in footprints:
					var next_pieces: Array = []
					for piece in pieces:
						next_pieces.append_array(_clip_outside(piece[0], piece[1], rect))
					pieces = next_pieces
				for piece in pieces:
					var piece_dir: Vector2 = (piece[1] - piece[0]).normalized()
					var to_road: Vector2 = -side * Vector2(-piece_dir.y, piece_dir.x)
					_wall_segment(parent, "EyeSt_Wall_%d_%d" % [int(side), index], piece[0], piece[1], style, to_road)
					index += 1


## Дуги навколо кільця закривають кути між межами Beak і DuckFeet
func _build_roundabout_walls(parent: Node) -> void:
	for roundabout in CityLayout.ROUNDABOUTS:
		var c: Vector2 = roundabout["pos"]
		var r: float = float(roundabout["radius"]) + 0.5
		var t := CityLayout.FENCE_THICKNESS
		var road_z := {}
		var road_x := {}
		for road in CityLayout.ROADS:
			if road.has("points"):
				continue
			if road["axis"] == "z" and is_equal_approx(float(road["pos"]), c.x):
				road_z = road
			elif road["axis"] == "x" and is_equal_approx(float(road["pos"]), c.y):
				road_x = road
		if road_z.is_empty() or road_x.is_empty():
			continue
		var dz := CityLayout.carriageway(road_z["type"]) * 0.5 + CityLayout.sidewalk_width(road_z["type"]) + t * 0.5
		var dx := CityLayout.carriageway(road_x["type"]) * 0.5 + CityLayout.sidewalk_width(road_x["type"]) + t * 0.5
		var style: Dictionary = CityLayout.FENCE_STYLES["picket"]
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a1 := atan2(sz * sqrt(r * r - dz * dz), sx * dz)
				var a2 := atan2(sz * dx, sx * sqrt(r * r - dx * dx))
				var diff := wrapf(a2 - a1, -PI, PI)
				var steps := maxi(2, ceili(absf(diff) / deg_to_rad(10.0)))
				var prev := c + Vector2(cos(a1), sin(a1)) * r
				for i in range(1, steps + 1):
					var angle := a1 + diff * float(i) / float(steps)
					var cur := c + Vector2(cos(angle), sin(angle)) * r
					_wall_segment(parent, "Roundabout_Wall_%d_%d_%d" % [int(sx), int(sz), i], prev, cur, style)
					prev = cur


## Прямокутники, які займає кожна пряма вулиця разом із тротуарами
func _footprints() -> Array:
	var rects := []
	for road in CityLayout.ROADS:
		if road.has("points"):
			continue
		var type: String = road["type"]
		var half := CityLayout.carriageway(type) * 0.5 + CityLayout.sidewalk_width(type)
		var pos: float = road["pos"]
		var a: float = road.get("sw_from", road["from"])
		var b: float = road.get("sw_to", road["to"])
		if road["axis"] == "x":
			rects.append(Rect2(a, pos - half, b - a, half * 2.0))
		else:
			rects.append(Rect2(pos - half, a, half * 2.0, b - a))
	return rects


func _segment_normal(a: Vector2, b: Vector2) -> Vector2:
	var dir := (b - a).normalized()
	return Vector2(-dir.y, dir.x)


## Частини відрізка [a, b], що ЗНАХОДЯТЬСЯ ПОЗА rect (алгоритм Ліанга-Барскі)
func _clip_outside(a: Vector2, b: Vector2, rect: Rect2) -> Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - rect.position.x, rect.end.x - a.x, a.y - rect.position.y, rect.end.y - a.y]
	for i in 4:
		if is_zero_approx(p[i]):
			if q[i] < 0.0:
				return [[a, b]]
		else:
			var r: float = q[i] / p[i]
			if p[i] < 0.0:
				if r > t1:
					return [[a, b]]
				t0 = maxf(t0, r)
			else:
				if r < t0:
					return [[a, b]]
				t1 = minf(t1, r)
	if t0 >= t1:
		return [[a, b]]
	var result := []
	if t0 > 0.0:
		result.append([a, a + d * t0])
	if t1 < 1.0:
		result.append([a + d * t1, b])
	return result


# ───────────────────────────── Перевірка накладань ─────────────────────────────

func _footprint_polygon(center: Vector2, front: Vector2, width: float, depth: float, margin: float) -> PackedVector2Array:
	var lx := Vector2(front.y, -front.x) * (width * 0.5 + margin)
	var lz := front * (depth * 0.5 + margin)
	return PackedVector2Array([center - lx - lz, center + lx - lz, center + lx + lz, center - lx + lz])


func _fits(poly: PackedVector2Array, fences: Array, blockers: Array, placed: Array) -> bool:
	var inside := CityLayout.EXTENT.grow(-1.0)
	for p in poly:
		if not inside.has_point(p):
			return false
	for fence in fences:
		if _segment_hits_polygon(fence[0], fence[1], poly):
			return false
	for other in placed:
		if not Geometry2D.intersect_polygons(poly, other).is_empty():
			return false
	for blocker in blockers:
		if not Geometry2D.intersect_polygons(poly, blocker).is_empty():
			return false
	return true


func _segment_hits_polygon(a: Vector2, b: Vector2, poly: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(a, poly) or Geometry2D.is_point_in_polygon(b, poly):
		return true
	for i in poly.size():
		if Geometry2D.segment_intersects_segment(a, b, poly[i], poly[(i + 1) % poly.size()]) != null:
			return true
	return false





## Усе, на що будинок налазити не може: дороги з тротуарами, кільце, Eye St. і зарезервовані зони
func _collect_blockers() -> Array:
	var blockers := []
	for road in CityLayout.ROADS:
		if road.has("points"):
			var points: Array = road["points"]
			var width := CityLayout.carriageway(road["type"]) + 1.0
			for i in range(points.size() - 1):
				blockers.append(_segment_polygon(points[i], points[i + 1], width))
			continue
		var type: String = road["type"]
		var half := CityLayout.carriageway(type) * 0.5 + CityLayout.sidewalk_width(type)
		var pos: float = road["pos"]
		var a: float = road.get("sw_from", road["from"])
		var b: float = road.get("sw_to", road["to"])
		if road["axis"] == "x":
			blockers.append(_rect_polygon(Rect2(a, pos - half, b - a, half * 2.0)))
		else:
			blockers.append(_rect_polygon(Rect2(pos - half, a, half * 2.0, b - a)))
	for roundabout in CityLayout.ROUNDABOUTS:
		var c: Vector2 = roundabout["pos"]
		var r: float = float(roundabout["radius"]) + 1.5
		var circle := PackedVector2Array()
		for i in 24:
			var angle := TAU * float(i) / 24.0
			circle.append(c + Vector2(cos(angle), sin(angle)) * r)
		blockers.append(circle)
	for zone in CityLayout.ZONES:
		if (zone["pool"] as Dictionary).is_empty():
			blockers.append(_rect_polygon(zone["rect"]))
	return blockers


func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _segment_polygon(p0: Vector2, p1: Vector2, width: float) -> PackedVector2Array:
	var dir := (p1 - p0).normalized()
	var n := Vector2(-dir.y, dir.x) * width * 0.5
	return PackedVector2Array([p0 + n, p1 + n, p1 - n, p0 - n])
