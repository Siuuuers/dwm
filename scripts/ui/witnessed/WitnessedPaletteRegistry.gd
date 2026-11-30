extends RefCounted

const WEEK_TINT := preload("res://scripts/ui/theme/WeekTint.gd")

const TUPLES := {
	"AfterHours/standard/standard": {
		&"field": Color("151b25"), &"deep": Color("0b0d13"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("a9935f"),
	},
	"AfterHours/standard/protan": {
		&"field": Color("151b25"), &"deep": Color("0b0d13"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("c0a06a"),
	},
	"AfterHours/standard/deutan": {
		&"field": Color("151b25"), &"deep": Color("0b0d13"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("bea86a"),
	},
	"AfterHours/standard/tritan": {
		&"field": Color("151b25"), &"deep": Color("0b0d13"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("d0a099"),
	},
	"AfterHours/high/standard": {
		&"field": Color("0b1018"), &"deep": Color("080b10"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("d0b977"),
	},
	"AfterHours/high/protan": {
		&"field": Color("0b1018"), &"deep": Color("080b10"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("e0c187"),
	},
	"AfterHours/high/deutan": {
		&"field": Color("0b1018"), &"deep": Color("080b10"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("d9c585"),
	},
	"AfterHours/high/tritan": {
		&"field": Color("0b1018"), &"deep": Color("080b10"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("e3b6ac"),
	},
	"Midnight/standard/standard": {
		&"field": Color("14201d"), &"deep": Color("0d1514"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("a9935f"),
	},
	"Midnight/standard/protan": {
		&"field": Color("14201d"), &"deep": Color("0d1514"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("c0a06a"),
	},
	"Midnight/standard/deutan": {
		&"field": Color("14201d"), &"deep": Color("0d1514"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("bea86a"),
	},
	"Midnight/standard/tritan": {
		&"field": Color("14201d"), &"deep": Color("0d1514"), &"current": Color("2f2936"),
		&"text": Color("d8cfb7"), &"focus_outer": Color("d8cfb7"), &"rule": Color("657d89"), &"focus_inner": Color("d0a099"),
	},
	"Midnight/high/standard": {
		&"field": Color("0c1811"), &"deep": Color("07100c"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("d0b977"),
	},
	"Midnight/high/protan": {
		&"field": Color("0c1811"), &"deep": Color("07100c"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("e0c187"),
	},
	"Midnight/high/deutan": {
		&"field": Color("0c1811"), &"deep": Color("07100c"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("d9c585"),
	},
	"Midnight/high/tritan": {
		&"field": Color("0c1811"), &"deep": Color("07100c"), &"current": Color("24212d"),
		&"text": Color("f6efdc"), &"focus_outer": Color("f6efdc"), &"rule": Color("98a7ae"), &"focus_inner": Color("e3b6ac"),
	},
}

static func resolve(palette: String, high_contrast: bool, colour_preset: String) -> Dictionary:
	var key := "%s/%s/%s" % [palette, "high" if high_contrast else "standard", colour_preset]
	return TUPLES.get(key, {})


static func resolve_tinted(palette: String, high_contrast: bool,
		colour_preset: String, day: int = 1) -> Dictionary:
	if day < 1 or day > 7:
		return {}
	var result: Dictionary = resolve(palette, high_contrast, colour_preset)
	if result.is_empty() or day == 1 or high_contrast:
		return result
	var tint := WEEK_TINT.tint_for_day(day)
	return {
		&"field": WEEK_TINT.room_color("face", result.field, tint, colour_preset),
		&"deep": WEEK_TINT.room_color("habitat", result.deep, tint, colour_preset),
		&"current": WEEK_TINT.room_color("inward_preview", result.current, tint, colour_preset),
		&"rule": WEEK_TINT.room_color("structure", result.rule, tint, colour_preset),
		&"text": result.text, &"focus_outer": result.focus_outer, &"focus_inner": result.focus_inner,
	}
