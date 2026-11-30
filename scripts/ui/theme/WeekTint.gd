extends RefCounted

const CURVE := {1: 0.0, 2: 0.08, 3: 0.20, 4: 0.38, 5: 0.58, 6: 0.80, 7: 1.0}
const COLD_DELTAS := {
	"habitat": [-0.035, -0.015],
	"face": [-0.05, -0.012],
	"paper": [-0.05, -0.025],
	"structure": [0.0, -0.016],
	"inward_preview": [-0.01, 0.0],
}


static func tint_for_day(day: int) -> float:
	if day <= 1:
		return 0.0
	if day >= 7:
		return 1.0
	return float(CURVE[day])


static func room_color(role: String, source: Color, amount: float, colour_preset: String) -> Color:
	var deltas: Array = COLD_DELTAS[role]
	var lightness_delta := float(deltas[0]) * amount
	var saturation_delta := float(deltas[1]) * amount if colour_preset == "standard" else 0.0
	if is_zero_approx(lightness_delta) and is_zero_approx(saturation_delta): return source
	var lightness := clampf(source.ok_hsl_l + lightness_delta, 0.0, 1.0)
	var saturation := clampf(source.ok_hsl_s + saturation_delta, 0.0, 1.0)
	return Color.from_ok_hsl(source.ok_hsl_h, saturation, lightness, source.a)
