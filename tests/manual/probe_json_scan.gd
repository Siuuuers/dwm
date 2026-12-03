extends GutTest
const STRICT = preload("res://scripts/validation/StrictJson.gd")
const PROFILE = preload("res://scripts/profile/ProfileSchema.gd")
const WRITER = preload("res://scripts/validation/CanonicalJsonWriter.gd")

func test_profile_json_workloads() -> void:
	var profile: Dictionary = PROFILE.make_defaults()
	var compact: String = WRITER.stringify(profile).value
	var pretty := JSON.stringify(profile, "\t", true)
	for row in [["compact",compact],["pretty",pretty],["truncated",compact.left(-1)]]:
		var input: String = row[1]
		var check := STRICT.parse_object(input)
		if row[0] == "truncated": assert_false(check.ok)
		else: assert_eq(check.value,profile)
		var started := Time.get_ticks_usec()
		for i in 150: STRICT.parse_object(input)
		print("JSON_SCAN ",JSON.stringify({"case":row[0],"bytes":input.to_utf8_buffer().size(),"calls":150,"elapsed_us":Time.get_ticks_usec()-started}))
