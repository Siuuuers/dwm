extends "res://addons/gut/test.gd"

const WEEK_TINT := preload("res://scripts/ui/theme/WeekTint.gd")
const REGISTRY := preload("res://scripts/settings/SettingsPaletteRegistry.gd")


func test_curve_is_zero_on_day_one_and_one_on_day_seven() -> void:
	assert_eq(WEEK_TINT.tint_for_day(1), 0.0)
	assert_eq(WEEK_TINT.tint_for_day(7), 1.0)
	assert_eq(WEEK_TINT.tint_for_day(0), 0.0, "before the week clamps to Day 1")
	assert_eq(WEEK_TINT.tint_for_day(9), 1.0, "after the week clamps to Day 7")
	assert_almost_eq(WEEK_TINT.tint_for_day(2), 0.08, 0.0001)
	assert_almost_eq(WEEK_TINT.tint_for_day(4), 0.38, 0.0001)
	assert_almost_eq(WEEK_TINT.tint_for_day(6), 0.80, 0.0001)
	var previous := -1.0
	for day: int in range(1, 8):
		var tint: float = WEEK_TINT.tint_for_day(day)
		assert_gt(tint, previous, "curve is strictly increasing at day %d" % day)
		previous = tint


func test_room_colours_preserve_hue_and_age_monotonically() -> void:
	for palette: StringName in [&"after_hours", &"midnight"]:
		for preset: String in ["standard", "protan", "deutan", "tritan"]:
			var roles := REGISTRY.resolve(palette, false, preset)
			for role: String in WEEK_TINT.COLD_DELTAS:
				var source: Color = roles[role]
				var previous := source.ok_hsl_l
				for day: int in range(1, 8):
					var value := WEEK_TINT.room_color(role, source, WEEK_TINT.tint_for_day(day), preset)
					assert_lte(value.ok_hsl_l, previous + 0.0001)
					assert_almost_eq(value.ok_hsl_h, source.ok_hsl_h, 0.02)
					if preset != "standard":
						assert_almost_eq(value.ok_hsl_s, source.ok_hsl_s, 0.01)
					previous = value.ok_hsl_l
			var face := WEEK_TINT.room_color("face", roles.face, 1.0, preset)
			assert_almost_eq(face.ok_hsl_l, roles.face.ok_hsl_l - 0.05, 0.003)
