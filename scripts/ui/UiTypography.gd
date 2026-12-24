extends RefCounted

const _STYLES := ["pixel", "readable"]
static var _readable_fonts := {
	"en": "res://assets/ui/contacts/fonts/source-sans-3-regular.ttf.woff2",
	"zh-CN": "res://assets/ui/contacts/fonts/source-han-sans-sc-regular.tres",
	"zh-HK": "res://assets/ui/contacts/fonts/source-han-sans-hc-regular.tres",
	"ja": "res://assets/ui/contacts/fonts/source-han-sans-jp-regular.tres",
	"ko": "res://assets/ui/contacts/fonts/source-han-sans-kr-regular.tres",
}

static var _pixel_fonts := {
	100: {
		"en": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-latin.tres",
		"zh-CN": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-zh_hans.tres",
		"zh-HK": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-zh_hant.tres",
		"ja": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-ja.tres",
		"ko": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-ko.tres",
	},
	125: {
		"en": "res://assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res",
		"zh-CN": "res://assets/ui/gallery/fonts/fusion-pixel-10px-proportional-zh_hans.res",
		"zh-HK": "res://assets/ui/gallery/fonts/fusion-pixel-10px-proportional-zh_hant.res",
		"ja": "res://assets/ui/gallery/fonts/fusion-pixel-10px-proportional-ja.res",
		"ko": "res://assets/ui/gallery/fonts/fusion-pixel-10px-proportional-ko.res",
	},
	150: {
		"en": "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-latin.otf.woff2",
		"zh-CN": "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-zh_hans.res",
		"zh-HK": "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-zh_hant.res",
		"ja": "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-ja.res",
		"ko": "res://assets/ui/gallery/fonts/fusion-pixel-12px-proportional-ko.res",
	},
}

static var _fallbacks: Dictionary[FontFile, Array] = {}
static var _story_pixel: Dictionary[int, Dictionary] = {}
static var _story_readable: Dictionary[String, Font] = {}


static func _static_init() -> void:
	for percent: int in _pixel_fonts:
		_story_pixel[percent] = {}


static func supports(locale: String) -> bool:
	return not _locale_key(locale).is_empty()


# Resolved entries already own their FontFile. Leave face setup on the main thread.
static func pending_font_paths(percent: int, font_style: String) -> Array[String]:
	var paths: Array[String] = []
	if not _pixel_fonts.has(percent) or font_style not in _STYLES: return paths
	var fonts: Dictionary = _pixel_fonts[percent] if font_style == "pixel" else _readable_fonts
	for entry: Variant in fonts.values():
		if entry is String: paths.append(entry)
	return paths


static func font(locale: String, percent: int, font_style: String = "pixel") -> Font:
	if not _pixel_fonts.has(percent) or font_style not in _STYLES:
		return null
	var fonts: Dictionary = _pixel_fonts[percent] if font_style == "pixel" else _readable_fonts
	var entry: Variant = fonts.get(locale)
	if entry == null:
		locale = _locale_key(locale)
		if locale.is_empty(): return null
		entry = fonts[locale]
	if entry is FontFile: return entry
	var face := load(entry) as FontFile
	if face == null: return null
	if face.has_meta(&"collection"):
		var collection := face.get_meta(&"collection") as FontFile
		face.data = collection.data
		face.set_face_index(0, face.get_meta(&"region_index"))
	if font_style == "pixel":
		face.allow_system_fallback = false
		face.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		face.hinting = TextServer.HINTING_NONE
		face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		face.oversampling = 1.0
	fonts[locale] = face
	return face


static func multilingual_font(locale: String, percent: int, font_style: String) -> FontVariation:
	var primary := font(locale, percent, font_style) as FontFile
	if primary == null: return null
	var variation := FontVariation.new()
	variation.base_font = primary
	variation.variation_face_index = primary.get_face_index(0)
	if not _fallbacks.has(primary):
		var companions: Array[Font] = []
		for companion_locale: String in _readable_fonts:
			var companion := font(companion_locale, percent, font_style)
			if companion != primary:
				companions.append(companion)
		_fallbacks[primary] = companions
	variation.fallbacks = _fallbacks[primary]
	return variation


static func story_font(locale: String, percent: int, font_style: String = "pixel") -> Font:
	if not _pixel_fonts.has(percent) or font_style not in _STYLES: return null
	var cache: Dictionary = _story_pixel[percent] if font_style == "pixel" else _story_readable
	locale = _locale_key(locale)
	if locale.is_empty(): return null
	var face: Font = cache.get(locale)
	if face != null: return face
	var primary := font(locale, percent, font_style) as FontFile
	if primary == null: return null
	if font_style == "pixel":
		var variation := FontVariation.new()
		variation.base_font = primary
		variation.variation_face_index = primary.get_face_index(0)
		face = variation
	else:
		var readable := FontFile.new()
		readable.allow_system_fallback = false
		readable.disable_embedded_bitmaps = primary.disable_embedded_bitmaps
		readable.msdf_pixel_range = primary.msdf_pixel_range
		readable.data = primary.data
		readable.set_face_index(0, primary.get_face_index(0))
		face = readable
	var fallbacks: Array[Font] = [load("res://assets/ui/contacts/fonts/dejavu-sans-fallback.ttf") as FontFile]
	if font_style == "pixel":
		fallbacks.append(font(locale, percent, "readable"))
	if locale in ["ja", "ko"]:
		fallbacks.append(font("zh-HK", percent, "readable"))
	face.fallbacks = fallbacks
	cache[locale] = face
	return face


static func font_size(locale: String, percent: int, existing_base_size: int = 24, font_style: String = "pixel") -> int:
	if _locale_key(locale).is_empty() or not _pixel_fonts.has(percent) or font_style not in _STYLES:
		return 0
	var base_size := 24 if font_style == "pixel" else existing_base_size
	return int(base_size * percent / 100.0)


static func gallery_font_size(percent: int) -> int:
	return int(16 * percent / 100.0) if _pixel_fonts.has(percent) else 0


static func _locale_key(locale: String) -> String:
	if _readable_fonts.has(locale): return locale
	if locale == "zh_CN": return "zh-CN"
	if locale == "zh_HK": return "zh-HK"
	var key := locale.strip_edges().replace("_", "-").to_lower()
	if key == "zh-cn": return "zh-CN"
	if key == "zh-hk": return "zh-HK"
	return key if _readable_fonts.has(key) else ""
