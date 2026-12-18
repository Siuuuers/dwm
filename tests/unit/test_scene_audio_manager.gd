extends "res://addons/gut/test.gd"
## Owner tests only: the registration seam is NOT canonical installation or
## Save/Load acceptance. A owns the connected fresh-process journey.

const MANIFEST = preload("res://scripts/data/AudioManifest.gd")
const GATE = preload("res://tests/support/FakeApplicationMutationGate.gd")
const ASSET_PATH: String = "res://audio/bgm/story_theme.nsf"
const ASSET_HASH: String = "cd59503c221ec4e5b7949008642aabd6f4a3f5df748452e2564e80909903eac8"
const NATIVE_CUE := "res://tests/fixtures/audio/confirm.nsfe"

class TestProfile extends Node:
	func get_preference(_path: StringName, default_value: Variant = null) -> Variant:
		return default_value

class RegisteredManager extends "res://autoload/AudioManager.gd":
	var registration: Dictionary = {}
	func _init(port: RefCounted) -> void:
		super(port)
	func _installed_scene_registration() -> Dictionary:
		return {"ok": true, "value": registration}

class NativeCueProbe extends "res://scripts/audio/AudioPlaybackPort.gd":
	var refuse_cue := true

	func play(player_id: StringName, from_position: float = 0.0) -> Dictionary:
		if refuse_cue and player_id == &"SFX0":
			refuse_cue = false
			return {"ok": false, "code": &"injected_audio_failure"}
		return super.play(player_id, from_position)


class RestoreProbe extends "res://tests/support/FakeAudioPlaybackPort.gd":
	var refuse_restore: bool = false
	func restore_runtime(backup: Dictionary) -> Dictionary:
		if refuse_restore:
			return {"ok": false, "code": &"injected_audio_failure"}
		return super.restore_runtime(backup)

var _manager: RegisteredManager
var _port: RestoreProbe


func before_each() -> void:
	_port = RestoreProbe.new()
	_manager = RegisteredManager.new(_port)
	_manager.registration = _registration()
	add_child_autofree(_manager)
	var profile: TestProfile = TestProfile.new()
	add_child_autofree(profile)
	assert_true(_manager.initialize(profile).get("ok", false))


func test_native_scene_music_pause_sfx_and_shutdown_use_live_manager() -> void:
	if not ClassDB.class_exists("VGMStream"):
		pending("Native playback requires the shipped Linux or Windows x86_64 player")
		return
	var port := NativeCueProbe.new()
	var manager := RegisteredManager.new(port)
	add_child_autofree(manager)
	var profile := TestProfile.new()
	add_child_autofree(profile)
	manager.registration = _registration()
	var catalogue: Dictionary = manager.registration.audio_catalogue
	catalogue.schema_version = 3
	catalogue.assets.append({"asset_id": "TEST.audio.asset.02", "path": NATIVE_CUE,
		"sha256": FileAccess.get_sha256(NATIVE_CUE), "duration_ms": 399})
	catalogue.plans[0].music = "TEST.audio.asset.01"
	catalogue.plans[0].ambience_asset_id = null
	catalogue.plans[0].load_anchor_ms = 0
	assert_true(manager.initialize(profile).ok)
	var context: Dictionary = MANIFEST.make_named_presentation_context(manager.registration, "TEST.audio.01", "admission.native")
	assert_true(context.ok, str(context))
	if not context.ok:
		await manager.shutdown()
		return
	var prepared: Dictionary = manager.prepare_scene_admission(context.value)
	assert_true(prepared.ok, str(prepared))
	if not prepared.ok:
		await manager.shutdown()
		return
	var admitted: Dictionary = manager.apply_scene_admission(prepared.value)
	assert_true(admitted.ok, str(admitted))
	if not admitted.ok:
		await manager.shutdown()
		return
	var music: AudioStreamPlayer = port._players[&"MusicB"]
	assert_true(music.playing)
	assert_true(music.stream.is_class("VGMStream"))
	var playback: WeakRef = weakref(music.get_stream_playback())
	var handle := {"generation": 1, "handle_id": "native.manager.pause",
		"holder": &"native_manager_test", "reason": &"universal_pause"}
	assert_true(manager.begin_suspend(handle).ok)
	assert_true(music.stream_paused)
	assert_eq(music.get_stream_playback(), playback.get_ref())
	assert_true(manager.resume(handle).ok)
	assert_false(music.stream_paused)
	assert_eq(music.get_stream_playback(), playback.get_ref())
	assert_eq(manager.play_scene_sfx("TEST.audio.asset.02").code, &"injected_audio_failure")
	assert_same(music.get_stream_playback(), playback.get_ref())
	assert_null(port._players[&"SFX0"].stream)
	assert_true(manager.play_scene_sfx("TEST.audio.asset.02").ok)
	var cue: AudioStreamPlayer = port._players[&"SFX0"]
	assert_true(cue.playing)
	assert_true(cue.stream.is_class("VGMStream"))
	await get_tree().create_timer(0.8).timeout
	assert_false(cue.playing, "the native one-shot reaches its finite endpoint")
	assert_true(music.playing, "the native music continues looping")
	var title: Dictionary = manager.play_title_music()
	assert_true(title.ok, str(title))
	var menu_player: AudioStreamPlayer = port._players[manager._music_player]
	assert_true(menu_player.playing)
	assert_eq(menu_player.stream, load("res://audio/bgm/menu_theme.nsf"))
	var menu_playback: WeakRef = weakref(menu_player.get_stream_playback())
	assert_true(manager.play_title_music().ok)
	assert_eq(menu_player.get_stream_playback(), menu_playback.get_ref(), "the active title track keeps its playhead")
	var stopped: Dictionary = await manager.shutdown()
	assert_true(stopped.ok, str(stopped))
	assert_null(playback.get_ref())
	assert_null(menu_playback.get_ref(), "shutdown observes native playback release")


func _registration() -> Dictionary:
	return {
		"kind": "scene_reading_registration", "schema_version": 3,
		"entry_manifest": {"entries": [{"entry_id": "scene.test.a"}, {"entry_id": "scene.test.b"}]},
		"audio_catalogue": {
			"kind": "scene_audio_catalogue", "schema_version": 1,
			"assets": [{"asset_id": "TEST.audio.asset.01", "path": ASSET_PATH,
				"sha256": ASSET_HASH, "duration_ms": 0}],
			"plans": [{"plan_id": "TEST.audio.01", "revision": 1, "variant_id": "base",
				"ambience_asset_id": "TEST.audio.asset.01", "entrance_ms": 0,
				"load_anchor_id": "load.01", "load_anchor_ms": 1000,
				"authorial": true, "essential": false, "missing_media": "silence",
				"music": null, "cues": []}],
			"bindings": [{"entry_id": "scene.test.a", "plan_id": null},
				{"entry_id": "scene.test.b", "plan_id": "TEST.audio.01"}],
		},
	}


func _context(entry: String = "scene.test.b", receipt: String = "admission.test.1") -> Dictionary:
	var made: Dictionary = MANIFEST.make_scene_context(_manager.registration, entry, receipt)
	assert_true(made.get("ok", false), str(made))
	return made.get("value", {})


func _admit(context: Dictionary) -> Dictionary:
	var prepared: Dictionary = _manager.prepare_scene_admission(context)
	assert_true(prepared.get("ok", false), str(prepared))
	return _manager.apply_scene_admission(prepared.get("value", {}))


func _profile_snapshot() -> Dictionary:
	return {"preferences": {"audio": {
		"master_volume": 1.0, "master_muted": false,
		"music_volume": 0.8, "music_muted": false,
		"ambience_volume": 0.65, "ambience_muted": false,
		"sfx_volume": 0.8, "sfx_muted": false,
		"mute_when_inactive": true, "output_mode": "stereo",
	}}}


func _assert_long_lived_silence() -> void:
	for id: StringName in [&"MusicA", &"MusicB", &"AmbienceA", &"AmbienceB"]:
		assert_false(_port.players[id].playing)
		assert_null(_port.players[id].stream)


func test_prepare_loads_registered_asset_without_changing_playback_or_semantics() -> void:
	var before: Dictionary = _manager.capture_restore_state().value
	var start: int = _port.operations.size()
	var context: Dictionary = _context().duplicate(true)
	var prepared: Dictionary = _manager.prepare_scene_admission(context)
	assert_true(prepared.get("ok", false), str(prepared))
	for operation: Dictionary in _port.operations.slice(start):
		assert_eq(operation.operation, &"load_stream")
	assert_eq(_manager.capture_restore_state().value, before)
	context.selection.anchor_id = "tampered"
	assert_eq(prepared.value.snapshot.selection.anchor_id, "load.01", "prepared input is detached")


func test_admission_rechecks_mutable_registration_even_with_same_snapshot() -> void:
	var prepared: Dictionary = _manager.prepare_scene_admission(_context())
	assert_true(prepared.ok)
	_manager.registration.audio_catalogue.plans[0].entrance_ms = 500
	var result: Dictionary = _manager.apply_scene_admission(prepared.value)
	assert_eq(result.code, &"scene_audio_registration_mismatch")


func test_admission_rechecks_replaced_snapshot_and_registration() -> void:
	var selected := DialogicEntryManifest.scene_registration()
	assert_true(selected.ok)
	if not selected.ok: return
	_manager.registration = selected.value
	var binding: Dictionary = selected.value.audio_catalogue.bindings[0]
	var context := _context(binding.entry_id)
	var prepared: Dictionary = _manager.prepare_scene_admission(context)
	assert_true(prepared.ok)
	if not prepared.ok: return
	assert_same(prepared.value.snapshot, context)
	var copy := context.duplicate(true)
	copy.schema_version = 1.0
	assert_eq(_manager.apply_scene_admission({"snapshot": copy}).code, &"invalid_scene_audio_context")
	assert_true(_manager.apply_scene_admission(prepared.value).ok)
	_manager.registration = _registration()
	assert_eq(_manager.apply_scene_admission(prepared.value).code, &"scene_audio_registration_mismatch")


func test_forward_zero_is_idempotent_but_restore_uses_authored_one_second() -> void:
	var context: Dictionary = _context()
	assert_true(_admit(context).get("ok", false))
	assert_eq(_port.players[&"AmbienceA"].playback_position, 0.0)
	_port.players[&"AmbienceA"].playback_position = 2.75
	var prepared: Dictionary = _manager.prepare_scene_admission(context)
	var count: int = _port.operations.size()
	assert_true(_manager.apply_scene_admission(prepared.value).get("unchanged", false))
	assert_eq(_port.operations.size(), count)
	assert_eq(_port.players[&"AmbienceA"].playback_position, 2.75)
	var restored: Dictionary = _manager.prepare_semantic_restore(context, _profile_snapshot())
	assert_true(restored.get("ok", false), str(restored))
	watch_signals(_manager)
	assert_true(_manager.apply_restore_silent(restored.value).get("ok", false))
	assert_eq(_port.players[&"AmbienceA"].playback_position, 1.0)
	assert_true(restored.value.snapshot.selection.is_read_only())
	assert_eq(_manager.get_semantic_audio_context(), context)
	assert_signal_not_emitted(_manager, "music_context_changed")
	assert_signal_not_emitted(_manager, "ambience_context_changed")
	assert_true(_manager.finalize_restore().get("ok", false))
	var current: Dictionary = _manager.get_semantic_audio_context()
	assert_true(current.is_read_only())
	assert_true(current.selection.is_read_only())
	assert_same(current, _manager.get_semantic_audio_context())


func test_new_admission_receipt_restarts_same_plan_at_entrance() -> void:
	assert_true(_admit(_context()).get("ok", false))
	_port.players[&"AmbienceA"].playback_position = 2.75
	var next: Dictionary = _context("scene.test.b", "admission.test.2")
	assert_true(_admit(next).get("ok", false))
	assert_eq(_port.players[&"AmbienceA"].playback_position, 0.0)
	assert_eq(_manager.get_semantic_audio_context(), next)

func test_new_run_restore_path_uses_entrance_then_explicit_load_uses_anchor() -> void:
	var context: Dictionary = _context()
	var preferences: Dictionary = _profile_snapshot()
	preferences["scene_audio_mode"] = "entry"
	var initial: Dictionary = _manager.prepare_semantic_restore(context, preferences)
	assert_true(initial.get("ok", false), str(initial))
	assert_true(_manager.apply_restore_silent(initial.value).get("ok", false))
	assert_eq(_port.players[&"AmbienceA"].playback_position, 0.0)
	assert_eq(_manager.get_semantic_audio_context(), context)
	assert_true(_manager.finalize_restore().get("ok", false))
	var loaded: Dictionary = _manager.prepare_semantic_restore(context, _profile_snapshot())
	assert_true(loaded.get("ok", false), str(loaded))
	assert_true(_manager.apply_restore_silent(loaded.value).get("ok", false))
	assert_eq(_port.players[&"AmbienceA"].playback_position, 1.0, "Load of the same initial admission uses its anchor")
	assert_false(_manager.get_semantic_audio_context().has("scene_audio_mode"))

func test_invalid_restore_mode_refuses_before_any_output_mutation() -> void:
	var context: Dictionary = _context()
	assert_true(_admit(context).get("ok", false))
	var before: Dictionary = _manager.capture_restore_state().value
	var preferences: Dictionary = _profile_snapshot()
	preferences["scene_audio_mode"] = "invalid"
	assert_false(_manager.prepare_semantic_restore(context, preferences).get("ok", true))
	var prepared: Dictionary = _manager.prepare_semantic_restore(context, _profile_snapshot())
	assert_true(prepared.get("ok", false))
	prepared.value["scene_audio_mode"] = "invalid"
	assert_false(_manager.apply_restore_silent(prepared.value).get("ok", true))
	assert_eq(_manager.capture_restore_state().value, before)


func test_explicit_silent_binding_clears_previous_audio_without_warning() -> void:
	assert_true(_admit(_context()).get("ok", false))
	watch_signals(_manager)
	var silent: Dictionary = _context("scene.test.a", "admission.test.2")
	assert_true(_admit(silent).get("ok", false))
	_assert_long_lived_silence()
	assert_eq(_manager.get_semantic_audio_context(), silent)
	assert_signal_not_emitted(_manager, "audio_warning")


func test_missing_registered_media_adopts_semantics_with_silence_and_warning() -> void:
	assert_true(_admit(_context()).get("ok", false))
	_manager.registration.audio_catalogue.assets[0].path = "res://audio/bgm/absent_scene_bed.nsf"
	var missing: Dictionary = _context("scene.test.b", "admission.test.2")
	watch_signals(_manager)
	assert_true(_admit(missing).get("ok", false))
	_assert_long_lived_silence()
	assert_eq(_manager.get_semantic_audio_context(), missing)
	assert_signal_emitted(_manager, "audio_warning")
	var warnings: Array = get_signal_parameters(_manager, "audio_warning")
	assert_eq(warnings[0].code, &"missing_audio")
	assert_eq(warnings[0].semantic_id, "TEST.audio.asset.01")


func test_present_wrong_digest_refuses_before_any_port_mutation() -> void:
	_manager.registration.audio_catalogue.assets[0].sha256 = "0".repeat(64)
	var context: Dictionary = _context()
	var before: Dictionary = _manager.capture_restore_state().value
	var count: int = _port.operations.size()
	assert_eq(_manager.prepare_scene_admission(context).get("code"), &"scene_audio_asset_digest_mismatch")
	assert_eq(_manager.apply_scene_admission({"snapshot": context}).get("code"), &"scene_audio_asset_digest_mismatch")
	assert_eq(_port.operations.size(), count)
	assert_eq(_manager.capture_restore_state().value, before)


func test_wrong_registration_or_selection_refuses_without_playback_changes() -> void:
	var context: Dictionary = _context()
	var wrong_registration: Dictionary = context.duplicate(true)
	wrong_registration.registration_sha256 = "0".repeat(64)
	var wrong_selection: Dictionary = context.duplicate(true)
	wrong_selection.selection.anchor_id = "unregistered"
	var count: int = _port.operations.size()
	assert_false(_manager.prepare_scene_admission(wrong_registration).get("ok", true))
	assert_false(_manager.apply_scene_admission({"snapshot": wrong_selection}).get("ok", true))
	assert_eq(_port.operations.size(), count)
	_assert_long_lived_silence()


func test_partial_apply_failure_restores_prior_physical_and_semantic_state() -> void:
	assert_true(_admit(_context()).get("ok", false))
	_port.players[&"AmbienceA"].playback_position = 2.75
	var before: Dictionary = _manager.capture_restore_state().value
	var plan: Dictionary = _manager.prepare_scene_admission(_context("scene.test.b", "admission.test.2"))
	_port.fail_next(&"play", &"AmbienceA")
	assert_eq(_manager.apply_scene_admission(plan.value).get("code"), &"injected_audio_failure")
	assert_eq(_manager.capture_restore_state().value, before)


func test_failed_compensation_latches_fatal_and_shared_recovery() -> void:
	var gate: RefCounted = GATE.new()
	assert_true(_manager.configure_mutation_gate(gate).get("ok", false))
	assert_true(_admit(_context()).get("ok", false))
	var plan: Dictionary = _manager.prepare_scene_admission(_context("scene.test.b", "admission.test.2"))
	_port.fail_next(&"play", &"AmbienceA")
	_port.refuse_restore = true
	var failed: Dictionary = _manager.apply_scene_admission(plan.value)
	assert_eq(failed.get("code"), &"audio_runtime_indeterminate")
	assert_true(failed.get("fatal", false))
	assert_true(gate.is_fatal_latched())
	assert_eq(_manager.prepare_scene_admission(_context()).get("code"), &"audio_runtime_indeterminate")


func test_legacy_restore_can_replace_scene_and_rollback_recovers_scene_playhead() -> void:
	assert_true(_admit(_context()).get("ok", false))
	_port.players[&"AmbienceA"].playback_position = 2.75
	var before: Dictionary = _manager.capture_restore_state().value
	var legacy: Dictionary = {"music_context_id": "menu", "music_context": {},
		"ambience_context_id": "rain", "ambience_context": {}}
	var plan: Dictionary = _manager.prepare_semantic_restore(legacy, _profile_snapshot())
	assert_true(plan.get("ok", false), str(plan))
	assert_true(_manager.apply_restore_silent(plan.value).get("ok", false))
	assert_eq(_manager.get_semantic_audio_context(), legacy)
	assert_eq(_port.players[_manager._music_player].playback_position, 0.0)
	assert_eq(_port.players[_manager._ambience_player].playback_position, 0.0)
	assert_true(_manager.rollback_restore_silent(before).get("ok", false))
	assert_eq(_manager.capture_restore_state().value, before)


func _use_music_bed() -> void:
	_manager.registration.audio_catalogue.schema_version = 2
	_manager.registration.audio_catalogue.plans[0].ambience_asset_id = null
	_manager.registration.audio_catalogue.plans[0].music = "TEST.audio.asset.01"


func test_music_bed_uses_music_player_and_restores_authored_anchor() -> void:
	_use_music_bed()
	var context: Dictionary = _context()
	assert_true(_admit(context).get("ok", false))
	assert_true(_port.players[&"MusicA"].playing)
	assert_eq(_port.players[&"MusicA"].playback_position, 0.0)
	assert_false(_port.players[&"AmbienceA"].playing)
	assert_null(_port.players[&"AmbienceA"].stream)
	_port.players[&"MusicA"].playback_position = 2.75
	var restore: Dictionary = _manager.prepare_semantic_restore(context, _profile_snapshot())
	assert_true(restore.get("ok", false))
	assert_true(_manager.apply_restore_silent(restore.value).get("ok", false))
	assert_eq(_port.players[&"MusicA"].playback_position, 1.0)
	assert_eq(_manager.get_semantic_audio_context(), context)
	assert_true(_manager.finalize_restore().get("ok", false))
	var silent: Dictionary = _context("scene.test.a", "admission.music.silent")
	assert_true(_admit(silent).get("ok", false))
	_assert_long_lived_silence()


func test_inline_music_apply_failure_restarts_prior_cue_at_authored_entrance() -> void:
	_inline_registration()
	_manager.registration.audio_catalogue.plans[0].entrance_ms = 1250
	assert_true(_inline_admit("TEST.audio.01", 0.8).get("ok", false))
	_port.players[&"MusicB"].playback_position = 2.75
	_port.players[&"MusicB"].db = -20.0
	var before: Dictionary = _manager.get_semantic_audio_context()
	_port.fail_next(&"play", &"MusicA")
	assert_eq(_inline_admit("TEST.audio.02", 0.8).get("code"), &"injected_audio_failure")
	assert_eq(_manager.get_semantic_audio_context(), before)
	assert_true(_port.players[&"MusicB"].playing)
	assert_eq(_port.players[&"MusicB"].playback_position, 1.25)
	assert_eq(_port.players[&"MusicB"].db, -6.0)
	assert_false(_port.players[&"MusicA"].playing)
	assert_null(_port.players[&"MusicA"].stream)
	assert_false(_port.active_tweens.has(&"music"))



func _inline_registration() -> void:
	_manager.registration.audio_catalogue.schema_version = 3
	var catalogue: Dictionary = _manager.registration.audio_catalogue
	catalogue.assets[0]["gain_db"] = -6.0
	catalogue.plans[0].music = catalogue.plans[0].ambience_asset_id
	catalogue.plans[0].ambience_asset_id = null
	var second: Dictionary = catalogue.plans[0].duplicate(true)
	second.plan_id = "TEST.audio.02"
	catalogue.plans.append(second)


func _inline_admit(plan_id: String, fade: float = 0.0, occurrence: String = "admission.inline") -> Dictionary:
	var context: Dictionary = MANIFEST.make_named_presentation_context(_manager.registration, plan_id, occurrence)
	assert_true(context.ok, str(context))
	var prepared: Dictionary = _manager.prepare_scene_admission(context.value, fade)
	assert_true(prepared.ok, str(prepared))
	return _manager.apply_scene_admission(prepared.value)


func test_inline_same_music_across_occurrences_keeps_playhead_and_gain() -> void:
	_inline_registration()
	assert_true(_inline_admit("TEST.audio.01").ok)
	assert_true(_port.players[&"MusicB"].playing)
	assert_eq(_port.players[&"MusicB"].db, -6.0)
	_port.players[&"MusicB"].playback_position = 2.5
	var operations := _port.operations.size()
	assert_true(_inline_admit("TEST.audio.01", 0.5, "admission.next").unchanged)
	assert_eq(_port.operations.size(), operations, "same selection uses cached media without playback work")
	assert_eq(_port.players[&"MusicB"].playback_position, 2.5)
	assert_eq(_manager.get_semantic_audio_context().admission_receipt_id, "admission.next")


func test_inline_crossfade_stop_and_superseding_play_keep_only_latest_track() -> void:
	_inline_registration()
	assert_true(_inline_admit("TEST.audio.01").ok)
	assert_true(_inline_admit("TEST.audio.02", 0.8).ok)
	assert_eq(_manager.get_semantic_audio_context().selection.plan_id, "TEST.audio.02")
	assert_true(_port.players[&"MusicA"].playing)
	assert_true(_port.players[&"MusicB"].playing)
	assert_eq(_port.active_tweens[&"music"].duration, 0.8)
	assert_true(_inline_admit("", 0.4).ok)
	assert_null(_manager.get_semantic_audio_context().selection, "fade-out selects silence immediately")
	assert_eq(_port.active_tweens[&"music"].tracks.size(), 2, "stop fades both participants")
	assert_true(_inline_admit("TEST.audio.01", 0.2).ok)
	assert_true(_port.complete_tween(&"music").ok)
	assert_true(_port.players[&"MusicB"].playing)
	assert_eq(_port.players[&"MusicB"].db, -6.0)
	assert_false(_port.players[&"MusicA"].playing)
	assert_null(_port.players[&"MusicA"].stream)
	assert_true(_port.active_tweens.is_empty())
	assert_eq(_manager.get_semantic_audio_context().selection.plan_id, "TEST.audio.01")
	assert_true(_inline_admit("").ok)
	_assert_long_lived_silence()


func test_inline_sfx_allocates_transient_players_and_preserves_music_and_output() -> void:
	_inline_registration()
	assert_true(_inline_admit("TEST.audio.01").ok)
	var semantic: Dictionary = _manager.get_semantic_audio_context()
	var output: Dictionary = _port.bus_states.duplicate(true)
	assert_true(_manager.play_scene_sfx("TEST.audio.asset.01").ok)
	assert_true(_port.players[&"SFX0"].playing)
	assert_eq(_port.players[&"SFX0"].db, -6.0)
	assert_true(_port.players[&"MusicB"].playing)
	assert_eq(_manager.get_semantic_audio_context(), semantic)
	assert_eq(_port.bus_states, output)
	assert_true(_manager.play_scene_sfx("TEST.audio.asset.01").ok)
	assert_true(_port.players[&"SFX1"].playing, "a genuine later encounter can play again")


func test_inline_load_during_fades_restores_selection_at_start_and_clears_transients() -> void:
	_inline_registration()
	assert_true(_inline_admit("TEST.audio.01").ok)
	assert_true(_inline_admit("TEST.audio.02", 0.8).ok)
	assert_true(_manager.play_scene_sfx("TEST.audio.asset.01").ok)
	var context: Dictionary = _manager.get_semantic_audio_context()
	var plan: Dictionary = _manager.prepare_semantic_restore(context, _profile_snapshot())
	assert_true(plan.ok)
	assert_true(_manager.apply_restore_silent(plan.value).ok)
	assert_true(_port.active_tweens.is_empty())
	assert_true(_port.players[&"MusicA"].playing)
	assert_false(_port.players[&"MusicB"].playing)
	assert_eq(_port.players[&"MusicA"].playback_position, 0.0, "inline load uses authored entrance, never prior playhead or old anchor")
	assert_false(_port.players[&"SFX0"].playing)
	assert_eq(_manager.get_semantic_audio_context(), context)
	assert_true(_manager.finalize_restore().ok)
	assert_true(_inline_admit("", 0.4).ok)
	plan = _manager.prepare_semantic_restore(_manager.get_semantic_audio_context(), _profile_snapshot())
	assert_true(plan.ok)
	assert_true(_manager.apply_restore_silent(plan.value).ok)
	_assert_long_lived_silence()
	assert_true(_port.active_tweens.is_empty())


func test_cached_stream_must_match_each_requested_duration() -> void:
	var asset: Dictionary = _manager.registration.audio_catalogue.assets[0]
	var first := _manager._prepare_scene_asset(asset)
	assert_true(first.ok)
	var calls := _port.operations.size()
	var different := asset.merged({"duration_ms": 1000}, true)
	assert_eq(_manager._prepare_scene_asset(different).code, &"scene_audio_duration_mismatch")
	assert_same(_manager._prepare_scene_asset(asset).value.stream, first.value.stream)
	assert_eq(_port.operations.size(), calls)
