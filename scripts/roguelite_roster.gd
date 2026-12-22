extends RefCounted

const SAVE_PATH := "user://tank_unlocks.cfg"
const STANDARD_BODY := preload("res://assets/sprites/tank_body.png")
const STANDARD_TURRET := preload("res://assets/sprites/tank_turret.png")
const SCOUT_BODY := preload("res://assets/sprites/scout_tank_body.png")
const SCOUT_TURRET := preload("res://assets/sprites/scout_tank_turret.png")
const HEAVY_BODY := preload("res://assets/sprites/heavy_tank_body.png")
const DUPLEX_BODY := preload("res://assets/sprites/duplex_tank_body.png")
const DUPLEX_TURRET := preload("res://assets/sprites/duplex_tank_turret.png")

const TREAD_SHADER := preload("res://assets/tank_treads.gdshader")
const BODY_WIDTHS := [120.0, 106.0, 145.0, 120.0]
const BODY_PIVOTS := [Vector2(693, 615), Vector2(307, 501), Vector2(912, 693), Vector2(693, 615)]
const BODY_ANGLES := [0.105, 0.0, 0.14, 0.105]
const TURRET_PIVOTS := [Vector2(234, 270), Vector2(130, 165), Vector2(234, 270), Vector2(178, 227)]
const TURRET_SCALES := [0.058, 0.091, 0.06554, 0.060]
const TURRET_ANGLES := [0.078, 0.0, 0.078, 0.0]

static var selected_tank := 0

const TANKS := [
	{"name": "Standard", "desc": "Balanced handling and a dependable single barrel.", "needed": 0,
	 "range": 3300.0, "speed": 190.0, "armor": 2, "stats": Vector3i(7, 6, 4)},
	{"name": "Scout", "desc": "Fast across the arena, with a shorter shot and light armor.", "needed": 8,
	 "range": 2300.0, "speed": 275.0, "armor": 1, "stats": Vector3i(5, 9, 2)},
	{"name": "Heavy", "desc": "Thick armor and long reach. Takes longer to get moving.", "needed": 16,
	 "range": 4400.0, "speed": 135.0, "armor": 4, "stats": Vector3i(10, 4, 8)},
	{"name": "Duplex", "desc": "Tap to alternate barrels. Hold fire to release both together.", "needed": 24,
	 "range": 2850.0, "speed": 175.0, "armor": 2, "stats": Vector3i(6, 5, 4)},
]

static func body_for(index: int) -> Texture2D:
	return [STANDARD_BODY, SCOUT_BODY, HEAVY_BODY, DUPLEX_BODY][index]

static func turret_for(index: int) -> Texture2D:
	return [STANDARD_TURRET, SCOUT_TURRET, STANDARD_TURRET, DUPLEX_TURRET][index]

static func configure_art(body: Sprite2D, turret: Sprite2D, index: int, ink_material: ShaderMaterial) -> void:
	body.texture = body_for(index)
	body.centered = false
	body.offset = -BODY_PIVOTS[index]
	body.rotation = BODY_ANGLES[index]
	body.scale = Vector2.ONE * BODY_WIDTHS[index] / body.texture.get_width()

	turret.texture = turret_for(index)
	turret.centered = false
	turret.offset = -TURRET_PIVOTS[index]
	turret.rotation = TURRET_ANGLES[index]
	turret.scale = Vector2.ONE * TURRET_SCALES[index]

	ink_material.set_shader_parameter("ink_finish", 0.80 if index in [1, 2] else 0.0)
	match index:
		1:
			ink_material.set_shader_parameter("left_edges", Vector4(0.100, 0.345, 0.055, 0.168))
			ink_material.set_shader_parameter("right_edges", Vector4(0.622, 0.884, 0.866, 0.968))
			ink_material.set_shader_parameter("track_y", Vector4(0.114, 0.974, 0.073, 0.932))
			ink_material.set_shader_parameter("tread_spacing", 0.153)
		2:
			ink_material.set_shader_parameter("left_edges", Vector4(0.014, 0.117, 0.037, 0.155))
			ink_material.set_shader_parameter("left_inner_edges", Vector4(0.125, 0.214, 0.161, 0.272))
			ink_material.set_shader_parameter("right_inner_edges", Vector4(0.687, 0.755, 0.791, 0.895))
			ink_material.set_shader_parameter("right_edges", Vector4(0.771, 0.843, 0.906, 0.987))
			ink_material.set_shader_parameter("track_y", Vector4(0.150, 0.984, 0.023, 0.797))
			ink_material.set_shader_parameter("inner_y", Vector4(0.143, 0.943, 0.052, 0.807))
			ink_material.set_shader_parameter("tread_spacing", 0.116)

	if index in [1, 3]:
		var turret_ink := ShaderMaterial.new()
		turret_ink.shader = TREAD_SHADER
		turret_ink.set_shader_parameter("ink_finish", 0.64 if index == 1 else 0.38)
		turret.material = turret_ink


static func career_targets() -> int:
	var save := ConfigFile.new()
	if save.load(SAVE_PATH) == OK:
		return maxi(0, int(save.get_value("progress", "targets", 0)))
	return 0

static func register_target() -> String:
	var previous := career_targets()
	var next := previous + 1
	var save := ConfigFile.new()
	save.set_value("progress", "targets", next)
	if save.save(SAVE_PATH) != OK:
		push_warning("Could not save tank unlock progress")
		return ""
	for tank: Dictionary in TANKS:
		if tank.needed == next:
			return tank.name
	return ""
