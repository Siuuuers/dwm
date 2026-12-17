extends "res://tests/unit/test_shop_catalog_projection.gd"

const CARD := preload("res://scenes/shared/ShopItemBox.tscn")
const FONTS := preload("res://scripts/ui/desktop/DesktopTheme.gd")

# Native pointer input belongs to this test viewport, not the runner's overlay.
var _card_viewport: SubViewport

func before_each() -> void:
	_card_viewport = SubViewport.new()
	_card_viewport.size = Vector2i(512,512)
	_card_viewport.handle_input_locally = true
	_card_viewport.gui_disable_input = false
	add_child_autofree(_card_viewport)

func _card(record: Dictionary, font_size: int = 20) -> Button:
	var card := CARD.instantiate()
	var card_theme := Theme.new()
	card_theme.default_font = FONTS.TYPOGRAPHY.font("en", 100, "readable")
	card_theme.default_font_size = font_size
	card.theme = card_theme
	var price := "$%d" % record.unit_price if record.currency == "money" else "%d coin%s" % [record.unit_price, "" if record.unit_price == 1 else "s"]
	card.configure(record, price, "Available" if record.available else "Sold out")
	_card_viewport.add_child(card)
	return card

func _settle() -> void:
	for frame in 3: await get_tree().process_frame

func _mouse(point: Vector2, held: bool, double_click: bool = false, canceled: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = held
	event.double_click = double_click
	event.canceled = canceled
	_card_viewport.push_input(event,true)
	await _settle()

func test_card_has_only_public_copy_and_no_purchase_or_hidden_controls() -> void:
	var row: Dictionary = CATALOG_PROJECTION.project(_valid_rows()).value[0]
	var card := _card(row)
	await _settle()
	assert_eq(card.name_label.text, "Crystal Stutters")
	assert_eq(card.price_label.text, "$45")
	assert_eq(card.availability_label.text, "Available")
	assert_eq(card.accessibility_name, "Crystal Stutters, $45, Available")
	assert_eq(card.get_child_count(), 4, "Three public labels plus nonfocusable pointer surface.")
	for child in card.get_children():
		assert_false(child is BaseButton, "No nested Buy/quantity/secret target.")
		assert_eq(child.focus_mode, Control.FOCUS_NONE)

func test_card_only_updates_label_overrides_when_ink_changes() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	var labels := [card.name_label, card.price_label, card.availability_label]
	for label: Label in labels:
		watch_signals(label)
	card._apply_roles(card.SHOP_THEME.resolve(&"after_hours", 7), false)
	for label: Label in labels:
		assert_signal_not_emitted(label, "theme_changed")
	var contrast: Dictionary = card.SHOP_THEME.resolve(&"after_hours", 7, true)
	card._apply_roles(contrast, false)
	for label: Label in labels:
		assert_eq(label.get_theme_color("font_color"), contrast.primary_ink)

func test_unconfigured_card_is_not_a_phantom_blank_target() -> void:
	var card := CARD.instantiate()
	_card_viewport.add_child(card)
	await _settle()
	assert_false(card.visible)
	assert_eq(card.focus_mode, Control.FOCUS_NONE)
	assert_eq(card.accessibility_name, "")

func test_native_pointer_hover_requests_inspection_without_activation() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	var inspections: Array = []
	var activations: Array = []
	card.inspection_requested.connect(func(): inspections.append(true))
	card.pressed.connect(func(): activations.append(true))
	var motion := InputEventMouseMotion.new()
	motion.position = card.get_global_rect().get_center()
	_card_viewport.push_input(motion, true)
	await _settle()
	assert_gt(inspections.size(), 0, "PointerSurface forwards native hover to Shop")
	assert_eq(activations.size(), 0, "Hover does not activate the product")
	assert_false(card.selected, "The standalone card does not own selection")

func test_card_grows_for_complete_copy_without_shrinking_artwork() -> void:
	var rows: Array = CATALOG_PROJECTION.project(_valid_rows()).value
	for font_size in [20, 25, 30]:
		for row: Dictionary in rows:
			if row.blank: continue
			var card := _card(row, font_size)
			await _settle()
			assert_gte(card.size.y, 176.0)
			assert_eq(card._art_rect.size, Vector2(56, 56))
			assert_false(card._art_rect.intersects(card.name_label.get_rect()))
			var previous_bottom: float = maxf(card._art_rect.end.y, card.name_label.get_rect().end.y) + 4.0
			for label: Label in [card.price_label, card.availability_label]:
				assert_gte(label.position.y, previous_bottom)
				assert_lte(label.position.y + label.size.y, card.size.y - 8)
				assert_eq(label.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING)
				assert_true(label.clip_text)
				previous_bottom = label.position.y + label.size.y
			card.hide()

func test_repeated_layout_keeps_label_bounds_stable_and_applies_new_sizes() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	var changes: Array = []
	for label: Label in [card.name_label, card.price_label, card.availability_label]:
		label.resized.connect(func(): changes.append("resize"))
		label.theme_changed.connect(func(): changes.append("theme"))
	card.refresh_layout()
	assert_eq(changes, [])
	card.theme.default_font_size = 30
	await _settle()
	for label: Label in [card.name_label, card.price_label, card.availability_label]:
		assert_eq(label.get_theme_font_size("font_size"), 24)
	changes.clear()
	card.refresh_layout()
	assert_eq(changes, [])

func test_wider_card_keeps_artwork_beside_complete_name() -> void:
	var row: Dictionary = CATALOG_PROJECTION.project(_valid_rows()).value[0]
	row.name = "Letter with Wax Seal"
	var card := _card(row, 30)
	await _settle()
	var narrow_name_height: float = card.name_label.size.y
	card.size.x = 200
	card.refresh_layout()
	await _settle()
	assert_eq(card._art_rect, Rect2(8, 8, 56, 56))
	assert_eq(card.name_label.size.x, 120.0)
	assert_eq(card.price_label.size.x, 184.0)
	assert_eq(card.availability_label.size.x, 176.0)
	assert_lte(card.name_label.size.y, narrow_name_height)
	assert_eq(card.name_label.get_theme_font_size("font_size"), 24)
	for word: String in ["Metronome", "Calculator"]:
		assert_lte(card.name_label.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, card.name_label.size.x)

func test_pointer_release_selects_once_and_cancels_after_leave_or_hide() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	var activations: Array = []
	card.pressed.connect(func(): activations.append(true))
	var point := card.get_global_rect().get_center()
	await _mouse(point, true)
	await _mouse(point, false, false, true)
	assert_eq(activations.size(), 0, "a canceled mouse release cannot select a card")
	await _mouse(point, true)
	assert_eq(activations.size(), 0)
	await _mouse(point, false)
	assert_eq(activations.size(), 1)
	await _mouse(point, true, true)
	await _mouse(point, false)
	assert_eq(activations.size(), 1)
	await _mouse(point, true)
	card.hide()
	card.show()
	await _mouse(point, false)
	assert_eq(activations.size(), 1)
	await _mouse(point, true)
	card.get_node("PointerSurface").mouse_exited.emit()
	await _mouse(point, false)
	assert_eq(activations.size(), 1, "Leaving cancels contact even after re-entry.")
	await _mouse(point, true)
	var changed: Dictionary = CATALOG_PROJECTION.project(_valid_rows()).value[1]
	card.configure(changed, "$10", "Available")
	await _mouse(point, false)
	assert_eq(activations.size(), 1, "A new projection cannot inherit a held activation.")
	await _mouse(point, true)
	card.set_admitted(false)
	assert_false(card.get("_held"))
	card.set_admitted(true)
	await _mouse(point, false)
	assert_eq(activations.size(), 1, "Re-admission needs a fresh press.")

func test_sold_out_requests_inspection_and_the_shop_still_owns_selection() -> void:
	var rows := _valid_rows()
	rows[0].available = false
	rows[0].legal_max = 0
	var card := _card(CATALOG_PROJECTION.project(rows).value[0])
	await _settle()
	assert_false(card.disabled)
	assert_eq(card.availability_label.text, "Sold out")
	var inspections: Array = []
	card.inspection_requested.connect(func(): inspections.append(true))
	card.grab_focus()
	assert_eq(inspections.size(), 1, "Sold-out items can still be inspected by focus")
	assert_false(card.selected)
	card.selected = true
	assert_true(card.has_focus())

func test_native_keyboard_and_controller_activate_without_owning_selection() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	card.grab_focus()
	var activations: Array = []
	card.pressed.connect(func(): activations.append(true))
	for held in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = held
		_card_viewport.push_input(key, true)
		await _settle()
	assert_eq(activations.size(), 1)
	# This isolated lane has no production controller default yet. Supply a
	# declared UI accept binding for this component test, then restore InputMap.
	var mapping := InputEventJoypadButton.new()
	mapping.button_index = JOY_BUTTON_A
	var had_mapping := InputMap.action_has_event("ui_accept", mapping)
	if not had_mapping: InputMap.action_add_event("ui_accept", mapping)
	for held in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		button.pressed = held
		_card_viewport.push_input(button,true)
		await _settle()
	if not had_mapping: InputMap.action_erase_event("ui_accept", mapping)
	assert_eq(activations.size(), 2)
	assert_false(card.selected, "Shop owns selection after an admitted activation.")

func test_cjk_font_metrics_preserve_complete_public_labels_at_all_sizes() -> void:
	# Representative literal object-name fixtures, not a production translation catalog.
	for font: Font in [FONTS.TYPOGRAPHY.font("zh-CN", 100, "readable"), FONTS.TYPOGRAPHY.font("zh-HK", 100, "readable")]:
		for font_size in [20, 25, 30]:
			var row: Dictionary = CATALOG_PROJECTION.project(_valid_rows()).value[ORDER.find("pocket_calculator_keepsake")]
			row.name = "口袋計算器"
			var card := _card(row, font_size)
			card.theme.default_font = font
			card.configure(row, "3", "可用")
			card.refresh_layout()
			await _settle()
			assert_eq(card.name_label.text, row.name)
			assert_eq(card._art_rect.size, Vector2(56, 56))
			assert_false(card._art_rect.intersects(card.name_label.get_rect()))
			var previous_bottom: float = maxf(card._art_rect.end.y, card.name_label.get_rect().end.y) + 4.0
			for label: Label in [card.price_label, card.availability_label]:
				assert_gte(label.position.y, previous_bottom)
				assert_lte(label.position.y + label.size.y, card.size.y - 8)
				assert_true(label.clip_text)
				previous_bottom = label.position.y + label.size.y
			card.hide()
