extends "res://tests/manual/measured_settings_fixture.gd"

var storage: Variant
var ops: RefCounted
var save_root: String

func pixels() -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(_surface.get_texture().get_image().get_data())
	return hash.finish().hex_encode()

func test_settings_font_switch_latency() -> void:
	var manager := get_node("/root/ProfileManager")
	storage = manager._storage
	assert_eq(storage.get_script().resource_path, "res://tests/manual/timed_storage.gd")
	save_root = storage.describe_root()
	ops = storage._file_ops
	if OS.get_environment("STAGE_WITNESS") == "1":
		var beat := preload("res://tests/support/DialogueLibraryFixture.gd").beat("new_after_load")
		var entries: Array[Dictionary] = [beat]
		assert_false(manager.is_caption_variant_witnessed(beat))
		assert_true(manager.stage_caption_history(entries, "").ok)
		assert_true(manager.is_caption_variant_witnessed(beat))
	_surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var desktop := OS.get_environment("STYLE_HOST")=="desktop"
	var scene_path := "res://scenes/apps/SettingsApp.tscn" if desktop else "res://scenes/menu/Setting.tscn"
	var host: Control = load(scene_path).instantiate()
	if desktop: assert_true(host.configure_scene_run_presentation(&"after_hours").ok)
	host.get_node("SettingsContent").configure_services({"tts":null})
	_surface.add_child(host)
	var content: Control = host.get_node("SettingsContent")
	content.select_category("reading")
	var field: StringName = &"preferences.accessibility.text_size"
	var option: OptionButton = content.controls[field]
	var profile := manager
	option.grab_focus()
	for step in 6: await RenderingServer.frame_post_draw
	assert_true(option.is_visible_in_tree())
	assert_false(option.disabled)
	var before: Dictionary = profile.get_profile_snapshot().duplicate(true)
	for pass_idx in 3:
		for style: int in [150,125]:
			var index := -1
			for i in option.item_count:
				if option.get_item_metadata(i)==style:index=i
			assert_gte(index,0)
			if index<0:return
			var prior := pixels()
			await get_tree().process_frame
			storage.write_us = 0
			storage.writes = 0
			var start := Time.get_ticks_usec()
			option.select(index)
			option.item_selected.emit(index)
			var applied := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var drawn := Time.get_ticks_usec()
			var first := pixels()
			for step in 6: await RenderingServer.frame_post_draw
			var settled := pixels()
			var expected := before.duplicate(true)
			expected.preferences.accessibility.text_size=style
			var saved: Dictionary = profile.get_profile_snapshot()
			assert_eq(saved,expected)
			assert_eq(storage.writes, 1)
			var reopened: Node = load("res://autoload/ProfileManager.gd").new()
			var reload_started := Time.get_ticks_usec()
			var loaded: Dictionary = reopened.initialize(STORAGE.new(save_root, ops if OS.get_environment("PROFILE_BACKEND") == "memory" else null))
			var reload_us := Time.get_ticks_usec() - reload_started
			assert_true(loaded.ok)
			assert_eq(reopened.get_profile_snapshot(), saved)
			reopened.free()
			var disk_text: Dictionary = storage.inspect_revision("profile.json")
			assert_true(disk_text.ok)
			assert_eq(profile.get_preference(field),style)
			assert_eq(content._presentation_percent,style)
			assert_eq(option.get_item_metadata(option.selected),style)
			assert_false(option.disabled)
			var focus: Control = _surface.gui_get_focus_owner()
			assert_ne(prior,settled)
			var theme_font := content.theme.default_font as FontVariation
			assert_not_null(theme_font)
			assert_eq(theme_font.fallbacks.size(),4)
			print("SWITCH ",JSON.stringify({"visited":saved.visited_line_ids.size(),"witnessed":saved.witnessed_caption_variants.size(),"reload_us":reload_us,"write_us":storage.write_us,"saved_sha":disk_text.value.revision,"round":pass_idx,"style":style,"apply_us":applied-start,"draw_us":drawn-start,"first":first,"settled":settled,"focus":str(host.get_path_to(focus)) if focus!=null and host.is_ancestor_of(focus) else "", "name":option.accessibility_name,"font":theme_font.base_font.resource_path}))
