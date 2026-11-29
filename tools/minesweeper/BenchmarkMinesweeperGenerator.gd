extends SceneTree

const _KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")
const _GENERATOR := preload("res://scripts/domain/minesweeper/MinesweeperBoardGenerator.gd")
const _CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const _CANONICAL_JSON := preload("res://scripts/validation/CanonicalJsonWriter.gd")
const _STRICT_JSON := preload("res://scripts/validation/StrictJson.gd")
const _TOOLING_CEILING := 16_777_216
const _NONCE_PREFIX := "minesweeper_benchmark_nonce_v1"
const _DIFFICULTY_ORDER := ["beginner", "intermediate", "expert"]
const _CAPABILITY_GROUPS := ["default", "lucky", "debug", "lucky_debug"]
const _CAPABILITY_IDS := {
	"default": ["first_cell_safe"],
	"lucky": ["first_cell_safe", "first_cell_zero"],
	"debug": ["first_cell_safe", "forced_no_guess"],
	"lucky_debug": ["first_cell_safe", "first_cell_zero", "forced_no_guess"],
}
const _NONCE_ORDINAL_COUNT := 256
const _DEVICE_ENV_VAR := "DWM_LOWEST_TARGET_WINDOWS_DEVICE"
const _BOARD_KIND := "desktop"
const _WALL_CLOCK_SOFT_DEADLINE_MSEC := 35 * 60 * 1000

static func nonce_for(difficulty_id: String, capability_ids: Array, nonce_ordinal: int, stream_id: String) -> Dictionary:
	var capability_json: Dictionary = _CANONICAL_JSON.stringify(capability_ids)
	if not capability_json.get("ok", false):
		return capability_json
	var composed: String = "%s\n%s\n%s\n%d\n%s" % [
		_NONCE_PREFIX, difficulty_id, String(capability_json["value"]), nonce_ordinal, stream_id,
	]
	return {"ok": true, "value": composed.sha256_text()}


static func search_case_id(difficulty_id: String, capability_group: String, nonce_ordinal: int) -> String:
	return "search:%s:%s:%03d" % [difficulty_id, capability_group, nonce_ordinal]


static func parse_arguments(args: PackedStringArray) -> Dictionary:
	if args.size() != 1:
		return _fail(&"generator_argument_count_invalid",
			"exactly one of --write=<path> or --check=<path> is required", {})
	var argument: String = String(args[0])
	for mode: String in ["write", "check"]:
		var prefix: String = "--%s=" % mode
		if argument.begins_with(prefix):
			var path: String = argument.substr(prefix.length())
			if path.is_empty():
				return _fail(&"generator_argument_blank", "a flag value is never blank", {"mode": mode})
			return {"ok": true, "value": {"mode": mode, "path": path}}
	return _fail(&"generator_argument_unknown",
		"only --write=<res://path> or --check=<res://path> are legal (no bare mode, no --verify alias)",
		{"argument": argument})


static func _rng_capture(stream_id: StringName, nonce: String) -> Dictionary:
	var rng := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd").new()
	var seeded: Dictionary = rng.seed(stream_id, nonce)
	if not seeded.get("ok", false):
		return seeded
	return {"ok": true, "value": rng.capture()["value"]}


static func _sampled_forced_cell(stream_id: StringName, nonce: String, total_cells: int) -> Dictionary:
	var rng := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd").new()
	var seeded: Dictionary = rng.seed(stream_id, nonce)
	if not seeded.get("ok", false):
		return seeded
	var sampled: Dictionary = rng.sample_bounded(total_cells)
	if not sampled.get("ok", false):
		return sampled
	return {"ok": true, "value": {"forced_cell": int((sampled["value"] as Dictionary)["result"]),
		"debug_rng_state": rng.capture()["value"]}}


static func run_search_case(difficulty_id: String, width: int, height: int, base_mine_count: int,
		capability_group: String, nonce_ordinal: int, ceiling: int) -> Dictionary:
	var capability_ids: Array = _CAPABILITY_IDS[capability_group]
	var total_cells: int = width * height
	var placement_nonce := nonce_for(difficulty_id, capability_ids, nonce_ordinal, "minesweeper_placement_v1")
	var debug_nonce := nonce_for(difficulty_id, capability_ids, nonce_ordinal, "minesweeper_debug_v1")
	var explosion_nonce := nonce_for(difficulty_id, capability_ids, nonce_ordinal, "minesweeper_explosion_v1")
	if not (placement_nonce.get("ok", false) and debug_nonce.get("ok", false) and explosion_nonce.get("ok", false)):
		return {"ok": false, "code": &"nonce_derivation_failed", "message": "a per-stream nonce could not be derived", "details": {}}

	var forced_cell: int
	var debug_rng_state: Dictionary
	if capability_group == "debug" or capability_group == "lucky_debug":
		var drawn := _sampled_forced_cell(&"minesweeper_debug_v1", String(debug_nonce["value"]), total_cells)
		if not drawn.get("ok", false):
			return drawn
		forced_cell = int((drawn["value"] as Dictionary)["forced_cell"])
		debug_rng_state = (drawn["value"] as Dictionary)["debug_rng_state"]
	else:
		forced_cell = nonce_ordinal % total_cells
		var captured := _rng_capture(&"minesweeper_debug_v1", String(debug_nonce["value"]))
		if not captured.get("ok", false):
			return captured
		debug_rng_state = captured["value"]

	var placement_state := _rng_capture(&"minesweeper_placement_v1", String(placement_nonce["value"]))
	if not placement_state.get("ok", false):
		return placement_state
	var explosion_state := _rng_capture(&"minesweeper_explosion_v1", String(explosion_nonce["value"]))
	if not explosion_state.get("ok", false):
		return explosion_state

	var spec := {
		"schema_version": 1, "board_kind": _BOARD_KIND, "difficulty_id": difficulty_id,
		"width": width, "height": height, "base_mine_count": base_mine_count,
		"raw_extra_mines": 0, "requested_mine_count": base_mine_count, "capability_ids": capability_ids,
		"placement_stream_id": "minesweeper_placement_v1", "placement_nonce": String(placement_nonce["value"]),
		"debug_stream_id": "minesweeper_debug_v1", "debug_nonce": String(debug_nonce["value"]),
		"explosion_stream_id": "minesweeper_explosion_v1", "explosion_nonce": String(explosion_nonce["value"]),
		"generator_version": "dwm_generator_v1", "verifier_version": "visible_deduction_v1",
	}
	var begun: Dictionary = _KERNEL.begin(spec, forced_cell, _KERNEL.MODE_CANDIDATE_SEARCH,
		placement_state["value"], debug_rng_state, explosion_state["value"])
	if not begun.get("ok", false):
		return {"ok": false, "code": &"kernel_rejected", "message": "kernel.begin() rejected the spec", "details": begun}
	var frontier: Dictionary = (begun["value"] as Dictionary)["preparation"]
	var slice_limit := maxi(_GENERATOR.SLICE_OPERATION_BUDGET, total_cells)
	while StringName(frontier["status"]) == _KERNEL.STATUS_SEARCHING:
		if int(frontier["operations_used"]) >= ceiling:
			return {"ok": false, "code": &"tooling_safety_ceiling_reached",
				"message": "the tooling safety ceiling was reached before certification",
				"details": {"difficulty_id": difficulty_id, "capability_group": capability_group,
					"nonce_ordinal": nonce_ordinal, "operations_used": frontier["operations_used"]}}
		var advanced: Dictionary = _KERNEL.advance(frontier, slice_limit)
		if not advanced.get("ok", false):
			return {"ok": false, "code": &"kernel_rejected", "message": "kernel.advance() rejected the frontier", "details": advanced}
		frontier = (advanced["value"] as Dictionary)["preparation"]

	if StringName(frontier["status"]) != _KERNEL.STATUS_CERTIFIED:
		return {"ok": false, "code": &"kernel_exhausted", "message": "the kernel search exhausted without certifying", "details": {}}

	return {"ok": true, "code": &"ok", "value": {
		"case_id": search_case_id(difficulty_id, capability_group, nonce_ordinal),
		"difficulty_id": difficulty_id, "capability_ids": capability_ids, "nonce_ordinal": nonce_ordinal,
		"forced_cell": forced_cell, "first_cell_zero": capability_ids.has("first_cell_zero"),
		"candidate_operations": total_cells,
		"search_operations": int(frontier["operations_used"]),
		"slices": int(frontier["slice_sequence"]),
	}, "receipt": {}}


static func _fail(code: StringName, message: String, details: Dictionary) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "details": details}


static func run_corpus(path: String, ordinal_count: int = _NONCE_ORDINAL_COUNT) -> Dictionary:
	var sources := {}
	for script in [_KERNEL, _GENERATOR, _CATALOG,
			preload("res://scripts/domain/minesweeper/DeterministicRng32.gd"),
			preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd"),
			preload("res://scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd")]:
		sources[script.resource_path] = FileAccess.get_sha256(script.resource_path)
	var benchmark_path := "res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd"
	sources[benchmark_path] = FileAccess.get_sha256(benchmark_path)
	var checkpoint_path := path + ".search-checkpoint.json"
	var rows: Array = []
	if FileAccess.file_exists(checkpoint_path):
		var loaded := _STRICT_JSON.parse_object(FileAccess.get_file_as_string(checkpoint_path))
		if not loaded.ok: return loaded
		if loaded.value.sources == sources and loaded.value.ordinal_count == ordinal_count:
			rows = loaded.value.rows
	var started := Time.get_ticks_msec()
	var ordinal := 0
	for difficulty_id: String in _DIFFICULTY_ORDER:
		var board: Dictionary = _CATALOG.lookup("desktop_app", difficulty_id)
		if not board.ok: return board
		for group: String in _CAPABILITY_GROUPS:
			for nonce_ordinal in ordinal_count:
				ordinal += 1
				if ordinal <= rows.size(): continue
				var result := run_search_case(difficulty_id, board.value.width, board.value.height,
					board.value.base_mine_count, group, nonce_ordinal, _TOOLING_CEILING)
				if not result.ok: return result
				rows.append(result.value)
				var deadline := Time.get_ticks_msec() - started >= _WALL_CLOCK_SOFT_DEADLINE_MSEC
				if deadline or ordinal % 32 == 0:
					var stored := _write_json(checkpoint_path, {"sources": sources, "ordinal_count": ordinal_count, "rows": rows})
					if not stored.ok: return stored
				if deadline:
					return {"ok": true, "complete": false, "rows_done": rows.size()}
	return {"ok": true, "complete": true, "value": {"kind": "minesweeper_search_benchmark", "schema_version": 1, "rows": rows,
		"slice_operation_budget": _GENERATOR.SLICE_OPERATION_BUDGET, "source_sha256": sources,
		"device_evidence": {"cpu_model": OS.get_processor_name(), "os_version": OS.get_distribution_name() + " " + OS.get_version(),
			"logical_processor_count": OS.get_processor_count(), "godot_version": Engine.get_version_info().string}}}


static func _write_json(path: String, document: Dictionary) -> Dictionary:
	var rendered := _CANONICAL_JSON.stringify(document)
	if not rendered.ok: return rendered
	var absolute := ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir()) != OK:
		return _fail(&"output_directory_failed", path, {})
	var scratch := "%s.partial-%d" % [absolute, OS.get_process_id()]
	var file := FileAccess.open(scratch, FileAccess.WRITE)
	if file == null: return _fail(&"output_open_failed", scratch, {})
	file.store_string(rendered.value)
	file.close()
	if FileAccess.get_file_as_string(scratch) != rendered.value or DirAccess.rename_absolute(scratch, absolute) != OK:
		DirAccess.remove_absolute(scratch)
		return _fail(&"output_write_failed", path, {})
	return {"ok": true}


func _init() -> void:
	var parsed := parse_arguments(OS.get_cmdline_user_args())
	if not parsed.ok:
		_reject("ARGUMENTS", parsed)
		return
	if OS.get_environment(_DEVICE_ENV_VAR) != "1":
		_reject("DEVICE", {"code": &"lowest_target_device_not_declared", "message": _DEVICE_ENV_VAR})
		return
	var path: String = parsed.value.path
	var report := run_corpus(path)
	if not report.ok:
		_reject("SEARCH", report)
		return
	if not report.complete:
		print("MINESWEEPER_SEARCH: RESUME_NEEDED ", report.rows_done)
		quit(0)
		return
	if parsed.value.mode == "write":
		var stored := _write_json(path, report.value)
		if not stored.ok:
			_reject("WRITE", stored)
			return
	else:
		var rendered := _CANONICAL_JSON.stringify(report.value)
		if not rendered.ok or not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != rendered.value:
			_reject("CHECK", {"code": &"byte_mismatch", "message": path})
			return
	var checkpoint_path := ProjectSettings.globalize_path(path + ".search-checkpoint.json")
	if FileAccess.file_exists(checkpoint_path): DirAccess.remove_absolute(checkpoint_path)
	print("MINESWEEPER_SEARCH: ", parsed.value.mode.to_upper(), "_PASS ", path)
	quit(0)

func _reject(stage: String, envelope: Dictionary) -> void:
	printerr("MINESWEEPER_SEARCH_%s_REJECTED: %s: %s" % [
		stage, str(envelope.get("code", &"")), str(envelope.get("message", "")),
	])
	quit(1)
