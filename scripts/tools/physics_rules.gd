class_name PhysicsRules

static func floor_normal_valid(raycast: RayCast3D) -> bool:
	var normal: Vector3 = raycast.get_collision_normal()
	return normal.dot(Vector3.UP) >= 0.8