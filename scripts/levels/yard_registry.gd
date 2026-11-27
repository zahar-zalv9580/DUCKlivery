class_name YardRegistry
extends RefCounted

## Двори будинків: опукла оболонка кінців стін Yard_<n>_*. Потрібні для перевірки маршрутів
## (качка не має бігти крізь двори) і для тестів.


## [{"serial": "37", "hull": PackedVector2Array}, ...]
static func polygons(city: Node) -> Array:
	var groups := {}
	for body in city.find_children("Yard_*", "StaticBody3D", true, false):
		var serial := String(body.name).split("_")[1]
		var shape_node := (body as StaticBody3D).get_child(0) as CollisionShape3D
		var box := shape_node.shape as BoxShape3D if shape_node != null else null
		if box == null:
			continue
		var half := box.size.z * 0.5
		var axis: Vector3 = (body as Node3D).global_transform.basis.z
		var center: Vector3 = (body as Node3D).global_position
		if not groups.has(serial):
			groups[serial] = []
		groups[serial].append(Vector2(center.x + axis.x * half, center.z + axis.z * half))
		groups[serial].append(Vector2(center.x - axis.x * half, center.z - axis.z * half))
	var result := []
	for serial in groups:
		result.append({"serial": serial, "hull": Geometry2D.convex_hull(PackedVector2Array(groups[serial]))})
	return result


## Номер двору, у якому лежить точка, або "" якщо точка на вулиці
static func yard_at(polygons_list: Array, point: Vector3) -> String:
	for polygon in polygons_list:
		if Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), polygon["hull"]):
			return str(polygon["serial"])
	return ""
