extends CenterContainer

signal resumed(paused_msec: int)
signal quit_to_menu_confirmed

@onready var resume_button: TextureButton = %ResumeButton
@onready var quit_button: TextureButton = %PauseQuitToMenu
@onready var quit_dialog: ConfirmationOverlay = $"../QuitDialog"

var paused_at_msec: int
var previous_mouse_mode: Input.MouseMode


func _ready() -> void:
	resume_button.pressed.connect(_resume)
	quit_button.pressed.connect(_open_quit_dialog)
	quit_dialog.stay_pressed.connect(_resume)
	quit_dialog.confirm_pressed.connect(_confirm_quit_to_menu)
	call_deferred("_configure_quit_dialog")


func _configure_quit_dialog() -> void:
	quit_dialog.configure(
		"Back to the drawing board?",
		"End this run? The next one starts with a fresh 60 seconds.",
		"Keep Playing",
		"End Run & Return"
	)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return

	get_viewport().set_input_as_handled()
	if quit_dialog.visible:
		quit_dialog.hide()
		quit_button.grab_focus()
	elif visible:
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


func _open_quit_dialog() -> void:
	quit_dialog.open_dialog()


func _confirm_quit_to_menu() -> void:
	quit_to_menu_confirmed.emit()


func _resume() -> void:
	quit_dialog.hide()
	resumed.emit(Time.get_ticks_msec() - paused_at_msec)
	hide()
	Input.mouse_mode = previous_mouse_mode
	get_tree().paused = false
