extends SceneTree

## Mounted Gallery record rendering at the native half-size window used by release captures.

const ARCHIVE := preload("res://tests/support/ArchivedGalleryProfile.gd")
const PROFILE := preload("res://autoload/ProfileManager.gd")
const LOCALIZATION := preload("res://autoload/LocalizationManager.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const FILES := preload("res://tests/support/FakeFileOps.gd")
const GALLERY := preload("res://scenes/menu/GalleryScene.tscn")
const ART := preload("res://scripts/data/ArtManifest.gd")

const LOCALES := ["en", "zh_CN", "zh_HK"]
const PERCENTS := [100, 125, 150]
const PALETTES := ["AfterHours", "Midnight"]

class ReplayBridge extends RefCounted:
	signal reached_replay_finished(result: Dictionary)
	var starts: Array[String] = []
	func configure_reached_replay(_profile: Object) -> Dictionary: return {"ok": true}
	func replay_scene_passage(id: String) -> Dictionary:
		starts.append(id)
		return {"ok": false}

var _viewport: SubViewport
var _profile: Node
var _localization: Node
var _gallery: Control
var _bridge := ReplayBridge.new()
var _folder := ""
var _samples: Array[Dictionary] = []
var _failures: Array[String] = []
var _checks := 0
var _captures := 0
var _deadline := 0
var _evidence_ready := false
var _art_overridden := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_deadline = Time.get_ticks_msec() + 60000
	var isolated := OS.get_environment("DWM_TEST_ROOT").replace("\\", "/").simplify_path().trim_suffix("/")
	var allowed := ProjectSettings.globalize_path("res://.godot/phase2r_tests").replace("\\", "/").simplify_path().trim_suffix("/")
	var wrapper_root := isolated.get_base_dir()
	_folder = ProjectSettings.globalize_path("user://evidence/gallery_record_native").replace("\\", "/").simplify_path()
	if not _check(isolated.get_file() == "dwm_test_root" and wrapper_root.to_lower().begins_with(allowed.to_lower() + "/")
			and DirAccess.dir_exists_absolute(isolated), "invalid isolated test root") \
			or not _check(_folder.to_lower().begins_with(wrapper_root.to_lower() + "/appdata/"),
				"evidence path escapes the isolated test root") \
			or not _check(DisplayServer.get_name() != "headless", "native renderer unavailable") \
			or not _check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "evidence directory unavailable"):
		_finish()
		return
	_evidence_ready = true
	ART.reload_placements()
	ART.set_overlay_info("", "cg.ending.alone.normal",
		"res://tests/fixtures/art/placement-cg.svg", Vector2i(1280, 448), "fixture")
	_art_overridden = true
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 360)
	_viewport.size_2d_override = Vector2i(1280, 720)
	_viewport.size_2d_override_stretch = true
	_viewport.handle_input_locally = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_profile = _create_profile()
	_localization = LOCALIZATION.new()
	_viewport.add_child(_profile)
	_viewport.add_child(_localization)
	var files := FILES.new()
	if not _check(_profile.initialize(STORAGE.new(isolated.path_join("gallery-record-native/profile"), files)).get("ok", false),
			"real Profile failed to initialize") \
			or not _check(_localization.initialize(_profile).get("ok", false), "real localization failed to initialize"):
		_finish()
		return
	var candidate: Dictionary = _profile.get_profile_snapshot().duplicate(true)
	candidate.preferences.dark_mode.available = true
	if not _check(_profile.commit_prepared_profile(candidate).get("ok", false), "Standard palette capability unavailable"):
		_finish()
		return
	for signature: Dictionary in [_alone("ending.alone.normal", "alone_normal"),
			_alone("ending.alone.dark_mode", "alone_dark_mode")]:
		if not _check(ARCHIVE.presentation(_profile, signature).get("ok", false), "reached fixture rejected"):
			_finish()
			return
	if not _check(ARCHIVE.ending(_profile, "ending.alone", "gallery-record-native:fixture").get("ok", false),
			"discovery fixture rejected"):
		_finish()
		return
	var home := Button.new()
	_viewport.add_child(home)
	_gallery = _create_gallery()
	if not _check(_gallery.configure_title_host(home, _localization, _profile).get("ok", false), "Gallery host rejected") \
			or not _check(_gallery.configure_replay(_bridge).get("ok", false), "real replay owner rejected"):
		_finish()
		return
	_viewport.add_child(_gallery)
	_gallery.open_in_title_host()
	await _frames()
	var normal_index := -1
	var versions: Array = _gallery.get("_versions")
	for index: int in range(versions.size()):
		if str(versions[index].signature.entry_id) == "ending.alone.normal": normal_index = index
	if not _check(normal_index >= 0, "normal reached presentation unavailable"):
		_finish()
		return
	(_gallery.get("_version_selector") as OptionButton).item_selected.emit(normal_index)
	await _frames()
	for locale: String in LOCALES:
		for percent: int in PERCENTS:
			for palette: String in PALETTES:
				if not await _sample(locale, percent, palette):
					_finish()
					return
	_check(_samples.size() == 18, "incomplete 18-tuple matrix")
	_finish()


func _create_gallery() -> Control:
	return GALLERY.instantiate()

func _create_profile() -> Node:
	return PROFILE.new()


func _alone(entry_id: String, form: String) -> Dictionary:
	return {"entry_id": entry_id, "schema_version": 1,
		"fields": {"ending_role": "core", "ending_form": form}}


func _sample(locale: String, percent: int, palette: String) -> bool:
	if not _check(Time.get_ticks_msec() < _deadline, "capture deadline exceeded"):
		return false
	if not _check(_localization.set_locale(locale).get("ok", false), "locale rejected: " + locale):
		return false
	var preferences := {
		&"preferences.accessibility.text_size": percent,
		&"preferences.accessibility.high_contrast": false,
		&"preferences.accessibility.colour_differentiation": "standard",
		&"preferences.dark_mode.next_run_enabled": palette == "Midnight",
	}
	if not _check(_profile.set_preferences(preferences).get("ok", false), "presentation preferences rejected"):
		return false
	await _frames()
	if not _check(not _gallery.get_node("%ReplayButton").visible, "Archived record offered Replay"):
		return false
	_samples.append({"locale": locale, "text_percent": percent, "palette": palette})
	return true

func _find_ink(image: Image, rect: Rect2i, ink: Color, face: Color) -> Vector2i:
	# The existing Source Sans/Han fonts are antialiased. Require a high-coverage
	# glyph pixel with the expected foreground/background blend, not a solid fill.
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var actual := image.get_pixel(x, y)
			var coverage := (actual.r - face.r) / (ink.r - face.r)
			if coverage >= 0.8 and coverage <= 1.01 and _near_rgb8(actual, face.lerp(ink, coverage)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_viewport.push_input(event, true)
		await process_frame
	await _frames()


func _frames() -> void:
	for _frame: int in 3: await RenderingServer.frame_post_draw


func _capture(filename: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image == null or not _check(image.save_png(_folder.path_join(filename)) == OK, "PNG write failed: " + filename):
		return null
	_captures += 1
	return image


func _near_rgb8(actual: Color, expected: Color) -> bool:
	return absi(roundi(actual.r * 255.0) - roundi(expected.r * 255.0)) <= 1 \
		and absi(roundi(actual.g * 255.0) - roundi(expected.g * 255.0)) <= 1 \
		and absi(roundi(actual.b * 255.0) - roundi(expected.b * 255.0)) <= 1


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("GALLERY_RECORD_NATIVE_FAILED: " + message)
	return condition


func _finish() -> void:
	if _evidence_ready:
		var report := FileAccess.open(_folder.path_join("gallery-record-native.json"), FileAccess.WRITE)
		if report != null:
			report.store_string(JSON.stringify({"ok": _failures.is_empty(), "failures": _failures,
				"checks": _checks, "captures": _captures, "requested_tuples": 18,
				"tuple_count": _samples.size(), "matrix_complete": _samples.size() == 18,
				"bridge_start_count": _bridge.starts.size(),
				"native_size": [640, 360], "logical_size": [1280, 720], "samples": _samples,
				"art_fixture": "res://tests/fixtures/art/placement-cg.svg",
				"scope": "Mounted Gallery, real Profile/catalogs/themes, injected viewport keyboard, archived records and native pixels; no hardware input, UIA, full visual-conformance, storage-Retry, or whole-journey claim."}, "\t") + "\n")
			report.close()
	print("GALLERY_RECORD_NATIVE_", "VERIFIED" if _failures.is_empty() else "FAILED",
		" captures=", _captures, " tuples=", _samples.size(), " evidence=", _folder)
	if _art_overridden: ART.reload_placements()
	if is_instance_valid(_viewport): _viewport.queue_free()
	quit(0 if _failures.is_empty() else 1)

func _focus_pixels(image: Image, logical: Rect2, outer: Color, inner: Color,
		substrate: Color, label: String) -> Dictionary:
	var native := Rect2i(Vector2i(logical.position / 2.0), Vector2i(logical.size / 2.0))
	var outer_rect := native.grow(4)
	var inner_rect := native.grow(2)
	var y := native.get_center().y
	var points: Array[Vector2i] = [Vector2i(native.position.x - 4, y),
		Vector2i(native.position.x - 2, y), Vector2i(native.position.x - 3, y),
		Vector2i(native.position.x - 1, y)]
	var expected: Array[Color] = [outer, inner, substrate, substrate]
	var names := ["outer ring", "inner ring", "outer gap", "inner gap"]
	var ok := true
	for index: int in points.size():
		ok = _check(_near_rgb8(image.get_pixelv(points[index]), expected[index]),
			label + " " + names[index] + " pixel changed") and ok
	return {"ok": ok, "logical_rect": [logical.position.x, logical.position.y, logical.size.x, logical.size.y],
		"outer_native": _rect_receipt(outer_rect), "inner_native": _rect_receipt(inner_rect),
		"points": _point_receipts(image, points)}


func _point_receipts(image: Image, points: Array[Vector2i]) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	for point: Vector2i in points:
		receipts.append({"point": [point.x, point.y], "rgb": image.get_pixelv(point).to_html(false)})
	return receipts


func _rect_receipt(rect: Rect2i) -> Array[int]:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
