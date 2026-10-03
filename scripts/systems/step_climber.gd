class_name StepClimber
extends RefCounted

## Намагається «заставити» тіло на сходинку. Повертає висоту підйому
## (0.0, якщо сходинки не було і треба викликати move_and_slide).
static func try_step_up(body: CharacterBody3D, delta: float, max_step_height: float,
		allow_without_floor := false) -> float:
	if not body.is_on_floor() and not allow_without_floor:
		return 0.0
	if body.velocity.y > 0.0:
		return 0.0

	var horizontal_motion := Vector3(body.velocity.x, 0.0, body.velocity.z) * delta
	if horizontal_motion.length_squared() < 0.000001:
		return 0.0

	var raised := body.global_transform.translated(
		horizontal_motion + Vector3.UP * max_step_height * 2.0)
	var down := KinematicCollision3D.new()
	if not body.test_move(raised, Vector3.DOWN * max_step_height * 2.0, down):
		return 0.0

	var collider := down.get_collider()
	if not (collider is StaticBody3D or collider is CSGShape3D):
		return 0.0

	var new_origin := raised.origin + down.get_travel()
	var step_height := new_origin.y - body.global_position.y
	if step_height <= 0.01 or step_height > max_step_height:
		return 0.0
	if (down.get_position() - body.global_position).y > max_step_height:
		return 0.0

	var ray_from := down.get_position() \
		+ Vector3.UP * max_step_height \
		+ horizontal_motion.normalized() * 0.1
	var ray_to := ray_from + Vector3.DOWN * max_step_height * 2.0
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)   # маска: World
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	var normal: Vector3 = hit["normal"]
	if normal.angle_to(Vector3.UP) > body.floor_max_angle:
		return 0.0

	body.global_position = new_origin
	body.apply_floor_snap()
	return step_height
