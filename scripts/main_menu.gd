extends Control


const SPLASH_TAUNTS: Array[String] = [
	"You can't play this. It's too hard.",
	"This is gonna be hard.",
	"You can play something else if this is too hard.",
	"Your past self already has a head start.",
	"Hope you're good under pressure.",
	"Read the clock. It's judging you.",
	"Four modes. The clock bullies everyone.",
	"Normal is a suggestion.",
	"The red dot is rooting against you.",
	"Try a bank shot. The walls dare you.",
	"Your future self is worried.",
	"Eight targets. How's your aim?",
	"Sure, pick Nightmare. What could go wrong?",
	"Your clones will remember that.",
	"Go ahead. Make bad decisions on record.",
	"The tank hopes you have a plan.",
	"Feeling brave? That's how it starts.",
	"Aim first. Panic shortly after.",
	"Taking your time? That's adorable.",
	"Press Play. The stopwatch insists.",
]

static var remaining_splashes: Array[String] = []
static var last_splash := ""

@onready var splash_taunt: Label = $SplashTaunt


func _ready() -> void:
	$MenuButtons/PlayButton.pressed.connect(_choose_mode)
	$MenuButtons/QuitButton.pressed.connect(_quit_game)
	_show_splash_taunt()
	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show_splash_taunt() -> void:
	if remaining_splashes.is_empty():
		remaining_splashes.assign(SPLASH_TAUNTS)
		remaining_splashes.shuffle()
		if remaining_splashes.back() == last_splash:
			remaining_splashes.push_front(remaining_splashes.pop_back())

	last_splash = remaining_splashes.pop_back()
	splash_taunt.text = last_splash
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(splash_taunt, "scale", Vector2(1.055, 1.055), 0.50)
	pulse.tween_property(splash_taunt, "scale", Vector2.ONE, 0.50)


func _choose_mode() -> void:
	var error := get_tree().change_scene_to_file("res://scenes/mode_select.tscn")
	if error != OK:
		push_error("Failed to open mode selection: %s" % error)


func _quit_game() -> void:
	get_tree().quit()
