class_name SurveillanceCamera
extends Node3D

## Камера спостереження: повільно сканує сектор. Бачить гравця й качку в зоні Eye Street:
## тоді стежить за ними, а лінза червоніє. Виявлення геометричне (кут і відстань), без зору.

@export var base_yaw := 0.0
@export var sweep := 0.7                ## радіан: розмах сканування в обидва боки
@export var sweep_speed := 0.6
@export var view_range := 22.0
@export var half_fov := 0.56            ## радіан (≈ 32°)

var phase := 0.0
var system: EyeStreetSystem

var _head: Node3D
var _lens_material: StandardMaterial3D
var _yaw := 0.0
var _time := 0.0
var _alert := 0.0
var _servo_timer := 0.0
var _last_audio_yaw := 0.0
var _check_timer := 0.0
var _tracked: Node3D


func _ready() -> void:
	var dark := Color(0.15, 0.16, 0.2)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.09
	pole.height = 4.6
	pole.radial_segments = 8
	pole.rings = 1
	_add_mesh(self, "Pole", pole, Vector3(0.0, 2.3, 0.0), dark)

	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	_head.position = Vector3(0.0, 4.65, 0.0)
	var housing := BoxMesh.new()
	housing.size = Vector3(0.5, 0.4, 0.9)
	_add_mesh(_head, "Housing", housing, Vector3(0.0, 0.0, 0.1), Color(0.3, 0.32, 0.36))

	var lens := SphereMesh.new()
	lens.radius = 0.13
	lens.height = 0.26
	lens.radial_segments = 10
	lens.rings = 5
	var lens_instance := MeshInstance3D.new()
	lens_instance.name = "Lens"
	lens_instance.mesh = lens
	_lens_material = StandardMaterial3D.new()
	lens_instance.material_override = _lens_material
	_head.add_child(lens_instance)
	lens_instance.position = Vector3(0.0, 0.0, 0.58)

	_yaw = base_yaw
	_time = phase


func _physics_process(delta: float) -> void:
	_time += delta
	_check_timer -= delta
	_alert = maxf(_alert - delta, 0.0)
	if _check_timer <= 0.0:
		_check_timer = 0.2
		_look_for_targets()

	if _alert > 0.0 and is_instance_valid(_tracked):
		var to_target := _tracked.global_position - _head.global_position
		_yaw = lerp_angle(_yaw, atan2(to_target.x, to_target.z), 1.0 - exp(-5.0 * delta))
	else:
		var sweep_yaw := base_yaw + sin(_time * sweep_speed) * sweep
		_yaw = lerp_angle(_yaw, sweep_yaw, 1.0 - exp(-2.0 * delta))
	_head.rotation.y = _yaw
	_update_lens()
	# серво-шум на розворотах і сигнал, коли камера щось помітила
	_servo_timer -= delta
	if _servo_timer <= 0.0 and absf(angle_difference(_head.rotation.y, _last_audio_yaw)) > 0.12:
		_servo_timer = 1.4
		_last_audio_yaw = _head.rotation.y
		AudioManager.sfx3d("camera_servo", _head.global_position)


func _look_for_targets() -> void:
	if system == null:
		return
	for target in [system.player, system.duck]:
		var node := target as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var to_target := node.global_position - _head.global_position
		to_target.y = 0.0
		var distance := to_target.length()
		if distance > view_range or distance < 0.5:
			continue
		var forward := _head.global_transform.basis.z
		forward.y = 0.0
		if forward.normalized().angle_to(to_target.normalized()) > half_fov:
			continue
		if not system.is_in_zone(node.global_position):
			continue
		if _alert <= 0.0:
			AudioManager.sfx3d("camera_alert", _head.global_position)
		_alert = 1.5
		_tracked = node
		return


func _update_lens() -> void:
	var seeing := _alert > 0.0
	var color := Color(1.0, 0.1, 0.1) if seeing else Color(0.2, 1.0, 0.3)
	_lens_material.albedo_color = color
	_lens_material.emission_enabled = true
	_lens_material.emission = color
	_lens_material.emission_energy_multiplier = (2.5 + sin(_time * 14.0)) if seeing else 1.0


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
