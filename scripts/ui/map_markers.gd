class_name MapMarkers
extends RefCounted

const ICON_DIR := "res://assets/ui/icons/"

static var _icons := {}


static func icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path := ICON_DIR + icon_name + ".png"
		_icons[icon_name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[icon_name]


static func gather(tree: SceneTree) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var level_manager := tree.get_first_node_in_group("level_manager") as LevelManager
	var duck := tree.get_first_node_in_group("duck") as Duck
	if level_manager != null and level_manager.destination != null:
		result.append({
			"kind": "destination", "label": level_manager.current_address,
			"pos": level_manager.destination.global_position,
			"icon": icon("destination"), "pulse": true, "always": true})
	if duck != null and duck.state != Duck.State.CARRIED:
		result.append({
			"kind": "duck", "label": "THE DUCK", "pos": duck.global_position,
			"icon": icon("duck"), "pulse": duck.state == Duck.State.CHASE, "always": true})
	for node in tree.get_nodes_in_group("duck_interests"):
		if node is Bread and is_instance_valid(node):
			result.append({
				"kind": "bread", "label": "BREAD", "pos": (node as Bread).global_position,
				"icon": icon("bread"), "pulse": false, "always": false})
	return result
