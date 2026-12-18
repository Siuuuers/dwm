extends RefCounted

const _STYLES := ["pixel", "readable"]
const _READABLE_FONTS := {
	"en": "res://assets/ui/contacts/fonts/source-sans-3-regular.ttf.woff2",
	"zh-CN": "res://assets/ui/contacts/fonts/source-han-sans-sc-regular.tres",
	"zh-HK": "res://assets/ui/contacts/fonts/source-han-sans-hc-regular.tres",
	"ja": "res://assets/ui/contacts/fonts/source-han-sans-jp-regular.tres",
	"ko": "res://assets/ui/contacts/fonts/source-han-sans-kr-regular.tres",
}

const _PIXEL_FONTS := {
	100: {
		"en": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-latin.otf.woff2",
		"zh-CN": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-zh_hans.otf.woff2",
		"zh-HK": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-zh_hant.otf.woff2",
		"ja": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-ja.otf.woff2",
		"ko": "res://assets/ui/gallery/fonts/fusion-pixel-8px-proportional-ko.otf.woff2",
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

static var _loaded: Dictionary = {}
static var _fallbacks: Dictionary[FontFile, Array] = {}
static var _story_loaded: Dictionary = {}


static func supports(locale: String) -> bool:
	return not _locale_key(locale).is_empty()


static func font(locale: String, percent: int, font_style: String = "pixel") -> Font:
	var locale_key := _locale_key(locale)
	if locale_key.is_empty() or not _PIXEL_FONTS.has(percent) or font_style not in _STYLES:
		return null
	var path: String = _PIXEL_FONTS[percent][locale_key] if font_style == "pixel" else _READABLE_FONTS[locale_key]
	var face: FontFile = _loaded.get(path)
	if face == null:
		face = load(path) as FontFile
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
		_loaded[path] = face
	return face


static func multilingual_font(locale: String, percent: int, font_style: String) -> FontVariation:
	var primary := font(locale, percent, font_style) as FontFile
	if primary == null: return null
	var variation := FontVariation.new()
	variation.base_font = primary
	variation.variation_face_index = primary.get_face_index(0)
	# Only the ordered companions are shared. Each theme can change its own
	# variation without affecting other themes using the same primary face.
	if not _fallbacks.has(primary):
		var companions: Array[Font] = []
		for companion_locale: String in _READABLE_FONTS:
			var companion := font(companion_locale, percent, font_style)
			if companion != primary:
				companions.append(companion)
		_fallbacks[primary] = companions
	variation.fallbacks = _fallbacks[primary]
	return variation


static func story_font(locale: String, percent: int, font_style: String = "pixel") -> Font:
	var primary := font(locale, percent, font_style) as FontFile
	if primary == null: return null
	var key := primary.resource_path
	if not _story_loaded.has(key):
		var face: Font
		if font_style == "pixel":
			var variation := FontVariation.new()
			variation.base_font = primary
			face = variation
		else:
			var readable := primary.duplicate() as FontFile
			readable.clear_cache()
			readable.set_face_index(0, primary.get_face_index(0))
			readable.allow_system_fallback = false
			face = readable
		var fallbacks: Array[Font] = [load("res://assets/ui/contacts/fonts/dejavu-sans-fallback.ttf") as FontFile]
		if font_style == "pixel":
			fallbacks.append(font(locale, percent, "readable"))
		if _locale_key(locale) in ["ja", "ko"]:
			fallbacks.append(font("zh-HK", percent, "readable"))
		face.fallbacks = fallbacks
		_story_loaded[key] = face
	return _story_loaded[key] as Font


static func font_size(locale: String, percent: int, existing_base_size: int = 24, font_style: String = "pixel") -> int:
	if not supports(locale) or not _PIXEL_FONTS.has(percent) or font_style not in _STYLES:
		return 0
	var base_size := 24 if font_style == "pixel" else existing_base_size
	return int(base_size * percent / 100.0)


static func gallery_font_size(percent: int) -> int:
	return int(16 * percent / 100.0) if _PIXEL_FONTS.has(percent) else 0


static func _locale_key(locale: String) -> String:
	if _READABLE_FONTS.has(locale): return locale
	var key := locale.strip_edges().replace("_", "-").to_lower()
	if key == "zh-cn": return "zh-CN"
	if key == "zh-hk": return "zh-HK"
	return key if _READABLE_FONTS.has(key) else ""
