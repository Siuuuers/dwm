extends GutTest

const READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")

func test_freeze_preserves_nested_containers_and_scalar_arrays() -> void:
	var counts: Array[int] = [0, 2, 1]
	var records: Array[Dictionary] = [{"counts": counts}]
	var rows: Array[Array] = [records]
	var root := {"rows": rows, "labels": ["a", "b"]}
	READ_ONLY.freeze(root)
	assert_true(root.is_read_only())
	assert_true(rows.is_read_only())
	assert_true(records.is_read_only())
	assert_true(records[0].is_read_only())
	assert_true(counts.is_read_only())
	assert_eq(counts, [0, 2, 1])
	assert_true(root.labels.is_read_only())

func test_explicit_traversal_freezes_children_of_a_read_only_array() -> void:
	var child := {"history": []}
	var records: Array[Dictionary] = [child]
	records.make_read_only()
	READ_ONLY.freeze(records)
	assert_false(child.is_read_only())
	READ_ONLY.freeze(records, true)
	assert_true(child.is_read_only())
	assert_true(child.history.is_read_only())
