extends "res://tests/integration/authored_week_child.gd"

var expected_line := ""
var expected_text := ""
var audio: Node
var monitor := AudioEffectCapture.new()
var master_index := -1
var load_us := 0
var confirm_us := 0
var dispatch_us := 0
var ready_us := 0
var drawn_us := 0
var mixed_us := 0
var playback_id := 0
var ready_stream := ""
var exclusive := false
var times_ready := 0
var ready_context := {}
var first_level := 0.0
var load_source_music := ""

func _on_ready_audio() -> void:
	ready_us = Time.get_ticks_usec()
	times_ready += 1
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	ready_context = audio.get_semantic_audio_context()
	if not player.playing or not player.has_stream_playback(): return
	ready_stream = player.stream.resource_path
	playback_id = player.get_stream_playback().get_instance_id()
	exclusive = true
	for other: AudioStreamPlayer in audio._playback_port._players.values():
		if other != player and other.playing: exclusive = false
	monitor.clear_buffer()

func _after_draw() -> void:
	if load_us == 0: return
	if ready_us > 0 and mixed_us == 0 and exclusive:
		var n := monitor.get_frames_available()
		if n > 0:
			var samples := monitor.get_buffer(n)
			for sample: Vector2 in samples:
				if sample.length_squared() > 0.0000000001:
					mixed_us = Time.get_ticks_usec()
					first_level = sample.length_squared()
					break
	if drawn_us > 0: return
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != HOST: return
	var caption: Node = _caption()
	if not is_instance_valid(caption) or not caption.caption_text.is_visible_in_tree(): return
	if caption.caption_text.get_parsed_text() != expected_text or caption.caption_text.revealing: return
	if bridge._runtime_adapter.current_line_id() == expected_line:
		drawn_us = Time.get_ticks_usec()

func test_restore_with_story_music() -> void:
	_phase = "load"
	var parsed := PARSER.parse_object(FileAccess.get_file_as_string("user://authored-week-music-day1.json"))
	if not _ok(parsed): return
	var proof: Dictionary = parsed.value
	if not _setup_authored(): return
	expected_line = proof.saved_native.line_id
	expected_text = proof.saved_native.text
	audio = get_node("/root/AudioManager")
	master_index = AudioServer.get_bus_index("Master")
	AudioServer.add_bus_effect(master_index,monitor)
	saves.live_session_ready.connect(_on_ready_audio)
	RenderingServer.frame_post_draw.connect(_after_draw)
	Engine.set_meta(&"music_load_art_request", Callable(self,"_request_art"))
	get_tree().process_frame.connect(_poll_art)
	if not await _load_authored(2,proof): return
	var deadline := Time.get_ticks_msec()+2000
	while mixed_us == 0 and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	RenderingServer.frame_post_draw.disconnect(_after_draw)
	AudioServer.remove_bus_effect(master_index,AudioServer.get_bus_effect_count(master_index)-1)
	assert_eq(times_ready,1)
	assert_gt(load_us,0)
	assert_gt(dispatch_us,0)
	var start := confirm_us if confirm_us > 0 else load_us
	assert_gte(ready_us,start)
	assert_gte(drawn_us,start)
	assert_gte(mixed_us,ready_us)
	assert_true(exclusive)
	assert_eq(ready_stream,"res://audio/bgm/story_theme.nsf")
	assert_eq(ready_context.registration_sha256, proof.registration_sha256)
	assert_eq(ready_context.selection.plan_id,"template.shared.music.plan")
	assert_eq(ready_context,audio.get_semantic_audio_context())
	var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
	assert_true(player.playing)
	assert_eq(playback_id,player.get_stream_playback().get_instance_id())
	assert_gt(player.get_playback_position(),0.0)
	assert_eq(FileAccess.get_sha256("user://profile.json"),proof.profile_sha256)
	assert_eq(_autosave_sha256(),proof.autosave_sha256)
	await _verify_art()
	print("MUSIC_LOAD ", JSON.stringify({"source":load_source_music,"confirmed":confirm_us>0,
		"dispatch":dispatch_us,"ready":ready_us-start,"drawn":drawn_us-start,
		"mixed":mixed_us-start,"ready_to_mix":mixed_us-ready_us,"line":expected_line,
		"stream":ready_stream,"rate":AudioServer.get_mix_rate()}, "", true))

func _click(control: Control) -> void:
	var kind := ""
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == MENU:
		var app: Node = scene._backup_app_instance
		if is_instance_valid(app):
			if control == app.action_buttons.get("load"): kind = "load"
			elif is_instance_valid(app.confirmation) and control == app.confirmation.confirm_button: kind = "confirm"
	var overlay := get_tree().root.find_child("GutLayer",true,false)
	if overlay is CanvasLayer: overlay.hide()
	var point := control.get_global_transform_with_canvas() * (control.size/2.0)
	for pressed: bool in [true,false]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion,true)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		if not pressed and kind == "load":
			var player: AudioStreamPlayer = audio._playback_port._players[audio._music_player]
			load_source_music = player.stream.resource_path if player.playing else "silent"
			load_us = Time.get_ticks_usec()
		if not pressed and kind == "confirm": confirm_us = Time.get_ticks_usec()
		get_viewport().push_input(event,true)
		if not pressed and kind != "":
			dispatch_us = Time.get_ticks_usec() - (confirm_us if kind == "confirm" else load_us)
		await get_tree().process_frame
	for frame: int in 3: await get_tree().process_frame

const ART := preload("res://scripts/data/ArtManifest.gd")
var art_requests: Array[String] = []
var retained: Array[Resource] = []
var scheduled_after_us := -1
var requests := 0
var submits := 0
var requested_after_us := -1
var ready_after_us := -1

func _request_art(presentation: Dictionary) -> void:
	if load_us == 0: return
	requests += 1
	scheduled_after_us = Time.get_ticks_usec()-load_us
	_submit_after_input.call_deferred(presentation)

func _submit_after_input(presentation: Dictionary) -> void:
	requested_after_us = Time.get_ticks_usec()-load_us
	if OS.get_environment("DWM_PROBE_OVERLAP") != "yes": return
	for id: String in [presentation.background]+presentation.portraits:
		var path := ART.get_asset_path(id)
		if path.is_empty() or path in art_requests or ResourceLoader.has_cached(path): continue
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			art_requests.append(path)
			submits += 1

func _poll_art() -> void:
	for i in range(art_requests.size()-1,-1,-1):
		var path := art_requests[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var resource := ResourceLoader.load_threaded_get(path)
		assert_not_null(resource)
		retained.append(resource)
		art_requests.remove_at(i)
		if art_requests.is_empty(): ready_after_us = Time.get_ticks_usec()-load_us

func _verify_art() -> void:
	var deadline := Time.get_ticks_msec()+2000
	while not art_requests.is_empty() and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	assert_true(art_requests.is_empty())
	assert_eq(requests,1)
	var threaded: bool = OS.get_environment("DWM_PROBE_OVERLAP")=="yes"
	assert_eq(submits,2 if threaded else 0)
	get_tree().process_frame.disconnect(_poll_art)
	Engine.remove_meta(&"music_load_art_request")
	var views := get_tree().root.find_children("*","Control",true,false)
	for view: Control in views:
		if view.get_script() != preload("res://scripts/ui/art/SceneArtView.gd") or not view.is_visible_in_tree(): continue
		var digests := []
		for tex_rect: TextureRect in [view._background,view._portraits[0]]:
			var texture := tex_rect.texture
			assert_not_null(texture)
			if texture == null: return
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(texture.get_image().get_data())
			digests.append([texture.resource_path,ctx.finish().hex_encode()])
		print("OVERLAP ", JSON.stringify({"submitted":submits,"scheduled":scheduled_after_us,"request":requested_after_us,"collected":ready_after_us,"textures":digests}))
		return
	fail_test("Restored art view was not visible")
