extends Node2D

const SPACING := 12.0
const MAX_DISTANCE := 88.0
const LIFETIME := 0.55
const TREAD_OFFSET := 45.0
const INK := Color(0.13, 0.12, 0.25, 0.30)

class Stamp:
	var left: Vector2
	var right: Vector2
	var axis: Vector2
	var distance: float
	var age := 0.0

@export var tank: CharacterBody2D

var stamps: Array[Stamp] = []
var previous_position: Vector2
var travel := 0.0
var stamped_at := 0.0


func _ready() -> void:
	reset_trail()


func reset_trail() -> void:
	stamps.clear()
	travel = 0.0
	stamped_at = 0.0
	queue_redraw()
	previous_position = tank.global_position


func _physics_process(delta: float) -> void:
	var offset := tank.global_position - previous_position
	previous_position = tank.global_position
	travel += offset.length()
	var forward := Vector2.UP.rotated(tank.global_rotation)
	var advance := offset.dot(forward)
	if absf(advance) > 0.03 and travel - stamped_at >= SPACING:
		_stamp(1.0 if advance > 0.0 else -1.0)

	if stamps.is_empty():
		return

	for stamp in stamps:
		stamp.age += delta
	while not stamps.is_empty() and _fade(stamps[0]) >= 1.0:
		stamps.pop_front()
	queue_redraw()


func _stamp(direction: float) -> void:
	var stamp := Stamp.new()
	var trailing_edge := 44.0 * direction
	stamp.left = to_local(tank.to_global(Vector2(-TREAD_OFFSET, trailing_edge)))
	stamp.right = to_local(tank.to_global(Vector2(TREAD_OFFSET, trailing_edge)))
	stamp.axis = Vector2.RIGHT.rotated(tank.global_rotation - global_rotation)
	stamp.distance = travel
	stamps.append(stamp)
	stamped_at = travel


func _fade(stamp: Stamp) -> float:
	return maxf(stamp.age / LIFETIME, (travel - stamp.distance) / MAX_DISTANCE)


func _draw() -> void:
	for stamp in stamps:
		var alpha := 1.0 - smoothstep(0.0, 1.0, _fade(stamp))
		var ink := Color(INK, INK.a * alpha)
		_draw_track(stamp.left, stamp.axis, ink)
		_draw_track(stamp.right, stamp.axis, ink)


func _draw_track(center: Vector2, axis: Vector2, ink: Color) -> void:
	var scuff := axis.orthogonal() * 2.0
	draw_line(center - axis * 8.0, center + axis * 8.0 + scuff * 0.25, ink, 2.2, true)
	draw_line(center - axis * 6.0 + scuff, center + axis * 5.0 + scuff, Color(ink, ink.a * 0.46), 1.0, true)
