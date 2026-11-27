class_name MenuBackdrop
extends Node3D

## 3D-фон головного меню: те саме місто, що й у грі. Камера дуже повільно й плавно хитається дугою
## навколо качки на майданчику біля фонтану в парку (петля ~2,5 хв, без швів), а качка стоїть і потроху повертається до глядача.
## Усе вантажиться у фоні (threaded): поки не готове, меню показує свій 2D-фон.

signal ready_to_show

const CITY_PATH := "res://scenes/city/city.tscn"
const DUCK_MODEL := "res://assets/models/duck/duck.glb"

const FOUNTAIN := Vector3(16.5, 0.0, 46.625)         # центр парку (CityLayout.ZONES → Park)
const DUCK_POSITION := Vector3(16.5, 0.05, 54.6)     # качка на майданчику, фонтан у неї за спиною
const LOOP_SECONDS := 150.0                          # повний цикл руху камери
const ARC_DEGREES := 34.0                            # на скільки градусів камера хитається в один бік
const BASE_ANGLE_DEGREES := 0.0                      # 0 = камера строго на південь від качки (+Z), фонтан позаду
const RADIUS := 3.7
const FRAME_SHIFT := 1.05                            # на скільки метрів зсунути кадр, щоб качка стояла лівіше (праворуч меню)

var _camera: Camera3D
var _duck: Node3D
var _time := 0.0
var _loaded := false
var _failed := false


func _ready() -> void:
	_build_environment()
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.1
	_camera.far = 400.0
	add_child(_camera)
	_camera.current = true
	_update_camera(0.0)
	ResourceLoader.load_threaded_request(CITY_PATH)
	ResourceLoader.load_threaded_request(DUCK_MODEL)


## Те саме світло й небо, що в рівнях (скопійовано з level_01.tscn)
func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(
		Basis(Vector3(0.70710677, 0.0, -0.70710677), Vector3(-0.35355338, 0.8660254, -0.35355338), Vector3(0.6123724, 0.5, 0.6123724)),
		Vector3(-50.0, -30.0, 0.0))
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 0.95
	sun.shadow_enabled = bool(GameSettings.get_value("shadows"))
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.62
	environment.ambient_light_color = Color(0.72, 0.82, 1.0)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.58, 0.69, 0.82)
	environment.fog_density = 0.0014
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.04
	environment.adjustment_saturation = 1.06
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	# м'яке розмиття далекого плану (лише Forward+/Mobile; у Compatibility ігнорується)
	var attributes := CameraAttributesPractical.new()
	attributes.dof_blur_far_enabled = true
	attributes.dof_blur_far_distance = 16.0
	attributes.dof_blur_far_transition = 30.0
	attributes.dof_blur_amount = 0.06
	world_environment.camera_attributes = attributes
	add_child(world_environment)


func _process(delta: float) -> void:
	if not _loaded:
		_poll_loading()
		return
	_time += delta
	_update_camera(delta)
	_update_duck(delta)


func _poll_loading() -> void:
	if _failed:
		return
	var city_status := ResourceLoader.load_threaded_get_status(CITY_PATH)
	var duck_status := ResourceLoader.load_threaded_get_status(DUCK_MODEL)
	if city_status == ResourceLoader.THREAD_LOAD_FAILED or duck_status == ResourceLoader.THREAD_LOAD_FAILED \
			or city_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or duck_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_failed = true
		push_warning("MenuBackdrop: не вдалося завантажити місто або качку, лишається 2D-фон")
		return
	if city_status != ResourceLoader.THREAD_LOAD_LOADED or duck_status != ResourceLoader.THREAD_LOAD_LOADED:
		return
	var city := (ResourceLoader.load_threaded_get(CITY_PATH) as PackedScene).instantiate()
	add_child(city)
	_make_static(city)
	var duck_scene := ResourceLoader.load_threaded_get(DUCK_MODEL) as PackedScene
	_duck = Node3D.new()
	_duck.position = DUCK_POSITION
	add_child(_duck)
	var model := duck_scene.instantiate() as Node3D
	model.transform = Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)), Vector3.ZERO)   # як у duck.tscn
	_duck.add_child(model)
	_loaded = true
	_update_camera(0.0)
	ready_to_show.emit()


## Місто тут лише декорація: навігація, зіткнення й скрипти-спостерігачі не потрібні
func _make_static(root: Node) -> void:
	for body in root.find_children("*", "CollisionObject3D", true, false):
		(body as CollisionObject3D).collision_layer = 0
		(body as CollisionObject3D).collision_mask = 0
	for region in root.find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).enabled = false


func _update_camera(_delta: float) -> void:
	var phase := TAU * _time / LOOP_SECONDS
	var angle := deg_to_rad(BASE_ANGLE_DEGREES) + deg_to_rad(ARC_DEGREES) * sin(phase)
	var radius := RADIUS + 0.45 * sin(phase * 2.0 + 1.1)
	var height := 1.05 + 0.2 * sin(phase * 2.0 - 0.6)
	var camera_position := DUCK_POSITION + Vector3(sin(angle) * radius, height, cos(angle) * radius)
	var look_target := DUCK_POSITION + Vector3(0.0, 0.82, 0.0)       # трохи вище качки, щоб у кадрі були дерева й будинки
	var forward := (look_target - camera_position).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	_camera.global_position = camera_position
	_camera.look_at(look_target + right * FRAME_SHIFT, Vector3.UP)


## Качка стоїть, ледь погойдується й повільно повертається до камери
func _update_duck(delta: float) -> void:
	if _duck == null:
		return
	var to_camera := _camera.global_position - _duck.global_position
	var target_yaw := atan2(-to_camera.x, -to_camera.z)
	_duck.rotation.y = lerp_angle(_duck.rotation.y, target_yaw, 1.0 - exp(-delta * 0.9))
	_duck.position.y = DUCK_POSITION.y + sin(_time * 1.6) * 0.012
