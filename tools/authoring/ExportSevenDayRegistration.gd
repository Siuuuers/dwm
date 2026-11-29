extends SceneTree
## Run on the cloud Godot runner before focused tests/export. Native compiler owns hashes.
const TEMPLATES := preload("res://tools/authoring/AuthoredWeekRegistration.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const REGISTRATION_PATH := "res://data/manifests/scene_story_registration.json"
const LIBRARY_PATH := "res://data/manifests/dialogue_library_registration.json"
const START_PATH := "res://data/manifests/story_start.json"
const PASSAGES_PATH := "res://data/manifests/scene_passages.json"

func _initialize() -> void:
	# Registry selection is immutable. Validate in a fresh normal-story process,
	# after the generation process has written the previously absent registration.
	if OS.get_cmdline_user_args().has("--validate-seven-day-export"):
		_validate_export()
		return
	_export(false)

func _export(check_only: bool) -> void:
	var prepared: Dictionary = TEMPLATES.prepare()
	if not prepared.get("ok", false):
		push_error(str(prepared))
		quit(1)
		return
	var outputs := {
		REGISTRATION_PATH: prepared.value.registration,
		LIBRARY_PATH: prepared.value.dialogue_library,
		START_PATH: {"target_id": prepared.value.first_target_id},
		PASSAGES_PATH: prepared.value.passage_catalogue,
	}
	for path: String in outputs:
		if not _check_or_write(path, outputs[path], check_only):
			quit(1)
			return
	var status := "DIALOGIC_CONTRACT: PASS" if check_only else "SEVEN_DAY_REGISTRATION_EXPORTED"
	print(status + " first_target_id=" + prepared.value.first_target_id)
	quit(0)

func _validate_export() -> void:
	var manifest := preload("res://scripts/narrative/DialogicEntryManifest.gd")
	var installed: Dictionary = manifest.scene_registration()
	if not installed.ok:
		push_error(str(installed))
		quit(1)
		return
	var structural: Dictionary = preload("res://scripts/domain/narrative/SceneEventContract.gd").validate_bundle_structure(installed.value)
	if not structural.ok:
		push_error(str(structural))
		quit(1)
		return
	var text := FileAccess.get_file_as_string(REGISTRATION_PATH)
	var canonical: Dictionary = WRITER.stringify(installed.value)
	if not canonical.ok or text != str(canonical.value) + "\n" or text.trim_suffix("\n").sha256_text() != structural.value.fingerprint:
		push_error("Generated registration is not the canonical fingerprint input")
		quit(1)
		return
	var passages: Dictionary = manifest.validate_scene_registration_passages(installed.value)
	if not passages.ok:
		push_error(str(passages))
		quit(1)
		return
	var generated: Dictionary = preload("res://scripts/validation/StrictJson.gd").parse_object(FileAccess.get_file_as_string(PASSAGES_PATH))
	if not generated.ok or not WRITER._deep_same(generated.value, passages.value):
		push_error("Generated passage catalogue differs from authored registration")
		quit(1)
		return
	var library: Dictionary = preload("res://scripts/narrative/DialogueLibraryCatalogue.gd").ensure_loaded()
	if not library.ok:
		push_error(str(library))
		quit(1)
		return
	print("SEVEN_DAY_EXPORT_VALIDATED first_target_id=" + manifest.first_target_id())
	quit(0)

func _check_or_write(path: String, value: Dictionary, check_only: bool) -> bool:
	var encoded: Dictionary = WRITER.stringify(value)
	if not encoded.ok:
		push_error(str(encoded))
		return false
	if path == REGISTRATION_PATH:
		var structural: Dictionary = preload("res://scripts/domain/narrative/SceneEventContract.gd").validate_bundle_structure(str_to_var(encoded.value))
		if not structural.ok:
			push_error(str(structural))
			return false
	var contents := str(encoded.value) + "\n"
	if check_only:
		if FileAccess.get_file_as_string(path) != contents:
			push_error("Authored week export differs from " + path)
			return false
		return true
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write " + path)
		return false
	file.store_string(contents)
	file.close()
	return true
