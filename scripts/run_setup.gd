extends Control

@export_enum("Mode", "Tank", "Arena") var screen := 0

const Roster := preload("res://scripts/roguelite_roster.gd")
const Surface := preload("res://scripts/paper_surface.gd")
const LOCK := preload("res://assets/sprites/ui/hand_drawn_lock.png")
const FILL := preload("res://assets/sprites/ui/stat_bar_fill.png")
const STOPWATCH := preload("res://assets/sprites/clock_map.png")
const FONT := preload("res://assets/fonts/BalsamiqSans-Bold.ttf")
const BUTTON := preload("res://scenes/paper_menu_button.tscn")
const MUSIC := preload("res://assets/audio/windup_menu_loop.wav")
const INK := Color("#222643")
const ARENAS := [
	{"name": "Stopwatch", "desc": "Bank shots around the clock rim and dodge hostile clones."},
	{"name": "Workshop", "desc": "Unlocks when the Workshop map is added."},
	{"name": "Split Dial", "desc": "Unlocks when the Split Dial map is added."},
]

var selected := 0
var detail: VBoxContainer
var preview_art: Control
var advance: TextureButton
var tiles: Array[Button] = []
var tile_frames: Array[Control] = []
var list: ScrollContainer
var dragging := false
var drag_distance := 0.0
var drag_start := 0
var pressed_tile := -1

func _ready() -> void:
	_paper(self, Surface.Surface.PLAIN)
	var music := AudioStreamPlayer.new()
	music.stream = MUSIC
	music.bus = &"Music"
	add_child(music)
	music.finished.connect(music.play)
	music.play()

	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.custom_minimum_size.x = 1330
	layout.add_theme_constant_override("separation", 24)
	center.add_child(layout)
	layout.add_child(_label(["Choose a Mode", "Select a Tank", "Select an Arena"][screen], 66))
	if screen == 0:
		_build_modes(layout)
	else:
		_build_selector(layout)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 28)
	layout.add_child(footer)
	footer.add_child(_button("Back", _go_back))
	if screen != 0:
		advance = _button("Choose Arena" if screen == 1 else "Start Run", _advance)
		footer.add_child(advance)
		_select(Roster.selected_tank if screen == 1 else 0)
		tiles[selected].grab_focus()

func _build_modes(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 38)
	layout.add_child(row)
	for index in 2:
		var card := Button.new()
		card.custom_minimum_size = Vector2(645, 455)
		card.flat = true
		row.add_child(card)
		var frame := _paper(card, Surface.Surface.CARD)
		_remove_button_backdrop(card)
		var column := VBoxContainer.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 12)
		card.add_child(column)
		column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		column.offset_left = 45
		column.offset_right = -56
		column.offset_top = 46
		column.offset_bottom = -44
		column.add_child(_label("Roguelite" if index == 0 else "Classic", 43))
		var art := Control.new()
		art.custom_minimum_size.y = 235
		art.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_child(art)
		_paper(art, Surface.Surface.GRID)
		_place_art(art, STOPWATCH, Rect2(-229, -100, 245, 200))
		var tank := _tank_art(3 if index == 0 else 0, false, Vector2(170, 151))
		art.add_child(tank)
		tank.position = Vector2(324, 47)
		column.add_child(_label("Build your tank and fight hostile clones." if index == 0 else "Eight targets against your recorded past.", 25))
		card.pressed.connect(_open.bind("res://scenes/tank_select.tscn" if index == 0 else "res://scenes/mode_select.tscn"))
		_bind_frame(card, frame)
		if index == 0:
			card.grab_focus.call_deferred()

func _build_selector(layout: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	layout.add_child(row)
	list = ScrollContainer.new()
	list.custom_minimum_size = Vector2(345, 550)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	row.add_child(list)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 13)
	list.add_child(stack)
	var count := Roster.TANKS.size() if screen == 1 else ARENAS.size()
	for index in count:
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(0, 135)
		tile.flat = true
		stack.add_child(tile)
		tiles.append(tile)
		var frame := _paper(tile, Surface.Surface.CARD)
		tile_frames.append(frame)
		_remove_button_backdrop(tile)
		_bind_frame(tile, frame)
		var name := _label(_item(index).name, 30)
		tile.add_child(name)
		name.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		name.offset_left = 111
		name.offset_right = -23
		name.offset_top = 8
		name.offset_bottom = -9
		var locked := _locked(index)
		if screen == 1:
			var icon_tank := _tank_art(index, locked, Vector2(83, 74))
			icon_tank.position = Vector2(32, 30)
			tile.add_child(icon_tank)
		elif not locked:
			var thumbnail := _texture(STOPWATCH)
			thumbnail.position = Vector2(31, 30)
			thumbnail.size = Vector2(88, 72)
			tile.add_child(thumbnail)
		if locked:
			var icon := _texture(LOCK)
			icon.position = Vector2(59, 59) if screen == 1 else Vector2(52, 45)
			icon.size = Vector2(34, 40)
			tile.add_child(icon)
		tile.gui_input.connect(_tile_input.bind(index))
		tile.pressed.connect(_tile_pressed.bind(index))

	var exhibit := VBoxContainer.new()
	exhibit.custom_minimum_size.x = 948
	exhibit.add_theme_constant_override("separation", 12)
	row.add_child(exhibit)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(824, 464)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	exhibit.add_child(preview)
	_paper(preview, Surface.Surface.PREVIEW)
	preview_art = Control.new()
	preview_art.mouse_filter = MOUSE_FILTER_IGNORE
	preview_art.clip_contents = true
	preview.add_child(preview_art)
	preview_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	preview_art.offset_left = 10
	preview_art.offset_top = 10
	preview_art.offset_right = -15
	preview_art.offset_bottom = -15
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 5)
	exhibit.add_child(detail)

func _tile_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed_tile = index
		dragging = false
		drag_distance = 0
		drag_start = list.scroll_vertical
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and pressed_tile == index:
		drag_distance += event.relative.y
		dragging = dragging or absf(drag_distance) > 7
		if dragging:
			list.scroll_vertical = drag_start - roundi(drag_distance)

func _tile_pressed(index: int) -> void:
	if not dragging:
		_select(index)
	dragging = false
	pressed_tile = -1

func _select(index: int) -> void:
	selected = index
	for i in tiles.size():
		_sync_frame(tiles[i], tile_frames[i])
	for container in [preview_art, detail]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()

	var item := _item(index)
	var locked := _locked(index)
	if screen == 1:
		_paper(preview_art, Surface.Surface.GRID)
		var extent := Vector2(562, 366)
		var tank := _tank_art(index, locked, extent)
		preview_art.add_child(tank)
		_set_centered_rect(tank, Rect2(-extent * 0.5, extent))
	elif locked:
		var placeholder := ColorRect.new()
		placeholder.color = Color("#282933")
		placeholder.mouse_filter = MOUSE_FILTER_IGNORE
		preview_art.add_child(placeholder)
		placeholder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	else:
		var atlas := AtlasTexture.new()
		atlas.atlas = STOPWATCH
		atlas.region = Rect2(253, 0, 1347, 900)
		var map := _texture(atlas)
		map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview_art.add_child(map)
		map.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if locked:
		_place_art(preview_art, LOCK, Rect2(-40, -40, 80, 80))
	detail.add_child(_label(item.name, 34))
	var caption: String = item.desc
	if locked and screen == 1:
		caption = "Unlock at %d career targets in either mode (%d / %d)" % [item.needed, Roster.career_targets(), item.needed]
	detail.add_child(_label(caption, 25))
	if not locked and screen == 1:
		_add_stats(item.stats)
	advance.disabled = locked

func _add_stats(values: Vector3i) -> void:
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 23)
	detail.add_child(stats)
	for index in 3:
		var column := VBoxContainer.new()
		stats.add_child(column)
		column.add_child(_label(["Range", "Speed", "Armor"][index], 22))
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(227, 31)
		column.add_child(bar)
		for segment in 10:
			var cell := Panel.new()
			cell.mouse_filter = MOUSE_FILTER_IGNORE
			cell.position = Vector2(3.0 + segment * 22.4, 4)
			cell.size = Vector2(20, 23)
			var border := StyleBoxFlat.new()
			border.bg_color = Color("#f1e7d0")
			border.border_color = INK
			border.set_border_width_all(1)
			cell.add_theme_stylebox_override("panel", border)
			bar.add_child(cell)
			if segment < values[index]:
				var fill := _texture(FILL)
				fill.stretch_mode = TextureRect.STRETCH_SCALE
				cell.add_child(fill)
				fill.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _tank_art(index: int, locked: bool, extent: Vector2) -> Control:
	var art := Control.new()
	art.size = extent
	art.mouse_filter = MOUSE_FILTER_IGNORE
	var pose := Node2D.new()
	pose.scale = Vector2.ONE * minf(extent.x / 170.0, extent.y / 119.0)
	pose.position = extent * Vector2(0.43, 0.53)
	pose.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if locked:
		pose.modulate = Color("#111118")
	art.add_child(pose)
	var body := Sprite2D.new()
	var turret := Sprite2D.new()
	var material := ShaderMaterial.new()
	material.shader = Roster.TREAD_SHADER
	body.material = material
	Roster.configure_art(body, turret, index, material)
	pose.add_child(body)
	pose.add_child(turret)
	return art

func _place_art(parent: Control, texture: Texture2D, box: Rect2) -> void:
	var visual := _texture(texture)
	parent.add_child(visual)
	_set_centered_rect(visual, box)


func _set_centered_rect(control: Control, box: Rect2) -> void:
	control.set_anchors_preset(PRESET_CENTER)
	control.offset_left = box.position.x
	control.offset_top = box.position.y
	control.offset_right = box.end.x
	control.offset_bottom = box.end.y

func _paper(parent: Control, kind: int) -> Control:
	var paper := Surface.new()
	paper.surface = kind
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(paper)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return paper


func _remove_button_backdrop(button: Button) -> void:
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _bind_frame(button: Button, frame: Control) -> void:
	var refresh := _sync_frame.bind(button, frame)
	button.mouse_entered.connect(refresh)
	button.mouse_exited.connect(refresh)
	button.focus_entered.connect(refresh)
	button.focus_exited.connect(refresh)


func _sync_frame(button: Button, frame: Control) -> void:
	frame.set_card_state(tiles.find(button) == selected, button.is_hovered() or button.has_focus())


func _texture(texture: Texture2D) -> TextureRect:
	var visual := TextureRect.new()
	visual.texture = texture
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.mouse_filter = MOUSE_FILTER_IGNORE
	return visual

func _label(value: String, point: int) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", point)
	label.add_theme_color_override("font_color", INK)
	return label

func _button(caption: String, action: Callable) -> TextureButton:
	var button := BUTTON.instantiate() as TextureButton
	button.set("caption", caption)
	button.pressed.connect(action)
	return button

func _item(index: int) -> Dictionary:
	return Roster.TANKS[index] if screen == 1 else ARENAS[index]

func _locked(index: int) -> bool:
	return Roster.career_targets() < Roster.TANKS[index].needed if screen == 1 else index != 0

func _advance() -> void:
	if _locked(selected):
		return
	if screen == 1:
		Roster.selected_tank = selected
		_open("res://scenes/arena_select.tscn")
	else:
		_open("res://scenes/roguelite_arena.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()

func _go_back() -> void:
	_open(["res://scenes/main_menu.tscn", "res://scenes/run_mode_select.tscn", "res://scenes/tank_select.tscn"][screen])

func _open(path: String) -> void:
	LoadingScreen.change_scene_to(path)
