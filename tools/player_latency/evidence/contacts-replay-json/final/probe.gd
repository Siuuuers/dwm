extends "res://tests/integration/scene_apps_connected_child.gd"

const PRIOR_MESSAGES := 64

func _install_content_registration() -> Dictionary:
	var built: Dictionary = CONTACT_CONTENT.new()._registration_bundle()
	if not built.ok: return built
	var rows: Array = built.value.contact_definitions.messages
	for i in PRIOR_MESSAGES:
		rows.append({"definition_id": "TEST.previous%03d" % i, "friend_id": "lavinia",
			"texts": {"en": "Previous message %d." % i}, "message_fact_ids": ["TEST.prevMsg%d" % i],
			"read_fact_ids": ["TEST.prevRead%d" % i]})
	return preload("res://scripts/narrative/DialogicEntryManifest.gd").configure_test_scene_registration(built.value)

var release_at := 0
var draw_at := 0
var count_at_draw := -1

func _measure_click(button: Control, action: String) -> void:
	assert_true(button.is_visible_in_tree(), action)
	var point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed: bool in [true, false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion, true)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		var start := Time.get_ticks_usec()
		if not pressed and action == "reply": release_at = start
		get_viewport().push_input(event, true)
		var dispatch := Time.get_ticks_usec() - start
		await RenderingServer.frame_post_draw
		if not pressed:
			print("PANEL_TIME ", action, " ", dispatch, " ", Time.get_ticks_usec() - start)

func test_contacts_mounted() -> void:
	if not _start_services(): return
	var audio: Node = get_node("/root/AudioManager")
	var started: Dictionary = saves.start_scene_new_run("target_a", {
		"route_id": "scene", "content_version": 1, "audio_context": audio.get_semantic_audio_context()})
	assert_eq(started.get("code"), &"scene_activation_pending")
	if started.get("code") != &"scene_activation_pending" or not await _await_ready(): return
	if not await _wait_line("scene.test.a", "line.scene.test.a.one"): return
	for i in PRIOR_MESSAGES:
		var identity: Dictionary = bootstrap._desktop_identity_nonce_issuer.issue(&"transaction_id")
		if not _ok(identity): return
		if not _ok(game.emit_scene_contact_message("TEST.previous%03d" % i, identity.value.token, identity.value.issuer_receipt)): return
	var issued: Dictionary = bootstrap._desktop_identity_nonce_issuer.issue(&"transaction_id")
	if not _ok(issued): return
	if not _ok(game.emit_scene_contact_message("TEST.message", issued.value.token, issued.value.issuer_receipt)): return
	var shell := await _open_apps(get_tree().current_scene)
	if shell == null: return
	var before: Dictionary = game.capture_run_snapshot_input()
	assert_false(game.resolve_scene_contact_facts(["TEST.fact.read"]).ok)
	await _measure_click(shell.launcher_buttons[&"contacts"], "first_open")
	assert_eq(shell._active_id, &"contacts")
	var app: Control = shell._cached_app_windows.get(&"contacts")
	assert_not_null(app)
	if app == null: return
	var panel: Control = app.contacts_panel
	var lavinia: Control = panel.rows[panel.FRIENDS.find("lavinia")]
	assert_true(lavinia.unread)
	await _measure_click(lavinia, "first_read")
	assert_eq(panel.selected_friend, "lavinia")
	assert_false(lavinia.unread)
	if not _ok(game.resolve_scene_contact_facts(["TEST.fact.read"])): return
	assert_eq(panel.transcript.accessibility_name, lavinia.accessibility_name)
	var projection: Dictionary = app._presentation_port.get_projection("lavinia")
	assert_eq(projection.value.entries[PRIOR_MESSAGES].texts.en, "TEST incoming.")

	var choice: Button = panel.messages.find_child("OrdinaryReplyY", true, false)
	assert_not_null(choice)
	if choice == null: return
	assert_true(choice.accessibility_name.contains("TEST reply."))
	assert_false(game.resolve_scene_contact_facts(["TEST.fact.reply"]).ok)
	var receipts: int = game.contacts.transaction_receipts.size()
	panel.pending_reply_drawn.connect(func(line: Dictionary):
		draw_at = Time.get_ticks_usec()
		count_at_draw = game.contacts.messages.lavinia.size()
		assert_eq(line.text, "TEST reply.")
	, CONNECT_ONE_SHOT)
	await get_tree().process_frame
	panel.transcript.ensure_control_visible(choice)
	await RenderingServer.frame_post_draw
	await _measure_click(choice, "reply")
	var frames := 1
	while game.contacts.messages.lavinia.size() < PRIOR_MESSAGES + 2 and Time.get_ticks_usec() < release_at + 5000000:
		await RenderingServer.frame_post_draw
		frames += 1
	var seen_at := Time.get_ticks_usec()
	assert_gt(draw_at, release_at)
	assert_eq(count_at_draw, PRIOR_MESSAGES + 1)
	assert_eq(game.contacts.messages.lavinia.size(), PRIOR_MESSAGES + 2)
	if game.contacts.messages.lavinia.size() != PRIOR_MESSAGES + 2: return
	assert_eq(game.contacts.messages.lavinia[PRIOR_MESSAGES + 1].direction, "outgoing")
	assert_eq(game.contacts.transaction_receipts.size(), receipts + 1)
	if not _ok(game.resolve_scene_contact_facts(["TEST.fact.reply"])): return
	var projected: Dictionary = app._presentation_port.get_projection("lavinia")
	assert_eq(projected.value.entries[PRIOR_MESSAGES + 1].texts.en, "TEST reply.")
	assert_eq(panel.transcript.accessibility_name, lavinia.accessibility_name)
	assert_eq(game.capture_run_snapshot_input().gameplay, before.gameplay)
	assert_eq(game.capture_run_snapshot_input().scene, before.scene)
	assert_false(saves._storage.exists("autosave.json"))
	print("REPLY_PHASE ", draw_at - release_at, " ", seen_at - release_at, " ", frames)

	var owner := preload("res://scripts/domain/contact/ContactInvitationState.gd")
	var context: Dictionary = game.capture_scene_contact_context()
	if not _ok(context): return
	var digest: String = context.value.registration_sha256
	var issuer: Object = bootstrap._desktop_identity_nonce_issuer
	var mutable: Dictionary = game.contacts.duplicate(true)
	var shallow: Dictionary = game.contacts.duplicate(true)
	shallow.transaction_receipts.make_read_only()
	var forms := {"published": game.contacts, "mutable": mutable, "shallow": shallow}
	for kind: String in forms:
		var value: Dictionary = forms[kind]
		if not _ok(owner.validate_scene_state(value, digest, issuer)): return
		var start := Time.get_ticks_usec()
		var accepted := 0
		for attempt in 3:
			if owner.validate_scene_state(value, digest, issuer).ok: accepted += 1
		var elapsed := Time.get_ticks_usec() - start
		assert_eq(accepted, 3)
		print("VALIDATE_BATCH ", kind, " ", elapsed)
	var forged: Dictionary = game.contacts.duplicate(true)
	var receipt: Dictionary = forged.transaction_receipts.values()[PRIOR_MESSAGES / 2]
	receipt.context.contacts_sha256 = "a".repeat(64)
	assert_false(owner.validate_scene_state(forged, digest, issuer).ok)
	preload("res://scripts/domain/ReadOnlyData.gd").freeze(forged, true)
	assert_false(owner.validate_scene_state(forged, digest, issuer).ok)
