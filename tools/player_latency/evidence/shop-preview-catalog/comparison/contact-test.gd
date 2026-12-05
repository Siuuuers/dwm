
func test_window_focus_loss_cancels_held_pointer_and_allows_fresh_release() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	var activations: Array = []
	card.pressed.connect(func(): activations.append(true))
	var point := card.get_global_rect().get_center()
	await _mouse(point, true)
	assert_true(card._held)
	card.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_false(card._held)
	assert_false(card._hover)
	await _mouse(point, false)
	assert_eq(activations.size(), 0)
	await _mouse(point, true)
	await _mouse(point, false)
	assert_eq(activations.size(), 1)

func test_cancel_during_keyboard_accept_keeps_focus_and_allows_next_press() -> void:
	var card := _card(CATALOG_PROJECTION.project(_valid_rows()).value[0])
	await _settle()
	card.grab_focus()
	var activations: Array = []
	card.pressed.connect(func(): activations.append(true))
	for attempt in 2:
		for held in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.pressed = held
			_card_viewport.push_input(key, true)
			await _settle()
			if held and attempt == 0:
				card.cancel_contact()
				assert_true(card.has_focus())
		assert_eq(activations.size(), attempt)
