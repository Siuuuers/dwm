extends "res://addons/gut/test.gd"

const PROBE := preload("res://tests/support/DynamicScriptProbe.gd")
const ROOT := "localization-tests/root"

class FakePresentationRoot:
	extends Node
	var applied_profile: Dictionary = {"locale_id": "before"}
	var call_log: Array[StringName] = []
	var fail_prepare := false
	var fail_apply := false
	var on_prepare := Callable()
	var on_capture := Callable()
	var on_apply := Callable()

	func prepare_presentation(profile: Dictionary) -> Dictionary:
		call_log.append(&"prepare")
		if on_prepare.is_valid(): on_prepare.call()
		if fail_prepare: return {"ok": false, "code": &"root_prepare_failed"}
		return {"ok": true, "value": {"profile": profile.duplicate(true)}}
	func capture_presentation_state() -> Dictionary:
		call_log.append(&"capture")
		if on_capture.is_valid(): on_capture.call()
		return {"ok": true, "value": {"profile": applied_profile.duplicate(true)}}
	func apply_presentation_silent(plan: Dictionary) -> Dictionary:
		call_log.append(&"apply")
		if on_apply.is_valid(): on_apply.call()
		if fail_apply: return {"ok": false, "code": &"root_apply_failed"}
		applied_profile = (plan["profile"] as Dictionary).duplicate(true)
		return {"ok": true}
	func rollback_presentation_silent(backup: Dictionary) -> Dictionary:
		call_log.append(&"rollback")
		applied_profile = (backup["profile"] as Dictionary).duplicate(true)
		return {"ok": true}
	func finalize_presentation() -> Dictionary:
		call_log.append(&"finalize")
		return {"ok": true}

var _localization_script: Script
var _profile_script: Script
var _storage_script: Script
var _fake_ops_script: Script
var _fake_gate_script: Script
var _profile: Node
var _manager: Node
var _ops: RefCounted

func before_all() -> void:
	_localization_script = _require("res://autoload/LocalizationManager.gd")
	_profile_script = _require("res://autoload/ProfileManager.gd")
	_storage_script = _require("res://scripts/infrastructure/storage/JsonFileStorage.gd")
	_fake_ops_script = _require("res://tests/support/FakeFileOps.gd")
	_fake_gate_script = _require("res://tests/support/FakeApplicationMutationGate.gd")

func before_each() -> void:
	_ops = _fake_ops_script.new()
	_profile = autofree(_profile_script.new())
	var profile_result: Dictionary = _profile.initialize(_storage_script.new(ROOT, _ops))
	assert_true(profile_result.get("ok", false), str(profile_result))
	_manager = autofree(_localization_script.new())

func _require(path: String) -> Script:
	var result := PROBE.load_script(path)
	assert_true(result.get("ok", false), "%s: %s" % [path, result])
	return result.get("value")

func _initialize() -> Dictionary:
	return _manager.initialize(_profile)


func test_initialization_loads_manifest_and_returns_detached_selectable_records() -> void:
	assert_eq(_manager.get_readiness(), &"uninitialized")
	var initialized: Dictionary = _initialize()
	assert_true(initialized.get("ok", false), str(initialized))
	assert_eq(_manager.get_readiness(), &"ready")
	assert_eq(_manager.get_locale(), "en")
	var locales: Array[Dictionary] = _manager.get_selectable_locales()
	assert_eq(locales.size(), 5)
	assert_eq(locales[1]["release_status"], "draft")
	assert_true(locales[0].is_read_only())
	locales.clear()
	assert_eq(_manager.get_selectable_locales()[0]["native_name"], "English")

func test_alias_switch_commits_profile_before_signals_and_publishes_once() -> void:
	assert_true(_initialize().get("ok", false))
	var observations: Array = []
	_profile.preference_changed.connect(func(path: StringName, value: Variant) -> void: observations.append([&"profile", path, value, _manager.get_locale()]))
	_manager.locale_changed.connect(func(locale: String) -> void: observations.append([&"locale", locale, _profile.get_preference(&"preferences.language.primary_locale_id")]))
	var result: Dictionary = _manager.set_locale("zh_hk")
	assert_true(result.get("ok", false), str(result))
	assert_eq(_manager.get_locale(), "zh_HK")
	assert_eq(_profile.get_preference(&"preferences.language.primary_locale_id"), "zh_HK")
	assert_eq(observations, [[&"profile", &"preferences.language.primary_locale_id", "zh_HK", "zh_HK"], [&"locale", "zh_HK", "zh_HK"]])

func test_lookup_uses_selected_locale_and_exact_placeholder_sets() -> void:
	assert_true(_initialize().get("ok", false))
	assert_true(_manager.set_locale("zh_CN").get("ok", false))
	assert_eq(_manager.t("app.minesweeper"), "扫雷")
	assert_eq(_manager.t("desktop.notification.new_message_from_friend", {"friend_name": "Priscilla"}), "Angela 收到了来自 Priscilla 的新消息。")
	var catalog: Dictionary = _manager.get("_catalog_store")["catalogs"]["zh_CN"]
	catalog.erase("desktop.notification.new_message_from_friend")
	assert_false(_manager.has_key("desktop.notification.new_message_from_friend"))
	assert_eq(_manager.t("desktop.notification.new_message_from_friend", {"friend_name": "Priscilla"}), "[missing:desktop.notification.new_message_from_friend]")
	assert_eq(_manager.t("hud.minesweeper_rounds", {"remaining": 1}), "[format_error:hud.minesweeper_rounds]")
	assert_eq(_manager.t("hud.minesweeper_rounds", {"remaining": 1, "max": 2, "extra": 3}), "[format_error:hud.minesweeper_rounds]")
	assert_eq(_manager.t("hud.minesweeper_rounds"), "[format_error:hud.minesweeper_rounds]")
	assert_eq(_manager.t("app.minesweeper", {"extra": 1}), "[format_error:app.minesweeper]")
	assert_eq(_manager.t("missing.key"), "[missing:missing.key]")
	assert_eq(_manager.t("missing.key"), "[missing:missing.key]")
	assert_push_warning_count(4)

func test_prepare_locale_is_detached_and_unknown_locale_mutates_nothing() -> void:
	assert_true(_initialize().get("ok", false))
	var before_profile: Dictionary = _profile.get_profile_snapshot()
	var before_presentation: Dictionary = _manager.get_presentation_profile()
	assert_eq(_manager.prepare_locale("fr").get("code"), &"unknown_locale")
	assert_eq(_profile.get_profile_snapshot(), before_profile)
	var prepared: Dictionary = _manager.prepare_locale("zh_HK")
	assert_true(prepared.get("ok", false), str(prepared))
	assert_true(prepared.value.presentation_profile.is_read_only())
	assert_eq(prepared.value.profile_candidate.preferences.accessibility.font_style, "pixel")
	assert_eq(_profile.get_profile_snapshot(), before_profile)
	assert_eq(_manager.get_presentation_profile(), before_presentation)

func test_pending_root_is_applied_during_initialization() -> void:
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var registration: Dictionary = _manager.register_presentation_root(root)
	assert_eq(registration.get("code"), &"pending_registration")
	assert_true(_initialize().get("ok", false))
	assert_eq(root.applied_profile["locale_id"], "en")
	assert_eq(root.call_log, [&"prepare", &"capture", &"apply", &"finalize"])

func test_pending_root_can_unregister_and_pending_failure_fails_initialization() -> void:
	var removed: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(removed).get("ok", false))
	assert_true(_manager.unregister_presentation_root(removed).get("ok", false))
	var failing: FakePresentationRoot = autofree(FakePresentationRoot.new())
	failing.fail_prepare = true
	assert_true(_manager.register_presentation_root(failing).get("ok", false))
	assert_eq(_initialize().get("code"), &"root_prepare_failed")
	assert_eq(_manager.get_readiness(), &"failed")
	assert_eq(removed.call_log, [])
	var later: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_eq(_manager.register_presentation_root(later).get("code"), &"localization_failed")

func test_ready_registration_applies_current_presentation_without_stale_state() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	assert_eq(root.applied_profile["locale_id"], "en")
	var calls_after_first: Array[StringName] = root.call_log.duplicate()
	assert_eq(_manager.register_presentation_root(root).get("code"), &"already_registered")
	assert_eq(root.call_log, calls_after_first)

func test_preparation_skips_a_root_unregistered_by_an_earlier_root() -> void:
	assert_true(_initialize().ok)
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var second: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(second).ok)
	assert_true(_manager.register_presentation_root(first).ok)
	second.call_log.clear()
	first.on_prepare = _manager.unregister_presentation_root.bind(second)
	var prepared: Dictionary = _manager.prepare_locale("ja")
	assert_true(prepared.ok)
	assert_eq(prepared.value.root_plans.size(), 1)
	assert_eq(prepared.value.root_plans[0].root_instance_id, first.get_instance_id())
	assert_true(second.call_log.is_empty())


func test_capture_prunes_a_root_freed_during_the_same_pass() -> void:
	assert_true(_initialize().ok)
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var second := FakePresentationRoot.new()
	var removed_id := second.get_instance_id()
	assert_true(_manager.register_presentation_root(first).ok)
	assert_true(_manager.register_presentation_root(second).ok)
	first.on_capture = second.free
	var state: Dictionary = _manager.capture_restore_state()
	assert_true(state.ok)
	assert_eq(state.value.root_states.size(), 1)
	assert_eq(state.value.root_states[0].root_instance_id, first.get_instance_id())
	assert_false(_manager._roots.has(removed_id))


func test_root_apply_failure_rolls_back_prior_root_and_preserves_profile() -> void:
	assert_true(_initialize().get("ok", false))
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var second: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(first).get("ok", false))
	assert_true(_manager.register_presentation_root(second).get("ok", false))
	second.fail_apply = true
	var before: Dictionary = _profile.get_profile_snapshot()
	var result: Dictionary = _manager.set_locale("zh_CN")
	assert_eq(result.get("code"), &"root_apply_failed")
	assert_eq(first.call_log.count(&"rollback"), 1)
	assert_eq(second.call_log.count(&"rollback"), 0, "the refusing root has not written presentation state")
	assert_eq(first.applied_profile["locale_id"], "en")
	assert_eq(_profile.get_profile_snapshot(), before)
	assert_eq(_manager.get_locale(), "en")

func test_freed_window_does_not_interrupt_rollback_of_earlier_windows() -> void:
	assert_true(_initialize().ok)
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var middle := FakePresentationRoot.new()
	var last: FakePresentationRoot = autofree(FakePresentationRoot.new())
	for window in [first, middle, last]:
		assert_true(_manager.register_presentation_root(window).ok)
	last.on_apply = middle.free
	last.fail_apply = true
	assert_eq(_manager.set_locale("ja").code, &"root_apply_failed")
	assert_eq(first.call_log.back(), &"rollback")
	assert_eq(first.applied_profile.locale_id, "en")
	assert_eq(_manager.get_locale(), "en")


func test_freed_window_does_not_interrupt_finalization_of_later_windows() -> void:
	assert_true(_initialize().ok)
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var middle := FakePresentationRoot.new()
	var last: FakePresentationRoot = autofree(FakePresentationRoot.new())
	for window in [first, middle, last]:
		assert_true(_manager.register_presentation_root(window).ok)
	last.on_apply = middle.free
	assert_true(_manager.set_locale("ja").ok)
	assert_eq(first.call_log.back(), &"finalize")
	assert_eq(last.call_log.back(), &"finalize")
	assert_eq(last.applied_profile.locale_id, "ja")


func test_profile_write_failure_rolls_back_all_roots_and_manager() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	var before_profile: Dictionary = _profile.get_profile_snapshot()
	_ops.fail_after(_ops.operation_count() + 1)
	var result: Dictionary = _manager.set_locale("zh_CN")
	assert_false(result.get("ok", true), str(result))
	assert_eq(root.applied_profile["locale_id"], "en")
	assert_eq(_manager.get_locale(), "en")
	assert_eq(_profile.get_profile_snapshot(), before_profile)


func test_prepared_locale_plan_uses_registered_catalogues() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	var prepared: Dictionary = _manager.prepare_locale("zh_hk")
	assert_true(prepared.get("ok", false), str(prepared))
	assert_eq(prepared["value"]["canonical_locale_id"], "zh_HK")
	assert_false(prepared.value.has("bundle"))
	assert_eq(prepared["value"]["root_plans"].size(), 1)
	assert_false(prepared["value"]["root_plans"][0].has("root"))
	prepared["value"]["root_plans"][0]["plan"]["profile"]["locale_id"] = "mutated"
	assert_eq(_manager.prepare_locale("zh_hk")["value"]["root_plans"][0]["plan"]["profile"]["locale_id"], "zh_HK")

func test_external_committed_language_change_applies_validated_memory_without_second_write() -> void:
	assert_true(_initialize().get("ok", false))
	var observed: Array[String] = []
	_manager.locale_changed.connect(func(locale_id: String) -> void: observed.append(locale_id))
	var operations_before: int = _ops.operation_count()
	var prepared: Dictionary = _profile.prepare_locale_preference("zh_CN")
	assert_true(_profile.commit_prepared_profile(prepared["value"]).get("ok", false))
	assert_eq(_manager.get_locale(), "zh_CN")
	assert_eq(observed, ["zh_CN"])
	assert_gt(_ops.operation_count(), operations_before)

func test_configured_mutation_gate_identity_survives_initialization() -> void:
	var gate: Object = _fake_gate_script.new()
	var configured: Dictionary = _manager.configure_mutation_gate(gate)
	assert_true(configured.get("ok", false), str(configured))
	assert_eq(configured["value"]["gate_instance_id"], gate.get_instance_id())
	assert_true(_initialize().get("ok", false))
	var repeated: Dictionary = _manager.configure_mutation_gate(gate)
	assert_true(repeated["value"]["already_configured"])
	assert_eq(repeated["value"]["gate_instance_id"], gate.get_instance_id())

func test_restore_apply_and_rollback_are_silent_and_detached() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	var signals: Array[String] = []
	_manager.locale_changed.connect(func(locale_id: String) -> void: signals.append(locale_id))
	var plan: Dictionary = _manager.prepare_locale("zh_CN", "", 100)["value"]
	var backup: Dictionary = _manager.capture_restore_state()
	var profile_backup: Dictionary = _profile.capture_restore_state()
	assert_true(_profile.apply_restore_silent({"profile": plan["profile_candidate"]}).get("ok", false))
	root.call_log.clear()
	assert_true(_manager.apply_restore_silent(plan).get("ok", false))
	assert_eq(root.call_log.count(&"capture"), 1, "Apply captures this root once before updating it")
	assert_eq(_manager.get_locale(), "zh_CN")
	assert_eq(root.applied_profile["locale_id"], "zh_CN")
	plan["canonical_locale_id"] = "en"
	plan["presentation_profile"] = {"text_size": 150}
	assert_eq(_manager.get_presentation_profile()["text_size"], 100)
	assert_eq(_manager.t("app.minesweeper"), "扫雷")
	assert_true(_manager.rollback_restore_silent(backup).get("ok", false))
	assert_true(_profile.rollback_restore_silent(profile_backup["value"]).get("ok", false))
	assert_eq(_manager.get_locale(), "en")
	assert_eq(root.applied_profile["locale_id"], "en")
	assert_true(_manager.finalize_restore().get("ok", false))
	assert_eq(signals, [])

func test_both_chinese_catalogs_translate_all_real_title_buttons_without_english_fallback() -> void:
	assert_true(_initialize().get("ok", false))
	var expected := {
		"zh_CN": ["新建账号", "登录", "画廊", "设定", "关闭游戏"],
		"zh_HK": ["建立帳號", "登入", "圖鑑", "設定", "關閉遊戲"],
	}
	var keys := ["menu.new_account", "menu.login", "menu.gallery", "menu.setting", "menu.shutdown"]
	for locale: String in expected:
		assert_true(_manager.set_locale(locale).get("ok", false))
		for index: int in keys.size():
			assert_eq(_manager.t(keys[index]), expected[locale][index], locale + " " + keys[index])

func test_witnessed_transport_copy_is_catalog_owned_in_all_three_locales() -> void:
	assert_true(_initialize().get("ok", false))
	var keys := ["history", "skip", "auto", "save", "load", "next", "on", "off"]
	var expected := {
		"en": ["History", "Skip", "Auto", "Save", "Load", "Next", "On", "Off"],
		"zh_CN": ["历史", "跳过", "自动", "保存", "读取", "下一步", "开", "关"],
		"zh_HK": ["歷史", "跳過", "自動", "儲存", "載入", "下一步", "開", "關"],
	}
	for locale: String in expected:
		if _manager.get_locale() != locale:
			assert_true(_manager.set_locale(locale).get("ok", false))
		for index: int in keys.size():
			var key: String = "witnessed.transport." + keys[index]
			assert_true(_manager.has_key(key), locale + " " + key)
			assert_eq(_manager.t(key), expected[locale][index], locale + " " + key)

func test_font_choice_publishes_after_durable_commit_without_locale_signal_and_survives_restart() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	var observed: Array = []
	var locales: Array = []
	_profile.preference_changed.connect(func(path: StringName, value: Variant) -> void:
		if path == &"preferences.accessibility.font_style": observed.append([value, root.applied_profile.font_style, _manager.get_presentation_profile().font_style]))
	_manager.locale_changed.connect(func(locale: String) -> void: locales.append(locale))
	assert_true(_manager.set_font_style("readable").get("ok", false))
	assert_eq(observed, [["readable", "readable", "readable"]])
	assert_eq(locales, [], "A font change is not a language change")
	var restarted: Node = autofree(_profile_script.new())
	assert_true(restarted.initialize(_storage_script.new(ROOT, _ops)).get("ok", false))
	assert_eq(restarted.get_preference(&"preferences.accessibility.font_style"), "readable")
	var restarted_locale: Node = autofree(_localization_script.new())
	assert_true(restarted_locale.initialize(restarted).get("ok", false))
	assert_eq(restarted_locale.get_presentation_profile().font_style, "readable")
	assert_true(_manager.set_locale("ja").get("ok", false))
	assert_eq(root.applied_profile.font_style, "readable", "Language changes retain the selected style")
	assert_true(_profile.reset_preferences().get("ok", false))
	assert_eq(root.applied_profile.font_style, "pixel", "Reset refreshes presentation as well as persistence")

func test_font_choice_refusal_rolls_back_roots_profile_and_publication() -> void:
	assert_true(_initialize().get("ok", false))
	var first: FakePresentationRoot = autofree(FakePresentationRoot.new())
	var second: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(first).get("ok", false))
	assert_true(_manager.register_presentation_root(second).get("ok", false))
	var before: Dictionary = _profile.get_profile_snapshot()
	var publications: Array = []
	_profile.preference_changed.connect(func(path: StringName, _value: Variant) -> void: publications.append(path))
	assert_false(_manager.set_font_style("unknown").get("ok", true))
	second.fail_prepare = true
	assert_eq(_manager.set_font_style("readable").get("code"), &"root_prepare_failed")
	second.fail_prepare = false
	second.fail_apply = true
	assert_eq(_manager.set_font_style("readable").get("code"), &"root_apply_failed")
	assert_eq(first.applied_profile.font_style, "pixel")
	assert_eq(second.applied_profile.font_style, "pixel")
	second.fail_apply = false
	_ops.fail_after(_ops.operation_count() + 1)
	assert_false(_manager.set_font_style("readable").get("ok", true))
	assert_eq(first.applied_profile.font_style, "pixel", "A refused durable write restores prior roots")
	assert_eq(second.applied_profile.font_style, "pixel")
	assert_eq(_manager.get_presentation_profile().font_style, "pixel")
	assert_eq(_profile.get_profile_snapshot(), before)
	assert_eq(publications, [])

func test_restore_uses_candidate_font_and_size_with_silent_apply_rollback_and_profile_match() -> void:
	assert_true(_initialize().get("ok", false))
	var root: FakePresentationRoot = autofree(FakePresentationRoot.new())
	assert_true(_manager.register_presentation_root(root).get("ok", false))
	var candidate: Dictionary = _profile.get_profile_snapshot().duplicate(true)
	candidate.preferences.accessibility.font_style = "readable"
	candidate.preferences.accessibility.text_size = 150
	var participant := preload("res://scripts/application/restore/ProfileRestoreParticipant.gd").new(_profile)
	var profile_plan: Dictionary = participant.prepare(candidate)
	assert_true(profile_plan.get("ok", false))
	var locale_participant := preload("res://scripts/application/restore/LocalizationRestoreParticipant.gd").new(_manager)
	var prepared: Dictionary = locale_participant.prepare(profile_plan.value)
	assert_true(prepared.get("ok", false), str(prepared))
	var plan: Dictionary = prepared.value.localization_plan
	assert_false(plan.has("profile_candidate"), "The profile participant already owns the restore candidate")
	assert_eq(plan.presentation_profile.font_style, "readable")
	assert_eq(plan.presentation_profile.text_size, 150)
	assert_eq(_manager.get_presentation_profile().font_style, "pixel", "Candidate remains unpublished")
	assert_eq(_manager.apply_restore_silent(plan).get("code"), &"localization_restore_profile_mismatch")
	var previous_profile: Dictionary = _profile.capture_restore_state()
	var previous_locale: Dictionary = _manager.capture_restore_state()
	var publications: Array = []
	_profile.preference_changed.connect(func(path: StringName, _value: Variant) -> void: publications.append(path))
	assert_true(participant.apply_silent(profile_plan.value.profile_plan).get("ok", false))
	assert_true(locale_participant.apply_silent(plan).get("ok", false))
	assert_eq(root.applied_profile.font_style, "readable")
	assert_eq(root.applied_profile.text_size, 150)
	assert_eq(publications, [])
	assert_true(locale_participant.rollback_silent(previous_locale).get("ok", false))
	assert_true(participant.rollback_silent(previous_profile.value).get("ok", false))
	assert_eq(root.applied_profile.font_style, "pixel")
	assert_eq(root.applied_profile.text_size, 125)
	assert_eq(publications, [])

func test_separate_profile_owners_do_not_share_selected_style() -> void:
	assert_true(_initialize().get("ok", false))
	var other_profile: Node = autofree(_profile_script.new())
	assert_true(other_profile.initialize(_storage_script.new("localization-tests/other", _fake_ops_script.new())).get("ok", false))
	var other_manager: Node = autofree(_localization_script.new())
	assert_true(other_manager.initialize(other_profile).get("ok", false))
	assert_true(_manager.set_font_style("readable").get("ok", false))
	assert_eq(other_manager.prepare_locale("ko").value.presentation_profile.font_style, "pixel")
	assert_eq(other_profile.get_preference(&"preferences.accessibility.font_style"), "pixel")
	for locale: String in ["en", "zh_CN", "zh_HK", "ja", "ko"]:
		assert_true(_manager.set_locale(locale).get("ok", false))
		for key: String in ["settings.accessibility_font_style", "settings.value.pixel", "settings.value.readable"]:
			assert_true(_manager.has_key(key), locale + " " + key)
			assert_false(_manager.t(key).begins_with("[missing"))


func test_packed_ui_requires_one_message_table_per_declared_locale() -> void:
	const CATALOG := preload("res://scripts/localization/LocalizationCatalog.gd")
	var locales := [{"id": "a"}, {"id": "b"}]
	var a := {"locale": "a", "schema_version": 2.0, "messages": {"first": "A"}}
	var b := {"locale": "b", "schema_version": 2.0, "messages": {"first": "B"}}
	assert_true(CATALOG._valid_tables(locales, {"a": a, "b": b}))
	for invalid in [null, [], {}, {"a": a}, {"a": a, "c": b}, {"a": b, "b": a}, {"a": a, "b": []}]:
		assert_false(CATALOG._valid_tables(locales, invalid))
	b.messages = []
	assert_false(CATALOG._valid_tables(locales, {"a": a, "b": b}))


func test_shared_message_order_preserves_empty_values_and_independent_tables() -> void:
	const CATALOG := preload("res://scripts/localization/LocalizationCatalog.gd")
	var data := {"orders": ["x\u001fy", "y\u001fx"],
		"rows": {"a": [0.0, "A\u001f"], "b": [1.0, "B\u001fC"], "c": [0.0, "X\u001fY"]}}
	var tables := CATALOG._unpack_tables(data)
	assert_eq(tables.a.messages, {"x": "A", "y": ""})
	assert_eq(tables.b.messages.keys(), ["y", "x"])
	assert_eq(tables.b.messages.x, "C")
	assert_eq(tables.c.messages.x, "X")
	for invalid in [[0.0, "A"], [-1.0, "A\u001fB"], [2.0, "A\u001fB"], [0.5, "A\u001fB"], [0.0, null]]:
		data.rows.a = invalid
		assert_true(CATALOG._unpack_tables(data).is_empty())


func test_format_reuses_placeholders_without_reusing_values_or_stale_text() -> void:
	assert_true(_initialize().ok)
	var key := "hud.minesweeper_rounds"
	assert_eq(_manager.t(key, {"remaining": 2, "max": 3}), "Minesweeper: 2/3")
	assert_eq(_manager.t(key, {"max": 4, "remaining": 1}), "Minesweeper: 1/4")
	var catalog: Dictionary = _manager.get("_catalog_store").catalogs.en
	catalog[key] = "{count} / {count}"
	assert_eq(_manager.t(key, {"count": 5}), "5 / 5")
	assert_eq(_manager.t(key, {"remaining": 1, "max": 4}), "[format_error:hud.minesweeper_rounds]")
	assert_push_warning_count(1)


func test_format_keeps_parameter_order_and_string_compatible_keys() -> void:
	assert_true(_initialize().ok)
	var key := "hud.minesweeper_rounds"
	var catalog: Dictionary = _manager.get("_catalog_store").catalogs.en
	catalog[key] = "{left}/{right}/{left}"
	assert_eq(_manager.t(key, {"left": "{right}", "right": 4}), "4/4/4")
	assert_eq(_manager.t(key, {"right": 4, "left": "{right}"}), "{right}/4/{right}")
	assert_eq(_manager.t(key, {&"left": true, &"right": "猫"}), "true/猫/true")
	assert_eq(_manager.t(key, {NodePath("right"): 9, "left": 3}), "3/9/3")
	assert_eq(_manager.t(key, {"left": 3, "wrong": 9}), "[format_error:hud.minesweeper_rounds]")
	assert_eq(_manager.t(key, {"left": 3, "right": 9, "extra": 2}), "[format_error:hud.minesweeper_rounds]")
	assert_push_warning_count(1)
