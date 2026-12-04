class_name CanonicalJsonWriter
extends RefCounted

const STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")
static var _ordinary_ascii := RegEx.create_from_string("\\A[\\x20-\\x21\\x23-\\x5B\\x5D-\\x7E]*\\z")

static var _printable_ascii := RegEx.create_from_string("\\A[\\x20-\\x7E]*\\z")
static var _native_string_range := RegEx.create_from_string("\\A[\\x08-\\x0A\\x0C-\\x0D\\x20-\\x{D7FF}\\x{E000}-\\x{10FFFF}]*\\z")

static func sha256(value: Variant) -> String:
	var emitted: Dictionary = stringify(value)
	if not emitted.get("ok", false):
		return ""
	return str(emitted["value"]).sha256_text()

static func stringify(value: Variant) -> Dictionary:
	if _can_use_native_encoder(value):
		return _ok(JSON.stringify(value, "", true))
	var emitted := _emit(value)
	if not emitted.get("ok", false):
		return emitted
	if emitted.get("round_trip_failed", false):
		return {"ok": false, "code": &"self_check_failed", "message": "Canonical JSON did not round-trip exactly"}
	return _ok(emitted["value"])

static func _can_use_native_encoder(value: Variant, depth := 0) -> bool:
	return _native_value_allowed(value, depth, {})

static func _native_value_allowed(value: Variant, depth: int, checked_text: Dictionary) -> bool:
	if depth > 64:
		return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT:
			return true
		TYPE_STRING, TYPE_STRING_NAME:
			return _native_text_allowed(str(value), checked_text)
		TYPE_ARRAY:
			for item in value:
				if not _native_value_allowed(item, depth + 1, checked_text):
					return false
			return true
		TYPE_DICTIONARY:
			var normalized_keys := {}
			for key in value:
				if typeof(key) != TYPE_STRING and typeof(key) != TYPE_STRING_NAME:
					return false
				var normalized_key := str(key)
				if normalized_keys.has(normalized_key) or not _native_text_allowed(normalized_key, checked_text):
					return false
				normalized_keys[normalized_key] = true
				if not _native_value_allowed(value[key], depth + 1, checked_text):
					return false
			return true
		_:
			return false

static func _native_text_allowed(value: String, checked_text: Dictionary) -> bool:
	if checked_text.has(value):
		return true
	if _native_string_range.search(value) == null:
		return false
	checked_text[value] = true
	return true

static func _emit(value: Variant) -> Dictionary:
	match typeof(value):
		TYPE_NIL:
			return _ok("null")
		TYPE_BOOL:
			return _ok("true" if value else "false")
		TYPE_INT:
			return _ok(str(value))
		TYPE_FLOAT:
			return _emit_float(value)
		TYPE_STRING, TYPE_STRING_NAME:
			return _emit_string(str(value))
		TYPE_ARRAY:
			return _emit_array(value)
		TYPE_DICTIONARY:
			return _emit_dictionary(value)
		_:
			return {"ok": false, "code": &"unsupported_type", "message": "Unsupported Variant type: %s" % type_string(typeof(value))}

static func _emit_float(value: float) -> Dictionary:
	if not is_finite(value):
		return {"ok": false, "code": &"non_finite_number", "message": "Canonical JSON requires finite floats"}
	if value == 0.0:
		return _ok("0.0")
	var number := String.num_scientific(value)
	number = number.to_lower()
	if "e" in number:
		var pieces := number.split("e", false, 1)
		var exponent: String = pieces[1]
		var sign := ""
		if exponent.begins_with("+"):
			exponent = exponent.substr(1)
		elif exponent.begins_with("-"):
			sign = "-"
			exponent = exponent.substr(1)
		exponent = exponent.trim_prefix("0")
		while exponent.begins_with("0"):
			exponent = exponent.substr(1)
		if exponent.is_empty():
			exponent = "0"
		number = pieces[0] + "e" + sign + exponent
	var exponent_position := number.find("e")
	var mantissa := number if exponent_position < 0 else number.substr(0, exponent_position)
	if "." not in mantissa:
		if exponent_position < 0:
			number += ".0"
		else:
			number = mantissa + ".0" + number.substr(exponent_position)
	var parsed := STRICT_JSON._parse_value_document(number)
	var exact: bool = parsed.get("ok", false) and typeof(parsed.get("value")) == TYPE_FLOAT and parsed["value"] == value
	return _ok(number, not exact)

static func _emit_string(value: String) -> Dictionary:
	if _ordinary_ascii.search(value) != null:
		return _ok('"' + value + '"')
	if _native_string_range.search(value) != null:
		return _ok('"' + value.json_escape() + '"')
	var output := "\""
	var round_trip_failed := false
	for index in range(value.length()):
		var codepoint := value.unicode_at(index)
		if codepoint >= 0xD800 and codepoint <= 0xDFFF:
			return {"ok": false, "code": &"invalid_surrogate", "message": "String contains a lone surrogate code point"}
		round_trip_failed = round_trip_failed or codepoint == 0 or codepoint > 0x10FFFF
		match codepoint:
			0x22: output += "\\\""
			0x5C: output += "\\\\"
			0x08: output += "\\b"
			0x0C: output += "\\f"
			0x0A: output += "\\n"
			0x0D: output += "\\r"
			0x09: output += "\\t"
			_:
				if codepoint < 0x20:
					output += "\\u%04x" % codepoint
				else:
					output += String.chr(codepoint)
	output += "\""
	return _ok(output, round_trip_failed)

static func _emit_array(value: Array) -> Dictionary:
	var parts: Array[String] = []
	var round_trip_failed := false
	for item in value:
		var emitted := _emit(item)
		if not emitted.get("ok", false):
			return emitted
		parts.append(emitted["value"])
		round_trip_failed = round_trip_failed or emitted.get("round_trip_failed", false)
	return _ok("[" + ",".join(parts) + "]", round_trip_failed)

static func _emit_dictionary(value: Dictionary) -> Dictionary:
	var normalized := {}
	var printable_ascii_keys := true
	for original_key in value.keys():
		if typeof(original_key) != TYPE_STRING and typeof(original_key) != TYPE_STRING_NAME:
			return {"ok": false, "code": &"invalid_key_type", "message": "Object keys must be String or StringName"}
		var key := str(original_key)
		if normalized.has(key):
			return {"ok": false, "code": &"key_collision", "message": "Object keys collide after normalization: %s" % key}
		normalized[key] = value[original_key]
		printable_ascii_keys = printable_ascii_keys and _printable_ascii.search(key) != null
	var keys: Array = normalized.keys()
	if printable_ascii_keys:
		keys.sort()
	else:
		keys.sort_custom(_utf8_less)
	var parts: Array[String] = []
	var round_trip_failed := false
	for key: String in keys:
		var emitted_key := _emit_string(key)
		if not emitted_key.get("ok", false):
			return emitted_key
		var emitted_value := _emit(normalized[key])
		if not emitted_value.get("ok", false):
			return emitted_value
		parts.append(emitted_key["value"] + ":" + emitted_value["value"])
		round_trip_failed = round_trip_failed or emitted_key.get("round_trip_failed", false) or emitted_value.get("round_trip_failed", false)
	return _ok("{" + ",".join(parts) + "}", round_trip_failed)

static func _utf8_less(left: String, right: String) -> bool:
	var left_bytes := left.to_utf8_buffer()
	var right_bytes := right.to_utf8_buffer()
	var shared := mini(left_bytes.size(), right_bytes.size())
	for index in range(shared):
		if left_bytes[index] != right_bytes[index]:
			return left_bytes[index] < right_bytes[index]
	return left_bytes.size() < right_bytes.size()

static func normalize_engine_values(value: Variant, integral_floats: bool = false) -> Variant:
	match typeof(value):
		TYPE_STRING_NAME: return String(value)
		TYPE_FLOAT:
			if integral_floats and is_finite(value) and value == floorf(value): return int(value)
		TYPE_ARRAY:
			var source_array: Array = value
			var array: Variant = null
			for index: int in source_array.size():
				var element: Variant = source_array[index]
				var normalized_element: Variant = normalize_engine_values(element, integral_floats)
				if array == null and not is_same(normalized_element, element):
					array = []
					for prior: int in index:
						array.append(source_array[prior])
				if array != null: array.append(normalized_element)
			return source_array if array == null else array
		TYPE_DICTIONARY:
			var source_dictionary: Dictionary = value
			var dictionary: Variant = null
			var visited := 0
			for raw_key: Variant in source_dictionary:
				var key: Variant = String(raw_key) if typeof(raw_key) == TYPE_STRING_NAME else raw_key
				var member: Variant = source_dictionary[raw_key]
				var normalized_member: Variant = normalize_engine_values(member, integral_floats)
				if dictionary == null and (not is_same(key, raw_key) or not is_same(normalized_member, member)):
					dictionary = {}
					var copied := 0
					for prior_key: Variant in source_dictionary:
						if copied == visited: break
						dictionary[prior_key] = source_dictionary[prior_key]
						copied += 1
				if dictionary != null: dictionary[key] = normalized_member
				visited += 1
			return source_dictionary if dictionary == null else dictionary
	return value

static func _deep_same(left: Variant, right: Variant) -> bool:
	var left_type := typeof(left)
	if left_type == TYPE_STRING_NAME:
		left_type = TYPE_STRING
	if left_type != typeof(right):
		return false
	match left_type:
		TYPE_ARRAY:
			if left.size() != right.size():
				return false
			for index in range(left.size()):
				if not _deep_same(left[index], right[index]):
					return false
			return true
		TYPE_DICTIONARY:
			if left.size() != right.size():
				return false
			for key in left:
				var normalized_key := str(key)
				if not right.has(normalized_key) or not _deep_same(left[key], right[normalized_key]):
					return false
			return true
		TYPE_FLOAT:
			return (left == 0.0 and right == 0.0) or left == right
		_:
			return left == right

static func _ok(value: String, round_trip_failed := false) -> Dictionary:
	var result := {"ok": true, "value": value}
	if round_trip_failed:
		result["round_trip_failed"] = true
	return result
