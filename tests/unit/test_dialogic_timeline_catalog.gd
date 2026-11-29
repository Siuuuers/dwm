extends "res://addons/gut/test.gd"
const CATALOG_SOURCE := "res://scripts/data/DialogicTimelineCatalog.gd"
const STORY_BUNDLE_PATH := "res://data/manifests/scene_story_registration.json"
const ENTRIES_MANIFEST_PATH := "res://data/manifests/dialogic_entries.json"
const IDS_MANIFEST_PATH := "res://data/manifests/dialogic_ids.json"

const STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")
const PROBE := preload("res://tests/support/DynamicScriptProbe.gd")
const CATALOG := preload("res://scripts/data/DialogicTimelineCatalog.gd")
const ENTRY_MANIFEST := preload("res://scripts/narrative/DialogicEntryManifest.gd")

const EXPECTED_ENTRY_COUNT := 92
const EXPECTED_SCENE_COUNT := 7

const DEFAULT_LOCALE := "en"
const FOREIGN_LOCALE := "zh_CN"
const SECOND_FOREIGN_LOCALE := "zh_HK"

## The exact compatibility surface Task 4 orders, transcribed from the plan's own code block.
const REQUIRED_SIGNATURES := [
	"static func get_entry(entry_id: String, locale: String = \"\") -> Dictionary:",
	"static func has_entry_id(entry_id: String) -> bool:",
	"static func get_required_entry_ids() -> Array[String]:",
	"static func get_required_master_paths(locale: String = \"en\") -> Array[String]:",
	"static func build_validation_report(locale: String = \"en\") -> Dictionary:",
]

## The call that licenses the unguarded ["value"] and ["entries"] indexes further down the
## catalog. Pinned as source text because deleting it changes nothing observable against the
## shipped manifest, so no behavioural test can reach it.
const VALIDATION_CALL := "DialogicEntryManifest.validate_document(loaded[\"value\"])"

const SAMPLE_ENTRY_ID := "Day1"
const SAMPLE_ENTRY_PATH := "res://dialogic/timelines/authored_week/Day1.dtl"
const FIRST_SORTED_ENTRY_ID := "Day1"
const LAST_SORTED_ENTRY_ID := "ending.alone.normal"
const ARBITRARY_SUFFIX_ID := "Day1.extra"

const RETIRED_LABEL_IDS := ["ending.lavinia.true", "ending.priscilla.true", "ending.sylvia.true"]

const SAMPLE_ENTRIES := ["Day7", "ending.alone.normal", FIRST_SORTED_ENTRY_ID]


const CODE_UNKNOWN_ENTRY := &"ENTRY_MANIFEST_UNKNOWN_ENTRY"
const CODE_RETIRED_ENTRY := &"ENTRY_MANIFEST_RETIRED_ENTRY"
const CODE_ENGLISH_LOCATOR_MISSING := &"ENTRY_MANIFEST_ENGLISH_LOCATOR_MISSING"
const CODE_ENGLISH_LOCATOR_AMBIGUOUS := &"ENTRY_MANIFEST_ENGLISH_LOCATOR_AMBIGUOUS"

const ALL_FAILURE_CODES := [
	CODE_UNKNOWN_ENTRY,
	CODE_RETIRED_ENTRY,
	CODE_ENGLISH_LOCATOR_MISSING,
	CODE_ENGLISH_LOCATOR_AMBIGUOUS,
]

const UNKNOWN_FRAGMENT := "is not a registered semantic entry"
const RETIRED_FRAGMENT := "is a retired semantic ID"
const LOCATOR_MISSING_FRAGMENT := "nothing starts and the event stays pending"
const LOCATOR_AMBIGUOUS_FRAGMENT := "entries claim the same English path and label"


# --------------------------------------------------------------------------------------------
# Loading helpers. Everything fails soft so RED is an assertion, never a script error.
# --------------------------------------------------------------------------------------------

func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Dictionary = STRICT_JSON.parse_object(FileAccess.get_file_as_string(path))
	if not parsed.get("ok", false):
		return {}
	return parsed["value"]


func _entries_document() -> Dictionary:
	return _parse(STORY_BUNDLE_PATH).get("entry_manifest", {})


func _catalog_source() -> String:
	if not FileAccess.file_exists(CATALOG_SOURCE):
		return ""
	return FileAccess.get_file_as_string(CATALOG_SOURCE)


## The entry ids the shipped document declares, derived here rather than taken from the catalog.
func _document_entry_ids() -> Array:
	var out: Array = []
	for record: Variant in _entries_document().get("entries", []):
		if record is Dictionary:
			out.append(str((record as Dictionary).get("entry_id", "")))
	return out


func _expected_scene_paths() -> Array:
	var out: Array = []
	for day: int in range(1, 8):
		out.append("res://dialogic/timelines/authored_week/Day%d.dtl" % day)
	out.sort()
	return out


func _catalog_script() -> Script:
	var loaded: Dictionary = PROBE.load_script(CATALOG_SOURCE)
	if not loaded.get("ok", false):
		return null
	return loaded["value"] as Script


## No dynamic call is reached until the production source declares all five methods, so a missing
## method reports as this named assertion rather than as an engine-level invalid call.
func _guard() -> bool:
	var source := _catalog_source()
	if source.is_empty():
		assert_false(source.is_empty(), "expected RED: missing " + CATALOG_SOURCE)
		return false
	if _catalog_script() == null:
		assert_true(_catalog_script() != null, "expected RED: unloadable " + CATALOG_SOURCE)
		return false
	for signature: String in REQUIRED_SIGNATURES:
		if not source.contains(signature):
			assert_true(false, "expected RED: the catalog does not declare " + signature)
			return false
	if _entries_document().is_empty():
		assert_false(_entries_document().is_empty(),
			"expected RED: missing or unparseable " + STORY_BUNDLE_PATH)
		return false
	return true


func _call(method: StringName, args: Array) -> Variant:
	return _catalog_script().callv(method, args)


func _entry(entry_id: String, locale: String) -> Dictionary:
	var result: Variant = _call(&"get_entry", [entry_id, locale])
	return result if result is Dictionary else {}


## Asserts the refusal AND the branch's own message, because ENTRY_MANIFEST_UNKNOWN_ENTRY and
## ENTRY_MANIFEST_RETIRED_ENTRY leave the same branch and would otherwise cover for each other.
func _reject_naming(entry_id: String, code: StringName, fragment: String, sibling: String,
		why: String) -> void:
	var result := _entry(entry_id, DEFAULT_LOCALE)
	assert_false(result.get("ok", true), why)
	assert_eq(result.get("code"), code, why + " (named code)")
	var message := str(result.get("message", ""))
	assert_true(message.contains(fragment),
		"%s (this branch's own message, not a sibling's): %s" % [why, message])
	assert_false(message.contains(sibling),
		"%s (and never the sibling branch's message): %s" % [why, message])


# --------------------------------------------------------------------------------------------
# Mutation builders. Each returns a fresh deep copy; the shipped document is never touched.
# --------------------------------------------------------------------------------------------

## Specification 14.1: a missing English label starts nothing. The shipped manifest cannot carry
## this, so the law is reached through the document-taking resolver instead.
func _with_missing_label(document: Dictionary) -> Dictionary:
	var mutated: Dictionary = document.duplicate(true)
	var locators: Dictionary = ((mutated["entries"] as Array)[0] as Dictionary)["locators"]
	(locators[DEFAULT_LOCALE] as Dictionary)["label"] = ""
	return mutated


## Specification 14.1: a duplicated English label starts nothing. The second record claims the
## first record's whole locator, so the first entry's own locator is owned twice.
func _with_duplicated_label(document: Dictionary) -> Dictionary:
	var mutated: Dictionary = document.duplicate(true)
	var entries: Array = mutated["entries"]
	var first: Dictionary = (entries[0] as Dictionary)["locators"]
	var second: Dictionary = (entries[1] as Dictionary)["locators"]
	second[DEFAULT_LOCALE] = (first[DEFAULT_LOCALE] as Dictionary).duplicate(true)
	return mutated


# --------------------------------------------------------------------------------------------
# The compatibility surface Task 4 adds, and the legacy surface it does not touch.
# --------------------------------------------------------------------------------------------

func test_the_catalog_declares_the_five_entry_methods_the_plan_orders() -> void:
	var source := _catalog_source()
	assert_false(source.is_empty(), "expected RED: missing " + CATALOG_SOURCE)
	for signature: String in REQUIRED_SIGNATURES:
		assert_true(source.contains(signature),
			"the plan's compatibility surface is declared verbatim: " + signature)


## get_required_master_paths and get_required_entry_ids both index the cached document with no ok
## check, and the only thing that makes that sound is that the document was validated before it
## was cached. Deleting the validation is invisible to every behavioural test, because the shipped
## document is valid, so the call is pinned here instead. Without this the two unguarded indexes
## would be one silent deletion away from crashing on the next malformed manifest.
func test_the_cached_entry_document_is_validated_before_it_is_cached() -> void:
	var source := _catalog_source()
	assert_false(source.is_empty(), "expected RED: missing " + CATALOG_SOURCE)
	assert_true(source.contains(VALIDATION_CALL),
		"the document is validated before it is cached, which is what lets the two enumerating "
			+ "methods index it without a guard")


func test_every_declared_failure_code_exists_in_the_production_source() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/narrative/DialogicEntryManifest.gd")
	assert_false(source.is_empty(), "expected RED: missing the entry manifest source")
	for code: StringName in ALL_FAILURE_CODES:
		assert_true(source.contains("&\"" + str(code) + "\""),
			"%s: the delegated source still declares this exact failure code" % str(code))


# --------------------------------------------------------------------------------------------
# Exact resolution through the installed authored-week manifest.
# --------------------------------------------------------------------------------------------

func test_get_entry_resolves_the_exact_registered_english_locator() -> void:
	if not _guard():
		return
	var result := _entry(SAMPLE_ENTRY_ID, DEFAULT_LOCALE)
	assert_true(is_same(CATALOG._entry_document, ENTRY_MANIFEST.scene_contract_tables().bundle.entry_manifest),
		"lookup reads the installed manifest directly")
	assert_true(result.get("ok", false), "English resolves: " + str(result.get("message", "")))
	var value: Dictionary = result.get("value", {})
	assert_eq(str(value.get("entry_id", "")), SAMPLE_ENTRY_ID, "the entry answers for itself")
	assert_eq(str(value.get("locale", "")), DEFAULT_LOCALE, "and in the default locale")
	assert_eq(str(value.get("requested_locale", "")), DEFAULT_LOCALE, "which is what was asked")
	assert_eq(str(value.get("path", "")), SAMPLE_ENTRY_PATH, "the exact registered master")
	assert_eq(str(value.get("label", "")), SAMPLE_ENTRY_ID, "and the exact registered label")
	assert_false(value.get("used_fallback", true), "the default locale never falls back")


func test_an_empty_locale_argument_is_the_default_locale() -> void:
	if not _guard():
		return
	var omitted: Variant = _call(&"get_entry", [SAMPLE_ENTRY_ID])
	var explicit := _entry(SAMPLE_ENTRY_ID, DEFAULT_LOCALE)
	assert_true((omitted as Dictionary).get("ok", false), "the one-argument form resolves")
	var value: Dictionary = (omitted as Dictionary).get("value", {})
	assert_eq(str(value.get("locale", "")), DEFAULT_LOCALE, "an omitted locale is the default one")
	assert_eq(str(value.get("requested_locale", "")), DEFAULT_LOCALE,
		"and it is recorded as the default rather than as the empty string")
	assert_false(value.get("used_fallback", true), "so it is not a fallback")
	assert_eq(str(value.get("path", "")),
		str((explicit.get("value", {}) as Dictionary).get("path", "")),
		"the one-argument and the explicit-English forms name one master")


# --------------------------------------------------------------------------------------------
# Specification 12.2: the manifest is closed and an absent id fails closed.
# --------------------------------------------------------------------------------------------

func test_get_entry_refuses_an_arbitrary_suffix() -> void:
	if not _guard():
		return
	assert_false(ARBITRARY_SUFFIX_ID in _document_entry_ids(),
		"the fixture id is genuinely unregistered")
	_reject_naming(ARBITRARY_SUFFIX_ID, CODE_UNKNOWN_ENTRY, UNKNOWN_FRAGMENT, RETIRED_FRAGMENT,
		"an unknown suffix never resolves through permissive pattern parsing")


func test_get_entry_refuses_every_retired_true_ending_label() -> void:
	if not _guard():
		return
	for retired: String in RETIRED_LABEL_IDS:
		_reject_naming(retired, CODE_UNKNOWN_ENTRY, UNKNOWN_FRAGMENT, RETIRED_FRAGMENT,
			"%s: historical labels are absent from the installed story registry" % retired)
		var historical := ENTRY_MANIFEST.resolve_entry(_parse(ENTRIES_MANIFEST_PATH), retired,
			DEFAULT_LOCALE, _parse(IDS_MANIFEST_PATH))
		assert_false(historical.get("ok", true), "explicit historical resolution also refuses the label")
		assert_eq(historical.get("code"), CODE_RETIRED_ENTRY, "the historical registry retains its named refusal")
		assert_true(str(historical.get("message", "")).contains(RETIRED_FRAGMENT))
		assert_false(str(historical.get("message", "")).contains(UNKNOWN_FRAGMENT))


func test_has_entry_id_answers_only_for_registered_entries() -> void:
	if not _guard():
		return
	for entry_id: String in SAMPLE_ENTRIES:
		assert_true(_call(&"has_entry_id", [entry_id]),
			"%s: a registered entry is callable" % entry_id)
	assert_false(_call(&"has_entry_id", [ARBITRARY_SUFFIX_ID]),
		"an arbitrary suffix is not callable")
	for retired: String in RETIRED_LABEL_IDS:
		assert_false(_call(&"has_entry_id", [retired]),
			"%s: a retired label is not callable either" % retired)


# --------------------------------------------------------------------------------------------
# Specification 14.1: language may change, the physical master may not.
# --------------------------------------------------------------------------------------------

func test_a_foreign_locale_falls_back_to_english_and_never_manufactures_a_path() -> void:
	if not _guard():
		return
	for locale: String in [FOREIGN_LOCALE, SECOND_FOREIGN_LOCALE]:
		var result := _entry(SAMPLE_ENTRY_ID, locale)
		assert_true(result.get("ok", false),
			"%s: a missing locale falls back rather than failing" % locale)
		var value: Dictionary = result.get("value", {})
		assert_eq(str(value.get("locale", "")), DEFAULT_LOCALE,
			"%s: the fallback is the English record" % locale)
		assert_eq(str(value.get("requested_locale", "")), locale,
			"%s: and it still records what was asked for" % locale)
		assert_true(value.get("used_fallback", false),
			"%s: the fallback is declared, never silent" % locale)
		assert_eq(str(value.get("path", "")), SAMPLE_ENTRY_PATH,
			"%s: the exact same English master, never a manufactured one" % locale)
		assert_eq(str(value.get("label", "")), SAMPLE_ENTRY_ID,
			"%s: and the exact same semantic label" % locale)
		assert_false(str(value.get("path", "")).contains(locale),
			"%s: no locale directory is ever fabricated" % locale)


func test_the_master_path_set_is_identical_for_every_locale() -> void:
	if not _guard():
		return
	var english: Array = _call(&"get_required_master_paths", [DEFAULT_LOCALE])
	for locale: String in [FOREIGN_LOCALE, SECOND_FOREIGN_LOCALE]:
		var foreign: Array = _call(&"get_required_master_paths", [locale])
		assert_eq(foreign, english,
			"%s: a fallback changes language only, so the master set cannot move" % locale)
		assert_eq(foreign, _expected_scene_paths(),
			"%s: and it is still exactly the English scene files" % locale)


# --------------------------------------------------------------------------------------------
# Enumeration. The manifest exposes none, so the catalog owns these outright.
# --------------------------------------------------------------------------------------------

func test_get_required_entry_ids_lists_the_installed_story_sorted() -> void:
	if not _guard():
		return
	var ids: Array = _call(&"get_required_entry_ids", [])
	assert_eq(ids.size(), EXPECTED_ENTRY_COUNT, "every registered entry is enumerated")
	var derived := _document_entry_ids()
	assert_eq(ids.size(), derived.size(),
		"and the count is the shipped document's own, not a transcription")
	var sorted_derived := derived.duplicate()
	sorted_derived.sort()
	assert_eq(ids, sorted_derived, "the enumeration is sorted, so its order is not the file's")
	assert_eq(str(ids[0]), FIRST_SORTED_ENTRY_ID, "the first id is the sorted first")
	assert_eq(str(ids[ids.size() - 1]), LAST_SORTED_ENTRY_ID, "and the last is the sorted last")
	var seen := {}
	for entry_id: Variant in ids:
		assert_false(seen.has(str(entry_id)), "no id is enumerated twice: " + str(entry_id))
		seen[str(entry_id)] = true


func test_get_required_master_paths_lists_scene_paths_sorted() -> void:
	if not _guard():
		return
	var paths: Array = _call(&"get_required_master_paths", [DEFAULT_LOCALE])
	assert_eq(paths, _expected_scene_paths(),
		"the installed entries are deduplicated to the scene files, in sorted order")
	assert_eq(paths.size(), EXPECTED_SCENE_COUNT, "scene files and no more")
	var derived := {}
	for record: Variant in _entries_document().get("entries", []):
		var locator: Dictionary = ((record as Dictionary)["locators"] as Dictionary)[DEFAULT_LOCALE]
		derived[str(locator.get("path", ""))] = true
	assert_eq(derived.size(), EXPECTED_SCENE_COUNT,
		"and the shipped document independently names exactly distinct scene paths")
	for path: Variant in paths:
		assert_true(derived.has(str(path)), "no master is invented: " + str(path))
		assert_true(FileAccess.file_exists(str(path)), "and every one is on disk: " + str(path))


# --------------------------------------------------------------------------------------------
# The validation report. validate_document proves document integrity; this proves disk presence.
# --------------------------------------------------------------------------------------------

func test_build_validation_report_finds_all_scene_files_present() -> void:
	if not _guard():
		return
	var report: Dictionary = _call(&"build_validation_report", [DEFAULT_LOCALE])
	assert_eq(str(report.get("locale", "")), DEFAULT_LOCALE, "the report names its locale")
	assert_eq(report.get("entry_count"), EXPECTED_ENTRY_COUNT, "and the entries it covers")
	assert_eq(report.get("required_count"), EXPECTED_SCENE_COUNT, "and the masters they need")
	assert_eq(report.get("existing_count"), EXPECTED_SCENE_COUNT, "all of which are on disk")
	assert_eq(report.get("missing_count"), 0, "so none is missing")
	assert_eq(report.get("missing"), [], "and the missing list is empty rather than absent")


func test_build_validation_report_echoes_the_requested_locale() -> void:
	if not _guard():
		return
	var report: Dictionary = _call(&"build_validation_report", [FOREIGN_LOCALE])
	assert_eq(str(report.get("locale", "")), FOREIGN_LOCALE,
		"the report echoes what was asked, so a caller can tell which locale it describes")
	assert_eq(report.get("required_count"), EXPECTED_SCENE_COUNT,
		"while the master set itself is locale-independent")
	assert_eq(report.get("missing_count"), 0, "and still complete")


# --------------------------------------------------------------------------------------------
func test_a_missing_english_label_starts_nothing() -> void:
	if not _guard():
		return
	var document := _entries_document()
	var entry_id := str(((document["entries"] as Array)[0] as Dictionary)["entry_id"])
	var result: Dictionary = ENTRY_MANIFEST.resolve_entry(
		_with_missing_label(document), entry_id, DEFAULT_LOCALE)
	assert_false(result.get("ok", true), "a missing English label starts nothing")
	assert_eq(result.get("code"), CODE_ENGLISH_LOCATOR_MISSING, "under its own named code")
	assert_true(str(result.get("message", "")).contains(LOCATOR_MISSING_FRAGMENT),
		"and the pending event is preserved: " + str(result.get("message", "")))


func test_a_duplicated_english_locator_starts_nothing() -> void:
	if not _guard():
		return
	var document := _entries_document()
	var entry_id := str(((document["entries"] as Array)[0] as Dictionary)["entry_id"])
	var result: Dictionary = ENTRY_MANIFEST.resolve_entry(
		_with_duplicated_label(document), entry_id, DEFAULT_LOCALE)
	assert_false(result.get("ok", true), "a duplicated English locator starts nothing")
	assert_eq(result.get("code"), CODE_ENGLISH_LOCATOR_AMBIGUOUS, "under its own named code")
	assert_true(str(result.get("message", "")).contains(LOCATOR_AMBIGUOUS_FRAGMENT),
		"and it names the ambiguity rather than guessing an owner: "
			+ str(result.get("message", "")))
