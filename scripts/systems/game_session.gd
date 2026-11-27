extends Node

## Прогрес сесії (автозавантаження GameSession). PERSIST = true зберігає прогрес на диск.
signal changed

const PERSIST := false
const SAVE_PATH := "user://progress.json"

var results := {}   ## level_id → {"completed": true, "stars": 5, "best_time": 83.2, "runs": 2}


func _ready() -> void:
	if PERSIST:
		load_from_disk()


func record(level_id: String, result: Dictionary) -> bool:
	var previous: Dictionary = results.get(level_id, {})
	var new_stars: int = result["stars"]
	var previous_stars := int(previous.get("stars", 0))
	var new_time: float = result["time"]
	var fastest := new_time
	if previous.has("best_time"):
		fastest = minf(new_time, float(previous["best_time"]))
	results[level_id] = {
		"completed": true,
		"stars": maxi(new_stars, previous_stars),
		"best_time": fastest,
		"quality": maxi(int(result.get("quality", 0)), int(previous.get("quality", 0))),
		"runs": int(previous.get("runs", 0)) + 1,
	}
	changed.emit()
	if PERSIST:
		save_to_disk()
	return new_stars > previous_stars


func completed_count(ids: Array) -> int:
	var count := 0
	for id in ids:
		if is_completed(id):
			count += 1
	return count


func total_stars(ids: Array) -> int:
	var total := 0
	for id in ids:
		total += stars(id)
	return total


## Середня збережена якість качки за пройденими рівнями (відсотки)
func average_quality(ids: Array) -> int:
	var total := 0
	var count := 0
	for id in ids:
		if is_completed(id):
			total += int((results[id] as Dictionary).get("quality", 0))
			count += 1
	return roundi(float(total) / maxf(float(count), 1.0))


func is_completed(level_id: String) -> bool:
	return bool((results.get(level_id, {}) as Dictionary).get("completed", false))


func stars(level_id: String) -> int:
	return int((results.get(level_id, {}) as Dictionary).get("stars", 0))


func best_time(level_id: String) -> float:
	return float((results.get(level_id, {}) as Dictionary).get("best_time", 0.0))


func runs(level_id: String) -> int:
	return int((results.get(level_id, {}) as Dictionary).get("runs", 0))


func reset() -> void:
	stats.clear()
	results.clear()
	changed.emit()
	if PERSIST:
		save_to_disk()


func save_to_disk() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(results))


func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		results = parsed

var stats := {}   ## лічильники для фінального екрана: "bread_consumed", ...


func add_stat(stat_name: String, amount := 1) -> void:
	stats[stat_name] = int(stats.get(stat_name, 0)) + amount
	changed.emit()


func stat(stat_name: String) -> int:
	return int(stats.get(stat_name, 0))
