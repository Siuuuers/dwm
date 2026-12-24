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
	assert_true(READ_ONLY.containers_are_read_only(root))
	assert_eq(counts, [0, 2, 1])
	assert_true(root.labels.is_read_only())

func test_typed_dictionary_visits_values_and_keeps_shared_children() -> void:
	var records: Dictionary[String, Array] = {}
	var shared := [{"flags": [1, 2]}]
	records["first"] = shared
	records["second"] = shared
	READ_ONLY.freeze(records)
	assert_true(records.is_read_only())
	assert_same(records.first, shared)
	assert_same(records.second, shared)
	assert_true(shared.is_read_only())
	assert_true(shared[0].is_read_only())
	assert_true(shared[0].flags.is_read_only())

func test_explicit_traversal_freezes_children_of_a_read_only_array() -> void:
	var child := {"history": []}
	var records: Array[Dictionary] = [child]
	records.make_read_only()
	READ_ONLY.freeze(records)
	assert_false(child.is_read_only())
	READ_ONLY.freeze(records, true)
	assert_true(child.is_read_only())
	assert_true(child.history.is_read_only())

func test_mixed_children_preserve_identity_and_explicit_deep_freeze() -> void:
	var shared := {"counts": [1, 2]}
	var nested := [null, true, shared, "label"]
	var wrapper := {"entry": nested}
	wrapper.make_read_only()
	var root := {"version": 1, "wrapper": wrapper, "empty": []}
	READ_ONLY.freeze(root)
	assert_true(root.is_read_only())
	assert_true(root.empty.is_read_only())
	assert_false(nested.is_read_only())
	READ_ONLY.freeze(root, true)
	assert_true(nested.is_read_only())
	assert_true(is_same(nested[2], shared))
	assert_true(shared.is_read_only())
	assert_true(shared.counts.is_read_only())
	assert_eq(nested, [null, true, {"counts": [1, 2]}, "label"])

func test_deep_traversal_crosses_frozen_rows_in_typed_tables_without_replacing_them() -> void:
	var payload := {"items": [1, 2]}
	var row: Array[Dictionary] = [payload]
	row.make_read_only()
	var table: Dictionary[String, Array] = {"first": row, "second": row}
	table.make_read_only()
	var root: Array[Dictionary] = [table]
	READ_ONLY.freeze(root)
	assert_true(root.is_read_only())
	assert_false(payload.is_read_only())
	assert_false(READ_ONLY.containers_are_read_only(root))
	READ_ONLY.freeze(root, true)
	assert_true(READ_ONLY.containers_are_read_only(root))
	assert_same(root[0], table)
	assert_same(table.first, table.second)
	assert_same(table.first[0], payload)
	assert_true(payload.is_read_only())
	assert_true(payload.items.is_read_only())
	assert_eq(payload.items, [1, 2])

func test_scalar_board_arrays_still_require_a_read_only_container() -> void:
	var counts: Array[int] = []
	counts.resize(484)
	var board := {"adjacency_counts": counts}
	board.make_read_only()
	assert_false(READ_ONLY.containers_are_read_only(board))
	counts.make_read_only()
	assert_true(READ_ONLY.containers_are_read_only(board))
