extends RefCounted
const PERFORMANCE := preload("res://scripts/domain/minesweeper/BoardPerformance.gd")
const RNG := preload("res://scripts/domain/minesweeper/DeterministicRng32.gd")
const KERNEL := preload("res://scripts/domain/minesweeper/MinesweeperGeneratorKernel.gd")

static func dispositions(spec: Dictionary, mine_count: int) -> Array:
	var rng := RNG.new()
	rng.seed(StringName(spec.explosion_stream_id), str(spec.explosion_nonce))
	return KERNEL.sample_dispositions(mine_count, rng)

static func perfect_reasons(board: Dictionary) -> Array:
	return PERFORMANCE.perfect_reasons(board)

static func three_bv(board: Dictionary) -> int:
	return PERFORMANCE.three_bv(board)

static func scene_closure_outcome(record: Dictionary, targets: Dictionary) -> String:
	if record.is_empty(): return "never_started"
	if record.state == "in_progress": return "unfinished"
	if record.state == "won" and targets.has("perfect") and not perfect_reasons(record.board).is_empty():
		return "perfect"
	return str(record.state)
