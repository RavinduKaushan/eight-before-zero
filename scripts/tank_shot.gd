extends Node2D

const Build := preload("res://scripts/tank_build.gd")

const PLAYER_LAYER := 1
const ARENA_LAYER := 2
const TARGET_LAYER := 4
const HOSTILE_LAYER := 8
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
	var bounce_count := 0
	var distance_limit := TRACE_DISTANCE
	var speed := FLIGHT_SPEED
	var element := Build.Shell.KINETIC
	var element_rank := 0
	var guide := PackedVector2Array()


var plan: AimPlan
var clone_number := 0
var direction: Vector2
var bounces_left: int
var remaining_range: float
var hostile := false
var hit_hostiles := false
var flying := true
var age := 0.0
var segment_distance := 0.0
var flash_age := FLASH_DURATION
var flash_position: Vector2
var flash_direction: Vector2
var muzzle_flash := false


static func predict(space: PhysicsDirectSpaceState2D, pivot: Vector2, bearing: Vector2,
		distance_limit := TRACE_DISTANCE, bounce_count := 1, muzzle := MUZZLE_DISTANCE,
		collision_mask := ARENA_LAYER | TARGET_LAYER) -> AimPlan:
	var result := AimPlan.new()
	result.origin = pivot + bearing * muzzle
	result.direction = bearing
	result.distance_limit = distance_limit
	var obstruction := _cast(space, pivot, result.origin, collision_mask)
	if not obstruction.is_empty():
		var contact: Vector2 = obstruction.position
		if _is_target(obstruction) or (obstruction.collider.collision_layer & HOSTILE_LAYER) != 0:
			result.origin = contact - bearing * SURFACE_CLEARANCE
			result.guide = PackedVector2Array([result.origin, contact])
			return result
		result.direction = _rebound_direction(bearing, obstruction)
		result.origin = contact + result.direction * SURFACE_CLEARANCE
		bounce_count = 0

	result.guide.append(result.origin)
	result.bounce_count = bounce_count
	var start := result.origin
	var current_direction := result.direction
	var remaining := distance_limit
	for step in bounce_count + 1:
		var end := start + current_direction * remaining
		var hit := _cast(space, start, end, collision_mask)
		if hit.is_empty():
			result.guide.append(end)
			break
		var impact: Vector2 = hit.position
		result.guide.append(impact)
		if _is_target(hit) or (hit.collider.collision_layer & HOSTILE_LAYER) != 0 or step == bounce_count:
			break
		result.can_bounce = true
		remaining -= start.distance_to(impact) + SURFACE_CLEARANCE
		if remaining <= 0.0:
			break
		current_direction = _rebound_direction(current_direction, hit)
		start = impact + current_direction * SURFACE_CLEARANCE
	return result


static func _cast(space: PhysicsDirectSpaceState2D, start: Vector2, end: Vector2,
		mask: int, include_player := false) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(start, end, mask & ~HOSTILE_LAYER)
	query.collide_with_areas = true
	var hit := space.intersect_ray(query)
	var tank_mask := PLAYER_LAYER if include_player else mask & HOSTILE_LAYER
	if tank_mask == 0:
		return hit
	# A turning tank can move its collision footprint over a shell between ticks.
	# Include overlap hits for tanks while retaining surface normals for ricochets.
	var tank_end: Vector2 = end if hit.is_empty() else hit.position
	var tank_query := PhysicsRayQueryParameters2D.create(start, tank_end, tank_mask)
	tank_query.hit_from_inside = true
	var tank_hit := space.intersect_ray(tank_query)
	return hit if tank_hit.is_empty() else tank_hit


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
	bounces_left = plan.bounce_count
	remaining_range = plan.distance_limit
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_flash(global_position, direction, true)


func _physics_process(delta: float) -> void:
	age += delta
	flash_age += delta
	if flying:
		var distance := minf(remaining_range, plan.speed * delta)
		_travel(distance)
		remaining_range -= distance
	if remaining_range <= 0.0 or (not flying and flash_age >= FLASH_DURATION):
		queue_free()
	queue_redraw()


func _travel(distance: float) -> void:
	var space := get_world_2d().direct_space_state
	# A tick can contain the bounce and the next impact at close range.
	while flying and distance > 0.0:
		var destination := global_position + direction * distance
		var mask := ARENA_LAYER if hostile else ARENA_LAYER | TARGET_LAYER
		if hit_hostiles:
			mask |= HOSTILE_LAYER
		var hit := _cast(space, global_position, destination, mask, clone_number > 0)
		if hit.is_empty():
			segment_distance += distance
			global_position = destination
			return

		var contact: Vector2 = hit.position
		distance -= global_position.distance_to(contact)
		global_position = contact
		if (hit.collider.collision_layer & (TARGET_LAYER | PLAYER_LAYER | HOSTILE_LAYER)) != 0:
			flying = false
			if _is_target(hit):
				hit.collider.hit_by_shot(clone_number)
			elif hit.collider.has_method("hit_by_shot"):
				hit.collider.hit_by_shot(clone_number, plan.element, plan.element_rank)
		elif bounces_left > 0:
			bounces_left -= 1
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
		if plan.element != Build.Shell.KINETIC:
			trail_color = Color(Build.SHELL_INK[plan.element], 0.80)
			draw_circle(Vector2.ZERO, 10.0, Color(trail_color, 0.33), true, -1.0, true)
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
