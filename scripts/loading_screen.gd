extends CanvasLayer

@onready var screen: Control = $Screen
@onready var tank_spinner: Node2D = $Screen/TankSpinner

var loading := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screen.hide()
	get_viewport().size_changed.connect(_center_tank)
	_center_tank()


func _process(delta: float) -> void:
	if screen.visible:
		tank_spinner.rotation += delta * 1.8


func change_scene_to(path: String) -> void:
	if loading:
		return

	loading = true
	screen.show()
	tank_spinner.rotation = 0.0
	var request_error := ResourceLoader.load_threaded_request(path)
	if request_error != OK:
		screen.hide()
		loading = false
		push_error("Failed to start loading %s: %s" % [path, error_string(request_error)])
		return

	await get_tree().process_frame
	while true:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed_scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed_scene == null:
				screen.hide()
				loading = false
				push_error("Loaded resource is not a scene: %s" % path)
				return

			var change_error := get_tree().change_scene_to_packed(packed_scene)
			if change_error != OK:
				screen.hide()
				loading = false
				push_error("Failed to change to %s: %s" % [path, error_string(change_error)])
				return

			await get_tree().process_frame
			screen.hide()
			loading = false
			return

		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			screen.hide()
			loading = false
			push_error("Failed to load scene: %s" % path)
			return

		await get_tree().process_frame


func _center_tank() -> void:
	tank_spinner.position = screen.size * 0.5
