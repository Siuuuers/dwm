extends SceneTree
## Matched-payload proof of the checkpoint port's outgoing normalization/validation seam.
## Both variants use the current port and schema; only the normalization function differs.

const STRICT := preload("res://scripts/validation/StrictJson.gd")
const CANON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const SCHEMA := preload("res://scripts/infrastructure/save/SaveDocumentSchema.gd")
const PORT := preload("res://scripts/application/run/SaveManagerCheckpointPort.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var document := ""
	var variant := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--document="): document = argument.trim_prefix("--document=")
		if argument.begins_with("--variant="):
			if not _require(variant.is_empty(), "one normalization variant required"): return
			variant = argument.trim_prefix("--variant=")
	if not _require(not document.is_empty() and FileAccess.file_exists(document), "existing fixed document required"): return
	if not _require(variant in ["baseline", "candidate"], "known normalization variant required"): return
	var text := FileAccess.get_file_as_string(document)
	var parsed := STRICT.parse_object(text)
	if not _require(parsed.get("ok", false), "fixed payload strict parse"): return
	var validated := SCHEMA.validate(parsed.value)
	if not _require(validated.get("ok", false), "fixed payload schema"): return
	var proofs: Array = validated.value.candidate.recovery_journal
	# A legal recovery container can contain invalid fallback entries; our benchmark proofs cannot.
	for index: int in proofs.size():
		var bundle_check := SCHEMA._validate_bundle(proofs[index])
		if not _require(bundle_check.get("ok", false), "retained benchmark bundle %d: %s %s" % [index,
			bundle_check.get("code", ""), bundle_check.get("message", "")]): return
	var samples: Array[int] = []
	for index: int in 7:
		var started := Time.get_ticks_usec()
		var normalized: Variant
		if variant == "candidate":
			normalized = _historical_splice_normalization(parsed.value)
		else:
			normalized = PORT._normalize_json_string_types(parsed.value)
		var outgoing := SCHEMA.validate_outgoing(normalized, proofs)
		var elapsed := Time.get_ticks_usec() - started
		if not _require(outgoing.get("ok", false)
			and CANON._deep_same(outgoing.value, validated.value), "outgoing value exactly equals full validation"): return
		var emitted := CANON.stringify(outgoing.value.candidate)
		if not _require(emitted.get("ok", false) and str(emitted.value) + "\n" == text, "outgoing exact canonical bytes"): return
		# First two executions warm the engine; five samples are retained on identical bytes.
		if index >= 2: samples.append(elapsed)
	var ordered := samples.duplicate()
	ordered.sort()
	print("OUTGOING_NORMALIZATION_BENCHMARK: " + JSON.stringify({
		"variant": variant, "samples_us": samples,
		"median_us": ordered[2], "input_sha256": text.sha256_text(),
		"output_sha256": text.sha256_text(), "bytes": text.to_utf8_buffer().size(),
		"journal_bundles": proofs.size(), "validated_journal_bundles": proofs.size(),
		"schema_version": parsed.value.schema_version,
		"snapshot_schema_version": parsed.value.current_snapshot.snapshot.schema_version,
		"proof_source": "strict current validation of every fixed-payload bundle; seam measurement, not evidence that gameplay had a complete splice proof set"}))
	quit(0)

func _require(accepted: bool, message: String) -> bool:
	if not accepted:
		printerr("OUTGOING_NORMALIZATION_FAIL: " + message)
		quit(1)
	return accepted

static func _historical_splice_normalization(value: Variant) -> Variant:
	if value is Dictionary and value.get("schema_version") != SCHEMA.SCENE_DOCUMENT_VERSION \
			and value.get("recovery_journal") is Array:
		var envelope: Dictionary = value.duplicate()
		envelope["recovery_journal"] = []
		return PORT._normalize_json_string_types(envelope)
	return PORT._normalize_json_string_types(value)
