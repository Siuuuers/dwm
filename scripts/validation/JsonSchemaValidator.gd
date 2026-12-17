class_name JsonSchemaValidator
extends RefCounted

const SIMPLE_TYPES := {
	"object": TYPE_DICTIONARY, "array": TYPE_ARRAY, "string": TYPE_STRING,
	"boolean": TYPE_BOOL, "null": TYPE_NIL,
}

static func check(value: Variant, schema: Dictionary) -> Dictionary:
	var errors: Array[Dictionary] = []
	_validate_at(value, schema, "$", errors, schema, {})
	if errors.is_empty(): return {"ok": true}
	return {"ok": false, "code": &"schema_validation_failed", "message": errors[0]["message"], "errors": errors}

static func _validate_at(
		value: Variant,
		schema: Dictionary,
		path: String,
		errors: Array[Dictionary],
		root_schema: Dictionary,
		active_refs: Dictionary
) -> void:
	if typeof(value) == TYPE_FLOAT and not is_finite(float(value)):
		_add(errors, path, "number must be finite")
		return
	if schema.has("$ref"):
		var reference: Variant = schema["$ref"]
		if typeof(reference) != TYPE_STRING:
			_add(errors, path, "$ref must be a string")
			return
		var reference_text: String = reference
		if active_refs.has(reference_text):
			_add(errors, path, "cyclic $ref")
			return
		var resolved: Dictionary = _resolve_local_ref(reference_text, root_schema)
		if not resolved.get("ok", false):
			_add(errors, path, str(resolved.get("message", "invalid $ref")))
			return
		active_refs[reference_text] = true
		_validate_at(value, resolved["value"], path, errors, root_schema, active_refs)
		active_refs.erase(reference_text)

	if schema.has("oneOf"):
		var alternatives: Variant = schema["oneOf"]
		if typeof(alternatives) != TYPE_ARRAY or alternatives.is_empty():
			_add(errors, path, "oneOf must be a nonempty array")
			return
		var match_count: int = 0
		for alternative: Variant in alternatives:
			if typeof(alternative) != TYPE_DICTIONARY:
				_add(errors, path, "oneOf branches must be objects")
				return
			var branch_errors: Array[Dictionary] = []
			_validate_at(
				value, alternative, path, branch_errors, root_schema, active_refs
			)
			if branch_errors.is_empty():
				match_count += 1
		if match_count != 1:
			_add(errors, path, "oneOf must match exactly one branch")

	if schema.has("const") and not _json_equal(value, schema["const"]):
		_add(errors, path, "value differs from const")
	if schema.has("enum"):
		var options: Variant = schema["enum"]
		if typeof(options) != TYPE_ARRAY:
			_add(errors, path, "enum must be an array")
		elif not _array_contains_json(options, value, options.size()):
			_add(errors, path, "value is not enumerated")

	if schema.has("type"):
		var expected: Variant = schema["type"]
		if not expected is String:
			_add(errors, path, "type must be a string")
			return
		var matches: bool
		if expected == "integer":
			matches = value is int or (value is float and floorf(value) == value)
		elif expected == "number":
			matches = value is int or value is float
		elif SIMPLE_TYPES.has(expected):
			matches = typeof(value) == SIMPLE_TYPES[expected]
		else:
			_add(errors, path, "unsupported type")
			return
		if not matches:
			_add(errors, path, "expected " + expected)
			return

	if typeof(value) == TYPE_DICTIONARY:
		var object: Dictionary = value
		var required_keys: Variant = schema.get("required", [])
		if not required_keys is Array or not object.has_all(required_keys):
			for required in required_keys:
				if not object.has(required): _add(errors, path, "missing required property: " + str(required))
		var properties: Dictionary = schema.get("properties", {})
		var additional: Variant = schema.get("additionalProperties", true)
		if typeof(additional) != TYPE_BOOL and typeof(additional) != TYPE_DICTIONARY:
			_add(errors, path, "additionalProperties must be boolean or a schema object")
			return
		for key in object:
			if properties.has(key): _validate_at(object[key], properties[key], path + "." + str(key), errors, root_schema, active_refs)
			elif additional is Dictionary:
				_validate_at(object[key], additional, path + "." + str(key), errors, root_schema, active_refs)
			elif additional == false: _add(errors, path, "unknown property: " + str(key))
	if typeof(value) == TYPE_ARRAY:
		var array: Array = value
		if schema.get("uniqueItems", false):
			var strings := {}
			for index in array.size():
				var item: Variant = array[index]
				if item is String:
					if strings.get_or_add(item, index) == index: continue
				elif not _array_contains_json(array, item, index):
					continue
				_add(errors, path, "array items must be unique")
		if array.size() < int(schema.get("minItems", 0)): _add(errors, path, "array is shorter than minItems")
		if schema.has("items"):
			var items: Variant = schema["items"]
			for index in array.size(): _validate_at(array[index], items, "%s[%d]" % [path, index], errors, root_schema, active_refs)
	if typeof(value) == TYPE_STRING and value.length() < int(schema.get("minLength", 0)): _add(errors, path, "string is shorter than minLength")
	if schema.has("minimum") or schema.has("maximum"):
		_validate_number(value, schema, path, errors)

static func _validate_number(
		value: Variant, schema: Dictionary, path: String, errors: Array[Dictionary]
) -> void:
	if schema.has("minimum"):
		if not _finite_number(schema["minimum"]):
			_add(errors, path, "minimum must be a finite number")
		elif _finite_number(value) and float(value) < float(schema["minimum"]):
			_add(errors, path, "number is below minimum")
	if schema.has("maximum"):
		if not _finite_number(schema["maximum"]):
			_add(errors, path, "maximum must be a finite number")
		elif _finite_number(value) and float(value) > float(schema["maximum"]):
			_add(errors, path, "number is above maximum")


static func _resolve_local_ref(reference: String, root_schema: Dictionary) -> Dictionary:
	if reference == "#":
		return {"ok": true, "value": root_schema}
	if not reference.begins_with("#/"):
		return {"ok": false, "message": "only local $ref is supported"}
	var cursor: Variant = root_schema
	for encoded_token: String in reference.substr(2).split("/"):
		var token := encoded_token
		if "~" in token:
			token = token.replace("~1", "/")
			if "~" in token.replace("~0", ""):
				return {"ok": false, "message": "malformed local $ref"}
			token = token.replace("~0", "~")
		if typeof(cursor) == TYPE_DICTIONARY:
			if not cursor.has(token):
				return {"ok": false, "message": "unresolved local $ref"}
			cursor = cursor[token]
		elif typeof(cursor) == TYPE_ARRAY and token.is_valid_int():
			var index: int = int(token)
			if str(index) != token or index < 0 or index >= cursor.size():
				return {"ok": false, "message": "unresolved local $ref"}
			cursor = cursor[index]
		else:
			return {"ok": false, "message": "unresolved local $ref"}
	if typeof(cursor) != TYPE_DICTIONARY:
		return {"ok": false, "message": "local $ref target must be an object"}
	return {"ok": true, "value": cursor}


static func _finite_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (
		typeof(value) == TYPE_FLOAT and is_finite(float(value))
	)


static func _array_contains_json(values: Array, target: Variant, end: int) -> bool:
	for index in end:
		if _json_equal(values[index], target):
			return true
	return false


static func _json_equal(left: Variant, right: Variant) -> bool:
	if typeof(left) != typeof(right):
		return _finite_number(left) and _finite_number(right) and float(left) == float(right)
	if typeof(left) == TYPE_ARRAY:
		if left.size() != right.size():
			return false
		for index: int in range(left.size()):
			if not _json_equal(left[index], right[index]):
				return false
		return true
	if typeof(left) == TYPE_DICTIONARY:
		if left.size() != right.size():
			return false
		for key: Variant in left:
			if not right.has(key) or not _json_equal(left[key], right[key]):
				return false
		return true
	return left == right


static func _add(errors: Array[Dictionary], path: String, message: String) -> void:
	errors.append({"path": path, "message": message})
