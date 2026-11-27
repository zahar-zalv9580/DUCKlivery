class_name DeliveryDestination
extends Node3D

## Точка доставки: світний майданчик із променем, іконкою качки й адресою над ним.
## Спрацьовує, коли качка (або гравець, що її несе) входить у зону.

signal delivered   # качка в зоні, умови виконані

const C_MARK := Color(0.4, 1.0, 0.55)
const C_MARK_DIM := Color(0.16, 0.34, 0.22)

@onready var zone: Area3D = $Zone
@onready var label: Label3D = $Marker/Label3D
@onready var ring: MeshInstance3D = $Marker/Ring
@onready var beam: MeshInstance3D = $Marker/Beam
@onready var icon: Node3D = $Marker/Icon

var active := false
var _duck: Duck
var _player: Player
var _address := ""
var _t := 0.0
var _mark_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D


func _ready() -> void:
	_mark_mat = ring.material_override as StandardMaterial3D
	_beam_mat = beam.material_override as StandardMaterial3D
	label.text = _address
	_apply_visual_state()


func setup(duck: Duck, player: Player) -> void:
	_duck = duck
	_player = player


func set_address(text: String) -> void:
	_address = text
	if is_node_ready():
		label.text = text


func set_active(value: bool) -> void:
	active = value
	if is_node_ready():
		_apply_visual_state()


## Пульс, обертання кільця й погойдування іконки
func _process(delta: float) -> void:
	_t += delta
	ring.rotate_y(delta * (2.6 if active else 0.6))
	icon.position.y = 3.5 + sin(_t * 2.0) * 0.16
	var pulse := 0.5 + 0.5 * sin(_t * 3.2)
	if active:
		_mark_mat.emission_energy_multiplier = 2.4 + pulse * 1.8
		_beam_mat.emission_energy_multiplier = 1.2 + pulse * 0.9
		_beam_mat.albedo_color.a = 0.2 + pulse * 0.1
	else:
		_mark_mat.emission_energy_multiplier = 1.0
		_beam_mat.emission_energy_multiplier = 0.5
		_beam_mat.albedo_color.a = 0.11


func _apply_visual_state() -> void:
	var c := C_MARK if active else C_MARK_DIM
	_mark_mat.albedo_color = c
	_mark_mat.emission = c


func _physics_process(_delta: float) -> void:
	if not active or _duck == null:
		return

	var bodies := zone.get_overlapping_bodies()

	# 1) Качка сама в зоні (йде за гравцем, або її кинули)
	var duck_inside := bodies.has(_duck)
	# 2) Качка в руках: її колізія вимкнена, тож перевіряємо гравця, який її несе
	var carried_inside := _player != null and bodies.has(_player) and _player.held_duck == _duck

	if duck_inside or carried_inside:
		active = false   # спрацьовуємо один раз
		delivered.emit()
