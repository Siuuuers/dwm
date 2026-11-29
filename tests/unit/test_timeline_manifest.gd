extends "res://addons/gut/test.gd"

const CATALOG := preload("res://scripts/data/DialogicTimelineCatalog.gd")
const ROOT := "res://dialogic/timelines"


func _timeline_files(directory: String) -> Array[String]:
	var paths: Array[String] = []
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() == "dtl":
			paths.append(directory.path_join(file))
	for child in DirAccess.get_directories_at(directory):
		paths.append_array(_timeline_files(directory.path_join(child)))
	return paths


func test_every_game_timeline_is_a_registered_day() -> void:
	var expected: Array[String] = []
	for day in range(1, 8):
		expected.append(ROOT + "/authored_week/Day%d.dtl" % day)
	var files := _timeline_files(ROOT)
	files.sort()
	assert_eq(files, expected)
	assert_eq(CATALOG.get_required_master_paths(), expected)
	var ending := CATALOG.get_entry("ending.alone.normal")
	assert_eq(ending.value.path, expected.back())
	assert_eq(ending.value.label, "ending.alone.normal")


func test_retired_physical_playheads_cannot_start_or_resume_by_alias() -> void:
	for id: String in ["hospital.faint", "opening.day1", "Day1"]:
		assert_false(CATALOG.has_timeline_id(id))
		assert_eq(CATALOG.get_timeline_path(id), "")
		var refusal := {"ok": false, "code": &"unknown_timeline_id", "message": id}
		assert_eq(CATALOG.get_path_for_id(id), refusal)
		assert_eq(CATALOG.get_record(id), refusal)
