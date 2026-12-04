extends "res://tests/manual/style_fixture.gd"

var transcript_region: Rect2i

func _image_hash(view: SubViewport) -> String:
	var image := view.get_texture().get_image()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(image.get_region(transcript_region).get_data())
	return digest.finish().hex_encode()

func test_mounted_accessibility_latency() -> void:
	var f := _fixture(true,5,true)
	f.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var app := _open(f)
	if app == null: return
	_open_lavinia(app)
	await _settle()
	var panel: Control = app.contacts_panel
	panel.transcript.grab_focus()
	panel.transcript.scroll_vertical = 120
	await _settle()
	transcript_region = Rect2i(panel.transcript.get_global_rect()).intersection(Rect2i(Vector2i.ZERO,f.viewport.size))
	assert_gt(transcript_region.get_area(),10000)
	var entries: Array = app.last_result.value.entries.duplicate(true)
	assert_eq(entries.size(),16)
	for round_idx in 3:
		for action: String in ["contrast_on","contrast_off","readable","pixel"]:
			await RenderingServer.frame_post_draw
			var prior := _image_hash(f.viewport)
			var calls: Dictionary = f.port.call_counts()
			var previous_thread: int = panel.transcript.get_instance_id()
			await get_tree().process_frame
			var start := Time.get_ticks_usec()
			var result: Dictionary
			if action.begins_with("contrast"):
				result=f.profile.set_preferences({&"preferences.accessibility.high_contrast":action=="contrast_on"})
			else:
				result=f.localization.set_font_style(action)
			var applied := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var drawn := Time.get_ticks_usec()
			var first := _image_hash(f.viewport)
			await _settle()
			await RenderingServer.frame_post_draw
			var settled := _image_hash(f.viewport)
			assert_true(result.ok)
			assert_ne(prior,settled)
			assert_eq(panel.selected_friend,"lavinia")
			assert_eq(app.last_result.value.entries,entries)
			assert_true(panel.transcript.has_focus())
			var after: Dictionary = f.port.call_counts()
			for key in ["open","reply","prepare","acknowledge","cancel"]: assert_eq(after[key],calls[key])
			print("ACCESS ",JSON.stringify({"action":action,"round":round_idx,"apply_us":applied-start,"draw_us":drawn-start,"first":first,"settled":settled,"prior":prior,"same_thread":previous_thread==panel.transcript.get_instance_id(),"scroll":panel.transcript.scroll_vertical,"name":panel.transcript.accessibility_name,"projection_calls":after.projection-calls.projection,"pending_calls":after.pending-calls.pending}))
	assert_true(f.localization.set_font_style("readable").ok)
	await _settle()
	for locale: String in ["zh-CN","zh-HK","ja","ko","en"]:
		var before: Dictionary = f.port.call_counts()
		await get_tree().process_frame
		var start := Time.get_ticks_usec()
		var secondary := "en" if locale!="en" else ""
		var changed: bool = panel.set_projection("lavinia",entries,app.last_result.value.unread,locale,secondary)
		var applied := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		await _settle()
		await RenderingServer.frame_post_draw
		var actual: Array = []
		for label: Label in panel.transcript.find_children("*","Label",true,false):
			if label.has_meta("locale"):
				assert_same(label.get_theme_font("font"),preload("res://scripts/ui/UiTypography.gd").font(label.get_meta("locale"),125,"readable"))
				actual.append(label.text)
		assert_true(changed)
		assert_eq(panel._primary,locale)
		assert_eq(panel.selected_friend,"lavinia")
		for entry: Dictionary in entries: assert_has(actual,entry.texts[locale])
		assert_eq(app.last_result.value.entries,entries)
		for key: String in ["open","reply","prepare","acknowledge","cancel"]: assert_eq(f.port.call_counts()[key],before[key])
		print("LOCALE ",JSON.stringify({"locale":locale,"apply_us":applied-start,"draw_us":drawn-start,"settled":_image_hash(f.viewport),"scroll":panel.transcript.scroll_vertical,"focus":panel.transcript.has_focus(),"copy":JSON.stringify(actual).sha256_text()}))
