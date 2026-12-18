extends SceneTree

const SHOP := preload("res://scripts/ui/shop/ShopTheme.gd")
const TYPOGRAPHY := preload("res://scripts/ui/UiTypography.gd")
const COPY := preload("res://scripts/ui/shop/ShopCopy.gd")
const CATALOG := preload("res://scripts/ui/shop/ShopCatalogProjection.gd")
const ITERATIONS := 250

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var primary := TYPOGRAPHY.font("en", 100)
	var roles := SHOP.resolve_scene(&"after_hours")
	var rows := []
	for id: String in CATALOG._ORDER:
		if id == "supportz":
			rows.append({"blank": true})
		else:
			rows.append({"name": COPY.item_name("en", id), "description": COPY.item_description("en", id)})
	for scenario: String in ["standard", "long", "mixed"]:
		if scenario == "long": rows[1].description = "Bookend ".repeat(64)
		if scenario == "mixed": rows[1].description += " 日本語 한글"
		for sample in 9:
			var covered := 0
			var start := Time.get_ticks_usec()
			for i in ITERATIONS:
				if SHOP._covers_english_catalog(primary, rows): covered += 1
			var middle := Time.get_ticks_usec()
			for i in ITERATIONS:
				var theme := SHOP.build_from_roles("en", 100, roles, "pixel", rows)
				if theme.default_font.fallbacks.is_empty(): covered += 1
			var end := Time.get_ticks_usec()
			if covered != (0 if scenario == "mixed" else 2 * ITERATIONS):
				push_error("Unexpected Shop fallback selection for " + scenario)
				quit(1)
				return
			print("scenario=%s sample=%d iterations=%d coverage_us=%d theme_us=%d" % [
				scenario, sample, ITERATIONS, middle - start, end - middle])
	await root.get_node("ApplicationBootstrap").request_quit()
