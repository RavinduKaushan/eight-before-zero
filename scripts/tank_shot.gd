extends Node2D

const PLAYER_LAYER := 1
const ARENA_LAYER := 2
const TARGET_LAYER := 4
const MUZZLE_DISTANCE := 71.0
const SURFACE_CLEARANCE := 0.35
const FLIGHT_SPEED := 1100.0
const MAX_FLIGHT_SECONDS := 3.0
const TRACE_DISTANCE := FLIGHT_SPEED * MAX_FLIGHT_SECONDS
const BULLET_TEXTURE := preload("res://assets/sprites/bullet.png")
const BULLET_RECT := Rect2(-8, -8, 16, 16)
const FLASH_DURATION := 0.15
const EMBER := Color("#db391d")
const AMBER := Color("#ff9d38")
const CREAM := Color("#fff4ba")


class AimPlan:
	var origin: Vector2
	var direction: Vector2
	var can_bounce := false
	var guide := PackedVector2Array()


var plan: AimPlan
var clone_number := 0
var direction: Vector2
var can_bounce: bool
var flying := true
var age := 0.0
var segment_distance := 0.0
var flash_age := FLASH_DURATION
var flash_position: Vector2
var flash_direction: Vector2
var muzzle_flash := false


static func predict(space: PhysicsDirectSpaceState2D, pivot: Vector2, bearing: Vector2) -> AimPlan:
	var result := AimPlan.new()
	result.origin = pivot + bearing * MUZZLE_DISTANCE
	result.direction = bearing
	var obstruction := _cast(space, pivot, result.origin)
	if not obstruction.is_empty():
		var contact: Vector2 = obstruction.position
		if _is_target(obstruction):
			result.origin = contact - bearing * SURFACE_CLEARANCE
			result.guide = PackedVector2Array([result.origin, contact])
			return result
		result.direction = _rebound_direction(bearing, obstruction)
		result.origin = contact + result.direction * SURFACE_CLEARANCE
		result.guide = PackedVector2Array([result.origin, _endpoint(space, result.origin, result.direction)])
		return result

	result.guide.append(result.origin)
	var first := _cast(space, result.origin, result.origin + bearing * TRACE_DISTANCE)
	if first.is_empty():
		result.guide.append(result.origin + bearing * TRACE_DISTANCE)
		return result

	var impact: Vector2 = first.position
	result.guide.append(impact)
	if not _is_target(first):
		result.can_bounce = true
		var reflected := _rebound_direction(bearing, first)
		var bounce_start := impact + reflected * SURFACE_CLEARANCE
		result.guide.append(_endpoint(space, bounce_start, reflected))
	return result


static func _endpoint(space: PhysicsDirectSpaceState2D, start: Vector2, bearing: Vector2) -> Vector2:
	var end := start + bearing * TRACE_DISTANCE
	var hit := _cast(space, start, end)
	return end if hit.is_empty() else hit.position


static func _cast(space: PhysicsDirectSpaceState2D, start: Vector2, end: Vector2, include_player := false) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(start, end, ARENA_LAYER | TARGET_LAYER)
	query.collide_with_areas = true
	var hit := space.intersect_ray(query)
	if not include_player:
		return hit

	# Only the player needs an inside hit when a clone's recorded muzzle overlaps the tank.
	var player_end: Vector2 = end if hit.is_empty() else hit.position
	var player_query := PhysicsRayQueryParameters2D.create(start, player_end, PLAYER_LAYER)
	player_query.hit_from_inside = true
	var player_hit := space.intersect_ray(player_query)
	return hit if player_hit.is_empty() else player_hit


static func _is_target(hit: Dictionary) -> bool:
	return (hit.collider.collision_layer & TARGET_LAYER) != 0


static func _rebound_direction(bearing: Vector2, hit: Dictionary) -> Vector2:
	var surface: Vector2 = hit.normal
	var normal := surface
	if hit.collider.has_method("ricochet_normal"):
		normal = hit.collider.ricochet_normal(hit.position, surface)
	var reflected := bearing.bounce(normal)
	# Keep grazing shots on the playable side of the actual collision face.
	return (reflected + surface * maxf(0.0, 0.02 - reflected.dot(surface))).normalized()


func _ready() -> void:
	global_position = plan.origin
	direction = plan.direction
	can_bounce = plan.can_bounce
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_flash(global_position, direction, true)


func _physics_process(delta: float) -> void:
	age += delta
	flash_age += delta
	if flying:
		_travel(FLIGHT_SPEED * delta)
	if age >= MAX_FLIGHT_SECONDS or (not flying and flash_age >= FLASH_DURATION):
		queue_free()
	queue_redraw()


func _travel(distance: float) -> void:
	var space := get_world_2d().direct_space_state
	# A tick can contain the bounce and the next impact at close range.
	while flying and distance > 0.0:
		var destination := global_position + direction * distance
		var hit := _cast(space, global_position, destination, clone_number > 0)
		if hit.is_empty():
			segment_distance += distance
			global_position = destination
			return

		var contact: Vector2 = hit.position
		distance -= global_position.distance_to(contact)
		global_position = contact
		if _is_target(hit) or (clone_number > 0 and (hit.collider.collision_layer & PLAYER_LAYER) != 0):
			flying = false
			if hit.collider.has_method("hit_by_shot"):
				hit.collider.hit_by_shot(clone_number)
		elif can_bounce:
			can_bounce = false
			direction = _rebound_direction(direction, hit)
			global_position += direction * SURFACE_CLEARANCE
			distance -= SURFACE_CLEARANCE
			segment_distance = 0.0
		else:
			flying = false
		_flash(contact, direction if flying else -direction, false)


func _flash(origin: Vector2, bearing: Vector2, at_muzzle: bool) -> void:
	flash_position = origin
	flash_direction = bearing
	muzzle_flash = at_muzzle
	flash_age = 0.0


func _draw() -> void:
	if flying:
		var tail := -direction * minf(segment_distance, 28.0)
		var trail_color := Color(0.19, 0.21, 0.55, 0.67) if clone_number > 0 else Color(EMBER, 0.45)
		draw_line(tail, Vector2.ZERO, trail_color, 3.0, true)
		draw_texture_rect(BULLET_TEXTURE, BULLET_RECT, false)

	if flash_age >= FLASH_DURATION:
		return

	var origin := to_local(flash_position)
	var progress := flash_age / FLASH_DURATION
	var opacity := 1.0 - progress
	var reach := 36.0 if muzzle_flash else 23.0
	for i in range(5):
		var ray := flash_direction.rotated((i - 2) * 0.43)
		var length := reach * (1.0 - absf(i - 2) * 0.19)
		draw_line(origin + ray * (4.0 + 16.0 * progress),
			origin + ray * length * (0.55 + progress), Color(AMBER, opacity), 2.5 * opacity + 0.7, true)

	if progress < 0.45:
		var core := 9.0 * (1.0 - progress / 0.45)
		draw_circle(origin, core, Color(EMBER, opacity), true, -1.0, true)
		draw_circle(origin + flash_direction * 3.0, core * 0.66, CREAM, true, -1.0, true)
	draw_arc(origin, 6.0 + 16.0 * progress, 0.0, TAU, 18, Color(AMBER, opacity * 0.65), 1.6, true)
