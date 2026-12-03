extends "res://tests/ui/render_shop_cosmetics_base.gd"

func test_inspecting_unaffordable_items() -> void:
	if not await _begin_cosmetic_run(): return
	assert_true(game.change_money(14 - game.money))
	assert_eq(game.money,14)
	assert_eq(game.coins,0)
	if not await _save_slot(1): return
	var save_hash := FileAccess.get_sha256("user://saves/slot_1.json")
	assert_eq(save_hash.length(),64)
	var shell: Control = await _open_apps(get_tree().current_scene)
	if shell == null: return
	if not await _launch_app(shell, &"shop"): return
	var shop: Control = shell._cached_app_windows[&"shop"]
	var before: Dictionary = game.capture_run_snapshot_input().duplicate(true)
	var reading: Dictionary = bridge.capture_reading_checkpoint(false).value.duplicate(true)
	for turn in 6:
		var item: String = ["inked_silk_string","debug_key","letter_with_wax_seal"][turn%3]
		var card: Button = shop.cards[item]
		shell.app_scroll.ensure_control_visible(card)
		for settle in 3: await get_tree().process_frame
		var point := card.get_global_transform_with_canvas() * (card.size / 2.0)
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		await RenderingServer.frame_post_draw
		assert_ne(shop.selected_id,item)
		var start := Time.get_ticks_usec()
		get_viewport().push_input(motion,true)
		var dispatch := Time.get_ticks_usec()-start
		await RenderingServer.frame_post_draw
		var elapsed := Time.get_ticks_usec()-start
		assert_eq(shop.selected_id,item)
		assert_true(shop._records[shop._index_of(item)].available)
		assert_true(shop._buy_button.disabled)
		assert_false(shop._buy_button.is_visible_in_tree())
		assert_eq(shop._buy_button.focus_mode,Control.FOCUS_NONE)
		assert_true(shop.status_label.is_visible_in_tree())
		assert_eq(shop.status_label.text,shop._t("unavailable"))
		assert_eq(shop._balance_label.text,"$14    0 coins")
		assert_true(card.accessibility_name.contains(shop._name_label.text))
		var preview: Dictionary = game.preview_scene_shop_purchase(item,1)
		assert_eq(preview.get("code"), &"insufficient_funds")
		print("INSPECT ",JSON.stringify([turn,item,dispatch,elapsed,shop._total_label.text,shop.status_label.text,card.accessibility_name]))
	assert_eq(game.capture_run_snapshot_input(),before)
	assert_eq(bridge.capture_reading_checkpoint(false).value,reading)
	assert_true(_shop_receipts().is_empty())
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"),save_hash)

	assert_true(game.change_money(1))
	await _click(shell.home_button)
	if not await _launch_app(shell, &"shop"): return
	if not await _select_cosmetic(shop,"inked_silk_string"): return
	assert_eq(game.money,15)
	assert_true(shop._buy_button.is_visible_in_tree())
	assert_false(shop._buy_button.disabled)
	await _click(shop._buy_button)
	assert_eq(game.money,-30)
	assert_eq(game.inventory.get("inked_silk_string"),1)
	assert_eq(_shop_receipts().size(),1)
	assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"),save_hash)
	assert_eq(bridge.capture_reading_checkpoint(false).value,reading)
	assert_eq(game.preview_scene_shop_purchase("letter_with_wax_seal",1).get("code"), &"insufficient_funds")
	print("CREDIT_BOUNDARY_OK")
