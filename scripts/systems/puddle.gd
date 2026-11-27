class_name Puddle
extends Node3D

## Калюжа: тонкий диск води, що з'являється під дощем. Приваблює качку (один раз за рівень),
## а коли в неї ступає гравець чи качка, розбризкується.

signal duck_splashed(puddle: Puddle)

var radius := 1.2
var active := false      ## калюжа «готова»: дощ уже намочив землю
var cooldown := 0.0
var hop_used := false    ## калюжа вже «вибила» качку з рук гравця
var _duck_done := false
var _material: StandardMaterial3D
var _splash: GPUParticles3D
var _flat_radius := 1.2


func _ready() -> void:
	add_to_group("duck_interests")
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	mesh.radial_segments = 20
	mesh.rings = 1
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = mesh
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color(0.14, 0.22, 0.32, 0.0)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.roughness = 0.04
	_material.metallic_specular = 1.0
	water.material_override = _material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	water.scale = Vector3(randf_range(0.85, 1.25), 1.0, randf_range(0.85, 1.25))   # нерівна форма
	_flat_radius = radius * (water.scale.x + water.scale.z) * 0.5
	_build_splash()


func _process(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)


## wetness 0..1 від погоди: калюжа поступово проявляється
func set_wetness(w: float) -> void:
	active = w > 0.5
	_material.albedo_color.a = 0.72 * w


func contains_flat(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < _flat_radius


func splash(world_pos: Vector3, strength := 1.0) -> void:
	if not active or cooldown > 0.0:
		return
	cooldown = 0.25
	AudioManager.sfx3d("puddle_splash", world_pos, linear_to_db(clampf(strength, 0.25, 1.0)))
	_splash.global_position = Vector3(world_pos.x, global_position.y + 0.03, world_pos.z)
	_splash.amount_ratio = clampf(strength, 0.3, 1.0)
	_splash.restart()


# ─────────────────────────── Інтерфейс для качки ───────────────────────────

func is_attractive_to(_duck: Node) -> bool:
	return active and not _duck_done


func get_linger_time() -> float:
	return 2.4


func on_duck_arrived(duck: Node3D) -> void:
	if _duck_done:
		return
	_duck_done = true
	remove_from_group("duck_interests")
	if duck.has_method("play_splash"):
		duck.play_splash(2.2)
	var tween := create_tween()
	for i in 3:
		tween.tween_callback(func() -> void:
			splash(duck.global_position if is_instance_valid(duck) else global_position, 1.0))
		tween.tween_interval(0.7)
	duck_splashed.emit(self)


func _build_splash() -> void:
	_splash = GPUParticles3D.new()
	_splash.name = "Splash"
	_splash.amount = 24
	_splash.lifetime = 0.6
	_splash.one_shot = true
	_splash.explosiveness = 1.0
	_splash.emitting = false
	_splash.local_coords = false
	_splash.visibility_aabb = AABB(Vector3(-3.0, -1.0, -3.0), Vector3(6.0, 4.0, 6.0))
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3.UP
	material.spread = 55.0
	material.initial_velocity_min = 1.8
	material.initial_velocity_max = 3.6
	material.gravity = Vector3(0.0, -9.8, 0.0)
	_splash.process_material = material
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.6, 0.75, 0.95, 0.8)
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = drop_material
	_splash.draw_pass_1 = drop
	add_child(_splash)
