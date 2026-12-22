@tool
extends Control

enum Surface { DESK, STRIP, PANEL, PLAIN, CARD, PREVIEW, GRID }

const INK := Color("#384361")
const PAPER := Color("#f5ead4")
const BLUEPRINT := Color("#eaf0ec")
const BODY := preload("res://assets/sprites/tank_body.png")
const TURRET := preload("res://assets/sprites/tank_turret.png")

@export var surface := Surface.DESK
@export var show_tank := false

var tank: Node2D
var turret: Node2D
var card_selected := false
var card_highlighted := false


func _ready() -> void:
	resized.connect(_refresh)
	if surface == Surface.DESK and show_tank:
		tank = Node2D.new()
		tank.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(tank)
		_add_art(tank, BODY, Vector2(-693, -615), 0.082, 0.105)
		turret = Node2D.new()
		tank.add_child(turret)
		_add_art(turret, TURRET, Vector2(-234, -270), 0.058, 0.078)
	_refresh()
	set_process(is_instance_valid(turret) and not Engine.is_editor_hint())


func _process(_delta: float) -> void:
	turret.rotation = sin(Time.get_ticks_msec() * 0.00065) * 0.48 - 0.15


func _add_art(parent: Node2D, texture: Texture2D, offset: Vector2, art_scale: float, angle: float) -> void:
	var art := Sprite2D.new()
	art.texture = texture
	art.centered = false
	art.offset = offset
	art.scale = Vector2.ONE * art_scale
	art.rotation = angle
	parent.add_child(art)


func _refresh() -> void:
	if is_instance_valid(tank):
		tank.position = size * Vector2(0.735, 0.51)
		tank.scale = Vector2.ONE * minf(size.x / 430.0, size.y / 245.0)
		tank.rotation = -0.12
	queue_redraw()


func set_card_state(selected: bool, highlighted: bool) -> void:
	card_selected = selected
	card_highlighted = highlighted
	queue_redraw()


func _draw() -> void:
	if size.x < 30.0 or size.y < 30.0:
		return
	match surface:
		Surface.DESK:
			draw_rect(Rect2(Vector2.ZERO, size), PAPER)
			_draw_grain()
			_draw_blueprint()
		Surface.PLAIN:
			draw_rect(Rect2(Vector2.ZERO, size), PAPER)
			_draw_grain()
		Surface.CARD:
			var fill := Color("#fff6e3")
			if card_selected or card_highlighted:
				fill = Color("#e7ecdf") if card_selected else Color("#f2eddb")
			_draw_sheet(Rect2(Vector2(4, 4), size - Vector2(13, 13)), fill, 5.0)
			if card_selected or card_highlighted:
				var stroke := Color("#3d4c90") if card_selected else Color("#787fa0")
				draw_line(Vector2(12, 15), Vector2(12, size.y - 21), stroke, 3.0, true)
		Surface.PREVIEW:
			_draw_sheet(Rect2(Vector2(7, 7), size - Vector2(18, 18)), Color("#fff6e4"), 9.0)
			_draw_tape(Vector2(size.x - 58, 28), 0.25)
		Surface.GRID:
			var plot := Rect2(Vector2(1, 1), size - Vector2(2, 2))
			draw_rect(plot, Color(0.80, 0.86, 0.90, 0.22))
			var line := Color(0.23, 0.35, 0.58, 0.11)
			for x in range(0, int(size.x), 24):
				draw_line(Vector2(x, 0), Vector2(x, size.y), line, 1.0)
			for y in range(0, int(size.y), 24):
				draw_line(Vector2(0, y), Vector2(size.x, y), line, 1.0)
		Surface.STRIP:
			_draw_sheet(Rect2(Vector2(2, 2), size - Vector2(7, 7)), Color("#fff5dd"), 3.0)
		Surface.PANEL:
			_draw_sheet(Rect2(Vector2(8, 8), size - Vector2(19, 19)), Color("#fff5e0"), 8.0)
			_draw_tape(Vector2(56, 21), -0.32)
			_draw_tape(size - Vector2(52, 23), -0.31)


func _draw_grain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 820
	for i in 2700:
		var start := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var end := start + Vector2(rng.randf_range(1, 6), rng.randf_range(-2, 2))
		draw_line(start, end, Color(0.35, 0.24, 0.15, rng.randf_range(0.025, 0.10)), 1.0, true)


func _draw_blueprint() -> void:
	var sheet_size := size * Vector2(0.40, 0.74)
	var sheet := Rect2(-sheet_size * 0.5, sheet_size)
	draw_set_transform(size * Vector2(0.735, 0.51), -0.12)
	_draw_sheet(sheet, BLUEPRINT, 13.0)
	var grid := sheet.grow(-24.0)
	var steps := 16
	for i in range(steps + 1):
		var fraction := float(i) / steps
		var x := lerpf(grid.position.x, grid.end.x, fraction)
		var y := lerpf(grid.position.y, grid.end.y, fraction)
		var color := Color(0.21, 0.36, 0.61, 0.27 if i % 4 == 0 else 0.13)
		draw_line(Vector2(x, grid.position.y), Vector2(x, grid.end.y), color, 1.0, true)
		draw_line(Vector2(grid.position.x, y), Vector2(grid.end.x, y), color, 1.0, true)
	_draw_tape(sheet.position + Vector2(27, 19), -0.48)
	_draw_tape(sheet.end - Vector2(25, 19), -0.48)
	draw_set_transform(Vector2.ZERO)


func _draw_sheet(rect: Rect2, fill: Color, depth: float) -> void:
	var corner := rect.position
	var end := rect.end
	var edge := PackedVector2Array([
		corner + Vector2(3, 3), Vector2(rect.get_center().x - 3, corner.y),
		Vector2(end.x - 3, corner.y + 2), Vector2(end.x, rect.get_center().y),
		end - Vector2(2, 1), Vector2(rect.get_center().x, end.y - 2),
		Vector2(corner.x + 2, end.y), Vector2(corner.x, rect.get_center().y + 1),
	])
	var shadow := edge.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(depth * 0.7, depth)
	draw_colored_polygon(shadow, Color(0.25, 0.18, 0.11, 0.15))
	draw_colored_polygon(edge, fill)
	edge.append(edge[0])
	draw_polyline(edge, INK, 1.6, true)


func _draw_tape(center: Vector2, angle: float) -> void:
	var tape := PackedVector2Array([
		Vector2(-53, -16), Vector2(52, -15), Vector2(47, -6),
		Vector2(53, 1), Vector2(48, 8), Vector2(52, 16),
		Vector2(-51, 15), Vector2(-47, 5), Vector2(-53, -3), Vector2(-48, -9),
	])
	for i in tape.size():
		tape[i] = center + tape[i].rotated(angle)
	draw_colored_polygon(tape, Color("#ead3a1"))
	tape.append(tape[0])
	draw_polyline(tape, Color(0.55, 0.42, 0.25, 0.65), 1.0, true)
