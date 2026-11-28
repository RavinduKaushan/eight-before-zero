extends Control
class_name SettingsPanel

signal closed

@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_value: Label = %SfxValue
@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var back_button: TextureButton = %BackButton
@onready var tab_buttons: Array[TextureButton] = [
	%SoundTabButton,
	%DisplayTabButton,
	%ControlsTabButton,
]
@onready var sound_page: Control = %SoundPage
@onready var display_page: Control = %DisplayPage
@onready var controls_page: Control = %ControlsPage

var tab_normal_texture: Texture2D
var tab_hover_texture: Texture2D
var tab_selected_texture: Texture2D


func _ready() -> void:
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	fullscreen_check.toggled.connect(GameSettings.set_fullscreen)
	back_button.pressed.connect(_close)
	tab_normal_texture = tab_buttons[0].texture_normal
	tab_hover_texture = tab_buttons[0].texture_hover
	tab_selected_texture = tab_buttons[0].texture_pressed
	for index in range(tab_buttons.size()):
		tab_buttons[index].pressed.connect(_select_tab.bind(index))
	_select_tab(0)


func open_panel() -> void:
	music_slider.set_value_no_signal(GameSettings.music_volume)
	sfx_slider.set_value_no_signal(GameSettings.sfx_volume)
	fullscreen_check.set_pressed_no_signal(GameSettings.fullscreen)
	_update_volume_label(music_value, GameSettings.music_volume)
	_update_volume_label(sfx_value, GameSettings.sfx_volume)
	_select_tab(0)
	show()
	music_slider.grab_focus()


func _on_music_volume_changed(value: float) -> void:
	GameSettings.set_music_volume(value)
	_update_volume_label(music_value, value)


func _on_sfx_volume_changed(value: float) -> void:
	GameSettings.set_sfx_volume(value)
	_update_volume_label(sfx_value, value)


func _update_volume_label(label: Label, value: float) -> void:
	label.text = "%d%%" % roundi(value)


func _select_tab(index: int) -> void:
	sound_page.visible = index == 0
	display_page.visible = index == 1
	controls_page.visible = index == 2
	for tab_index in range(tab_buttons.size()):
		var is_selected := tab_index == index
		tab_buttons[tab_index].texture_normal = tab_selected_texture if is_selected else tab_normal_texture
		tab_buttons[tab_index].texture_hover = tab_selected_texture if is_selected else tab_hover_texture
		tab_buttons[tab_index].texture_pressed = tab_selected_texture


func _close() -> void:
	hide()
	closed.emit()
