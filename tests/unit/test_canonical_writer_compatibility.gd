extends GutTest
const WRITER := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const STRICT := preload("res://scripts/validation/StrictJson.gd")
const CORPUS := preload("res://tests/support/CanonicalWriterCompatibilityCorpus.gd")
# Captured from the previous full-document strict-parse implementation, not the optimized writer.
const ORIGINAL_SIGNATURE := "aa397baf53746ea17fbe3fb31998b05a72e54fb65b91c70d16c5c1635f4f3ae7"

func test_preserves_canonical_bytes_and_refusals_for_boundary_and_random_values() -> void:
    var signature := ""
    var count := 0
    for value in CORPUS.values():
        var result := WRITER.stringify(value)
        if result.get("ok", false):
            var parsed := STRICT._parse_value_document(result.value)
            assert_true(parsed.get("ok", false) and WRITER._deep_same(value, parsed.get("value")), "exact external round-trip at case %s" % count)
        signature += ("ok:" + str(result.value) if result.get("ok", false) else "error:" + str(result.get("code"))) + "\n"
        count += 1
    assert_eq(count, 1177)
    assert_eq(signature.sha256_text(), ORIGINAL_SIGNATURE, "same bytes, float refusals, and structural-error precedence as the old writer")

func test_printable_ascii_keys_keep_byte_order_after_string_name_normalization() -> void:
    # Case-sensitive lexical order, not natural-number or locale order.
    var keys := ["", " ", "\"", "-", "10", "2", "A", "Z", "\\", "_", "a", "a ", "a0", "aa", "~"]
    var value := {}
    for index: int in range(keys.size() - 1, -1, -1):
        value[StringName(keys[index]) if index % 2 else keys[index]] = index
    assert_eq(WRITER.stringify(value), {"ok": true, "value": '{"":0," ":1,"\\\"":2,"-":3,"10":4,"2":5,"A":6,"Z":7,"\\\\":8,"_":9,"a":10,"a ":11,"a0":12,"aa":13,"~":14}'})

func test_control_and_unicode_keys_keep_utf8_order() -> void:
    # Boundaries between UTF-8 widths, combining versus precomposed characters,
    # and supplementary codepoints must retain lexicographic UTF-8 byte order.
    var keys := ["\u0001", "\n", "Z", "e\u0301", "\u007f", "\u0080", "é", "\u07ff", "\u0800", "\ud7ff", "\ue000", "\uffff", String.chr(0x10000), String.chr(0x10ffff)]
    var value := {}
    for index: int in range(keys.size() - 1, -1, -1):
        value[keys[index]] = index
    var emitted := WRITER.stringify(value)
    assert_true(emitted.get("ok", false))
    var parsed := STRICT.parse_object(emitted.get("value", ""))
    assert_true(parsed.get("ok", false))
    assert_eq(parsed.get("value", {}).keys(), keys, "JSON member order is preserved by the strict parser")

func test_profile_ids_and_canonical_keys_sort_by_utf8_bytes_in_place() -> void:
    var ids := ["é2", "e", "é10", "e\u0301", "é", "é2", "Z", "", "\n", "中", String.chr(0x10000), "\uffff"]
    var expected: Array[String] = []
    for id: String in ids:
        expected.append(id.to_utf8_buffer().hex_encode())
    expected.sort()
    WRITER.sort_utf8_keys(ids)
    for index: int in ids.size():
        assert_eq(ids[index].to_utf8_buffer().hex_encode(), expected[index])

func test_sorted_key_order_preserves_first_structural_refusal() -> void:
    assert_eq(WRITER.stringify({"a": NAN, "Z": Vector2.ZERO}).get("code"), &"unsupported_type")
    assert_eq(WRITER.stringify({"\u0080": Vector2.ZERO, "\u007f": NAN}).get("code"), &"non_finite_number")

func test_native_integer_document_preserves_values_beyond_double_precision() -> void:
    var integers: Array[int] = [
        -9223372036854775807 - 1, -9007199254740993, -9007199254740992,
        0, 9007199254740992, 9007199254740993, 9223372036854775807,
    ]
    var value := {"integers": integers, "other": [null, false, true]}
    var expected := '{"integers":[-9223372036854775808,-9007199254740993,-9007199254740992,0,9007199254740992,9007199254740993,9223372036854775807],"other":[null,false,true]}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    var parsed := STRICT.parse_object(expected)
    assert_true(parsed.get("ok", false))
    if not parsed.get("ok", false): return
    for index: int in integers.size():
        assert_eq(typeof(parsed.value.integers[index]), TYPE_INT)
        assert_eq(parsed.value.integers[index], integers[index])

func test_native_document_escapes_every_printable_ascii_character_in_keys_and_values() -> void:
    var ascii := ""
    var escaped := ""
    for codepoint: int in range(0x20, 0x7f):
        var character := String.chr(codepoint)
        ascii += character
        if codepoint == 0x22:
            escaped += '\\"'
        elif codepoint == 0x5c:
            escaped += '\\\\'
        else:
            escaped += character
    var value := {ascii: StringName(ascii), "": ""}
    var expected := '{"":"","' + escaped + '":"' + escaped + '"}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    assert_eq(WRITER.stringify(value), WRITER._emit(value))

func test_native_document_preserves_nested_string_names_typed_arrays_and_shared_children() -> void:
    var names: Array[StringName] = [&"alpha", &"quote\"slash\\"]
    var integers: Array[int] = [2, 10, 9007199254740993]
    var child := {&"z": names, "A": [null, false, true]}
    var value := {"z": child, &"array": [child, child], &"ints": integers}
    var child_text := '{"A":[null,false,true],"z":["alpha","quote\\"slash\\\\"]}'
    var expected := '{"array":[' + child_text + ',' + child_text \
        + '],"ints":[2,10,9007199254740993],"z":' + child_text + '}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected},
        "A repeated child is not a cycle; each occurrence must retain the same JSON content.")
    assert_eq(WRITER.stringify(value), WRITER._emit(value))
    assert_true(names.is_typed(), "Encoding does not normalize or mutate caller-owned containers.")
    assert_eq(typeof(names[0]), TYPE_STRING_NAME)
    assert_eq(typeof(integers[2]), TYPE_INT)

func test_typed_scalar_arrays_preserve_native_depth_and_exact_output() -> void:
    var flags: Array[bool] = [true, false]
    var indices: Array[int] = [0, 9, 9007199254740993]
    var floats: Array[float] = [1.0, 1.0e-200]
    var controls: Array[String] = [String.chr(0x0b)]
    for items: Array in [flags, indices]:
        items.make_read_only()
        assert_true(WRITER._can_use_native_encoder(items, 63))
        assert_false(WRITER._can_use_native_encoder(items, 64))
        assert_eq(WRITER.stringify(items), WRITER._emit(items))
    for items: Array in [floats, controls]:
        assert_false(WRITER._can_use_native_encoder(items))
        assert_eq(WRITER.stringify(items), WRITER._emit(items))

func test_native_depth_limit_changes_only_encoder_selection_not_accepted_bytes() -> void:
    for depth: int in [64, 65]:
        var value: Variant = "end"
        for _level: int in depth:
            value = [value]
        var expected := "[".repeat(depth) + '"end"' + "]".repeat(depth)
        assert_eq(WRITER._can_use_native_encoder(value), depth == 64,
            "Depth 65 must use the established emitter, not be rejected or truncated.")
        assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
        assert_eq(WRITER.stringify(value), WRITER._emit(value))

func test_native_float_members_require_exact_canonical_spelling() -> void:
    var levels: Array[float] = [0.0, 0.1, 0.65, 0.8, 1.0]
    var profile := {"levels": levels, "nested": [1.0, &"plain"]}
    assert_true(WRITER._can_use_native_encoder(profile))
    assert_eq(WRITER.stringify(profile), WRITER._emit(profile))
    assert_eq(WRITER.stringify(profile).value, '{"levels":[0.0,0.1,0.65,0.8,1.0],"nested":[1.0,"plain"]}')
    for number: float in [-0.0, 1.2345678901234567, 1.0e-200, 1.0e200, INF, -INF, NAN]:
        var document := {"a": 0.65, "b": [number]}
        var reference := WRITER._emit(document)
        if not is_finite(number) or JSON.stringify(number) != WRITER._emit_float(number).value:
            assert_false(WRITER._can_use_native_encoder(document))
        assert_eq(WRITER.stringify(document), reference)

func test_native_preflight_exclusions_retain_original_values_and_refusals() -> void:
    var valid_fallbacks: Array = [
        1.0, -0.0, 0.1,
        {"nested": [1.2345678901234567, &"plain"]},
        String.chr(0x0b),
    ]
    for value: Variant in valid_fallbacks:
        assert_false(WRITER._can_use_native_encoder(value), str(value))
        var emitted := WRITER._emit(value)
        assert_true(emitted.get("ok", false), str(emitted))
        assert_eq(WRITER.stringify(value), emitted,
            "Native exclusion must preserve the original successful emission.")
    var invalid_fallbacks: Array = [
        {"value": PackedByteArray([1, 2])},
        {"value": PackedInt64Array([1, 9007199254740993])},
        {1: "non-string key"}, {"value": NodePath("plain")},
        {"a": NAN, "Z": Vector2.ZERO},
        {String.chr(0x80): Vector2.ZERO, String.chr(0x7f): NAN},
    ]
    for value: Variant in invalid_fallbacks:
        assert_false(WRITER._can_use_native_encoder(value))
        var emitted := WRITER._emit(value)
        assert_false(emitted.get("ok", true), str(emitted))
        assert_eq(WRITER.stringify(value), emitted,
            "Preflight refusal must leave the original structural error and its precedence intact.")

func test_native_unicode_scalar_boundaries_retain_exact_unescaped_bytes() -> void:
    var characters := ""
    for codepoint: int in [
        0x20, 0x7f, 0x80, 0x85, 0x9f, 0xa0, 0x7ff, 0x800,
        0x2028, 0x2029, 0x4e2d, 0xd7ff, 0xe000, 0xfdd0, 0xfeff,
        0xfffe, 0xffff, 0x10000, 0x1f63d, 0x1fffe, 0x10fffe, 0x10ffff,
    ]:
        var character := String.chr(codepoint)
        assert_true(WRITER._can_use_native_encoder(character), "Scalar U+%04X" % codepoint)
        assert_eq(WRITER.stringify(character), {"ok": true, "value": '"' + character + '"'},
            "Valid noncharacters, C1 controls and Unicode line separators remain literal JSON characters.")
        characters += character
    var value := {"scalar_text": StringName(characters)}
    var expected := '{"scalar_text":"' + characters + '"}'
    assert_true(WRITER._can_use_native_encoder(value))
    var result := WRITER.stringify(value)
    assert_eq(result, {"ok": true, "value": expected})
    assert_eq(str(result.get("value", "")).to_utf8_buffer(), expected.to_utf8_buffer())
    assert_eq(result, WRITER._emit(value))
    var parsed := STRICT.parse_object(expected)
    assert_true(parsed.get("ok", false))
    if parsed.get("ok", false):
        assert_eq(parsed.value.scalar_text, characters)

func test_native_unicode_keys_keep_utf8_order_without_normalizing_combining_sequences() -> void:
    # Explicit scalar order crosses the surrogate gap and the BMP/supplementary boundary.
    # UTF-16 ordering would put U+10000 before U+FFFF; the canonical UTF-8 order does not.
    var keys: Array[String] = [
        "", " ", "Z", "e", "e" + String.chr(0x301), String.chr(0x7f),
        String.chr(0x80), String.chr(0x9f), String.chr(0xe9), String.chr(0x7ff),
        String.chr(0x800), String.chr(0x2028), String.chr(0x2029), String.chr(0x4e2d),
        String.chr(0xd7ff), String.chr(0xe000), String.chr(0xfdd0), String.chr(0xfeff),
        String.chr(0xfffe), String.chr(0xffff), String.chr(0x10000),
        String.chr(0x1f63d), String.chr(0x10ffff),
    ]
    var value := {}
    for index: int in range(keys.size() - 1, -1, -1):
        value[StringName(keys[index]) if index % 2 else keys[index]] = index
    var members: PackedStringArray = []
    for index: int in keys.size():
        members.append('"' + keys[index] + '":' + str(index))
    var expected := "{" + ",".join(members) + "}"
    assert_true(WRITER._can_use_native_encoder(value))
    var result := WRITER.stringify(value)
    assert_eq(result, {"ok": true, "value": expected})
    assert_eq(result, WRITER._emit(value))
    var parsed := STRICT.parse_object(str(result.get("value", "")))
    assert_true(parsed.get("ok", false))
    if parsed.get("ok", false):
        assert_eq(parsed.value.keys(), keys,
            "Combining and precomposed names remain separate keys in exact canonical order.")

func test_native_unicode_documents_escape_quotes_and_backslashes_without_stripping_bom() -> void:
    var text := String.chr(0xfeff) + String.chr(0x4e2d) + '"\\/' + String.chr(0x1f63d)
    var escaped := String.chr(0xfeff) + String.chr(0x4e2d) + '\\"\\\\/' + String.chr(0x1f63d)
    var names: Array[StringName] = [StringName(text)]
    var value := {StringName(text): {&"nested": names}}
    var expected := '{"' + escaped + '":{"nested":["' + escaped + '"]}}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    assert_eq(WRITER.stringify(value), WRITER._emit(value))
    assert_eq(String(names[0]), text)

func test_c0_controls_keep_exact_bytes_and_only_json_short_escapes_use_native_encoding() -> void:
    # String.chr(0), surrogates and out-of-range codepoints are replaced by Godot;
    # they cannot honestly serve as raw malformed-string fixtures here.
    var unicode := String.chr(0x4e2d)
    var short_escapes := {0x08: "\\b", 0x09: "\\t", 0x0a: "\\n", 0x0c: "\\f", 0x0d: "\\r"}
    for codepoint: int in range(1, 0x20):
        var control := String.chr(codepoint)
        var escaped: String = short_escapes.get(codepoint, "\\u%04x" % codepoint)
        assert_eq(WRITER.stringify(unicode + control),
            {"ok": true, "value": '"' + unicode + escaped + '"'}, "C0 U+%04X" % codepoint)
        for value: Variant in [
            {"nested": [StringName(unicode), unicode + control]},
            {StringName(unicode + control): unicode},
        ]:
            assert_eq(WRITER._can_use_native_encoder(value), short_escapes.has(codepoint),
                "Only the five JSON short escapes are safe: C0 U+%04X" % codepoint)
            var original := WRITER._emit(value)
            assert_true(original.get("ok", false), str(original))
            assert_eq(WRITER.stringify(value), original,
                "Encoder selection cannot change persisted bytes.")

func test_short_controls_and_unicode_keep_exact_bytes_with_quotes_backslashes_and_string_names() -> void:
    var text := "中😽\"\\\b\t\n\f\r"
    var expected_string := '"中😽\\"\\\\\\b\\t\\n\\f\\r"'
    assert_eq(WRITER.stringify(text), {"ok": true, "value": expected_string})
    var value := {StringName(text): [StringName(text), "\n"]}
    var expected := '{' + expected_string + ':[' + expected_string + ',"\\n"]}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    var parsed := STRICT.parse_object(expected)
    assert_true(parsed.get("ok", false))
    if parsed.get("ok", false):
        assert_true(WRITER._deep_same(value, parsed.value))

func test_multiline_autosave_payload_retains_exact_bytes_inside_float_profile_materials() -> void:
    # New Acc journals retain a complete JSON file, including its required final
    # newline, beside Profile preferences whose floats require the checked writer.
    var outgoing := '{"name":"中😽","preferences":{"font_scale":1.25},"quote":"\\\"\\\\"}\n'
    var outgoing_encoded := '"{\\"name\\":\\"中😽\\",\\"preferences\\":{\\"font_scale\\":1.25},\\"quote\\":\\"\\\\\\"\\\\\\\\\\"}\\n"'
    var value := {"new_run_materials": {
        "profile": {"candidate": {"preferences": {"volume": 0.5, "font_scale": 1.25}}},
        "autosave": {"outgoing_text": outgoing},
    }}
    var expected := '{"new_run_materials":{"autosave":{"outgoing_text":' + outgoing_encoded \
        + '},"profile":{"candidate":{"preferences":{"font_scale":1.25,"volume":0.5}}}}}'
    assert_true(WRITER._can_use_native_encoder(outgoing), "The complete retained JSON string is eligible.")
    assert_true(WRITER._can_use_native_encoder(value), "Both preferences match the canonical float spelling.")
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    var parsed := STRICT.parse_object(expected)
    assert_true(parsed.get("ok", false))
    if parsed.get("ok", false):
        assert_eq(parsed.value.new_run_materials.autosave.outgoing_text.to_utf8_buffer(), outgoing.to_utf8_buffer())
        assert_eq(typeof(parsed.value.new_run_materials.profile.candidate.preferences.font_scale), TYPE_FLOAT)
        var autosave := STRICT.parse_object(parsed.value.new_run_materials.autosave.outgoing_text)
        assert_true(autosave.get("ok", false), "Escaping the retained file cannot corrupt its inner JSON.")
        if autosave.get("ok", false):
            assert_eq(autosave.value.name, "中😽")
            assert_eq(autosave.value.quote, '"\\')

func test_control_string_optimization_keeps_structural_error_precedence() -> void:
    assert_eq(WRITER.stringify({"a\n": Vector2.ZERO, "z": NAN}).get("code"), &"unsupported_type")
    assert_eq(WRITER.stringify({"a\t": NAN, "z": Vector2.ZERO}).get("code"), &"non_finite_number")
    assert_eq(WRITER.stringify({"a": "中\n", 1: "bad key"}).get("code"), &"invalid_key_type")

func test_native_short_control_keys_retain_canonical_order_after_normalization() -> void:
    var keys := ["\b", "\t", "\n", "\f", "\r", " ", "A"]
    var value := {}
    for index: int in range(keys.size() - 1, -1, -1):
        value[StringName(keys[index]) if index % 2 else keys[index]] = index
    var expected := '{"\\b":0,"\\t":1,"\\n":2,"\\f":3,"\\r":4," ":5,"A":6}'
    assert_true(WRITER._can_use_native_encoder(value))
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    assert_eq(WRITER.stringify(value), WRITER._emit(value),
        "Native raw key ordering must match the canonical UTF-8 order before escaping.")

func test_identifier_prefix_does_not_hide_a_late_control_in_keys_or_values() -> void:
    var prefix := "checkpoint_".repeat(128)
    var control := prefix + String.chr(0x1f)
    var escaped := prefix + "\\u001f"
    var value := {prefix: StringName(control), StringName(control): prefix}
    value.make_read_only()
    assert_false(WRITER._can_use_native_encoder({prefix: control}))
    assert_false(WRITER._can_use_native_encoder({StringName(control): prefix}))
    var expected := '{"%s":"%s","%s":"%s"}' % [prefix, escaped, escaped, prefix]
    assert_eq(WRITER.stringify(value), {"ok": true, "value": expected})
    assert_true(value.is_read_only())

func test_checkpoint_comparison_preserves_numeric_types_and_normalizes_engine_names() -> void:
    var source := {&"items": [&"entry", 1, -0.0]}
    assert_true(WRITER._deep_same(source, {"items": ["entry", 1, 0.0]}))
    assert_false(WRITER._deep_same(source, {"items": ["entry", 1.0, 0.0]}))
    assert_false(WRITER._deep_same(source, {"items": ["entry", 1, 0]}))
    assert_false(WRITER._deep_same(source, {"other": ["entry", 1, 0.0]}))
    assert_false(WRITER._deep_same([NAN], [NAN]))

func test_only_finite_whole_floats_are_converted_when_requested() -> void:
    var values := [2.0, 2.5, INF, -INF, NAN]
    assert_true(is_same(WRITER.normalize_engine_values(values), values))
    var converted: Array = WRITER.normalize_engine_values(values, true)
    assert_eq(typeof(converted[0]), TYPE_INT)
    assert_eq(converted[0], 2)
    assert_eq(converted[1], 2.5)
    assert_eq(converted[2], INF)
    assert_eq(converted[3], -INF)
    assert_true(is_nan(converted[4]))
    assert_eq(typeof(values[0]), TYPE_FLOAT)

func test_frozen_native_check_requires_all_containers_and_preserves_depth_limit() -> void:
    var flags: Array[bool] = [true]
    var values := {"flags": flags}
    var root := [values]
    root.make_read_only()
    assert_true(WRITER._can_use_native_encoder(root))
    assert_false(WRITER._can_use_native_encoder(root, 0, true))
    values.make_read_only()
    assert_false(WRITER._can_use_native_encoder(root, 0, true))
    flags.make_read_only()
    assert_true(WRITER._can_use_native_encoder(root, 61, true))
    assert_false(WRITER._can_use_native_encoder(root, 62, true))
