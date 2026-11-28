extends StaticBody2D

const EDGE_TOLERANCE := 0.1
@onready var boundary: CollisionPolygon2D = $InteriorBoundary


func ricochet_normal(contact: Vector2, collision_normal: Vector2) -> Vector2:
	var point := boundary.to_local(contact)
	var polygon := boundary.polygon
	var best_distance := INF
	var best_alignment := -INF
	var edge := 0

	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var distance := point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b))
		var alignment := absf((b - a).normalized().orthogonal().dot(collision_normal))
		if distance < best_distance - EDGE_TOLERANCE or (absf(distance - best_distance) <= EDGE_TOLERANCE and alignment > best_alignment):
			best_distance = distance
			best_alignment = alignment
			edge = i

	var before := polygon[posmod(edge - 1, polygon.size())]
	var start := polygon[edge]
	var end := polygon[(edge + 1) % polygon.size()]
	var after := polygon[(edge + 2) % polygon.size()]
	# Keep the straight top and bottom caps and their corners sharp.
	if is_equal_approx(start.y, end.y):
		return collision_normal

	var tangent := (end - start).normalized()
	var entering := tangent if is_equal_approx(before.y, start.y) else (tangent + (start - before).normalized()).normalized()
	var exiting := tangent if is_equal_approx(end.y, after.y) else (tangent + (after - end).normalized()).normalized()
	var fraction := clampf((point - start).dot(tangent) / start.distance_to(end), 0.0, 1.0)
	var normal := entering.lerp(exiting, fraction).normalized().orthogonal()
	return normal if normal.dot(collision_normal) >= 0.0 else -normal
