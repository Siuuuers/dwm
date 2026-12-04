extends GutTest

const STORE := preload("res://scripts/infrastructure/identity/DesktopIssuerRootStore.gd")
const STORAGE := preload("res://scripts/infrastructure/storage/JsonFileStorage.gd")
const NAMESPACE := preload("res://tests/support/FakeDesktopNamespaceSource.gd")
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const PARSER := preload("res://scripts/validation/StrictJson.gd")

func test_reload_and_issue() -> void:
	var original := FileAccess.get_file_as_string(OS.get_environment("ISSUER_SEED"))
	var doc: Dictionary = PARSER.parse_object(original).value
	assert_eq(doc.receipts.size(),146)
	assert_eq(original,WRITER.stringify(doc).value)
	var source := NAMESPACE.new()
	for trial in 8:
		var folder := OS.get_environment("DWM_TEST_ROOT").path_join(str(trial))
		assert_eq(DirAccess.make_dir_recursive_absolute(folder),OK)
		var filename := folder.path_join("desktop-issuer-root.json")
		var file := FileAccess.open(filename,FileAccess.WRITE)
		file.store_string(original)
		file.close()
		var owner := STORE.new()
		assert_true(owner.configure(STORAGE.new(folder),source).ok)
		var start := Time.get_ticks_usec()
		var loaded := owner.ensure_loaded()
		var load_us := Time.get_ticks_usec()-start
		assert_true(loaded.ok)
		var cache_start := Time.get_ticks_usec()
		for i in 12: owner._rebuild_issue_canonical_cache(doc)
		var cache_us := Time.get_ticks_usec()-cache_start
		assert_eq(owner._compose_issue_document(int(doc.next_counter)),original)
		start = Time.get_ticks_usec()
		var issued := owner.issue(&"transaction_id")
		var issue_us := Time.get_ticks_usec()-start
		assert_true(issued.ok)
		assert_eq(issued.value.issuer_receipt.counter,doc.next_counter)
		var current: Dictionary = owner.capture().value
		var canonical: String = WRITER.stringify(current).value
		assert_eq(FileAccess.get_file_as_string(filename),canonical)
		assert_eq(FileAccess.get_file_as_string(filename+".bak"),original)
		print("ISSUER_BENCH ",JSON.stringify([trial,load_us,cache_us,issue_us,canonical.sha256_text()]))
	assert_eq(source.generate_calls,0)
