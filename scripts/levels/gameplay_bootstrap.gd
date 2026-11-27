class_name GameplayBootstrap
extends Node

## Підстраховка сцени: додає системи та перевіряє зв'язки, якщо сцена збережена без цих вузлів.
const SYSTEMS := [
	{"name": "TrafficManager", "script": preload("res://scripts/vehicles/traffic_manager.gd")},
	{"name": "WeatherController", "script": preload("res://scripts/systems/weather_controller.gd")},
	{"name": "BreadSystem", "script": preload("res://scripts/systems/bread_system.gd")},
	{"name": "PuddleSystem", "script": preload("res://scripts/systems/puddle_system.gd")},
	{"name": "EyeStreetSystem", "script": preload("res://scripts/systems/eye_street_system.gd")},
	{"name": "ChaseDirector", "script": preload("res://scripts/systems/chase_director.gd")},
	{"name": "AmbienceController", "script": preload("res://scripts/audio/ambience_controller.gd")},
]
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const DUCK_SCENE := preload("res://scenes/duck/duck.tscn")
const DESTINATION_SCENE := preload("res://scenes/props/delivery_destination.tscn")
const EXTRA_SCENES: Array[String] = [
	"res://scenes/ui/pause_menu.tscn",
]
const COMPASS_SCRIPT := preload("res://scripts/ui/compass_hud.gd")
const PROMPT_SCRIPT := preload("res://scripts/ui/prompt_hud.gd")

func _ready() -> void:
	call_deferred("_restore_systems")

func _restore_systems() -> void:
	var scene_root := self
	var manager := scene_root.get_node_or_null("LevelManager") as LevelManager
	var city := scene_root.get_node_or_null("City") as City
	var player := scene_root.get_node_or_null("Player") as Player
	var duck := scene_root.get_node_or_null("Duck") as Duck
	var delivery := scene_root.get_node_or_null("DeliveryManager") as DeliveryManager
	var destination := scene_root.get_node_or_null("DeliveryDestination") as DeliveryDestination
	var environment := scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if player == null:
		player = PLAYER_SCENE.instantiate() as Player
		player.name = "Player"
		player.set_script(load("res://scripts/player/player.gd"))
		scene_root.add_child(player)
	if duck == null:
		duck = DUCK_SCENE.instantiate() as Duck
		duck.name = "Duck"
		duck.follow_target = player
		scene_root.add_child(duck)
	if destination == null:
		destination = DESTINATION_SCENE.instantiate() as DeliveryDestination
		destination.name = "DeliveryDestination"
		scene_root.add_child(destination)
	if delivery == null:
		delivery = DeliveryManager.new()
		delivery.name = "DeliveryManager"
		delivery.player = player
		delivery.duck = duck
		delivery.destination = destination
		scene_root.add_child(delivery)
	if city == null or player == null or duck == null or delivery == null or destination == null:
		push_error("GameplayBootstrap: required gameplay references could not be created")
		return
	if manager.levels.is_empty():
		for i in range(1, 6):
			var data := load("res://resources/levels/level_%d.tres" % i) as DeliveryLevelData
			if data != null:
				manager.levels.append(data)
	manager.city = city
	manager.player = player
	manager.duck = duck
	manager.delivery = delivery
	manager.destination = destination
	manager.world_environment = environment
	if manager.get_parent() == null:
		scene_root.add_child(manager)
	if delivery.player == null:
		delivery.player = player
	if delivery.duck == null:
		delivery.duck = duck
	if city.address_registry == null:
		city.address_registry = AddressRegistry.new()
		city.address_registry.build(city)
	for entry in SYSTEMS:
		var system_name := str(entry["name"])
		if scene_root.has_node(system_name):
			continue
		var system := (entry["script"] as Script).new() as Node
		system.name = system_name
		if system is WeatherController:
			(system as WeatherController).world_environment = environment
			(system as WeatherController).sun = scene_root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		scene_root.add_child(system)
		print("GameplayBootstrap: restored missing %s in the running scene" % system_name)
	for packed_path in EXTRA_SCENES:
		var scene_name := packed_path.get_file().get_basename()
		if scene_root.has_node(scene_name):
			continue
		var packed_scene := load(packed_path) as PackedScene
		if packed_scene == null:
			push_error("GameplayBootstrap: failed to load %s" % packed_path)
			continue
		var scene_instance := packed_scene.instantiate()
		scene_instance.name = scene_name
		scene_root.add_child(scene_instance)
	if not scene_root.has_node("MapUI"):
		var map_script := load("res://scripts/ui/map_ui.gd") as Script
		var map_layer := map_script.new() as MapUI
		map_layer.name = "MapUI"
		map_layer.manager = delivery
		map_layer.factory_marker = city.get_spawn("Factory")
		scene_root.add_child(map_layer)
	if not scene_root.has_node("DeliveryUI"):
		var ui_script := load("res://scripts/ui/delivery_ui.gd") as Script
		var delivery_layer := ui_script.new() as CanvasLayer
		delivery_layer.name = "DeliveryUI"
		delivery_layer.set("manager", delivery)
		scene_root.add_child(delivery_layer)
	if not scene_root.has_node("EndScreen"):
		var end_screen_script := load("res://scripts/ui/end_screen.gd") as Script
		var end_screen := end_screen_script.new() as EndScreen
		end_screen.name = "EndScreen"
		end_screen.level_manager = manager
		scene_root.add_child(end_screen)
	if not scene_root.has_node("CompassHUD"):
		var compass := COMPASS_SCRIPT.new() as CompassHUD
		compass.name = "CompassHUD"
		scene_root.add_child(compass)
	if not scene_root.has_node("PromptHud"):
		var prompts := PROMPT_SCRIPT.new() as PromptHud
		prompts.name = "PromptHud"
		scene_root.add_child(prompts)
