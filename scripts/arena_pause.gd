extends CenterContainer

signal resumed(paused_msec: int)

@onready var resume_button: TextureButton = %ResumeButton

var paused_at_msec: int
var previous_mouse_mode: Input.MouseMode


func _ready() -> void:
	resume_button.pressed.connect(_resume)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if visible:
			_resume()
		else:
			_pause()


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


func disable() -> void:
	if visible:
		_resume()
	set_process_input(false)


func _pause() -> void:
	paused_at_msec = Time.get_ticks_msec()
	previous_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	resume_button.grab_focus()


func _resume() -> void:
	resumed.emit(Time.get_ticks_msec() - paused_at_msec)
	hide()
	Input.mouse_mode = previous_mouse_mode
	get_tree().paused = false
