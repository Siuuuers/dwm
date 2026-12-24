extends GutTest

const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const ARTWORK := preload("res://scripts/ui/gallery/ArtworkGallery.gd")
const GALLERY := preload("res://scenes/menu/GalleryScene.tscn")
const ART := preload("res://scripts/data/ArtManifest.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const SCENE_ART := preload("res://scripts/ui/art/SceneArtView.gd")

class InputLeakProbe extends Node:
	var escapes := 0
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			escapes += 1

func _profile(storage: RefCounted) -> Node:
	var profile := PROFILE.new()
	add_child_autofree(profile)
	assert_true(profile.initialize(storage).get("ok", false))
	return profile

func test_dialogue_history_alone_does_not_discover_artwork() -> void:
	var schema := preload("res://scripts/profile/ProfileSchema.gd")
	var profile: Dictionary = schema.make_defaults()
	profile.visited_line_ids = ["line.Day1.one", "line.Day4.one"]
	var checked: Dictionary = schema.validate(profile)
	assert_true(checked.ok, str(checked))
	assert_eq(checked.value.displayed_artwork_ids, [])

func test_only_displayed_artwork_persists_and_gallery_owns_its_reset() -> void:
	if DisplayServer.get_name() == "headless":
		pending("Actual artwork discovery requires a rendered frame")
		return
	var storage := STORAGE.new("artwork-gallery.memory", FILES.new())
	var profile := _profile(storage)
	var invalid_batch: Array[String] = ["picture1", "unknown"]
	assert_false(profile.record_displayed_artwork(invalid_batch).ok)
	for id: String in ART.GALLERY_IDS: assert_false(ARTWORK.unlocked(profile, id))
	var container := Control.new()
	container.hide()
	add_child_autofree(container)
	var view := SCENE_ART.new()
	view.bind_view_preferences(profile)
	container.add_child(view)
	view.configure_textures(ART.get_texture("picture2"), [ART.get_texture("picture1")])
	await RenderingServer.frame_post_draw
	assert_false(ARTWORK.unlocked(profile, "picture1"), "hidden configured art is not discovered")
	assert_false(ARTWORK.unlocked(profile, "picture2"))
	var bridge := get_node("/root/DialogicBridge")
	bridge.set("_scene_transition_active", true)
	container.show()
	await RenderingServer.frame_post_draw
	assert_false(ARTWORK.unlocked(profile, "picture1"), "the transition still covers the new artwork")
	bridge.set("_scene_transition_active", false)
	bridge.scene_transition_changed.emit(false)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	assert_true(ARTWORK.unlocked(profile, "picture1"))
	assert_true(ARTWORK.unlocked(profile, "picture2"))
	for id: String in ["picture3", "picture4", "picture5"]: assert_false(ARTWORK.unlocked(profile, id))
	var scene := ART.make_scene_presentation("draft.reading.early")
	scene.overlays = [{"label": "preview", "asset_id": "picture3", "rect": [0, 0, 1, 1]}]
	view.configure_presentation(scene)
	view.configure_entry("draft.reading.early")
	await RenderingServer.frame_post_draw
	assert_false(ARTWORK.unlocked(profile, "picture3"), "an overlay removed before draw stays locked")
	view.configure_presentation(scene)
	await RenderingServer.frame_post_draw
	assert_true(ARTWORK.unlocked(profile, "picture3"), "a newly mounted overlay joins discovery")
	var reopened := _profile(storage)
	assert_true(ARTWORK.unlocked(reopened, "picture1"), "discovery survives a fresh Profile owner")
	assert_true(ARTWORK.unlocked(reopened, "picture2"))
	assert_false(reopened.has_completed_ending(), "displayed artwork is not ending completion")
	assert_true(reopened.get_eligible_audio_memory_ids(&"title").is_empty())
	var before: Dictionary = reopened.get_profile_snapshot()
	var artwork := ARTWORK.new()
	artwork.configure(reopened)
	add_child_autofree(artwork)
	artwork.refresh()
	artwork.select_picture("picture1")
	assert_eq(reopened.get_profile_snapshot(), before, "Gallery projection never grants discoveries")
	assert_true(reopened.reset_visited_history().ok)
	assert_true(ARTWORK.unlocked(reopened, "picture1"), "Clear Visited History leaves artwork")
	assert_true(reopened.reset_gallery().ok)
	assert_false(ARTWORK.unlocked(reopened, "picture1"), "Clear Gallery clears artwork")
	assert_true(artwork._rows[0].disabled, "open Gallery observes the reset")
	var displayed: Array[String] = ["picture1"]
	assert_true(reopened.record_displayed_artwork(displayed).ok)
	assert_true(reopened.reset_entire_profile().ok)
	assert_false(ARTWORK.unlocked(reopened, "picture1"), "full reset also clears artwork")


func test_restored_artwork_keeps_selection_or_falls_back_in_gallery_order() -> void:
	var profile := _profile(STORAGE.new("artwork-restore.memory", FILES.new()))
	var displayed: Array[String] = ["picture2", "picture4", "picture5"]
	assert_true(profile.record_displayed_artwork(displayed).ok)
	var artwork := ARTWORK.new()
	artwork.configure(profile)
	add_child_autofree(artwork)
	artwork.select_picture("picture4")
	artwork.open_viewer()
	artwork.refresh()
	assert_eq(artwork._selected, "picture4")
	assert_true(artwork.viewer_is_open())
	var restored: Dictionary = profile.get_profile_snapshot().duplicate()
	restored.displayed_artwork_ids = ["picture2", "picture5"]
	assert_true(profile.apply_restore_silent({"profile": restored}).ok)
	assert_true(profile.finalize_restore().ok)
	assert_false(artwork.viewer_is_open())
	assert_eq(artwork._selected, "picture2")
	assert_eq(artwork._preview.texture_normal, artwork._rows[1].icon)
	assert_eq(artwork._rows[1].accessibility_name, artwork._rows[1].text)
	assert_eq(artwork._rows[3].accessibility_name, ARTWORK.DEFAULT_COPY.locked_accessible)


func test_gallery_preview_modal_keys_and_return_focus() -> void:
	ART.reload_placements()
	# GUT's diagnostic CanvasLayer (128) otherwise covers the artwork viewer (100).
	var gut_gui := get_tree().root.get_node_or_null("GutRunner/GutLayer/GutScene") as CanvasItem
	if gut_gui != null: gut_gui.hide()
	var probe := InputLeakProbe.new()
	add_child_autofree(probe)
	var profile := _profile(STORAGE.new("artwork-viewer.memory", FILES.new()))
	var displayed: Array[String] = ["picture1", "picture2"]
	assert_true(profile.record_displayed_artwork(displayed).get("ok", false))
	var before: Dictionary = profile.get_profile_snapshot()
	var home := Button.new()
	add_child_autofree(home)
	var gallery: Control = GALLERY.instantiate()
	assert_true(gallery.configure_title_host(home, null, profile).get("ok", false))
	add_child_autofree(gallery)
	gallery.open_in_title_host()
	gallery._show_gallery_tab("artwork")
	# Both mounting and opening schedule entry focus; settle those before selecting preview.
	await get_tree().process_frame
	var artwork: Control = gallery._artwork
	assert_eq(artwork._rows.size(), 5)
	assert_true(artwork._rows[2].disabled)
	artwork.select_picture("picture1")
	assert_not_null(artwork._preview.texture_normal)
	artwork._preview.grab_focus()
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/ci/art-media"))
		await RenderingServer.frame_post_draw
		var preview_image: Image = get_viewport().get_texture().get_image()
		assert_eq(preview_image.save_png("res://.godot/ci/art-media/artwork-gallery-list.png"), OK)
	assert_true(artwork._preview.has_focus(), "preview owns focus before opening viewer")
	artwork._preview.pressed.emit()
	assert_true(artwork.viewer_is_open())
	assert_false(home.visible)
	assert_eq(artwork._hints.text, "H — Hide · Esc — Exit")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		assert_eq(image.save_png("res://.godot/ci/art-media/artwork-gallery-viewer.png"), OK)
	var hide_key := InputEventKey.new()
	hide_key.keycode = KEY_H
	hide_key.pressed = true
	Input.parse_input_event(hide_key)
	await get_tree().process_frame
	assert_false(artwork._hints.visible)
	Input.parse_input_event(hide_key)
	await get_tree().process_frame
	assert_true(artwork._hints.visible)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await get_tree().process_frame
	assert_false(artwork.viewer_is_open())
	assert_true(home.visible)
	assert_true(artwork._preview.has_focus())
	assert_true(gallery.visible)
	assert_eq(probe.escapes, 0, "viewer owns Esc before title/unhandled navigation")
	assert_eq(profile.get_profile_snapshot(), before)
	gallery._show_gallery_tab("records")
	assert_true(gallery.close_for_title_host())
	var discovered: Array[String] = ["picture3"]
	assert_true(profile.record_displayed_artwork(discovered).ok)
	gallery.open_in_title_host()
	gallery._show_gallery_tab("artwork")
	await get_tree().process_frame
	assert_not_null(artwork._rows[2].icon)
	assert_false(artwork._rows[2].disabled)
	assert_true(artwork._rows[0].has_focus())
	ART.reload_placements()

func test_seven_day_art_assets_and_split_placement() -> void:
	assert_true(ART.reload_placements())
	for index: int in range(1, 6):
		var id := "picture%d" % index
		assert_eq(ART.get_asset_path(id), "res://art/pictures/%s.png" % id)
		assert_not_null(ART.get_texture(id), "imported authored picture must load: " + id)
	var view := SCENE_ART.new()
	view.bind_view_preferences(null)
	add_child_autofree(view)
	var source := preload("res://tools/authoring/DtlStorySource.gd").prepare(
		JSON.parse_string(FileAccess.get_file_as_string("res://data/manifests/authored_week_source.json")))
	assert_true(source.ok, str(source))
	if not source.ok: return
	var labels: Array = source.value.entries.map(func(row: Dictionary) -> String: return row.entry_id)
	for day: int in range(1, 8):
		var entry := "Day%d" % day
		var spec: Dictionary
		for row: Dictionary in source.value.entries:
			if row.entry_id == entry: spec = row
		var compiled := preload("res://scripts/narrative/DialogicRuntimeAdapter.gd").compile_scene_programme(
			spec.path, entry, labels, spec.markers)
		assert_true(compiled.ok, str(compiled))
		if not compiled.ok: return
		var commands: Array = compiled.value.nodes[0].presentation_commands
		assert_eq(commands[0], {"kind": "scene", "id": "draft.reading.early" if day < 4 else "draft.reading.late"})
		var resolved := ART.apply_presentation_commands(commands, ART.make_scene_presentation(entry))
		assert_true(resolved.ok, str(resolved))
		if not resolved.ok: return
		var placement: Dictionary = resolved.value.state
		assert_false(resolved.value.autosave, "scene selection does not create a checkpoint")
		assert_true(placement.split_panels)
		assert_eq(placement.portraits, ["picture1"])
		assert_eq(placement.background, "picture2" if day < 4 else "picture3")
		view.configure_presentation(placement, 100, false, false, true)
		assert_not_null(view.get_split_handle(), "scene caption path must expose two panels")
		assert_eq(view._portraits[0].texture, ART.get_texture("picture1"))
		assert_eq(view._background.texture, ART.get_texture(placement.background))
		assert_gt(view.get_right_rect().position.x, 0.0)
		assert_gt(view.get_right_rect().size.x, 0.0)

func test_canonical_locales_refresh_artwork_tabs_preview_and_open_viewer_without_writes() -> void:
	ART.reload_placements()
	var profile := _profile(STORAGE.new("artwork-locales.memory", FILES.new()))
	var displayed: Array[String] = ["picture1", "picture2"]
	assert_true(profile.record_displayed_artwork(displayed).get("ok", false))
	var localization := LOCALIZATION.new()
	add_child_autofree(localization)
	assert_true(localization.initialize(profile).get("ok", false))
	assert_true(localization.set_locale("ja").ok)
	var home := Button.new()
	add_child_autofree(home)
	var gallery: Control = GALLERY.instantiate()
	assert_true(gallery.configure_title_host(home, localization, profile).get("ok", false))
	add_child_autofree(gallery)
	assert_eq(gallery._artwork._rows[0].text, localization.t("gallery.artwork.title", {"number": "1"}))
	assert_not_null(gallery._artwork._preview.texture_normal)
	assert_eq(ART._gallery_textures.keys(), ["picture1"])
	assert_null(gallery._artwork._rows[1].icon)
	gallery._show_gallery_tab("artwork")
	assert_eq(gallery._artwork._rows[0].icon, gallery._artwork._preview.texture_normal)
	assert_not_null(gallery._artwork._rows[1].icon)
	assert_null(gallery._artwork._rows[2].icon)
	await get_tree().process_frame
	var artwork: Control = gallery._artwork
	artwork.select_picture("picture1")
	artwork.open_viewer()
	assert_true(artwork.viewer_is_open())
	artwork._hints.hide()
	for locale: String in ["en", "zh_CN", "zh_HK", "ja", "ko"]:
		assert_true(localization.set_locale(locale).get("ok", false))
		await get_tree().process_frame
		var before: Dictionary = profile.get_profile_snapshot()
		artwork.refresh()
		var title: String = localization.t("gallery.artwork.title", {"number": "1"})
		assert_eq(artwork._rows[0].text, title)
		assert_eq(artwork._rows[2].text, localization.t("gallery.artwork.locked"))
		assert_eq(artwork._rows[2].accessibility_name, localization.t("gallery.artwork.locked_accessible"))
		assert_eq(artwork._preview.accessibility_name, localization.t("gallery.artwork.view", {"title": title}))
		assert_eq(artwork._caption.text, localization.t("gallery.artwork.open", {"title": title}))
		assert_eq(artwork._hints.text, localization.t("gallery.artwork.hints"))
		assert_false(artwork._hints.visible, "locale refresh preserves the player's hidden hints")
		assert_true(artwork.viewer_is_open(), "locale refresh does not dismiss the artwork")
		assert_eq(artwork._selected, "picture1")
		var tabs: Array[Node] = gallery._gallery_tabs.get_children()
		assert_eq(tabs[0].text, localization.t("gallery.tab.records"))
		assert_eq(tabs[1].text, localization.t("gallery.tab.artwork"))
		assert_eq(profile.get_profile_snapshot(), before, "Gallery locale projection writes no unlock or preference state")
	artwork.close_viewer()
