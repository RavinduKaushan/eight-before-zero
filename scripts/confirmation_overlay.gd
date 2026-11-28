extends Control
class_name ConfirmationOverlay

signal stay_pressed
signal confirm_pressed

@onready var stay_button: TextureButton = %StayButton
@onready var confirm_button: TextureButton = %ConfirmButton


func _ready() -> void:
	stay_button.pressed.connect(_on_stay_pressed)
	confirm_button.pressed.connect(_on_confirm_pressed)


func open_dialog() -> void:
	show()
	stay_button.grab_focus()


func configure(title: String, message: String, stay_caption: String, confirm_caption: String) -> void:
	(get_node("Center/Panel/Contents/DialogTitle") as Label).text = title
	(get_node("Center/Panel/Contents/DialogMessage") as Label).text = message
	_set_button_caption(stay_button, stay_caption)
	_set_button_caption(confirm_button, confirm_caption)


func _on_stay_pressed() -> void:
	hide()
	stay_pressed.emit()


func _on_confirm_pressed() -> void:
	confirm_pressed.emit()


func _set_button_caption(button: TextureButton, caption: String) -> void:
	button.caption = caption
	button.get_node("Label").text = caption
