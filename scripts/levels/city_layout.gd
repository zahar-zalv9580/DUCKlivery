@tool
class_name CityLayout
extends RefCounted

## Єдине джерело правди про місто. Усе в метрах.
## X: схід (+) / захід (-). Z: південь (+) / північ (-). Верх карти = північ.
## Схема перенесена з картинки: світ.x = (px - 500) * PX_TO_M, світ.z = (py - 500) * PX_TO_M

const PX_TO_M := 0.25
const EXTENT := Rect2(-125, -125, 250, 250)   ## Територія міста (x, z, ширина, глибина)
const MAP_MARGIN := 0.5                     ## Запас навколо міста на карті
const GROUND_SIZE := 560.0                    ## Розмір землі (більше за місто, щоб далекий горизонт не «обривався»)
const BOUNDARY_MARGIN := 6.0                  ## Невидимі стіни на такій відстані від краю міста
const CURB_HEIGHT := 0.15                     ## Бордюр (< 0.25: качка бере без проблем)
const ROAD_HEIGHT := 0.05

const ROAD_TYPES := {
	"highway": {"lanes": 4, "lane_width": 3.5, "median": 2.0, "sidewalk": 3.0, "color": Color(0.2, 0.2, 0.22)},
	"local":   {"lanes": 2, "lane_width": 3.5, "median": 0.0, "sidewalk": 2.5, "color": Color(0.2, 0.2, 0.22)},
	"alley":   {"lanes": 1, "lane_width": 5.0, "median": 0.0, "sidewalk": 0.0, "color": Color(0.27, 0.27, 0.29)},
	"lane":    {"lanes": 2, "lane_width": 3.0, "median": 0.0, "sidewalk": 0.0, "color": Color(0.14, 0.14, 0.17)},
}

## Логічні адреси: ID → текст на екрані й маркер точки доставки в City/SpawnPoints
const ADDRESSES := {
	"FEATHERS_12A": {"display": "FEATHERS ST. 12A", "marker": "Dest_L1"},
	"BEAK_124":     {"display": "BEAK ST. 124",      "marker": "Dest_L2"},
	"GOOSE_67":     {"display": "GOOSE ST. 67",      "marker": "Dest_L3"},
	"BEAK_12":      {"display": "BEAK ST. 12",       "marker": "Dest_L4"},
	"DUCKFEET_1":   {"display": "DUCKFEET ST. 1",    "marker": "Dest_L5"},
}
## Прямі вулиці: axis "x" йде вздовж X на висоті z = pos; axis "z" вздовж Z на x = pos.
##   from/to: межі асфальту; sw_from/sw_to (необов'язково): межі тротуарів, якщо вони виходять за асфальт
##   (це потрібно, щоб тротуар огинав зовнішній кут «Г»-повороту).
## Вулиця з "points": ламана (список Vector2 x, z), без тротуарів.
const ROADS := [
	{"name": "Beak St.", "axis": "z", "pos": -27.0, "from": -125.0, "to": 125.0, "type": "highway"},

	# Feathers St. + Level 5 Alley утворюють «Г» (на заході Feathers загинається на південь)
	{"name": "Feathers St.", "axis": "x", "pos": -8.0, "from": -95.0, "to": 125.0, "type": "local"},
	{"name": "Level 5 Alley", "axis": "z", "pos": -92.5, "from": -11.5, "to": 101.25, "sw_from": -14.0, "type": "alley"},
	# Бічна вулиця від алеї на захід: ВИХІД ЗА КАРТУ для Level 5
	{"name": "West Exit Street", "axis": "x", "pos": 49.5, "from": -125.0, "to": -92.5, "type": "alley"},

	{"name": "DuckFeet St.", "axis": "x", "pos": 101.25, "from": -125.0, "to": 125.0, "type": "local"},

	# Безіменні вулиці фабричного кварталу. Street B → «Г» → Street A
	{"name": "Street B", "axis": "x", "pos": -65.75, "from": -27.0, "to": 55.0, "sw_to": 61.0, "type": "local"},
	{"name": "Street A", "axis": "z", "pos": 55.0, "from": -69.25, "to": 101.25, "sw_from": -71.75, "type": "local"},

	# Goose St. загинається на схід (теж «Г»)
	{"name": "Goose St.", "axis": "z", "pos": 86.25, "from": -125.0, "to": -55.25, "sw_to": -52.75, "type": "local"},
	{"name": "Goose St. East", "axis": "x", "pos": -58.75, "from": 86.25, "to": 125.0, "sw_from": 80.25, "type": "local"},

	# Eye St.: звивиста вузька й темна алея від Street B до Goose St.
	{"name": "Eye St.", "type": "lane", "fence": "alley_wall", "points": [
		Vector2(38.0, -65.75), Vector2(40.5, -76.25), Vector2(45.5, -80.0), Vector2(44.5, -87.5),
		Vector2(46.0, -95.5), Vector2(45.0, -103.0), Vector2(58.75, -107.0), Vector2(72.5, -112.5),
		Vector2(86.25, -113.0),
	]},
]

## Кільця: диск асфальту + острів посередині
const ROUNDABOUTS := [
	{"name": "Beak-DuckFeet Roundabout", "pos": Vector2(-27.0, 101.25), "radius": 14.0, "island": 5.0},
]

## Ключові точки (Marker3D у City/SpawnPoints). Dest_L1..L5 стоять на тротуарі перед будинком рівня.
const MARKERS := {
		# Маршрут втечі Level 5: Feathers на захід → перехід Beak по світлофорній зебрі → алея на південь → бічна вулиця → за карту
	"Chase_L5_1": Vector3(-12.0, 0.2, -12.75),
	"Chase_L5_2": Vector3(-17.5, 0.2, -17.5),
	"Chase_L5_3": Vector3(-36.5, 0.2, -17.5),
	"Chase_L5_4": Vector3(-42.0, 0.2, -12.75),
	"Chase_L5_5": Vector3(-88.0, 0.2, -12.75),
	"Chase_L5_6": Vector3(-95.5, 0.2, 5.0),
	"Chase_L5_7": Vector3(-95.5, 0.2, 49.5),
	"Chase_L5_8": Vector3(-110.0, 0.2, 49.5),
	"Chase_L5_9": Vector3(-121.5, 0.2, 49.5),
	"Spawn_Factory_Player": Vector3(50.25, 0.2, -12.75),   # кут тротуару біля фабрики
	"Spawn_Factory_Duck":   Vector3(50.25, 0.2, -17.5),
	"Factory":              Vector3(37.0, 0.0, -28.5),
	"Dest_L1": Vector3(88.75, 0.2, -12.75),     # Feathers St. 12A: на схід від фабрики
	"Dest_L2": Vector3(-36.5, 0.2, -42.0),      # Beak St. 124: по той бік шосе
	"Dest_L3": Vector3(91.0, 0.2, -113.0),      # Goose St. 67: за виходом Eye St.
	"Dest_L4": Vector3(-36.5, 0.2, 85.0),       # Beak St. 12: біля кільця
	"Dest_L5": Vector3(-113.75, 0.2, 106.0),    # DuckFeet St. 1: внизу ліворуч
}

## Повороти маркерів навколо вертикалі (градуси; 0 = дивиться на північ, -Z)
const MARKER_YAW_DEG := {
	"Spawn_Factory_Player": 48.0,   # гравець дивиться на фабрику
}


const FENCE_THICKNESS := 0.25   ## Дорівнює cell_size навмеша, щоб тонкі стіни не «протікали»

const FENCE_STYLES := {
	"picket":  {"height": 1.5, "color": Color(0.55, 0.38, 0.22)},
	"hedge":   {"height": 1.5, "color": Color(0.22, 0.5, 0.25)},
	"railing": {"height": 1.8, "color": Color(0.15, 0.17, 0.2)},
	"wall":    {"height": 2.2, "color": Color(0.6, 0.56, 0.5)},
	"alley_wall": {"height": 2.2, "color": Color(0.24, 0.22, 0.24)},
}

## Ділянки, де паркан має інший стиль (перевіряється середина відрізка паркану)
const FENCE_ZONES := [
	{"name": "Park", "rect": Rect2(-16.0, -2.0, 65.0, 97.25), "style": "hedge"},
]

## Проходи в живоплоті парку: pos — точка на межі, radius — півширина отвору (м), axis — уздовж якої осі стінка.
const PARK_GATES := [
	{"pos": Vector2(16.5, -1.875), "radius": 1.75, "axis": "x"},    ## північ (Feathers St.)
	{"pos": Vector2(16.5, 95.125), "radius": 1.75, "axis": "x"},    ## південь (DuckFeet St.)
	{"pos": Vector2(-15.875, 46.625), "radius": 1.75, "axis": "z"}, ## захід (Beak St.)
	{"pos": Vector2(48.875, 46.625), "radius": 1.75, "axis": "z"},  ## схід (Street A)
]
## Типи будинків. size: стіни (ширина, висота, глибина). Фасад на +Z.
## roof: "flat" | "gable_depth" (конек вздовж глибини, фронтон на фасаді) | "gable_width" (конек вздовж ширини)
## door: "A" | "B" | "shop";  windows: "A" | "B" | "wide";  garage_width: прибудований гараж справа (+X)
const BUILDING_TYPES := {
	"House_A": {"size": Vector3(9, 4.0, 8), "floors": 1, "roof": "gable_depth", "roof_height": 2.2,
		"door": "A", "windows": "A", "chimney": true},
	"House_B": {"size": Vector3(8, 6.4, 8), "floors": 2, "roof": "gable_width", "roof_height": 2.4,
		"door": "B", "windows": "B", "chimney": true},
	"House_C": {"size": Vector3(10, 4.0, 9), "floors": 1, "roof": "gable_width", "roof_height": 2.0,
		"door": "B", "windows": "A", "chimney": true},
	"Townhouse": {"size": Vector3(6, 9.0, 9), "floors": 3, "roof": "flat",
		"door": "B", "windows": "A"},
	"House_Garage": {"size": Vector3(9, 4.0, 8), "floors": 1, "roof": "gable_depth", "roof_height": 2.0,
		"door": "A", "windows": "B", "garage_width": 4.5},
	"SmallShop": {"size": Vector3(10, 4.5, 9), "floors": 1, "roof": "flat",
		"door": "shop", "windows": "wide", "shop_sign": "SHOP"},
	"Commercial": {"size": Vector3(16, 9.0, 12), "floors": 3, "roof": "flat",
		"door": "shop", "windows": "wide", "shop_sign": "MARKET", "rooftop": true},
	"Large": {"size": Vector3(20, 13.5, 14), "floors": 4, "roof": "flat",
		"door": "B", "windows": "A", "rooftop": true},
}

const WALL_COLORS := [
	Color(0.9, 0.55, 0.5), Color(0.95, 0.85, 0.6), Color(0.6, 0.85, 0.55),
	Color(0.55, 0.75, 0.9), Color(0.92, 0.9, 0.85), Color(0.85, 0.7, 0.85),
]
const ROOF_COLORS := [
	Color(0.45, 0.2, 0.18), Color(0.25, 0.28, 0.35), Color(0.35, 0.3, 0.25), Color(0.2, 0.35, 0.25),
]
const DOOR_COLORS := [
	Color(0.35, 0.22, 0.12), Color(0.2, 0.3, 0.5), Color(0.6, 0.2, 0.2), Color(0.2, 0.45, 0.3),
]
## Що ставимо в кожній зоні (тип: вага). Порожній pool = зона зарезервована, будинків немає.
const POOL_SMALL := {"House_A": 3, "House_B": 2, "House_C": 2, "House_Garage": 2, "Townhouse": 1}
const POOL_LARGE := {"Large": 3, "Townhouse": 2, "Commercial": 1}
const POOL_COMMERCIAL := {"SmallShop": 3, "Commercial": 2, "Townhouse": 1}

## Зони (перша, що містить точку, перемагає). Прямокутники у світових координатах (x, z, ширина, глибина).
## setback: відступ будинку від паркану; gap: проміжок між будинками (мін, макс); skip: шанс лишити ділянку порожньою.
const ZONES := [
	# Зарезервовані ділянки (будинків немає)
	{"name": "Park", "rect": Rect2(-16.0, -2.0, 65.0, 97.25), "pool": {}},
	{"name": "FactoryLot", "rect": Rect2(25.0, -38.0, 24.0, 24.0), "pool": {}},
	{"name": "OddBuilding", "rect": Rect2(-125.0, 52.0, 30.0, 43.25), "pool": {}},
	{"name": "Interesting", "rect": Rect2(-16.0, 107.25, 141.0, 17.75), "pool": {}},
	# Район Eye St.: хати з прогалинами
	{"name": "EyeDistrict", "rect": Rect2(-16.0, -125.0, 96.25, 53.25), "pool": POOL_SMALL,
		"setback": 2.0, "gap": Vector2(4.0, 12.0), "skip": 0.2},
	{"name": "NorthEastCorner", "rect": Rect2(92.25, -125.0, 32.75, 60.25), "pool": POOL_SMALL,
		"setback": 2.0, "gap": Vector2(3.0, 8.0), "skip": 0.1},
	{"name": "EastBlock", "rect": Rect2(61.0, -71.75, 64.0, 57.75), "pool": POOL_SMALL,
		"setback": 2.0, "gap": Vector2(3.0, 8.0), "skip": 0.1},
	# Комерційна забудова на сході
	{"name": "CommercialEast", "rect": Rect2(61.0, -2.0, 64.0, 97.25), "pool": POOL_COMMERCIAL,
		"setback": 1.5, "gap": Vector2(1.0, 3.0)},
	# Квартал фабрики
	{"name": "FactoryBlock", "rect": Rect2(-16.0, -59.75, 65.0, 45.75), "pool": POOL_SMALL,
		"setback": 2.0, "gap": Vector2(2.0, 6.0), "skip": 0.1},
	# «Великі будинки»
	{"name": "NorthWestLarge", "rect": Rect2(-125.0, -125.0, 87.0, 111.0), "pool": POOL_LARGE,
		"setback": 3.0, "gap": Vector2(2.0, 6.0)},
	{"name": "WestLarge", "rect": Rect2(-125.0, -14.0, 30.0, 61.0), "pool": POOL_LARGE,
		"setback": 3.0, "gap": Vector2(2.0, 6.0)},
	# Житловий кластер між алеєю й Beak
	{"name": "SouthWestCluster", "rect": Rect2(-90.0, -2.0, 52.0, 97.25), "pool": POOL_SMALL,
		"setback": 1.5, "gap": Vector2(1.5, 4.0)},
	# Ряд будинків на південь від DuckFeet (західна частина)
	{"name": "SouthWestRow", "rect": Rect2(-125.0, 107.25, 87.0, 17.75), "pool": POOL_SMALL,
		"setback": 2.0, "gap": Vector2(2.0, 5.0)},
]

## Будинки рівнів: ставляться першими навпроти своєї точки Dest_Lx. Типи й номери міняй вільно.
const LEVEL_HOUSES := {
	"Dest_L1": {"type": "House_B", "number": "12A"},
	"Dest_L2": {"type": "Large", "number": "124"},
	"Dest_L3": {"type": "House_C", "number": "67"},
	"Dest_L4": {"type": "House_A", "number": "12"},
	"Dest_L5": {"type": "House_Garage", "number": "1"},
}
## Додаткові вивіски (там, де автоматичні на перехрестях не підходять).
## yaw: 0 = табличка дивиться на південь (+Z), 90 = на схід (+X).
const EXTRA_SIGNS := [
	{"pos": Vector2(42.9, -70.5), "plates": [{"text": "EYE ST.", "yaw": 90.0}]},
	{"pos": Vector2(81.5, -108.5), "plates": [{"text": "EYE ST.", "yaw": 0.0}, {"text": "GOOSE ST.", "yaw": 0.0}]},
	{"pos": Vector2(91.0, -70.0), "plates": [{"text": "GOOSE ST.", "yaw": 0.0}]},
	{"pos": Vector2(-36.5, 88.5), "plates": [{"text": "BEAK ST.", "yaw": 0.0}, {"text": "DUCKFEET ST.", "yaw": 90.0}]},
]
## Ширина проїзної частини (смуги + розділювач)
static func carriageway(type: String) -> float:
	var t: Dictionary = ROAD_TYPES[type]
	return float(t["lanes"]) * float(t["lane_width"]) + float(t["median"])


static func sidewalk_width(type: String) -> float:
	return float(ROAD_TYPES[type]["sidewalk"])


static func map_rect() -> Rect2:
	return EXTENT.grow(MAP_MARGIN)


## Віднімає інтервали cuts (Vector2 початок/кінець) від відрізка [a, b]; повертає вільні шматки
static func subtract(a: float, b: float, cuts: Array) -> Array:
	var result := []
	var cursor := a
	cuts.sort_custom(func(x, y): return x.x < y.x)
	for cut in cuts:
		var cut_start := maxf(cut.x, a)
		var cut_end := minf(cut.y, b)
		if cut_end <= cut_start:
			continue
		if cut_start > cursor:
			result.append(Vector2(cursor, cut_start))
		cursor = maxf(cursor, cut_end)
	if cursor < b:
		result.append(Vector2(cursor, b))
	return result


## Інтервали вздовж road, де смугу [band_lo, band_hi] (поперек вулиці) перетинає інша вулиця чи кільце.
## footprint = true: враховуємо ще й тротуари перпендикулярних вулиць (для меж дворів).
static func cuts_in_band(road: Dictionary, band_lo: float, band_hi: float, margin: float, footprint := false) -> Array:
	var cuts := []
	if road.has("points"):
		return cuts
	var axis: String = road["axis"]
	var a: float = road.get("sw_from", road["from"])
	var b: float = road.get("sw_to", road["to"])

	# 1) Перпендикулярні прямі вулиці
	for other in ROADS:
		if other.has("points") or other["axis"] == axis or other["name"] == road["name"]:
			continue
		var opos: float = other["pos"]
		if opos < a - 0.01 or opos > b + 0.01:
			continue
		var o_from: float = other["from"]
		var o_to: float = other["to"]
		var extra := 0.0
		if footprint:
			o_from = other.get("sw_from", o_from)
			o_to = other.get("sw_to", o_to)
			extra = sidewalk_width(other["type"])
		if not (o_from < band_hi - 0.01 and o_to > band_lo + 0.01):
			continue
		var road_half := carriageway(other["type"]) * 0.5 + extra + margin
		cuts.append(Vector2(opos - road_half, opos + road_half))

	# 2) Кільця
	for roundabout in ROUNDABOUTS:
		var c: Vector2 = roundabout["pos"]
		var radius: float = float(roundabout["radius"]) + (0.5 if footprint else 0.0)
		var along := c.x if axis == "x" else c.y
		var across := c.y if axis == "x" else c.x
		var dist := 0.0
		if across < band_lo:
			dist = band_lo - across
		elif across > band_hi:
			dist = across - band_hi
		if dist < radius:
			var circle_half := sqrt(radius * radius - dist * dist) + margin
			cuts.append(Vector2(along - circle_half, along + circle_half))

	# 3) Звивисті вулиці (Eye St.): прохід відповідної ширини там, де вона перетинає смугу
	for other in ROADS:
		if not other.has("points"):
			continue
		var points: Array = other["points"]
		var lane_width := carriageway(other["type"])
		for i in range(points.size() - 1):
			var p0: Vector2 = points[i]
			var p1: Vector2 = points[i + 1]
			var a0 := p0.y if axis == "x" else p0.x
			var a1 := p1.y if axis == "x" else p1.x
			var l0 := p0.x if axis == "x" else p0.y
			var l1 := p1.x if axis == "x" else p1.y
			var da := a1 - a0
			if absf(da) < 0.001:
				continue
			if maxf(a0, a1) <= band_lo or minf(a0, a1) >= band_hi:
				continue
			var t_in := clampf((band_lo - a0) / da, 0.0, 1.0)
			var t_out := clampf((band_hi - a0) / da, 0.0, 1.0)
			var along_in := lerpf(l0, l1, t_in)
			var along_out := lerpf(l0, l1, t_out)
			var sin_angle := absf(da) / p0.distance_to(p1)
			var lane_half := lane_width * 0.5 / maxf(sin_angle, 0.3) + margin
			cuts.append(Vector2(minf(along_in, along_out) - lane_half, maxf(along_in, along_out) + lane_half))
	return cuts


## Межі дворів: лінії за тротуарами кожної прямої вулиці, розрізані перехрестями й кільцями.
## Повертає [{a: Vector2, b: Vector2, to_road: Vector2, type: String}]; to_road вказує в бік вулиці.
static func frontages() -> Array:
	var result := []
	for road in ROADS:
		if road.has("points"):
			continue
		var type: String = road["type"]
		var axis: String = road["axis"]
		var pos: float = road["pos"]
		var a: float = road.get("sw_from", road["from"])
		var b: float = road.get("sw_to", road["to"])
		var t := FENCE_THICKNESS
		var offset := carriageway(type) * 0.5 + sidewalk_width(type) + t * 0.5
		for side in [-1.0, 1.0]:
			var line: float = pos + offset * side
			var free := subtract(a, b, cuts_in_band(road, line - t * 0.5, line + t * 0.5, t * 0.5, true))
			for seg in free:
				if seg.y - seg.x < 0.3:
					continue
				var p0 := Vector2(seg.x, line) if axis == "x" else Vector2(line, seg.x)
				var p1 := Vector2(seg.y, line) if axis == "x" else Vector2(line, seg.y)
				var to_road := Vector2(0.0, -side) if axis == "x" else Vector2(-side, 0.0)
				result.append({"a": p0, "b": p1, "to_road": to_road, "type": type})
	return result


## Тригери (Area3D у City/Triggers). watch: "player" | "duck". active: чи реагують від початку.
const TRIGGERS := [
	{"name": "L5_Escape", "rect": Rect2(-125.0, 47.0, 7.0, 5.0), "watch": "duck", "active": false},
	{"name": "L5_BeakApproach", "rect": Rect2(-30.0, -14.0, 22.0, 12.0), "watch": "player", "active": false},
]

## Перекриття шляхів на час рівня. level: у яку групу потрапляє (blockers_level_N).
const BLOCKERS := [
	{"name": "L5_DuckFeet_West", "pos": Vector2(-48.0, 101.25), "axis": "x", "length": 12.4, "level": 5},
]

## Маршрути погонь (x, y, z). Живуть окремо від MARKERS, щоб їх можна було правити без перебудови City.
## Level 5: Feathers St. на захід (по осі дороги, між клумбами й припаркованими авто),
## далі по осі Level 5 Alley (x = -92.5, двори стоять уздовж огорож по краях), потім West Exit Street за карту.
const CHASE_ROUTES := {
	"Chase_L5_": [
		Vector3(-12.0, 0.2, -12.75), Vector3(-17.5, 0.2, -17.5), Vector3(-36.5, 0.2, -17.5), Vector3(-42.0, 0.2, -12.75),
		Vector3(-47.0, 0.2, -8.0), Vector3(-88.0, 0.2, -8.0), Vector3(-92.5, 0.2, -3.0), Vector3(-92.5, 0.2, 49.5),
		Vector3(-110.0, 0.2, 49.5), Vector3(-121.5, 0.2, 49.5),
	],
}

## «Відбитки» даних. За ними гра розуміє, що місто в сцені збудоване зі старих даних.
static func roads_hash() -> int:
	return hash(str([EXTENT, ROAD_TYPES, ROADS, ROUNDABOUTS, MARKERS, MARKER_YAW_DEG, FENCE_THICKNESS]))


static func buildings_hash() -> int:
	return hash(str([roads_hash(), ZONES, LEVEL_HOUSES, ADDRESSES, BUILDING_TYPES]))

## Пішохідні переходи зі світлофором: дорога вздовж Z на road_x, перехід на висоті z
const CROSSINGS := [
	{"name": "Beak_Feathers", "road_x": -27.0, "z": -17.5, "road_half": 8.0},
]

## Маршрути транспорту (x, z). Правосторонній рух: на південь по західних смугах Beak, на північ по східних
const TRAFFIC_ROUTES := [
	{"name": "Beak_S_inner", "speed_scale": 1.0, "points": [Vector2(-29.75, -124.0), Vector2(-29.75, 80.0)]},
	{"name": "Beak_S_outer", "speed_scale": 1.1, "points": [Vector2(-33.25, -124.0), Vector2(-33.25, 80.0)]},
	{"name": "Beak_N_inner", "speed_scale": 1.0, "points": [Vector2(-24.25, 80.0), Vector2(-24.25, -124.0)]},
	{"name": "Beak_N_outer", "speed_scale": 1.1, "points": [Vector2(-20.75, 80.0), Vector2(-20.75, -124.0)]},
]

## Де лежить хліб рівня (припаси для гравця). Висота 0.5: хліб падає на землю сам
const BREAD_SPOTS := {
	"level_3": [
		Vector3(50.25, 0.5, -24.0), Vector3(50.25, 0.5, -34.0), Vector3(50.25, 0.5, -46.0),
		Vector3(47.0, 0.5, -61.0), Vector3(38.0, 0.5, -61.0),
		Vector3(44.5, 0.5, -86.0), Vector3(58.75, 0.5, -106.0),
	],
}

## Калюжі рівнів. pos = (x, z), висоту землі визначає код. radius у метрах
const PUDDLE_SPOTS := {
	"level_4": [
		{"pos": Vector2(44.0, -12.75), "radius": 1.1},
		{"pos": Vector2(30.0, -12.75), "radius": 1.4},
		{"pos": Vector2(12.0, -12.75), "radius": 1.2},
		{"pos": Vector2(-8.0, -12.75), "radius": 1.3},
		{"pos": Vector2(-17.5, -26.0), "radius": 1.3},
		{"pos": Vector2(-36.5, 6.0), "radius": 1.3},
		{"pos": Vector2(-36.2, 28.0), "radius": 1.5},
		{"pos": Vector2(-36.8, 50.0), "radius": 1.2},
		{"pos": Vector2(-36.5, 68.0), "radius": 1.4},
	],
}
