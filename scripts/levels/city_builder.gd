@tool
extends Node3D

## Будує Terrain, Roads (вулиці, тротуари, шосе, кільце, звивисту Eye St.) і SpawnPoints з CityLayout.
## Цей вузол має бути прямою дитиною кореня City; працювати з ним треба у city.tscn.
const NAVMESH_PATH := "res://scenes/city/city_navmesh.res"

const C_GRASS := Color(0.42, 0.62, 0.35)
const C_ASPHALT := Color(0.2, 0.2, 0.22)
const C_SIDEWALK := Color(0.65, 0.64, 0.6)
const C_MEDIAN := Color(0.4, 0.58, 0.36)
const C_WHITE := Color(0.95, 0.95, 0.95)
const C_YELLOW := Color(0.95, 0.8, 0.2)
const MARKING_Y := 0.07

@export var build_terrain_and_roads := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_all()
		build_terrain_and_roads = false

@export var bake_navigation := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_bake()
		bake_navigation = false
		
var _materials := {}
var _marking_tools := {}


func _root() -> Node:
	return get_tree().edited_scene_root


# ─────────────────────────────── Головне ───────────────────────────────

func _build_all() -> void:
	_materials.clear()
	_marking_tools.clear()

	for container_name in ["Terrain", "Roads", "Buildings", "Props"]:
		_container(container_name, true)
	for container_name in ["Signs", "SpawnPoints", "Skyline"]:
		_container(container_name, false)

	_build_terrain()
	_build_skyline()
	_build_roads()
	_build_markers()
	_build_navigation_region()
	get_parent().set_meta("roads_hash", CityLayout.roads_hash())
	print("City: Terrain і Roads готові. Далі: Build Buildings → Build Props → Bake Navigation.")


func _build_terrain() -> void:
	var terrain := _container("Terrain", true)
	_clear_children(terrain)
	var size := CityLayout.GROUND_SIZE
	_block(terrain, "Ground", Vector3(size, 1.0, size), Vector3(0.0, -0.5, 0.0), C_GRASS)

	# Невидимі стіни навколо міста, щоб не виходити у порожнечу
	var edge := CityLayout.EXTENT.grow(CityLayout.BOUNDARY_MARGIN)
	var t := 1.0
	var h := 20.0
	var c := edge.get_center()
	_wall(terrain, "Boundary_N", Vector3(edge.size.x + 2.0 * t, h, t), Vector3(c.x, h * 0.5, edge.position.y - t * 0.5))
	_wall(terrain, "Boundary_S", Vector3(edge.size.x + 2.0 * t, h, t), Vector3(c.x, h * 0.5, edge.end.y + t * 0.5))
	_wall(terrain, "Boundary_W", Vector3(t, h, edge.size.y), Vector3(edge.position.x - t * 0.5, h * 0.5, c.y))
	_wall(terrain, "Boundary_E", Vector3(t, h, edge.size.y), Vector3(edge.end.x + t * 0.5, h * 0.5, c.y))


## Далекі квартали за межами міста: заповнюють горизонт, щоб не було видно краю платформи
func _build_skyline() -> void:
	var skyline := _container("Skyline", false)
	_clear_children(skyline)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var half := CityLayout.GROUND_SIZE * 0.5 - 10.0
	var near := CityLayout.EXTENT.size.x * 0.5 + 16.0
	var colors := [Color(0.35, 0.38, 0.45), Color(0.3, 0.33, 0.4), Color(0.4, 0.42, 0.48), Color(0.28, 0.31, 0.38)]
	var index := 0
	for axis in ["x", "z"]:
		for dir in [-1.0, 1.0]:
			var t := -half + rng.randf_range(0.0, 18.0)
			while t < half:
				var depth := rng.randf_range(near, half - 6.0)
				var pos := Vector3(t, 0.0, dir * depth) if axis == "x" else Vector3(dir * depth, 0.0, t)
				var w := rng.randf_range(12.0, 26.0)
				var d := rng.randf_range(12.0, 26.0)
				var h := rng.randf_range(14.0, 56.0)
				if rng.randf() < 0.14:
					h = rng.randf_range(58.0, 96.0)   # окремі високі вежі
				var c: Color = colors[rng.randi() % colors.size()]
				_skyline_block(skyline, "Block_%d" % index, Vector3(w, h, d), Vector3(pos.x, h * 0.5, pos.z), c)
				_skyline_block(skyline, "Roof_%d" % index, Vector3(w * 1.04, 0.7, d * 1.04),
					Vector3(pos.x, h + 0.35, pos.z), c.darkened(0.28))
				if rng.randf() < 0.4:
					var h2 := rng.randf_range(8.0, 22.0)
					_skyline_block(skyline, "Top_%d" % index, Vector3(w * 0.5, h2, d * 0.5),
						Vector3(pos.x, h + 0.7 + h2 * 0.5, pos.z), c.darkened(0.12))
				index += 1
				t += rng.randf_range(16.0, 30.0)
	print("City: далекий горизонт: %d кварталів." % index)


func _skyline_block(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.owner = _root()
	mi.position = pos


func _build_roads() -> void:
	var roads := _container("Roads", true)
	_clear_children(roads)
	for road in CityLayout.ROADS:
		if road.has("points"):
			_build_polyline_road(roads, road)
		else:
			_build_axis_road(roads, road)
	for roundabout in CityLayout.ROUNDABOUTS:
		_build_roundabout(roads, roundabout)
	_build_crosswalks(roads)
	_flush_markings(roads)


# ───────────────────────────── Прямі вулиці ─────────────────────────────

func _build_axis_road(parent: Node, road: Dictionary) -> void:
	var type: String = road["type"]
	var axis: String = road["axis"]
	var pos: float = road["pos"]
	var a: float = road["from"]
	var b: float = road["to"]
	var sa: float = road.get("sw_from", a)
	var sb: float = road.get("sw_to", b)
	var cw := CityLayout.carriageway(type)
	var sw := CityLayout.sidewalk_width(type)
	var median: float = CityLayout.ROAD_TYPES[type]["median"]
	var color: Color = CityLayout.ROAD_TYPES[type]["color"]
	var id := _id(road)

	# Проїзна частина (розрізана там, де її перекриває раніше намальована вулиця чи кільце —
	# інакше два асфальтові блоки лягають в одну площину і мерехтять)
	var cw_free := CityLayout.subtract(a, b, _carriageway_cuts(road, _road_index(road), cw))
	for i in cw_free.size():
		var seg: Vector2 = cw_free[i]
		_slab(parent, "%s_Road_%d" % [id, i], axis, (seg.x + seg.y) * 0.5, pos, seg.y - seg.x, cw, CityLayout.ROAD_HEIGHT, color)

	# Тротуари: дві смуги. Кожна переривається лише там, де інша вулиця справді заходить у цю смугу
	if sw > 0.0:
		var strips := [
			[pos - cw * 0.5 - sw, pos - cw * 0.5, pos - cw * 0.5 - sw * 0.5, "L"],
			[pos + cw * 0.5, pos + cw * 0.5 + sw, pos + cw * 0.5 + sw * 0.5, "R"],
		]
		for strip in strips:
			var free := CityLayout.subtract(sa, sb, CityLayout.cuts_in_band(road, strip[0], strip[1], 0.0))
			for i in free.size():
				var seg: Vector2 = free[i]
				_slab(parent, "%s_Sidewalk_%s_%d" % [id, strip[3], i], axis,
					(seg.x + seg.y) * 0.5, strip[2], seg.y - seg.x, sw, CityLayout.CURB_HEIGHT, C_SIDEWALK)

	# Розділювач (шосе)
	if median > 0.0:
		var m_free := CityLayout.subtract(a, b, CityLayout.cuts_in_band(road, pos - median * 0.5, pos + median * 0.5, 0.0))
		for i in m_free.size():
			var m_seg: Vector2 = m_free[i]
			_slab(parent, "%s_Median_%d" % [id, i], axis, (m_seg.x + m_seg.y) * 0.5, pos,
				m_seg.y - m_seg.x, median, CityLayout.CURB_HEIGHT, C_MEDIAN)

	# Розмітка: шосе має білі лінії між смугами, місцева вулиця жовту осьову
	var lines: Array = []
	match type:
		"highway":
			var lane: float = CityLayout.ROAD_TYPES[type]["lane_width"]
			lines = [[median * 0.5 + lane, C_WHITE], [-(median * 0.5 + lane), C_WHITE]]
		"local":
			lines = [[0.0, C_YELLOW]]
	for line in lines:
		var offset: float = line[0]
		var mark_free := CityLayout.subtract(a, b, CityLayout.cuts_in_band(road, pos + offset - 0.1, pos + offset + 0.1, 1.5))
		for mark_seg in mark_free:
			var d: float = mark_seg.x + 1.0
			while d + 2.0 <= mark_seg.y - 0.5:
				var along := d + 1.0
				if axis == "x":
					_add_quad(line[1], Vector3(along, MARKING_Y, pos + offset), 2.0, 0.2)
				else:
					_add_quad(line[1], Vector3(pos + offset, MARKING_Y, along), 0.2, 2.0)
				d += 6.0





# ─────────────────────── Звивиста вулиця й кільце ───────────────────────

func _build_polyline_road(parent: Node, road: Dictionary) -> void:
	var type: String = road["type"]
	var width := CityLayout.carriageway(type)
	var color: Color = CityLayout.ROAD_TYPES[type]["color"]
	var height := CityLayout.ROAD_HEIGHT + 0.01   # на 1 см вище за звичайний асфальт, щоб не мерехтіло на стику
	var joint_h := height + 0.03                  # круглі стики ще трохи вище — перекривають клини сегментів
	var id := _id(road)
	var points: Array = road["points"]

	for i in range(1, points.size() - 1):
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[i + 1]
		var length := p0.distance_to(p1)
		if length < 0.1:
			continue
		var mid := (p0 + p1) * 0.5
		var angle := atan2(p1.x - p0.x, p1.y - p0.y)   # довга вісь блока (локальний Z) вздовж відрізка
		_block(parent, "%s_Seg_%d" % [id, i], Vector3(width, height, length),
			Vector3(mid.x, height * 0.5, mid.y), color, angle)

	# Круглі стики закривають клини на поворотах і заокруглюють кінці
	for i in points.size():
		var p: Vector2 = points[i]
		_disc(parent, "%s_Joint_%d" % [id, i], width * 0.5, joint_h, Vector3(p.x, joint_h * 0.5, p.y), color)


func _build_roundabout(parent: Node, roundabout: Dictionary) -> void:
	var c: Vector2 = roundabout["pos"]
	var radius: float = roundabout["radius"]
	var island: float = roundabout["island"]
	var h := CityLayout.ROAD_HEIGHT + 0.03
	_disc(parent, "Roundabout_Road", radius, h, Vector3(c.x, h * 0.5, c.y), C_ASPHALT)
	_disc(parent, "Roundabout_Island", island, 0.3, Vector3(c.x, 0.15, c.y), C_MEDIAN)


# ───────────────────────────── Маркери й навмеш ─────────────────────────────

func _build_markers() -> void:
	var spawn_points := _container("SpawnPoints", false)
	_clear_children(spawn_points)
	for marker_name in CityLayout.MARKERS:
		var marker := Marker3D.new()
		marker.name = marker_name
		spawn_points.add_child(marker)
		marker.owner = _root()
		marker.position = CityLayout.MARKERS[marker_name]
		marker.rotation_degrees.y = float(CityLayout.MARKER_YAW_DEG.get(marker_name, 0.0))


func _build_navigation_region() -> void:
	var city := get_parent()
	var region := city.get_node_or_null("Navigation") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "Navigation"
		city.add_child(region)
		region.owner = _root()

	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"navmesh_source"
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_height = 0.6
	nm.agent_radius = 0.25
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 45.0
	var edge := CityLayout.EXTENT.grow(CityLayout.BOUNDARY_MARGIN)
	nm.filter_baking_aabb = AABB(Vector3(edge.position.x, -2.0, edge.position.y), Vector3(edge.size.x, 40.0, edge.size.y))
	region.navigation_mesh = nm


func _bake() -> void:
	var region := get_parent().get_node_or_null("Navigation") as NavigationRegion3D
	if region == null or region.navigation_mesh == null:
		push_warning("CityBuilder: спочатку ввімкни Build Terrain And Roads")
		return
	var nm := region.navigation_mesh

	print("City: збираю геометрію для навмеша...")
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, region)
	if not source.has_data():
		push_error("City: у групі 'navmesh_source' немає геометрії. Перевір (вкладка Node → Groups), що Terrain, Roads, Buildings, Props, Landmarks мають групу navmesh_source.")
		return
	print("City: знайдено геометрії: %d вершин. Випікаю (кілька секунд)..." % floori(source.get_vertices().size() / 3.0))

	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	var polygons := nm.get_polygon_count()
	if polygons == 0:
		push_error("City: навмеш випікся порожнім (0 полігонів). Перевір налаштування Navigation Mesh: Agent Radius 0.25, Height 0.6, Max Climb 0.25 і filter_baking_aabb.")
		return

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for v in nm.get_vertices():
		min_v = min_v.min(v)
		max_v = max_v.max(v)
	print("City: навмеш готовий: %d полігонів, межі x %.0f…%.0f, z %.0f…%.0f." % [
		polygons, min_v.x, max_v.x, min_v.z, max_v.z])

	# Зберігаємо окремим файлом, щоб city.tscn лишався легким
	ResourceSaver.save(nm, NAVMESH_PATH)
	region.navigation_mesh = ResourceLoader.load(NAVMESH_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	print("City: навмеш збережено. Тепер Ctrl+S на сцені.")

# ───────────────────────── Допоміжні будівельні функції ─────────────────────────

func _id(road: Dictionary) -> String:
	return str(road["name"]).replace(".", "").replace(" ", "_").replace("/", "_")


func _road_index(road: Dictionary) -> int:
	for i in CityLayout.ROADS.size():
		if CityLayout.ROADS[i]["name"] == road["name"]:
			return i
	return -1


## Найменший індекс прямої вулиці, що проходить крізь кільце (вона «володіє» диском)
func _roundabout_owner_index(roundabout: Dictionary) -> int:
	var c: Vector2 = roundabout["pos"]
	var best := 9999
	for i in CityLayout.ROADS.size():
		var road: Dictionary = CityLayout.ROADS[i]
		if road.has("points"):
			continue
		if road["axis"] == "z" and is_equal_approx(float(road["pos"]), c.x):
			best = mini(best, i)
		elif road["axis"] == "x" and is_equal_approx(float(road["pos"]), c.y):
			best = mini(best, i)
	return best


## Розрізи проїзної частини: раніше намальовані перпендикулярні вулиці та кільце.
## Так дороги не лягають одна на одну в перехрестях (немає z-fighting).
func _carriageway_cuts(road: Dictionary, index: int, cw: float) -> Array:
	var cuts := []
	if index < 0:
		return cuts
	var axis: String = road["axis"]
	for i in index:
		var other: Dictionary = CityLayout.ROADS[i]
		if other.has("points") or other["axis"] == axis:
			continue
		var opos: float = float(other["pos"])
		if opos < float(road["from"]) - 0.01 or opos > float(road["to"]) + 0.01:
			continue
		if not (float(other["from"]) < float(road["pos"]) + cw * 0.5 - 0.01
				and float(other["to"]) > float(road["pos"]) - cw * 0.5 + 0.01):
			continue
		var half := CityLayout.carriageway(other["type"]) * 0.5
		cuts.append(Vector2(opos - half, opos + half))
	for roundabout in CityLayout.ROUNDABOUTS:
		if index <= _roundabout_owner_index(roundabout):
			continue
		var c: Vector2 = roundabout["pos"]
		var radius: float = float(roundabout["radius"]) - 1.0
		var along := c.x if axis == "x" else c.y
		var across := c.y if axis == "x" else c.x
		var lo := float(road["pos"]) - cw * 0.5
		var hi := float(road["pos"]) + cw * 0.5
		var dist := 0.0
		if across < lo:
			dist = lo - across
		elif across > hi:
			dist = across - hi
		if dist < radius:
			var chord := sqrt(radius * radius - dist * dist)
			cuts.append(Vector2(along - chord, along + chord))
	return cuts


## Пішохідні переходи (зебри) на підходах до кожного перехрестя з тротуарами
func _build_crosswalks(_parent: Node) -> void:
	for road in CityLayout.ROADS:
		if road.has("points") or CityLayout.sidewalk_width(road["type"]) <= 0.0:
			continue
		var axis: String = road["axis"]
		var pos: float = float(road["pos"])
		var cw := CityLayout.carriageway(road["type"])
		var median: float = CityLayout.ROAD_TYPES[road["type"]]["median"]
		for other in CityLayout.ROADS:
			if other.has("points") or other["axis"] == axis:
				continue
			if CityLayout.sidewalk_width(other["type"]) <= 0.0:
				continue
			if str(other["name"]).begins_with(str(road["name"])) or str(road["name"]).begins_with(str(other["name"])):
				continue   # дві частини однієї вулиці («Г»-поворот)
			if float(other["pos"]) < float(road["from"]) - 0.01 or float(other["pos"]) > float(road["to"]) + 0.01:
				continue
			if pos < float(other["from"]) - 0.01 or pos > float(other["to"]) + 0.01:
				continue
			var inset := CityLayout.carriageway(other["type"]) * 0.5 + CityLayout.sidewalk_width(other["type"]) + 2.0
			for side in [-1.0, 1.0]:
				var along: float = float(other["pos"]) + side * inset
				var xz := Vector2(along, pos) if axis == "x" else Vector2(pos, along)
				if _near_signal_crossing(xz) or _near_baked_roundabout(xz):
					continue
				_zebra(axis, pos, along, cw, median)
	# Підходи до кільця
	for roundabout in CityLayout.ROUNDABOUTS:
		var c: Vector2 = roundabout["pos"]
		var r: float = float(roundabout["radius"])
		for road in CityLayout.ROADS:
			if road.has("points") or CityLayout.sidewalk_width(road["type"]) <= 0.0:
				continue
			var axis: String = road["axis"]
			var pos: float = float(road["pos"])
			var cw := CityLayout.carriageway(road["type"])
			var median: float = CityLayout.ROAD_TYPES[road["type"]]["median"]
			var across := c.y if axis == "x" else c.x
			if absf(across - pos) > cw * 0.5:
				continue
			var center_along := c.x if axis == "x" else c.y
			for side in [-1.0, 1.0]:
				_zebra(axis, pos, center_along + side * (r + 3.0), cw, median)


## Зебра на дорозі: смуги вздовж руху, розставлені впоперек (оминаючи розділювач)
func _zebra(axis: String, pos: float, along: float, cw: float, median: float) -> void:
	var stripe := 0.5
	var step := 1.05
	var width := 4.0
	var half_lane := (cw - median) * 0.5
	var count := maxi(1, int((half_lane - stripe) / step) + 1)
	for side in [-1.0, 1.0]:
		for i in count:
			var d := median * 0.5 + stripe * 0.5 + float(i) * step
			if d + stripe * 0.5 > median * 0.5 + half_lane:
				break
			if axis == "x":
				_add_quad(C_WHITE, Vector3(along, MARKING_Y, pos + side * d), width, stripe)
			else:
				_add_quad(C_WHITE, Vector3(pos + side * d, MARKING_Y, along), stripe, width)


## Чи близько до світлофорного переходу (щоб не малювати зебру поверх його розмітки)
func _near_signal_crossing(point: Vector2) -> bool:
	for c in CityLayout.CROSSINGS:
		if point.distance_to(Vector2(c["road_x"], c["z"])) < 6.0:
			return true
	return false


func _near_baked_roundabout(point: Vector2) -> bool:
	for roundabout in CityLayout.ROUNDABOUTS:
		if point.distance_to(roundabout["pos"]) < float(roundabout["radius"]) + 6.0:
			return true
	return false


func _container(container_name: String, in_navmesh: bool) -> Node3D:
	var city := get_parent()
	var node := city.get_node_or_null(container_name) as Node3D
	if node == null:
		node = Node3D.new()
		node.name = container_name
		city.add_child(node)
		node.owner = _root()
	if in_navmesh:
		node.add_to_group(&"navmesh_source", true)   # persistent: група збережеться у сцені
	return node


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


func _mat(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		_materials[color] = m
	return _materials[color]


func _slab(parent: Node, node_name: String, axis: String, along: float, across: float,
		length: float, width: float, height: float, color: Color) -> StaticBody3D:
	if length <= 0.01:
		return null
	if axis == "x":
		return _block(parent, node_name, Vector3(length, height, width), Vector3(along, height * 0.5, across), color)
	return _block(parent, node_name, Vector3(width, height, length), Vector3(across, height * 0.5, along), color)


func _make_body(parent: Node, node_name: String, pos: Vector3, rot_y: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	parent.add_child(body)
	body.owner = _root()
	body.position = pos
	body.rotation.y = rot_y
	return body


func _attach(body: StaticBody3D, shape: Shape3D, mesh: Mesh, color: Color) -> void:
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	body.add_child(collision)
	collision.owner = _root()
	if mesh != null:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Mesh"
		mesh_instance.mesh = mesh
		mesh_instance.material_override = _mat(color)
		body.add_child(mesh_instance)
		mesh_instance.owner = _root()


## Блок із візуалом і колізією (StaticBody3D, шар World)
func _block(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> StaticBody3D:
	var body := _make_body(parent, node_name, pos, rot_y)
	var shape := BoxShape3D.new()
	shape.size = size
	var mesh := BoxMesh.new()
	mesh.size = size
	_attach(body, shape, mesh, color)
	return body


## Низький циліндр (диск): стики звивистої вулиці, кільце
func _disc(parent: Node, node_name: String, radius: float, height: float, pos: Vector3, color: Color) -> void:
	var body := _make_body(parent, node_name, pos, 0.0)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 1
	_attach(body, shape, mesh, color)


## Невидима стіна (тільки колізія)
func _wall(parent: Node, node_name: String, size: Vector3, pos: Vector3) -> void:
	var body := _make_body(parent, node_name, pos, 0.0)
	var shape := BoxShape3D.new()
	shape.size = size
	_attach(body, shape, null, Color.WHITE)


## Плоский прямокутник розмітки. Усі однокольорові збираються в один меш (SurfaceTool), це дуже дешево
func _add_quad(color: Color, center: Vector3, size_x: float, size_z: float) -> void:
	if not _marking_tools.has(color):
		var new_tool := SurfaceTool.new()
		new_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_marking_tools[color] = new_tool
	var st: SurfaceTool = _marking_tools[color]
	var x0 := center.x - size_x * 0.5
	var x1 := center.x + size_x * 0.5
	var z0 := center.z - size_z * 0.5
	var z1 := center.z + size_z * 0.5
	var y := center.y
	st.set_normal(Vector3.UP)
	for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1),
			Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		st.add_vertex(v)


func _flush_markings(parent: Node) -> void:
	for color in _marking_tools:
		var st: SurfaceTool = _marking_tools[color]
		var mi := MeshInstance3D.new()
		mi.name = "Markings_" + color.to_html(false)
		mi.mesh = st.commit()
		mi.material_override = _mat(color)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.owner = _root()
	_marking_tools.clear()
