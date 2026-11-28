extends Control

@onready var credit: Label = $Center/Credit
@onready var accent: ColorRect = $Center/Accent
@onready var logo_frame: Control = $Center/LogoFrame
@onready var logo: TextureRect = $Center/LogoFrame/Logo
@onready var transition_fade: ColorRect = $TransitionFade


func _ready() -> void:
	credit.visible_characters = 0
	accent.scale = Vector2(0.0, 1.0)
	logo_frame.modulate = Color(1.0, 1.0, 1.0, 0.0)
	logo.scale = Vector2(0.92, 0.92)

	var intro := create_tween()
	intro.tween_property(credit, "visible_characters", credit.get_total_character_count(), 1.25)
	intro.parallel().tween_property(accent, "scale:x", 1.0, 0.55).set_delay(0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_interval(0.28)
	intro.set_parallel(true)
	intro.tween_property(logo_frame, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(logo, "scale", Vector2.ONE, 0.8).from(Vector2(0.92, 0.92)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await intro.finished
	await get_tree().create_timer(1.5).timeout
	var fade := create_tween()
	fade.tween_property(transition_fade, "color:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade.finished

	var error := get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if error != OK:
		push_error("Failed to load the main menu scene: %s" % error)
