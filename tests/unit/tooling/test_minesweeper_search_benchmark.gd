extends GutTest

const BENCHMARK := preload("res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd")

func test_benchmark_nonce_matches_the_frozen_sha256_formula() -> void:
	var capability_ids: Array[String] = ["first_cell_safe", "first_cell_zero"]
	var canonical_capabilities: Dictionary = preload("res://scripts/validation/CanonicalJsonWriter.gd").stringify(capability_ids)
	var expected: String = ("minesweeper_benchmark_nonce_v1\nbeginner\n%s\n7\nminesweeper_placement_v1" %
		String(canonical_capabilities["value"])).sha256_text()
	var actual: Dictionary = BENCHMARK.nonce_for("beginner", capability_ids, 7, "minesweeper_placement_v1")
	assert_true(actual.get("ok", false))
	assert_eq(actual["value"], expected)


func test_benchmark_parse_arguments_accepts_write_and_check_only() -> void:
	assert_true(BENCHMARK.parse_arguments(PackedStringArray(["--write=res://x.json"])).get("ok", false))
	assert_true(BENCHMARK.parse_arguments(PackedStringArray(["--check=res://x.json"])).get("ok", false))
	assert_false(BENCHMARK.parse_arguments(PackedStringArray(["--verify=res://x.json"])).get("ok", true))
	assert_false(BENCHMARK.parse_arguments(PackedStringArray([])).get("ok", true))


func test_run_search_case_default_uses_nonce_ordinal_modulo_cell_count_as_forced_cell() -> void:
	var result: Dictionary = BENCHMARK.run_search_case("tiny", 5, 5, 3, "default", 27, 5_000_000)
	assert_true(result.get("ok", false), JSON.stringify(result))
	var row: Dictionary = result["value"]
	assert_eq(row["forced_cell"], 27 % 25)
	assert_eq(row["first_cell_zero"], false)
	assert_eq(row["candidate_operations"], 25)
	assert_true(int(row["search_operations"]) >= 25)
	assert_eq(row["case_id"], "search:tiny:default:027")


func test_run_search_case_debug_draws_forced_cell_from_the_debug_stream() -> void:
	var result: Dictionary = BENCHMARK.run_search_case("tiny", 5, 5, 3, "debug", 3, 5_000_000)
	assert_true(result.get("ok", false), JSON.stringify(result))
	var row: Dictionary = result["value"]
	assert_true(int(row["forced_cell"]) >= 0 and int(row["forced_cell"]) < 25)
	assert_eq(row["capability_ids"], ["first_cell_safe", "forced_no_guess"])


func test_run_search_case_lucky_capability_ids_include_first_cell_zero() -> void:
	var result: Dictionary = BENCHMARK.run_search_case("tiny", 5, 5, 2, "lucky", 1, 5_000_000)
	assert_true(result.get("ok", false), JSON.stringify(result))
	assert_eq((result["value"] as Dictionary)["capability_ids"], ["first_cell_safe", "first_cell_zero"])
	assert_eq((result["value"] as Dictionary)["first_cell_zero"], true)


func test_run_search_case_reports_ceiling_reached_for_an_unreasonably_tiny_ceiling() -> void:
	# ceiling=0 is checked before any candidate is even attempted, so this is deterministic
	# regardless of how quickly this particular board/forced_cell would otherwise certify.
	var result: Dictionary = BENCHMARK.run_search_case("tiny", 5, 5, 3, "default", 0, 0)
	assert_false(result.get("ok", true))
	assert_eq(result.get("code"), &"tooling_safety_ceiling_reached")


func test_measured_search_keeps_its_work_across_two_runtime_slices() -> void:
	var measured := BENCHMARK.run_search_case("beginner", 8, 8, 10, "default", 25, 5_000_000)
	assert_true(measured.ok)
	if not measured.ok: return
	assert_eq(measured.value.case_id, "search:beginner:default:025")
	assert_eq(measured.value.search_operations, 1664)
	assert_eq(measured.value.slices, 2)
