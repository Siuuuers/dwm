extends "res://scripts/application/minesweeper/GameStateDesktopBoardPort.gd"

const _READ_ONLY := preload("res://scripts/domain/ReadOnlyData.gd")
var _starts_today: Dictionary = {}


func _next_app_round_ordinal(causal_day_instance: String) -> int:
	if _desktop_identity_context is Callable:
		return int(_game_state.minesweeper_app_rounds_finished_today) + 1
	return int(_starts_today.get(causal_day_instance, 0)) + 1


func capture_base_snapshot_input() -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	return {"ok": true, "code": &"ok", "value": {"snapshot_input": _game_state.capture_run_snapshot_input()}, "receipt": {}}


func prepare_first_reveal(board_candidate: Dictionary, transaction_id: String,
		transaction_issuer_receipt: Dictionary, expected_checkpoint_id: String) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	var captured := capture()
	if not captured.get("ok", false):
		return captured
	var facts: Dictionary = captured["value"]
	if not bool(facts["eligible"]):
		return _fail(&"insufficient_capacity", "no eligible ordinal or capacity remains", {})
	var rounds_left: int = int(facts["rounds_left"])
	var causal_day_instance: String = str(facts["causal_day_instance"])
	var run_candidate := {
		"transaction_id": transaction_id, "rounds_left": rounds_left - 1,
		"starts_today": facts.backup.starts_today,
	}
	(run_candidate["starts_today"] as Dictionary)[causal_day_instance] = \
		int((run_candidate["starts_today"] as Dictionary).get(causal_day_instance, 0)) + 1
	if _game_state.has_method("scene_round_completion_active") and _game_state.scene_round_completion_active():
		return {"ok": true, "code": &"ok", "value": {
			"run_candidate": run_candidate,
			"snapshot_input": {"transaction_id": transaction_id, "run_id": str(facts.run_id)},
		}, "receipt": {}}
	var board: Dictionary = board_candidate["board"]
	var layout_view := {
		"schema_version": 1, "width": board["width"], "height": board["height"],
		"mine_indices": board["mine_indices"], "mine_count": board["mine_count"],
	}
	var layout_sha256: String = JSON.stringify(layout_view).sha256_text()
	var derived: Dictionary = _identity_issuer.call(&"derive_child", {
		"child_kind": "board_start", "ordinal": 0,
		"parent_receipt_id": str(transaction_issuer_receipt.get("receipt_id", "")),
		"source_ids": [transaction_id],
	})
	if not derived.get("ok", false):
		return derived
	var derived_value: Dictionary = derived["value"]
	var receipt := {
		"receipt_id": str(derived_value["child_id"]),
		"receipt_provenance": derived_value["provenance"],
		"transaction_id": transaction_id, "transaction_issuer_receipt": transaction_issuer_receipt.duplicate(),
		"identity": board_candidate["identity"].duplicate(),
		"difficulty_id": str(board_candidate["difficulty_id"]), "first_cell": int(board_candidate["cell_index"]),
		"board_revision": int(board["revision"]), "rounds_before": rounds_left, "rounds_after": rounds_left - 1,
		"layout_sha256": layout_sha256,
		"proof_sha256": board_candidate.get("proof_sha256", null), "checkpoint_id": expected_checkpoint_id,
	}
	_READ_ONLY.freeze(receipt)
	return {"ok": true, "code": &"ok", "value": {
		"run_candidate": run_candidate, "receipt": receipt,
		"snapshot_input": {"transaction_id": transaction_id, "run_id": str(facts["run_id"])},
		"publication": {"transaction_id": transaction_id, "receipt": receipt},
	}, "receipt": {}}


func prepare_first_reveal_consequence(board_candidate: Dictionary, transaction_id: String,
		transaction_issuer_receipt: Dictionary, expected_checkpoint_id: String) -> Dictionary:
	var base := prepare_first_reveal(board_candidate, transaction_id, transaction_issuer_receipt, expected_checkpoint_id)
	if not base.get("ok", false):
		return base
	var base_value: Dictionary = base["value"]
	var expected_run_revision := 0
	var value := {
		"game_state_candidate": base_value["run_candidate"],
		"consequence_candidate": {"expected_run_revision": expected_run_revision},
	}
	for key: String in ["receipt", "publication"]:
		if base_value.has(key): value[key] = base_value[key]
	return {"ok": true, "code": &"ok", "value": value, "receipt": {}}


func validate_first_reveal_candidates(game_state_candidate: Dictionary,
		board_candidate: Dictionary, consequence_candidate: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	if typeof(game_state_candidate.get("transaction_id")) != TYPE_STRING \
			or str(game_state_candidate["transaction_id"]).strip_edges().is_empty():
		return _fail(&"invalid_first_reveal_candidates", "game_state_candidate.transaction_id is required", {})
	if typeof(board_candidate.get("transaction_id")) != TYPE_STRING \
			or str(board_candidate["transaction_id"]) != str(game_state_candidate["transaction_id"]):
		return _fail(&"first_reveal_candidate_transaction_mismatch",
			"board_candidate.transaction_id must match game_state_candidate", {})
	if str(board_candidate.get("kind", "")) != "first_reveal":
		return _fail(&"invalid_first_reveal_candidates", "board_candidate must be a first_reveal candidate", {})
	if typeof(board_candidate.get("board_after")) != TYPE_DICTIONARY:
		return _fail(&"invalid_first_reveal_candidates", "board_candidate.board_after is required", {})
	if typeof(consequence_candidate.get("expected_run_revision")) != TYPE_INT:
		return _fail(&"invalid_first_reveal_candidates", "consequence_candidate.expected_run_revision is required", {})
	return {"ok": true, "code": &"ok", "value": {"valid": true}, "receipt": {}}


func prepare_board_only(board_candidate: Dictionary, transaction_id: String,
		_transaction_issuer_receipt: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	if typeof(board_candidate) != TYPE_DICTIONARY:
		return _fail(&"invalid_board_candidate", "", {})
	return {"ok": true, "code": &"ok",
		"value": {"run_candidate": {"transaction_id": transaction_id, "board_only": true}}, "receipt": {}}


func commit(candidate: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	if candidate.has("motivation") or candidate.has("health"):
		return _fail(&"retired_stat_candidate", "retired stat mutation is not admitted", {})
	if candidate.has("selected_difficulty"):
		var selected := _BOARD_CATALOG.lookup("desktop_app", str(candidate.selected_difficulty))
		if not selected.ok: return selected
		adopt_selected_difficulty(str(candidate.selected_difficulty))
	if not candidate.get("board_only", false):
		adopt_first_reveal_charge(candidate)
	return {"ok": true, "code": &"ok", "value": {"committed": true}, "receipt": {}}


func adopt_first_reveal_charge(candidate: Dictionary) -> void:
	if candidate.has("rounds_left"):
		_game_state.minesweeper_rounds_left = int(candidate["rounds_left"])
	if candidate.has("starts_today"):
		_starts_today = (candidate["starts_today"] as Dictionary).duplicate()


func rollback(backup: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	if backup.has("motivation") or backup.has("health"):
		return _fail(&"retired_stat_candidate", "retired stat backup is not admitted", {})
	_game_state.minesweeper_rounds_left = int(backup["rounds_left"])
	_starts_today = (backup["starts_today"] as Dictionary).duplicate()
	return {"ok": true, "code": &"ok", "value": {"restored": true}, "receipt": {}}


func publish(_publication: Dictionary) -> Dictionary:
	var ready := _require_configured()
	if not ready.get("ok", false):
		return ready
	return {"ok": true, "code": &"ok", "value": {"published": true}, "receipt": {}}


func capture() -> Dictionary:
	var captured := super.capture()
	if captured.ok:
		captured.value.backup = {"rounds_left": captured.value.rounds_left, "starts_today": _starts_today.duplicate()}
	return captured
