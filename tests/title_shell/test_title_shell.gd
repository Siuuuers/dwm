extends SceneTree

const SETTINGS_FIXTURES := preload("res://tests/desktop_shell/test_settings_host.gd")
const SAFE_MENU := preload("res://tests/title_shell/SafeMenu.gd")

class FakeLocale extends Node:
	signal locale_changed(locale: String)
	var locale := "en"
	const TEXT := {
		"en": {"menu.new_account": "New Acc", "menu.login": "Log in", "menu.gallery": "Gallery", "menu.setting": "Setting", "menu.shutdown": "Shut down"},
		"zh-CN": {"menu.new_account": "新建账号", "menu.login": "登录", "menu.gallery": "画廊", "menu.setting": "设置", "menu.shutdown": "关闭游戏"},
		"zh-HK": {"menu.new_account": "建立帳號", "menu.login": "登入", "menu.gallery": "畫廊", "menu.setting": "設定", "menu.shutdown": "關閉遊戲"}}
	func get_locale() -> String:
		return locale
	func has_key(key: String) -> bool:
		return TEXT[locale].has(key)
	func t(key: String, _parameters: Dictionary = {}) -> String:
		return TEXT[locale].get(key, key)
	func change(value: String) -> void:
		locale = value
		locale_changed.emit(value)

class FakeProfile extends Node:
	signal preference_changed(path: StringName, value: Variant)
	var completed := false
	func has_completed_ending() -> bool: return completed
	var scale := 1.0
	var font_style := "pixel"
	func get_preference(path: StringName, default: Variant = null) -> Variant:
		if path == &"preferences.accessibility.font_style": return font_style
		return roundi(scale*100.0) if path == &"preferences.accessibility.text_size" else default
	func change(value: float) -> void:
		scale = value
		preference_changed.emit(&"preferences.accessibility.text_size", roundi(value*100.0))
	func change_style(value: String) -> void:
		font_style = value
		preference_changed.emit(&"preferences.accessibility.font_style", value)

class ResourceOwner extends Node:
	var resources := {}
	var runtime_requests := 0
	func prioritize_runtime() -> void:
		runtime_requests += 1
		get_node("/root/ApplicationBootstrap").runtime_ready = true
	func queue_resources(paths: Array, _priority: bool = false) -> void:
		for path: String in paths:
			resources[path] = load(path)
	func resources_ready(paths: Array) -> bool:
		return paths.all(func(path: String): return resources.has(path))
	func loaded_resource(path: String) -> Resource:
		return resources[path]

class StartupOwner extends Node:
	signal startup_failed()
	signal application_ready()
	var title_ready := true
	var runtime_ready := false
	var startup_has_failed := false

class SaveCounter extends Node:
	var calls := 0
	func start_new_run(_context: Dictionary) -> Dictionary:
		calls += 1
		return {"ok": false, "code": &"fixture_unavailable"}

var failures: Array[String] = []
var checks := 0
var clock_reads := 0
var clock_value: Dictionary = {"hour": 9, "minute": 7, "second": 13}

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)

func settle() -> void:
	for frame in 5:
		await process_frame

func key(code: Key, shifted: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shifted
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shifted
	Input.parse_input_event(event)
	await settle()

func read_clock() -> Dictionary:
	clock_reads += 1
	return clock_value.duplicate(true)

func check_caption(button: Button) -> void:
	var caption: Label = button.get_node("Caption")
	check(not caption.text.is_empty() and caption.text == button.accessibility_name, "Confirmation exposes complete visible and accessible action copy")
	check(button.get_global_rect().encloses(caption.get_global_rect()), "Confirmation action text fits its fixed target")
	check(caption.max_lines_visible == -1, "Confirmation copy has no line truncation")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var locale := FakeLocale.new()
	locale.name = "LocalizationManager"
	root.add_child(locale)
	var profile := FakeProfile.new()
	profile.name = "ProfileManager"
	root.add_child(profile)
	var saves := SaveCounter.new()
	saves.name = "SaveManager"
	root.add_child(saves)
	var loader := ResourceOwner.new()
	loader.name = "StartupLoader"
	root.add_child(loader)
	var startup := StartupOwner.new()
	startup.name = "ApplicationBootstrap"
	root.add_child(startup)
	var menu: Control = load("res://scenes/menu/MenuScene.tscn").instantiate()
	menu.set_script(SAFE_MENU)
	root.add_child(menu)
	await settle()
	var gallery_path: String = menu.TITLE_DESTINATIONS.gallery[0]
	loader.resources.erase(gallery_path)
	check(await menu._prepare_title_destination("gallery"), "Fresh Gallery opens before runtime readiness")
	check(loader.runtime_requests == 0 and not startup.runtime_ready, "Fresh Gallery leaves Settings ahead of runtime")
	profile.completed = true
	check(await menu._prepare_title_destination("gallery"), "Replay Gallery waits for runtime services")
	check(loader.runtime_requests == 1 and startup.runtime_ready, "Replay Gallery prioritizes runtime once")
	profile.completed = false
	startup.runtime_ready = false
	var initial_theme: Theme = menu.theme
	var initial_focus := root.gui_get_focus_owner()
	startup.application_ready.emit()
	check(menu.theme == initial_theme, "Runtime readiness retains the initialized title theme")
	check(root.gui_get_focus_owner() == initial_focus, "Runtime readiness preserves title focus")
	var ledger: Array[Button] = []
	for name in ["NewAccButton", "LogInButton", "GalleryButton", "SettingButton", "ShutDownButton"]:
		ledger.append(menu.get_node("%" + name))
	var clock: Label = menu._clock_label
	clock.configure_clock(read_clock)
	clock.set_foreground_eligible(true)
	clock.refresh_clock()
	await settle()
	check(clock.text == "09:07" and clock.focus_mode == Control.FOCUS_NONE, "Title clock is a nonfocusable HH:MM readout")
	check(is_equal_approx(clock._timer.wait_time, 47.0), "Clock schedules the next minute boundary from injected seconds")
	var reads_before := clock_reads
	clock_value = {"hour": 9, "minute": 8, "second": 0}
	clock._timer.timeout.emit()
	check(clock.text == "09:08" and clock_reads == reads_before + 1, "Minute timer refreshes only the routine time projection")
	clock._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	reads_before = clock_reads
	clock.refresh_clock()
	check(clock_reads == reads_before and clock._timer.is_stopped(), "Background title stops clock polling and its timer")
	clock._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(clock_reads == reads_before + 1 and clock.text == "09:08", "Foreground return refreshes the routine clock immediately")
	for invalid in [{}, {"hour": 24, "minute": 1, "second": 0}, {"hour": 9, "minute": 60, "second": 0}, {"hour": 9, "minute": 7, "second": {}}, {"hour": 9, "minute": 7, "second": 60}]:
		clock_value = invalid
		clock.refresh_clock()
		check(clock.text == "--:--", "Invalid clock data yields factual unavailability")
	clock_value = {"hour": 9, "minute": 7, "second": 13}
	clock.refresh_clock()
	var clock_rect: Rect2 = clock.get_global_rect()
	check(clock_rect == Rect2(1128, 656, 152, 64), "Clock occupies the far-right bottom footer")
	ledger[0].grab_focus()
	await key(KEY_UP)
	check(ledger[0].has_focus(), "Up at the first ledger row does not wrap")
	for index in range(1, ledger.size()):
		await key(KEY_DOWN)
		check(ledger[index].has_focus(), "Down moves to the next ledger row")
	await key(KEY_DOWN)
	check(ledger[-1].has_focus(), "Down at Shut down does not wrap")
	await key(KEY_RIGHT)
	check(ledger[-1].has_focus(), "Right cannot enter a hidden title host")
	await key(KEY_TAB)
	check(ledger[0].has_focus(), "Unhosted ledger Tab follows its declared cycle")
	check(saves.calls == 0 and menu.is_inside_tree() and menu._backup_app_instance == null and menu._setting_instance == null, "Focus navigation keeps the title open without opening an app or saving")
	var welcome: Control = menu._title_welcome
	welcome.set_busy("preparing")
	var busy_started: int = welcome._dot_started_us
	var focused: Control = root.gui_get_focus_owner()
	for style: String in ["readable", "pixel"]:
		profile.change_style(style)
		await settle()
		var expected: Font = preload("res://scripts/ui/UiTypography.gd").font("en", 100, style)
		check(menu.theme.default_font == expected and welcome.welcome.get_theme_font("font") == expected, "title consumes the explicit profile font style")
		check(menu._title_welcome == welcome and welcome._dot_started_us == busy_started, "font switching retains the welcome and startup feedback cadence")
		check(root.gui_get_focus_owner() == focused, "font switching keeps the selected title control")
		check(saves.calls == 0 and menu.is_inside_tree(), "font switching keeps the title open without creating an account")
	welcome.set_busy("")
	for language in ["en", "zh-CN", "zh-HK"]:
		locale.change(language)
		for index in range(3):
			profile.change([1.0, 1.25, 1.5][index])
			await settle()
			check(clock.is_visible_in_tree() and clock.get_global_rect() == clock_rect, "Routine clock geometry remains fixed across locale and scale")
			check(menu.get_global_rect().encloses(clock.get_global_rect()), "Routine clock remains inside the title canvas")
			check(clock.get_theme_font_size("font_size") == [24, 30, 36][index], "Clock follows the font preset")
			var font: Font = clock.get_theme_font("font")
			var advance: float = font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, [24, 30, 36][index]).x
			for digit in "123456789":
				check(is_equal_approx(font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, [24, 30, 36][index]).x, advance), "Routine clock uses tabular digit advances")
			for button in ledger:
				check(button.size.y >= 64 and not button.text.is_empty(), "Ledger targets retain full localized copy and accessible height")
				check(button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x <= button.size.x, "Ledger copy fits its target without truncation")
			ledger[-1].grab_focus()
			ledger[-1].pressed.emit()
			await settle()
			var sheet: Control = menu._confirmation
			check(is_instance_valid(sheet), "Shut down opens the shared confirmation sheet")
			if not is_instance_valid(sheet):
				continue
			check(sheet.cancel_button.has_focus(), "Shutdown confirmation begins on Cancel")
			check(not sheet.request.get("warning", true), "Trusted routine shutdown requests neutral presentation")
			var warning: Control = sheet.find_child("WarningGlyph", true, false)
			check(warning == null or not warning.visible, "Neutral shutdown reserves no visible Warning glyph")
			check_caption(sheet.cancel_button)
			check_caption(sheet.confirm_button)
			await key(KEY_ESCAPE)
			check(not is_instance_valid(menu._confirmation) and ledger[-1].has_focus(), "Escape closes only shutdown confirmation and restores Shut down focus")
			check(menu.quit_requests == 0 and saves.calls == 0 and menu.is_inside_tree(), "Cancelling shutdown keeps the title open without quitting or saving")
	ledger[-1].pressed.emit()
	await settle()
	menu._confirmation.confirm_button.pressed.emit()
	await settle()
	check(menu.quit_requests == 1, "Explicit shutdown confirmation reaches the intercepted production quit seam once")
	var settings_gate := SETTINGS_FIXTURES.GATE.new()
	var settings_profile: Node = SETTINGS_FIXTURES.PROFILE.new()
	root.add_child(settings_profile)
	check(settings_profile.configure_mutation_gate(settings_gate).get("ok",false), "title Settings profile gate")
	check(settings_profile.initialize(SETTINGS_FIXTURES.STORAGE.new("title-settings.memory",SETTINGS_FIXTURES.FILES.new())).get("ok",false), "title Settings uses real profile")
	var settings_locale: Node = SETTINGS_FIXTURES.LOCALIZATION.new()
	root.add_child(settings_locale)
	check(settings_locale.configure_mutation_gate(settings_gate).get("ok",false), "title Settings locale gate")
	check(settings_locale.initialize(settings_profile).get("ok",false), "title Settings uses real catalogs")
	preload("res://tests/support/TitleSettingsServices.gd").configure(menu, {"profile":settings_profile,"localization":settings_locale,"audio":null,"volume":null,"tts":null,"input":null})
	ledger[3].pressed.emit()
	await settle()
	var settings: Control = menu._setting_instance
	check(is_instance_valid(settings) and settings.is_visible_in_tree(), "title opens the shared canonical Settings host")
	if is_instance_valid(settings):
		var content: Control = settings.settings_content
		check(content.find_child("LanguageCategory",true,false).has_focus(), "title Settings starts on the category rail")
		check(content.host_context == "title", "shared content retains actual title custody")
		check(content.confirmations.has("entire_profile"), "title-only reset remains available for owner admission")
		check(not content.control_for(&"preferences.audio.music_volume").editable, "title Settings does not claim missing audio preview")
		menu._title_home.pressed.emit()
		await settle()
		check(not settings.is_visible_in_tree() and ledger[3].has_focus(), "title Return closes Settings and restores its ledger source")
		check(saves.calls == 0 and menu.is_inside_tree(), "Settings visit keeps the title open without saving")
	menu.queue_free()
	await settle()
	startup.title_ready = false
	locale.locale = "en"
	profile.scale = 1.0
	profile.font_style = "pixel"
	menu = load("res://scenes/menu/MenuScene.tscn").instantiate()
	menu.set_script(SAFE_MENU)
	root.add_child(menu)
	await settle()
	initial_theme = menu.theme
	locale.locale = "zh-HK"
	profile.scale = 1.5
	profile.font_style = "readable"
	startup.application_ready.emit()
	check(menu.theme != initial_theme, "Recovery readiness refreshes the initially unavailable presentation")
	check(menu._locale == "zh-HK" and menu._percent == 150 and menu._font_style == "readable", "Recovery adopts saved locale, size and font without preference signals")
	check(menu._clock_label.get_theme_font_size("font_size") == 36, "Recovery applies saved typography to the clock")
	menu.queue_free()
	startup.queue_free()
	loader.queue_free()
	await settle()
	settings_locale.queue_free()
	settings_profile.queue_free()
	locale.queue_free()
	profile.queue_free()
	saves.queue_free()
	await settle()
	if failures.is_empty():
		print(JSON.stringify({"checks": checks, "suite": "TitleShell"}))
		print("TITLE_SHELL_PASS")
	quit(0 if failures.is_empty() else 1)
