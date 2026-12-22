extends Node2D

enum Outcome { WON, FAILED, TIME_EXPIRED }
enum Phase { INTRO, ACTIVE, FINISHED, UPGRADE }

const Roster := preload("res://scripts/roguelite_roster.gd")
const RogueliteRun := preload("res://scripts/roguelite_run.gd")
const PROTOTYPE_PANEL := preload("res://assets/sprites/ui/prototype_panel.png")

const BestTime := preload("res://scripts/best_time.gd")
const ArenaPause := preload("res://scripts/arena_pause.gd")
const LossTaunts := preload("res://scripts/loss_taunts.gd")
const ArenaTarget := preload("res://scripts/arena_target.gd")
const PlayerTank := preload("res://scripts/player_tank.gd")
const TankScene := preload("res://scenes/tank.tscn")
const TankShot := preload("res://scripts/tank_shot.gd")
const TreadMarks := preload("res://scripts/tread_marks.gd")
const COUNTDOWN_SECONDS := 3
const PROMPT_SECONDS := 1.15
const GEAR_TOOTH_ANGLE := TAU / 13.0
const GEAR_ANGULAR_SPEED := TAU / 13.0

const SPAWN_POINTS: Array[Vector2] = [
	Vector2(740, 728),
	Vector2(682, 579),
	Vector2(850, 555),
	Vector2(745, 502),
	Vector2(1062, 465),
	Vector2(680, 366),
	Vector2(1045, 402),
	Vector2(1035, 350),
]

const TARGET_POSITIONS: Array[Vector2] = [
	Vector2(919, 107),
	Vector2(909, 119),
	Vector2(935, 119),
	Vector2(919, 131),
	Vector2(935, 143),
]

static var last_target_slot := -1


class RoundRecording:
	var start_pose: PlayerTank.ReplayFrame
	var frames: Array[PlayerTank.ReplayFrame] = []


@export var time_limit_seconds := 60
@export var roguelite := false

@onready var hand: Node2D = $ClockHand
@onready var left_drive: Sprite2D = $Gears/LeftDrive
@onready var left_follower: Sprite2D = $Gears/LeftFollower
@onready var right_gear: Sprite2D = $Gears/Right
@onready var tank: PlayerTank = $Tank
@onready var shots: Node2D = $Shots
@onready var clone_tanks: Node2D = $Clones
@onready var target: ArenaTarget = $Target
@onready var tread_marks: TreadMarks = $TreadMarks
@onready var intro_message: Label = %IntroMessage
@onready var completed_label: Label = %CompletedTargets
@onready var remaining_label: Label = %RemainingTargets
@onready var pause_screen: ArenaPause = $ResultLayer/Pause
@onready var result: CenterContainer = $ResultLayer/Result
@onready var result_title: Label = %ResultTitle
@onready var result_detail: Label = %ResultDetail
@onready var loss_taunt: Label = %LossTaunt
@onready var retry_button: TextureButton = %RetryButton
@onready var retry_caption: Label = $ResultLayer/Result/Panel/Contents/RetryButton/Label
@onready var quit_to_menu: TextureButton = %QuitToMenu
@onready var loss_sound: AudioStreamPlayer = $LossSound
@onready var win_sound: AudioStreamPlayer = $WinSound
@onready var gameplay_sound: AudioStreamPlayer = $GameplaySound

var phase := Phase.INTRO
var completed_targets := 0
var seconds_remaining: int
var played_msec := 0
var active_since_msec := 0
var intro_elapsed := 0.0
var intro_step := -1
var recordings: Array[RoundRecording] = []
var current_recording: RoundRecording
var pending_shots: Array[TankShot.AimPlan] = []
var round_tick := 0
var run: RogueliteRun


func _ready() -> void:
	seconds_remaining = time_limit_seconds
	gameplay_sound.play()
	tank.shot_fired.connect(_queue_player_shot)
	tank.hit_by_clone.connect(_on_player_hit)
	target.destroyed.connect(_on_target_destroyed)
	retry_button.pressed.connect(_retry_run)
	quit_to_menu.pressed.connect(_return_to_main_menu)
	pause_screen.quit_to_menu_confirmed.connect(_return_to_main_menu)
	pause_screen.resumed.connect(_exclude_paused_time)
	if roguelite:
		run = RogueliteRun.new()
		add_child(run)
		run.setup(self, tank, $ResultLayer/Progress/Lines)
	_place_target_for_run()
	_update_progress()
	_begin_round()


func _place_target_for_run() -> void:
	var count := TARGET_POSITIONS.size()
	if last_target_slot < 0:
		last_target_slot = randi_range(0, count - 1)
	else:
		last_target_slot = (last_target_slot + randi_range(1, count - 1)) % count
	target.position = TARGET_POSITIONS[last_target_slot]


func _process(delta: float) -> void:
	match phase:
		Phase.INTRO:
			_update_intro(delta)
		Phase.ACTIVE:
			_update_clock(_played_msec())


func _physics_process(delta: float) -> void:
	if phase != Phase.ACTIVE:
		return

	if roguelite:
		var queued := pending_shots
		pending_shots = []
		for plan in queued:
			_spawn_shot(plan)
		run.tick(delta)
		return

	# Store the pose after the player controller updates, before projectiles move.
	var frame := tank.capture_replay_frame()
	frame.shots = pending_shots
	pending_shots = []
	current_recording.frames.append(frame)

	for index in recordings.size():
		var recording := recordings[index]
		if round_tick >= recording.frames.size():
			continue
		var clone := clone_tanks.get_child(index) as PlayerTank
		var replay_frame := recording.frames[round_tick]
		clone.apply_replay_frame(replay_frame)
		for plan in replay_frame.shots:
			_spawn_shot(plan, index + 1)

	for plan in frame.shots:
		_spawn_shot(plan)
	round_tick += 1


func _queue_player_shot(plan: TankShot.AimPlan) -> void:
	if phase == Phase.ACTIVE:
		pending_shots.append(plan)


func _reset_clones() -> void:
	while clone_tanks.get_child_count() < recordings.size():
		var clone := TankScene.instantiate() as PlayerTank
		clone.is_clone = true
		clone.name = "Clone%d" % (clone_tanks.get_child_count() + 1)
		clone_tanks.add_child(clone)

	for index in recordings.size():
		var clone := clone_tanks.get_child(index) as PlayerTank
		clone.apply_replay_frame(recordings[index].start_pose)


func _begin_round() -> void:
	phase = Phase.INTRO
	intro_elapsed = 0.0
	intro_step = -1
	target.armed = false
	_clear_shots()
	tank.reset_for_round(SPAWN_POINTS[completed_targets])
	tread_marks.reset_trail()
	pending_shots = []
	round_tick = 0
	current_recording = RoundRecording.new()
	current_recording.start_pose = tank.capture_replay_frame()
	if roguelite:
		run.reset_enemies(SPAWN_POINTS, completed_targets)
	else:
		_reset_clones()
	intro_message.show()
	_update_intro(0.0)


func _update_intro(delta: float) -> void:
	intro_elapsed += delta
	if intro_elapsed >= COUNTDOWN_SECONDS + PROMPT_SECONDS:
		intro_message.hide()
		active_since_msec = Time.get_ticks_msec()
		phase = Phase.ACTIVE
		target.armed = true
		tank.start_controls()
		return

	var step := mini(int(intro_elapsed), COUNTDOWN_SECONDS)
	if step == intro_step:
		return

	intro_step = step
	if step < COUNTDOWN_SECONDS:
		intro_message.add_theme_font_size_override("font_size", 136)
		intro_message.text = str(COUNTDOWN_SECONDS - step)
	else:
		intro_message.add_theme_font_size_override("font_size", 46)
		if roguelite:
			intro_message.text = "Shoot the red target. Watch for hostile clones."
		elif completed_targets == 0:
			intro_message.text = "Shoot the Big red target"
		elif completed_targets == 1:
			intro_message.text = "shoot the big red target before the clone"
		else:
			intro_message.text = "shoot the big red target before all the clones"


func _on_target_destroyed(clone_number: int) -> void:
	if phase != Phase.ACTIVE:
		return

	played_msec = _played_msec()
	_update_clock(played_msec)
	if phase == Phase.FINISHED:
		return

	if clone_number > 0:
		target.hide()
		finish_run(Outcome.FAILED, "Elimination stolen by Clone #%d" % clone_number)
		return

	completed_targets += 1
	_update_progress()
	var unlocked := Roster.register_target()
	if not unlocked.is_empty():
		_show_unlock.call_deferred(unlocked)
	if completed_targets == SPAWN_POINTS.size():
		target.hide()
		finish_run(Outcome.WON)
	elif roguelite:
		phase = Phase.UPGRADE
		tank.stop_controls()
		_clear_shots()
		pause_screen.set_process_input(false)
		run.show_round_offer.call_deferred(completed_targets)
	else:
		recordings.append(current_recording)
		_begin_round()


func resume_after_upgrade() -> void:
	if phase != Phase.UPGRADE:
		return
	_begin_round()
	pause_screen.set_process_input(true)


func _on_player_hit(clone_number: int) -> void:
	if phase != Phase.ACTIVE or clone_number <= 0:
		return

	played_msec = _played_msec()
	_update_clock(played_msec)
	finish_run(Outcome.FAILED, "Hit by Clone #%d" % clone_number)


func _update_progress() -> void:
	completed_label.text = "%d / %d" % [completed_targets, SPAWN_POINTS.size()]
	remaining_label.text = "%d LEFT" % (SPAWN_POINTS.size() - completed_targets)


func _played_msec() -> int:
	return mini(played_msec + Time.get_ticks_msec() - active_since_msec, time_limit_seconds * 1000)


func _exclude_paused_time(duration_msec: int) -> void:
	if phase == Phase.ACTIVE:
		active_since_msec += duration_msec


func _update_clock(elapsed_msec: int) -> void:
	var elapsed := elapsed_msec / 1000.0
	var gear_angle := elapsed * GEAR_ANGULAR_SPEED
	left_drive.rotation = gear_angle
	left_follower.rotation = GEAR_TOOTH_ANGLE * 0.5 - gear_angle
	right_gear.rotation = -gear_angle

	var ticks := int(elapsed)
	var remaining := time_limit_seconds - ticks
	if remaining == seconds_remaining:
		return

	seconds_remaining = remaining
	if roguelite and run != null:
		run.show_time(seconds_remaining)
	hand.rotation = ticks * TAU / time_limit_seconds
	if seconds_remaining == 0:
		finish_run(Outcome.TIME_EXPIRED)


func finish_run(outcome: Outcome, detail := "") -> void:
	if phase == Phase.FINISHED:
		return

	phase = Phase.FINISHED
	pause_screen.disable()
	set_process(false)
	set_physics_process(false)
	tank.stop_controls()
	tank.fire_sound.stop()
	gameplay_sound.stop()
	target.armed = false
	_clear_shots()
	intro_message.hide()

	match outcome:
		Outcome.WON:
			result_title.text = "YOU BEAT YOURSELF!"
			detail = "Time ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· %s" % BestTime.format_time(played_msec)
			if not roguelite and BestTime.record_win(played_msec):
				detail += " ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· New best!"
		Outcome.FAILED:
			result_title.text = "YOUR PAST WON."
		Outcome.TIME_EXPIRED:
			result_title.text = "TIME EXPIRED"

	result_detail.text = detail
	result_detail.visible = not detail.is_empty()
	var won := outcome == Outcome.WON
	loss_taunt.visible = not won
	if won:
		win_sound.play()
	else:
		loss_taunt.text = LossTaunts.next_line()
		loss_sound.play()
	retry_caption.text = "Play Again" if won else "Try Again"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	result.show()
	retry_button.grab_focus()


func _show_unlock(tank_name: String) -> void:
	var popup := TextureRect.new()
	popup.texture = PROTOTYPE_PANEL
	popup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.z_index = 30
	var layer := $ResultLayer
	layer.add_child(popup)
	popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	popup.offset_left = -220
	popup.offset_right = 220
	popup.offset_top = 24
	popup.offset_bottom = 114
	var title := Label.new()
	title.text = "%s unlocked" % tank_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#fff5e4"))
	title.add_theme_font_size_override("font_size", 33)
	popup.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := popup.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_interval(3.0)
	fade.tween_property(popup, "modulate:a", 0.0, 0.35)
	fade.tween_callback(popup.queue_free)


func _clear_shots() -> void:
	for shot in shots.get_children():
		shot.set_physics_process(false)
		shot.queue_free()


func _retry_run() -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null or current_scene.scene_file_path.is_empty():
		push_error("Failed to restart the current mode: current scene has no source path")
		return
	LoadingScreen.change_scene_to(current_scene.scene_file_path)


func _return_to_main_menu() -> void:
	LoadingScreen.change_scene_to("res://scenes/main_menu.tscn")


func _spawn_shot(plan: TankShot.AimPlan, clone_number := 0) -> void:
	if phase != Phase.ACTIVE:
		return
	var shot := TankShot.new()
	shot.plan = plan
	shot.clone_number = clone_number
	shot.hostile = roguelite and clone_number > 0
	shot.hit_hostiles = roguelite and clone_number == 0
	# A player must beat the clone, so clone impacts resolve first on a tied tick.
	shot.process_physics_priority = 3 if clone_number > 0 else 4
	shots.add_child(shot)
