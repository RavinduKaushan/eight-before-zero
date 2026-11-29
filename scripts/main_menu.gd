extends Control


const BestTime := preload("res://scripts/best_time.gd")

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
@onready var best_time_label: Label = $BestTime
@onready var settings_button: TextureButton = $MenuButtons/SettingsButton
@onready var quit_button: TextureButton = $MenuButtons/QuitButton
@onready var settings_panel: SettingsPanel = $SettingsPanel
@onready var quit_dialog: ConfirmationOverlay = $QuitDialog
@onready var menu_music: AudioStreamPlayer = $MenuMusic


func _ready() -> void:
	menu_music.finished.connect(_restart_menu_music)
	menu_music.play()
	$MenuButtons/PlayButton.pressed.connect(_choose_mode)
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(_open_quit_dialog)
	settings_panel.closed.connect(_on_settings_closed)
	quit_dialog.stay_pressed.connect(_on_quit_dialog_closed)
	quit_dialog.confirm_pressed.connect(_quit_game)
	_show_splash_taunt()
	var best := BestTime.load_time()
	best_time_label.text = "Best time · %s" % (BestTime.format_time(best) if best > 0 else "—")
	$MenuButtons/PlayButton.grab_focus()
	var fade := create_tween()
	fade.tween_property($TransitionFade, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _restart_menu_music() -> void:
	menu_music.play()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return

	if quit_dialog.visible:
		quit_dialog.hide()
		quit_button.grab_focus()
	elif settings_panel.visible:
		settings_panel.hide()
		settings_button.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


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
	LoadingScreen.change_scene_to("res://scenes/mode_select.tscn")


func _open_settings() -> void:
	settings_panel.open_panel()


func _on_settings_closed() -> void:
	settings_button.grab_focus()


func _open_quit_dialog() -> void:
	quit_dialog.open_dialog()


func _on_quit_dialog_closed() -> void:
	quit_button.grab_focus()


func _quit_game() -> void:
	get_tree().quit()
