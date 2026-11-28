extends Node

const CONFIG_PATH := "user://settings.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

var music_volume := 100.0
var sfx_volume := 100.0
var fullscreen := false
var windowed_size := Vector2i.ZERO
var windowed_position := Vector2i.ZERO
var previous_window_mode := DisplayServer.WINDOW_MODE_WINDOWED
var has_windowed_bounds := false


func _ready() -> void:
	windowed_size = _default_windowed_size()
	fullscreen = _is_fullscreen_mode(DisplayServer.window_get_mode())
	var config := ConfigFile.new()
	var error := config.load(CONFIG_PATH)
	if error == OK:
		music_volume = _read_volume(config, "music_volume", music_volume)
		sfx_volume = _read_volume(config, "sfx_volume", sfx_volume)
		fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
	elif error != ERR_FILE_NOT_FOUND:
		push_error("Failed to load settings from %s: %s" % [CONFIG_PATH, error_string(error)])

	_apply_bus_volume(MUSIC_BUS, music_volume)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	_apply_fullscreen()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 100.0)
	_apply_bus_volume(MUSIC_BUS, music_volume)
	_save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 100.0)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	_save()


func set_fullscreen(value: bool) -> void:
	if fullscreen == value:
		return

	fullscreen = value
	_apply_fullscreen()
	_save()


func _read_volume(config: ConfigFile, key: String, fallback: float) -> float:
	var value: Variant = config.get_value("audio", key, fallback)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		push_warning("Ignoring invalid %s setting in %s" % [key, CONFIG_PATH])
		return fallback
	return clampf(float(value), 0.0, 100.0)


func _apply_bus_volume(bus_name: String, value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("Audio bus '%s' was not found" % bus_name)
		return

	var normalized := value / 100.0
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(normalized, 0.0001)))
	AudioServer.set_bus_mute(bus_index, is_zero_approx(value))


func _apply_fullscreen() -> void:
	var current_mode := DisplayServer.window_get_mode()
	if fullscreen:
		if _is_fullscreen_mode(current_mode):
			return
		_remember_windowed_bounds(current_mode)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif _is_fullscreen_mode(current_mode):
		var mode := previous_window_mode
		DisplayServer.window_set_mode(mode)
		_restore_windowed_bounds()


func _remember_windowed_bounds(mode: int) -> void:
	previous_window_mode = mode if mode == DisplayServer.WINDOW_MODE_MAXIMIZED else DisplayServer.WINDOW_MODE_WINDOWED
	windowed_size = DisplayServer.window_get_size()
	windowed_position = DisplayServer.window_get_position()
	has_windowed_bounds = true


func _restore_windowed_bounds() -> void:
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen)
	if screen_size.x <= 0 or screen_size.y <= 0:
		return

	var title_bar_margin := Vector2i(16, 48)
	var max_size := Vector2i(
		maxi(1, screen_size.x - title_bar_margin.x),
		maxi(1, screen_size.y - title_bar_margin.y)
	)
	var size := windowed_size if has_windowed_bounds else _default_windowed_size()
	if size.x <= 0 or size.y <= 0:
		size = _default_windowed_size()
	size.x = mini(size.x, max_size.x)
	size.y = mini(size.y, max_size.y)

	var screen_position := DisplayServer.screen_get_position(screen)
	var position := windowed_position if has_windowed_bounds else screen_position + (screen_size - size) / 2
	position.x = clampi(position.x, screen_position.x, screen_position.x + screen_size.x - size.x)
	position.y = clampi(position.y, screen_position.y, screen_position.y + screen_size.y - size.y)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(position)

	if previous_window_mode == DisplayServer.WINDOW_MODE_MAXIMIZED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


func _default_windowed_size() -> Vector2i:
	var width := int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var height := int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	if width <= 0:
		width = int(ProjectSettings.get_setting("display/window/size/viewport_width", 1600))
	if height <= 0:
		height = int(ProjectSettings.get_setting("display/window/size/viewport_height", 900))
	return Vector2i(width, height)


func _is_fullscreen_mode(mode: int) -> bool:
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("display", "fullscreen", fullscreen)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_error("Failed to save settings to %s: %s" % [CONFIG_PATH, error_string(error)])
