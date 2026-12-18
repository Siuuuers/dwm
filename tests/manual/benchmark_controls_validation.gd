extends SceneTree

const RULES := preload("res://scripts/settings/ControlsBindingRules.gd")
const SCHEMA := preload("res://scripts/profile/ProfileSchema.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("StartupLoader").set_process(false)
	if OS.get_cmdline_user_args().has("--profile"):
		if not _measure_profile():
			push_error("Profile validation failed")
			quit(1)
			return
		await root.get_node("ApplicationBootstrap").request_quit()
		return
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


func _measure_profile() -> bool:
	var profile := SCHEMA.make_defaults()
	var edited := profile.duplicate(true)
	edited.preferences.audio.music_volume = 0.5
	edited.preferences.reading.skip_mode = "all_text"
	edited.preferences.language.primary_locale_id = "ja"
	var mappings := SCHEMA._default_input_mappings()
	for action: String in mappings:
		mappings[action].append({"kind": "joypad_button", "button_index": 0, "device": -1})
	for sample in 19:
		var start := Time.get_ticks_usec()
		for i in 200:
			if not SCHEMA.check(profile).ok: return false
		var middle := Time.get_ticks_usec()
		for i in 200:
			if not SCHEMA.check(edited).ok: return false
		var end := Time.get_ticks_usec()
		for i in 500:
			if not SCHEMA.validate_input_mappings(mappings).ok: return false
		print("sample=", sample, " default_us=", middle - start, " edited_us=", end - middle,
			" mappings_us=", Time.get_ticks_usec() - end)
	return true
