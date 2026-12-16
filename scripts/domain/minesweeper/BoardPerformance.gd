extends RefCounted

const SCHEMA := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")

static func click_count(board: Dictionary) -> int:
	var clicks: int = board.actions.size() + 1
	for action: Dictionary in board.actions:
		if action.get("kind") != "set_flag": break
		if str(action.get("transaction_id", "")).begins_with(SCHEMA.DEBUG_CLEAR_PREFIX):
			clicks -= 1
	return clicks

static func foresight_percent(board: Dictionary) -> float:
	return float(three_bv(board)) / float(click_count(board)) * 100.0

static func display_percent(board: Dictionary) -> int:
	return floori(foresight_percent(board))

static func perfect_reasons(board: Dictionary) -> Array:
	if not bool(board.terminal) or str(board.outcome) != "cleared": return []
	var reasons: Array = []
	if three_bv(board) >= click_count(board):
		reasons.append("efficiency_gte_100")
	var flagged: bool = false
	for action: Dictionary in board.actions:
		if str(action.kind) == "set_flag" and bool(action.get("flagged", false)): flagged = true
	if not flagged: reasons.append("no_flag")
	return reasons

static func three_bv(board: Dictionary) -> int:
	var width: int = int(board.width)
	var height: int = int(board.height)
	var counts: Array = board.adjacency_counts
	var seen := PackedByteArray()
	seen.resize(width * height)
	for mine: int in board.mine_indices:
		seen[mine] = 1

	var openings := 0
	var stack: Array[int] = []
	for index in seen.size():
		if seen[index] or int(counts[index]) != 0: continue
		openings += 1
		stack.append(index)
		seen[index] = 1
		while not stack.is_empty():
			var cell: int = stack.pop_back()
			for neighbor: int in SCHEMA.neighbors(cell, width, height):
				if seen[neighbor]: continue
				seen[neighbor] = 1
				if int(counts[neighbor]) == 0: stack.append(neighbor)
	# Each number outside all zero openings needs an individual reveal.
	return openings + seen.count(0)
