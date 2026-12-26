# tests/unit/test_strict_json.gd
extends "res://addons/gut/test.gd"
const PROBE := preload("res://tests/support/DynamicScriptProbe.gd")

var _strict: Script
var _writer: Script
var _schema_validator: Script

func before_all() -> void:
	var strict_result: Dictionary = PROBE.load_script("res://scripts/validation/StrictJson.gd")
	assert_true(strict_result.get("ok", false), "StrictJson must load: %s" % strict_result)
	if strict_result.get("ok", false):
		_strict = strict_result["value"]
	var writer_result: Dictionary = PROBE.load_script("res://scripts/validation/CanonicalJsonWriter.gd")
	assert_true(writer_result.get("ok", false), "CanonicalJsonWriter must load: %s" % writer_result)
	if writer_result.get("ok", false):
		_writer = writer_result["value"]
	var schema_result: Dictionary = PROBE.load_script("res://scripts/validation/JsonSchemaValidator.gd")
	assert_true(schema_result.get("ok", false), str(schema_result))
	if schema_result.get("ok", false): _schema_validator = schema_result["value"]

func test_strict_parser_accepts_nested_object_and_detaches_values() -> void:
	var text := '{"a":[1,true,null,{"b":-2.5e1}]}'
	var result: Dictionary = _strict.call(&"parse_object", text)
	assert_true(result.get("ok", false), str(result))
	assert_eq(result.get("value"), {"a": [1, true, null, {"b": -25.0}]})
	var second: Dictionary = _strict.call(&"parse_object", text)
	result.value.a[3].b = 0
	assert_eq(second.value.a[3].b, -25.0)

func test_strict_parser_rejects_duplicate_keys_before_materialization() -> void:
	var result: Dictionary = _strict.call(&"parse_object", "{\"same\":1,\"same\":2}")
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"duplicate_key")

func test_strict_parser_rejects_non_object_root_and_trailing_tokens() -> void:
	assert_eq(_strict.call(&"parse_object", "[1]").get("code"), &"object_root_required")
	assert_eq(_strict.call(&"parse_object", "{} true").get("code"), &"trailing_tokens")

func test_strict_parser_rejects_invalid_strings_and_lone_surrogates() -> void:
	assert_eq(_strict.call(&"parse_object", "{\"x\":\"\\q\"}").get("code"), &"invalid_escape")
	assert_eq(_strict.call(&"parse_object", "{\"x\":\"\\uD800\"}").get("code"), &"invalid_surrogate")
	assert_eq(_strict.call(&"parse_object", "{\"x\":\"\\uDC00\"}").get("code"), &"invalid_surrogate")
	var paired: Dictionary = _strict.call(&"parse_object", "{\"x\":\"\\uD83D\\uDE3D\"}")
	assert_true(paired.get("ok", false), str(paired))
	assert_eq(paired["value"]["x"], "😽")

func test_truncated_escapes_and_literals_report_the_missing_character() -> void:
	for prefix in ['{"x":"\\u', '{"x":"\\ud83d\\u']:
		for length in range(4):
			var text: String = prefix + "De3D".left(length)
			for suffix in ["", "g"]:
				var result: Dictionary = _strict.call(&"parse_object", text + suffix)
				assert_eq(result.get("code"), &"invalid_unicode_escape")
				assert_eq(result.get("column"), text.length() + 1)
	for text in ['{"x":"\\ud83d', '{"x":"\\ud83d\\', '{"x":tru', '{"x":fals', '{"x":nul']:
		var result: Dictionary = _strict.call(&"parse_object", text)
		assert_eq(result.get("code"), &"invalid_surrogate" if text.contains("\\u") else &"invalid_literal")
		assert_eq(result.get("column"), text.length() + 1)

func test_strict_parser_rejects_bad_numbers_and_integer_overflow() -> void:
	assert_false(_strict.call(&"parse_object", "{\"x\":01}").get("ok", true))
	assert_eq(_strict.call(&"parse_object", "{\"x\":9223372036854775808}").get("code"), &"integer_overflow")
	assert_eq(_strict.call(&"parse_object", "{\"x\":-9223372036854775809}").get("code"), &"integer_overflow")
	assert_true(_strict.call(&"parse_object", "{\"x\":-9223372036854775808}").get("ok", false))

func test_integer_accumulation_preserves_signed_limits_and_float_suffixes() -> void:
	var text := '{"n":[0,-0,9,-7,999999999999999999,-999999999999999999,1000000000000000000,9223372036854775807]}'
	var parsed: Dictionary = _strict.call(&"parse_object", text, true)
	assert_true(parsed.ok)
	assert_eq(parsed.value.n, [0, 0, 9, -7, 999999999999999999, -999999999999999999, 1000000000000000000, 9223372036854775807])
	for value: Variant in parsed.value.n:
		assert_eq(typeof(value), TYPE_INT)
	for token: String in ["-0.125", "1e2", "99999999999999999999e-18", "9223372036854775808.5"]:
		var result: Dictionary = _strict.call(&"parse_object", '{"n":' + token + '}')
		assert_true(result.ok, token)
		assert_eq(typeof(result.value.n), TYPE_FLOAT)
		assert_eq(result.value.n, token.to_float())

func test_number_errors_stop_at_the_first_missing_or_invalid_digit() -> void:
	for token in ["-", "-0.", "17.", "1E", "1e+", "-0.25E-"]:
		var prefix: String = '{"雪😽":' + token
		var result: Dictionary = _strict.call(&"parse_object", prefix + "}")
		assert_eq(result.get("code"), &"invalid_number", token)
		assert_eq(result.get("column"), prefix.length() + 1, token)
	var leading_zero: Dictionary = _strict.call(&"parse_object", '{"x":-012}')
	assert_eq(leading_zero.get("code"), &"invalid_number")
	assert_eq(leading_zero.get("column"), 8)

func test_plain_unicode_key_collides_with_escaped_spelling() -> void:
	var result: Dictionary = _strict.call(&"parse_object", '{"雪😽":1,"\\u96EA\\uD83D\\uDE3D":2}')
	assert_eq(result.get("code"), &"duplicate_key")

func test_strict_parser_reports_first_error_location() -> void:
	var result: Dictionary = _strict.call(&"parse_object", "{\n  \"x\": @\n}")
	assert_false(result.get("ok", true))
	assert_eq(result.get("line"), 2)
	assert_eq(result.get("column"), 8)

func test_nested_null_and_empty_containers_remain_read_only() -> void:
	var result: Dictionary = _strict.call(&"parse_object", '{"a":[null,{},[]]}', true)
	assert_true(result.get("ok", false), str(result))
	if result.get("ok", false):
		assert_true(result.is_read_only())
		assert_true(result.value.is_read_only())
		assert_true(result.value.a.is_read_only())
		assert_null(result.value.a[0])
		assert_true(result.value.a[1].is_read_only())
		assert_true(result.value.a[2].is_read_only())

func test_mixed_json_whitespace_preserves_error_locations() -> void:
	var cases := [
		{"text": "{\r\n\t\"x\"\t:\r@}", "line": 2, "column": 8, "code": &"unexpected_token"},
		{"text": "\r\n\t ", "line": 2, "column": 3, "code": &"unexpected_eof"},
		{"text": "{}" + String.chr(0xA0), "line": 1, "column": 3, "code": &"trailing_tokens"},
	]
	for sample: Dictionary in cases:
		var result: Dictionary = _strict.call(&"parse_object", sample.text)
		assert_eq(result.get("code"), sample.code)
		assert_eq(result.get("line"), sample.line)
		assert_eq(result.get("column"), sample.column)

func test_compact_members_mix_with_whitespace_and_keep_error_positions() -> void:
	var text := '{"a":1,"b" : [true, null],\n "c":{},"d":2}'
	var result: Dictionary = _strict.parse_object(text, true)
	assert_eq(result.get("value"), {"a": 1, "b": [true, null], "c": {}, "d": 2})
	var cases := [
		['{"a":1,"a":2}', &"duplicate_key", 11],
		['{"a":1,"b"', &"colon_required", 11],
		['{"a":1,"b"\t!', &"colon_required", 12],
		['{"a":1,"b":', &"unexpected_eof", 12],
		['{"a":1,', &"object_key_required", 8],
		['{"a":1', &"comma_or_end_required", 7],
	]
	for sample: Array in cases:
		var failure: Dictionary = _strict.parse_object(sample[0])
		assert_eq(failure.get("code"), sample[1], sample[0])
		assert_eq(failure.get("line"), 1)
		assert_eq(failure.get("column"), sample[2], sample[0])

func test_only_json_whitespace_can_separate_values_from_delimiters() -> void:
	for codepoint in range(1, 33):
		var separator := String.chr(codepoint)
		var result: Dictionary = _strict.parse_object('{"a":' + separator + '[true, false, null, -3, 2.5]}')
		if codepoint in [9, 10, 13, 32]:
			assert_eq(result.get("value"), {"a": [true, false, null, -3, 2.5]})
		else:
			assert_eq(result.get("code"), &"unexpected_token")
			assert_eq(result.get("column"), 6)

func test_canonical_writer_is_stable_across_dictionary_insertion_order() -> void:
	var first := {"z": 1, "a": 2, "nested": {"b": true, "a": false}}
	var second := {"nested": {"a": false, "b": true}, "a": 2, "z": 1}
	var one: Dictionary = _writer.call(&"stringify", first)
	var two: Dictionary = _writer.call(&"stringify", second)
	assert_true(one.get("ok", false), str(one))
	assert_eq(one, two)
	assert_eq(one.get("value"), "{\"a\":2,\"nested\":{\"a\":false,\"b\":true},\"z\":1}")

func test_canonical_writer_preserves_types_and_escapes_controls() -> void:
	var result: Dictionary = _writer.call(&"stringify", {"f": 1.0, "s": "a\n\u0001", "zero": -0.0})
	assert_true(result.get("ok", false), str(result))
	assert_eq(result.get("value"), "{\"f\":1.0,\"s\":\"a\\n\\u0001\",\"zero\":0.0}")
	for difficult_float in [0.1, 1.2345678901234567, 1.0e-200, 1.0e200]:
		var round_trip: Dictionary = _writer.call(&"stringify", {"value": difficult_float})
		assert_true(round_trip.get("ok", false), "float must round-trip exactly: %s" % round_trip)

func test_canonical_writer_rejects_unsupported_values_and_invalid_keys() -> void:
	assert_eq(_writer.call(&"stringify", {"bad": Vector2.ZERO}).get("code"), &"unsupported_type")
	assert_eq(_writer.call(&"stringify", {1: "bad"}).get("code"), &"invalid_key_type")

func test_schema_files_are_strict_json_and_validate_closed_objects() -> void:
	var schema_text := FileAccess.get_file_as_string("res://schemas/localization/ui-locale.schema.json")
	var parsed: Dictionary = _strict.call(&"parse_object", schema_text)
	assert_true(parsed.get("ok", false), str(parsed))
	var valid := {"schema_version": 1, "locale": "en", "messages": []}
	assert_true(_schema_validator.call(&"check", valid, parsed["value"]).get("ok", false))
	valid["unknown"] = true
	assert_false(_schema_validator.call(&"check", valid, parsed["value"]).get("ok", true))


func test_ascii_span_accepts_every_safe_printable_character_in_keys_and_values() -> void:
	var safe := ""
	for codepoint in range(0x20, 0x7F):
		if codepoint != 0x22 and codepoint != 0x5C:
			safe += String.chr(codepoint)
	var result: Dictionary = _strict.call(&"parse_object", "{\"" + safe + "\":\"" + safe.repeat(8) + "\"}")
	assert_true(result.get("ok", false), str(result))
	assert_eq(result.get("value"), {safe: safe.repeat(8)})

func test_ascii_spans_resume_after_unicode_and_every_escape() -> void:
	var unicode := String.chr(0x4E2D) + String.chr(0x1F63D)
	var encoded := "prefix" + unicode + "suffix\\\"\\\\\\/\\b\\f\\n\\r\\t\\u4E2D\\uD83D\\uDE3Dend"
	var expected := "prefix" + unicode + "suffix\"\\/\b\f\n\r\t" + unicode + "end"
	var result: Dictionary = _strict.call(&"parse_object", "{\"x\":\"" + encoded + "\"}")
	assert_true(result.get("ok", false), str(result))
	assert_eq(result.get("value"), {"x": expected})

func test_ascii_span_errors_preserve_exact_line_and_column() -> void:
	var cases := [
		{"text": "{\n  \"x\":\"abc" + String.chr(1) + "\"}", "code": &"invalid_string_character", "line": 2, "column": 11},
		{"text": "{\n  \"x\":\"abc\\q\"}", "code": &"invalid_escape", "line": 2, "column": 13},
		{"text": "{\n\"same\":1,\n\"same\":2}", "code": &"duplicate_key", "line": 3, "column": 7},
		{"text": "{\"x\":\"abc", "code": &"unexpected_eof", "line": 1, "column": 10},
		{"text": "{\"x\":\"abc\\uD800\"}", "code": &"invalid_surrogate", "line": 1, "column": 16},
		{"text": "{\"x\":\"abc\ndef\"}", "code": &"invalid_string_character", "line": 1, "column": 10},
	]
	for item: Dictionary in cases:
		var result: Dictionary = _strict.call(&"parse_object", item["text"])
		assert_false(result.get("ok", true), str(item))
		assert_eq(result.get("code"), item["code"], str(item))
		assert_eq(result.get("line"), item["line"], str(item))
		assert_eq(result.get("column"), item["column"], str(item))

func test_ascii_span_keeps_integer_and_float_types_and_boundaries() -> void:
	var result: Dictionary = _strict.call(&"parse_object", "{\"label\":\"ordinary_ascii\",\"min\":-9223372036854775808,\"max\":9223372036854775807,\"float\":1.0,\"exponent\":-2.5e1}")
	assert_true(result.get("ok", false), str(result))
	var value: Dictionary = result.get("value", {})
	assert_eq(typeof(value.get("min")), TYPE_INT)
	assert_eq(typeof(value.get("max")), TYPE_INT)
	assert_eq(typeof(value.get("float")), TYPE_FLOAT)
	assert_eq(typeof(value.get("exponent")), TYPE_FLOAT)
	assert_eq(value.get("min"), -9223372036854775807 - 1)
	assert_eq(value.get("max"), 9223372036854775807)
	assert_eq(value.get("float"), 1.0)
	assert_eq(value.get("exponent"), -25.0)


func test_ascii_key_rejects_equivalent_escaped_duplicate_spelling() -> void:
	var result: Dictionary = _strict.call(&"parse_object", "{\"same\":1,\"\\u0073ame\":2}")
	assert_false(result.get("ok", true), str(result))
	assert_eq(result.get("code"), &"duplicate_key")
	assert_eq(result.get("line"), 1)
	assert_eq(result.get("column"), 22)

func test_canonical_string_fast_return_preserves_entire_safe_ascii_and_empty() -> void:
	var safe := ""
	for codepoint in range(0x20, 0x7F):
		if codepoint != 0x22 and codepoint != 0x5C:
			safe += String.chr(codepoint)
	for value: String in ["", safe, safe.repeat(8)]:
		var emitted: Dictionary = _writer.call(&"_emit_string", value)
		assert_eq(emitted, {"ok": true, "value": '"' + value + '"'})
		var document: Dictionary = _writer.call(&"stringify", {value: value})
		assert_true(document.get("ok", false), str(document))
		assert_eq(document.get("value"), '{"' + value + '":"' + value + '"}')

func test_canonical_string_fast_return_exclusions_keep_exact_original_escaping() -> void:
	var unicode := String.chr(0x4E2D) + String.chr(0x1F63D)
	var cases := [
		{"input": "safe\"suffix", "expected": "\"safe\\\"suffix\""},
		{"input": "safe\\suffix", "expected": "\"safe\\\\suffix\""},
		{"input": "safe\n", "expected": "\"safe\\n\""},
		{"input": "safe\r\t\b\f", "expected": "\"safe\\r\\t\\b\\f\""},
		{"input": "safe" + String.chr(1), "expected": "\"safe\\u0001\""},
		{"input": "safe" + String.chr(0x7F), "expected": '"safe' + String.chr(0x7F) + '"'},
		{"input": "safe" + unicode + "suffix", "expected": '"safe' + unicode + 'suffix"'},
	]
	for item: Dictionary in cases:
		var emitted: Dictionary = _writer.call(&"_emit_string", item["input"])
		assert_eq(emitted, {"ok": true, "value": item["expected"]}, str(item))
		var document: Dictionary = _writer.call(&"stringify", {"x": item["input"]})
		assert_true(document.get("ok", false), str(document))
		assert_eq(document.get("value"), '{"x":' + item["expected"] + '}', str(item))


func test_complete_ascii_tokens_decode_every_simple_escape_in_a_long_nested_receipt() -> void:
	var long_receipt_id := "receipt." + "abCD09_-/".repeat(512)
	var encoded_detail := 'quote:\\" slash:\\/ backslash:\\\\ controls:\\b\\f\\n\\r\\t'
	var text := '{"ledger":{"records":[{"receipt_id":"' + long_receipt_id \
		+ '","detail":"' + encoded_detail \
		+ '"}]},"next_sequence":9223372036854775807,"retry_sequence":-9223372036854775808}'
	var parsed: Dictionary = _strict.call(&"parse_object", text)
	assert_true(parsed.get("ok", false), str(parsed))
	if not parsed.get("ok", false):
		return
	var value: Dictionary = parsed["value"]
	var record: Dictionary = value["ledger"]["records"][0]
	var expected_detail := "quote:\" slash:/ backslash:\\ controls:" \
		+ String.chr(8) + String.chr(12) + "\n\r\t"
	assert_eq(record["receipt_id"], long_receipt_id)
	assert_eq(record["detail"], expected_detail)
	assert_eq(typeof(value["next_sequence"]), TYPE_INT)
	assert_eq(value["next_sequence"], 9223372036854775807)
	assert_eq(typeof(value["retry_sequence"]), TYPE_INT)
	assert_eq(value["retry_sequence"], -9223372036854775807 - 1)


func test_closed_ascii_token_preserves_offset_for_following_malformed_member() -> void:
	var result: Dictionary = _strict.call(&"parse_object",
		"{\n  \"escaped\":\"a\\\"b\\\\c\\/d\\t\", @}")
	assert_false(result.get("ok", true), str(result))
	assert_eq(result.get("code"), &"object_key_required")
	assert_eq(result.get("line"), 2)
	assert_eq(result.get("column"), 29)


func test_escaped_key_spelling_still_collides_after_complete_token_decode() -> void:
	var result: Dictionary = _strict.call(&"parse_object", '{"a/b":1,"a\\/b":2}')
	assert_false(result.get("ok", true), str(result))
	assert_eq(result.get("code"), &"duplicate_key")
	assert_eq(result.get("line"), 1)
	assert_eq(result.get("column"), 16)


func test_mixed_raw_unicode_and_unicode_escape_fallback_preserve_values_and_next_error() -> void:
	var unicode := String.chr(0x4E2D) + String.chr(0x1F63D)
	var valid: Dictionary = _strict.call(&"parse_object",
		'{"fast":"ready\\t","unicode":"' + unicode + '\\u4E2D\\uD83D\\uDE3D","tail":7}')
	assert_true(valid.get("ok", false), str(valid))
	if valid.get("ok", false):
		assert_eq(valid["value"], {"fast": "ready\t", "unicode": unicode + unicode, "tail": 7})
		assert_eq(typeof(valid["value"]["tail"]), TYPE_INT)
	var malformed: Dictionary = _strict.call(&"parse_object", '{"unicode":"' + unicode + '",@}')
	assert_false(malformed.get("ok", true), str(malformed))
	assert_eq(malformed.get("code"), &"object_key_required")
	assert_eq(malformed.get("line"), 1)
	assert_eq(malformed.get("column"), 17)


func test_complete_raw_unicode_token_preserves_json_boundaries_and_simple_escapes() -> void:
	var boundaries := _raw_unicode_boundaries()
	var encoded := 'prefix\\"\\\\\\/\\b\\f\\n\\r\\t' + boundaries + 'suffix'
	var text := '{"token":"' + encoded + '"}'
	var parsed: Dictionary = _strict.call(&"parse_object", text)
	assert_true(parsed.get("ok", false), str(parsed))
	if not parsed.get("ok", false):
		return
	var controls := String.chr(8) + String.chr(12) + "\n\r\t"
	assert_eq(parsed["value"]["token"], 'prefix"\\/' + controls + boundaries + "suffix")


func test_closed_raw_unicode_token_counts_codepoints_before_a_malformed_member() -> void:
	var boundaries := _raw_unicode_boundaries()
	var result: Dictionary = _strict.call(&"parse_object", '{"x":"' + boundaries + '\\t",@}')
	assert_false(result.get("ok", true), str(result))
	assert_eq(result.get("code"), &"object_key_required")
	assert_eq(result.get("line"), 1)
	assert_eq(result.get("column"), 23,
		"twelve Unicode codepoints and one two-byte escape advance columns by codepoints, not UTF-8 bytes")


func test_long_heavily_escaped_token_with_raw_unicode_near_the_end_decodes_exactly() -> void:
	var encoded_piece := 'alpha\\"beta\\\\gamma\\/delta\\b\\f\\n\\r\\t'
	var decoded_piece := 'alpha"beta\\gamma/delta' + String.chr(8) + String.chr(12) + "\n\r\t"
	var unicode_tail := _raw_unicode_boundaries()
	var encoded := encoded_piece.repeat(512) + unicode_tail + '\\tfinished'
	var parsed: Dictionary = _strict.call(&"parse_object", '{"receipt":"' + encoded + '"}')
	assert_true(parsed.get("ok", false), str(parsed))
	if parsed.get("ok", false):
		assert_eq(parsed["value"]["receipt"], decoded_piece.repeat(512) + unicode_tail + "\tfinished")


func test_long_unterminated_escaped_unicode_token_retains_exact_fallback_diagnostic() -> void:
	var encoded_piece := 'alpha\\"beta\\\\gamma\\/delta\\b\\f\\n\\r\\t'
	var text := '{"receipt":"' + encoded_piece.repeat(512) + _raw_unicode_boundaries()
	var result: Dictionary = _strict.call(&"parse_object", text)
	assert_false(result.get("ok", true), str(result))
	assert_eq(result.get("code"), &"unexpected_eof")
	assert_eq(result.get("line"), 1)
	assert_eq(result.get("column"), text.length() + 1)


func _raw_unicode_boundaries() -> String:
	var value := ""
	for codepoint: int in [0x7F, 0x80, 0x85, 0x9F, 0xFEFF, 0x2028, 0x2029,
			0xFDD0, 0xFFFE, 0xFFFF, 0x10FFFF, 0x1F63D]:
		value += String.chr(codepoint)
	return value


func test_string_scan_resumes_after_special_tokens_and_whitespace() -> void:
	var text := '{"a":"one","b":"two","c":"台詞\\n😽",\n\t"d":"\\u0044","e":"end"}'
	var parsed: Dictionary = _strict.call(&"parse_object", text, true)
	assert_true(parsed.ok)
	assert_eq(parsed.value, {"a": "one", "b": "two", "c": "台詞\n😽", "d": "D", "e": "end"})
	assert_true(parsed.value.is_read_only())
	var invalid: Dictionary = _strict.call(&"parse_object", text.replace("end", "x\ty"))
	assert_eq(invalid.code, &"invalid_string_character")
	assert_eq(invalid.line, 2)
	assert_eq(invalid.column, 21)


func test_literal_mismatch_still_reports_the_first_bad_character() -> void:
	var columns := {"tru": 9, "falsX": 10, "nul?": 9}
	for token: String in columns:
		var result: Dictionary = _strict.call(&"parse_object", '{"x":' + token)
		assert_eq(result.code, &"invalid_literal")
		assert_eq(result.column, columns[token], token)

func test_object_member_values_keep_whitespace_errors_and_read_only_state() -> void:
	for space: String in ["", " ", "\t", "\r\n"]:
		var text := '{"s":%s"猫","o":%s{"a":1},"a":%s[true,null],"n":%s-2}' % [space, space, space, space]
		var result: Dictionary = _strict.parse_object(text, true)
		assert_true(result.ok, str(result))
		assert_eq(result.value, {"s": "猫", "o": {"a": 1}, "a": [true, null], "n": -2})
		assert_true(result.value.o.is_read_only())
		assert_true(result.value.a.is_read_only())
	for suffix: String in ["", "}", String.chr(11), String.chr(160)]:
		var result: Dictionary = _strict.parse_object('{"a":\r\n ' + suffix)
		assert_false(result.ok)
		assert_eq(result.code, &"unexpected_eof" if suffix.is_empty() else &"unexpected_token")
		assert_eq(result.line, 2)
		assert_eq(result.column, 2)


func test_object_keys_resume_after_escapes_and_keep_duplicate_diagnostics() -> void:
	var text := '{"start":1,"台詞":2,"a\\"b":{"":0,"c":1},"\\u0064":3,"end":4}'
	var parsed: Dictionary = _strict.parse_object(text, true)
	assert_true(parsed.ok, str(parsed))
	if not parsed.ok: return
	assert_eq(parsed.value, {"start":1, "台詞":2, 'a"b':{"":0,"c":1}, "d":3, "end":4})
	assert_true(parsed.value['a"b'].is_read_only())
	for pair: Array in [['"a"', '"\\u0061"'], ['"\\u0061"', '"a"']]:
		var prefix: String = '{"start":0,' + pair[0] + ':1,\n ' + pair[1]
		var duplicate: Dictionary = _strict.parse_object(prefix + ':2}')
		assert_eq(duplicate.get("code"), &"duplicate_key")
		assert_eq(duplicate.get("line"), 2)
		assert_eq(duplicate.get("column"), pair[1].length() + 2)
	var cases := [
		['"broken', &"unexpected_eof", 22],
		['"x\ty"', &"invalid_string_character", 14],
		['"a\\q"', &"invalid_escape", 16],
	]
	for sample: Array in cases:
		var result: Dictionary = _strict.parse_object('{"first":1,' + sample[0] + ':0}')
		assert_eq(result.get("code"), sample[1])
		assert_eq(result.get("column"), sample[2])


func test_only_empty_containers_can_close_where_the_first_item_is_expected() -> void:
	for gap: String in ["", " ", "\t", "\r\n"]:
		var parsed: Dictionary = _strict.parse_object('{"a":[%s],"b":{%s}}' % [gap, gap], true)
		assert_true(parsed.ok)
		if not parsed.ok: continue
		assert_eq(parsed.value, {"a": [], "b": {}})
		assert_true(parsed.value.a.is_read_only())
		assert_true(parsed.value.b.is_read_only())
		for sample: Array in [['{"a":1,', '}', &"object_key_required"], ['{"a":[1,', ']}', &"unexpected_token"]]:
			var prefix: String = sample[0] + gap
			var result: Dictionary = _strict.parse_object(prefix + sample[1])
			assert_eq(result.get("code"), sample[2])
			assert_eq(result.get("line"), 2 if gap == "\r\n" else 1)
			assert_eq(result.get("column"), 1 if gap == "\r\n" else prefix.length() + 1)


func test_only_identical_frozen_objects_share_storage_within_one_document() -> void:
	var prefix := '{"id":"' + "雪".repeat(70) + '","items":['
	var first := prefix + '{"n":1}]}'
	var second := prefix + '{"n":2}]}'
	var text := " ".repeat(8192) + '{"rows":[' + first + ',' + first + ',' + second + ']}'
	var parsed: Dictionary = _strict.parse_object(text, true)
	assert_true(parsed.ok)
	if not parsed.ok: return
	var rows: Array = parsed.value.rows
	assert_same(rows[0], rows[1])
	assert_true(rows[0].items.is_read_only())
	assert_true(rows[1].items[0].is_read_only())
	assert_eq(rows[2].items[0].n, 2)
	assert_not_same(rows[0], _strict.parse_object(text, true).value.rows[0])
	var editable: Array = _strict.parse_object(text).value.rows
	assert_eq(editable, rows)
	editable[0].items[0].n = 3
	assert_eq(editable[1].items[0].n, 1)
	assert_eq(rows[0].items[0].n, 1)


func test_frozen_object_reuse_preserves_strict_errors_after_matching_prefixes() -> void:
	var prefix := '{"id":"' + "a".repeat(70) + '","value":'
	var valid := prefix + '"\\u96ea"}'
	var head := " ".repeat(8192) + '{"rows":[' + valid + ',' + valid + ',\n'
	for suffix: String in ['0,"id":1}]}', '"\\q"}]}', '01}]}', '"\\u96ea"', '"\\u96ea"}x]}']:
		var text := head + prefix + suffix
		var expected: Dictionary = _strict.parse_object(text)
		assert_false(expected.ok)
		assert_eq(_strict.parse_object(text, true), expected)
