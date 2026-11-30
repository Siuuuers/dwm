extends GutTest

const GAME_STATE := preload("res://autoload/GameState.gd")


func _owner() -> Node:
	var owner: Node = add_child_autofree(GAME_STATE.new())
	owner.reset_game()
	return owner


func _issuer_receipt() -> Dictionary:
	return {"receipt_id": "issuer_receipt.provisional-rules", "purpose": "causal_day_instance",
		"namespace": "fixture", "counter": 1, "token": "causal-provisional", "numeric_value": null}


func test_new_run_preparation_defers_pair_draw_until_first_counted_encounter() -> void:
	var owner := _owner()
	var witnessed: Array[String] = ["ambiguous_sweet", "ambiguous_dark", "love_sweet"]
	var prepared: Dictionary = owner.prepare_new_run_snapshot_input(
		"run-provisional-pair", "branch-provisional", 0, "causal-provisional",
		_issuer_receipt(), false, witnessed)

	assert_true(prepared.get("ok", false), str(prepared))
	var pair: Dictionary = prepared.value.snapshot_input.gameplay.inter_friend_route_state.priscilla_lavinia
	assert_false(pair.has("frozen_form"))
	assert_false(pair.has("pair_deck_draw"))
	assert_eq(pair.date_count, 0)
	assert_eq(witnessed, ["ambiguous_sweet", "ambiguous_dark", "love_sweet"])
