extends GutTest
## Replaceable draft DTL exercises the real native compiler, not copied library prose.
const WEEK := preload("res://tools/authoring/AuthoredWeekRegistration.gd")
const ADAPTER := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd")
const LIBRARY := preload("res://scripts/narrative/DialogueLibraryCatalogue.gd")
const WITNESS := preload("res://scripts/profile/CaptionWitnessLedger.gd")
const SOURCE := preload("res://tools/authoring/DtlStorySource.gd")
const STORY_TEXT := preload("res://scripts/localization/StoryLocalization.gd")
const FIRST := "draft.first"
const SECOND := "draft.second"
const CHECKPOINT := "draft.checkpoint"
const FIRST_GROUP := '# story passage {"id":"draft.checkpoint","title_key":"draft","requirements":{"all":[{"label":"choice"},{"any":[{"label":"won"},{"label":"clean"}]}]}}'
const SECOND_GROUP := '# story passage {"id":"draft.checkpoint","title_key":"draft"}'
const DTL := "label draft.first\n# story entry day=1 start\n" + FIRST_GROUP + "\n# checkpoint draft.checkpoint\nDraft caption. #id:draft.caption\n# self-talk\nDraft thought. #id:draft.thought\nRetained caption. #id:draft.retained\nreturn\nlabel draft.second\n# story entry day=1\n" + SECOND_GROUP + "\nLater draft. #id:draft.later\nreturn\n"

func after_each() -> void:
	assert_true(LIBRARY.configure([], [], {}).ok)

func _compile(text: String = DTL, previous: Dictionary = {}) -> Dictionary:
	var discovered := SOURCE.prepare_texts({"library_titles": {"draft": {"en": "Replaceable draft"}, "later": {"en": "Later draft section"}},
		"condition_labels": {"choice": {"en": "Choose to stay"}, "won": {"en": "Win the Challenge"},
			"clean": {"en": "Finish without a mistake"}}}, {"res://draft.dtl": text})
	assert_true(discovered.ok, str(discovered))
	if not discovered.ok: return {}
	var bundle := {"caption_registry": {"entries": []}}
	var compiled := {}
	for id: String in [FIRST, SECOND]:
		var result: Dictionary = ADAPTER._compile_scene_programme_source(text, id, [FIRST, SECOND], [])
		assert_true(result.ok, str(result))
		if not result.ok: return {}
		compiled[id] = result.value
		bundle.caption_registry.entries.append({"entry_id": id,
			"lines": WEEK.caption_lines(result.value.events, previous)})
	return {"source": discovered.value, "bundle": bundle, "compiled": compiled}

func test_native_draft_expands_pairs_and_conditions_without_authoring_prose() -> void:
	var native := _compile()
	if native.is_empty(): return
	var generated: Dictionary = WEEK.prepare_dtl_library(native.source, native.bundle, native.compiled)
	assert_true(generated.ok, str(generated))
	if not generated.ok: return
	var rows: Array = generated.value.passages[0].entries
	assert_eq(rows.map(func(row: Dictionary) -> String: return row.beat.line_id),
		["draft.caption", "draft.thought", "draft.retained", "draft.later"])
	assert_eq(rows.map(func(row: Dictionary) -> String: return row.kind),
		["caption", "thought", "caption", "caption"])
	assert_eq(rows[1].text.en, "Draft thought.")
	assert_eq(rows[0].requirements, rows[1].requirements)
	assert_eq(rows[3].requirements, {})
	assert_true(LIBRARY.configure_generated(generated.value, native.bundle).ok)
	var caption_key: String = WITNESS.describe(rows[0].beat).value.witness_id
	var projected: Array = LIBRARY.reached_passages({"checkpoints": [CHECKPOINT], "witnesses": {caption_key: true}})
	assert_eq(projected[0].entries[0].text, "Draft caption.")
	assert_eq(projected[0].entries[1].text, "", "a paired thought still needs its own actual read")
	assert_eq(projected[0].entries[1].requirements,
		"(Choose to stay AND (Win the Challenge OR Finish without a mistake))")

func test_replacing_dtl_rebuilds_prose_and_exact_identity_without_changing_grouping() -> void:
	var first := _compile()
	if first.is_empty(): return
	var old: Dictionary = WEEK.prepare_dtl_library(first.source, first.bundle, first.compiled)
	assert_true(old.ok, str(old))
	if not old.ok: return
	var previous := {}
	for entry: Dictionary in first.bundle.caption_registry.entries:
		for line: Dictionary in entry.lines: previous[line.line_id] = line
	var edited := DTL.replace("Draft caption.", "Rewritten draft.").replace(
		"# self-talk\nDraft thought. #id:draft.thought\n", "Inserted draft. #id:draft.inserted\n")
	var replacement := _compile(edited, previous)
	if replacement.is_empty(): return
	var generated: Dictionary = WEEK.prepare_dtl_library(replacement.source, replacement.bundle, replacement.compiled)
	assert_true(generated.ok, str(generated))
	if not generated.ok: return
	var old_rows: Array = old.value.passages[0].entries
	var rows: Array = generated.value.passages[0].entries
	assert_eq(rows.map(func(row: Dictionary) -> String: return row.beat.line_id),
		["draft.caption", "draft.inserted", "draft.retained", "draft.later"])
	assert_eq(rows[0].text.en, "Rewritten draft.")
	assert_eq(rows[1].kind, "caption", "classification follows current native DTL annotations")
	assert_eq(rows[0].beat.line_id, old_rows[0].beat.line_id)
	assert_ne(WITNESS.describe(rows[0].beat).value.witness_id, WITNESS.describe(old_rows[0].beat).value.witness_id)
	assert_eq(rows[2].beat, old_rows[2].beat, "unchanged wording retains exact read identity")
	assert_true(LIBRARY.configure_generated(generated.value, replacement.bundle).ok)
	var old_key: String = WITNESS.describe(old_rows[0].beat).value.witness_id
	assert_false(LIBRARY.reached_passages({"checkpoints": [CHECKPOINT], "witnesses": {old_key: true}})[0].entries[0].read)
	var repeated: Dictionary = WEEK.prepare_dtl_library(replacement.source, replacement.bundle, replacement.compiled)
	assert_eq(repeated, generated, "repeat export is deterministic")

func test_checkpoint_location_title_and_group_can_be_moved_then_removed_in_dtl() -> void:
	var moved_text := DTL.replace(FIRST_GROUP + "\n# checkpoint draft.checkpoint\n", "").replace(
		SECOND_GROUP, SECOND_GROUP.replace('"draft"', '"later"') + "\n# checkpoint draft.checkpoint")
	var native := _compile(moved_text)
	if native.is_empty(): return
	var first: Dictionary = native.compiled[FIRST]
	var second: Dictionary = native.compiled[SECOND]
	assert_eq(first.nodes[first.label_nodes[FIRST]].get("presentation_commands", []), [])
	assert_eq(second.nodes[second.label_nodes[SECOND]].presentation_commands, [{"kind": "checkpoint", "id": CHECKPOINT}])
	var generated := WEEK.prepare_dtl_library(native.source, native.bundle, native.compiled)
	assert_true(generated.ok, str(generated))
	if not generated.ok: return
	assert_eq(generated.value.passages[0].title.en, "Later draft section")
	assert_eq(generated.value.passages[0].entries.size(), 1)
	assert_eq(generated.value.passages[0].entries[0].beat.line_id, "draft.later")
	native = _compile(DTL.replace(FIRST_GROUP, "").replace(SECOND_GROUP, "").replace("# checkpoint draft.checkpoint\n", ""))
	if native.is_empty(): return
	generated = WEEK.prepare_dtl_library(native.source, native.bundle, native.compiled)
	assert_true(generated.ok, str(generated))
	if generated.ok: assert_eq(generated.value.passages, [])

func test_generated_rows_use_current_story_translations_and_mask_unread_text() -> void:
	var native := _compile()
	if native.is_empty(): return
	var generated: Dictionary = WEEK.prepare_dtl_library(native.source, native.bundle, native.compiled)
	assert_true(generated.ok, str(generated))
	if not generated.ok: return
	assert_true(LIBRARY.configure_generated(generated.value, native.bundle).ok)
	var saved_catalogs: Dictionary = STORY_TEXT._catalogs.duplicate(true)
	STORY_TEXT._catalogs = {"en": {"draft.caption": "Draft caption.", "draft.thought": "Draft thought."},
		"zh_HK": {"draft.caption": "目前的草稿。", "draft.thought": "未讀的想法。"}}
	var beat: Dictionary = generated.value.passages[0].entries[0].beat
	var key: String = WITNESS.describe(beat).value.witness_id
	var rows: Array = LIBRARY.reached_passages({"checkpoints": [CHECKPOINT], "witnesses": {key: true}}, "zh_HK")
	assert_eq(rows[0].entries[0].text, "目前的草稿。")
	assert_eq(rows[0].entries[1].text, "", "an available thought translation is still hidden until witnessed")
	var replacement := _compile(DTL.replace("Draft caption.", "New current draft."))
	if not replacement.is_empty():
		generated = WEEK.prepare_dtl_library(replacement.source, replacement.bundle, replacement.compiled)
		assert_true(generated.ok, str(generated))
		if generated.ok:
			assert_true(LIBRARY.configure_generated(generated.value, replacement.bundle).ok)
			beat = generated.value.passages[0].entries[0].beat
			key = WITNESS.describe(beat).value.witness_id
			rows = LIBRARY.reached_passages({"checkpoints": [CHECKPOINT], "witnesses": {key: true}}, "zh_HK")
			assert_eq(rows[0].entries[0].text, "New current draft.", "stale translation never replaces revised draft wording")
	STORY_TEXT._catalogs = saved_catalogs
