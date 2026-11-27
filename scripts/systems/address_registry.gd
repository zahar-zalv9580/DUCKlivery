class_name AddressRegistry
extends RefCounted

## Зв'язує логічний ID адреси з реальними вузлами згенерованого міста.
## Будується скануванням сцени при запуску, тому ніколи не віддає застарілих координат.

class Entry:
	var id := ""
	var display := ""
	var marker_name := ""
	var marker: Marker3D                    # точка доставки (тротуар перед будинком)
	var house: Node3D                       # будинок із міткою address_marker
	var problems: Array[String] = []        # структурні: немає маркера чи будинку
	var nav_problems: Array[String] = []    # навігаційні: адреса недосяжна

	func is_valid() -> bool:
		return problems.is_empty() and nav_problems.is_empty()


var _entries := {}


func build(city: Node3D) -> void:
	_entries.clear()
	var buildings := city.get_node_or_null("Buildings")
	var spawn_points := city.get_node_or_null("SpawnPoints")
	for id in CityLayout.ADDRESSES:
		var info: Dictionary = CityLayout.ADDRESSES[id]
		var entry := Entry.new()
		entry.id = id
		entry.display = info["display"]
		entry.marker_name = info["marker"]
		if spawn_points != null:
			entry.marker = spawn_points.get_node_or_null(entry.marker_name) as Marker3D
		if entry.marker == null:
			entry.problems.append("немає маркера %s (CityBuilder → Build Terrain And Roads)" % entry.marker_name)
		if buildings != null:
			for building in buildings.get_children():
				if building.has_meta("address_marker") and building.get_meta("address_marker") == entry.marker_name:
					entry.house = building
					break
		if entry.house == null:
			entry.problems.append("немає будинку для %s (BuildingsBuilder → Build Buildings)" % entry.marker_name)
		_entries[id] = entry


func has_address(id: String) -> bool:
	return _entries.has(id)


func get_entry(id: String) -> Entry:
	return _entries.get(id)


func ids() -> Array:
	return _entries.keys()


## Перевіряє, що від from_pos до кожної адреси є шлях по навмешу
func validate_navigation(map: RID, from_pos: Vector3) -> void:
	for id in _entries:
		var entry: Entry = _entries[id]
		entry.nav_problems.clear()
		if entry.marker == null:
			continue
		var target := entry.marker.global_position
		var path := NavigationServer3D.map_get_path(map, from_pos, target, true)
		if path.is_empty():
			entry.nav_problems.append("шляху немає")
			continue
		var last := path[path.size() - 1]
		var gap := Vector2(last.x - target.x, last.z - target.z).length()
		if gap > 3.0:
			entry.nav_problems.append("шлях закінчується за %.1f м від адреси" % gap)


func report() -> String:
	var lines: Array[String] = ["── Реєстр адрес ──"]
	for id in _entries:
		var entry: Entry = _entries[id]
		var status := "OK" if entry.is_valid() else "ПРОБЛЕМА: " + "; ".join(entry.problems + entry.nav_problems)
		lines.append("%s (%s): %s" % [id, entry.display, status])
	return "\n".join(lines)
