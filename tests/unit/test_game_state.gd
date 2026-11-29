extends "res://addons/gut/test.gd"
# GameState unit tests (prompt_docs/requirements/verification.md).

const PERMANENT_PROFILE_KEYS := ["settings", "audio_state", "seen_endings"]
const IDENTITY_ISSUER := preload("res://scripts/application/desktop/DesktopIdentityNonceIssuer.gd")
const FAKE_ISSUER_ROOT := preload("res://tests/support/FakeDesktopIssuerRootStore.gd")

const GAME_STATE_SCRIPT := preload("res://autoload/GameState.gd")
@onready var GameState: GAME_STATE_SCRIPT = get_node("/root/GameState")
var _identity_issuer: RefCounted
var _commands: Dictionary

func before_each() -> void:
	GameState.reset_game()
	GameState.set("_identity_issuer", null)
	_identity_issuer = IDENTITY_ISSUER.new()
	assert_true(_identity_issuer.configure(
		FAKE_ISSUER_ROOT.new("55".repeat(32), 1)).get("ok", false))
	assert_true(GameState.configure_identity_issuer(_identity_issuer).get("ok", false))
	_commands = {}


func _command(label: String) -> Dictionary:
	if not _commands.has(label):
		var issued: Dictionary = _identity_issuer.issue(&"transaction_id")
		assert_true(issued.get("ok", false), str(issued))
		_commands[label] = {
			"id": str(issued.get("value", {}).get("token", "")),
			"receipt": issued.get("value", {}).get("issuer_receipt", {}).duplicate(true),
		}
	return (_commands[label] as Dictionary).duplicate(true)


func _open_contact(friend_id: String, label: String) -> Dictionary:
	var command := _command(label)
	return GameState.open_contact(friend_id, command["id"], command["receipt"])


func _reply_invitation(friend_id: String, label: String) -> Dictionary:
	var command := _command(label)
	return GameState.reply_invitation(friend_id, command["id"], command["receipt"])


func _module_open(state: Dictionary, friend_id: String, day: int,
		label: String) -> Dictionary:
	var mod: Script = load("res://scripts/domain/contact/ContactInvitationState.gd")
	var command := _command(label)
	var action_id := "solo:%s:day%d" % [friend_id, day]
	var loaded: Dictionary = load("res://scripts/domain/schedule/ScheduleActionRegistry.gd").load_current()
	var record: Dictionary = loaded["value"]["registry"].find_record(action_id)["value"]["record"]
	return mod.prepare_open_contact(state, friend_id, day, command["id"], command["receipt"],
		_identity_issuer, record)


func test_reset_game_initial_values() -> void:
	assert_eq(GameState.day, 1)
	assert_eq(GameState.money, 0)
	assert_eq(GameState.coins, 0)
	assert_eq(GameState.penalty_points_today, 0)
	assert_eq(GameState.get_stat("pressure"), 3)
	assert_eq(GameState.get_stat("health"), 6)
	assert_eq(GameState.get_stat("motivation"), 7)


func test_run_serializer_excludes_permanent_profile_keys() -> void:
	var run_save: Dictionary = GameState.to_save_dict()
	for key: String in PERMANENT_PROFILE_KEYS:
		assert_false(run_save.has(key), "run serializer still owns %s" % key)


func test_reset_game_does_not_change_profile() -> void:
	var profile := get_tree().root.get_node_or_null("ProfileManager")
	assert_not_null(profile)
	if profile == null:
		return
	var before: Dictionary = profile.get_profile_snapshot()
	GameState.reset_game()
	assert_eq(profile.get_profile_snapshot(), before)


func test_change_stat_clamps() -> void:
	GameState.change_stat("pressure", 100)
	assert_eq(GameState.get_stat("pressure"), 12, "pressure clamps to 12")
	GameState.change_stat("pressure", -100)
	assert_eq(GameState.get_stat("pressure"), 0, "pressure clamps to 0")
	GameState.change_stat("health", -100)
	assert_eq(GameState.get_stat("health"), -2, "health clamps to -2")
	GameState.change_stat("motivation", 100)
	assert_eq(GameState.get_stat("motivation"), 7, "motivation clamps to 7")


func test_display_conversions() -> void:
	GameState.change_stat("pressure", 100)
	assert_eq(GameState.get_stat_display_value("pressure"), 9, "pressure display clamps 0..9")
	GameState.set_stat("health", -2)
	assert_eq(GameState.get_stat_display_value("health"), 0, "negative health displays 0")


func test_money_overdraft_rules() -> void:
	assert_true(GameState.change_money(-100), "spend from 0 clamps to -30")
	assert_eq(GameState.money, -30, "money floor -30")
	assert_false(GameState.can_spend_money(1), "cannot spend while negative")
	GameState.change_money(50)
	assert_eq(GameState.money, 20)


func test_coin_spending_blocks_when_insufficient() -> void:
	assert_false(GameState.can_spend_coins(1), "no coins to spend")
	GameState.change_coins(3)
	assert_true(GameState.try_spend_coins(2))
	assert_eq(GameState.coins, 1)
	assert_false(GameState.try_spend_coins(5), "cannot overspend coins")



func test_advance_day_resets_and_ends() -> void:
	GameState.change_stat("motivation", -3)
	GameState._lifecycle_set_playing_day(3)
	var inventory := GameState.inventory
	assert_true(GameState.advance_day_or_end(), "advance mid-week returns true")
	assert_eq(GameState.day, 4)
	assert_true(is_same(GameState.inventory, inventory), "day reset leaves inventory in place")
	assert_eq(GameState.get_stat("motivation"), 7, "motivation resets on new day")
	assert_eq(GameState.minesweeper_rounds_left, 2, "rounds reset on new day")
	GameState._lifecycle_set_playing_day(7)
	assert_false(GameState.advance_day_or_end(), "advance after day 7 returns false")
	assert_eq(GameState.day, 7, "Day 7 is terminal; no Day 8 exists")
	assert_eq(GameState._run_lifecycle.get_state(), &"PLAYING", "the authored passage owns completion")


# ---- Minesweeper round-floor ----
func test_round_floor_defaults() -> void:
	assert_eq(GameState.minesweeper_round_floor, 0)
	assert_eq(GameState.minesweeper_rounds_left, 2)
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 2)
	assert_eq(GameState.get_minesweeper_display_rounds_max(), 2)
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 2)


func test_two_app_rounds_without_supportz() -> void:
	assert_true(GameState.can_start_minesweeper_app_round())
	GameState.start_minesweeper_app_round("beginner")
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 1)
	GameState.finish_minesweeper_app_round({"context": "app", "difficulty": "beginner", "outcome": "cleared"})
	GameState.start_minesweeper_app_round("beginner")
	assert_eq(GameState.get_minesweeper_display_rounds_left(), 0)
	GameState.finish_minesweeper_app_round({"context": "app", "difficulty": "beginner", "outcome": "cleared"})
	assert_false(GameState.can_start_minesweeper_app_round(), "cannot start a third without Supportz")


func test_one_supportz_gives_three_rounds() -> void:
	GameState.change_minesweeper_round_floor(-1)
	assert_eq(GameState.minesweeper_round_floor, -1)
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 3)
	assert_eq(GameState.get_minesweeper_display_rounds_max(), 2, "denominator unchanged")


func test_three_supportz_caps_floor() -> void:
	for i in range(5):
		GameState.change_minesweeper_round_floor(-1)
	assert_eq(GameState.minesweeper_round_floor, -3, "floor never below -3")
	assert_eq(GameState.get_minesweeper_total_playable_rounds(), 5)


# ---- Conditions ----
func test_hospital_recovery() -> void:
	GameState.set_stat("health", -2)
	GameState.set_stat("pressure", 12)
	GameState.pending_hospital = true
	GameState.apply_hospital_recovery_and_advance_day()
	assert_eq(GameState.get_stat("health"), 6)
	assert_eq(GameState.get_stat("pressure"), 3)
	assert_false(GameState.pending_hospital)


# ---- Save whitelist ----
func test_save_dict_is_json_safe() -> void:
	var d := GameState.to_save_dict()
	assert_true(d is Dictionary)
	var json := JSON.stringify(d)
	assert_true(json.length() > 0, "save dict stringifies as JSON")
	var reparsed := JSON.new()
	assert_eq(reparsed.parse(json), OK, "save dict round-trips through JSON")


func test_apply_save_dict_preserves_state() -> void:
	GameState.change_money(45)
	GameState.change_minesweeper_round_floor(-2)
	var d := GameState.to_save_dict()
	GameState.reset_game()
	GameState.apply_save_dict(d)
	assert_eq(GameState.money, 45)
	assert_eq(GameState.minesweeper_round_floor, -2)


# ---- minesweeper_rng_seed persistence (CONTRACTS §2 / §6) ----
func test_save_whitelist_includes_rng_seed() -> void:
	GameState.reset_game()
	var d := GameState.to_save_dict()
	assert_true(d.has("minesweeper_rng_seed"), "rng_seed is in the save whitelist")


func test_rng_seed_round_trips_through_save() -> void:
	GameState.reset_game()
	GameState.minesweeper_rng_seed = 123456789
	var d := GameState.to_save_dict()
	GameState.reset_game()
	GameState.apply_save_dict(d)
	assert_eq(GameState.minesweeper_rng_seed, 123456789, "seed persists across save/load")


## Seeds the owner's canonical committed aggregate directly, exactly as these scenarios previously
## seeded the legacy Schedule array (Plan 01 Task 5, dwm-p2r.13). The identifiers are placeholders
## but the aggregate is FULLY schema-valid, receipt binding and child provenance included, because
## restore/rollback now revalidate it before mutating anything. Suites that need authenticated
## issuer ancestry build real committed state through GameStateScheduleCommitPort instead.
func _seed_committed_solo(friend_id: String, seed_day: int) -> void:
	var fingerprint := "0".repeat(64)
	var transaction_id := "seed-transaction"
	var entry_id := "seed-entry-0"
	var receipt_id := "seed-receipt"
	var root_receipt_id := "seed-root-receipt"
	GameState._committed_schedule = {
		"schema_version": 1,
		"day": seed_day,
		"registry_fingerprint": fingerprint,
		"entries": [{
			"action_id": "solo:%s:day%d" % [friend_id, seed_day],
			"action_kind": "solo",
			"commit_transaction_id": transaction_id,
			"day": seed_day,
			"participants": [friend_id],
			"schedule_entry_id": entry_id,
			"schedule_entry_provenance": {
				"child_id": entry_id,
				"child_kind": "schedule_entry",
				"ordinal": 0,
				"parent_receipt_id": receipt_id,
				"schema_version": 1,
				"source_ids": ["seed-source"],
			},
			"slot_index": 0,
			"source_receipt_id": null,
			"state": "committed",
		}],
		"commit_receipt": {
			"causal_day_instance": "seed-causal-day",
			"day": seed_day,
			"motivation_charged": 1,
			"receipt_id": receipt_id,
			"receipt_provenance": {
				"child_id": receipt_id,
				"child_kind": "schedule_commit",
				"ordinal": 0,
				"parent_receipt_id": root_receipt_id,
				"schema_version": 1,
				"source_ids": ["seed-source"],
			},
			"registry_fingerprint": fingerprint,
			"schedule_entry_ids": [entry_id],
			"source_receipt_ids": [null],
			"transaction_id": transaction_id,
			"transaction_issuer_receipt": {
				"counter": 0,
				"namespace": "seed-namespace",
				"numeric_value": null,
				"purpose": "transaction_id",
				"receipt_id": root_receipt_id,
				"token": transaction_id,
			},
			"view_fingerprint": "seed-view",
		},
	}


func test_hospital_recovery_counts_sylvia_solo() -> void:
	GameState.set_stat("health", -2)
	GameState.set_stat("pressure", 12)
	# Real hospital route: the Sylvia solo is a COMMITTED entry (dates are skipped, never queued
	# into pending_date_entries). The counter MUST read the schedule before it is reset.
	_seed_committed_solo("sylvia", GameState.day)
	GameState.pending_hospital = true
	GameState.apply_hospital_recovery_and_advance_day()
	assert_eq(GameState.hospital_skipped_sylvia_solo_count, 1, "one skipped Sylvia solo counted")


# ---- dwm-p2r.6 facade: contacts state-home + read delegation ----
const _CONTACTS_MODULE := "res://scripts/domain/contact/ContactInvitationState.gd"

func test_contacts_bag_resets_to_stateless_defaults() -> void:
	GameState.reset_game()
	assert_eq(int(GameState.contacts["next_sequence"]), 1)
	assert_eq((GameState.contacts["messages"]["priscilla"] as Array).size(), 0)
	assert_eq(str(GameState.contacts["group_action"]["state"]), "INACTIVE")
	assert_eq(GameState.contacts["schedule_source_receipts"], {})
	assert_eq(GameState.contacts["sylvia_hospital_witness_receipts"], {})


func test_identity_issuer_configuration_is_exact_and_replacement_fails() -> void:
	var replay: Dictionary = GameState.configure_identity_issuer(_identity_issuer)
	assert_true(replay.get("ok", false), str(replay))
	assert_true(replay["value"]["already_configured"])
	assert_eq(replay["value"]["issuer_instance_id"], _identity_issuer.get_instance_id())
	var other: RefCounted = IDENTITY_ISSUER.new()
	assert_true(other.configure(FAKE_ISSUER_ROOT.new("66".repeat(32), 1)).get("ok", false))
	assert_false(GameState.configure_identity_issuer(other).get("ok", true))
	assert_same(GameState.get("_identity_issuer"), _identity_issuer)


func test_contact_commit_signals_emit_once_only_on_first_success() -> void:
	GameState.finish_minesweeper_app_round({"context": "app"})
	watch_signals(GameState)
	var first: Dictionary = _open_contact("priscilla", "signal-open")
	assert_true(first.get("ok", false), str(first))
	var replay: Dictionary = _open_contact("priscilla", "signal-open")
	assert_true(replay.get("ok", false), str(replay))
	assert_signal_emit_count(GameState, "contact_open_committed", 1)
	var forged := _command("forged-signal")
	forged["receipt"]["token"] = "transaction_id.forged"
	assert_false(GameState.open_contact(
		"priscilla", forged["id"], forged["receipt"]).get("ok", true))
	assert_signal_emit_count(GameState, "contact_open_committed", 1)

func test_contact_proof_and_tampered_replay_failures_preserve_contacts_schedule_and_signals() -> void:
	GameState.finish_minesweeper_app_round({"context": "app"})
	watch_signals(GameState)
	var pristine_contacts: Dictionary = GameState.contacts.duplicate(true)
	var pristine_schedule: Dictionary = GameState.capture_run_snapshot_input()["committed_schedule"]
	var command := _command("failure-preservation")
	var id_only: Dictionary = GameState.open_contact("priscilla", command["id"], {})
	assert_false(id_only.get("ok", true))
	var wrong: Dictionary = _identity_issuer.issue(&"receipt_id")
	assert_true(wrong.get("ok", false), str(wrong))
	var wrong_purpose: Dictionary = GameState.open_contact(
		"priscilla", wrong["value"]["token"], wrong["value"]["issuer_receipt"])
	assert_false(wrong_purpose.get("ok", true))
	var other := _command("failure-preservation-other")
	var mismatch: Dictionary = GameState.open_contact(
		"priscilla", command["id"], other["receipt"])
	assert_false(mismatch.get("ok", true))
	assert_eq(GameState.contacts, pristine_contacts, "proof failures preserve Contacts byte-for-byte")
	assert_eq(GameState.capture_run_snapshot_input()["committed_schedule"],
		pristine_schedule, "proof failures never commit Schedule")
	assert_signal_emit_count(GameState, "contact_open_committed", 0)

	var accepted: Dictionary = GameState.open_contact(
		"priscilla", command["id"], command["receipt"])
	assert_true(accepted.get("ok", false), str(accepted))
	assert_signal_emit_count(GameState, "contact_open_committed", 1)
	GameState.contacts["transaction_receipts"][command["id"]]["action_id"] = "solo:sylvia:day1"
	var tampered_contacts: Dictionary = GameState.contacts.duplicate(true)
	var schedule_before_replay: Dictionary = GameState.capture_run_snapshot_input()["committed_schedule"]
	var rejected_replay: Dictionary = GameState.open_contact(
		"priscilla", command["id"], command["receipt"])
	assert_false(rejected_replay.get("ok", true),
		"a linked source cannot replay through a changed stored operation")
	assert_eq(GameState.contacts, tampered_contacts, "tampered replay rejection preserves Contacts")
	assert_eq(GameState.capture_run_snapshot_input()["committed_schedule"],
		schedule_before_replay, "tampered replay cannot commit Schedule")
	assert_signal_emit_count(GameState, "contact_open_committed", 1)

func test_group_reply_tampered_replay_preserves_contacts_schedule_and_signal_count() -> void:
	GameState._lifecycle_set_playing_day(2)
	for _index: int in range(3):
		GameState.finish_minesweeper_app_round({"context": "app"})
	assert_true(_open_contact("priscilla", "group-replay-open").get("ok", false))
	watch_signals(GameState)
	var command := _command("group-replay-reply")
	var accepted: Dictionary = GameState.reply_invitation(
		"lavinia", command["id"], command["receipt"])
	assert_true(accepted.get("ok", false), str(accepted))
	assert_signal_emit_count(GameState, "invitation_reply_committed", 1)
	GameState.contacts["transaction_receipts"][command["id"]]["action_id"] = \
		"group:priscilla_lavinia:day6"
	var contacts_before: Dictionary = GameState.contacts.duplicate(true)
	var schedule_before: Dictionary = GameState.capture_run_snapshot_input()["committed_schedule"]
	var replayed: Dictionary = GameState.reply_invitation(
		"lavinia", command["id"], command["receipt"])
	assert_false(replayed.get("ok", true), "tampered group replay fails closed")
	assert_eq(GameState.contacts, contacts_before)
	assert_eq(GameState.capture_run_snapshot_input()["committed_schedule"], schedule_before)
	assert_signal_emit_count(GameState, "invitation_reply_committed", 1)

func test_get_contact_view_delegates_to_module() -> void:
	GameState.reset_game()
	var mod: Script = load(_CONTACTS_MODULE)
	GameState.contacts = mod.prepare_offer_solo(GameState.contacts, "priscilla", 1, "m1", "tx1")["value"]["candidate"]
	GameState.contacts = _module_open(GameState.contacts, "priscilla", 1, "tx2")["value"]["candidate"]
	var view: Dictionary = GameState.get_contact_view("priscilla", 1)
	assert_eq((view["messages"] as Array).size(), 1, "the opened solo offer is visible in the contact view")

func test_contacts_survive_capture_and_rollback() -> void:
	GameState.reset_game()
	var mod: Script = load(_CONTACTS_MODULE)
	GameState.contacts = mod.prepare_offer_solo(GameState.contacts, "priscilla", 1, "m1", "tx1")["value"]["candidate"]
	var backup: Dictionary = GameState.capture_restore_state()["value"]["backup"]
	GameState.contacts = mod.make_defaults()
	GameState.rollback_restore_silent(backup)
	assert_eq((GameState.contacts["messages"]["priscilla"] as Array).size(), 1, "rollback restores the contacts section")

func test_contacts_restored_from_run_snapshot() -> void:
	GameState.reset_game()
	var mod: Script = load(_CONTACTS_MODULE)
	var populated: Dictionary = mod.prepare_offer_solo(mod.make_defaults(), "lavinia", 1, "m1", "tx1")["value"]["candidate"]
	var snapshot: Dictionary = {"lifecycle": GameState._run_lifecycle.to_dict(), "gameplay": {}, "contacts": populated}
	GameState._apply_run_snapshot_silent(snapshot)
	assert_eq((GameState.contacts["messages"]["lavinia"] as Array).size(), 1, "snapshot contacts section restores into GameState")

func test_run_snapshot_owns_nested_gameplay_at_capture() -> void:
	GameState.route_context = {"selection": {"lines": ["first"]}}
	var captured := GameState.capture_run_snapshot_input()
	assert_true(captured.has("committed_schedule"), "exercise the non-scene capture")
	GameState.route_context.selection.lines.append("second")
	assert_eq(captured.gameplay.route_context.selection.lines, ["first"])
	captured.gameplay.route_context.selection.lines.clear()
	assert_eq(GameState.route_context.selection.lines, ["first", "second"])

func test_new_run_snapshot_input_carries_contacts_defaults() -> void:
	GameState.reset_game()
	# Plan 02 Task 6 (dwm-p2r.32): branch_id/desktop_timeline_generation/causal_day_instance/receipt
	# arrive already allocated in production; this test supplies a self-consistent placeholder.
	var receipt := {"receipt_id": "issuer_receipt.fixture-causal-day-f2", "purpose": "causal_day_instance",
		"namespace": "fixturenamespace", "counter": 1, "token": "causal-day-f2", "numeric_value": null}
	var prepared: Dictionary = GameState.prepare_new_run_snapshot_input(
		"run-facade-f2", "branch-f2", 0, "causal-day-f2", receipt, false)
	assert_true(prepared.get("ok", false), "valid run id prepares")
	var section: Dictionary = prepared["value"]["snapshot_input"]["contacts"]
	assert_eq(int(section["next_sequence"]), 1, "new-run contacts is a valid stateless defaults bag, not {}")
	assert_eq(str(section["group_action"]["state"]), "INACTIVE")

func test_reply_invitation_command_applies_and_is_idempotent() -> void:
	GameState.reset_game()
	var mod: Script = load(_CONTACTS_MODULE)
	GameState._lifecycle_set_playing_day(2)
	for _i in 3:
		GameState.finish_minesweeper_app_round({"context": "app"})
	assert_true(_open_contact("priscilla", "seed-open").get("ok", false))
	watch_signals(GameState)
	var r1: Dictionary = _reply_invitation("priscilla", "cmd-reply-1")
	assert_true(r1.get("ok", false), "reply command succeeds")
	assert_false(r1["value"]["replayed"], "first call is not a replay")
	assert_true(mod.is_date_addable(GameState.contacts, "group:priscilla_lavinia:day2"), "reply makes the group date addable")
	var r2: Dictionary = _reply_invitation("priscilla", "cmd-reply-1")
	assert_true(r2.get("ok", false))
	assert_true(r2["value"]["replayed"], "same command_id replays idempotently, no double effect")
	assert_signal_emit_count(GameState, "invitation_reply_committed", 1)

func test_reply_invitation_rejects_empty_command_id() -> void:
	GameState.reset_game()
	assert_false(GameState.reply_invitation("priscilla", "", {}).get("ok", true), "full command proof is required")

func test_resolve_invitations_for_day_command_resolves_and_is_idempotent() -> void:
	GameState.reset_game()
	var mod: Script = load(_CONTACTS_MODULE)
	GameState.contacts = mod.prepare_offer_solo(GameState.contacts, "priscilla", 1, "m1", "seed-offer")["value"]["candidate"]
	var r1: Dictionary = GameState.resolve_invitations_for_day({"solo_attended_action_ids": []}, "cmd-resolve-1")
	assert_true(r1.get("ok", false), "resolve command succeeds")
	assert_eq(GameState.contacts["solo_actions"]["solo:priscilla:day1"]["state"], "RESOLVED_UNANSWERED")
	assert_eq(r1["value"]["receipt"]["kind"], "resolve_day_end")
	var r2: Dictionary = GameState.resolve_invitations_for_day({"solo_attended_action_ids": []}, "cmd-resolve-1")
	assert_true(r2["value"]["replayed"], "same command_id replays idempotently")

func test_resolve_invitations_for_day_rejects_empty_command_id() -> void:
	GameState.reset_game()
	assert_false(GameState.resolve_invitations_for_day({"solo_attended_action_ids": []}, "").get("ok", true))

# ---- dwm-p2r.6: characterization of the LEGACY contact flow (pre-migration safety net) ----
# These document the CURRENT behavior of the old dict-based flow so the module
# migration can be verified to preserve it. Not aspirational — they capture what IS.

func test_legacy_solo_open_choose_unlocks_date_on_invitation_day() -> void:
	GameState.reset_game()
	assert_eq(GameState.day, 1)
	assert_true(GameState.is_invitation_day("priscilla", 1))
	GameState.finish_minesweeper_app_round({"context": "app"})
	var r: Dictionary = _open_contact("priscilla", "open-priscilla")
	assert_true(r["ok"])
	assert_true(GameState.is_date_unlocked("priscilla", 1), "opening the visible solo offer accepts it")

func test_legacy_choose_on_non_invitation_day_does_not_unlock() -> void:
	GameState.reset_game()
	assert_false(GameState.is_invitation_day("lavinia", 1))
	assert_false(_open_contact("lavinia", "open-lavinia").get("ok", true))
	assert_false(GameState.is_date_unlocked("lavinia", 1), "no phantom unlock off the invitation day")

func test_legacy_minesweeper_round_unlocks_contact_message() -> void:
	GameState.reset_game()
	GameState.minesweeper_app_rounds_finished_today = 1
	var res: Dictionary = GameState.unlock_contact_message_after_minesweeper_finished({})
	assert_eq(res.get("friend_id", ""), "priscilla", "round 1 on day 1 targets priscilla (order[0])")
	assert_true(GameState.is_contact_message_unlocked("priscilla", 1))

func test_group_addable_only_after_reply_canon() -> void:
	# CANON (dwm-p2r.6, replaces the legacy read-makes-addable behavior): the group activates on
	# round 3, opening a pair member assigns the module inviter, and the date becomes schedulable
	# ONLY after a reply. The reply-order gate (g4) and open/inviter (g3) are covered separately.
	GameState.reset_game()
	GameState._lifecycle_set_playing_day(2)
	for _i in 3:
		GameState.finish_minesweeper_app_round({"context": "app"})
	_open_contact("priscilla", "open-priscilla")
	assert_eq(str(GameState.contacts["group_action"]["inviter_id"]), "priscilla", "first pair member opened is the module inviter")
	assert_false(GameState.is_group_date_unlocked(2), "canon: NOT addable before a reply")
	_reply_invitation("priscilla", "reply-priscilla")
	assert_true(GameState.is_group_date_unlocked(2), "canon: addable once the group is replied (ACCEPTED)")

func test_migration_bridge_backfills_module_on_legacy_solo_flow() -> void:
	# Migration bridge: the legacy open/choose now also drive the module contacts bag to ACCEPTED,
	# while the legacy observables stay identical (verified by the characterization tests above).
	GameState.reset_game()
	GameState.finish_minesweeper_app_round({"context": "app"})
	_open_contact("priscilla", "open-priscilla")
	var mod: Script = load(_CONTACTS_MODULE)
	assert_true(mod.is_date_addable(GameState.contacts, "solo:priscilla:day1"), "legacy solo flow backfills the module bag to ACCEPTED")

func test_g1_minesweeper_round_generates_module_solo_offer() -> void:
	# G1 (dwm-p2r.6): finishing a Minesweeper round mirrors the daily-message unlock into a
	# module solo offer, so pair solos exist in the bag by round 3 (for group activation).
	GameState.reset_game()
	GameState.finish_minesweeper_app_round({"context": "app"})
	var mod: Script = load(_CONTACTS_MODULE)
	assert_eq(mod.get_unread_count(GameState.contacts, "priscilla", 1), 1, "round 1 on day 1 generates priscilla's unread module offer")

func test_g2_round3_activates_module_group_on_group_day() -> void:
	# G2 (dwm-p2r.6): the 3rd Minesweeper round of a group day activates the module group
	# (canon: activation is round-triggered, not contact-open triggered).
	GameState.reset_game()
	GameState._lifecycle_set_playing_day(2)
	GameState.finish_minesweeper_app_round({"context": "app"})  # round 1 -> priscilla offer
	GameState.finish_minesweeper_app_round({"context": "app"})  # round 2 -> lavinia offer
	assert_eq(str(GameState.contacts["group_action"]["state"]), "INACTIVE", "not active before round 3")
	GameState.finish_minesweeper_app_round({"context": "app"})  # round 3 -> activate
	assert_eq(str(GameState.contacts["group_action"]["state"]), "AVAILABLE_UNOPENED", "3rd round activates the module group")
	assert_eq(str(GameState.contacts["group_action"]["action_id"]), "group:priscilla_lavinia:day2")

func test_g3_contact_open_assigns_group_inviter_via_module() -> void:
	# G3 (dwm-p2r.6): after round-3 activation, opening a pair member routes through the module's
	# group open (first open assigns inviter, second open adds the participant). No re-activation.
	GameState.reset_game()
	GameState._lifecycle_set_playing_day(2)
	for _i in 3:
		GameState.finish_minesweeper_app_round({"context": "app"})
	assert_eq(str(GameState.contacts["group_action"]["state"]), "AVAILABLE_UNOPENED")
	_open_contact("priscilla", "open-priscilla")
	assert_eq(str(GameState.contacts["group_action"]["inviter_id"]), "priscilla", "first pair member opened is the inviter")
	assert_eq(str(GameState.contacts["group_action"]["state"]), "REPLY_REQUIRED")
	_open_contact("lavinia", "open-lavinia")
	assert_eq((GameState.contacts["group_action"]["opened_ids"] as Array), ["priscilla", "lavinia"], "second open adds the participant")

func test_g4_group_reply_routes_to_module_with_gate() -> void:
	# G4 (dwm-p2r.6): choosing on a group day routes to the module group reply; the reply-order
	# gate blocks the non-inviter until the inviter has replied.
	GameState.reset_game()
	GameState._lifecycle_set_playing_day(2)
	for _i in 3:
		GameState.finish_minesweeper_app_round({"context": "app"})
	_open_contact("priscilla", "open-priscilla")
	# CANON (req.invitation.group_resolution): inviter_id is presentation-only, so replying to
	# EITHER participant makes the group schedulable — the legacy inviter-first gate is retired.
	var non_inviter: Dictionary = _reply_invitation("lavinia", "reply-lavinia")
	assert_true(non_inviter["ok"], "canon: the non-inviter may reply first")
	assert_eq(str(GameState.contacts["group_action"]["state"]), "ACCEPTED", "either participant's reply accepts the group")
	assert_true(GameState.contacts["group_action"]["replied_ids"].has("lavinia"))
	assert_true(GameState.is_group_date_unlocked(2), "schedulable once either participant replied")

func test_open_contact_command_is_idempotent() -> void:
	# open_contact now realizes the reserved command signature: command_id is the module
	# transaction id, so re-opening the same contact under one command replays with no effect.
	GameState.reset_game()
	GameState.finish_minesweeper_app_round({"context": "app"})
	var first: Dictionary = _open_contact("priscilla", "cmd-open-1")
	assert_true(first.get("ok", false), "open command succeeds")
	assert_false(first["value"]["replayed"], "first call is not a replay")
	var replay: Dictionary = _open_contact("priscilla", "cmd-open-1")
	assert_true(replay["value"]["replayed"], "same command_id replays idempotently")

func test_open_contact_rejects_empty_command_id() -> void:
	GameState.reset_game()
	assert_false(GameState.open_contact("priscilla", "", {}).get("ok", true), "full command proof is required")

# GameState held a second, private copy of the Schedule effect table. Route, effects, cost and kind
# come only from the registry fingerprint, so that duplicate is retired here rather than ignored.

func test_game_state_no_longer_owns_a_duplicate_schedule_effect_table() -> void:
	var constants: Dictionary = GameState.get_script().get_script_constant_map()
	assert_false(constants.has("_SCHEDULE_ACTION_EFFECTS"),
		"expected RED: GameState._SCHEDULE_ACTION_EFFECTS is a second source of Schedule "
			+ "effect truth and must be replaced by ScheduleActionRegistry lookups")
