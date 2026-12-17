extends GutTest
const RULES := preload("res://scripts/validation/JsonSchemaValidator.gd")

func _object_schema() -> Dictionary:
	return {"type":"object","required":["record"],"additionalProperties":false,
		"properties":{"record":{"$ref":"#/$defs/record"}},
		"$defs":{"record":{"type":"object","required":["id","enabled"],"additionalProperties":false,
			"properties":{"id":{"type":"integer","minimum":0,"maximum":20},"enabled":{"type":"boolean"}}}}}

func test_nested_referenced_closed_object_is_validated_without_changing_it() -> void:
	var schema := _object_schema()
	var value := {"record":{"id":3,"enabled":true}}
	var before := value.duplicate(true)
	assert_eq(RULES.check(value,schema), {"ok": true})
	assert_eq(value,before)
	for bad in [{"id":3},{"id":3,"enabled":true,"extra":0},{"id":3,"enabled":"yes"},{"id":21,"enabled":true}]:
		assert_false(RULES.check({"record":bad},schema).ok,str(bad))
	var rejected := RULES.check({"record":{"id":21,"enabled":true}},schema)
	assert_eq(rejected.code,&"schema_validation_failed")
	assert_eq(rejected.errors[0].path,"$.record.id")

func test_reference_siblings_are_additional_constraints() -> void:
	var schema := {"$defs":{"number":{"type":"number","minimum":0}},"$ref":"#/$defs/number","maximum":2}
	assert_true(RULES.check(1,schema).ok)
	assert_false(RULES.check(-1,schema).ok)
	assert_false(RULES.check(3,schema).ok)
	assert_false(RULES.check("1",schema).ok)

func test_local_pointer_escapes_and_array_indices_resolve_exactly() -> void:
	var escaped := {"$defs":{"a/b~c":{"const":"matched"}},"$ref":"#/$defs/a~1b~0c"}
	assert_true(RULES.check("matched",escaped).ok)
	assert_false(RULES.check("other",escaped).ok)
	assert_true(RULES.check(7,{"defs":[{"const":7}],"$ref":"#/defs/0"}).ok)
	for token in ["01","+0","-1","2"]:
		assert_false(RULES.check(7,{"defs":[{"const":7}],"$ref":"#/defs/"+token}).ok)

func test_malformed_external_unresolved_and_cyclic_references_fail_closed() -> void:
	for reference in [17,"https://example.invalid/schema.json","#missing","#/$defs/missing","#/$defs/a~2b"]:
		assert_false(RULES.check({}, {"$defs":{},"$ref":reference}).ok,str(reference))
	assert_false(RULES.check({}, {"$defs":{"value":false},"$ref":"#/$defs/value"}).ok)
	assert_false(RULES.check({}, {"$ref":"#"}).ok)
	var cycle := {"$defs":{"a":{"$ref":"#/$defs/b"},"b":{"$ref":"#/$defs/a"}},"$ref":"#/$defs/a"}
	assert_false(RULES.check({},cycle).ok)

func test_one_of_requires_exactly_one_match_and_preserves_root_reference_scope() -> void:
	var schema := {"$defs":{"key":{"type":"object","required":["key"],"additionalProperties":false,
		"properties":{"key":{"type":"string"}}}},"oneOf":[{"$ref":"#/$defs/key"},{"type":"null"}]}
	assert_true(RULES.check({"key":"F5"},schema).ok)
	assert_true(RULES.check(null,schema).ok)
	assert_false(RULES.check({},schema).ok)
	assert_false(RULES.check({"key":"F5","extra":true},schema).ok)
	assert_false(RULES.check(1,{"oneOf":[{"type":"integer"},{"type":"number"}]}).ok,
		"two successful branches must be rejected")
	for branches in [[],{},["not a schema"]]:
		assert_false(RULES.check(1,{"oneOf":branches}).ok)

func test_reference_cycle_guard_does_not_leak_between_siblings_or_array_items() -> void:
	var schema := {"type":"array","items":{"$ref":"#/$defs/item"},"$defs":{"item":{"type":"integer"}}}
	assert_true(RULES.check([1,2,3],schema).ok)
	assert_false(RULES.check([1,"two",3],schema).ok)
	var alternatives := {"$defs":{"integer":{"type":"integer"}},
		"oneOf":[{"$ref":"#/$defs/integer","maximum":0},{"$ref":"#/$defs/integer","minimum":1}]}
	assert_true(RULES.check(2,alternatives).ok)

func test_numeric_limits_are_inclusive_and_boolean_and_nonfinite_are_not_numbers() -> void:
	var schema := {"type":"number","minimum":0,"maximum":1}
	for number in [0,0.0,0.5,1,1.0]: assert_true(RULES.check(number,schema).ok)
	for invalid in [-0.1,1.1,true,false,NAN,INF,-INF]: assert_false(RULES.check(invalid,schema).ok)
	assert_false(RULES.check(0,{"minimum":false}).ok)
	assert_false(RULES.check(0,{"maximum":INF}).ok)
	assert_true(RULES.check(1.0,{"type":"integer"}).ok,"JSON integer meaning is independent of engine numeric storage")
	assert_false(RULES.check(1.5,{"type":"integer"}).ok)

func test_const_enum_and_unique_items_use_json_equality_without_bool_coercion() -> void:
	assert_true(RULES.check(1.0,{"const":1}).ok)
	assert_false(RULES.check(true,{"const":1}).ok)
	assert_false(RULES.check(false,{"enum":[0]}).ok)
	assert_true(RULES.check({"a":[1.0]},{"const":{"a":[1]}}).ok)
	assert_false(RULES.check([1,1.0],{"type":"array","uniqueItems":true}).ok)
	assert_true(RULES.check([true,1],{"type":"array","uniqueItems":true}).ok)
	assert_false(RULES.check(9007199254740993,{"const":9007199254740992}).ok)

func test_schema_valued_additional_properties_validate_sparse_values_with_root_refs() -> void:
	var schema := {"type":"object","properties":{"known":{"type":"boolean"}},
		"additionalProperties":{"type":"array","items":{"oneOf":[{"$ref":"#/$defs/key"},{"type":"null"}]}},
		"$defs":{"key":{"type":"object","required":["key"],"additionalProperties":false,
			"properties":{"key":{"type":"string"}}}}}
	assert_true(RULES.check({},schema).ok,"no complete legacy inventory is invented")
	assert_true(RULES.check({"custom_action":[{"key":"F5"},null],"another":[]},schema).ok)
	assert_true(RULES.check({"known":true},schema).ok,"explicit properties do not also match the additional schema")
	for value in [{"custom_action":"F5"},{"custom_action":[{}]},{"custom_action":[{"key":"F5","extra":true}]}]:
		var rejected := RULES.check(value,schema)
		assert_false(rejected.ok)
		assert_true(String(rejected.errors[0].path).begins_with("$.custom_action"))
	assert_false(RULES.check({"a":1},{"type":"object","additionalProperties":"invalid"}).ok)

func test_unique_items_reports_each_repeat_before_item_errors() -> void:
	var schema := {"uniqueItems":true, "items":{"type":"string"}}
	var values := ["one", "ONE", "one", "one", 1, true, 1.0, {"a":[2]}, {"a":[2.0]}]
	var before := values.duplicate(true)
	var result := RULES.check(values, schema)
	assert_false(result.ok)
	assert_eq(values, before)
	assert_eq(result.errors.size(), 9)
	for index in 4:
		assert_eq(result.errors[index], {"path":"$", "message":"array items must be unique"})
	for index in range(4, 9):
		assert_eq(result.errors[index], {"path":"$[%d]" % index, "message":"expected string"})

func test_pointer_decoding_is_single_pass_and_rejects_partial_escapes() -> void:
	var schema := {"defs":{"~1/":{"const":1}, "//":{"const":2}}, "$ref":"#/defs/~01~1"}
	assert_true(RULES.check(1, schema).ok)
	assert_false(RULES.check(2, schema).ok)
	for token in ["~", "~0~", "~1~2", "~~1", "~0~1~x"]:
		schema["$ref"] = "#/defs/" + token
		assert_eq(RULES.check(1, schema).message, "malformed local $ref", token)

func test_required_errors_keep_schema_order_and_precede_property_errors() -> void:
	var schema := {"required":["z", "b", "a", "z"], "additionalProperties":false}
	var rejected := RULES.check({"b":1, "extra":2}, schema)
	assert_eq(rejected.errors, [
		{"path":"$", "message":"missing required property: z"},
		{"path":"$", "message":"missing required property: a"},
		{"path":"$", "message":"missing required property: z"},
		{"path":"$", "message":"unknown property: b"},
		{"path":"$", "message":"unknown property: extra"},
	])
