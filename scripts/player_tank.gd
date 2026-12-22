extends CharacterBody2D

signal shot_fired(plan: TankShot.AimPlan)
signal hit_by_clone(clone_number: int)
signal armor_changed

const Build := preload("res://scripts/tank_build.gd")
const Roster := preload("res://scripts/roguelite_roster.gd")
const DUPLEX_HOLD := 0.34

const HALF_TREAD_SPACING := 45.0
const TREAD_PITCH := 12.0
const TankShot := preload("res://scripts/tank_shot.gd")
const AIM_DEAD_ZONE := 24.0
const AIM_HYSTERESIS := deg_to_rad(0.16)
const DOT_SPACING := 16.0
const DOT_COLOR := Color(0.13, 0.14, 0.36, 0.82)
const REBOUND_DOT_COLOR := Color(0.61, 0.29, 0.08, 0.9)

@export var top_speed := 190.0
@export var acceleration := 275.0
@export var braking := 650.0
@export var turn_speed := deg_to_rad(200.0)

@onready var turret: Node2D = $Turret
@onready var turret_art: Sprite2D = $Turret/Artwork
@onready var aim_preview: Node2D = $AimPreview
@onready var fire_sound: AudioStreamPlayer = $FireSound
@onready var tread_material: ShaderMaterial = $Body.material

class ReplayFrame:
	var pose: Transform2D
	var turret_rotation: float
	var turret_offset: Vector2
	var tread_phase: Vector2
	var tread_blend: float
	var shots: Array[TankShot.AimPlan] = []


var is_clone := false
var tank_index := 0
var shot_range := TankShot.TRACE_DISTANCE
var shot_bounces := 1
var shot_mask := TankShot.ARENA_LAYER | TankShot.TARGET_LAYER
var build: Build
var shell_type := Build.Shell.KINETIC
var armor := 0
var max_armor := 0
var reload := 0.0
var burn := 0.0
var frost := 0.0
var stun := 0.0
var burn_owner := 0
var smoke_time := 0.0
var damage_art: Node2D
var muzzle_length := TankShot.MUZZLE_DISTANCE
var shot_hold := -1.0
var next_barrel := -1
var aim_route_secondary := PackedVector2Array()
var drive_speed := 0.0
var tread_phase := Vector2.ZERO
var tread_blend := 0.0
var previous_mouse_mode: Input.MouseMode
var aim_route := PackedVector2Array()
var aim_bearing := 0.0
var recoil_tween: Tween


func _ready() -> void:
	if is_clone:
		collision_layer = 0
		collision_mask = 0
		modulate = Color(1.0, 1.0, 1.0, 0.39)
		stop_controls()
		return

	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	aim_preview.draw.connect(_draw_aim_preview)
	aim_preview.hide()
	_aim_turret()


func _exit_tree() -> void:
	if not is_clone:
		Input.mouse_mode = previous_mouse_mode


func _process(_delta: float) -> void:
	aim_preview.visible = Input.is_action_pressed("aim")


func _physics_process(delta: float) -> void:
	tick_combat(delta)
	if build != null and armor == 0:
		return
	var previous_position := global_position
	var previous_rotation := global_rotation

	_drive(delta)
	move_and_slide()
	_aim_turret()
	_update_weapon(delta)

	var distance := (global_position - previous_position).dot(Vector2.UP.rotated(global_rotation))
	var turn := angle_difference(previous_rotation, global_rotation)
	_animate_treads(distance, turn, delta)


func configure_chassis(index: int) -> void:
	tank_index = index
	var profile: Dictionary = Roster.TANKS[index]
	top_speed = profile.speed
	acceleration *= top_speed / 190.0
	shot_range = profile.range
	if index == 0:
		return

	Roster.configure_art($Body, turret_art, index, tread_material)
	muzzle_length = [TankShot.MUZZLE_DISTANCE, 61.0, 80.23, 67.0][index]
	var hull_width: float = Roster.BODY_WIDTHS[index]
	var hitbox: CollisionShape2D = $CollisionShape2D
	var shape := hitbox.shape.duplicate() as RectangleShape2D
	shape.size = Vector2(hull_width * 0.91, 94.0 if index != 1 else 100.0)
	hitbox.shape = shape


func initialize_build(loadout: Build, initial_armor: int, initial_shell := Build.Shell.KINETIC) -> void:
	build = loadout
	shell_type = initial_shell
	max_armor = int(Roster.TANKS[tank_index].armor) + build.count_bonus("armor")
	armor = clampi(initial_armor, 1, max_armor)
	damage_art = Node2D.new()
	damage_art.z_index = 2
	add_child(damage_art)
	damage_art.draw.connect(_draw_damage)


func equip_upgrade(index: int) -> bool:
	if not build.add_upgrade(index):
		return false
	var new_capacity := int(Roster.TANKS[tank_index].armor) + build.count_bonus("armor")
	armor += new_capacity - max_armor
	max_armor = new_capacity
	var card: Dictionary = Build.UPGRADES[index]
	if card.has("shell") and build.shell_ranks.get(card.shell, 0) == 1:
		shell_type = card.shell
	armor_changed.emit()
	damage_art.queue_redraw()
	return true


func hit_by_shot(clone_number: int, element := Build.Shell.KINETIC, rank := 0) -> void:
	if build == null:
		hit_by_clone.emit(clone_number)
		return
	if armor <= 0:
		return
	if element == Build.Shell.FIRE and burn <= 0.0:
		burn = 1.30 - rank * 0.25
		burn_owner = clone_number
	elif element == Build.Shell.FROST:
		frost = maxf(frost, 1.15 + rank * 0.50)
	elif element == Build.Shell.LIGHTNING:
		stun = maxf(stun, 0.22 + rank * 0.16)
	_damage(clone_number)


func _damage(owner_number: int) -> void:
	armor = maxi(0, armor - 1)
	damage_art.queue_redraw()
	armor_changed.emit()
	if armor == 0:
		hit_by_clone.emit(owner_number)


func restore_clone(spawn: Vector2, inherited_armor: int) -> void:
	armor = inherited_armor
	reset_for_round(spawn)


func tick_combat(delta: float) -> void:
	if build == null or armor <= 0:
		return
	reload = maxf(0.0, reload - delta)
	if burn > 0.0:
		burn -= delta
		if burn <= 0.0:
			_damage(burn_owner)
	frost = maxf(0.0, frost - delta)
	stun = maxf(0.0, stun - delta)
	smoke_time += delta
	damage_art.queue_redraw()


func stat_factor(stat: String) -> float:
	return build.factor(stat) if build != null else 1.0


func _draw_damage() -> void:
	if armor < max_armor:
		var ink := Color(0.13, 0.12, 0.23, 0.88)
		damage_art.draw_polyline(PackedVector2Array([Vector2(-31, 12), Vector2(-21, 5),
			Vector2(-14, 13), Vector2(-5, 7), Vector2(1, 12)]), ink, 2.3, true)
		damage_art.draw_line(Vector2(-14, 13), Vector2(-16, 25), ink, 1.8, true)
		if armor <= 1:
			damage_art.draw_polyline(PackedVector2Array([Vector2(32, 18), Vector2(23, 12),
				Vector2(27, 5), Vector2(17, -4)]), ink, 2.2, true)
		for i in (6 if armor <= 1 else 3):
			var phase := fposmod(smoke_time * 0.87 + i * 0.17, 1.0)
			var offset := Vector2(-23.0 + sin(phase * 5.0 + i) * 7.0, 22.0 - phase * 44.0)
			damage_art.draw_circle(offset, 4.0 + phase * 8.0,
				Color(0.24, 0.24, 0.29, (1.0 - phase) * (0.28 if armor <= 1 else 0.16)), true, -1, true)
	var status := Build.Shell.KINETIC
	if stun > 0.0:
		status = Build.Shell.LIGHTNING
	elif frost > 0.0:
		status = Build.Shell.FROST
	elif burn > 0.0:
		status = Build.Shell.FIRE
	if status != Build.Shell.KINETIC:
		var tint: Color = Build.SHELL_INK[status]
		damage_art.draw_arc(Vector2.ZERO, 42.0, 0.52, 5.7, 27, Color(tint, 0.62), 2.4, true)


func capture_replay_frame() -> ReplayFrame:
	var frame := ReplayFrame.new()
	frame.pose = global_transform
	frame.turret_rotation = turret.global_rotation
	frame.turret_offset = turret_art.position
	frame.tread_phase = tread_phase
	frame.tread_blend = tread_blend
	return frame


func apply_replay_frame(frame: ReplayFrame) -> void:
	global_transform = frame.pose
	turret.global_rotation = frame.turret_rotation
	turret_art.position = frame.turret_offset
	tread_material.set_shader_parameter("tread_phase", frame.tread_phase)
	tread_material.set_shader_parameter("tread_blend", frame.tread_blend)


func reset_for_round(spawn_position: Vector2) -> void:
	stop_controls()
	global_position = spawn_position
	global_rotation = 0.0
	velocity = Vector2.ZERO
	drive_speed = 0.0
	aim_route = PackedVector2Array()
	aim_route_secondary.clear()
	shot_hold = -1.0
	next_barrel = -1
	reload = 0.0
	burn = 0.0
	frost = 0.0
	stun = 0.0
	if damage_art != null:
		damage_art.queue_redraw()
	if recoil_tween:
		recoil_tween.kill()
	turret_art.position = Vector2.ZERO
	fire_sound.stop()
	tread_phase = Vector2.ZERO
	tread_blend = 0.0
	tread_material.set_shader_parameter("tread_phase", tread_phase)
	tread_material.set_shader_parameter("tread_blend", tread_blend)
	_aim_turret()


func start_controls() -> void:
	set_process(true)
	set_physics_process(true)


func stop_controls() -> void:
	set_physics_process(false)
	set_process(false)
	aim_preview.hide()


func _update_weapon(delta: float) -> void:
	if not Input.is_action_pressed("aim"):
		aim_route.clear()
		aim_route_secondary.clear()
		shot_hold = -1.0
		return

	var direction := Vector2.RIGHT.rotated(turret.global_rotation)
	var plan := shot_plan(direction, next_barrel if tank_index == 3 else 0)
	aim_route = plan.guide
	aim_route_secondary.clear()
	aim_preview.queue_redraw()

	if reload > 0.0 or stun > 0.0:
		shot_hold = -1.0
		return

	if tank_index != 3:
		if Input.is_action_just_pressed("shoot"):
			_fire([plan])
		return

	if Input.is_action_just_pressed("shoot"):
		shot_hold = 0.0
	if shot_hold < 0.0:
		return
	shot_hold += delta
	var other := shot_plan(direction, -next_barrel)
	aim_route_secondary = other.guide
	if Input.is_action_just_released("shoot"):
		_fire([plan])
		next_barrel *= -1
	elif shot_hold >= DUPLEX_HOLD:
		_fire([plan, other])
	else:
		return
	shot_hold = -1.0


func shot_plan(direction: Vector2, barrel: int, hostile := false) -> TankShot.AimPlan:
	var pivot := turret.global_position + direction.orthogonal() * float(barrel) * 5.5
	var mask := TankShot.ARENA_LAYER if hostile else shot_mask
	var ricochets := shot_bounces + (build.count_bonus("bounce") if build != null else 0)
	var plan := TankShot.predict(get_world_2d().direct_space_state, pivot, direction,
		shot_range * stat_factor("range"), ricochets, muzzle_length, mask)
	if build != null:
		plan.speed *= build.factor("projectile")
		plan.element = shell_type
		plan.element_rank = build.shell_ranks.get(shell_type, 0)
	return plan


func make_shot(direction: Vector2, volley: bool, hostile := false) -> Array[TankShot.AimPlan]:
	if tank_index != 3:
		return [shot_plan(direction, 0, hostile)]
	var plan := shot_plan(direction, next_barrel, hostile)
	if volley:
		return [plan, shot_plan(direction, -next_barrel, hostile)]
	next_barrel *= -1
	return [plan]


func _fire(plans: Array[TankShot.AimPlan]) -> void:
	if build != null:
		reload = 0.30 * build.factor("reload")
	for plan in plans:
		shot_fired.emit(plan)
	fire_sound.play()
	_recoil()


func _recoil() -> void:
	if recoil_tween:
		recoil_tween.kill()
	turret_art.position = Vector2(-15, 0)
	recoil_tween = create_tween()
	recoil_tween.tween_interval(0.025)
	recoil_tween.tween_property(turret_art, "position", Vector2(3, 0), 0.095).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	recoil_tween.tween_property(turret_art, "position", Vector2.ZERO, 0.065).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw_aim_preview() -> void:
	_draw_route(aim_route)
	if not aim_route_secondary.is_empty():
		_draw_route(aim_route_secondary)


func _draw_route(route: PackedVector2Array) -> void:
	var next_dot := 8.0
	for i in range(1, route.size()):
		var start := route[i - 1]
		var end := route[i]
		var length := start.distance_to(end)
		var direction := start.direction_to(end)
		while next_dot < length:
			var color := REBOUND_DOT_COLOR if i > 1 else DOT_COLOR
			aim_preview.draw_circle(aim_preview.to_local(start + direction * next_dot), 2.6, color, true, -1.0, true)
			next_dot += DOT_SPACING
		next_dot -= length
		if i < route.size() - 1:
			aim_preview.draw_circle(aim_preview.to_local(end), 4.5, DOT_COLOR, false, 1.8, true)


func _aim_turret() -> void:
	var aim := get_global_mouse_position() - turret.global_position
	if aim.length_squared() > AIM_DEAD_ZONE * AIM_DEAD_ZONE:
		var bearing := aim.angle()
		if absf(angle_difference(aim_bearing, bearing)) > AIM_HYSTERESIS:
			aim_bearing = bearing
	turret.global_rotation = aim_bearing


func _drive(delta: float) -> void:
	var steering := Input.get_axis("turn_left", "turn_right")
	var throttle := Input.get_axis("drive_reverse", "drive_forward")
	drive_step(steering, throttle, delta)


func drive_step(steering: float, throttle: float, delta: float) -> void:
	if stun > 0.0:
		steering = 0.0
		throttle = 0.0
	rotate(steering * turn_speed * stat_factor("turn") * delta)
	var speed := top_speed * stat_factor("speed")
	var direction_stat := "reverse" if throttle < 0.0 else "forward"
	var target_speed := throttle * speed * stat_factor(direction_stat)
	if frost > 0.0:
		target_speed *= 0.58
	if drive_speed * target_speed < 0.0:
		target_speed = 0.0
	var rate := acceleration * stat_factor("accel") if absf(target_speed) > absf(drive_speed) else braking * stat_factor("brake")
	drive_speed = move_toward(drive_speed, target_speed, rate * delta)
	velocity = Vector2.UP.rotated(global_rotation) * drive_speed


func _animate_treads(distance: float, turn: float, delta: float) -> void:
	var pivot_distance := turn * HALF_TREAD_SPACING
	var travel := Vector2(distance + pivot_distance, distance - pivot_distance)
	tread_phase = (tread_phase + travel / TREAD_PITCH).posmod(1.0)
	var activity := clampf(travel.abs().length() / (top_speed * delta), 0.0, 1.0)
	tread_blend = move_toward(tread_blend, activity, 6.0 * delta)
	tread_material.set_shader_parameter("tread_phase", tread_phase)
	tread_material.set_shader_parameter("tread_blend", tread_blend)
