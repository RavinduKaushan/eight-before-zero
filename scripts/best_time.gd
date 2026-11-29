extends RefCounted

const SAVE_PATH := "user://best_time.cfg"
const SECTION := "records"
const KEY := "fastest_win_msec"


static func load_time() -> int:
	var save := ConfigFile.new()
	var error := save.load(SAVE_PATH)
	if error != OK:
		if error != ERR_FILE_NOT_FOUND:
			push_warning("Could not read best time: %s" % error_string(error))
		return 0

	var time: Variant = save.get_value(SECTION, KEY, 0)
	return time if time is int and time > 0 else 0


static func record_win(elapsed_msec: int) -> bool:
	if elapsed_msec <= 0:
		return false

	var previous := load_time()
	if previous > 0 and elapsed_msec >= previous:
		return false

	var save := ConfigFile.new()
	save.set_value(SECTION, KEY, elapsed_msec)
	var error := save.save(SAVE_PATH)
	if error != OK:
		push_warning("Could not save best time: %s" % error_string(error))
	return error == OK


static func format_time(time_msec: int) -> String:
	return "%.2fs" % (time_msec / 1000.0)
