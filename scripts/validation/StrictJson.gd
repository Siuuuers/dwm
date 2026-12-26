class_name StrictJson
extends RefCounted

static func parse_object(text: String, read_only: bool = false, facts: Dictionary = {}) -> Dictionary:
	var parser := _Parser.new(text, read_only)
	var result := parser.parse_document()
	if not result.get("ok", false):
		return result
	if typeof(result["value"]) != TYPE_DICTIONARY:
		return {
			"ok": false,
			"code": &"object_root_required",
			"message": "JSON document root must be an object",
			"line": 1,
			"column": 1,
		}
	facts.integral_float = parser.has_integral_float
	if read_only: result.make_read_only()
	return result

static func _parse_value_document(text: String) -> Dictionary:
	return _Parser.new(text).parse_document()

class _Parser:
	extends RefCounted

	const MIN_REUSE_DOCUMENT_LENGTH := 8192
	const PREFIX_LENGTH := 64
	const MAX_REUSED_LENGTH := 8192
	const MAX_PREFIXES := 4096

	var _text: String
	var _failure: Dictionary = {}
	var has_integral_float := false
	var _read_only: bool
	var _length: int
	var _objects_by_prefix: Dictionary[String, Dictionary] = {}
	var _reuse_objects: bool
	var _index := 0
	var _next_escape_or_invalid_scalar := -1
	static var _escape_or_invalid_scalar := RegEx.create_from_string("[\\x00-\\x1F\\x5C\\x{D800}-\\x{DFFF}]")
	const RAW_SCALAR := "[\\x20-\\x21\\x23-\\x5B\\x5D-\\x{D7FF}\\x{E000}-\\x{10FFFF}]"
	static var _unescaped_span := RegEx.create_from_string("\\G" + RAW_SCALAR + "+")
	static var _simple_string_token := RegEx.create_from_string("\\G\"(?:" + RAW_SCALAR + "++|\\\\[\"\\\\/bfnrt])*+\"")

	func _init(text: String, read_only: bool = false) -> void:
		_text = text
		_length = text.length()
		_read_only = read_only
		_reuse_objects = read_only and _length >= MIN_REUSE_DOCUMENT_LENGTH

	func parse_document() -> Dictionary:
		var value: Variant = _parse_value(_next_non_whitespace())
		if not _failure.is_empty():
			return _failure
		if _next_non_whitespace() != -1:
			return _error(&"trailing_tokens", "Unexpected data after JSON value")
		return {"ok": true, "value": value}

	func _parse_value(codepoint: int) -> Variant:
		if codepoint == 0x22: return _parse_string()
		if codepoint == 0x7B: return _parse_object_value()
		if codepoint == 0x5B: return _parse_array()
		if codepoint == 0x2D or (codepoint >= 0x30 and codepoint <= 0x39): return _parse_number(codepoint)
		return _parse_keyword(codepoint)

	func _parse_keyword(codepoint: int) -> Variant:
		if codepoint == 0x74: return _parse_literal("true", true)
		if codepoint == 0x66: return _parse_literal("false", false)
		if codepoint == 0x6E: return _parse_literal("null", null)
		if codepoint == -1:
			return _error(&"unexpected_eof", "Expected a JSON value")
		return _error(&"unexpected_token", "Expected a JSON value")

	func _parse_object_value() -> Variant:
		var start := _index
		var prefix := ""
		if _reuse_objects:
			prefix = _text.substr(start, PREFIX_LENGTH)
			var previous: Variant = _objects_by_prefix.get(prefix)
			if previous != null:
				var length: int = previous.length
				if length <= _length - start and _text.substr(start, length) == _text.substr(previous.start, length):
					_index += length
					return previous.value
		_index += 1
		var output := {}
		while true:
			var token := _text.unicode_at(_index) if _index < _length else -1
			if token <= 0x20: token = _next_non_whitespace()
			if token == 0x7D and output.is_empty(): break
			if token != 0x22:
				return _error(&"object_key_required", "Expected an object member name")
			var key: Variant
			var closing_quote := _text.find('"', _index + 1)
			if closing_quote >= 0 and closing_quote < _next_escape_or_invalid_scalar:
				key = _text.substr(_index + 1, closing_quote - _index - 1)
				_index = closing_quote + 1
			else:
				key = _parse_string(closing_quote)
				if not _failure.is_empty():
					return _failure
			if output.has(key):
				return _error(&"duplicate_key", "Duplicate object member: %s" % key)
			if _index >= _length or (_text.unicode_at(_index) != 0x3A and _next_non_whitespace() != 0x3A):
				return _error(&"colon_required", "Expected ':' after object member name")
			_index += 1
			var codepoint := _text.unicode_at(_index) if _index < _length else -1
			if codepoint <= 0x20: codepoint = _next_non_whitespace()
			var value: Variant
			if codepoint == 0x22:
				closing_quote = _text.find('"', _index + 1)
				if closing_quote >= 0 and closing_quote < _next_escape_or_invalid_scalar:
					value = _text.substr(_index + 1, closing_quote - _index - 1)
					_index = closing_quote + 1
				else:
					value = _parse_string(closing_quote)
			elif codepoint == 0x7B: value = _parse_object_value()
			elif codepoint == 0x5B: value = _parse_array()
			elif codepoint == 0x2D or (codepoint >= 0x30 and codepoint <= 0x39): value = _parse_number(codepoint)
			else: value = _parse_keyword(codepoint)
			if not _failure.is_empty():
				return _failure
			output[key] = value
			token = _text.unicode_at(_index) if _index < _length else -1
			if token <= 0x20: token = _next_non_whitespace()
			if token == 0x7D:
				break
			if token != 0x2C:
				return _error(&"comma_or_end_required", "Expected ',' or '}'")
			_index += 1
		_index += 1
		if _read_only:
			output.make_read_only()
			var length := _index - start
			if _reuse_objects and length >= PREFIX_LENGTH and length <= MAX_REUSED_LENGTH \
					and _objects_by_prefix.size() < MAX_PREFIXES:
				_objects_by_prefix[prefix] = {&"start": start, &"length": length, &"value": output}
		return output

	func _parse_array() -> Variant:
		_index += 1
		var output := []
		while true:
			var token := _text.unicode_at(_index) if _index < _length else -1
			if token <= 0x20: token = _next_non_whitespace()
			if token == 0x5D and output.is_empty(): break
			var value: Variant = _parse_value(token)
			if not _failure.is_empty():
				return _failure
			output.append(value)
			token = _text.unicode_at(_index) if _index < _length else -1
			if token <= 0x20: token = _next_non_whitespace()
			if token == 0x5D:
				break
			if token != 0x2C:
				return _error(&"comma_or_end_required", "Expected ',' or ']'")
			_index += 1
		_index += 1
		if _read_only:
			output.make_read_only()
		return output

	func _parse_string(closing_quote: int = _text.find('"', _index + 1)) -> Variant:
		if closing_quote >= 0:
			if _next_escape_or_invalid_scalar < _index:
				var special := _escape_or_invalid_scalar.search(_text, _index)
				_next_escape_or_invalid_scalar = special.get_start() if special != null else _length
			if closing_quote < _next_escape_or_invalid_scalar:
				var start := _index + 1
				_index = closing_quote + 1
				return _text.substr(start, closing_quote - start)
		var matched := _simple_string_token.search(_text, _index)
		if matched != null and matched.get_start() == _index:
			var token := matched.get_string()
			var value: Variant = JSON.parse_string(token)
			if value is String:
				_index += token.length()
				return value
		_index += 1
		var output := ""
		while _index < _length:
			var codepoint := _text.unicode_at(_index)
			if codepoint >= 0x20 and codepoint != 0x22 and codepoint != 0x5C:
				var span := _unescaped_span.search(_text, _index)
				if span != null and span.get_start() == _index:
					var length := span.get_end() - _index
					output += span.get_string()
					_index += length
					continue
			if codepoint == 0x22:
				_index += 1
				return output
			if codepoint < 0x20:
				return _error(&"invalid_string_character", "Unescaped control character in string")
			if codepoint >= 0xD800 and codepoint <= 0xDFFF:
				return _error(&"invalid_surrogate", "Lone surrogate code point in string")
			if codepoint != 0x5C:
				output += String.chr(codepoint)
				_index += 1
				continue
			_index += 1
			if _index >= _length:
				return _error(&"unexpected_eof", "Incomplete string escape")
			var escaped := _text.unicode_at(_index)
			_index += 1
			match escaped:
				0x22: output += "\""
				0x5C: output += "\\"
				0x2F: output += "/"
				0x62: output += "\b"
				0x66: output += "\f"
				0x6E: output += "\n"
				0x72: output += "\r"
				0x74: output += "\t"
				0x75:
					var scalar: Variant = _parse_unicode_escape()
					if not _failure.is_empty():
						return _failure
					output += String.chr(scalar)
				_:
					return _error(&"invalid_escape", "Invalid JSON string escape")
		return _error(&"unexpected_eof", "Unterminated JSON string")

	func _parse_unicode_escape() -> Variant:
		var first: Variant = _read_hex_quad()
		if not _failure.is_empty():
			return _failure
		if first >= 0xDC00 and first <= 0xDFFF:
			return _error(&"invalid_surrogate", "Lone low surrogate escape")
		if first < 0xD800 or first > 0xDBFF:
			return first
		if _peek() != 0x5C:
			return _error(&"invalid_surrogate", "High surrogate must be followed by a low surrogate escape")
		_index += 1
		if _peek() != 0x75:
			return _error(&"invalid_surrogate", "High surrogate must be followed by a low surrogate escape")
		_index += 1
		var second: Variant = _read_hex_quad()
		if not _failure.is_empty():
			return _failure
		if second < 0xDC00 or second > 0xDFFF:
			return _error(&"invalid_surrogate", "High surrogate must be followed by a low surrogate escape")
		return 0x10000 + ((first - 0xD800) << 10) + second - 0xDC00

	func _read_hex_quad() -> Variant:
		var value := 0
		for _digit_index in range(4):
			var digit := _peek()
			if digit >= 0x30 and digit <= 0x39:
				digit -= 0x30
			elif digit >= 0x41 and digit <= 0x46:
				digit = digit - 0x41 + 10
			elif digit >= 0x61 and digit <= 0x66:
				digit = digit - 0x61 + 10
			else:
				return _error(&"invalid_unicode_escape", "Unicode escape requires four hexadecimal digits")
			value = (value << 4) | digit
			_index += 1
		return value

	func _parse_number(first: int) -> Variant:
		const SAFE_DIGITS := 18
		var start := _index
		var negative := first == 0x2D
		if negative:
			_index += 1
			if _index == _length:
				return _error(&"invalid_number", "Expected digits after '-'")
			first = _text.unicode_at(_index)
			if first < 0x30 or first > 0x39:
				return _error(&"invalid_number", "Expected a decimal digit")
		var digits_start := _index
		var magnitude := first - 0x30
		_index += 1
		var next := _text.unicode_at(_index) if _index < _length else -1
		while next >= 0x30 and next <= 0x39:
			if first == 0x30:
				return _error(&"invalid_number", "Leading zero is not allowed")
			if _index - digits_start < SAFE_DIGITS:
				magnitude = magnitude * 10 + (next - 0x30)
			_index += 1
			next = _text.unicode_at(_index) if _index < _length else -1
		var digit_count := _index - digits_start
		var is_float := false
		if next == 0x2E:
			is_float = true
			_index += 1
			if not _consume_digits():
				return _error(&"invalid_number", "Fraction requires a digit")
			next = _peek()
		if next == 0x65 or next == 0x45:
			is_float = true
			_index += 1
			var sign := _peek()
			if sign == 0x2B or sign == 0x2D:
				_index += 1
			if not _consume_digits():
				return _error(&"invalid_number", "Exponent requires a digit")
		if not is_float and digit_count <= SAFE_DIGITS:
			return -magnitude if negative else magnitude
		var token := _text.substr(start, _index - start)
		if is_float:
			var float_value := token.to_float()
			if not is_finite(float_value):
				return _error(&"non_finite_number", "JSON number is not finite")
			if float_value == floorf(float_value): has_integral_float = true
			return float_value
		var maximum := "9223372036854775808" if negative else "9223372036854775807"
		if digit_count > 19 or token.trim_prefix("-") > maximum:
			return _error(&"integer_overflow", "JSON integer is outside signed 64-bit range")
		return token.to_int()

	func _parse_literal(literal: String, value: Variant) -> Variant:
		if _text.substr(_index, literal.length()) == literal:
			_index += literal.length()
			return value
		for expected_index in range(literal.length()):
			if _peek() != literal.unicode_at(expected_index):
				return _error(&"invalid_literal", "Invalid JSON literal")
			_index += 1
		return value

	func _next_non_whitespace() -> int:
		while _index < _length:
			var codepoint := _text.unicode_at(_index)
			if codepoint > 0x20: return codepoint
			if codepoint != 0x20 and codepoint != 0x09 and codepoint != 0x0A and codepoint != 0x0D:
				return codepoint
			_index += 1
		return -1

	func _consume_digits() -> bool:
		var start := _index
		while _index < _length:
			var digit := _text.unicode_at(_index)
			if digit < 0x30 or digit > 0x39:
				break
			_index += 1
		return _index > start

	func _peek() -> int:
		return _text.unicode_at(_index) if _index < _length else -1

	func _error(code: StringName, message: String) -> Dictionary:
		var prefix := _text.substr(0, _index)
		_failure = {"ok": false, "code": code, "message": message,
			"line": prefix.count("\n") + 1, "column": _index - prefix.rfind("\n")}
		return _failure
