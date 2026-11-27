@tool
extends EditorScript

## Script Editor → File → Run (Ctrl+Shift+X): створює п'ять рівнів у res://resources/levels/

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://resources/levels")
	var defs := [
		{"id": "level_1", "name": "JUST A DUCK", "dest": "FEATHERS_12A", "t2": 120.0, "t1": 240.0,
			"desc": "Tutorial: short walk, almost no hazards.", "blockers": [], "triggers": []},
		{"id": "level_2", "name": "WHY DID THE DUCK CROSS THE ROAD?", "dest": "BEAK_124", "t2": 180.0, "t1": 360.0,
			"desc": "Cross the Beak St. highway with the duck.", "blockers": [], "triggers": []},
		{"id": "level_3", "name": "NO DUCKS DELIVERY!", "dest": "GOOSE_67", "t2": 240.0, "t1": 420.0,
			"desc": "The duck refuses to walk down Eye St.", "blockers": [], "triggers": []},
		{"id": "level_4", "name": "RAINY DAY", "dest": "BEAK_12", "t2": 120.0, "t1": 210.0,
			"desc": "Rain and puddles, time pressure.", "blockers": [], "triggers": []},
		{"id": "level_5", "name": "THE DUCKSCAPE", "dest": "DUCKFEET_1", "t2": 300.0, "t1": 480.0,
			"desc": "The duck bolts into the alley. Catch it.",
			"blockers": ["blockers_level_5"], "triggers": ["L5_BeakApproach", "L5_Escape"]},
	]
	for d in defs:
		var data := DeliveryLevelData.new()
		data.level_id = d["id"]
		data.level_name = d["name"]
		data.description = d["desc"]
		data.destination_id = d["dest"]
		data.time_for_2_points = d["t2"]
		data.time_for_1_point = d["t1"]
		data.enabled_blockers.assign(d["blockers"])
		data.active_triggers.assign(d["triggers"])
		var err := ResourceSaver.save(data, "res://resources/levels/%s.tres" % d["id"])
		print("Рівень %s: %s" % [d["id"], "OK" if err == OK else "ПОМИЛКА %d" % err])
