extends "res://addons/gut/test.gd"

const SCHEMA := preload("res://scripts/domain/schedule/ScheduleStateSchema.gd")

func _sha256(text: String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(text.to_utf8_buffer())
	return context.finish().hex_encode()


func test_canonical_projection_is_lowercase_sha256_over_canonical_bytes() -> void:
	var value := {"b": [1, 2], "a": "x"}
	var canonical: Dictionary = SCHEMA.canonical_json(value)
	assert_true(canonical.get("ok", false), str(canonical))
	if not canonical.get("ok", false):
		return
	var expected_text: Dictionary = CanonicalJsonWriter.stringify(value)
	assert_true(expected_text.get("ok", false))
	assert_eq(str(canonical["value"]["text"]), str(expected_text["value"]),
		"J(value) is exactly CanonicalJsonWriter.stringify")
	var hashed: Dictionary = SCHEMA.canonical_sha256(value)
	assert_true(hashed.get("ok", false), str(hashed))
	var digest := str(hashed["value"]["sha256"])
	assert_eq(digest, _sha256(str(expected_text["value"])),
		"H(value) is SHA-256 over the canonical UTF-8 bytes with no trailing newline")
	assert_eq(digest, digest.to_lower(), "the digest is lowercase")
	assert_eq(digest.length(), 64)
	var empty_hash: Dictionary = SCHEMA.canonical_sha256([])
	assert_eq(str(empty_hash["value"]["sha256"]), _sha256("[]"), "H([]) is the empty-array digest")
