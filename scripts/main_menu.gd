extends Control


func _ready() -> void:
	$MenuButtons/PlayButton.pressed.connect(_choose_mode)
	$MenuButtons/QuitButton.pressed.connect(_quit_game)
	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _choose_mode() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/mode_select.tscn")
	if error != OK:
		push_error("Failed to open mode selection: %s" % error)


func _quit_game() -> void:
	get_tree().quit()
