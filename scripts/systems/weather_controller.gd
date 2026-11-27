class_name WeatherController
extends LevelSystem

## Погода: дощ (частинки, звук, світло й небо) і «мокрі» дороги.
## Вмикається конфігом рівня (weather = "rain"), прибирається при завантаженні будь-якого рівня.

@export var world_environment: WorldEnvironment
@export var sun: DirectionalLight3D
@export var rain_stream: AudioStream             ## звук дощу (з'явиться разом із SFX), порожньо = без звуку
@export var wet_roughness := 0.22
@export var wet_darken := 0.62
@export var fade_in_time := 2.5
@export var fade_out_time := 3.0

var is_raining := false
var intensity := 0.0
var wetness := 0.0   ## 0 суха … 1 мокра (читають калюжі)

var _player: Player
var _rain: GPUParticles3D
var _audio: AudioStreamPlayer
var _tween: Tween
var _surfaces: Array[Dictionary] = []
var _surfaces_collected := false
var _env_saved := {}
var _sun_saved := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # дощ іде й під екраном результатів
	add_to_group("weather")
	_player = get_tree().get_first_node_in_group("player") as Player
	_build_rain()
	_audio = AudioStreamPlayer.new()
	_audio.name = "RainAudio"
	add_child(_audio)
	_store_environment()
	_connect_level_manager.call_deferred()


func _process(_delta: float) -> void:
	if _rain != null and _rain.emitting and _player != null:
		_rain.global_position = _player.global_position + Vector3(0.0, 14.0, 0.0)


func configure_level(data: DeliveryLevelData) -> void:
	if data.weather == "rain":
		start_rain(data.rain_intensity)


func clear_level() -> void:
	_stop_immediately()


# ──────────────────────────────── Керування ────────────────────────────────

func start_rain(level_intensity: float) -> void:
	intensity = clampf(level_intensity, 0.1, 1.0)
	is_raining = true
	_collect_surfaces()
	_rain.amount = int(1500.0 + 3500.0 * intensity)
	_rain.emitting = true
	if rain_stream != null:
		_audio.stream = rain_stream
		_audio.volume_db = lerpf(-20.0, -6.0, intensity)
		_audio.play()
	_fade_wetness(1.0, fade_in_time)


func stop_rain(fade: float) -> void:
	is_raining = false
	_rain.emitting = false   # краплі, що вже летять, долітають
	if _audio.playing:
		var tween := create_tween()
		tween.tween_property(_audio, "volume_db", -40.0, fade)
		tween.tween_callback(_audio.stop)
	_fade_wetness(0.0, fade)


func _stop_immediately() -> void:
	if _tween != null:
		_tween.kill()
	is_raining = false
	_rain.emitting = false
	_audio.stop()
	_apply_wetness(0.0)


func _fade_wetness(target: float, duration: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply_wetness, wetness, target, duration)


func _connect_level_manager() -> void:
	var manager := get_tree().get_first_node_in_group("level_manager") as LevelManager
	if manager != null:
		manager.state_changed.connect(_on_level_state_changed)


func _on_level_state_changed(new_state: LevelManager.State) -> void:
	# Доставку завершено (успіх чи провал): дощ поступово стихає
	if is_raining and (new_state == LevelManager.State.COMPLETED or new_state == LevelManager.State.FAILED):
		stop_rain(fade_out_time)


# ───────────────────────────── Вигляд світу ─────────────────────────────

func _store_environment() -> void:
	if world_environment != null and world_environment.environment != null:
		var env := world_environment.environment
		_env_saved = {
			"ambient": env.ambient_light_energy,
			"exposure": env.tonemap_exposure,
			"fog_enabled": env.fog_enabled,
			"fog_density": env.fog_density,
			"fog_color": env.fog_light_color,
		}
		var sky := _sky_material(env)
		if sky != null:
			_env_saved["sky_top"] = sky.sky_top_color
			_env_saved["sky_horizon"] = sky.sky_horizon_color
			_env_saved["ground_horizon"] = sky.ground_horizon_color
			_env_saved["ground_bottom"] = sky.ground_bottom_color
	if sun != null:
		_sun_saved = {"energy": sun.light_energy, "color": sun.light_color}


func _sky_material(env: Environment) -> ProceduralSkyMaterial:
	if env.sky == null:
		return null
	return env.sky.sky_material as ProceduralSkyMaterial


## w: 0 суха … 1 мокра. Усе, що змінюємо, плавно інтерполюється від збережених «сухих» значень
func _apply_wetness(w: float) -> void:
	wetness = w
	var gray := Color(0.55, 0.6, 0.66)

	if world_environment != null and world_environment.environment != null and not _env_saved.is_empty():
		var env := world_environment.environment
		env.ambient_light_energy = lerpf(float(_env_saved["ambient"]), float(_env_saved["ambient"]) * 0.75, w)
		env.tonemap_exposure = lerpf(float(_env_saved["exposure"]), float(_env_saved["exposure"]) * 0.9, w)
		env.fog_enabled = bool(_env_saved["fog_enabled"]) or w > 0.01
		env.fog_light_color = (_env_saved["fog_color"] as Color).lerp(gray, w)
		env.fog_density = lerpf(float(_env_saved["fog_density"]), 0.004 + 0.012 * intensity, w)
		var sky := _sky_material(env)
		if sky != null and _env_saved.has("sky_top"):
			sky.sky_top_color = (_env_saved["sky_top"] as Color).lerp(Color(0.36, 0.4, 0.46), w)
			sky.sky_horizon_color = (_env_saved["sky_horizon"] as Color).lerp(gray, w)
			sky.ground_horizon_color = (_env_saved["ground_horizon"] as Color).lerp(gray, w)
			sky.ground_bottom_color = (_env_saved["ground_bottom"] as Color).lerp(Color(0.2, 0.22, 0.25), w)

	if sun != null and not _sun_saved.is_empty():
		sun.light_energy = lerpf(float(_sun_saved["energy"]), float(_sun_saved["energy"]) * 0.35, w)
		sun.light_color = (_sun_saved["color"] as Color).lerp(Color(0.75, 0.8, 0.9), w)

	for surface in _surfaces:
		var material: StandardMaterial3D = surface["material"]
		var albedo: Color = surface["albedo"]
		var factor := wet_darken if surface["gloss"] else 0.8
		var darker := Color(albedo.r * factor, albedo.g * factor, albedo.b * factor, albedo.a)
		material.albedo_color = albedo.lerp(darker, w)
		if surface["gloss"]:
			material.roughness = lerpf(float(surface["roughness"]), wet_roughness, w)
			material.metallic_specular = lerpf(float(surface["specular"]), 0.9, w)


## Збираємо матеріали доріг (глянцюються й темнішають) і землі (лише темнішає)
func _collect_surfaces() -> void:
	if _surfaces_collected:
		return
	_surfaces_collected = true
	var city := get_tree().get_first_node_in_group("city")
	if city == null:
		return
	var seen := {}
	for container_name in ["Roads", "Terrain"]:
		var container := city.get_node_or_null(container_name)
		if container == null:
			continue
		for node in container.find_children("*", "MeshInstance3D", true, false):
			var material := (node as MeshInstance3D).material_override as StandardMaterial3D
			if material == null or seen.has(material):
				continue
			seen[material] = true
			_surfaces.append({
				"material": material,
				"albedo": material.albedo_color,
				"roughness": material.roughness,
				"specular": material.metallic_specular,
				"gloss": container_name == "Roads",
			})


# ──────────────────────────────────── Дощ ────────────────────────────────────

func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 3000
	_rain.lifetime = 0.8
	_rain.preprocess = 0.8
	_rain.local_coords = false
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-25.0, -20.0, -25.0), Vector3(50.0, 25.0, 50.0))

	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(18.0, 0.5, 18.0)
	material.direction = Vector3(0.12, -1.0, 0.0)
	material.spread = 2.0
	material.initial_velocity_min = 17.0
	material.initial_velocity_max = 21.0
	material.gravity = Vector3(0.0, -6.0, 0.0)
	_rain.process_material = material

	var streak := QuadMesh.new()
	streak.size = Vector2(0.02, 0.6)
	var streak_material := StandardMaterial3D.new()
	streak_material.albedo_color = Color(0.75, 0.85, 1.0, 0.35)
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	streak_material.billboard_keep_scale = true
	streak_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = streak_material
	_rain.draw_pass_1 = streak
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
