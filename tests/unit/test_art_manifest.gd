extends "res://addons/gut/test.gd"

const PRESENTATION_FIXTURE := "res://tests/fixtures/presentation/named_checkpoints.json"
const ART_VIEW := preload("res://scripts/ui/art/SceneArtView.gd")
var _script: Script = preload("res://scripts/data/ArtManifest.gd")

func test_legacy_path_apis_now_describe_optional_placements_without_inventing_paths() -> void:
	_script.call(&"reload_placements")
	var paths: Dictionary = _script.call(&"get_expected_art_paths")
	assert_true(paths.has("ui.title"))
	assert_eq(_script.call(&"get_path", "ui", "title"), "res://art/ui/title/background.png")
	assert_eq(_script.call(&"get_path", "backgrounds", "example"), "")
	assert_eq(_script.call(&"get_expected_size", "res://art/ui/title/background.png"), Vector2i(960, 656))
	assert_eq(_script.call(&"get_expected_size", "res://art/fabricated/primary.png"), Vector2i.ZERO)
	assert_eq(_script.call(&"get_daily_main_scene_paths", 0), {})
	assert_false((_script.call(&"get_daily_main_scene_paths", 1) as Dictionary).is_empty())


func after_each() -> void:
	_script.call(&"reload_placements")

func test_named_presentation_resolves_base_music_and_ordered_overlay_labels_without_aliasing() -> void:
	assert_true(_script.call(&"reload_placements", PRESENTATION_FIXTURE))
	var labels := ["template.right", "template.left"]
	var resolved: Dictionary = _script.call(&"resolve_presentation", "template.checkpoint", labels)
	assert_true(resolved.ok)
	if not resolved.ok: return
	assert_eq(resolved.value.background, "template.background")
	assert_eq(resolved.value.audio_plan_id, "template.shared.music.plan")
	assert_eq(resolved.value.overlays[0].label, "template.right")
	assert_eq(resolved.value.overlays[1].label, "template.left")
	assert_true(resolved.value.overlays[0].rect.is_read_only())
	labels.clear()
	var again: Dictionary = _script.call(&"resolve_presentation", "template.checkpoint", ["template.right"])
	assert_eq(float(again.value.overlays[0].rect[0]), 0.5)

func test_named_presentation_reports_missing_saved_references_and_duplicate_labels() -> void:
	assert_true(_script.call(&"reload_placements", PRESENTATION_FIXTURE))
	for request: Array in [["missing", []], ["template.checkpoint", ["missing"]],
			["template.checkpoint", ["template.left", "template.left"]]]:
		var result: Dictionary = _script.call(&"resolve_presentation", request[0], request[1])
		assert_false(result.ok)
		assert_false(str(result.reference).is_empty())

func test_named_presentation_view_orders_and_positions_overlays_and_clears_them_on_replacement() -> void:
	assert_true(_script.call(&"reload_placements", PRESENTATION_FIXTURE))
	var resolved: Dictionary = _script.call(&"resolve_presentation", "template.checkpoint",
		["template.right", "template.left"])
	assert_true(resolved.ok)
	if not resolved.ok: return
	var view := ART_VIEW.new()
	view.bind_view_preferences(null)
	add_child_autofree(view)
	view.configure_presentation(resolved.value, 100, false, true, true)
	assert_eq(view.size, Vector2(1280, 656))
	assert_eq(view._overlays.get_child_count(), 2)
	if view._overlays.get_child_count() != 2: return
	assert_eq(view._overlays.get_child(0).get_meta("overlay_label"), "template.right")
	assert_eq(view._overlays.get_child(0).position, Vector2(640, 0))
	assert_eq(view._overlays.get_child(1).size, Vector2(640, 656))
	assert_eq(view._overlays.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(view._overlays.get_child(0).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var removed := view._overlays.get_children()
	var cleared: Dictionary = _script.call(&"resolve_presentation", "template.empty", [])
	assert_true(cleared.ok)
	view.configure_presentation(cleared.value, 100, false, true, true)
	assert_eq(view._overlays.get_child_count(), 0)
	view.configure_presentation(resolved.value, 150)
	assert_eq(view._overlays.get_child(0).size, Vector2(640, 328))
	removed.append_array(view._overlays.get_children())
	view.configure_entry("template.scene")
	assert_eq(view._overlays.get_child_count(), 0, "legacy entry rendering cannot retain stale overlays")
	await get_tree().process_frame
	for node in removed:
		assert_false(is_instance_valid(node))

func test_missing_presentation_references_use_the_persistent_content_error_boundary() -> void:
	assert_true(_script.call(&"reload_placements", PRESENTATION_FIXTURE))
	for request: Array in [["missing.checkpoint", []], ["template.checkpoint", ["missing.overlay"]]]:
		var result: Dictionary = _script.call(&"resolve_presentation", request[0], request[1])
		assert_false(result.ok)
		assert_eq(result.code, &"reading_content_error")
		assert_true(str(result.message).contains(result.details.reference_id))
	var malformed: Dictionary = _script.call(&"resolve_presentation", "template.checkpoint", [42])
	assert_eq(malformed.code, &"presentation_overlay_invalid", "wrong saved types remain structural refusals")


func test_malformed_named_reference_containers_report_content_error() -> void:
	for key: String in ["presentation_checkpoints", "overlay_labels"]:
		var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PRESENTATION_FIXTURE))
		catalog[key] = []
		var file := FileAccess.open("user://malformed-presentation-container.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(catalog))
		file.close()
		assert_true(_script.call(&"reload_placements", "user://malformed-presentation-container.json"))
		var result: Dictionary = _script.call(&"resolve_presentation", "template.checkpoint", ["template.left"])
		assert_false(result.ok)
		assert_eq(result.code, &"reading_content_error")


func test_overlay_geometry_rejects_invalid_numbers_at_each_boundary() -> void:
	assert_true(_script.reload_placements(PRESENTATION_FIXTURE))
	var preset: Dictionary = _script._catalog().overlay_labels["template.left"]
	var state: Dictionary = _script.make_scene_presentation("template.scene")
	var overlay := {"slot": "left", "label": "template.left", "asset_id": preset.asset_id, "rect": []}
	state.overlays = [overlay]
	var valid := [-1.5, 0, 1, 2.5]
	for rect: Array in [valid, [INF, 0, 1, 1], [0, NAN, 1, 1], [0, 0, false, 1], [0, 0, 1, 0], [1, 2, -1, 1]]:
		preset.rect = rect
		overlay.rect = rect
		var command: Dictionary = _script.validate_presentation_commands([{"kind": "show", "id": "template.left"}])
		var named: Dictionary = _script.resolve_presentation("template.checkpoint", ["template.left"])
		var saved: Dictionary = _script.resolve_saved_presentation_view(state)
		if rect == valid:
			assert_true(command.ok and named.ok and saved.ok)
		else:
			assert_eq(command.details.reference_kind, "overlay rectangle")
			assert_eq(named.code, &"presentation_overlay_invalid")
			assert_eq(saved.reference, "rectangle")
