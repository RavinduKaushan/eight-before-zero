extends Node2D

const Build := preload("res://scripts/tank_build.gd")
const Shot := preload("res://scripts/tank_shot.gd")
const Tank := preload("res://scripts/player_tank.gd")
const TankScene := preload("res://scenes/tank.tscn")
const Roster := preload("res://scripts/roguelite_roster.gd")
const CARD := preload("res://assets/sprites/ui/prototype_upgrade_card.png")
const INK := Color("#702940")
const WINDUP := 0.65

class Enemy:
	var tank: Tank
	var number: int
	var cooldown: float
	var windup := 0.0
	var direction := Vector2.ZERO
	var removed := false
	var shots_fired := 0
	var volley := false
	var windup_total := 0.0

var player: Tank
var arena: Node2D
var enemies: Array[Enemy] = []
var armor_label: Label
var threat_label: Label
var clock_label: Label
var overlay: Control
var shell_label: Label

func setup(owner_arena: Node2D, tank: Tank, completion: VBoxContainer) -> void:
	arena = owner_arena
	player = tank
	var index := Roster.selected_tank
	player.configure_chassis(index)
	player.shot_mask |= Shot.HOSTILE_LAYER
	player.initialize_build(Build.new(), Roster.TANKS[index].armor)
	player.armor_changed.connect(_update_hud)
	armor_label = Label.new()
	threat_label = Label.new()
	clock_label = Label.new()
	shell_label = Label.new()
	shell_label.add_theme_font_size_override("font_size", 20)
	for label in [armor_label, threat_label, clock_label, shell_label]:
		label.add_theme_color_override("font_color", Color("#222643"))
		label.add_theme_font_size_override("font_size", 23)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		completion.add_child(label)
	show_time(arena.time_limit_seconds)
	_update_hud()

func reset_enemies(spawns: Array[Vector2], count: int) -> void:
	# Keep surviving clone instances and their builds. A defeated slot stays empty.
	var previous_count := enemies.size()
	while enemies.size() < count:
		var enemy := Enemy.new()
		enemy.number = enemies.size() + 1
		var tank := TankScene.instantiate() as Tank
		tank.is_clone = true
		add_child(tank)
		tank.configure_chassis(player.tank_index)
		tank.initialize_build(player.build.snapshot(), player.armor, player.shell_type)
		tank.collision_layer = Shot.HOSTILE_LAYER
		tank.collision_mask = Shot.ARENA_LAYER
		tank.modulate = Color(0.68, 0.54, 0.75, 0.92)
		tank.hit_by_clone.connect(_eliminate.bind(enemy))
		enemy.tank = tank
		enemies.append(enemy)

	for enemy in enemies:
		if enemy.removed:
			continue
		var armor := enemy.tank.max_armor if enemy.number <= previous_count else enemy.tank.armor
		enemy.tank.restore_clone(spawns[enemy.number - 1], armor)
		enemy.cooldown = (0.8 + (enemy.number - 1) * 0.43) * enemy.tank.build.factor("reload")
		enemy.windup = 0.0
	_update_hud()
	queue_redraw()

func tick(delta: float) -> void:
	for enemy in enemies:
		if enemy.removed:
			continue
		var tank := enemy.tank
		tank.tick_combat(delta)
		if enemy.removed:
			continue
		if tank.stun > 0.0:
			continue
		var to_player := player.position - tank.position
		var has_line := _clear_path(tank.position, player.position)
		if enemy.windup > 0.0:
			enemy.windup -= delta
			if enemy.windup <= 0.0:
				for plan in tank.make_shot(enemy.direction, enemy.volley, true):
					arena._spawn_shot(plan, enemy.number)
				tank.fire_sound.play()
				tank._recoil()
				enemy.shots_fired += 1
				tank.shell_type = tank.build.next_shell(tank.shell_type, 1)
				enemy.cooldown = (1.35 + float(enemy.number % 3) * 0.33) * tank.build.factor("reload")
			continue
		enemy.cooldown -= delta
		if has_line and enemy.cooldown <= 0.0 and to_player.length() < minf(tank.shot_range, 680.0):
			enemy.direction = to_player.normalized()
			if enemy.direction == Vector2.ZERO:
				enemy.direction = Vector2.RIGHT
			tank.turret.global_rotation = enemy.direction.angle()
			enemy.volley = tank.tank_index == 3 and enemy.shots_fired % 4 == 3
			enemy.windup_total = WINDUP + (0.35 if enemy.volley else 0.0)
			enemy.windup = enemy.windup_total
			continue

		var direction := to_player.normalized()
		var throttle := 0.72
		if not has_line:
			var side := 1.0 if enemy.number % 2 else -1.0
			direction = _detour(tank, direction, side)
		elif to_player.length() < 170.0:
			throttle = -0.65
		var prior := tank.position
		var previous_angle := tank.rotation
		var rotation_error := angle_difference(tank.rotation, direction.angle() + PI / 2.0)
		var steering := clampf(rotation_error / 0.25, -1.0, 1.0)
		tank.drive_step(steering, throttle, delta)
		tank.move_and_slide()
		tank.turret.global_rotation = to_player.angle()
		tank._animate_treads(tank.position.distance_to(prior), angle_difference(previous_angle, tank.rotation), delta)
	queue_redraw()

func _detour(tank: Tank, forward: Vector2, side: float) -> Vector2:
	for angle: float in [0.0, 0.9 * side, -0.9 * side, 1.6 * side, -1.6 * side, PI]:
		var route := forward.rotated(angle)
		if not tank.test_move(tank.global_transform, route * 78.0):
			return route
	return -forward

func _clear_path(start: Vector2, end: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(start, end, Shot.ARENA_LAYER)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _draw() -> void:
	for enemy in enemies:
		if enemy.removed:
			continue
		var center := enemy.tank.position
		draw_arc(center, 53.0, 0.0, TAU, 36, Color(0.43, 0.18, 0.33, 0.45), 2.5, true)
		var pip_width := minf(11.0, 64.0 / enemy.tank.max_armor)
		for index in enemy.tank.max_armor:
			var x := center.x + (index - enemy.tank.max_armor * 0.5) * pip_width
			var pip := Rect2(x, center.y - 66.0, pip_width - 2.0, 7.0)
			draw_rect(pip, INK if index < enemy.tank.armor else Color("#eae5d9"))
			draw_rect(pip, INK, false, 1.0)
		if enemy.windup > 0.0:
			var start := center + enemy.direction * enemy.tank.muzzle_length
			var end := center + enemy.direction * 200.0
			var color: Color = INK if enemy.tank.shell_type == Build.Shell.KINETIC else Build.SHELL_INK[enemy.tank.shell_type]
			if enemy.volley:
				var side := enemy.direction.orthogonal() * 6.5
				draw_dashed_line(start + side, end + side, color, 4.0, 15.0, true, true)
				draw_dashed_line(start - side, end - side, color, 4.0, 15.0, true, true)
			else:
				draw_dashed_line(start, end, color, 4.0, 15.0, true, true)
			draw_arc(center, 58.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - enemy.windup / enemy.windup_total), 32, color, 4.0, true)


func _eliminate(owner_number: int, enemy: Enemy) -> void:
	if owner_number != 0 or enemy.removed:
		return
	enemy.removed = true
	enemy.tank.collision_layer = 0
	enemy.tank.queue_free()
	_update_hud()
	queue_redraw()

func _update_hud() -> void:
	armor_label.text = "Armor  %d / %d" % [player.armor, player.max_armor]
	var count := 0
	for enemy in enemies:
		count += int(not enemy.removed)
	threat_label.text = "Hostile clones  %d" % count
	var alternatives := PackedStringArray()
	for shell in Build.SHELL_NAMES.size():
		if player.build.has_shell(shell) and shell != player.shell_type:
			alternatives.append("%d %s" % [shell, Build.SHELL_NAMES[shell]])
	shell_label.text = "Shell  %d %s" % [player.shell_type, Build.SHELL_NAMES[player.shell_type]]
	if not alternatives.is_empty():
		shell_label.text += "\n" + "   ".join(alternatives)
	shell_label.add_theme_color_override("font_color", INK if player.shell_type == Build.Shell.KINETIC else Build.SHELL_INK[player.shell_type].darkened(0.28))


func _unhandled_input(event: InputEvent) -> void:
	if not player.is_physics_processing() or player.armor <= 0:
		return
	var choice: int = player.shell_type
	if event is InputEventKey and event.pressed and not event.echo:
		var key_index := [KEY_0, KEY_1, KEY_2, KEY_3].find(event.keycode)
		if key_index >= 0:
			choice = key_index
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			choice = player.build.next_shell(choice, 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			choice = player.build.next_shell(choice, -1)
	if choice != player.shell_type and player.build.has_shell(choice):
		player.shell_type = choice
		player.shot_hold = -1.0
		_update_hud()
		get_viewport().set_input_as_handled()


func show_time(seconds: int) -> void:
	clock_label.text = "Time  %d:%02d" % [seconds / 60, seconds % 60]


func show_round_offer(round_number: int) -> void:
	if overlay != null:
		return
	player.shot_hold = -1.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay = Control.new()
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	arena.get_node("ResultLayer").add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.09, 0.15, 0.69)
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 22)
	center.add_child(content)
	content.add_child(_light_label("CHOOSE AN UPGRADE", 51))
	content.add_child(_light_label("ROUND %d CLEARED" % round_number, 23))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 25)
	content.add_child(row)
	var choices := player.build.available_cards()
	choices.shuffle()
	for index in choices.slice(0, 3):
		var button := Button.new()
		button.flat = true
		button.custom_minimum_size = Vector2(323, 387)
		row.add_child(button)
		var texture := _panel_art(CARD)
		button.add_child(texture)
		texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var card: Dictionary = Build.UPGRADES[index]
		var title := _light_label(card.name, 28)
		var benefit := _light_label(card.benefit, 19)
		var downside := _light_label(card.cost, 19)
		var details := _light_label("Stack %d / %d" % [player.build.stacks.get(index, 0), card.cap], 19)
		benefit.add_theme_color_override("font_color", Color("#d4ebca"))
		downside.add_theme_color_override("font_color", Color("#ffbaaa"))
		_add_card_label(button, title, 42, 99)
		_add_card_label(button, benefit, 260, 306)
		_add_card_label(button, downside, 307, 353)
		_add_card_label(button, details, 166, 216)
		details.hide()
		button.mouse_entered.connect(details.show)
		button.mouse_exited.connect(details.hide)
		button.focus_entered.connect(func(): texture.modulate = Color("#bdc8ed"))
		button.focus_exited.connect(func(): texture.modulate = Color.WHITE)
		button.tooltip_text = details.text
		button.pressed.connect(_choose_upgrade.bind(index))
	row.get_child(0).grab_focus()

func _add_card_label(card: Button, label: Label, top: float, bottom: float) -> void:
	card.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 18
	label.offset_right = -18
	label.offset_top = top
	label.offset_bottom = bottom
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _panel_art(texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

func _light_label(value: String, point: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", point)
	label.add_theme_color_override("font_color", Color("#fff5e4"))
	return label

func _choose_upgrade(index: int) -> void:
	if overlay == null or not player.equip_upgrade(index):
		return
	overlay.queue_free()
	overlay = null
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	arena.resume_after_upgrade()
