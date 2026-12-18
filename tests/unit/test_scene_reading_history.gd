extends "res://addons/gut/test.gd"

const HISTORY := preload("res://scripts/narrative/SceneReadingHistory.gd")
const TRAVERSAL := preload("res://scripts/narrative/ReadingTraversalOperation.gd")

const OWNERS := {"a": "selected", "thought": "selected", "b": "selected", "c": "selected",
	"unread": "other", "end": "ending"}
const TABLES := {"targets": {"end": {"target": {"entry_id": "ending"}}},
	"markers": {"leave": {"marker": {"kind": "scene.transition", "payload": {"target_id": "end"}}}}}

func _beats() -> Dictionary:
	var beats := {}
	for id: String in OWNERS:
		beats[id] = {"beat_id": "beat." + id, "owning_entry_id": OWNERS[id]}
	return beats

func _programme(entry_id: String) -> Dictionary:
	var nodes := [{"kind": "caption", "line_id": "end", "next": 1}, {"kind": "completion"}]
	if entry_id == "selected":
		nodes = [{"kind": "caption", "line_id": "a", "next": 1, "self_talk": {"line_id": "thought"}},
			{"kind": "caption", "line_id": "b", "next": 2},
			{"kind": "caption", "line_id": "c", "next": 3},
			{"kind": "control", "marker_id": "leave"}]
	var texts := {"end": "End"} if entry_id == "ending" else {"a": "A", "thought": "Thought", "b": "B", "c": "C"}
	var positions := {"end": 0} if entry_id == "ending" else {"a": 0, "b": 1, "c": 2}
	return {"ok": true, "value": {"nodes": nodes, "text_by_line": texts, "caption_nodes": positions}}

func test_mid_block_endpoint_reconstructs_only_the_selected_prefix() -> void:
	var beats := _beats()
	var before := beats.duplicate(true)
	var result := HISTORY.project_blocks([{"checkpoint_id": "a", "last_line_id": "b"}], beats, TABLES, _programme)
	assert_true(result.ok)
	assert_eq(result.value.captions.map(func(row: Dictionary) -> String: return row.line_id), ["a", "thought", "b"])
	assert_false(result.value.captions[0].has("self_talk"))
	assert_true(result.value.captions[1].self_talk)
	assert_eq(result.value.captions[1].text, "Thought")
	assert_eq(result.value.captions[1].beat_id, "beat.thought")
	result.value.captions[0].text = "mutation"
	assert_eq(beats, before)

func test_block_can_cross_an_ordinary_passage_without_entering_another_branch() -> void:
	var result := HISTORY.project_blocks([{"checkpoint_id": "b", "last_line_id": "end"}], _beats(), TABLES, _programme)
	assert_true(result.ok)
	assert_eq(result.value.captions.map(func(row: Dictionary) -> String: return row.line_id), ["b", "c", "end"])
	assert_eq(result.value.captions.back().text, "End")

func test_attached_thought_cannot_start_a_checkpoint() -> void:
	var result := HISTORY.project_blocks([{"checkpoint_id": "thought", "last_line_id": "b"}], _beats(), TABLES, _programme)
	assert_eq(result, {"ok": false, "code": &"history_path_unavailable"})

func test_return_to_a_passage_can_reach_an_unvisited_prefix_before_stopping_at_a_cycle() -> void:
	var tables := TABLES.duplicate(true)
	tables.targets["back"] = {"target": {"entry_id": "selected"}}
	tables.markers["return"] = {"marker": {"kind": "scene.transition", "payload": {"target_id": "back"}}}
	var calls: Array[String] = []
	var programme := func(entry_id: String) -> Dictionary:
		calls.append(entry_id)
		if calls.size() > 3: return {"ok": false, "code": &"unexpected_reload"}
		var result := _programme(entry_id)
		if entry_id == "ending": result.value.nodes[1] = {"kind": "control", "marker_id": "return"}
		return result
	var prefix := HISTORY.project_blocks([{"checkpoint_id": "b", "last_line_id": "thought"}], _beats(), tables, programme)
	assert_true(prefix.ok)
	assert_eq(prefix.value.captions.map(func(row: Dictionary) -> String: return row.line_id), ["b", "c", "end", "a", "thought"])
	calls.clear()
	var result := HISTORY.project_blocks([{"checkpoint_id": "a", "last_line_id": "unread"}], _beats(), tables, programme)
	assert_eq(result, {"ok": false, "code": &"history_path_unavailable"})
	assert_eq(calls, ["selected", "ending", "selected"])

func test_repeated_sections_end_independently_at_caption_or_attached_thought() -> void:
	var result := HISTORY.project_blocks([{"checkpoint_id": "a", "last_line_id": "a"},
		{"checkpoint_id": "a", "last_line_id": "thought"}], _beats(), TABLES, _programme)
	assert_true(result.ok)
	assert_eq(result.value.captions.map(func(row: Dictionary) -> String: return row.line_id), ["a", "a", "thought"])
	assert_true(result.value.captions.back().self_talk)

func test_absent_endpoints_skip_the_section_and_unreachable_registered_endpoints_fail() -> void:
	var skipped := HISTORY.project_blocks([{"checkpoint_id": "missing", "last_line_id": "end"}], _beats(), TABLES, _programme)
	assert_true(skipped.ok)
	assert_eq(skipped.value.captions, [])
	var unreachable := HISTORY.project_blocks([{"checkpoint_id": "a", "last_line_id": "unread"}], _beats(), TABLES, _programme)
	assert_false(unreachable.ok)
	assert_eq(unreachable.code, &"history_path_unavailable")

func test_progress_is_three_fixed_size_blocks_after_long_play() -> void:
	var progress := {}
	for block: int in 5:
		for line: int in 1000:
			TRAVERSAL.append_player_caption(progress, "entry", "%d:%d" % [block, line], 1, line == 0)
	assert_true(TRAVERSAL.valid_player_progress(progress))
	assert_eq(progress.history_sections, [
		{"checkpoint_id": "2:0", "last_line_id": "2:999"},
		{"checkpoint_id": "3:0", "last_line_id": "3:999"},
		{"checkpoint_id": "4:0", "last_line_id": "4:999"}])
	progress.history_sections[0]["text"] = "must not persist"
	assert_false(TRAVERSAL.valid_player_progress(progress))
