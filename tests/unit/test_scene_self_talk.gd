extends "res://addons/gut/test.gd"
## Synthetic pair semantics; no authored story or adversarial input fixtures.
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const SESSION := preload("res://scripts/narrative/SoloReadingSession.gd")

func test_compiler_pairs_ids_without_an_extra_progression_node() -> void:
	var source := "label fixture\nCaption A. #id:fixture.a\n# self-talk\nThought A. #id:fixture.thought\nCaption B. #id:fixture.b\nreturn\n"
	var result := ADAPTER._compile_scene_programme_source(source, "fixture", ["fixture"], [])
	assert_true(result.ok, str(result))
	if not result.ok: return
	assert_eq(result.value.nodes.size(), 3)
	assert_eq(result.value.nodes[0].line_id, "fixture.a")
	assert_eq(result.value.nodes[0].self_talk.line_id, "fixture.thought")
	assert_eq(result.value.nodes[0].next, 1)
	assert_eq(result.value.nodes[1].line_id, "fixture.b")
	assert_eq(result.value.events.filter(func(row: Dictionary) -> bool: return row.kind == "text").map(
		func(row: Dictionary) -> String: return row.line_id), ["fixture.a", "fixture.thought", "fixture.b"])
	assert_gt(result.value.native_indices[1], result.value.nodes[0].self_talk.native_index)

func test_clear_belongs_to_next_caption_without_a_reading_step() -> void:
	var source := "label fixture\nCaption A. #id:fixture.a\n# self-talk\nThought A. #id:fixture.thought\n# self-talk-clear\nCaption B. #id:fixture.b\nreturn\n"
	var result := ADAPTER._compile_scene_programme_source(source, "fixture", ["fixture"], [])
	assert_true(result.ok, str(result))
	if not result.ok: return
	assert_eq(result.value.nodes.size(), 3)
	assert_true(result.value.nodes[1].self_talk_clear)
	assert_false(result.value.nodes[0].has("self_talk_clear"))

class WitnessProfile extends RefCounted:
	var seen := {}
	func is_caption_variant_witnessed(beat: Dictionary) -> bool:
		return seen.has(beat.line_id)


func test_pair_identity_does_not_replace_primary_identity() -> void:
	var session := SESSION.new()
	var caption := {"line_id": "a", "owning_entry_id": "fixture"}
	var thought := {"line_id": "thought"}
	session._caption_variants_by_line = {"a": caption, "thought": thought}
	session._scene_programmes = {"fixture": {"thoughts": {"a": {"line_id": "thought"}}}}
	assert_eq(session.scene_pair_beats("a"), [caption, thought])
	session.family = "scene"
	var bridge: Node = autofree(load("res://autoload/DialogicBridge.gd").new())
	var profile := WitnessProfile.new()
	bridge._reading_session = session
	bridge._skip_profile = profile
	assert_false(bridge._is_presentation_witnessed({"line_id": "missing"}))
	var identity := {"line_id": "a"}
	profile.seen.a = true
	assert_false(bridge._is_presentation_witnessed(identity))
	profile.seen.thought = true
	assert_true(bridge._is_presentation_witnessed(identity))
	profile.seen.erase("a")
	assert_false(bridge._is_presentation_witnessed(identity))

func test_existing_passage_card_keeps_attached_thought_in_same_step() -> void:
	var catalog := preload("res://scripts/narrative/ScenePassageCatalog.gd")
	var bundle := {"entry_manifest": {"entries": []},
		"caption_registry": {"entries": [{"entry_id": "fixture", "lines": [
			{"line_id": "a", "text": "Caption."}, {"line_id": "thought", "text": "Thought."}]}]},
		"scene_programme": {"entries": [{"entry_id": "fixture", "content_sha256": "synthetic-pair-card", "markers": [
			{"kind": "passage.start", "label": "start", "marker_id": "start", "after_line_id": "", "payload": {"passage_id": "passage.fixture"}},
			{"kind": "passage.finish", "label": "finish", "marker_id": "finish", "after_line_id": "a", "payload": {"passage_id": "passage.fixture"}}]}]}}
	var compiled := {"fixture": {"nodes": [{"kind": "caption", "line_id": "a", "self_talk": {"line_id": "thought", "text": "Thought."}}]}}
	var result: Dictionary = catalog.inspect(bundle, compiled)
	assert_true(result.ok, str(result))
	if not result.ok: return
	var passage: Dictionary = result.value.records["passage.fixture"]
	assert_eq(passage.line_ids, ["a"])
	assert_eq(passage.captions.size(), 1)
	assert_eq(passage.captions[0].self_talk.line_id, "thought")
	var bridge: Node = add_child_autofree(load("res://autoload/DialogicBridge.gd").new())
	bridge._reached_replay = {"passage": passage, "passage_index": 0, "token": "fixture-replay"}
	var card: Dictionary = bridge._scene_passage_replay_card()
	assert_eq(card.body, "Caption.\n\nThought.")
	assert_eq(card.receipt.line_id, "a")

class HistoryBridge extends "res://autoload/DialogicBridge.gd":
	var encountered := [{"line_id": "caption", "text": "Caption."},
		{"line_id": "thought", "text": "Thought.", "self_talk": true}]
	func can_capture_reading_checkpoint() -> bool:
		return true
	func _scene_day_history(_frontier: Dictionary) -> Dictionary:
		return {"ok": true, "value": {"captions": encountered.duplicate(true)}}

func test_public_history_includes_thoughts_in_encountered_order() -> void:
	var bridge: Node = add_child_autofree(HistoryBridge.new())
	bridge._reading_session = SESSION.new()
	bridge._reading_session.family = "scene"
	bridge._reading_session.command_id = "fixture-history"
	var result: Dictionary = bridge.get_reading_history()
	assert_true(result.ok)
	assert_eq(result.value.captions.map(func(row: Dictionary) -> String: return row.line_id), ["caption", "thought"])
	assert_eq(bridge.encountered.map(func(row: Dictionary) -> String: return row.line_id), ["caption", "thought"])

func test_current_thought_projection_does_not_change_encountered_history() -> void:
	var session := SESSION.new()
	session.latest_entry = "fixture"
	session.ledger = NarrativeCaptionLedger.new()
	session._scene_programmes = {"fixture": {"thoughts": {"a": {"line_id": "thought_a", "text": "Thought A."},
		"c": {"line_id": "thought_c", "text": "Thought C."}}}}
	session.player_progress = {"history_sections": [{"checkpoint_id": "a", "last_line_id": "thought_a"}, {"checkpoint_id": "c", "last_line_id": "thought_c"}]}
	var history: Dictionary = session.player_progress.duplicate(true)
	var first: Dictionary = session.project_self_talk({"line_id": "a"})
	assert_eq(first.value.rows, [{"id": "thought_a", "text": "Thought A."}])
	assert_eq(session.project_self_talk({"line_id": "a"}), first, "refresh preserves current thought")
	var empty: Dictionary = session.project_self_talk({"line_id": "b"})
	assert_eq(empty.value.rows, [])
	assert_eq(empty.value.current_thought, "")
	var next: Dictionary = session.project_self_talk({"line_id": "c"})
	assert_eq(next.value.rows, [{"id": "thought_c", "text": "Thought C."}])
	assert_eq(session.player_progress, history)
