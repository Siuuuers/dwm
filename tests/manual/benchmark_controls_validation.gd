extends SceneTree

const RULES := preload("res://scripts/settings/ControlsBindingRules.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("StartupLoader").set_process(false)
	var profile := SCHEMA.make_defaults()
	var defaults: Dictionary = profile.controls_bindings
	var custom := defaults.duplicate(true)
	custom.game_quick_save.keyboard.physical_keycode = KEY_U
	custom.game_quick_load.keyboard.physical_keycode = KEY_I
	custom.game_toggle_board_mode.keyboard.physical_keycode = KEY_O
	custom.game_new_board.controller.button_index = JOY_BUTTON_TOUCHPAD
	for sample in 13:
		var result: Dictionary
		var start := Time.get_ticks_usec()
		for i in 1000:
			result = RULES.validate(defaults)
		var default_us := Time.get_ticks_usec() - start
		if not result.ok:
			quit(1)
			return
		start = Time.get_ticks_usec()
		for i in 1000:
			result = RULES.validate(custom)
		var custom_us := Time.get_ticks_usec() - start
		if not result.ok:
			quit(1)
			return
		start = Time.get_ticks_usec()
		for i in 200:
			result = SCHEMA.validate(profile)
		var profile_us := Time.get_ticks_usec() - start
		if not result.ok:
			quit(1)
			return
		print("sample=%d default_1000_us=%d custom_1000_us=%d profile_200_us=%d" % [
			sample, default_us, custom_us, profile_us])
	await root.get_node("ApplicationBootstrap").request_quit()
