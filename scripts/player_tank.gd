extends CharacterBody2D

const SCREEN_MARGIN := 77.0
const HALF_TREAD_SPACING := 45.0
const TREAD_PITCH := 12.0

@export var top_speed := 190.0
@export var acceleration := 275.0
@export var braking := 650.0
@export var turn_speed := deg_to_rad(200.0)

@onready var turret: Node2D = $Turret
@onready var tread_material: ShaderMaterial = $Body.material

var drive_speed := 0.0
var tread_phase := Vector2.ZERO
var tread_blend := 0.0
var previous_mouse_mode: Input.MouseMode


func _ready() -> void:
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_aim_turret()


func _exit_tree() -> void:
	Input.mouse_mode = previous_mouse_mode


func _process(_delta: float) -> void:
	_aim_turret()


func _physics_process(delta: float) -> void:
	var previous_position := global_position
	var previous_rotation := global_rotation

	_drive(delta)
	move_and_slide()
	_keep_on_screen()
	_aim_turret()

	var distance := (global_position - previous_position).dot(Vector2.UP.rotated(global_rotation))
	var turn := angle_difference(previous_rotation, global_rotation)
	_animate_treads(distance, turn, delta)


func _aim_turret() -> void:
	var aim := get_global_mouse_position() - turret.global_position
	if aim.length_squared() > 0.01:
		turret.global_rotation = aim.angle()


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


func _keep_on_screen() -> void:
	var view := get_viewport_rect()
	var margin := (view.size * 0.5).min(Vector2.ONE * SCREEN_MARGIN)
	position = position.clamp(view.position + margin, view.end - margin)


func _animate_treads(distance: float, turn: float, delta: float) -> void:
	var pivot_distance := turn * HALF_TREAD_SPACING
	var travel := Vector2(distance + pivot_distance, distance - pivot_distance)
	tread_phase = (tread_phase + travel / TREAD_PITCH).posmod(1.0)
	var activity := clampf(travel.abs().length() / (top_speed * delta), 0.0, 1.0)
	tread_blend = move_toward(tread_blend, activity, 6.0 * delta)
	tread_material.set_shader_parameter("tread_phase", tread_phase)
	tread_material.set_shader_parameter("tread_blend", tread_blend)
