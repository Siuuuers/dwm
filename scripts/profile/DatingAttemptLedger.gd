extends RefCounted

const CALENDAR := preload("res://scripts/domain/contact/SevenDayCalendar.gd")
const CATALOG := preload("res://scripts/domain/minesweeper/MinesweeperBoardCatalog.gd")
const BOARD := preload("res://scripts/domain/minesweeper/MinesweeperBoardSchema.gd")
const REDUCER := preload("res://scripts/domain/minesweeper/MinesweeperBoardReducer.gd")
const RULES := preload("res://scripts/application/run/DatingChallengeRules.gd")
const CANONICAL := preload("res://scripts/domain/schedule/ScheduleStateSchema.gd")
const PHASES := ["challenge", "cleared_awaiting_terminal_choice", "settlement_retry", "post_challenge", "completed"]
const ATTEMPT_KEYS := ["attempt_id", "branch_id", "clear_receipt", "completion_receipt", "effect_receipt",
	"entry_receipt", "materialization_receipt", "record", "revision", "run_id", "slot_id", "terminal_receipt"]
const ENVELOPE := preload("res://scripts/application/run/DatingChallengeEnvelope.gd")
const RECORD_KEYS := ["applied_result", "board", "command_sha256", "completion_transaction_id", "context", "envelope",
	"host", "mine_dispositions", "outcome", "pair_form", "perfect_reasons", "phase", "physical_token",
	"relationship_outcome", "schema_version", "spec"]
const SCENE_RECORD_KEYS := ["schema_version", "completion_transaction_id", "command_sha256", "physical_token",
	"context", "host", "spec", "board", "envelope", "phase", "state", "applied_result"]
const SCENE_CONTEXT_KEYS := ["kind", "scene_occurrence", "challenge_id", "playable_command_id", "registration_sha256"]
const RECEIPTS := ["materialization_receipt", "clear_receipt", "terminal_receipt", "effect_receipt", "completion_receipt"]
const EFFECT_KEYS := ["attitude", "momentum_delta", "outcome", "perfect_reasons", "progression_evaluated",
	"relationship_outcome", "relationship_state", "ruleset_id", "ruleset_status", "scene_id", "terminal_fact", "tone_delta"]

const SLOT_KEYS := ["first_attempt_id", "attempts"]
const HISTORY_KEYS := ["generation", "origin_branch_id", "entry_receipt", "progress_by_branch"]
const PROGRESS_KEYS := ["revision", "record", "materialization_receipt", "clear_receipt", "terminal_receipt", "effect_receipt", "completion_receipt"]

static func _flatten(run_id: String, slot_id: String, attempt_id: String, branch_id: String,
		history: Dictionary) -> Dictionary:
	var attempt: Dictionary = history.progress_by_branch[branch_id].duplicate()
	attempt.merge({"run_id": run_id, "slot_id": slot_id, "attempt_id": attempt_id, "branch_id": branch_id,
		"entry_receipt": history.entry_receipt, "generation": history.generation})
	return attempt

static func validate(ledger: Variant) -> Dictionary:
	if not ledger is Dictionary: return _fail(&"invalid_dating_ledger")
	for run_id: Variant in ledger:
		if not run_id is String or run_id.strip_edges().is_empty() or not ledger[run_id] is Dictionary:
			return _fail(&"invalid_dating_ledger")
		for slot_id: Variant in ledger[run_id]:
			var slot: Variant = ledger[run_id][slot_id]
			if not slot_id is String or not slot is Dictionary or not _keys(slot, SLOT_KEYS) \
					or not slot.first_attempt_id is String or not slot.attempts is Dictionary \
					or not slot.attempts.has(slot.first_attempt_id): return _fail(&"invalid_dating_ledger")
			var generations: Array = []
			for attempt_id: Variant in slot.attempts:
				var history: Variant = slot.attempts[attempt_id]
				if not attempt_id is String or attempt_id.is_empty() or not history is Dictionary \
						or not _keys(history, HISTORY_KEYS) or typeof(history.generation) != TYPE_INT \
						or history.generation < 1 or history.generation > slot.attempts.size() \
						or history.generation in generations or not history.origin_branch_id is String \
						or not history.entry_receipt is Dictionary or not history.progress_by_branch is Dictionary \
						or not history.progress_by_branch.has(history.origin_branch_id): return _fail(&"invalid_dating_ledger")
				generations.append(history.generation)
				if attempt_id == slot.first_attempt_id and history.generation != 1: return _fail(&"invalid_dating_ledger")
				for branch_id: Variant in history.progress_by_branch:
					var progress: Variant = history.progress_by_branch[branch_id]
					if not branch_id is String or branch_id.strip_edges().is_empty() or not progress is Dictionary \
							or not _keys(progress, PROGRESS_KEYS): return _fail(&"invalid_dating_ledger")
					var checked := validate_attempt(_flatten(run_id, slot_id, attempt_id, branch_id, history))
					if not checked.ok: return checked
					if progress.record.schema_version == 4 and slot.attempts.size() != 1: return _fail(&"scene_challenge_attempt_already_started")
	return {"ok": true, "code": &"ok"}

static func preserves(previous: Dictionary, candidate: Dictionary) -> bool:
	for run_id: String in previous:
		if not candidate.has(run_id): return false
		for slot_id: String in previous[run_id]:
			if not candidate[run_id].has(slot_id): return false
			var old_slot: Dictionary = previous[run_id][slot_id]
			var next_slot: Dictionary = candidate[run_id][slot_id]
			if old_slot.first_attempt_id != next_slot.first_attempt_id: return false
			for attempt_id: String in old_slot.attempts:
				if not next_slot.attempts.has(attempt_id): return false
				var before: Dictionary = old_slot.attempts[attempt_id]
				var after: Dictionary = next_slot.attempts[attempt_id]
				for key: String in ["generation", "origin_branch_id", "entry_receipt"]:
					if before[key] != after[key]: return false
				for branch_id: String in before.progress_by_branch:
					if not after.progress_by_branch.has(branch_id): return false
					if not _preserves_progress(before.progress_by_branch[branch_id], after.progress_by_branch[branch_id]): return false
	return true

static func _preserves_progress(before: Dictionary, after: Dictionary) -> bool:
	if before == after: return true
	if after.revision <= before.revision or PHASES.find(after.record.phase) < PHASES.find(before.record.phase) \
			or not ENVELOPE.advances(before.record, after.record) \
			or not _board_advances(before.record.board, after.record.board): return false
	for key: String in RECEIPTS:
		if before[key] != null and after[key] != before[key]: return false
	return true

static func validate_attempt(attempt: Dictionary) -> Dictionary:
	if not (_keys(attempt, ATTEMPT_KEYS) or _keys(attempt, ATTEMPT_KEYS + ["generation"])) or not attempt.record is Dictionary or not _valid_record(attempt.record):
		return _fail(&"invalid_dating_attempt")
	if attempt.has("generation") and (typeof(attempt.generation) != TYPE_INT or attempt.generation < 1):
		return _fail(&"invalid_dating_attempt")
	for key: String in ["run_id", "slot_id", "branch_id", "attempt_id"]:
		if not attempt[key] is String or attempt[key].strip_edges().is_empty(): return _fail(&"invalid_dating_attempt")
	var record: Dictionary = attempt.record
	if typeof(attempt.revision) != TYPE_INT or attempt.revision < 1 \
			or attempt.slot_id != semantic_slot(record.context) or attempt.attempt_id != record.spec.board_token \
			or attempt.entry_receipt != _entry(record): return _fail(&"invalid_dating_attempt")
	if record.schema_version == 4: return _validate_scene_attempt(attempt)
	var material: Variant = attempt.materialization_receipt
	if record.board == null:
		if material != null: return _fail(&"invalid_dating_materialization")
	else:
		var material_keys: Array = ["first_cell_index", "layout", "mine_dispositions", "shell"]
		if not material is Dictionary or not _keys(material, material_keys) \
				or typeof(material.first_cell_index) != TYPE_INT or material.layout != _layout(record.board) \
				or material.mine_dispositions != record.mine_dispositions: return _fail(&"invalid_dating_materialization")
		if material.shell != record.envelope.shell: return _fail(&"invalid_dating_materialization")
		var initial: Dictionary = REDUCER.first_reveal(material.layout, material.first_cell_index, material.shell)
		if not initial.ok: return _fail(&"invalid_dating_materialization")
		for cell: int in initial.value.board.revealed_indices:
			if not record.board.revealed_indices.has(cell): return _fail(&"invalid_dating_materialization")
		if record.board.actions.size() == material.shell.actions.size():
			var initial_board: Dictionary = initial.value.board
			initial_board.outcome = str(initial_board.outcome)
			if initial_board != record.board: return _fail(&"invalid_dating_materialization")
	var clear: Variant = {"outcome": record.outcome, "perfect_reasons": record.perfect_reasons} \
		if record.outcome in ["cleared", "perfect"] else null
	var terminal: Variant = {"outcome": record.outcome, "perfect_reasons": record.perfect_reasons,
		"relationship_outcome": record.relationship_outcome} if record.relationship_outcome != null \
		or (record.host == "canonical_pair" and record.outcome != null) else null
	if attempt.clear_receipt != clear or attempt.terminal_receipt != terminal: return _fail(&"invalid_dating_receipt")
	if attempt.effect_receipt != null:
		var effect: Variant = attempt.effect_receipt
		if terminal == null or not effect is Dictionary or not _keys(effect, ["receipt_id", "value"]) \
				or effect.receipt_id != str(attempt.attempt_id) + ":effect" or not effect.value is Dictionary \
				or not _valid_effect(effect.value, record, str(attempt.slot_id)):
			return _fail(&"invalid_dating_effect_receipt")
	if record.host == "canonical_solo" and record.phase in ["post_challenge", "completed"] \
			and attempt.effect_receipt == null: return _fail(&"dating_effect_receipt_required")
	if record.host == "canonical_solo" and record.phase in ["post_challenge", "completed"]:
		if not _keys(record.applied_result, ["receipt", "replayed"]) \
				or typeof(record.applied_result.replayed) != TYPE_BOOL \
				or record.applied_result.receipt != attempt.effect_receipt.value:
			return _fail(&"dating_effect_receipt_conflict")
	var completion: Variant = {"receipt_id": str(attempt.attempt_id) + ":complete", "outcome": record.outcome} \
		if record.phase == "completed" else null
	if attempt.completion_receipt != completion: return _fail(&"invalid_dating_receipt")
	return {"ok": true, "code": &"ok"}

static func _valid_effect(effect: Dictionary, record: Dictionary, slot_id: String) -> bool:
	if not (_keys(effect, EFFECT_KEYS) or _keys(effect, EFFECT_KEYS + ["promotion_applied"])) \
			or not CANONICAL.canonical_json(effect).ok \
			or not effect.terminal_fact is Dictionary \
			or not _keys(effect.terminal_fact, ["transaction_id", "outcome", "relationship_outcome", "perfect_reasons"]): return false
	if effect.has("promotion_applied") and typeof(effect.promotion_applied) != TYPE_BOOL: return false
	if typeof(effect.momentum_delta) != TYPE_INT or typeof(effect.tone_delta) != TYPE_INT \
			or typeof(effect.progression_evaluated) != TYPE_BOOL or effect.scene_id != slot_id: return false
	for key: String in ["attitude", "relationship_state", "ruleset_id", "ruleset_status"]:
		if not effect[key] is String or effect[key].is_empty(): return false
	for key: String in ["outcome", "relationship_outcome", "perfect_reasons"]:
		if effect[key] != record[key] or effect.terminal_fact[key] != record[key]: return false
	return effect.terminal_fact.transaction_id is String and not effect.terminal_fact.transaction_id.is_empty()

static func semantic_slot(context: Dictionary) -> String:
	if context.get("kind") == "scene_challenge":
		if not _keys(context, SCENE_CONTEXT_KEYS) or not _scene_json(context): return ""
		for key: String in ["scene_occurrence", "challenge_id", "playable_command_id"]:
			if not _id(context[key]): return ""
		if not _hash(context.registration_sha256): return ""
		var hashed: Dictionary = CANONICAL.canonical_sha256([context.scene_occurrence, context.challenge_id])
		return "scene.challenge." + str(hashed.value.sha256) if hashed.ok else ""
	if typeof(context.get("day")) != TYPE_INT or not context.get("participants") is Array: return ""
	var day: int = context.day
	if context.get("kind") == "solo" and context.participants.size() == 1:
		var friend: String = str(context.participants[0])
		if CALENDAR.is_solo_day(friend, day): return "dating.solo.%s.day%d" % [friend, day]
	if context.get("kind") in ["group", "twofriends_if_deferred"] \
			and context.participants == ["priscilla", "lavinia"] and CALENDAR.is_group_day(day):
		return "dating.pair.priscilla_lavinia.day%d" % day
	return ""

static func _entry(record: Dictionary) -> Dictionary:
	if record.schema_version == 4:
		return {"record_version": 4, "context": record.context, "host": record.host, "spec": record.spec}
	return {"spec": record.spec, "context": record.context, "host": record.host, "pair_form": record.pair_form,
		"record_version": 3, "prepared_layout": record.envelope.prepared_layout, "forced_cell": record.envelope.forced_cell}


static func _layout(board: Dictionary) -> Dictionary:
	return {"schema_version": 1, "width": board.width, "height": board.height,
		"mine_count": board.mine_count, "mine_indices": board.mine_indices}

static func _board_advances(before: Variant, after: Variant) -> bool:
	if before == null: return true
	if after == null or _layout(before) != _layout(after): return false
	if before.terminal: return before == after
	if after.actions.size() < before.actions.size(): return false
	if after.actions.slice(0, before.actions.size()) != before.actions: return false
	if after.actions.size() == before.actions.size(): return before == after
	for index: int in before.revealed_indices:
		if not after.revealed_indices.has(index): return false
	return true

static func validate_record(record: Dictionary) -> bool:
	return _valid_record(record)

static func _valid_record(record: Dictionary) -> bool:
	if record.get("schema_version") == 4: return _valid_scene_record(record)
	if not _keys(record, RECORD_KEYS) or typeof(record.schema_version) != TYPE_INT \
			or record.schema_version != 3 or record.phase not in PHASES \
			or not record.context is Dictionary or record.context.get("kind") == "scene_challenge" or semantic_slot(record.context).is_empty() \
			or not record.spec is Dictionary or not BOARD.check_spec(record.spec).ok \
			or not record.applied_result is Dictionary or not record.mine_dispositions is Array \
			or not record.perfect_reasons is Array: return false
	for key: String in ["completion_transaction_id", "command_sha256", "physical_token"]:
		if not record[key] is String or record[key].is_empty(): return false
	var token: Dictionary = CANONICAL.canonical_sha256(record.completion_transaction_id + "|" + record.command_sha256)
	if not token.ok or record.physical_token != "dating_challenge." + str(token.value.sha256): return false
	var host: String = "canonical_solo" if record.context.kind == "solo" else "canonical_pair"
	if record.host != host or record.spec.difficulty_id != host \
			or record.spec.board_kind != ("solo_challenge" if host == "canonical_solo" else "pair_challenge"): return false
	var dimensions: Dictionary = CATALOG.lookup(host).value
	if record.spec.width != dimensions.width or record.spec.height != dimensions.height \
			or record.spec.base_mine_count != dimensions.base_mine_count: return false
	if record.board != null and not record.board is Dictionary: return false
	if not ENVELOPE.validate(record): return false
	if host == "canonical_solo" and record.pair_form != "": return false
	if host == "canonical_pair" and record.pair_form not in ["ambiguous_sweet", "ambiguous_dark", "love_sweet", "love_dark"]: return false
	if record.board == null:
		return record.phase == "challenge" and record.outcome == null and record.relationship_outcome == null \
			and record.mine_dispositions.is_empty() and record.perfect_reasons.is_empty() and record.applied_result.is_empty()
	if not record.board is Dictionary or not BOARD.check_board(record.board).ok: return false
	var board: Dictionary = record.board
	if board.width != record.spec.width or board.height != record.spec.height \
			or board.mine_count < record.spec.base_mine_count or board.mine_count > record.spec.requested_mine_count: return false
	var dispositions: Array = RULES.dispositions(record.spec, board.mine_count) if host == "canonical_solo" else []
	if record.mine_dispositions != dispositions: return false
	if not board.terminal or record.phase == "challenge":
		return record.phase == "challenge" and record.outcome == null and record.relationship_outcome == null \
			and record.perfect_reasons.is_empty() and record.applied_result.is_empty()
	var reasons: Array = RULES.perfect_reasons(board)
	var outcome: String = "exploded" if str(board.outcome) == "exploded" else ("cleared" if reasons.is_empty() else "perfect")
	if record.outcome != outcome or record.perfect_reasons != reasons: return false
	if host == "canonical_pair":
		return record.phase in ["post_challenge", "completed"] and record.relationship_outcome == null \
			and record.applied_result == {"board_only": true}
	if record.phase == "cleared_awaiting_terminal_choice":
		return outcome == "cleared" and record.relationship_outcome == null and record.applied_result.is_empty()
	if outcome == "exploded":
		if record.relationship_outcome != dispositions[board.mine_indices.find(board.exploded_index)]: return false
	elif outcome == "perfect":
		if record.relationship_outcome != "foresight": return false
	elif record.relationship_outcome not in ["dark", "loved"]: return false
	if record.phase == "settlement_retry": return record.applied_result.is_empty()
	return record.phase in ["post_challenge", "completed"] and not record.applied_result.is_empty()

static func _keys(value: Dictionary, expected: Array) -> bool:
	return value.size() == expected.size() and value.has_all(expected)

static func _fail(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "message": "Dating attempt commitment is invalid or would change history"}

static func _valid_scene_record(record: Dictionary) -> bool:
	if not _keys(record, SCENE_RECORD_KEYS) or not _scene_json(record) \
			or typeof(record.schema_version) != TYPE_INT or record.schema_version != 4 \
			or not record.context is Dictionary or record.context.get("kind") != "scene_challenge" \
			or semantic_slot(record.context).is_empty() or record.host != "scene_challenge" \
			or not record.spec is Dictionary or not BOARD.check_spec(record.spec).ok \
			or record.applied_result != {} or record.state not in ["in_progress", "lost", "won"]: return false
	if not _id(record.completion_transaction_id) or not _hash(record.command_sha256) or not _id(record.physical_token): return false
	var token: Dictionary = CANONICAL.canonical_sha256(record.completion_transaction_id + "|" + record.command_sha256)
	if not token.ok or record.physical_token != "dating_challenge." + str(token.value.sha256): return false
	var board_host: String = {"solo_challenge": "canonical_solo", "pair_challenge": "canonical_pair"}.get(record.spec.board_kind, "")
	var geometry: Dictionary = CATALOG.lookup(board_host)
	var dimensions := {"width": record.spec.width, "height": record.spec.height, "base_mine_count": record.spec.base_mine_count}
	var beginner: Dictionary = CATALOG.lookup("desktop_app", "beginner")
	if not geometry.ok or record.spec.difficulty_id != board_host \
			or (dimensions != geometry.value and dimensions != beginner.value): return false
	if not ENVELOPE.validate(record): return false
	if record.board == null:
		return record.phase in ["preparing", "ready"] and record.state == "in_progress"
	var board: Dictionary = record.board
	if board.width != record.spec.width or board.height != record.spec.height \
			or board.mine_count < record.spec.base_mine_count or board.mine_count > record.spec.requested_mine_count: return false
	if not board.terminal: return record.phase == "active" and record.state == "in_progress"
	return record.phase == "terminal" and record.state == ("lost" if str(board.outcome) == "exploded" else "won")

static func _scene_terminal(record: Dictionary) -> Variant:
	if record.state == "in_progress": return null
	return {"state": record.state, "outcome": str(record.board.outcome),
		"perfect_reasons": RULES.perfect_reasons(record.board)}

static func _validate_scene_attempt(attempt: Dictionary) -> Dictionary:
	if not _scene_json(attempt): return _fail(&"invalid_dating_attempt")
	var record: Dictionary = attempt.record
	var terminal: Variant = _scene_terminal(record)
	if attempt.terminal_receipt != terminal or attempt.clear_receipt != (terminal if record.state == "won" else null) \
			or attempt.effect_receipt != null or attempt.completion_receipt != null: return _fail(&"invalid_dating_receipt")
	var material: Variant = attempt.materialization_receipt
	if record.board == null:
		return {"ok": true, "code": &"ok"} if material == null else _fail(&"invalid_dating_materialization")
	if not material is Dictionary or not _keys(material, ["first_cell_index", "layout", "shell"]) \
			or typeof(material.first_cell_index) != TYPE_INT or material.layout != _layout(record.board) \
			or material.shell != record.envelope.shell: return _fail(&"invalid_dating_materialization")
	if record.envelope.forced_cell >= 0 and material.first_cell_index != record.envelope.forced_cell:
		return _fail(&"invalid_dating_materialization")
	var initial: Dictionary = REDUCER.first_reveal(material.layout, material.first_cell_index, material.shell)
	if not initial.ok: return _fail(&"invalid_dating_materialization")
	for cell: int in initial.value.board.revealed_indices:
		if cell not in record.board.revealed_indices: return _fail(&"invalid_dating_materialization")
	if record.board.actions.size() == material.shell.actions.size():
		var plain: Dictionary = ENVELOPE.plain_frontier(initial.value.board)
		if not plain.ok or plain.value != record.board: return _fail(&"invalid_dating_materialization")
	return {"ok": true, "code": &"ok"}

static func _id(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func _hash(value: Variant) -> bool:
	if not value is String or value.length() != 64: return false
	for character: String in value:
		if character not in "0123456789abcdef": return false
	return true

static func _scene_json(value: Variant) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if not key is String or not _scene_json(value[key]): return false
	elif value is Array:
		for child: Variant in value:
			if not _scene_json(child): return false
	elif typeof(value) not in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING]: return false
	return true
