extends GutTest

const FIXTURE_CATALOG := preload("res://tests/support/RetainedPlaybackCatalog.gd")
## Installed Dialogic runtime, isolated from the application's original runtime and saves.
## The temporary /root/Dialogic replacement is necessary for built-in DialogText lookups.

const STYLE := "res://dialogic/styles/witnessed_caption_style.tres"
const LAYER := "res://scripts/ui/witnessed/WitnessedCaptionLayer.gd"
const TRANSPORT_RAIL := preload("res://scripts/ui/witnessed/WitnessedTransportRail.gd")
const BRIDGE := preload("res://tests/support/retained/LegacyReadingBridge.gd")
var runtime: DialogicGameHandler
var viewport: SubViewport
var layout: Node
var caption: Node
var _original_runtime: Node
var _original_layout: Node
var _original_layout_parent: Node
var _original_runtime_index := 0
var _original_layout_index := 0
var _settings := {}
var _persistent: Variant
var _had_persistent := false
var _style_directory := {}
var _ended := 0
var _finished := 0
var _emulate_mouse_from_touch := false
var _window_size := Vector2i.ZERO
var _window_content_size := Vector2i.ZERO
var _caption_display_sources: Array[Dictionary] = []

class SpeechProfile extends Node:
	var enabled := true
	func get_preference(path: StringName, fallback: Variant = null) -> Variant:
		if path == &"preferences.reading.read_aloud_enabled": return enabled
		if path == &"preferences.reading.read_aloud_rate": return "normal"
		return fallback

class SpeechRecorder extends Node:
	signal speech_completed(token: int, outcome: StringName)
	var requests: Array[Dictionary] = []
	var active_source := ""
	func request_speech(text: String, locale: String, rate: StringName, source: String) -> Dictionary:
		requests.append({"text": text, "locale": locale, "rate": rate, "source": source})
		active_source = source
		return {"ok": true, "value": {"token": requests.size()}}
	func stop_source(source: String, _reason: StringName) -> Dictionary:
		if source == active_source: active_source = ""
		return {"ok": true}
	func is_speaking(source: String = "") -> bool:
		return not active_source.is_empty() and (source.is_empty() or source == active_source)

func _mount_speech_fixture(suppressed: bool = false) -> Dictionary:
	if not _mount(): return {}
	await _settle()
	assert_true(caption.has_method("configure_speech"), "Mounted captions must bind the Primary speech owner")
	if not caption.has_method("configure_speech"): return {}
	var profile := SpeechProfile.new()
	var speech := SpeechRecorder.new()
	var bridge := BRIDGE.new()
	viewport.add_child(profile)
	viewport.add_child(speech)
	viewport.add_child(bridge)
	bridge.set("_ordinary_playback", {"timeline_id": "hospital.faint", "speech_token": "speech-fixture",
		"content_locale": "en", "suppress_first_speech": suppressed})
	bridge.call("_connect_speech_runtime")
	assert_true(caption.configure_speech(profile, bridge, speech))
	return {"profile": profile, "speech": speech, "bridge": bridge}

func test_speech_starts_with_visible_primary_during_reveal_without_speaker_or_markup() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	runtime.start(_timeline("[b]A first line still revealing.[/b]\nSecond line."))
	await _settle()
	assert_true(caption.caption_text.revealing)
	assert_eq(fixture.speech.requests.size(), 1, str({"admitted": caption.call("_speech_admitted"),
		"candidate": caption.get("_speech_candidate"), "pending": caption.get("_speech_pending"),
		"profile_matches": caption.get("_speech_profile") == fixture.profile,
		"owner_matches": caption.get("_speech_owner") == fixture.speech,
		"enabled": fixture.profile.enabled, "source": caption.get("_speech_source"),
		"captured": fixture.bridge.capture_current_speech_presentation(),
		"native": runtime.current_state_info, "text": caption.caption_text.get_parsed_text()}))
	if fixture.speech.requests.size() != 1: return
	assert_eq(fixture.speech.requests[0].text, "A first line still revealing.")
	assert_eq(fixture.speech.requests[0].locale, "en")
	var expected_frontier: Dictionary = caption.get("_presented_line")
	assert_false(caption.call("_speech_allows_auto", expected_frontier))
	var before := _history()
	fixture.speech.active_source = ""
	assert_true(caption.call("_speech_allows_auto", expected_frontier))
	assert_false(caption.call("_speech_allows_auto", {"different": true}))
	assert_eq(_history(), before, "speech completion cannot create read/history receipts")

func test_accept_or_custody_cancels_current_speech_and_uncover_cannot_replay() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	runtime.start(_timeline("A line held while the player examines the room.\nSecond line."))
	await _settle()
	assert_false(fixture.speech.active_source.is_empty())
	caption.call("_on_normal_accept_requested")
	_advance()
	await _settle()
	assert_true(fixture.speech.active_source.is_empty())
	assert_eq(fixture.speech.requests.size(), 1)
	caption.call("_retire_transport")
	caption.call("_on_text_finished", {})
	await _settle()
	assert_eq(fixture.speech.requests.size(), 1)
	_advance()
	await _settle()
	assert_eq(fixture.speech.requests.size(), 2, "only a newly presented line may speak again")

func test_disabled_or_restored_current_line_never_replays_but_next_line_can_speak() -> void:
	var fixture := await _mount_speech_fixture(true)
	if fixture.is_empty(): return
	runtime.start(_timeline("Restored current line.\nA genuinely new line."))
	await _settle()
	assert_eq(fixture.speech.requests.size(), 0)
	fixture.profile.enabled = true
	caption.call("_on_text_started", {})
	await _settle()
	assert_eq(fixture.speech.requests.size(), 0)
	_advance()
	await _settle()
	_advance()
	await _settle()
	assert_eq(fixture.speech.requests.size(), 1)
	if fixture.speech.requests.size() == 1:
		assert_eq(fixture.speech.requests[0].text, "A genuinely new line.")

func test_turning_read_aloud_on_does_not_replay_a_line_presented_while_off() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	fixture.profile.enabled = false
	runtime.start(_timeline("A current line admitted while speech was disabled.\nSecond line."))
	await _settle()
	assert_eq(fixture.speech.requests.size(), 0)
	fixture.profile.enabled = true
	caption.call("_on_text_started", {})
	caption.call("_on_preference_changed", &"preferences.reading.read_aloud_enabled", true)
	await _settle()
	assert_eq(fixture.speech.requests.size(), 0)

func test_stale_caption_cancellation_cannot_stop_a_replacing_settings_sample() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	runtime.start(_timeline("A line replaced by a deliberate Settings speech test.\nSecond line."))
	await _settle()
	fixture.speech.request_speech("This is a reading test.", "en", &"normal", "settings.test.1")
	caption.call("_retire_transport")
	assert_eq(fixture.speech.active_source, "settings.test.1")
	await _settle()
	assert_eq(fixture.speech.requests.size(), 2)

func test_mounted_auto_expiry_calls_caption_barrier_and_advances_once_after_speech() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	runtime.start(_timeline("A caption speaking while Auto counts down.\nSecond line."))
	await _settle()
	var auto_fixtures: Script = load("res://tests/unit/test_witnessed_auto_controller.gd")
	var profile: Node = auto_fixtures.FakeProfile.new()
	var bridge: Node = auto_fixtures.FakeBridge.new()
	viewport.add_child(profile)
	viewport.add_child(bridge)
	profile.values["preferences.reading.auto_enabled"] = true
	profile.values["preferences.reading.auto_delay"] = "short"
	caption.set("_presented_line", bridge.frontier.duplicate(true))
	var controller: Node = caption.auto_controller
	assert_true(controller.configure(profile, bridge, func(): return true))
	controller.set_process(false)
	controller._process(0.0)
	controller._process(1.0)
	assert_eq(bridge.requests.size(), 0, "the mounted speech barrier holds at expired delay")
	fixture.speech.active_source = ""
	controller._process(0.0)
	controller._process(2.0)
	assert_eq(bridge.requests.size(), 1, "the exact mounted callback releases one advancement")

func test_appended_primary_speaks_only_new_words_without_repeating_the_current_card() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	runtime.start(_timeline("First caption.[n+] Appended caption.\nNext card."))
	await _settle()
	_advance()
	await _settle()
	_advance()
	await _settle()
	assert_eq(fixture.speech.requests.size(), 2)
	if fixture.speech.requests.size() != 2: return
	assert_eq(fixture.speech.requests[0].text, "First caption.")
	assert_eq(String(fixture.speech.requests[1].text).strip_edges(), "Appended caption.")
	assert_true(caption.caption_text.get_parsed_text().begins_with("First caption."),
		"the visual card retains its earlier words without repeating them aloud")

func _check_current_speech_failure(locale: String, expected_text: String) -> void:
	var display_profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"speech-status-locale", preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(display_profile.initialize(storage).get("ok", false))
	var display_locale: Node = preload("res://autoload/LocalizationManager.gd").new()
	assert_true(display_locale.initialize(display_profile).get("ok", false))
	assert_true(display_locale.set_locale(locale).get("ok", false))
	_replace_caption_display_source("ProfileManager", display_profile)
	_replace_caption_display_source("LocalizationManager", display_locale)
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	var status: Label = caption.get_node_or_null("Canvas/Overlay/SpeechStatus")
	assert_not_null(status, "optional speech failure needs a nonmodal factual notice")
	if status == null: return
	assert_false(status.visible)
	assert_true(caption.configure_presentation(locale, 150))
	runtime.start(_timeline("A caption remains readable if optional speech fails.\nSecond line."))
	await _settle()
	assert_eq(fixture.speech.requests.size(), 1)
	var before := _history()
	var native_before: String = caption.caption_text.get_parsed_text()
	var focused_before := viewport.gui_get_focus_owner()
	fixture.speech.active_source = ""
	fixture.speech.speech_completed.emit(1, &"failed")
	assert_true(status.visible)
	assert_eq(status.text, expected_text)
	assert_eq(status.focus_mode, Control.FOCUS_NONE)
	assert_eq(status.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(status.accessibility_live, DisplayServer.LIVE_POLITE)
	assert_eq(caption.caption_text.get_parsed_text(), native_before)
	assert_eq(_history(), before)
	assert_eq(viewport.gui_get_focus_owner(), focused_before)
	assert_true(caption.call("_speech_allows_auto", caption.get("_presented_line")))
	caption.call("_retire_transport")
	assert_false(status.visible)
	fixture.speech.speech_completed.emit(1, &"failed")
	assert_false(status.visible, "a retired speech callback cannot recreate a notice")

func test_current_speech_failure_notice_is_nonmodal_in_english() -> void:
	await _check_current_speech_failure("en", "Read Aloud encountered a problem.")

func test_current_speech_failure_notice_is_nonmodal_in_simplified_chinese() -> void:
	await _check_current_speech_failure("zh_CN", "朗读遇到问题。")

func test_current_speech_failure_notice_is_nonmodal_in_traditional_chinese() -> void:
	await _check_current_speech_failure("zh_HK", "朗讀遇到問題。")

class MemoryProfile extends Node:
	signal preference_changed(path: StringName, value: Variant)
	func is_line_visited(_line_id: String) -> bool: return false
	func mark_line_visited(_line_id: String) -> Dictionary:
		return {"ok": false, "code": &"caption_fixture_has_no_authored_line_ids"}
	func get_preference_group(group: StringName) -> Dictionary:
		return {"reading":{"reveal_speed":"fast","auto_delay":"short","auto_enabled":false,"skip_mode":"read_only"}}[group]

class CaptionFixtureLocale extends Node:
	signal locale_changed(locale: String)
	var locale := "en"
	func get_readiness() -> StringName: return &"ready"
	func get_locale() -> String: return locale
	func has_key(_key: String) -> bool: return true
	func t(key: String) -> String: return key.get_slice(".", 2).capitalize()

func _bind_caption_fixture_locale(locale: String) -> void:
	var source := CaptionFixtureLocale.new()
	source.locale = locale
	viewport.add_child(source)
	assert_true(caption.transport_rail.bind_localization(source))

class MissingStylesRuntime extends Node:
	var clear_calls := 0
	var start_calls := 0
	func get_subsystem(_subsystem: String) -> Node: return null
	func clear(_flags: int) -> void: clear_calls += 1
	func start(_path: String, _label: String = "") -> Node:
		start_calls += 1
		return null

class ClearTextFixtureEvent extends DialogicEvent:
	# Real subsystem clear and next real event run synchronously, without a render frame.
	func _execute() -> void:
		dialogic.Text.clear_game_state()
		finish()

func before_each() -> void:
	_ended = 0
	_finished = 0
	_emulate_mouse_from_touch = Input.emulate_mouse_from_touch
	_window_size = get_tree().root.size
	_window_content_size = get_tree().root.content_scale_size
	_had_persistent = Engine.has_meta("dialogic_persistent_style_info")
	_persistent = Engine.get_meta("dialogic_persistent_style_info",{})
	_style_directory = DialogicStylesUtil.style_directory.duplicate(true)
	_original_runtime = get_node("/root/Dialogic")
	_original_runtime_index = _original_runtime.get_index()
	_original_layout = _original_runtime.Styles.get_layout_node()
	if is_instance_valid(_original_layout) and _original_layout.is_inside_tree():
		_original_layout_parent = _original_layout.get_parent()
		_original_layout_index = _original_layout.get_index()
		_original_layout_parent.remove_child(_original_layout)
	get_tree().remove_meta("dialogic_layout_node")
	get_tree().root.remove_child(_original_runtime)
	_settings.clear()
	for key: String in ["dialogic/save/autosave","dialogic/layout/end_behaviour"]:
		_settings[key] = {"exists":ProjectSettings.has_setting(key),"value":ProjectSettings.get_setting(key)}
	ProjectSettings.set_setting("dialogic/save/autosave",false)
	ProjectSettings.set_setting("dialogic/layout/end_behaviour",0)
	runtime = DialogicGameHandler.new()
	runtime.name = "Dialogic"
	get_tree().root.add_child(runtime)
	runtime.History.simple_history_enabled = true
	runtime.History.full_event_history_enabled = true
	runtime.History.visited_event_history_enabled = true
	runtime.History.save_visited_history_on_save = false
	runtime.History.save_visited_history_on_autosave = false
	runtime.timeline_ended.connect(func(): _ended += 1)
	runtime.Text.text_finished.connect(func(_info): _finished += 1)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.handle_input_locally = true
	add_child(viewport)
	layout = null
	caption = null

func after_each() -> void:
	Input.emulate_mouse_from_touch = _emulate_mouse_from_touch
	get_tree().root.size = _window_size
	get_tree().root.content_scale_size = _window_content_size
	# Stop incomplete native typewriters before clear() yields to timeline cleanup.
	for text_node: Node in get_tree().get_nodes_in_group("dialogic_dialog_text"):
		text_node.set_process(false)
	if is_instance_valid(runtime):
		runtime.paused = false
		await runtime.clear()
		var remaining: Node = runtime.Styles.get_layout_node()
		if is_instance_valid(remaining) and not viewport.is_ancestor_of(remaining): remaining.queue_free()
	if is_instance_valid(viewport):
		viewport.queue_free()
		await get_tree().process_frame
	if is_instance_valid(runtime): runtime.free()
	_caption_display_sources.reverse()
	for source: Dictionary in _caption_display_sources:
		if is_instance_valid(source.replacement): source.replacement.free()
		get_tree().root.add_child(source.original)
		get_tree().root.move_child(source.original,source.index)
	_caption_display_sources.clear()
	get_tree().remove_meta("dialogic_layout_node")
	get_tree().root.add_child(_original_runtime)
	get_tree().root.move_child(_original_runtime,_original_runtime_index)
	if is_instance_valid(_original_layout):
		if is_instance_valid(_original_layout_parent):
			_original_layout_parent.add_child(_original_layout)
			_original_layout_parent.move_child(_original_layout,_original_layout_index)
		get_tree().set_meta("dialogic_layout_node",_original_layout)
	for key: String in _settings:
		ProjectSettings.set_setting(key,_settings[key].value if _settings[key].exists else null)
	if _had_persistent: Engine.set_meta("dialogic_persistent_style_info",_persistent)
	else: Engine.remove_meta("dialogic_persistent_style_info")
	DialogicStylesUtil.style_directory = _style_directory
	_original_layout_parent = null

func _timeline(copy: String) -> DialogicTimeline:
	var timeline := DialogicTimeline.new()
	timeline.from_text(copy)
	return timeline

func _mount() -> bool:
	assert_true(ResourceLoader.exists(STYLE),"standalone style exists before production selection")
	if not ResourceLoader.exists(STYLE): return false
	layout = runtime.Styles.load_style(STYLE,viewport)
	assert_not_null(layout)
	if layout == null: return false
	for layer: Node in layout.get_layers():
		if layer.get_script().resource_path == LAYER: caption = layer
	assert_not_null(caption,"real Styles loader selected WitnessedCaptionLayer")
	return caption != null

func _settle() -> void:
	for frame in 4: await get_tree().process_frame

func _wait_for_end() -> void:
	# Real ending animations use wall time; headless process frames alone can run too fast.
	for frame in 60:
		if _ended > 0: return
		await get_tree().create_timer(0.05).timeout

func _advance() -> void:
	runtime.Inputs.input_block_timer.stop()
	runtime.Inputs.handle_input()

func _history() -> Dictionary:
	return {"simple":runtime.History.simple_history_content.duplicate(true),
		"full":runtime.History.full_event_history_content.duplicate(),
		"visited":runtime.History.visited_event_history_content.duplicate(true)}

func _assert_single_text() -> void:
	var nodes := get_tree().get_nodes_in_group("dialogic_dialog_text")
	assert_eq(nodes.size(),1,"one reveal owner in the real mounted style")
	if nodes.size() != 1: return
	assert_eq(nodes[0],caption.caption_text)
	assert_true(caption.caption_text is DialogicNode_DialogText)
	assert_eq(caption.caption_text.get_script().get_base_script().resource_path,"res://addons/dialogic/Modules/Text/node_dialog_text.gd","installed DialogText still owns reveal beneath the accessibility adapter")
	assert_true(get_tree().get_nodes_in_group("dialogic_name_label").is_empty(),"no separate speaker plate")
	assert_true(layout.find_children("*NameLabel*","",true,false).is_empty())

func test_deferred_first_mount_reapplies_bound_bridge_preferences_before_first_text() -> void:
	var bridge: Node = BRIDGE.new()
	add_child_autofree(bridge)
	var profile := MemoryProfile.new()
	add_child_autofree(profile)
	assert_true(bridge.bind_profile_preferences(profile).ok)
	var order: Array[String] = []
	bridge.preference_boundary_step.connect(func(_step): order.append("preferences"))
	var first_speed: Array[float] = []
	runtime.Text.text_started.connect(func(_info):
		order.append("text")
		first_speed.append(float(runtime.Settings.settings[&"text_speed"])))
	if not _mount(): return
	assert_false(layout.is_inside_tree(),"Styles mount is actually deferred")
	assert_true(caption.configure_presentation("zh-HK",150,"Midnight",true,"protan"))
	assert_eq(caption.get_caption_projection().high_contrast,true,"optional material tuple configures before deferred mount")
	assert_eq(caption.get_caption_projection().colour_preset,"protan")
	var started: Node = runtime.start(_timeline("First mounted caption."))
	assert_eq(started,layout)
	await _settle()
	_assert_single_text()
	assert_eq(order,["preferences","text"],"ready clear precedes bound Bridge reapply, which precedes first event")
	assert_eq(first_speed,[0.5])
	assert_almost_eq(float(runtime.Inputs.auto_advance.delay_modifier),0.5,0.001)
	assert_false(runtime.Inputs.auto_advance.enabled_until_user_input)
	var source_locale: String = str(get_node("/root/LocalizationManager").get_locale()).replace("_","-")
	var source_scale: Variant = get_node("/root/ProfileManager").get_preference(&"preferences.accessibility.text_size",100)
	var source_style: String = str(get_node("/root/ProfileManager").get_preference(&"preferences.accessibility.font_style", "pixel"))
	var source_high: Variant = get_node("/root/ProfileManager").get_preference(&"preferences.accessibility.high_contrast",false)
	var source_mode: Variant = get_node("/root/ProfileManager").get_preference(&"preferences.accessibility.colour_differentiation","standard")
	var preset_map := {"standard":"standard","protan":"protan","deutan":"deutan","tritan":"tritan"}
	var valid_source: bool = source_locale in ["en","zh-CN","zh-HK"] and typeof(source_scale) == TYPE_INT and source_scale in [100,125,150] and typeof(source_high) == TYPE_BOOL and preset_map.has(source_mode)
	assert_eq(caption.get_caption_projection().locale,source_locale if valid_source else "zh-HK","valid live sources apply; uninitialized source tuple retains explicit valid configuration")
	assert_eq(caption.get_caption_projection().font_size,int((24 if source_style == "pixel" else 20)*float(source_scale)/100) if valid_source else 36)
	assert_eq(caption.get_caption_projection().palette,"Midnight")
	assert_eq(caption.get_caption_projection().high_contrast,source_high if valid_source else true)
	assert_eq(caption.get_caption_projection().colour_preset,preset_map[source_mode] if valid_source else "protan")
	assert_eq(caption.caption_text.get_parsed_text(),"First mounted caption.")
	assert_eq(_ended,0)
	assert_false(runtime.Save.autosave_enabled)

func test_instant_reveal_is_ready_after_publication_without_an_extra_process_tick() -> void:
	if not _mount(): return
	runtime.start(_timeline("Warm up."))
	await _settle()
	runtime.Text.skip_text_reveal()
	var label: DialogicNode_DialogText = caption.caption_text
	var stream: Array[String] = []
	label.continued_revealing_text.connect(func(character: String): stream.append(character))
	label.active_speed = 0.0
	var first_frame: Array[String] = []
	var observe := func(): first_frame.append("".join(stream))
	var publish := func():
		label.reveal_text("[b]Hi[/b] 世界")
		assert_true(label.revealing)
		assert_true(stream.is_empty())
		observe.call_deferred()
	publish.call_deferred()
	await _settle()
	assert_eq(first_frame, ["Hi 世界"])
	assert_false(label.revealing)
	assert_eq("".join(stream), "Hi 世界")
	assert_eq(label.visible_ratio, 1.0)

func test_deferred_instant_reveal_respects_replacement_and_pause() -> void:
	if not _mount(): return
	runtime.start(_timeline("Warm up."))
	await _settle()
	runtime.Text.skip_text_reveal()
	var label: DialogicNode_DialogText = caption.caption_text
	var stream: Array[String] = []
	label.continued_revealing_text.connect(func(character: String): stream.append(character))
	label.active_speed = 0.0
	label.reveal_text("Old")
	label.reveal_text("New")
	runtime.paused = true
	await _settle()
	assert_true(stream.is_empty())
	assert_true(label.revealing)
	runtime.paused = false
	await _settle()
	assert_eq("".join(stream), "New")
	assert_false(label.revealing)

func test_instant_reveal_emits_each_parsed_character_once() -> void:
	if not _mount(): return
	runtime.start(_timeline("Warm up."))
	await _settle()
	runtime.Text.skip_text_reveal()
	var label: DialogicNode_DialogText = caption.caption_text
	var stream: Array[String] = []
	label.continued_revealing_text.connect(func(character: String): stream.append(character))
	for copy: String in ["[b]Hallo[/b] [i]世界[/i]. 🌸", "[s]One[/s] two."]:
		stream.clear()
		label.reveal_text(copy)
		label.active_speed = 0
		label._process(0.01)
		assert_false(label.revealing)
		assert_eq(stream.size(), label.get_parsed_text().length())
		assert_eq("".join(stream), label.get_parsed_text())

func test_real_timeline_reveal_append_clear_and_end_keep_one_text_node() -> void:
	if not _mount(): return
	var cleared: Array[Dictionary] = []
	runtime.signal_event.connect(func(argument):
		if argument == "caption-cleared": cleared.append(caption.get_caption_projection()))
	var timeline := _timeline("First caption.[n+] Appended caption.\n[clear time=0 style=false portraits=false music=false positions=false background=false]\n[signal arg=\"caption-cleared\"]\nAfter clear.")
	timeline.process()
	var clear_event: DialogicClearEvent = timeline.events[1]
	clear_event.clear_style = false
	clear_event.clear_portrait_positions = false
	clear_event.clear_portraits = false
	clear_event.clear_music = false
	clear_event.clear_background = false
	clear_event.time = 0
	runtime.start(timeline)
	await _settle()
	_assert_single_text()
	var original: Node = caption.caption_text
	runtime.Text.skip_text_reveal()
	assert_eq(original.get_parsed_text(),"First caption.")
	assert_eq(original.visible_ratio,1.0)
	_advance()
	await _settle()
	assert_eq(caption.caption_text,original,"append reuses the built-in node")
	assert_eq(original.get_parsed_text(),"First caption. Appended caption.")
	runtime.Text.skip_text_reveal()
	_advance()
	await _settle()
	assert_eq(cleared.size(),1,"real Clear event was observed before the next text")
	if not cleared.is_empty(): assert_eq(cleared[0].text,"")
	assert_eq(original.get_parsed_text(),"After clear.")
	assert_eq(caption.caption_text,original)
	assert_eq(runtime.History.simple_history_content.size(),3,"only three actual text segments entered history")
	runtime.Text.skip_text_reveal()
	_advance()
	await _wait_for_end()
	await _settle()
	assert_eq(_ended,1)
	assert_null(runtime.current_timeline)
	assert_false(is_instance_valid(layout),"normal real runtime end frees standalone layout")

func test_presentation_matrix_preserves_live_reveal_history_and_event_position() -> void:
	if not _mount(): return
	runtime.start(_timeline("A caption is still revealing. 这段文字仍在显示。這段文字仍在顯示。".repeat(20)))
	await _settle()
	runtime.paused = true
	var node: RichTextLabel = caption.caption_text
	assert_true(node.revealing,"matrix exercises an unfinished native reveal")
	var text_before := node.text
	var visible_before := node.visible_characters
	var state_before := runtime.current_state
	var history_before := _history()
	var finished_before := _finished
	var tuple_count := 0
	for locale: String in ["en","zh-CN","zh-HK"]:
		_bind_caption_fixture_locale(locale)
		for percent: int in [100,125,150]:
			for palette: String in ["AfterHours","Midnight"]:
				for high_contrast: bool in [false,true]:
					for preset: String in ["standard","protan","deutan","tritan"]:
						tuple_count += 1
						assert_true(caption.configure_presentation(locale,percent,palette,high_contrast,preset))
						await _settle()
						var projection: Dictionary = caption.get_caption_projection()
						var top: int = {100:384,125:328,150:264}[percent]
						assert_eq(projection.field_rect,Rect2(0,top,1280,TRANSPORT_RAIL.BAR_TOP-top))
						assert_eq(projection.font_size,int(24*percent/100.0))
						assert_true(projection.field_rect.encloses(projection.caption_visible_rect))
						assert_true(projection.caption_visible_rect.has_area(),"current caption intersects the common viewport")
						assert_eq(fposmod(projection.caption_rect.size.y,2.0),0.0)
						assert_eq(projection.locale,locale)
						assert_eq(projection.palette,palette)
						assert_eq(projection.high_contrast,high_contrast)
						assert_eq(projection.colour_preset,preset)
						assert_eq(caption.caption_text,node)
						assert_eq(node.text,text_before)
						assert_eq(node.visible_characters,visible_before)
						assert_eq(runtime.current_state,state_before)
						assert_eq(runtime.current_event_idx,0)
						assert_eq(_history(),history_before)
						assert_eq(_finished,finished_before,"theme changes cannot complete a line")
						assert_eq(_ended,0,"theme changes cannot complete a timeline")
	assert_eq(tuple_count,144)
	var stable: Dictionary = caption.get_caption_projection()
	var stable_theme: Theme = caption.canvas.theme
	for tuple: Array in [["fr",100,"AfterHours",false,"standard"],["en",110,"AfterHours",false,"standard"],
			["en",100,"unknown",false,"standard"],["en",100,"AfterHours",true,"unknown"],["en",100,"AfterHours",false,"none"]]:
		assert_false(caption.configure_presentation(tuple[0],tuple[1],tuple[2],tuple[3],tuple[4]))
		assert_eq(caption.get_caption_projection(),stable,"malformed presentation request is atomic")
		assert_eq(caption.canvas.theme,stable_theme,"invalid requests cannot replace the rendered theme")
	var detached: Dictionary = caption.get_caption_projection()
	detached.text = "caller mutation"
	assert_ne(caption.get_caption_projection().text,"caller mutation")

func test_overflow_scroll_is_local_and_reconfigure_does_not_complete_text() -> void:
	if not _mount(): return
	runtime.start(_timeline("这是一段用于验证滚动的字幕。".repeat(200)))
	await _settle()
	_bind_caption_fixture_locale("zh-CN")
	assert_true(caption.configure_presentation("zh-CN",150,"AfterHours"))
	runtime.Text.skip_text_reveal()
	await _settle()
	var node: RichTextLabel = caption.caption_text
	var bar: VScrollBar = caption.get_scroll_bar()
	assert_false(node.scroll_active,"current native text has no independent scroll owner")
	assert_false(node.get_v_scroll_bar().visible)
	assert_true(bar.visible,"one common viewport provides overflow scrolling")
	assert_gt(float(caption.get_caption_projection().scroll_extent),0.0)
	var history_before := _history()
	var finished_before := _finished
	assert_true(node.has_focus(),"first real caption appearance receives caption focus")
	var wheel := InputEventMouseButton.new()
	wheel.position = caption.get_caption_projection().caption_visible_rect.get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	var page := InputEventKey.new()
	page.keycode = KEY_PAGEDOWN
	page.pressed = true
	var pan := InputEventPanGesture.new()
	pan.position = wheel.position
	pan.delta = Vector2(0,4)
	for event: InputEvent in [wheel,page,pan]:
		bar.value = 0
		viewport.push_input(event,true)
		await _settle()
		if event == wheel:
			assert_eq(float(caption.get_caption_projection().scroll_offset),0.0,"wheel stops at the oldest available caption window")
		else:
			assert_gt(float(caption.get_caption_projection().scroll_offset),0.0,"actual "+event.get_class()+" scrolls the caption")
		assert_eq(runtime.current_event_idx,0)
		assert_eq(_history(),history_before)
		assert_eq(_finished,finished_before)
		assert_eq(_ended,0)
	runtime.start_timeline(_timeline("Short new caption."))
	await _settle()
	assert_eq(node.get_parsed_text(),"Short new caption.")
	assert_eq(float(caption.get_caption_projection().scroll_offset),0.0,"new actual text resets manual scroll")
	assert_false(bar.visible,"short text removes unnecessary scrolling")
	runtime.Text.clear_game_state()
	await _settle()
	assert_eq(caption.get_caption_projection().text,"")
	assert_false(caption.get_caption_projection().caption_visible)
	assert_eq(node.focus_mode,Control.FOCUS_NONE)
	assert_false(node.has_focus(),"empty caption leaves no invisible focus stop")

func test_actual_hospital_bridge_path_selects_caption_then_natural_end_restores_default_scope() -> void:
	var bridge: Node = BRIDGE.new()
	add_child_autofree(bridge)
	var selected: Array[String] = []
	var text_events: Array[Dictionary] = []
	runtime.Styles.style_changed.connect(func(info): selected.append(str(info.style)))
	runtime.Text.text_started.connect(func(info): text_events.append(info.duplicate()))
	var default_before: Variant = ProjectSettings.get_setting("dialogic/layout/default_style")
	assert_true(bridge.initialize(FIXTURE_CATALOG).ok)
	var result: Dictionary = bridge.start_timeline_id("hospital.faint")
	assert_true(result.get("ok",false),str(result))
	assert_true(STYLE in selected,"actual Bridge Hospital selector loaded the owned standalone style")
	await _wait_for_end()
	await _settle()
	assert_eq(_ended,1)
	assert_false(runtime.Styles.has_active_layout_node(),"default end mode removes scoped Hospital layout")
	assert_true(get_tree().get_nodes_in_group("dialogic_input_policy").is_empty(),"ending the scoped layout removes its input policy")
	assert_true(text_events.is_empty(),"return-only fixture produces no caption")
	assert_eq(ProjectSettings.get_setting("dialogic/layout/default_style"),default_before,"Hospital selection does not mutate global default")
	layout = runtime.start(_timeline("Ordinary follow-up fixture."))
	for frame in 60:
		if not text_events.is_empty(): break
		await get_tree().create_timer(0.05).timeout
	assert_true(is_instance_valid(layout))
	assert_ne(layout.get_meta("style").resource_path,STYLE,"following ordinary timeline uses the original default")
	assert_eq(text_events.size(),1)
	var default_texts := get_tree().get_nodes_in_group("dialogic_dialog_text")
	assert_eq(default_texts.size(),1)
	if default_texts.size() != 1: return
	var default_text: DialogicNode_DialogText = default_texts[0]
	default_text.set_process(false)
	layout.layer = 129
	get_tree().root.size = Vector2i(1280,720)
	get_tree().root.content_scale_size = Vector2i(1280,720)
	var focus_owner := get_tree().root.gui_get_focus_owner()
	if focus_owner != null: focus_owner.release_focus()
	runtime.Inputs.input_block_timer.stop()
	assert_true(default_text.revealing)
	# Default input remains native: separated physical press/release demonstrates
	# fallback restoration without claiming a global fix to its existing polling.
	_parse_accept_key(true)
	await _settle()
	_parse_accept_key(false)
	await _settle()
	assert_eq(_finished,1,"ordinary native Accept works after the scoped layout has ended")
	assert_eq(runtime.current_event_idx,0)
	assert_false(default_text.revealing)

func test_hospital_missing_styles_refuses_before_clear_start_or_bridge_context() -> void:
	get_tree().root.remove_child(runtime)
	var missing := MissingStylesRuntime.new()
	missing.name = "Dialogic"
	get_tree().root.add_child(missing)
	var bridge: Node = BRIDGE.new()
	add_child_autofree(bridge)
	var before: String = bridge.get_current_timeline_id()
	assert_true(bridge.initialize(FIXTURE_CATALOG).ok)
	var result: Dictionary = bridge.start_timeline_id("hospital.faint")
	assert_false(result.get("ok",true))
	assert_eq(result.get("reason"),"dialogic_style_unavailable")
	assert_eq(missing.clear_calls,0)
	assert_eq(missing.start_calls,0)
	assert_eq(bridge.get_current_timeline_id(),before)
	missing.free()
	get_tree().root.add_child(runtime)

func test_real_touch_drag_with_mouse_emulation_scrolls_without_finishing_native_reveal() -> void:
	if not _mount(): return
	runtime.start(_timeline("A long witnessed caption must scroll without finishing its reveal. ".repeat(100)))
	await _settle()
	assert_true(caption.configure_presentation("en",150,"AfterHours"))
	# Input.parse_input_event creates real emulated mouse events in the root viewport.
	# Freeze only the typewriter's processing; runtime input stays live so a leaked click fails.
	layout.reparent(get_tree().root)
	# GUT's own GUI is CanvasLayer128; the isolated test caption must receive input above it.
	layout.layer = 129
	get_tree().root.size = Vector2i(1280,720)
	get_tree().root.content_scale_size = Vector2i(1280,720)
	var node: RichTextLabel = caption.caption_text
	node.set_process(false)
	caption.set_process(false)
	await _settle()
	assert_true(node.revealing)
	var visible_before := node.visible_characters
	var history_before := _history()
	var finished_before := _finished
	var emulated: Array[InputEvent] = []
	node.gui_input.connect(func(event):
		if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION: emulated.append(event))
	Input.emulate_mouse_from_touch = true
	runtime.Inputs.input_block_timer.stop()
	var start: Vector2 = get_tree().root.get_final_transform()*(caption.canvas.get_global_transform_with_canvas()*caption.get_caption_projection().caption_visible_rect.get_center())
	print("CAPTION_TOUCH_FIXTURE root_size=",get_tree().root.size," content_size=",get_tree().root.content_scale_size," transform=",get_tree().root.get_final_transform()," pointer=",start)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = start
	touch.pressed = true
	Input.parse_input_event(touch)
	await _settle()
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = start-Vector2(0,80)
	drag.relative = Vector2(0,-80)
	Input.parse_input_event(drag)
	await _settle()
	touch = InputEventScreenTouch.new()
	touch.index = 0
	touch.position = drag.position
	touch.pressed = false
	Input.parse_input_event(touch)
	await _settle()
	assert_false(emulated.is_empty(),"native input generated emulated mouse contact at the actual caption")
	assert_gt(float(caption.get_caption_projection().scroll_offset),0.0)
	assert_eq(node.visible_characters,visible_before,"touch contact cannot skip the incomplete reveal")
	assert_true(node.revealing)
	assert_eq(runtime.current_event_idx,0)
	assert_eq(_history(),history_before)
	assert_eq(_finished,finished_before)
	assert_eq(_ended,0)

func _next_caption() -> void:
	if caption.caption_text.revealing: runtime.Text.skip_text_reveal()
	_advance()
	await _settle()

func _stack_invariants() -> Dictionary:
	return {"text":caption.caption_text.text,"visible":caption.caption_text.visible_characters,"revealing":caption.caption_text.revealing,
		"event":runtime.current_event_idx,"state":runtime.current_state,"history":_history(),"finished":_finished,"ended":_ended}

func _assert_passive_stack(expected: Array) -> void:
	_assert_single_text()
	assert_eq(caption.get_caption_projection().retained_captions,expected)
	var passive: Array[String] = []
	for label: Node in caption.find_children("*","RichTextLabel",true,false):
		if label == caption.caption_text or not label.visible: continue
		passive.append(label.get_parsed_text())
		assert_eq(label.focus_mode,Control.FOCUS_NONE,"retained copy is not another focus or reveal owner")
		assert_false(label.scroll_active,"retained copy has no private scrollbar")
		assert_eq(label.get_theme_font_size(&"normal_font_size"),caption.get_caption_projection().font_size,"retained copy keeps the full requested font")
	assert_eq(passive.size(),expected.size())
	for copy: String in expected: assert_true(copy in passive)
	assert_false(caption.caption_text.scroll_active)
	assert_false(caption.caption_text.get_v_scroll_bar().visible)

func test_stack_keeps_newest_three_published_captions_with_one_native_current() -> void:
	if not _mount(): return
	runtime.start(_timeline("[b]One.[/b]\nTwo.\nThree.\nFour.\n"+"The newest long caption begins in view. ".repeat(100)))
	await _settle()
	var native: Node = caption.caption_text
	_assert_passive_stack([])
	for expected: Array in [["One."],["One.","Two."],["Two.","Three."]]:
		var prior_layout: int = caption._layout_generation
		await _next_caption()
		assert_eq(caption._layout_generation, prior_layout + 1, "a fitting caption needs one layout")
		_assert_passive_stack(expected)
		assert_eq(caption.caption_text,native)
	assert_eq(native.get_parsed_text(),"Four.")
	var padding: StyleBox = native.get_theme_stylebox(&"normal")
	watch_signals(padding)
	var measured: Rect2 = native.get_rect()
	caption._layout_stack()
	assert_signal_not_emitted(padding, "changed")
	assert_eq(native.get_rect(), measured)
	assert_eq(runtime.current_event_idx,3)
	assert_eq(runtime.History.simple_history_content.size(),4)
	assert_eq(caption.get_caption_projection().leaf_rects.size(),3)
	assert_eq(caption.get_caption_projection().caption_visible_rect,caption.get_caption_projection().caption_rect,"a fitting newly published current is entirely visible")
	await _next_caption()
	_assert_passive_stack(["Three.","Four."])
	var projection: Dictionary = caption.get_caption_projection()
	assert_gt(projection.caption_rect.size.y,projection.field_rect.size.y)
	assert_eq(projection.caption_rect.position.y,projection.field_rect.position.y,"new long current is shown from its beginning")
	assert_true(caption.get_scroll_bar().visible)
	assert_gt(caption.get_scroll_bar().value,0.0,"publication scrolls past older retained leaves")
	assert_eq(_ended,0)

func test_stack_append_newline_sections_and_identical_copy_are_distinct_publications() -> void:
	if not _mount(): return
	runtime.start(_timeline("Repeat.[n+] More.[n]Repeat.[n]Repeat."))
	await _settle()
	await _next_caption()
	assert_eq(caption.caption_text.get_parsed_text(),"Repeat. More.")
	_assert_passive_stack([])
	await _next_caption()
	_assert_passive_stack(["Repeat. More."])
	assert_eq(caption.caption_text.get_parsed_text(),"Repeat.")
	await _next_caption()
	_assert_passive_stack(["Repeat. More.","Repeat."])
	assert_eq(caption.caption_text.get_parsed_text(),"Repeat.","identical text still occupies the newest separate caption")
	assert_eq(runtime.current_event_idx,0,"[n] sections remain within their real TextEvent")
	assert_eq(runtime.History.simple_history_content.size(),4)
	assert_eq(_ended,0)

func test_retained_literal_markup_survives_relayout_without_rebuilding_the_label() -> void:
	if not _mount(): return
	runtime.start(_timeline("Current caption."))
	await _settle()
	var literal := "[b]literal[/b]"
	assert_true(caption.reproject_retained_captions([literal]))
	var leaf: RichTextLabel = caption.previous
	assert_eq(leaf.get_parsed_text(), literal)
	leaf.selection_enabled = true
	leaf.select_all()
	assert_eq(leaf.get_selected_text(), literal)
	caption._layout_stack()
	assert_eq(leaf.get_selected_text(), literal, "reapplying identical markup keeps the label intact")
	assert_true(caption.reproject_retained_captions([]))
	assert_eq(leaf.get_parsed_text(), "")
	assert_false(leaf.visible)

func test_overflow_in_oldest_caption_reflows_all_labels_and_restores_full_width() -> void:
	if not _mount(): return
	runtime.start(_timeline("Current caption."))
	await _settle()
	caption.caption_text.finish_text()
	assert_true(caption.configure_presentation("en", 125, "AfterHours"))
	assert_true(caption.reproject_retained_captions(["Earlier.", "Second."]))
	await _settle()
	var bar: VScrollBar = caption.get_scroll_bar()
	var baseline: Dictionary = caption.get_caption_projection()
	assert_false(bar.visible)
	assert_eq(baseline.leaf_rects.size(), 3)
	assert_true(caption.reproject_retained_captions(["Earlier. ".repeat(120), "Second."]))
	await _settle()
	assert_true(bar.visible)
	assert_gt(caption.older.size.y, caption.scroll.size.y)
	var width: float = caption.scroll.size.x - bar.get_combined_minimum_size().x
	for leaf: RichTextLabel in [caption.older, caption.previous, caption.caption_text]:
		assert_eq(leaf.size.x, width)
	assert_eq(caption.previous.position.y, caption.older.size.y)
	assert_eq(caption.caption_text.position.y, caption.previous.position.y + caption.previous.size.y)
	bar.value = bar.max_value
	assert_true(caption.reproject_retained_captions(["Earlier.", "Second."]))
	await _settle()
	assert_false(bar.visible)
	assert_eq(bar.value, 0.0)
	assert_eq(caption.get_caption_projection().leaf_rects, baseline.leaf_rects)

func test_silent_retained_reprojection_and_remeasurement_preserve_reveal_history_and_manual_scroll() -> void:
	if not _mount(): return
	runtime.start(_timeline("Current long caption remains under its native reveal owner. ".repeat(100)))
	await _settle()
	runtime.paused = true
	assert_true(caption.caption_text.revealing)
	var before := _stack_invariants()
	assert_true(caption.reproject_retained_captions(["Earlier fixture.","Previous fixture."]))
	await _settle()
	_assert_passive_stack(["Earlier fixture.","Previous fixture."])
	assert_eq(_stack_invariants(),before,"reprojection is presentation only, not a history restore")
	var bar: VScrollBar = caption.get_scroll_bar()
	bar.value = 100
	await _settle()
	for locale: String in ["en","zh-CN","zh-HK"]:
		_bind_caption_fixture_locale(locale)
		for percent: int in [100,125,150]:
			assert_true(caption.configure_presentation(locale,percent,"AfterHours"))
			await _settle()
			assert_eq(bar.value,100.0,"remeasure preserves feasible manual scroll")
			assert_eq(_stack_invariants(),before)
			_assert_passive_stack(["Earlier fixture.","Previous fixture."])
	assert_true(caption.reproject_retained_captions(["Earlier fixture.","Previous fixture."]))
	await _settle()
	assert_eq(bar.value,100.0)
	assert_eq(_stack_invariants(),before)
	var stable: Dictionary = caption.get_caption_projection()
	for invalid: Array in [["One","Two","Three"],[""],["   "],[42],["Valid",null]]:
		assert_false(caption.reproject_retained_captions(invalid))
		assert_eq(caption.get_caption_projection(),stable,"invalid retained copy refuses atomically")
	var detached: Dictionary = caption.get_caption_projection()
	detached.retained_captions[0] = "Mutated caller copy"
	assert_eq(caption.get_caption_projection().retained_captions,["Earlier fixture.","Previous fixture."])
	caption.reset_caption_stack()
	await _settle()
	assert_eq(caption.get_caption_projection().retained_captions,[])
	assert_eq(_stack_invariants(),before,"explicit local reset does not clear the live native caption or history")

func test_runtime_pause_preserves_the_pending_native_pause_remaining_time() -> void:
	await _assert_native_pause_preserves_remaining_time(true)

func test_hidden_caption_preserves_the_pending_native_pause_remaining_time() -> void:
	await _assert_native_pause_preserves_remaining_time(false)

func _assert_native_pause_preserves_remaining_time(pause_owner: bool) -> void:
	if not _mount(): return
	await _settle()
	var effects: Array[String] = []
	var effect_times := {}
	runtime.text_signal.connect(func(argument: String):
		effects.append(argument)
		effect_times[argument] = Time.get_ticks_msec())
	runtime.start(_timeline("[signal=foreground-pause-entered][pause=0.6!][signal=foreground-pause-resumed]Done."))
	var native: DialogicNode_DialogText = caption.caption_text
	for frame in 60:
		if effects == ["foreground-pause-entered"] and not native.revealing: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects,["foreground-pause-entered"],"the real native pause has started")
	assert_false(native.revealing)
	assert_eq(native.visible_characters,0)
	if effects != ["foreground-pause-entered"] or native.revealing: return
	# Spend a measurable foreground portion: restarting the full delay on resume
	# must fall outside the upper bound, rather than accidentally satisfying it.
	await get_tree().create_timer(0.22).timeout
	var suspended_at := Time.get_ticks_msec()
	var elapsed_before_suspend := suspended_at - int(effect_times["foreground-pause-entered"])
	assert_gte(elapsed_before_suspend,200,"the spent delay exceeds the scheduling tolerance")
	assert_lt(elapsed_before_suspend,350,"enough foreground delay remains for the post-resume check")
	assert_eq(effects,["foreground-pause-entered"])
	var remaining_expected := 600 - elapsed_before_suspend
	if pause_owner: runtime.paused = true
	else: native.hide()
	var before := _stack_invariants()
	await get_tree().create_timer(0.8).timeout
	assert_eq(effects,["foreground-pause-entered"],"suspended wall time cannot run the next native effect")
	assert_eq(native.visible_characters,0)
	assert_eq(_finished,0)
	assert_eq(_stack_invariants(),before,"suspension preserves native reveal, history, and event position")
	var resumed_at := Time.get_ticks_msec()
	if pause_owner: runtime.paused = false
	else: native.show()
	await get_tree().create_timer(0.1).timeout
	assert_eq(effects,["foreground-pause-entered"],"resuming cannot immediately spend delay accrued while suspended")
	assert_eq(native.visible_characters,0)
	assert_eq(_finished,0)
	for frame in 120:
		if _finished > 0: break
		await get_tree().create_timer(0.025).timeout
	assert_eq(effects,["foreground-pause-entered","foreground-pause-resumed"],"the pending native effect resumes exactly once")
	var completed_at := int(effect_times.get("foreground-pause-resumed",0))
	var observed_after_resume := completed_at - resumed_at
	print("Native pause timing [%s]: before=%dms remaining=%dms after-resume=%dms" % ["runtime pause" if pause_owner else "caption hide",elapsed_before_suspend,remaining_expected,observed_after_resume])
	assert_gte(observed_after_resume,remaining_expected - 120,"suspension preserves the remaining delay within frame/timer tolerance")
	assert_lte(observed_after_resume,remaining_expected + 120,"resuming preserves the remainder instead of restarting the full native delay")
	assert_eq(_finished,1,"native playback completes normally after the remaining delay")
	assert_false(native.revealing)
	assert_eq(native.visible_ratio,1.0)
	assert_eq(runtime.current_event_idx,0)
	assert_eq(_history(),before.history)

	assert_eq(_ended,0)

func test_hidden_same_frame_clear_and_replace_and_next_timeline_do_not_retain_old_caption() -> void:
	if not _mount(): return
	var timeline := _timeline("Old caption.\nSecond caption.\n[signal arg=\"fixture-placeholder\"]\nNew caption.")
	timeline.process()
	var clear_event := ClearTextFixtureEvent.new()
	clear_event.event_node_ready = true
	clear_event.event_name = "Fixture Text Clear"
	timeline.events[2] = clear_event
	runtime.start(timeline)
	await _settle()
	await _next_caption()
	_assert_passive_stack(["Old caption."])
	if caption.caption_text.revealing: runtime.Text.skip_text_reveal()
	caption.caption_text.hide()
	_advance()
	await _settle()
	assert_eq(caption.caption_text.get_parsed_text(),"New caption.")
	_assert_passive_stack([])
	assert_true(caption.reproject_retained_captions(["Presentation-only earlier caption."]))
	if caption.caption_text.revealing: runtime.Text.skip_text_reveal()
	runtime.start_timeline(_timeline("Another timeline."))
	await _settle()
	assert_eq(caption.caption_text.get_parsed_text(),"Another timeline.")
	_assert_passive_stack([])
	assert_eq(_ended,0)

func test_clear_holds_empty_without_finishing_a_hidden_incomplete_reveal() -> void:
	if not _mount(): return
	runtime.start(_timeline("This incomplete native caption is cancelled by a real text clear. ".repeat(100)))
	await _settle()
	assert_true(caption.caption_text.revealing)
	assert_true(caption.reproject_retained_captions(["Older local caption."]))
	var history_before := _history()
	var finished_before := _finished
	caption.caption_text.hide()
	runtime.Text.clear_game_state()
	await _settle()
	var projection: Dictionary = caption.get_caption_projection()
	assert_eq(projection.text,"")
	assert_eq(projection.retained_captions,[])
	assert_false(projection.caption_visible)
	assert_false(projection.revealing)
	assert_eq(_finished,finished_before,"clearing must not emit a synthetic line completion")
	assert_eq(_history(),history_before)
	assert_eq(runtime.current_event_idx,0,"the actual timeline remains valid during the clear hold")
	assert_eq(_ended,0)
	assert_true(caption.transport_rail.is_visible_in_tree(), "a silent hold keeps the stationary rail")
	assert_eq(caption.transport_rail.position, Vector2(0,592))
	for id: StringName in caption.transport_rail.CONTROL_IDS:
		var button: Button = caption.transport_rail.get_node(String(id).capitalize())
		assert_true(button.disabled, "no narrative command is admitted without current prose")
		assert_eq(button.focus_mode, Control.FOCUS_NONE)
		assert_false(button.has_focus())

func test_hiding_and_showing_incomplete_caption_pauses_without_cancelling_its_reveal() -> void:
	if not _mount(): return
	runtime.start(_timeline("The hidden caption must resume its existing native reveal. ".repeat(100)))
	await _settle()
	var node: RichTextLabel = caption.caption_text
	assert_true(node.revealing)
	assert_true(caption.reproject_retained_captions(["Earlier local caption."]))
	var visible_before := node.visible_characters
	var history_before := _history()
	var finished_before := _finished
	node.hide()
	await _settle()
	assert_true(node.revealing,"temporary hiding does not cancel the pending line")
	assert_false(node.is_processing())
	assert_eq(node.visible_characters,visible_before)
	assert_eq(_finished,finished_before)
	assert_eq(caption.get_caption_projection().retained_captions,["Earlier local caption."],"hiding is not a stack-clear boundary")
	node.show()
	await _settle()
	assert_true(node.revealing)
	assert_true(node.is_processing(),"showing resumes the same native typewriter")
	assert_gte(node.visible_characters,visible_before)
	assert_eq(_history(),history_before)
	assert_eq(_finished,finished_before)
	assert_eq(runtime.current_event_idx,0)
	assert_eq(caption.get_caption_projection().retained_captions,["Earlier local caption."])

func test_skipping_a_native_pause_cannot_resume_effects_or_reveal_on_the_replacement_line() -> void:
	if not _mount(): return
	await _settle()
	var effects: Array[String] = []
	runtime.text_signal.connect(func(argument: String): effects.append(argument))
	# Pause the replacement through the real owner before its first process tick.
	# Its index-zero effect must remain pending until that owner resumes it.
	runtime.Text.text_started.connect(func(_info: Dictionary):
		if runtime.current_event_idx == 1: runtime.paused = true)
	runtime.start(_timeline("[signal=pause-entered][pause=0.5!][signal=old-skipped-effect]Old caption.\n[signal=replacement-effect][pause=0.15!][signal=replacement-resumed]Replacement caption."))
	var native: DialogicNode_DialogText = caption.caption_text
	for frame in 60:
		if effects == ["pause-entered"] and not native.revealing: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects,["pause-entered"],"the actual built-in signal marks entry into the native pause")
	assert_false(native.revealing,"continue_reveal is awaiting the native pause effect")
	assert_eq(native.visible_characters,0)
	assert_eq(runtime.current_event_idx,0)
	if effects != ["pause-entered"] or native.revealing: return
	# Ordinary input first skips the unfinished line, then advances to the next one.
	_advance()
	assert_eq(effects,["pause-entered","old-skipped-effect"],"ordinary skip executes the old line's remaining native signal once")
	_advance()
	for frame in 60:
		if runtime.current_event_idx == 1 and runtime.paused: break
		await get_tree().create_timer(0.01).timeout
	assert_true(runtime.paused)
	assert_eq(native.get_parsed_text(),"Replacement caption.")
	assert_eq(native.visible_characters,0)
	assert_eq(_finished,1,"only the explicitly skipped original line completed")
	var before := _stack_invariants()
	# SceneTreeTimer still runs while the Dialogic owner is paused. Let the old
	# effect return without changing its private queue or invoking reveal ourselves.
	await get_tree().create_timer(0.65).timeout
	assert_eq(effects,["pause-entered","old-skipped-effect"],"the late timer neither repeats the skipped signal nor consumes replacement effects")
	assert_eq(native.visible_characters,0,"an old reveal continuation cannot increment the replacement line")
	assert_eq(_stack_invariants(),before,"stale work cannot change replacement reveal, completion, history, or position")
	assert_eq(caption.caption_text,native)
	assert_eq(caption.get_caption_projection().retained_captions,["Old caption."])
	runtime.paused = false
	for frame in 60:
		if "replacement-effect" in effects: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects,["pause-entered","old-skipped-effect","replacement-effect"],"resuming starts the replacement's own native effect and pause")
	assert_false(native.revealing,"an ordinary awaited pause still suspends native character reveal")
	assert_eq(native.visible_characters,0)
	for frame in 120:
		if _finished >= 2: break
		await get_tree().create_timer(0.025).timeout
	assert_eq(effects,["pause-entered","old-skipped-effect","replacement-effect","replacement-resumed"],"each replacement effect executes once through its surviving native await")
	assert_eq(_finished,2,"the replacement finishes naturally after its own pause")
	assert_false(native.revealing)
	assert_eq(native.visible_ratio,1.0)
	assert_eq(runtime.current_event_idx,1)
	assert_eq(_history(),before.history)
	assert_eq(_ended,0)

func test_real_text_clear_and_immediate_replacement_invalidate_an_awaiting_native_pause() -> void:
	if not _mount(): return
	await _settle()
	var effects: Array[String] = []
	runtime.text_signal.connect(func(argument: String): effects.append(argument))
	runtime.Text.text_started.connect(func(info: Dictionary):
		if info.text == "After clear.": runtime.paused = true)
	runtime.start(_timeline("[signal=clear-pause-entered][pause=0.5!]Before clear."))
	var native: DialogicNode_DialogText = caption.caption_text
	for frame in 60:
		if effects == ["clear-pause-entered"] and not native.revealing: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects,["clear-pause-entered"])
	assert_false(native.revealing)
	assert_eq(native.visible_characters,0)
	if effects != ["clear-pause-entered"] or native.revealing: return
	# Unlike skip, clearing must cancel without emitting a text completion. Replace
	# in the same frame so an empty-only visible-character sentinel cannot suffice.
	runtime.Text.clear_game_state()
	assert_eq(native.get_parsed_text(),"")
	assert_eq(_finished,0)
	runtime.start_timeline(_timeline("[signal=clear-replacement-effect]After clear."))
	for frame in 60:
		if runtime.paused: break
		await get_tree().create_timer(0.01).timeout
	assert_true(runtime.paused)
	assert_eq(native.get_parsed_text(),"After clear.")
	assert_eq(native.visible_characters,0)
	var before := _stack_invariants()
	await get_tree().create_timer(0.65).timeout
	assert_eq(effects,["clear-pause-entered"],"cleared work cannot consume the replacement's native effect")
	assert_eq(native.visible_characters,0)
	assert_eq(_finished,0,"clear and its late timer never complete a line")
	assert_eq(_stack_invariants(),before)
	assert_eq(caption.caption_text,native)
	assert_eq(caption.get_caption_projection().retained_captions,[])

func _mount_root_accept_fixture(copy: String) -> bool:
	if not _mount(): return false
	await _settle()
	layout.reparent(get_tree().root)
	layout.layer = 129 # Above GUT's own CanvasLayer128, as in the real touch fixture.
	get_tree().root.size = Vector2i(1280,720)
	get_tree().root.content_scale_size = Vector2i(1280,720)
	# Keep real runtime input live while making every published typewriter stationary.
	runtime.Text.text_started.connect(func(_info: Dictionary):
		caption.caption_text.set_process(false)
		caption.set_process(false))
	# Keep the real timeline valid even when a RED run exposes several extra accepts.
	runtime.start(_timeline(copy + "\nFixture guard caption.".repeat(16)))
	await _settle()
	caption.caption_text.grab_focus()
	runtime.Inputs.input_block_timer.stop()
	assert_false(runtime.paused)
	assert_true(caption.caption_text.revealing)
	return true

func _root_caption_point(point: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * (caption.canvas.get_global_transform_with_canvas() * point)

func _parse_accept_mouse(point: Vector2, pressed: bool, double_click: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.double_click = double_click
	Input.parse_input_event(event)

func _parse_accept_key(pressed: bool, echo: bool = false, code: Key = KEY_ENTER) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)

func _parse_caption_touch(point: Vector2, pressed: bool, canceled: bool = false, double_tap: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	event.double_tap = double_tap
	Input.parse_input_event(event)

func test_actual_background_and_caption_accept_share_one_release_gesture() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	assert_true(caption.reproject_retained_captions(["Older.","Previous."]))
	await _settle()
	var projection: Dictionary = caption.get_caption_projection()
	assert_eq(projection.visible_leaf_rects.size(),3)
	var current := _root_caption_point(Vector2(640,200))
	_parse_accept_mouse(current,true)
	Input.flush_buffered_events()
	assert_true(caption.accept_input.is_processing())
	assert_eq(_finished,0,"pointer-down waits for release inside the current caption")
	var jitter := InputEventMouseMotion.new()
	jitter.position = current + Vector2(3,2)
	jitter.global_position = jitter.position
	jitter.relative = Vector2(3,2)
	jitter.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(jitter)
	_parse_accept_mouse(jitter.position,false)
	await _settle()
	assert_false(caption.accept_input.is_processing())
	assert_eq(_finished,1,"a physical click with small inside jitter finishes the current reveal once")
	assert_eq(runtime.current_event_idx,0,"the same click and release cannot also advance")
	_parse_accept_mouse(current,true,true)
	_parse_accept_mouse(current,false)
	await _settle()
	assert_eq(runtime.current_event_idx,0,"the double-click second contact cannot advance")
	_parse_accept_mouse(current,true)
	_parse_accept_mouse(_root_caption_point(Vector2(640,700)),false)
	await _settle()
	assert_eq(runtime.current_event_idx,0,"release on the transport region cancels the background contact")
	_parse_accept_mouse(current,true)
	_parse_accept_mouse(current,false)
	await _settle()
	assert_eq(runtime.current_event_idx,1,"a later fresh click advances once")
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)
	assert_eq(caption.caption_text.get_parsed_text(),"Following.")

func test_actual_enter_and_same_frame_unrelated_packets_issue_one_accept() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var accepts: Array[int] = []
	runtime.Inputs.dialogic_action.connect(func(): accepts.append(runtime.current_event_idx))
	_parse_accept_key(true)
	_parse_accept_key(true,false,KEY_A)
	_parse_accept_key(false,false,KEY_A)
	_parse_accept_key(false)
	await _settle()
	assert_eq(accepts.size(),1,"unrelated key packets and Enter release cannot reuse global just-pressed state")
	assert_eq(_finished,1)
	assert_eq(runtime.current_event_idx,0)
	_parse_accept_key(true)
	_parse_accept_key(false)
	await _settle()
	assert_eq(accepts.size(),2,"release followed by a later fresh press re-arms Accept")
	assert_eq(runtime.current_event_idx,1)
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)

func test_actual_accept_waits_for_all_held_contacts_to_release() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var accepts: Array[int] = []
	runtime.Inputs.dialogic_action.connect(func(): accepts.append(runtime.current_event_idx))
	var current := _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_accept_key(true)
	await _settle()
	_parse_accept_key(true,true)
	_parse_accept_key(true)
	_parse_accept_mouse(current,true)
	await _settle()
	assert_eq(accepts.size(),1,"echo, repeated held press, and simultaneous mouse contact cannot issue a second Accept")
	assert_eq(_finished,1)
	assert_eq(runtime.current_event_idx,0)
	_parse_accept_key(false)
	await _settle()
	_parse_accept_key(true)
	_parse_accept_key(false)
	_parse_accept_mouse(current,false)
	await _settle()
	assert_eq(accepts.size(),1,"releasing only one device does not re-arm while another contact remains held")
	_parse_accept_key(true)
	_parse_accept_key(false)
	await _settle()
	assert_eq(accepts.size(),2)
	assert_eq(runtime.current_event_idx,1)
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)

func test_actual_current_short_tap_accepts_but_drag_only_scrolls() -> void:
	if not await _mount_root_accept_fixture("A long current caption supports both touch reading and a deliberate short tap. ".repeat(100)+"\nFollowing."): return
	Input.emulate_mouse_from_touch = true
	var accepts: Array[int] = []
	runtime.Inputs.dialogic_action.connect(func(): accepts.append(runtime.current_event_idx))
	var current := _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_caption_touch(current,true)
	_parse_caption_touch(current,false,true)
	await _settle()
	assert_eq(accepts.size(),0,"a canceled touch cannot accept")
	_parse_caption_touch(current,true)
	await _settle()
	assert_eq(accepts.size(),0,"touch-down alone waits for tap-versus-drag resolution")
	_parse_caption_touch(current,false)
	await _settle()
	assert_eq(accepts.size(),1,"a short current-caption tap, including native mouse emulation, accepts once")
	assert_eq(_finished,1)
	assert_eq(runtime.current_event_idx,0)
	_parse_caption_touch(current,true,false,true)
	_parse_caption_touch(current,false)
	await _settle()
	assert_eq(accepts.size(),1,"the double-tap second contact cannot advance")
	var scroll_before: float = caption.get_scroll_bar().value
	_parse_caption_touch(current,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = current - Vector2(0,64)
	drag.relative = Vector2(0,-64)
	Input.parse_input_event(drag)
	_parse_caption_touch(drag.position,false)
	await _settle()
	assert_gt(caption.get_scroll_bar().value,scroll_before)
	assert_eq(accepts.size(),1,"drag release and its emulated mouse events cannot advance a completed caption")
	assert_eq(runtime.current_event_idx,0)
	current = _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_caption_touch(current,true)
	_parse_caption_touch(current,false)
	await _settle()
	assert_eq(accepts.size(),2,"a fresh short tap after the drag advances once")
	assert_eq(runtime.current_event_idx,1)
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)
	current = _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_caption_touch(current,true)
	Input.flush_buffered_events()
	runtime.start_timeline(_timeline("Replacement.\nGuard."))
	await _settle()
	var replacement := _stack_invariants()
	_parse_caption_touch(current,false)
	await _settle()
	assert_eq(accepts.size(),2,"a contact begun on the previous caption cannot accept its replacement")
	assert_eq(_stack_invariants(),replacement)
	assert_eq(caption.caption_text.get_parsed_text(),"Replacement.")

func _parse_accept_joypad(pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = JOY_BUTTON_A
	event.pressed = pressed
	Input.parse_input_event(event)

func test_actual_joypad_accept_refuses_paused_or_held_contact_then_rearms() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var accepts: Array[int] = []
	runtime.Inputs.dialogic_action.connect(func(): accepts.append(runtime.current_event_idx))
	runtime.paused = true
	_parse_accept_joypad(true)
	await _settle()
	assert_eq(accepts.size(),0,"a real joypad event cannot accept while its owner is paused")
	runtime.paused = false
	_parse_accept_joypad(true)
	await _settle()
	assert_eq(accepts.size(),0,"resuming with the same held contact does not accept")
	_parse_accept_joypad(false)
	await _settle()
	_parse_accept_joypad(true)
	await _settle()
	assert_eq(accepts.size(),1,"a fresh joypad A press finishes the reveal")
	assert_eq(_finished,1)
	assert_eq(runtime.current_event_idx,0)
	_parse_accept_joypad(true)
	await _settle()
	assert_eq(accepts.size(),1,"a repeated held joypad packet does not advance")
	_parse_accept_joypad(false)
	await _settle()
	_parse_accept_joypad(true)
	_parse_accept_joypad(false)
	await _settle()
	assert_eq(accepts.size(),2)
	assert_eq(runtime.current_event_idx,1)
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)

func test_actual_focused_gui_button_gets_first_refusal_before_caption_accept() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var button := Button.new()
	button.text = "Fixture GUI action"
	button.position = Vector2(64,128)
	button.size = Vector2(240,64)
	caption.canvas.add_child(button)
	var presses: Array[bool] = []
	button.pressed.connect(func(): presses.append(true))
	button.grab_focus()
	await _settle()
	assert_true(button.has_focus())
	var before := _stack_invariants()
	_parse_accept_key(true)
	_parse_accept_key(false)
	await _settle()
	assert_eq(presses.size(),1,"the real focused native button receives its normal Enter activation")
	assert_eq(_stack_invariants(),before,"a GUI-consumed Accept never reaches the narrative owner")
	caption.caption_text.grab_focus()
	_parse_accept_key(true)
	_parse_accept_key(false)
	await _settle()
	assert_eq(presses.size(),1)
	assert_eq(_finished,1,"fresh Accept works after returning focus to the caption")
	assert_eq(runtime.current_event_idx,0)

func test_actual_accept_held_before_policy_mount_and_simulated_focus_return_requires_release() -> void:
	# The real key event predates policy mounting. With no active timeline, pause
	# the isolated owner and remove GUT GUI focus while establishing that contact.
	var focus_owner := get_tree().root.gui_get_focus_owner()
	if focus_owner != null: focus_owner.release_focus()
	runtime.paused = true
	_parse_accept_key(true)
	# parse_input_event can queue under accumulated/agile input. Deliver the actual
	# packet before mounting, so bind() observes a held action rather than a queue.
	Input.flush_buffered_events()
	runtime.paused = false
	assert_true(Input.is_action_pressed("dialogic_default_action"))
	if not await _mount_root_accept_fixture("Current.\nFollowing."):
		_parse_accept_key(false)
		return
	assert_true(Input.is_action_pressed("dialogic_default_action"),"the pre-mount physical packet remains held after policy binding")
	_parse_accept_key(true,true)
	_parse_accept_key(true)
	await _settle()
	assert_eq(_finished,0,"a contact already held when the policy mounts cannot accept")
	assert_eq(runtime.current_event_idx,0)
	_parse_accept_key(false)
	await _settle()
	_parse_accept_key(true)
	await _settle()
	assert_eq(_finished,1,"release and a fresh press activate the mounted policy")
	var policies := get_tree().get_nodes_in_group("dialogic_input_policy")
	assert_eq(policies.size(),1)
	if policies.size() != 1:
		_parse_accept_key(false)
		return
	# Engine notifications simulate the focus lifecycle; this is not an OS-window
	# focus acceptance claim. The held/repeat/release packets remain real Input events.
	policies[0].notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	policies[0].notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_parse_accept_key(true,true)
	_parse_accept_key(true)
	await _settle()
	assert_eq(_finished,1)
	assert_eq(runtime.current_event_idx,0,"focus return cannot turn the held contact into a fresh Accept")
	_parse_accept_key(false)
	await _settle()
	_parse_accept_key(true)
	_parse_accept_key(false)
	await _settle()
	assert_eq(runtime.current_event_idx,1,"a genuinely fresh post-focus contact advances once")
	assert_eq(_finished,1)
	assert_true(caption.caption_text.revealing)

func _parse_caption_shoulder(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)

func test_actual_controller_shoulders_page_shared_caption_without_narrative_changes() -> void:
	# Shoulder bindings are this implementation's choice for controller paging.
	if not await _mount_root_accept_fixture("The long current caption remains a single native reveal while reading. ".repeat(100)): return
	var bar: VScrollBar = caption.get_scroll_bar()
	assert_true(bar.visible)
	bar.value = 0
	var before := _stack_invariants()
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	await _settle()
	assert_eq(bar.value,bar.page,"right shoulder moves one shared viewport page")
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	await _settle()
	assert_eq(bar.value,bar.page,"repeated held shoulder packets cannot page again")
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,bar.page * 2,"a released and freshly pressed shoulder re-arms paging")
	_parse_caption_shoulder(JOY_BUTTON_LEFT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_LEFT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,bar.page,"left shoulder moves one page back")
	var limit := bar.max_value - bar.page
	bar.value = limit - 5
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,limit,"paging clamps at the end of the shared document")
	bar.value = 5
	_parse_caption_shoulder(JOY_BUTTON_LEFT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_LEFT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,0.0,"paging clamps at the start")
	assert_eq(_stack_invariants(),before,"controller reading changes no reveal, completion, history, or event state")
	bar.value = 80
	runtime.paused = true
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	await _settle()
	assert_eq(bar.value,80.0,"a shoulder pressed while paused cannot page")
	runtime.paused = false
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	await _settle()
	assert_eq(bar.value,80.0,"resuming does not reinterpret the held shoulder as a fresh page request")
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,80.0 + bar.page,"release and a fresh post-resume shoulder press re-arm paging")
	assert_eq(_stack_invariants(),before)
	var button := Button.new()
	button.position = Vector2(32,128)
	button.size = Vector2(200,64)
	caption.canvas.add_child(button)
	button.grab_focus()
	bar.value = 80
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,80.0,"another focused GUI control owns input before caption paging")
	assert_eq(_stack_invariants(),before)
	caption.caption_text.grab_focus()
	caption.caption_text.hide()
	await _settle()
	var hidden_value := bar.value
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,hidden_value,"hidden captions do not page")
	assert_eq(_stack_invariants(),before)
	caption.caption_text.show()
	caption.caption_text.set_process(false)
	runtime.start_timeline(_timeline("Short caption."))
	await _settle()
	assert_false(bar.visible)
	before = _stack_invariants()
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
	_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
	await _settle()
	assert_eq(bar.value,0.0,"a fitting caption has no controller scroll")
	assert_eq(_stack_invariants(),before)

func test_actual_scroll_gestures_cancel_armed_pointer_accept_before_inside_release() -> void:
	var long_copy := "A long current caption remains under the pointer throughout shared scrolling. ".repeat(100)
	if not await _mount_root_accept_fixture(long_copy): return
	for mode: String in ["wheel","pan","page","shoulder"]:
		if mode != "wheel":
			runtime.start_timeline(_timeline(long_copy + "\nGuard."))
			await _settle()
		caption.caption_text.grab_focus()
		var bar: VScrollBar = caption.get_scroll_bar()
		bar.value = 0
		await _settle()
		# Every TextEvent starts its own skip-delay timer, including later loop
		# fixtures. Keep Accept live so that a leaked release cannot pass silently.
		runtime.Inputs.input_block_timer.stop()
		assert_false(runtime.Inputs.is_input_blocked(),mode + " fixture permits native Accept")
		assert_true(caption.caption_text.revealing,mode + " fixture starts with an unfinished reveal")
		var before := _stack_invariants()
		var logical: Vector2 = caption.get_caption_projection().caption_visible_rect.get_center()
		var point := _root_caption_point(logical)
		_parse_accept_mouse(point,true)
		Input.flush_buffered_events()
		assert_eq(_stack_invariants(),before,"mouse-down only arms a candidate before " + mode)
		match mode:
			"wheel":
				for pressed: bool in [true,false]:
					var wheel := InputEventMouseButton.new()
					wheel.position = point
					wheel.global_position = point
					wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
					wheel.button_mask = MOUSE_BUTTON_MASK_LEFT
					wheel.pressed = pressed
					Input.parse_input_event(wheel)
			"pan":
				var pan := InputEventPanGesture.new()
				pan.position = point
				pan.delta = Vector2(0,3)
				Input.parse_input_event(pan)
			"page":
				_parse_accept_key(true,false,KEY_PAGEDOWN)
				_parse_accept_key(false,false,KEY_PAGEDOWN)
			"shoulder":
				_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,true)
				_parse_caption_shoulder(JOY_BUTTON_RIGHT_SHOULDER,false)
		await _settle()
		if mode == "wheel":
			assert_eq(bar.value,0.0,"wheel at the only available window still cancels pointer Accept")
		else:
			assert_gt(bar.value,0.0,mode + " performs actual shared scrolling while the pointer is held")
		assert_true(caption.get_caption_projection().caption_visible_rect.has_point(logical),"release remains inside the same current leaf after " + mode)
		_parse_accept_mouse(point,false)
		await _settle()
		assert_eq(_stack_invariants(),before,mode + " cancels pointer Accept instead of finishing or advancing on release")
		_parse_accept_mouse(point,true)
		_parse_accept_mouse(point,false)
		await _settle()
		assert_eq(_finished,int(before.finished) + 1,mode + " permits a later fresh non-scrolling click to finish once")
		assert_eq(runtime.current_event_idx,before.event)
		assert_eq(_history(),before.history)

func _replace_caption_display_source(source_name: String, replacement: Node) -> void:
	var original := get_tree().root.get_node(source_name)
	_caption_display_sources.append({"original":original,"index":original.get_index(),"replacement":replacement})
	get_tree().root.remove_child(original)
	replacement.name = source_name
	get_tree().root.add_child(replacement)

func test_real_profile_font_style_preserves_live_caption_and_retires_old_pointer_contact() -> void:
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"caption-font-style-fixture", preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(profile.initialize(storage).get("ok", false))
	var localization: Node = preload("res://autoload/LocalizationManager.gd").new()
	assert_true(localization.initialize(profile).get("ok", false))
	_replace_caption_display_source("ProfileManager", profile)
	_replace_caption_display_source("LocalizationManager", localization)
	if not await _mount_root_accept_fixture("This live caption keeps its native reveal position while its font changes."): return
	assert_true(caption.reproject_retained_captions(["Older caption.", "Previous caption."]))
	await _settle()
	var native: Node = caption.caption_text
	var before := _stack_invariants()
	var point := _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_accept_mouse(point, true)
	Input.flush_buffered_events()
	for style: String in ["readable", "pixel"]:
		assert_true(localization.set_font_style(style).get("ok", false))
		await _settle()
		var projection: Dictionary = caption.get_caption_projection()
		assert_eq(projection.font_style, style)
		assert_eq(projection.font_size, 25 if style == "readable" else 30)
		assert_same(native.get_theme_font("normal_font"), preload("res://scripts/ui/UiTypography.gd").story_font("en", 125, style))
		assert_same(caption.caption_text, native)
		assert_true(native.has_focus())
		assert_eq(projection.retained_captions, ["Older caption.", "Previous caption."])
		assert_eq(_stack_invariants(), before, "font changes cannot reveal, advance or rewrite history")
	_parse_accept_mouse(point, false)
	await _settle()
	assert_eq(_stack_invariants(), before, "reflow retires the old click rather than accepting its release")
	point = _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_accept_mouse(point, true)
	_parse_accept_mouse(point, false)
	await _settle()
	assert_eq(_finished, int(before.finished)+1, "a fresh contact still completes the current reveal once")
	assert_eq(runtime.current_event_idx, before.event)
	assert_eq(_history(), before.history)

func test_real_profile_large_targets_resize_current_caption_without_accepting_held_click() -> void:
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"caption-target-fixture",preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(profile.initialize(storage).get("ok",false))
	_replace_caption_display_source("ProfileManager",profile)
	_replace_caption_display_source("LocalizationManager",CaptionFixtureLocale.new())
	if not await _mount_root_accept_fixture("Short caption."): return
	var before := _stack_invariants()
	var native: Node = caption.caption_text
	var ordinary_rect: Rect2 = caption.get_caption_projection().caption_rect
	assert_gte(ordinary_rect.size.y,48.0)
	var point := _root_caption_point(ordinary_rect.get_center())
	_parse_accept_mouse(point,true)
	Input.flush_buffered_events()
	assert_true(profile.set_preferences({&"preferences.accessibility.large_targets":true}).get("ok",false))
	await _settle()
	var projection: Dictionary = caption.get_caption_projection()
	assert_true(projection.get("large_targets",false))
	assert_gte(projection.caption_visible_rect.size.y,64.0,"a short live caption is a full Large Target")
	assert_gte(projection.caption_visible_rect.size.x,64.0)
	assert_false(profile.set_preferences({&"preferences.accessibility.large_targets":"true"}).get("ok",false))
	await _settle()
	assert_eq(caption.get_caption_projection(),projection,"malformed preference is refused without changing the live target")
	assert_eq(_stack_invariants(),before)
	assert_eq(caption.caption_text,native)
	assert_true(native.has_focus())
	_parse_accept_mouse(point,false)
	await _settle()
	assert_eq(_stack_invariants(),before,"resizing cancels the old pointer candidate even if release stays inside")
	assert_true(profile.set_preferences({&"preferences.accessibility.large_targets":false}).get("ok",false))
	await _settle()
	assert_eq(caption.get_caption_projection().caption_rect,ordinary_rect,"turning off Large Targets restores ordinary geometry")
	assert_eq(_stack_invariants(),before)
	_parse_accept_mouse(point,true)
	_parse_accept_mouse(point,false)
	await _settle()
	assert_eq(_finished,int(before.finished)+1,"a fresh click still finishes exactly once")
	assert_eq(runtime.current_event_idx,before.event)
	assert_eq(_history(),before.history)

func test_large_target_overflow_scrollbar_keeps_reading_position_and_minimum_hit_geometry() -> void:
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"caption-overflow-target-fixture",preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(profile.initialize(storage).get("ok",false))
	assert_true(profile.set_preferences({&"preferences.accessibility.large_targets":true}).get("ok",false))
	_replace_caption_display_source("ProfileManager",profile)
	_replace_caption_display_source("LocalizationManager",CaptionFixtureLocale.new())
	if not _mount(): return
	runtime.start(_timeline("Overflow keeps its real native reveal and scroll owner. ".repeat(100)))
	await _settle()
	runtime.paused = true
	var before := _stack_invariants()
	var bar: VScrollBar = caption.get_scroll_bar()
	assert_true(caption.get_caption_projection().get("large_targets",false),"the saved setting applies during initial mount")
	assert_gte(bar.size.x,64.0)
	bar.value = 100
	for enabled: bool in [true,false,true]:
		assert_true(profile.set_preferences({&"preferences.accessibility.large_targets":enabled}).get("ok",false))
		for locale: String in ["en","zh-CN","zh-HK"]:
			_bind_caption_fixture_locale(locale)
			for percent: int in [100,125,150]:
				assert_true(caption.configure_presentation(locale,percent,"AfterHours",false,"standard",enabled))
				await _settle()
				var minimum := 64.0 if enabled else 48.0
				assert_true(bar.visible)
				assert_gte(bar.size.x,minimum,"the actual native scrollbar is wide enough to operate")
				assert_gte(bar.get_theme_stylebox(&"grabber").get_minimum_size().y,minimum,"short thumbs retain the required hit height")
				assert_eq(bar.value,100.0,"target and font changes preserve feasible manual scroll")
				assert_eq(caption.get_caption_projection().get("large_targets",false),enabled)
				assert_eq(_stack_invariants(),before)

func test_native_scrollbar_wide_hit_area_pages_and_drags_without_accepting_caption() -> void:
	if not await _mount_root_accept_fixture("Real scrollbar pointer target fixture. ".repeat(100)): return
	for enabled: bool in [false,true]:
		assert_true(caption.configure_presentation("en",100,"AfterHours",false,"standard",enabled))
		await _settle()
		var bar: VScrollBar = caption.get_scroll_bar()
		bar.value = 0
		await _settle()
		var before := _stack_invariants()
		var rect := bar.get_global_rect()
		# The left edge belongs to the native control but lies outside the narrow ink.
		var point := _root_caption_point(rect.position + Vector2(2,rect.size.y - 24))
		_parse_accept_mouse(point,true)
		_parse_accept_mouse(point,false)
		await _settle()
		assert_gt(bar.value,0.0,"the expanded native track edge performs page scrolling")
		assert_eq(_stack_invariants(),before)
		bar.value = 0
		await _settle()
		point = _root_caption_point(rect.position + Vector2(2,24))
		_parse_accept_mouse(point,true)
		Input.flush_buffered_events()
		var drag := InputEventMouseMotion.new()
		drag.position = point + Vector2(0,50)
		drag.global_position = drag.position
		drag.relative = Vector2(0,50)
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(drag)
		_parse_accept_mouse(drag.position,false)
		await _settle()
		assert_gt(bar.value,0.0,"the expanded short-thumb edge remains draggable")
		assert_eq(_stack_invariants(),before)

func test_real_profile_material_preferences_preserve_native_reading_and_pending_click() -> void:
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"caption-profile-fixture",preload("res://tests/support/FakeFileOps.gd").new())
	var initialized: Dictionary = profile.initialize(storage)
	assert_true(initialized.get("ok",false),str(initialized))
	_replace_caption_display_source("ProfileManager",profile)
	_replace_caption_display_source("LocalizationManager",CaptionFixtureLocale.new())
	if not await _mount_root_accept_fixture("Live material preferences preserve this native caption and its reading position. ".repeat(100)): return
	assert_true(caption.configure_presentation("en",125,"AfterHours"))
	assert_true(caption.reproject_retained_captions(["Older fixture.","Previous fixture."]))
	await _settle()
	var native: DialogicNode_DialogText = caption.caption_text
	var bar: VScrollBar = caption.get_scroll_bar()
	bar.value = 100
	native.grab_focus()
	var baseline: Dictionary = {}
	for role: StringName in [&"field",&"deep",&"current",&"text",&"rule",&"focus_outer",&"focus_inner"]:
		baseline[role] = caption.canvas.theme.get_color(role,&"WitnessedCaption")
	var before := _stack_invariants()
	var point := _root_caption_point(caption.get_caption_projection().caption_visible_rect.get_center())
	_parse_accept_mouse(point,true)
	Input.flush_buffered_events()
	# Literal role subset from SettingsPaletteRegistry at26de279be5f6490ff453db359b1964ec10596962.
	# No runtime dependency on the separate Settings worktree or its registry.
	var high_roles := {&"field":Color("0b1018"),&"deep":Color("080b10"),&"current":Color("24212d"),
		&"text":Color("f6efdc"),&"rule":Color("98a7ae"),&"focus_outer":Color("f6efdc")}
	for tuple: Array in [["standard","standard","d0b977"],["protan","protan","e0c187"],
			["deutan","deutan","d9c585"],["tritan","tritan","e3b6ac"]]:
		var changed: Dictionary = profile.set_preferences({&"preferences.accessibility.high_contrast":true,
			&"preferences.accessibility.colour_differentiation":tuple[0]})
		assert_true(changed.get("ok",false),str(changed))
		await _settle()
		var projection: Dictionary = caption.get_caption_projection()
		assert_eq(projection.get("high_contrast",false),true)
		assert_eq(projection.get("colour_preset","standard"),tuple[1])
		assert_eq(projection.palette,"AfterHours")
		assert_eq(projection.text_percent,125,"material changes preserve the real profile's text metrics")
		for role: StringName in high_roles:
			assert_eq(caption.canvas.theme.get_color(role,&"WitnessedCaption"),high_roles[role],str(role))
		assert_eq(caption.canvas.theme.get_color(&"focus_inner",&"WitnessedCaption"),Color(tuple[2]))
		assert_eq(native.get_theme_color(&"default_color"),Color.WHITE,"movie-caption ink remains white across palette presets")
		assert_eq(_stack_invariants(),before)
		assert_eq(bar.value,100.0)
		assert_true(native.has_focus())
		assert_eq(caption.caption_text,native)
	var reset: Dictionary = profile.set_preferences({&"preferences.accessibility.high_contrast":false,
		&"preferences.accessibility.colour_differentiation":"standard"})
	assert_true(reset.get("ok",false))
	await _settle()
	for role: StringName in baseline:
		assert_eq(caption.canvas.theme.get_color(role,&"WitnessedCaption"),baseline[role],"Standard material parity: " + str(role))
	assert_eq(_stack_invariants(),before)
	assert_eq(bar.value,100.0)
	assert_true(native.has_focus())
	_parse_accept_mouse(point,false)
	await _settle()
	assert_eq(_finished,int(before.finished) + 1,"material publication preserves the armed click, which still finishes once on release")
	assert_eq(runtime.current_event_idx,before.event)
	assert_eq(_history(),before.history)

func test_real_profile_target_resize_cancels_held_native_thumb_drag_until_fresh_contact() -> void:
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"caption-held-thumb-fixture",preload("res://tests/support/FakeFileOps.gd").new())
	assert_true(profile.initialize(storage).get("ok",false))
	_replace_caption_display_source("ProfileManager",profile)
	_replace_caption_display_source("LocalizationManager",CaptionFixtureLocale.new())
	if not await _mount_root_accept_fixture("A real native scrollbar keeps reading separate from narrative completion. ".repeat(100)): return
	var bar: VScrollBar = caption.get_scroll_bar()
	assert_true(bar.visible)
	bar.value = 0
	await _settle()
	var before := _stack_invariants()
	var point := _root_caption_point(bar.get_global_rect().position + Vector2(2,24))
	_parse_accept_mouse(point,true)
	Input.flush_buffered_events()
	var motion := InputEventMouseMotion.new()
	motion.position = point + Vector2(0,12)
	motion.global_position = motion.position
	motion.relative = Vector2(0,12)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await _settle()
	assert_gt(bar.value,0.0,"real held motion proves the native thumb drag is armed before resize")
	var retained_scroll := bar.value
	assert_true(profile.set_preferences({&"preferences.accessibility.large_targets":true}).get("ok",false))
	await _settle()
	assert_true(caption.get_caption_projection().large_targets)
	assert_gte(bar.size.x,64.0)
	assert_eq(bar.value,retained_scroll,"metric publication preserves the feasible reading position")
	motion = InputEventMouseMotion.new()
	motion.position = point + Vector2(0,24)
	motion.global_position = motion.position
	motion.relative = Vector2(0,12)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await _settle()
	assert_eq(bar.value,retained_scroll,"held motion cannot continue a native thumb drag after its geometry changes")
	_parse_accept_mouse(motion.position,false)
	await _settle()
	assert_eq(_stack_invariants(),before)
	bar.value = 0
	await _settle()
	point = _root_caption_point(bar.get_global_rect().position + Vector2(2,24))
	_parse_accept_mouse(point,true)
	Input.flush_buffered_events()
	motion = InputEventMouseMotion.new()
	motion.position = point + Vector2(0,50)
	motion.global_position = motion.position
	motion.relative = Vector2(0,50)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	_parse_accept_mouse(motion.position,false)
	await _settle()
	assert_gt(bar.value,0.0,"a released and fresh native thumb drag works with the new target size")
	assert_eq(_stack_invariants(),before)


func _parse_review_wheel(button: MouseButton, factor: float = 1.0) -> void:
	var point := _root_caption_point(Vector2(640, 200))
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = button
		event.factor = factor
		event.pressed = pressed
		Input.parse_input_event(event)

func test_review_wheel_moves_exactly_one_three_caption_window_and_clamps_without_story_changes() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo.\nThree.\nFour.\nFive still revealing."): return
	for step: int in 4: await _next_caption()
	var native: Node = caption.caption_text
	var before := _stack_invariants()
	var generation: int = native.get_reveal_generation()
	assert_eq(caption.get_caption_projection().caption_window, ["Three.", "Four.", "Five still revealing."])
	for expected: Array in [["Two.", "Three.", "Four."], ["One.", "Two.", "Three."], ["One.", "Two.", "Three."]]:
		_parse_review_wheel(MOUSE_BUTTON_WHEEL_DOWN, 4.0)
		await _settle()
		assert_eq(caption.get_caption_projection().caption_window, expected)
		assert_eq(caption.get_caption_projection().leaf_rects.size(), 3)
		assert_eq(_stack_invariants(), before)
		assert_eq(native.get_reveal_generation(), generation)
		assert_false(native.visible, "native partially revealed current is absent from old windows")
		assert_false(caption.call("_automatic_line_admitted"))
		assert_false(caption.call("_transport_admitted"))
	for expected: Array in [["Two.", "Three.", "Four."], ["Three.", "Four.", "Five still revealing."], ["Three.", "Four.", "Five still revealing."]]:
		_parse_review_wheel(MOUSE_BUTTON_WHEEL_UP)
		await _settle()
		caption.caption_text.set_process(false)
		assert_eq(caption.get_caption_projection().caption_window, expected)
		assert_eq(runtime.current_event_idx, before.event)
		assert_eq(_history(), before.history)
	assert_eq(caption.get_caption_projection().review_offset, 0)
	assert_true(native.visible)
	assert_eq(caption.caption_text, native)
	assert_eq(_finished, before.finished)

func test_review_background_click_returns_live_before_a_fresh_click_reveals() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo.\nThree.\nFour."): return
	for step: int in 3: await _next_caption()
	_parse_review_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _settle()
	assert_eq(caption.get_caption_projection().caption_window, ["One.", "Two.", "Three."])
	var before := _stack_invariants()
	var point := _root_caption_point(Vector2(640, 200))
	_parse_accept_mouse(point, true)
	_parse_accept_mouse(point, false)
	Input.flush_buffered_events()
	caption.caption_text.set_process(false)
	assert_eq(caption.get_caption_projection().review_offset, 0)
	assert_eq(_stack_invariants(), before, "returning to live is not narrative Accept")
	await _settle()
	runtime.Inputs.input_block_timer.stop()
	_parse_accept_mouse(point, true)
	_parse_accept_mouse(point, false)
	await _settle()
	assert_false(caption.caption_text.revealing)
	assert_eq(runtime.current_event_idx, before.event)
	assert_eq(_finished, before.finished + 1)

func test_review_reset_and_reprojection_restore_the_live_caption() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo.\nThree.\nFour."): return
	for step: int in 3: await _next_caption()
	_parse_review_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _settle()
	assert_eq(caption.get_caption_projection().review_offset, 1)
	var before := _stack_invariants()
	assert_true(caption.reproject_retained_captions(["Older supplied copy.", "Previous supplied copy."]))
	caption.caption_text.set_process(false)
	await _settle()
	assert_eq(caption.get_caption_projection().review_offset, 0)
	assert_true(caption.caption_text.visible)
	assert_eq(_stack_invariants(), before)
	_parse_review_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _settle()
	assert_eq(caption.get_caption_projection().review_offset, 0, "reprojection replaces transient history")

func test_background_tap_cancellation_and_other_buttons_never_advance() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var point := _root_caption_point(Vector2(640, 200))
	var button := Button.new()
	button.position = Vector2(620, 180)
	button.size = Vector2(120, 60)
	button.text = "Fixture control"
	caption.canvas.add_child(button)
	var activations: Array[int] = []
	button.pressed.connect(func(): activations.append(1))
	var before := _stack_invariants()
	_parse_accept_mouse(point, true)
	_parse_accept_mouse(point, false)
	await _settle()
	assert_eq(activations.size(), 1)
	assert_eq(_stack_invariants(), before)
	button.hide()
	_parse_caption_touch(point, true)
	_parse_caption_touch(point, false, true)
	await _settle()
	assert_eq(_stack_invariants(), before, "cancelled background touch cannot accept")
	_parse_caption_touch(point, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = point + Vector2(0, 30)
	drag.relative = Vector2(0, 30)
	Input.parse_input_event(drag)
	_parse_caption_touch(drag.position, false)
	await _settle()
	assert_eq(_stack_invariants(), before, "background drag cannot become a tap")
	_parse_caption_touch(point, true)
	_parse_caption_touch(point, false)
	await _settle()
	assert_eq(_finished, before.finished + 1)
	assert_eq(runtime.current_event_idx, before.event)


func test_review_pauses_real_pending_text_effect_and_never_replays_speech() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	var effects: Array[String] = []
	runtime.text_signal.connect(func(argument: String): effects.append(argument))
	runtime.start(_timeline("One.\nTwo.\nThree.\n[signal=entered][pause=0.3!][signal=resumed]Live text."))
	await _settle()
	for step: int in 3: await _next_caption()
	for frame: int in 40:
		if effects == ["entered"]: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects, ["entered"])
	assert_false(caption.caption_text.revealing, "the native pause coroutine is pending")
	var speech_count: int = fixture.speech.requests.size()
	assert_false(fixture.speech.active_source.is_empty())
	caption.call("_set_review_offset", 1)
	await _settle()
	var before := _stack_invariants()
	assert_eq(caption.get_caption_projection().caption_window, ["One.", "Two.", "Three."])
	await get_tree().create_timer(0.5).timeout
	assert_eq(_stack_invariants(), before, "review freezes a running effect, not only a test-disabled typewriter")
	assert_eq(effects, ["entered"])
	assert_true(fixture.speech.active_source.is_empty())
	caption.call("_set_review_offset", 0)
	await _settle()
	assert_eq(fixture.speech.requests.size(), speech_count, "return does not speak the current publication again")
	for frame: int in 80:
		if effects == ["entered", "resumed"]: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects, ["entered", "resumed"], "only the original pending effect resumes")
	assert_eq(runtime.current_event_idx, before.event)
	assert_eq(_history(), before.history)

func test_background_mixed_control_edges_and_review_pause_do_not_accept() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo.\nThree.\nFour."): return
	var button := Button.new()
	button.position = Vector2(645, 180)
	button.size = Vector2(100, 60)
	button.text = "Control"
	caption.canvas.add_child(button)
	var outside := _root_caption_point(Vector2(642, 200))
	var inside := _root_caption_point(Vector2(647, 200))
	var before := _stack_invariants()
	for touch: bool in [false, true]:
		if touch:
			_parse_caption_touch(outside, true)
			_parse_caption_touch(inside, false)
			_parse_caption_touch(inside, true)
			_parse_caption_touch(outside, false)
		else:
			_parse_accept_mouse(outside, true)
			_parse_accept_mouse(inside, false)
			_parse_accept_mouse(inside, true)
			_parse_accept_mouse(outside, false)
		await _settle()
		assert_eq(_stack_invariants(), before, "crossing a five-pixel control edge never activates prose")
	button.hide()
	for step: int in 3: await _next_caption()
	_parse_review_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _settle()
	before = _stack_invariants()
	runtime.paused = true
	_parse_review_wheel(MOUSE_BUTTON_WHEEL_UP)
	_parse_accept_mouse(outside, true)
	_parse_accept_mouse(outside, false)
	await _settle()
	assert_eq(caption.get_caption_projection().review_offset, 1)
	assert_eq(_stack_invariants(), before, "runtime pause denies underlying review and background gestures")
	runtime.paused = false


func _caption_accessibility_action(target: Control = null) -> Callable:
	if target != null:
		assert_eq(target, caption.accept_input._focus_caption(), "Continue binds the real live/review target")
	assert_eq(caption.background_input._accept_input, caption.accept_input)
	return caption.background_input.capture_continue_action()

func test_assistive_caption_accept_completes_then_advances_without_reusing_callback() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var action := _caption_accessibility_action()
	action.call(null)
	action.call(null)
	await _settle()
	assert_eq(_finished, 1, "assistive activation finishes exactly the current reveal")
	assert_eq(runtime.current_event_idx, 0, "the same activation cannot also advance")
	runtime.Inputs.input_block_timer.stop()
	action.call(null)
	await _settle()
	assert_eq(runtime.current_event_idx, 0, "the consumed callback stays retired in later frames")
	_caption_accessibility_action().call(null)
	await _settle()
	assert_eq(runtime.current_event_idx, 1, "a fresh assistive action advances one native beat")
	assert_true(caption.caption_text.revealing, "the successor retains its own reveal")

func test_assistive_caption_callbacks_retire_on_hide_pause_and_same_text_replacement() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var hidden_action := _caption_accessibility_action()
	caption.caption_text.hide()
	caption.caption_text.show()
	# Showing resumes organic reveal; keep this input-lifetime fixture stationary.
	caption.caption_text.set_process(false)
	await _settle()
	hidden_action.call(null)
	assert_eq(_finished, 0, "hide/show cannot resurrect a retained action")
	var paused_action := _caption_accessibility_action()
	runtime.paused = true
	paused_action.call(null)
	runtime.paused = false
	caption.caption_text.set_process(false)
	await _settle()
	paused_action.call(null)
	assert_eq(_finished, 0, "Pause/resume cannot resurrect the source action")
	var replaced_action := _caption_accessibility_action()
	runtime.start_timeline(_timeline("Current.\nFollowing."))
	await _settle()
	runtime.Inputs.input_block_timer.stop()
	replaced_action.call(null)
	assert_true(caption.caption_text.revealing, "identical replacement text does not reuse reveal identity")
	_caption_accessibility_action().call(null)
	await _settle()
	assert_false(caption.caption_text.revealing, "the replacement gets a fresh admitted action")
	assert_eq(runtime.current_event_idx, 0)

func test_assistive_caption_accept_rejects_held_contacts_and_passive_leaves() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	assert_true(caption.reproject_retained_captions(["Older.", "Previous."]))
	await _settle()
	caption.accept_input.capture_accessibility_accept(caption.previous).call(null)
	assert_eq(_finished, 0, "a prior inspect-only leaf is not a Normal Accept target")
	# A held non-Accept contact is tracked by the shared input owner too.
	_parse_accept_key(true, false, KEY_A)
	await _settle()
	_caption_accessibility_action().call(null)
	assert_eq(_finished, 0, "assistive input cannot overlap a physical contact")
	_parse_accept_key(false, false, KEY_A)
	await _settle()
	_caption_accessibility_action().call(null)
	await _settle()
	assert_eq(_finished, 1, "neutral physical input permits a fresh assistive action")
	assert_eq(runtime.current_event_idx, 0)

func test_assistive_review_current_returns_to_live_caption_without_advancing() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo.\nThree.\nCurrent."): return
	for step: int in 3: await _next_caption()
	var finished_before := _finished
	var event_before: int = runtime.current_event_idx
	caption.call("_set_review_offset", 1)
	await _settle()
	assert_true(caption.review_current.visible)
	var action := _caption_accessibility_action(caption.review_current)
	action.call(null)
	assert_eq(_finished, finished_before, "the review action itself never finishes live text")
	# Return-to-live correctly resumes typing; exclude organic completion from
	# this stale-action test while leaving runtime input and callbacks active.
	caption.caption_text.set_process(false)
	await _settle()
	assert_false(caption.review_current.visible, "Normal Accept exits transient review first")
	assert_true(caption.caption_text.visible)
	assert_eq(_finished, finished_before, "returning to the live caption leaves its reveal unchanged")
	assert_eq(runtime.current_event_idx, event_before)
	action.call(null)
	await _settle()
	assert_eq(_finished, finished_before, "the former review target cannot accept the live caption")


func test_assistive_caption_action_retired_by_real_input_custody_roundtrip() -> void:
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var input_owner := get_node("/root/InputManager")
	var handle := {"generation": 1, "handle_id": "caption-assistive-custody",
		"holder": &"canonical-pause", "reason": &"universal_pause"}
	var before_suspend := _caption_accessibility_action()
	assert_true(input_owner.begin_suspend(handle).ok)
	var during_suspend := _caption_accessibility_action()
	before_suspend.call(null)
	during_suspend.call(null)
	assert_eq(_finished, 0, "foreign custody refuses both retained and current source callbacks")
	assert_true(input_owner.resume(handle).ok)
	await _settle()
	before_suspend.call(null)
	during_suspend.call(null)
	assert_eq(_finished, 0, "resuming custody does not resurrect either callback")
	_caption_accessibility_action().call(null)
	await _settle()
	assert_eq(_finished, 1)
	assert_eq(runtime.current_event_idx, 0)

func test_full_scrollback_reprojection_keeps_native_state_and_three_caption_window() -> void:
	if not _mount(): return
	runtime.start(_timeline("Current."))
	await _settle()
	caption.caption_text.finish_text()
	await _settle()
	var before := _stack_invariants()
	var speech_generation: int = caption._speech_generation
	var older: Array = ["One.", "Two.", "Three.", "Four."]
	assert_true(caption.reproject_retained_captions(older, true))
	await _settle()
	_assert_passive_stack(["Three.", "Four."])
	assert_eq(caption._speech_generation, speech_generation, "older-copy refresh does not cancel current speech")
	assert_eq(caption._scrollback, older)
	assert_eq(caption.get_caption_projection().caption_window, ["Three.", "Four.", "Current."])
	caption._set_review_offset(2)
	assert_eq(caption.get_caption_projection().caption_window, ["One.", "Two.", "Three."])
	assert_true(caption.reproject_retained_captions(older, true))
	await _settle()
	assert_eq(caption._review_offset, 0)
	assert_eq(caption._scrollback, older)
	assert_eq(_stack_invariants(), before)
	assert_true(caption.reproject_retained_captions([], true))
	assert_eq(caption._scrollback, [])
	assert_eq(caption.get_caption_projection().retained_captions, [])
	assert_eq(_stack_invariants(), before)

func test_continue_projection_uses_existing_surface_and_follows_source_admission() -> void:
	# Isolated tests skip startup; initialize real display owners with in-memory storage.
	var profile: Node = preload("res://autoload/ProfileManager.gd").new()
	var storage: RefCounted = preload("res://scripts/infrastructure/storage/JsonFileStorage.gd").new(
		"continue-projection-fixture", preload("res://tests/support/FakeFileOps.gd").new())
	_replace_caption_display_source("ProfileManager", profile)
	var profile_result: Dictionary = profile.initialize(storage)
	assert_true(profile_result.get("ok", false), "isolated Continue profile initializes")
	if not profile_result.get("ok", false): return
	var localization: Node = preload("res://autoload/LocalizationManager.gd").new()
	_replace_caption_display_source("LocalizationManager", localization)
	var localization_result: Dictionary = localization.initialize(profile)
	assert_true(localization_result.get("ok", false), "isolated Continue localization initializes")
	if not localization_result.get("ok", false): return
	assert_eq(localization.get_readiness(), &"ready")
	assert_true(localization.has_key("button.continue"))
	if not await _mount_root_accept_fixture("Current.\nFollowing."): return
	var surface: Control = caption.background_input
	assert_eq(surface.get_script().resource_path, "res://scripts/ui/witnessed/WitnessedAccessibleContinue.gd")
	var initial_label: String = surface._label
	assert_eq(initial_label, localization.t("button.continue"))
	assert_true(localization.set_locale("zh_CN").get("ok", false))
	surface._refresh_projection()
	assert_ne(surface._label, initial_label)
	assert_eq(surface._label, localization.t("button.continue"))
	assert_true(surface._available)
	assert_eq(caption.caption_text.focus_mode, Control.FOCUS_ALL, "text retains keyboard focus")
	caption._history_open = true
	surface._refresh_projection()
	assert_false(surface._available, "History blocks the same ordinary source")
	assert_false(surface._source_visible, "covered story surface withdraws Continue")
	var blocked: Callable = surface.capture_continue_action()
	blocked.call(null)
	assert_eq(_finished, 0)
	caption._history_open = false
	caption.accept_input.retire_input()
	await _settle()
	blocked.call(null)
	assert_eq(_finished, 0, "closing History does not resurrect its callback")
	assert_true(surface._available)
	surface.capture_continue_action().call(null)
	await _settle()
	assert_eq(_finished, 1)
	assert_eq(runtime.current_event_idx, 0)

func test_self_talk_review_holds_caption_and_returns_without_advancing() -> void:
	if not await _mount_root_accept_fixture("One.\nTwo still revealing."): return
	await _next_caption()
	var thoughts := [{"id":"a", "text":"One\nTwo\nThree\nFour"}]
	caption.self_talk.project(thoughts, 0)
	caption.self_talk.review_rows(-1)
	var before := _stack_invariants()
	assert_true(caption.self_talk.is_reviewing())
	assert_false(caption.caption_text.is_processing())
	assert_false(caption.call("_automatic_line_admitted"))
	assert_false(caption.call("_transport_admitted"))
	assert_false(caption.call("_before_normal_accept"), "first accept returns to live only")
	assert_false(caption.self_talk.is_reviewing())
	caption.caption_text.set_process(false)
	assert_eq(_stack_invariants(), before)
	assert_eq(caption.get_caption_projection().review_offset, 0, "thought review never changes caption cursor")

func test_self_talk_review_pauses_pending_effect_with_caption_visible() -> void:
	var fixture := await _mount_speech_fixture()
	if fixture.is_empty(): return
	var effects: Array[String] = []
	runtime.text_signal.connect(func(argument: String): effects.append(argument))
	runtime.start(_timeline("One.\nTwo.\nThree.\n[signal=entered][pause=0.3!][signal=resumed]Live text."))
	await _settle()
	for step: int in 3: await _next_caption()
	for frame: int in 40:
		if effects == ["entered"]: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects, ["entered"])
	var speech_count: int = fixture.speech.requests.size()
	caption.self_talk.project([{"id":"a", "text":"First\nSecond\nThird\nFourth"}], 0)
	caption.self_talk.review_rows(-1)
	await _settle()
	var before := _stack_invariants()
	assert_true(caption.caption_text.visible, "thought review retains the live caption on screen")
	assert_false(caption.caption_text.is_processing())
	assert_true(fixture.speech.active_source.is_empty())
	await get_tree().create_timer(0.5).timeout
	assert_eq(effects, ["entered"], "thought review holds the native pending effect")
	assert_eq(_stack_invariants(), before)
	caption.self_talk.return_to_live()
	await _settle()
	assert_eq(fixture.speech.requests.size(), speech_count, "review return never restarts speech")
	for frame: int in 80:
		if effects == ["entered", "resumed"]: break
		await get_tree().create_timer(0.01).timeout
	assert_eq(effects, ["entered", "resumed"])
	assert_eq(runtime.current_event_idx, before.event)
	assert_eq(_history(), before.history)

func test_dual_caption_pair_shares_native_reveal_and_keeps_current_pair_only() -> void:
	if not _mount(): return
	runtime.start(_timeline("Synthetic primary caption still revealing."))
	await _settle()
	caption.caption_text.set_process(false)
	var before := _history()
	caption.set("_dual_enabled", true)
	caption.set("_bilingual", {"text": caption.caption_text.get_parsed_text(), "content_locale":"en",
		"secondary_text":"這是長度不同的測試翻譯。", "secondary_locale":"zh_HK", "dual_enabled":true})
	assert_true(caption.reproject_retained_captions(["Older synthetic caption.", "Previous synthetic caption."]))
	caption.call("_layout_stack")
	caption.caption_text.visible_ratio = 0.5
	caption.call("_sync_secondary_reveal")
	assert_almost_eq(caption.secondary_caption.visible_ratio, caption.caption_text.visible_ratio, 0.001)
	assert_eq(caption.get_caption_projection().caption_window, [caption.caption_text.get_parsed_text()])
	assert_false(caption.older.visible)
	assert_false(caption.previous.visible)
	assert_true(caption.secondary_caption.visible)
	assert_eq(caption.secondary_caption.language, "zh-HK")
	assert_lte(caption.caption_text.position.y + caption.caption_text.size.y, caption.secondary_caption.position.y)
	caption.caption_text.finish_text()
	assert_eq(caption.secondary_caption.visible_ratio, 1.0)
	assert_eq(runtime.current_event_idx, 0)
	assert_eq(_history(), before)
	caption.set("_dual_enabled", false)
	caption.call("_layout_stack")
	assert_false(caption.secondary_caption.visible)
	assert_eq(caption.get_caption_projection().caption_window.size(), 3)

func test_dual_caption_uses_native_line_spacing_at_every_text_size() -> void:
	if not _mount(): return
	var copy := "Caption spacing reference."
	runtime.start(_timeline(copy))
	await _settle()
	caption.caption_text.finish_text()
	caption.set("_dual_enabled", true)
	caption.set("_bilingual", {"text": copy, "content_locale":"en",
		"secondary_text":copy, "secondary_locale":"en", "dual_enabled":true})
	var reference := RichTextLabel.new()
	reference.scroll_active = false
	reference.size = Vector2(1248, 400)
	caption.canvas.add_child(reference)
	reference.hide()
	for percent: int in [100, 125, 150]:
		for large: bool in [false, true]:
			assert_true(caption.configure_presentation("en", percent, "AfterHours", false, "standard", large))
			caption.call("_layout_stack")
			reference.text = copy
			await _settle()
			var one_line: int = reference.get_content_height()
			reference.text = copy + "\n" + copy
			await _settle()
			var native_gap: float = reference.get_content_height() - 2.0 * one_line
			var primary: RichTextLabel = caption.caption_text
			var secondary: RichTextLabel = caption.secondary_caption
			var primary_bottom: float = primary.position.y + primary.get_theme_stylebox("normal").get_content_margin(SIDE_TOP) + primary.get_content_height()
			var secondary_top: float = secondary.position.y + secondary.get_theme_stylebox("normal").get_content_margin(SIDE_TOP)
			assert_almost_eq(secondary_top - primary_bottom, native_gap, 1.0,
				"paired languages match two native lines, allowing only pixel-lattice rounding")
			assert_gte(primary.size.y, 64.0 if large else 52.0, "Primary retains its pointer target")
			assert_almost_eq(caption.scroll.position.y + secondary.position.y + secondary.size.y,
				float(TRANSPORT_RAIL.BAR_TOP), 1.0, "pair stays on the caption baseline")
			assert_eq(primary.get_theme_font_size("normal_font_size"), reference.get_theme_font_size("normal_font_size"))
			assert_eq(secondary.get_theme_font_size("normal_font_size"), reference.get_theme_font_size("normal_font_size"))
	reference.queue_free()

func test_long_dual_caption_preserves_all_text_in_bounded_viewport() -> void:
	if not _mount(): return
	runtime.start(_timeline("Synthetic primary caption."))
	await _settle()
	caption.caption_text.finish_text()
	var copy := "Long synthetic translated wording remains available through the existing scroll viewport. ".repeat(24)
	caption.set("_dual_enabled", true)
	caption.set("_bilingual", {"text": caption.caption_text.get_parsed_text(), "content_locale":"en",
		"secondary_text":copy, "secondary_locale":"en", "dual_enabled":true})
	for percent: int in [100, 125, 150]:
		assert_true(caption.configure_presentation("en", percent, "AfterHours"))
		caption.call("_layout_stack", true)
		await _settle()
		var projected: Dictionary = caption.get_caption_projection()
		assert_eq(caption.secondary_caption.get_parsed_text(), copy)
		assert_gt(projected.scroll_extent, 0.0)
		assert_eq(projected.field_rect.end.y, float(TRANSPORT_RAIL.BAR_TOP))
		caption.get_scroll_bar().value = caption.get_scroll_bar().max_value
		await _settle()
		var secondary_bottom: float = caption.scroll.position.y + caption.secondary_caption.position.y + caption.secondary_caption.size.y - caption.get_scroll_bar().value
		assert_almost_eq(secondary_bottom, float(TRANSPORT_RAIL.BAR_TOP), 2.0)

func test_retained_caption_fonts_follow_actual_content_locale_and_retire_replaced_pairs() -> void:
	if not _mount(): return
	runtime.start(_timeline("Current source caption."))
	await _settle()
	caption.caption_text.set_process(false)
	_bind_caption_fixture_locale("zh-HK")
	assert_true(caption.configure_presentation("zh-HK", 100, "AfterHours"))
	caption.set("_bilingual", {"text":"Current source caption.", "content_locale":"en", "secondary_text":"", "secondary_locale":""})
	caption.set("_paired_scrollback", [
		{"text":"較早的測試", "content_locale":"zh_HK"},
		{"text":"English source fallback.", "content_locale":"en"},
		{"text":"日本語のテスト", "content_locale":"ja"}])
	assert_true(caption.reproject_retained_captions(["較早的測試", "English source fallback.", "日本語のテスト"], true))
	assert_eq(caption.older.language, "en")
	assert_eq(caption.previous.language, "ja")
	const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
	const ROLES := [&"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]
	for role: StringName in ROLES:
		assert_same(caption.older.get_theme_font(role), TYPOGRAPHY.story_font("en", 100))
		assert_same(caption.previous.get_theme_font(role), TYPOGRAPHY.story_font("ja", 100))
	caption.call("_set_review_offset", 1)
	assert_eq(caption.review_current.language, "ja")
	assert_eq(caption.older.language, "zh-HK")
	assert_eq(caption.previous.language, "en")
	for role: StringName in ROLES:
		assert_same(caption.review_current.get_theme_font(role), TYPOGRAPHY.story_font("ja", 100))
		assert_same(caption.older.get_theme_font(role), TYPOGRAPHY.story_font("zh_HK", 100))
		assert_same(caption.previous.get_theme_font(role), TYPOGRAPHY.story_font("en", 100))
	assert_true(caption.reproject_retained_captions(["Replacement transient text."], true))
	assert_true(caption.get("_paired_scrollback").is_empty(), "Unrelated transient copies cannot borrow an old semantic translation")
