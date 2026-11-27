@tool
extends Node3D

## Орієнтири міста: Duck Factory, парк, вивіски вулиць.
## Цей вузол має бути прямою дитиною кореня City (поряд із CityBuilder).
const C_FACTORY := Color(0.95, 0.8, 0.2)
const C_DARK := Color(0.2, 0.2, 0.24)
const C_METAL := Color(0.55, 0.57, 0.6)
const C_DUCK := Color(1.0, 0.85, 0.15)
const C_ORANGE := Color(1.0, 0.5, 0.1)
const C_STONE := Color(0.75, 0.75, 0.78)
const C_PATH := Color(0.8, 0.75, 0.6)
const C_WATER := Color(0.3, 0.55, 0.8)
const C_WOOD := Color(0.5, 0.32, 0.18)
const HIDDEN_SIGN_PREFIXES := ["Street ", "West Exit", "Level 5"]   ## Для цих вулиць таблички не робимо
const LAMP_SPACING := 24.0
const CAR_COLORS := [
	Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.9, 0.9, 0.9),
	Color(0.15, 0.15, 0.18), Color(0.2, 0.6, 0.35), Color(0.9, 0.7, 0.2),
]
@export var seed_value := 5

@export var build_factory := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_factory()
		build_factory = false
@export var build_props := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_props()
		build_props = false

@export var build_level5_setup := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_level5_setup()
		build_level5_setup = false

@export var build_park := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_park()
		build_park = false

@export var build_fillers := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_fillers()
		build_fillers = false

@export var build_street_signs := false:
	set(value):
		if value and Engine.is_editor_hint() and is_inside_tree():
			_build_street_signs()
		build_street_signs = false

var _materials := {}


func _root() -> Node:
	return get_tree().edited_scene_root


# ═════════════════════════════════ DUCK FACTORY ═════════════════════════════════

func _build_factory() -> void:
	_materials.clear()
	var landmarks := _container("Landmarks", true)
	var f := _fresh_child(landmarks, "DuckFactory")
	# Початок вузла: центр підлоги головного цеху. Фасад на +Z (дивиться на Feathers St.).
	# Двір між цехом і парканом: local z від +6 до +14.4. Паркан Feathers на local z = 14.375, Street A на local x = 11.875.
	f.position = Vector3(37.0, 0.0, -28.5)

	# Цех
	_box(f, "Hall", Vector3(20, 8, 12), Vector3(0, 4, 0), C_FACTORY, Vector3.ZERO, true)
	_box(f, "Base", Vector3(20.2, 0.8, 12.2), Vector3(0, 0.4, 0), C_DARK)
	_box(f, "Roof", Vector3(20.8, 0.4, 12.8), Vector3(0, 8.2, 0), C_DARK)

	# Вивіска й слоган
	_box(f, "TitleBanner", Vector3(16, 2.2, 0.2), Vector3(0, 6.75, 6.1), Color(0.12, 0.15, 0.3))
	_label(f, "Title", "DUCK FACTORY", Vector3(0, 6.8, 6.25), 0.0, 150, 0.011, C_DUCK, 10)
	_box(f, "SloganBanner", Vector3(15, 1.0, 0.15), Vector3(0, 5.0, 6.08), Color(0.96, 0.96, 0.94))
	_label(f, "Slogan", "WE MAKE DUCKS. YOU DELIVER THEM.", Vector3(0, 5.0, 6.18), 0.0, 64, 0.009, C_DARK, 0)

	# Двері: головні й вантажні (на платформі)
	_box(f, "MainDoor", Vector3(5.0, 4.2, 0.15), Vector3(-4.0, 2.1, 6.07), C_DARK)
	_box(f, "DockPlatform", Vector3(9.0, 1.0, 2.2), Vector3(6.5, 0.5, 7.1), C_METAL)
	for i in 2:
		_box(f, "DockDoor_%d" % i, Vector3(2.4, 3.0, 0.12), Vector3(5.0 + i * 3.0, 2.6, 6.06), C_METAL)

	# Закриті ворота в паркані (лише візуал: сам паркан уже стоїть)
	for i in 2:
		_box(f, "GatePost_%d" % i, Vector3(0.5, 2.8, 0.5), Vector3(-6.8 + i * 5.6, 1.4, 14.375), C_FACTORY)
	_box(f, "GateLeaf", Vector3(5.4, 2.0, 0.12), Vector3(-4.0, 1.0, 14.375), C_DARK)

	# Труби, решітки, димарі
	for i in 3:
		_cyl(f, "Pipe_%d" % i, 0.25, 7.5, Vector3(10.3, 3.75, -3.5 + i * 2.8), C_METAL)
	_cyl(f, "PipeTop", 0.3, 11.0, Vector3(10.7, 6.5, 0), C_METAL, Vector3(90, 0, 0))
	for i in 3:
		_box(f, "Vent_%d" % i, Vector3(1.4, 0.9, 0.12), Vector3(-10.07, 4.5, -3.0 + i * 3.0), C_DARK, Vector3(0, 90, 0))
	for i in 2:
		_cyl(f, "Chimney_%d" % i, 0.9, 6.0, Vector3(-6.0 + i * 2.8, 11.4, -3.0), Color(0.75, 0.3, 0.25))
		_cyl(f, "ChimneyRim_%d" % i, 1.05, 0.4, Vector3(-6.0 + i * 2.8, 14.4, -3.0), C_DARK)
	for i in 3:
		_cyl(f, "RoofVent_%d" % i, 0.5, 1.2, Vector3(-1.0 + i * 1.6, 9.0, 3.0), C_METAL)

	# Гігантська гумова качка на даху: головна пам'ятка міста
	_sphere(f, "DuckBody", 2.2, Vector3(5.5, 10.1, 0.5), C_DUCK, Vector3(1.0, 0.85, 1.35))
	_sphere(f, "DuckHead", 1.25, Vector3(5.5, 12.0, 2.2), C_DUCK)
	_box(f, "DuckBeak", Vector3(1.0, 0.4, 1.2), Vector3(5.5, 11.8, 3.9), C_ORANGE)
	_box(f, "DuckTail", Vector3(0.9, 1.0, 1.1), Vector3(5.5, 11.0, -1.9), C_DUCK)
	for i in 2:
		_sphere(f, "DuckEye_%d" % i, 0.2, Vector3(4.9 + i * 1.2, 12.5, 3.05), Color(0.05, 0.05, 0.08))

	# Двір: вантажівка й ящики
	_make_truck(f, Vector3(5.0, 0.0, 10.8), 90.0)
	var crate_rng := RandomNumberGenerator.new()
	crate_rng.seed = seed_value
	var crates := [Vector3(-9.0, 0.5, 9.5), Vector3(-7.7, 0.5, 9.5), Vector3(-8.35, 1.5, 9.5), Vector3(-9.0, 0.5, 11.0)]
	for i in crates.size():
		_box(f, "Crate_%d" % i, Vector3(1.2, 1.0, 1.2), crates[i], Color(0.7, 0.5, 0.25), Vector3(0, crate_rng.randf_range(-12.0, 12.0), 0))

	print("City: Duck Factory готова. Перепечи навмеш і збережи сцену.")


func _make_truck(parent: Node, pos: Vector3, yaw_deg: float) -> void:
	var truck := Node3D.new()
	truck.name = "Truck"
	parent.add_child(truck)
	truck.owner = _root()
	truck.position = pos
	truck.rotation_degrees.y = yaw_deg   # кабіна дивиться в бік +Z локально

	_box(truck, "Cargo", Vector3(2.4, 2.6, 4.6), Vector3(0, 1.9, -1.2), Color(0.96, 0.96, 0.94))
	_box(truck, "Stripe", Vector3(2.44, 0.4, 4.64), Vector3(0, 1.1, -1.2), C_DUCK)
	_box(truck, "Cab", Vector3(2.4, 1.9, 1.9), Vector3(0, 1.45, 2.0), C_DUCK)
	_box(truck, "Windshield", Vector3(2.2, 0.8, 0.06), Vector3(0, 1.85, 2.97), Color(0.25, 0.4, 0.55))
	_box(truck, "Chassis", Vector3(2.2, 0.35, 6.6), Vector3(0, 0.62, 0.3), C_DARK)
	var wheel_index := 0
	for wx in [-1.2, 1.2]:
		for wz in [-2.3, 2.0]:
			_cyl(truck, "Wheel_%d" % wheel_index, 0.5, 0.4, Vector3(wx, 0.5, wz), Color(0.1, 0.1, 0.12), Vector3(0, 0, 90))
			wheel_index += 1
	for side in [-1.0, 1.0]:
		_label(truck, "Logo_%d" % int(side), "WE MAKE DUCKS", Vector3(side * 1.23, 2.0, -1.2), 90.0 * side, 56, 0.008, C_DARK, 0)


# ═════════════════════════════════════ ПАРК ═════════════════════════════════════

func _build_park() -> void:
	_materials.clear()
	var landmarks := _container("Landmarks", true)
	var park := _fresh_child(landmarks, "Park")
	var rect := _zone_rect("Park")
	if rect.size == Vector2.ZERO:
		push_warning("LandmarksBuilder: у CityLayout.ZONES немає зони 'Park'")
		return
	var c := rect.get_center()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# Доріжки навхрест і центральний майданчик
	_box(park, "PathNS", Vector3(4.5, 0.04, rect.size.y), Vector3(c.x, 0.02, c.y), C_PATH)
	_box(park, "PathEW", Vector3(rect.size.x, 0.04, 4.5), Vector3(c.x, 0.02, c.y), C_PATH)
	_cyl(park, "Plaza", 10.0, 0.05, Vector3(c.x, 0.025, c.y), C_PATH)

	_make_fountain(park, c)

	# Клумби по діагоналях
	for i in 4:
		var angle := TAU * (float(i) + 0.5) / 4.0
		_make_flower_bed(park, i, c + Vector2(cos(angle), sin(angle)) * 13.0, rng)

	# Ставок у північно-східній чверті
	var pond := _make_pond(park, c, rng)

	# Пам'ятник качці та альтанка
	var monument_pos := c + Vector2(-19.0, -18.0)
	var gazebo_pos := c + Vector2(19.0, 18.0)
	_make_monument(park, monument_pos)
	_make_gazebo(park, gazebo_pos)

	# Дерева: не на доріжках, майданчику, ставку, клумбах, пам'ятнику й альтанці
	var tree_points: Array = []
	var attempts := 0
	while tree_points.size() < 46 and attempts < 1400:
		attempts += 1
		var p := Vector2(rng.randf_range(rect.position.x + 3.0, rect.end.x - 3.0),
			rng.randf_range(rect.position.y + 3.0, rect.end.y - 3.0))
		if absf(p.x - c.x) < 4.5 or absf(p.y - c.y) < 4.5:
			continue
		if p.distance_to(c) < 15.0 or pond.grow(3.0).has_point(p):
			continue
		if p.distance_to(monument_pos) < 5.5 or p.distance_to(gazebo_pos) < 5.5:
			continue
		var too_close := false
		for q in tree_points:
			if p.distance_to(q) < 5.5:
				too_close = true
				break
		if too_close:
			continue
		tree_points.append(p)
	for i in tree_points.size():
		_make_tree(park, i, tree_points[i], rng)

	# Лавки вздовж доріжок (дивляться на доріжку) і ліхтарі
	var bench_index := 0
	for dz in [14.0, 26.0, 38.0]:
		for sz in [-1.0, 1.0]:
			_make_bench(park, bench_index, Vector3(c.x + 3.1, 0.0, c.y + sz * dz), -90.0)
			bench_index += 1
			_make_bench(park, bench_index, Vector3(c.x - 3.1, 0.0, c.y + sz * dz), 90.0)
			bench_index += 1
	for dx in [14.0, 26.0]:
		for sx in [-1.0, 1.0]:
			_make_bench(park, bench_index, Vector3(c.x + sx * dx, 0.0, c.y + 3.1), 180.0)
			bench_index += 1
			_make_bench(park, bench_index, Vector3(c.x + sx * dx, 0.0, c.y - 3.1), 0.0)
			bench_index += 1
	var lamp_index := 0
	for dz in [18.0, 30.0, 42.0]:
		for sz in [-1.0, 1.0]:
			for sx in [-1.0, 1.0]:
				_make_lamp(park, lamp_index, Vector3(c.x + sx * 3.1, 0.0, c.y + sz * dz))
				lamp_index += 1

	# Кущі вздовж живоплоту (по периметру, із відступом 1.8 м)
	var bush_index := 0
	var x := rect.position.x + 6.0
	while x < rect.end.x - 5.0:
		for edge_z in [rect.position.y + 1.8, rect.end.y - 1.8]:
			_sphere(park, "Bush_%d" % bush_index, rng.randf_range(0.7, 1.0), Vector3(x, 0.55, edge_z),
				Color(0.18, 0.45, 0.22), Vector3(1.0, 0.8, 1.0))
			bush_index += 1
		x += rng.randf_range(7.0, 11.0)

	_make_park_sign(park, c, rect)
	_make_park_entrances(park)

	print("City: парк готовий (%d дерев)." % tree_points.size())


func _make_tree(parent: Node, index: int, p: Vector2, rng: RandomNumberGenerator) -> void:
	var k := rng.randf_range(0.85, 1.25)
	_cyl(parent, "TreeTrunk_%d" % index, 0.22 * k, 2.6 * k, Vector3(p.x, 1.3 * k, p.y), C_WOOD, Vector3.ZERO, true)
	if rng.randf() < 0.55:
		# Листяне: кілька перекритих куль
		var base := 3.6 * k
		_sphere(parent, "TreeCrown_%d" % index, 1.7 * k, Vector3(p.x, base, p.y), Color(0.25, 0.6, 0.3), Vector3(1.0, 0.9, 1.0))
		for s in 3:
			var a := TAU * float(s) / 3.0 + rng.randf_range(-0.3, 0.3)
			_sphere(parent, "TreeCrownB_%d_%d" % [index, s], rng.randf_range(0.9, 1.15) * k,
				Vector3(p.x + cos(a) * 1.2 * k, base + rng.randf_range(-0.3, 0.4) * k, p.y + sin(a) * 1.2 * k),
				Color(0.22, 0.55, 0.28))
	else:
		# Хвойне: яруси конусів
		for s in 3:
			_cyl(parent, "TreePine_%d_%d" % [index, s], (1.7 - 0.4 * s) * k, 1.7 * k,
				Vector3(p.x, (2.5 + 1.05 * s) * k, p.y), Color(0.15, 0.42, 0.25), Vector3.ZERO, false, 0.06)


## Багатоярусний фонтан із золотою качкою на верхівці
func _make_fountain(parent: Node, c: Vector2) -> void:
	var f := Node3D.new()
	f.name = "Fountain"
	parent.add_child(f)
	f.owner = _root()
	f.position = Vector3(c.x, 0.0, c.y)
	_cyl(f, "Basin", 4.4, 0.7, Vector3(0, 0.35, 0), C_STONE, Vector3.ZERO, true)
	_cyl(f, "BasinRim", 4.6, 0.25, Vector3(0, 0.72, 0), Color(0.82, 0.82, 0.86))
	_cyl(f, "Water", 4.1, 0.5, Vector3(0, 0.5, 0), C_WATER)
	_cyl(f, "Stem1", 0.6, 1.5, Vector3(0, 1.5, 0), C_STONE)
	_cyl(f, "Bowl1", 2.2, 0.35, Vector3(0, 2.35, 0), C_STONE)
	_cyl(f, "Bowl1Water", 1.95, 0.12, Vector3(0, 2.5, 0), C_WATER)
	_cyl(f, "Stem2", 0.4, 1.2, Vector3(0, 3.1, 0), C_STONE)
	_cyl(f, "Bowl2", 1.3, 0.3, Vector3(0, 3.8, 0), C_STONE)
	_cyl(f, "Bowl2Water", 1.1, 0.1, Vector3(0, 3.93, 0), C_WATER)
	for i in 8:
		var a := TAU * float(i) / 8.0
		_cyl(f, "Jet_%d" % i, 0.05, 1.1, Vector3(cos(a) * 1.9, 3.1, sin(a) * 1.9),
			C_WATER, Vector3.ZERO, false, 0.02)
	_sphere(f, "DuckBody", 0.55, Vector3(0, 4.25, 0), C_DUCK, Vector3(1.0, 0.85, 1.35))
	_sphere(f, "DuckHead", 0.3, Vector3(0, 4.65, 0.4), C_DUCK)
	_box(f, "DuckBeak", Vector3(0.24, 0.12, 0.32), Vector3(0, 4.6, 0.75), C_ORANGE)
	_sphere(f, "DuckEye_0", 0.05, Vector3(-0.14, 4.72, 0.5), Color(0.05, 0.05, 0.08))
	_sphere(f, "DuckEye_1", 0.05, Vector3(0.14, 4.72, 0.5), Color(0.05, 0.05, 0.08))


## Ставок: вода, кам'яний берег, латаття й очерет. Повертає прямокутник ставка
func _make_pond(parent: Node, c: Vector2, rng: RandomNumberGenerator) -> Rect2:
	var pond := Rect2(c.x + 11.0, c.y - 27.0, 15.0, 10.0)
	var pc := pond.get_center()
	_box(parent, "PondBed", Vector3(pond.size.x + 1.2, 0.18, pond.size.y + 1.2),
		Vector3(pc.x, 0.04, pc.y), Color(0.35, 0.3, 0.22))
	_box(parent, "Pond", Vector3(pond.size.x, 0.08, pond.size.y), Vector3(pc.x, 0.12, pc.y), C_WATER)
	for i in 14:
		var a := TAU * float(i) / 14.0
		var stone := pc + Vector2(cos(a) * pond.size.x * 0.58, sin(a) * pond.size.y * 0.62)
		_box(parent, "PondStone_%d" % i, Vector3(1.0, 0.45, 0.8), Vector3(stone.x, 0.22, stone.y),
			C_STONE, Vector3(0, rng.randf_range(0.0, 90.0), 0), true)
	for i in 6:
		var lp := pc + Vector2(rng.randf_range(-4.5, 4.5), rng.randf_range(-2.8, 2.8))
		_cyl(parent, "Lily_%d" % i, rng.randf_range(0.4, 0.7), 0.06, Vector3(lp.x, 0.16, lp.y), Color(0.2, 0.5, 0.25))
	for i in 16:
		var a := TAU * float(i) / 16.0
		var rp := pc + Vector2(cos(a) * pond.size.x * 0.5, sin(a) * pond.size.y * 0.54)
		_cyl(parent, "Reed_%d" % i, 0.04, rng.randf_range(0.8, 1.4), Vector3(rp.x, 0.5, rp.y), Color(0.3, 0.5, 0.25))
	return pond


## Клумба з кам'яним бордюром, ґрунтом і квітами
func _make_flower_bed(parent: Node, index: int, pos: Vector2, rng: RandomNumberGenerator) -> void:
	var bed := Node3D.new()
	bed.name = "FlowerBed_%d" % index
	parent.add_child(bed)
	bed.owner = _root()
	bed.position = Vector3(pos.x, 0.0, pos.y)
	_box(bed, "Curb", Vector3(3.8, 0.3, 3.8), Vector3(0, 0.15, 0), C_STONE, Vector3.ZERO, true)
	_box(bed, "Soil", Vector3(3.2, 0.34, 3.2), Vector3(0, 0.3, 0), Color(0.32, 0.24, 0.16))
	var colors := [Color(0.85, 0.2, 0.25), Color(0.95, 0.8, 0.2), Color(0.65, 0.3, 0.75),
		Color(0.95, 0.5, 0.65), Color(0.92, 0.92, 0.96)]
	for i in 10:
		var fp := Vector3(rng.randf_range(-1.2, 1.2), 0.48, rng.randf_range(-1.2, 1.2))
		_sphere(bed, "Flower_%d" % i, rng.randf_range(0.16, 0.28), fp, colors[i % colors.size()])


## Пам'ятник: кам'яний постамент із великою качкою
func _make_monument(parent: Node, pos: Vector2) -> void:
	var m := Node3D.new()
	m.name = "Monument"
	parent.add_child(m)
	m.owner = _root()
	m.position = Vector3(pos.x, 0.0, pos.y)
	_cyl(m, "Plinth", 1.8, 0.4, Vector3(0, 0.2, 0), C_STONE, Vector3.ZERO, true)
	_box(m, "Base", Vector3(2.2, 0.7, 2.2), Vector3(0, 0.75, 0), C_STONE, Vector3.ZERO, true)
	_box(m, "Pedestal", Vector3(1.1, 2.2, 1.1), Vector3(0, 2.2, 0), C_STONE, Vector3.ZERO, true)
	_box(m, "Plaque", Vector3(1.3, 0.5, 0.06), Vector3(0, 1.9, 0.57), Color(0.75, 0.65, 0.25))
	_sphere(m, "DuckBody", 0.9, Vector3(0, 3.9, 0), C_DUCK, Vector3(1.0, 0.85, 1.35))
	_sphere(m, "DuckHead", 0.5, Vector3(0, 4.75, 0.65), C_DUCK)
	_box(m, "DuckBeak", Vector3(0.4, 0.18, 0.55), Vector3(0, 4.65, 1.15), C_ORANGE)
	_sphere(m, "DuckEye_0", 0.08, Vector3(-0.24, 4.85, 0.82), Color(0.05, 0.05, 0.08))
	_sphere(m, "DuckEye_1", 0.08, Vector3(0.24, 4.85, 0.82), Color(0.05, 0.05, 0.08))


## Альтанка: підлога, вісім стовпів, дах
func _make_gazebo(parent: Node, pos: Vector2) -> void:
	var g := Node3D.new()
	g.name = "Gazebo"
	parent.add_child(g)
	g.owner = _root()
	g.position = Vector3(pos.x, 0.0, pos.y)
	_cyl(g, "Floor", 3.0, 0.3, Vector3(0, 0.15, 0), C_STONE)
	_cyl(g, "FloorRing", 3.2, 0.14, Vector3(0, 0.3, 0), Color(0.82, 0.82, 0.86))
	for i in 8:
		var a := TAU * float(i) / 8.0
		_cyl(g, "Post_%d" % i, 0.12, 2.6, Vector3(cos(a) * 2.7, 1.35, sin(a) * 2.7), C_WOOD, Vector3.ZERO, true)
	_cyl(g, "Roof", 3.4, 0.5, Vector3(0, 2.95, 0), Color(0.55, 0.22, 0.18))
	_cyl(g, "RoofTop", 1.4, 0.5, Vector3(0, 3.4, 0), Color(0.55, 0.22, 0.18), Vector3.ZERO, false, 0.05)
	_sphere(g, "Finial", 0.28, Vector3(0, 3.75, 0), C_DUCK)


## Табличка CITY PARK збоку від входу (не на доріжці), видно з обох боків
func _make_park_sign(parent: Node, c: Vector2, rect: Rect2) -> void:
	var plaque := Node3D.new()
	plaque.name = "ParkSign"
	parent.add_child(plaque)
	plaque.owner = _root()
	plaque.position = Vector3(c.x + 7.5, 0.0, rect.position.y + 2.4)
	for side in [-1.0, 1.0]:
		_box(plaque, "Post_%d" % int(side), Vector3(0.22, 2.6, 0.22), Vector3(side * 2.7, 1.3, 0), C_WOOD, Vector3.ZERO, true)
	_box(plaque, "Board", Vector3(6.2, 1.3, 0.16), Vector3(0, 2.3, 0), Color(0.15, 0.4, 0.2))
	_label(plaque, "TextN", "CITY PARK", Vector3(0, 2.3, -0.12), 180.0, 96, 0.012, Color.WHITE, 12)
	_label(plaque, "TextS", "CITY PARK", Vector3(0, 2.3, 0.12), 0.0, 96, 0.012, Color.WHITE, 12)


## Стовпи обабіч проходів у живоплоті
func _make_park_entrances(parent: Node) -> void:
	for gi in CityLayout.PARK_GATES.size():
		var gate: Dictionary = CityLayout.PARK_GATES[gi]
		var gp: Vector2 = gate["pos"]
		var r: float = float(gate["radius"])
		var horizontal := str(gate.get("axis", "x")) == "x"
		for s in [-1.0, 1.0]:
			var post := gp + (Vector2(s * r, 0.0) if horizontal else Vector2(0.0, s * r))
			_box(parent, "GatePost_%d_%d" % [gi, int(s)], Vector3(0.26, 2.2, 0.26),
				Vector3(post.x, 1.1, post.y), C_STONE, Vector3.ZERO, true)
			_sphere(parent, "GateBall_%d_%d" % [gi, int(s)], 0.2, Vector3(post.x, 2.35, post.y), C_STONE)


## Лавка: сидіння дивиться в локальний +Z, спинка позаду
func _make_bench(parent: Node, index: int, pos: Vector3, yaw_deg: float) -> void:
	var bench := Node3D.new()
	bench.name = "Bench_%d" % index
	parent.add_child(bench)
	bench.owner = _root()
	bench.position = pos
	bench.rotation_degrees.y = yaw_deg
	_box(bench, "Seat", Vector3(1.8, 0.1, 0.5), Vector3(0, 0.45, 0), C_WOOD, Vector3.ZERO, true)
	_box(bench, "Back", Vector3(1.8, 0.45, 0.08), Vector3(0, 0.78, -0.22), C_WOOD)
	for sx in [-1.0, 1.0]:
		_box(bench, "Leg_%d" % int(sx), Vector3(0.1, 0.45, 0.45), Vector3(sx * 0.8, 0.22, 0), C_DARK)


func _make_lamp(parent: Node, index: int, pos: Vector3) -> void:
	_cyl(parent, "LampPole_%d" % index, 0.07, 3.6, pos + Vector3(0, 1.8, 0), C_DARK, Vector3.ZERO, true)
	_sphere(parent, "LampHead_%d" % index, 0.28, pos + Vector3(0, 3.7, 0), Color(1.0, 0.95, 0.7), Vector3.ONE, true)


# ═══════════════════════════════ ВИВІСКИ ВУЛИЦЬ ═══════════════════════════════

func _build_street_signs() -> void:
	_materials.clear()
	var signs := _container("Signs", false)
	_clear_children(signs)
	var made := 0

	# Автоматично: на північно-східному куті кожного перехрестя двох іменованих вулиць із тротуарами
	for z_road in CityLayout.ROADS:
		if z_road.has("points") or z_road["axis"] != "z":
			continue
		for x_road in CityLayout.ROADS:
			if x_road.has("points") or x_road["axis"] != "x":
				continue
			if not _roads_meet(z_road, x_road):
				continue
			var z_name: String = z_road["name"]
			var x_name: String = x_road["name"]
			if z_name.begins_with(x_name) or x_name.begins_with(z_name):
				continue   # дві частини однієї вулиці («Г»-поворот)
			var z_type: String = z_road["type"]
			var x_type: String = x_road["type"]
			if CityLayout.sidewalk_width(z_type) <= 0.0 or CityLayout.sidewalk_width(x_type) <= 0.0:
				continue
			var cross := Vector2(float(z_road["pos"]), float(x_road["pos"]))
			if _near_roundabout(cross):
				continue

			var plates := []
			if not _is_hidden(z_name):
				plates.append({"text": z_name.to_upper(), "yaw": 90.0})   # табличка N-S вулиці видна тим, хто йде вздовж E-W
			if not _is_hidden(x_name):
				plates.append({"text": x_name.to_upper(), "yaw": 0.0})
			if plates.is_empty():
				continue
			var px := cross.x + CityLayout.carriageway(z_type) * 0.5 + CityLayout.sidewalk_width(z_type) * 0.5
			var pz := cross.y - CityLayout.carriageway(x_type) * 0.5 - CityLayout.sidewalk_width(x_type) * 0.5
			_make_sign(signs, "Sign_%d" % made, Vector2(px, pz), plates)
			made += 1

	# Вручну
	for extra in CityLayout.EXTRA_SIGNS:
		_make_sign(signs, "Sign_%d" % made, extra["pos"], extra["plates"])
		made += 1
	print("City: вивісок вулиць: %d." % made)


func _make_sign(parent: Node, sign_name: String, xz: Vector2, plates: Array) -> void:
	var holder := Node3D.new()
	holder.name = sign_name
	parent.add_child(holder)
	holder.owner = _root()
	holder.position = Vector3(xz.x, 0.15, xz.y)   # 0.15: верх тротуару
	_cyl(holder, "Pole", 0.07, 3.2, Vector3(0, 1.6, 0), C_DARK, Vector3.ZERO, true)
	for i in plates.size():
		var plate: Dictionary = plates[i]
		var text: String = plate["text"]
		var yaw: float = plate["yaw"]
		var y := 2.9 - 0.5 * float(i)
		var width := text.length() * 0.16 + 0.4
		_box(holder, "Plate_%d" % i, Vector3(width, 0.4, 0.06), Vector3(0, y, 0), Color(0.12, 0.4, 0.22), Vector3(0, yaw, 0))
		var normal := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
		_label(holder, "Text_%d_F" % i, text, Vector3(0, y, 0) + normal * 0.035, yaw, 48, 0.0055, Color.WHITE, 0)
		_label(holder, "Text_%d_B" % i, text, Vector3(0, y, 0) - normal * 0.035, yaw + 180.0, 48, 0.0055, Color.WHITE, 0)


func _roads_meet(z_road: Dictionary, x_road: Dictionary) -> bool:
	var zp: float = z_road["pos"]
	var xp: float = x_road["pos"]
	return zp >= float(x_road["from"]) - 0.01 and zp <= float(x_road["to"]) + 0.01 \
		and xp >= float(z_road["from"]) - 0.01 and xp <= float(z_road["to"]) + 0.01

func _near_roundabout(point: Vector2) -> bool:
	for roundabout in CityLayout.ROUNDABOUTS:
		if point.distance_to(roundabout["pos"]) < float(roundabout["radius"]) + 6.0:
			return true
	return false

func _is_hidden(road_name: String) -> bool:
	for prefix in HIDDEN_SIGN_PREFIXES:
		if road_name.begins_with(prefix):
			return true
	return false


# ═══════════════════════════════ Допоміжні функції ═══════════════════════════════

func _zone_rect(zone_name: String) -> Rect2:
	for zone in CityLayout.ZONES:
		if zone["name"] == zone_name:
			return zone["rect"]
	return Rect2()


func _container(container_name: String, in_navmesh: bool) -> Node3D:
	var city := get_parent()
	var node := city.get_node_or_null(container_name) as Node3D
	if node == null:
		node = Node3D.new()
		node.name = container_name
		city.add_child(node)
		node.owner = _root()
	if in_navmesh:
		node.add_to_group(&"navmesh_source", true)
	return node


func _fresh_child(parent: Node, child_name: String) -> Node3D:
	var old := parent.get_node_or_null(child_name)
	if old != null:
		parent.remove_child(old)
		old.free()
	var node := Node3D.new()
	node.name = child_name
	parent.add_child(node)
	node.owner = _root()
	return node


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


func _mat(color: Color, emissive := false) -> StandardMaterial3D:
	var key := color.to_html() + ("e" if emissive else "")
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 1.0
		if emissive:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = 1.5
		_materials[key] = m
	return _materials[key]


## Загальний будівельник: меш (+ колізія, якщо shape != null)
func _add(parent: Node, node_name: String, mesh: Mesh, shape: Shape3D, pos: Vector3, color: Color,
		rot_deg := Vector3.ZERO, squash := Vector3.ONE, emissive := false) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, emissive)
	var holder: Node3D = mi
	if shape != null:
		var body := StaticBody3D.new()
		body.name = node_name
		parent.add_child(body)
		body.owner = _root()
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = shape
		body.add_child(cs)
		cs.owner = _root()
		mi.name = "Mesh"
		body.add_child(mi)
		mi.owner = _root()
		holder = body
	else:
		mi.name = node_name
		parent.add_child(mi)
		mi.owner = _root()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	if squash != Vector3.ONE:
		holder.scale = squash
	return holder


func _box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color,
		rot_deg := Vector3.ZERO, collide := false) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape: Shape3D = null
	if collide:
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape = box_shape
	return _add(parent, node_name, mesh, shape, pos, color, rot_deg)


## top_radius < 0: звичайний циліндр; 0: конус
func _cyl(parent: Node, node_name: String, radius: float, height: float, pos: Vector3, color: Color,
		rot_deg := Vector3.ZERO, collide := false, top_radius := -1.0) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var shape: Shape3D = null
	if collide:
		var cyl_shape := CylinderShape3D.new()
		cyl_shape.radius = radius
		cyl_shape.height = height
		shape = cyl_shape
	return _add(parent, node_name, mesh, shape, pos, color, rot_deg)


func _sphere(parent: Node, node_name: String, radius: float, pos: Vector3, color: Color,
		squash := Vector3.ONE, emissive := false) -> Node3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return _add(parent, node_name, mesh, null, pos, color, Vector3.ZERO, squash, emissive)


func _label(parent: Node, node_name: String, text: String, pos: Vector3, yaw_deg: float,
		font_size: int, pixel_size: float, color: Color, outline: int) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = outline
	label.modulate = color
	label.double_sided = false
	parent.add_child(label)
	label.owner = _root()
	label.position = pos
	label.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	return label

# ═════════════════════════════════════ PROPS ═════════════════════════════════════

func _build_props() -> void:
	_materials.clear()
	var city := get_parent()
	var props := _container("Props", true)
	var street := _fresh_child(props, "Street")   # ліхтарі, смітники, машини... (з колізіями)
	var yards := _fresh_child(props, "Yards")     # дерева й кущі у дворах (лише декор)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var building_polys := _building_polygons(city.get_node_or_null("Buildings"), 1.5)
	var marker_points := []
	for marker_name in CityLayout.MARKERS:
		var m: Vector3 = CityLayout.MARKERS[marker_name]
		marker_points.append(Vector2(m.x, m.z))

	var counts := {"lamp": 0, "pole": 0, "bin": 0, "hydrant": 0, "mailbox": 0, "bench": 0,
		"dumpster": 0, "tree": 0, "bush": 0, "car": 0, "planter": 0, "sign": 0, "bus": 0}
	var inside_city := CityLayout.EXTENT.grow(-1.0)
	var index := 0

	for frontage in CityLayout.frontages():
		var a: Vector2 = frontage["a"]
		var b: Vector2 = frontage["b"]
		var to_road: Vector2 = frontage["to_road"]
		var road_type: String = frontage["type"]
		var length := a.distance_to(b)
		if length < 8.0:
			continue
		var along := (b - a) / length
		var yaw := atan2(to_road.x, to_road.y)   # локальний +Z props дивиться на вулицю
		var sidewalk_road := road_type == "highway" or road_type == "local"

		# Вуличні props уздовж тротуару (на краю, біля межі двору); біля кутів 4 м вільно
		var next_lamp := 6.0
		var next_pole := 15.0
		var last_lamp_s := -100.0
		var s := 4.0
		while s < length - 4.0:
			var fence_point := a + along * s
			var curb_point := fence_point + to_road * (CityLayout.FENCE_THICKNESS * 0.5 + 0.45)
			var zone := _zone_at(fence_point - to_road * 6.0)
			var pool: Dictionary = zone.get("pool", {})
			var near_marker := false
			for mp in marker_points:
				if curb_point.distance_to(mp) < 3.5:
					near_marker = true
					break
			if not near_marker:
				if sidewalk_road:
					if s >= next_lamp:
						_make_street_lamp(street, index, curb_point, yaw)
						counts["lamp"] += 1
						last_lamp_s = s
						next_lamp = s + LAMP_SPACING
					elif road_type == "highway" and s >= next_pole and absf(s - last_lamp_s) > 5.0:
						_make_phone_pole(street, index, curb_point, yaw)
						counts["pole"] += 1
						next_pole = s + 36.0
					else:
						var roll := rng.randf()
						if roll < 0.05:
							_make_bin(street, index, curb_point)
							counts["bin"] += 1
						elif roll < 0.09:
							_make_hydrant(street, index, curb_point)
							counts["hydrant"] += 1
						elif roll < 0.16 and pool.has("House_A"):
							_make_mailbox(street, index, curb_point, yaw)
							counts["mailbox"] += 1
						elif roll < 0.23 and pool.has("SmallShop"):
							_make_bench(street, index, Vector3(curb_point.x, CityLayout.CURB_HEIGHT, curb_point.y), rad_to_deg(yaw))
							counts["bench"] += 1
						elif roll < 0.36:
							_make_planter(street, index, curb_point)
							counts["planter"] += 1
						elif roll < 0.46:
							_make_traffic_sign(street, index, curb_point, yaw)
							counts["sign"] += 1
						elif roll < 0.50 and road_type == "highway":
							_make_bus_stop(street, index, curb_point, yaw)
							counts["bus"] += 1
				elif road_type == "alley" and rng.randf() < 0.1:
					_make_dumpster(street, index, curb_point, yaw)
					counts["dumpster"] += 1
			index += 1
			s += 6.0

		# Двори: дерева й кущі за парканом (не на будинках, не у парку й не на ділянці фабрики)
		var y_s := 3.0
		while y_s < length - 3.0:
			var depth := rng.randf_range(3.0, 6.5)
			var p := a + along * (y_s + rng.randf_range(-2.0, 2.0)) - to_road * (CityLayout.FENCE_THICKNESS * 0.5 + depth)
			y_s += 7.0
			if rng.randf() > 0.55 or not inside_city.has_point(p):
				continue
			var yard_zone := _zone_at(p)
			if not yard_zone.is_empty() and (yard_zone["name"] == "Park" or yard_zone["name"] == "FactoryLot"):
				continue
			if _inside_any(p, building_polys):
				continue
			if rng.randf() < 0.65:
				_make_tree(yards, index, p, rng)
				counts["tree"] += 1
			else:
				_sphere(yards, "Bush_%d" % index, rng.randf_range(0.7, 1.1), Vector3(p.x, 0.55, p.y),
					Color(0.2, 0.5, 0.25), Vector3(1.0, 0.8, 1.0))
				counts["bush"] += 1
			index += 1

	_place_parked_cars(street, rng, counts, marker_points)
	print("City: props: %s." % str(counts))


func _place_parked_cars(parent: Node, rng: RandomNumberGenerator, counts: Dictionary, marker_points: Array) -> void:
	var placed: Array = []
	var index := 0
	for road in CityLayout.ROADS:
		if road.has("points") or road["type"] != "local":
			continue
		if road["name"] == "DuckFeet St.":
			continue   # в L5 маршрут утікає алеєю, не ставимо припарковані машини на його смузі
		var axis: String = road["axis"]
		var pos: float = road["pos"]
		var a: float = road["from"]
		var b: float = road["to"]
		var cw := CityLayout.carriageway("local")
		var attempts := int((b - a) / 14.0)
		for i in attempts:
			var along := rng.randf_range(a + 16.0, b - 16.0)
			if _near_cross_road(road, along, 9.0) or _near_roundabout_on_road(axis, pos, along, 12.0):
				continue
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var across := pos + side * (cw * 0.5 - 1.15)
			var xz := Vector2(along, across) if axis == "x" else Vector2(across, along)
			var too_close := false
			for q in placed:
				if xz.distance_to(q) < 8.0:
					too_close = true
					break
			for mp in marker_points:
				if xz.distance_to(mp) < 6.0:
					too_close = true
					break
			if too_close:
				continue
			placed.append(xz)
			var yaw := PI * 0.5 if axis == "x" else 0.0
			_make_parked_car(parent, index, Vector3(xz.x, CityLayout.ROAD_HEIGHT, xz.y), yaw,
				CAR_COLORS[rng.randi() % CAR_COLORS.size()])
			index += 1
			counts["car"] += 1


## Чи близько до перетину з іншою вулицею (відстань до краю її тротуарів < margin)
func _near_cross_road(road: Dictionary, along: float, margin: float) -> bool:
	for other in CityLayout.ROADS:
		if other.has("points") or other["axis"] == road["axis"]:
			continue
		if float(road["pos"]) < float(other["from"]) or float(road["pos"]) > float(other["to"]):
			continue
		var half := CityLayout.carriageway(other["type"]) * 0.5 + CityLayout.sidewalk_width(other["type"])
		if absf(along - float(other["pos"])) < half + margin:
			return true
	return false


func _near_roundabout_on_road(axis: String, pos: float, along: float, margin: float) -> bool:
	var point := Vector2(along, pos) if axis == "x" else Vector2(pos, along)
	for roundabout in CityLayout.ROUNDABOUTS:
		if point.distance_to(roundabout["pos"]) < float(roundabout["radius"]) + margin:
			return true
	return false


# ───────────────────────────── Конструктори props ─────────────────────────────

func _prop_holder(parent: Node, node_name: String, pos: Vector3, yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	parent.add_child(holder)
	holder.owner = _root()
	holder.position = pos
	holder.rotation.y = yaw
	return holder


func _make_street_lamp(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var lamp := _prop_holder(parent, "Lamp_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), yaw)
	_cyl(lamp, "Base", 0.17, 0.5, Vector3(0, 0.25, 0), C_DARK, Vector3.ZERO, true)
	_cyl(lamp, "Pole", 0.08, 4.2, Vector3(0, 2.6, 0), C_DARK, Vector3.ZERO, true)
	_box(lamp, "Arm", Vector3(0.1, 0.1, 1.5), Vector3(0, 4.62, 0.75), C_DARK)
	_box(lamp, "Head", Vector3(0.5, 0.22, 0.72), Vector3(0, 4.5, 1.4), C_DARK)
	# Світний плафон
	var glass := BoxMesh.new()
	glass.size = Vector3(0.42, 0.1, 0.6)
	_add(lamp, "Glass", glass, null, Vector3(0, 4.37, 1.4), Color(1.0, 0.95, 0.7), Vector3.ZERO, Vector3.ONE, true)


func _make_phone_pole(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var pole := _prop_holder(parent, "Pole_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), yaw)
	_cyl(pole, "Base", 0.22, 0.6, Vector3(0, 0.3, 0), C_DARK, Vector3.ZERO, true)
	_cyl(pole, "Post", 0.14, 8.4, Vector3(0, 4.2, 0), C_WOOD, Vector3.ZERO, true)
	_box(pole, "Arm_1", Vector3(2.6, 0.14, 0.14), Vector3(0, 7.8, 0), C_WOOD)
	_box(pole, "Arm_2", Vector3(2.0, 0.14, 0.14), Vector3(0, 7.2, 0), C_WOOD)
	for sx in [-1.0, 1.0]:
		_cyl(pole, "Insulator_%d" % int(sx), 0.06, 0.26, Vector3(sx * 1.2, 7.98, 0), Color(0.3, 0.5, 0.35))
	_cyl(pole, "Transformer", 0.34, 0.8, Vector3(0.3, 6.2, 0), C_METAL)


func _make_bin(parent: Node, index: int, p: Vector2) -> void:
	var bin := _prop_holder(parent, "Bin_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), 0.0)
	_cyl(bin, "Body", 0.3, 0.9, Vector3(0, 0.45, 0), Color(0.2, 0.3, 0.28), Vector3.ZERO, true)
	_cyl(bin, "Rim", 0.32, 0.1, Vector3(0, 0.92, 0), C_DARK)
	_box(bin, "Slot", Vector3(0.34, 0.26, 0.03), Vector3(0, 0.6, 0.3), Color(0.85, 0.85, 0.88))


func _make_hydrant(parent: Node, index: int, p: Vector2) -> void:
	var hydrant := _prop_holder(parent, "Hydrant_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), 0.0)
	var red := Color(0.8, 0.15, 0.15)
	_cyl(hydrant, "Foot", 0.21, 0.14, Vector3(0, 0.07, 0), Color(0.6, 0.1, 0.1))
	_cyl(hydrant, "Body", 0.16, 0.7, Vector3(0, 0.42, 0), red, Vector3.ZERO, true)
	_sphere(hydrant, "Cap", 0.17, Vector3(0, 0.8, 0), red)
	_cyl(hydrant, "CapTop", 0.06, 0.12, Vector3(0, 0.95, 0), Color(0.6, 0.1, 0.1))
	for sx in [-1.0, 1.0]:
		_cyl(hydrant, "Nozzle_%d" % int(sx), 0.07, 0.34, Vector3(sx * 0.26, 0.55, 0), Color(0.7, 0.12, 0.12), Vector3(0, 0, 90))


func _make_mailbox(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var mailbox := _prop_holder(parent, "Mailbox_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), yaw)
	var blue := Color(0.2, 0.35, 0.8)
	_box(mailbox, "Post", Vector3(0.1, 1.1, 0.1), Vector3(0, 0.55, 0), C_WOOD, Vector3.ZERO, true)
	_box(mailbox, "Box", Vector3(0.5, 0.34, 0.32), Vector3(0, 1.2, 0), blue)
	_cyl(mailbox, "Arch", 0.17, 0.5, Vector3(0, 1.37, 0), blue, Vector3(0, 0, 90))
	_box(mailbox, "Flag", Vector3(0.04, 0.22, 0.14), Vector3(0.28, 1.3, 0.05), Color(0.9, 0.2, 0.15))


func _make_dumpster(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var dumpster := _prop_holder(parent, "Dumpster_%d" % index, Vector3(p.x, 0.0, p.y), yaw)
	_box(dumpster, "Body", Vector3(1.9, 1.2, 1.0), Vector3(0, 0.6, 0), Color(0.2, 0.45, 0.3), Vector3.ZERO, true)
	_box(dumpster, "Lid", Vector3(2.0, 0.1, 1.1), Vector3(0, 1.25, 0), C_DARK)
	for sx in [-1.0, 1.0]:
		_cyl(dumpster, "Wheel_%d" % int(sx), 0.14, 0.1, Vector3(sx * 0.7, 0.14, 0.5), C_DARK, Vector3(90, 0, 0))


func _make_planter(parent: Node, index: int, p: Vector2) -> void:
	var planter := _prop_holder(parent, "Planter_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), 0.0)
	_box(planter, "Box", Vector3(1.4, 0.5, 0.8), Vector3(0, 0.25, 0), C_STONE, Vector3.ZERO, true)
	_box(planter, "Soil", Vector3(1.2, 0.1, 0.6), Vector3(0, 0.52, 0), Color(0.32, 0.24, 0.16))
	var colors := [Color(0.85, 0.25, 0.3), Color(0.95, 0.8, 0.25), Color(0.9, 0.5, 0.7)]
	for i in 5:
		_sphere(planter, "Flower_%d" % i, 0.14, Vector3(-0.5 + i * 0.25, 0.6, ((i % 2) - 0.5) * 0.2),
			colors[i % colors.size()])


func _make_traffic_sign(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var signpost := _prop_holder(parent, "TrafficSign_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), yaw)
	_cyl(signpost, "Post", 0.06, 2.6, Vector3(0, 1.3, 0), C_METAL, Vector3.ZERO, true)
	_box(signpost, "Plate", Vector3(0.7, 0.7, 0.05), Vector3(0, 2.35, 0), Color(0.85, 0.12, 0.12))
	var bar := BoxMesh.new()
	bar.size = Vector3(0.86, 0.16, 0.06)
	_add(signpost, "Bar", bar, null, Vector3(0, 2.35, 0.03), Color(0.95, 0.95, 0.95))


func _make_bus_stop(parent: Node, index: int, p: Vector2, yaw: float) -> void:
	var stop := _prop_holder(parent, "BusStop_%d" % index, Vector3(p.x, CityLayout.CURB_HEIGHT, p.y), yaw)
	_box(stop, "Floor", Vector3(3.2, 0.12, 1.6), Vector3(0, 0.06, 0), Color(0.6, 0.6, 0.58))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(stop, "Post_%d_%d" % [int(sx), int(sz)], 0.07, 2.5, Vector3(sx * 1.5, 1.25, sz * 0.65), C_METAL, Vector3.ZERO, true)
	_box(stop, "Roof", Vector3(3.4, 0.16, 1.9), Vector3(0, 2.5, 0), Color(0.25, 0.35, 0.5))
	_box(stop, "Bench", Vector3(2.6, 0.1, 0.45), Vector3(0, 0.7, -0.5), C_WOOD, Vector3.ZERO, true)
	_box(stop, "BackGlass", Vector3(3.0, 1.6, 0.06), Vector3(0, 1.4, -0.78), Color(0.5, 0.62, 0.7))
	_box(stop, "Sign", Vector3(0.5, 0.6, 0.06), Vector3(1.75, 2.2, 0), Color(0.15, 0.4, 0.6))
	_label(stop, "SignText", "BUS", Vector3(1.75, 2.2, 0.06), 0.0, 48, 0.006, Color.WHITE, 8)


func _make_parked_car(parent: Node, index: int, pos: Vector3, yaw: float, color: Color) -> void:
	var car := _prop_holder(parent, "Car_%d" % index, pos, yaw)   # довга вісь машини вздовж локального Z
	var glass := Color(0.2, 0.3, 0.4)
	_box(car, "Body", Vector3(1.8, 1.0, 4.3), Vector3(0, 0.6, 0), color, Vector3.ZERO, true)
	_box(car, "Cabin", Vector3(1.6, 0.7, 2.2), Vector3(0, 1.4, -0.2), color.lightened(0.15))
	_box(car, "Windshield", Vector3(1.5, 0.45, 0.1), Vector3(0, 1.45, 0.85), glass)
	_box(car, "RearGlass", Vector3(1.5, 0.45, 0.1), Vector3(0, 1.45, -1.25), glass)
	for sx in [-1.0, 1.0]:
		_box(car, "SideGlass_%d" % int(sx), Vector3(0.06, 0.4, 1.9), Vector3(sx * 0.81, 1.45, -0.2), glass)
	_box(car, "BumperF", Vector3(1.84, 0.26, 0.3), Vector3(0, 0.42, 2.2), C_DARK)
	_box(car, "BumperR", Vector3(1.84, 0.26, 0.3), Vector3(0, 0.42, -2.2), C_DARK)
	for sx in [-1.0, 1.0]:
		_box(car, "Head_%d" % int(sx), Vector3(0.36, 0.2, 0.06), Vector3(sx * 0.6, 0.72, 2.16), Color(1.0, 0.95, 0.7))
		_box(car, "Tail_%d" % int(sx), Vector3(0.3, 0.2, 0.06), Vector3(sx * 0.62, 0.72, -2.16), Color(0.9, 0.2, 0.15))
	var wheel := 0
	for wx in [-0.85, 0.85]:
		for wz in [-1.4, 1.4]:
			_cyl(car, "Wheel_%d" % wheel, 0.33, 0.25, Vector3(wx, 0.33, wz), Color(0.08, 0.08, 0.1), Vector3(0, 0, 90))
			wheel += 1


# ───────────────────── Допоміжні (дані парканів і будинків) ─────────────────────

func _zone_at(point: Vector2) -> Dictionary:
	for zone in CityLayout.ZONES:
		var rect: Rect2 = zone["rect"]
		if rect.has_point(point):
			return zone
	return {}


## Футпринти стін і гаражів уже розставлених будинків (з відступом margin)
func _building_polygons(root: Node, margin: float) -> Array:
	var polys := []
	if root == null:
		return polys
	for building in root.get_children():
		for part_name in ["Walls", "Garage"]:
			var part := building.get_node_or_null(part_name) as Node3D
			if part == null:
				continue
			var shape_node := part.get_node_or_null("Shape") as CollisionShape3D
			if shape_node == null:
				continue
			var size: Vector3 = (shape_node.shape as BoxShape3D).size
			var hx := size.x * 0.5 + margin
			var hz := size.z * 0.5 + margin
			var yaw: float = building.rotation.y
			var origin := Vector2(building.position.x, building.position.z)
			var local := Vector2(part.position.x, part.position.z)
			var corners := PackedVector2Array()
			for corner in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
				var l: Vector2 = local + corner
				corners.append(origin + Vector2(l.x * cos(yaw) + l.y * sin(yaw), -l.x * sin(yaw) + l.y * cos(yaw)))
			polys.append(corners)
	return polys


func _inside_any(point: Vector2, polys: Array) -> bool:
	for poly in polys:
		if Geometry2D.is_point_in_polygon(point, poly):
			return true
	return false

# ═══════════════════════ ЗАПОВНЕННЯ ПОРОЖНІХ ЗОН ═══════════════════════

func _build_fillers() -> void:
	_materials.clear()
	var landmarks := _container("Landmarks", true)
	var lots := _fresh_child(landmarks, "FillerLots")

	# OddBuilding: водонапірна вежа з качкою та сад навколо
	var odd := _zone_rect("OddBuilding")
	if odd.size != Vector2.ZERO:
		var c := odd.get_center()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		_make_water_tower(lots, c + Vector2(-4.0, -6.0))
		_cyl(lots, "OddLawn", 6.0, 0.06, Vector3(c.x + 6.0, 0.03, c.y + 4.0), Color(0.45, 0.62, 0.35))
		for i in 6:
			var a := TAU * float(i) / 6.0
			_sphere(lots, "OddBush_%d" % i, rng.randf_range(0.8, 1.2),
				Vector3(c.x + 6.0 + cos(a) * 5.0, 0.6, c.y + 4.0 + sin(a) * 5.0), Color(0.2, 0.5, 0.25), Vector3(1.0, 0.8, 1.0))
		_make_flower_bed(lots, 0, c + Vector2(8.0, 4.0), rng)
		_make_gazebo(lots, c + Vector2(2.0, 12.0))

	# Interesting: смуга з дитячим майданчиком, пікніками, городами й сараями
	var strip := _zone_rect("Interesting")
	if strip.size != Vector2.ZERO:
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = seed_value + 1
		var cy := strip.get_center().y
		var x := strip.position.x + 14.0
		var kind := 0
		while x < strip.end.x - 14.0:
			var p := Vector2(x, cy + rng2.randf_range(-2.5, 2.5))
			match kind % 4:
				0: _make_playground(lots, p)
				1: _make_picnic(lots, p)
				2: _make_garden_plots(lots, p)
				3: _make_shed(lots, p)
			kind += 1
			x += rng2.randf_range(22.0, 30.0)
		var tx := strip.position.x + 10.0
		while tx < strip.end.x - 10.0:
			_make_tree(lots, kind, Vector2(tx, cy + rng2.randf_range(-5.0, 5.0)), rng2)
			kind += 1
			tx += rng2.randf_range(14.0, 22.0)

	print("City: порожні зони заповнено (вежа, майданчик, пікніки, городи).")


## Водонапірна вежа з золотою качкою на даху — орієнтир західної околиці
func _make_water_tower(parent: Node, pos: Vector2) -> void:
	var t := Node3D.new()
	t.name = "WaterTower"
	parent.add_child(t)
	t.owner = _root()
	t.position = Vector3(pos.x, 0.0, pos.y)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		_cyl(t, "Leg_%d" % i, 0.2, 7.0, Vector3(cos(a) * 1.7, 3.5, sin(a) * 1.7), C_METAL, Vector3.ZERO, true)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		_box(t, "Brace_%d" % i, Vector3(0.12, 3.2, 0.12), Vector3(cos(a) * 0.9, 3.4, sin(a) * 0.9), C_METAL, Vector3(0, 0, 18))
	_cyl(t, "Tank", 2.7, 3.6, Vector3(0, 8.6, 0), Color(0.62, 0.64, 0.68), Vector3.ZERO, true)
	for i in 2:
		_cyl(t, "Band_%d" % i, 2.72, 0.28, Vector3(0, 7.5 + i * 1.7, 0), C_DUCK)
	_cyl(t, "Roof", 2.9, 0.7, Vector3(0, 10.7, 0), C_DARK, Vector3.ZERO, false, 0.15)
	_sphere(t, "DuckBody", 0.95, Vector3(0, 11.8, 0), C_DUCK, Vector3(1.0, 0.85, 1.3))
	_sphere(t, "DuckHead", 0.5, Vector3(0, 12.4, 0.62), C_DUCK)
	_box(t, "DuckBeak", Vector3(0.42, 0.18, 0.5), Vector3(0, 12.3, 1.18), C_ORANGE)


func _make_playground(parent: Node, pos: Vector2) -> void:
	var g := Node3D.new()
	g.name = "Playground"
	parent.add_child(g)
	g.owner = _root()
	g.position = Vector3(pos.x, 0.0, pos.y)
	_box(g, "Sandbox", Vector3(3.0, 0.35, 3.0), Vector3(0, 0.17, 0), Color(0.85, 0.78, 0.55), Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		_box(g, "SandboxEdge_%d" % int(sx), Vector3(0.18, 0.45, 3.2), Vector3(sx * 1.5, 0.22, 0), C_WOOD, Vector3.ZERO, true)
	# Гірка
	_box(g, "SlideTop", Vector3(1.0, 1.7, 1.0), Vector3(3.4, 0.85, -1.4), Color(0.3, 0.5, 0.8), Vector3.ZERO, true)
	_box(g, "SlideChute", Vector3(0.9, 0.12, 3.0), Vector3(3.4, 1.55, 0.1), Color(0.9, 0.5, 0.2), Vector3(28, 0, 0))
	for i in 2:
		_cyl(g, "Ladder_%d" % i, 0.06, 1.9, Vector3(3.1 + i * 0.5, 0.95, -1.5), C_METAL)
	# Гойдалка-гойдалка
	for sx in [-1.0, 1.0]:
		_cyl(g, "SwingFrame_%d" % int(sx), 0.08, 2.6, Vector3(-3.2 + sx * 1.1, 1.3, 1.2), C_METAL, Vector3(0, 0, 8))
	_box(g, "SwingTop", Vector3(2.6, 0.12, 0.12), Vector3(-3.3, 2.5, 1.2), C_METAL)
	_box(g, "SwingSeat", Vector3(0.5, 0.06, 0.24), Vector3(-3.3, 0.7, 1.2), C_DARK)


func _make_picnic(parent: Node, pos: Vector2) -> void:
	var g := Node3D.new()
	g.name = "Picnic"
	parent.add_child(g)
	g.owner = _root()
	g.position = Vector3(pos.x, 0.0, pos.y)
	_box(g, "Table", Vector3(2.0, 0.1, 1.0), Vector3(0, 0.75, 0), C_WOOD, Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		_box(g, "Bench_%d" % int(sx), Vector3(2.0, 0.1, 0.35), Vector3(0, 0.45, sx * 0.85), C_WOOD, Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		_box(g, "Leg_%d" % int(sx), Vector3(0.12, 0.75, 1.6), Vector3(sx * 0.85, 0.37, 0), C_DARK, Vector3.ZERO, true)


func _make_garden_plots(parent: Node, pos: Vector2) -> void:
	var g := Node3D.new()
	g.name = "Gardens"
	parent.add_child(g)
	g.owner = _root()
	g.position = Vector3(pos.x, 0.0, pos.y)
	for i in 3:
		var px := (float(i) - 1.0) * 4.2
		_box(g, "Plot_%d" % i, Vector3(3.6, 0.3, 1.6), Vector3(px, 0.15, 0), Color(0.45, 0.32, 0.2), Vector3.ZERO, true)
		for j in 3:
			_sphere(g, "Plant_%d_%d" % [i, j], 0.22, Vector3(px + (float(j) - 1.0) * 1.1, 0.4, 0), Color(0.3, 0.55, 0.25))


func _make_shed(parent: Node, pos: Vector2) -> void:
	var g := Node3D.new()
	g.name = "Shed"
	parent.add_child(g)
	g.owner = _root()
	g.position = Vector3(pos.x, 0.0, pos.y)
	_box(g, "Body", Vector3(2.4, 2.2, 2.0), Vector3(0, 1.1, 0), C_WOOD, Vector3.ZERO, true)
	_box(g, "Roof", Vector3(2.7, 0.2, 2.3), Vector3(0, 2.3, 0), Color(0.4, 0.25, 0.2))
	_box(g, "Door", Vector3(0.9, 1.6, 0.1), Vector3(0, 0.8, 1.02), Color(0.35, 0.25, 0.18))


# ═══════════════════════════ ЗАГОТОВКА LEVEL 5 ═══════════════════════════

func _build_level5_setup() -> void:
	_materials.clear()
	var triggers := _container("Triggers", false)   # не в навмеші: бар'єри блокують лише фізично
	_clear_children(triggers)

	for t in CityLayout.TRIGGERS:
		var rect: Rect2 = t["rect"]
		var zone := TriggerZone.new()
		zone.name = t["name"]
		zone.watch_player = t["watch"] == "player"
		zone.watch_duck = t["watch"] == "duck"
		zone.active = t["active"]
		triggers.add_child(zone)
		zone.owner = _root()
		zone.position = Vector3(rect.get_center().x, 1.5, rect.get_center().y)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, 3.0, rect.size.y)
		cs.shape = box
		zone.add_child(cs)
		cs.owner = _root()

	for b in CityLayout.BLOCKERS:
		_make_route_blocker(triggers, b)
	print("City: заготовка Level 5 готова (тригери й перекриття). Перекриття видно в редакторі, у грі вони вимкнені.")


func _make_route_blocker(parent: Node, data: Dictionary) -> void:
	var blocker := RouteBlocker.new()
	blocker.name = data["name"]
	blocker.level = data["level"]
	parent.add_child(blocker)
	blocker.owner = _root()
	var p: Vector2 = data["pos"]
	blocker.position = Vector3(p.x, 0.0, p.y)
	blocker.rotation_degrees.y = 90.0 if data["axis"] == "x" else 0.0
	var length: float = data["length"]

	# Невидима колізійна стіна
	var body := StaticBody3D.new()
	body.name = "Wall"
	blocker.add_child(body)
	body.owner = _root()
	body.position = Vector3(0.0, 1.0, 0.0)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 2.0, 0.5)
	cs.shape = shape
	body.add_child(cs)
	cs.owner = _root()

	# Смугасті дошки, ноги, знак і конуси
	var stripes := 12
	var w := length / float(stripes)
	for row in 2:
		for i in stripes:
			var color := C_ORANGE if (i + row) % 2 == 0 else Color(0.96, 0.96, 0.94)
			_box(blocker, "Stripe_%d_%d" % [row, i], Vector3(w, 0.3, 0.12),
				Vector3(-length * 0.5 + w * (float(i) + 0.5), 0.75 + row * 0.4, 0.0), color)
	for i in 3:
		_box(blocker, "Leg_%d" % i, Vector3(0.12, 1.3, 0.4),
			Vector3(-length * 0.5 + 0.3 + float(i) * (length - 0.6) * 0.5, 0.65, 0.0), C_DARK)
	_box(blocker, "SignBoard", Vector3(3.2, 0.7, 0.08), Vector3(0.0, 1.85, 0.0), Color(0.8, 0.15, 0.15))
	_label(blocker, "Text_F", "ROAD CLOSED", Vector3(0.0, 1.85, 0.05), 0.0, 56, 0.008, Color.WHITE, 0)
	_label(blocker, "Text_B", "ROAD CLOSED", Vector3(0.0, 1.85, -0.05), 180.0, 56, 0.008, Color.WHITE, 0)
	for sx in [-1.0, 1.0]:
		_cyl(blocker, "Cone_%d" % int(sx), 0.35, 0.8,
			Vector3(sx * (length * 0.5 - 0.5), 0.4, 1.2), C_ORANGE, Vector3.ZERO, false, 0.05)
