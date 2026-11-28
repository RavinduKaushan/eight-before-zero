extends Control


func _ready() -> void:
	var buttons := $MenuButtons
	var normal_texture: Texture2D = $MenuButtons/PlayButton.texture_normal
	var click_mask := BitMap.new()
	click_mask.create_from_image_alpha(normal_texture.get_image(), 0.15)
	for button: TextureButton in buttons.get_children():
		button.texture_click_mask = click_mask

	$MenuButtons/PlayButton.pressed.connect(_start_game)
	$MenuButtons/QuitButton.pressed.connect(_quit_game)
	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_game() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/main.tscn")
	if error != OK:
		push_error("Failed to load the stopwatch arena: %s" % error)


func _quit_game() -> void:
	get_tree().quit()
