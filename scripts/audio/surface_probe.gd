class_name SurfaceProbe
extends RefCounted

## Тип поверхні під ногами: asphalt, sidewalk, grass, puddle (лише те, що реально є на рівнях).
## Визначається за іменем колайдера, який будує генератор міста (…Road…, …Sidewalk…, Ground).

static var _park_rect := Rect2()
static var _park_known := false


static func surface_at(position: Vector3, world: World3D, tree: SceneTree) -> String:
	for node in tree.get_nodes_in_group("duck_interests"):
		var puddle := node as Puddle
		if puddle != null and puddle.active and puddle.contains_flat(position):
			return "puddle"
	var space := world.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.4, position + Vector3.DOWN * 1.2)
	query.collision_mask = 1                      # шар World
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return "sidewalk"
	return classify(str((hit["collider"] as Node).name), position)


static func classify(collider_name: String, position: Vector3) -> String:
	var lowered := collider_name.to_lower()
	if lowered.contains("sidewalk"):
		return "sidewalk"
	if lowered.contains("road") or lowered.contains("median") or lowered.contains("roundabout") or lowered.contains("alley") or lowered.contains("crossing"):
		return "asphalt"
	if lowered.contains("ground") or lowered.contains("terrain"):
		return "sidewalk" if _on_park_path(position) else "grass"
	return "sidewalk"


## Доріжки й майданчик у парку: тверде покриття посеред газону
static func _on_park_path(position: Vector3) -> bool:
	if not _park_known:
		_park_known = true
		for zone in CityLayout.ZONES:
			if str(zone.get("name", "")).to_lower() == "park":
				_park_rect = zone["rect"]
	if _park_rect.size == Vector2.ZERO or not _park_rect.has_point(Vector2(position.x, position.z)):
		return false
	var center := _park_rect.get_center()
	return absf(position.x - center.x) < 2.9 or absf(position.z - center.y) < 2.9 \
		or Vector2(position.x - center.x, position.z - center.y).length() < 10.5
