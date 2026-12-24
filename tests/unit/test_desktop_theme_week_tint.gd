extends GutTest

const DESKTOP_THEME := preload("res://scripts/ui/desktop/DesktopTheme.gd")
const PALETTES := preload("res://scripts/settings/SettingsPaletteRegistry.gd")

func test_accessibility_palettes_are_installed_on_the_launcher_and_buttons() -> void:
	for palette: StringName in [&"after_hours", &"midnight"]:
		for high: bool in [false, true]:
			for preset: String in ["standard", "protan", "deutan", "tritan"]:
				var base: Dictionary = PALETTES.resolve(palette, high, preset)
				var built := DESKTOP_THEME.build("en", 100, palette, high, preset)
				assert_false(built.is_blocking_signals())
				for role: String in ["face", "habitat", "structure", "ink", "focus"]:
					assert_eq(built.get_color(role, "Desktop"), base[role])
				assert_eq(built.get_color("current", "Desktop"), base.filed)
				var normal: StyleBoxFlat = built.get_stylebox("normal", "Button")
				assert_eq(normal.bg_color, base.face)
				var focus: StyleBoxFlat = built.get_stylebox("focus", "Button")
				assert_eq(focus.border_color, base.focus)
				var ink_l: float = base.ink.srgb_to_linear().get_luminance()
				var face_l: float = base.face.srgb_to_linear().get_luminance()
				assert_gt((ink_l + 0.05) / (face_l + 0.05), 4.5)

func test_unknown_palette_and_preset_return_null() -> void:
	assert_null(DESKTOP_THEME.build("en", 100, &"unknown"))
	assert_null(DESKTOP_THEME.build("en", 100, &"midnight", false, "unknown"))

func test_drawn_buttons_share_blank_states_only_within_each_button() -> void:
	var home := preload("res://scripts/ui/desktop/DesktopHomeButton.gd").new()
	var launcher := preload("res://scripts/ui/desktop/DesktopLauncherButton.gd").new()
	for button: Button in [home, launcher]:
		add_child_autofree(button)
		var empty := button.get_theme_stylebox(&"normal")
		assert_true(empty is StyleBoxEmpty)
		for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			assert_true(button.has_theme_stylebox_override(state))
			assert_same(button.get_theme_stylebox(state), empty)
	assert_not_same(home.get_theme_stylebox(&"normal"), launcher.get_theme_stylebox(&"normal"))
