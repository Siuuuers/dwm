extends SceneTree

const SIGNATURE := preload("res://scripts/domain/narrative/PresentationSignature.gd")
const FIELDS := ["entry_id", "day", "role", "ending_id", "allowed_ending_forms", "presentation_signature_schema"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _measure():
		push_error("Presentation record benchmark failed")
		quit(1)
		return
	await root.get_node("ApplicationBootstrap").request_quit()


func _measure() -> bool:
	var ids := []
	const INDEX_PATH := "res://data/manifests/presentations.bin"
	var packed := FileAccess.file_exists(INDEX_PATH)
	if packed:
		var index: Variant = load("res://scripts/data/PackedCatalog.gd").read(INDEX_PATH)
		if not index is Dictionary or not index.get("entries") is Dictionary: return false
		ids = index.entries.keys()
	else:
		var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SIGNATURE.MANIFEST_PATH))
		packed = manifest.has("presentation_schemas")
		for row: Dictionary in manifest.entries:
			ids.append(row.entry_id)
	if ids.is_empty(): return false
	var first: String = ids[0]
	var saved := SIGNATURE._entries
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	SIGNATURE._entries = {}
	for id: String in ids:
		var located := SIGNATURE.entry_record_view(id)
		if not located.ok: return false
		var record: Dictionary = located.value
		if id != "ending.alone.normal":
			for field: String in FIELDS:
				if not record.has(field): return false
			if packed and record.size() != FIELDS.size(): return false
			if record.size() > FIELDS.size():
				var projected := {}
				for field: String in FIELDS:
					projected[field] = record[field]
				record = projected
		hash.update(var_to_bytes(record))
	print("records=%d sha256=%s" % [ids.size(), hash.finish().hex_encode()])
	for sample in 12:
		var start := Time.get_ticks_usec()
		for i in 20:
			SIGNATURE._entries = {}
			if not SIGNATURE.entry_record_view(first).ok: return false
		var middle := Time.get_ticks_usec()
		for i in 20:
			SIGNATURE._entries = {}
			for id: String in ids:
				if not SIGNATURE.entry_record_view(id).ok: return false
		print("sample=%d records_us=%d all_us=%d" % [sample, middle - start, Time.get_ticks_usec() - middle])
	SIGNATURE._entries = saved
	return true
