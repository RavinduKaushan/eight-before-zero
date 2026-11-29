extends Control

const NORMAL_SCENE := "res://scenes/main.tscn"
const RUSH_SCENE := "res://scenes/rush_arena.tscn"
const HARD_SCENE := "res://scenes/hard_arena.tscn"
const NIGHTMARE_SCENE := "res://scenes/nightmare_arena.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"

@onready var menu_music: AudioStreamPlayer = $MenuMusic


func _ready() -> void:
	menu_music.finished.connect(_restart_menu_music)
	menu_music.play()
	$ModeButtons/NormalButton.pressed.connect(_open_scene.bind(NORMAL_SCENE))
	$ModeButtons/RushButton.pressed.connect(_open_scene.bind(RUSH_SCENE))
	$ModeButtons/HardButton.pressed.connect(_open_scene.bind(HARD_SCENE))
	$ModeButtons/NightmareButton.pressed.connect(_open_scene.bind(NIGHTMARE_SCENE))
	$ModeButtons/BackButton.pressed.connect(_open_scene.bind(MAIN_MENU))

	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _restart_menu_music() -> void:
	menu_music.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_open_scene(MAIN_MENU)


func _open_scene(path: String) -> void:
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Failed to open %s: %s" % [path, error])
