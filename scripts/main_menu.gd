extends Control


func _ready() -> void:
	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
