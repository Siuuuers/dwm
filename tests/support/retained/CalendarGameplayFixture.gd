extends RefCounted
## Calendar-world fields for retained condition, effect and Shop diagnostics.

const GAME := preload("res://autoload/GameState.gd")

const _SAVE_WHITELIST := [
	"contact_message_unlocks", "contact_choice_state", "date_unlocks", "post_ending_queue",
	"missed_invitations",
	"day", "money", "coins", "stats", "friends", "affection", "friend_attitude",
	"dating_route_state", "inter_friend_affection", "inter_friend_route_state",
	"missed_group_date_counts", "daily_opened_contacts",
	"daily_group_invitation_generated", "daily_group_invitation_pair",
	"inventory", "chat_state", "shop_purchase_counts", 	"minesweeper_round_floor", "minesweeper_rng_seed",
	"minesweeper_rounds_left", "minesweeper_app_rounds_finished_today", "minesweeper_selected_difficulty",
	"minesweeper_money_earned_today", "minesweeper_task_rewards_claimed", "penalty_points_today",
	"penalty_points_total", "condition_effects_today", "condition_streak_days", "last_condition_day",
	"pending_hospital", "condition_resolved_day", "pending_date_friend_id",
	"pending_date_entries", "pending_date_entry_index",
	"pending_group_date_friend_ids", "pending_group_date_inviter_id",
	"pending_date_advance_day_after_finish", "story_flags",
	"route_context",
	"hospital_skipped_sylvia_solo_count",
]

const _TYPED_STRING_ARRAY_KEYS := [
	"daily_group_invitation_pair", "condition_effects_today",
	"pending_group_date_friend_ids",
]

static func capture(game: Node) -> Dictionary:
	var out: Dictionary = {}
	for key in _SAVE_WHITELIST:
		var v = game.get(key)
		if v == null:
			continue
		if v is Dictionary or v is Array:
			out[key] = v.duplicate()
		else:
			out[key] = v
	return out


static func apply(game: Node, data: Dictionary, publish: bool = true) -> Dictionary:
	for key in _SAVE_WHITELIST:
		if not data.has(key):
			continue
		var v = data[key]
		if v == null:
			continue
		if key == "day":
			if publish and not game._run_lifecycle.is_scene_run(): game._run_lifecycle._day = clampi(int(v), 1, 7)
		elif key == "minesweeper_round_floor":
			game.minesweeper_round_floor = clampi(int(v), GAME.MINESWEEPER_ROUND_FLOOR_MIN, GAME.MINESWEEPER_ROUND_FLOOR_MAX)
		elif key == "minesweeper_rounds_left":
			game.minesweeper_rounds_left = clampi(int(v), -3, GAME.MINESWEEPER_ROUND_CAP)
		elif key in _TYPED_STRING_ARRAY_KEYS:
			var typed: Array[String] = []
			if v is Array:
				for item in v:
					typed.append(str(item))
			game.set(key, typed)
		elif v is Dictionary or v is Array:
			game.set(key, v.duplicate())
		else:
			game.set(key, v)
	if publish: game.emit_signal("save_relevant_state_changed")
	return {"ok": true}
