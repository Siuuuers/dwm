class_name CanonicalJsonWriter
extends RefCounted

const STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")
static var _outside_plain_ascii := RegEx.create_from_string("[^\\x20-\\x21\\x23-\\x5B\\x5D-\\x7E]")
static var _non_native_character := RegEx.create_from_string("[^\\x08-\\x0A\\x0C-\\x0D\\x20-\\x{D7FF}\\x{E000}-\\x{10FFFF}]")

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

static func _can_use_native_encoder(value: Variant, depth := 0, require_frozen := false) -> bool:
	if depth > 64:
		return false
	if value is String or value is StringName:
		var text: String = value
		return text.is_valid_ascii_identifier() or _non_native_character.search(text) == null
	if value is int or value is bool or typeof(value) == TYPE_NIL:
		return true
	if value is Array:
		var items: Array = value
		if require_frozen and not items.is_read_only(): return false
		var element_type := items.get_typed_builtin()
		if depth < 64 and (element_type == TYPE_INT or element_type == TYPE_BOOL):
			return true
		for item in items:
			if not _can_use_native_encoder(item, depth + 1, require_frozen):
				return false
		return true
	if value is Dictionary:
		var members: Dictionary = value
		if require_frozen and not members.is_read_only(): return false
		var has_string_names := false
		for key in members:
			if not key is String:
				if not key is StringName: return false
				has_string_names = true
			var name: String = key
			if not name.is_valid_ascii_identifier() and _non_native_character.search(name) != null:
				return false
			if not _can_use_native_encoder(members[key], depth + 1, require_frozen):
				return false
		if has_string_names:
			var normalized_keys := {}
			for key in members:
				normalized_keys[str(key)] = true
			return normalized_keys.size() == members.size()
		return true
	if value is float and depth > 0:
		var encoded := _emit_float(value)
		return encoded.ok and not encoded.get("round_trip_failed", false) and encoded.value == JSON.stringify(value)
	return false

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
	if value.is_valid_ascii_identifier() or _outside_plain_ascii.search(value) == null:
		return _ok('"' + value + '"')
	if _non_native_character.search(value) == null:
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
	for original_key in value:
		if typeof(original_key) != TYPE_STRING and typeof(original_key) != TYPE_STRING_NAME:
			return {"ok": false, "code": &"invalid_key_type", "message": "Object keys must be String or StringName"}
		var key := str(original_key)
		if normalized.has(key):
			return {"ok": false, "code": &"key_collision", "message": "Object keys collide after normalization: %s" % key}
		normalized[key] = value[original_key]
	var keys: Array = normalized.keys()
	sort_utf8_keys(keys)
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

static func sort_utf8_keys(keys: Array) -> void:
	keys.sort()

static func normalize_engine_values(value: Variant, integral_floats: bool = false) -> Variant:
	if value is StringName: return String(value)
	if integral_floats and value is float and is_finite(value) and value == floorf(value):
		return int(value)
	if value is Array:
		var source_array: Array = value
		var element_type := source_array.get_typed_builtin()
		if element_type == TYPE_INT or element_type == TYPE_BOOL or element_type == TYPE_STRING:
			return source_array
		var array: Variant = null
		for index: int in source_array.size():
			var element: Variant = source_array[index]
			if array == null and (element is int or element is bool or element is String or element == null):
				continue
			var normalized_element: Variant = normalize_engine_values(element, integral_floats)
			if array == null and not is_same(normalized_element, element):
				array = []
				for prior: int in index:
					array.append(source_array[prior])
			if array != null: array.append(normalized_element)
		return source_array if array == null else array
	if value is Dictionary:
		var source_dictionary: Dictionary = value
		var dictionary: Variant = null
		var visited := 0
		for raw_key: Variant in source_dictionary:
			var member: Variant = source_dictionary[raw_key]
			if dictionary == null and raw_key is String \
					and (member is String or member is int or member is bool or member == null):
				visited += 1
				continue
			var key: Variant = String(raw_key) if typeof(raw_key) == TYPE_STRING_NAME else raw_key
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
	if left_type == TYPE_ARRAY:
		if left.size() != right.size():
			return false
		for index in left.size():
			if not _deep_same(left[index], right[index]):
				return false
		return true
	if left_type == TYPE_DICTIONARY:
		if left.size() != right.size():
			return false
		for key in left:
			var normalized_key: String = key if key is String else str(key)
			if not right.has(normalized_key) or not _deep_same(left[key], right[normalized_key]):
				return false
		return true
	return left == right

static func _ok(value: String, round_trip_failed := false) -> Dictionary:
	var result := {"ok": true, "value": value}
	if round_trip_failed:
		result["round_trip_failed"] = true
	return result
