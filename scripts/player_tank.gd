extends CharacterBody2D

signal shot_fired(plan: TankShot.AimPlan)
signal hit_by_clone(clone_number: int)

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
	var previous_position := global_position
	var previous_rotation := global_rotation

	_drive(delta)
	move_and_slide()
	_aim_turret()
	_update_weapon()

	var distance := (global_position - previous_position).dot(Vector2.UP.rotated(global_rotation))
	var turn := angle_difference(previous_rotation, global_rotation)
	_animate_treads(distance, turn, delta)


func hit_by_shot(clone_number: int) -> void:
	hit_by_clone.emit(clone_number)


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


func _update_weapon() -> void:
	if not Input.is_action_pressed("aim"):
		aim_route.clear()
		return

	var direction := Vector2.RIGHT.rotated(turret.global_rotation)
	var plan := TankShot.predict(get_world_2d().direct_space_state, turret.global_position, direction)
	aim_route = plan.guide
	aim_preview.queue_redraw()

	if Input.is_action_just_pressed("shoot"):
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
	var next_dot := 8.0
	for i in range(1, aim_route.size()):
		var start := aim_route[i - 1]
		var end := aim_route[i]
		var length := start.distance_to(end)
		var direction := start.direction_to(end)
		while next_dot < length:
			var color := REBOUND_DOT_COLOR if i > 1 else DOT_COLOR
			aim_preview.draw_circle(aim_preview.to_local(start + direction * next_dot), 2.6, color, true, -1.0, true)
			next_dot += DOT_SPACING
		next_dot -= length
		if i < aim_route.size() - 1:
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
	rotate(steering * turn_speed * delta)

	var target_speed := throttle * top_speed
	# Brake to a stop before accelerating in the opposite direction.
	if drive_speed * target_speed < 0.0:
		target_speed = 0.0
	var rate := acceleration if absf(target_speed) > absf(drive_speed) else braking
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
