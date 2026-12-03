extends "res://tests/ui/render_shop_cosmetics_base.gd"

func test_return_to_selected_shop_card() -> void:
	if not await _begin_cosmetic_run(): return
	assert_true(game.change_money(45-game.money))
	if not await _save_slot(1): return
	var digest := FileAccess.get_sha256("user://saves/slot_1.json")
	assert_eq(digest.length(),64)
	var shell: Control = await _open_apps(get_tree().current_scene)
	if shell == null: return
	shell.configure_clock(func(): return {"hour":12,"minute":34,"second":0})
	var before: Dictionary = game.capture_run_snapshot_input().gameplay.duplicate(true)
	var reading: Dictionary = bridge.capture_reading_checkpoint(false).value.duplicate(true)
	var first_shop: Control
	for visit in 6:
		var button: Button = shell.launcher_buttons[&"shop"]
		assert_true(button.is_visible_in_tree())
		assert_false(button.disabled)
		var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
		var release_us := 0
		var frame_us := 0
		for down in [true,false]:
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			motion.button_mask = 0 if down else MOUSE_BUTTON_MASK_LEFT
			get_viewport().push_input(motion,true)
			var event := InputEventMouseButton.new()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			event.pressed = down
			if down: await RenderingServer.frame_post_draw
			var start := Time.get_ticks_usec()
			get_viewport().push_input(event,true)
			var dispatched := Time.get_ticks_usec()-start
			await RenderingServer.frame_post_draw
			if not down:
				release_us = dispatched
				frame_us = Time.get_ticks_usec()-start
		assert_eq(shell._active_id,&"shop")
		var shop: Control = shell._cached_app_windows[&"shop"]
		assert_true(shop.is_visible_in_tree())
		var item := "crystal_stutters" if visit==0 else "inked_silk_string"
		assert_eq(shop.selected_id,item)
		var card: Button = shop.cards[item]
		assert_true(card.is_visible_in_tree())
		assert_true(card.selected)
		assert_true(shop._buy_button.is_visible_in_tree())
		assert_false(shop._buy_button.disabled)
		assert_eq(shop._balance_label.text,"$45    0 coins")
		assert_true(card.accessibility_name.contains(shop._name_label.text))
		print("REVISIT ",JSON.stringify([visit,release_us,frame_us,item,card.has_focus()]))
		if visit==0:
			first_shop = shop
			if not await _select_cosmetic(shop,"inked_silk_string"): return
		else:
			assert_same(shop,first_shop)
			for i in 3: await get_tree().process_frame
			assert_true(card.has_focus())
		await _click(shell.home_button)
		assert_eq(shell._active_id,&"")
	assert_eq(game.capture_run_snapshot_input().gameplay,before)
	assert_eq(bridge.capture_reading_checkpoint(false).value,reading)
	assert_true(_shop_receipts().is_empty())
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"),digest)
