extends GutTest

const RAIL := preload("res://scripts/ui/witnessed/WitnessedTransportRail.gd")
const HISTORY := preload("res://scripts/ui/witnessed/WitnessedHistory.gd")
const THEME := preload("res://scripts/ui/witnessed/WitnessedCaptionTheme.gd")
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")

class Admission extends RefCounted:
	var allowed := true
	func is_admitted() -> bool:
		return allowed

class InputOwner extends Node:
	signal source_input_custody_changed
	signal input_bindings_changed
	func get_contact_generation() -> int: return 0
	func get_held_contact_generation(_id: String) -> int: return 0
	func get_held_contact_count() -> int: return 0
	func has_held_contact_through(_generation: int) -> bool: return false
	func observe_physical_contact(_event: InputEvent) -> void:
		pass
	func get_physical_contact_id(_event: InputEvent) -> String:
		return ""
	func is_source_input_admitted() -> bool:
		return true

var _localization: Node
var _input_owner: InputOwner
var _admission: Admission

func before_each() -> void:
	var profile: Node = autofree(PROFILE.new())
	assert_true(profile.initialize(STORAGE.new("reading-rail-localization", FILES.new())).get("ok", false))
	_localization = autofree(LOCALIZATION.new())
	assert_true(_localization.initialize(profile).get("ok", false))
	_input_owner = InputOwner.new()
	add_child_autofree(_input_owner)
	_admission = Admission.new()

func _rail() -> Control:
	var rail := RAIL.new()
	assert_true(rail.bind_localization(_localization))
	assert_true(rail.configure_presentation(THEME.build("en", 100, "AfterHours"), "en"))
	add_child_autofree(rail)
	return rail

func test_history_and_save_require_their_own_projection_and_final_admission() -> void:
	var rail := _rail()
	assert_true(rail.bind_history_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.bind_save_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.project(true, false, false, true, true))
	assert_true(rail.get_node("History").disabled, "legacy projection does not claim a reading session")
	assert_true(rail.get_node("Save").disabled)
	assert_true(rail.project(false, false, false, false, false, true, true))
	assert_false(rail.get_node("History").disabled)
	assert_false(rail.get_node("Save").disabled)
	assert_true(rail.get_node("Load").disabled, "reading capability cannot authorize Load")
	assert_true(rail.get_node("Next").disabled, "this slice creates no Next owner")
	watch_signals(rail)
	for name: String in ["History", "Save"]:
		rail.get_node(name).pressed.emit()
	assert_signal_not_emitted(rail, "history_requested")
	assert_signal_not_emitted(rail, "save_requested")
	rail.get_node("History").activated.emit()
	rail.get_node("Save").activated.emit()
	assert_signal_emit_count(rail, "history_requested", 1)
	assert_signal_emit_count(rail, "save_requested", 1)
	_admission.allowed = false
	rail.get_node("History").activated.emit()
	rail.get_node("Save").activated.emit()
	assert_signal_emit_count(rail, "history_requested", 1)
	assert_signal_emit_count(rail, "save_requested", 1)

func test_history_and_save_retire_stale_native_activation_when_capability_changes() -> void:
	var rail := _rail()
	assert_true(rail.bind_history_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.bind_save_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.project(false, false, false, false, false, true, true))
	await get_tree().process_frame
	var history := rail.get_node("History")
	var save := rail.get_node("Save")
	var old_history: int = history._generation
	var old_save: int = save._generation
	assert_true(rail.project(false, false, false, false, false, true, true))
	assert_eq(history._generation, old_history)
	assert_eq(save._generation, old_save)
	assert_true(rail.project(false, false, false, false, false, false, false))
	assert_true(rail.project(false, false, false, false, false, true, true))
	await get_tree().process_frame
	watch_signals(rail)
	history._on_accessibility_click(null, old_history)
	save._on_accessibility_click(null, old_save)
	assert_signal_not_emitted(rail, "history_requested")
	assert_signal_not_emitted(rail, "save_requested")
	history._on_accessibility_click(null, int(history._generation))
	save._on_accessibility_click(null, int(save._generation))
	assert_signal_emit_count(rail, "history_requested", 1)
	assert_signal_emit_count(rail, "save_requested", 1)

func test_history_is_plain_opaque_caption_projection_with_two_focus_anchors() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	var presentation: Theme = THEME.build("en", 150, "AfterHours", false, "standard", true, 7, true)
	assert_true(history.configure(presentation, _localization, _input_owner, _admission.is_admitted))
	var source := ["First public caption.", "[b]Literal brackets are not new markup.[/b]", "Final public caption."]
	assert_true(history.present(source))
	await get_tree().process_frame
	assert_eq(history.reading_scroll.get_v_scroll_bar().get_theme_stylebox("scroll").bg_color, history._roles[&"field"])
	assert_eq(presentation.get_stylebox(&"scroll", &"VScrollBar").bg_color, history._roles[&"deep"])
	assert_eq(history.get_captions(), source)
	source[0] = "This must not change the mounted projection."
	assert_eq(history.get_captions()[0], "First public caption.")
	assert_eq(history._roles[&"field"].a, 1.0, "scene art cannot show through the canvas")
	assert_eq(history._roles[&"current"].a, 1.0)
	assert_eq(history.reading_scroll.get_node(history.reading_scroll.focus_next), history.close_button)
	assert_eq(history.close_button.get_node(history.close_button.focus_next), history.reading_scroll)
	assert_true(history.reading_scroll.has_focus(), "initial focus belongs to the semantic reading anchor")
	var labels := 0
	for row: Node in history._rows.get_children():
		if row is RichTextLabel:
			labels += 1
			assert_eq(row.focus_mode, Control.FOCUS_NONE)
			assert_false(row.selection_enabled)
			assert_eq(row.get_parsed_text(), history.get_captions()[labels - 1],
				"display styling preserves literal caption text, including markup-like brackets")
			assert_eq(row.get_theme_constant(&"outline_size"), 0, "Dating text outline does not leak into History")
	assert_eq(labels, 3, "only public captions enter the ledger")
	assert_false(history.present([{}]))
	assert_eq(history.get_captions().size(), 3, "malformed publication changes nothing")
	history.dismiss()
	assert_false(history.visible)
	assert_true(history.get_captions().is_empty())

func test_history_localizes_existing_operational_copy_and_refuses_revoked_custody() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	for locale: String in ["en", "zh_CN", "zh_HK", "ja", "ko"]:
		assert_true(_localization.set_locale(locale).get("ok", false))
		assert_true(history.configure(THEME.build(locale, 150, "Midnight"), _localization, _input_owner, _admission.is_admitted))
		assert_eq(history._heading.text, _localization.t("witnessed.transport.history"))
		assert_eq(history.close_button.text, _localization.t("button.close"))
		assert_true(history.present(["One public caption."]))
		assert_eq(history.close_button.language, locale.replace("_", "-"))
	watch_signals(history)
	_admission.allowed = false
	history.close_button.pressed.emit()
	assert_signal_not_emitted(history, "close_requested")
	assert_false(history.present(["Refused replacement."]))
	assert_eq(history.get_captions(), ["One public caption."])

func test_history_retires_old_assistive_close_and_background_input() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	assert_true(history.configure(THEME.build("en", 100, "AfterHours"), _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present(["A public caption."]))
	var old_generation: int = history.close_button.generation
	history.dismiss()
	assert_true(history.present(["A later public caption."]))
	watch_signals(history)
	history.close_button._activate(null, old_generation)
	assert_signal_not_emitted(history, "close_requested")
	history._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	history.close_button.pressed.emit()
	assert_signal_not_emitted(history, "close_requested", "background History cannot close or submit another owner command")
	history._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	history.close_button._activate(null, int(history.close_button.generation))
	assert_signal_emit_count(history, "close_requested", 1)

func test_next_has_independent_admission_and_contextual_help_without_a_mode() -> void:
	var rail := _rail()
	assert_true(rail.bind_next_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.project(false, false, false, false, false, false, false, true))
	var next: Button = rail.get_node("Next")
	assert_false(next.disabled)
	assert_eq(next.focus_mode, Control.FOCUS_ALL)
	assert_eq(next.text, "Next", "Next is a one-shot command, never an On/Off mode")
	assert_eq(next.tooltip_text, "Skip witnessed content to the next unseen beat or challenge.")
	assert_eq(next.accessibility_description, next.tooltip_text)
	for name: String in ["History", "Save", "Load", "Auto", "Skip"]:
		assert_true(rail.get_node(name).disabled, "Next cannot authorize " + name)
	watch_signals(rail)
	next.pressed.emit()
	assert_signal_not_emitted(rail, "next_requested", "programmatic pressed is not a physical activation")
	next.emit_signal(&"activated")
	assert_signal_emit_count(rail, "next_requested", 1)
	_admission.allowed = false
	next.emit_signal(&"activated")
	assert_signal_emit_count(rail, "next_requested", 1, "the Next owner is checked at activation")

func test_next_cannot_reuse_old_or_repeated_native_callbacks_after_exclusive_custody() -> void:
	var rail := _rail()
	assert_true(rail.bind_next_admission(_admission.is_admitted, _input_owner))
	assert_true(rail.project(false, false, false, false, false, false, false, true))
	await get_tree().process_frame
	var next := rail.get_node("Next")
	next.grab_focus()
	var generation: int = next._generation
	assert_true(rail.project(false, false, false, false, false, false, false, true))
	assert_eq(next._generation, generation, "unchanged availability preserves a fresh physical candidate")
	assert_true(rail.project(false, false, false, false, false, false, false, false))
	assert_false(next.has_focus())
	assert_true(rail.project(false, false, false, false, false, false, false, true))
	await get_tree().process_frame
	watch_signals(rail)
	next._on_accessibility_click(null, generation)
	assert_signal_not_emitted(rail, "next_requested", "an old action cannot cross traversal custody")
	var current_generation: int = next._generation
	next._on_accessibility_click(null, current_generation)
	next._on_accessibility_click(null, current_generation)
	assert_signal_emit_count(rail, "next_requested", 1, "one native generation cannot submit two seeks")

class NextBridge extends RefCounted:
	signal next_request_finished(expected_frontier: Dictionary, result: Dictionary)
	var trace: Array[String] = []
	var result := {"ok": true, "value": {"action": "stopped"}}
	var requested: Dictionary = {}
	var finish_immediately := true
	func can_next_current_line() -> bool: return true
	func request_next(frontier: Dictionary) -> Dictionary:
		trace.append("request")
		requested = frontier.duplicate(true)
		if finish_immediately: next_request_finished.emit(requested.duplicate(true), result)
		return result

class NextHost extends "res://scripts/ui/witnessed/WitnessedCaptionLayer.gd":
	var trace: Array[String] = []
	var owner_current := true
	var source_current := true
	var revision := 8
	var completed: Array[Dictionary] = []
	func _reading_request_owner_matches(_request: Dictionary) -> bool: return owner_current
	func _reading_request_matches(_request: Dictionary) -> bool: return source_current and owner_current
	func _reading_profile_revision() -> int: return revision
	func _sync_next_presentation(_allow_focus_grab: bool = true) -> void: trace.append("custody")
	func _sync_transport() -> void: pass
	func _complete_next_presentation() -> void:
		trace.append("release")
		_next_pending = false
	func _finish_reading_command(request: Dictionary, result: Dictionary) -> void:
		completed.append({"request": request.duplicate(true), "result": result.duplicate(true)})

class NextAuto extends Node:
	var host: NextHost
	var result := {"ok": true}
	var replace_source := false
	func set_auto_enabled(target: bool) -> Dictionary:
		host.trace.append("auto_on" if target else "auto_off")
		if result.get("ok", false): host.revision += 1
		if replace_source: host.owner_current = false
		return result

func _next_command_fixture() -> Dictionary:
	var host: NextHost = autofree(NextHost.new())
	var auto: NextAuto = autofree(NextAuto.new())
	auto.host = host
	host.auto_controller = auto
	var bridge := NextBridge.new()
	bridge.trace = host.trace
	host._transport_bridge = bridge
	var request := {"kind": &"next", "frontier": {"ok": true, "line": "fixture.pre.a"},
		"profile_revision": 8}
	return {"host": host, "auto": auto, "bridge": bridge, "request": request}

func test_next_preference_refusal_cannot_take_traversal_custody_or_call_bridge() -> void:
	var fixture := _next_command_fixture()
	fixture.auto.result = {"ok": false, "code": &"candidate_write_failed"}
	var result: Dictionary = fixture.host._execute_reading_command(fixture.request)
	assert_eq(result.code, &"candidate_write_failed")
	assert_eq(fixture.host.trace, ["auto_off"], "Auto Off must commit before any traversal side effect")
	assert_false(fixture.host._next_pending)
	assert_true(fixture.bridge.requested.is_empty())
	assert_eq(fixture.request.stage, &"preference", "recovery must describe the failed preference, not traversal")

func test_next_rechecks_source_after_auto_off_and_submits_only_its_exact_frontier() -> void:
	var fixture := _next_command_fixture()
	fixture.auto.replace_source = true
	var retired: Dictionary = fixture.host._execute_reading_command(fixture.request)
	assert_false(retired.ok)
	assert_eq(fixture.host.trace, ["auto_off"])
	assert_true(fixture.bridge.requested.is_empty(), "a synchronous Profile listener cannot authorize stale Next")
	fixture = _next_command_fixture()
	var expected: Dictionary = fixture.request.frontier.duplicate(true)
	var result: Dictionary = fixture.host._execute_reading_command(fixture.request)
	assert_true(result.pending, "the synchronous submitter never owns Bridge's suspended function state")
	assert_eq(fixture.host.completed.size(), 1, "an immediate unseen stop settles before submission returns")
	assert_eq(fixture.host.completed[0].result, fixture.bridge.result)
	assert_eq(fixture.host.trace, ["auto_off", "custody", "request", "release"])
	assert_eq(fixture.bridge.requested, expected)
	assert_eq(fixture.request.profile_revision, 9, "Next uses the committed Auto revision")
	assert_eq(fixture.request.stage, &"next")
	assert_false(fixture.host._next_pending, "one shot releases local custody after the Bridge settles")
	assert_true(fixture.host._next_request.is_empty())
	assert_eq(fixture.bridge.get_signal_connection_list("next_request_finished").size(), 0)

func test_next_completion_requires_exact_source_and_current_callback_generation() -> void:
	var fixture := _next_command_fixture()
	fixture.bridge.finish_immediately = false
	assert_true(fixture.host._execute_reading_command(fixture.request).pending)
	var old_callback: Callable = fixture.host._next_completion_callback
	fixture.bridge.next_request_finished.emit({"ok": true, "line": "other-source"}, fixture.bridge.result)
	assert_true(fixture.host._next_pending, "another request's result cannot release this source's custody")
	assert_true(fixture.host.completed.is_empty())
	fixture.host._retire_next_request()
	assert_eq(fixture.bridge.get_signal_connection_list("next_request_finished").size(), 0)
	assert_true(fixture.host._execute_reading_command(fixture.request).pending)
	old_callback.call(fixture.request.frontier, fixture.bridge.result)
	assert_true(fixture.host._next_pending, "retired callback cannot settle a later retry of identical bytes")
	assert_true(fixture.host.completed.is_empty())
	fixture.bridge.next_request_finished.emit(fixture.request.frontier, fixture.bridge.result)
	assert_false(fixture.host._next_pending)
	assert_eq(fixture.host.completed.size(), 1)
	fixture.bridge.next_request_finished.emit(fixture.request.frontier, fixture.bridge.result)
	assert_eq(fixture.host.completed.size(), 1, "the terminal notification cannot be consumed twice")

func test_history_pairs_languages_with_one_event_separator_and_preserves_source() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	assert_true(history.configure(THEME.build("en", 100, "AfterHours"), _localization, _input_owner, _admission.is_admitted))
	var source := [{"text": "TEST primary caption.", "content_locale": "en",
		"secondary_text": "測試副語言對白。", "secondary_locale": "zh_HK"},
		{"text": "TEST later caption.", "content_locale": "en",
		"secondary_text": "", "secondary_locale": ""}]
	var before := source.duplicate(true)
	assert_true(history.present(source))
	assert_eq(history.get_captions(), ["TEST primary caption.", "TEST later caption."])
	assert_eq(source, before)
	var primary: RichTextLabel = history._rows.get_node("Caption0")
	var secondary: RichTextLabel = history._rows.get_node("Secondary0")
	assert_eq(primary.language, "en")
	assert_eq(secondary.language, "zh-HK")
	assert_eq(secondary.get_parsed_text(), source[0].secondary_text)
	assert_eq(secondary.focus_mode, Control.FOCUS_NONE)
	assert_same(secondary.get_theme_font("normal_font"), preload("res://scripts/ui/UiTypography.gd").story_font("zh_HK", 125))
	assert_null(history._rows.get_node_or_null("Secondary1"))
	var separators := 0
	for child: Node in history._rows.get_children():
		if child is HSeparator: separators += 1
	assert_eq(separators, 1, "translations are presentations of one event")
	var divider := history._rows.get_child(2)
	var later := history._rows.get_child(3)
	var changed := source.duplicate(true)
	changed[0].secondary_text = ""
	changed[1].secondary_text = "二"
	changed[1].secondary_locale = "ja"
	assert_true(history.present(changed))
	assert_true(secondary.is_queued_for_deletion())
	var added: RichTextLabel = history._rows.get_node("Secondary1")
	assert_eq(history._rows.get_children(), [primary, divider, later, added])
	assert_eq(added.language, "ja")
	assert_eq(added.get_parsed_text(), "二")
	assert_true(history.present(source))
	assert_true(added.is_queued_for_deletion())
	var restored: RichTextLabel = history._rows.get_node("Secondary0")
	assert_eq(history._rows.get_children(), [primary, restored, divider, later])
	assert_eq(restored.language, "zh-HK")
	assert_eq(restored.get_parsed_text(), source[0].secondary_text)
	assert_true(history.present([source[0].text]))
	assert_eq(history._rows.get_children(), [primary])
	await get_tree().process_frame

func test_history_reopen_reuses_matching_rows_and_refreshes_changed_text_and_presentation() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	var source := [{"text": "First", "content_locale": "en", "secondary_text": "Deux", "secondary_locale": "en"},
		{"text": "Last", "content_locale": "en"}]
	assert_true(history.present(source))
	var original: RichTextLabel = history._rows.get_node("Caption0")
	var generation := int(history.close_button.generation)
	history.dismiss()
	assert_eq(history.get_captions(), [])
	assert_true(history.present(source.duplicate(true)))
	assert_same(history._rows.get_node("Caption0"), original)
	assert_true(history.reading_scroll.has_focus())
	assert_gt(history.close_button.generation, generation)
	var secondary := history._rows.get_node("Secondary0")
	source[0].secondary_text = "Updated"
	assert_true(history.present(source))
	assert_eq(history._rows.get_node("Secondary0").get_parsed_text(), "Updated")
	source[0].secondary_locale = "ja"
	assert_true(history.present(source))
	assert_same(history._rows.get_node("Caption0"), original)
	assert_same(history._rows.get_node("Secondary0"), secondary)
	assert_eq(history._rows.get_node("Secondary0").language, "ja")
	source[0].secondary_text = ""
	assert_true(history.present(source))
	assert_null(history._rows.get_node_or_null("Secondary0"))
	assert_true(_localization.set_font_style("readable").ok)
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present(source))
	var font: Font = preload("res://scripts/ui/UiTypography.gd").story_font("en", 125, "readable")
	assert_same(history._rows.get_node("Caption0").get_theme_font("normal_font"), font)
	var rule := Color.DARK_ORANGE
	theme.set_color(&"rule", &"WitnessedCaption", rule)
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present(source))
	var separator: HSeparator = history._rows.get_child(1)
	assert_eq(separator.get_theme_stylebox("separator").bg_color, rule)
	await get_tree().process_frame

func test_history_scroll_range_matches_rewrapped_rows_before_the_first_scroll() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	var pair := {"text": "A long caption for testing text layout. ".repeat(3), "content_locale": "en",
		"secondary_text": "一二三四五六七八九十".repeat(3), "secondary_locale": "ja"}
	assert_true(history.present([pair]))
	for i in 6: await get_tree().process_frame
	history.dismiss()
	var contrast := THEME.build("en", 100, "AfterHours", true)
	assert_true(history.configure(contrast, _localization, _input_owner, _admission.is_admitted))
	pair.text += "."
	assert_true(history.present([pair]))
	for frame in 6: await get_tree().process_frame
	var bar := history.reading_scroll.get_v_scroll_bar()
	assert_false(bar.visible)
	var rows := []
	for index in 18: rows.append(pair)
	history.dismiss()
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	pair.text += "."
	assert_true(history.present(rows))
	for frame in 6: await get_tree().process_frame
	assert_true(bar.visible)
	assert_eq(bar.max_value, history._rows.get_child(-1).get_rect().end.y)
	assert_eq(history.reading_scroll.scroll_vertical, 0)

func test_history_font_switch_retains_both_languages_and_reflows_the_scroll_range() -> void:
	const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	var pair := {"text": "A long caption for testing text layout. ".repeat(3), "content_locale": "en",
		"secondary_text": "一二三四五六七八九十".repeat(3), "secondary_locale": "ja"}
	var rows := []
	for index in 18: rows.append(pair)
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present(rows))
	var mounted := history._rows.get_children()
	for style: String in ["readable", "pixel"]:
		history.dismiss()
		assert_true(_localization.set_font_style(style).ok)
		assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
		assert_true(history.present(rows))
		for frame in 6: await get_tree().process_frame
		assert_eq(history._rows.get_child_count(), mounted.size())
		for index in mounted.size():
			var child: Node = history._rows.get_child(index)
			assert_same(child, mounted[index])
			if child is RichTextLabel:
				var font := TYPOGRAPHY.story_font(child.language, 125, style)
				assert_same(child.get_theme_font("normal_font"), font)
				assert_same(child.get_theme_font("bold_font"), font)
				assert_eq(child.get_parsed_text(), pair.text if child.language == "en" else pair.secondary_text)
		var bar := history.reading_scroll.get_v_scroll_bar()
		assert_true(bar.visible)
		assert_eq(bar.max_value, history._rows.get_child(-1).get_rect().end.y)
		assert_eq(history.reading_scroll.scroll_vertical, 0)


func test_history_language_swap_keeps_controls_and_reflows_translated_rows() -> void:
	const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	var rows := []
	for i in 18:
		rows.append({"text": "First", "content_locale": "en", "secondary_text": "一", "secondary_locale": "ja"})
	assert_true(history.present(rows))
	var mounted := history._rows.get_children()
	history.dismiss()
	assert_true(_localization.set_font_style("readable").ok)
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	for row: Dictionary in rows:
		row.content_locale = "ja"
		row.text = "一二三四五六七八九十".repeat(6)
		row.secondary_locale = "en"
		row.secondary_text = "First [b]"
	assert_true(history.present(rows))
	for frame in 6: await get_tree().process_frame
	assert_eq(history._rows.get_children(), mounted)
	for index in rows.size():
		var primary: RichTextLabel = mounted[index * 3]
		var secondary: RichTextLabel = mounted[index * 3 + 1]
		assert_eq(primary.language, "ja")
		assert_eq(secondary.language, "en")
		assert_eq(primary.get_parsed_text(), rows[index].text)
		assert_eq(secondary.get_parsed_text(), rows[index].secondary_text)
		assert_same(primary.get_theme_font("normal_font"), TYPOGRAPHY.story_font("ja", 125, "readable"))
		assert_same(secondary.get_theme_font("normal_font"), TYPOGRAPHY.story_font("en", 125, "readable"))
	var bar := history.reading_scroll.get_v_scroll_bar()
	assert_true(bar.visible)
	assert_eq(bar.max_value, history._rows.get_child(-1).get_rect().end.y)
	assert_eq(history.reading_scroll.scroll_vertical, 0)


func test_history_recolors_mounted_labels_and_rules_without_replacing_them() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	var pair := {"text": "First", "secondary_text": "一", "secondary_locale": "ja"}
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present([pair, "Second", "Third"]))
	var mounted := history._rows.get_children()
	history.dismiss()
	var changed := THEME.build("en", 100, "AfterHours", true)
	changed.set_color(&"rule", &"WitnessedCaption", Color.DARK_ORANGE)
	changed.set_color(&"text", &"WitnessedCaption", Color.LIGHT_CYAN)
	assert_true(history.configure(changed, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present([pair, "Second", "Third", "Fourth"]))
	for index: int in mounted.size():
		assert_same(history._rows.get_child(index), mounted[index])
	for child: Node in history._rows.get_children():
		if child is RichTextLabel:
			assert_eq(child.get_theme_color("default_color"), Color.LIGHT_CYAN)
		elif child is HSeparator:
			assert_eq(child.get_theme_stylebox("separator").bg_color, Color.DARK_ORANGE)
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_eq(history._rows.get_child(2).get_theme_stylebox("separator").bg_color, theme.get_color(&"rule", &"WitnessedCaption"))

func test_history_keeps_the_mounted_pair_when_a_later_row_is_invalid() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	assert_true(history.configure(THEME.build("en", 100, "AfterHours"), _localization, _input_owner, _admission.is_admitted))
	var pair := {"text": "First", "content_locale": "en", "secondary_text": "一", "secondary_locale": "ja"}
	assert_true(history.present([pair]))
	var mounted := history.get_captions()
	var translation := history._rows.get_node("Secondary0")
	pair.text = "Changed"
	pair.secondary_text = "二"
	assert_false(history.present([pair, {}]))
	assert_eq(history.get_captions(), ["First"])
	assert_same(history._rows.get_node("Secondary0"), translation)
	assert_eq(translation.get_parsed_text(), "一")
	assert_true(history.present([pair]))
	assert_eq(mounted, ["First"])
	assert_eq(history.get_captions(), ["Changed"])
	assert_eq(history._rows.get_node("Secondary0").get_parsed_text(), "二")

func test_history_retains_only_the_unchanged_prefix_when_rows_grow_change_and_shrink() -> void:
	var history := HISTORY.new()
	add_child_autofree(history)
	var theme := THEME.build("en", 100, "AfterHours")
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	var pair := {"text": "First", "secondary_text": "一", "secondary_locale": "ja"}
	assert_true(history.present([pair, "Second"]))
	var first := history._rows.get_node("Caption0")
	var translation := history._rows.get_node("Secondary0")
	var second := history._rows.get_node("Caption1")
	history.dismiss()
	assert_true(history.configure(theme, _localization, _input_owner, _admission.is_admitted))
	assert_true(history.present([pair, "Second", "Third"]))
	assert_same(history._rows.get_node("Caption1"), second)
	assert_eq(history._rows.get_child_count(), 6)
	assert_eq(history._rows.get_child(5).get_parsed_text(), "Third")
	assert_true(history.present([pair, "Replacement"]))
	assert_same(history._rows.get_node("Caption0"), first)
	assert_same(history._rows.get_node("Secondary0"), translation)
	assert_true(second.is_queued_for_deletion())
	assert_eq(history._rows.get_child_count(), 4)
	assert_true(history._rows.get_child(2) is HSeparator)
	assert_eq(history._rows.get_child(3).get_parsed_text(), "Replacement")
	assert_true(history.present([pair]))
	assert_eq(history._rows.get_child_count(), 2)
	assert_same(history._rows.get_child(1), translation)
	assert_eq(history.get_captions(), ["First"])
