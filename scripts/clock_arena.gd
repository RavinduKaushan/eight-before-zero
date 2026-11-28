extends Node2D

const PlayerTank := preload("res://scripts/player_tank.gd")
const TankShot := preload("res://scripts/tank_shot.gd")
const ROUND_SECONDS := 60
const GEAR_TOOTH_ANGLE := TAU / 13.0
const GEAR_ANGULAR_SPEED := TAU / 13.0

@onready var hand: Node2D = $ClockHand
@onready var left_drive: Sprite2D = $Gears/LeftDrive
@onready var left_follower: Sprite2D = $Gears/LeftFollower
@onready var right_gear: Sprite2D = $Gears/Right
@onready var tank: PlayerTank = $Tank
@onready var shots: Node2D = $Shots
@onready var expired_label: Label = $ExpiredLabel

var seconds_remaining := ROUND_SECONDS
var started_at_msec: int


func _ready() -> void:
	started_at_msec = Time.get_ticks_msec()
	tank.shot_fired.connect(_spawn_shot)


func _process(_delta: float) -> void:
	var elapsed := minf((Time.get_ticks_msec() - started_at_msec) / 1000.0, ROUND_SECONDS)
	var gear_angle := elapsed * GEAR_ANGULAR_SPEED
	left_drive.rotation = gear_angle
	left_follower.rotation = GEAR_TOOTH_ANGLE * 0.5 - gear_angle
	right_gear.rotation = -gear_angle
	_update_clock(int(elapsed))


func _update_clock(elapsed_seconds: int) -> void:
	var remaining := ROUND_SECONDS - elapsed_seconds
	if remaining == seconds_remaining:
		return

	seconds_remaining = remaining
	hand.rotation = elapsed_seconds * TAU / ROUND_SECONDS

	if seconds_remaining == 0:
		tank.stop_controls()
		for shot in shots.get_children():
			shot.queue_free()
		expired_label.show()
		set_process(false)


func _spawn_shot(plan: TankShot.AimPlan) -> void:
	var shot := TankShot.new()
	shot.plan = plan
	shots.add_child(shot)
